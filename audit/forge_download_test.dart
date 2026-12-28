import 'dart:io';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:cheems_launcher/forge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class RealNetwork extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paired = {'1.19.2': '43.2.14', '1.19.4': '45.1.0', '1.20.1': '47.2.18', '1.20.4': '49.0.31', '1.21.1': '52.0.16', '1.21.11': '61.0.8', '1.21.3': '53.0.25', '1.21.4': '54.0.34'};
  for (final game in [...paired.keys,'1.7.10','1.8.9','1.14.2','1.14.3','1.14.4','1.15','1.15.1','1.15.2','1.16.1','1.16.2','1.16.3','1.16.4','1.17.1','1.18','1.18.1','1.13.2','1.16.5','1.18.2']) {
    for (final version in loaderVersions(game,'forge')) {
      if(paired.containsKey(game) && paired[game]!=version) continue;
    test('Verified Forge files and offline cache for $game $version', () async {
      final root = await Directory.systemTemp.createTemp('forge-check');
      final net = HttpOverrides.runWithHttpOverrides(() => http.Client(), RealNetwork());
      final offline = MockClient((_) => throw StateError('Unexpected network request'));
      addTearDown(() async {
        net.close();
        offline.close();
        await root.delete(recursive:true);
      });
      final files = await prepareLoader(game,'forge',root,net,(_){},revision:version);
      expect(files,isNotEmpty);
      expect(await prepareLoader(game,'forge',root,offline,(_){},revision:version),files);
      final profile = await forgeProfile(game,'forge',revision:version);
      print('Verified $game $version ${profile["files"].length} files and offline cache');
    },timeout:const Timeout(Duration(minutes:10)));
    }
  }
}
