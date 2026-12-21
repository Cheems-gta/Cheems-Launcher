import 'dart:async';
import 'series26.dart';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'downloads.dart';
import 'catalog.dart' show compatibilityGames, legacyWindowGames, byVersionId;
import 'compatibility_libraries.dart';

const metadataHosts = {'piston-meta.mojang.com', 'launchermeta.mojang.com'};
const libraryHosts = {'libraries.minecraft.net', 'piston-data.mojang.com', 'launcher.mojang.com'};
const assetHosts = {'resources.download.minecraft.net'};
final _sha = RegExp(r'^[a-fA-F0-9]{40}$');

bool _validComponent(String part) {
  if (RegExp(r'^[A-Za-z0-9._+@-]+$').hasMatch(part)) return true;
  final id = part.replaceFirst(RegExp(r'[.](jar|json)$'),'');
  return id.contains(' ') && byVersionId[id]?.kind=='snapshot';
}
String safeInstallPath(String path) {
  final components = path.split('/');
  if (path.length > 1024 || components.any((p) => p.isEmpty || p == '.' ||
      p == '..' || p.endsWith('.') || !_validComponent(p))) {
    throw const FormatException('Invalid installation path');
  }
  return path;
}

class GameFile {
  final String path, hash;
  final Uri uri;
  final int size;
  GameFile(this.path, this.uri, this.hash, this.size) {
    safeInstallPath(path);
    if (!_sha.hasMatch(hash) || size < 0 || size > 1024 * 1024 * 1024) {
      throw const FormatException('Invalid file integrity metadata');
    }
  }
  factory GameFile.parse(String path, Map<String,dynamic> json, Set<String> hosts) =>
    GameFile(path, trustedUri(json['url'] as String, hosts),
      (json['sha1'] as String).toLowerCase(), json['size'] as int);
}

class AndroidGamePlan {
  final List<GameFile> libraries;
  final GameFile index;
  final GameFile? logging;
  AndroidGamePlan(this.libraries, this.index, this.logging);

  // Android uses portable Java libraries and Linux-compatible Java-side
  // rules. Desktop LWJGL natives are deliberately excluded: the Android
  // runtime must supply its own compatible native libraries.
  static bool libraryAllowed(Map<String,dynamic> library) {
    final rules = library['rules'] as List?;
    if (rules == null) return true;
    var allowed = false;
    for (final raw in rules) {
      final rule = raw as Map<String,dynamic>;
      final os = rule['os'] as Map<String,dynamic>?;
      final features = rule['features'] as Map<String,dynamic>?;
      if (os != null) {
        if (os['name'] != null && os['name'] != 'linux') continue;
        // The Android ARM64 prototype cannot claim desktop x86 or kernel-version rules.
        if (os['arch'] != null && os['arch'] != 'arm64' && os['arch'] != 'aarch64') continue;
        if (os['version'] != null) continue;
      }
      if (features != null && features.values.any((value) => value != false)) continue;
      allowed = rule['action'] == 'allow';
    }
    return allowed;
  }
  factory AndroidGamePlan.parse(List<int> metadata) {
    final json = jsonDecode(utf8.decode(metadata)) as Map<String,dynamic>;
    final index = json['assetIndex'] as Map<String,dynamic>?;
    final libraries = json['libraries'] as List?;
    if (index == null || libraries == null) {
      throw const FormatException('This older version does not provide a supported asset/library manifest');
    }
    final indexId = safeVersionId(index['id'] as String);
    final files = <String,GameFile>{};
    final legacy = legacyWindowGames.contains(json['id']);
    if (legacy) {
      // LWJGLX uses StringUtils for keyboard and mouse button names.
      if (!libraries.any((l)=>l['name'].toString().startsWith('org.apache.commons:commons-lang3:'))) {
        const path='libraries/org/apache/commons/commons-lang3/3.5/commons-lang3-3.5.jar';
        files[path]=GameFile(path,Uri.parse('https://libraries.minecraft.net/org/apache/commons/commons-lang3/3.5/commons-lang3-3.5.jar'),
            '6c6c702c89bfff3cd9e80b04d668c5e190d588c6',479881);
      }
      for (final binding in compatibilityLibraries.entries) {
        if (!binding.key.startsWith('org.lwjgl:')) continue;
        final path = 'libraries/${binding.value['path']}';
        files[path] = GameFile.parse(path, binding.value, libraryHosts);
      }
    }
    for (final raw in libraries) {
      final lib = raw as Map<String,dynamic>;
      final name = lib['name'] as String;
      if (legacy && name.startsWith('org.lwjgl.lwjgl:')) continue;
      if (!libraryAllowed(lib) || name.split(':').skip(3).any((p)=>p.startsWith('natives-'))) continue;
      final downloads = lib['downloads'] as Map<String,dynamic>?;
      final artifact = downloads?['artifact'] as Map<String,dynamic>?;
      if (artifact == null) {
        if (downloads?['classifiers'] != null || lib['natives'] != null) continue;
        throw FormatException('Missing portable artifact: $name');
      }
      final key = name.split(':').take(2).join(':');
      final portable = early26.contains(json['id']) && key.startsWith('org.lwjgl:')
          ? early26Libraries[key] ?? artifact
          : compatibilityGames.contains(json['id'])
          ? compatibilityLibraries[key == 'net.java.dev.jna:platform' ? 'net.java.dev.jna:jna-platform' : key] ?? artifact
          : artifact;
      final path = 'libraries/${portable['path'] as String}';
      final file = GameFile.parse(path,portable,libraryHosts);
      if (files.containsKey(path) && files[path]!.hash != file.hash) {
        throw const FormatException('Conflicting library hashes');
      }
      files[path] = file;
    }
    final log = (json['logging'] as Map<String,dynamic>?)?['client'] as Map<String,dynamic>?;
    final logFile = log?['file'] as Map<String,dynamic>?;
    return AndroidGamePlan(files.values.toList(),
      GameFile.parse('assets/indexes/$indexId.json', index, metadataHosts),
      logFile == null ? null : GameFile.parse('assets/log_configs/${safeInstallPath(logFile['id'] as String)}',logFile,libraryHosts));
  }
  static List<GameFile> assetObjects(List<int> bytes) {
    final json = jsonDecode(utf8.decode(bytes)) as Map<String,dynamic>;
    final objects = json['objects'] as Map<String,dynamic>;
    final files = <String,GameFile>{};
    for (final raw in objects.values) {
      final info = raw as Map<String,dynamic>;
      final hash = (info['hash'] as String).toLowerCase();
      if (!_sha.hasMatch(hash)) throw const FormatException('Invalid asset hash');
      final size = info['size'] as int;
      final prefix = hash.substring(0,2);
      final file = GameFile('assets/objects/$prefix/$hash',
        Uri.https('resources.download.minecraft.net','/$prefix/$hash'),hash,size);
      if (files.containsKey(hash) && files[hash]!.size != size) {
        throw const FormatException('Conflicting asset lengths');
      }
      files[hash] = file;
    }
    return files.values.toList();
  }
}

class InstallProgress {
  final String stage;
  final int completed, total, bytes, totalBytes;
  const InstallProgress(this.stage,this.completed,this.total,this.bytes,this.totalBytes);
  double? get fraction => totalBytes > 0 ? (bytes / totalBytes).clamp(0.0,1.0).toDouble() : null;
}

class GameInstaller {
  final http.Client client;
  final int concurrency;
  GameInstaller(this.client, {this.concurrency=12}) {
    if(concurrency<1 || concurrency>16) throw ArgumentError.value(concurrency,'concurrency');
  }

  Future<File> _download(GameFile item, Directory root, void Function(int) update) async {
    for(var attempt=0;;attempt++) {
      var reported=0;
      try {
        return await _downloadOnce(item,root,(n){reported+=n;update(n);});
      } catch(e) {
        update(-reported);
        final retryable=e is SocketException || e is TimeoutException || e is http.ClientException || e is _TransientDownload;
        if(!retryable || attempt>=2) rethrow;
        await Future<void>.delayed(Duration(milliseconds:400*(1<<attempt)));
      }
    }
  }
  Future<File> _downloadOnce(GameFile item, Directory root, void Function(int) update) async {
    final file = File('${root.path}/${safeInstallPath(item.path)}');
    await file.parent.create(recursive:true);
    if (await file.exists() && await file.length() == item.size &&
        (await sha1.bind(file.openRead()).first).toString() == item.hash) {
      update(item.size);
      return file;
    }
    final temp = await file.parent.createTemp('.part-');
    final part = File('${temp.path}/download');
    IOSink? sink;
    try {
      final uri = trustedUri(item.uri.toString(), {...metadataHosts,...libraryHosts,...assetHosts});
      final request = http.Request('GET',uri)..followRedirects=false;
      final response = await client.send(request).timeout(const Duration(seconds:30));
      if(response.statusCode != 200) {
        // Cancel the response rather than leaving an unconsumed connection.
        final subscription=response.stream.listen((_) {});
        await subscription.cancel();
        if(response.statusCode==408 || response.statusCode==429 || response.statusCode>=500 && response.statusCode<=599) {
          throw _TransientDownload(response.statusCode);
        }
        throw HttpException('HTTP ${response.statusCode}',uri:uri);
      }
      final out = part.openWrite();
      sink=out;
      var bytes=0;
      var buffered=0;
      await for(final chunk in response.stream.timeout(const Duration(seconds:45))) {
        bytes+=chunk.length;
        if(bytes>item.size) throw const FormatException('Downloaded size exceeds manifest');
        out.add(chunk);
        buffered+=chunk.length;
        if(buffered>=256*1024) { await out.flush(); buffered=0; }
        update(chunk.length);
      }
      await out.flush();
      await out.close();
      sink=null;
      if(bytes!=item.size || (await sha1.bind(part.openRead()).first).toString()!=item.hash) {
        throw FormatException('Integrity check failed: ${item.path}');
      }
      if(await file.exists()) await file.delete();
      return await part.rename(file.path);
    } finally {
      try { await sink?.close(); } finally { await temp.delete(recursive:true); }
    }
  }

  Future<void> install(VersionDetails details, Directory root, {
    required void Function(InstallProgress) onProgress,
  }) async {
    final metadata = details.metadata;
    if(metadata == null) throw const FormatException('Missing verified version metadata');
    final id = safeVersionId(details.id);
    final plan = AndroidGamePlan.parse(metadata);
    onProgress(const InstallProgress('读取资源索引',0,0,0,0));
    final index = await _download(plan.index,root,(_){});
    final assets = AndroidGamePlan.assetObjects(await index.readAsBytes());
    final game = GameFile('versions/$id/$id.jar',details.client.url,details.client.hash,details.client.size);
    final logging = plan.logging;
    final items = [game,...plan.libraries,if(logging!=null) logging,...assets];
    var completed=0;
    var bytes=0;
    final totalBytes=items.fold<int>(0,(sum,item)=>sum+item.size);
    var lastUpdate=DateTime.fromMillisecondsSinceEpoch(0);
    void report({bool force=false}) {
      final now=DateTime.now();
      if(force || now.difference(lastUpdate).inMilliseconds>=150) {
        lastUpdate=now;
        onProgress(InstallProgress('下载并校验游戏文件',completed,items.length,bytes,totalBytes));
      }
    }
    report(force:true);
    // Continuous bounded pool: a slow large file cannot hold up free workers.
    // Once a worker fails, stop assigning new work but await all active workers.
    var next=0;
    Object? failure;
    StackTrace? failureStack;
    Future<void> worker() async {
      while(failure==null && next<items.length) {
        final item=items[next++];
        try {
          await _download(item,root,(n){bytes+=n;report();});
          completed++;
          report(force:completed==items.length);
        } catch(e,stack) {
          failure ??= e;
          failureStack ??= stack;
        }
      }
    }
    await Future.wait(List.generate(concurrency,(_)=>worker()));
    if(failure!=null) Error.throwWithStackTrace(failure!,failureStack!);
    final folder=Directory('${root.path}/versions/$id');
    await folder.create(recursive:true);
    final staging=await folder.createTemp('.metadata-');
    try {
      final part=File('${staging.path}/version.json');
      await part.writeAsBytes(metadata,flush:true);
      final target=File('${folder.path}/$id.json');
      if(await target.exists()) await target.delete();
      await part.rename(target.path);
    } finally { await staging.delete(recursive:true); }
    onProgress(InstallProgress('游戏数据文件校验完成',items.length,items.length,totalBytes,totalBytes));
  }
}

class _TransientDownload implements Exception {
  final int status;
  const _TransientDownload(this.status);
  @override String toString()=> 'Temporary download HTTP $status';
}
