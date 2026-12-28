"""Keep the frozen comparison self-contained and independent of the network."""
from collections import Counter
import hashlib
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent


def read(name):
    return json.loads((ROOT / (name+'.json')).read_text())


def rows():
    delta = read('refresh-39.25')
    old, new = read('inventory-39.25-stable'), read('inventory-39.25')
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

    def test_route_artifacts(self):
        for data in read('route-proof-39.25').values():
            raw = (ROOT / data['path']).read_bytes()
            self.assertEqual(hashlib.sha256(raw).hexdigest(), data['sha256'])
            self.assertEqual(len(json.loads(raw)), 560)
        # 39.23 contains additional historical checks. Compare routes only.
        current = read('inventory-39.25-stable')
        old = read('inventory-39.23')
        self.assertEqual(current.keys(), old.keys())
        for key in current:
            self.assertEqual(current[key]['routes'], old[key]['routes'], key)

    def test_listener_runtime_only(self):
        root = ROOT.parents[1]
        library = 'net/jodah/typetools/0.8.3/typetools-0.8.3.jar'
        pins = json.loads((root/'runtime/forge-java21-pins.json').read_text())
        for spec in read('verification-39.25')['forge']:
            if spec['game'] != '1.13.2':
                continue
            plan = json.loads((root/'cheems_ui/assets/forge'/(spec['profile']+'.json')).read_text())
            self.assertEqual([x for x in plan['classpath'] if '/typetools/' in x], [library])
            self.assertEqual(pins[library],plan['files'][library])
            for processor in plan['processors']:
                self.assertNotIn(library, processor['cp'])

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

    def test_early_forge_archive_urls_match_exact_release(self):
        early = read('forge-archives-39.25')
        self.assertEqual(set(early), {g for g,p in read('forge-39.25').items() if 'error' in p})
        counts = Counter()
        for r in rows():
            if r['loader']!='Forge' or r['mc'] not in early:
                continue
            p=early[r['mc']]
            coordinate=r['mc']+'-'+r['evidence'][0]['release']
            self.assertIn('/'+coordinate+'/forge-'+coordinate+'-',p['url'])
            self.assertRegex(p['sha1'],'^[0-9a-f]{40}$')
            self.assertGreater(p['classes'],0)
            self.assertFalse(p['installer'])
            self.assertFalse(r['after'])
            counts[p['url'].rsplit('-',1)[-1]]+=1
        self.assertEqual(counts,{'client.zip':4,'universal.zip':8})

    def test_historical_launch_requirements_remain_gated(self):
        info=read('historical-39.25')
        self.assertEqual(info['1.12.2/Cleanroom']['java']['minimum'],25)
        self.assertTrue(info['1.13/Rift']['needsHttpsReview'])
        self.assertIn('org.dimdev:mixin:0.7.11-SNAPSHOT',info['1.13/Rift']['libraries'])
        self.assertIn('TweakClass: org.spongepowered.asm.launch.MixinTweaker',info['1.7.10/Angelica']['plugins'])
        self.assertEqual({r['key'] for r in rows() if r['key'] in info and r['evidence'] and not r['after']},set(info))

    def test_hmcl_lite_archive_candidates_have_no_new_route(self):
        seen = read('lite-39.25')
        targets = [r for r in rows() if r['loader']=='LiteLoader' and r['evidence'] and not r['before']]
        self.assertEqual(len(targets), 5)
        self.assertEqual(set(seen),{r['mc'] for r in targets})
        for r in targets:
            probe = seen[r['mc']]
            self.assertEqual(probe['version'].replace('_','-'),r['evidence'][0]['release'])
            self.assertEqual(probe.get('error'),'HTTP 500')
            self.assertFalse(r['after'])

    def test_android_results_have_separate_evidence(self):
        data = read('emulator-39.25')
        routes = read('inventory-39.25')
        self.assertEqual(set(data['results']),{r['game']+'/Forge' for r in read('verification-39.25')['forge']})
        for i,group in enumerate(['results', 'alternate']):
            for key,r in data.get(group,{}).items():
                self.assertEqual(routes[key]['routes'][i],r['revision'])
                self.assertRegex(r['sha256'],'^[0-9a-f]{64}$')
                self.assertRegex(r['screenshotSha256'],'^[0-9a-f]{64}$')
                self.assertNotIn(r['grade'],['L3','L4'])
                if r['grade']=='L2':
                    self.assertIn('Verified in-app download without Microsoft '+key.split('/')[0],r['selectedLogLines'])
                    self.assertEqual(r['install'],'模拟器安装通过')
                if r['launch']=='断网进主菜单':
                    self.assertIn('Airplane mode enabled before launch',r['selectedLogLines'])
                    self.assertIn('Runtime loader log verified Forge '+r['revision'],r['selectedLogLines'])
                    self.assertIn('Passed Android check pickforge12',r['selectedLogLines'])
                    self.assertNotIn('failure',r)
        failure, = [r for r in data['history'] if 'TypeResolver' in r['failure']]
        self.assertEqual(failure['launch'],'启动失败')
        self.assertNotIn('Passed Android check pickforge12',failure['selectedLogLines'])

    def test_remaining_forge_installers_and_listener_risk(self):
        records = read('forge-pending-39.25')
        original = read('forge-39.25')
        expected = {r['mc'] for r in rows() if r['loader']=='Forge' and not r['after']
                    and r['evidence'] and original[r['mc']]['stage']=='matched'}
        self.assertEqual(set(records),expected)
        self.assertEqual(len(records),35)
        risk = set()
        for game, entry in records.items():
            self.assertEqual(entry['main'],original[game]['main'])
            self.assertEqual(len(entry['libraries']),original[game]['libraries'])
            self.assertRegex(entry['installerSha256'],'^[0-9a-f]{64}$')
            if 'tweak' in entry:
                self.assertRegex(entry['embeddedSha256'],'^[0-9a-f]{64}$')
            else:
                self.assertTrue(entry['clientProcessors'])
                self.assertRegex(entry['expectedClientSha1'],'^[0-9a-f]{40}$')
            for lib in entry['libraries']:
                if lib.startswith('net.jodah:typetools:'):
                    if read('listener-39.25')['results'][lib.split(':')[2]]['outcome']=='unknown':
                        risk.add(game)
        self.assertEqual(risk,{'1.14.2','1.14.3','1.15','1.15.1'})

    def test_oculus_1191_exact_renderer(self):
        releases = {r['id']:r for r in read('oculus-1191')}
        engine = releases['rR8ZrdCw']
        required, = [dep for dep in engine['dependencies'] if dep['dependency_type']=='required']
        self.assertIn('1.19.1',engine['game_versions'])
        self.assertNotIn('1.19.1',releases[required['version_id']]['game_versions'])
        self.assertIn('1.19.1',releases['w6asrex4']['game_versions'])
        self.assertNotEqual(required['version_id'],'w6asrex4')
        self.assertFalse(read('inventory-39.25')['1.19.1/Oculus']['routes'])

    def test_oculus_emulator_proof_is_scoped_to_selected_revision(self):
        data = read('emulator-39.25')
        self.assertEqual(set(data['shaders']), {'1.16.5/Oculus','1.18.2/Oculus'})
        for key,record in data['shaders'].items():
            game = key.split('/')[0]
            forge = data['alternate'][game+'/Forge']
            self.assertEqual(record['job'],forge['job'])
            self.assertEqual(record['forge'],forge['revision'])
            self.assertEqual(record['grade'],'L2')
            self.assertTrue(forge['listReviewed'])
            self.assertTrue(any(name.endswith('-forge-mod-list.png') for name in forge['additionalScreenshots']))
            self.assertIn('Open mod archives: True True',forge['selectedLogLines'])
            self.assertIn('Clean return to Cheems 1',forge['selectedLogLines'])
            for item in read('oculus-39.25'):
                if item['mc']==game:
                    self.assertTrue(any(item['file'] in line for line in forge['selectedLogLines']))
