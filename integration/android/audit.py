"""Check compiled Android components, not just the overlay source."""
import sys
from zipfile import ZipFile
with ZipFile(sys.argv[1]) as z:
    assert not z.testzip()
    items=z.namelist()
    dex=[z.read(n) for n in items if n.startswith('classes') and n.endswith('.dex')]
    for component in ['com/tungsten/fclcore/launch/DefaultLauncher','com/tungsten/fclauncher/FCLauncher',
                      'com/tungsten/fclauncher/bridge/FCLBridge','com/mio/manager/RendererManager',
                      'com/tungsten/fcl/activity/GameBootstrap','win/cheems/independent/InstanceRoute',
                      'com/sun/nio/zipfs/ZipFileSystem','win/cheems/independent/CheemsHost']:
        assert any(('L'+component+';').encode() in d for d in dex),component
        print('DEX',component)
    assert not any(b'Lwin/cheems/independent/GameActivity;' in d for d in dex)
    for path in ('assets/HMCL-LICENSE','assets/FCL-LICENSE','assets/flutter_assets/assets/scenery/',
                 'assets/app_runtime/lwjgl/','assets/app_runtime/jna/','assets/app_runtime/caciocavallo',
                 'assets/app_runtime/java/jre8/', 'assets/app_runtime/java/jre17/',
                 'assets/app_runtime/java/jre21/', 'assets/app_runtime/java/jre25/'):
        assert any(n.startswith(path) for n in items),path
        print('asset',path)
    libraries=[n for n in items if n.startswith('lib/'+sys.argv[2]+'/')]
    assert libraries and not any('libcheemsprobe.so' in n for n in items)
    print(*libraries,sep='\n')
