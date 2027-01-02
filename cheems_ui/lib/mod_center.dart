import 'download_tasks.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'document_import.dart';
import 'content_install.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'mod_loaders.dart';
import 'shader_manager.dart';
import 'fabric.dart';
import 'catalog.dart' show standaloneVersions, loadersFor, launchTargets, byVersionId;
import 'game_launch_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'featured_mods.dart';
import 'modrinth_client.dart';
export 'modrinth_client.dart' show isCompatibleModVersion;

const modPageSize = 30;
const _modLibrary = MethodChannel('win.cheems/mod-library');
const _aliases = {
  '无尽贪婪': 'Avaritia',
  '无极贪婪': 'Avaritia',
  '等价交换': 'ProjectE',
  '暮色森林': 'Twilight Forest',
  '机械动力': 'Create',
  '钠': 'Sodium',
  '纳': 'Sodium',
  '等价交换重制版': 'ProjectE',
  '锂': 'Lithium',
  '玉': 'Jade',
  '旅行地图': 'JourneyMap',
  '物品管理器': 'JEI',
  '植物魔法': 'Botania',
  '匠魂': 'Tinkers Construct',
  '通用机械': 'Mekanism',
};

enum CatalogSection {
  mods('mod', 'Mod', Icons.extension_outlined, null),
  shaders('shader', '光影', Icons.wb_twilight_outlined, '.zip'),
  packs('modpack','整合包',Icons.inventory_2_outlined,'.mrpack'),
  worlds('world','世界',Icons.public,'.zip');

  const CatalogSection(this.type, this.label, this.icon, this.extension);
  final String type;
  final String label;
  final IconData icon;
  final String? extension;
}

bool canStoreShaderArchive(String game) =>
    (standaloneVersions.contains(game) || byVersionId[game]?.kind=='release') &&
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.+-]{0,127}$').hasMatch(game);

// Keep the original ZIP intact. Iris reads shaderpacks under the game's working directory.
Future<void> saveShaderPack(Directory root, String game, String loader, File zip) async {
  final archive = loader=='vanilla' && loadersFor(game).isEmpty && canStoreShaderArchive(game);
  if (!archive && !launchTargets(game).containsKey(loader)) {
    throw const FormatException('游戏版本或加载器无效');
  }
  final name = modrinthFileName(zip.uri.pathSegments.last, extension: '.zip');
  final instance = archive ? game : '$game-$loader';
  final folder = Directory('${root.path}/instances/$instance/shaderpacks');
  await folder.create(recursive: true);
  final expected = '${await root.resolveSymbolicLinks()}/instances/$instance/shaderpacks';
  if (await folder.resolveSymbolicLinks() != expected) throw const FormatException('光影包目录无效');
  final target = File('${folder.path}/$name');
  if (await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.notFound) {
    if (await FileSystemEntity.type(target.path, followLinks: false) == FileSystemEntityType.file &&
        await sha512.bind(target.openRead()).first == await sha512.bind(zip.openRead()).first) return;
    throw const FormatException('同名文件已存在，未覆盖');
  }
  final temp = await folder.createTemp('.pending-');
  try {
    final copy = await zip.copy('${temp.path}/$name');
    await copy.rename(target.path);
  } finally {
    await temp.delete(recursive: true);
  }
}

String _errorText(Object error) => switch (error) {
    PlatformException() => error.message ?? error.code,
    FormatException() => error.message,
    HttpException() => error.message,
    _ => error.toString(),
  };

Future<void> showInstalledMods(BuildContext context, String target, {VoidCallback? onImport}) async {
    try {
      var files = await _modLibrary.invokeListMethod<String>('list', {'game': target}) ?? [];
      if (!context.mounted) return;
      await showDialog<void>(context: context, builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('管理 Mod · $target'),
          content: SizedBox(width: 520, child: files.isEmpty
              ? const Text('这个实例还没有安装 Mod。')
              : ListView(shrinkWrap: true, children: [
                for (final name in files)
                  ListTile(title: Text(name.replaceFirst(RegExp(r'[.]disabled$'),'')),
                    subtitle:Text(name.endsWith('.disabled')?'已停用 · 保留文件':loadersFor(target).containsKey(name.split('/').first)?'随此加载器启动':'仅保存在文件库'),
                    trailing:Row(mainAxisSize:MainAxisSize.min,children:[
                      TextButton(onPressed:() async {
                        try {
                          final next = await _modLibrary.invokeMethod<String>('toggle',{'game':target,'name':name});
                          if(dialog.mounted&&next!=null)update(()=>files=[for(final current in files)current==name?next:current]);
                        } catch(failure){
                          if(dialog.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(_errorText(failure))));
                        }
                      },child:Text(name.endsWith('.disabled')?'启用':'停用')),
                      TextButton(
                    child: const Text('卸载'),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(context: dialog, builder: (confirm) =>
                        AlertDialog(title: const Text('卸载 Mod'), content: Text('$target · $name\n仅删除这个 Mod 文件，保留游戏版本和存档。'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(confirm), child: const Text('取消')),
                            FilledButton(onPressed: () => Navigator.pop(confirm, true), child: const Text('卸载')),
                          ]));
                      if (confirmed != true || !dialog.mounted) return;
                      try {
                        final removed = await _modLibrary.invokeMethod<bool>('remove', {'game': target, 'name': name});
                        if (removed != true) throw const FormatException('文件未删除');
                        if (dialog.mounted) update(() => files = files.where((file) => file != name).toList());
                      } catch (failure) {
                        if (dialog.mounted) ScaffoldMessenger.of(dialog).showSnackBar(SnackBar(content:Text('卸载失败：${_errorText(failure)}')));
                      }
                    },
                  )])),
              ])),
          actions: [
            if (onImport != null) TextButton(onPressed: () { Navigator.pop(dialog); onImport(); }, child: const Text('导入文件')),
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('关闭')),
          ],
        ),
      ));
    } catch (failure) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('读取实例失败：${_errorText(failure)}')));
    }
  }

class ModCenter extends StatefulWidget {
  final String gameVersion;
  final String initialLoader;
  final bool localOnly;
  final CatalogSection initialSection;
  final http.Client? httpClient;
  const ModCenter({
    super.key,
    required this.gameVersion,
    this.initialLoader = '',
    this.localOnly = false,
    this.initialSection = CatalogSection.mods,
    this.httpClient,
  });

  @override
  State<ModCenter> createState() => _ModCenterState();
}

class _ModCenterState extends State<ModCenter> {
  late final client = ModrinthClient(client: widget.httpClient);
  final query = TextEditingController();
  final scroll = ScrollController();
  CatalogSection section = CatalogSection.mods;
  bool pageFailed = false;
  double listPosition = 0;
  bool showOtherVersions = false;
  bool modrinthUnavailable = false;
  String loader = '';
  late String game;
  String activeQuery = '';
  String remoteQuery = '';
  int offset = 0;
  int totalHits = 0;
  bool busy = false;
  bool installing = false;
  String message = '';
  double? progress;
  List<String> gameOptions = [];
  List<ModJson> hits = [];
  List<ModJson> versions = [];
  final names = <String, String>{'sodium': '钠'};
  ModJson? project;

  @override
  void initState() {
    super.initState();
    scroll.addListener(loadNextPage);
    section = widget.initialSection;
    game = widget.gameVersion;
    gameOptions = {
      game,
      '1.21.1',
      '1.20.1',
      '1.19.2',
      '1.18.2',
      '1.16.5',
      '1.12.2',
      '1.7.10',
      ...byVersionId.keys,
    }.toList();
    if (widget.localOnly) {
      loader = loadersFor(game).isEmpty ? '' : loadersFor(game).containsKey(widget.initialLoader) ? widget.initialLoader : loadersFor(game).keys.first;
      return;
    }
    loader = widget.initialLoader=='optifine' && section!=CatalogSection.shaders ? '' : widget.initialLoader;
    unawaited(search());
  }

  @override
  void dispose() {
    client.close();
    query.dispose();
    scroll.dispose();
    super.dispose();
  }

  String title(ModJson item) =>
      item['localized_title'] as String? ??
      names[item['slug']] ??
      item['title'] as String;

  bool get searchingMods =>
      section == CatalogSection.mods && activeQuery.isNotEmpty;

  void loadNextPage() {
    if (project == null &&
        scroll.hasClients &&
        scroll.position.extentAfter < 480 &&
        !pageFailed &&
        offset > 0 &&
        offset < totalHits) {
      search(more: true);
    }
  }

  Future<void> search({bool more = false}) async {
    if (busy || installing || (more && offset >= totalHits)) return;
    setState(() {
      busy = true;
      pageFailed = false;
      message = '';
      project = null;
      versions = [];
      if (!more) {
        hits = [];
        offset = 0;
        totalHits = 0;
        modrinthUnavailable = false;
        activeQuery = query.text.trim();
      }
    });
    if (!more) {
      FocusManager.instance.primaryFocus?.unfocus();
      if (scroll.hasClients) scroll.jumpTo(0);
      listPosition = 0;
    }
    try {
      if (section==CatalogSection.worlds) {
        final maps=(jsonDecode(await rootBundle.loadString('assets/forge/maps.json')) as List).cast<List>();
        if (!mounted) return;
        setState(() {
          hits=[
            for (final m in maps)
              if ((m[2] as List).contains(game) &&
                  '${m[0]} 空岛 地图'.toLowerCase().contains(activeQuery.toLowerCase()))
                {'project_id':'map-${m[1].split('/').last}', 'title':m[0],
                 'description':'$game · ${(m[4]/1048576).toStringAsFixed(1)} MiB · 下载地图',
                 'page':m[1], 'id':m[1].split('/').last, 'files':[
                    {'filename': '${m[0]}.zip', 'url':m[3], 'size':m[4], 'hashes':{'sha512':m[5]}}]},
          ];
          if (hits.isEmpty) message='暂无匹配地图，可导入 Java 版世界 ZIP。';
        });
        return;
      }
      if (!more)
        remoteQuery =
            (section == CatalogSection.mods ? _aliases[activeQuery] : null) ??
            activeQuery;
      final response = (await client
            .jsonGet(
              modrinthApi('/search', {
                'query': remoteQuery,
                'limit': '$modPageSize',
                'offset': '$offset',
                'index': activeQuery.isEmpty ? 'downloads' : 'relevance',
                'facets': jsonEncode([
                  ['project_type:${section.type}'],
                  if (!searchingMods) ['versions:$game'],
                  if (!searchingMods &&
                      loader.isNotEmpty &&
                      section != CatalogSection.shaders)
                    ['categories:${apiLoader(loader)}'],
                ]),
              }),
            )
            .onError<Object>((error, _) {
              if (more || section != CatalogSection.mods) throw error;
              return <String, dynamic>{
                'hits': [],
                'total_hits': 0,
                'unavailable': true,
              };
            })) as ModJson;
      final remote = (response['hits'] as List).cast<ModJson>();
      final page = [
        if (!more &&
            section == CatalogSection.mods &&
            (activeQuery.isEmpty || remoteQuery.toLowerCase() == 'sodium'))
          sodiumProject,
        if (!more &&
            section == CatalogSection.mods &&
            (activeQuery.isEmpty || remoteQuery.toLowerCase() == 'projecte'))
          projectE,
        ...remote,
      ];
      if (!mounted) return;
      setState(() {
        final ids = hits.map((item) => item['project_id']).toSet();
        hits = [...hits, ...page.where((item) => ids.add(item['project_id']))];
        modrinthUnavailable = response['unavailable'] == true;
        offset += remote.length;
        totalHits = remote.isEmpty ? offset : response['total_hits'] as int;
      });
    } catch (failure) {
      if (mounted)
        setState(() {
          pageFailed = true;
          message = '加载失败：${_errorText(failure)}';
        });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openProject(ModJson item) async {
    if (busy || installing) return;
    if (section==CatalogSection.worlds) {
      await content(item);
      return;
    }
    listPosition = scroll.hasClients ? scroll.offset : 0;
    setState(() {
      busy = !directoryEntry(item);
      project = item;
      versions = [];
      showOtherVersions = false;
      message = '';
    });
    if (directoryEntry(item)) return;
    try {
      final data = await client.jsonGet(
        modrinthVersions(
          item['project_id'] as String,
          section == CatalogSection.mods ? '' : game,
          '',
        ),
      ) as List;
      if (!mounted) return;
      final matching = data
          .cast<ModJson>()
          .where(
            (version) =>
                (version['game_versions'] as List).isNotEmpty &&
                (section == CatalogSection.mods ||
                    isCompatibleModVersion(version, game, '')) &&
                (section != CatalogSection.mods ||
                    (version['loaders'] as List).whereType<String>().map(localLoader).any(modLoaders.containsKey)) &&
                primaryModFile(version, extension: section.extension) != null,
          )
          .toList();
      setState(
        () => versions = [
          for (final priority in [0, 1, 2])
            for (final release in [true, false])
              ...matching.where(
                (version) =>
                    ((section != CatalogSection.mods ||
                                isCompatibleModVersion(version, game, loader))
                            ? 0
                            : (version['game_versions'] as List).contains(game)
                            ? 1
                            : 2) ==
                        priority &&
                    (version['version_type'] == 'release') == release,
              ),
        ],
      );
    } catch (failure) {
      if (mounted) setState(() => message = '版本获取失败：${_errorText(failure)}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool directoryEntry(ModJson item) =>
      item.containsKey('curseforge') || item.containsKey('mcmod');

  Future<void> openPublisher(ModJson item) async {
    final curse = item['curseforge'] as String? ?? '';
    final encyclopedia = Uri.tryParse(item['mcmod'] as String? ?? '');
    final uri = curse.isNotEmpty
        ? Uri.https(
            'www.curseforge.com',
            '/minecraft/mc-mods/${modrinthSegment(curse)}/files/all',
            {'version': game},
          )
        : encyclopedia?.scheme == 'https' &&
              encyclopedia?.host == 'www.mcmod.cn'
        ? encyclopedia
        : null;
    if (uri != null) await openExternal(uri);
  }

  Future<void> openExternal(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('无法打开发布页面');
      }
    } catch (_) {
      if (mounted) setState(() => message = '无法打开发布页面');
    }
  }

  Future<void> installShader(ModJson version) async {
    if (installing) return;
    if (loadersFor(game).isEmpty && !canStoreShaderArchive(game)) {
      setState(() => message = '当前启动器尚不支持 $game，请切换游戏版本。');
      return;
    }
    final file = primaryModFile(version, extension: '.zip')!;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final active = activeLoader(prefs, game);
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('选择 $game 光影包目录'),
        children: [
          if (loadersFor(game).isEmpty)
            SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,'vanilla'),
              child:const Text('保存到此版本的光影库 · 暂无引擎，无法启用'))
          else Padding(padding: const EdgeInsets.symmetric(horizontal:24),
            child:Text(game=='1.12.2' ? '使用 OptiFine 请选择 Forge。保存 ZIP 不会自动安装引擎。'
                : '光影包需要适配的引擎。仅保存 ZIP，不会切换加载器。')),
          for (final entry in launchTargets(game).entries)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, entry.key),
              child: Text(entry.value + (entry.key == active ? ' · 当前实例' : ''))),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx),child: const Text('取消')),
        ],
      ),
    );
    if (!mounted || target == null || installing) return;
    final task=DownloadTasks.begin('$game · 光影 · ${file['filename']}');
    setState(() { installing = true; progress = null; message = '正在下载并校验光影包…'; });
    try {
      final zip = await client.download(version, file, (value) {
        task.report('下载并校验光影包',value);
        if (mounted) setState(() => progress = value);
      }, extension: '.zip');
      await saveShaderPack(await getApplicationSupportDirectory(), game, target, zip);
      task.finish();
      if (mounted) setState(() => message = target=='vanilla' ? '已保存到 $game 光影库。该版本暂无引擎，无法启用。' : '已保存到 $game / ${modLoaders[target]} / shaderpacks。可在「管理光影」查看。');
    } catch (failure) {
      task.finish(success:false);
      if (mounted) setState(() => message = '光影包保存失败 · ${_errorText(failure)}');
    } finally {
      if (mounted) setState(() { installing = false; progress = null; });
    }
  }

  Future<void> installFiles(
    List<File> files,
    String targetLoader, {
    bool local = false,
    String? targetGame,
  }) async {
    final selectedGame = targetGame ?? game;
    setState(() {
      progress = null;
      message = '正在保存 $selectedGame / ${modLoaders[targetLoader]} 模组文件…';
    });
    final count = await _modLibrary.invokeMethod<int>('import', {
      'game': selectedGame,
      'loader': targetLoader,
      'files': files.map((file) => file.path).toList(),
    });
    if (!mounted) return;
    setState(() {
      game = selectedGame;
      loader = targetLoader;
      progress = 1;
      message = count == 0
          ? '当前实例已安装相同内容，已跳过重复文件。'
          : standaloneVersions.contains(game) && loadersFor(game).containsKey(loader)
          ? '已安装到 $game ${modLoaders[loader]}（新增 $count 个）。请在首页选择对应加载器启动。'
          : '已保存到 $game / ${modLoaders[loader]} 模组库（新增 $count 个）。该加载器暂不支持启动。';
    });
  }

  Future<void> installVersion(ModJson version) async {
    if (busy || installing) return;
    if (section != CatalogSection.mods) return;
    final available = (version['loaders'] as List)
        .whereType<String>()
        .map(localLoader).where(modLoaders.containsKey)
        .toList();
    final supported = (version['game_versions'] as List)
        .whereType<String>()
        .toList();
    final sameGame = supported.contains(game);
    var targetGame = sameGame ? game : supported.last;
    var targetLoader = available.contains(loader)
        ? loader
        : (available.contains('fabric') ? 'fabric' : available.first);
    if (!sameGame ||
        (loader.isNotEmpty && !available.contains(loader)) ||
        (loader.isEmpty && available.length > 1)) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: const Text('选择安装实例'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isCompatibleModVersion(version, game, loader))
                    const Text('此文件与当前筛选的版本或加载器不同，会安装到匹配的实例。'),
                  DropdownButtonFormField<String>(
                    initialValue: targetGame,
                    decoration: const InputDecoration(
                      labelText: 'Minecraft 版本',
                    ),
                    items: [
                      for (final id in supported)
                        DropdownMenuItem(value: id, child: Text(id)),
                    ],
                    onChanged: (id) {
                      if (id != null) refresh(() => targetGame = id);
                    },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: targetLoader,
                    decoration: const InputDecoration(labelText: '加载器'),
                    items: [
                      for (final id in available)
                        DropdownMenuItem(
                          value: id,
                          child: Text(modLoaders[id]!),
                        ),
                    ],
                    onChanged: (id) {
                      if (id != null) refresh(() => targetLoader = id);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('继续安装'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || proceed != true) return;
    }
    setState(() {
      installing = true;
      progress = null;
      message = '正在检查必需依赖…';
    });
    final task=DownloadTasks.begin('$targetGame · ${modLoaders[targetLoader]} · 模组');
    try {
      final plan = await client.dependencyTree(
        version,
        targetGame,
        targetLoader,
      );
      final files = <File>[];
      for (var index = 0; index < plan.length; index++) {
        final item = plan[index];
        final jar = primaryModFile(item)!;
        setState(
          () => message =
              '正在下载并校验 ${index + 1}/${plan.length} · ${jar['filename']}',
        );
        files.add(
          await client.download(item, jar, (value) {
            task.report("下载并校验 ${jar['filename']}",(index+value)/plan.length);
            if (mounted)
              setState(() => progress = (index + value) / plan.length);
          }),
        );
      }
      await installFiles(files, targetLoader, targetGame: targetGame);
      task.finish();
    } catch (failure) {
      task.finish(success:false);
      if (mounted)
        setState(() {
          message = '安装失败：${_errorText(failure)}';
          progress = null;
        });
    } finally {
      if (mounted) setState(() => installing = false);
    }
  }

  Future<void> installPublisher(PublisherFile file) async {
    if (busy || installing) return;
    setState(() {
      installing = true;
      progress = null;
      message = '正在从发布者下载 ${file.fileName}…';
    });
    Directory? staging;
    try {
      final root = await (await client.cacheRoot()).create(recursive: true);
      staging = await root.createTemp('.publisher-');
      final destination = File('${staging.path}/${file.fileName}');
      final request = http.Request('GET', file.cdnUri)..followRedirects = false;
      request.headers['User-Agent'] = modrinthAgent;
      final response = await request.send().timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) {
        await response.stream.listen((_) {}).cancel();
        throw HttpException('发布者下载 HTTP ${response.statusCode}');
      }
      var bytes = 0;
      final sink = destination.openWrite();
      try {
        await sink.addStream(response.stream
          .timeout(const Duration(seconds: 45)).map((chunk) {
        bytes += chunk.length;
        if (bytes > maxModFileSize) throw const FormatException('文件超出大小限制');
        return chunk;
        }));
      } finally {
        await sink.close();
      }
      final digest = await sha256.bind(destination.openRead()).first;
      if (digest.toString() != file.sha256) throw const FormatException('文件校验失败');
      if (mounted) await installFiles([destination], file.loader, local: true, targetGame: file.game);
    } catch (failure) {
      if (mounted) setState(() => message = '安装失败：${_errorText(failure)}');
    } finally {
      try { await staging?.delete(recursive: true); } on FileSystemException { /* Staging is isolated. */ }
      if (mounted) setState(() => installing = false);
    }
  }

  Future<void> manageShaders() async {
    if (loadersFor(game).isEmpty && !canStoreShaderArchive(game)) {
      setState(() => message='请先选择支持的游戏版本');
      return;
    }
    await Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>ShaderManager(
      game:game,initial:game=='1.12.2' && loader.isEmpty ? 'forge' : loader,client:client,save:saveShaderPack)));
  }

  Future<void> manageMods() => showInstalledMods(context, game, onImport: () => importLocal());

  Future<void> importLocal({PublisherFile? publisherFile}) async {
    if (busy || installing) return;
    if (section != CatalogSection.mods) return;
    final options = loadersFor(game);
    final selected =
        publisherFile?.loader ??
        (loader.isNotEmpty
            ? loader
            : await showDialog<String>(
                context: context,
                builder: (dialog) => SimpleDialog(
                  title: Text('为 $game 选择模组加载器'),
                  children: [
                    for (final entry in (options.isEmpty ? modLoaders : options).entries)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(dialog, entry.key),
                        child: Text(entry.value),
                      ),
                  ],
                ),
              ));
    if (!mounted || selected == null) return;
    setState(() {
      installing = true;
      progress = null;
      message = '';
    });
    final staged = <File>[];
    final destination = publisherFile?.game ?? game;
    try {
      if (publisherFile == null) {
        staged.addAll(await pickModDocuments());
      } else {
        final file = await pickDocument();
        if (file != null) staged.add(file);
      }
      if (staged.isEmpty || !mounted) return;
      for (final source in staged) {
        final name = modrinthFileName(source.uri.pathSegments.last);
        if (publisherFile != null && !publisherFile.matches(name)) {
          throw FormatException('请选择 ${publisherFile.fileName}。其他版本可用顶部的「导入文件」。');
        }
      }
      final files = publisherFile == null ? staged : [
        await staged.single.rename('${staged.single.parent.path}/${publisherFile.fileName}'),
      ];
      if (!mounted) return;
      await installFiles(files, selected, local:true, targetGame:destination);
    } catch (failure) {
      if (mounted) setState(() => message = '导入失败：${_errorText(failure)}');
    } finally {
      await discardDocuments(staged);
      if (mounted) setState(() => installing = false);
    }
  }

  Future<void> content([ModJson? version]) async {
    if (busy || installing) return;
    final world=section==CatalogSection.worlds;
    final kind=world?'世界地图':'整合包';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('${version==null?"导入":"下载"}$kind · $game'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(world?'将地图放入 $game 当前实例的单人存档目录，同名世界会自动改名。请确认地图版本匹配。':
            '只安装可信的 Modrinth 整合包。将下载必需的客户端文件，并启用指定加载器。已有文件不会被覆盖。建议使用未装其他 Mod 的实例。'),
          if(world && version!=null) TextButton(onPressed:()=>launchUrl(Uri.parse(version['page'] as String)),
            child:Text('${version["title"]} · CurseForge')),
        ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(version==null?'选择文件':'下载并安装'))]));
    if(ok!=true || !mounted || installing) return;
    final task=version==null?null:DownloadTasks.begin('$game · $kind');
    void status(String text) {task?.report(text);if(mounted)setState((){message=text;progress=null;});}
    setState((){installing=true;message='准备$kind';progress=null;});
    Directory? staging;
    try {
      File? source;
      if (version==null) {
        source=await pickDocument();
        if(source==null){status('已取消');return;}
        staging=source.parent;
        modrinthFileName(source.uri.pathSegments.last,extension:section.extension);
      } else {
        final file=primaryModFile(version,extension:section.extension)!;
        source=await client.download(version,file,(v){task?.report('下载并校验',v);if(mounted)setState(()=>progress=v);},
          extension:section.extension,world:world);
      }
      if (!mounted) return;
      final result=await installArchive(source,game,world,client,status);
      task?.finish();
      status(result);
    } catch(e) {
      status('${kind}安装失败 · ${_errorText(e)}');
    } finally {
      task?.finish(success:false);
      try {await staging?.delete(recursive:true);} on FileSystemException { /* isolated staging */ }
      if(mounted)setState((){installing=false;progress=null;});
    }
  }

  Future<String?> selectGame(BuildContext sheet, String current) {
    var matches = gameOptions;
    return showDialog<String>(
      context: sheet,
      builder: (dialog) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: StatefulBuilder(builder: (_, refresh) => SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: '搜索版本号或快照'),
              onChanged: (input) {
                final id = input.trim().toLowerCase();
                refresh(() {
                  matches = gameOptions.where((v)=>v.toLowerCase().contains(id)).toList();
                });
              },
            ),
            if (matches.isEmpty) const Padding(
              padding: EdgeInsets.all(12), child: Text('没有匹配的版本')),
            Flexible(child: ListView.builder(
              itemCount: matches.length,
              itemBuilder: (_, index) {
                final id = matches[index];
                return ListTile(
                  title: Text(id), selected: current == id,
                  onTap: ()=>Navigator.pop(dialog, id),
                );
              },
            )),
          ]),
        )),
      ),
    );
  }

  Future<void> filters() async {
    var nextGame = game;
    var nextLoader = loadersFor(game).containsKey(loader) ? loader : '';
    final applied = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, refresh) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('筛选下载', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Minecraft 版本'),
                  trailing: TextButton.icon(
                    icon: const Icon(Icons.search),
                    label: Text(nextGame),
                    onPressed: () async {
                      final version = await selectGame(sheet, nextGame);
                      if (version == null || !context.mounted) return;
                      refresh(() {
                        nextGame = version;
                        if (!loadersFor(version).containsKey(nextLoader)) nextLoader = '';
                      });
                    },
                  ),
                ),
                if (section != CatalogSection.shaders && section != CatalogSection.worlds)
                  DropdownButtonFormField<String>(
                    key: ValueKey(nextGame),
                    initialValue: nextLoader,
                    decoration: const InputDecoration(labelText: '加载器'),
                    menuMaxHeight: 280,
                    items: [
                      const DropdownMenuItem(value: '', child: Text('任何适用加载器')),
                      for (final entry in modLoaders.entries.where((e)=>loadersFor(nextGame).containsKey(e.key)))
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (id) {
                      if (id != null) refresh(() => nextLoader = id);
                    },
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(sheet, true),
                  child: const Text('应用筛选'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        game = nextGame;
        loader = nextLoader;
      });
      search();
    }
  }

  void closeProject() {
    setState(() {
      project = null;
      message = '';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.jumpTo(
          listPosition.clamp(0, scroll.position.maxScrollExtent).toDouble(),
        );
      }
    });
  }

  Future<void> enableLoader() async {
    if (installing || loadersFor(game).isEmpty) return;
    final name = modLoaders[loader]!;
    setState(() { installing = true; progress = null; message = '准备 $name'; });
    final downloader = http.Client();
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = loaderChoice(prefs, game);
      final revision = saved.loader == loader ? saved.revision : '';
      final root = await getApplicationSupportDirectory();
      await prepareLoader(game, loader, root, downloader,
        (label) { if (mounted) setState(() => message = label); }, revision: revision);
      if (!mounted) return;
      await Directory('${root.path}/instances/$game-$loader/mods').create(recursive:true);
      if (!await saveLoader(prefs, game, loader)) throw const LaunchPlanFailure('无法保存加载器选择');
      if (mounted) setState(() => message = '已启用 $name。请确认已下载 $game 游戏文件，回首页即可启动。');
    } on LaunchPlanFailure catch (e) {
      if (mounted) setState(() => message = e.reason);
    } catch (_) {
      if (mounted) setState(() => message = '无法准备 $name，请检查网络和本地空间。');
    } finally {
      downloader.close();
      if (mounted) setState(() => installing = false);
    }
  }

  Widget localMods() => PopScope(
    canPop: !installing,
    child: Scaffold(
      appBar: AppBar(title: Text('本地 Mod · $game')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        if (loadersFor(game).isNotEmpty) ...[
          Wrap(spacing: 8, children: [
            for (final entry in loadersFor(game).entries)
              ChoiceChip(label: Text(entry.value), selected: loader == entry.key,
                onSelected: installing ? null : (_) => setState(() {
                  loader = entry.key; message = ''; progress = null;
                })),
          ]),
          Text('退出游戏后，在 MT 管理器添加系统目录，选择 Cheems Launcher → $game-$loader。找不到目录时，先点下方「准备并启用」。'),
          if(loader=='forge') const Text('可导入兼容的 OptiFine JAR。请核对 Minecraft 和 Forge 的版本。'),
          const SizedBox(height: 8),
          Text('无需登录。首次联网准备加载器后即可离线管理 $game 模组。可长按多选，将可信的 Mod 和前置一起导入。'),
        ] else const Text('本地文件库'),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 8, children: [
          if (loadersFor(game).isNotEmpty)
            FilledButton.icon(onPressed: installing ? null : enableLoader,
              icon: const Icon(Icons.extension), label: Text('准备并启用 ${modLoaders[loader]}')),
          OutlinedButton.icon(onPressed: installing ? null : importLocal,
            icon: const Icon(Icons.file_open_outlined), label: Text(loader=='liteloader'?'导入 LITEMOD / JAR':'导入 JAR')),
          OutlinedButton.icon(onPressed: installing ? null : manageMods,
            icon: const Icon(Icons.inventory_2_outlined), label: const Text('管理 Mod')),
          OutlinedButton.icon(onPressed: installing ? null : manageShaders,
            icon: const Icon(Icons.wb_sunny_outlined),label:const Text('管理光影')),
          OutlinedButton(onPressed: installing ? null : () async {
            final prefs=await SharedPreferences.getInstance();
            if(await saveLoader(prefs,game,'') && mounted) Navigator.pop(context);
          },child:const Text('原版 · 不加载 Mod 和光影')),
        ]),
        const SizedBox(height: 16),
        if (installing) LinearProgressIndicator(value: progress),
        if (message.isNotEmpty) Text(message),
      ])),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.localOnly) return localMods();
    final disabled = (busy && (project != null || offset == 0)) || installing;
    final theme = Theme.of(context);
    final detail = project;
    final otherSource = detail != null && directoryEntry(detail);
    final compatible = section == CatalogSection.mods
        ? versions
              .where((version) => isCompatibleModVersion(version, game, loader))
              .toList()
        : versions;
    final visibleVersions = showOtherVersions || compatible.isEmpty
        ? versions
        : compatible;
    return PopScope(
      canPop: !installing && detail == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !installing && !busy && detail != null) closeProject();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 48,
          title: Text(detail == null ? '下载中心' : title(detail)),
          leading: detail == null
              ? null
              : BackButton(onPressed: disabled ? null : closeProject),
          actions: [
            if (installing) IconButton(tooltip:'下载任务',icon:const Icon(Icons.downloading),onPressed:()=>DownloadTasks.open(context)),
            if (section==CatalogSection.packs || section==CatalogSection.worlds)
              TextButton.icon(onPressed:disabled || busy ? null : ()=>content(),
                icon:const Icon(Icons.file_open_outlined),label:Text(section==CatalogSection.packs?'导入 MRPACK':'导入地图 ZIP')),
            if (section == CatalogSection.shaders)
              TextButton.icon(onPressed:disabled ? null : manageShaders,
                icon:const Icon(Icons.wb_sunny_outlined),label:const Text('管理光影')),
            if (detail == null && section == CatalogSection.mods)
              TextButton.icon(
                onPressed: disabled || busy ? null : manageMods,
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('管理 Mod'),
              ),
            if (section == CatalogSection.mods && (detail == null || otherSource))
              TextButton.icon(
                onPressed: disabled || busy ? null : importLocal,
                icon: const Icon(Icons.file_open_outlined),
                label: const Text('导入文件'),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (detail == null) catalogToolbar(disabled),
              if (installing || (busy && (detail != null || offset == 0)))
                LinearProgressIndicator(value: installing ? progress : null),
              if (message.isNotEmpty && !pageFailed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(message),
                ),
              Expanded(
                child: detail == null
                    ? CustomScrollView(
                        key: const PageStorageKey('catalog'),
                        controller: scroll,
                        slivers: [
                          if (modrinthUnavailable && !busy)
                            SliverToBoxAdapter(
                              child: TextButton(
                                onPressed: () => search(),
                                child: const Text('Modrinth 暂时不可用 · 重试'),
                              ),
                            ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                            sliver: SliverGrid.builder(
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 415,
                                    mainAxisExtent: 108,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 10,
                                  ),
                              itemCount: hits.length,
                              itemBuilder: (context, index) => projectCard(
                                hits[index],
                                disabled || busy,
                                theme,
                              ),
                            ),
                          ),
                          if (!busy && hits.isEmpty && !pageFailed)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Text('没有匹配的${section.label}'),
                              ),
                            ),
                          if (busy && offset > 0)
                            const SliverToBoxAdapter(
                              child: Center(
                                child: Padding(
                                  padding: EdgeInsets.all(18),
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            ),
                          if (searchingMods && !busy)
                            SliverToBoxAdapter(
                              child: Center(
                                child: TextButton.icon(
                                  onPressed: () => openExternal(
                                    Uri.https(
                                      'www.curseforge.com',
                                      '/minecraft/search',
                                      {
                                        'class': 'mc-mods',
                                        'search': remoteQuery,
                                      },
                                    ),
                                  ),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text('在 CurseForge 继续搜索'),
                                ),
                              ),
                            ),
                          if (pageFailed)
                            SliverToBoxAdapter(
                              child: Center(
                                child: TextButton(
                                  onPressed: () => search(more: offset > 0),
                                  child: Text('$message · 重试'),
                                ),
                              ),
                            ),
                        ],
                      )
                    : ListView.builder(
                        key: const PageStorageKey('project-versions'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        itemCount: visibleVersions.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0)
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  projectSummary(detail),
                                  const SizedBox(height: 12),
                                  if (otherSource) ...[
                                    ...publisherFiles(detail, disabled),
                                  ] else ...[
                                    Text(
                                      !busy && versions.isEmpty
                                          ? '没有找到适用版本'
                                          : compatible.isEmpty && !busy
                                          ? '当前 $game${loader.isEmpty ? '' : ' / ${modLoaders[loader]}'} 无适用版本，以下是其他版本'
                                          : '可安装版本',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    if (compatible.isNotEmpty &&
                                        versions.length > compatible.length)
                                      TextButton(
                                        onPressed: () => setState(
                                          () => showOtherVersions =
                                              !showOtherVersions,
                                        ),
                                        child: Text(
                                          showOtherVersions
                                              ? '只看当前配置'
                                              : '查看其他版本和加载器',
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            );
                          final version = visibleVersions[index - 1];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card.filled(
                              child: ListTile(
                                title: Text(
                                  version['version_number'] as String,
                                ),
                                subtitle: Text(
                                  [
                                    ...(version['loaders'] as List).map(
                                      (name) => modLoaders[localLoader(name as String)] ?? name,
                                    ),
                                    if (section == CatalogSection.mods &&
                                        !isCompatibleModVersion(
                                          version,
                                          game,
                                          loader,
                                        ))
                                      (version['game_versions'] as List)
                                          .reversed
                                          .take(3)
                                          .join(', '),
                                    if (version['version_type'] != 'release')
                                      '测试版',
                                  ].join(' · '),
                                ),
                                trailing: FilledButton.tonal(
                                  onPressed: disabled ? null : () =>
                                      section == CatalogSection.mods
                                          ? installVersion(version)
                                          : section==CatalogSection.packs ? content(version) : installShader(version),
                                  child: Text(section == CatalogSection.mods ? '安装' : section==CatalogSection.packs ? '安装整合包' : '下载光影'),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget catalogToolbar(bool disabled) {
    final locked = busy || disabled;
    final category = SegmentedButton<CatalogSection>(
      segments: [
        for (final tab in CatalogSection.values)
          ButtonSegment(
            value: tab,
            label: Text(tab.label),
            icon: Icon(tab.icon, size: 18),
          ),
      ],
      selected: {section},
      showSelectedIcon: false,
      onSelectionChanged: locked
          ? null
          : (value) {
              if (value.single == section) return;
              query.clear();
              setState(() => section = value.single);
              search();
            },
    );
    final controls = Row(
      children: [
        Expanded(
          child: TextField(
            controller: query,
            enabled: !locked,
            onSubmitted: (_) => search(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: section == CatalogSection.mods
                  ? '搜索中文或英文模组名'
                  : '搜索${section.label}',
              prefixIcon: IconButton(
                onPressed: locked ? null : () => search(),
                icon: const Icon(Icons.search),
                tooltip: '搜索',
              ),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: locked ? null : filters,
          icon: const Icon(Icons.tune, size: 18),
          label: Text(game),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: LayoutBuilder(
        builder: (_, box) => box.maxWidth >= 940
            ? Row(
                children: [
                  Expanded(child: category),
                  const SizedBox(width: 14),
                  Expanded(child: controls),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [category, const SizedBox(height: 6), controls],
              ),
      ),
    );
  }

  Widget projectImage(ModJson item, double size) {
    final asset = featuredIconAsset(item) ?? (item['icon_asset'] as String?);
    final url = item['icon_url'] as String?;
    final uri = url == null ? null : Uri.tryParse(url);
    final theme = Theme.of(context);
    final fallback = ColoredBox(
      color: theme.colorScheme.secondaryContainer,
      child: Icon(section.icon, color: theme.colorScheme.primary),
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: asset != null
            ? Image.asset(asset, fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => fallback)
            : uri?.scheme == 'https' && uri?.host == 'cdn.modrinth.com'
            ? Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => fallback,
              )
            : fallback,
      ),
    );
  }

  Widget projectSummary(ModJson detail) {
    final pictures =
        (detail['screenshots'] as List<(String, String)>? ??
        const <(String, String)>[]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            projectImage(detail, 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if (title(detail) != detail['title'])
                        detail['title'] as String,
                      if (detail['author'] is String)
                        detail['author'] as String,
                      if (directoryEntry(detail) &&
                          (detail['curseforge'] as String? ?? '').isNotEmpty)
                        'CurseForge',
                    ].join(' · '),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(detail['description']?.toString() ?? ''),
                ],
              ),
            ),
          ],
        ),
        if (pictures.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: ListView.separated(
              itemCount: pictures.length,
              scrollDirection: Axis.horizontal,
              separatorBuilder: (context, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final (url, description) = pictures[index];
                return Tooltip(
                  message: description,
                  child: InkWell(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (dialog) => Dialog(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Image.network(
                                  url,
                                  fit: BoxFit.contain,
                                  semanticLabel: description,
                                  errorBuilder: (context, error, stack) =>
                                      const Text('无法读取图片'),
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(dialog),
                                child: const Text('关闭'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        url,
                        width: 160,
                        height: 92,
                        fit: BoxFit.cover,
                        semanticLabel: description,
                        errorBuilder: (context, error, stack) => SizedBox(
                          width: 160,
                          child: Center(child: Text(description)),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> publisherFiles(ModJson item, bool disabled) {
    final files = item['project_id'] == projectE['project_id']
        ? [
            ...projectEFiles.where((file) => file.game == game),
            ...projectEFiles.where((file) => file.game != game),
          ]
        : const <PublisherFile>[];
    return [
      if (files.isNotEmpty) ...[
        Text('官方文件', style: Theme.of(context).textTheme.titleMedium),
        const Text('选择对应的游戏版本和加载器。'),
        const SizedBox(height: 6),
        for (final file in files)
          Card.filled(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 6,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Minecraft ${file.game} · ${modLoaders[file.loader]}',
                      ),
                      Text(
                        file.fileName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  FilledButton(onPressed: disabled ? null : () => installPublisher(file),
                        child: const Text('下载并安装')),
                  OutlinedButton.icon(
                    onPressed: disabled ? null : () => openExternal(file.downloadUri('projecte')),
                    icon: const Icon(Icons.download_outlined, size: 20),
                    label: const Text('浏览器下载'),
                  ),
                  OutlinedButton(
                      onPressed: disabled
                          ? null
                          : () => importLocal(publisherFile: file),
                      child: const Text('导入'),
                    ),
                ],
              ),
            ),
          ),
      ] else
        const Text('在发布页下载匹配的文件后，可用「导入文件」加入 Cheems。'),
      const SizedBox(height: 4),
      TextButton.icon(
        onPressed: disabled ? null : () => openPublisher(item),
        icon: const Icon(Icons.open_in_new),
        label: Text(
          (item['curseforge'] as String? ?? '').isNotEmpty
              ? '查看 CurseForge 文件'
              : '查看 MC百科资料',
        ),
      ),
    ];
  }

  Widget projectCard(ModJson item, bool disabled, ThemeData theme) {
    return Card.filled(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: disabled ? null : () => openProject(item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              projectImage(item, 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (title(item) != item['title'])
                      Text(
                        item['title'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium,
                      ),
                    Text(
                      item['description']?.toString() ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
