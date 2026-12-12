import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';
import 'downloads.dart';
import 'game_install.dart';
import 'start_game_button.dart';

class VersionDetailsPage extends StatefulWidget {
  final GameVersion version;
  final VoidCallback? onAccountChanged;
  final Future<VersionDetails> Function(GameVersion)? loadDetails;
  const VersionDetailsPage({
    super.key,
    required this.version,
    this.onAccountChanged,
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
  bool hasLocalFiles = false;
  InstallProgress? progress;
  String? error;
  @override
  void initState() {
    super.initState();
    hasLocalFiles =
        widget.version.kind == 'installed' ||
        widget.version.kind == 'incomplete';
    load();
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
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

  Future<void> download() async {
    final value = details;
    if (loading || downloading || value == null) return;
    setState(() {
      downloading = true;
      done = false;
      error = null;
      progress = null;
    });
    try {
      final root = await getApplicationSupportDirectory();
      await GameInstaller(client).install(
        value,
        root,
        onProgress: (p) {
          if (mounted) setState(() => progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        done = true;
        hasLocalFiles = true;
      });
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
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
        });
      }
    }
  }

  String mib(int n) => (n / 1048576).toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final value = details;
    final p = progress;
    final disabled = loading || downloading;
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
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (graphicsPreview.contains(widget.version.id))
                      const ListTile(
                        leading: Icon(Icons.warning_amber_rounded),
                        title: Text('图形兼容测试'),
                        subtitle: Text('部分设备可能只显示背景或黑屏。建议先选择 1.21.1。'),
                      ),
                    if (loading)
                      const LinearProgressIndicator(),
                    if (value != null)
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          Text(value.javaMajor == 17 ? 'Java 17 版本 · 使用 Java 21 兼容运行' : 'Java 21'),
                          Text('客户端：${mib(value.client.size)} MiB'),
                        ],
                      ),
                    if (value != null) ...[
                      const SizedBox(height: 8),
                      const Text('下载客户端、资源索引、纹理音效、通用 Java 库及版本配置。'),
                      if (downloading || p != null) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: p?.fraction,
                        ),
                        if (p != null) ...[
                          Text(p.stage),
                          if (p.total > 0)
                            Text(
                              '${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB',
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
                    if (error != null && value == null)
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
                          disabled || value == null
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
                            : '下载游戏',
                      ),
                    ),
                    StartGameButton(
                      version: downloading
                          ? null
                          : widget.version,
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
