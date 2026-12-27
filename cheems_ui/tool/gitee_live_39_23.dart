// Run explicitly against the 39.23 public mirror. Do not install or execute the files.
import 'dart:io';
import 'package:cheems_launcher/app_update.dart';
import 'package:cheems_launcher/update_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Gitee-only 39.23 public manifest and complete signed APK', () async {
    final dir = await Directory.systemTemp.createTemp('cheems-gitee-');
    final http = HttpClient()..connectionTimeout = const Duration(seconds:12);
    addTearDown(() async {
      http.close(force:true);
      await dir.delete(recursive:true);
    });
    final mirror = GiteeUpdates(updateRepo,updateBranch);
    final entry = AndroidUpdate.parse(await readManifest(http,mirror),source:mirror);
    expect(entry.code,1427);
    expect(entry.version,'cheems.39.23');
    expect(entry.size,350346618);
    expect(entry.digest,'ad276f236c503a9e04b2fb61fd3309db0074b90a945dc1fc2d642ec24e7e4277');
    expect(entry.mirror, isNotNull);
    final apk = File('${dir.path}/update.apk');
    var requests = 0;
    final transport = ReleaseTransport(entry,http,(route) {
      if(route != 'Gitee') throw StateError('Fallback to direct service rejected in mirror test');
      print('Gitee transfer ${++requests}');
    });
    await entry.download(apk,transport.fetch,(_){});
    expect(await entry.valid(apk),isTrue);
    expect(requests,greaterThanOrEqualTo(5));
  },timeout:const Timeout(Duration(minutes:18)));
}
