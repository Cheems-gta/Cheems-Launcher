import 'verified_quilt.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'verified_legacy.dart';

bool newKnotTarget(String game,String loader) =>
    loader=='quilt' && quiltProfiles25.containsKey(game) ||
    loader=='ornithe' && ornitheAdditions.containsKey(game) ||
    loader=='legacyfabric' && legacyfabricAdditions.containsKey(game);

/// Only recipes whose exact upstream dependency set was verified at build time
/// can reach this fetch. Runtime data cannot introduce a new URL or entrypoint.
Future<void> checkKnotProfile(http.Client client, String game, String loader,
    String revision, Iterable<String> pinnedPaths) async {
  final quilt=loader=='quilt';
  final allowed=quilt ? quiltProfiles25[game]??const <String>[] : const ['0.16.14','0.18.4'];
  if (!newKnotTarget(game, loader) || !allowed.contains(revision)) {
    throw const FormatException('没有对应的映射配置');
  }
  final ornithe=loader=='ornithe';
  final uri = quilt
      ? Uri.https('meta.quiltmc.org','/v3/versions/loader/$game/$revision/profile/json')
      : ornithe
      ? Uri.https('meta.ornithemc.net','/v3/versions/gen1/fabric-loader/$game/$revision/profile/json')
      : Uri.https('meta.legacyfabric.net','/v2/versions/loader/$game/$revision/profile/json');
  final response=await client.send(http.Request('GET',uri)..followRedirects=false)
      .timeout(const Duration(seconds:15));
  final bytes=<int>[];
  await for (final part in response.stream.timeout(const Duration(seconds:15))) {
    if (response.statusCode!=200 || bytes.length+part.length>512*1024) {
      throw const FormatException('无法读取上游加载器配置');
    }
    bytes.addAll(part);
  }
  final profile=jsonDecode(utf8.decode(bytes));
  if (profile is! Map || profile['inheritsFrom']!=(ornithe?'$game-vanilla':game) ||
      profile['mainClass']!=(quilt?'org.quiltmc.loader.impl.launch.knot.KnotClient':'net.fabricmc.loader.impl.launch.knot.KnotClient') ||
      profile['libraries'] is! List) {
    throw const FormatException('游戏版本或启动入口不匹配');
  }
  final paths=pinnedPaths.toSet();
  if (quilt) {
    final args=profile['arguments'];
    if (args is! Map || jsonEncode(args['game'])!='[]' ||
        jsonEncode(args['jvm'])!=jsonEncode(['-XX:+UnlockDiagnosticVMOptions','-XX:-UseBASE64Intrinsics'])) {
      throw const FormatException('上游 JVM 参数与当前适配不匹配');
    }
  }
  if (paths.length!=(quilt?9:8)) throw const FormatException('本地依赖清单不完整');
  for (final item in profile['libraries'] as List) {
    final name=item is Map ? item['name'] : null;
    if (name is! String || !RegExp(r'^[A-Za-z0-9_.-]+:[A-Za-z0-9_.-]+:[A-Za-z0-9_.+\-]+$').hasMatch(name)) {
      throw const FormatException('依赖坐标不规范');
    }
    final fields=name.split(':');
    final artifact=fields[1], version=fields[2];
    if (!paths.remove('${fields[0].replaceAll(".", "/")}/$artifact/$version/$artifact-$version.jar')) {
      throw const FormatException('加载器依赖已变更');
    }
  }
  if (paths.isNotEmpty) throw const FormatException('上游依赖不完整');
}
