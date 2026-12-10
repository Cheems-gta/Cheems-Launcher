import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/launcher_scenery.dart';

void main() {
  for (final theme in ['meadow', 'coast', 'sunrise']) {
    testWidgets('panoramic scenery and glass render: $theme', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          LauncherScenery(scenery: theme),
          const Align(alignment: Alignment.topRight, child: GlassPanel(
            child: Padding(padding: EdgeInsets.all(8), child: Text('Account')),
          )),
        ]),
      )));
      expect(find.text('Account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
