import 'dart:convert';

import 'package:cheems_launcher/fcl_backend.dart';
import 'package:cheems_launcher/featured_mods.dart';
import 'package:cheems_launcher/mod_center.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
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
            : facets.contains('project_type:modpack')
            ? 'Pack'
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
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        fclChannel,
        (call) async => call.method == 'modTarget'
            ? {'game': '1.21.1'}
            : {'names': <String, String>{}},
      );
      addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));

      await tester.pumpWidget(
        MaterialApp(
          home: ModCenter(
            gameVersion: '1.21.1',
            onInstalled: (_) {},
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
      await tester.tap(find.text('整合包'));
      await tester.pumpAndSettle();
      expect(find.text('Pack 0'), findsOneWidget);
    },
  );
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
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        fclChannel,
        (call) async => call.method == 'modTarget'
            ? {'game': '1.21.1', 'loader': 'forge'}
            : <String, dynamic>{},
      );
      addTearDown(() => messenger.setMockMethodCallHandler(fclChannel, null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ModCenter(
                      gameVersion: '1.21.1-forge',
                      onInstalled: (_) {},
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
    skip: !fclBackend,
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
