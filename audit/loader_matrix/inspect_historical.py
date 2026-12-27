"""Inspect selected upstream JARs as archives. Never invoke their entry points."""
import hashlib
from io import BytesIO
import json
from zipfile import ZipFile

from forge_inspect import read, profile
from mods import CLEAN, RIFT
from shaders import MODRINTH, primary_jar
from upstream import fetch


def asset(project, version, filename):
    release = json.loads(fetch('https://api.github.com/repos/'+project+'/releases/tags/'+version))
    if release['tag_name'] != version or release['draft']:
        raise ValueError(version)
    entry, = (i for i in release['assets'] if i['name']==filename)
    return entry['browser_download_url'],entry['size'],entry.get('digest')


def inspect(key, url, size, digest):
    data = read(url,20*1024**2)
    if len(data)!=size:
        raise ValueError(key)
    if digest:
        kind, expected = digest.split(':')
        if kind not in ('sha256','sha512') or hashlib.new(kind,data).hexdigest()!=expected:
            raise ValueError(key)
    result = dict(url=url, bytes=size, sha256=hashlib.sha256(data).hexdigest(),
                  publisherDigest=digest)
    with ZipFile(BytesIO(data)) as z:
        if sum(i.file_size for i in z.infolist())>96*1024**2 or z.testzip() is not None:
            raise ValueError('Archive integrity failure')
        if key=='1.12.2/Cleanroom':
            doc=profile(z,'install_profile.json')
            if (doc['minecraft']!='1.12.2' or doc['cleanroomVersion']!='0.7.21-alpha'
                    or doc['java']['minimum']!=25):
                raise ValueError(key)
            result.update(main=doc['mainClass'], java=doc['java'], tweakers=doc['tweakers'],
                          processors=len(doc['processors']))
        elif key=='1.13/Rift':
            doc=profile(z,'profile.json')
            if doc['inheritsFrom']!='1.13' or doc['id']!='1.13-rift-1.0.4-87':
                raise ValueError(key)
            result.update(main=doc['mainClass'],args=doc['arguments']['game'],
                          libraries=[lib['name'] for lib in doc['libraries']],
                          needsHttpsReview=any(lib.get('url','').startswith('http:') for lib in doc['libraries']))
        elif key=='1.7.10/Angelica':
            mod,=(m for m in profile(z,'mcmod.info')['modList'] if m['modid']=='angelica')
            if mod['mcversion']!='1.7.10' or mod['version']!='2.2.61':
                raise ValueError(key)
            lines=z.read('META-INF/MANIFEST.MF').decode().splitlines()
            result['plugins']=[line for line in lines if line.startswith(('FMLCorePlugin:', 'TweakClass:'))]
        else:
            raise ValueError(key)
    return result


if __name__=='__main__':
    angelica=json.loads(fetch(MODRINTH+'/version/MQ7KocFH'))
    if angelica['project_id']!='XN5jnYB4' or 'forge' not in angelica['loaders']:
        raise ValueError('Unexpected Angelica version')
    file=primary_jar(angelica)
    print(json.dumps({
        '1.12.2/Cleanroom':inspect('1.12.2/Cleanroom',*asset(CLEAN,'0.7.21-alpha','cleanroom-0.7.21-alpha-installer.jar')),
        '1.13/Rift':inspect('1.13/Rift',*asset(RIFT,'v1.0.4-87','Rift-1.0.4-87.jar')),
        '1.7.10/Angelica':inspect('1.7.10/Angelica',file['url'],file['size'],'sha512:'+file['hashes']['sha512']),
    },indent=2))
