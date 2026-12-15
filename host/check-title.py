"""Reject blank output even when the game handled a blind tap on Quit."""
from pathlib import Path
import subprocess
import sys
path = Path('evidence') / sys.argv[1] / 'title.png'
if not path.is_file() or not path.stat().st_size:
    raise SystemExit('Missing menu screenshot')
raw = subprocess.check_output(['convert', str(path), '-resize','320x180!', '-depth','8','rgb:-'])
assert len(raw) == 320*180*3
def face(x,y):
    i=3*(y*320+x)
    rgb=raw[i:i+3]
    return 58 < min(rgb) < 167 and max(rgb)-min(rgb) <= 18
rows = [y for y in range(68,162) if sum(face(x,y) for x in (94,100,108,119,128,189,198,213,220,223)) >= 6]
print('Visible menu button stripe rows',sys.argv[1],len(rows))
if len(rows)<10:
    raise SystemExit('Menu not verified: inspect screenshot')
