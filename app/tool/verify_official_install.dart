// Exercises the same installation and launch planning paths as the Android app.
import 'dart:io';

import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/downloads.dart';
import 'package:cheems_launcher/game_install.dart';
import 'package:cheems_launcher/game_launch_plan.dart';
import 'package:cheems_launcher/microsoft_auth.dart';
import 'package:http/http.dart' as http;

Future<void> main(List<String> args) async {
  final catalog = await fetchCatalog();
  final version = catalog.versions.singleWhere((v) => v.id == '1.21.1');
  final root = await Directory.systemTemp.createTemp('cheems-official-');
  final client = http.Client();
  try {
    final details = await DownloadService(client).details(version);
    var reported = -1;
    await GameInstaller(client).install(details, root, onProgress: (progress) {
      final bucket = ((progress.fraction ?? 0) * 10).floor();
      if (bucket > reported) {
        reported = bucket;
        stdout.writeln('Downloaded ${progress.bytes}/${progress.totalBytes} bytes');
      }
    });
    final plan = await prepareAndroidLaunchPlan(version, root);
    if (plan.portableClasspath.isEmpty ||
        !plan.portableClasspath.last.endsWith('/versions/1.21.1/1.21.1.jar') ||
        plan.portableClasspath.any((path) => path.contains('/org/lwjgl/')) ||
        plan.loggingConfig == null) {
      throw StateError('Official install produced an unexpected launch plan');
    }
    final fixture = OfflineGameProfile.restore('0123456789abcdef0123456789abcdef:TestPlayer')!;
    final offlineArgs = plan.argumentsForOffline(fixture);
    if (offlineArgs.contains('--demo') || !offlineArgs.contains('--disableMultiplayer') ||
        !offlineArgs.contains('--disableChat') || !offlineArgs.contains(fixture.profileId) ||
        offlineArgs.any((value) => value.contains(r'${'))) {
      throw StateError('Official metadata produced an invalid offline singleplayer launch plan');
    }
    if (args.isNotEmpty) {
      final destination = Directory(args.single);
      await destination.create();
      if (!await destination.list().isEmpty) throw StateError('Staging directory must be empty');
      for (var i = 0; i < plan.portableClasspath.length; i++) {
        final name = i == plan.portableClasspath.length - 1
            ? 'client.jar' : "lib-${i.toString().padLeft(4, '0')}.jar";
        await File(plan.portableClasspath[i]).copy('${destination.path}/$name');
      }
    }
    stdout.writeln('Verified ${version.id} metadata ${version.sha1}, '
        'asset index ${plan.assetIndex}, ${plan.portableClasspath.length} classpath entries');
  } finally {
    client.close();
    await root.delete(recursive: true);
  }
}
