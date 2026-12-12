import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'game_launch_plan.dart';

const fabricKey = 'cheems.1.21.1.fabric';
// https://meta.fabricmc.net/v2/versions/loader/1.21.1/0.16.14/profile/json
// The intermediary and loader SHA-256 files are from maven.fabricmc.net.
const fabricLibraries = <(String,int,String)>[
  ('org/ow2/asm/asm/9.8/asm-9.8.jar', 126113,
   '876eab6a83daecad5ca67eb9fcabb063c97b5aeb8cf1fca7a989ecde17522051'),
  ('org/ow2/asm/asm-analysis/9.8/asm-analysis-9.8.jar', 35151,
   'e640732fbcd3c6271925a504f125e38384688f4dfbbf92c8622dfcee0d09edb9'),
  ('org/ow2/asm/asm-commons/9.8/asm-commons-9.8.jar', 73498,
   '3301a1c1cb4c59fcc5292648dac1d7c5aed4c0f067dfbe88873b8cdfe77404f4'),
  ('org/ow2/asm/asm-tree/9.8/asm-tree-9.8.jar', 51934,
   '14b7880cb7c85eed101e2710432fc3ffb83275532a6a894dc4c4095d49ad59f1'),
  ('org/ow2/asm/asm-util/9.8/asm-util-9.8.jar', 94559,
   '8ba0460ecb28fd0e2980e5f3ef3433a513a457bc077f81a53bdc75b587a08d15'),
  ('net/fabricmc/sponge-mixin/0.15.5+mixin.0.8.7/sponge-mixin-0.15.5+mixin.0.8.7.jar', 1499194,
   '01dd2b778ed5283bce6b6b07d9690d86d956b17a7103efafad47073db1599584'),
  ('net/fabricmc/intermediary/1.21.1/intermediary-1.21.1.jar', 657725,
   '6059157dfb4a536ec151697004f74f6004b7d346b289c2f89849e0e585aa36fa'),
  ('net/fabricmc/fabric-loader/0.16.14/fabric-loader-0.16.14.jar', 1416842,
   '9ed7b7f4197153ad97d71b4b9cd9148989e8f0c600934b035ce45f3ef003efc0'),
];

Future<List<String>> prepareFabric(Directory root, http.Client client, void Function(String) progress) async {
  final classpath = <String>[];
  for (final (path, size, hash) in fabricLibraries) {
    progress('校验 Fabric ${classpath.length + 1}/${fabricLibraries.length}');
    final file = File('${root.path}/libraries/$path');
    Future<bool> verified(File f) async => await f.exists() && await f.length() == size &&
        (await sha256.bind(f.openRead()).first).toString() == hash;
    if (!await verified(file)) {
      await file.parent.create(recursive:true);
      final stage = await file.parent.createTemp('.fabric-');
      try {
        final request = http.Request('GET',Uri.https('maven.fabricmc.net','/$path'))..followRedirects=false;
        final response = await client.send(request).timeout(const Duration(seconds:30));
        final part = File('${stage.path}/library');
        final sink = part.openWrite();
        try {
          var bytes = 0;
          await for (final chunk in response.stream.timeout(const Duration(seconds:30))) {
            bytes += chunk.length;
            if (response.statusCode != 200 || bytes > size) throw const FormatException();
            sink.add(chunk);
          }
        } finally {
          await sink.close();
        }
        if (response.statusCode != 200 || !await verified(part)) throw const FormatException();
        await part.rename(file.path);
      } catch (_) {
        throw const LaunchPlanFailure('Fabric 组件下载或校验失败，请联网重试。原版实例不受影响。');
      } finally {
        await stage.delete(recursive:true);
      }
    }
    classpath.add(await file.resolveSymbolicLinks());
  }
  return classpath;
}
