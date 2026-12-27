"""Keep the frozen comparison self-contained and independent of the network."""
from collections import Counter
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent


def read(name):
    return json.loads((ROOT / (name+'.json')).read_text())


def rows():
    delta = read('refresh-39.25')
    old, new = read('inventory-39.23'), read('inventory-39.25')
    for r in read('evidence'):
        key = r['mc']+'/'+r['loader']
        yield dict(r, key=key, evidence=delta.get(key, r['evidence']),
                   before=old[key]['routes'], after=new[key]['routes'])


class Delta(unittest.TestCase):
    def test_no_regressions_or_unsupported_routes(self):
        records = list(rows())
        self.assertEqual(len(records), 560)
        self.assertEqual(len({r['key'] for r in records}), 560)
        self.assertEqual(len({r['mc'] for r in records}), 105)
        self.assertEqual(len({r['loader'] for r in records}), 17)
        self.assertEqual(len({(r['mc'],r['kind']) for r in records}), 210)
        self.assertEqual(Counter(r['category'] for r in records), {'目标候选':461,'额外调查':99})
        self.assertEqual(sum(bool(r['before']) for r in records), 280)
        self.assertEqual(sum(bool(r['after']) for r in records), 287)
        self.assertEqual(sum(bool(r['evidence']) and not r['after'] for r in records), 95)
        games = read('mojang-39.25')
        self.assertEqual({r['mc'] for r in records} - games.keys(), {'1.5'})
        for r in records:
            if r['before']:
                self.assertEqual(r['before'], r['after'])
            if r['after']:
                self.assertTrue(r['evidence'] and r['mc'] in games)
        changed = {r['key']:r['after'] for r in records if r['after'] != r['before']}
        expected = {'1.16.5/Oculus':['forge'], '1.18.2/Oculus':['forge']}
        for result in read('verification-39.25')['forge']:
            expected.setdefault(result['game']+'/Forge', []).append(result['revision'])
        self.assertEqual(changed, expected)

    def test_inspections(self):
        gaps = {r['key'] for r in rows() if not r['before'] and r['evidence']}
        self.assertEqual(len(gaps), 102)
        probes = {g+'/Forge':r for g,r in read('forge-39.25').items()}
        probes.update(read('other-39.25'))
        self.assertEqual(set(probes), {k for k in gaps if k.split('/')[1] in
                                      ('Forge','NeoForge','Legacy Fabric','Ornithe')})
        self.assertEqual(Counter(r['stage'] for r in probes.values()), {'matched':66,'sha1':12})
        for key, r in probes.items():
            if r['stage']=='matched':
                self.assertRegex(r['sha1'], '^[0-9a-f]{40}$')
                if 'target' in r:
                    self.assertEqual(key.split('/')[0],r['target'])
                else:
                    self.assertIn('intermediary', r['header'])
            else:
                self.assertEqual(r['error'],'HTTP 404')

    def test_supplemental_checks(self):
        profiles = ROOT.parents[1]/'cheems_ui/assets/forge'
        checks = read('verification-39.25')['forge']
        self.assertEqual(len(checks),8)
        for r in checks:
            plan = json.loads((profiles/(r['profile']+'.json')).read_text())
            self.assertEqual(plan['game'], r['game'])
            self.assertEqual(len(plan['files']), r['files'])
            self.assertTrue(r['downloadAndCache'])
            if 'revision' in plan:
                self.assertEqual(r['revision'], plan['revision'])
            else:
                self.assertIn(r['revision'], plan['installer'])
                self.assertEqual(r['outputSha1'], plan['outputSha1'])
                self.assertTrue(r['cacheHit'])
        shaders = json.loads((profiles/'shaders.json').read_text())
        checks = read('oculus-39.25')
        self.assertEqual(len(checks),4)
        for r in checks:
            item, = [i for i in shaders[r['mc']+'-forge'] if i['id']==r['id']]
            self.assertEqual(item['file']['hashes']['sha512'], r['sha512'])
            self.assertEqual(item['file']['size'], r['bytes'])
