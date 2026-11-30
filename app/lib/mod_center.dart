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

const classicMods = <String,String>{
  '无尽贪婪':'Avaritia', '等价交换':'ProjectE', '暮色森林':'Twilight Forest',
  '工业时代2':'IndustrialCraft 2', '神秘时代':'Thaumcraft', '机械动力':'Create',
  '应用能源2':'Applied Energistics 2', '暮色森林重制':'Twilight Forest',
  '钠':'Sodium', '锂':'Lithium', '玉':'Jade', '旅行地图':'JourneyMap',
  '物品管理器':'JEI', '科技复兴':'Tech Reborn', '植物魔法':'Botania',
  '匠魂':'Tinkers Construct', '通用机械':'Mekanism',
};
String normalizeModQuery(String input) {
  final q = input.trim();
  return classicMods[q] ?? (q == '无极贪婪' ? 'Avaritia' : q);
}
const modPageSize = 30;
Uri modSearchUri(String query, String game, String loader, {int offset = 0}) =>
    Uri.https('api.modrinth.com', '/v2/search', {
      'query': normalizeModQuery(query), 'limit': '$modPageSize', 'offset': '$offset',
      'index': query.trim().isEmpty ? 'downloads' : 'relevance',
      'facets': jsonEncode([['project_type:mod'], if(game.isNotEmpty) ['versions:$game'], if(loader.isNotEmpty) ['categories:$loader']]),
    });
Uri modVersionsUri(String project, String game, String loader) =>
    Uri.https('api.modrinth.com', '/v2/project/${safeModSegment(project)}/version', {
      if(game.isNotEmpty) 'game_versions': jsonEncode([game]),
      if(loader.isNotEmpty) 'loaders': jsonEncode([loader]),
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
  String loader = '';
  String gameFilter = '';
  String activeQuery = '';
  int offset = 0, totalHits = 0;
  bool loadingVersions = false;
  List<String> gameOptions = [];
  int displayedVersions = 30;
  List<Map<String, dynamic>> hits = [];
  List<Map<String, dynamic>> versions = [];
  Map<String, dynamic>? project;
  bool busy = false, downloading = false;
  String message = '';
  double? progress;
  List<String> saved = [];
  @override
  void initState() {
    super.initState();
    gameOptions = {widget.gameVersion, '1.21.1', '1.20.1', '1.19.2', '1.18.2', '1.16.5', '1.12.2', '1.7.10'}.toList();
    search();
    fetchGameOptions();
  }
  Future<void> fetchGameOptions() async {
    if (loadingVersions) return;
    loadingVersions = true;
    try {
      final data = await jsonGet(Uri.https('api.modrinth.com','/v2/tag/game_version')) as List;
      final values = <String>{widget.gameVersion,
        for(final item in data) if(item is Map && item['version'] is String && item['version_type']=='release') item['version'] as String,
        ...gameOptions};
      if (mounted) setState(() => gameOptions = values.toList());
    } catch (_) {
      // Keep the local fallback list when the version catalog is unavailable.
    } finally { loadingVersions = false; }
  }
  @override
  void dispose() { client.close(); query.dispose(); super.dispose(); }

  Future<dynamic> jsonGet(Uri uri) async {
    final r = await client.get(uri, headers: {'User-Agent': modrinthAgent, 'Accept': 'application/json'}).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw HttpException('Modrinth HTTP ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<Directory> cacheRoot() async {
    final root = await getApplicationSupportDirectory();
    return Directory('${root.path}/mod-cache');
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

  Future<void> search({bool more = false}) async {
    if (busy || downloading) return;
    if (more && offset >= totalHits) return;
    setState(() {
      busy = true; message = ''; project = null; versions = [];
      if (!more) { hits = []; offset = 0; totalHits = 0; activeQuery = query.text.trim(); }
    });
    try {
      final data = await jsonGet(modSearchUri(activeQuery, gameFilter, loader, offset: offset)) as Map<String, dynamic>;
      final page = (data['hits'] as List).cast<Map<String, dynamic>>();
      final total = data['total_hits'] as int;
      if (!mounted) return;
      setState(() {
        final ids = hits.map((h) => h['project_id']).toSet();
        hits = [...hits, ...page.where((h) => ids.add(h['project_id']))];
        offset += page.length; totalHits = page.isEmpty ? offset : total;
      });
      if (!more) {
        final cached = await localFiles();
        if(mounted) setState(() => saved = cached);
      }
    } catch (e) {
      if (mounted) setState(() => message = '搜索失败：$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  void searchClassic(String name) {
    if(busy || downloading) return;
    query.text = name;
    setState(() { gameFilter = ''; loader = ''; });
    search();
  }
  Future<void> openProject(Map<String, dynamic> item) async {
    if (busy || downloading) return;
    setState(() { busy = true; project = item; versions = []; message = ''; displayedVersions = 30; });
    try {
      final data = await jsonGet(modVersionsUri(item['project_id'] as String, gameFilter, loader)) as List;
      if (!mounted) return;
      setState(() => versions = data.cast<Map<String, dynamic>>().where((v) =>
        (gameFilter.isEmpty || (v['game_versions'] as List).contains(gameFilter)) &&
        (loader.isEmpty || (v['loaders'] as List).contains(loader))).toList());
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
      final dir = Directory('${root.path}/library/$id/$versionId');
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
      appBar: AppBar(toolbarHeight: 44, title: const Text('Mod 中心'), actions:[
        TextButton(onPressed: busy || downloading || project == null ? null : () => setState(() { project = null; message = ''; }), child: const Text('返回列表')),
      ]),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children:[
            Expanded(child: TextField(controller: query, enabled: !busy && !downloading,
              onSubmitted: (_) => search(), decoration: const InputDecoration(isDense: true, hintText: '搜索中文或英文模组名称', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()))),
            const SizedBox(width:8),
            FilledButton(onPressed: busy || downloading ? null : () => search(), child: const Text('搜索')),
          ]),
          SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
            DropdownButton<String>(value:gameFilter, menuMaxHeight:300, items:[
              const DropdownMenuItem(value:'',child:Text('全部游戏版本')),
              for(final v in gameOptions) DropdownMenuItem(value:v,child:Text(v)),
            ],onChanged:busy||downloading?null:(v){if(v!=null){setState(()=>gameFilter=v);search();}}),
            const SizedBox(width:12),
            DropdownButton<String>(value: loader, items:[
              const DropdownMenuItem(value:'',child:Text('全部加载器')),
              ...modLoaders.map((l)=>DropdownMenuItem(value:l,child:Text(l))),
            ],onChanged:busy||downloading?null:(l){if(l!=null){setState(()=>loader=l);search();}}),
            TextButton(onPressed:busy||downloading?null:(){setState(()=>gameFilter=widget.gameVersion);search();},child:const Text('当前游戏版本')),
            const SizedBox(width:8),const Text('Modrinth',style:TextStyle(fontWeight:FontWeight.bold)),
            const SizedBox(width:8),const Text('CurseForge · 待审核'),
          ])),
          if (busy || downloading) LinearProgressIndicator(value: downloading ? progress : null),
          Expanded(child: ListView(children: [
            if (message.isNotEmpty) Padding(padding:const EdgeInsets.all(4),child:Text(message)),
            if (project == null) ...[
              const Text('经典模组专区',style:TextStyle(fontSize:16,fontWeight:FontWeight.bold)),
              const Text('中文快捷搜索；部分经典模组仅在 CurseForge 发布，审核通过后接入。',style:TextStyle(fontSize:12)),
              Wrap(spacing:6,runSpacing:4,children:[
                for(final name in classicMods.keys.take(8)) ActionChip(label:Text(name),onPressed:busy||downloading?null:()=>searchClassic(name)),
              ]),
              const Divider(),
              Text('搜索结果 · 已显示 ${hits.length} / $totalHits',style:const TextStyle(fontWeight:FontWeight.bold)),
              if (!busy && hits.isEmpty) const Text('没有匹配的 Mod，可尝试英文原名或取消筛选；CurseForge 尚未接入。'),
              for (final h in hits) ListTile(dense: true, leading: const Icon(Icons.extension_outlined),
                title: Text(h['title']?.toString() ?? ''), subtitle: Text('${h['author'] ?? ''} · ${h['description'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right), onTap: busy || downloading ? null : () => openProject(h)),
              if(offset<totalHits) OutlinedButton(onPressed:busy||downloading?null:()=>search(more:true),child:const Text('加载更多')),
              if (saved.isNotEmpty) ...[const Divider(), Text('本地已下载 · ${saved.length} 个'), for (final f in saved) ListTile(dense: true, title: Text(f))],
            ] else ...[
              Text(project!['title']?.toString() ?? '', style: Theme.of(context).textTheme.titleLarge),
              const Text('请选择对应游戏版本及加载器的文件；下载只保存到独立缓存，暂不安装或执行。',style:TextStyle(fontSize:12)),
              if (!busy && versions.isEmpty) const Text('没有匹配版本'),
              for (final v in versions.take(displayedVersions)) ...[
                Text('${v['version_number']} · ${v['version_type']}',style:const TextStyle(fontWeight:FontWeight.bold)),
                Text('${(v['game_versions'] as List).join(', ')} · ${(v['loaders'] as List).join(', ')}',style:const TextStyle(fontSize:12)),
                if ((v['dependencies'] as List? ?? []).any((d) => d is Map && d['dependency_type'] == 'required'))
                  const Text('需要额外依赖，请在加载器接入后处理。', style: TextStyle(fontSize: 12)),
                for (final f in (v['files'] as List).cast<Map<String, dynamic>>().where((f) => (f['filename'] as String).toLowerCase().endsWith('.jar')))
                  ListTile(dense: true, title: Text(f['filename'] as String), subtitle: Text('${((f['size'] as int) / 1048576).toStringAsFixed(1)} MiB'),
                    trailing: OutlinedButton(onPressed: busy || downloading ? null : () => download(v, f), child: const Text('下载'))),
              ],
              if(displayedVersions<versions.length) OutlinedButton(onPressed:busy||downloading?null:()=>setState(()=>displayedVersions+=30),child:const Text('更多历史版本')),
            ],
            const Text('文件完整性校验不代表安全，请仅选择可信作者。',style:TextStyle(fontSize:12)),
          ])),
        ],
      ))),
    ),
  );
}
