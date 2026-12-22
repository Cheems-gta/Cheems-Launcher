// Run inside cheems_ui/test with version_details_test.dart's local fixture.
// Menu and world tests run separately against the signed APK on Android.
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/component_icon.dart';
import 'package:cheems_launcher/component_picker.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:cheems_launcher/install_components.dart';
import 'package:cheems_launcher/mod_loaders.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'version_details_test.dart' as page;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final game in allVersions) {
    testWidgets('${game.id} categories, revision and vanilla isolation', (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      if (game.id.contains(' ') && game.kind=='snapshot') {
        expect(loadersFor(game.id), contains('fabric'), reason:game.id);
      }
      await t.binding.setSurfaceSize(const Size(818, 372));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final id = game.id;
      final loaders = loadersFor(id);
      if (loaders.isEmpty) {
        await page.open(t,game);
        expect(find.text('下载游戏'),findsOneWidget);
        await page.tap(t,'Mod');
        expect(find.text('浏览 Mod'),findsOneWidget);
        await page.tap(t,'光影');
        expect(find.text('下载光影包'),findsOneWidget);
        for (final engine in ['Iris','Oculus','OptiFine']) {
          expect(find.widgetWithText(ComponentTile,engine),findsNothing);
        }
        expect(find.text('开始游戏'),runtimeGap(id)==null ? findsOneWidget : findsNothing);
      } else {
        // First visit, before selecting any platform, used to show one
        // copy of Iris per eligible loader. Verify the complete union.
        await page.open(t,game);
        final picker = t.widget<ComponentPicker>(find.byType(ComponentPicker));
        expect(picker.plan.loader, isEmpty);
        final expected = <String>{if (launchTargets(id).containsKey('optifine')) 'OptiFine'};
        for (final idLoader in loaders.keys) {
          final plan = picker.catalog.plan(id, idLoader);
          if (plan.engineFiles.isNotEmpty) expected.add(plan.engineName);
          if (plan.supportsOptiFine) expected.add('OptiFine');
        }
        await page.tap(t,'光影');
        for (final engine in ['Iris', 'Oculus', 'OptiFine']) {
          expect(find.widgetWithText(ComponentTile, engine),
              expected.contains(engine) ? findsOneWidget : findsNothing, reason: id);
        }
        expect(find.text('BSL'), findsNothing);
        expect(t.takeException(), isNull);
      }
      for (final loader in loaders.keys) {
        final build = loaderVersions(id, loader).last;
        await saveLoader(prefs,id,loader,revision:build);
        await page.open(t,game);
        expect(find.text('安装组件 · $id'), findsOneWidget);
        expect(find.text(loaderLabel(id,loader,build)), findsOneWidget);
        expect(find.widgetWithText(ComponentTile,modLoaders[loader]!),findsOneWidget);
        final plan = t.widget<ComponentPicker>(find.byType(ComponentPicker)).plan;
        expect(plan.game, id);
        expect(plan.loader,loader);
        await page.tap(t,'Mod');
        expect(find.text('前置 Mod'), findsOneWidget);
        expect(find.text('BSL'), findsNothing);
        if (loader == 'fabric' && game.kind=='release' && !compatibilityGames.contains(id)) expect(plan.mods, contains(fabricApi));
        for (final name in plan.mods) {
          expect(find.widgetWithText(ComponentTile,name),findsOneWidget);
        }
        if (plan.mods.isNotEmpty) expect(find.byType(ComponentIcon), findsWidgets);
        await page.tap(t,'光影');
        for (final engine in ['Iris','Oculus','OptiFine']) {
          expect(find.widgetWithText(ComponentTile,engine).evaluate().length,lessThanOrEqualTo(1));
        }
        if (plan.engineFiles.isNotEmpty) {
          expect(find.widgetWithText(ComponentTile,plan.engineName),findsOneWidget);
        }
        if (plan.supportsOptiFine) expect(find.widgetWithText(ComponentTile,'OptiFine'),findsOneWidget);
        expect(find.text('光影加载器'),findsNothing);
        expect(find.text('光影包'),findsOneWidget);
        for (final name in plan.mods) {
          expect(find.widgetWithText(ComponentTile,name),findsNothing);
        }
        if (plan.engineFiles.isEmpty) {
          if (game.kind=='release' && !compatibilityGames.contains(id)) expect(find.text('Iris'),findsOneWidget);
          if (game.kind=='snapshot') {
            expect(find.text('Iris'),findsNothing);
            expect(find.text('下载光影包'),findsOneWidget);
          }
          expect(find.text('BSL'),plan.packs.contains('BSL')?findsOneWidget:findsNothing);
        } else {
          expect(find.widgetWithText(ComponentTile,plan.engineName),findsOneWidget);
          for (final pack in plan.packs) {
            expect(find.widgetWithText(ComponentTile,pack),findsOneWidget);
          }
        }
        await saveLoader(prefs,id,'');
        await prefs.reload();
        expect(activeLoader(prefs,id),'');
        expect(activeRevision(prefs,id),'');
        await saveLoader(prefs,id,loaderChoice(prefs,id).loader);
        expect(activeLoader(prefs,id),loader);
        expect(activeRevision(prefs,id),build);
        expect(t.takeException(),isNull);
        debugPrint('Verified $id $loader $build · ${plan.mods.length} front mods · ${plan.engineFiles.isEmpty ? "manual" : plan.engineName}');
      }
    });
  }
}
