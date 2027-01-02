import 'dart:io';
import 'package:cheems_launcher/console_home.dart';
import 'package:cheems_launcher/download_tasks.dart';
import 'package:cheems_launcher/main.dart';
import 'package:cheems_launcher/start_game_button.dart';
import 'package:cheems_launcher/version_storage.dart';
import 'package:cheems_launcher/launcher_scenery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Directory? root;
  bool running = false;
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const game = MethodChannel('win.cheems/game');
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  setUp(() async {
    running = false;
    DownloadTasks.items.value = const [];
    root = await Directory.systemTemp.createTemp('console-home-');
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(paths, (call) async => root!.path);
    messenger.setMockMethodCallHandler(game, (call) async => call.method == 'gameRunning' ? running : null);
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(paths, null);
    messenger.setMockMethodCallHandler(game, null);
    await root!.delete(recursive: true);
  });

  Future<void> open(WidgetTester t, {Size size = const Size(844, 390)}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(home: LauncherHome()));
    for (int i = 0; i < 15 && find.text('正在读取本地版本').evaluate().isNotEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('正在读取本地版本'), findsNothing);
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> installFixture(WidgetTester t, String id) async {
    await t.runAsync(() async {
      final location = Directory('${root!.path}/versions/$id');
      await location.create(recursive: true);
      for (final ext in ['jar', 'json']) {
        await File('${location.path}/$id.$ext').writeAsString('inventory fixture only');
      }
    });
  }

  testWidgets('first run does not select a version and no placeholder account is created', (t) async {
    await open(t);
    expect(find.text('未选择版本'), findsOneWidget);
    expect(find.text('尚未安装游戏'), findsOneWidget);
    expect(t.widget<StartGameButton>(find.byType(StartGameButton)).version, isNull);
    expect(find.text('本地 Mod'), findsNothing);
    await tap(t, find.byTooltip('玩家账号'));
    expect(find.text('离线登录'), findsOneWidget);
    expect(find.text('微软设备码登录'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, find.text('基岩版'));
    expect(find.textContaining('暂不支持安装'), findsOneWidget);
    await tap(t, find.text('关闭'));
    await tap(t, find.text('联机'));
    expect(find.textContaining('尚未接入'), findsOneWidget);
    await tap(t, find.byTooltip('全局设置'));
    expect(find.text('全局设置'), findsOneWidget);
    await tap(t, find.text('主页'));
    await tap(t, find.text('切换版本'));
    expect(find.textContaining('游戏下载 ('), findsOneWidget);
  });

  testWidgets('real inventory picker persists the game and updates the only start button', (t) async {
    await installFixture(t, '1.21.1');
    await installFixture(t, '1.20.1');
    SharedPreferences.setMockInitialValues({'cheems.loader.1.21.1': 'fabric@0.16.14'});
    await open(t);
    expect(find.text('请选择已安装的版本'), findsOneWidget);
    await tap(t, find.text('我的游戏'));
    expect(find.byType(StartGameButton), findsNothing);
    await tap(t, find.text('1.21.1'));
    expect(find.text('1.21.1 · Fabric 0.16.14'), findsOneWidget);
    expect(t.widget<StartGameButton>(find.byType(StartGameButton)).version?.id, '1.21.1');
    expect((await SharedPreferences.getInstance()).getString(homeVersionKey), '1.21.1');
    await tap(t, find.text('实例设置'));
    expect(find.text('切换加载器'), findsOneWidget);
    await tap(t, find.text('资源中心'));
    expect(find.text('模组'), findsOneWidget);
    expect(find.text('Minecraft 1.21.1'), findsOneWidget);
    await tap(t, find.text('我的游戏'));
    await tap(t, find.text('1.20.1'));
    expect(find.text('1.20.1 · 原版'), findsOneWidget);
  });

  testWidgets('a host process blocks duplicate launch, journal shows actual progress', (t) async {
    running = true;
    await installFixture(t, '1.21.1');
    SharedPreferences.setMockInitialValues({homeVersionKey: '1.21.1'});
    await open(t);
    expect(find.text('游戏进程运行中'), findsOneWidget);
    expect(t.widget<StartGameButton>(find.byType(StartGameButton)).version, isNull);
    final task = DownloadTasks.begin('测试下载');
    task.report('校验文件', .4);
    await tap(t, find.byTooltip('下载任务'));
    expect(find.text('40%'), findsOneWidget);
    task.finish(success: false);
    await t.pumpAndSettle();
    expect(find.text('未完成'), findsOneWidget);
  });

  for (final size in [
    const Size(480, 270),
    const Size(640, 320),
    const Size(800, 360),
    const Size(932, 430),
    const Size(1248, 568),
    const Size(1280, 800)
  ]) {
    testWidgets('landscape navigation and four targets $size', (t) async {
      await open(t, size: size);
      for (final title in [
        'CHEEMS',
        '主页',
        '我的游戏',
        '资源中心',
        '联机',
        'Minecraft',
        '启动游戏',
        '切换版本',
        '皮肤',
        '基岩版',
        '控制布局',
        '实例设置'
      ]) {
        final rect = t.getRect(find.text(title));
        expect(rect.left, greaterThanOrEqualTo(0), reason: title);
        expect(rect.right, lessThanOrEqualTo(size.width + .1), reason: title);
        expect(rect.bottom, lessThanOrEqualTo(size.height + .1), reason: title);
      }
      expect(find.byType(ConsoleHero), findsOneWidget);
      await tap(t, find.text('我的游戏'));
      await tap(t, find.text('主页'));
    });
  }
  test('preserve a chosen scene and use the dark ridge only by default', () async {
    expect((await LauncherAppearance.load()).scenery, 'ridge');
    SharedPreferences.setMockInitialValues({sceneryKey: 'coast'});
    expect((await LauncherAppearance.load()).scenery, 'coast');
  });
}
