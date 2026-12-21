import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';

// Installers supplied locally by the user. No publisher binary is distributed.
const shaderInstallers = <String,(String,int,String)>{
  '1.16.5': ('OptiFine_1.16.5_HD_U_G8.jar', 6046996, '3c76bc90ed44bce567cee7c20eb2c4361926f23a86e5367d596f6e624d0b494f'),
  '1.16.4': ('OptiFine_1.16.4_HD_U_G7.jar', 5923611, '106df3f7e5d8a039ed51dded95115d316b040058881de19b7bb2e00fab6b7f18'),
  '1.16.3': ('OptiFine_1.16.3_HD_U_G5.jar', 5766201, 'f44557c3130ec32d26719bf6c9d8ee3d7b6d95af80d04869e645ed2ccfc9375e'),
  '1.16.2': ('OptiFine_1.16.2_HD_U_G5.jar', 5766895, 'a23369e9ee93b2e33b5850817605886d7952dfa2d1269dd5208b9f8931025bc5'),
  '1.16.1': ('OptiFine_1.16.1_HD_U_G2.jar', 5683973, 'bb38be37e2c7b26776a6fd6aede86f9dcdcfb00d4ebd74d7ec54a0dec6ee8bbf'),
  '1.15.2': ('OptiFine_1.15.2_HD_U_G6.jar', 5748075, '04afd60dfef413e4cd7d1b4248e7aca78126cae3bcb831353745030487371f83'),
  '1.14.4': ('OptiFine_1.14.4_HD_U_G5.jar', 5307919, '23eeb9bd03bac86e0043464b01f5fbdc89ac14a010913cab20e9d01e575389bb'),
  '1.14.3': ('OptiFine_1.14.3_HD_U_F2.jar', 2647367, '50e21bcff95d3c0645a23ddfdea4287e8f44a8bb5578292461dabd7a93d09e03'),
  '1.14.2': ('OptiFine_1.14.2_HD_U_F1.jar', 4420191, 'c81a76d7e00169aae51f14b48ddcee3310723175d37d43cab69652f4d1688518'),
  '1.13.2': ('OptiFine_1.13.2_HD_U_G5.jar', 2766461, 'b23510a2df1f3dd6d94e22eab7e7b16c5e53f242396cb41ebeeedab56f57bb71'),
  '1.13.1': ('OptiFine_1.13.1_HD_U_E4.jar', 2630962, '6395d60ff6839b4d51c34cfbdd039e9f087964a4d08218a7da28f2770738bd64'),
  '1.13': ('OptiFine_1.13_HD_U_E4.jar', 2628317, '83861f3922012a7019e44d610386fe379a3e79ddd5b9b1a4ca9fbe96aab51e75'),
  '1.12.1': ('OptiFine_1.12.1_HD_U_G5.jar', 2665293, 'f6c6eb92cd0814e82c42a19334ecc149ff39fa305b90140d16c2b86b6715c0ca'),
  '1.12': ('OptiFine_1.12_HD_U_G5.jar', 2664679, 'abdd900845376ab609b0048080b6ec97f2c298308337b23fe50f1ca335f88bea'),
  '1.11.2': ('OptiFine_1.11.2_HD_U_G5.jar', 2658083, 'd6c2d406d3397b92c34d41424597fd51e1fa58e03ccd8e9302607d3c24b98afe'),
  '1.11': ('OptiFine_1.11_HD_U_G5.jar', 2657258, '52b3495aabac5548ed528c002788e2e2377c96e7c6b681e241201cbab0b6efab'),
  '1.10.2': ('OptiFine_1.10.2_HD_U_I5.jar', 2642539, 'ee9458d0b08ea8ca020e8e56c513ca5c08477505df9fb2e8c66a225819ee0554'),
  '1.10': ('OptiFine_1.10_HD_U_I5.jar', 2644304, 'a0a3ac68d16738a7e158b0c3606ff467887f6420edc89592f4b5cf68a000a5cd'),
  '1.9.4': ('OptiFine_1.9.4_HD_U_I5.jar', 2640151, 'b7e3b121fd1397f359c544e5f8b1a759152113067ebf18997e1725c4401feb22'),
  '1.9.2': ('OptiFine_1.9.2_HD_U_E3.jar', 2096368, '37b367332eefc4c78daa1225b64a6bf659a8aaa9d5ea16b7e29a935234ecfead'),
  '1.9': ('OptiFine_1.9.0_HD_U_I5.jar', 2650939, '36b5a8d5836f2c5ac68a2da37a6f12830ae35882d5a84e8828e6a40a43dad1db'),
  '1.8.9': ('OptiFine_1.8.9_HD_U_M5.jar', 2585014, '2739760a70fca6ae5c7dc817bcc6283f18f55e38fa23778da7f387a6b724b2c4'),
  '1.8.8': ('OptiFine_1.8.8_HD_U_I7.jar', 2015763, '5e792a05d932a89353d5bc1be58a989c0d48b81477926a154d9c4fa157558a74'),
  '1.8': ('OptiFine_1.8.0_HD_U_I7.jar', 2031012, 'd3d9168f06ad10e033720348e41d6a56c874b5acdb321b0c90feb860e808e0c5'),
};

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
