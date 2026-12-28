import 'package:cheems_launcher/standalone_shader.dart';
import 'package:cheems_launcher/snapshot_fabric.dart';
import 'package:cheems_launcher/ornithe_pins.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/component_icon.dart';
import 'package:cheems_launcher/component_picker.dart';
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

  testWidgets('1.12.2 standalone OptiFine is separate from unverified Forge builds', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await page.open(t,byVersionId['1.12.2']!);
    await page.tap(t,'Forge');
    await page.tap(t,'14.23.5.2860 · 默认');
    await page.tap(t,'光影');
    expect(find.text('OptiFine'),findsNothing);
    await page.tap(t,'Mod 加载器');
    await page.tap(t,'原版');
    await page.tap(t,'光影');
    await page.tap(t,'OptiFine');
    expect(find.text('OptiFine_1.12.2_HD_U_G5.jar'),findsOneWidget);
    await page.tap(t,'取消');
    expect(find.text('BSL'),findsNothing);
    expect(find.text('Complementary Reimagined'),findsNothing);
    expect(t.takeException(),isNull);
  });

  testWidgets('1.13 separates Ornithe and standalone OptiFine without claiming Iris', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await page.open(t,byVersionId['1.13']!);
    await page.tap(t,'Ornithe');
    await page.tap(t,'0.16.14 · 默认');
    expect(find.text('前置 Mod'),findsNothing);
    expect(find.text('浏览 Mod'),findsNothing);
    await page.tap(t,'光影');
    expect(find.text('BSL'),findsNothing);
    expect(find.text('Iris'),findsNothing);
    expect(find.text('OptiFine'),findsNothing);
    await page.tap(t,'Mod 加载器');
    await page.tap(t,'原版');
    await page.tap(t,'光影');
    await page.tap(t,'OptiFine');
    expect(find.text('OptiFine_1.13_HD_U_E4.jar'),findsOneWidget);
    await page.tap(t,'取消');
    expect(find.text('下载光影包'),findsNothing);
    expect(t.takeException(),isNull);
  });

  testWidgets('release without a loader keeps two tabs and no invented engine', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await page.open(t,byVersionId['1.5.2']!);
    expect(find.text('前置 Mod'),findsNothing);
    expect(find.text('浏览 Mod'),findsNothing);
    await page.tap(t,'光影');
    expect(find.text('下载光影包'),findsNothing);
    expect(find.text('Iris'),findsNothing);
    expect(find.text('此版本暂未接入光影引擎'),findsOneWidget);
    expect(t.takeException(),isNull);
  });

  test('all later 1.21 releases expose compatible mod and shader recipes', () async {
    final data = await ComponentCatalog.read();
    for (var i=2; i<=11; i++) {
      final game = '1.21.$i';
      expect(loadersFor(game),contains('fabric'));
      final plan = data.plan(game,'fabric');
      expect(plan.mods,isNotEmpty,reason:game);
      expect(plan.engineFiles,isNotEmpty,reason:game);
      expect(plan.packs,isNotEmpty,reason:game);
    }
  });

  test('every revision in the picker resolves to its own actual loader', () async {
    var forgeCount = 0;
    for (final game in standaloneVersions) {
      for (final loader in loadersFor(game).keys) {
        final revisions = loaderVersions(game, loader);
        if (loader=='liteloader' || (const {'1.7.10','1.8.9','1.12.2'}.contains(game) && loader=='forge')) {
          expect(revisions,hasLength(1));
          final profile=await forgeProfile(game,loader,revision:revisions.single);
          expect(profile['classpath'],contains(predicate<String>((path)=>path.endsWith('.jar') && path.contains(revisions.single))));
          expect(profile['legacy'],isTrue);
          continue;
        }
        if(loader=='forge' && const {'1.14.2','1.14.3','1.14.4','1.15','1.15.1','1.15.2',
            '1.16.1','1.16.2','1.16.3','1.16.4'}.contains(game)) {
          expect(revisions,hasLength(1));
        } else {
          expect(revisions.length, greaterThan(1));
        }
        expect(revisions.toSet().length, revisions.length);
        for (final revision in revisions) {
          if (loaders.containsKey(loader) || loader=='legacyfabric' || loader=='ornithe') {
            final libs = await versionLibraries(game, loader, revision);
            final family=(loader=='legacyfabric'||loader=='ornithe')?'fabric':loader;
            expect(libs.any((f) => f.$1.endsWith('/$family-loader-$revision.jar')), isTrue);
            if (java25Games.contains(game)) {
              expect(libs.any((f)=>f.$1.contains('intermediary')),isFalse);
            } else {
              if(loader=='ornithe') {
                expect(loaderLibraryUri(libs.last.$1).toString(),
                  'https://maven.ornithemc.net/releases/net/ornithemc/calamus-intermediary/$game/calamus-intermediary-$game.jar');
              } else {
                expect(libs.last.$1, endsWith('/intermediary-$game.jar'));
              }
              if (loader == 'legacyfabric') {
                final uri = loaderLibraryUri(libs.last.$1);
                expect(uri.toString(), 'https://repo.legacyfabric.net/legacyfabric/'
                    'net/legacyfabric/intermediary/$game/intermediary-$game.jar');
                expect(loaderLibraryUri(libs.first.$1).host, 'maven.fabricmc.net');
              }
            }
          } else {
            final recipe = await forgeProfile(game, loader, revision:revision);
            expect(recipe['installer'], contains('$revision-installer.jar'));
            forgeCount++;
          }
        }
      }
    }
    expect(forgeCount,185);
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

  testWidgets('select non-default loader and engine at game download', (t) async {
    await t.binding.setSurfaceSize(const Size(780,360));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await page.open(t,runtimeVersion,installer:(_,loader,report) async {});
    await page.tap(t,'Fabric');
    expect(find.text('0.16.14 · 默认'),findsOneWidget);
    await page.tap(t,'0.20.1');
    expect(find.text('前置 Mod'),findsNothing);
    expect(find.text('BSL'),findsNothing);
    await page.tap(t,'光影');
    expect(find.text('Fabric API'),findsNothing);
    await t.ensureVisible(find.widgetWithText(ComponentTile, 'Iris'));
    await t.pumpAndSettle();
    expect(find.text('Iris').hitTestable(), findsOneWidget);
    await page.tap(t,'Iris');
    expect(find.text('前置 Mod'),findsNothing);
    expect(find.text('0.116.5+1.21.1'),findsNothing);
    await t.tap(find.textContaining('安装清单'));
    await t.pumpAndSettle();
    expect(find.textContaining('BSL_v'), findsNothing);
    expect(find.textContaining('iris-'), findsWidgets);
    expect(find.textContaining('fabric-api-'), findsNothing);
    await page.tap(t,'返回');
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

  testWidgets('Forge 1.21.1 separates mods and routes unsupported shaders explicitly', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await page.open(t,runtimeVersion,installer:(_,loader,report) async {});
    expect(find.byType(ComponentIcon),findsAtLeastNWidgets(5));
    expect(find.text('NeoForge').hitTestable(),findsOneWidget);
    await page.tap(t,'Forge');
    await page.tap(t,'52.1.20 · 默认');
    expect(find.text('Cloth Config'),findsNothing);
    await page.tap(t,'光影');
    expect(find.text('Cloth Config'),findsNothing);
    expect(find.text('BSL'),findsNothing);
    expect(find.text('仅下载 ZIP'),findsNothing);

    final zipOnly=t.widget<ComponentPicker>(find.byType(ComponentPicker)).plan;
    expect(zipOnly.pack,isNull);
    expect(zipOnly.engine,isFalse);
    expect(zipOnly.optiFine,isNull);
    await page.tap(t,'不添加光影');
    expect(find.text('OptiFine'),findsNothing);
    expect(find.textContaining('Forge 52.0.16'),findsOneWidget);

    expect(find.text('Iris'),findsNothing);


    expect(find.text('BSL'),findsNothing);
    await page.tap(t,'Mod 加载器');
    await page.tap(t,'Forge');
    await page.tap(t,'52.1.20 · 默认');
    expect(t.widget<ComponentPicker>(find.byType(ComponentPicker)).plan.jars,isEmpty);
    expect(t.takeException(),isNull);
  });

  testWidgets('vanilla never inherits a previous loader draft', (t) async {
    await t.binding.setSurfaceSize(const Size(568,320));
    addTearDown(() => t.binding.setSurfaceSize(null));
    String? result;
    await page.open(t,runtimeVersion,installer:(_,loader,report) async {result=loader;});
    await page.tap(t,'光影');
    await page.tap(t,'Iris');
    await page.tap(t,'Fabric');
    await page.tap(t,'0.16.14 · 默认');
    await page.tap(t,'确认切换');
    await page.tap(t,'Mod 加载器');
    await page.tap(t,'原版');
    await page.tap(t,'安装清单');
    expect(find.textContaining('BSL_v'),findsNothing);
    expect(find.text('组件与依赖'),findsNothing);
    await page.tap(t,'返回');
    await page.tap(t,'下载游戏');
    expect(result,'');
    expect(t.takeException(),isNull);
  });

  test('old and new game versions have pinned components and isolated instances', () async {
    final c=await ComponentCatalog.read();
    for(final id in ['1.16.5','1.17','1.17.1','1.18','1.18.1','1.18.2','26.1','26.1.1','26.1.2']) {
      final plan=c.plan(id,'fabric');
      final bundled = id == '1.17';
      expect(plan.engineFiles.length, bundled ? 1 : 2, reason: id);
      if (bundled) {
        expect(plan.engineFiles.map(componentFile), unorderedEquals([
          'iris-mc1.17-1.1.1.jar',
        ]));
        expect(c.plan(id, 'quilt').engineFiles, isEmpty);
      }
      expect(plan.packs,contains('BSL'));
      expect(plan.mods,contains('Fabric API'));
      plan.selectShader(true,null);
      expect(plan.jars.length, bundled ? 1 : 2, reason: id);
    }
    expect(c.plan('1.12.2','legacyfabric').mods,contains('Legacy Fabric API'));
    expect(java25Games,hasLength(78));
    for (final id in java25Games) {
      expect(loadersFor(id).keys, byVersionId[id]!.kind=='release' ? ['fabric','quilt'] : ['fabric']);
      expect(loaderLibraries(id,'fabric').any((f)=>f.$1.contains('intermediary')),isFalse);
      if (byVersionId[id]!.kind=='release') {
        final profile=c.plan(id,'fabric');
        expect(profile.engineFiles.map(componentFile),contains(startsWith('iris-')));
        expect(profile.engineFiles.map(componentFile),contains(startsWith('sodium-')));
        expect(profile.packs,contains('BSL'));
      }
    }
    expect(extraOrnithe,hasLength(319));
    expect(loadersFor('1.7.2').keys,['ornithe','legacyfabric']);
  });

  testWidgets('OptiFine offers the publisher page and local import without fetching a JAR', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await page.open(t,runtimeVersion);
    await page.tap(t,'Forge');
    await page.tap(t,'52.0.16');
    await page.tap(t,'光影');
    await page.tap(t,'OptiFine');
    expect(find.text('OptiFine_1.21.1_HD_U_J1.jar'),findsOneWidget);
    expect(find.descendant(of:find.byType(AlertDialog),matching:find.text('Forge 52.0.16')),findsOneWidget);
    await page.tap(t,'取消');
    expect(find.text('选择 JAR'),findsNothing);
    expect(t.takeException(),isNull);
  });

  testWidgets('landscape categories fit on one line with both grids aligned at top', (t) async {
    addTearDown(()=>t.binding.setSurfaceSize(null));
    for(final size in [const Size(1280,720),const Size(800,364)]) {
      await t.binding.setSurfaceSize(size);
      await page.open(t,byVersionId['1.18.2']!);
      final label=find.text('Mod 加载器');
      expect(t.widget<Text>(label).maxLines,1);
      final origin=t.getTopLeft(find.byType(ComponentPicker)).dy;
      for(final title in ['原版','不添加光影']) {
        if(title!='原版') await page.tap(t,'光影');
        final card=find.widgetWithText(ComponentTile,title);
        expect(t.getTopLeft(card).dy-origin,lessThan(24));
        expect(card.hitTestable(),findsOneWidget);
      }
      expect(t.takeException(),isNull);
    }
  });

  testWidgets('classic two tabs use two columns and exclude packs and install engines only', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await page.open(t,runtimeVersion,installer:(_,loader,report) async {});
    expect(find.byType(ChoiceChip),findsNothing);
    expect(find.text('Mod 加载器'),findsOneWidget);
    expect(find.text('光影加载器'),findsNothing);
    expect(find.text('Iris'),findsNothing);
    expect(t.getCenter(find.text('Mod 加载器')).dx,lessThan(t.getCenter(find.text('原版')).dx));
    expect(t.getTopLeft(find.widgetWithText(ComponentTile,'原版')).dy,
        t.getTopLeft(find.widgetWithText(ComponentTile,'Fabric')).dy);
    await page.tap(t,'光影');
    expect(find.text('BSL'),findsNothing);
    expect(find.text('Iris'),findsOneWidget);
    expect(find.text('OptiFine'),findsOneWidget);
    await page.tap(t,'Iris');
    await page.tap(t,'Fabric');
    await page.tap(t,'0.16.14 · 默认');
    await page.tap(t,'取消');
    expect(t.widget<ComponentPicker>(find.byType(ComponentPicker)).plan.loader,isEmpty);
    expect(find.text('NeOculus'),findsOneWidget);
    await page.tap(t,'Iris');
    await page.tap(t,'Fabric');
    await page.tap(t,'0.16.14 · 默认');
    await page.tap(t,'确认切换');
    expect(find.text('Iris'),findsOneWidget);
    expect(find.text('BSL'),findsNothing);
    expect(t.widget<ComponentPicker>(find.byType(ComponentPicker)).plan.engine,isTrue);
    await page.tap(t,'不添加光影');
    expect(t.widget<ComponentPicker>(find.byType(ComponentPicker)).plan.pending,isFalse);
    await page.tap(t,'Mod 加载器');
    expect(find.text('Fabric'),findsOneWidget);
    expect(find.text('前置 Mod'),findsNothing);
    expect(find.text('Fabric API'),findsNothing);
    expect(find.text('BSL'),findsNothing);
    expect(t.takeException(),isNull);
  });
  test('snapshot pins require exact matches across the catalogue', () async {
    final data = await ComponentCatalog.read();
    final pins = {...snapshotMappings.keys, ...snapshotUnobfuscated};
    expect(pins,hasLength(470));
    var count=0;
    for(final v in allVersions.where((v)=>v.kind!='release')) {
      final id=v.id;
      final matched=pins.contains(id)||java25Games.contains(id);
      expect(loadersFor(id).keys,[if(matched) 'fabric', if(extraOrnithe.containsKey(id)) 'ornithe'],reason:id);
      final plan=data.plan(id,'fabric');
      if (plan.options.containsKey(fabricApi)) {
        count++;
        expect(matched,isTrue,reason:id);
        for(final item in plan.options[fabricApi]!) {
          expect(item['project_id'],'P7dR8mSH');
          expect(item['file']['hashes']['sha512'],matches(RegExp(r'^[a-f0-9]{128}$')));
        }
      }
      if(!matched) continue;
      final files=loaderLibraries(id,'fabric');
      expect(files.any((f)=>f.$1.endsWith('fabric-loader-0.20.1.jar')),isTrue);
      expect(files.where((f)=>f.$1.contains('intermediary')).map((f)=>f.$1),
        java25Games.contains(id)?<String>[]:['net/fabricmc/intermediary/$id/intermediary-$id.jar']);
    }
    expect(count,351);
    expect(loadersFor('24w14fake'),isEmpty);
  });

  test('historical Fabric IDs use spaces on disk and a single URL encoding', () {
    final ids = snapshotMappings.keys.where((id)=>id.contains(' '));
    expect(ids,hasLength(12));
    expect(ids,containsAll(['3D Shareware v1.34','1.14 Pre-Release 5']));
    for(final id in ids) {
      expect(loadersFor(id),contains('fabric'));
      final path=loaderLibraries(id,'fabric').last.$1;
      expect(path,'net/fabricmc/intermediary/$id/intermediary-$id.jar');
      final url=loaderLibraryUri(path);
      expect(url.host,'maven.fabricmc.net');
      expect(url.pathSegments.join('/'),path);
      expect(url.toString(),contains('%20'));
      expect(url.toString(),isNot(contains('%2520')));
    }
    expect(loadersFor('3D Shareware v1.34/..'),isEmpty);
  });

  testWidgets('weekly and April builds hide resource links and exact API choices', (t) async {
    await t.binding.setSurfaceSize(const Size(800,364));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    for (final id in ['24w14a','24w14potato','b1.7.3']) {
      await page.open(t,byVersionId[id]!);
      final supported = id!='b1.7.3';
      if (supported) {
        await page.tap(t,'Fabric');
        await page.tap(t,'0.20.1 · 默认');
      }
      expect(find.text('前置 Mod'),findsNothing);
      expect(find.text('浏览 Mod'),findsNothing);
      expect(find.text(fabricApi),findsNothing);
      await page.tap(t,'光影');
      expect(find.text('下载光影包'),findsNothing);
      expect(find.text('Iris'),findsNothing);
      expect(t.takeException(),isNull);
    }
  });
  test('versioned shader files and required projects cannot leak across instances', () async {
    final catalog=await ComponentCatalog.read();
    expect(InstallTab.navigation.map((item)=>item.label),['Mod 加载器','光影']);
    for(final game in standaloneVersions) {
      final vanilla=catalog.plan(game,'');
      expect(vanilla.jars,isEmpty);
      expect(vanilla.engineFiles,isEmpty);
      for(final loader in loadersFor(game).keys) {
        final plan=catalog.plan(game,loader);
        expect(plan.pending,isFalse);
        expect(plan.jars,isEmpty);
        if(plan.engineFiles.isEmpty) {
          expect(()=>plan.selectShader(true,null),throwsFormatException);
        } else {
          plan.selectShader(true,null);
          expect(plan.jars,unorderedEquals(plan.engineFiles));
          expect(plan.jars.map(componentFile),isNot(contains(startsWith('fabric-api-'))));
          plan.selectShader(false,null);
          expect(plan.jars,isEmpty);
        }
        if(plan.neoFiles.isNotEmpty) {
          plan.chooseNeo();
          expect(plan.jars,unorderedEquals(plan.neoFiles));
          expect(plan.jars.map(componentFile),isNot(contains(startsWith('iris-'))));
        }
        for(final version in loaderVersions(game,loader)) {
          for(final file in plan.matchingFiles(version).entries) {
            expect(loader,'forge');
            expect(file.value,'Forge $version');
          }
        }
      }
    }
  });

  test('standalone shader engines never become Mod targets', () async {
    final c=await ComponentCatalog.read();
    final prefs=await SharedPreferences.getInstance();
    expect(shaderInstallers.length,25);
    for(final id in shaderInstallers.keys) {
      expect(launchTargets(id),contains('optifine'));
      expect(loadersFor(id),isNot(contains('optifine')));
      final engine=c.plan(id,'optifine');
      expect(engine.mods,isEmpty);
      expect(engine.supportsOptiFine,isTrue);
      expect(engine.packs,contains('BSL'));
      await saveLoader(prefs,id,'optifine');
      expect(activeLoader(prefs,id),'optifine');
      await saveLoader(prefs,id,'');
      expect(activeLoader(prefs,id),'');
    }
  });
}
