import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cheems_launcher/launcher_scenery.dart';

void main() {
  test('missing album photos and invalid preferences safely fall back', () async {
    expect(sceneryId(null), 'meadow');
    expect(sceneryId('../../private'), 'meadow');
    SharedPreferences.setMockInitialValues({sceneryKey:'custom'});
    expect((await LauncherAppearance.load()).scenery, 'meadow');
  });
  for (final theme in ['meadow', 'coast', 'sunrise']) {
    test('restore $theme even when album directory is unavailable', () async {
      SharedPreferences.setMockInitialValues({sceneryKey:theme});
      expect((await LauncherAppearance.load()).scenery,theme);
    });
    testWidgets('panoramic scenery and glass render: $theme', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          LauncherScenery(scenery: theme),
          const Align(alignment: Alignment.topRight, child: GlassPanel(
            child: Padding(padding: EdgeInsets.all(8), child: Text('Account')),
          )),
        ]),
      )));
      final image = tester.widget<Image>(find.byKey(ValueKey(theme)));
      expect((image.image as AssetImage).assetName, 'assets/scenery/$theme.webp');
      expect(image.fit, BoxFit.cover);
      expect(find.text('Account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
