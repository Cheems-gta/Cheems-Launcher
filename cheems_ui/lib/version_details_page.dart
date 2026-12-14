import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'component_picker.dart';
import 'install_components.dart';
import 'modrinth_client.dart';
import 'downloads.dart';
import 'fabric.dart';
import 'game_install.dart';
import 'game_launch_plan.dart';
import 'mod_loaders.dart';
import 'start_game_button.dart';

typedef InstallFiles = Future<void> Function(
  VersionDetails details, String loader, ValueChanged<InstallProgress> progress,
);

class VersionDetailsPage extends StatefulWidget {
  final GameVersion version;
  final bool installed;
  final VoidCallback? onAccountChanged;
  final Future<VersionDetails> Function(GameVersion)? loadDetails;
  final InstallFiles? installFiles;
  final ComponentCatalog? componentCatalog;
  const VersionDetailsPage({
    super.key,
    required this.version,
    this.installed = false,
    this.onAccountChanged,
    this.loadDetails,
    this.installFiles,
    this.componentCatalog,
  });
  @override
  State<VersionDetailsPage> createState() => _VersionDetailsPageState();
}

class _VersionDetailsPageState extends State<VersionDetailsPage> {
  final client = http.Client();
  late final service = DownloadService(client);
  late final options = loadersFor(widget.version.id);
  VersionDetails? details;
  bool loading = true, downloading = false, launching = false, done = false;
  late bool installed = widget.installed || widget.version.kind == 'installed';
  String saved = '', choice = '', savedRevision = '', revision = '';
  ComponentCatalog? components;
  ComponentPlan? plan;
  bool get changed => choice != saved || revision != savedRevision ||
      (!done && (plan?.pending ?? false));

  void edit() => setState(() {
    done = false;
    error = null;
    progress = null;
  });
  InstallProgress? progress;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  Future<VersionDetails> readDetails(GameVersion game) async {
    if (installed) {
      return service.installedDetails(game, await getApplicationSupportDirectory());
    }
    return service.details(game);
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final catalog = widget.componentCatalog ?? await ComponentCatalog.read();
      if (!mounted) return;
      setState(() {
        components = catalog;
        saved = choice = activeLoader(prefs, widget.version.id);
        savedRevision = revision = activeRevision(prefs, widget.version.id);
        plan = catalog.plan(widget.version.id,choice);
      });
      final value = await (widget.loadDetails ?? readDetails)(widget.version);
      if (mounted) setState(() => details = value);
    } catch (e) {
      if (mounted) setState(() => error = '版本详情读取失败：$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> install(VersionDetails value, String loader,
      ValueChanged<InstallProgress> report) async {
    final root = await getApplicationSupportDirectory();
    await GameInstaller(client).install(value, root, onProgress: report);
    if (loader.isNotEmpty) {
      void stage(String label) => report(InstallProgress(label, 0, 0, 0, 0));
      await prepareLoader(value.id, loader, root, client, stage, revision:revision);
      await plan!.install(root, ModrinthClient(client:client), stage);
    }
  }

  Future<void> download() async {
    final value = details;
    if (loading || downloading || launching || value == null) return;
    final target = choice;
    setState(() {
      downloading = true;
      done = false;
      error = null;
      progress = null;
    });
    try {
      await (widget.installFiles ?? install)(value, target, (p) {
        if (mounted) setState(() => progress = p);
      });
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await saveLoader(prefs, widget.version.id, target, revision:revision)) {
          throw const LaunchPlanFailure('无法保存加载器选择，请重试。');
        }
      } catch (_) {
        // SharedPreferences updates its memory cache before writing to disk.
        await prefs.reload();
        rethrow;
      }
      if (!mounted) return;
      setState(() {
        saved = target;
        savedRevision = revision;
        done = installed = true;
      });
    } on LaunchPlanFailure catch (e) {
      if (mounted) setState(() => error = e.reason);
    } catch (e) {
      if (mounted) setState(() => error = '${progress?.stage ?? "下载"}失败：$e，请重试。');
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  String get action {
    if (downloading) return '下载中';
    if (installed && !done && plan?.pending == true) return '安装所选组件';
    if (installed && changed) return choice.isEmpty ? '切换到原版' : '安装加载器';
    if (installed) return '重新校验';
    return widget.version.kind == 'incomplete' ? '继续下载' : '下载游戏';
  }

  String mib(int n) => (n / 1048576).toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final value = details;
    final p = progress;
    final disabled = loading || downloading || launching || value == null;
    final theme = Theme.of(context);
    return PopScope(
      canPop: !downloading,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 48,
          title: Text('游戏文件 · ${widget.version.id}'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  children: [
                    Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text('Mod 加载器', style: theme.textTheme.titleMedium),
                      Text(choice.isEmpty ? '原版 · 不加载 Mod' : loaderLabel(widget.version.id,choice,revision),
                          style: TextStyle(color: theme.colorScheme.primary)),
                    ]),
                    Wrap(spacing: 8, children: [
                      for (final id in ['', ...options.keys])
                        ChoiceChip(
                          label: Text(id.isEmpty ? '原版' : modLoaders[id]!),
                          selected: choice == id,
                          onSelected: disabled ? null : (_) {
                            if (choice == id) return;
                            setState(() {
                              choice = id;
                              revision = choice == saved ? savedRevision : '';
                              plan = components!.plan(widget.version.id, choice);
                              progress = null;
                              done = false;
                              error = null;
                            });
                          },
                        ),
                    ]),
                    if (choice.isNotEmpty && plan != null && !downloading && !done)
                      ComponentPicker(plan: plan!, revision:revision, disabled:disabled,
                        onRevision:(v) { revision=v; edit(); }, onChange:edit),
                    if (loading || downloading) LinearProgressIndicator(value: p?.fraction),
                    if (downloading && p != null)
                      Text(p.total > 0
                          ? '${p.stage} · ${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB'
                          : p.stage),
                    if (done) Wrap(crossAxisAlignment:WrapCrossAlignment.center, children:[
                      const Text('游戏文件已就绪，可以开始游戏。'),
                      if (choice.isNotEmpty) TextButton(onPressed: disabled ? null : () {
                        plan = components!.plan(widget.version.id,choice);
                        edit();
                      }, child:const Text('继续选择组件')),
                    ]),
                    if (error != null)
                      Text(error!, style: TextStyle(color: theme.colorScheme.error)),
                    if (error != null && value == null)
                      TextButton(onPressed: loading ? null : load, child: const Text('重试')),
                    if (!done && !downloading && value != null)
                      Text(choice.isNotEmpty
                          ? '只添加本次选择的组件，已安装的 Mod 和光影可在下载中心管理。'
                          : '选择加载器后可指定版本、前置 Mod 和光影。原版不加载 Mod。'),
                    const SizedBox(height: 6),
                    if (value != null)
                      Wrap(spacing: 16, children: [
                        Text(value.javaMajor == 17 ? 'Java 17 版本 · 使用 Java 21 兼容运行' : 'Java 21'),
                        Text('客户端：${mib(value.client.size)} MiB'),
                      ]),
                    if (graphicsPreview.contains(widget.version.id))
                      Text('图形兼容测试 · 部分设备可能只显示背景或黑屏，建议先选择 1.21.1。',
                          style: TextStyle(color: theme.colorScheme.error)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: disabled ? null : download,
                      icon: const Icon(Icons.download),
                      label: Text(action),
                    ),
                    StartGameButton(
                      version: installed && !changed && !loading &&
                              !downloading && error == null
                          ? widget.version : null,
                      onBusyChanged: (busy) => setState(() => launching = busy),
                      onAccountChanged: widget.onAccountChanged,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
