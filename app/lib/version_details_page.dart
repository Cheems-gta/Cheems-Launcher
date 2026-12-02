import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'catalog.dart';
import 'downloads.dart';
import 'game_install.dart';
import 'launch_page.dart';
import 'start_game_button.dart';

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
    return PopScope(canPop:!downloading,child:Scaffold(
      appBar:AppBar(toolbarHeight:48,title:Text('游戏文件 · ${widget.version.id}')),
      body:SafeArea(child:Column(children:[
        Expanded(child:ListView(padding:const EdgeInsets.all(12),children:[
          if(loading)const LinearProgressIndicator(),
          if(value!=null)...[
            Wrap(spacing:16,runSpacing:4,children:[
              Text('Java：${value.javaMajor?.toString()??'未声明'}'),
              Text('客户端：${mib(value.client.size)} MiB'),
            ]),
            const SizedBox(height:8),
            const Text('下载客户端、资源索引、纹理音效、通用 Java 库及版本配置。'),
            if(downloading||p!=null)...[
              const SizedBox(height:8),
              LinearProgressIndicator(value:p?.fraction),
              if(p!=null)...[
                Text(p.stage),
                if(p.total>0)Text('${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB'),
              ],
            ],
            if(done)const Text('数据下载校验完成，可以进行启动检查。'),
            const Text('已校验的游戏文件可以复用。'),
          ],
          if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
          if(error!=null&&value==null)TextButton(onPressed:loading?null:load,child:const Text('重试')),
        ])),
        Padding(padding:const EdgeInsets.all(8),child:Wrap(spacing:8,runSpacing:4,children:[
          OutlinedButton.icon(onPressed:downloading||value==null?null:download,icon:const Icon(Icons.download),
            label:Text(downloading?'下载中':done?'重新校验':'下载游戏')),
          StartGameButton(version: downloading ? null : widget.version),
          OutlinedButton.icon(onPressed:downloading?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(
            builder:(_)=>LaunchPage(version:widget.version))),icon:const Icon(Icons.play_arrow),label:const Text('启动检查')),
        ])),
      ])),
    ));
  }
}
