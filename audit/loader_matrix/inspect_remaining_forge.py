"""Read client metadata of the 35 pending Forge installers, without loading code."""
import hashlib
import io
import json
from pathlib import Path
import re
import sys
from zipfile import ZipFile

from forge_inspect import profile, read
from test_delta_3925 import read as snapshot


def inspect(game, record, cache=None):
    url = record['url']
    if not url.startswith('https://maven.minecraftforge.net/net/minecraftforge/forge/'+game+'-'):
        raise ValueError(url)
    raw = (cache/(game+'.jar')).read_bytes() if cache else read(url, 24*1024**2)
    if len(raw)!=record['bytes'] or hashlib.sha1(raw).hexdigest()!=record['sha1']:
        raise ValueError('Unexpected installer '+game)
    with ZipFile(io.BytesIO(raw)) as jar:
        info = profile(jar,'install_profile.json')
        launch = profile(jar,'version.json') if 'version.json' in jar.namelist() else info['versionInfo']
        target = info.get('minecraft') or info.get('install',{}).get('minecraft')
        if game!=target or game!=launch.get('inheritsFrom',game) or launch['mainClass']!=record['main']:
            raise ValueError('Wrong client '+game)
        result = dict(installerSha256=hashlib.sha256(raw).hexdigest(),main=record['main'],
                      libraries=[lib['name'] for lib in launch['libraries']])
        if 'install' in info:
            name = info['install']['filePath']
            if not name.endswith('.jar') or jar.getinfo(name).file_size>32*1024**2:
                raise ValueError(name)
            client = jar.read(name)
            with ZipFile(io.BytesIO(client)) as archive:
                if not any(s.endswith('.class') for s in archive.namelist()):
                    raise ValueError('Missing class files')
            tweak, = re.findall(r'--tweakClass\s+(\S+)',launch['minecraftArguments'])
            result.update(tweak=tweak,embedded=name,embeddedSha256=hashlib.sha256(client).hexdigest())
        else:
            args = launch['arguments']['game']
            if '--fml.mcVersion' in args and args[args.index('--fml.mcVersion')+1]!=game:
                raise ValueError('Wrong launch arguments')
            processors = [p['jar'] for p in info['processors'] if 'client' in p.get('sides',['client'])]
            checksum = info['data']['PATCHED_SHA']['client'].strip("'")
            if not processors or not re.fullmatch('[a-f0-9]{40}',checksum):
                raise ValueError('No client processor or unexpected hash '+game)
            result.update(launchTarget=args[args.index('--launchTarget')+1],
                          clientProcessors=processors,expectedClientSha1=checksum)
    return result


if __name__=='__main__':
    routes = snapshot('inventory-39.25')
    cache = Path(sys.argv[1]) if len(sys.argv)>1 else None
    plans = {g:inspect(g,r,cache) for g,r in snapshot('forge-39.25').items()
             if r['stage']=='matched' and not routes[g+'/Forge']['routes']}
    print(json.dumps(plans,indent=2))
