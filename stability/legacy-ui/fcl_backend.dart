import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const fclBackend = false;
const fclChannel = MethodChannel('win.cheems/fcl');
const modLoaders = {
  'fabric': 'Fabric',
  'forge': 'Forge',
  'neoforge': 'NeoForge',
  'quilt': 'Quilt',
  'legacyfabric': 'Legacy Fabric',
  'liteloader': 'LiteLoader',
  'cleanroom': 'Cleanroom',
};
final cheemsNavigator = GlobalKey<NavigatorState>();
ValueChanged<String>? fclProgress;
final _installProgress = StreamController<Map<String, Object?>>.broadcast();
Stream<Map<String, Object?>> get fclInstallProgress => _installProgress.stream;

void listenToFcl() {
  fclChannel.setMethodCallHandler((call) async {
    if (call.method == 'progress') {
      final stage = call.arguments as String;
      fclProgress?.call(switch (stage) {
        'launch.state.version' => '读取版本配置',
        'launch.state.mods' => '检查模组',
        'launch.state.java' => '选择 Java',
        'launch.state.dependencies' => '补全游戏文件',
        'launch.state.logging_in' => '准备账号',
        'launch.state.waiting_launching' => '正在启动 Minecraft',
        _ => stage,
      });
    } else if (call.method == 'installProgress') {
      _installProgress.add(Map<String, Object?>.from(call.arguments as Map));
    } else if (call.method == 'choice') {
      final context = cheemsNavigator.currentContext;
      if (context == null) return 0;
      final arguments = Map<Object?, Object?>.from(call.arguments as Map);
      final buttons = (arguments['buttons'] as List).cast<String>();
      return await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => AlertDialog(
          content: SingleChildScrollView(child: Text(arguments['message'] as String)),
          actions: [
            for (var index = 0; index < buttons.length; index++)
              TextButton(onPressed: () => Navigator.pop(dialog, index), child: Text(buttons[index])),
          ],
        ),
      ) ?? 0;
    }
    return null;
  });
}
