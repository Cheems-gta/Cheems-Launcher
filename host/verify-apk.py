from io import BytesIO
import json
from sys import argv
from zipfile import ZipFile

with ZipFile(argv[1]) as apk:
    paths = apk.namelist()
    for abi in ("arm64-v8a", "x86_64"):
        assert f"lib/{abi}/libapp.so" in paths
        snapshot = apk.read(f"lib/{abi}/libapp.so")
        assert b"win.cheems/fcl" not in snapshot, "FCL channel in compiled UI"
        for message in ("打开系统设置", "需要存储权限来读取和管理", "基于 Fold Craft Launcher"):
            assert all(message.encode(encoding) not in snapshot for encoding in ("utf-8", "utf-16-le")), message
        with ZipFile(BytesIO(apk.read(f"assets/runtime/{abi}.zip"))) as runtime:
            for name in ("libcheemsprobe.so", "jre/lib/server/libjvm.so", "graphics/libglfw.so", "graphics/libmobileglues.so", "graphics/libmg201.so", "graphics/libgl4es.so"):
                assert name in runtime.namelist(), name
        with ZipFile(BytesIO(apk.read(f"assets/runtime/{abi}-25.zip"))) as runtime:
            assert runtime.read("graphics/libc++_shared.so")[:4] == b"\x7fELF"
            for library in ("libSDL3.so", "libcheemslwjgl.so", "libshaderc.so", "libSPIRV-Tools-shared.so", "libspirv-cross-c-shared.so"):
                assert runtime.read("graphics/" + library)[:4] == b"\x7fELF"
            assert b"spvc_context_create" in runtime.read("graphics/libspirv-cross-c-shared.so")
            assert b"spvSoftwareVersionString" in runtime.read("graphics/libSPIRV-Tools-shared.so")
            assert b"org.lwjgl.shaderc.spirv_tools.libname=" in runtime.read("libcheemsprobe.so")
            assert "licenses/SPIRV-Tools/LICENSE" in runtime.namelist()
            assert b"Java_org_lwjgl_system_MemoryUtil_ngetPageSize" in runtime.read("graphics/libcheemslwjgl.so")
            assert b'JAVA_VERSION="25' in runtime.read("jre/release")
            assert 'graphics/liblwjgl.so' in runtime.namelist()
    for preset in ("meadow", "coast", "sunrise"):
        name = f"assets/flutter_assets/assets/scenery/{preset}.webp"
        assert name in paths and apk.read(name)[8:12] == b"WEBP", name
    for name in paths:
        if name.startswith("classes") and name.endswith(".dex"):
            dex = apk.read(name)
            for namespace in (b"Lcom/tungsten/fcl/", b"Lcom/tungsten/fclcore/"):
                assert namespace not in dex, "FCL host classes in APK"

from hashlib import sha256
import re

with ZipFile(argv[1]) as apk:
    assert apk.testzip() is None
    prefix = "assets/flutter_assets/assets/forge/"
    profiles = {path[len(prefix):-5] for path in apk.namelist()
                if path.startswith(prefix+"1.") and path.endswith(".json")}
    from pathlib import Path
    assert profiles == set(json.loads((Path(__file__).resolve().parents[1] / 'runtime/installers.json').read_text()))
    # Match the exact checked-in recipes, not just the number of profiles.
    assets = Path(__file__).resolve().parents[1] / "cheems_ui/assets/forge"
    for name in ("loader-builds.json", "components.json", "snapshot-components.json", "shaders.json", "legacy-1.7.10-forge.json", "legacy-1.8.9-forge.json", "shader-metadata.json"):
        assert apk.read(prefix+name) == (assets / name).read_bytes(), name
    assert set(json.loads(apk.read(prefix+'loader-builds.json'))) == {'fabric','quilt'}
    components = json.loads(apk.read(prefix+'components.json'))
    shaders = json.loads(apk.read(prefix+'shaders.json'))
    assert len(components) == 136 and len(shaders) == 86
    assert set(shaders) - set(components) == {"1.18.2-forge","1.16.5-forge"}
    assert [item["id"] for item in shaders["1.18.2-forge"]] == ["UynWw2df", "9DCa1IzX"]
    assert "Legacy Fabric API" in components["1.12.2-legacyfabric"]
    assert {"1.16.5-fabric","1.18.2-quilt","26.1.2-fabric"} <= set(shaders)
    dex = b''.join(apk.read(name) for name in apk.namelist() if re.fullmatch(r'classes\d*\.dex', name))
    for name in ('TouchController-LGPL-3','TouchController.md','proxy-client-sources.zip','proxy-client-android-sources.zip'):
        assert 'assets/notices/'+name in paths, name
    for cls in ('LauncherProxyClient','android/TouchControllerLayout'):
        assert f'Ltop/fifthlight/touchcontroller/proxy/client/{cls};'.encode() in dex,cls
    for name in ('neoculus.json','optimization.json'):
        assert json.loads(apk.read(prefix+name)),name
    print('Verified official TouchController core, Android layout, notices, sources and component pins')
    for cls in ('TouchSession','BackendPlan','AppUpdate','GameControls','GameActivity','GameHandoff','RuntimeStore','CheemsActivity','GameExitReport','NativeCrashTrace','LaunchArguments'):
        assert f'Lwin/cheems/independent/{cls};'.encode() in dex, cls
    for cls in ('Arguments','CompatibilityRule','RuledArgument','StringArgument'):
        assert f'Lorg/jackhuang/hmcl/game/{cls};'.encode() in dex, cls
    assert "assets/notices/HMCL-LICENSE" in apk.namelist()
    forbidden = (b'com/tungsten/fcl', b'com.tungsten.fcl', b'Lcom/mio/', b'com.mio.service.',
                 b'FCLBridge', b'FCLGameRepository', b'libfcl', b'win.cheems/fcl', b'assets/app_runtime/')
    def check(name, buf):
        for needle in forbidden:
            if needle in name.encode() or needle in buf or needle.decode().encode('utf-16-le') in buf:
                raise AssertionError(f'Unexpected FCL signature {needle} in {name}')
    for name in apk.namelist():
        data = apk.read(name)
        check(name,data)
        if name.startswith('assets/runtime/') and name.endswith('.zip'):
            assert sha256(data).hexdigest() == apk.read(name+'.sha256').decode().strip()
            with ZipFile(BytesIO(data)) as runtime:
                if not name.endswith('-25.zip'):
                    assert b'libfreetype.so' in runtime.read('jre/lib/libfontmanager.so')
                    assert runtime.read('jre/lib/libfreetype.so')[:4] == b'\x7fELF'
                    with ZipFile(BytesIO(runtime.read('lwjglx.jar'))) as shim:
                        for member in ('LICENSE', 'win/cheems/bootstrap/LegacyClient.class', 'win/cheems/bootstrap/LiteLogging.class', 'javax/activity/InvalidActivityException.class', 'org/apache/logging/log4j/core/helpers/Booleans.class', 'org/apache/logging/log4j/core/helpers/Integers.class', 'win/cheems/bootstrap/ForgeRegistryTweaker.class', 'win/cheems/bootstrap/EarlyRegistryTweaker.class', 'win/cheems/bootstrap/AndroidWindowTweaker.class', 'org/lwjgl/opengl/Display.class', 'org/lwjgl/input/Keyboard.class'):
                            assert member in shim.namelist()
                        for entry in shim.namelist():
                            check(entry, shim.read(entry))
                for file in runtime.namelist():
                    check(file,runtime.read(file))
                assert b'Java_win_cheems_independent_GameControls_frameSize' in runtime.read('graphics/libglfw.so')
                assert 'graphics/libzink_dri.so' in runtime.namelist()
                assert b'Java_win_cheems_independent_GameControls_isGrabbed' in runtime.read('graphics/libglfw.so')
                with ZipFile(BytesIO(runtime.read('cheems-bootstrap.jar'))) as boot:
                    assert 'win/cheems/bootstrap/StandaloneShaders.class' in boot.namelist()
                    assert 'win/cheems/bootstrap/ForgeClient.class' in boot.namelist()
                    assert {n[:-11] for n in boot.namelist() if n.endswith('.properties')} == profiles
                    for key in profiles:
                        profile=json.loads(apk.read(prefix+key+'.json'))
                        lines=boot.read(key+'.properties').decode().splitlines()
                        assert 'main='+profile['main'] in lines
                        assert 'installer='+profile['installer'] in lines
                    for member in boot.namelist():
                        check(member, boot.read(member))
                assert b'cheemsGlfwAttach' in runtime.read('graphics/libglfw.so')
                assert b'Java_win_cheems_independent_GameActivity_launchClient' in runtime.read('libcheemsprobe.so')
                print(name,'verified',len(runtime.namelist()),'entries',sha256(data).hexdigest())
    print('Verified Cheems host and HMCL arguments. No matching FCL signatures in APK or nested runtime entries.')
