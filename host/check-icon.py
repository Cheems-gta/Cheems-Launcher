"""Check the *resolved* launcher resource, even when AAPT shortens its path."""
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET
import zipfile

apk, badging = sys.argv[1:]
source = ET.parse("host/cheems_mark.xml").getroot()
paths = source.findall("path")
assert len(paths) == 3
android = "{http://schemas.android.com/apk/res/android}"
icon = re.search(r"^application: .* icon='([^']+)'", Path(badging).read_text(), re.M)[1]
assert icon.endswith(".xml")
with zipfile.ZipFile(apk) as archive:
    vector = archive.read(icon)
    for path in paths:
        geometry = path.get(android + "pathData")
        assert any(geometry.encode(enc) in vector for enc in ("utf-8", "utf-16le"))
        rgb = path.get(android + "fillColor")[1:]
        assert bytes.fromhex("ff" + rgb)[::-1] in vector
print("Cheems mountain vector verified in", icon)
