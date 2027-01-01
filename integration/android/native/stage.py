"""Stage one verified Android ABI in a disposable copy of the FCL source."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "audit/coretest"))
from native import inspect

def exported(so):
    data = subprocess.check_output(["readelf", "-W", "--dyn-syms", so], text=True)
    return {fields[7].split("@")[0] for fields in map(str.split, data.splitlines())
            if len(fields) >= 8 and fields[4] in ("GLOBAL", "WEAK") and fields[6] != "UND"}

def check(so, abi, temp):
    with so.open("rb") as stream:
        header = stream.read(20)
        stream.seek(0)
        if (header[:6] != b"\x7fELF\x02\x01" or
                int.from_bytes(header[18:20], "little") != {"arm64-v8a":183, "x86_64":62}[abi] or
                not inspect(so.name, stream, temp)[2]):
            raise ValueError(f"Unexpected ABI or 16 KiB segment alignment: {so}")

def lwjgl(app, assets, abi, src, rev, temp, lock):
    path = app / f"libs/lwjgl-{rev}-natives-release.aar"
    prefix = f"assets/app_runtime/lwjgl/{rev}/natives/{abi}/"
    entries = {prefix+Path(p).name:src/p for p in lock if p.startswith(rev+"/bin/out/")}
    rebuilt = path.with_suffix(".new")
    with ZipFile(path) as old, ZipFile(rebuilt, "w") as new:
        if not entries or set(entries) != {n for n in old.namelist() if n.startswith(prefix) and n.endswith(".so")}:
            raise ValueError(f"Unexpected native module list: {rev}")
        for entry in old.infolist():
            data = old.read(entry)
            if entry.filename in entries:
                module = entries[entry.filename]
                previous = temp / "previous.so"
                previous.write_bytes(data)
                missing = exported(previous) - exported(module)
                # shaderc's implementation exports internal NDK C++ templates.
                required = {sym for sym in missing if module.name != "libshaderc.so"
                            or sym.startswith(("JNI_", "Java_", "FT_", "shaderc_", "spv"))}
                if required:
                    raise ValueError(f"{module}: missing {sorted(required)[:5]}")
                print(rev, module.name, "changed internal symbols", len(missing))
                data = module.read_bytes()
            new.writestr(entry, data)
    rebuilt.replace(path)
    (assets/f"app_runtime/lwjgl/{rev}/version").write_text("1798800000006")
    shutil.copyfile(src/rev/"LICENSE.md", assets/f"licenses/cheems-native/lwjgl-{rev}.md")

def java(main, abi, src, archive, temp):
    arch = {"arm64-v8a":"arm64", "x86_64":"x86_64"}[abi]
    target = main/"jreAssets/app_runtime/java/jre21"
    common, native = temp/"common", temp/"bin"
    (native/"lib").mkdir(parents=True)
    with tarfile.open(archive) as tar:
        tar.extractall(common, filter="data")
    shutil.copyfile(src/"ft/libfreetype.so", common/"lib/libfreetype.so")
    for name in ("bin", "lib/jexec", "lib/server", "release"):
        (common/name).rename(native/name)
    for lib in (common/"lib").glob("*.so"):
        lib.rename(native/"lib"/lib.name)
    if list(common.rglob("*.so")) or not (common/"lib/modules").is_file():
        raise ValueError("Unexpected JRE layout")
    for name in ("lib/server/libjvm.so", "lib/libjli.so", "lib/libjava.so"):
        if not (native/name).is_file():
            raise ValueError(name)
    for lib in native.rglob("*.so"):
        check(lib, abi, temp)
    for folder, name in [(native, "bin-"+arch), (common, "universal")]:
        subprocess.run(["tar","-cJf", target/(name+".tar.xz"), "-C",folder,"."],
                       env={**os.environ, "XZ_OPT":"-4 -T2"},check=True)
    (target/"version").write_text("14")

def stage(root, abi, src):
    lock = {}
    for line in (HERE/(abi+".sha256")).read_text().splitlines():
        expected, name = line.split()
        module = src/name
        if hashlib.sha256(module.read_bytes()).hexdigest() != expected:
            raise ValueError("Digest mismatch: "+name)
        lock[name] = expected
    app = root/"FCL"
    main = app/"src/main"
    assets = main/"assets"
    with tempfile.TemporaryDirectory() as directory:
        temp = Path(directory)
        for name in lock:
            if name.endswith(".so"):
                check(src/name, abi, temp)
        shutil.copytree(HERE/"licenses", assets/"licenses/cheems-native")
        dest = assets/"licenses/cheems-mesa"
        dest.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(HERE.parents[2]/"runtime/licenses/mesa-23.0.4.rst", dest/"mesa-23.0.4.rst")
        mesa = "mesa/libOSMesa_8.so"
        (dest/"source.txt").write_text("https://github.com/PojavLauncherTeam/qc-mesa-2304/tree/"
            "d1328db543513e69c001562c051cd1856f29170c\n"+lock[mesa]+"\n")
        shutil.copyfile(src/mesa, main/"jniLibs"/abi/"libOSMesa_8.so")
        for rev in ("3.3.3", "3.4.1"):
            lwjgl(app, assets, abi, src, rev, temp, lock)
        archive, = [src/key for key in lock if key.startswith("jdk/")]
        java(main, abi, src, archive, temp)

if __name__ == "__main__":
    stage(Path(sys.argv[1]).resolve(), sys.argv[2], Path(sys.argv[3]).resolve())
