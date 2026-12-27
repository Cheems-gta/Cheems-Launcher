"""Compare with the original 39.25 digests. Only the two reviewed Forge edits are normalized."""
import hashlib
from pathlib import Path

root = Path(__file__).resolve().parents[2]
for line in Path(__file__).with_name("stable-update.sha256").read_text().splitlines():
    digest, path = line.split()
    data = (root/path).read_bytes()
    if path == "host/java/CheemsActivity.java":
        data = data.replace(b'entry==159 ? ModLibrary.forgeTweaker(version)',
                            b'entry==159 ? "net.minecraftforge.fml.common.launcher.FMLTweaker"')
        data = data.replace(b'''                if ("1.12.2".equals(version)) {
                    arguments.add("--tweakClass");
                    arguments.add("win.cheems.bootstrap.ForgeRegistryTweaker");
                }''', b'''                arguments.add("--tweakClass");
                arguments.add("win.cheems.bootstrap.ForgeRegistryTweaker");''')
    if hashlib.sha256(data).hexdigest() != digest:
        raise SystemExit("39.25 update baseline changed: "+path)
    print("Unchanged updater:",path)
