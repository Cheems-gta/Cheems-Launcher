"""Prepare verified portable Java files for the account-free startup check."""
import concurrent.futures
import hashlib
import json
import pathlib
import re
import sys
import urllib.request

META_HASH = "c3450e3aea95635510c29b470bb2b720023876e5"
META_URL = f"https://piston-meta.mojang.com/v1/packages/{META_HASH}/1.21.1.json"


def get(url, sha1, size=None):
    with urllib.request.urlopen(url, timeout=30) as response:
        data = response.read()
    if hashlib.sha1(data).hexdigest() != sha1 or (size is not None and len(data) != size):
        raise ValueError("Official file hash or length mismatch")
    return data


def allowed(library):
    if ":natives-" in library["name"]:
        return False
    rules = library.get("rules")
    if rules is None:
        return True
    enabled = False
    for rule in rules:
        os = rule.get("os", {})
        if os.get("name", "linux") != "linux" or os.get("arch", "x86_64") != "x86_64" or "version" in os:
            continue
        if any(rule.get("features", {}).values()):
            continue
        enabled = rule["action"] == "allow"
    return enabled


def store(artifact):
    path = artifact["path"]
    if not re.fullmatch(r"[A-Za-z0-9._+/-]+", path) or path.startswith("/") or ".." in path.split("/"):
        raise ValueError("Invalid library path")
    if not artifact["url"].startswith("https://libraries.minecraft.net/"):
        raise ValueError("Unexpected Mojang library host")
    target = directory / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(get(artifact["url"], artifact["sha1"], artifact["size"]))


directory = pathlib.Path(sys.argv[1]) / "libraries"
version = json.loads(get(META_URL, META_HASH))
artifacts = [lib["downloads"]["artifact"] for lib in version["libraries"]
             if allowed(lib) and "artifact" in lib["downloads"]]
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as workers:
    list(workers.map(store, artifacts))
print(f"Verified {len(artifacts)} official portable libraries")
