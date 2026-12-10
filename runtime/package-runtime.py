"""Pack runtime components only. Minecraft files are installed from Mojang on device."""
from pathlib import Path
import sys
import zipfile

root, target = map(Path, sys.argv[1:])
target.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED, compresslevel=5) as bundle:
    for directory in ('jre', 'graphics'):
        for file in sorted((root / directory).rglob('*')):
            if file.is_file() and (directory != 'graphics' or file.suffix == '.so'):
                bundle.write(file, file.relative_to(root))
    bundle.write(root / 'libcheemsprobe.so', 'libcheemsprobe.so')
    bundle.write(root / 'glfw-3.4/LICENSE.md', 'licenses/glfw/LICENSE.md')
    for name in ('mobileglues', 'lwjgl', 'openal', 'jna'):
        with zipfile.ZipFile(root / (name + '.aar')) as aar:
            for member in aar.namelist():
                if not member.endswith('/') and ('license' in member.lower() or 'notice' in member.lower()):
                    bundle.writestr('licenses/' + name + '/' + member, aar.read(member))
    bundle.writestr('licenses/sources.txt', (
        'OpenJDK for Android: https://github.com/AngelAuraMC/angelauramc-openjdk-build\n'
        'MobileGlues: https://github.com/MobileGL-Dev/MobileGlues\n'
        'Android library archives: https://github.com/AngelAuraMC/Amethyst-Android/tree/9423d6054115767b56de7ed0b83ed18fc1eba3c2\n'
        'GLFW 3.4 and Cheems modifications: https://github.com/Cheems-gta/Cheems-Launcher/tree/independent-android/runtime\n'
        'JNA 5.14.0: https://github.com/java-native-access/jna/tree/5.14.0\n'))
