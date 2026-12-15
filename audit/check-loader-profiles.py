"""Compare each pinned loader classpath to upstream and verify JAR content, without running it."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import subprocess


def get(url):
    return subprocess.check_output(["curl", "--proto", "=https", "-fSs", "--max-time", "45", "--retry", "2", url])


def maven_path(coordinate):
    group, artifact, version = coordinate.split(":")
    return f"{group.replace('.', '/')}/{artifact}/{version}/{artifact}-{version}.jar"


def compare(key):
    loader, version = key
    fabric = loader == "fabric"
    base = "https://meta.fabricmc.net/v2" if fabric else "https://meta.quiltmc.org/v3"
    modern = fabric and version in modern_games
    release = ("0.18.4" if modern else "0.16.14") if fabric else "0.28.1"
    profile = json.loads(get(f"{base}/versions/loader/{version}/{release}/profile/json"))
    assert profile["inheritsFrom"] == version
    assert profile["mainClass"] == ("net.fabricmc" if fabric else "org.quiltmc") + ".loader.impl.launch.knot.KnotClient"
    actual = {maven_path(lib["name"]) for lib in profile["libraries"]}
    group = "currentFabric" if modern else loader
    common = source.split("const " + group + "Libraries = <Library>[")[1].split("];")[0]
    expected = set(re.findall(r"'([^']+\.jar)'", common))
    expected.add(maven_path("net.fabricmc:intermediary:" + version))
    if not fabric:
        expected.add(maven_path("org.quiltmc:hashed:" + version))
    assert expected == actual, (key, expected ^ actual)
    assert expected <= pins.keys()
    return key


def verify(item):
    path, (size, digest) = item
    origin = "https://maven.quiltmc.org/repository/release/" if path.startswith("org/quiltmc/") else "https://maven.fabricmc.net/"
    data = get(origin + path)
    assert len(data) == size and hashlib.sha256(data).hexdigest() == digest, path
    return path


source = Path("cheems_ui/lib/fabric.dart").read_text()
pins = {p: (int(n), h) for p, n, h in re.findall(r"\('([^']+\.jar)', (\d+),\s*'([a-f0-9]{64})'\)", source)}
catalog = Path("cheems_ui/lib/catalog.dart").read_text()
modern_games = set(re.findall(r"'([0-9.]+)'", catalog.split("bool modernFabric(")[1].split(";")[0]))
games = sorted(set(re.findall(r"GameVersion\('([0-9.]+)', 'release'", catalog)))
assert len(games) == 104 and len(modern_games) == 6 and modern_games <= set(games)
assert len(pins) == 105
pairs = [(loader,game) for game in games for loader in ("fabric", "quilt")
         if maven_path("net.fabricmc:intermediary:"+game) in pins and
         (loader == "fabric" or maven_path("org.quiltmc:hashed:"+game) in pins)]
assert len(pairs) == 82
with ThreadPoolExecutor(max_workers=4) as pool:
    for pair in pool.map(compare, pairs):
        print(*pair, "upstream classpath matched", flush=True)
    print(len(list(pool.map(verify, pins.items()))), "verified loader and mapping JARs")
