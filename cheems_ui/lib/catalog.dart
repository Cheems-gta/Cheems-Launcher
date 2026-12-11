import 'dart:convert';
import 'package:http/http.dart' as http;

const manifestUrl = 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json';
const runtimeVersion = GameVersion('1.21.1', 'release', '2024-08-08T12:24:45+00:00',
  url: 'https://piston-meta.mojang.com/v1/packages/ff28881989ffb510d0a02b605b0aeff6aebc314b/1.21.1.json',
  sha1: 'ff28881989ffb510d0a02b605b0aeff6aebc314b',
);
const standaloneVersions = {'1.20.6', '1.21.1', '1.21.4'};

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
