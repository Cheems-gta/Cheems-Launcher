"""Build Gitee release volumes from a previously verified Cheems APK."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import tempfile

VOLUME = 80 * 1024 * 1024
REPOSITORY = "Cheemsvery/cheems-updates"


def prepare(manifest, apk, output):
    fields = ("code", "version", "size", "sha256")
    data = {k: manifest[k] for k in fields}
    version = data["version"]
    if not re.fullmatch(r"cheems\.[0-9]{1,6}(?:\.[0-9]{1,4})?", version):
        raise ValueError("Unsupported version")
    if not 0 < data["size"] == apk.stat().st_size <= 1024**3:
        raise ValueError("Incorrect APK size")
    if type(data["code"]) is not int or data["code"] <= 0:
        raise ValueError("Invalid version code")
    if output.exists():
        raise FileExistsError(output)
    digest = hashlib.sha256()
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        stage = Path(tmp)
        with apk.open("rb") as src:
            for i in range(1, (data["size"] - 1) // VOLUME + 2):
                part = stage / f"Cheems-Launcher-{version}.apk.{i:03}"
                block = src.read(VOLUME)
                digest.update(block)
                part.write_bytes(block)
                if part.read_bytes() != block:
                    raise IOError("Volume mismatch")
            if src.read(1) or digest.hexdigest() != data["sha256"]:
                raise ValueError("APK SHA-256 mismatch")
        data["giteePartSize"] = VOLUME
        (stage / "android.json").write_text(json.dumps(data, indent=2) + "\n")
        output.mkdir()
        for source in sorted(stage.iterdir()):
            shutil.move(str(source), output / source.name)
    return data


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("apk", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    print(prepare(json.loads(args.manifest.read_text()), args.apk, args.output))
