"""Exercise HMCL substitutions against the pinned official manifests with synthetic identities only."""

import hashlib, json, re, subprocess, tempfile
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

catalog = Path("cheems_ui/lib/catalog.dart").read_text()
src = [
    "package win.cheems.independent; import java.util.*; class OfficialArgs { public static void main(String[] ignored) {"
]
pins = re.findall(
    r"(https://piston-meta.mojang.com/v1/packages/(\w{40})/([\d.]+).json)", catalog
)
assert len(pins) == len(set(p[2] for p in pins)) == 104

def read(pin):
    url, expected, version = pin
    data = subprocess.check_output(
        ["curl", "-fsSL", "--max-time", "20", "--retry", "1", url]
    )
    assert hashlib.sha1(data).hexdigest() == expected
    manifest = json.loads(data)
    assert manifest["id"] == version and manifest["type"] == "release"
    assert manifest["downloads"]["client"]["sha1"] and manifest["assetIndex"]["sha1"]
    return version, manifest

with ThreadPoolExecutor(max_workers=5) as pool:
    manifests = dict(pool.map(read, pins))
print(len(manifests), "official release manifests verified", flush=True)
for version, manifest in manifests.items():
    # File-only profiles must not pass through the modern argument resolver.
    if not re.fullmatch(r"1[.](1[3-9]|20|21)([.][0-9]+)?|26[.]1([.][12])?",version):
        continue
    major = manifest["javaVersion"]["majorVersion"]
    assert major in (8,16,17,21,25)
    assert (major==25) == version.startswith("26.")
    assert manifest["mainClass"] == "net.minecraft.client.main.Main"
    template = [arg for arg in manifest["arguments"]["game"] if isinstance(arg, str)]
    fields = {arg[2:-1]: arg[2:-1] for arg in template if arg.startswith("${")}
    fields.update(
        {
            "version_name": version,
            "auth_player_name": "ExampleUser",
            "auth_access_token": "0",
            "clientid": "",
            "game_directory": "/test/instances/" + version,
        }
    )
    fields.pop("auth_xuid", None)
    src.append("{ var fields=new HashMap<String,String>();")
    src.extend(
        "fields.put(" + json.dumps(k) + "," + json.dumps(v) + ");"
        for k, v in fields.items()
    )
    src.append("var args=List.of(" + ",".join(map(json.dumps, template)) + ");")
    src.append(
        """var trial=LaunchArguments.resolve(args,fields,"trial");
    assert trial.contains("--demo") && !trial.contains("--xuid") && trial.contains("--disableMultiplayer");
    var owned=LaunchArguments.resolve(args,fields,"owned");
    assert !owned.contains("--demo") && !owned.contains("--disableMultiplayer") && owned.contains("--disableChat");
    assert owned.get(owned.indexOf("--gameDir")+1).equals(fields.get("game_directory"));
    var local=LaunchArguments.resolve(args,fields,"local");
    assert !local.contains("--demo") && !local.contains("--disableMultiplayer") && local.contains("--disableChat");
    assert !local.contains("--xuid") && local.contains("ExampleUser");
    fields.put("auth_access_token","synthetic");
    fields.put("auth_xuid","00000");
    var online=LaunchArguments.resolve(args,fields,"online");
    assert !online.contains("--demo") && !online.contains("--disableMultiplayer") && (!args.contains("--xuid") || online.contains("00000"));
    System.out.println(fields.get("version_name")+" verified templates passed for local, trial, cached and online flag sets"); }"""
    )
assert len([s for s in src if s.startswith("{ var")]) == 49
src.append("}}")
workspace = tempfile.TemporaryDirectory()
root = Path(workspace.name)
(root / "OfficialArgs.java").write_text("\n".join(src))
subprocess.run(
    [
        "java", "-m", "jdk.compiler/com.sun.tools.javac.Main",
        "-encoding",
        "UTF-8",
        "-d",
        str(root),
        *map(str, Path("host/hmcl").glob("*.java")),
        "host/java/LaunchArguments.java",
        str(root / "OfficialArgs.java"),
    ],
    check=True,
)
subprocess.run(
    ["java", "-ea", "-cp", str(root), "win.cheems.independent.OfficialArgs"], check=True
)
workspace.cleanup()
