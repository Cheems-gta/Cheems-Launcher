import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

const modrinthAgent = 'Cheems-gta/Cheems-Launcher (https://github.com/Cheems-gta/Cheems-Launcher)';
const modLoaders = ['fabric', 'forge', 'neoforge', 'quilt'];
String safeModSegment(String value) {
  if (value.isEmpty || value.length > 180 || value == '.' || value == '..' ||
      !RegExp(r'^[A-Za-z0-9_.+ ()-]+$').hasMatch(value)) {
    throw const FormatException('不安全的文件名或版本号');
  }
  return value;
}

Uri modSearchUri(String query, String game, String loader) =>
    Uri.https('api.modrinth.com', '/v2/search', {
      'query': query, 'limit': '20',
      'index': query.trim().isEmpty ? 'downloads' : 'relevance',
      'facets': jsonEncode([['project_type:mod'], ['versions:$game'], ['categories:$loader']]),
    });
Uri modVersionsUri(String project, String game, String loader) =>
    Uri.https('api.modrinth.com', '/v2/project/${safeModSegment(project)}/version', {
      'game_versions': jsonEncode([game]), 'loaders': jsonEncode([loader]),
    });

class ModCenter extends StatefulWidget {
  final String gameVersion;
  const ModCenter({super.key, required this.gameVersion});
  @override
  State<ModCenter> createState() => _ModCenterState();
}

class _ModCenterState extends State<ModCenter> {
  final client = http.Client();
  final query = TextEditingController();
  String loader = 'fabric';
  List<Map<String, dynamic>> hits = [];
  List<Map<String, dynamic>> versions = [];
  Map<String, dynamic>? project;
  bool busy = false, downloading = false;
  String message = '';
  double? progress;
  List<String> saved = [];
  @override
  void initState() { super.initState(); search(); }
  @override
  void dispose() { client.close(); query.dispose(); super.dispose(); }

  Future<dynamic> jsonGet(Uri uri) async {
    final r = await client.get(uri, headers: {'User-Agent': modrinthAgent, 'Accept': 'application/json'}).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw HttpException('Modrinth HTTP ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<Directory> cacheRoot() async {
    final root = await getApplicationSupportDirectory();
    return Directory('${root.path}/mod-cache/${safeModSegment(widget.gameVersion)}/${safeModSegment(loader)}');
  }

  Future<List<String>> localFiles() async {
    final root = await cacheRoot();
    if (!await root.exists()) return [];
    final files = <String>[];
    await for (final e in root.list(recursive: true, followLinks: false)) {
      if (e is File && e.path.endsWith('.jar')) files.add(e.path.substring(root.path.length + 1));
    }
    files.sort();
    return files;
  }

  Future<void> search() async {
    if (busy || downloading) return;
    setState(() { busy = true; message = ''; project = null; versions = []; hits = []; saved = []; });
    try {
      final cached = await localFiles();
      if (mounted) setState(() => saved = cached);
      final data = await jsonGet(modSearchUri(query.text.trim(), widget.gameVersion, loader)) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => hits = (data['hits'] as List).cast<Map<String, dynamic>>());
    } catch (e) {
      if (mounted) setState(() => message = '搜索失败：$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openProject(Map<String, dynamic> item) async {
    if (busy || downloading) return;
    setState(() { busy = true; project = item; versions = []; message = ''; });
    try {
      final data = await jsonGet(modVersionsUri(item['project_id'] as String, widget.gameVersion, loader)) as List;
      if (!mounted) return;
      setState(() => versions = data.cast<Map<String, dynamic>>().where((v) =>
        (v['game_versions'] as List).contains(widget.gameVersion) &&
        (v['loaders'] as List).contains(loader)).toList());
    } catch (e) {
      if (mounted) setState(() => message = '版本获取失败：$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> download(Map<String, dynamic> version, Map<String, dynamic> file) async {
    if (downloading || busy || project == null) return;
    setState(() { downloading = true; progress = null; message = '正在下载并校验…'; });
    File? temporary;
    IOSink? sink;
    try {
      final id = safeModSegment(project!['project_id'] as String);
      final versionId = safeModSegment(version['id'] as String);
      final filename = safeModSegment(file['filename'] as String);
      final uri = Uri.parse(file['url'] as String);
      final size = file['size'] as int;
      final hash = (file['hashes'] as Map)['sha512'] as String;
      if (!filename.toLowerCase().endsWith('.jar') || uri.scheme != 'https' ||
          uri.host != 'cdn.modrinth.com' || uri.userInfo.isNotEmpty ||
          size <= 0 || size > 256 * 1024 * 1024 ||
          !RegExp(r'^[0-9a-fA-F]{128}$').hasMatch(hash)) {
        throw const FormatException('不支持的下载地址、文件或校验信息');
      }
      final root = await cacheRoot();
      final dir = Directory('${root.path}/$id/$versionId');
      await dir.create(recursive: true);
      final target = File('${dir.path}/$filename');
      if (await target.exists()) {
        if (await target.length() == size &&
            (await sha512.bind(target.openRead()).first).toString() == hash.toLowerCase()) {
          if (mounted) setState(() { message = '文件已下载并通过校验'; progress = 1; });
          return;
        }
        throw const FileSystemException('同名文件已存在但校验不一致，请勿覆盖');
      }
      temporary = File('${target.path}.part');
      final req = http.Request('GET', uri)..followRedirects = false;
      req.headers['User-Agent'] = modrinthAgent;
      final response = await client.send(req).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        await response.stream.listen((_) {}).cancel();
        throw HttpException('下载 HTTP ${response.statusCode}');
      }
      sink = temporary.openWrite();
      var received = 0;
      var lastUpdate = 0;
      await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
        received += chunk.length;
        if (received > size) throw const FormatException('文件长度超出声明值');
        sink.add(chunk);
        if (received - lastUpdate >= 128 * 1024 || received == size) {
          lastUpdate = received;
          if (mounted) setState(() => progress = received / size);
        }
      }
      await sink.close();
      sink = null;
      if (received != size || (await sha512.bind(temporary.openRead()).first).toString() != hash.toLowerCase()) {
        throw const FormatException('文件完整性校验失败');
      }
      await temporary.rename(target.path);
      temporary = null;
      final cached = await localFiles();
      if (mounted) setState(() { saved = cached; progress = 1; message = '下载完成，SHA-512 校验通过。等待加载器接入。'; });
    } catch (e) {
      if (mounted) setState(() { message = '下载失败：$e'; progress = null; });
    } finally {
      try { await sink?.close(); } catch (_) {}
      try { if (temporary != null && await temporary.exists()) await temporary.delete(); } catch (_) {}
      if (mounted) setState(() => downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !downloading,
    child: Scaffold(
      appBar: AppBar(toolbarHeight: 44, title: Text('Mod 中心 · ${widget.gameVersion}')),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(width: 220, child: TextField(controller: query, enabled: !busy && !downloading,
              onSubmitted: (_) => search(), decoration: const InputDecoration(isDense: true, hintText: '搜索 Mod', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()))),
            DropdownButton<String>(value: loader, items: modLoaders.map((l) =>
              DropdownMenuItem(value: l, child: Text(l))).toList(),
              onChanged: busy || downloading ? null : (l) { if (l != null) { setState(() => loader = l); search(); } }),
            FilledButton(onPressed: busy || downloading ? null : search, child: const Text('搜索')),
            TextButton(onPressed: busy || downloading || project == null ? null : () => setState(() { project = null; message = ''; }), child: const Text('返回列表')),
            Text('已缓存 ${saved.length} 个'),
          ]),
          const Text('来源：Modrinth · 下载预览，暂不执行 Mod。文件校验不代表安全，请仅选择可信作者。', style: TextStyle(fontSize: 12)),
          if (busy || downloading) LinearProgressIndicator(value: downloading ? progress : null),
          if (message.isNotEmpty) Text(message),
          Expanded(child: ListView(children: [
            if (project == null) ...[
              if (!busy && hits.isEmpty) const Text('没有匹配的 Mod'),
              for (final h in hits) ListTile(dense: true, leading: const Icon(Icons.extension_outlined),
                title: Text(h['title']?.toString() ?? ''), subtitle: Text('${h['author'] ?? ''} · ${h['description'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right), onTap: busy || downloading ? null : () => openProject(h)),
              if (saved.isNotEmpty) ...[const Divider(), const Text('本地已下载'), for (final f in saved) ListTile(dense: true, title: Text(f))],
            ] else ...[
              Text(project!['title']?.toString() ?? '', style: Theme.of(context).textTheme.titleLarge),
              if (!busy && versions.isEmpty) const Text('没有匹配版本'),
              for (final v in versions) ...[
                Text('${v['version_number']} · ${v['version_type']}'),
                if ((v['dependencies'] as List? ?? []).any((d) => d is Map && d['dependency_type'] == 'required'))
                  const Text('需要额外依赖，请在加载器接入后处理。', style: TextStyle(fontSize: 12)),
                for (final f in (v['files'] as List).cast<Map<String, dynamic>>().where((f) => (f['filename'] as String).toLowerCase().endsWith('.jar')))
                  ListTile(dense: true, title: Text(f['filename'] as String), subtitle: Text('${((f['size'] as int) / 1048576).toStringAsFixed(1)} MiB'),
                    trailing: OutlinedButton(onPressed: busy || downloading ? null : () => download(v, f), child: const Text('下载'))),
              ],
            ],
          ])),
        ],
      ))),
    ),
  );
}
