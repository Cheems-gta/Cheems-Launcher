from io import BytesIO
from sys import argv
from zipfile import ZipFile

with ZipFile(argv[1]) as apk:
    paths = apk.namelist()
    for abi in ("arm64-v8a", "x86_64"):
        assert f"lib/{abi}/libapp.so" in paths
        assert b"win.cheems/fcl" not in apk.read(f"lib/{abi}/libapp.so"), "FCL channel in compiled UI"
        with ZipFile(BytesIO(apk.read(f"assets/runtime/{abi}.zip"))) as runtime:
            for name in ("libcheemsprobe.so", "jre/lib/server/libjvm.so", "graphics/libglfw.so"):
                assert name in runtime.namelist(), name
    assert "assets/flutter_assets/assets/scenery/meadow.webp" in paths
    for name in paths:
        if name.startswith("classes") and name.endswith(".dex"):
            dex = apk.read(name)
            for namespace in (b"Lcom/tungsten/fcl/", b"Lcom/tungsten/fclcore/"):
                assert namespace not in dex, "FCL host classes in APK"
