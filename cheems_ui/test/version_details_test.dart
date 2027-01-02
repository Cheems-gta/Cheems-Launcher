import 'package:cheems_launcher/install_components.dart';
import 'dart:async';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/downloads.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:cheems_launcher/game_launch_plan.dart';
import 'package:cheems_launcher/mod_loaders.dart';
import 'package:cheems_launcher/start_game_button.dart';
import 'package:cheems_launcher/download_tasks.dart';
import 'package:cheems_launcher/version_details_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> open(WidgetTester t, GameVersion game, {InstallFiles? installer,
    bool installed = false}) async {
  // Large bundled manifests use Flutter's background UTF-8 decoder.
  final catalog = await t.runAsync(ComponentCatalog.read);
  expect(catalog, isNotNull);
  await t.pumpWidget(MaterialApp(home: VersionDetailsPage(
    componentCatalog: catalog,
    key: UniqueKey(), version: game, installed: installed, installFiles: installer,
    loadDetails: (v) async => VersionDetails(v.id, 'net.minecraft.client.main.Main',
        21, ClientDownload(Uri.https('piston-data.mojang.com', '/client.jar'), 'hash', 16384)),
  )));
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, String text) async {
  if (find.text(text).hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(find.text(text));
    await t.pumpAndSettle();
  }
  await t.tap(find.text(text));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('every game download offers precisely its pinned loader choices', (t) async {
    await t.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final game in cachedVersions) {
      await open(t, game);
      expect(find.text('下载游戏'), findsOneWidget);
      expect(find.textContaining('图形兼容测试'), findsNothing);
      expect(find.textContaining('主菜单可能出现黑块'),
          graphicsPreview.contains(game.id) ? findsOneWidget : findsNothing,
          reason: game.id);
      final available = loadersFor(game.id);
      if (available.isEmpty) {
        expect(find.text(runtimeGap(game.id)==null ? '原版 · 兼容测试' : '仅下载游戏文件'), findsOneWidget);
        expect(find.byType(StartGameButton),findsNothing);
        expect(find.byKey(const ValueKey('use-installed')),runtimeGap(game.id)==null ? findsOneWidget : findsNothing);
      } else {
        expect(find.text('原版'), findsOneWidget);
      }
      for (final loader in modLoaders.entries) {
        expect(find.text(loader.value),
            available.containsKey(loader.key) ? findsOneWidget : findsNothing,
            reason: '${game.id} / ${loader.key}');
      }
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('install locks choices, persists only on success and can switch back', (t) async {
    final prefs = await SharedPreferences.getInstance();
    final gate = Completer<void>();
    final requested = <String>[];
    await open(t, runtimeVersion, installer: (details, loader, progress) async {
      requested.add('${details.id}/$loader');
      await gate.future;
    });
    await tap(t, 'Fabric');
    await tap(t, '0.16.14 · 默认');
    expect(find.text('Fabric 0.16.14'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('use-installed'))).onPressed, isNull);
    await t.tap(find.text('下载游戏'));
    await t.pump();
    expect(find.text('Forge'), findsNothing);
    expect(find.text('下载中'), findsOneWidget);
    expect(activeLoader(prefs, '1.21.1'), '');
    gate.complete();
    await t.pumpAndSettle();
    expect(activeLoader(prefs, '1.21.1'), 'fabric');
    expect(activeLoader(prefs, '1.20.1'), '');
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('use-installed'))).onPressed, isNotNull);
    expect(DownloadTasks.items.value.first.stage,'已完成');
    await tap(t, '原版');
    await tap(t, '切换到原版');
    expect(requested, ['1.21.1/fabric', '1.21.1/']);
    expect(activeLoader(prefs, '1.21.1'), '');
  });

  testWidgets('restore previous loader and retry without replacing it on failure', (t) async {
    final prefs = await SharedPreferences.getInstance();
    await saveLoader(prefs, '1.21.1', 'quilt');
    var tries = 0;
    await open(t, runtimeVersion, installed: true, installer: (_, loader, report) async {
      expect(loader, 'neoforge');
      if (++tries == 1) throw const LaunchPlanFailure('组件校验失败');
    });
    expect(find.text('Quilt 0.28.1'), findsOneWidget);
    await tap(t, 'NeoForge');
    await tap(t, '21.1.172 · 默认');
    expect(activeLoader(prefs, '1.21.1'), 'quilt');
    await tap(t, '安装加载器');
    expect(find.text('组件校验失败'), findsOneWidget);
    expect(activeLoader(prefs, '1.21.1'), 'quilt');
    await tap(t, '安装加载器');
    expect(activeLoader(prefs, '1.21.1'), 'neoforge');
    await open(t, runtimeVersion, installed: true);
    expect(find.text('NeoForge 21.1.172'), findsOneWidget);
  });
}
