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
  final jars = <String>[];
  if (loader.isNotEmpty) {
    final client = http.Client();
    try {
      jars.addAll(await prepareLoader(version.id, loader, await getApplicationSupportDirectory(), client,
          (label) { if (active()) progress(label); }));
    } finally { client.close(); }
  }
  jars.addAll(plan.portableClasspath);
  final layout = encodeRuntimeLayout(loadControlLayout(prefs.getString(controlStorageKey), prefs.getString(legacyControlStorageKey)));
  if (!active()) return;
  final session = BrowserSignIn.session;
  if (offlineProfile == null && session == null) {
    throw const LaunchPlanFailure('请重新登录');
  }
  if (offlineProfile != null) {
    final current = BrowserSignIn.offlineProfile(prefs);
    if (current == null || current.demo != offlineProfile.demo ||
        current.profileId != offlineProfile.profileId || current.playerName != offlineProfile.playerName ||
        BrowserSignIn.session != null) {
      throw const LaunchPlanFailure('档案已变更，请重新开始游戏。');
    }
  }
  progress('正在启动 Minecraft');
  await channel.invokeMethod<void>('launch', {
    'version': version.id,
    'compatibilityGraphics': prefs.getBool(graphicsKey(version.id)) ?? false,
    'javaMajor':plan.javaMajor, 'controls':layout, 'classpath':jars, 'logging':plan.loggingConfig,
    ...plan.androidArguments(session, offlineProfile, loader:loader),
    'expires': (offlineProfile == null ? session!.expiresAt :
        DateTime.now().add(const Duration(minutes: 2))).millisecondsSinceEpoch,
  });
}

Future<bool> confirmOfflineVerification(BuildContext context, String nickname) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('首次离线游玩'),
        content: Text('已选择本地档案 $nickname。本应用还没有 Java 版授权记录。\n'
            '如果你已购买游戏，可联网验证一次。成功后将用 $nickname 继续启动，之后可断网玩单人和已安装的 Mod。'
            '其他安装包的授权记录不会自动迁移。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('验证并继续')),
        ],
      ),
    ) ?? false;

class StartGameButton extends StatefulWidget {
  final GameVersion? version;
  final VoidCallback? onAccountChanged;
  const StartGameButton({super.key, this.version, this.onAccountChanged});

  @override
  State<StartGameButton> createState() => _StartGameButtonState();
}

class _StartGameButtonState extends State<StartGameButton> {
  String? progress;

  Future<void> start() async {
    final version = widget.version;
    if (progress != null || version == null) return;
    setState(() => progress = '准备启动');
    try {
      if (!embeddedRuntime) throw const LaunchPlanFailure('此安装包未包含游戏运行环境');
      final preferences = await SharedPreferences.getInstance();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      var offlineProfile = BrowserSignIn.session == null ? BrowserSignIn.offlineProfile(preferences) : null;
      if (BrowserSignIn.session == null && offlineProfile == null) {
        if (BrowserSignIn.localPlayer(preferences) == null) {
          offlineProfile = await chooseOffline(context);
          if (!mounted) return;
          widget.onAccountChanged?.call();
        }
        if (offlineProfile == null) {
          final nickname = BrowserSignIn.localPlayer(preferences);
          if (nickname == null || !await confirmOfflineVerification(context, nickname)) return;
          if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
          if (!BrowserSignIn.available) {
            message('此安装包尚未配置微软登录');
            return;
          }
          setState(() => progress = '验证游戏授权');
          await BrowserSignIn.signIn(context);
          try {
            offlineProfile = await BrowserSignIn.switchToOffline(preferences, nickname: nickname);
          } finally {
            if (mounted) widget.onAccountChanged?.call();
          }
          if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        }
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
      if (mounted) setState(() => progress = null);
    }
  }

  void message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: progress == null && widget.version != null ? start : null,
    icon: const Icon(Icons.play_arrow), label: Text(progress ?? '开始游戏'),
  );
}
