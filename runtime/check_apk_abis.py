"""Verify actual APK ABI contents; not a device execution test."""
import hashlib
import sys
import zipfile

expected = {
    "arm64-v8a": "8d41ec401ee59f7722df60ed991f81ad146e130452804bfdd8a05d3436f7bbfe",
    "x86_64": "cb88723961f5f9ad63afa1f212eb199816c27cabfd7dc66567bde1d8fb69713b",
}
with zipfile.ZipFile(sys.argv[1]) as apk:
    names = set(apk.namelist())
    for abi, digest in expected.items():
        libs = sorted(n for n in names if n.startswith("lib/" + abi + "/") and n.endswith(".so"))
        assert "lib/" + abi + "/libflutter.so" in libs, (abi, "missing Flutter library")
        assert len(libs) > 2, (abi, "missing native runtime libraries")
        path = "assets/cheems-jre21/" + abi + ".tar.xz"
        with apk.open(path) as source:
            h = hashlib.sha256()
            for chunk in iter(lambda: source.read(1024 * 1024), b""):
                h.update(chunk)
        assert h.hexdigest() == digest, (abi, "Java archive mismatch")
        assert apk.read("assets/cheems-jre21/" + abi + ".sha256").decode() == digest
        print(abi, "APK library count", len(libs), "Java 21 archive SHA-256 verified")
