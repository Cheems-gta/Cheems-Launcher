"""Pack runtime components only. Minecraft files are installed from Mojang on device."""
from pathlib import Path
import sys
import zipfile
import os

root, target = map(Path, sys.argv[1:])
target.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED, compresslevel=5) as bundle:
    for directory in ('jre', 'graphics'):
        for file in sorted((root / directory).rglob('*')):
            if file.is_file() and (directory != 'graphics' or file.suffix == '.so'):
                bundle.write(file, file.relative_to(root))
    if (root/'graphics/libOSMesa_8.so').exists():
        bundle.write(Path(__file__).parent/'licenses/mesa-23.0.4.rst', 'licenses/osmesa/mesa-23.0.4.rst')
        bundle.writestr('licenses/osmesa/source.txt',
                        'Mesa 23.0.4 (git-37c5c769a7), MIT and component notices, see mesa-23.0.4.rst\n'
                        'https://gitlab.freedesktop.org/mesa/mesa/-/tree/mesa-23.0.4\n'
                        'Unmodified Android libOSMesa_8.so for the corresponding ABI from:\n'
                        'https://github.com/ZalithLauncher/ZalithLauncher2/tree/38c3e644389bd7f6659ec62c0234910e9d63f768/ZalithLauncher/src/main/jniLibs\n')
    if (root/'graphics/libng_gl4es.so').exists():
        bundle.write(Path(__file__).parent/'licenses/NG-GL4ES.txt', 'licenses/NG-GL4ES/LICENSE')
        bundle.writestr('licenses/NG-GL4ES/source.txt',
                        'https://github.com/FCL-Team/NG-GL4ES\n'
                        'https://github.com/FCL-Team/FoldCraftLauncher/blob/07e0ebffcbf06a9c59e70a775ef411c75b5f8ecd/FCL/libs/NG-GL4ES-release.aar\n')
    if target.name.endswith('-25.zip'):
        bundle.write(root / 'lwjgl-license.md', 'licenses/lwjgl3-3.4.3/LICENSE.md')
        bundle.write(root / 'SDL-release-3.4.2/LICENSE.txt', 'licenses/SDL3/LICENSE.txt')
        bundle.write(root / "spirv-tools/LICENSE", "licenses/SPIRV-Tools/LICENSE")
        headers = root / "spirv-tools/external/spirv-headers"
        bundle.write(headers / "LICENSE", "licenses/SPIRV-Headers/LICENSE")
        for notice in sorted((headers / "LICENSES").glob("*.txt")):
            bundle.write(notice, "licenses/SPIRV-Headers/LICENSES/" + notice.name)
    if not target.name.endswith('-25.zip'):
        bundle.write(root / 'lwjglx.jar', 'lwjglx.jar')
        bundle.write(root / 'legacy-pack.jar', 'legacy-pack.jar')
    if os.environ.get('LAB')=='true':
        bundle.write(root / 'cheems-passes.jar','cheems-passes.jar')
    bundle.write(root / 'cheems-bootstrap.jar', 'cheems-bootstrap.jar')
    bundle.write(root / 'libcheemsprobe.so', 'libcheemsprobe.so')
    bundle.write(root / 'glfw-3.4/LICENSE.md', 'licenses/glfw/LICENSE.md')
    for name in ('mesa', 'mobileglues', 'lwjgl', 'openal', 'jna'):
        with zipfile.ZipFile(root / (name + '.aar')) as aar:
            for member in aar.namelist():
                if not member.endswith('/') and ('license' in member.lower() or 'notice' in member.lower()):
                    bundle.writestr('licenses/' + name + '/' + member, aar.read(member))
    bundle.writestr('licenses/sources.txt', (
        'LWJGLX (MIT): https://github.com/BoyOrigin/lwjglx/tree/1ecad7a7939156810a0a1e1d4500b1d15ce35d3a\n'
        'Java 25 runtime: https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/tag/download_jre25\n'
        'OpenJDK for Android: https://github.com/AngelAuraMC/angelauramc-openjdk-build\n'
        'GL4ES (MIT): https://github.com/PojavLauncherTeam/gl4es\n'
        'GL4ES binaries: https://github.com/PojavLauncherTeam/PojavLauncher/tree/b12ad048157b3aa255d078c235dd4571e1900309/app_pojavlauncher/src/main/jniLibs\n'
        'MobileGlues: https://github.com/MobileGL-Dev/MobileGlues\n'
        'MobileGlues 2.0.1 (LGPL 2.1): https://github.com/MobileGL-Dev/MobileGlues/tree/99c5dbf69077621124bcd8ba97204aa295f7c955\n'
        'Official binary: https://github.com/MobileGL-Dev/MobileGlues-release/releases/tag/V2.0.1.1\n'
        'Android library archives: https://github.com/AngelAuraMC/Amethyst-Android/tree/9423d6054115767b56de7ed0b83ed18fc1eba3c2\n'
        'GLFW 3.4 and Cheems modifications: https://github.com/Cheems-gta/Cheems-Launcher/tree/runtime-autonomy/runtime\n'
        'JNA 5.14.0: https://github.com/java-native-access/jna/tree/5.14.0\n'))
