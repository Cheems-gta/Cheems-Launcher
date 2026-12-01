import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'catalog.dart';
import 'game_launch_plan.dart';
import 'browser_sign_in.dart';
import 'microsoft_auth.dart';
import 'launch_preflight.dart';
import 'runtime_probe.dart';
import 'control_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LaunchPage extends StatefulWidget {
  final GameVersion version;
  const LaunchPage({super.key,required this.version});
  @override
  State<LaunchPage> createState()=>_LaunchPageState();
}
class _LaunchPageState extends State<LaunchPage> {
  LocalGameStatus? result;
  bool checking=true;
  bool probing=false;
  String runtimeStatus='尚未验证真实 JVM';
  Future<void> probe(bool run) async {
    if(probing)return;
    setState(()=>probing=true);
    try {
      final message=await (run?RuntimeProbe.run():RuntimeProbe.status());
      if(mounted)setState(()=>runtimeStatus=message);
    } catch(e) {
      if(mounted)setState(()=>runtimeStatus='运行时测试失败：$e');
    } finally {
      if(mounted)setState(()=>probing=false);
    }
  }
  bool signingIn = false;
  String accountMessage = '使用拥有 Java 版的微软账号登录';
  Future<void> changeAccount() async {
    if (signingIn) return;
    if (BrowserSignIn.session != null) {
      setState(() { BrowserSignIn.signOut(); accountMessage = '已退出启动器账号'; });
      return;
    }
    setState(() => signingIn = true);
    try {
      await BrowserSignIn.signIn(context);
    } on AuthFailure catch (failure) {
      accountMessage = failure.reason == 'java_ownership_not_verified'
          ? '当前账号的 Java 版所有权未获验证，请点击登录选择购买游戏的微软账号。'
          : '授权未完成（${failure.reason}）';
    } catch (_) {
      accountMessage = '登录已取消或未完成，可以重试';
    } finally {
      if (mounted) setState(() => signingIn = false);
    }
  }

  bool launching = false;
  String launchMessage = '';
  Future<void> play() async {
    if (launching) return;
    setState(() { launching = true; launchMessage = '正在校验游戏文件'; });
    const channel = MethodChannel('win.cheems/game');
    try {
      final plan = await prepareAndroidLaunchPlan(widget.version, await getApplicationSupportDirectory());
      final deadline = DateTime.now().add(const Duration(minutes:10));
      while (mounted) {
        if (BrowserSignIn.session == null) throw const LaunchPlanFailure('请重新登录');
        final pending = await channel.invokeMethod<String>('prepare');
        if (!mounted) return;
        if (pending == null) break;
        if (!DateTime.now().isBefore(deadline)) throw const LaunchPlanFailure('运行层准备超时');
        setState(() => launchMessage = pending);
        await Future<void>.delayed(const Duration(seconds:1));
      }
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final prefs = await SharedPreferences.getInstance();
      final layout = encodeRuntimeLayout(loadControlLayout(prefs.getString(controlStorageKey), prefs.getString(legacyControlStorageKey)));
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final session = BrowserSignIn.session;
      if (session == null) throw const LaunchPlanFailure('请重新登录');
      await channel.invokeMethod<void>('launch', {
        'controls':layout, 'classpath':plan.portableClasspath, 'instance':plan.gameDirectory, 'logging':plan.loggingConfig,
        'arguments':plan.argumentsFor(session), 'expires':session.expiresAt.millisecondsSinceEpoch,
      });
      launchMessage = '';
    } on LaunchPlanFailure catch (failure) {
      launchMessage = '无法启动：${failure.reason}';
    } catch (_) {
      launchMessage = '游戏启动请求失败';
    } finally {
      if (mounted) setState(() => launching = false);
    }
  }

  int checked=0,total=0;
  @override
  void initState(){super.initState();check();}
  Future<void> check() async {
    setState((){checking=true;result=null;checked=0;total=0;});
    LocalGameStatus status;
    try {
      final root=await getApplicationSupportDirectory();
      status=await inspectLocalGame(widget.version,root,onProgress:(n,t){
        if(mounted)setState((){checked=n;total=t;});
      });
    } catch(e) {
      status=LocalGameStatus(false,'无法读取本地游戏目录：$e');
    }
    if(!mounted)return;
    setState((){checking=false;result=status;});
  }
  @override
  Widget build(BuildContext context){
    final status=result;
    return Scaffold(
      appBar:AppBar(toolbarHeight:42,title:Text('启动检查 · ${widget.version.id}')),
      body:SafeArea(top:false,child:Column(children:[
        Expanded(child:ListView(padding:const EdgeInsets.symmetric(horizontal:16,vertical:6),children:[
          if(checking)...[
            const Text('正在校验本地游戏文件…'),
            LinearProgressIndicator(value:total>0?checked/total:null),
            if(total>0)Text('$checked / $total 文件'),
          ] else if(status!=null)...[
            ListTile(dense:true,contentPadding:EdgeInsets.zero,
              leading:Icon(status.dataReady?Icons.check_circle_outline:Icons.error_outline),
              title:Text(status.dataReady?'游戏数据完整':'游戏数据未就绪'),
              subtitle:Text(status.message)),
            if(status.total>0)Text('已校验 ${status.verified}/${status.total} 个文件'),
          ],
          if (launchMessage.isNotEmpty) Text(launchMessage),
          if(embeddedRuntime)...[
            const Divider(),
            const Text('内嵌 JVM 实验 · 仅执行随包的固定测试程序，不登录、不启动游戏。'),
            Text(runtimeStatus),
            Wrap(spacing:8,children:[
              OutlinedButton(onPressed:probing?null:()=>probe(false),child:const Text('查看 JVM 结果')),
              FilledButton(onPressed:probing?null:()=>probe(true),child:const Text('执行 Java 测试')),
            ]),
          ],
          const Divider(),
          const ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(Icons.pending_outlined),title:Text('Java 运行环境'),subtitle:Text(embeddedRuntime ? '内置 Java 21' : '此构建未包含 Android JVM')),
          const ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(Icons.pending_outlined),title:Text('图形渲染与输入'),subtitle:Text(embeddedRuntime ? 'LWJGL 3.3.3 · 游戏内触控待验证' : '此构建未包含移动图形运行层')),
          ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:const Icon(Icons.account_circle_outlined),
            title:const Text('正版账号'),
            subtitle:Text(embeddedRuntime && BrowserSignIn.available
                ? BrowserSignIn.session?.playerName ?? accountMessage : '此版本尚未配置微软登录'),
            trailing:embeddedRuntime && BrowserSignIn.available ? TextButton(
              onPressed:signingIn || launching ? null : changeAccount,
              child:Text(signingIn ? '正在授权' : BrowserSignIn.session == null ? '登录' : '退出'),
            ) : null),
        ])),
        Padding(padding:const EdgeInsets.all(8),child:Wrap(spacing:8,runSpacing:4,children:[
          if (embeddedRuntime && widget.version.id == '1.21.1' && BrowserSignIn.available)
            FilledButton(onPressed:!launching && !checking && status?.dataReady == true && BrowserSignIn.session != null
                ? play : null, child:const Text('启动 Minecraft')),
          OutlinedButton.icon(onPressed:checking?null:()=>Navigator.pop(context),icon:const Icon(Icons.arrow_back),label:const Text('返回下载')),
          FilledButton.icon(onPressed:checking?null:check,icon:const Icon(Icons.refresh),label:const Text('重新检查')),
        ])),
      ])),
    );
  }
}
