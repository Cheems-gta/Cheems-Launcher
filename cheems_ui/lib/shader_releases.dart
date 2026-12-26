import 'modrinth_client.dart';

// Game versions declared by the publishers for these exact Modrinth files.
const packGames = <String,Set<String>>{
  'UOovZBcu': {'26.3','26.2','26.1.2','26.1.1','26.1','1.21.11','1.21.10','1.21.9','1.21.8','1.21.7','1.21.6','1.21.5','1.21.4','1.21.3','1.21.2','1.21.1','1.21','1.20.6','1.20.5','1.20.4','1.20.3','1.20.2','1.20.1','1.20','1.19.4','1.19.3','1.19.2','1.19.1','1.19','1.18.2','1.18.1','1.18','1.17.1','1.17','1.16.5','1.16.4','1.16.3','1.16.2','1.16.1','1.16','1.15.2','1.15.1','1.15','1.14.4','1.14.3','1.14.2','1.14.1','1.14','1.13.2','1.13.1','1.13','1.12.2','1.12.1','1.12','1.11.2','1.11.1','1.11','1.10.2','1.10.1','1.10','1.9.4','1.9.3','1.9.2','1.9.1','1.9','1.8.9','1.8.8','1.8.7','1.8.6','1.8.5','1.8.4','1.8.3','1.8.2','1.8.1','1.8','1.7.10'},
  'fokAwHpM': {'26.3','26.2','26.1.2','26.1.1','26.1','1.21.11','1.21.10','1.21.9','1.21.8','1.21.7','1.21.6','1.21.5','1.21.4','1.21.3','1.21.2','1.21.1','1.21','1.20.6','1.20.5','1.20.4','1.20.3','1.20.2','1.20.1','1.20','1.19.4','1.19.3','1.19.2','1.19.1','1.19','1.18.2','1.18.1','1.18','1.17.1','1.17','1.16.5','1.16.4','1.16.3','1.16.2','1.16.1','1.16','1.15.2','1.15.1','1.15','1.14.4','1.14.3','1.14.2','1.14.1','1.14','1.13.2','1.13.1','1.13','1.12.2','1.12.1','1.12','1.11.2','1.11.1','1.11','1.10.2','1.10.1','1.10','1.9.4','1.9.3','1.9.2','1.9.1','1.9','1.8.9','1.8.8','1.8.7','1.8.6','1.8.5','1.8.4','1.8.3','1.8.2','1.8.1','1.8','1.7.10','26.4','26.4.1'},
};

/// Match the whole recipe, not just a shader's display name. The metadata
/// snapshot is refreshed from Modrinth by audit/loader_matrix/shaders.py.
/// Existing installs, manual OptiFine imports and pack ZIPs are independent.
bool acceptsShaderRecipe(String game, String loader, List files, Map metadata) {
  const iris = 'YL57xq9U', oculus = 'GchcoXML';
  final versions = <String, String>{};
  for (final pin in files) {
    if (pin is! Map || pin['file'] is! Map) return false;
    final pid = pin['project_id'], id = pin['id'];
    if (pid is! String || id is! String || versions.containsKey(pid)) return false;
    final release = metadata[id], hashes = pin['file']['hashes'];
    if (release is! ModJson || release['project_id'] != pid ||
        hashes is! Map || hashes['sha512'] is! String ||
        hashes['sha512'] != release['sha512'] ||
        release['game_versions'] is! List || release['loaders'] is! List ||
        release['dependencies'] is! List) return false;
    // The existing Quilt bridge can supply Fabric API and Sodium as Fabric
    // libraries. This exception never turns a Fabric-only engine into a Quilt one.
    final bridge = loader == 'quilt' && (pid == 'P7dR8mSH' || pid == 'AANobbMI');
    if (!isCompatibleModVersion(release, game, loader) &&
        !(bridge && isCompatibleModVersion(release, game, 'fabric'))) return false;
    versions[pid] = id;
  }
  if (loader.isEmpty || versions.containsKey(iris) == versions.containsKey(oculus)) {
    return false;
  }
  for (final id in versions.values) {
    for (final rule in metadata[id]['dependencies'] as List) {
      if (rule is! Map || rule['project_id'] is! String) return false;
      final actual = versions[rule['project_id']];
      final matches = actual != null && (rule['version_id'] == null || rule['version_id'] == actual);
      if (rule['dependency_type'] == 'required') {
        if (!matches) return false;
      } else if (rule['dependency_type'] != 'incompatible' || matches) {
        return false;
      }
    }
  }
  return true;
}

// The upstream NeoForge TOML requires Embeddium even though the release API
// advertises no required projects. Only this verified pair has been reviewed.
bool validNeoPair(List files) {
  if(files.length!=2) return false;
  final expected = <String,(String,String)>{
    'sk9rgfiA': ('J7b96IEd','d073cf52dcf2aeec3ac9f746d4571c7b4b1ad746fa11d4bcc5a21a264ae3119ac6d341d08cc9a70042cf0ddffc3b3ef3329ed30217035d4551c9d6788b6dc1e6'),
    'ndV543Q3': ('ZMibIRkN','cbb4c580ad0ad43b8dfd22cfdbff8fbef8712e6503a9783eed3049b6a54966624a75568a60ecc8a3e2014ac3c4399f08cebc96cfcd9e03684b349ad4dc5cf181'),
  };
  for(final entry in files){
    if(entry is! ModJson || entry['file'] is! Map ||
        entry['game_versions'] is! List || entry['loaders'] is! List ||
        !isCompatibleModVersion(entry,'1.21.1','neoforge')) return false;
    final actual=expected.remove(entry['project_id']);
    final hashes=entry['file']['hashes'];
    if(actual==null || actual.$1!=entry['id'] || hashes is! Map ||
        hashes['sha512']!=actual.$2) return false;
  }
  return expected.isEmpty;
}
