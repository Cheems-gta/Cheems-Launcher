import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'game_install.dart';
import 'catalog.dart';
import 'game_launch_plan.dart';

Future<Map<String,dynamic>> forgeProfile(String game, String loader, {String revision = ''}) async {
  if (revision.isNotEmpty && !loaderVersions(game,loader).contains(revision)) {
    throw const LaunchPlanFailure('加载器版本和游戏不匹配');
  }
  if (forgeLoaders[game]?[loader]==null) {
    throw const LaunchPlanFailure('此版本暂未适配 Forge 系列加载器');
  }
  final extra = revision.isEmpty || revision == loaderVersions(game,loader).first ? '' : '-$revision';
  final data = jsonDecode(await rootBundle.loadString('assets/forge/$game-$loader$extra.json')) as Map<String,dynamic>;
  if (data['game'] != game || data['loader'] != loader) throw const LaunchPlanFailure('加载器与游戏版本不符');
  return data;
}

// A private list of pinned URLs and hashes. No code or client patches are bundled.
Future<List<String>> prepareForge(String game, String loader, Directory root,
    http.Client client, void Function(String) progress, {String revision = ''}) async {
  final data = await forgeProfile(game,loader,revision:revision);
  final files = (data['files'] as Map<String,dynamic>).entries.toList();
  final base = '${await root.resolveSymbolicLinks()}/libraries';
  var next = 0, done = 0;
  bool failed = false;
  Future<void> worker() async {
    while (!failed && next < files.length) {
      final entry = files[next++];
      final info = entry.value as List;
      final target = File('$base/${safeInstallPath(entry.key)}');
      final uri = Uri.parse(info[0] as String);
      final size = info[1] as int;
      final hash = info[2] as String;
      if (uri.scheme != 'https' || uri.port != 443 || uri.userInfo.isNotEmpty ||
          !{...libraryHosts,'maven.neoforged.net','maven.minecraftforge.net'}.contains(uri.host) ||
          size <= 0 || size > 128*1024*1024 || ![40,64].contains(hash.length)) {
        throw const LaunchPlanFailure('无效的加载器组件');
      }
      Future<bool> verified(File file) async => await file.exists() && await file.length()==size &&
        (await (hash.length==64?sha256:sha1).bind(file.openRead()).first).toString()==hash;
      await target.parent.create(recursive:true);
      if (await target.parent.resolveSymbolicLinks()!=target.parent.path || await FileSystemEntity.isLink(target.path)) {
        throw const LaunchPlanFailure('加载器路径无效');
      }
      if (!await verified(target)) {
        final stage = await target.parent.createTemp('.forge-');
        final temp = File('${stage.path}/download');
        try {
          for (var attempt=0;attempt<3;attempt++) {
            final source = attempt==0 ? uri : Uri.https(
                attempt==1?'repo.maven.apache.org':'maven.neoforged.net',
                '/${attempt==1?"maven2":"releases"}/${entry.key}');
            try {
              final request = http.Request('GET',source)..followRedirects=false;
              request.headers['User-Agent']='Cheems-Launcher/31 (github.com/Cheems-gta/Cheems-Launcher)';
              final response=await client.send(request).timeout(const Duration(seconds:40));
              if(response.statusCode!=200){
                await response.stream.listen((_){ }).cancel();
                throw const FormatException();
              }
              int received=0;
              final sink=temp.openWrite();
              try {
                await sink.addStream(response.stream.timeout(const Duration(seconds:45)).map((chunk){
                  received+=chunk.length;
                  if(received>size) throw const FormatException();
                  return chunk;
                }));
              } finally { await sink.close(); }
              if(!await verified(temp)) throw const FormatException();
              await temp.rename(target.path);
              break;
            } catch (_) {
              if(attempt==2){
                failed=true;
                throw LaunchPlanFailure('组件下载或校验失败 · ${entry.key.split("/").last}');
              }
            }
          }
        } finally { await stage.delete(recursive:true); }
      }
      progress('准备 $loader · ${++done}/${files.length}');
    }
  }
  await Future.wait(List.generate(5,(_)=>worker()));
  return [for(final path in (data['classpath'] as List).cast<String>()) '$base/${safeInstallPath(path)}'];
}

// Forge locates its patched client through libraryDirectory. Do not expose
// Mojang's unpatched jar or a second version of a module on the classpath.
Future<List<String>> forgeClasspath(String game,String loader,List<String> vanilla, {String revision = ''}) async {
  final profile=await forgeProfile(game,loader,revision:revision);
  String key(String p)=>p.split('/').reversed.skip(2).toList().reversed.join('/');
  final replaced={for(final p in [...(profile['modules'] as List),...(profile['classpath'] as List)]) key(p as String)};
  return vanilla.where((p)=>p.contains('/libraries/') && !replaced.contains(key(p.split('/libraries/').last))).toList();
}
