import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'shader_pins.dart';

export 'shader_pins.dart';

Future<void> verifyShaderInstaller(Directory root,String game,{XFile? input}) async {
  final spec=shaderInstallers[game];
  if(spec==null) throw const FormatException('此版本没有独立光影配置');
  final base=await root.resolveSymbolicLinks();
  final folder=Directory('$base/instances/$game-optifine/cheems-shaders');
  await folder.create(recursive:true);
  if(await folder.resolveSymbolicLinks()!=folder.path) throw const FormatException('光影引擎路径无效');
  final target=File('${folder.path}/installer.jar');
  Future<bool> verified(File file) async =>
    await FileSystemEntity.type(file.path,followLinks:false)==FileSystemEntityType.file &&
    await file.length()==spec.$2 && (await sha256.bind(file.openRead()).first).toString()==spec.$3;
  if(input==null) {
    if(!await verified(target)) throw FormatException('请在「版本 → 光影」导入官网文件 ${spec.$1}');
    return;
  }
  if(await input.length()!=spec.$2) throw FormatException('需要官网文件 ${spec.$1}');
  final temp=await folder.createTemp('.import-');
  try {
    final file=File('${temp.path}/installer.jar');
    await input.saveTo(file.path);
    if(!await verified(file)) throw FormatException('校验失败，请选择官网文件 ${spec.$1}');
    await file.rename(target.path);
  } finally {
    await temp.delete(recursive:true);
  }
}
