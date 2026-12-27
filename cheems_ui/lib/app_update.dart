import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'build_info.dart';
import 'update_routes.dart';

const _channel = MethodChannel('win.cheems/game');

class AndroidUpdate {
  final int code, size;
  final String version, digest;
  final GiteeUpdates? mirror;
  const AndroidUpdate._(this.code,this.version,this.size,this.digest,this.mirror);
  Uri get url => Uri.https('updates.cheems.win', '/android/Cheems-Launcher-$version.apk');
  factory AndroidUpdate.parse(String raw, {GiteeUpdates? source}) {
    final data=jsonDecode(raw);
    if (data is! Map || data['code'] is! int || data['size'] is! int ||
        data['version'] is! String || data['sha256'] is! String ||
        data['code']<1 || data['size']<1 || data['size']>1024*1024*1024 ||
        !RegExp(r'^cheems[.][0-9]{1,6}([.][0-9]{1,4})?$').hasMatch(data['version']) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(data['sha256'])) {
      throw const FormatException('更新清单无效');
    }
    return AndroidUpdate._(data['code'],data['version'],data['size'],data['sha256'],
        data['giteePartSize'] == volumeSize ? source : null);
  }
  Future<bool> valid(File apk) async => await apk.exists() && await apk.length()==size &&
      (await sha256.bind(apk.openRead()).first).toString()==digest;

  static const blockSize=16*1024*1024;
  static bool _writing=false;
  File partial(File apk) => File('${apk.path}.$digest.part');

  Future<int> savedBytes(File apk) async {
    final file=partial(apk);
    if (!await file.exists()) return 0;
    final length=await file.length();
    return length<=size ? length : 0;
  }

  // A closed connection leaves only the verified release's private partial
  // path. Never pass it to the Android installer before complete verification.
  Future<void> download(File apk, UpdateFetch fetch, ValueChanged<double> progress,
      {bool Function()? cancelled, ValueChanged<int>? retrying,
       Duration retryDelay=const Duration(seconds:1)}) async {
    if (_writing) throw const FormatException('上一次下载正在暂停，请稍后继续');
    _writing=true;
    final part=partial(apk);
    try {
      await apk.parent.create(recursive:true);
      await for (final entry in apk.parent.list(followLinks:false)) {
        if (entry is File && entry.path!=part.path &&
            RegExp(r'^update[.]apk[.][0-9a-f]{64}[.]part$').hasMatch(entry.uri.pathSegments.last)) {
          await entry.delete();
        }
      }
      if (await part.exists() && await part.length()>size) await part.delete();
      int retries=0;
      // Count stalled attempts, not connections that made substantial progress.
      // Leave retries bounded even for a server that sends a byte then drops.
      int checkpoint=await savedBytes(apk);
      final refresh=Stopwatch()..start();
      int last=-1;
      while (true) {
        if (cancelled?.call()==true) return;
        var offset=await savedBytes(apk);
        if (offset==size) break;
        final span = mirror == null ? blockSize : volumeSize;
        final boundary=(offset~/span+1)*span;
        final end=(boundary<size ? boundary : size)-1;
        progress(offset/size);
        try {
          final res=await fetch(offset,end);
          if (res.range!='bytes $offset-$end/$size' ||
              (res.length>=0 && res.length!=end-offset+1)) {
            await res.data.listen((_){},onError:(_){ }).cancel();
            throw const FormatException('服务器返回的文件范围不匹配，请重新检查更新');
          }
          final out=await part.open(mode:FileMode.append);
          try {
            if (await out.length()!=offset) throw const FormatException('下载缓存已变化，请重试');
            await for (final chunk in res.data.timeout(const Duration(seconds:45))) {
              if (cancelled?.call()==true) return;
              if (offset+chunk.length>end+1) throw const FormatException('更新数据超出请求范围');
              await out.writeFrom(chunk);
              offset+=chunk.length;
              final percent=offset*100~/size;
              if (last!=percent || refresh.elapsedMilliseconds>=500) {
                last=percent;
                refresh.reset();
                progress(offset/size);
              }
            }
          } finally {await out.close();}
          if (offset!=end+1) throw const HttpException('下载连接提前中断');
          checkpoint=offset;
          retries=0;
        } catch(e) {
          if(cancelled?.call()==true) return;
          if (offset-checkpoint >= 1024*1024) {
            checkpoint=offset;
            retries=0;
          }
          if (!(e is HttpException || e is SocketException || e is TimeoutException) ||
              retries>=3) rethrow;
          retries++;
          retrying?.call(retries);
          await Future<void>.delayed(retryDelay*(1<<(retries-1)));
        }
      }
      if (!await valid(part)) {
        if(await part.exists()) await part.delete();
        throw const FormatException('安装包校验失败，已清除损坏的部分，请重新下载');
      }
      await part.rename(apk.path);
    } finally { _writing=false; }
  }
}

typedef UpdateBlock=({String? range,int length,Stream<List<int>> data});
typedef UpdateFetch=Future<UpdateBlock> Function(int first,int last);

String updateError(Object e) {
  if(e is FileSystemException) {
    return e.osError?.errorCode==28 ? '手机存储空间不足，清理空间后再继续下载' :
      '无法写入或读取更新缓存，请检查手机存储空间';
  }
  if(e is TimeoutException) return '更新服务响应超时，请稍后重试';
  if(e is HandshakeException) return '更新服务安全连接失败，请检查系统时间后重试';
  if(e is SocketException) return '无法连接 updates.cheems.win，请稍后重试';
  if(e is HttpException) return e.message.startsWith('更新服务返回 HTTP') ? e.message : '更新连接中断，请重试';
  if(e is FormatException) return e.message;
  return '更新失败，请重试（${e.runtimeType}）';
}

typedef ManifestReader = Future<String> Function(GiteeUpdates? source);

Future<AndroidUpdate> checkSources(ManifestReader read, GiteeUpdates? mirror,
    {Duration deadline = const Duration(seconds: 12)}) async {
  final errors = <String>[];
  Future<AndroidUpdate?> one(GiteeUpdates? source) async {
    try {
      return AndroidUpdate.parse(await read(source).timeout(deadline), source: source);
    } catch (error) {
      final host = source == null ? 'Cheems' : 'Gitee';
      final reason = error is SocketException ? '连接失败' :
          error is TimeoutException ? '响应超时' :
          error is HandshakeException ? '安全连接失败' :
          error is HttpException && error.message.startsWith('更新服务返回 HTTP')
              ? error.message.substring('更新服务返回 '.length) : '清单不可用';
      errors.add('$host $reason');
      return null;
    }
  }
  Future<AndroidUpdate?> gitee() async {
    if (mirror == null) return null;
    final result = await one(mirror);
    if (result != null || mirror.branch != 'master' || errors.contains('Gitee 响应超时')) return result;
    return one(GiteeUpdates(mirror.repository, 'main'));
  }
  final replies = await Future.wait([if (mirror != null) gitee().timeout(deadline,
      onTimeout: () => null), one(null)]);
  final valid = replies.whereType<AndroidUpdate>().toList();
  if (valid.isEmpty) throw FormatException(errors.toSet().join(' · '));
  final first = valid.first, last = valid.last;
  if (first.code == last.code && (first.version != last.version ||
      first.digest != last.digest || first.size != last.size)) {
    throw const FormatException('两条线路的安装包信息不一致，已停止更新');
  }
  return last.code > first.code ? last : first;
}

Future<AndroidUpdate?> availableUpdate(HttpClient client) async {
  final code = await _channel.invokeMethod<int>('updateVersion');
  if (code == null) throw const FormatException('无法确认版本');
  final source = updateRepo.isEmpty ? null : GiteeUpdates(updateRepo, updateBranch);
  final update = await checkSources((src) => readManifest(client, src), source);
  return update.code > code ? update : null;
}

// The public Cheems server still serves 16 MiB blocks. Group them only
// when the selected release also has 80 MiB Gitee volumes.
class ReleaseTransport {
  final AndroidUpdate update;
  final HttpClient client;
  final ValueChanged<String> onRoute;
  bool _direct = false;
  ReleaseTransport(this.update, this.client, this.onRoute);

  Stream<List<int>> _cloud(int first, int last) async* {
    while (first <= last) {
      final next = (first ~/ AndroidUpdate.blockSize + 1) * AndroidUpdate.blockSize;
      final end = next <= last ? next - 1 : last;
      final res = await fetchUpdate(client, update.url, range: 'bytes=$first-$end');
      if (res.headers.value('content-range') != 'bytes $first-$end/${update.size}' ||
          (res.contentLength >= 0 && res.contentLength != end - first + 1)) {
        await discard(res);
        throw const HttpException('直连文件范围不匹配');
      }
      yield* volumeBytes(res.timeout(const Duration(seconds:12)), 0, end - first + 1);
      first = end + 1;
    }
  }

  Stream<List<int>> _gitee(GiteeUpdates mirror, int first, int last) async* {
    final index = first ~/ volumeSize;
    final offset = first % volumeSize;
    final length = last - index * volumeSize + 1;
    final res = await fetchUpdate(client, mirror.volume(update.version, index),
        mirror: mirror, range: 'bytes=$offset-${length - 1}');
    final partial = res.statusCode == 206;
    final expected = partial ? length - offset : length;
    if ((partial && res.headers.value('content-range') != 'bytes $offset-${length - 1}/$length') ||
        (res.contentLength >= 0 && res.contentLength != expected) ||
        res.headers.contentType?.mimeType == 'text/html') {
      await discard(res);
      throw const HttpException('Gitee 分卷不可用');
    }
    yield* volumeBytes(res.timeout(const Duration(seconds:12)), partial ? 0 : offset, expected);
  }

  Stream<List<int>> _stream(int first, int last) async* {
    final mirror = update.mirror;
    final useMirror = mirror != null && !_direct;
    onRoute(useMirror ? 'Gitee' : 'Cheems');
    var cursor = first;
    try {
      final source = useMirror ? _gitee(mirror, first, last) : _cloud(first, last);
      await for (final bytes in source.timeout(const Duration(seconds: 30))) {
        cursor += bytes.length;
        yield bytes;
      }
    } on Object catch (error) {
      if (mirror == null || cursor > last ||
          !(error is IOException || error is TimeoutException || error is FormatException)) rethrow;
      _direct = useMirror;
      onRoute(_direct ? 'Cheems' : 'Gitee');
      yield* _direct ? _cloud(cursor, last) : _gitee(mirror, cursor, last);
    }
  }

  Future<UpdateBlock> fetch(int first, int last) async =>
      (range: 'bytes $first-$last/${update.size}', length: last - first + 1, data: _stream(first, last));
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
  int? offered;
  int manualOpens = 0;

  bool get onHome => mounted && widget.visible && !showing &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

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
    final manualBefore = manualOpens;
    final now = DateTime.now();
    if (lastCheck != null && now.difference(lastCheck!) < const Duration(minutes: 15)) return;
    lastCheck = now;
    final client = HttpClient();
    request = client;
    try {
      final update = await widget.check(client).timeout(const Duration(seconds: 14));
      if (!mounted) return;
      setState(() => next = update);
      if (update == null || offered == update.code || manualOpens != manualBefore) return;
      if (!onHome) {
        // A response arriving while Android is paused should not consume the next check.
        lastCheck = null;
        return;
      }
      final unmetered = await _channel.invokeMethod<bool>('unmeteredUpdate');
      if (unmetered == null || !onHome || manualOpens != manualBefore) return;
      if (await _channel.invokeMethod<bool>('gameRunning') != false ||
          !onHome || manualOpens != manualBefore) return;
      offered = update.code;
      await showUpdate(update,unmetered);
    } catch (_) {
      lastCheck = null; // Recheck after reconnecting or returning to Home.
      // No network is required to open the launcher or play offline.
    } finally {
      client.close(force: true);
      request = null;
    }
  }

  Future<void> open() async {
    manualOpens++;
    await showUpdate(null,false);
  }

  Future<void> showUpdate(AndroidUpdate? initial,bool automatic) async {
    if (showing) return;
    showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => UpdatePage(dialog: true, check: widget.check, initial: initial, automatic: automatic),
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
  final bool dialog, automatic;
  final AndroidUpdate? initial;
  final Future<AndroidUpdate?> Function(HttpClient) check;
  const UpdatePage({super.key, this.dialog = false, this.check = availableUpdate, this.initial, this.automatic = false});
  @override
  State<UpdatePage> createState()=>_UpdatePageState();
}

// Count only bytes received during this session. A resumed file may already
// contain hundreds of MiB before the first network response arrives.
class TransferSpeed {
  int? _bytes;
  int _ms=0;
  String _label='';
  void reset() { _bytes=null; _label=''; }
  String sample(int bytes, int ms) {
    if (_bytes==null || bytes<_bytes! || ms<_ms) {
      _ms=ms;
      _bytes=bytes;
      return _label='';
    }
    final elapsed=ms-_ms;
    if (elapsed>=500) {
      final kib=(bytes-_bytes!)*1000/elapsed/1024;
      _label=kib>=1024 ? ' · ${(kib/1024).toStringAsFixed(1)} MiB/s'
          : ' · ${kib.toStringAsFixed(1)} KiB/s';
      _ms=ms;
      _bytes=bytes;
    }
    return _label;
  }
}

class _UpdatePageState extends State<UpdatePage> {
  HttpClient client=HttpClient();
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
    final first = latest == null;
    final automatic = first && widget.automatic && widget.initial != null;
    Timer? monitor;
    bool switched = false;
    try {
      final next=automatic ? widget.initial : latest;
      if (automatic) latest = next;
      final path=await _channel.invokeMethod<String>('updateFile');
      if (path==null || path.isEmpty) throw const FormatException('无法确定更新目录');
      final cache=File(path);
      if (!mounted) return;
      if (next==null) {
        final update = widget.initial ?? await widget.check(client);
        if (update == null) {
          status='当前已是最新版本';
          // Native cleanup removes only the APK already installed on this device.
        } else {
          latest=update;
          status='发现 ${update.version} · ${(update.size/1048576).toStringAsFixed(1)} MiB';
          final bytes=await update.savedBytes(cache);
          action=await update.valid(cache)?'继续安装':bytes>0?'继续下载':'下载并更新';
          if(widget.initial!=null && action!='继续安装') status+=' · 使用流量前请确认';
          if(action=='继续下载') status+=' · 已下载 ${(bytes*100/update.size).floor()}%';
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
          if (automatic) {
            Future<void> guard() async {
              bool allowed=false;
              try { allowed=await _channel.invokeMethod<bool>('unmeteredUpdate')==true; } catch (_) {}
              if (!allowed && mounted && busy && progress!=null) {
                switched=true;
                client.close(force:true);
              }
            }
            await guard();
            if (switched || !mounted) return;
            monitor=Timer.periodic(const Duration(seconds:1),(_)=>guard());
          }
          var route = next.mirror==null?'Cheems':'Gitee';
          final transport = ReleaseTransport(next, client, (name) { route = name; });
          final speed=TransferSpeed();
          final clock=Stopwatch()..start();
          await next.download(cache,transport.fetch,(value){
            final received=(value*next.size).round();
            final rate=speed.sample(received,clock.elapsedMilliseconds);
            if(mounted) setState((){
              status='$route · 正在下载 ${next.version} · ${(received/1048576).toStringAsFixed(2)} / ${(next.size/1048576).toStringAsFixed(2)} MiB$rate';
              progress=value;
            });
          },cancelled:()=>!mounted||switched,retrying:(attempt){
            speed.reset();
            if(mounted)setState(()=>status='连接中断，正在续传（$attempt/3）');
          });
        }
        if (!mounted) return;
        monitor?.cancel();
        if(switched) return;
        setState((){status='校验安装包和签名…';progress=null;});
        if(automatic) {
          final verified=await _channel.invokeMethod<String>('verifyUpdate',{'code':next.code,'sha256':next.digest});
          if(verified!='verified') throw const FormatException('未能验证安装包');
          action='安装更新';
          status='${next.version} 已下载，签名验证通过';
          return;
        }
        if(await _channel.invokeMethod<bool>('gameRunning')!=false) {
          action='继续安装';
          status='请先保存并退出游戏，再安装更新。';
          return;
        }
        if(!mounted) return;
        final result=await _channel.invokeMethod<String>('installUpdate',{'code':next.code,'sha256':next.digest});
        action='继续安装';
        status=result=='permission'?'安卓需要确认安装权限。返回这里后点「继续安装」。':'请在安卓安装窗口确认更新。';
      }
    } on PlatformException catch(e) {
      status=e.message??'无法更新';
      if (e.code=='integrity') {latest=null; action='重新检查';}
    } catch (e) {
      status=updateError(e);
      if (latest!=null) {
        if (e is FormatException) {
          action='下载并更新';
        } else {
          action='继续下载';
        }
      }
    } finally {
      monitor?.cancel();
      if(mounted) setState((){
        if(switched) {
          client=HttpClient();
          status='网络已切换，自动下载已暂停。继续下载可能使用手机流量。';
          action='继续下载';
        }
        busy=false;progress=null;
      });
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
        if (progress!=null) TextButton(onPressed:()=>Navigator.pop(context),child:const Text('暂停下载')),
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
