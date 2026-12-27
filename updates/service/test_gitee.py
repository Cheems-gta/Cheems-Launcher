import base64
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import gitee_sync as sync


class SyncTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.apk = Path(temp.name)/'signed.apk'
        self.apk.write_bytes(b'Hello, Cheems!')
        self.output = Path(temp.name)/'parts'
        self.feed = dict(version='cheems.39.7',code=1411,size=self.apk.stat().st_size,
                         sha256=hashlib.sha256(self.apk.read_bytes()).hexdigest())
        self.events = []
        self.content = None
        self.parts = {}
        self.fail = False

    def api(self,path='',method='GET',fields=None,file=None,missing=False):
        if not path:
            return dict(private=False,full_name=sync.REPOSITORY,default_branch='master')
        if path.startswith('/contents/'):
            if method=='GET':
                return self.content
            self.content=dict(content=fields['content'],sha='fake')
            self.events.append('publish' if 'giteePartSize' in self.manifest() else 'bootstrap')
            return {}
        if path.startswith('/releases/tags/'):
            return dict(id=3)
        if method=='POST':
            self.parts[file.name] = file.read_bytes()
            return {}
        return [dict(name=name) for name in self.parts]

    def manifest(self):
        return json.loads(base64.b64decode(self.content['content']))

    def volume(self, part, version):
        self.events.append('verify')
        self.assertEqual(part.read_bytes(), self.parts[part.name])
        if self.fail and part.name.endswith('002'):
            raise sync.SyncError('Simulated unavailable volume')

    def run_sync(self):
        from io import BytesIO
        with patch('gitee_release.VOLUME',4),patch.object(sync,'api',self.api), \
             patch.object(sync,'read_back',self.volume),patch.object(sync.time,'sleep'), \
             patch.object(sync,'public_file',lambda *a,**kw:BytesIO(json.dumps(self.manifest()).encode())):
            sync.sync(self.feed,self.apk,self.output)

    def test_1428_advertises_only_direct_after_verification(self):
        self.feed.update(code=1428, version='cheems.39.24')
        self.run_sync()
        self.assertIn('verify', self.events)
        self.assertEqual(self.manifest(), self.feed)

    def test_numbered_attachment(self):
        from unittest.mock import MagicMock
        name='Cheems-Launcher-cheems.39.23.apk.001'
        path='/releases/download/cheems.39.23/'+name
        redirect=MagicMock(code=302)
        file=MagicMock(code=200)
        target=sync.ROOT+'/attach_files/4381719/download/'+name
        redirect.headers={'Location':target}
        with patch.object(sync,'request',side_effect=[redirect,file]):
            self.assertIs(sync.public_file(path),file)
        for bad in (target+'bad',target.replace('4381719','abc'),target.replace('cheems-updates','other')):
            redirect.headers={'Location':bad}
            with patch.object(sync,'request',return_value=redirect),self.assertRaises(sync.SyncError):
                sync.public_file(path)

    def test_publish_after_complete_readback(self):
        self.run_sync()
        self.assertEqual(self.events,['bootstrap']+['verify']*4+['publish'])
        self.assertEqual(b''.join(self.parts.values()),self.apk.read_bytes())

    def test_unavailable_part_then_retry(self):
        self.fail=True
        with self.assertRaises(sync.SyncError):
            self.run_sync()
        self.assertEqual(self.manifest(),self.feed)
        self.fail=False
        self.output=self.output.with_name('retry')
        self.run_sync()
        self.assertEqual(self.events.count('publish'),1)

    def test_corruption_stops_before_network(self):
        self.feed['sha256']='0'*64
        with self.assertRaises(ValueError):
            self.run_sync()
        self.assertEqual(self.events,[])

    def test_private_and_downgrade(self):
        with patch.object(sync,'api',return_value=dict(private=True)):
            with self.assertRaises(sync.SyncError):
                sync.sync(self.feed,self.apk,self.output)
        existing=dict(content=base64.b64encode(json.dumps(self.feed).encode()))
        with self.assertRaises(sync.SyncError):
            sync.publish_feed(dict(self.feed,code=1410),'master',existing)

if __name__=='__main__':
    unittest.main()
