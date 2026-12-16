import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'build_info.dart';

const _feed = 'https://raw.githubusercontent.com/Cheems-gta/Cheems-Launcher/runtime-autonomy/updates/android.json';
const _channel = MethodChannel('win.cheems/game');

class AndroidUpdate {
  final int code, size;
  final String version, digest;
  const AndroidUpdate._(this.code,this.version,this.size,this.digest);
  Uri get url {
    final number=version.substring('cheems.'.length);
    return Uri.parse('https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-$number/Cheems-Launcher-$version.apk');
  }
  factory AndroidUpdate.parse(String raw) {
    final data=jsonDecode(raw);
    if (data is! Map || data['code'] is! int || data['size'] is! int ||
        data['version'] is! String || data['sha256'] is! String ||
        data['code']<1 || data['size']<1 || data['size']>1024*1024*1024 ||
        !RegExp(r'^cheems[.][0-9]{1,6}([.][0-9]{1,4})?$').hasMatch(data['version']) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(data['sha256'])) {
      throw const FormatException('更新清单无效');
    }
    return AndroidUpdate._(data['code'],data['version'],data['size'],data['sha256']);
  }
  Future<bool> valid(File apk) async => await apk.exists() && await apk.length()==size &&
      (await sha256.bind(apk.openRead()).first).toString()==digest;

  Future<void> save(File apk,Stream<List<int>> stream,ValueChanged<double> progress) async {
    await apk.parent.create(recursive:true);
    final staging=await apk.parent.createTemp('.pending-');
    final part=File('${staging.path}/download');
    try {
      final out=await part.open(mode:FileMode.write);
      try {
        var received=0;
        var last=-1;
        await for (final chunk in stream.timeout(const Duration(seconds:45))) {
          received+=chunk.length;
          if (received>size) throw const FormatException('文件长度异常');
          await out.writeFrom(chunk);
          final percent=received*100~/size;
          if (percent!=last) { last=percent; progress(received/size); }
        }
      } finally { await out.close(); }
      if (!await valid(part)) throw const FormatException('安装包不完整或校验失败');
      await part.rename(apk.path);
    } finally { if (await staging.exists()) await staging.delete(recursive:true); }
  }
}

Future<HttpClientResponse> _get(HttpClient client, Uri uri) async {
  for (int i=0;i<5;i++) {
    if (uri.scheme!='https' || uri.port!=443 || uri.userInfo.isNotEmpty ||
        !const {'raw.githubusercontent.com','github.com','release-assets.githubusercontent.com',
          'objects.githubusercontent.com'}.contains(uri.host)) {
      throw const FormatException('更新来源无效');
    }
    final req=await client.getUrl(uri).timeout(const Duration(seconds:25));
    req.followRedirects=false;
    req.headers.set('Cache-Control','no-cache');
    final res=await req.close().timeout(const Duration(seconds:30));
    if (res.statusCode==200) return res;
    final location=res.headers.value(HttpHeaders.locationHeader);
    if (!res.isRedirect || location==null) throw HttpException('HTTP ${res.statusCode}');
    await res.drain<void>().timeout(const Duration(seconds:20));
    uri=uri.resolve(location);
  }
  throw const FormatException('更新地址重定向过多');
}

/// Only the small release manifest is fetched in the background. The APK
/// is fetched after the user confirms, using the existing verified installer.
Future<AndroidUpdate?> availableUpdate(HttpClient client) async {
  final code = await _channel.invokeMethod<int>('updateVersion');
  if (code == null) throw const FormatException('无法确认版本');
  final response = await _get(client, Uri.parse(_feed));
  final bytes = <int>[];
  await for (final chunk in response.timeout(const Duration(seconds: 20))) {
    if (bytes.length + chunk.length > 8192) throw const FormatException('更新清单过大');
    bytes.addAll(chunk);
  }
  final update = AndroidUpdate.parse(utf8.decode(bytes));
  return update.code > code ? update : null;
}

class HomeUpdate extends StatefulWidget {
  final bool visible;
  final Future<AndroidUpdate?> Function(HttpClient) check;
  const HomeUpdate({super.key, required this.visible, this.check = availableUpdate});

  @override
  State<HomeUpdate> createState() => _HomeUpdateState();
}

class _HomeUpdateState extends State<HomeUpdate> with WidgetsBindingObserver {
  AndroidUpdate? next;
  DateTime? lastCheck;
  HttpClient? request;
  bool showing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  @override
  void didUpdateWidget(HomeUpdate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.visible && widget.visible) check();
  }

  Future<void> check() async {
    if (!widget.visible || showing || request != null) return;
    final now = DateTime.now();
    if (lastCheck != null && now.difference(lastCheck!) < const Duration(minutes: 15)) return;
    lastCheck = now;
    final client = HttpClient();
    request = client;
    try {
      final update = await widget.check(client).timeout(const Duration(seconds: 10));
      if (mounted) setState(() => next = update);
    } catch (_) {
      // No network is required to open the launcher or play offline.
    } finally {
      client.close(force: true);
      request = null;
    }
  }

  Future<void> open() async {
    if (showing) return;
    showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => UpdatePage(dialog: true, check: widget.check),
      );
    } finally {
      showing = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    request?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();
    final update = next;
    if (update == null) {
      if (MediaQuery.sizeOf(context).width < 480) {
        return IconButton(tooltip: '检查启动器更新', onPressed: open,
            icon: const Icon(Icons.system_update_rounded));
      }
      return TextButton.icon(
        onPressed: open,
        icon: const Icon(Icons.system_update_rounded, size: 18),
        label: const Text('检查更新'),
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
      );
    }
    final number = update.version.substring('cheems.'.length);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: FilledButton.icon(
        onPressed: open,
        icon: const Icon(Icons.system_update_rounded, size: 18),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text('更新 $number')),
        style: FilledButton.styleFrom(
          maximumSize: const Size(146, 44), minimumSize: const Size(72, 32),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
      ),
    );
  }
}

class UpdatePage extends StatefulWidget {
  final bool dialog;
  final Future<AndroidUpdate?> Function(HttpClient) check;
  const UpdatePage({super.key, this.dialog = false, this.check = availableUpdate});
  @override
  State<UpdatePage> createState()=>_UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  final client=HttpClient();
  bool busy=false;
  AndroidUpdate? latest;
  String status='正在检查更新…', action='重新检查';
  double? progress;
  @override
  void initState(){super.initState();run();}
  @override
  void dispose(){client.close(force:true);super.dispose();}
  Future<void> run() async {
    if (busy) return;
    setState(() {
      busy=true;
      progress=null;
      status=latest==null?'正在检查更新…':'正在准备更新…';
    });
    try {
      final next=latest;
      final path=await _channel.invokeMethod<String>('updateFile');
      if (path==null || path.isEmpty) throw const FormatException('无法确定更新目录');
      final cache=File(path);
      if (!mounted) return;
      if (next==null) {
        final update = await widget.check(client);
        if (update == null) {
          status='当前已是最新版本';
          if (await cache.exists()) await cache.delete();
        } else {
          latest=update;
          status='发现 ${update.version} · ${(update.size/1048576).toStringAsFixed(1)} MiB';
          action=await update.valid(cache)?'继续安装':'下载并更新';
        }
      } else {
        if (await _channel.invokeMethod<bool>('gameRunning')!=false) {
          status='请先退出游戏并保存世界，再更新启动器。';
          return;
        }
        if (!mounted) return;
        if (!await next.valid(cache)) {
          if (!mounted) return;
          setState((){status='正在下载 ${next.version}';progress=0;});
          await next.save(cache,await _get(client,next.url),(value){
            if(mounted) setState(()=>progress=value);
          });
        }
        if (!mounted) return;
        setState((){status='校验安装包和签名…';progress=null;});
        final result=await _channel.invokeMethod<String>('installUpdate',{'code':next.code,'sha256':next.digest});
        action='继续安装';
        status=result=='permission'?'安卓需要确认安装权限。返回这里后点「继续安装」。':'请在安卓安装窗口确认更新。';
      }
    } on PlatformException catch(e) {
      status=e.message??'无法更新';
      if (e.code=='integrity') {latest=null; action='重新检查';}
    } on SocketException {
      status='无法连接 GitHub，请检查网络后重试。';
    } on FormatException catch(e) {
      status=e.message;
    } catch (_) {
      status='更新连接中断或文件写入失败，请检查网络和剩余空间后重试。';
    } finally {
      if(mounted) setState((){busy=false;progress=null;});
    }
  }
  @override
  Widget build(BuildContext context) {
    final body = SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(
      mainAxisSize:MainAxisSize.min,children:[
        Text('Cheems Launcher · $launcherVersion',style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:14),Text(status,textAlign:TextAlign.center),
        if (busy) ...[const SizedBox(height:10),SizedBox(width:280,child:LinearProgressIndicator(value:progress)),
          if (progress!=null) Text('${(progress!*100).floor()}%')],
        const SizedBox(height:12),
        const Text('只更新启动器，保留游戏、存档、Mod 和光影。',textAlign:TextAlign.center),
        const SizedBox(height:16),
        if (!busy) FilledButton.icon(onPressed:run,icon:const Icon(Icons.system_update),label:Text(action)),
        if (progress!=null) TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消下载')),
      ]));
    if (widget.dialog) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 450),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.only(left: 20, right: 6, top: 4),
              child: Row(children: [
                Expanded(child: Text('启动器更新', style: Theme.of(context).textTheme.titleMedium)),
                IconButton(tooltip: '关闭', onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close)),
              ])),
            const Divider(height: 1),
            Flexible(child: body),
          ])),
      );
    }
    return Scaffold(appBar: AppBar(title: const Text('启动器更新')),
        body: Center(child: body));
  }
}
