import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'browser_sign_in.dart';
import 'launcher_scenery.dart';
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
    theme: ThemeData(useMaterial3: true, brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff397b60)),
      scaffoldBackgroundColor: const Color(0xfff5f9f7),
      cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.all(4)),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff5f9f7), surfaceTintColor: Colors.transparent)),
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
  String profileName = '';
  String scenery = 'meadow';
  String? wallpaperPath;
  bool pickingWallpaper = false;
  @override
  void initState() { super.initState(); restoreAppearance(); refresh(); }
  Future<void> restoreAppearance() async {
    try {
      final p = await SharedPreferences.getInstance();
      final theme = p.getString('launcher_scenery') ?? 'meadow';
      final root = await getApplicationSupportDirectory();
      final file = File('${root.path}/launcher-wallpaper.img');
      final exists = await file.exists();
      if (!mounted) return;
      setState(() {
        profileName = p.getString('launcher_local_profile') ?? '';
        wallpaperPath = exists ? file.path : null;
        scenery = ['meadow','coast','sunrise'].contains(theme) || (theme == 'custom' && exists) ? theme : 'meadow';
      });
    } catch (_) {}
  }
  Future<void> changeScenery(String value) async {
    if (pickingWallpaper) return;
    setState(() => scenery = value);
    try { await (await SharedPreferences.getInstance()).setString('launcher_scenery', value); }
    catch (_) { if (mounted) notify('背景设置无法保存'); }
  }
  void notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
  Future<void> pickWallpaper() async {
    if (pickingWallpaper) return;
    setState(() => pickingWallpaper = true);
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, maxHeight: 1920, imageQuality: 90);
      if (image == null) return;
      if (await image.length() > 20 * 1024 * 1024) { if (mounted) notify('请选择 20 MB 以内的图片'); return; }
      final root = await getApplicationSupportDirectory();
      final destination = File('${root.path}/launcher-wallpaper.img');
      final pending = File('${destination.path}.part');
      try {
        await image.saveTo(pending.path);
        final provider = FileImage(destination);
        await provider.evict();
        await pending.rename(destination.path);
      } finally { if (await pending.exists()) await pending.delete(); }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('launcher_scenery','custom');
      if (mounted) setState(() { wallpaperPath = destination.path; scenery = 'custom'; });
    } catch (_) { if (mounted) notify('无法导入图片，请尝试 JPG 或 PNG'); }
    finally { if (mounted) setState(() => pickingWallpaper = false); }
  }
  Future<void> editProfile() async {
    String candidate = profileName;
    final value = await showDialog<String>(context: context, builder: (ctx) {
      final form = GlobalKey<FormState>();
      return AlertDialog(
        title: const Text('离线登录 · 本地档案'),
        content: Form(key: form, child: TextFormField(
          initialValue: candidate, maxLength: 16, autofocus: true,
          decoration: const InputDecoration(labelText:'用户名', helperText:'3–16 位字母、数字或下划线'),
          onChanged: (v) => candidate = v.trim(),
          validator: (_) => RegExp(r'^[A-Za-z0-9_]{3,16}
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
        title:Row(children:[const Icon(Icons.terrain_rounded,color:Color(0xff397b60)),const SizedBox(width:8),Text('Cheems Launcher',style:TextStyle(fontSize:compact?16:20,fontWeight:FontWeight.w700))]),
        actions:[IconButton(onPressed:()=>setState(()=>page=3),tooltip:'外观设置',icon:const Icon(Icons.wallpaper_outlined)),IconButton(onPressed:loading?null:refresh,tooltip:'刷新版本',icon:const Icon(Icons.refresh))]),
      body:SafeArea(top:false,child:wide?Row(children:[
        SizedBox(width:compact?72:96,child:ListView(padding:const EdgeInsets.symmetric(vertical:4),children:[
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
  Widget accountPanel(GameVersion? current) {
    final online = BrowserSignIn.session?.playerName;
    return Card(color: Colors.white.withValues(alpha:0.94),child:Padding(
      padding:const EdgeInsets.all(12),
      child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const CircleAvatar(backgroundColor:Color(0xffdceee3),foregroundColor:Color(0xff32694d),child:Icon(Icons.person_outline)),
          const SizedBox(width:10),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(online ?? (profileName.isEmpty?'欢迎回来':profileName),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w700)),
            Text(online!=null?'微软账号':profileName.isEmpty?'选择登录方式':'本地离线档案',style:const TextStyle(fontSize:12)),
          ])),
        ]),
        const SizedBox(height:8),
        Wrap(spacing:6,runSpacing:4,children:[
          OutlinedButton.icon(onPressed:editProfile,icon:const Icon(Icons.person_outline,size:17),label:Text(profileName.isEmpty?'离线登录':'编辑档案')),
          OutlinedButton.icon(onPressed:current==null?null:()=>openLaunch(current),icon:const Icon(Icons.account_circle_outlined,size:17),label:const Text('微软登录')),
        ]),
        const Text('本地档案不授予游戏所有权；实际启动仍需正版授权。',style:TextStyle(fontSize:11,color:Color(0xff54675c))),
      ]),
    ));
  }
  Widget home() {
    final current=defaultVersion;
    return Column(children:[
      Expanded(child:ClipRRect(borderRadius:BorderRadius.circular(20),child:Stack(fit:StackFit.expand,children:[
        LauncherScenery(scenery:scenery,wallpaperPath:wallpaperPath),
        LayoutBuilder(builder:(context,limits) {
          final hero=Padding(padding:const EdgeInsets.all(12),child:Column(
            mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('MINECRAFT / JAVA EDITION',style:TextStyle(fontSize:11,letterSpacing:1.2,fontWeight:FontWeight.w700,color:Color(0xff32694d))),
              const SizedBox(height:4),
              const Text('开启你的世界',style:TextStyle(fontSize:28,height:1.1,fontWeight:FontWeight.w800,color:Color(0xff173f33))),
              const SizedBox(height:8),
              Text(current==null?'选择游戏版本':'${current.id}  ·  ${current.kind=="release"?"正式版":current.kind}',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w600,color:Color(0xff254e42))),
              const SizedBox(height:6),
              TextButton.icon(onPressed:()=>setState(()=>page=3),icon:const Icon(Icons.wallpaper_outlined,size:16),label:const Text('更换背景')),
            ]));
          final heroCard=Card(color:Colors.white.withValues(alpha:0.86),child:hero);
          return ListView(padding:const EdgeInsets.all(12),children:[
            if(limits.maxWidth>=470)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:6,child:heroCard),Expanded(flex:5,child:accountPanel(current))])
            else ...[heroCard,accountPanel(current)],
            if(loading)const LinearProgressIndicator(),
            if(error!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Text(error!))),
          ]);
        }),
      ]))),
      const SizedBox(height:6),
      LayoutBuilder(builder:(context,limits)=>Wrap(alignment:WrapAlignment.end,spacing:8,runSpacing:4,children:[
        OutlinedButton.icon(onPressed:()=>setState(()=>page=1),icon:const Icon(Icons.layers_outlined),label:const Text('版本')),
        OutlinedButton.icon(onPressed:current==null?null:()=>openDetails(current),icon:const Icon(Icons.download),label:const Text('下载')),
        OutlinedButton.icon(onPressed:()=>navigateTo(2),icon:const Icon(Icons.extension_outlined),label:const Text('Mod')),
        FilledButton.icon(onPressed:current==null?null:()=>openLaunch(current),icon:const Icon(Icons.play_arrow),label:const Text('开始游戏')),
      ])),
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
  Widget settings() => ListView(children: [
    const Text('外观与背景',style:TextStyle(fontSize:22,fontWeight:FontWeight.w700)),
    const SizedBox(height:6),
    Wrap(spacing:8,runSpacing:6,children:[
      for(final option in const [('meadow','晴日草地'),('coast','海边微风'),('sunrise','暖阳山谷')])
        ChoiceChip(label:Text(option.$2),selected:scenery==option.$1,onSelected:pickingWallpaper?null:(_)=>changeScenery(option.$1)),
      if(wallpaperPath!=null)ChoiceChip(label:const Text('我的图片'),selected:scenery=='custom',onSelected:pickingWallpaper?null:(_)=>changeScenery('custom')),
      OutlinedButton.icon(onPressed:pickingWallpaper?null:pickWallpaper,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text(pickingWallpaper?'正在导入':'从相册选择')),
    ]),
    const SizedBox(height:8),
    SizedBox(height:100,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:LauncherScenery(scenery:scenery,wallpaperPath:wallpaperPath))),
    ListTile(leading:const Icon(Icons.person_outline),title:const Text('本地离线档案'),subtitle:Text(profileName.isEmpty?'尚未创建':profileName),onTap:editProfile),
    const Divider(),
    const Text('关于 Cheems Launcher', style: TextStyle(fontSize: 20)), const SizedBox(height: 8),
    ListTile(title: const Text('构建版本'), subtitle: Text('v$launcherVersion · $shortBuildSha')),
    ListTile(title: const Text('当前屏幕方向'), subtitle: Text(MediaQuery.orientationOf(context) == Orientation.landscape ? '横屏' : '竖屏（系统未应用横屏请求）')),
    const ListTile(title: Text('目标平台'), subtitle: Text('Windows / Android / Linux / iOS / iPadOS / macOS')),
    const ListTile(title: Text('当前阶段'), subtitle: Text('官方游戏文件下载；尚不能启动游戏')),
    const ListTile(title: Text('账号'), subtitle: Text('微软正版登录入口保留；预览包不包含游戏运行环境')),
    ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}
).hasMatch(candidate) ? null : '请输入有效用户名',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          if (profileName.isNotEmpty) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('退出档案')),
          FilledButton(onPressed: () { if (form.currentState?.validate() == true) Navigator.pop(ctx, candidate); }, child: const Text('保存')),
        ],
      );
    });
    if (value == null || !mounted) return;
    try {
      await (await SharedPreferences.getInstance()).setString('launcher_local_profile',value);
      if (mounted) setState(() => profileName = value);
    } catch (_) { if (mounted) notify('无法保存本地档案'); }
  }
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
