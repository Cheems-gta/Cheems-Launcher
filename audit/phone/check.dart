// Disposable Android test entry point. Uses unmodified production networking,
// storage, hashing and retry logic. Never opens the Android installer.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'app_update.dart';
import 'update_routes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final message = ValueNotifier<String>('Checking Gitee');
  runApp(MaterialApp(home: Scaffold(body: Center(child:
    ValueListenableBuilder<String>(valueListenable: message,
      builder: (_, status, child) => Text(status))))));
  final client = HttpClient();
  final mirror = GiteeUpdates(updateRepo,updateBranch);
  try {
    final entry = AndroidUpdate.parse(await readManifest(client,mirror), source:mirror);
    if (entry.code != const int.fromEnvironment('EXPECTED_CODE') ||
        entry.digest != const String.fromEnvironment('EXPECTED_SHA') ||
        entry.mirror == null) throw StateError('unexpected Gitee manifest');
    final dir = await (await getTemporaryDirectory()).createTemp('mirror');
    final apk = File('${dir.path}/update.apk');
    var count = 0;
    final transport = ReleaseTransport(entry, client, (name) {
      if(name!='Gitee') throw StateError('direct fallback requested');
      print('CHEEMS_ROUTE Gitee request ${++count}');
    });
    await entry.download(apk, transport.fetch, (p) {
      message.value = 'Gitee · ${entry.version} · ${(100*p).floor()}%';
    });
    if(!await entry.valid(apk) || count<5) throw StateError('checksum or transfer count');
    message.value = 'Gitee · ${entry.version} · SHA-256 OK';
    print('CHEEMS_ROUTE PASS ${entry.code} ${entry.size} ${entry.digest}');
  } catch(e) {
    message.value = 'Verification failed';
    print('CHEEMS_ROUTE FAIL ${e.runtimeType} ${e is StateError ? e.message : ""}');
  } finally {
    client.close(force:true);
  }
}
