"""Inspect PT_LOAD and DT_NEEDED without dlopen. Not a device test."""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile
import argparse
import csv
import re
import subprocess
import sys
import tarfile

def inspect(name, source, work):
    temp = work / "module.so"
    temp.write_bytes(source.read())
    meta = subprocess.check_output(["readelf", "-W", "-l", "-d", str(temp)],
                                   env={"LC_ALL":"C"}, text=True)
    loads = [line.split() for line in meta.splitlines() if line.strip().startswith("LOAD ")]
    if not loads:
        raise ValueError("Missing ELF segments: "+name)
    def aligned(page):
        return all(int(x[-1], 0) >= page and (int(x[1],0)-int(x[2],0)) % page == 0 for x in loads)
    return (name, aligned(4096), aligned(16384),
            re.findall(r"\(NEEDED\).*?\[([^\]]+)\]", meta))

def report(archive, abi):
    arch = {"arm64-v8a":"arm64", "x86_64":"x86_64"}[abi]
    report = csv.writer(sys.stdout, lineterminator='\n')
    report.writerow(("path", "PT_LOAD_4K", "PT_LOAD_16K", "needed", "not_in_app_or_same_jre"))
    with TemporaryDirectory() as tmp, ZipFile(archive) as apk:
        work = Path(tmp)
        groups = {"app":[]}
        for name in sorted(apk.namelist()):
            if name.startswith(f"lib/{abi}/") and name.endswith(".so"):
                with apk.open(name) as f:
                    groups["app"].append(inspect(name, f, work))
            if name.startswith("assets/app_runtime/") and name.endswith(".so"):
                if "/natives/"+abi+"/" not in name:
                    raise ValueError("Unexpected runtime ABI: "+name)
                # Do not satisfy a library with another revision's dependency.
                group=name.split("/natives/")[0]
                with apk.open(name) as f:
                    groups.setdefault(group,[]).append(inspect(name,f,work))
        for jre in [8,17,21,25]:
            path = f"assets/app_runtime/java/jre{jre}/bin-{arch}.tar.xz"
            members = groups[f"jre{jre}"] = []
            with apk.open(path) as src, tarfile.open(fileobj=src,mode="r|xz") as tar:
                for m in tar:
                    if m.isfile() and m.name.endswith(".so"):
                        with tar.extractfile(m) as f:
                            members.append(inspect(f"jre{jre}/{Path(m.name)}", f, work))
        for group, rows in groups.items():
            if not rows:
                raise ValueError("Missing libraries: "+group)
            bundled = {Path(row[0]).name for row in groups["app"]+rows}
            for name, four, sixteen, needed in rows:
                report.writerow((name, four, sixteen, " ".join(needed),
                                 " ".join(sorted(set(needed)-bundled))))
if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk")
    parser.add_argument("abi",choices=["arm64-v8a","x86_64"])
    args = parser.parse_args()
    report(args.apk, args.abi)
