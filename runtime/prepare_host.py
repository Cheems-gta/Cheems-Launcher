"""Prepare a pinned upstream source checkout as a compile-only runtime prototype."""
from pathlib import Path
import os, re, shutil, sys, xml.etree.ElementTree as ET

host, module, source = [Path(x).resolve() for x in sys.argv[1:]]
app = host / 'app_pojavlauncher'
repo = module / 'build/host/outputs/repo'
poms = list(repo.rglob('flutter_debug-*.pom'))
if len(poms) != 1:
    raise RuntimeError(f'Expected one Flutter debug POM, got {poms}')
pom = ET.parse(poms[0]).getroot()
def value(key):
    item = pom.find('{*}'+key)
    if item is None or not item.text:
        raise RuntimeError(f'POM missing {key}')
    return item.text
coordinate = ':'.join(value(k) for k in ('groupId', 'artifactId', 'version'))
settings = host / 'settings.gradle'
s = settings.read_text()
anchor = 'mavenCentral()'
assert s.count(anchor) == 1
# AAR transitive Flutter embedding artifacts live in the official Flutter Maven repository.
s = s.replace(anchor, anchor + "\n        maven { url uri('" + repo.as_posix() + "') }\n        maven { url 'https://storage.googleapis.com/download.flutter.io' }")
settings.write_text(s)
gradle = app / 'build.gradle'
s = gradle.read_text()
assert s.count('applicationId "org.angelauramc.amethyst"') == 1
s = s.replace('applicationId "org.angelauramc.amethyst"', 'applicationId "win.cheems.runtimepreview"')
s = s.replace('org.angelauramc.amethyst', 'win.cheems.runtimepreview')
s = s.replace('minSdkVersion 21', 'minSdkVersion 24')
s = s.replace('versionName getVersionName()', 'versionName "0.1.6-runtime"')
s = s.replace('versionCode 10000000', 'versionCode 7')
s = s.replace('"Amethyst (Debug)"', '"Cheems Runtime Experiment"')
s += "\ndependencies { debugImplementation '" + coordinate + "' }\n"
# The CI signer must explicitly replace the upstream customDebug configuration.
upstream_debug_signer = """        customDebug {
            storeFile file("debug.keystore")
            storePassword "android"
            keyAlias "androiddebugkey"
            keyPassword "android"
        }"""
ci_debug_signer = """        customDebug {
            def ciStore = System.getenv("CHEEMS_APK_SIGNING_STORE")
            if (ciStore != null) {
                storeFile file(ciStore)
                storeType "PKCS12"
                storePassword System.getenv("CHEEMS_APK_SIGNING_PASSWORD")
                keyAlias "cheems-device"
                keyPassword System.getenv("CHEEMS_APK_SIGNING_PASSWORD")
            } else {
                storeFile file("debug.keystore")
                storePassword "android"
                keyAlias "androiddebugkey"
                keyPassword "android"
            }
        }"""
assert s.count(upstream_debug_signer) == 1
s = s.replace(upstream_debug_signer, ci_debug_signer)
gradle.write_text(s)
manifest = app / 'src/main/AndroidManifest.xml'
ET.register_namespace('android','http://schemas.android.com/apk/res/android')
ET.register_namespace('tools','http://schemas.android.com/tools')
tree = ET.parse(manifest)
root = tree.getroot()
a = '{http://schemas.android.com/apk/res/android}'
application = root.find('application')
assert application is not None
# Replace inherited upstream display label, retaining upstream attribution in source.
application.set(a+'label', 'Cheems Launcher')
for activity in application.findall('activity'):
    # No upstream account/game entry or other external activity is exposed.
    activity.set(a+'exported','false')
    for intent in list(activity.findall('intent-filter')):
        activity.remove(intent)
ET.SubElement(application, 'activity', {
    a+'name':'.CheemsGraphicsActivity', a+'exported':'false',
    a+'process':':cheems_graphics', a+'screenOrientation':'sensorLandscape',
    a+'configChanges':'orientation|screenSize|keyboardHidden',
})
entry = ET.SubElement(application,'activity',{
    a+'name':'.CheemsActivity',a+'exported':'true',
    a+'screenOrientation':'sensorLandscape',
    a+'theme':'@style/CheemsLauncherWindow',
    a+'configChanges':'orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode',
    a+'hardwareAccelerated':'true',a+'windowSoftInputMode':'adjustResize',
})
auth_host = os.environ.get('CHEEMS_AUTH_HOST', '')
client_id = os.environ.get('CHEEMS_MICROSOFT_CLIENT_ID', '')
if auth_host or client_id:
    if not re.fullmatch(r'(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,63}', auth_host):
        raise ValueError('Set CHEEMS_AUTH_HOST to the registered HTTPS callback hostname')
    if not re.fullmatch(r'[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}', client_id):
        raise ValueError('Set CHEEMS_MICROSOFT_CLIENT_ID to the registered public client ID')
    entry.set(a+'taskAffinity', '')
    callback = ET.SubElement(application, 'activity', {
        a+'name':'com.linusu.flutter_web_auth_2.CallbackActivity',
        a+'exported':'true', a+'taskAffinity':'',
    })
    link = ET.SubElement(callback, 'intent-filter', {a+'autoVerify':'true'})
    ET.SubElement(link, 'action', {a+'name':'android.intent.action.VIEW'})
    for category in ('DEFAULT', 'BROWSABLE'):
        ET.SubElement(link, 'category', {a+'name':'android.intent.category.' + category})
    ET.SubElement(link, 'data', {a+'scheme':'https', a+'host':auth_host, a+'path':'/oauth/callback'})
intent=ET.SubElement(entry,'intent-filter')
ET.SubElement(intent,'action',{a+'name':'android.intent.action.MAIN'})
ET.SubElement(intent,'category',{a+'name':'android.intent.category.LAUNCHER'})
ET.SubElement(application,'meta-data',{a+'name':'flutterEmbedding',a+'value':'2'})
tree.write(manifest,encoding='utf-8',xml_declaration=True)
# Match the existing Flutter light palette while the native window is visible.
values = app / 'src/main/res/values'
values.mkdir(parents=True, exist_ok=True)
(values / 'cheems_launcher_window.xml').write_text("""<resources>
    <style name="CheemsLauncherWindow" parent="android:style/Theme.Material.Light.NoActionBar">
        <item name="android:windowBackground">#F5F9F7</item>
        <item name="android:statusBarColor">#F5F9F7</item>
        <item name="android:navigationBarColor">#F5F9F7</item>
        <item name="android:windowLightStatusBar">true</item>
        <item name="android:windowLightNavigationBar">true</item>
        <item name="android:windowActionModeOverlay">true</item>
    </style>
</resources>
""")
codec_dir = app / 'src/main/java/win/cheems/runtime'
codec_dir.mkdir(parents=True, exist_ok=True)
shutil.copyfile(source/'runtime/JvmArguments.java', codec_dir/'JvmArguments.java')
shutil.copyfile(source/'runtime/CheemsActivity.java',app/'src/main/java/net/kdt/pojavlaunch/CheemsActivity.java')
shutil.copyfile(source/'runtime/GameArgumentBinder.java',app/'src/main/java/net/kdt/pojavlaunch/GameArgumentBinder.java')
shutil.copyfile(source/'runtime/MobileClasspath.java',app/'src/main/java/net/kdt/pojavlaunch/MobileClasspath.java')
shutil.copyfile(source/'runtime/CheemsGraphicsActivity.java',app/'src/main/java/net/kdt/pojavlaunch/CheemsGraphicsActivity.java')
shutil.copyfile(source/'runtime/CheemsTouchControls.java',app/'src/main/java/net/kdt/pojavlaunch/CheemsTouchControls.java')
shutil.copyfile(source/'runtime/CheemsMultiTouchDiagnostic.java',app/'src/main/java/net/kdt/pojavlaunch/CheemsMultiTouchDiagnostic.java')
shutil.copyfile(source/'runtime/probe-build/cheems-graphics.jar',app/'src/main/assets/cheems-graphics.jar')
for major in (8, 17, 21):
    filename = f'cheems-probe-{major}.jar'
    shutil.copyfile(source/'runtime/probe-build'/filename, app/'src/main/assets'/filename)


# Keep the upstream GUI path intact for normal calls, but explicitly select the
# verified Java 8 runtime for the fixed, non-exported diagnostic activity.
# The simple probe does not need AWT. This separates JVM boot from graphics.
def replace_once(text, old, new):
    if text.count(old) != 1:
        raise RuntimeError('Unexpected upstream source: ' + old[:100])
    return text.replace(old, new, 1)

# Only the launcher installs the shared JRE. A second process starting during
# extraction must never delete and rebuild the runtime being selected.
java_root = app / 'src/main/java/net/kdt/pojavlaunch'
application_java = java_root / 'PojavApplication.java'
application_java.write_text(replace_once(application_java.read_text(),
    'AsyncAssetManager.unpackRuntime(getAssets());',
    '// CheemsActivity starts the bundled runtime installation.'))

# Publish the upstream version marker only after postPrepare succeeds.
assets_java = java_root / 'tasks/AsyncAssetManager.java'
assets_java.write_text(replace_once(assets_java.read_text(),
    '                MultiRTUtils.postPrepare("Internal");',
    '                // installRuntimeNamedBinpack completes postPrepare before publishing its marker.'))
multi_java = java_root / 'multirt/MultiRTUtils.java'
multi_java.write_text(replace_once(multi_java.read_text(),
    '        File binpack_verfile =',
    '        postPrepare(name);\n        File binpack_verfile ='))

gui = app / 'src/main/java/net/kdt/pojavlaunch/JavaGUILauncherActivity.java'
s = gui.read_text()
# The fixed probe can only start one JVM per Android process. An Activity
# recreation (e.g. rotation) otherwise launches two JREMainThread threads.
s = replace_once(s, '    private AWTCanvasView mTextureView;',
'''    private static final java.util.concurrent.atomic.AtomicBoolean CHEEMS_FIXED_JVM_STARTED =
        new java.util.concurrent.atomic.AtomicBoolean(false);
    private AWTCanvasView mTextureView;''')
s = replace_once(s, '    private void startModInstaller(File modFile, String javaArgs) {\n        new Thread(() -> {',
'''    private void startModInstaller(File modFile, String javaArgs) {
        if (BuildConfig.DEBUG && getIntent().getBooleanExtra("cheems.fixedProbe", false)
                && !CHEEMS_FIXED_JVM_STARTED.compareAndSet(false, true)) {
            Log.i("CheemsProbe", "Ignored duplicate fixed JVM start in the same process");
            return;
        }
        new Thread(() -> {''')
s = replace_once(s, '            Runtime selectedRuntime;\n            if(selectedMod == null',
'''            Runtime selectedRuntime;
            if (BuildConfig.DEBUG && getIntent().getBooleanExtra("cheems.fixedProbe", false)) {
                String expected = "-jar " + new File(getCacheDir(), "cheems-probe.jar").getAbsolutePath()
                    + " " + new File(getCacheDir(), "cheems-jvm-result.txt").getAbsolutePath();
                if (!expected.equals(javaArgs) || modFile != null) {
                    Log.e("CheemsProbe", "Rejected unexpected probe arguments");
                    return;
                }
                int major = getIntent().getIntExtra("cheems.fixedMajor", 8);
                if (major != 8 && major != 17 && major != 21) throw new IllegalArgumentException("Unsupported probe version");
                String exact = major == 8 ? MultiRTUtils.getExactJreName(8) : "Cheems" + major;
                if (exact == null) {
                    Log.e("CheemsProbe", "No exact Java 8 runtime available in GUI process");
                    return;
                }
                selectedRuntime = MultiRTUtils.forceReread(exact);
                if (selectedRuntime.javaVersion != major) throw new IllegalStateException("Wrong fixed probe runtime");
                Log.i("CheemsProbe", "Selected exact Java " + major + " runtime: " + exact);
            } else if(selectedMod == null''')
s = replace_once(s, '            Tools.getCacioJavaArgs(javaArgList,runtime.javaVersion == 8, this);',
'''            boolean fixed = BuildConfig.DEBUG && getIntent().getBooleanExtra("cheems.fixedProbe", false);
            if (!fixed) Tools.getCacioJavaArgs(javaArgList,runtime.javaVersion == 8, this);
            else Log.i("CheemsProbe", "Starting JVM-only probe without AWT initialization");''')
s = replace_once(s, '            JREUtils.launchJavaVM(this, runtime,null,javaArgList, LauncherPreferences.PREF_CUSTOM_JAVA_ARGS);',
'''            JREUtils.launchJavaVM(this, runtime,null,javaArgList, fixed ? "" : LauncherPreferences.PREF_CUSTOM_JAVA_ARGS);''')
s = replace_once(s, '        } catch (Throwable th) {\n            Tools.showError(this, th, true);\n        }\n    }\n\n    public void toggleKeyboard',
'''        } catch (Throwable th) {
            Log.e("CheemsProbe", "Java runtime invocation failed", th);
            Tools.showError(this, th, true);
        }
    }

    public void toggleKeyboard''')
gui.write_text(s)

jre = app / 'src/main/java/net/kdt/pojavlaunch/utils/JREUtils.java'
s = jre.read_text()
# Preserve startup messages; this is an isolated debug checkout only.
s = replace_once(s, '                    new ProcessBuilder().command("logcat", "-c").redirectErrorStream(true).start();',
'                    // Keep startup logcat records for the CI probe.')
s = replace_once(s, '        String runtimeHome = MultiRTUtils.getRuntimeHome(runtime.name).getAbsolutePath();',
'''        Log.i("CheemsProbe", "JVM stage: resolve runtime");
        String runtimeHome = MultiRTUtils.getRuntimeHome(runtime.name).getAbsolutePath();''')
s = replace_once(s, '        setJavaEnvironment(activity, runtimeHome);',
'''        Log.i("CheemsProbe", "JVM stage: configure environment");
        setJavaEnvironment(activity, runtimeHome);
        Log.i("CheemsProbe", "JVM stage: load graphics bridge");''')
s = replace_once(s, '        initJavaRuntime(runtimeHome);',
'''        Log.i("CheemsProbe", "JVM stage: load Java native libraries");
        initJavaRuntime(runtimeHome);
        Log.i("CheemsProbe", "JVM stage: native libraries loaded");''')
s = replace_once(s, '        final int exitCode = VMLauncher.launchJVM(userArgs.toArray(new String[0]));',
'''        Log.i("CheemsProbe", "JVM stage: invoke native launcher");
        final int exitCode = VMLauncher.launchJVM(userArgs.toArray(new String[0]));
        Log.i("CheemsProbe", "JVM stage: native launcher returned " + exitCode);''')
jre.write_text(s)
