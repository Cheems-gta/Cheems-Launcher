import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'catalog.dart';

const _metadataHosts = {'piston-meta.mojang.com', 'launchermeta.mojang.com'};
const _clientHosts = {'piston-data.mojang.com', 'launcher.mojang.com'};
final _hashPattern = RegExp(r'^[a-fA-F0-9]{40}$');
Uri trustedUri(String url, Set<String> hosts) {
  final uri = Uri.parse(url);
  if (uri.scheme != 'https' || !hosts.contains(uri.host) ||
      uri.userInfo.isNotEmpty || (uri.hasPort && uri.port != 443)) {
    throw const FormatException('Invalid official download URL');
  }
  return uri;
}
String safeVersionId(String id) {
  // A handful of Mojang snapshot IDs contain spaces. Only allow pinned names.
  if (id.contains(' ') && byVersionId[id]?.kind=='snapshot') return id;
  if (!RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._+-]{0,127}$').hasMatch(id) ||
      id.endsWith('.') || id.contains('..')) {
    throw const FormatException('Unsupported version ID');
  }
  return id;
}
class ClientDownload {
  final Uri url;
  final String hash;
  final int size;
  const ClientDownload(this.url, this.hash, this.size);
  factory ClientDownload.fromJson(Map<String, dynamic> data) {
    final url = trustedUri(data['url'] as String, _clientHosts);
    final hash = data['sha1'] as String;
    final size = data['size'] as int;
    if (!_hashPattern.hasMatch(hash) || size <= 0 || size > 1024 * 1024 * 1024) {
      throw const FormatException('Invalid client integrity metadata');
    }
    return ClientDownload(url, hash.toLowerCase(), size);
  }
}
class VersionDetails {
  final String id, mainClass;
  final int? javaMajor;
  final ClientDownload client;
  final List<int>? metadata;
  const VersionDetails(this.id, this.mainClass, this.javaMajor, this.client, {this.metadata});
  factory VersionDetails.parse(List<int> bytes, String expectedId) {
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    if (json['id'] != expectedId) throw const FormatException('Version ID mismatch');
    final downloads = json['downloads'] as Map<String, dynamic>;
    final java = json['javaVersion'] as Map<String, dynamic>?;
    return VersionDetails(expectedId, json['mainClass'] as String, java?['majorVersion'] as int?,
      ClientDownload.fromJson(downloads['client'] as Map<String, dynamic>), metadata: List<int>.unmodifiable(bytes));
  }
}
class DownloadService {
  final http.Client httpClient;
  DownloadService(this.httpClient);
  Future<http.StreamedResponse> _get(Uri uri) async {
    final request = http.Request('GET', uri)..followRedirects = false;
    final result = await httpClient.send(request).timeout(const Duration(seconds: 30));
    if (result.statusCode != 200) {
      throw HttpException('HTTP ${result.statusCode}', uri: uri);
    }
    return result;
  }
  Future<VersionDetails> installedDetails(GameVersion version, Directory root) async {
    final id = safeVersionId(version.id);
    final file = File('${root.path}/versions/$id/$id.json');
    try {
      if (await file.length() <= 8 * 1024 * 1024) {
        final bytes = await file.readAsBytes();
        if (sha1.convert(bytes).toString() == version.sha1.toLowerCase()) {
          return VersionDetails.parse(bytes, id);
        }
      }
    } on FileSystemException {
      // Missing or unreadable metadata can be repaired by a fresh download.
    }
    return details(version);
  }

  Future<VersionDetails> details(GameVersion version) async {
    safeVersionId(version.id);
    if (!_hashPattern.hasMatch(version.sha1)) throw const FormatException('Missing metadata SHA-1');
    final response = await _get(trustedUri(version.url, _metadataHosts));
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
      if (bytes.length + chunk.length > 8 * 1024 * 1024) throw const FormatException('Metadata too large');
      bytes.addAll(chunk);
    }
    if (sha1.convert(bytes).toString() != version.sha1.toLowerCase()) {
      throw const FormatException('Metadata SHA-1 mismatch');
    }
    return VersionDetails.parse(bytes, version.id);
  }
  Future<bool> verified(File file, ClientDownload download) async {
    if (!await file.exists() || await file.length() != download.size) return false;
    return (await sha1.bind(file.openRead()).first).toString() == download.hash;
  }
  Future<File> downloadClient(VersionDetails details, Directory root,
      {void Function(int, int)? onProgress}) async {
    final id = safeVersionId(details.id);
    final folder = Directory('${root.path}/versions/$id');
    await folder.create(recursive: true);
    final finalFile = File('${folder.path}/$id.jar');
    if (await verified(finalFile, details.client)) {
      onProgress?.call(details.client.size, details.client.size);
      return finalFile;
    }
    final temporary = await folder.createTemp('.download-');
    final part = File('${temporary.path}/client.part');
    IOSink? sink;
    try {
      final response = await _get(trustedUri(details.client.url.toString(), _clientHosts));
      final output = part.openWrite();
      sink = output;
      var received = 0;
      var buffered = 0;
      await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
        received += chunk.length;
        if (received > details.client.size) throw const FormatException('Client size exceeds expected length');
        output.add(chunk);
        buffered += chunk.length;
        if (buffered >= 256 * 1024) { await output.flush(); buffered = 0; }
        onProgress?.call(received, details.client.size);
      }
      await output.flush();
      await output.close();
      sink = null;
      if (!await verified(part, details.client)) throw const FormatException('Client integrity check failed');
      if (await finalFile.exists()) await finalFile.delete();
      return await part.rename(finalFile.path);
    } finally {
      try { await sink?.close(); } finally { await temporary.delete(recursive: true); }
    }
  }
}
