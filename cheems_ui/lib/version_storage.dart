import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'game_start_settings.dart';
import 'mod_loaders.dart';

// The old selected_game_version also recorded visits to the download page.
// Only a confirmed pick from the installed list can populate the home panel.
const homeVersionKey = 'cheems.home.installedSelection';
GameVersion? savedHomeVersion(SharedPreferences prefs, Set<String> installed) {
  final id = prefs.getString(homeVersionKey);
  return id != null && installed.contains(id) ? byVersionId[id] : null;
}

typedef SavedWorld = ({String source, String name, Directory folder, bool archived});

String instanceName(String game, String loader) {
  if (!byVersionId.containsKey(game) || (loader.isNotEmpty && !modLoaders.containsKey(loader) && loader!='optifine')) {
    throw const FormatException('无效的游戏实例');
  }
  return loader.isEmpty ? game : '$game-$loader';
}

String _name(FileSystemEntity item) => item.path.split(Platform.pathSeparator).last;
Future<FileSystemEntityType> _type(FileSystemEntity item) =>
    FileSystemEntity.type(item.path, followLinks:false);

class VersionStorage {
  final Directory root;
  final Future<bool> Function() gameRunning;
  VersionStorage(this.root, this.gameRunning);

  Future<void> _idle() async {
    if (await gameRunning()) throw const FileSystemException('请先退出游戏');
  }

  // Walk each existing parent without following symlinks. Never infer a
  // version from a prefix: 1.21, 1.21.1 and 1.21-pre1 are different installs.
  Future<Directory?> _directory(String relative, {bool create = false}) async {
    var dir = root;
    for (final part in relative.split('/')) {
      if (part.isEmpty || part == '..' || part == '.' || part.contains('\\')) {
        throw const FormatException('无效路径');
      }
      dir = Directory('${dir.path}/$part');
      final type = await _type(dir);
      if (type == FileSystemEntityType.notFound) {
        if (!create) return null;
        await dir.create();
      } else if (type != FileSystemEntityType.directory) {
        throw const FileSystemException('目录包含链接或文件，操作已停止');
      }
    }
    return dir;
  }

  static const savePaths = ['saves', '.minecraft/saves'];
  Future<void> uninstall(String game, SharedPreferences prefs) async {
    await _idle();
    final ids = [for (final loader in ['', ...modLoaders.keys, 'optifine']) instanceName(game,loader)];
    final version = await _directory('versions/$game');
    if (version == null) throw const FileSystemException('该版本已不存在');
    final targets = <Directory>[];
    final saves = <(String, Directory)>[];
    for (final id in ids) {
      final dir = await _directory('instances/$id');
      if (dir == null) continue;
      targets.add(dir);
      for (final path in savePaths) {
        final worlds = await _directory('instances/$id/$path');
        if (worlds != null) saves.add((id,worlds));
      }
    }
    final mods = await _directory('mod-library/$game');
    if (mods != null) targets.add(mods);
    // Move whole save directories on the same filesystem, even if a world
    // is incomplete. A failed move aborts before any instance is deleted.
    for (final (id, worlds) in saves) {
      final archive = (await _directory('world-archive/$id',create:true))!;
      final batch = await archive.createTemp('backup-');
      await worlds.rename('${batch.path}/saves');
    }
    for (final dir in targets) {
      await dir.delete(recursive:true);
    }
    for (final key in [
      'cheems.loader.$game', graphicsKey(game),
      if (game == '1.21.1') 'cheems.1.21.1.fabric',
      if (prefs.getString(homeVersionKey) == game) homeVersionKey,
      if (prefs.getString('selected_game_version') == game) 'selected_game_version',
    ]) {
      if (prefs.containsKey(key) && !await prefs.remove(key)) {
        throw const FileSystemException('版本设置未能清理，请重试');
      }
    }
    // Remove the install marker last so a failed cleanup can be retried.
    await version.delete(recursive:true);
  }

  Future<List<SavedWorld>> worlds() async {
    final result = <SavedWorld>[];
    Future<void> collect(String id, String path, bool archived) async {
      final saves = await _directory(path);
      if (saves == null) return;
      await for (final item in saves.list(followLinks:false)) {
        if (item is! Directory || _name(item).startsWith('.copy-')) continue;
        if (await _type(File('${item.path}/level.dat')) == FileSystemEntityType.file) {
          result.add((source:id, name:_name(item), folder:item, archived:archived));
        }
      }
    }
    for (final base in ['instances','world-archive']) {
      final parent = await _directory(base);
      if (parent == null) continue;
      await for (final dir in parent.list(followLinks:false)) {
        if (dir is! Directory) continue;
        final id = _name(dir);
        if (base == 'instances') {
          for (final path in savePaths) {
            await collect(id,'$base/$id/$path',false);
          }
        } else {
          await for (final batch in dir.list(followLinks:false)) {
            if (batch is Directory) await collect(id,'$base/$id/${_name(batch)}/saves',true);
          }
        }
      }
    }
    result.sort((a,b)=>a.name.compareTo(b.name));
    return result;
  }

  Future<String> copyWorld(SavedWorld world, String game, String loader) async {
    await _idle();
    final id = instanceName(game,loader);
    if (!world.archived && world.source == id) throw const FileSystemException('存档已在这个实例中');
    if (await _directory('versions/$game') == null) throw const FileSystemException('请先安装目标版本');
    final exists = (await worlds()).any((other)=>other.folder.path==world.folder.path &&
        world.source==other.source && world.name==other.name && world.archived==other.archived);
    if (!exists) throw const FileSystemException('原存档已变更，请重新打开存档库');
    final saves = (await _directory('instances/$id/saves',create:true))!;
    var name = world.name;
    for (var suffix=2; await _type(Directory('${saves.path}/$name'))!=FileSystemEntityType.notFound; suffix++) {
      name = '${world.name} ($suffix)';
    }
    final staging = await saves.createTemp('.copy-');
    try {
      await for (final item in world.folder.list(recursive:true,followLinks:false)) {
        final relative = item.path.substring(world.folder.path.length+1);
        final target = '${staging.path}/$relative';
        if (item is Link) throw const FileSystemException('存档含符号链接，无法安全复制');
        if (item is Directory) {
          await Directory(target).create(recursive:true);
        } else if (item is File && relative != 'session.lock') {
          await File(target).parent.create(recursive:true);
          await item.copy(target);
        }
      }
      await staging.rename('${saves.path}/$name');
      return name;
    } finally {
      if (await staging.exists()) await staging.delete(recursive:true);
    }
  }
}
