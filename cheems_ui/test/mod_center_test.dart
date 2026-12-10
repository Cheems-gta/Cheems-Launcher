import 'package:cheems_launcher/mod_center.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Mod installation requires the exact game version and loader', () {
    final entry = {
      'game_versions': ['1.21', '1.21.1'],
      'loaders': ['fabric', 'quilt'],
    };
    expect(isCompatibleModVersion(entry, '1.21.1', 'fabric'), isTrue);
    expect(isCompatibleModVersion(entry, '1.21.1', 'forge'), isFalse);
    expect(isCompatibleModVersion(entry, '1.21.4', 'fabric'), isFalse);
    expect(isCompatibleModVersion(entry, '1.21.1', ''), isTrue);
  });
}
