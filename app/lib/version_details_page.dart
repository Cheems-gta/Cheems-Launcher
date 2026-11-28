import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'catalog.dart';
import 'build_info.dart';
import 'downloads.dart';
import 'game_install.dart';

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
  InstallProgress? progress;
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
    setState(() { downloading = true; done = false; error = null; progress = null; });
    try {
      final root = await getApplicationSupportDirectory();
      await GameInstaller(client).install(value,root,onProgress:(p){
        if(mounted) setState(()=>progress=p);
      });
      if (!mounted) return;
      setState(() { done = true; });
    } catch (e) {
      if (mounted) setState(() => error = '下载失败：$e');
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }
  String mib(int n) => (n/1048576).toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final value = details;
    final p = progress;
    return PopScope(canPop: !downloading, child: Scaffold(
      appBar: AppBar(title: Text('游戏文件 · ${widget.version.id} · v$launcherVersion')),
      body: SafeArea(child:ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.version.id, style: Theme.of(context).textTheme.headlineMedium),
        Text(widget.version.kind),
        const SizedBox(height: 8),
        if (loading) const LinearProgressIndicator(),
        if (value != null) ...[
          Wrap(spacing:24,runSpacing:8,children:[
            Text('Java 要求：${value.javaMajor?.toString() ?? '旧版未声明'}'),
            Text('客户端：${mib(value.client.size)} MiB（不含资源与依赖）'),
          ]),
          const SizedBox(height:12),
          const Text('下载 Android 预览所需的官方客户端、版本 JSON、资源索引、资源对象、通用 Java 库和日志配置。不会下载不兼容的桌面原生库。'),
          const SizedBox(height:12),
          FilledButton.icon(onPressed: downloading ? null : download,
            icon: const Icon(Icons.download), label: Text(done ? '重新校验游戏数据' : '下载客户端、资源与依赖')),
          if (downloading || p!=null) ...[
            const SizedBox(height:12),
            LinearProgressIndicator(value:p?.fraction),
            if(p!=null) ...[
              Text(p.stage),
              if(p.total>0) Text('${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB'),
            ],
          ],
          if (done) const ListTile(leading: Icon(Icons.verified), title: Text('游戏数据文件校验完成'), subtitle: Text('仍需 Android Java、图形及正版登录模块才能启动')),
          const Text('建议使用 Wi-Fi。已校验文件会被复用；暂不支持后台下载。'),
        ],
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (error != null && value == null) TextButton(onPressed: loading ? null : load, child: const Text('重试')),
      ])),
    ));
  }
}
