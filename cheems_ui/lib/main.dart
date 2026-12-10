import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'browser_sign_in.dart';
import 'microsoft_auth.dart';
import 'launcher_scenery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'build_info.dart';
import 'controls_editor.dart';
import 'version_details_page.dart';
import 'start_game_button.dart';
import 'runtime_probe.dart';
import 'mod_center.dart';
import 'fcl_backend.dart';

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
  if (fclBackend) listenToFcl();
  runApp(const CheemsApp());
}
class CheemsApp extends StatelessWidget {
  const CheemsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cheems Launcher', debugShowCheckedModeBanner: false,
    navigatorKey: cheemsNavigator,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff397b60)),
      scaffoldBackgroundColor: const Color(0xfff5f9f7),
      cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.all(4)),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0)),
    home: fclBackend ? const FclSetup(child: LauncherHome()) : const LauncherHome());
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
  bool releasesOnly = !fclBackend;
  GameVersion? selected;
  Catalog? catalog;
  String? error;
  bool loading = true;
  List<GameVersion> localVersions = const [];
  bool localRefreshing = false;
  String? localError;
  String profileName = '';
  OfflineGameProfile? offlineGameProfile;
  String scenery = 'meadow';
  String? wallpaperPath;
  bool pickingWallpaper = false;
  bool signingIn = false;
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
        offlineGameProfile = BrowserSignIn.offlineProfile(p);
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
        title: const Text('编辑本地昵称'),
        content: Form(key: form, child: TextFormField(
          initialValue: candidate, maxLength: 16, autofocus: true,
          decoration: const InputDecoration(labelText:'用户名', helperText:'3–16 位字母、数字或下划线'),
          onChanged: (v) => candidate = v.trim(),
          validator: (_) => RegExp(r'^[A-Za-z0-9_]{3,16}$').hasMatch(candidate) ? null : '请输入有效用户名',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          if (profileName.isNotEmpty) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('清除昵称')),
          FilledButton(onPressed: () { if (form.currentState?.validate() == true) Navigator.pop(ctx, candidate); }, child: const Text('保存')),
        ],
      );
    });
    if (value == null || !mounted) return;
    try {
      await (await SharedPreferences.getInstance()).setString('launcher_local_profile',value);
      if (mounted) setState(() => profileName = value);
      await refreshOfflineGameProfile();
    } catch (_) { if (mounted) notify('无法保存本地档案'); }
  }
  Future<void> refreshLocalVersions(String? saved) async {
    if (!fclBackend || localRefreshing) return;
    setState(() { localRefreshing = true; localError = null; });
    try {
      final states = await fclChannel.invokeMapMethod<String, bool>('localVersionStates') ?? {};
      if (!mounted) return;
      setState(() {
        localVersions = [for (final entry in states.entries)
          GameVersion(entry.key, entry.value ? 'installed' : 'incomplete', '')];
        final id = selected?.id ?? saved;
        final ready = localVersions.where((v) => v.kind == 'installed');
        selected = ready.where((v) => v.id == id).firstOrNull ?? ready.firstOrNull;
      });
    } on PlatformException {
      if (mounted) setState(() => localError = '无法读取本地版本，点击重试。');
    } finally {
      if (mounted) setState(() => localRefreshing = false);
    }
  }

  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    String? saved;
    try { saved = (await SharedPreferences.getInstance()).getString('selected_game_version'); } catch (_) {}
    await refreshLocalVersions(saved);
    if (!mounted) return;
    try {
      final result = await fetchCatalog();
      if (!mounted) return;
      setState(() {
        catalog=result; loading=false;
        if (!fclBackend) {
          final savedVersionId = selected?.id ?? saved;
          for(final v in result.versions) {
            if(v.id==savedVersionId){selected=v;break;}
          }
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        error = localVersions.isEmpty ? '无法获取官方版本列表，请检查网络后重试。' : '当前离线，可使用本机已安装的版本。';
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
  void selectInstalled(String instance) {
    if (!mounted) return;
    final version = GameVersion(instance, 'installed', '');
    setState(() => localVersions = [version, ...localVersions.where((local) => local.id != instance)]);
    selectVersion(version);
  }

  void removeLocalSelection(String id) {
    final official = catalog?.versions.where((version) => version.id == id).firstOrNull;
    setState(() {
      localVersions = localVersions.where((version) => version.id != id).toList();
      if (selected?.id == id) selected = fclBackend
          ? localVersions.where((version) => version.kind == 'installed').firstOrNull
          : official ?? localVersions.firstOrNull;
    });
    final current = selected;
    if (current != null) {
      selectVersion(current);
    } else {
      SharedPreferences.getInstance().then((prefs) => prefs.remove('selected_game_version'));
    }
  }

  Future<void> openDetails(GameVersion version) async {
    if (!fclBackend) selectVersion(version);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      VersionDetailsPage(version: version, onAccountChanged: refreshOfflineGameProfile,
        onInstalled: selectInstalled, onArchived: removeLocalSelection)));
    if (mounted) await refreshLocalVersions(selected?.id);
  }
  Future<void> navigateTo(int index) async {
    if (index != 2) {
      setState(() {
        page = index;
        if (index == 1) { query = ''; searchController.clear(); }
      });
      if (index == 1 && fclBackend) await refreshLocalVersions(selected?.id);
      return;
    }
    final version = defaultVersion;
    if (version == null && !fclBackend) {
      setState(() => page = 1);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请先选择游戏版本')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModCenter(
        gameVersion: version?.id ?? catalog?.release ?? runtimeVersion.id,
        onInstalled: selectInstalled,
        onGameDownloads: fclBackend ? openGameDownloads : null)));
    if (mounted && fclBackend) await refreshLocalVersions(selected?.id);
  }

  Future<String?> openGameDownloads() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _GameDownloadsPage(
        initialCatalog: catalog,
        onOpen: (version) => openDetails(localVersions.where((v) => v.id == version.id).firstOrNull ?? version))));
    if (!mounted) return null;
    await refreshLocalVersions(selected?.id);
    return mounted ? defaultVersion?.id : null;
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
        title:Row(children:[const Icon(Icons.terrain_rounded,color:Color(0xff397b60)),const SizedBox(width:8),Text('Cheems Launcher',style:TextStyle(fontSize:compact?16:20,fontWeight:FontWeight.w700))]),
        actions:[IconButton(onPressed:()=>setState(()=>page=3),tooltip:'外观设置',icon:const Icon(Icons.wallpaper_outlined)),IconButton(onPressed:loading?null:refresh,tooltip:'刷新版本',icon:const Icon(Icons.refresh))]),
      body: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: LauncherScenery(scenery:scenery,wallpaperPath:wallpaperPath)),
        SafeArea(child:wide?Row(children:[
        SizedBox(width:compact?58:72,child:GlassPanel(radius:0,opacity:.46,child:ListView(padding:const EdgeInsets.symmetric(vertical:2),children:[
          for(var i=0;i<destinations.length;i++)
            Padding(padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),child:InkWell(
              borderRadius:BorderRadius.circular(10),onTap:()=>navigateTo(i),
              child:Container(padding:EdgeInsets.symmetric(vertical:compact?5:8),
                decoration:BoxDecoration(borderRadius:BorderRadius.circular(10),
                  color:page==i?Theme.of(context).colorScheme.secondaryContainer.withValues(alpha:.82):Colors.transparent),
                child:Column(mainAxisSize:MainAxisSize.min,children:[
                  destinations[i].icon,Text(destinations[i].label,style:const TextStyle(fontSize:12)),
                ])),
            )),
        ]))),
        Expanded(child:page==0?body:GlassPanel(radius:12,opacity:.76,child:body)),
      ]):page==0?body:GlassPanel(radius:12,opacity:.76,child:body)),
      ]),
      bottomNavigationBar:wide?null:NavigationBar(selectedIndex:page,destinations:destinations,onDestinationSelected:navigateTo));
  }
  GameVersion? get defaultVersion {
    if (fclBackend) return selected?.kind == 'installed' ? selected : null;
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
  Future<void> changeCachedAccount({required bool forget}) async {
    if (signingIn) return;
    setState(() => signingIn = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (forget) {
        await BrowserSignIn.signOut(preferences);
        if (mounted) setState(() => offlineGameProfile = null);
      } else {
        final profile = await BrowserSignIn.switchToOffline(preferences);
        if (mounted) setState(() => offlineGameProfile = profile);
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
            Text(online ?? offline ?? (profileName.isEmpty?'欢迎回来':profileName),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700)),
            Text(online!=null?'微软账号':offline!=null?(offlineGameProfile!.demo?'离线单人试玩':'离线单人游戏'):profileName.isEmpty?'选择登录方式':'本地昵称',style:const TextStyle(fontSize:12)),
          ])),
        ]),
        const SizedBox(height:8),
        Wrap(spacing:6,runSpacing:4,children:[
          if (online == null)
            OutlinedButton.icon(onPressed:signingIn ? null : changeMicrosoftAccount,
              icon:const Icon(Icons.account_circle_outlined,size:17),
              label:Text(signingIn ? '正在授权' : '微软设备码登录')),
          if (online != null || offline == null)
            OutlinedButton.icon(onPressed:signingIn ? null : () => changeCachedAccount(forget: false),
              icon:const Icon(Icons.wifi_off,size:17),label:Text(online == null ? '离线登录' : '切换到离线单人')),
          if (online != null || offline != null)
            TextButton(onPressed:signingIn ? null : () => changeCachedAccount(forget: true),
              child:const Text('退出账号')),

        ]),
        if (online == null && offline == null)
          const Text('离线登录可直接单人试玩。已验证的玩家档案可离线玩完整版。',style:TextStyle(fontSize:11,color:Color(0xff54675c))),
      ]),
    ));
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
            if(loading)const LinearProgressIndicator(),
            if(error!=null)Text(error!,style:const TextStyle(fontSize:12)),
            TextButton.icon(onPressed:()=>setState(()=>page=3),icon:const Icon(Icons.wallpaper_outlined,size:16),label:const Text('更换背景')),
          ])));
        return ListView(padding:const EdgeInsets.all(4),children:[
          if(roomy) Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            SizedBox(width:limits.maxWidth*.30,child:hero),
            const Spacer(),
            SizedBox(width:limits.maxWidth*.35,child:accountPanel()),
          ]) else ...[hero,const SizedBox(height:8),accountPanel()],
        ]);
      })),
      const SizedBox(height:4),
      Align(alignment:Alignment.centerRight,child:GlassPanel(opacity:.57,radius:14,child:Padding(
        padding:const EdgeInsets.symmetric(horizontal:8,vertical:3),
        child:Wrap(alignment:WrapAlignment.end,spacing:8,runSpacing:4,children:[
          OutlinedButton.icon(onPressed:()=>navigateTo(1),icon:const Icon(Icons.layers_outlined),label:const Text('版本')),
          if (!fclBackend) OutlinedButton.icon(onPressed:current==null?null:()=>openDetails(current),icon:const Icon(Icons.download),label:const Text('下载')),
          OutlinedButton.icon(onPressed:()=>navigateTo(2),icon:const Icon(Icons.extension_outlined),label:const Text('下载中心')),
          StartGameButton(version: localRefreshing || current?.kind == 'incomplete' ? null : current, onAccountChanged: refreshOfflineGameProfile),
        ]),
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
    if (fclBackend) return installedVersions();
    final list = [
      ...localVersions.where((version) => version.id.toLowerCase().contains(query.trim().toLowerCase())),
      ...(catalog?.search(query,releasesOnly) ?? []).where((version) =>
        localVersions.every((installed) => installed.id != version.id)),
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
  Widget installedVersions() {
    final list = localVersions.where((version) =>
      version.id.toLowerCase().contains(query.trim().toLowerCase())).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: TextField(controller: searchController,
          onChanged: (value) => setState(() => query = value),
          decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search),
            hintText: '搜索已安装版本', border: OutlineInputBorder()))),
        IconButton(tooltip: '刷新本地版本', onPressed: localRefreshing ? null :
          () => refreshLocalVersions(selected?.id), icon: const Icon(Icons.refresh)),
      ]),
      if (localRefreshing) const LinearProgressIndicator(),
      if (localError != null) TextButton(onPressed: localRefreshing ? null :
        () => refreshLocalVersions(selected?.id), child: Text(localError!)),
      Expanded(child: list.isEmpty ? Center(child: Text(localRefreshing ? '正在读取本地版本…' :
        localVersions.isEmpty ? '暂无已安装版本，请前往下载中心安装游戏。' : '没有匹配的本地版本')) :
        ListView.builder(itemCount: list.length, itemBuilder: (context, index) {
          final version = list[index];
          final ready = version.kind == 'installed';
          final active = ready && selected?.id == version.id;
          return ListTile(dense: true,
            leading: Icon(ready ? Icons.check_circle_outline : Icons.pending_outlined),
            title: Text(version.id), subtitle: Text(versionKind(version)), selected: active,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (active) const Icon(Icons.check, color: Color(0xff397b60)),
              IconButton(tooltip: '管理版本', icon: const Icon(Icons.settings_outlined),
                onPressed: localRefreshing ? null : () => openDetails(version)),
            ]),
            onTap: localRefreshing ? null : ready ? () {
              selectVersion(version);
              setState(() => page = 0);
            } : () => openDetails(version));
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
    ListTile(leading:const Icon(Icons.person_outline),title:const Text('本地昵称'),subtitle:Text(profileName.isEmpty?'尚未创建':profileName),onTap:editProfile),
    const Divider(),
    const Text('关于 Cheems Launcher', style: TextStyle(fontSize: 20)), const SizedBox(height: 8),
    ListTile(title: const Text('构建版本'), subtitle: Text('v$launcherVersion · $shortBuildSha')),
    ListTile(title: const Text('当前屏幕方向'), subtitle: Text(MediaQuery.orientationOf(context) == Orientation.landscape ? '横屏' : '竖屏（系统未应用横屏请求）')),
    const ListTile(title: Text('目标平台'), subtitle: Text('Windows / Android / Linux / iOS / iPadOS / macOS')),
    if (fclBackend) ...[
      const ListTile(title: Text('游戏运行环境'), subtitle: Text('启动时自动准备 Java 8、17、21 或 25')),
      const ListTile(leading: Icon(Icons.gamepad_outlined), title: Text('虚拟按键'),
        subtitle: Text('启动游戏后，可在游戏内菜单编辑触屏布局')),
    ] else
      ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}

// Online game downloads are reached from the download center, not the local picker.
class _GameDownloadsPage extends StatefulWidget {
  final Catalog? initialCatalog;
  final Future<void> Function(GameVersion) onOpen;
  const _GameDownloadsPage({required this.initialCatalog, required this.onOpen});
  @override
  State<_GameDownloadsPage> createState() => _GameDownloadsPageState();
}

class _GameDownloadsPageState extends State<_GameDownloadsPage> {
  Catalog? catalog;
  String query = '';
  bool releasesOnly = false;
  bool loading = false;
  String? error;
  @override
  void initState() {
    super.initState();
    catalog = widget.initialCatalog;
    if (catalog == null) refresh();
  }
  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await fetchCatalog();
      if (mounted) setState(() => catalog = result);
    } catch (_) {
      if (mounted) setState(() => error = '无法获取官方版本列表，请检查网络后重试。');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final versions = catalog?.search(query, releasesOnly) ?? [];
    return Scaffold(appBar: AppBar(toolbarHeight: 48, title: const Text('游戏下载'), actions: [
      IconButton(tooltip: '刷新官方版本', onPressed: loading ? null : refresh, icon: const Icon(Icons.refresh)),
    ]), body: SafeArea(child: Padding(padding: const EdgeInsets.all(8), child: Column(children: [
      Row(children: [
        Expanded(child: TextField(onChanged: (value) => setState(() => query = value),
          decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search),
            hintText: '搜索版本号', border: OutlineInputBorder()))),
        const SizedBox(width: 8),
        FilterChip(label: const Text('仅正式版'), selected: releasesOnly,
          onSelected: (value) => setState(() => releasesOnly = value)),
      ]),
      if (loading) const LinearProgressIndicator(),
      if (error != null) TextButton(onPressed: loading ? null : refresh, child: Text(error!)),
      Expanded(child: versions.isEmpty ? Center(child: Text(loading ? '正在加载' : '暂无匹配版本')) :
        ListView.builder(itemCount: versions.length, itemBuilder: (context, index) {
          final version = versions[index];
          return ListTile(dense: true,
            leading: Icon(version.kind == 'release' ? Icons.inventory_2_outlined : Icons.science_outlined),
            title: Text(version.id), subtitle: Text(version.kind == 'release' ? '正式版' : version.kind),
            trailing: IconButton(tooltip: '下载版本', icon: const Icon(Icons.download_outlined),
              onPressed: () => widget.onOpen(version)), onTap: () => widget.onOpen(version));
        })),
    ]))));
  }
}
