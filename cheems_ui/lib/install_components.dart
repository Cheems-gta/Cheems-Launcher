import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'catalog.dart' show loaderVersions;
import 'optifine.dart';
import 'standalone_shader.dart';
import 'shader_releases.dart';

import 'mod_center.dart' show saveShaderPack;
import 'modrinth_client.dart';

const _channel = MethodChannel('win.cheems/mod-library');
const packNames = ['BSL', 'Complementary Reimagined'];
const fabricApi = 'Fabric API', quiltApi = 'Quilt API';

String componentFile(ModJson item) => item['file']['filename'] as String;
String componentVersion(ModJson item) => (item['version'] as String?) ??
    componentFile(item).replaceFirst(RegExp(r'\.(jar|zip)$'), '');

class ComponentCatalog {
  final Map items, shaders, alternatives;
  ComponentCatalog(this.items, this.shaders, [this.alternatives=const {}]);

  static Future<ComponentCatalog> read() async {
    Future<Map> readMap(String file) async =>
        jsonDecode(await rootBundle.loadString('assets/forge/$file.json')) as Map;
    final recipes = await readMap('shaders');
    final metadata = await readMap('shader-metadata');
    // Only filter new automatic installs. Never rewrite local files or instances.
    recipes.removeWhere((key, files) {
      final parts = (key as String).split('-');
      return parts.length != 2 || files is! List ||
          !acceptsShaderRecipe(parts[0], parts[1], files, metadata);
    });
    final alternatives=await readMap('neoculus');
    alternatives.removeWhere((key,files)=>key!='1.21.1-neoforge' ||
        files is! List || !validNeoPair(files));
    return ComponentCatalog({
      ...await readMap('components'),
      ...await readMap('snapshot-components'),
    }, recipes, alternatives);
  }

  ComponentPlan plan(String game, String loader) {
    final key = '$game-$loader';
    final options = Map.of((items[key] as Map?) ?? const {});
    // Offer ZIP downloads independently of a bundled engine. Never infer engine support from a pack.
    if(loader.isNotEmpty) {
      for(final name in packNames) {
        final candidate = items['1.21.1-fabric']?[name] as List?;
        if(!options.containsKey(name) && candidate!=null && candidate.isNotEmpty && packGames[candidate.first['id']]?.contains(game)==true) {
          options[name]=[candidate.first];
        }
      }
    }
    return ComponentPlan(game, loader, {
      for (final e in options.entries) e.key as String: (e.value as List).cast<ModJson>(),
    }, ((shaders[key] as List?) ?? const []).cast<ModJson>(),
       ((alternatives[key] as List?) ?? const []).cast<ModJson>());
  }
}

// An installation request adds files. It never removes the user's existing mods.
class ComponentPlan {
  final String game, loader;
  final Map<String,List<ModJson>> options;
  final List<ModJson> _defaults, neoFiles;
  bool neoSelected=false;
  List<ModJson> get engineFiles => neoSelected ? neoFiles : _defaults;
  void chooseNeo() {
    if (neoFiles.isEmpty) throw const FormatException('无匹配的 NeOculus 发行');
    selectShader(false,null);
    engine=true;
    neoSelected=true;
  }
  final selected = <String, ModJson>{};
  XFile? optiFine;
  bool get independent => loader=='optifine' && shaderInstallers.containsKey(game);
  Map<String,String> get forgeFiles {
    if (loader!='forge') return const {};
    final versions=loaderVersions(game,loader);
    return {
      for (final file in (optiFineFiles[game]??const <String,String>{}).entries)
        if (forgeOptiFineSha256.containsKey(file.key) &&
            versions.any((v)=>file.value=='Forge $v')) file.key:file.value,
    };
  }
  Map<String,String> matchingFiles(String revision) {
    if(loader!='forge') return const {};
    final build=revision.isEmpty?loaderVersions(game,loader).firstOrNull:revision;
    return Map.of(forgeFiles)..removeWhere((_,v)=>v!='Forge $build');
  }
  bool get supportsOptiFine => independent || forgeFiles.isNotEmpty;
  void chooseOptiFine(XFile file,{String revision = ''}) {
    if(!supportsOptiFine || (!independent && !matchingFiles(revision).containsKey(file.name))) {
      throw FormatException('请选择官网提供的 $game 版 OptiFine JAR');
    }
    neoSelected=false;
    optiFine=file;
    engine=false;
    if(engineFiles.isNotEmpty) pack=null;
  }

  void selectShader(bool enabled,String? name) {
    if(enabled && _defaults.isEmpty) throw const FormatException('此实例没有匹配的光影引擎');
    neoSelected=false;
    optiFine=null;
    engine=enabled;
    pack=name;
  }

  bool engine = false;
  String? pack;
  ComponentPlan(this.game, this.loader, this.options, this._defaults,[this.neoFiles=const []]);

  String get engineName => neoSelected ? 'NeOculus' : defaultEngineName;
  String get defaultEngineName => _defaults.any((i) =>
      componentFile(i).toLowerCase().startsWith('oculus-')) ? 'Oculus' : 'Iris';
  Iterable<String> get mods => options.keys.where((k) => !packNames.contains(k));
  Iterable<String> get packs => packNames.where(options.containsKey);
  bool get pending => selected.isNotEmpty || engine || optiFine!=null || pack!=null;
  bool get needsApi => selected.containsKey('Architectury API') && options.containsKey(fabricApi);
  bool get bundledApi => engine && engineFiles.any((v) => v['project_id'] == 'P7dR8mSH');

  void choose(String key, ModJson? item) {
    if (item == null) {
      selected.remove(key);
      return;
    }
    if (key == quiltApi) selected.remove(fabricApi);
    if (key == fabricApi) selected.remove(quiltApi);
    selected[key] = item;
  }

  List<ModJson> get jars {
    final files = <String,ModJson>{};
    void include(ModJson item) {
      final id = item['project_id'] as String;
      if (files.containsKey(id) && files[id]!['id'] != item['id']) {
        throw const FormatException('所选组件需要不同版本的前置 Mod');
      }
      files[id] = item;
    }
    if (engine) {
      for (final item in engineFiles) {
        if (item['project_id'] == 'P7dR8mSH' &&
            (selected.containsKey(fabricApi) || selected.containsKey(quiltApi))) continue;
        include(item);
      }
    }
    for (final item in selected.values) {
      include(item);
    }
    if (needsApi && !selected.containsKey(quiltApi) && !files.containsKey('P7dR8mSH')) {
      include(options[fabricApi]!.first);
    }
    return files.values.toList();
  }

  Future<void> install(Directory root, ModrinthClient client, void Function(String) report,{String revision=''}) async {
    if (independent) {
      if (engine || selected.isNotEmpty) throw const FormatException('独立光影实例不加载 Mod');
      report('校验独立光影引擎');
      await verifyShaderInstaller(root,game,input:optiFine);
    }
    if (!pending) return;
    final args = {'game':game, 'loader':loader};
    final existing = await _channel.invokeListMethod<String>('list', {'game':game}) ?? [];
    final targets = jars;
    final local = independent ? null : optiFine;
    if(local!=null && (!supportsOptiFine || engine ||
        !matchingFiles(revision).containsKey(local.name))) throw const FormatException('光影加载器选择冲突');

    final current = existing.where((path) => path.startsWith('$loader/'))
        .map((path) => path.substring(loader.length + 1)).toList();
    for (final item in targets) {
      final name = componentFile(item);
      final prefix = name.split('-').first.toLowerCase();
      final prefixes = {'fabric','qfapi'}.contains(prefix)
          ? ['fabric-api-', 'qfapi-'] : ['$prefix-'];
      for (final previous in current) {
        if (previous != name && prefixes.any(previous.toLowerCase().startsWith)) {
          throw FormatException('已存在 $previous。请先在「本地 Mod」中核对，未覆盖文件。');
        }
      }
    }
    final paths = <String>[];
    for (final item in targets) {
      report('准备 ${componentFile(item)}');
      paths.add((await client.download(item,item['file'] as ModJson,(_){ })).path);
    }
    File? zip;
    if (pack != null) {
      final item = options[pack]!.first;
      report('下载光影包 ${componentFile(item)}');
      zip = await client.download(item,item['file'] as ModJson,(_){ },extension:'.zip');
      await saveShaderPack(root,game,loader,zip);
    }
    // Android checks each mod manifest and rolls back new JARs on a failed batch.
    Directory? stage;
    try {
      if(local!=null) {
        final size=await local.length();
        if(size<=0 || size>maxModFileSize) throw const FormatException('OptiFine 文件大小异常');
        final cache=await (await client.cacheRoot()).create(recursive:true);
        stage=await cache.createTemp('.optifine-');
        final path='${stage.path}/${local.name}';
        await local.saveTo(path);
        final digest=forgeOptiFineSha256[local.name];
        if(digest==null || (await sha256.bind(File(path).openRead()).first).toString()!=digest) {
          throw const FormatException('OptiFine 文件校验失败，请重新选择官网原文件');
        }
        paths.add(path);
      }
      if (paths.isNotEmpty) await _channel.invokeMethod<int>('import', {...args, 'files':paths,
        if(local!=null) 'optifine':local.name});
    } finally {
      try {await stage?.delete(recursive:true);} on FileSystemException { /* Cache cleanup may be retried. */ }
    }
    if (zip != null && (engine || local!=null || independent)) {
      await _channel.invokeMethod<bool>('selectShader', {...args, 'name':zip.uri.pathSegments.last});
    }
  }
}
