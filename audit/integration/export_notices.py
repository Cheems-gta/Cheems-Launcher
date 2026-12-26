"""Extract redistribution notices and included third-party source archives for review."""
from pathlib import Path
from io import BytesIO
from sys import argv
from zipfile import ZipFile, ZIP_DEFLATED
from hashlib import sha256
import gzip
import re

def export(apk, output):
    with ZipFile(apk) as package, ZipFile(output, 'x', compression=ZIP_DEFLATED) as bundle:
        index = []
        def add(path, data):
            if path.startswith('/') or '..' in Path(path).parts:
                raise ValueError(path)
            bundle.writestr(path, data)
            index.append(sha256(data).hexdigest()+'  '+path)
        for name in package.namelist():
            if name.startswith('assets/notices/') or name.endswith('/LICENSE.txt'):
                add(name,package.read(name))
            if name.endswith('/NOTICES.Z'):
                add(name[:-2]+'.txt',gzip.decompress(package.read(name)))
            if name.startswith('assets/runtime/') and name.endswith('.zip'):
                with ZipFile(BytesIO(package.read(name))) as runtime:
                    for path in runtime.namelist():
                        if not path.endswith('/') and re.search('legal/|license|notice|copying|sources[.]|credits',path,re.I):
                            add(name[:-4]+'/'+path,runtime.read(path))
        bundle.writestr('SHA256SUMS','\n'.join(index)+'\n')
        print(len(index),'notice and source entries')
    with ZipFile(output) as result:
        assert result.testzip() is None

if __name__ == '__main__':
    export(*argv[1:])
