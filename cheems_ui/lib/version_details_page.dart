import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';
import 'component_install_page.dart';
import 'downloads.dart';
import 'game_install.dart';
import 'start_game_button.dart';
import 'fcl_backend.dart';

class VersionDetailsPage extends StatefulWidget {
  final GameVersion version;
  final VoidCallback? onAccountChanged;
  final ValueChanged<String>? onInstalled;
  final ValueChanged<String>? onArchived;
  final Future<VersionDetails> Function(GameVersion)? loadDetails;
  const VersionDetailsPage({
    super.key,
    required this.version,
    this.onAccountChanged,
    this.onInstalled,
    this.onArchived,
    this.loadDetails,
  });
  @override
  State<VersionDetailsPage> createState() => _VersionDetailsPageState();
}

class _VersionDetailsPageState extends State<VersionDetailsPage> {
  final client = http.Client();
  late final service = DownloadService(client);
  VersionDetails? details;
  bool loading = true, downloading = false, done = false;
  bool cancelling = false;
  bool fetchingLoaders = false;
  bool archiving = false;
  bool hasLocalFiles = false;
  bool retryDownload = false;
  late String game;
  late GameVersion target;
  String loader = '';
  String? loaderVersion;
  List<String> loaderVersions = [];
  InstallProgress? progress;
  StreamSubscription<Map<String, Object?>>? installUpdates;
  String? error;
  @override
  void initState() {
    super.initState();
    game = widget.version.id;
    target = widget.version;
    hasLocalFiles =
        widget.version.kind == 'installed' ||
        widget.version.kind == 'incomplete';
    if (fclBackend) {
      installUpdates = fclInstallProgress.listen(updateInstallProgress);
    }
    load();
  }

  @override
  void dispose() {
    installUpdates?.cancel();
    client.close();
    super.dispose();
  }

  void updateInstallProgress(Map<String, Object?> update) {
    if (!mounted ||
        !downloading ||
        (update['version'] != game && update['version'] != target.id))
      return;
    final stage = switch (update['stage']) {
      'loader' => '正在准备加载器',
      'java' => '正在准备加载器需要的 Java',
      'metadata' => '读取版本和下载地址',
      'files' => '下载客户端和游戏库',
      'assets' => '下载纹理和音效',
      'checking' => '检查并补全游戏文件',
      _ => '准备下载',
    };
    setState(
      () => progress = InstallProgress(
        stage,
        update['completed'] as int,
        update['total'] as int,
        0,
        0,
      ),
    );
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (fclBackend) {
        if (hasLocalFiles) {
          try {
            final info = await fclChannel.invokeMapMethod<String, String>(
              'modTarget',
              {'version': widget.version.id},
            );
            if (!mounted) return;
            game = info?['game'] ?? game;
            loader = info?['loader'] ?? '';
            loaderVersion = info?['loaderVersion'];
            loaderVersions = [if (loaderVersion != null) loaderVersion!];
          } on PlatformException {
            // Checking the saved installation still works when its metadata is unavailable.
          }
        }
        final installed =
            await fclChannel.invokeMethod<bool>('installed', {
              'version': target.id,
            }) ==
            true;
        if (!mounted) return;
        if (installed || widget.version.url.isEmpty) {
          setState(() {
            loading = false;
            done = installed;
            hasLocalFiles = hasLocalFiles || installed;
          });
          return;
        }
      }
      final value = await (widget.loadDetails ?? service.details)(
        widget.version,
      );
      if (!mounted) return;
      setState(() {
        details = value;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = '版本详情读取失败：$e';
        loading = false;
      });
    }
  }

  Future<void> selectLoader(String value) async {
    final previousVersion = value == loader ? loaderVersion : null;
    setState(() {
      if (value != loader) {
        loader = value;
        loaderVersion = null;
        loaderVersions = [];
        target = value.isEmpty
            ? GameVersion(game, 'release', '')
            : widget.version;
        done = false;
        hasLocalFiles = false;
      }
      error = null;
      fetchingLoaders = true;
    });
    try {
      if (value.isEmpty) {
        final installed =
            await fclChannel.invokeMethod<bool>('installed', {
              'version': game,
            }) ==
            true;
        if (mounted)
          setState(() {
            done = installed;
            hasLocalFiles = installed;
          });
      } else {
        final versions =
            await fclChannel.invokeListMethod<String>('loaderVersions', {
              'version': game,
              'loader': value,
            }) ??
            [];
        if (!mounted) return;
        setState(() {
          loaderVersions = {
            if (previousVersion != null) previousVersion,
            ...versions,
          }.toList();
          loaderVersion = previousVersion ?? versions.firstOrNull;
          if (loaderVersions.isEmpty)
            error = '$game 没有可用的 ${modLoaders[value]} 版本。';
        });
      }
    } on PlatformException catch (failure) {
      if (mounted)
        setState(() => error = '加载器列表获取失败：${failure.message ?? failure.code}');
    } finally {
      if (mounted) setState(() => fetchingLoaders = false);
    }
  }

  Future<void> openComponents() async {
    final newInstance = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ComponentInstallPage(
          game: game,
          initial: {
            if (loader.isNotEmpty && loaderVersion != null)
              loader: loaderVersion!,
          },
        ),
      ),
    );
    if (!mounted || newInstance == null) return;
    widget.onInstalled?.call(newInstance);
    setState(() {
      target = GameVersion(newInstance, 'installed', '');
      hasLocalFiles = true;
      done = true;
      error = null;
    });
    try {
      final data = await fclChannel.invokeMapMethod<String, String>(
        'modTarget',
        {'version': newInstance},
      );
      if (!mounted) return;
      setState(() {
        loader = data?['loader'] ?? '';
        loaderVersion = data?['loaderVersion'];
        loaderVersions = [if (loaderVersion != null) loaderVersion!];
      });
    } on PlatformException {
      // The installed instance is still available to play.
    }
  }

  Future<void> download() async {
    final value = details;
    if (loading ||
        downloading ||
        fetchingLoaders ||
        (!fclBackend && value == null))
      return;
    if (loader.isNotEmpty && loaderVersion == null && !done) return;
    final verify = done || retryDownload || hasLocalFiles;
    setState(() {
      downloading = true;
      done = false;
      error = null;
      progress = fclBackend ? const InstallProgress('准备下载', 0, 0, 0, 0) : null;
    });
    try {
      if (fclBackend) {
        if (loader.isNotEmpty && loaderVersion != null && !hasLocalFiles) {
          final instance = await fclChannel.invokeMethod<String>(
            'installLoader',
            {
              'version': game,
              'loader': loader,
              'loaderVersion': loaderVersion,
              'selected': target.id,
            },
          );
          if (!mounted) return;
          if (instance == null) throw StateError('未返回已安装的游戏实例');
          target = GameVersion(instance, 'installed', '');
        } else {
          await fclChannel.invokeMethod<void>('install', {
            'version': target.id,
            'verify': verify,
          });
        }
        widget.onInstalled?.call(target.id);
      } else {
        final root = await getApplicationSupportDirectory();
        await GameInstaller(client).install(
          value!,
          root,
          onProgress: (p) {
            if (mounted) setState(() => progress = p);
          },
        );
      }
      if (!mounted) return;
      setState(() {
        done = true;
        hasLocalFiles = true;
        retryDownload = false;
      });
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          retryDownload = true;
          error = e.code == 'cancelled'
              ? '下载已取消，可以继续补全游戏文件。'
              : '${progress?.stage ?? "下载"}失败：${e.message ?? e.code}。可以重试。';
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '下载失败：$e');
    } finally {
      if (mounted) {
        setState(() {
          downloading = false;
          cancelling = false;
          if (fclBackend) progress = null;
        });
      }
    }
  }

  Future<void> archiveLocal() async {
    final id = target.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('移出本地实例 $id？'),
        content: const Text(
          '实例文件夹会移到游戏目录的 cheems-instance-backups 中。实例内的存档、模组和设置随文件夹一起备份，共享资源继续保留。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('移出并备份'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      archiving = true;
      error = null;
    });
    try {
      final backup = await fclChannel.invokeMethod<String>('archiveVersion', {
        'version': id,
      });
      if (!mounted) return;
      widget.onArchived?.call(id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('实例已备份到 ${backup ?? "cheems-instance-backups"}'),
        ),
      );
      Navigator.pop(context);
    } on PlatformException catch (failure) {
      if (mounted) setState(() => error = failure.message ?? '无法移出实例');
    } finally {
      if (mounted) setState(() => archiving = false);
    }
  }

  Future<void> cancelDownload() async {
    setState(() => cancelling = true);
    try {
      await fclChannel.invokeMethod<void>('cancelInstall');
    } on PlatformException {
      if (mounted) {
        setState(() {
          cancelling = false;
          error = '暂时无法取消下载，可以再试一次。';
        });
      }
    }
  }

  String mib(int n) => (n / 1048576).toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final value = details;
    final p = progress;
    final loaderLabel = modLoaders[loader];
    final disabled = loading || downloading || fetchingLoaders || archiving;
    return PopScope(
      canPop: !downloading,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 48,
          title: Text('游戏文件 · ${widget.version.id}'),
          actions: [
            if (fclBackend && hasLocalFiles && widget.onArchived != null)
              IconButton(
                onPressed: disabled ? null : archiveLocal,
                tooltip: '移出本地实例并备份',
                icon: const Icon(Icons.archive_outlined),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (loading || fetchingLoaders)
                      const LinearProgressIndicator(),
                    if (fclBackend && !loading) ...[
                      const Text('游戏加载器'),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          DropdownButton<String>(
                            value: loader,
                            hint: const Text('游戏加载器'),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text('原版'),
                              ),
                              for (final item in modLoaders.entries)
                                DropdownMenuItem(
                                  value: item.key,
                                  child: Text(item.value),
                                ),
                            ],
                            onChanged: disabled
                                ? null
                                : (item) {
                                    if (item != null && item != loader)
                                      selectLoader(item);
                                  },
                          ),
                          if (loaderLabel != null && loaderVersions.isNotEmpty)
                            DropdownButton<String>(
                              value: loaderVersion,
                              menuMaxHeight: 280,
                              items: [
                                for (final version in loaderVersions)
                                  DropdownMenuItem(
                                    value: version,
                                    child: Text(version),
                                  ),
                              ],
                              onChanged: disabled
                                  ? null
                                  : (version) {
                                      if (version == null ||
                                          version == loaderVersion)
                                        return;
                                      setState(() {
                                        loaderVersion = version;
                                        done = false;
                                        hasLocalFiles = false;
                                        error = null;
                                      });
                                    },
                            ),
                          if (loaderLabel != null && !fetchingLoaders)
                            TextButton(
                              onPressed: disabled
                                  ? null
                                  : () => selectLoader(loader),
                              child: Text(
                                loaderVersions.isEmpty
                                    ? '重试加载器列表'
                                    : '查看全部加载器版本',
                              ),
                            ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: disabled ? null : openComponents,
                          icon: const Icon(Icons.tune),
                          label: const Text('选择更多加载器、光影与 API'),
                        ),
                      ),
                      if (loaderLabel != null)
                        Text(
                          done
                              ? '已安装实例 · ${target.id}'
                              : '将安装 Minecraft $game 与 $loaderLabel。',
                        ),
                    ],
                    if (value != null)
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          Text('Java：${value.javaMajor?.toString() ?? '未声明'}'),
                          Text('客户端：${mib(value.client.size)} MiB'),
                        ],
                      ),
                    if (value != null || fclBackend && !loading) ...[
                      const SizedBox(height: 8),
                      const Text('下载客户端、资源索引、纹理音效、通用 Java 库及版本配置。'),
                      if (downloading || p != null) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: fclBackend && p != null && p.total > 0
                              ? (p.completed / p.total)
                                    .clamp(0.0, 1.0)
                                    .toDouble()
                              : p?.fraction,
                        ),
                        if (p != null) ...[
                          Text(cancelling ? '正在取消下载' : p.stage),
                          if (p.total > 0)
                            Text(
                              fclBackend
                                  ? '${p.completed}/${p.total} 个资源文件'
                                  : '${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB',
                            ),
                        ],
                      ],
                      if (done) const Text('游戏文件已就绪，可以开始游戏。'),
                      const Text('重新校验会补下载损坏或缺失的文件。共用纹理、音效和运行库会复用。'),
                    ],
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (error != null && value == null && loader.isEmpty)
                      TextButton(
                        onPressed: loading ? null : load,
                        child: const Text('重试'),
                      ),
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
                      onPressed:
                          disabled ||
                              (!fclBackend && value == null) ||
                              (loaderLabel != null &&
                                  !done &&
                                  loaderVersion == null)
                          ? null
                          : download,
                      icon: const Icon(Icons.download),
                      label: Text(
                        downloading
                            ? '下载中'
                            : done
                            ? '重新校验'
                            : hasLocalFiles
                            ? '继续下载'
                            : loaderLabel == null
                            ? '下载游戏'
                            : '下载游戏和 $loaderLabel',
                      ),
                    ),
                    if (fclBackend && downloading)
                      TextButton(
                        onPressed: cancelling ? null : cancelDownload,
                        child: const Text('取消下载'),
                      ),
                    StartGameButton(
                      version: downloading || (fclBackend && !done)
                          ? null
                          : target,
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
