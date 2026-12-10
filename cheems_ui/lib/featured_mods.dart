const sodiumProject = <String, dynamic>{
  'project_id': 'AANobbMI',
  'slug': 'sodium',
  'title': 'Sodium',
  'author': 'CaffeineMC',
  'description': '提高游戏帧率并改善渲染性能。',
  'icon_asset': 'assets/project_icons/sodium.webp',
  'screenshots': [
    (
      'https://cdn.modrinth.com/data/AANobbMI/images/d84313e6f57dc9e7896961dbd2dfc2689d482758_350.webp',
      '水下光照',
    ),
    (
      'https://cdn.modrinth.com/data/AANobbMI/images/6b0e58705156ba67a6d97a74b9f9ac05da69f502_350.webp',
      '生物群系颜色过渡',
    ),
  ],
};

const projectE = <String, dynamic>{
  'project_id': 'curseforge:projecte',
  'slug': 'projecte',
  'title': 'ProjectE',
  'localized_title': '等价交换重制版',
  'description': '用 EMC 转化和交换物品的等价交换模组。',
  'curseforge': 'projecte',
  'icon_asset': 'assets/project_icons/projecte.png',
  'screenshots': [
    (
      'https://media.forgecdn.net/attachments/23/417/screen2.png',
      'ProjectE 游戏画面 1',
    ),
    (
      'https://media.forgecdn.net/attachments/23/416/screen1.png',
      'ProjectE 游戏画面 2',
    ),
  ],
};

class PublisherFile {
  const PublisherFile(this.id, this.game, this.loader, this.fileName, this.sha256);

  final int id;
  final String game;
  final String loader;
  final String fileName;
  final String sha256;

  Uri get cdnUri => Uri.https('mediafilez.forgecdn.net',
      '/files/${id ~/ 1000}/${id % 1000}/$fileName');

  Uri downloadUri(String slug) =>
      Uri.https('www.curseforge.com', '/minecraft/mc-mods/$slug/download/$id');

  bool matches(String name) =>
      name.toLowerCase().replaceFirst(RegExp(r' \(\d+\)\.jar$'), '.jar') ==
      fileName.toLowerCase();
}

const projectEFiles = [
  PublisherFile(6611984, '1.21.1', 'neoforge', 'ProjectE-1.21.1-PE1.1.0.jar',
      'fec9389d8b70fcf87331a0bcc41b78ada79c1e6326ef02a7bb6db9a1d5a4c48b'),
  PublisherFile(4901949, '1.20.1', 'forge', 'ProjectE-1.20.1-PE1.0.1.jar',
      'f51f387e56307e7cda26915ca0c789760d85e97a8b40b8bfa0988be66371d018'),
  PublisherFile(4860858, '1.19.2', 'forge', 'ProjectE-1.19.2-PE1.1.0.jar',
      '8dcbb2f30e6350e31a5b14b902a9c4b0e5d47f0e82eb99e374b333ce1a2ccec5'),
];

// Search results from Modrinth and the local catalog need not carry icon_asset.
// Match the exact publisher project identifiers/slugs on every rendering path.
String? featuredIconAsset(Map<String, dynamic> item) {
  final id = item['project_id']?.toString().toLowerCase();
  final slug = item['slug']?.toString().toLowerCase();
  final curse = item['curseforge']?.toString().toLowerCase();
  if (id == 'aanobbmi' || slug == 'sodium') return 'assets/project_icons/sodium.webp';
  if (id == 'curseforge:projecte' || slug == 'projecte' || curse == 'projecte') {
    return 'assets/project_icons/projecte.png';
  }
  return null;
}
