"""Offline contract tests for the official release audit. No upstream API needed."""
from io import BytesIO
import json
import unittest
from zipfile import ZipFile

if __package__:
    from . import mods
else:
    import mods


def candidate(loader, mc, level='L0'):
    return dict(loader=loader, mc=mc, kind='Mod', level=level, category='目标候选')


def maven(group, name, *versions):
    entries = ''.join(f'<version>{v}</version>' for v in versions)
    return (f'<metadata><groupId>{group}</groupId><artifactId>{name}</artifactId>'
            f'<versioning><versions>{entries}</versions></versioning></metadata>').encode()


class WitnessTest(unittest.TestCase):
    def setUp(self):
        self.docs = {}

    def fetch(self, url):
        data = self.docs.get(url)
        if data is None:
            raise TimeoutError(url)
        return data if isinstance(data, bytes) else json.dumps(data).encode()

    def query(self, loader, mc):
        return mods.collect([candidate(loader, mc)], self.fetch).get((mc, loader), [])

    def profile(self, loader, game):
        base, rev, maven_base, mapping = mods.META[loader]
        base_loader = 'fabric-loader' if loader == 'Ornithe' else 'loader'
        knot = 'org.quiltmc' if loader == 'Quilt' else 'net.fabricmc'
        coord = knot + (':quilt-loader:' if loader == 'Quilt' else ':fabric-loader:') + rev
        self.docs[base + '/game'] = [dict(version=game, stable=True)]
        path = base + '/' + base_loader
        self.docs[path] = [dict(maven=coord, version=rev)]
        group, name = mapping.split(':')
        self.mapping_url = maven_base + '/' + group.replace('.', '/') + '/' + name + '/maven-metadata.xml'
        self.docs[self.mapping_url] = maven(group, name, game)
        parent = game + '-vanilla' if loader == 'Ornithe' else game
        data = dict(inheritsFrom=parent, mainClass=knot + '.loader.impl.launch.knot.KnotClient',
                    libraries=[dict(name=coord), dict(name=mapping + ':' + game)])
        self.docs[path + '/' + game + '/' + rev + '/profile/json'] = data
        return data

    def test_sheet_and_unavailable_network_do_not_grant_support(self):
        rows = [candidate(name, '1.12.2', 'L1') for name in
                (*mods.META, *mods.UNRESOLVED, 'NeoForge', 'Forge', 'LiteLoader', 'Cleanroom', 'Rift')]
        self.assertEqual(mods.collect(rows, self.fetch), {})
        self.assertEqual(mods.collect(rows, lambda url: b'<html>bad response</html>'), {})

    def test_invalid_or_non_mod_input_does_not_make_requests(self):
        rows = [candidate('NeoForge', '1.12.2/../1.11'), dict(candidate('Fabric', '1.14'), kind='光影')]
        self.assertEqual(mods.collect(rows, lambda url: self.fail(url)), {})

    def test_profile_must_match_both_release_and_exact_game(self):
        for loader in ('Fabric', 'Legacy Fabric', 'Ornithe'):
            with self.subTest(loader=loader):
                data = self.profile(loader, '1.13')
                self.assertTrue(self.query(loader, '1.13'))
                self.assertFalse(self.query(loader, '1.13.1'))
                data['libraries'][-1]['name'] += '-server'
                self.assertFalse(self.query(loader, '1.13'))
                data = self.profile(loader, '1.13')
                data['inheritsFrom'] = '1.13.1'
                self.assertFalse(self.query(loader, '1.13'))
                data = self.profile(loader, '1.13')
                data['libraries'].pop(0)
                self.assertFalse(self.query(loader, '1.13'))

    def test_quilt_requires_both_hashed_and_intermediary(self):
        data = self.profile('Quilt', '1.21.1')
        self.assertFalse(self.query('Quilt', '1.21.1'))
        data['libraries'].append(dict(name='net.fabricmc:intermediary:1.21.1'))
        self.assertTrue(self.query('Quilt', '1.21.1'))
        data['libraries'].append(dict(name='org.quiltmc:hashed:1.21.11'))
        self.assertFalse(self.query('Quilt', '1.21.1'))

    def test_unmapped_profile_needs_explicit_upstream_marker(self):
        data = self.profile('Fabric', '26.4.1')
        data['libraries'].pop()
        self.docs[self.mapping_url] = maven('net.fabricmc', 'intermediary', '1.21.11')
        self.assertFalse(self.query('Fabric', '26.4.1'))
        base, rev, _, _ = mods.META['Fabric']
        self.docs[f'{base}/loader/26.4.1/{rev}'] = dict(intermediary=dict(maven='net.fabricmc:intermediary:0.0.0'))
        self.assertTrue(self.query('Fabric', '26.4.1'))

    def test_forge_requires_official_group_and_coordinate(self):
        self.docs[mods.FORGE_INDEX] = {'1.7.10': ['1.7.10-10.13.4.1614-1.7.10'], '1.7.1': ['1.7.10-10.13.4.1614-1.7.10']}
        self.assertFalse(self.query('Forge', '1.7.10'))
        self.docs[mods.FORGE_MAVEN + '/maven-metadata.xml'] = maven('net.minecraftforge', 'forge', '1.7.10-10.13.4.1614-1.7.10')
        self.assertTrue(self.query('Forge', '1.7.10'))
        self.assertFalse(self.query('Forge', '1.7.1'))

    def test_neo_coordinate_is_only_a_probe(self):
        root = mods.NEO_MAVEN + '/neoforge'
        build = '21.1.268'
        self.docs[root + '/maven-metadata.xml'] = maven('net.neoforged', 'neoforge', build)
        target = dict(group='net.neoforged', module='neoform', version=dict(requires='1.21.11-20240808.144430'))
        self.docs[f'{root}/{build}/neoforge-{build}.module'] = dict(
            component=dict(group='net.neoforged', module='neoforge', version=build),
            variants=[dict(dependencies=[target])])
        self.assertFalse(self.query('NeoForge', '1.21.1'))
        target['version']['requires'] = '1.21.1-20240808.144430'
        self.assertEqual(self.query('NeoForge', '1.21.1')[0]['release'], build)

    def test_neo_userdev_config_is_checked_even_if_module_is_missing(self):
        root = mods.NEO_MAVEN + '/neoforge'
        build = '20.2.93'
        self.docs[root + '/maven-metadata.xml'] = maven('net.neoforged', 'neoforge', build)
        for version, ok in [('1.20.2', True), ('1.20.3', False)]:
            data = BytesIO()
            with ZipFile(data, 'w') as z:
                z.writestr('config.json', json.dumps(dict(
                    mcp=f'net.neoforged:neoform:{version}-20231019.002635@zip',
                    universal=f'net.neoforged:neoforge:{build}:universal')))
            self.docs[f'{root}/{build}/neoforge-{build}-userdev.jar'] = data.getvalue()
            self.assertEqual(bool(self.query('NeoForge', '1.20.2')), ok)

    def test_lite_only_pairs_caption_and_filename_in_the_same_official_link(self):
        self.docs[mods.LITE] = (
            b'<a href="http://dl.liteloader.com/redist/1.8.0/liteloader-installer-1.8.0-00.jar">'
            b'installer for Minecraft 1.8</a>'
            b'<a href="http://dl.liteloader.com/redist/1.7.2/liteloader-installer-1.7.2-04.jar">'
            b'installer for Minecraft 1.7.10</a>')
        self.assertEqual(self.query('LiteLoader', '1.8')[0]['source'], mods.LITE)
        self.assertFalse(self.query('LiteLoader', '1.7.10'))
        self.assertFalse(self.query('LiteLoader', '1.7.2'))

    def test_rift_tag_requires_real_client_and_target(self):
        feed = f'https://api.github.com/repos/{mods.RIFT}/releases'
        tag = 'v1.0.4-87'
        asset = dict(state='uploaded', size=13, name='Rift-1.0.4-87-sources.jar')
        self.docs[feed] = [dict(tag_name=tag, draft=False, assets=[asset])]
        self.docs[f'https://raw.githubusercontent.com/{mods.RIFT}/{tag}/build.gradle'] = (
            b"minecraft { version = '1.13' }\nimplementation 'net.minecraft:launchwrapper:1.12'")
        self.assertFalse(self.query('Rift', '1.13'))
        asset['name'] = 'Rift-1.0.4-87.jar'
        self.assertTrue(self.query('Rift', '1.13'))
        self.assertFalse(self.query('Rift', '1.13.2'))

    def test_cleanroom_java_requirement_comes_from_matching_tag(self):
        feed = f'https://api.github.com/repos/{mods.CLEAN}/releases/latest'
        tag = '0.7.21-alpha'
        asset = dict(state='uploaded', size=30, name=f'cleanroom-{tag}-installer.jar')
        self.docs[feed] = dict(tag_name=tag, draft=False, assets=[asset])
        self.docs[f'https://raw.githubusercontent.com/{mods.CLEAN}/{tag}/README.md'] = (
            b"Cleanroom is an ecosystem for Minecraft 1.12.2, built on Forge.\nRuns on modern Java versions (25+)")
        self.assertEqual(self.query('Cleanroom','1.12.2')[0]['dependencies'], ['Java 25+'])
        self.assertFalse(self.query('Cleanroom','1.12.1'))


if __name__ == '__main__':
    unittest.main()
