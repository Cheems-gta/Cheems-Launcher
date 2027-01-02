import 'console_home.dart';
import 'download_tasks.dart';
import 'optimization.dart';
import 'error_history.dart';
import 'app_update.dart';
import 'version_actions.dart';
import 'version_storage.dart' show homeVersionKey, savedHomeVersion;
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'browser_sign_in.dart';
import 'offline_picker.dart';
import 'fabric.dart';
import 'mod_loaders.dart';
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
  runApp(CheemsApp(appearance: await LauncherAppearance.load()));
}
class CheemsApp extends StatelessWidget {
  final LauncherAppearance appearance;
  const CheemsApp({super.key, this.appearance = const LauncherAppearance('ridge')});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: standaloneAppName, debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff397b60)),
      scaffoldBackgroundColor: const Color(0xfff5f9f7),
      cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.all(4)),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0)),
    home: FirstRun(appearance: appearance, child: LauncherHome(appearance: appearance)));
}
class LauncherHome extends StatefulWidget {
  final LauncherAppearance appearance;
  const LauncherHome({super.key, this.appearance = const LauncherAppearance('ridge')});
  @override
  State<LauncherHome> createState() => _LauncherHomeState();
}
class _LauncherHomeState extends State<LauncherHome> with WidgetsBindingObserver {
  int page = 0;

  GameVersion? selected;
  Catalog? catalog;
  bool loading=true;
  OfflineGameProfile? offlineGameProfile;
  late String scenery = widget.appearance.scenery;
  late String? wallpaperPath = widget.appearance.wallpaperPath;
  bool pickingWallpaper = false;
  bool signingIn = false;
  String loader = '', preferred = '', revision = '';
  bool changingLoader = false, launching = false;
  void syncLoader(SharedPreferences prefs, String game) {
    final choice = loaderChoice(prefs, game);
    preferred = choice.loader;
    loader = choice.enabled ? preferred : '';
    revision = choice.revision;
  }
  Set<String> installed = {};
  bool installedOnly = false;
  int inventoryRequest = 0;
  Future<void> refreshInstalled() async {
    final request = ++inventoryRequest;
    final root = await getApplicationSupportDirectory();
    final found = <String>{};
    final directory = Directory('${root.path}/versions');
    if (await directory.exists()) {
      await for (final entry in directory.list(followLinks:false)) {
        if (entry is! Directory) continue;
        final version = byVersionId[entry.path.split(Platform.pathSeparator).last];
        if (version == null) continue;
      final base = '${root.path}/versions/${version.id}/${version.id}';
      // Fast inventory only. Start still verifies the complete game plan.
      if (await File('$base.json').exists() && await File('$base.jar').exists()) found.add(version.id);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || request != inventoryRequest) return;
    final confirmed = savedHomeVersion(prefs, found);
    setState(() {
      inventoryReady=true;
      installed = found;
      selected = confirmed;
      if (confirmed == null) {
        loader=preferred=revision='';
      } else {
        syncLoader(prefs, confirmed.id);
      }
    });
    if (confirmed == null && prefs.containsKey(homeVersionKey)) {
      await prefs.remove(homeVersionKey);
    }
  }
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); restoreProfile(); refresh(); refreshInstalled(); refreshRunning(); }
  Future<void> restoreProfile() async {
    try {
      final profile = BrowserSignIn.offlineProfile(await SharedPreferences.getInstance());
      if (mounted) setState(() => offlineGameProfile = profile);
    } catch (_) {}
  }
  Future<void> changeScenery(String value) async {
    if (pickingWallpaper || value == scenery) return;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => scenery = value);
    try {
      if (!await prefs.setString(sceneryKey, value)) throw StateError('scenery');
    } catch (_) {
      if (mounted && scenery == value) notify('背景设置无法保存');
    }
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
      if (!await prefs.setString(sceneryKey,'custom')) throw StateError('scenery');
      if (mounted) setState(() { wallpaperPath = destination.path; scenery = 'custom'; });
    } catch (_) { if (mounted) notify('无法导入图片，请尝试 JPG 或 PNG'); }
    finally { if (mounted) setState(() => pickingWallpaper = false); }
  }
  Future<void> selectVersion(GameVersion version) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || !installed.contains(version.id)) return;
    setState(() { selected = version; syncLoader(prefs, version.id); });
    await prefs.setString(homeVersionKey,version.id);
  }
  void removed(GameVersion version) {
    if (!mounted) return;
    setState(() {
      inventoryRequest++;
      installed.remove(version.id);
      if (installed.isEmpty) installedOnly=false;
      if (selected?.id == version.id) {
        selected=null;
        loader=preferred=revision='';
      }
    });
    notify('已卸载 ${version.id}，世界已保留在跨版本存档库');
  }

  Future<void> openDetails(GameVersion version) async {
    final uninstalled = await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) =>
      VersionDetailsPage(version: version, installed: installed.contains(version.id),
      )));
    if (uninstalled == true) { removed(version); return; }
    if (!mounted) return;
    await refreshInstalled();
    if (mounted && uninstalled==false && installed.contains(version.id)) {
      await selectVersion(version);
      if(mounted)navigateTo(0);
    }
  }
  bool running = false;
  bool inventoryReady = false;
  String? resourceTarget;
  bool get busy => changingLoader || launching || signingIn;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshRunning();
  }

  Future<void> refreshRunning() async {
    try {
      final current = await const MethodChannel('win.cheems/game').invokeMethod<bool>('gameRunning');
      if (mounted && current != null) setState(() => running = current);
    } on PlatformException {
      // Retain the last reported state when the host is unavailable.
    } on MissingPluginException {
      // Widget tests do not include an Android process.
    }
  }

  void navigateTo(int index) {
    if (busy || page==index) return;
    setState(() {
      page = index;
      if (index==1) installedOnly=installed.isNotEmpty;
      if (index==2) resourceTarget=selected?.id;
    });
  }

  Future<void> openAccount() async {
    final action=await showDialog<String>(context:context,builder:(dialog)=>Dialog(
      insetPadding:const EdgeInsets.symmetric(horizontal:22,vertical:15),
      child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:470),
        child:SingleChildScrollView(child:accountPanel((action)=>Navigator.pop(dialog,action))))));
    if (!mounted || action==null) return;
    if (action=='microsoft') {
      await changeMicrosoftAccount();
    } else {
      await changeCachedAccount(forget: action=='forget',trial:action=='trial');
    }
  }

  void notice(String title,String message) {
    showDialog<void>(context:context,builder:(dialog)=>AlertDialog(
      scrollable:true,title:Text(title),content:Text(message),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('关闭'))]));
  }

  void controls()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const ControlsEditor()));

  Future<void> openResources(GameVersion target,CatalogSection section) async {
    final prefs=await SharedPreferences.getInstance();
    if(!mounted || !installed.contains(target.id))return;
    await Navigator.push(context, MaterialPageRoute<void>(builder:(_)=>ModCenter(
      gameVersion:target.id,initialLoader:activeLoader(prefs,target.id),initialSection:section)));
    if(mounted) await refreshInstalled();
  }

  Widget resources() {
    final choices=displayedReleases(supported.where((v)=>installed.contains(v.id)).toList(),'');
    final target=choices.where((v)=>v.id==resourceTarget).firstOrNull??choices.firstOrNull;
    if(target==null)return Center(child:FilledButton.icon(icon:const Icon(Icons.download),
      onPressed:()=>navigateTo(1),label:const Text('先到我的游戏下载版本')));
    return ListView(padding:const EdgeInsets.all(14),children:[
      Row(children:[const Text('目标游戏'),const SizedBox(width:18),Expanded(child:
        DropdownButton<String>(value:target.id,isExpanded:true,
          items:[for(final v in choices)DropdownMenuItem(value:v.id,child:Text('Minecraft ${v.id}'))],
          onChanged:(value)=>setState(()=>resourceTarget=value)))]),
      for(final section in const [CatalogSection.mods,CatalogSection.packs,CatalogSection.worlds,CatalogSection.shaders])
        ListTile(leading:Icon(section.icon),title:Text(section==CatalogSection.mods?'模组':section.label),
          trailing:const Icon(Icons.chevron_right),onTap:()=>openResources(target,section)),
      for(final label in ['材质包','数据包'])
        ListTile(enabled:false,title:Text(label),leading:const Icon(Icons.folder_outlined),trailing:const Text('暂未接入')),
    ]);
  }

  Widget instanceSettings() {
    final current=selected;
    if(current==null)return Center(child:FilledButton(onPressed:()=>navigateTo(1),child:const Text('选择已安装的游戏')));
    return ListView(padding:const EdgeInsets.symmetric(horizontal:12),children:[
      ListTile(title:Text('实例设置 · ${current.id}',style:Theme.of(context).textTheme.titleLarge),
        leading:BackButton(onPressed:()=>navigateTo(0))),
      if (loadersFor(current.id).isNotEmpty) ...[
        ListTile(leading:const Icon(Icons.layers_outlined),title:const Text('切换加载器'),
          subtitle:Text(loaderLabel(current.id,loader,revision)),onTap:()=>chooseLoader(current)),
        SwitchListTile(title:const Text('加载本地 Mod'),value:loader.isNotEmpty,
          subtitle:const Text('各实例的 Mod 和存档分开保存'),onChanged:busy?null:(enable){
            if(enable && preferred.isEmpty){chooseLoader(current);} else {updateLoader(current,enable?preferred:'');}
          }),
      ],
      ListTile(leading:const Icon(Icons.extension_outlined),title:const Text('本地 Mod · 安装与卸载'),
        onTap:()=>openLocalMods(current)),
      ListTile(leading:const Icon(Icons.wb_sunny_outlined),title:const Text('光影管理'),
        onTap:()=>openResources(current,CatalogSection.shaders)),
      ListTile(leading:const Icon(Icons.public),title:const Text('世界存档'),
        onTap:()=>showWorldLibrary(context,current.id)),
      if(standaloneVersions.contains(current.id))GameStartSettings(key:ValueKey(current.id),version:current.id),
      ListTile(leading:const Icon(Icons.build_outlined),title:const Text('安装组件与修复游戏文件'),
        onTap:()=>openDetails(current)),
      ListTile(leading:const Icon(Icons.history_rounded),title:const Text('报错记录'),
        onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const ErrorHistoryPage()))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final content=switch(page){
      0=>home(),
      1=>versions(),
      2=>resources(),
      3=>const Center(child:Text('Making 联机尚未接入此测试版')),
      4=>settings(),
      _=>instanceSettings(),
    };
    return PopScope(canPop:page==0,onPopInvokedWithResult:(popped,_){
      if(!popped && page!=0)navigateTo(0);
    },child:AnnotatedRegion<SystemUiOverlayStyle>(
      value:(page==0?SystemUiOverlayStyle.light:SystemUiOverlayStyle.dark).copyWith(
        statusBarColor:Colors.transparent,systemNavigationBarColor:Colors.transparent,
        statusBarIconBrightness:Brightness.light),
      child:Scaffold(backgroundColor:const Color(0xff192d32),body:Stack(fit:StackFit.expand,children:[
        ConsoleBackground(scenery:scenery,wallpaperPath:wallpaperPath),
        // Preserve existing automatic checks and prompts without a fourth toolbar action.
        Offstage(child:HomeUpdate(visible:page==0)),
        SafeArea(child:LayoutBuilder(builder:(context,b)=>Column(children:[
          SizedBox(height:(b.maxHeight*.155).clamp(48.0,108.0),child:
            ValueListenableBuilder(valueListenable:DownloadTasks.items,builder:(_,tasks,child)=>ConsoleNav(
              page:page,navigate:busy?null:navigateTo,downloads:busy?null:()=>DownloadTasks.open(context),
              activeDownload:tasks.any((t)=>t.active),settings:busy?null:()=>navigateTo(4),
              account:busy?null:openAccount,player:BrowserSignIn.session?.playerName??offlineGameProfile?.playerName))),
          Expanded(child:AnimatedSwitcher(duration:const Duration(milliseconds:220),
            switchInCurve:Curves.easeOutCubic,switchOutCurve:Curves.easeInCubic,
            layoutBuilder:(current,previous)=>Stack(fit:StackFit.expand,children:[
              for(final old in previous)IgnorePointer(child:ExcludeSemantics(child:old)),
              if(current!=null)current,
            ]),
            child:KeyedSubtree(key:ValueKey(page),child:page==0?content:
              Padding(padding:EdgeInsets.fromLTRB(b.maxWidth*.038,3,b.maxWidth*.038,10),
                child:GlassPanel(opacity:.91,child:Padding(padding:const EdgeInsets.all(6),child:content)))))),
        ]))),
      ]))));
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
        await refreshOfflineGameProfile();
      } else {
        if (!mounted) return;
        await chooseOffline(context, trial: trial);
        await refreshOfflineGameProfile();
      }
    } catch (_) {
      if (mounted) notify('无法读取或更新离线账号档案');
    } finally {
      if (mounted) setState(() => signingIn = false);
    }
  }

  Future<void> refreshOfflineGameProfile() async {
    final preferences = await SharedPreferences.getInstance();
    if (mounted) setState(() {
      offlineGameProfile = BrowserSignIn.offlineProfile(preferences);
    });
  }

  Widget accountPanel(ValueChanged<String> pick) {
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
            Text(online != null ? '微软账号' : switch (offlineGameProfile?.kind) {
              OfflineKind.local => '本地档案 · 离线单人',
              OfflineKind.trial => '本地档案 · 官方试玩',
              OfflineKind.owned => '正版离线 · 完整单人',
              null => '选择登录方式',
            },style:const TextStyle(fontSize:12)),
          ])),
        ]),
        const SizedBox(height:8),
        Wrap(spacing:6,runSpacing:4,children:[
          OutlinedButton.icon(onPressed:signingIn ? null : ()=>pick('microsoft'),
              icon:const Icon(Icons.account_circle_outlined,size:17),
              label:Text(signingIn ? '正在授权' : online==null?'微软设备码登录':'切换微软账号')),
          OutlinedButton.icon(onPressed:signingIn ? null : () => pick('offline'),
              icon:const Icon(Icons.wifi_off,size:17),label:const Text('离线登录')),
          if (online == null && (offline == null || offlineGameProfile?.kind == OfflineKind.local))
            TextButton(onPressed:signingIn ? null : () => pick('trial'),
              child:const Text('官方试玩')),
          if (online != null || offline != null)
            TextButton(onPressed:signingIn ? null : () => pick('forget'),
              child:Text(offlineGameProfile?.demo == true ? '结束试玩' : '退出账号')),

        ]),
        if (online == null && offline == null)
          const Text('下载完成后，选择离线登录即可玩单人。',style:TextStyle(fontSize:11,color:Color(0xff54675c))),
      ]),
    ));
  }
  Future<void> openLocalMods(GameVersion game) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ModCenter(gameVersion: game.id, initialLoader: preferred, localOnly: true)));
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => syncLoader(prefs, game.id));
  }

  Future<void> chooseLoader(GameVersion game) async {
    final installedShader=launchTargets(game.id).containsKey('optifine') &&
        await File('${(await getApplicationSupportDirectory()).path}/instances/${game.id}-optifine/cheems-shaders/installer.jar').exists();
    if(!mounted) return;
    final choice = await showDialog<String>(context:context,builder:(dialog)=>SimpleDialog(
      title:Text('${game.id} 启动实例'), children:[
        for (final entry in {'':'原版 · 不加载 Mod 和光影', for (final id in launchTargets(game.id).keys) if (id!='optifine' || installedShader) id: loaderLabel(game.id, id, id == preferred ? revision : '')}.entries)
          SimpleDialogOption(onPressed:()=>Navigator.pop(dialog,entry.key),
            child:Text(entry.value)),
        const Padding(padding:EdgeInsets.symmetric(horizontal:24,vertical:8),child:Text(
          '各实例的存档和 Mod 分开保存。首次使用加载器需联网下载。')),
      ]));
    if (!mounted || choice == null) return;
    await updateLoader(game, choice);
  }

  Future<void> updateLoader(GameVersion game, String choice) async {
    if (changingLoader || launching || selected?.id != game.id) return;
    setState(() => changingLoader = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await saveLoader(prefs, game.id, choice)) throw StateError('save failed');
      } catch (_) {
        await prefs.reload();
        rethrow;
      } finally {
        if (mounted && selected?.id == game.id) setState(() => syncLoader(prefs, game.id));
      }
    } catch (_) {
      if (mounted) notify('无法保存启动实例');
    } finally {
      if (mounted) setState(() => changingLoader = false);
    }
  }

  Widget home() {
    final current=selected;
    final gap=current==null?null:runtimeGap(current.id);
    final canLaunch=current!=null && gap==null && !running && !changingLoader && !signingIn;
    final status=running?'游戏进程运行中':launching?'启动请求处理中':!inventoryReady?'正在读取本地版本':
      current==null?(installed.isEmpty?'尚未安装游戏':'请选择已安装的版本'):
      gap!=null?'仅下载 · $gap':'游戏文件已安装';
    return ConsoleHero(
      version:current==null?'未选择版本':'${current.id} · ${loaderLabel(current.id,loader,revision)}',
      status:status,ready:current!=null && gap==null,
      start:StartGameButton(key:ValueKey(current?.id),version:canLaunch?current:null,
        onAccountChanged:refreshOfflineGameProfile,onBusyChanged:(value){
          if(mounted)setState(()=>launching=value);
          if(!value)refreshRunning();
        }),
      switchGame:busy?null:()=>navigateTo(1),
      skin:busy?null:()=>notice('皮肤','此版本暂未接入皮肤编辑。可点击右上角头像切换玩家。'),
      bedrock:busy?null:()=>notice('基岩版','已预留独立入口，暂不支持安装或启动基岩版。'),
      controls:busy?null:controls,
      instance:busy?null:()=>navigateTo(5),
    );
  }

  Future<void> refresh() async {
    setState(() => loading = true);
    try {
      final result = await fetchCatalog();
      if (!mounted) return;
      setState(() { catalog=result; loading=false; });
    } catch (_) {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  // Keep the verified pins available offline and when Mojang republishes a metadata file.
  List<GameVersion> get supported {
    final remote = {for (final item in catalog?.versions ?? <GameVersion>[]) item.id: item};
    return [for (final v in allVersions) remote[v.id]?.sha1 == v.sha1 ? remote[v.id]! : v];
  }

  Widget versions() => VersionList(onRefresh:loading?null:(){refresh();refreshInstalled();},versions:supported, installed:installed, onlyLocal:installedOnly, selectedId:selected?.id,
    onToggle:(value) => setState(() => installedOnly=value),
    onDetails:openDetails, onRemoved:removed, onPick:(version) async {
      if (!installed.contains(version.id)) return openDetails(version);
      await selectVersion(version);
      if (mounted) setState(() => page=0);
    });

  Future<void> manageInstalledMods() async {
    if (installed.isEmpty) {
      notify('请先在「我的游戏」下载版本');
      return;
    }
    final versions = displayedReleases(supported.where((v) => installed.contains(v.id)).toList(), '');
    final id = versions.length == 1 ? versions.first.id :
      await showDialog<String>(context: context, builder: (dialog) => SimpleDialog(
        title: const Text('选择要管理 Mod 的版本'),
        children: [
          for (final v in versions) SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, v.id),
            child: Text(v.id == selected?.id ? '${v.id} · 当前版本' : v.id)),
        ],
      ));
    if (mounted && id != null && installed.contains(id)) await showInstalledMods(context, id);
  }

  Widget settings() => ListView(children: [
    ListTile(title:Text('全局设置',style:Theme.of(context).textTheme.titleLarge),leading:BackButton(onPressed:()=>navigateTo(0))),
    ListTile(leading:const Icon(Icons.extension_outlined),title:const Text('管理与卸载 Mod'),
      subtitle:const Text('按游戏版本启用、停用或卸载单个 Mod'),
      trailing:const Icon(Icons.chevron_right),onTap:manageInstalledMods),
    ListTile(leading:const Icon(Icons.speed_rounded),title:const Text('性能优化'),
      subtitle:const Text('1.21.1 Fabric · 可选组件'),trailing:const Icon(Icons.chevron_right),
      onTap:launching?null:()=>manageOptimization(context,selected?.id??'',loader,revision)),
    ListTile(leading:const Icon(Icons.history_rounded),title:const Text('报错记录'),
      subtitle:const Text('仅在本机保留最近 20 条游戏启动与退出错误'),
      trailing:const Icon(Icons.chevron_right),onTap:() => Navigator.push(context,
        MaterialPageRoute<void>(builder: (_) => const ErrorHistoryPage()))),
    const Text('外观与背景',style:TextStyle(fontSize:22,fontWeight:FontWeight.w700)),
    const SizedBox(height:6),
    Wrap(spacing:8,runSpacing:6,children:[
      for(final option in [('ridge','深色群山'),...sceneryPresets])
        ChoiceChip(label:Text(option.$2),selected:scenery==option.$1,onSelected:pickingWallpaper?null:(_)=>changeScenery(option.$1)),
      if(wallpaperPath!=null)ChoiceChip(label:const Text('我的图片'),selected:scenery=='custom',onSelected:pickingWallpaper?null:(_)=>changeScenery('custom')),
      OutlinedButton.icon(onPressed:pickingWallpaper?null:pickWallpaper,icon:const Icon(Icons.add_photo_alternate_outlined),label:Text(pickingWallpaper?'正在导入':'从相册选择')),
    ]),
    const SizedBox(height:8),
    SizedBox(height:100,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:ConsoleBackground(scenery:scenery,wallpaperPath:wallpaperPath))),
    ListTile(leading:const Icon(Icons.person_outline),title:const Text('离线档案'),
      subtitle:Text(offlineGameProfile?.playerName ?? '创建或选择本地玩家'),onTap:()=>changeCachedAccount(forget:false)),
    ListTile(title:const Text('用户协议'),onTap:()=>showPolicy(context,false)),
    ListTile(title:const Text('隐私政策'),onTap:()=>showPolicy(context,true)),
    const ListTile(title:Text('开源组件'),subtitle: Text('启动参数处理 © The HMCL Authors · GPL-3.0-or-later 及附加条款。另使用 OpenJDK、GLFW、LWJGL、MobileGlues 和 OpenAL Soft。')),
    const Divider(),
    const Text('关于 Cheems Launcher', style: TextStyle(fontSize: 20)), const SizedBox(height: 8),
    ListTile(title: const Text('构建版本'), subtitle: Text('$launcherVersion · $shortBuildSha')),
    ListTile(leading:const Icon(Icons.system_update),title:const Text('检查更新'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const UpdatePage()))),
    ListTile(title: const Text('当前屏幕方向'), subtitle: Text(MediaQuery.orientationOf(context) == Orientation.landscape ? '横屏' : '竖屏（系统未应用横屏请求）')),
    const ListTile(title: Text('游戏运行环境'), subtitle: Text('Cheems Android · Java 21 / 25 · 自动分配内存')),
    if (selected != null && standaloneVersions.contains(selected!.id)) GameStartSettings(key:ValueKey(selected!.id),version:selected!.id),
      ListTile(leading: const Icon(Icons.gamepad_outlined), title: const Text('虚拟按键编辑器'), subtitle: const Text('自定义方框、文字与布局'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ControlsEditor())))]);
}

class VersionList extends StatefulWidget {
  final List<GameVersion> versions;
  final Set<String> installed;
  final bool onlyLocal;
  final String? selectedId;
  final VoidCallback? onRefresh;
  final ValueChanged<bool>? onToggle;
  final ValueChanged<GameVersion> onDetails, onPick;
  final ValueChanged<GameVersion>? onRemoved;
  const VersionList({super.key, required this.versions, required this.installed,
    required this.onlyLocal, this.selectedId, this.onRefresh, this.onToggle, this.onRemoved, required this.onDetails, required this.onPick});
  @override
  State<VersionList> createState() => _VersionListState();
}

class _VersionListState extends State<VersionList> {
  String query = '';
  ReleaseGroup group = ReleaseGroup.release;
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = displayedReleases(widget.versions, query).where((v) {
      if (widget.onlyLocal) return widget.installed.contains(v.id);
      return group==ReleaseGroup.all || groupOf(v)==group;
    }).toList();
    return Column(children:[
      SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(spacing:8,children:[
        if (widget.onToggle != null) ...[
          ChoiceChip(label:Text('已安装 (${widget.installed.length})'),selected:widget.onlyLocal,
            onSelected:(_) => widget.onToggle!(true)),
          ChoiceChip(label:Text('游戏下载 (${widget.versions.length})'),selected:!widget.onlyLocal,
            onSelected:(_) => widget.onToggle!(false)),
          IconButton(onPressed:widget.onRefresh,tooltip:'刷新版本',icon:const Icon(Icons.refresh)),
        ],
      ])),
      Row(children:[
        if (!widget.onlyLocal && widget.versions.any((v)=>v.kind=='snapshot')) ...[
          PopupMenuButton<ReleaseGroup>(tooltip:'版本分类',initialValue:group,
            onSelected:(value)=>setState((){
              group=value;
              query='';
              search.clear();
            }),
            itemBuilder:(_)=>[for(final item in ReleaseGroup.values)
              CheckedPopupMenuItem(value:item,checked:item==group,
                child:Text('${item.label} (${item==ReleaseGroup.all ? widget.versions.length : widget.versions.where((v)=>groupOf(v)==item).length})'))],
            child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:12),
              child:Row(children:[const Icon(Icons.filter_list,size:19),const SizedBox(width:6),
                Text(group.label),const Icon(Icons.arrow_drop_down)]))),
          const SizedBox(width:6),
        ],
        Expanded(child:TextField(controller:search,onChanged:(value)=>setState((){
          query=value;
          if (value.trim().isNotEmpty && !widget.onlyLocal && group!=ReleaseGroup.all) {
            final exact=byVersionId.values.where((v)=>v.id.toLowerCase()==value.trim().toLowerCase()).firstOrNull;
            if (exact!=null) group=groupOf(exact);
            else if (group==ReleaseGroup.release && RegExp(r'^[0-9]{2}w',caseSensitive:false).hasMatch(value.trim())) group=ReleaseGroup.all;
          }
        }), decoration:const InputDecoration(isDense:true,prefixIcon:Icon(Icons.search),
          hintText:'搜索版本号',border:OutlineInputBorder()))),
      ]),
      Expanded(child:list.isEmpty ? const Center(child:Text('没有匹配的版本，请切换到游戏下载或更改搜索内容。'))
        : ListView.builder(key:ValueKey((group,widget.onlyLocal,query)),itemCount:list.length,itemBuilder:(context,i) {
          final v=list[i];
          final local=widget.installed.contains(v.id);
          final gap = runtimeGap(v.id);
          final label = [
            if (aprilGames.containsKey(v.id)) aprilGames[v.id]!,
            if (v.id == runtimeVersion.id) '推荐',
            if (gap==null && (v.kind=='snapshot' || compatibilityGames.contains(v.id) || java25Games.contains(v.id))) '兼容测试',
            if (gap != null) '仅下载 · $gap' else ['原版', for (final id in loadersFor(v.id).keys) modLoaders[id]!].join(' / '),
          ].join(' · ');
          return ListTile(selected:v.id==widget.selectedId,selectedTileColor:const Color(0x28408465),dense:true,leading:Icon(
              local ? Icons.check_circle_outline : Icons.inventory_2_outlined),
            title:Text(v.id),subtitle:Text('${local ? "已安装" : groupOf(v).label} · $label'),
            trailing:Row(mainAxisSize:MainAxisSize.min,children:[
              if (widget.onlyLocal && local && widget.onRemoved!=null)
                InstalledActions(game:v.id,onRemoved:()=>widget.onRemoved!(v)),
              IconButton(tooltip:local?'管理版本':'下载版本',
              icon:Icon(local?Icons.settings_outlined:Icons.download_outlined),
              onPressed:()=>widget.onDetails(v)),]), onTap:()=>widget.onPick(v));
        })),
    ]);
  }
}
