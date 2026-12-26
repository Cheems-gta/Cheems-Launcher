import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'mod_loaders.dart';

const modrinthAgent =
    'Cheems-gta/Cheems-Launcher (https://github.com/Cheems-gta/Cheems-Launcher)';
const maxModFileSize = 256 * 1024 * 1024;
typedef ModJson = Map<String, dynamic>;

bool hasModExtension(String name, String? extension) {
  final lower = name.toLowerCase();
  return extension == null
      ? lower.endsWith('.jar') || lower.endsWith('.litemod')
      : lower.endsWith(extension);
}

String modrinthSegment(String value) {
  if (!RegExp(r'^[A-Za-z0-9_.+-]{1,100}$').hasMatch(value) ||
      value == '.' ||
      value == '..') {
    throw const FormatException('无效的项目标识');
  }
  return value;
}

String modrinthFileName(String value, {String? extension}) {
  if (value.length > 184 ||
      value.length < 5 ||
      !hasModExtension(value, extension) ||
      RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(value)) {
    throw const FormatException('文件名或扩展名无效');
  }
  return value;
}

Uri modrinthApi(String path, [Map<String, String>? params]) =>
    Uri.https('api.modrinth.com', '/v2$path', params);

String apiLoader(String id) => id=='legacyfabric' ? 'legacy-fabric' : id;
String localLoader(String id) => id=='legacy-fabric' ? 'legacyfabric' : id;

Uri modrinthVersions(String project, String game, String loader) =>
    modrinthApi('/project/${modrinthSegment(project)}/version', {
      if (game.isNotEmpty) 'game_versions': jsonEncode([game]),
      if (loader.isNotEmpty) 'loaders': jsonEncode([apiLoader(loader)]),
    });

bool isCompatibleModVersion(ModJson version, String game, String loader) =>
    (version['game_versions'] as List).contains(game) &&
    (loader.isEmpty || (version['loaders'] as List).contains(apiLoader(loader)));

ModJson? primaryModFile(ModJson version, {String? extension}) {
  final jars = (version['files'] as List).cast<ModJson>().where(
    (file) => hasModExtension(file['filename'] as String, extension),
  );
  return jars.where((file) => file['primary'] == true).firstOrNull ??
      jars.firstOrNull;
}

class ModrinthClient {
  ModrinthClient({http.Client? client}) : client = client ?? http.Client();

  final http.Client client;
  void close() => client.close();
  Future<dynamic> jsonGet(Uri uri) async {
    final response = await client
        .get(
          uri,
          headers: {'User-Agent': modrinthAgent, 'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException('Modrinth HTTP ${response.statusCode}');
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  Future<Directory> cacheRoot() async {
    final root = await getApplicationSupportDirectory();
    return Directory('${root.path}/mod-cache');
  }

  Future<List<ModJson>> dependencyTree(
    ModJson root,
    String game,
    String targetLoader,
  ) async {
    final resolved = <String, ModJson>{};
    Future<void> visit(ModJson version) async {
      final id = version['project_id'] as String;
      if (resolved.containsKey(id)) {
        if (resolved[id]!['id'] != version['id']) {
          throw FormatException('依赖版本冲突（$id）');
        }
        return;
      }
      if (resolved.length >= 64 ||
          !isCompatibleModVersion(version, game, targetLoader) ||
          primaryModFile(version) == null) {
        throw FormatException(
          '缺少适用于 $game / ${modLoaders[targetLoader]} 的必需文件（$id）',
        );
      }
      resolved[id] = version;
      final dependencies = (version['dependencies'] as List? ?? [])
          .cast<ModJson>();
      // Resolve explicitly pinned versions before dependencies without a fixed version.
      for (final pinned in [true, false]) {
        for (final dependency in dependencies.where(
          (d) =>
              d['dependency_type'] == 'required' &&
              (d['version_id'] != null) == pinned,
        )) {
          final versionId = dependency['version_id'] as String?;
          final projectId = dependency['project_id'] as String?;
          if (versionId != null) {
            final existing = resolved[projectId];
            if (existing != null && existing['id'] == versionId) continue;
            final matched = await jsonGet(
              modrinthApi('/version/${modrinthSegment(versionId)}'),
            ) as ModJson;
            if (matched['id'] != versionId || (projectId != null && matched['project_id'] != projectId)) {
              throw const FormatException('依赖项目标识与文件不符');
            }
            await visit(matched);
          } else if (projectId != null) {
            if (resolved.containsKey(projectId)) continue;
            final data = await jsonGet(
              modrinthVersions(projectId, game, targetLoader),
            ) as List;
            final choices = data.cast<ModJson>().where(
              (v) =>
                  v['project_id']==projectId &&
                  isCompatibleModVersion(v, game, targetLoader) &&
                  primaryModFile(v) != null,
            );
            final matched =
                choices
                    .where((v) => v['version_type'] == 'release')
                    .firstOrNull ??
                choices.firstOrNull;
            if (matched == null)
              throw FormatException('找不到兼容的必需依赖（$projectId）');
            await visit(matched);
          } else {
            throw const FormatException('有必需依赖未提供下载信息');
          }
        }
      }
    }

    await visit(root);
    // Only after required dependencies have been resolved is the full set known.
    for (final item in resolved.values) {
      for (final rule in (item['dependencies'] as List? ?? const []).cast<ModJson>()) {
        if (rule['dependency_type']!='incompatible') continue;
        final project=rule['project_id'], version=rule['version_id'];
        if (project==null && version==null) continue;
        for (final other in resolved.values) {
          if ((project==null || other['project_id']==project) &&
              (version==null || other['id']==version)) {
            throw FormatException('发行文件冲突（${item["project_id"]} 与 ${other["project_id"]}），已停止安装');
          }
        }
      }
    }
    return resolved.values.toList();
  }

  Future<File> download(
    ModJson version,
    ModJson file,
    void Function(double) report, {
    String? extension,
    bool world = false,
  }) async {
    final id = modrinthSegment(version['project_id'] as String);
    final versionId = modrinthSegment(version['id'] as String);
    final filename = modrinthFileName(
      file['filename'] as String,
      extension: extension,
    );
    final uri = Uri.parse(file['url'] as String);
    final size = file['size'] as int;
    final hash = (file['hashes'] as Map)['sha512'] as String;
    if (uri.scheme != 'https' ||
        uri.host != (world ? 'mediafilez.forgecdn.net' : 'cdn.modrinth.com') ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        size <= 0 ||
        size > maxModFileSize ||
        !RegExp(r'^[0-9a-fA-F]{128}$').hasMatch(hash)) {
      throw const FormatException('下载文件或校验信息无效');
    }
    Future<bool> valid(File candidate) async =>
        await candidate.length() == size &&
        (await sha512.bind(candidate.openRead()).first).toString() ==
            hash.toLowerCase();
    final root = await cacheRoot();
    final dir = await Directory('${root.path}/library/$id/$versionId')
        .create(recursive: true);
    final target = File('${dir.path}/$filename');
    if (await target.exists() && await valid(target)) {
      report(1);
      return target;
    }
    final tempDir = await dir.createTemp('.download-');
    final temporary = File('${tempDir.path}/$filename');
    IOSink? sink;
    try {
      final request = http.Request('GET', uri)..followRedirects = false;
      request.headers['User-Agent'] = modrinthAgent;
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        await response.stream.listen((_) {}).cancel();
        throw HttpException('下载 HTTP ${response.statusCode}');
      }
      sink = temporary.openWrite();
      var received = 0;
      var lastUpdate = 0;
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        received += chunk.length;
        if (received > size) throw const FormatException('文件长度超出声明值');
        sink.add(chunk);
        if (received - lastUpdate >= 128 * 1024 || received == size) {
          lastUpdate = received;
          report(received / size);
        }
      }
      await sink.close();
      sink = null;
      if (!await valid(temporary)) throw const FormatException('SHA-512 校验失败');
      return await temporary.rename(target.path);
    } finally {
      try {
        await sink?.close();
      } finally {
        await tempDir.delete(recursive: true);
      }
    }
  }
}
