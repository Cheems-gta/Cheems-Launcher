"""Publish an already verified Cheems release. All reads are anonymous."""
import base64
import json
import os
from pathlib import Path
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urljoin, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
import uuid

from gitee_release import REPOSITORY, prepare

ROOT = 'https://gitee.com/' + REPOSITORY
API = 'https://gitee.com/api/v5/repos/' + REPOSITORY
HEADERS = {'User-Agent': 'Cheems-Launcher-Release-Sync/1'}


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class SyncError(Exception):
    pass


def request(url, body=None, method='GET', content_type=None):
    headers = dict(HEADERS)
    if content_type:
        headers['Content-Type'] = content_type
    req = Request(url, data=body, headers=headers, method=method)
    try:
        return build_opener(NoRedirect).open(req, timeout=120)
    except HTTPError as err:
        return err
    except (URLError, OSError, ValueError) as err:
        raise SyncError(f'{method} connection failed ({type(err).__name__})') from None


def api(path='', method='GET', fields=None, file=None, missing=False):
    # Never send a token to release assets, redirects, query strings or logs.
    data, mime = None, None
    if method != 'GET':
        token = os.environ.get('CHEEMS_GITEE_TOKEN')
        if not token:
            raise SyncError('Repository secret CHEEMS_GITEE_TOKEN is not configured')
        if file is None:
            data = urlencode({**fields, 'access_token': token}).encode()
            mime = 'application/x-www-form-urlencoded'
        else:
            sep = uuid.uuid4().hex
            mime = 'multipart/form-data; boundary=' + sep
            data = (f'--{sep}\r\nContent-Disposition: form-data; name="access_token"\r\n\r\n{token}\r\n'
                    f'--{sep}\r\nContent-Disposition: form-data; name="file"; filename="{file.name}"\r\n'
                    'Content-Type: application/octet-stream\r\n\r\n').encode()
            data += file.read_bytes() + f'\r\n--{sep}--\r\n'.encode()
    with request(API + path, data, method, mime) as response:
        if missing and response.code == 404:
            return None
        if response.code not in (200, 201):
            raise SyncError(f'Gitee {method} {path} returned HTTP {response.code}')
        try:
            return json.loads(response.read())
        except ValueError:
            raise SyncError(f'Invalid Gitee API response for {method} {path}') from None


def public_file(path, manifest=False):
    url = ROOT + path
    for _ in range(4):
        response = request(url)
        if response.code == 200:
            return response
        with response:
            if response.code not in (301, 302, 303, 307, 308):
                raise SyncError(f'Anonymous download {path} returned HTTP {response.code}')
            url = urljoin(url, response.headers.get('Location', ''))
            dest = urlsplit(url)
            valid = dest.scheme == 'https' and dest.port in (None,443) and not dest.username and not dest.password
            if manifest:
                valid &= dest.hostname == 'raw.giteeusercontent.com' and dest.path.lower() == ('/'+REPOSITORY+path).lower()
            else:
                pieces = dest.path.lower().split('/')
                same_part = (len(pieces) == 7 and
                             dest.path.lower().startswith('/'+REPOSITORY.lower()+'/attach_files/') and
                             pieces[4].isascii() and pieces[4].isdigit() and pieces[5]=='download' and
                             pieces[6]==path.rsplit('/',1)[-1].lower())
                valid &= ((dest.hostname == 'gitee.com' and (same_part or dest.path.lower().startswith('/'+REPOSITORY.lower()+'/releases/')))
                          or (dest.hostname == 'foruda.gitee.com' and dest.path.startswith('/attach_file/')))
            if not valid:
                raise SyncError('Gitee public download has an unexpected redirect or requires login')
    raise SyncError('Too many asset redirects')


def read_back(part, version):
    with public_file(f'/releases/download/{version}/{part.name}') as remote, part.open('rb') as local:
        while block := local.read(1024*1024):
            if remote.read(len(block)) != block:
                raise SyncError('Gitee volume mismatch: ' + part.name)
        if remote.read(1):
            raise SyncError('Gitee volume too long')
    print('Verified anonymous volume', part.name, flush=True)


def publish_feed(data, branch, previous):
    encoded = base64.b64encode((json.dumps(data, indent=2)+'\n').encode()).decode()
    if previous:
        old = json.loads(base64.b64decode(previous['content']))
        if old['code'] > data['code'] or (old['code'] == data['code'] and any(
                old.get(k) != data[k] for k in ('version','size','sha256'))):
            raise SyncError('Refusing downgrade or same-version substitution')
        if old == data:
            return
    fields = dict(content=encoded, message='Cheems update ' + data['version'], branch=branch)
    if previous:
        fields['sha'] = previous['sha']
    api('/contents/android.json', 'PUT' if previous else 'POST', fields)


def sync(manifest, apk, out):
    data = prepare(manifest, apk, out)
    version = data['version']
    project = api()
    if project.get('private') is not False or project['full_name'].lower() != REPOSITORY.lower():
        raise SyncError('Expected the public Cheems Gitee repository')
    branch = project.get('default_branch') or 'master'
    if branch not in ('master','main'):
        raise SyncError('Expected a master or main branch')
    print('Public Gitee repository OK, branch', branch, flush=True)
    prev = api('/contents/android.json?ref='+branch, missing=True)
    # Bootstrap an empty repository and keep updates usable during the upload.
    if not prev:
        publish_feed(manifest, branch, None)
        prev = api('/contents/android.json?ref='+branch)
    else:
        old = json.loads(base64.b64decode(prev['content']))
        if old['code'] > data['code']:
            raise SyncError('A newer release is already available')
    release = api('/releases/tags/'+version, missing=True)
    if not release:
        release = api('/releases','POST',dict(tag_name=version,name='Cheems Launcher '+version,
            body='启动器更新分卷，由 Cheems 自动合并。请勿单独安装。对应源码 https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-'+version[7:],
            target_commitish=branch,prerelease='true'))
    endpoint = '/releases/'+str(int(release['id']))+'/attach_files'
    existing = {item['name'] for item in api(endpoint+'?per_page=100')}
    for part in sorted(out.glob('*.apk.???')):
        if part.name not in existing:
            api(endpoint, 'POST', file=part)
        for attempt in range(3):
            try:
                read_back(part, version)
                break
            except SyncError:
                if attempt==2:
                    raise
                time.sleep(5)
    # Match gitee-cron.mjs. Updaters before 1428 reject Gitee's attachment hop.
    if data['code'] == 1428 and version == 'cheems.39.24':
        data.pop('giteePartSize', None)
    publish_feed(data, branch, prev)
    for _ in range(5):
        with public_file('/raw/'+branch+'/android.json',manifest=True) as response:
            if json.loads(response.read(8193)) == data:
                print('Gitee feed and all volumes available',version)
                return
        time.sleep(6)
    raise SyncError('Public manifest has not refreshed')


if __name__=='__main__':
    try:
        sync(json.loads(Path('updates/android.json').read_text()), Path(sys.argv[1]),Path(sys.argv[2]))
    except SyncError as exc:
        sys.exit(str(exc))
    except Exception as exc:
        sys.exit('Unexpected sync failure: '+type(exc).__name__)
