import 'package:cheems_launcher/content_install.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

import 'package:cheems_launcher/featured_mods.dart';
import 'package:cheems_launcher/mod_center.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('MRPACK must match the exact game and supported revision', () {
    final deps={'minecraft':'1.21.1','fabric-loader':'0.16.14'};
    final index={'game':'minecraft','formatVersion':1,'files':[],'dependencies':deps};
    expect(packLoader(index,'1.21.1'),(loader:'fabric',revision:'0.16.14'));
    expect(()=>packLoader(index,'1.21.2'),throwsFormatException);
    deps['fabric-loader']='invalid';
    expect(()=>packLoader(index,'1.21.1'),throwsFormatException);
    expect(packPath('mods/library.jar'),'mods/library.jar');
    for(final file in ['mods/../unsafe.jar','config//x','saves/level.dat','mods/not-a-mod.zip','/config/key']) {
      expect(()=>packPath(file),throwsFormatException);
    }
  });

  test('worlds keep both copies in the selected instance', () async {
    final root=await Directory.systemTemp.createTemp('maps-');
    addTearDown(()=>root.delete(recursive:true));
    for(final suffix in ['',' (2)']) {
      final stage=await root.createTemp();
      await File('${stage.path}/level.dat').writeAsString('save$suffix');
      expect(await placeWorld(root,stage,'1.21.1','fabric','Map'),'Map$suffix');
    }
    final saves='${root.path}/instances/1.21.1-fabric/saves';
    expect(await File('$saves/Map/level.dat').readAsString(),'save');
    expect(await File('$saves/Map (2)/level.dat').readAsString(),'save (2)');
    expect(await Directory('${root.path}/instances/1.21.1').exists(),isFalse);
  });
  testWidgets('manage a disabled Mod and confirm just one removal', (t) async {
    const channel = MethodChannel('win.cheems/mod-library');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final removed = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments['game'],'1.21.11');
      if (call.method=='list') return ['fabric/a.jar','neoforge/b.jar'];
      if (call.method=='toggle') return 'fabric/a.jar.disabled';
      expect(call.method,'remove');
      removed.add(call.arguments['name'] as String);
      return true;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(ctx)=>
      TextButton(onPressed:()=>showInstalledMods(ctx,'1.21.11'),child:const Text('管理与卸载 Mod'))))));
    Future<void> press(String text) async {
      await t.tap(find.text(text).first);
      await t.pumpAndSettle();
    }
    await press('管理与卸载 Mod');
    await press('停用');
    expect(find.text('启用'),findsOneWidget);
    await press('卸载');
    await press('取消');
    expect(removed,isEmpty);
    await press('卸载');
    await t.tap(find.widgetWithText(FilledButton,'卸载'));
    await t.pumpAndSettle();
    expect(removed,['fabric/a.jar.disabled']);
    expect(find.text('neoforge/b.jar'),findsOneWidget);
    expect(find.text('fabric/a.jar'),findsNothing);
  });

  test('shader packs use an isolated instance and never overwrite conflicting data', () async {
    final root = await Directory.systemTemp.createTemp('shaders-');
    addTearDown(() => root.delete(recursive:true));
    final input = await File('${root.path}/preset.zip').writeAsBytes([80,75,3,4]);
    final output = File('${root.path}/instances/1.21.1-fabric/shaderpacks/preset.zip');
    await saveShaderPack(root,'1.21.1','fabric',input);
    await saveShaderPack(root,'1.21.1','fabric',input);
    expect(await output.readAsBytes(), [80,75,3,4]);
    await input.writeAsBytes([1]);
    await expectLater(saveShaderPack(root,'1.21.1','fabric',input), throwsFormatException);
    await expectLater(saveShaderPack(root,'../','fabric',input), throwsFormatException);
    await expectLater(saveShaderPack(root,'1.21.2','forge',input), throwsFormatException);
    for (final loader in ['forge','neoforge']) {
      await saveShaderPack(root,'1.21.1',loader,input);
      final pack=File('${root.path}/instances/1.21.1-$loader/shaderpacks/preset.zip');
      expect(await pack.readAsBytes(), [1]);
    }
    await saveShaderPack(root,'1.21.1','quilt',input);
    expect(await output.readAsBytes(), [80,75,3,4]);
  });
  testWidgets(
    'catalog loads the next page on scroll and switches project type',
    (tester) async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        final uri = request.url;
        requests.add(uri);
        if (uri.path != '/v2/search') return http.Response('[]', 200);
        final offset = int.parse(uri.queryParameters['offset']!);
        final facets = uri.queryParameters['facets']!;
        final type = facets.contains('project_type:shader')
            ? 'Shader'
            : 'Mod';
        final count = type == 'Mod' ? 31 : 1;
        final end = (offset + 30).clamp(0, count);
        return http.Response(
          jsonEncode({
            'total_hits': count,
            'hits': [
              for (var i = offset; i < end; i++)
                {
                  'project_id': '${type}_$i',
                  'slug': '${type}_$i',
                  'title': '$type $i',
                  'description': 'Description',
                },
            ],
          }),
          200,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ModCenter(
            gameVersion: '1.21.1',
            httpClient: client,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mod 0'), findsOneWidget);
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -2500),
        4200,
      );
      await tester.pumpAndSettle();
      expect(
        requests.where((uri) => uri.queryParameters['offset'] == '30'),
        hasLength(1),
      );
      await tester.tap(find.text('光影'));
      await tester.pumpAndSettle();
      expect(find.text('Shader 0'), findsOneWidget);
      expect(find.text('整合包'), findsOneWidget);
      expect(find.text('世界'), findsOneWidget);
      expect(find.text('游戏下载'), findsNothing);
      expect(CatalogSection.values, [CatalogSection.mods, CatalogSection.shaders, CatalogSection.packs, CatalogSection.worlds]);
      await tester.tap(find.text('世界'));
      await tester.pumpAndSettle();
      expect(find.text('Voidblock - Skyblock'),findsOneWidget);
      await tester.tap(find.text('整合包'));
      await tester.pumpAndSettle();
      expect(requests.last.queryParameters['facets'],contains('project_type:modpack'));
      await tester.tap(find.text('Mod'));
      await tester.pumpAndSettle();
      expect(find.text('Mod 0'), findsOneWidget);
    },
  );
  testWidgets('searching all bundled game IDs clears incompatible filters', (t) async {
    final requests=<Uri>[];
    final client=MockClient((request) async {
      requests.add(request.url);
      return http.Response('{"hits":[],"total_hits":0}',200);
    });
    await t.pumpWidget(MaterialApp(home:ModCenter(
      gameVersion:'1.21.1',initialLoader:'forge',httpClient:client)));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.tune));
    await t.pumpAndSettle();
    await t.tap(find.text('1.21.1').last);
    await t.pumpAndSettle();
    await t.enterText(find.descendant(of:find.byType(Dialog),matching:find.byType(TextField)),'24w14a');
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ListTile,'24w14a'));
    await t.pumpAndSettle();
    await t.tap(find.text('应用筛选'));
    await t.pumpAndSettle();
    final facets=requests.lastWhere((uri)=>uri.path=='/v2/search').queryParameters['facets'];
    expect(facets,contains('versions:24w14a'));
    expect(facets,isNot(contains('categories:forge')));
  });

  testWidgets(
    'search keeps Sodium visible on Forge and finds ProjectE on CurseForge',
    (tester) async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        if (request.url.path.endsWith('/version')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'sodium-release',
                'version_number': '0.6.13',
                'version_type': 'release',
                'game_versions': ['1.21.1'],
                'loaders': ['fabric', 'neoforge'],
                'files': [
                  {'filename': 'sodium.jar', 'primary': true},
                ],
              },
            ]),
            200,
          );
        }
        if (request.url.path == '/v2/search') {
          return http.Response('{"hits":[],"total_hits":0}', 200);
        }
        return http.Response('[]', 200);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ModCenter(
                      gameVersion: '1.21.1',
                      initialLoader: 'forge',
                      httpClient: client,
                    ),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '纳');
      await tester.tap(find.byTooltip('搜索'));
      await tester.pumpAndSettle();
      final searched = requests.lastWhere(
        (uri) => uri.queryParameters['query'] == 'Sodium',
      );
      expect(
        searched.queryParameters['facets'],
        isNot(contains('categories:forge')),
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/project_icons/sodium.webp',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('钠'));
      await tester.pumpAndSettle();
      expect(find.textContaining('无适用版本'), findsOneWidget);
      expect(find.textContaining('NeoForge'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '等价交换');
      await tester.tap(find.byTooltip('搜索'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('等价交换重制版'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/project_icons/projecte.png',
        ),
        findsOneWidget,
      );
      expect(find.text('Minecraft 1.21.1 · NeoForge'), findsOneWidget);
      expect(find.text('ProjectE-1.21.1-PE1.1.0.jar'), findsOneWidget);
      expect(find.text('浏览器下载'), findsNWidgets(3));
      expect(find.text('导入'), findsNWidgets(3));
      expect(find.text('查看 CurseForge 文件'), findsOneWidget);
    },
  );
  test('publisher artwork survives search results without icon metadata', () {
    expect(featuredIconAsset({'project_id': 'AANobbMI'}), sodiumProject['icon_asset']);
    expect(featuredIconAsset({'slug': 'sodium'}), sodiumProject['icon_asset']);
    expect(featuredIconAsset({'slug': 'projecte'}), projectE['icon_asset']);
    expect(featuredIconAsset({'curseforge': 'projecte'}), projectE['icon_asset']);
    expect(featuredIconAsset({'slug': 'sodium-extra'}), isNull);
    expect(featuredIconAsset({'slug': 'projecte-addon'}), isNull);
  });
  test('ProjectE download uses the official file and checks the selected filename', () {
    final file = projectEFiles.first;
    expect(
      file.downloadUri('projecte').toString(),
      'https://www.curseforge.com/minecraft/mc-mods/projecte/download/6611984',
    );
    expect(file.matches('ProjectE-1.21.1-PE1.1.0.jar'), isTrue);
    expect(file.matches('ProjectE-1.21.1-PE1.1.0 (1).jar'), isTrue);
    expect(file.matches('ProjectE-1.20.1-PE1.0.1.jar'), isFalse);
  });
}
