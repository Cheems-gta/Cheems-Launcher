import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'catalog.dart';
import 'downloads.dart';

class VersionDetailsPage extends StatefulWidget {
  final GameVersion version;
  const VersionDetailsPage({super.key, required this.version});
  @override
  State<VersionDetailsPage> createState() => _VersionDetailsPageState();
}
class _VersionDetailsPageState extends State<VersionDetailsPage> {
  final client = http.Client();
  late final service = DownloadService(client);
  VersionDetails? details;
  bool loading = true, downloading = false, done = false;
  double progress = 0;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { client.close(); super.dispose(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final value = await service.details(widget.version);
      if (!mounted) return;
      setState(() { details = value; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = '版本详情读取失败：$e'; loading = false; });
    }
  }
  Future<void> download() async {
    final value = details;
    if (value == null || downloading) return;
    setState(() { downloading = true; done = false; error = null; progress = 0; });
    try {
      final root = await getApplicationSupportDirectory();
      await service.downloadClient(value, root, onProgress: (n, total) {
        if (mounted) setState(() => progress = n / total);
      });
      if (!mounted) return;
      setState(() { done = true; });
    } catch (e) {
      if (mounted) setState(() => error = '下载失败：$e');
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final value = details;
    return PopScope(canPop: !downloading, child: Scaffold(
      appBar: AppBar(title: Text(widget.version.id)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.version.id, style: Theme.of(context).textTheme.headlineMedium),
        Text(widget.version.kind),
        const SizedBox(height: 16),
        if (loading) const LinearProgressIndicator(),
        if (value != null) ...[
          ListTile(title: const Text('Java 版本要求'), subtitle: Text(value.javaMajor?.toString() ?? '旧版未声明')),
          ListTile(title: const Text('客户端 JAR 大小'), subtitle: Text('${(value.client.size / 1048576).toStringAsFixed(1)} MiB')),
          const Text('仅下载官方客户端文件，并验证 SHA-1 与长度。尚未安装依赖或资源，不能启动游戏。'),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: downloading ? null : download,
            icon: const Icon(Icons.download), label: Text(done ? '重新检查文件' : '下载客户端 JAR')),
          if (downloading) ...[LinearProgressIndicator(value: progress), Text('${(progress*100).toStringAsFixed(1)}%')],
          if (done) const ListTile(leading: Icon(Icons.verified), title: Text('客户端完整性校验通过'), subtitle: Text('不是完整游戏安装')),
        ],
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (error != null && value == null) TextButton(onPressed: loading ? null : load, child: const Text('重试')),
      ]),
    ));
  }
}
