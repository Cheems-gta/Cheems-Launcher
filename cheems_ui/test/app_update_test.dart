import 'dart:async';
import 'package:cheems_launcher/update_routes.dart';
import 'dart:convert';
import 'dart:io';
import 'package:cheems_launcher/app_update.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
void main(){
  final packet={'version':'cheems.38','code':1399,'size':3,'sha256':sha256.convert([1,2,3]).toString()};
  test('39.8 pins the public updates repository and releases', () {
    final routes=GiteeUpdates(updateRepo,updateBranch);
    expect(routes.manifest.toString(),'https://gitee.com/Cheemsvery/cheems-updates/raw/master/android.json');
    expect(routes.volume('cheems.39.8',0).path,
        '/Cheemsvery/cheems-updates/releases/download/cheems.39.8/Cheems-Launcher-cheems.39.8.apk.001');
    expect(routes.accepts(routes.manifest,
        Uri.parse('https://raw.giteeusercontent.com/cheemsvery/cheems/raw/master/android.json')),false);
  });
  final mirror = GiteeUpdates('cheems/updates','master');
  test('only allow the matching raw path or approved release hosts', () {
    final feed = mirror.manifest;
    expect(feed.toString(),'https://gitee.com/cheems/updates/raw/master/android.json');
    final signed = feed.replace(host:'raw.giteeusercontent.com',query:'signature=test');
    expect(mirror.accepts(feed,signed),true);
    for (final bad in [signed.replace(scheme:'http'),signed.replace(port:4433),
        signed.replace(host:'untrusted.invalid'),signed.replace(userInfo:'other'),
        signed.replace(path:'/other/raw/master/android.json')]) {
      expect(mirror.accepts(feed,bad),false);
    }
    expect(()=>GiteeUpdates('../bad','main'),throwsFormatException);
    final part = mirror.volume('cheems.39.7',2);
    expect(part.toString(),endsWith('/cheems.39.7/Cheems-Launcher-cheems.39.7.apk.003'));
    expect(mirror.accepts(part,Uri.parse('https://gitee.com/other/releases/any')),false);
    final file = part.pathSegments.last;
    final hop = Uri.https('gitee.com','/cheems/updates/attach_files/4381719/download/$file');
    expect(mirror.accepts(part,hop),isTrue);
    for (final bad in [
      hop.replace(scheme:'http'), hop.replace(host:'untrusted.invalid'),
      hop.replace(path:hop.path.replaceFirst('/updates/','/other/')),
      hop.replace(path:hop.path.replaceFirst('4381719','unknown')),
      hop.replace(path:hop.path.replaceFirst('download','preview')),
      hop.replace(path:hop.path.replaceFirst('.003','.004')),
      hop.replace(path:'${hop.path}/malicious'),
      hop.replace(port:4443),hop.replace(fragment:'other'),
    ]) {
      expect(mirror.accepts(part,bad),isFalse,reason:bad.toString());
    }
    expect(mirror.accepts(part,Uri.parse('https://foruda.gitee.com/attach_file/demo')),true);
  });
  test('Gitee manifest survives offline direct service and vice versa', () async {
    final encoded = jsonEncode({...packet,'giteePartSize':volumeSize});
    final gitee = await checkSources((source) async {
      if (source == null) throw const SocketException('offline');
      return encoded;
    },mirror);
    expect(gitee.mirror,same(mirror));
    final direct = await checkSources((source) async => source==null ? encoded : '<html>',mirror);
    expect(direct.mirror,isNull);
    final only = await checkSources((source) async => encoded,null);
    expect(only.mirror,isNull);
    await expectLater(checkSources((source) async=>throw const SocketException('offline'),mirror),
        throwsFormatException);
  });
  test('one stuck channel cannot suppress the working one',()async{
    final stalled=Completer<String>();
    final selected=await checkSources((source) async => source==null ? stalled.future : jsonEncode(packet),
        mirror,deadline:const Duration(milliseconds:20));
    expect(selected.code,1399);
    stalled.complete('late');
  });
  test('prefer newer code and reject a digest conflict',()async{
    final chosen=await checkSources((source) async => jsonEncode({...packet,
        'code':source==null ? 1400 : 1399,'giteePartSize':volumeSize}),mirror);
    expect(chosen.code,1400);
    expect(chosen.mirror,isNull);
    await expectLater(checkSources((source) async => jsonEncode({...packet,
        if(source!=null) 'sha256':'0'*64}),mirror),throwsFormatException);
  });
  test('server can ignore Range without duplicating partial content',() async {
    final bytes=await volumeBytes(Stream.fromIterable([[1,2],[3,4],[5]]),3,5).expand((c)=>c).toList();
    expect(bytes,[4,5]);
    for(final expected in [2,4]){
      await expectLater(volumeBytes(Stream.value([1,2,3]),0,expected).drain<void>(),throwsA(isA<HttpException>()));
    }
  });
  test('fixed release origin and bounded manifest',(){
    final item=AndroidUpdate.parse(jsonEncode(packet));
    expect(item.url.toString(),'https://updates.cheems.win/android/Cheems-Launcher-cheems.38.apk');
    for(final bad in [{'version':'../test'},{'size':-1},{'sha256':'abc'},{'size':2000000000},{'code':0}]) {
      expect(()=>AndroidUpdate.parse(jsonEncode({...packet,...bad})),throwsFormatException);
    }
  });
  final item=AndroidUpdate.parse(jsonEncode(packet));
  Future<File> cache() async {
    final root=await Directory.systemTemp.createTemp('update');
    addTearDown(()=>root.delete(recursive:true));
    return File('${root.path}/update.apk');
  }
  UpdateBlock response(int start, Stream<List<int>> data) =>
      (range:'bytes $start-2/3',length:3-start,data:data);

  test('resume a cancelled transfer after reopening without discarding earlier data',() async {
    final target=await cache();
    bool stopped=false;
    await item.download(target,(first,last) async => response(0,
        Stream.fromIterable([[1],[2,3]])),(value){if(value>0) stopped=true;},cancelled:()=>stopped);
    expect(await item.savedBytes(target),1);
    expect(await target.exists(),false);
    final reopened=AndroidUpdate.parse(jsonEncode(packet));
    await reopened.download(target,(first,last) async {
      expect((first,last),(1,2));
      return response(first,Stream.value([2,3]));
    },(_){});
    expect(await reopened.valid(target),true);
    expect(await reopened.savedBytes(target),0);
  });

  test('interrupted range retries from disk and never requests completed bytes',() async {
    final target=await cache();
    final offsets=<int>[];
    await item.download(target,(first,last) async {
      offsets.add(first);
      return response(first,Stream.value(first==0?[1,2]:[3]));
    },(_){},retryDelay:Duration.zero);
    expect(offsets,[0,2]);
    expect(await item.valid(target),true);
  });

  test('speed excludes already saved bytes and resets after a dropped connection',(){
    final rate=TransferSpeed();
    const saved=220*1024*1024;
    expect(rate.sample(saved,0),'');
    expect(rate.sample(saved+1024,499),'');
    expect(rate.sample(saved+2048,500),contains('4.0 KiB/s'));
    rate.reset();
    expect(rate.sample(saved+2048,8000),'');
    expect(rate.sample(saved+2048+1048576,9000),contains('1.0 MiB/s'));
  });

  test('repeated breaks with forward progress recover within the same range',()async{
    final target=await cache();
    const step=1024*1024;
    final bytes=List<int>.filled(step*5,71);
    final update=AndroidUpdate.parse(jsonEncode({...packet,'size':bytes.length,
        'sha256':sha256.convert(bytes).toString()}));
    final starts=<int>[];
    await update.download(target,(a,b)async{
      starts.add(a);
      return (range:'bytes $a-$b/${bytes.length}',length:b-a+1,
          data:Stream.value(bytes.sublist(a,a+step)));
    },(_){},retryDelay:Duration.zero);
    expect(starts,[0,step,2*step,3*step,4*step]);
    expect(await update.valid(target),isTrue);
  });

  test('slow data updates the UI inside a single percentage point',()async{
    final target=await cache();
    final bytes=List<int>.filled(10000,7);
    final update=AndroidUpdate.parse(jsonEncode({...packet,'size':bytes.length,
        'sha256':sha256.convert(bytes).toString()}));
    Stream<List<int>> slow() async* {
      yield bytes.sublist(0,1);
      await Future<void>.delayed(const Duration(milliseconds:550));
      yield bytes.sublist(1,3);
      yield bytes.sublist(3);
    }
    final progress=<double>[];
    await update.download(target,(a,b)async=>(range:'bytes $a-$b/${bytes.length}',
        length:bytes.length,data:slow()),progress.add);
    expect(progress,contains(3/10000));
  });

  test('invalid ranges, modified bytes and excess data cannot replace a cached APK',() async {
    final target=await cache();
    await target.writeAsBytes([8,9]);
    for(final block in [response(1,Stream.value([2,3])),response(0,Stream.value([3,2,1])),
        response(0,Stream.value([1,2,3,4]))]) {
      await expectLater(item.download(target,(a,b)async=>block,(_){ }),throwsFormatException);
      expect(await target.readAsBytes(),[8,9]);
      expect(await item.savedBytes(target),0);
    }
  });

  test('a new release cannot reuse an old partial, failed retries stay bounded',() async {
    final target=await cache();
    final other=AndroidUpdate.parse(jsonEncode({...packet,'sha256':'0'*64}));
    await other.partial(target).writeAsBytes([8]);
    int attempts=0;
    await expectLater(item.download(target,(a,b)async{
      expect(a,0);
      attempts++;
      throw const SocketException('offline');
    },(_){},retryDelay:Duration.zero),throwsA(isA<SocketException>()));
    expect(attempts,4);
    expect(await other.partial(target).exists(),isFalse);
    expect(await target.exists(),isFalse);
    expect(updateError(const FileSystemException('write','',OSError('full',28))),contains('空间不足'));
    expect(updateError(const SocketException('offline')),contains('updates.cheems.win'));
  });

  testWidgets('home checks quietly, shows release once and opens an inline update', (t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => t.binding.setSurfaceSize(null));
    int checks = 0;
    const channel = MethodChannel('win.cheems/game');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Widget home(bool visible) => MaterialApp(home: Scaffold(
      appBar: AppBar(toolbarHeight: 38, actions: [
        HomeUpdate(visible: visible, check: (_) async {
          checks++;
          return AndroidUpdate.parse(jsonEncode(packet));
        }),
        const Icon(Icons.refresh),
      ]),
      body: const Text('开启你的世界'),
    ));
    await t.pumpWidget(home(false));
    expect(checks, 0);
    await t.pumpWidget(home(true));
    await t.pumpAndSettle();
    expect(find.text('更新 38'), findsOneWidget);
    expect(calls, isNot(contains('updateFile')));
    await t.pumpWidget(home(false));
    await t.pumpWidget(home(true));
    await t.pumpAndSettle();
    expect(checks, 1);
    await t.tap(find.text('更新 38'));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('开启你的世界'), findsOneWidget);
    expect(calls.where((c)=>c=='updateFile'), ['updateFile']);
    expect(find.text('无法确定更新目录'), findsOneWidget);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final mode in ['wifi','metered','running']) {
    testWidgets('automatic home update policy: $mode', (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      const channel=MethodChannel('win.cheems/game');
      final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls=<String>[];
      messenger.setMockMethodCallHandler(channel,(call) async {
        calls.add(call.method);
        if(call.method=='unmeteredUpdate')return mode!='metered';
        if(call.method=='gameRunning')return mode=='running';
        if(call.method=='updateFile')return null;
        return null;
      });
      addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
      await t.pumpWidget(MaterialApp(home:Scaffold(appBar:AppBar(actions:[
        HomeUpdate(visible:true,check:(_)async=>AndroidUpdate.parse(jsonEncode(packet))),
      ]))));
      await t.pumpAndSettle();
      expect(calls,contains('unmeteredUpdate'),reason:'state ${t.binding.lifecycleState}');
      expect(find.byType(Dialog),mode=='running'?findsNothing:findsOneWidget,reason:'calls $calls');
      expect(calls.contains('updateFile'),mode!='running');
      if(mode!='running')expect(t.widget<UpdatePage>(find.byType(UpdatePage)).automatic,mode=='wifi');
      expect(calls, isNot(contains('installUpdate')));
      if(mode!='running') {
        await t.tap(find.byTooltip('关闭'));
        await t.pumpAndSettle();
      }
    });
  }

  testWidgets('offline check stays quiet with a manual check available', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(appBar: AppBar(actions: [
      HomeUpdate(visible: true, check: (_) async => throw const SocketException('offline')),
    ]))));
    await t.pumpAndSettle();
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(t.takeException(), isNull);
  });
}
