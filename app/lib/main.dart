import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'build_info.dart';
import 'controls_editor.dart';
import 'version_details_page.dart';
import 'launch_page.dart';
import 'mod_center.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid || Platform.isIOS) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight,
    ]);
  }
  runApp(const CheemsApp());
}
class CheemsApp extends StatelessWidget {
  const CheemsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cheems Launcher', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff82b7ff), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xff101722)),
    home: const LauncherHome());
}
class LauncherHome extends StatefulWidget {
  const LauncherHome({super.key});
  @override
  State<LauncherHome> createState() => _LauncherHomeState();
}
class _LauncherHomeState extends State<LauncherHome> {
  int page = 0;
  String query = '';
  final searchController = TextEditingController();
  bool releasesOnly = true;
  GameVersion? selected;
  Catalog? catalog;
  String? error;
  bool loading = true;
  String? savedVersionId;
  @override
  void initState() { super.initState(); refresh(); }
  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await fetchCatalog();
      String? saved;
      try { saved = (await SharedPreferences.getInstance()).getString('selected_game_version'); } catch (_) {}
      if (!mounted) return;
      setState(() {
        catalog=result; loading=false;
        savedVersionId=selected?.id ?? saved;
        for(final v in result.versions) {
          if(v.id==savedVersionId){selected=v;break;}
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() { error = '无法获取官方版本列表，请检查网络后重试。'; loading = false; });
    }
  }
  @override
  void dispose() { searchController.dispose(); super.dispose(); }
  Future<void> selectVersion(GameVersion version) async {
    setState(()=>selected=version);
    try { await (await SharedPreferences.getInstance()).setString('selected_game_version',version.id); } catch (_) {}
  }
  void openDetails(GameVersion version) {
    selectVersion(version);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VersionDetailsPage(version: version)));
  }
  void openLaunch(GameVersion version) {
    selectVersion(version);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LaunchPage(version: version)));
  }
  void navigateTo(int index) {
    if (index != 2) {
      setState(() => page = index);
      return;
    }
    final version = defaultVersion;
    if (version == null) {
      setState(() => page = 1);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请先选择游戏版本')));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModCenter(gameVersion: version.id)));
  }
  @override
  Widget build(BuildContext context) {
    final size=MediaQuery.sizeOf(context);
    final wide=size.width>=600 || size.width>size.height;
    final compact=wide && size.height<430;
    final body=Padding(padding:EdgeInsets.all(compact?8:12),child:switch(page){0=>home(),1=>versions(),_=>settings()});
    const destinations = [NavigationDestination(icon: Icon(Icons.home_outlined), label: '主页'),
      NavigationDestination(icon: Icon(Icons.layers_outlined), label: '版本'),
      NavigationDestination(icon: Icon(Icons.extension_outlined), label: 'Mod'),
      NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置')];
    return Scaffold(
      appBar:AppBar(toolbarHeight:compact?42:56,
        title:Text('Cheems Launcher · v$launcherVersion',style:TextStyle(fontSize:compact?16:20)),
        actions:[IconButton(onPressed:loading?null:refresh,tooltip:'刷新版本',icon:const Icon(Icons.refresh))]),
      body:SafeArea(top:false,child:wide?Row(children:[
        SizedBox(width:compact?64:88,child:ListView(padding:const EdgeInsets.symmetric(vertical:4),children:[
          for(var i=0;i<destinations.length;i++)
            Padding(padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),child:InkWell(
              borderRadius:BorderRadius.circular(10),onTap:()=>navigateTo(i),
              child:Container(padding:const EdgeInsets.symmetric(vertical:7),
                decoration:BoxDecoration(borderRadius:BorderRadius.circular(10),
                  color:page==i?Theme.of(context).colorScheme.secondaryContainer:Colors.transparent),
                child:Column(mainAxisSize:MainAxisSize.min,children:[
                  destinations[i].icon,Text(destinations[i].label,style:const TextStyle(fontSize:12)),
                ])),
            )),
        ])),
        const VerticalDivider(width:1),Expanded(child:body),
      ]):body),
      bottomNavigationBar:wide?null:NavigationBar(selectedIndex:page,destinations:destinations,onDestinationSelected:navigateTo));
  }
  GameVersion? get defaultVersion {
    if (selected != null) return selected;
    final current = catalog;
    if (current == null) return null;
    for (final version in current.versions) {
      if (version.id == current.release) return version;
    }
    return null;
  }
  Widget home() {
    final current=defaultVersion;
    return Column(children:[
      Expanded(child:LayoutBuilder(builder:(context,limits){
        final info=Card(color:const Color(0xff203d56),child:Padding(padding:const EdgeInsets.all(12),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
            const Text('MINECRAFT · JAVA EDITION',style:TextStyle(fontSize:12,color:Color(0xffa7d6ff))),
            const SizedBox(height:4),
            Text(current?.id??'选择游戏版本',style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold)),
            Text(current?.kind=='release'?'正式版':current?.kind??''),
            const SizedBox(height:4),
            const Text('启动前检查本地游戏文件与运行条件。'),
          ],
        )));
        final summary=Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
            const Text('运行状态',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
            const Text('游戏数据：可下载 / 校验'),
            const Text('Java / 图形 / 正版账号：待接入'),
            if(error!=null)Text(error!),
            Text('build $shortBuildSha',style:const TextStyle(fontSize:11)),
          ],
        )));
        return ListView(children:[
          if(limits.maxWidth>=440)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:info),Expanded(child:summary)])
          else ...[info,summary],
          if(loading)const LinearProgressIndicator(),
        ]);
      })),
      const Divider(height:8),
      LayoutBuilder(builder:(context,limits){
        final actions=<Widget>[
          OutlinedButton.icon(onPressed:()=>setState(()=>page=1),icon:const Icon(Icons.layers_outlined),label:const Text('版本')),
          OutlinedButton.icon(onPressed:current==null?null:()=>openDetails(current),icon:const Icon(Icons.download),label:const Text('下载')),
          FilledButton.icon(onPressed:current==null?null:()=>openLaunch(current),icon:const Icon(Icons.play_arrow),label:const Text('开始游戏')),
        ];
        return limits.maxWidth>=330?Row(mainAxisAlignment:MainAxisAlignment.end,children:[
          actions[0],const SizedBox(width:8),actions[1],const SizedBox(width:8),actions[2],
        ]):Wrap(spacing:6,runSpacing:4,children:actions);
      }),
    ]);
  }
  Widget versions() {
    final list=catalog?.search(query,releasesOnly)??[];
    final search=TextField(controller:searchController,onChanged:(value)=>setState(()=>query=value),
      decoration:const InputDecoration(isDense:true,prefixIcon:Icon(Icons.search),hintText:'搜索版本号',border:OutlineInputBorder()));
    final filter=FilterChip(label:const Text('仅正式版'),selected:releasesOnly,onSelected:(v)=>setState(()=>releasesOnly=v));
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      LayoutBuilder(builder:(context,limits)=>limits.maxWidth>=300
        ?Row(children:[Expanded(child:search),const SizedBox(width:8),filter])
        :Column(children:[search,filter])),
      if(loading)const LinearProgressIndicator(),
      if(error!=null)TextButton(onPressed:refresh,child:const Text('版本获取失败，点击重试')),
      Expanded(child:list.isEmpty?Center(child:Text(loading?'正在加载':'暂无匹配版本')):ListView.builder(
        itemCount:list.length,itemBuilder:(context,i){
          final version=list[i];
          return ListTile(dense:true,
            leading:Icon(version.kind=='release'?Icons.inventory_2_outlined:Icons.science_outlined),
            title:Text(version.id),subtitle:Text(version.kind),selected:selected?.id==version.id,
            trailing:IconButton(tooltip:'下载版本',icon:const Icon(Icons.download_outlined),onPressed:()=>openDetails(version)),
            onTap:()=>openDetails(version));
        })),
    ]);
  }
  Widget settings() => ListView(children: [const Text('关于 Cheems Launcher', style: TextStyle(fontSize: 24)), const SizedBox(height: 16),
    ListTile(title: const Text('构建版本'), subtitle: Text('v$launcherVersion · $shortBuildSha')),
    ListTile(title: const Text('当前屏幕方向'), subtitle: Text(MediaQuery.orientationOf(context) == Orientation.landscape ? '横屏' : '竖屏（系统未应用横屏请求）')),
    const ListTile(title: Text('目标平台'), subtitle: Text('Windows / Android / Linux / iOS / iPadOS / macOS')),
    const ListTile(title: Text('当前阶段'), subtitle: Text('官方游戏文件下载；尚不能启动游戏')),
    const ListTile(title: Text('账号'), subtitle: Text('正版微软账号登录待开发')),
    ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}
