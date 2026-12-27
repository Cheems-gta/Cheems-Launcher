"""Run the production Java import path inside a fresh throwaway folder."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
import tempfile

from forge_inspect import read
from shaders import FOLDER

ROOT = Path(__file__).resolve().parents[2]
JAR = Path(sys.argv[1]).resolve()
if hashlib.sha256(JAR.read_bytes()).hexdigest() != 'dfb7bae2f404cfe0b72b4d23944698cb716b7665171812a0a4d0f5926c0fac79':
    raise ValueError('Expected the pinned test org.json JAR from loader-review.yml')
pins = json.loads((FOLDER/'shaders.json').read_text())
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(['javac', '-cp', JAR, '-d', tmp, 'audit/OculusImportProbe.java',
                    *['host/java/'+name+'.java' for name in (
                        'ModLibrary','ModIdentityCheck','FabricImportCheck','GameProfiles',
                        'QuiltProfiles25','VerifiedLegacy','OrnithePins','SnapshotFabric','ShaderPacks','DocumentArchive')]],
                   cwd=ROOT,check=True)
    for game in ('1.16.5','1.18.2'):
        folder = Path(tmp)/game/'mod-cache'
        folder.mkdir(parents=True)
        names = []
        for item in pins[game+'-forge']:
            f = item['file']
            if not f['url'].startswith('https://cdn.modrinth.com/') or Path(f['filename']).name != f['filename']:
                raise ValueError('Invalid pin')
            data = read(f['url'], 16 * 1024**2)
            if len(data) != f['size'] or hashlib.sha512(data).hexdigest() != f['hashes']['sha512']:
                raise ValueError('Checksum mismatch')
            (folder/f['filename']).write_bytes(data)
            names.append(f['filename'])
        subprocess.run(['java', '-cp', tmp+':'+str(JAR),'win.cheems.independent.OculusImportProbe',
                        game, folder.parent, *names],check=True)
