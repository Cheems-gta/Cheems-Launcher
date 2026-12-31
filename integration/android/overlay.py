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
edit(build,'1.3.5.0-cheems.24','1.3.9.25-core.1')
edit(build,'versionCode = 1376','versionCode = 1430')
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
