import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'browser_sign_in.dart';
import 'offline_picker.dart';
import 'fabric.dart';
import 'first_run.dart';
import 'microsoft_auth.dart';
import 'launcher_scenery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'build_info.dart';
import 'game_start_settings.dart';
import 'controls_editor.dart';
import 'version_details_page.dart';
import 'start_game_button.dart';
import 'runtime_probe.dart';
import 'mod_center.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid || Platform.isIOS) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight,
    ]);
    if (Platform.isAndroid) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark, systemNavigationBarIconBrightness: Brightness.dark,
      ));
    }
  }
  runApp(const CheemsApp());
}
class CheemsApp extends StatelessWidget {
  const CheemsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: standaloneAppName, debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff397b60)),
      scaffoldBackgroundColor: const Color(0xfff5f9f7),
      cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.all(4)),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0)),
    home: const FirstRun(child: LauncherHome()));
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
  OfflineGameProfile? offlineGameProfile;
  String scenery = 'meadow';
  String? wallpaperPath;
  bool pickingWallpaper = false;
  bool signingIn = false;
  bool fabric = false;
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
        offlineGameProfile = BrowserSignIn.offlineProfile(p);
        fabric = p.getBool(fabricKey) ?? false;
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
  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    String? saved;
    try { saved = (await SharedPreferences.getInstance()).getString('selected_game_version'); } catch (_) {}
    if (saved != null && mounted) {
      final cached = cachedVersions.where((v) => v.id == saved).firstOrNull;
      if (cached != null) setState(() => selected = cached);
    }
    if (!mounted) return;
    try {
      final result = await fetchCatalog();
      if (!mounted) return;
      setState(() {
        catalog=result; loading=false;
          final savedVersionId = selected?.id ?? saved;
          for(final v in result.versions) {
            if(v.id==savedVersionId && standaloneVersions.contains(v.id)){selected=v;break;}
          }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        error = '版本列表暂不可用，可启动已下载的游戏。';
        loading = false;
      });
    }
  }
  @override
  void dispose() { searchController.dispose(); super.dispose(); }
  Future<void> selectVersion(GameVersion version) async {
    setState(()=>selected=version);
    try { await (await SharedPreferences.getInstance()).setString('selected_game_version',version.id); } catch (_) {}
  }
  Future<void> openDetails(GameVersion version) async {
    selectVersion(version);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      VersionDetailsPage(version: version, onAccountChanged: refreshOfflineGameProfile)));
  }
  Future<void> navigateTo(int index) async {
    if (index != 2) {
      setState(() {
        page = index;
        if (index == 1) { query = ''; searchController.clear(); }
      });
      return;
    }
    final version = defaultVersion;
    if (version == null) {
      setState(() => page = 1);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请先选择游戏版本')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModCenter(
        gameVersion: version.id, initialLoader: version.id == '1.21.1' && fabric ? 'fabric' : '')));
  }

  @override
  Widget build(BuildContext context) {
    final size=MediaQuery.sizeOf(context);
    final wide=size.width>=600 || size.width>size.height;
    final compact=wide && size.height<430;
    final body=Padding(padding:EdgeInsets.symmetric(horizontal:compact?6:12,vertical:compact?4:10),child:switch(page){0=>home(),1=>versions(),_=>settings()});
    const destinations = [NavigationDestination(icon: Icon(Icons.home_outlined), label: '主页'),
      NavigationDestination(icon: Icon(Icons.layers_outlined), label: '版本'),
      NavigationDestination(icon: Icon(Icons.extension_outlined), label: '下载中心'),
      NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置')];
    final toolbarHeight = compact ? 38.0 : 52.0;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar:AppBar(toolbarHeight:toolbarHeight,
        flexibleSpace: ColoredBox(color: Colors.white.withValues(alpha:.42)),
        title:Row(children:[const Icon(Icons.terrain_rounded,color:Color(0xff397b60)),const SizedBox(width:8),Flexible(child:FittedBox(fit:BoxFit.scaleDown,child:Text(standaloneAppName,style:TextStyle(fontSize:compact?16:20,fontWeight:FontWeight.w700))))]),
        actions:[IconButton(onPressed:()=>setState(()=>page=3),tooltip:'外观设置',icon:const Icon(Icons.wallpaper_outlined)),IconButton(onPressed:loading?null:refresh,tooltip:'刷新版本',icon:const Icon(Icons.refresh))]),
      body: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: LauncherScenery(scenery:scenery,wallpaperPath:wallpaperPath)),
        SafeArea(child:wide?Row(children:[
        SizedBox(width:compact?76:88,child:GlassPanel(radius:0,opacity:.46,child:ListView(padding:const EdgeInsets.symmetric(vertical:2),children:[
          for(var i=0;i<destinations.length;i++)
            Padding(padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),child:InkWell(
              borderRadius:BorderRadius.circular(10),onTap:()=>navigateTo(i),
              child:Container(padding:EdgeInsets.symmetric(vertical:compact?5:8),
                decoration:BoxDecoration(borderRadius:BorderRadius.circular(10),
                  color:page==i?Theme.of(context).colorScheme.secondaryContainer.withValues(alpha:.82):Colors.transparent),
                child:Column(mainAxisSize:MainAxisSize.min,children:[
                  destinations[i].icon,FittedBox(fit:BoxFit.scaleDown,child:Text(destinations[i].label,style:const TextStyle(fontSize:12))),
                ])),
            )),
        ]))),
        Expanded(child:page==0?body:GlassPanel(radius:12,opacity:.76,child:body)),
      ]):page==0?body:GlassPanel(radius:12,opacity:.76,child:body)),
      ]),
      bottomNavigationBar:wide?null:NavigationBar(selectedIndex:page,destinations:destinations,onDestinationSelected:navigateTo));
  }
  GameVersion? get defaultVersion {
    if (selected != null) return selected;
    final current = catalog;
    if (current == null) return embeddedRuntime ? runtimeVersion : null;
    for (final version in current.versions) {
      if (version.id == (embeddedRuntime ? '1.21.1' : current.release)) return version;
    }
    return null;
  }
  Future<void> changeMicrosoftAccount() async {
    if(signingIn) return;
    if(!BrowserSignIn.available) { notify('此版本尚未配置微软登录'); return; }
    setState(()=>signingIn=true);
    try {
      await BrowserSignIn.signIn(context);
      await refreshOfflineGameProfile();
      if(mounted) notify('正版账号验证成功');
    } on AuthFailure catch(e) {
      if(mounted) notify(e.reason=='java_ownership_not_verified'
          ? '未确认 Java 版所有权，请使用已购买游戏的账号。'
          : '授权未完成（${e.reason}）');
    } catch(_) {
      if(mounted) notify('微软设备码登录已取消或未完成。');
    } finally {
      if(mounted) setState(()=>signingIn=false);
    }
  }
  Future<void> changeCachedAccount({required bool forget, bool trial = false}) async {
    if (signingIn) return;
    setState(() => signingIn = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (forget) {
        if (offlineGameProfile?.demo == true && BrowserSignIn.session == null) {
          BrowserSignIn.endTrial();
        } else {
          await BrowserSignIn.signOut(preferences);
        }
        if (mounted) setState(() => offlineGameProfile = BrowserSignIn.offlineProfile(preferences));
      } else {
        if (!mounted) return;
        final profile = await chooseOffline(context, trial: trial);
        if (mounted && profile != null) setState(() => offlineGameProfile = profile);
      }
    } catch (_) {
      if (mounted) notify('无法读取或更新离线账号档案');
    } finally {
      if (mounted) setState(() => signingIn = false);
    }
  }

  Future<void> refreshOfflineGameProfile() async {
    final preferences = await SharedPreferences.getInstance();
    if (mounted) setState(() => offlineGameProfile = BrowserSignIn.offlineProfile(preferences));
  }

  Widget accountPanel() {
    final online = BrowserSignIn.session?.playerName;
    final offline = offlineGameProfile?.playerName;
    return GlassPanel(opacity:.65,child:Padding(
      padding:const EdgeInsets.all(10),
      child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const CircleAvatar(backgroundColor:Color(0xffdceee3),foregroundColor:Color(0xff32694d),child:Icon(Icons.person_outline)),
          const SizedBox(width:10),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(online ?? offline ?? '欢迎回来',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700)),
            Text(online!=null?'微软账号':offline!=null?(offlineGameProfile!.demo?'本地档案 · 官方试玩':'正版离线 · 完整单人'):'选择登录方式',style:const TextStyle(fontSize:12)),
          ])),
        ]),
        const SizedBox(height:8),
        Wrap(spacing:6,runSpacing:4,children:[
          if (online == null)
            OutlinedButton.icon(onPressed:signingIn ? null : changeMicrosoftAccount,
              icon:const Icon(Icons.account_circle_outlined,size:17),
              label:Text(signingIn ? '正在授权' : '微软设备码登录')),
          OutlinedButton.icon(onPressed:signingIn ? null : () => changeCachedAccount(forget: false),
              icon:const Icon(Icons.wifi_off,size:17),label:const Text('离线登录')),
          if (online == null && offline == null)
            TextButton(onPressed:signingIn ? null : () => changeCachedAccount(forget:false, trial:true),
              child:const Text('官方试玩')),
          if (online != null || offline != null)
            TextButton(onPressed:signingIn ? null : () => changeCachedAccount(forget: true),
              child:Text(offlineGameProfile?.demo == true ? '结束试玩' : '退出账号')),

        ]),
        if (online == null && offline == null)
          const Text('首次验证正版后，可离线玩完整单人游戏和已安装的 Mod。',style:TextStyle(fontSize:11,color:Color(0xff54675c))),
      ]),
    ));
  }
  Future<void> openLocalMods(GameVersion game) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModCenter(gameVersion: game.id, localOnly: true)));
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => fabric = prefs.getBool(fabricKey) ?? false);
  }

  Future<void> chooseLoader() async {
    final choice = await showDialog<bool>(context:context,builder:(dialog)=>SimpleDialog(
      title:const Text('1.21.1 启动实例'), children:[
        SimpleDialogOption(onPressed:()=>Navigator.pop(dialog,false),child:const Text('原版')),
        SimpleDialogOption(onPressed:()=>Navigator.pop(dialog,true),child:const Text('Fabric 0.16.14')),
        const Padding(padding:EdgeInsets.symmetric(horizontal:24,vertical:8),child:Text(
          '两种实例的存档分开保存。Fabric 首次运行需下载加载器，并会运行已安装的 1.21.1 Fabric 模组。请只加载可信文件。')),
      ]));
    if (!mounted || choice == null) return;
    final saved = await (await SharedPreferences.getInstance()).setBool(fabricKey, choice);
    if (mounted && saved) setState(()=>fabric=choice);
    if (mounted && !saved) notify('无法保存启动实例');
  }

  Widget home() {
    final current=defaultVersion;
    return Column(children:[
      Expanded(child: LayoutBuilder(builder:(context,limits) {
        final roomy = limits.maxWidth >= 530;
        final hero=GlassPanel(opacity:.42,child:Padding(
          padding:const EdgeInsets.all(12),child:Column(
          mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('MINECRAFT / JAVA EDITION',style:TextStyle(fontSize:10,letterSpacing:.8,fontWeight:FontWeight.w700,color:Color(0xff244d40))),
            const SizedBox(height:4),
            Text('开启你的世界',style:TextStyle(fontSize:roomy?23:25,height:1.15,fontWeight:FontWeight.w800,color:const Color(0xff173f33))),
            const SizedBox(height:6),
            Text(current==null?'选择游戏版本':'${current.id} · ${versionKind(current)}',style:const TextStyle(fontSize:14,fontWeight:FontWeight.w600,color:Color(0xff254e42))),
            if (current != null) Wrap(spacing: 6, runSpacing: 4, children: [
              if (current.id == '1.21.1') OutlinedButton.icon(icon: const Icon(Icons.extension_outlined,size:16),
                onPressed: chooseLoader, label: Text(fabric ? 'Fabric 0.16.14' : '原版 · 切换加载器')),
              OutlinedButton.icon(onPressed: () => openLocalMods(current),
                icon: const Icon(Icons.folder_open_outlined, size:16), label: const Text('本地 Mod')),
            ]),
            if(loading)const LinearProgressIndicator(),
            if(error!=null)Text(error!,style:const TextStyle(fontSize:12)),
            TextButton.icon(onPressed:()=>setState(()=>page=3),icon:const Icon(Icons.wallpaper_outlined,size:16),label:const Text('更换背景')),
          ])));
        return ListView(padding:const EdgeInsets.all(4),children:[
          if(roomy) Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            SizedBox(width:limits.maxWidth*.36,child:hero),
            const Spacer(),
            SizedBox(width:limits.maxWidth*.48,child:accountPanel()),
          ]) else ...[hero,const SizedBox(height:8),accountPanel()],
        ]);
      })),
      const SizedBox(height:4),
      Align(alignment:Alignment.centerRight,child:GlassPanel(opacity:.57,radius:14,child:Padding(
        padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),
        child:SingleChildScrollView(scrollDirection:Axis.horizontal,reverse:true,child:Row(spacing:8,children:[
          OutlinedButton.icon(onPressed:()=>navigateTo(1),icon:const Icon(Icons.layers_outlined),label:const Text('版本')),
          OutlinedButton.icon(onPressed:current==null?null:()=>openDetails(current),icon:const Icon(Icons.download),label:const Text('下载')),
          OutlinedButton.icon(onPressed:()=>navigateTo(2),icon:const Icon(Icons.extension_outlined),label:const Text('下载中心')),
          StartGameButton(version: current, onAccountChanged: refreshOfflineGameProfile),
        ])),
      ))),
    ]);
  }
  String versionKind(GameVersion version) => switch (version.kind) {
    'installed' => '已安装',
    'incomplete' => '待补全',
    'release' => '正式版',
    _ => version.kind,
  };

  Widget versions() {
    final list = [
      ...(catalog?.search(query,releasesOnly) ??
        cachedVersions.where((v) => v.id.contains(query.trim())).toList()).where((version) =>
        standaloneVersions.contains(version.id)),
    ];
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
            title:Text(version.id),subtitle:Text(versionKind(version)),selected:selected?.id==version.id,
            trailing:IconButton(tooltip:'下载版本',icon:const Icon(Icons.download_outlined),onPressed:()=>openDetails(version)),
            onTap:()=>openDetails(version));
        })),
    ]);
  }
  Widget settings() => ListView(children: [
    const Text('外观与背景',style:TextStyle(fontSize:22,fontWeight:FontWeight.w700)),
    const SizedBox(height:6),
    Wrap(spacing:8,runSpacing:6,children:[
      for(final option in const [('meadow','开阔草原'),('coast','蔚蓝海岸'),('sunrise','暖阳山谷')])
        ChoiceChip(label:Text(option.$2),selected:scenery==option.$1,onSelected:pickingWallpaper?null:(_)=>changeScenery(option.$1)),
      if(wallpaperPath!=null)ChoiceChip(label:const Text('我的图片'),selected:scenery=='custom',onSelected:pickingWallpaper?null:(_)=>changeScenery('custom')),
      OutlinedButton.icon(onPressed:pickingWallpaper?null:pickWallpaper,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text(pickingWallpaper?'正在导入':'从相册选择')),
    ]),
    const SizedBox(height:8),
    SizedBox(height:100,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:LauncherScenery(scenery:scenery,wallpaperPath:wallpaperPath))),
    ListTile(leading:const Icon(Icons.person_outline),title:const Text('离线档案'),
      subtitle:Text(offlineGameProfile?.playerName ?? '创建或选择本地玩家'),onTap:()=>changeCachedAccount(forget:false)),
    ListTile(title:const Text('用户协议'),onTap:()=>showPolicy(context,false)),
    ListTile(title:const Text('隐私政策'),onTap:()=>showPolicy(context,true)),
    const ListTile(title:Text('开源组件'),subtitle: Text('启动参数处理 © The HMCL Authors · GPL-3.0-or-later 及附加条款。另使用 OpenJDK、GLFW、LWJGL、MobileGlues 和 OpenAL Soft。')),
    const Divider(),
    const Text('关于 Cheems Launcher', style: TextStyle(fontSize: 20)), const SizedBox(height: 8),
    ListTile(title: const Text('构建版本'), subtitle: Text('$launcherVersion · $shortBuildSha')),
    ListTile(title: const Text('当前屏幕方向'), subtitle: Text(MediaQuery.orientationOf(context) == Orientation.landscape ? '横屏' : '竖屏（系统未应用横屏请求）')),
    const ListTile(title: Text('游戏运行环境'), subtitle: Text('Cheems Android · Java 21 · 自动分配内存')),
    GameStartSettings(key: ValueKey(defaultVersion?.id ?? runtimeVersion.id),
      version: defaultVersion?.id ?? runtimeVersion.id),
      ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}
