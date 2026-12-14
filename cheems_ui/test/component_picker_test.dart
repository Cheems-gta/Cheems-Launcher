import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:cheems_launcher/forge.dart';
import 'package:cheems_launcher/install_components.dart';
import 'package:cheems_launcher/game_launch_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'version_details_test.dart' as page;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every revision in the picker resolves to its own actual loader', () async {
    var forgeCount = 0;
    for (final game in standaloneVersions) {
      for (final loader in loadersFor(game).keys) {
        final revisions = loaderVersions(game, loader);
        expect(revisions.length, greaterThan(1));
        expect(revisions.toSet().length, revisions.length);
        for (final revision in revisions) {
          if (loaders.containsKey(loader)) {
            final libs = await versionLibraries(game, loader, revision);
            expect(libs.any((f) => f.$1.endsWith('/$loader-loader-$revision.jar')), isTrue);
            expect(libs.last.$1, endsWith('/intermediary-$game.jar'));
          } else {
            final recipe = await forgeProfile(game, loader, revision:revision);
            expect(recipe['installer'], contains('$revision-installer.jar'));
            forgeCount++;
          }
        }
      }
    }
    expect(forgeCount,156);
    expect(forgeProfile('1.21.1','forge', revision:'21.1.268'),
        throwsA(isA<LaunchPlanFailure>()));
  });

  test('API, dependencies and shader packs are scoped to a compatible instance', () async {
    final catalog = await ComponentCatalog.read();
    final plan = catalog.plan('1.21.1','fabric');
    expect(plan.pending,isFalse);
    plan.choose('Architectury API',plan.options['Architectury API']!.first);
    expect(plan.jars, hasLength(2));
    plan.engine = true;
    plan.pack = 'BSL';
    expect(plan.jars.map(componentFile).where((s)=>s.startsWith('fabric-api-')),hasLength(1));
    expect(plan.jars.map(componentFile).any((s)=>s.startsWith('iris-')),isTrue);
    expect(plan.packs,contains('BSL'));
    final quilt = catalog.plan('1.20.1','quilt');
    quilt.choose(fabricApi,quilt.options[fabricApi]!.first);
    quilt.choose(quiltApi,quilt.options[quiltApi]!.first);
    expect(quilt.selected.keys,[quiltApi]);
    expect(catalog.plan('1.20.1','forge').engineName,'Oculus');
    expect(catalog.plan('1.21.1','forge').engineFiles,isEmpty);
    expect(catalog.plan('1.21.1','').jars,isEmpty);
  });

  testWidgets('select non-default loader, API and pack at game download', (t) async {
    await t.binding.setSurfaceSize(const Size(780,360));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await page.open(t,runtimeVersion,installer:(_,loader,report) async {});
    await page.tap(t,'Fabric');
    await page.tap(t,'0.16.14 · 默认');
    await page.tap(t,'0.20.1');
    await page.tap(t,'Fabric API');
    await page.tap(t,'0.116.5+1.21.1');
    await t.ensureVisible(find.widgetWithText(ChoiceChip, 'BSL'));
    await t.pumpAndSettle();
    expect(find.text('BSL').hitTestable(), findsOneWidget);
    await page.tap(t,'BSL');
    expect(find.textContaining('BSL_v'), findsOneWidget);
    await page.tap(t,'下载游戏');
    final prefs = await SharedPreferences.getInstance();
    expect(activeLoader(prefs,'1.21.1'),'fabric');
    expect(activeRevision(prefs,'1.21.1'),'0.20.1');
    await page.open(t,runtimeVersion,installed:true);
    expect(find.text('Fabric 0.20.1'),findsOneWidget);
    await page.tap(t,'原版');
    expect(find.text('前置 Mod'),findsNothing);
    expect(find.text('BSL'),findsNothing);
    expect(t.takeException(),isNull);
  });
}
