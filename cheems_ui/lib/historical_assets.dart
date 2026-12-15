import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'game_install.dart';

// Old clients open resources by name. Give each instance private copies so
// writes from old game code cannot damage the shared content-addressed cache.
Future<void> prepareHistoricalAssets(Directory root, Directory target, GameFile index) async {
  final bytes = await File('${root.path}/${index.path}').readAsBytes();
  if (sha1.convert(bytes).toString() != index.hash) {
    throw const FormatException('旧版资源索引校验失败');
  }
  final data = jsonDecode(utf8.decode(bytes)) as Map<String,dynamic>;
  if (data['map_to_resources'] != true && data['virtual'] != true) {
    throw const FormatException('无法识别旧版资源目录');
  }
  final objects = data['objects'] as Map<String,dynamic>;
  final names = objects.keys.toList();
  final checked = <String>{};
  Future<void> ensureDirectory(Directory dir) async {
    if (checked.contains(dir.path) || dir.path == root.path) return;
    if (!dir.path.startsWith('${root.path}/') || dir.path.split('/').contains('..')) {
      throw const FormatException('实例目录无效');
    }
    await ensureDirectory(dir.parent);
    final type = await FileSystemEntity.type(dir.path, followLinks:false);
    if (type == FileSystemEntityType.notFound) {
      await dir.create();
    } else if (type != FileSystemEntityType.directory) {
      throw const FormatException('资源目录不可用');
    }
    checked.add(dir.path);
  }
  await ensureDirectory(target);
  for (final name in names) {
    if (name.split('/').any((p) => !RegExp(r'^[A-Za-z0-9_+@.-][A-Za-z0-9_+@. -]*$').hasMatch(p) ||
        p.endsWith('.') || p.endsWith(' '))) {
      throw const FormatException('旧版资源路径无效');
    }
    final hash = objects[name]['hash'] as String;
    if (!RegExp(r'^[0-9a-f]{40}$').hasMatch(hash)) throw const FormatException('资源哈希无效');
    final dest = File('${target.path}/$name');
    await ensureDirectory(dest.parent);
    final type = await FileSystemEntity.type(dest.path, followLinks:false);
    if (type == FileSystemEntityType.file) {
      if (await dest.length() == objects[name]['size'] &&
          (await sha1.bind(dest.openRead()).first).toString() == hash) continue;
    } else if (type != FileSystemEntityType.notFound) {
      throw const FormatException('旧版资源文件不可用');
    }
    final source = File('${root.path}/assets/objects/${hash.substring(0,2)}/$hash');
    final staging = await dest.parent.createTemp('.resource-');
    try {
      final file = await source.copy('${staging.path}/asset');
      if ((await sha1.bind(file.openRead()).first).toString() != hash) {
        throw const FormatException('旧版资源校验失败');
      }
      await file.rename(dest.path);
    } finally {
      await staging.delete(recursive:true);
    }
  }
}
