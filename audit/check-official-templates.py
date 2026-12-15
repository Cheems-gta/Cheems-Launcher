"""Exercise HMCL substitutions against the pinned official manifests with synthetic identities only."""

import hashlib, json, re, subprocess, tempfile
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

import sys
from urllib.parse import unquote

catalog = Path("cheems_ui/lib/catalog.dart").read_text()+Path("cheems_ui/lib/snapshot_pins.dart").read_text()
profiles = Path("host/java/GameProfiles.java").read_text()
enabled = set(re.findall(r'"([A-Za-z0-9][A-Za-z0-9._+ -]+)"', '\n'.join(
    line.split(' ->')[0] for line in profiles.splitlines() if 'case "' in line)))
src = [
    "package win.cheems.independent; import java.util.*; class OfficialArgs {"
]
pins = re.findall(
    r"(https://piston-meta.mojang.com/v1/packages/(\w{40})/([^/']+)[.]json)", catalog
)
assert len(pins) == len(set(p[2] for p in pins)) == 933

def read(pin):
    url, expected, encoded = pin
    version=unquote(encoded)
    assert re.fullmatch('[a-zA-Z0-9][a-zA-Z0-9._+ -]{0,100}',version) and '..' not in version
    data = (Path(sys.argv[1])/(version+'.json')).read_bytes() if len(sys.argv)>1 else subprocess.check_output(
        ["curl", "-fsSL", "--max-time", "30", "--retry", "2", url]
    )
    assert hashlib.sha1(data).hexdigest() == expected
    manifest = json.loads(data)
    assert manifest["id"] == version
    assert manifest["downloads"]["client"]["sha1"] and manifest["assetIndex"]["sha1"]
    return version, manifest

with ThreadPoolExecutor(max_workers=5) as pool:
    manifests = dict(pool.map(read, pins))
assert enabled <= manifests.keys() and len(enabled)==874,len(enabled)
print(len(manifests), "official manifests verified", flush=True)
indexes={}
checks=[]
for version, manifest in manifests.items():
    index=manifest['assetIndex']
    assert indexes.setdefault(index['id'],index['sha1'])==index['sha1'],version
    if version not in enabled:
        continue
    major = manifest.get("javaVersion",{}).get("majorVersion",8)
    assert major in (8,16,17,21,25)
    historical=manifest['assets'] in ('pre-1.6','legacy')
    if not historical: assert manifest["mainClass"] == "net.minecraft.client.main.Main"
    args=manifest.get('arguments',{}).get('game',manifest.get('minecraftArguments','').split())
    template = [arg for arg in args if isinstance(arg, str)]
    if manifest["mainClass"].endswith(".RubyDung"):
        template+=["--gameDir","${game_directory}"]
    if not historical:
        assert all(key in template for key in ('--accessToken','${auth_access_token}','${auth_uuid}'))
    checks.append('check%d();'%len(checks))
    src.append('static void '+checks[-1][:-1]+' {')
    fields = {arg[2:-1]: arg[2:-1] for arg in template if arg.startswith("${")}
    fields.update(
        {
            "version_name": version,
            "auth_player_name": "ExampleUser",
            "auth_access_token": "0",
            "clientid": "", "auth_session":"0",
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
    int directory=owned.indexOf("--gameDir");
    if (directory<0) directory=owned.indexOf("--workDir");
    assert directory>=0 && owned.get(directory+1).equals(fields.get("game_directory"));
    var local=LaunchArguments.resolve(args,fields,"local");
    assert !local.contains("--demo") && !local.contains("--disableMultiplayer") && local.contains("--disableChat");
    assert !local.contains("--xuid") && local.contains("ExampleUser");
    fields.put("auth_access_token","synthetic");
    fields.put("auth_xuid","00000");
    var online=LaunchArguments.resolve(args,fields,"online");
    assert !online.contains("--demo") && !online.contains("--disableMultiplayer") && (!args.contains("--xuid") || online.contains("00000"));
    System.out.println(fields.get("version_name")+" HMCL template expansion passed"); }}"""
    )
src.append("public static void main(String[] ignored) {"+''.join(checks)+"}}")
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
