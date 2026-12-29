"""Recheck the downloaded Lab evidence folder. Pass its path as the only argument."""
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image


def digest(file):
    with file.open('rb') as src:
        return hashlib.file_digest(src, 'sha256').hexdigest()


def verify(folder):
    records = json.loads((folder/'android-lab.json').read_text())
    logs = (folder/'lab-log.txt').read_text().split('https://github.com/Cheems-gta/Cheems-Launcher/actions/runs/')[1:]
    assert len(records) == len(logs) == len({r['job'] for r in records})
    images = set()
    for rec, log in zip(records, logs):
        assert log.startswith(f"{rec['run']}/job/{rec['job']}\n")
        assert rec['apkSha256']+'  output/' in log
        prefix = rec['screenPrefix']
        for file in folder.glob(prefix+'*.png'):
            assert digest(file) == rec['screenshots'][file.name[len(prefix):]], file.name
            images.add(file.name)
        if rec['started']:
            assert rec['installed'] and 'Runtime loader log verified' in log
            assert prefix+'title.png' in images
        if rec['world']:
            assert rec['joinLogged'] and 'Builder joined the game' in log
            assert prefix+'joined-1.png' in images
        if rec['pixels']:
            with Image.open(folder/(prefix+'joined-1.png')) as frame:
                assert frame.size == (1280, 720)
                rgb = frame.convert('RGB')
                assert rec['pixels'] == [list(rgb.getpixel((x, 360))) for x in (304, 336)]
        if rec['effect']:
            assert rec['world'] and 'CheemsTest.zip' in log
            assert 'Shader check world entered, shader final pass confirmed' in log
            left, right = rec['pixels']
            assert min(left[0], left[2], right[1], right[2]) > 220 and max(left[1], right[0]) < 40
        if rec['saved']:
            assert 'Saved ordinary world' in log and prefix+'saved-1.png' in images
    assert images == {p.name for p in folder.glob('*.png')}
    for apk in folder.glob('Cheems-Lab-*.apk'):
        assert digest(apk) == records[-1]['apkSha256']
    print('Verified', len(records), 'job records and', len(images), 'screenshots')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('Run without Python -O to enable assertions')
    verify(Path(sys.argv[1]))
