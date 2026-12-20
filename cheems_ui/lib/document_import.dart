import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Only the directory created for this one Android document may be cleaned up.
Future<File?> pickDocument() async {
  final path = await const MethodChannel('win.cheems/game').invokeMethod<String>('pickDocument');
  if (path == null) return null;
  return checkedDocument(path);
}

Future<File> checkedDocument(String path) async {
  final file = File(path);
  final root = await (await getApplicationSupportDirectory()).resolveSymbolicLinks();
  if (file.parent.parent.path != '$root/mod-cache' ||
      !file.parent.path.split('/').last.startsWith('.document-') ||
      await file.resolveSymbolicLinks() != path) {
    throw const FormatException('临时文件路径无效');
  }
  return file;
}

Future<List<File>> pickModDocuments() async {
  final paths = await const MethodChannel('win.cheems/game')
      .invokeListMethod<String>('pickModDocuments') ?? const <String>[];
  final files = <File>[];
  try {
    for (final path in paths) {
      files.add(await checkedDocument(path));
    }
    return files;
  } catch (_) {
    await discardDocuments(files);
    rethrow;
  }
}

Future<void> discardDocuments(Iterable<File> files) async {
  for (final file in files) {
    try {
      await file.parent.delete(recursive:true);
    } on FileSystemException {
      // The next import always uses a fresh, isolated directory.
    }
  }
}
