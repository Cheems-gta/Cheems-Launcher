"""Build exact-match Fabric API choices from Modrinth release metadata."""
import json, re, sys
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.parse import unquote

ui=Path('cheems_ui')
pins=set(re.findall(r"^  '([^']+)'", (ui/'lib/snapshot_fabric.dart').read_text(), re.M))
pins.update(re.findall(r"'(26[^']+)'",re.search(r'const java25Profiles = <String>\{([^}]+)',(ui/'lib/snapshot_pins.dart').read_text())[1]))
pins.difference_update(re.findall(r"GameVersion\('([^']+)', *'release'",(ui/'lib/catalog.dart').read_text()))
project='P7dR8mSH'
url='https://api.modrinth.com/v2/project/'+project+'/version'
versions=json.loads(Path(sys.argv[1]).read_bytes() if len(sys.argv)>1 else
    urlopen(Request(url, headers={'User-Agent':'Cheems-gta/Cheems-Launcher/39.18'}),timeout=45).read())
catalog={}
for row in sorted(versions,key=lambda r:r['date_published'],reverse=True):
    # Four early releases are archives without a fabric.mod.json descriptor.
    if row['id'] in {'Vz2fCyj1','EW33COvi','KZS9tylY','TiRfiHCC'}: continue
    games=pins.intersection(row['game_versions'])
    if not games or 'fabric' not in row['loaders'] or row['project_id']!=project: continue
    if any(d['dependency_type']=='required' for d in row['dependencies']): continue
    if not re.fullmatch('[a-zA-Z0-9]+',row['id']): continue
    f=next((f for f in row['files'] if f['primary']), row['files'][0] if len(row['files'])==1 else None)
    if f: f=dict(f,filename=unquote(f['filename']))
    if not f or not re.fullmatch(r'[a-zA-Z0-9._+-]+\.jar',f['filename']): continue
    f=dict(f,url=f['url'].replace('cdn.modrinth.com//data/','cdn.modrinth.com/data/'))
    directory=unquote(f['url']).split('/')[-2]
    if directory not in (row['id'],row['version_number']) or not re.fullmatch(r'[a-zA-Z0-9._+-]+',directory): continue
    if unquote(f['url'])!='https://cdn.modrinth.com/data/'+project+'/versions/'+directory+'/'+f['filename']: continue
    if not 0<f['size']<=32000000 or not re.fullmatch('[0-9a-f]{128}',f['hashes']['sha512']): continue
    item={'id':row['id'],'project_id':project,'version':row['version_number'],
          'file':{k:f[k] for k in ['filename','size','url','hashes']}}
    for game in games:
        catalog.setdefault(game+'-fabric',{'Fabric API':[]})['Fabric API'].append(item)
if not catalog: sys.exit('No matching builds')
print(len(catalog),'games,',sum(len(x['Fabric API']) for x in catalog.values()),'choices')
(ui/'assets/forge/snapshot-components.json').write_text(json.dumps(catalog,sort_keys=True,separators=(',',':'))+'\n')
