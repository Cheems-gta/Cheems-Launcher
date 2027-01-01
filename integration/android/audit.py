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

    import hashlib
    from pathlib import Path
    prefix='assets/cheems-hmcl/'
    for row in Path('integration/android/jvm/HMCLCore-jars.sha256').read_text().splitlines():
        digest, jar = row.split()
        if hashlib.sha256(z.read(prefix+'runtime/'+jar)).hexdigest()!=digest:
            raise ValueError(jar)
    for jar in ('runtime/CheemsAndroid.jar','bootstrap.jar','LICENSE'):
        assert z.getinfo(prefix+jar).file_size>0
    assert any(b'Lwin/cheems/independent/HmclRuntime;' in d for d in dex)
    mesa=z.read('lib/'+sys.argv[2]+'/libOSMesa_8.so')
    assert hashlib.sha256(mesa).hexdigest() in z.read('assets/licenses/cheems-mesa/source.txt').decode()
    print("Verified upstream HMCLCore bundle, JVM bootstrap, ART adapter and Mesa")
    if sys.argv[2]=='arm64-v8a':
        assert 'lib/arm64-v8a/libshadowhook.so' in items
    if sys.argv[2]=='x86_64':
        assert 'lib/x86_64/libshadowhook.so' not in items
        import subprocess, tempfile
        with tempfile.NamedTemporaryFile() as bh:
            bh.write(z.read('lib/x86_64/libbytehook.so'))
            bh.flush()
            meta=subprocess.check_output(['readelf','-W','-d','--dyn-syms',bh.name])
            assert b'shadowhook' not in meta.lower()

    # Check the final APK including archives nested inside the Java assets.
    import csv
    abi=sys.argv[2]
    for line in (Path(__file__).parent/"native"/(abi+".sha256")).read_text().splitlines():
        expected, rel=line.split()
        if "/bin/out/" in rel:
            entry="assets/app_runtime/lwjgl/"+rel.replace("/bin/out/",f"/natives/{abi}/")
            if hashlib.sha256(z.read(entry)).hexdigest()!=expected:
                raise ValueError("LWJGL packaging changed "+entry)
    with Path(sys.argv[1]).with_name("native.csv").open() as report:
        groups={"jre21/":0,"assets/app_runtime/lwjgl/":0,"lib/"+abi+"/libOSMesa_8.so":0}
        for row in csv.DictReader(report):
            for prefix in groups:
                if row["path"].startswith(prefix):
                    if row["PT_LOAD_16K"] != "True":
                        raise ValueError("4K-only native file in rebuilt group "+row["path"])
                    groups[prefix]+=1
        if list(groups.values()) != [32,17,1]:
            raise ValueError("Unexpected native closure: "+str(groups))
        print("Verified PT_LOAD for rebuilt groups only",groups)
