"""Check the two added pairs against Modrinth and the actual JAR descriptors."""
import hashlib
import io
import json
import re
import zipfile
from forge_inspect import read
from shaders import FOLDER, MODRINTH, primary_jar


def verify(game, items, forge_major):
    if [i['project_id'] for i in items] != ['GchcoXML', '4ZqxOvjD']:
        raise ValueError('Expected Oculus and Rubidium')
    records = []
    for item, slug in zip(items, ['oculus', 'rubidium']):
        meta = json.loads(read(MODRINTH+'/version/'+item['id'], 1024**2))
        if (meta['id'] != item['id'] or meta['project_id'] != item['project_id']
                or game not in meta['game_versions'] or 'forge' not in meta['loaders']):
            raise ValueError(item['id'])
        required = [d for d in meta['dependencies'] if d['dependency_type'] == 'required']
        if slug == 'oculus':
            if (len(required) != 1 or required[0]['project_id'] != items[1]['project_id']
                    or required[0]['version_id'] not in (None, items[1]['id'])):
                raise ValueError('Rubidium dependency changed')
        elif required:
            raise ValueError('Unexpected transitive dependency')
        file = primary_jar(meta)
        if any(file[k] != v for k, v in item['file'].items()):
            raise ValueError('Unexpected artifact')
        data = read(file['url'], 16 * 1024**2)
        if len(data) != file['size'] or hashlib.sha512(data).hexdigest() != file['hashes']['sha512']:
            raise ValueError('Checksum failed')
        with zipfile.ZipFile(io.BytesIO(data)) as jar:
            if jar.testzip() is not None:
                raise ValueError('Bad ZIP entry')
            descriptor = jar.read('META-INF/mods.toml').decode()
        minimum = int(re.search(r'^loaderVersion="\[(\d+),\)"', descriptor, re.M)[1])
        if 'modId="'+slug+'"' not in descriptor or minimum > forge_major:
            raise ValueError('Unexpected mod ID or FML minimum')
        records.append(dict(mc=game, mod=slug, id=item['id'], file=file['filename'],
                            fmlMinimum=minimum, bytes=len(data), sha512=file['hashes']['sha512']))
    return records


if __name__ == '__main__':
    pins = json.loads((FOLDER/'shaders.json').read_text())
    result = []
    for game, major in [('1.16.5', 36), ('1.18.2', 40)]:
        result.extend(verify(game, pins[game+'-forge'], major))
    print(json.dumps(result, indent=2))
