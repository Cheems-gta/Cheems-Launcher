"""Intersect verified Cheems game profiles and Fabric's upstream catalogue. No nearest release fallback."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.parse import quote
from zipfile import ZipFile
import hashlib, io, json, re, sys, time

def get(url, limit=4000000):
    for attempt in range(3):
        try:
            req = Request(url, headers={'User-Agent':'Cheems-Launcher/39.18 metadata audit'})
            with urlopen(req, timeout=16) as r:
                if r.geturl()!=url: raise ValueError('unexpected redirect')
                result=r.read(limit+1)
                if len(result)>limit: raise ValueError('unexpected file size')
                return result
        except Exception:
            if attempt==2: raise
            time.sleep(1+attempt)
src=Path('cheems_ui/lib/snapshot_pins.dart').read_text()
meta='https://meta.fabricmc.net/v2/versions/'
games={row['version'] for row in json.loads(get(meta+'game'))}
profiles={key:set(re.findall("'([^']+)'",s)) for key,s in re.findall(r'const (\w+)Profiles = <String>\{([^}]+)\}',src)}
available=set(re.findall(r"GameVersion\('([^']+)','snapshot'",src)) & games
targets=sorted(v for v in available & set().union(*(profiles[k] for k in ['regular','modern','fixed','bindings','java25'])) if re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9+_.-]{0,127}|1[.]14(?:[.][12])? Pre-Release [1-5]|3D Shareware v1[.]34',v))

def verify(v):
    try:
        if v in profiles['java25']:
            p=json.loads(get(meta+'loader/'+v+'/0.20.1/profile/json'))
            names={item['name'] for item in p['libraries']}
            if p['inheritsFrom']!=v or not p['mainClass'].endswith('.KnotClient') or any('intermediary' in n for n in names) or 'net.fabricmc:fabric-loader:0.20.1' not in names:
                raise ValueError('unexpected unobfuscated profile')
            return v,None
        path=f'net/fabricmc/intermediary/{v}/intermediary-{v}.jar'
        # Mojang and Fabric use literal spaces in twelve historical IDs.
        # Encode only the network path. Preserve the exact ID in classpaths.
        if ' ' in v:
            profile=json.loads(get(meta+'loader/'+quote(v, safe='')+'/0.20.1/profile/json'))
            deps={lib['name'] for lib in profile['libraries']}
            if (profile['inheritsFrom']!=v or not profile['mainClass'].endswith('.KnotClient')
                    or 'net.fabricmc:intermediary:'+v not in deps
                    or 'net.fabricmc:fabric-loader:0.20.1' not in deps):
                raise ValueError('historical ID mismatch')
        raw=get('https://maven.fabricmc.net/'+quote(path,safe='/+'))
        with ZipFile(io.BytesIO(raw)) as jar:
            entry=jar.getinfo('mappings/mappings.tiny')
            if entry.file_size>32*1024**2: raise ValueError('oversize mapping')
            data=jar.read(entry)
            if b'intermediary' not in data.split(b'\n',1)[0]: raise ValueError('wrong namespace')
        return v,(path,len(raw),hashlib.sha256(raw).hexdigest())
    except Exception as e:
        print('skipped',v,str(e)[:100],file=sys.stderr,flush=True)
        return None

print(len(targets),'candidate profiles',flush=True)
with ThreadPoolExecutor(6) as pool:
    rows=dict(row for row in pool.map(verify,targets) if row)
existing=set(re.findall(r"^  '([^']+)'",Path('cheems_ui/lib/snapshot_fabric.dart').read_text(),re.M))
if not rows or len(rows)<len(targets)*.90 or not existing.issubset(rows):
    sys.exit('incomplete network audit, keeping previous pins')
dart=['// Exact game IDs verified by audit/fabric-snapshot-pins.py.',
      'const snapshotMappings = <String,(String,int,String)>{']
dart += [f"  '{v}': {item}," for v,item in rows.items() if item]
dart += ['};','const snapshotUnobfuscated = <String>{']
dart += [f"  '{v}'," for v,item in rows.items() if not item]
dart += ['};']
java=['// Exact game IDs verified by audit/fabric-snapshot-pins.py.',
      'package win.cheems.independent;', 'final class SnapshotFabric {',
      '    static boolean supports(String id) {', '        return switch(id) {']
ids=list(rows)
for i in range(0,len(ids),6):
    java.append('            case '+', '.join(json.dumps(v) for v in ids[i:i+6])+' -> true;')
java+=['            default -> false;', '        };','    }','}']
Path('cheems_ui/lib/snapshot_fabric.dart').write_text('\n'.join(dart)+'\n')
Path('host/java/SnapshotFabric.java').write_text('\n'.join(java)+'\n')
print('verified',len(rows),'unobfuscated',sum(x is None for x in rows.values()))
