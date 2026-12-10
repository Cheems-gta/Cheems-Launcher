import 'package:flutter/services.dart';

const embeddedRuntime = bool.fromEnvironment('CHEEMS_EMBEDDED_RUNTIME');
class RuntimeProbe {
  static const channel=MethodChannel('win.cheems/runtime_probe');
  static Future<String> status() async =>
      await channel.invokeMethod<String>('status') ?? '未收到运行层状态';
  static Future<String> run() async =>
      await channel.invokeMethod<String>('runProbe') ?? '未收到运行层状态';
}
