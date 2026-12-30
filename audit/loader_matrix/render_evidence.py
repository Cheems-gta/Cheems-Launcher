"""Collect measurements on original Lab PNGs. No image synthesis, no auto-pass."""
from pathlib import Path
from hashlib import sha256
import json
import re
import sys
from PIL import Image


def sample(path):
    with Image.open(path) as frame:
        if frame.size != (1280,720):
            raise ValueError(path)
        rgb = frame.convert('RGB')
        a,b = [rgb.getpixel((x,360)) for x in (304,336)]
        # Fixed central band above the HUD, clear of the hand, crosshair,
        # colour bars and controls. Count textured patches, not sky colour.
        patches=0
        for y in range(392,584,32):
            for x in range(352,864,32):
                crop=rgb.crop((x,y,x+32,y+32))
                if max(high-low for low,high in crop.getextrema())>=20 and len(crop.getcolors(1024))>=6:
                    patches+=1
        return dict(samples=[a,b], marker=min(a[0],a[2],b[1],b[2])>220 and max(a[1],b[0])<40,
                    textured=patches, sha256=sha256(path.read_bytes()).hexdigest())


def world_pair(frames, require_marker=True):
    """Reject empty terrain and repeated stills. Passing still needs visual review."""
    views = {Path(name).stem: f for name,f in frames.items()
             if (not require_marker or f['marker']) and f['textured']>=12}
    return any('joined-'+i in views and 'look-'+i in views and
               views['joined-'+i]['sha256']!=views['look-'+i]['sha256']
               for i in ('1','2'))


def gate(folder, stage):
    files = sorted([*folder.glob('joined-*.png'), *folder.glob('look-*.png')])
    frames = {p.name:sample(p) for p in files}
    print(json.dumps(frames,sort_keys=True))
    if not world_pair(frames,stage not in ('disabled','sodium')):
        raise SystemExit('Missing distinct world views, shader marker or textured terrain')
    if stage=='reopen':
        for i in ('1','2'):
            pair={k:v for k,v in frames.items() if k.endswith('-'+i+'.png')}
            if not world_pair(pair):
                raise SystemExit('Missing shader or terrain on visit '+i)
            for key in ('initial','behind','front','restored','pause','saved','quit'):
                if not (folder/f'{key}-{i}.png').is_file():
                    raise SystemExit('Missing '+key+' image on visit '+i)
    print('Frame checks passed. Visual review still required.')


def verify(directory,case):
    log=(directory/case['log']).read_text()
    if case['apk']+'  output/' not in log or '/job/'+str(case['job']) not in log:
        raise ValueError(case['log'])
    for name,info in case['frames'].items():
        raw=sample(directory/name)
        if json.loads(json.dumps(raw))!=info:
            raise ValueError(name)
    if 'Device ABI x86_64' not in log or 'SwiftShader' not in log:
        raise ValueError('Unidentified environment')
    if case['loaderGrade']=='L4':
        raise ValueError('No independent in-world Mod test in this cohort')
    if case['shaderGrade']=='L4':
        # A single coloured pixel check never promotes a route. Separately
        # require a human review of real geometry in at least two views.
        required=('Builder joined the game','Shader check world entered, shader final pass confirmed',
                  'Saved ordinary world','Clean return to Cheems','Passed Android check')
        if case['build']=='120' and case['game']=='1.18.2':
            required+=('low-uniform fresh instance mixin config=1','vectors=256 region adapter=0',
                       'Frame checks passed')
        failures = ('Fatal signal','Shader compilation failed','Program link log for sodium:',
                    'Failed to create shader rendering pipeline','Renderer not initialized')
        if not (all(k in log for k in required) and case['review']=='通过'
                and 'Using shaderpack: CheemsTest.zip' in log and case['shader']
                and case['loaderGrade']=='L3' and world_pair(case['frames']) and not any(k in log for k in failures)):
            raise ValueError('Missing world/geometry evidence')
    if case.get('seed'):
        device=re.search(r'Device level.dat SHA256 ([a-f0-9]{64})',log)
        if not device or device[1]!=case['seed'] or 'QA save level.dat SHA256 '+device[1] not in log:
            raise ValueError('Mismatched control world')


if __name__=='__main__':
    if sys.argv[1]=='--gate':
        gate(Path(sys.argv[2]),sys.argv[3])
        sys.exit(0)
    folder=Path(sys.argv[1])
    cases=json.loads((folder/'render-results.json').read_text())
    if not cases or len({r['job'] for r in cases})!=len(cases):
        raise ValueError('Empty or duplicate scenarios')
    for case in cases:
        verify(folder,case)
    if len({r['seed'] for r in cases if r.get('seed')})!=1:
        raise ValueError('Control worlds differ')
    print('Verified',len(cases),'cases and',sum(len(r['frames']) for r in cases),'raw screenshots')
