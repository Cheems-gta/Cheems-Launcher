import 'dart:io';
import 'version_storage.dart' show instanceName;
import 'version_actions.dart';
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
import 'component_icon.dart';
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
  InstallTab tab = InstallTab.loaders;
  final drafts = <String,ComponentPlan>{};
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
        plan = drafts[choice] = catalog.plan(widget.version.id,choice);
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
      // Expose an empty Mods directory to SAF even before the first launch.
      await Directory('${root.path}/instances/${instanceName(value.id,loader)}/mods').create(recursive:true);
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
        if (standaloneVersions.contains(widget.version.id) && !await saveLoader(prefs, widget.version.id, target, revision:revision)) {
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
        drafts.clear();
        plan = drafts[choice] = components!.plan(widget.version.id, choice);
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

  void choose(String loader,String build) {
    choice=loader;
    revision=build;
    plan=drafts.putIfAbsent(choice,()=>components!.plan(widget.version.id,choice));
    edit();
  }

  String get current => loaderLabel(widget.version.id,choice,revision);

  Future<void> summary() async {
    final value=plan!;
    final files=value.jars;
    await showDialog<void>(context:context,builder:(dialog)=>AlertDialog(
      title:const Text('安装清单'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          ListTile(contentPadding:EdgeInsets.zero,leading:ComponentIcon(choice),
            title:Text('Minecraft ${widget.version.id}'),subtitle:Text(current)),
          if(value.optiFine!=null) Text(value.optiFine!.name),
          if(files.isNotEmpty) ...[
            const Divider(),
            const Text('组件与依赖',style:TextStyle(fontWeight:FontWeight.bold)),
            for(final file in files)
              Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Text(componentFile(file))),
          ],
          if(value.pack!=null) ...[
            const Divider(),
            const Text('光影包',style:TextStyle(fontWeight:FontWeight.bold)),
            Text(componentFile(value.options[value.pack]!.first)),
          ],
          const SizedBox(height:12),
          const Text('只添加所选组件。已有的文件可在「本地 Mod」和「管理光影」中管理。'),
        ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('返回'))],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final value=details;
    final p=progress;
    final disabled=loading || downloading || launching || value==null;
    final theme=Theme.of(context);
    final screen=MediaQuery.sizeOf(context);
    final small=screen.height<430 || screen.width<850;
    final count=(plan?.jars.length??0)+(plan?.pack==null?0:1)+(plan?.optiFine==null?0:1);
    final game = widget.version.id;
    final gap = runtimeGap(game);
    final java = value?.javaMajor ?? 8;
    final runtime = java25Games.contains(game) ? 25 : 21;
    final javaLabel = gap != null || java == runtime ? '$java' : '$java → $runtime（兼容测试）';
    final metadata=value==null?'':'Java $javaLabel  ·  客户端 ${mib(value.client.size)} MiB';
    final listButton=TextButton.icon(
      onPressed:disabled?null:summary,
      icon:const Icon(Icons.checklist_rounded),
      label:Text(count==0?'安装清单':'安装清单 ($count)'),
    );
    final actions=Wrap(
      spacing:8,runSpacing:4,alignment:WrapAlignment.end,crossAxisAlignment:WrapCrossAlignment.center,
      children:[
        OutlinedButton.icon(
          onPressed:disabled?null:download,icon:const Icon(Icons.download_rounded),label:Text(action)),
        if (gap == null) StartGameButton(
          version:installed && !changed && !loading && !downloading && error==null?widget.version:null,
          onBusyChanged:(busy)=>setState(()=>launching=busy),
          onAccountChanged:widget.onAccountChanged,
        ),
      ],
    );
    return PopScope(canPop:!downloading,child:Scaffold(
      appBar:AppBar(toolbarHeight:small?46:60,
        automaticallyImplyLeading:false,
        leading:BackButton(onPressed:downloading?(){}:null),
        centerTitle:false,titleSpacing:0,
        title:Text('安装组件 · ${widget.version.id}',style:TextStyle(
          fontSize:small?18:22,fontWeight:FontWeight.w700,color:const Color(0xff16372c))),
        actions:[
          if(installed) InstalledActions(game:game,onRemoved:downloading || launching ? null :
              ()=>Navigator.pop(context,true)),
          if(screen.width>=(installed?790:640) && metadata.isNotEmpty && MediaQuery.textScalerOf(context).scale(14)<19)
            Text(metadata,style:theme.textTheme.bodySmall),
          if(screen.width<(installed?790:640) && value!=null) IconButton(icon:const Icon(Icons.info_outline),
            tooltip:'游戏文件',onPressed:()=>showDialog<void>(context:context,builder:(dialog)=>AlertDialog(
              title:const Text('游戏文件'),content:Text(metadata),actions:[
                TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('返回')),
              ]))),
          const SizedBox(width:10),
        ]),
      body:SafeArea(top:false,child:Column(children:[
        const Divider(height:1,color:Color(0xffdce6e0)),
        Expanded(child:Column(children:[
          if(loading) const LinearProgressIndicator(),
          if(!downloading && !loading && plan!=null && value!=null)
            if (loadersFor(game).isEmpty)
              Expanded(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(12),child:Column(
                mainAxisSize:MainAxisSize.min,children:[
                  Icon(gap == null ? Icons.inventory_2_outlined : Icons.download_for_offline_outlined,
                      size:32,color:const Color(0xff185d49)),
                  Text(gap == null ? '原版 · 兼容测试' : '仅下载游戏文件',style:theme.textTheme.titleMedium),
                  const SizedBox(height:5),
                  Text(historicalGames.contains(game) ? '早期版本使用独立的资源目录，仅测试原版单人游戏。' :
                    gap == null ? '此版本暂不提供自动加载器安装。' : '$gap。下载后暂时无法在手机上启动。',textAlign:TextAlign.center),
                  if(widget.version.kind=='release') ...[
                    const SizedBox(height:8),
                    VersionDownloads(game,'',disabled:disabled),
                    const Text('可浏览 Mod、保存光影包。原版无法直接加载。'),
                  ],
                ]))))
            else Expanded(child:ComponentPicker(plan:plan!,catalog:components!,revision:revision,
              tab:tab,disabled:disabled,onTab:(item)=>setState(()=>tab=item),
              onLoader:choose,onChange:edit)),
          if(downloading) Expanded(child:Center(child:SingleChildScrollView(child:Padding(
            padding:const EdgeInsets.symmetric(horizontal:30,vertical:8),
            child:Column(mainAxisSize:MainAxisSize.min,children:[
              ComponentIcon(choice),const SizedBox(height:8),
              Text('${widget.version.id} · $current',style:theme.textTheme.titleMedium),
              const SizedBox(height:10),LinearProgressIndicator(value:p?.fraction),
              const SizedBox(height:8),Text(p?.stage??'准备游戏文件'),
              if(p!=null && p.total>0)
                Text('${p.completed}/${p.total} 文件 · ${mib(p.bytes)}/${mib(p.totalBytes)} MiB'),
            ]))))),
          if(error!=null) ConstrainedBox(constraints:BoxConstraints(maxHeight:screen.height*.24),
              child:SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(6),child:Wrap(
                crossAxisAlignment:WrapCrossAlignment.center,children:[
                Text(error!,style:TextStyle(color:theme.colorScheme.error)),
                if(value==null) TextButton(onPressed:loading?null:load,child:const Text('重试')),
              ])))),
          if(done) Padding(padding:EdgeInsets.symmetric(vertical:3),
            child:Text(gap == null ? '游戏文件已就绪，可以开始游戏。' : '文件已校验，仅下载。',style:const TextStyle(color:Color(0xff185d49)))),
          if(graphicsPreview.contains(widget.version.id) && !downloading)
            const Text('部分设备的主菜单可能出现黑块或画面倒置，遇到时可换用 1.21.1。',style:TextStyle(color:Color(0xff924818))),
        ])),
        const Divider(height:1,color:Color(0xffdce6e0)),
        Padding(padding:EdgeInsets.symmetric(horizontal:small?10:20,vertical:small?3:10),
          child:LayoutBuilder(builder:(context,box){
            if(box.maxWidth<570 || MediaQuery.textScalerOf(context).scale(14)>18) {
              return Wrap(alignment:WrapAlignment.center,crossAxisAlignment:WrapCrossAlignment.center,
                children:[listButton,actions]);
            }
            return Row(children:[
              ComponentIcon(choice,size:small?30:38),
              const SizedBox(width:8),
              Expanded(child:Text(choice.isEmpty?'已选原版':current,style:theme.textTheme.titleSmall,overflow:TextOverflow.ellipsis)),
              const SizedBox(width:4),listButton,
              const SizedBox(width:6),
              actions,
            ]);
          })),
      ])),
    ));
  }
}
