import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/historical_assets.dart';
import 'package:cheems_launcher/game_install.dart';

void main() {
  test('named resources remain private, repairable and inside the chosen instance', () async {
    final root = await Directory.systemTemp.createTemp('historical');
    addTearDown(() => root.delete(recursive:true));
    final target = Directory('${root.path}/instances/b1.7.3/resources');
    final hash = sha1.convert([1,2,3]).toString();
    final cache = File('${root.path}/assets/objects/${hash.substring(0,2)}/$hash');
    await cache.parent.create(recursive:true);
    await cache.writeAsBytes([1,2,3]);
    Future<void> prepare(String name) async {
      final bytes = utf8.encode(jsonEncode({'map_to_resources':true,'objects':{name:{'hash':hash,'size':3}}}));
      await File('${root.path}/index.json').writeAsBytes(bytes);
      await prepareHistoricalAssets(root, target, GameFile('index.json', Uri(), sha1.convert(bytes).toString(), bytes.length));
    }
    const name = 'sound3/random/wood click.ogg';
    await prepare(name);
    final copy = File('${target.path}/$name');
    await copy.writeAsBytes([2,2,2]);
    expect(await cache.readAsBytes(),[1,2,3]);
    await prepare(name);
    expect(await copy.readAsBytes(),[1,2,3]);
    await expectLater(prepare('../escape'),throwsFormatException);
    await Link('${target.path}/alias').create(root.path);
    await expectLater(prepare('alias/escape'),throwsFormatException);
    expect(await File('${root.path}/escape').exists(),isFalse);
  });
}
