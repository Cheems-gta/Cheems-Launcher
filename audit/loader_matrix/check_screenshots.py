"""Verify original Android screenshots, including evidence of failed runs."""
from pathlib import Path
import hashlib
import json
import sys
from zipfile import ZipFile


def check(path):
    with ZipFile(path) as archive:
        data = json.loads(archive.read('audit/loader_matrix/emulator-39.25.json'))
        expected = {}
        for record in [*data['results'].values(),*data['alternate'].values(),*data['history'],*data.get('rechecks',[])]:
            if 'screenshot' not in record:
                continue
            files = {record['screenshot']:record['screenshotSha256'],**record.get('additionalScreenshots',{})}
            for filename,digest in files.items():
                if Path(filename).name!=filename or not filename.endswith('.png'):
                    raise ValueError(filename)
                name = 'screenshots/'+filename
                if name in expected and digest!=expected[name]:
                    raise ValueError('Conflicting proofs for '+name)
                expected[name]=digest
        names = [n for n in archive.namelist() if n.startswith('screenshots/')]
        if not expected or sorted(names)!=sorted(expected):
            raise ValueError('Missing, extra or duplicate screenshot')
        for name,digest in expected.items():
            file = archive.read(name)
            if not file.startswith(b'\x89PNG\r\n\x1a\n') or hashlib.sha256(file).hexdigest()!=digest:
                raise ValueError('Screenshot mismatch '+name)
        print(len(expected),'screenshots match recorded SHA-256 values')


if __name__=='__main__':
    check(sys.argv[1])
