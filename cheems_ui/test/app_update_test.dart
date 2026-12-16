import 'dart:convert';
import 'dart:io';
import 'package:cheems_launcher/app_update.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
void main(){
  final packet={'version':'cheems.38','code':1399,'size':3,'sha256':sha256.convert([1,2,3]).toString()};
  test('fixed release origin and bounded manifest',(){
    final item=AndroidUpdate.parse(jsonEncode(packet));
    expect(item.url.toString(),'https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-38/Cheems-Launcher-cheems.38.apk');
    for(final bad in [{'version':'../test'},{'size':-1},{'sha256':'abc'},{'size':2000000000},{'code':0}]) {
      expect(()=>AndroidUpdate.parse(jsonEncode({...packet,...bad})),throwsFormatException);
    }
  });
  test('valid cache is reusable and a failed update never replaces it',()async{
    final root=await Directory.systemTemp.createTemp('update');
    addTearDown(()=>root.delete(recursive:true));
    final target=File('${root.path}/update.apk');
    final item=AndroidUpdate.parse(jsonEncode(packet));
    await item.save(target,Stream.value([1,2,3]),(_){});
    await expectLater(item.save(target,Stream<List<int>>.error(const SocketException('offline')),(_){}),
        throwsA(isA<SocketException>()));
    expect(await item.valid(target),true);
    expect(await root.list().length,1);
    for (final bytes in [[1],[3,2,1],[1,2,3,4]]) {
      await expectLater(item.save(target,Stream.value(bytes),(_){}),throwsFormatException);
      expect(await item.valid(target),true);
      expect(await root.list().length,1);
    }
  });

  testWidgets('home checks quietly, shows release once and opens an inline update', (t) async {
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
    expect(calls, isEmpty);
    await t.pumpWidget(home(false));
    await t.pumpWidget(home(true));
    await t.pumpAndSettle();
    expect(checks, 1);
    await t.tap(find.text('更新 38'));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('开启你的世界'), findsOneWidget);
    expect(calls, ['updateFile']);
    expect(find.text('无法确定更新目录'), findsOneWidget);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(t.takeException(), isNull);
  });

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
