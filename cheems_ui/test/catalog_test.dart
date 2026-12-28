import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:cheems_launcher/forge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cheems_launcher/main.dart' show VersionList;
import 'package:flutter/material.dart';
void main() {
  test('catalogue includes historical and special versions without invented loaders', () {
    expect(byVersionId.length, 936);
    expect(allVersions.where((v)=>groupOf(v)==ReleaseGroup.alpha),hasLength(35));
    expect(allVersions.where((v)=>groupOf(v)==ReleaseGroup.beta),hasLength(26));
    for (final id in aprilGames.keys) {
      expect(groupOf(byVersionId[id]!), ReleaseGroup.april);
    }
    expect(groupOf(byVersionId['24w14a']!), ReleaseGroup.weekly);
    for (final id in ['b1.7.3','a1.2.6','rd-132211']) {
      expect(loadersFor(id), isEmpty);
      expect(historicalGames,contains(id));
    }
    expect(lwjgl2Profiles,contains('1.12.2'));
  });
  testWidgets('direct search and switching categories reset stale filters', (t) async {
    await t.pumpWidget(MaterialApp(home:Scaffold(body:VersionList(
      versions:allVersions,installed:const <String>{},onlyLocal:false,
      onDetails:(_){},onPick:(_){},onToggle:(_){},
    ))));
    for (final id in ['24w14potato','b1.7.3','a1.2.6','3D Shareware v1.34']) {
      await t.enterText(find.byType(TextField),id);
      await t.pumpAndSettle();
      expect(find.widgetWithText(ListTile,id),findsOneWidget);
    }
    await t.tap(find.byTooltip('版本分类'));
    await t.pumpAndSettle();
    await t.tap(find.text('远古 Beta (26)'));
    await t.pumpAndSettle();
    expect(find.text('b1.8.1'), findsOneWidget);
    expect(t.takeException(),isNull);
  });
  test('pausing mods launches vanilla and restores the exact loader per game', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await saveLoader(prefs, '1.21.1', 'forge', revision: '52.1.19');
    await saveLoader(prefs, '1.20.1', 'quilt');
    await saveLoader(prefs, '1.21.1', '');
    await prefs.reload();
    expect(activeLoader(prefs, '1.21.1'), '');
    expect(activeRevision(prefs, '1.21.1'), '');
    expect(activeLoader(prefs, '1.20.1'), 'quilt');
    final choice = loaderChoice(prefs, '1.21.1');
    expect(choice, (loader: 'forge', revision: '52.1.19', enabled: false));
    await saveLoader(prefs, '1.21.1', choice.loader);
    expect(activeLoader(prefs, '1.21.1'), 'forge');
    expect(activeRevision(prefs, '1.21.1'), '52.1.19');
    await saveLoader(prefs, '1.21.1', '');
    await saveLoader(prefs, '1.21.1', 'fabric');
    expect(activeRevision(prefs, '1.21.1'), '');
  });

  test('missing or stale Mod selections never leak a revision into vanilla', () async {
    SharedPreferences.setMockInitialValues({
      'cheems.loader.1.21.1': 'off:forge@0.0.1',
      'cheems.loader.1.20.1': 'unknown@1.2.3',
    });
    final prefs = await SharedPreferences.getInstance();
    for (final id in ['1.21.1','1.20.1','1.19.2']) {
      expect(loaderChoice(prefs, id), (loader: '', revision: '', enabled: false));
    }
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  test('Forge profiles are scoped to the correct game and strip original client',()async{
    for(final game in ['1.19.2','1.20.1','1.21.1']){
      final loader=game=='1.21.1'?'neoforge':'forge';
      expect(loadersFor(game),contains(loader));
      final profile=await forgeProfile(game,loader);
      expect(profile['processors'],hasLength(5));
      final original='/root/versions/$game/$game.jar';
      final keep='/root/libraries/org/lwjgl/lwjgl/3.3.3/lwjgl-3.3.3.jar';
      final redundant='/root/libraries/org/ow2/asm/asm/9.4/asm-9.4.jar';
      expect(await forgeClasspath(game,loader,[original,keep,redundant]),[keep]);
    }
    expect(loadersFor('1.19.2'),isNot(contains('neoforge')));
    expect(loadersFor('1.20.5'),isNot(contains('forge')));
    var count=0;
    for(final game in standaloneVersions){
      for(final loader in (forgeLoaders[game]??{}).keys){
        final profile=await forgeProfile(game,loader);
        expect(profile['main'],isNotEmpty);
        expect(profile['processors'],isNotEmpty);
        expect(profile['files'],contains(profile['installer']));
        expect(profile['installer'],contains(forgeLoaders[game]![loader]!.split(' ').last));
        count++;
      }
    }
    expect(count,56);
  });

  test('Forge 1.17.1 pins each stable client and both official JarSplitter outputs', () async {
    const clients = {
      '37.1.1': 'd3e7c4584231f8c5d0cfc75a7ab0d65245be2d26b625776a81689644a91aa3c5',
      '37.1.0': 'd3e7c4584231f8c5d0cfc75a7ab0d65245be2d26b625776a81689644a91aa3c5',
      '37.0.127': '901785c7da87de481824fbc66d6a811689e2e641440afa250a951bce77c75e6b',
      '37.0.103': '9f378ade8a02eec4d35060877b6abc062b2151b59d8ff080496cb8901c0872b0',
    };
    expect(loaderVersions('1.17.1','forge'), orderedEquals(clients.keys));
    for (final entry in clients.entries) {
      final profile = await forgeProfile('1.17.1','forge',revision:entry.key);
      expect(profile['outputs'], [
        endsWith('-${entry.key}-client.jar'), endsWith('-extra.jar'), endsWith('-slim.jar'),
      ]);
      expect(profile['outputDigests'], [
        entry.value,
        '483cfeb6029f2d180f740af4ea7ecb3613182772',
        'b8de6b6dc0fc88232d974bdaaf085c56145277b1',
      ]);
    }
  });
  test('shader installers are pinned to real loader profiles', ()async{
    final recipes=jsonDecode(await rootBundle.loadString('assets/forge/shaders.json')) as Map;
    expect(recipes.length,86);
    for(final entry in recipes.entries){
      final parts=(entry.key as String).split('-');
      expect(loadersFor(parts.first),contains(parts.last));
      final files=entry.value as List;
      if (files.length==1) {
        expect(parts.first,'1.17');
        expect(files.single['file']['filename'],'iris-mc1.17-1.1.1.jar');
      } else {
        expect(files.length,greaterThanOrEqualTo(2));
      }
      for(final item in files){
        final file=item['file'];
        expect(Uri.parse(file['url']).host,'cdn.modrinth.com');
        expect(file['hashes']['sha512'],matches(RegExp(r'^[0-9a-f]{128}$')));
      }
    }
    for(final game in baselineVersions.map((v)=>v.id)){
      expect(recipes,contains('$game-fabric'));
    }
  });
  test('all advertised mappings have verified library pins', () {
    expect(standaloneVersions.length,936);
    expect(cachedVersions.map((v)=>v.id).toSet().length,105);
    expect(loadersFor('1.12.2').keys,['legacyfabric','forge','liteloader','ornithe']);
    expect(loadersFor('1.13.2').keys,['forge','legacyfabric','ornithe']);
    expect(loadersFor('1.14.3').keys,['fabric','forge','ornithe']);
    expect(loadersFor('1.18.2').keys,['fabric','quilt','forge']);
    expect(runtimeGap('1.0'),isNull);
    expect(runtimeGap('26.3'),isNull);
    expect(runtimeGap('26.1'),isNull);
    for (final v in cachedVersions) {
      expect(v.url,contains(v.sha1));
      for (final loader in loaders.keys.where(loadersFor(v.id).containsKey)) {
        final libs = loaderLibraries(v.id,loader);
        if (java25Games.contains(v.id)) {
          expect(libs.length,loader=='quilt'?9:7);
          expect(libs.last.$1,endsWith('/$loader-loader-${loaderVersions(v.id,loader).first}.jar'));
        } else {
          expect(libs.length,loader == 'fabric' ? 8 : 11);
          expect(libs.last.$1,endsWith('/intermediary-${v.id}.jar'));
        }
        for (final file in libs) {
          expect(file.$2,greaterThan(0));
          expect(file.$3,matches(RegExp(r'^[a-f0-9]{64}$')));
        }
      }
    }
    expect(() => loaderLibraries('1.12.2','forge'),throwsA(anything));
  });
  test('sort all game versions newest first without demoting preview graphics', () {
    final list = displayedReleases(cachedVersions, '');
    expect(list.first.id,'26.4.1');
    expect(list.length,105);
    final ids = list.map((v) => v.id).toList();
    expect(ids.sublist(ids.indexOf('1.21.11'), ids.indexOf('1.21.1')+1),
        [for(int i=11;i>=1;i--) '1.21.$i']);
    expect(displayedReleases(allVersions, '1.21.1').first.id,'1.21.1');
    expect(displayedReleases(allVersions, '1.21.').where((v)=>v.kind=='release').first.id,'1.21.11');
    expect(displayedReleases(cachedVersions,'1.21.8').single.id,'1.21.8');
  });
  test('loader preference is per game and opt-in', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    await saveLoader(p,'1.20.1','quilt');
    await saveLoader(p,'1.21.1','fabric');
    expect(activeLoader(p,'1.21.1'),'fabric');
    expect(activeLoader(p,'1.20.1'),'quilt');
    expect(activeLoader(p,'1.19.2'),'');
    await saveLoader(p,'1.20.1','');
    expect(activeLoader(p,'1.20.1'),'');
  });
  testWidgets('downloads expose older releases offline', (t) async {
    await t.pumpWidget(MaterialApp(home:Scaffold(body:VersionList(
      versions:cachedVersions,installed:const <String>{},onlyLocal:false,
      onDetails:(_){},onPick:(_){},onToggle:(_){},
    ))));
    expect(find.text('游戏下载 (105)'),findsOneWidget);
    expect(find.widgetWithText(ListTile,'26.4.1'),findsOneWidget);
    expect(find.textContaining('仅下载'), findsNothing);
    expect(find.textContaining('Fabric'),findsWidgets);
    await t.enterText(find.byType(TextField),'1.20.1');
    await t.pumpAndSettle();
    expect(find.widgetWithText(ListTile,'1.20.1'),findsOneWidget);
    expect(find.byTooltip('下载版本'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
  testWidgets('1.21.6 through 1.21.11 use normal release and installed rows', (t) async {
    final ids = {for (var patch = 6; patch <= 11; patch++) '1.21.$patch'};
    for (final local in [false, true]) {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: VersionList(
        key: ValueKey(local), versions: cachedVersions,
        installed: local ? ids : const <String>{}, onlyLocal: local,
        onDetails: (_) {}, onPick: (_) {}, onToggle: (_) {},
      ))));
      for (final id in ids) {
        await t.enterText(find.byType(TextField), id);
        await t.pumpAndSettle();
        final row = find.widgetWithText(ListTile, id);
        expect(row, findsOneWidget);
        final tile = t.widget<ListTile>(row);
        expect((tile.leading as Icon).icon,
            local ? Icons.check_circle_outline : Icons.inventory_2_outlined);
        expect((tile.subtitle as Text).data,
            '${local ? "已安装" : "正式版"} · 原版 / Fabric / Quilt / Forge / NeoForge',
            reason: id);
        expect(find.byTooltip(local ? '管理版本' : '下载版本'), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    }
  });
  test('parses official-shaped catalog and filters versions', () {
    final catalog = Catalog.parse('{"latest":{"release":"1.21","snapshot":"24w01a"},"versions":[{"id":"1.21","type":"release","releaseTime":"2024-01-01"},{"id":"24w01a","type":"snapshot","releaseTime":"2024-01-02"}]}');
    expect(catalog.release, '1.21');
    expect(catalog.search('', true).length, 1);
    expect(catalog.search('24W', false).single.id, '24w01a');
    expect(() => Catalog.parse('{}'), throwsA(anything));
  });
}
