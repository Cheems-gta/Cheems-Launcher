import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Only the directory created for this one Android document may be cleaned up.
Future<File?> pickDocument() async {
  final path = await const MethodChannel('win.cheems/game').invokeMethod<String>('pickDocument');
  if (path == null) return null;
  final file = File(path);
  final root = await (await getApplicationSupportDirectory()).resolveSymbolicLinks();
  if (file.parent.parent.path != '$root/mod-cache' ||
      !file.parent.path.split('/').last.startsWith('.document-') ||
      await file.resolveSymbolicLinks() != path) {
    throw const FormatException('临时文件路径无效');
  }
  return file;
}
