"""Add only Fabric Loader to a disposable 1.21.1 fixture. No player data."""
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys

root = Path(sys.argv[1])
def download(url):
    return subprocess.check_output(["curl", "--fail", "--silent", "--show-error",
                                    "--retry", "3", "--max-time", "90", url])

profile = json.loads(download("https://meta.fabricmc.net/v2/versions/loader/1.21.1/0.16.14/profile/json"))
assert profile["inheritsFrom"] == "1.21.1"
assert profile["mainClass"] == "net.fabricmc.loader.impl.launch.knot.KnotClient"
pinned = {
    "net.fabricmc:intermediary:1.21.1": "6059157dfb4a536ec151697004f74f6004b7d346b289c2f89849e0e585aa36fa",
    "net.fabricmc:fabric-loader:0.16.14": "9ed7b7f4197153ad97d71b4b9cd9148989e8f0c600934b035ce45f3ef003efc0",
}
for lib in profile["libraries"]:
    group, name, version = lib["name"].split(":")
    assert lib["url"] == "https://maven.fabricmc.net/"
    assert all(s and ".." not in s and "/" not in s for s in (group, name, version))
    path = f"{group.replace('.', '/')}/{name}/{version}/{name}-{version}.jar"
    data = download(lib["url"] + path)
    assert sha256(data).hexdigest() == pinned.get(lib["name"], lib.get("sha256"))
    destination = root / "libraries" / path
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(data)
# Flatten into the single test instance so the launcher cannot select vanilla by accident.
file = root / "versions/1.21.1/1.21.1.json"
version = json.loads(file.read_text())
version["mainClass"] = profile["mainClass"]
version["libraries"] = profile["libraries"] + version["libraries"]
for kind, args in profile["arguments"].items():
    version["arguments"][kind].extend(args)
file.write_text(json.dumps(version))
