import 'dart:io';
import 'package:crypto/crypto.dart';
import 'catalog.dart';
import 'downloads.dart';
import 'game_install.dart';

class LocalGameStatus {
  final bool dataReady;
  final String message;
  final int verified, total;
  const LocalGameStatus(this.dataReady,this.message,{this.verified=0,this.total=0});
}

// Offline check of the version manifest and every file in the current Android data plan.
// No runtime/account is fabricated: this is a preflight, not a game process.
Future<LocalGameStatus> inspectLocalGame(GameVersion version, Directory root, {
  void Function(int,int)? onProgress,
}) async {
  try {
    final id=safeVersionId(version.id);
    final jsonFile=File('${root.path}/versions/$id/$id.json');
    if(!await jsonFile.exists()) {
      return const LocalGameStatus(false,'尚未完成游戏数据下载，请先下载。');
    }
    if(await jsonFile.length()>8*1024*1024) {
      return const LocalGameStatus(false,'版本配置异常，请重新下载。');
    }
    final metadata=await jsonFile.readAsBytes();
    if(version.sha1.isEmpty || sha1.convert(metadata).toString()!=version.sha1.toLowerCase()) {
      return const LocalGameStatus(false,'版本配置校验失败，请重新下载。');
    }
    final details=VersionDetails.parse(metadata,id);
    final plan=AndroidGamePlan.parse(metadata);
    Future<bool> valid(GameFile item) async {
      final file=File('${root.path}/${safeInstallPath(item.path)}');
      return await file.exists() && await file.length()==item.size &&
        (await sha1.bind(file.openRead()).first).toString()==item.hash;
    }
    if(!await valid(plan.index)) {
      return const LocalGameStatus(false,'资源索引缺失或损坏，请重新下载。');
    }
    final indexFile=File('${root.path}/${plan.index.path}');
    final assets=AndroidGamePlan.assetObjects(await indexFile.readAsBytes());
    final log=plan.logging;
    final items=[GameFile('versions/$id/$id.jar',details.client.url,details.client.hash,details.client.size),
      ...plan.libraries,if(log!=null) log,...assets];
    var checked=0;
    onProgress?.call(checked,items.length);
    for(final item in items) {
      if(!await valid(item)) return LocalGameStatus(false,'文件缺失或损坏：${item.path}',verified:checked,total:items.length);
      checked++;
      if(checked%32==0 || checked==items.length) onProgress?.call(checked,items.length);
    }
    return LocalGameStatus(true,'游戏数据已校验；仍缺 Android JVM、图形运行层及正版账号授权，无法启动。',verified:checked,total:items.length);
  } catch(e) {
    return LocalGameStatus(false,'启动检查失败：$e');
  }
}
