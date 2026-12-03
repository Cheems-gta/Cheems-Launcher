import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';
import 'game_launch_plan.dart';
import 'browser_sign_in.dart';
import 'microsoft_auth.dart';
import 'runtime_probe.dart';
import 'control_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launchMinecraft(GameVersion version, bool Function() active,
    ValueChanged<String> progress, {OfflineGameProfile? offlineProfile}) async {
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
    final pending = await channel.invokeMethod<String>('prepare');
    if (!active()) return;
    if (pending == null) break;
    if (!DateTime.now().isBefore(deadline)) throw const LaunchPlanFailure('运行层准备超时');
    progress(pending);
    await Future<void>.delayed(const Duration(seconds:1));
  }
  if (!active()) return;
  final prefs = await SharedPreferences.getInstance();
  final layout = encodeRuntimeLayout(loadControlLayout(prefs.getString(controlStorageKey), prefs.getString(legacyControlStorageKey)));
  if (!active()) return;
  final session = BrowserSignIn.session;
  if (offlineProfile == null && session == null) {
    throw const LaunchPlanFailure('请重新登录');
  }
  progress('正在启动 Minecraft');
  await channel.invokeMethod<void>('launch', {
    'controls':layout, 'classpath':plan.portableClasspath, 'instance':plan.gameDirectory, 'logging':plan.loggingConfig,
    'arguments': offlineProfile == null ? plan.argumentsFor(session!) : plan.argumentsForOffline(offlineProfile),
    'expires': (offlineProfile == null ? session!.expiresAt :
        DateTime.now().add(const Duration(minutes: 2))).millisecondsSinceEpoch,
  });
}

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
      if (version.id != '1.21.1') throw const LaunchPlanFailure('请选择 1.21.1 正式版');
      final preferences = await SharedPreferences.getInstance();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      var offlineProfile = BrowserSignIn.session == null ? BrowserSignIn.offlineProfile(preferences) : null;
      if (BrowserSignIn.session == null && offlineProfile == null) {
        await BrowserSignIn.switchToOffline(preferences);
        offlineProfile = BrowserSignIn.offlineProfile(preferences);
        if (!mounted) return;
        widget.onAccountChanged?.call();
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
      message('游戏运行层启动失败（${e.code}）');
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
