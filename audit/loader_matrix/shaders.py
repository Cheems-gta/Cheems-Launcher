"""Collect public shader releases. No game version ranges or pack-to-engine inference.

Run this module directly to refresh the pinned recipes' metadata. A failed refresh
never overwrites the last snapshot. No mod code is executed or redistributed.
"""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit

PROJECTS = {
    "Iris": "YL57xq9U",
    "Oculus": "GchcoXML",
    "NeOculus": "ndV543Q3",
    "Angelica": "XN5jnYB4",
}
DEPENDENCIES = {
    "AANobbMI": "Sodium", "P7dR8mSH": "Fabric API", "4ZqxOvjD": "Rubidium",
    "sk9rgfiA": "Embeddium", "vTvnv7qp": "GTNH Lib", "ghjoiQAl": "UniMixins",
}
FOLDER = Path(__file__).resolve().parents[2] / "cheems_ui/assets/forge"
OPTIFINE = "https://optifine.net/downloads"
MODRINTH = "https://api.modrinth.com/v2"
# The launcher already pins these two project-specific names in shader_pins.dart.
OPTIFINE_NAMES = {"1.8.0": "1.8", "1.9.0": "1.9"}


def primary_jar(version):
    files = version["files"]
    # Some old releases have exactly one file but predate the primary marker.
    picks = files if len(files) == 1 else [f for f in files if f.get("primary")]
    if len(picks) != 1:
        return None
    f = picks[0]
    url = urlsplit(f["url"])
    if (url.scheme != "https" or url.netloc != "cdn.modrinth.com" or
            not url.path.startswith("/data/" + version["project_id"] + "/versions/") or
            not f["filename"].endswith(".jar") or
            "/" in f["filename"] or "\\" in f["filename"] or
            unquote(url.path.rsplit("/", 1)[-1]) != f["filename"].replace("%2B", "+") or
            type(f["size"]) is not int or not 0 < f["size"] <= 256 * 1024**2 or
            not re.fullmatch("[0-9a-f]{128}", f["hashes"]["sha512"])):
        return None
    return f


def versions(project, fetch):
    data = json.loads(fetch(f"{MODRINTH}/project/{project}/version"))
    if not isinstance(data, list):
        raise ValueError("Wrong project version response")
    for v in data:
        if (v["project_id"] == project and re.fullmatch("[a-zA-Z0-9]{8}", v["id"]) and
                v.get("status") == "listed" and v["version_type"] in ("release", "beta", "alpha") and
                isinstance(v["game_versions"], list) and isinstance(v["loaders"], list) and
                isinstance(v["dependencies"], list) and v["version_number"] and primary_jar(v)):
            yield v


def required(v):
    return [d for d in v["dependencies"] if d["dependency_type"] == "required"]


def dependencies(v):
    parts = []
    for d in required(v):
        pid, vid = d.get("project_id"), d.get("version_id")
        title = DEPENDENCIES.get(pid, pid) or d.get("file_name") or "待核对"
        parts.append(title + ("@" + vid if vid else ""))
    # The Modrinth dependencies array omits the required Embeddium dependency
    # for this file. Only apply its verified META-INF/neoforge.mods.toml here.
    if (v["project_id"] == PROJECTS["NeOculus"] and v["id"] == "ZMibIRkN" and
            primary_jar(v)["hashes"]["sha512"] ==
            "cbb4c580ad0ad43b8dfd22cfdbff8fbef8712e6503a9783eed3049b6a54966624a75568a60ecc8a3e2014ac3c4399f08cebc96cfcd9e03684b349ad4dc5cf181"):
        parts.extend(["NeoForge >=21.1.0", "Embeddium >=1.0.0"])
    return sorted(set(parts))


def modrinth_evidence(games, loader, fetch):
    by_platform = {}
    for v in versions(PROJECTS[loader], fetch):
        for game in games.intersection(v["game_versions"]):
            for platform in {"forge", "fabric", "neoforge", "quilt"}.intersection(v["loaders"]):
                by_platform.setdefault((game, platform), []).append(v)
    result = {}
    for (game, platform), candidates in sorted(by_platform.items()):
        # Report a stable sample per declared platform before any prerelease.
        v = max(candidates, key=lambda x: (
            {"release": 2, "beta": 1, "alpha": 0}[x["version_type"]], x["date_published"], x["id"]))
        note = f'Modrinth {v["version_type"]} · {v["id"]}，仅确认发行，依赖仍须按具体文件核对'
        if v["id"] == "rR8ZrdCw" and game in ("1.19", "1.19.1"):
            note += "。指定的 Rubidium 6YKudvQ5 仅声明 1.19.2，此文件不自动安装"
        result.setdefault((game, loader), []).append({
            "release": v["version_number"], "source": MODRINTH + "/version/" + v["id"],
            "platform": platform, "dependencies": dependencies(v), "note": note,
        })
    return result


def optifine_evidence(games, fetch):
    page = fetch(OPTIFINE).decode()
    files = {}
    for name, game in re.findall(
            r"""href=['"]changelog\?f=(OptiFine_([0-9.]+)_HD_U_[A-Z][0-9]+\.jar)['"]""", page):
        mc = OPTIFINE_NAMES.get(game, game)
        if mc in games:
            files.setdefault(mc, (game, name))

    def inspect(row):
        mc, (game, name) = row
        source = "https://optifine.net/changelog?f=" + name
        try:
            log = fetch(source).decode().replace("\r", "")
        except (ValueError, OSError):
            return
        heading = name[:-4].replace("OptiFine_", "OptiFine ")
        if not log.startswith(heading + "\n"):
            return
        # Several changelogs also list entries for *different* MC releases.
        for tag, section in re.findall(r"(?sm)^OptiFine (\S+)\n(.*?)(?=^OptiFine |\Z)", log):
            if not tag.startswith(game + "_HD_U_"):
                continue
            if re.search(r"(?i)not (?:working|supported)[^\n]*\bshaders\b", section):
                return
            if re.search(r"(?i)\bshaders\b|\bshader ?packs?\b|\bshader (?:options?|shadows?)\b", section):
                return (mc, "OptiFine"), [{
                    "release": name, "source": source, "platform": "optifine", "dependencies": [],
                    "note": f"官网下载页和同版更新记录 {tag} 有光影条目。仅用户自行导入，未推断 Forge 兼容性",
                }]

    with ThreadPoolExecutor(max_workers=3) as pool:
        return dict(pair for pair in pool.map(inspect, sorted(files.items())) if pair)


# Only the author's first post. The forum contains unrelated user replies,
# advertising redirects, installer links and version ranges. Do not follow any.
KARYONIX = ("https://www.minecraftforum.net/forums/mapping-and-modding-java-edition/"
            "minecraft-mods/1286604-shaders-mod-updated-by-karyonix")


def shadersmod_evidence(games, fetch):
    html = fetch(KARYONIX).decode()
    post = html.partition('data-index="1"')[2].partition('data-index="2"')[0]
    header, body_marker, body = post.partition('id="forum-post-body-1"')
    if (not body_marker or 'data-author-id="7736116"' not in header or
            'data-id="25214091"' not in header or 'href="/members/karyonix"' not in header):
        return {}
    lines = re.sub(r"<[^>]+>", "", body.partition("<blockquote")[0]).splitlines()
    heading = re.compile(
        r"^-? *(?:GLSL )?Shaders ?Mod (?:\(updated by karyonix\) )?"
        r"v(\d+\.\d+\.\d+(?: beta\d+)?)"
        r"( Non-Forge Edition| Forge Edition)?( Installer)? for Minecraft "
        r"(\d+\.\d+(?:\.\d+)?)( installer)? \((?:updated )?\d{4}-\d{2}-\d{2}\)",
        re.IGNORECASE)
    result = {}
    for line in lines:
        item = heading.match(line.strip())
        if not item:
            continue
        tag, edition, before, game, after = item.groups()
        key = (game, "ShadersMod")
        if game not in games or key in result:
            continue
        forge = (edition or "").strip().lower() == "forge edition"
        platform = "forge" if forge else ("installer" if before or after else "待核对")
        result[key] = [{
            "release": "v" + tag + (edition or ""), "source": KARYONIX,
            "platform": platform, "dependencies": ["Forge / FML"] if forge else [],
            "note": "karyonix 原帖的精确版本发行记录。历史下载、依赖与 Android 兼容性待核对",
        }]
    return result


def collect(rows, fetch):
    results = {}
    for loader in [*PROJECTS, "OptiFine", "ShadersMod"]:
        games = {row["mc"] for row in rows if row["loader"] == loader}
        if not games:
            continue
        try:
            if loader == "ShadersMod":
                results.update(shadersmod_evidence(games, fetch))
            elif loader == "OptiFine":
                results.update(optifine_evidence(games, fetch))
            else:
                results.update(modrinth_evidence(games, loader, fetch))
        except (ValueError, KeyError, TypeError, OSError):
            # Invalid or missing publisher data never promotes a candidate.
            continue
    return results


def recipe_snapshot(recipes, fetch):
    """Bind each pre-vetted recipe file to its current publisher metadata."""
    wanted = {f["id"]: f["project_id"] for recipe in recipes.values() for f in recipe}
    known = set(PROJECTS.values()) | set(DEPENDENCIES)
    if not set(wanted.values()) <= known:
        raise ValueError("Unknown shader recipe project")
    snapshot = {}
    for project in sorted(set(wanted.values())):
        for version in versions(project, fetch):
            vid = version["id"]
            if wanted.get(vid) != project:
                continue
            file = primary_jar(version)
            snapshot[vid] = {
                "project_id": project,
                "game_versions": sorted(version["game_versions"]),
                "loaders": sorted(version["loaders"]),
                "sha512": file["hashes"]["sha512"],
                "dependencies": [
                    {k: d.get(k) for k in ("project_id", "version_id", "dependency_type")}
                    for d in version["dependencies"]
                    if d["dependency_type"] in ("required", "incompatible")
                ],
            }
            for recipe in recipes.values():
                for pin in recipe:
                    if pin["id"] != vid:
                        continue
                    if (pin["project_id"] != project or
                            any(file[k] != pin["file"][k] for k in ("filename", "url", "size")) or
                            file["hashes"]["sha512"] != pin["file"]["hashes"]["sha512"]):
                        raise ValueError(f"Publisher file changed for {vid}, inspect before updating")
    if missing := wanted.keys() - snapshot.keys():
        raise ValueError(f"Missing pinned releases: {sorted(missing)}")
    return snapshot


if __name__ == "__main__":
    import argparse
    from upstream import fetch
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if bundled metadata is stale")
    args = parser.parse_args()
    recipes = json.loads((FOLDER / "shaders.json").read_text())
    data = recipe_snapshot(recipes, fetch)
    path = FOLDER / "shader-metadata.json"
    if args.check:
        if data != json.loads(path.read_text()):
            parser.error("Publisher metadata changed")
    else:
        with path.with_suffix(".tmp").open("w") as out:
            print("{", file=out)
            print(",\n".join(f' "{k}": {json.dumps(data[k], separators=(",", ":"))}'
                              for k in sorted(data)), file=out)
            print("}", file=out)
        path.with_suffix(".tmp").replace(path)
    print(f"Validated {len(data)} exact Modrinth files in {len(recipes)} shader recipes")
