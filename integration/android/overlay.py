"""Apply the mobile adapter only to the disposable, checksum-verified FCL tree."""
from pathlib import Path
import sys
import shutil

here = Path(__file__).resolve().parent
root = Path(sys.argv[1]).resolve()
assert (root/'FCL/src/main/java/com/tungsten/fcl/activity/GameBootstrap.kt').is_file()
ui = root/'cheems_ui'
main = root/'FCL/src/main'
java = main/'java'
host = java/'win/cheems/independent'
fcl = java/'com/tungsten/fcl'

def edit(path, old, new):
    text=path.read_text()
    if text.count(old)!=1:
        raise ValueError((path,old,text.count(old)))
    path.write_text(text.replace(old,new))

def splice(path, start, end, new):
    text=path.read_text()
    a=text.index(start)
    b=text.index(end,a)
    edit(path,text[a:b],new)

for name in ('lib','assets'):
    shutil.copytree(Path('cheems_ui')/name,ui/name,dirs_exist_ok=True)
for name in ('pubspec.yaml','pubspec.lock'):
    shutil.copyfile(Path('cheems_ui')/name,ui/name)
edit(ui/'build-android-aar.sh','CHEEMS_FCL_BACKEND=true','CHEEMS_EMBEDDED_RUNTIME=true')
launch=ui/'lib/start_game_button.dart'
edit(launch,"import 'optimization.dart';","import 'first_run.dart' show agreementKey;")
splice(launch,"  const channel = MethodChannel('win.cheems/game');",'\n}\n\nclass StartGameButton',
       (here/'core_launch.dart.inc').read_text())

# Keep Cheems channels for files, diagnostics, updates and mod management.
# Exclude the old game runner, the reduced HMCL classes and their JNI backend.
skip={'GameActivity','BundledRuntime','GameControls','GameHandoff','LaunchArguments',
      'BackendPlan','LaunchBackdrop','TouchSession','CheemsActivity','ForgeStartView'}
for source in Path('host/java').glob('*.java'):
    if source.stem not in skip:
        shutil.copy(source,host)
shutil.copy(here/'InstanceRoute.java',host)
shutil.copy(here/'MiniatureCompat.java',host)
shell=host/'CheemsHost.java'
shell.write_text(Path('host/java/CheemsActivity.java').read_text().replace(
    'public final class CheemsActivity','public abstract class CheemsHost').replace('CheemsActivity.this','CheemsHost.this'))
splice(shell,'                case "prepare":','                default: result.notImplemented();','')
splice(shell,'                result.success(GameActivity.hasRuntime','            } else result.notImplemented();',
       '                result.success("Cheems Core Lab · Android JRE 8 / 17 / 21 / 25");\n')
splice(shell,'    private static final class LaunchFailure','    @Override protected void onDestroy()', '')
activity=fcl/'activity/CheemsActivity.kt'
edit(activity,'class CheemsActivity : FlutterActivity()', 'class CheemsActivity : win.cheems.independent.CheemsHost()')
edit(activity,'"install", "launch", "installed",','"resolveForLaunch", "install", "launch", "installed",')
edit(activity,'                            "installLoader" -> {',(here/'resolve.kt.inc').read_text()+'                            "installLoader" -> {')
# Read the existing Flutter agreement. Never accept the terms on the user's behalf.
edit(activity,'launcherPreferences.getInt(LEGAL_KEY, 0) >= LEGAL_VERSION',
     'getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE).getBoolean("flutter.cheems_agreement_v2", false)')
edit(activity,'if (!acceptedCheemsTerms || !hasStorage()) {','if (!acceptedCheemsTerms) {')
edit(activity,'if (call.method == "launch") Logging.LOG.log(Level.WARNING, "Cheems game launch failed", e)',
     'if (call.method == "launch") Logging.LOG.warning("Cheems launch failed: " + e.javaClass.simpleName)')
paths=java/'com/tungsten/fclauncher/utils/FCLPath.java'
edit(paths,'new File(Environment.getExternalStorageDirectory(), "Cheems")',
     'new File(com.tungsten.fcl.FCLApp.getAppContext().getFilesDir(), "core-runtime")')
repository=fcl/'game/FCLGameRepository.java'
entry='public File getRunDirectory(String id) {'
edit(repository,entry,entry+'''
        File routed = win.cheems.independent.InstanceRoute.lookup(
                com.tungsten.fcl.FCLApp.getAppContext().getFilesDir(), id);
        if (routed != null) return routed;''')
build=root/'FCL/build.gradle.kts'
edit(build,'applicationIdSuffix = ".debug"','applicationIdSuffix = ".coretest"')
edit(build,'win.cheems.launcher.debug.provider','win.cheems.launcher.coretest.provider')
edit(build,'1.3.5.0-cheems.24','1.3.9.25-core.5')
edit(build,'versionCode = 1376','versionCode = 1434')
edit(build,'signingConfig = signingConfigs.getByName("FCLDebugKey")','signingConfig = signingConfigs.getByName("debug")')
manifest=main/'AndroidManifest.xml'
for permission in ('MANAGE_EXTERNAL_STORAGE','WRITE_EXTERNAL_STORAGE','READ_EXTERNAL_STORAGE'):
    import re
    manifest.write_text(re.sub(r'<uses-permission\s+android:name="android.permission.'+permission+r'"[^>]*?/>','',manifest.read_text()))
shutil.copy('host/update_paths.xml',main/'res/xml')
edit(manifest,'</application>','''    <provider android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.updates" android:exported="false"
            android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/update_paths"/>
        </provider>
    </application>''')
# FileProvider must have a unique class, otherwise Android merges the authorities.
edit(manifest,'<provider android:name="androidx.core.content.FileProvider"\n            android:authorities="${applicationId}.updates"',
     '<provider android:name="win.cheems.independent.UpdateFiles"\n            android:authorities="${applicationId}.updates"')
(host/'UpdateFiles.java').write_text('package win.cheems.independent; public final class UpdateFiles extends androidx.core.content.FileProvider {}\n')
for name in ('LICENSE','README.md'):
    shutil.copy(root/name,main/'assets'/('FCL-'+name))
shutil.copy('host/hmcl/LICENSE',main/'assets/HMCL-LICENSE')

# Flutter's path_provider uses filesDir on Android. Reuse verified vanilla
# downloads, libraries and asset objects without exposing config or log paths.
edit(paths,'SHARED_COMMON_DIR = SHARED_DIR + "/.minecraft";',
     'SHARED_COMMON_DIR = com.tungsten.fcl.FCLApp.getAppContext().getFilesDir().getAbsolutePath();')
edit(activity,'installationActive = call.method in listOf("install",',
     'installationActive = call.method in listOf("resolveForLaunch", "install",')
edit(activity,'call.method in listOf("install", "installLoader", "loaderVersions")',
     'call.method in listOf("resolveForLaunch", "install", "installLoader", "loaderVersions")')

# Android retains its JNI/window adapter. Load the upstream core in the
# embedded game JRE using a separate class loader, never through Android ART.
shutil.copy(here/'HmclRuntime.java',host)
launcher=java/'com/tungsten/fclcore/launch/DefaultLauncher.java'
edit(launcher,'        classpath.add(FCLPath.MIO_LAUNCH_WRAPPER);',
     '        classpath.add(FCLPath.MIO_LAUNCH_WRAPPER);\n'+(here/'launcher.java.inc').read_text())
edit(launcher,'        res.add(version.getMainClass());',
     '        res.add(upstream ? "win.cheems.bootstrap.AndroidEntry" : version.getMainClass());')

# Use FCL's existing custom_gallium path, backed by a packaged library rather
# than a separate Android plugin. Never alter the persisted global renderer.
manager=java/'com/mio/manager/RendererManager.kt'
edit(manager,'    private var isInit = false','''    private lateinit var cheemsZink: Renderer
    private lateinit var cheemsMesa: Renderer
    private var isInit = false''')
edit(manager,'        RendererPlugin.init(context)','''        cheemsMesa = Renderer("Cheems Softpipe", "Mesa 23.0.4 CPU",
            "libOSMesa_8.so", "libEGL.so", context.applicationInfo.nativeLibraryDir,
            null, listOf("GALLIUM_DRIVER=softpipe", "LIBGL_ALWAYS_SOFTWARE=1",
                "LIB_MESA_NAME=libOSMesa_8.so"), "win.cheems.corelab.builtin.softpipe",
            pojavRendererId = "custom_gallium")
        cheemsZink = Renderer("Cheems Mesa Zink", "Zalith Mesa 23.0.4 / Vulkan",
            "libOSMesa_8.so", "libEGL.so", context.applicationInfo.nativeLibraryDir,
            null, listOf("GALLIUM_DRIVER=zink", "MESA_LOADER_DRIVER_OVERRIDE=zink",
                "LIB_MESA_NAME=libOSMesa_8.so"), "win.cheems.corelab.builtin.zink",
            pojavRendererId = "custom_gallium")
        RendererPlugin.init(context)''')
edit(manager,'        rendererList.add(RENDERER_MOBILEGLUES)',
     '        rendererList.add(RENDERER_MOBILEGLUES)\n        rendererList.add(cheemsMesa)\n        rendererList.add(cheemsZink)')
edit(repository,'    public String getLaunchRendererId(String version) {','''    private volatile String cheemsMesaInstance;
    private volatile String cheemsMesaId;
    public void setCheemsMesa(String version, boolean zink, boolean software) {
        cheemsMesaInstance = null;
        cheemsMesaId = zink ? "win.cheems.corelab.builtin.zink" : "win.cheems.corelab.builtin.softpipe";
        if (zink || software) cheemsMesaInstance = version;
    }
    public String getLaunchRendererId(String version) {
        if (version != null && version.equals(cheemsMesaInstance)) return cheemsMesaId;''')
bootstrap=fcl/'activity/GameBootstrap.kt'
edit(bootstrap,'                val auth = authentication(call, gameVersion)','''                val software = gameVersion == "1.21.1" && call.argument<Boolean>("cheemsCpu") == true
                val zink = gameVersion == "1.21.1" && call.argument<Boolean>("cheemsZink") == true
                if (zink) {
                    check(packageManager.hasSystemFeature(
                        android.content.pm.PackageManager.FEATURE_VULKAN_HARDWARE_VERSION, 0x00401000)) {
                        "Mesa Zink requires Vulkan 1.1"
                    }
                }
                repo.setCheemsMesa(version, zink, software)
                if (software || zink) lowResolution = true
                val auth = authentication(call, gameVersion)''')
edit(launch,"    'compatibilityGraphics':prefs.getBool(graphicsKey(version.id)) ?? false,",
     """    'cheemsZink':version.id == '1.21.1' && (prefs.getString('coreLabMesa.1.21.1') == 'zink'),
    'cheemsCpu':version.id == '1.21.1' && (prefs.getString('coreLabMesa.1.21.1') == 'softpipe' || (!prefs.containsKey('coreLabMesa.1.21.1') && (prefs.getBool('coreLabSoftpipe.1.21.1') ?? false))),
    'compatibilityGraphics':prefs.getBool(graphicsKey(version.id)) ?? false,""")
settings=ui/'lib/game_start_settings.dart'
edit(settings,'  bool saving = false;', '  bool saving = false;\n  bool cpu = false;\n  bool zink = false;')
edit(settings,'        compatibility = preferences.getBool(graphicsKey(widget.version)) ?? false;',
     """        compatibility = preferences.getBool(graphicsKey(widget.version)) ?? false;
        final mesa = preferences.getString('coreLabMesa.1.21.1');
        zink = widget.version == '1.21.1' && mesa == 'zink';
        cpu = widget.version == '1.21.1' && (mesa == 'softpipe' ||
            (mesa == null && (preferences.getBool('coreLabSoftpipe.1.21.1') ?? false)));""")
edit(settings,'Future<void> select(bool value)', 'Future<void> select(int mode)')
edit(settings,'      if (!await preferences.setBool(graphicsKey(widget.version), value)) {',"""      if (widget.version == '1.21.1' && !await preferences.setString('coreLabMesa.1.21.1', mode == 3 ? 'zink' : mode == 2 ? 'softpipe' : 'off')) {
        throw StateError('renderer save failed');
      }
      final value = mode == 1;
      if (mode < 2 && !await preferences.setBool(graphicsKey(widget.version), value)) {""")
edit(settings,'setState(() => compatibility = value);','setState(() { compatibility = value; cpu = mode == 2; zink = mode == 3; });')
edit(settings,'subtitle: Text(compatibility',"""subtitle: Text(zink ? 'Mesa Zink · Vulkan（实验）' : cpu ? 'Mesa Softpipe · CPU 软件渲染（实验）' : compatibility""")
edit(settings,'showDialog<bool>', 'showDialog<int>')
edit(settings,'Navigator.pop(dialog, false)','Navigator.pop(dialog, 0)')
edit(settings,'Navigator.pop(dialog, true)','Navigator.pop(dialog, 1)')
edit(settings,'        ]),',"""          if (widget.version == '1.21.1')
            SimpleDialogOption(onPressed: () => Navigator.pop(dialog, 3), child: const Text('Mesa Zink（需要 Vulkan 1.1，实验）')),
          if (widget.version == '1.21.1')
            SimpleDialogOption(onPressed: () => Navigator.pop(dialog, 2), child: const Text('Mesa Softpipe（CPU 渲染，较慢）')),
        ]),""")

# NDK 27 does not default to flexible pages. Apply to source targets only;
# prebuilt JREs and GPU libraries still require independent verification.
edit(build,'arguments("-DANDROID_STL=c++_shared")',
     'arguments("-DANDROID_STL=c++_shared", "-DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON")')
edit(root/'gradle/libs.versions.toml','bytehook = "1.0.10"', 'bytehook = "1.1.1"')

# ShadowHook 1.1.1 has ARM-only Prefab libraries. AGP attempts to configure
# every Prefab dependency, even unused ones. FCL calls bytehook_init via
# native_hooks/exit_hook.c, never the Java ByteHook wrapper. The x86_64
# ByteHook ELF has no ShadowHook symbols or DT_NEEDED. Keep it on ARM.
edit(build, 'implementation(libs.bytehook)', '''implementation(libs.bytehook) {
        if (System.getProperty("arch") == "x86_64") {
            exclude(group = "com.bytedance.android", module = "shadowhook")
        }
    }''')

# Preserve the verified Microsoft session metadata through the Android adapter.
auth=java/'com/tungsten/fclcore/auth/AuthInfo.java'
edit(auth,'    private final String username;', '''    private String cheemsClient = "0", cheemsXuid = "0";
    public AuthInfo withCheemsIdentity(String client, String xuid) {
        cheemsClient = client;
        cheemsXuid = xuid;
        return this;
    }
    public String getCheemsClient() { return cheemsClient; }
    public String getCheemsXuid() { return cheemsXuid; }

    private final String username;''')
edit(bootstrap,'            return MicrosoftSession("Bearer", token, expires, null, null,','''            val client = requireNotNull(call.argument<String>("clientId"))
            val xuid = call.argument<String>("xuid") ?: "0"
            require(client.matches(Regex("[a-fA-F0-9-]{36}")) && xuid.matches(Regex("[0-9]{1,24}")))
            return MicrosoftSession("Bearer", token, expires, null, null,''')
edit(bootstrap,'MicrosoftSession.GameProfile(uuid, name)).toAuthInfo()',
     'MicrosoftSession.GameProfile(uuid, name)).toAuthInfo().withCheemsIdentity(client, xuid)')
edit(launcher,'        configuration.put("${classpath}", String.join(File.pathSeparator, classpath));','''        configuration.put("${clientid}", authInfo.getCheemsClient());
        configuration.put("${auth_xuid}", authInfo.getCheemsXuid());
        configuration.put("${classpath}", String.join(File.pathSeparator, classpath));''')
# Use the wire field order defined in the actual bootstrap (one source of truth).
import re
fields=re.search(r'FIELDS = \{([^}]+)\}',(here/'jvm/AndroidEntry.java').read_text()).group(1)
begin='        List<String> minecraftArguments = Arguments.parseStringArguments('
end='        if (argumentsFromAuthInfo != null && argumentsFromAuthInfo.getGame()'
text=launcher.read_text()
original=text[text.index(begin):text.index(end)]
edit(launcher,original,'''        Map<String, Boolean> features = getFeatures();
        if (planGame) {
            // The native Android JVM bootstrap still owns classpath and JVM flags.
            // Keep this pair adjacent so FCLauncher redacts the game token.
            res.add("--accessToken");
            res.add(authInfo.getAccessToken());
            for (String key : new String[]{'''+fields+'''}) {
                String value = configuration.get("${" + key + "}");
                if (value == null || value.isEmpty()) throw new IOException("Missing launch field " + key);
                res.add(value);
            }
            res.add(Boolean.TRUE.equals(features.get("has_custom_resolution")) ? "1" : "0");
        } else {
'''+original.replace('        Map<String, Boolean> features = getFeatures();','')+'''        }
''')
edit(launcher,'throw new IllegalStateException("Illegal command line " + rawCommandLine);',
     'throw new IllegalStateException("Empty launch argument");')
