"""Render a public, fixed-catalogue Worker from verified blocks.py output."""
import argparse
import json
from pathlib import Path
import re

base = Path(__file__).parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("files", type=Path, nargs="+")
parser.add_argument("--current", required=True)
parser.add_argument("--stage", help="enable temporary import only for this new version")
args = parser.parse_args()
catalogue = {}
for path in args.files:
    file = json.loads(path.read_text())
    version = file["version"]
    if not re.fullmatch(r"cheems\.[0-9]{1,6}(?:\.[0-9]{1,4})?", version) or version in catalogue:
        parser.error("Invalid or duplicate version")
    size = file["size"]
    if not (type(size) is int and 0 < size <= 1024**3 and type(file["code"]) is int and file["code"] > 0):
        parser.error("Invalid size or Android version code")
    if any(not re.fullmatch("[0-9a-f]{64}", sha) for sha in [file["sha256"], *file["blocks"]]):
        parser.error("Invalid digest")
    if len(file["blocks"]) != 1 + (size - 1) // (16 * 1024 * 1024):
        parser.error("Unexpected block count")
    catalogue[version] = {k: file[k] for k in ("code", "version", "size", "sha256")}
    if version == args.stage:
        catalogue[version]["blocks"] = file["blocks"]

if args.current not in catalogue or (args.stage is not None and
        (args.stage not in catalogue or args.stage == args.current)):
    parser.error("Specify an available production release and a distinct staged release")
js = (base / "worker.mjs").read_text()
js = js.replace("__RELEASES__", json.dumps(list(catalogue.values()), separators=(",", ":")))
js = js.replace("__CURRENT__", json.dumps(args.current))
if args.stage:
    js = js.replace("// STAGING_ONLY", (base / "seed.mjs.inc").read_text())
print(js, end="")
