"""Version-specific save evidence on a disposable 1.16.5 or 1.17 Lab device only."""
from pathlib import Path
import os

assert os.environ['GAME'] in ('1.16.5','1.17')
local=Path('device/host/local-singleplayer.py')
src=local.read_text()
old='    wait_for(pid,"All dimensions are saved",120)'
assert src.count(old)==1
# 1.16.5 may log only "Stopping server". Require a valid persisted level,
# player data and written region after the existing clean-return assertion.
src=src.replace(old,'    wait_for(pid,"Stopping server",120)')
old='    ui["quit_game"](parent,n)\n    return levels[0]'
assert src.count(old)==1
src=src.replace(old,'''    ui["quit_game"](parent,n)
    import gzip,hashlib
    assert pkg=="win.cheems.launcher.lab"
    save=levels[0].rsplit("/",1)[0]
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)/"world"
        # adb pull uses the sync protocol. No shell-escaped arguments or
        # error text mixed with the gzip stream for names containing spaces.
        subprocess.run(["adb","pull",save,str(folder)],check=True,timeout=120)
        level=gzip.decompress((folder/"level.dat").read_bytes())
        assert level.startswith(b"\\x0a") and b"LevelName" in level and b"DataVersion" in level and b"Player" in level
        region=[p for p in (folder/"region").glob("*.mca") if p.stat().st_size>8192]
        players=[p for p in (folder/"playerdata").glob("*.dat") if p.stat().st_size>0]
        assert region and players
    print("Verified persisted NBT",hashlib.sha256(level).hexdigest(),"regions",len(region),"players",len(players),flush=True)
    return levels[0]''')
local.write_text(src)
