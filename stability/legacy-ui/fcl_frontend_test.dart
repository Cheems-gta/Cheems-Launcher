import 'dart:async';
import 'dart:convert';

import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/browser_sign_in.dart';
import 'package:cheems_launcher/downloads.dart';
import 'package:cheems_launcher/main.dart';
import 'package:cheems_launcher/fcl_backend.dart';
import 'package:cheems_launcher/version_details_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('first run opens Cheems pages after consent', (tester) async {
    SharedPreferences.setMockInitialValues({'launcher_local_profile': 'AB'});
    var accepted = false;
    var storage = false;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(fclChannel, (MethodCall call) async {
      switch (call.method) {
        case 'status':
          return {'legalAccepted': accepted, 'storageGranted': storage};
        case 'legal':
          return {'EULA': 'Cheems Launcher 用户协议', 'PRIVACY_POLICY': 'Cheems Launcher 隐私政策'};
        case 'localVersionStates':
          return {'1.21.1': true};
        case 'accept':
          accepted = true;
          return null;
        case 'storage':
          storage = true;
          return null;
        default:
          throw PlatformException(code: 'unexpected_method');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));

    await tester.pumpWidget(const CheemsApp());
    await tester.pumpAndSettle();
    expect(find.text('Cheems Launcher 用户协议'), findsOneWidget);
    expect(find.text('开启你的世界'), findsNothing);
    await tester.tap(find.text('同意并继续'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开系统设置'));
    await tester.pumpAndSettle();
    expect(find.text('开启你的世界'), findsOneWidget);
    expect(find.text('1.21.1 · 已安装'), findsOneWidget);
    await tester.tap(find.text('离线登录'));
    await tester.pumpAndSettle();
    expect(find.text('离线单人试玩'), findsOneWidget);
    expect(BrowserSignIn.offlineProfile(await SharedPreferences.getInstance())?.playerName, 'AB');
    await tester.tap(find.text('更换背景').first);
    await tester.pumpAndSettle();
    expect(find.text('外观与背景'), findsOneWidget);
  }, skip: !fclBackend);

  testWidgets('local picker keeps selected instance, starts it and restores it', (tester) async {
    SharedPreferences.setMockInitialValues({
      'launcher_local_login': true,
      'launcher_local_profile': 'AB',
      'selected_game_version': '1.20.1-forge',
    });
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodCall? launch;
    messenger.setMockMethodCallHandler(fclChannel, (call) async {
      switch (call.method) {
        case 'localVersionStates':
          return {'1.21.1-fabric': true, '1.20.1-forge': true, '1.19.2-incomplete': false};
        case 'launch':
          launch = call;
          return null;
        default:
          throw PlatformException(code: 'unexpected_method');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));
    await tester.pumpWidget(const MaterialApp(home: LauncherHome()));
    await tester.pumpAndSettle();
    expect(find.text('1.20.1-forge · 已安装'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '下载'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, '版本'));
    await tester.pumpAndSettle();
    expect(find.text('1.20.1-forge'), findsOneWidget);
    expect(find.text('1.21.1-fabric'), findsOneWidget);
    expect(find.text('待补全'), findsOneWidget);
    await tester.tap(find.text('1.21.1-fabric'));
    await tester.pumpAndSettle();
    expect(find.text('1.21.1-fabric · 已安装'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('selected_game_version'), '1.21.1-fabric');
    await tester.tap(find.widgetWithText(FilledButton, '开始游戏'));
    await tester.pumpAndSettle();
    expect(launch?.arguments, containsPair('version', '1.21.1-fabric'));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: LauncherHome()));
    await tester.pumpAndSettle();
    expect(find.text('1.21.1-fabric · 已安装'), findsOneWidget);
  }, skip: !fclBackend);

  testWidgets('FCL install reports progress and can cancel or retry', (tester) async {
    final metadata = jsonEncode({
      'id': '1.21.1',
      'mainClass': 'net.minecraft.client.main.Main',
      'javaVersion': {'majorVersion': 21},
      'downloads': {
        'client': {
          'url': 'https://piston-data.mojang.com/client.jar',
          'sha1': '0000000000000000000000000000000000000000',
          'size': 26836906,
        },
      },
    });
    final download = Completer<void>();
    var attempts = 0;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(fclChannel, (call) async {
      switch (call.method) {
        case 'installed':
          return false;
        case 'install':
          attempts++;
          expect(call.arguments, containsPair('verify', attempts > 1));
          if (attempts == 1) await download.future;
          return null;
        case 'cancelInstall':
          download.completeError(PlatformException(code: 'cancelled'));
          return null;
        default:
          throw PlatformException(code: 'unexpected_method');
      }
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(fclChannel, null);
      fclChannel.setMethodCallHandler(null);
    });
    listenToFcl();
    await tester.pumpWidget(MaterialApp(home: VersionDetailsPage(
      loadDetails: (version) async => VersionDetails.parse(utf8.encode(metadata), version.id),
      version: const GameVersion('1.21.1', 'release', '', url: 'https://piston-meta.mojang.com/test.json'),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下载游戏'));
    await tester.pump();
    await messenger.handlePlatformMessage(
      fclChannel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('installProgress', {
        'version': '1.21.1',
        'stage': 'assets',
        'completed': 4,
        'total': 12,
      })),
      (_) {},
    );
    await tester.pump();
    expect(find.text('下载纹理和音效'), findsOneWidget);
    expect(find.text('4/12 个资源文件'), findsOneWidget);
    await tester.tap(find.text('取消下载'));
    await tester.pumpAndSettle();
    expect(find.textContaining('下载已取消'), findsOneWidget);
    await tester.tap(find.text('下载游戏'));
    await tester.pumpAndSettle();
    expect(find.text('游戏文件已就绪，可以开始游戏。'), findsOneWidget);
    expect(attempts, 2);
  }, skip: !fclBackend);

  testWidgets('installed version can start with the network unavailable', (tester) async {
    SharedPreferences.setMockInitialValues({
      'launcher_local_login': true,
      'launcher_local_profile': 'AB',
    });
    MethodCall? launch;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(fclChannel, (call) async {
      if (call.method == 'modTarget') return {'game': '1.21.1'};
      if (call.method == 'installed') return true;
      expect(call.method, 'launch');
      launch = call;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));
    await tester.pumpWidget(MaterialApp(home: VersionDetailsPage(
      version: const GameVersion('1.21.1', 'installed', ''),
      loadDetails: (_) async => throw StateError('Offline'),
    )));
    await tester.pumpAndSettle();
    expect(find.text('游戏文件已就绪，可以开始游戏。'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '开始游戏'));
    await tester.pumpAndSettle();
    expect(launch?.arguments, containsPair('name', 'AB'));
    expect(launch?.arguments, containsPair('version', '1.21.1'));
    expect(launch?.arguments, containsPair('demo', true));
    expect((launch?.arguments as Map).containsKey('token'), isFalse);
  }, skip: !fclBackend);
  testWidgets('download uses the exact Fabric version and launches its instance', (tester) async {
    SharedPreferences.setMockInitialValues({
      'launcher_local_login': true,
      'launcher_local_profile': 'AB',
    });
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const instance = '1.21.1-fabric-0.16.14';
    MethodCall? installed;
    MethodCall? launched;
    String? selected;
    messenger.setMockMethodCallHandler(fclChannel, (call) async {
      switch (call.method) {
        case 'installed':
          return true;
        case 'loaderVersions':
          expect(call.arguments, {'version': '1.21.1', 'loader': 'fabric'});
          return ['0.17.2', '0.16.14'];
        case 'installLoader':
          installed = call;
          return instance;
        case 'launch':
          launched = call;
          return null;
        default:
          throw PlatformException(code: 'unexpected_method');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));
    await tester.pumpWidget(MaterialApp(home: VersionDetailsPage(
      version: const GameVersion('1.21.1', 'release', ''),
      onInstalled: (id) => selected = id,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原版'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fabric').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.17.2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.16.14').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('下载游戏和 Fabric'));
    await tester.pumpAndSettle();
    expect(installed?.arguments, containsPair('loaderVersion', '0.16.14'));
    expect(selected, instance);
    await tester.tap(find.widgetWithText(FilledButton, '开始游戏'));
    await tester.pumpAndSettle();
    expect(launched?.arguments, containsPair('version', instance));
  }, skip: !fclBackend);

  testWidgets('incomplete instance can be archived after confirmation', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var archiveRequests = 0;
    messenger.setMockMethodCallHandler(fclChannel, (call) async {
      switch (call.method) {
        case 'modTarget':
          return {'game': '1.21.1'};
        case 'installed':
          return false;
        case 'archiveVersion':
          archiveRequests++;
          return 'cheems-instance-backups/1.21.1-example';
        default:
          throw PlatformException(code: 'unexpected_method');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));
    String? archived;
    await tester.pumpWidget(MaterialApp(home: VersionDetailsPage(
      version: const GameVersion('1.21.1', 'incomplete', ''),
      onArchived: (id) => archived = id,
    )));
    await tester.pumpAndSettle();
    expect(find.text('游戏文件已就绪，可以开始游戏。'), findsNothing);
    await tester.tap(find.byTooltip('移出本地实例并备份'));
    await tester.pumpAndSettle();
    expect(archiveRequests, 0);
    await tester.tap(find.text('移出并备份'));
    await tester.pumpAndSettle();
    expect(archived, '1.21.1');
    expect(archiveRequests, 1);
  }, skip: !fclBackend);

}
