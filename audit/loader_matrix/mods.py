"""Official release witnesses for the Mod side of the Cheems candidate sheet.

Only attest release metadata (L1). Never execute a download, install a loader,
or promote a witness to a working Android combination. A witness is one example,
not a complete list of revisions or a recommendation for installation.
"""
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
import json
import re
from xml.etree import ElementTree
from zipfile import BadZipFile, ZipFile

FORGE_INDEX = 'https://files.minecraftforge.net/net/minecraftforge/forge/maven-metadata.json'
FORGE_MAVEN = 'https://maven.minecraftforge.net/net/minecraftforge/forge'
NEO_MAVEN = 'https://maven.neoforged.net/releases/net/neoforged'
LITE = 'https://www.liteloader.com/download'
CLEAN = 'CleanroomMC/Cleanroom'
RIFT = 'DimensionalDevelopment/Rift'

# Loader choices here are preferred *probes* for profiles already pinned by
# Cheems. Their actual presence, the game and the exact mapping must all match.
# Never substitute a nearby game ID or assume a loader path means a release.
META = {
    'Fabric': ('https://meta.fabricmc.net/v2/versions', '0.20.1',
               'https://maven.fabricmc.net', 'net.fabricmc:intermediary'),
    'Quilt': ('https://meta.quiltmc.org/v3/versions', '0.30.2',
              'https://maven.quiltmc.org/repository/release', 'org.quiltmc:hashed'),
    'Legacy Fabric': ('https://meta.legacyfabric.net/v2/versions', '0.16.14',
                      'https://repo.legacyfabric.net/legacyfabric', 'net.legacyfabric:intermediary'),
    'Ornithe': ('https://meta.ornithemc.net/v3/versions/gen1', '0.16.14',
                'https://maven.ornithemc.net/releases', 'net.ornithemc:calamus-intermediary'),
}
# NilLoader publishes a generic Java agent, without per-game release IDs.
# Risugami lacks a verified upstream game-to-file index. Leave both unresolved.
UNRESOLVED = {
    'NilLoader': 'Java Agent 通用声明不能确认指定游戏版本',
    'Risugami ModLoader': '缺少可核验的原发布者版本与文件对应表',
}
_FAILURES = (OSError, ValueError, TypeError, KeyError, AttributeError, IndexError,
             ElementTree.ParseError, BadZipFile, RuntimeError)


def _read(fetch, url, parser=json.loads):
    try:
        return parser(fetch(url))
    except _FAILURES:
        return None


def _versions(fetch, base, group, artifact):
    root = _read(fetch, base + '/maven-metadata.xml', ElementTree.fromstring)
    if (root is None or root.tag != 'metadata' or root.findtext('groupId') != group
            or root.findtext('artifactId') != artifact):
        return set()
    return {tag.text for tag in root.findall('versioning/versions/version') if tag.text}


def _witness(release, source, platform, dependencies, note):
    return dict(release=release, source=source, platform=platform,
                dependencies=dependencies, note=note)


def _profile_setup(fetch, loader):
    base, preferred, maven, mapping = META[loader]
    route = 'fabric-loader' if loader == 'Ornithe' else 'loader'
    coordinate = 'org.quiltmc:quilt-loader' if loader == 'Quilt' else 'net.fabricmc:fabric-loader'
    games = {row['version'] for row in _read(fetch, base + '/game') or []
             if row.get('stable') is True and row.get('environment', '*') in ('*', 'client')}
    choices = [row['version'] for row in _read(fetch, base + '/' + route) or []
               if re.fullmatch(r'\d+\.\d+\.\d+', row['version'])
               and row.get('maven') == coordinate + ':' + row['version']]
    choices.sort(key=lambda v: (v == preferred, tuple(map(int, v.split('.')))), reverse=True)
    group, artifact = mapping.split(':')
    mappings = _versions(fetch, maven + '/' + group.replace('.', '/') + '/' + artifact, group, artifact)
    return base + '/' + route, games, choices[:2], coordinate, mapping, mappings


def _profile(fetch, loader, mc, metadata):
    base, games, builds, coordinate, mapping, mappings = metadata
    if mc not in games or not builds or not mappings:
        return
    if mc not in mappings and loader in ('Ornithe', 'Legacy Fabric'):
        return
    quilt = loader == 'Quilt'
    for build in builds:
        url = f'{base}/{mc}/{build}/profile/json'
        data = _read(fetch, url)
        if not data:
            continue
        parent = mc + '-vanilla' if loader == 'Ornithe' else mc
        main = ('org.quiltmc' if quilt else 'net.fabricmc') + '.loader.impl.launch.knot.KnotClient'
        libs = [lib['name'] for lib in data['libraries']]
        if (data.get('inheritsFrom') != parent or data.get('mainClass') != main
                or not all(isinstance(lib, str) for lib in libs)
                or [c for c in libs if c.startswith(coordinate + ':')] != [coordinate + ':' + build]):
            return
        deps = [mapping + ':' + mc]
        if quilt:
            deps.append('net.fabricmc:intermediary:' + mc)
        declared = {c for c in libs if ':intermediary:' in c or ':hashed:' in c
                    or ':calamus-intermediary:' in c}
        if mc in mappings:
            if set(deps) != declared:
                return
        else:
            # Unobfuscated profiles omit intermediary. Confirm Fabric Meta's
            # explicit empty mapping marker independently, also for Quilt.
            empty = _read(fetch, f"{META['Fabric'][0]}/loader/{mc}/{META['Fabric'][1]}")
            if (not empty or declared
                    or empty.get('intermediary', {}).get('maven') != 'net.fabricmc:intermediary:0.0.0'):
                return
            deps = []
        label = '上游客户端配置与精确映射一致' if deps else '上游客户端配置及无映射标记已核对'
        if loader == 'Ornithe':
            label += '，需 Ornithe Gen 1 基础配置'
        return _witness(build, url, loader, libs, label)


def _forge(fetch, games):
    grouped = _read(fetch, FORGE_INDEX) or {}
    versions = _versions(fetch, FORGE_MAVEN, 'net.minecraftforge', 'forge')
    for mc in sorted(games):
        for version in reversed(grouped.get(mc, [])):
            if (version in versions and version.startswith(mc + '-')
                    and re.fullmatch(r'[A-Za-z0-9._+-]+', version)):
                yield mc, _witness(version[len(mc)+1:], FORGE_INDEX, 'Forge', [],
                                   'Forge 官方游戏分组与 Maven 发行坐标交叉核对')
                break


def _neo_profiles(fetch):
    result = {}
    legacy = NEO_MAVEN + '/forge'
    for rev in _versions(fetch, legacy, 'net.neoforged', 'forge'):
        if re.fullmatch(r'\d+\.\d+\.\d+-\d+\.\d+\.\d+', rev):
            mc, build = rev.split('-')
            if mc not in result or tuple(map(int, build.split('.'))) > tuple(map(int, result[mc]['release'].split('.'))):
                result[mc] = _witness(build, legacy + '/maven-metadata.xml', 'NeoForge', [],
                                      'NeoForge 旧版官方坐标 net.neoforged:forge')
    versions = _versions(fetch, NEO_MAVEN + '/neoforge', 'net.neoforged', 'neoforge')
    return result, versions


def _neo_target(fetch, build):
    prefix = f'{NEO_MAVEN}/neoforge/{build}/neoforge-{build}'
    url = prefix + '.module'
    module = _read(fetch, url)
    if module is not None:
        component = module['component']
        if (component['group'], component['module'], component['version']) != ('net.neoforged','neoforge',build):
            return
        targets = {d['version']['requires'] for v in module['variants'] for d in v.get('dependencies', [])
                   if (d['group'], d['module']) == ('net.neoforged', 'neoform')}
        if len(targets) == 1:
            return targets.pop(), url
        if targets:
            return
    # Some early releases have no Gradle .module metadata. Only inspect
    # config.json inside the official userdev archive, without unpacking it.
    url = prefix + '-userdev.jar'
    with ZipFile(BytesIO(fetch(url))) as archive:
        info = archive.getinfo('config.json')
        if info.file_size > 512 * 1024:
            return
        config = json.loads(archive.read(info))
        if config.get('universal') != 'net.neoforged:neoforge:' + build + ':universal':
            return
        match = re.fullmatch(r'net\.neoforged:neoform:([^:@]+)@zip', config['mcp'])
        if match:
            return match[1], url


def _neo(fetch, mc, metadata):
    legacy, versions = metadata
    if mc in legacy:
        return legacy[mc]
    # Naming only narrows probes. It is never evidence of game compatibility.
    parts = list(map(int, mc.split('.')))
    if parts[0] == 1:
        parts.pop(0)
    if len(parts) == 1 or (len(parts) == 2 and not mc.startswith('1.')):
        parts.append(0)
    prefix = '.'.join(map(str,parts)) + '.'
    probes = [v for v in versions if v.startswith(prefix)
              and re.fullmatch(r'\d+(?:-beta)?', v[len(prefix):])]
    probes.sort(key=lambda v: ('-' not in v, int(v[len(prefix):].split('-')[0])), reverse=True)
    for build in probes[:2]:
        target = _neo_target(fetch, build)
        if target and re.fullmatch(re.escape(mc) + r'-\d+(?:\.\d+)?', target[0]):
            return _witness(build, target[1], 'NeoForge', ['net.neoforged:neoform:' + target[0]],
                            '按发行配置中的 NeoForm 开发依赖核对目标版本，非额外安装项')


def _lite(fetch):
    page = _read(fetch, LITE, lambda data: data.decode('utf-8', 'replace')) or ''
    # Old HTTP links are evidence of a published installer name only. Do not
    # open, upgrade or repackage them as downloadable files.
    for host, game_id, rev, caption in re.findall(
            r'<a\s+href="https?://(dl|jenkins)\.liteloader\.com/[^"]*/liteloader-installer-'
            r'(\d+\.\d+(?:\.\d+)?)-(\d+(?:-SNAPSHOT)?)\.jar"[^>]*>(.*?)</a>', page, re.S):
        if (host == 'jenkins') != rev.endswith('-SNAPSHOT'):
            continue
        # The site explicitly labels 1.8.0 and 1.9.0 installers as MC 1.8 and
        # 1.9. Only accept that spelling when printed on the *same* anchor.
        match = re.search(r'for Minecraft (\d+\.\d+(?:\.\d+)?)(?=<|\s|$)', caption)
        mc = match[1] if match else game_id
        if game_id in (mc, mc + '.0'):
            yield mc, _witness(game_id + '-' + rev, LITE, 'LiteLoader', [],
                               '官方安装器列表' + ('，快照' if host == 'jenkins' else '') + '，旧链接可用性待查')


def _github(fetch, repo):
    clean = repo == CLEAN
    feed = _read(fetch, 'https://api.github.com/repos/' + repo + '/releases' + ('/latest' if clean else ''))
    if not feed:
        return
    releases = [feed] if clean else feed
    for rel in releases:
        tag = rel['tag_name']
        if rel.get('draft') or not re.fullmatch(r'v?\d+(?:\.\d+)+(?:-[a-zA-Z0-9.]+)?', tag):
            continue
        version = tag.removeprefix('v')
        name = f'cleanroom-{version}-installer.jar' if clean else f'Rift-{version}.jar'
        if not any(a['name'] == name and a['state']=='uploaded' and a['size'] > 0 for a in rel['assets']):
            continue
        src = f'https://raw.githubusercontent.com/{repo}/{tag}/' + ('README.md' if clean else 'build.gradle')
        text = fetch(src).decode()
        release = f'https://github.com/{repo}/releases/tag/{tag}'
        if clean:
            game = re.search(r'Cleanroom is an ecosystem for Minecraft ([\d.]+),', text)
            java = re.search(r'Runs on modern Java versions \((\d+)\+\)', text)
            if game and java:
                return game[1], _witness(version, release, 'Cleanroom', ['Java ' + java[1] + '+'],
                                         '同标签 README 与安装器，Android 原生依赖待查')
        else:
            game = re.search(r"""minecraft\s*\{\s*version\s*=\s*['"]([\d.]+)['"]""", text)
            wrapper = re.search(r'net\.minecraft:launchwrapper:[\d.]+', text)
            if game and wrapper:
                return game[1], _witness(version, release, 'Rift', [wrapper[0]],
                                         '同标签 build.gradle 与客户端 JAR' + ('，预发布' if rel.get('prerelease') else ''))
        return


def collect(rows, fetch):
    """Map exact (game, loader) pairs to a release witness. Omitted = unconfirmed."""
    groups = {}
    for row in rows:
        if row['kind'] == 'Mod' and re.fullmatch(r'\d+\.\d+(?:\.\d+)?', row['mc']):
            groups.setdefault(row['loader'], set()).add(row['mc'])
    evidence = {}
    for loader, games in groups.items():
        try:
            if loader in META or loader == 'NeoForge':
                neo = loader == 'NeoForge'
                metadata = _neo_profiles(fetch) if neo else _profile_setup(fetch, loader)

                def check(mc):
                    try:
                        return mc, (_neo(fetch, mc, metadata) if neo else _profile(fetch, loader, mc, metadata))
                    except _FAILURES:
                        return mc, None

                with ThreadPoolExecutor(max_workers=4) as pool:
                    found = list(pool.map(check, sorted(games)))
            elif loader == 'Forge':
                found = _forge(fetch, games)
            elif loader == 'LiteLoader':
                found = _lite(fetch)
            elif loader in ('Cleanroom', 'Rift'):
                result = _github(fetch, CLEAN if loader == 'Cleanroom' else RIFT)
                found = [result] if result else []
            else:
                continue
            for mc, witness in found:
                if witness and mc in games:
                    evidence.setdefault((mc, loader), []).append(witness)
        except _FAILURES:
            continue
    return evidence
