"""Version-specific save evidence on a disposable 1.16.5 Lab device only."""
from pathlib import Path
import os

assert os.environ['GAME']=='1.16.5'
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
    level=gzip.decompress(subprocess.check_output(["adb","exec-out","cat",shlex.quote(levels[0])],timeout=20))
    assert level.startswith(b"\\x0a") and b"LevelName" in level and b"DataVersion" in level and b"Player" in level
    region=adb("find",shlex.quote(save+"/region"),"-name","'*.mca'","-size","+8192c").splitlines()
    players=adb("find",shlex.quote(save+"/playerdata"),"-name","'*.dat'","-size","+0c").splitlines()
    assert region and players and all(x.startswith(save+"/") for x in region+players)
    print("Verified persisted NBT",hashlib.sha256(level).hexdigest(),"regions",len(region),"players",len(players),flush=True)
    return levels[0]''')
local.write_text(src)
