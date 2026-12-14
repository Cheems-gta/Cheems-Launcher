import 'loader_revisions.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

const manifestUrl = 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json';
const runtimeVersion = GameVersion('1.21.1', 'release', '2024-08-08T12:24:45+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/c3450e3aea95635510c29b470bb2b720023876e5/1.21.1.json', sha1: 'c3450e3aea95635510c29b470bb2b720023876e5');
const cachedVersions = [
  GameVersion('1.21.11', 'release', '2025-12-09T12:23:30+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/0cf08675e8ca56593f47d784776cb6cd39d1fde6/1.21.11.json', sha1: '0cf08675e8ca56593f47d784776cb6cd39d1fde6'),
  GameVersion('1.21.10', 'release', '2025-10-07T09:17:23+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/71b12df43a706cc1b20ec9867ed1f1c7e2e662a3/1.21.10.json', sha1: '71b12df43a706cc1b20ec9867ed1f1c7e2e662a3'),
  GameVersion('1.21.9', 'release', '2025-09-30T11:58:43+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/660fcdf3c1dcbf8df054b494d60c5f3a0a4b6c78/1.21.9.json', sha1: '660fcdf3c1dcbf8df054b494d60c5f3a0a4b6c78'),
  GameVersion('1.21.8', 'release', '2025-07-17T12:04:02+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/87eec4007b40f5ce0bd07dc225efe6105655182c/1.21.8.json', sha1: '87eec4007b40f5ce0bd07dc225efe6105655182c'),
  GameVersion('1.21.7', 'release', '2025-06-30T09:32:16+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/226edc49a34d153ba85aa08abbe117b9bbcbe796/1.21.7.json', sha1: '226edc49a34d153ba85aa08abbe117b9bbcbe796'),
  GameVersion('1.21.6', 'release', '2025-06-17T11:10:28+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9cecb1123b117baef412745c7b783dc152cec0ae/1.21.6.json', sha1: '9cecb1123b117baef412745c7b783dc152cec0ae'),
  GameVersion('1.21.5', 'release', '2025-03-25T12:14:58+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/8d3aa4869773883e9fc2e486cf2547194cff444c/1.21.5.json', sha1: '8d3aa4869773883e9fc2e486cf2547194cff444c'),
  GameVersion('1.21.4', 'release', '2024-12-03T10:12:57+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/f667453e874c99bf190dc5c4233def1e66cc1aa0/1.21.4.json', sha1: 'f667453e874c99bf190dc5c4233def1e66cc1aa0'),
  GameVersion('1.21.3', 'release', '2024-10-23T12:28:15+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/e6ab06dc5d2bfd9e2e9cb1b7fe718246b79db670/1.21.3.json', sha1: 'e6ab06dc5d2bfd9e2e9cb1b7fe718246b79db670'),
  GameVersion('1.21.2', 'release', '2024-10-22T09:58:55+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/545a840bfb5beec5a6b4808fc6aa7d288c656fef/1.21.2.json', sha1: '545a840bfb5beec5a6b4808fc6aa7d288c656fef'),
  runtimeVersion,
  GameVersion('1.21', 'release', '2024-06-13T08:24:03+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/54a701286f1497d9781f97095f3b5ad0bf027c4d/1.21.json', sha1: '54a701286f1497d9781f97095f3b5ad0bf027c4d'),
  GameVersion('1.20.6', 'release', '2024-04-29T12:40:45+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/72665eac9bc85bb54b50a2d6c820e07ccf2c4113/1.20.6.json', sha1: '72665eac9bc85bb54b50a2d6c820e07ccf2c4113'),
  GameVersion('1.20.5', 'release', '2024-04-23T11:54:12+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/ec54ee2340a22f27bc87586f761fdafd9f965b33/1.20.5.json', sha1: 'ec54ee2340a22f27bc87586f761fdafd9f965b33'),
  GameVersion('1.20.4', 'release', '2023-12-07T12:56:20+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/2a73e00c6b7ac239784f0c5c4a2450e5b47f916c/1.20.4.json', sha1: '2a73e00c6b7ac239784f0c5c4a2450e5b47f916c'),
  GameVersion('1.20.3', 'release', '2023-12-04T12:10:32+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/f29d6d30ed72e39ada3d2fcde3c3ee61f0b42d23/1.20.3.json', sha1: 'f29d6d30ed72e39ada3d2fcde3c3ee61f0b42d23'),
  GameVersion('1.20.2', 'release', '2023-09-20T09:02:57+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/4fef343524a8b6120fac46c841bbdb010bcb7074/1.20.2.json', sha1: '4fef343524a8b6120fac46c841bbdb010bcb7074'),
  GameVersion('1.20.1', 'release', '2023-06-12T13:25:51+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/da2429a8f122eb71e48cf7f70a996536fba55088/1.20.1.json', sha1: 'da2429a8f122eb71e48cf7f70a996536fba55088'),
  GameVersion('1.20', 'release', '2023-06-02T08:36:17+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/17be980ec4b67a29b91ad7bf7317fd348bf4c117/1.20.json', sha1: '17be980ec4b67a29b91ad7bf7317fd348bf4c117'),
  GameVersion('1.19.4', 'release', '2023-03-14T12:56:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/d6fef583984b840e77e4fae13db842a9a650b10d/1.19.4.json', sha1: 'd6fef583984b840e77e4fae13db842a9a650b10d'),
  GameVersion('1.19.3', 'release', '2022-12-07T08:17:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/4a9373b42acbf4d839595cc4df4272e2382bc3bb/1.19.3.json', sha1: '4a9373b42acbf4d839595cc4df4272e2382bc3bb'),
  GameVersion('1.19.2', 'release', '2022-08-05T11:57:05+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/9ffd2bd611f007a11d9f1429f74b3d01bb8e84eb/1.19.2.json', sha1: '9ffd2bd611f007a11d9f1429f74b3d01bb8e84eb'),
  GameVersion('1.19.1', 'release', '2022-07-27T09:25:33+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/68a9d61fb59bdff45833070b0bd0cbf2aabb39a4/1.19.1.json', sha1: '68a9d61fb59bdff45833070b0bd0cbf2aabb39a4'),
  GameVersion('1.19', 'release', '2022-06-07T09:42:18+00:00',
    url: 'https://piston-meta.mojang.com/v1/packages/a78840abb2308ea20e02f1092dffc410b771379c/1.19.json', sha1: 'a78840abb2308ea20e02f1092dffc410b771379c'),
];

// Only release profiles with pinned game manifests and loader mappings can launch.
final standaloneVersions = Set<String>.unmodifiable(cachedVersions.map((v) => v.id));
const loaders = {'fabric':'Fabric 0.16.14', 'quilt':'Quilt 0.28.1'};

// Profile names and loader versions are checked against the pinned installer recipes.
const forgeLoaders = <String,Map<String,String>>{
  '1.19': {'forge':'Forge 41.1.0'},
  '1.19.1': {'forge':'Forge 42.0.9'},
  '1.19.2': {'forge':'Forge 43.4.0'},
  '1.19.3': {'forge':'Forge 44.1.0'},
  '1.19.4': {'forge':'Forge 45.4.0'},
  '1.20': {'forge':'Forge 46.0.14'},
  '1.20.1': {'forge':'Forge 47.4.0', 'neoforge':'NeoForge 47.1.106'},
  '1.20.2': {'forge':'Forge 48.1.0', 'neoforge':'NeoForge 20.2.93'},
  '1.20.3': {'forge':'Forge 49.0.2', 'neoforge':'NeoForge 20.3.8-beta'},
  '1.20.4': {'forge':'Forge 49.2.13', 'neoforge':'NeoForge 20.4.253'},
  '1.20.5': {'neoforge':'NeoForge 20.5.21-beta'},
  '1.20.6': {'forge':'Forge 50.2.14', 'neoforge':'NeoForge 20.6.144'},
  '1.21': {'forge':'Forge 51.0.33', 'neoforge':'NeoForge 21.0.167'},
  '1.21.1': {'forge':'Forge 52.1.20', 'neoforge':'NeoForge 21.1.172'},
  '1.21.10': {'forge':'Forge 60.1.18', 'neoforge':'NeoForge 21.10.64'},
  '1.21.11': {'forge':'Forge 61.2.4', 'neoforge':'NeoForge 21.11.48'},
  '1.21.2': {'neoforge':'NeoForge 21.2.1-beta'},
  '1.21.3': {'forge':'Forge 53.1.16', 'neoforge':'NeoForge 21.3.100'},
  '1.21.4': {'forge':'Forge 54.1.22', 'neoforge':'NeoForge 21.4.161'},
  '1.21.5': {'forge':'Forge 55.1.18', 'neoforge':'NeoForge 21.5.101'},
  '1.21.6': {'forge':'Forge 56.0.9', 'neoforge':'NeoForge 21.6.20-beta'},
  '1.21.7': {'forge':'Forge 57.0.3', 'neoforge':'NeoForge 21.7.25-beta'},
  '1.21.8': {'forge':'Forge 58.1.26', 'neoforge':'NeoForge 21.8.57'},
  '1.21.9': {'forge':'Forge 59.0.5', 'neoforge':'NeoForge 21.9.16-beta'},
};
bool modernFabric(String game) => const {'1.21.6','1.21.7','1.21.8','1.21.9','1.21.10','1.21.11'}.contains(game);
Map<String,String> loadersFor(String game) => !standaloneVersions.contains(game) ? {} : {
  ...loaders,
  if(modernFabric(game)) 'fabric':'Fabric 0.18.4',
  ...?forgeLoaders[game],
};

// Some GLES drivers produce a broken title screen with the 1.21.6+ GUI pipeline.
const graphicsPreview = <String>{'1.21.6','1.21.7','1.21.8','1.21.9','1.21.10','1.21.11'};

List<GameVersion> displayedReleases(List<GameVersion> versions, String query) {
  final matches = versions.where((v) => v.id.contains(query.trim())).toList();
  return [
    ...matches.where((v) => v.id == runtimeVersion.id),
    ...matches.where((v) => v.id != runtimeVersion.id && !graphicsPreview.contains(v.id)),
    ...matches.where((v) => graphicsPreview.contains(v.id)),
  ];
}

class GameVersion {
  final String id, kind, releaseTime, url, sha1;
  const GameVersion(this.id, this.kind, this.releaseTime, {this.url = '', this.sha1 = ''});
  factory GameVersion.fromJson(Map<String, dynamic> json) => GameVersion(
    json['id'] as String, json['type'] as String, json['releaseTime'] as String, url: json['url'] as String? ?? '', sha1: json['sha1'] as String? ?? '');
}
class Catalog {
  final String release, snapshot;
  final List<GameVersion> versions;
  const Catalog(this.release, this.snapshot, this.versions);
  factory Catalog.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final latest = json['latest'] as Map<String, dynamic>;
    return Catalog(latest['release'] as String, latest['snapshot'] as String,
      (json['versions'] as List).map((v) => GameVersion.fromJson(v as Map<String, dynamic>)).toList());
  }
  List<GameVersion> search(String query, bool releasesOnly) => versions.where((v) =>
    (!releasesOnly || v.kind == 'release') && v.id.toLowerCase().contains(query.trim().toLowerCase())).toList();
}
Future<Catalog> fetchCatalog() async {
  final client = http.Client();
  try {
    final response = await client.get(Uri.parse(manifestUrl)).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
    return Catalog.parse(response.body);
  } finally { client.close(); }
}

// The first revision preserves the previously tested launch recipe.
List<String> loaderVersions(String game, String loader) {
  final base = loadersFor(game)[loader];
  if (base == null) return const [];
  return [
    base.split(' ').last,
    if (loader == 'fabric') ...[
      if (!modernFabric(game)) '0.18.4',
      for (final v in fabricRevisions)
        if (!modernFabric(game) || v.startsWith('0.20.') ||
            v.startsWith('0.19.') || v == '0.18.6' || v == '0.18.5') v,
    ] else if (loader == 'quilt')
      ...quiltRevisions
    else
      ...?additionalForgeVersions['$game-$loader'],
  ];
}

String loaderLabel(String game, String loader, String revision) {
  final base = loadersFor(game)[loader];
  if (base == null) return '原版';
  return revision.isEmpty ? base : '${base.split(' ').first} $revision';
}
