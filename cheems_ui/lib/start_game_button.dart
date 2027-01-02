import 'optimization.dart';
import 'forge.dart';
import 'launcher_scenery.dart';
import 'standalone_shader.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';
import 'game_launch_plan.dart';
import 'game_start_settings.dart';
import 'browser_sign_in.dart';
import 'offline_picker.dart';
import 'fabric.dart';
import 'package:http/http.dart' as http;
import 'microsoft_auth.dart';
import 'runtime_probe.dart';
import 'control_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launchMinecraft(GameVersion version, bool Function() active,
    ValueChanged<String> progress, {OfflineGameProfile? offlineProfile}) async {
  if (!standaloneVersions.contains(version.id)) {
    throw const LaunchPlanFailure('此版本还未适配 Cheems 安卓运行层');
  }
  if (historicalGames.contains(version.id) && offlineProfile?.demo == true) {
    throw const LaunchPlanFailure('这个历史版本没有兼容的官方试玩入口');
  }
  const channel = MethodChannel('win.cheems/game');
  final plan = await prepareAndroidLaunchPlan(version, await getApplicationSupportDirectory(),
      onProgress:(checked,total) {
        if(active()) progress('校验 $checked/$total');
      });
  if (!active()) return;
  progress('准备 Java 运行环境');
  final deadline = DateTime.now().add(const Duration(minutes:10));
  while (active()) {
    if (offlineProfile == null && BrowserSignIn.session == null) {
      throw const LaunchPlanFailure('请重新登录');
    }
    final pending = await channel.invokeMethod<String>('prepare', {'javaMajor':plan.javaMajor});
    if (!active()) return;
    if (pending == null) break;
    if (!DateTime.now().isBefore(deadline)) throw const LaunchPlanFailure('运行层准备超时');
    progress(pending);
    await Future<void>.delayed(const Duration(seconds:1));
  }
  if (!active()) return;
  final prefs = await SharedPreferences.getInstance();
  final loader = activeLoader(prefs, version.id);
  final revision = activeRevision(prefs, version.id);
  if (loader=='optifine') {
    try { await verifyShaderInstaller(await getApplicationSupportDirectory(),version.id); }
    on FormatException catch(e) { throw LaunchPlanFailure(e.message); }
  }
  final jars = <String>[];
  if (loader.isNotEmpty) {
    final client = http.Client();
    try {
      jars.addAll(await prepareLoader(version.id, loader, await getApplicationSupportDirectory(), client,
          (label) { if (active()) progress(label); }, revision: revision));
    } finally { client.close(); }
  }
  if (loader == 'forge' || loader == 'neoforge') {
    jars.addAll(await forgeClasspath(version.id,loader,plan.portableClasspath,revision:revision));
  } else {
    jars.addAll(plan.portableClasspath);
  }
  final stored=prefs.getString(layoutDocumentKey);
  final doc=stored==null?null:LayoutDocument.read(stored);
  final controls = doc?.controls ?? loadControlLayout(prefs.getString(previousControlStorageKey),
      prefs.getString(legacyControlStorageKey), saved:prefs.getString(controlStorageKey));
  final layout = doc?.encode(runtime:true) ?? encodeRuntimeLayout(controls);
  if (!active()) return;
  final session = BrowserSignIn.session;
  if (offlineProfile == null && session == null) {
    throw const LaunchPlanFailure('请重新登录');
  }
  if (offlineProfile != null) {
    final current = BrowserSignIn.offlineProfile(prefs);
    if (current == null || current.kind != offlineProfile.kind ||
        current.profileId != offlineProfile.profileId || current.playerName != offlineProfile.playerName ||
        BrowserSignIn.session != null) {
      throw const LaunchPlanFailure('档案已变更，请重新开始游戏。');
    }
  }
  final optional=await optimizationFiles(await getApplicationSupportDirectory(),prefs,
      version.id,loader,revision,plan.javaMajor);
  if(!active()) return;
  progress('正在启动 Minecraft');
  await channel.invokeMethod<void>('launch', {
    'version': version.id,
    if(optional.isNotEmpty) 'optimizationFiles':optional,
    'scenery': sceneryId(prefs.getString(sceneryKey)),
    'touchSprint': controls.any((c)=>c.id=='sprint' && c.mode=='key' && c.action=='CTRL'),
    if (loader == 'forge' || loader == 'neoforge')
      'forgeRevision': revision == loaderVersions(version.id,loader).first ? '' : revision,
    'compatibilityGraphics': prefs.getBool(graphicsKey(version.id)) ?? false,
    'javaMajor':plan.javaMajor, 'controls':layout, 'classpath':jars, 'logging':plan.loggingConfig,
    ...plan.androidArguments(session, offlineProfile, loader:loader),
    'expires': (offlineProfile == null ? session!.expiresAt :
        DateTime.now().add(const Duration(minutes: 2))).millisecondsSinceEpoch,
  });
}

class StartGameButton extends StatefulWidget {
  final GameVersion? version;
  final VoidCallback? onAccountChanged;
  final ValueChanged<bool>? onBusyChanged;
  const StartGameButton({super.key, this.version, this.onAccountChanged, this.onBusyChanged});

  @override
  State<StartGameButton> createState() => _StartGameButtonState();
}

class _StartGameButtonState extends State<StartGameButton> {
  String? progress;

  Future<void> start() async {
    final version = widget.version;
    if (progress != null || version == null) return;
    widget.onBusyChanged?.call(true);
    setState(() => progress = '准备启动');
    try {
      if (!embeddedRuntime) throw const LaunchPlanFailure('此安装包未包含游戏运行环境');
      final preferences = await SharedPreferences.getInstance();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      await BrowserSignIn.forLaunch();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      var offlineProfile = BrowserSignIn.session == null ? BrowserSignIn.offlineProfile(preferences) : null;
      if (BrowserSignIn.session == null && offlineProfile == null) {
        offlineProfile = await chooseOffline(context);
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        widget.onAccountChanged?.call();
        if (offlineProfile == null) return;
      }
      setState(() => progress = '校验游戏文件');
      await launchMinecraft(version, () => mounted && ModalRoute.of(context)?.isCurrent == true,
          (value) { if(mounted) setState(() => progress = value); }, offlineProfile: offlineProfile);
    } on LaunchPlanFailure catch (e) {
      if(e.reason == 'game_data_not_verified') {
        if(mounted) await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
          title:const Text('游戏文件未就绪'),
          content:Text('${e.detail ?? "文件校验失败"}\n请返回下载页补全游戏文件，已校验的文件会自动复用。'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('关闭'))],
        ));
      } else {
        message(e.reason);
      }
    } on AuthFailure catch (e) {
      if (e.reason != 'authorization_cancelled') message('登录未完成（${e.reason}）');
    } on PlatformException catch(e) {
      message(e.code == 'version_not_installed'
          ? '请先下载这个版本的游戏文件'
          : '游戏启动失败（${e.message ?? e.code}）');
    } catch (_) {
      message('游戏启动请求失败');
    } finally {
      if (mounted) {
        setState(() => progress = null);
        widget.onBusyChanged?.call(false);
      }
    }
  }

  void message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: progress == null && widget.version != null ? start : null,
    icon: const Icon(Icons.play_arrow), label: FittedBox(fit: BoxFit.scaleDown, child: Text(progress ?? '启动游戏', maxLines: 1)),
  );
}
