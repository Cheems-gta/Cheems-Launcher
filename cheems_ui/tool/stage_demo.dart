import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/downloads.dart';
import 'package:cheems_launcher/game_install.dart';

Future<void> main(List<String> arguments) async {
  final root = await Directory(arguments[0]).create(recursive: true);
  final client = http.Client();
  try {
    final version = (await fetchCatalog()).versions.singleWhere((v) => v.id == arguments[1]);
    final details = await DownloadService(client).details(version);
    await GameInstaller(client).install(details, root, onProgress: (_) {});
    print('Verified official game files for ${version.id}');
  } finally {
    client.close();
  }
}
