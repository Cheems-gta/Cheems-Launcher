import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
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
  const VersionDetailsPage({
    super.key,
    required this.version,
    this.installed = false,
    this.onAccountChanged,
    this.loadDetails,
    this.installFiles,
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
  String saved = '', choice = '';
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
      setState(() => saved = choice = activeLoader(prefs, widget.version.id));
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
      await prepareLoader(value.id, loader, root, client,
          (stage) => report(InstallProgress(stage, 0, 0, 0, 0)));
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
        if (!await saveLoader(prefs, widget.version.id, target)) {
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
    if (installed && saved != choice) return choice.isEmpty ? '切换到原版' : '安装加载器';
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
                      Text(options[choice] ?? '原版 · 不加载 Mod',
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
                              done = false;
                              error = null;
                            });
                          },
                        ),
                    ]),
                    if (loading || downloading) LinearProgressIndicator(value: p?.fraction),
                    if (downloading && p != null)
                      Text(p.total > 0
                          ? '${p.stage} · ${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB'
                          : p.stage),
                    if (done) const Text('游戏文件已就绪，可以开始游戏。'),
                    if (error != null)
                      Text(error!, style: TextStyle(color: theme.colorScheme.error)),
                    if (error != null && value == null)
                      TextButton(onPressed: loading ? null : load, child: const Text('重试')),
                    if (!done && !downloading && value != null)
                      Text(choice.isNotEmpty && !installed
                          ? '游戏下载时会一起安装加载器。各实例的存档和 Mod 分开保存。'
                          : '各实例的存档和 Mod 分开保存。已校验的游戏文件会复用。'),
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
                      version: installed && choice == saved && !loading &&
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
