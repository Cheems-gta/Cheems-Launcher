"""Exercise HMCL substitutions against the pinned official manifests with synthetic identities only."""

import hashlib, json, re, subprocess, tempfile
from pathlib import Path

catalog = Path("cheems_ui/lib/catalog.dart").read_text()
src = [
    "package win.cheems.independent; import java.util.*; class OfficialArgs { public static void main(String[] ignored) {"
]
for url, expected, version in re.findall(
    r"(https://piston-meta.mojang.com/v1/packages/(\w{40})/([\d.]+).json)", catalog
):
    data = subprocess.check_output(
        ["curl", "-fsSL", "--max-time", "20", "--retry", "1", url]
    )
    assert hashlib.sha1(data).hexdigest() == expected
    manifest = json.loads(data)
    assert manifest["javaVersion"]["majorVersion"] in (17, 21)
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
    System.out.println(fields.get("version_name")+" Java 21 verified templates passed for local, trial, cached and online flag sets"); }"""
    )
assert len([s for s in src if s.startswith("{ var")]) == 24
src.append("}}")
workspace = tempfile.TemporaryDirectory()
root = Path(workspace.name)
(root / "OfficialArgs.java").write_text("\n".join(src))
subprocess.run(
    [
        "javac",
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
