import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'fabric.dart';
import 'modrinth_client.dart';
import 'version_storage.dart';

const _files = MethodChannel('win.cheems/mod-library');
const _game = MethodChannel('win.cheems/game');
const _folders = {'mods','config','resourcepacks','shaderpacks','defaultconfigs','kubejs','scripts'};
const _loaderIds = {'fabric-loader':'fabric','quilt-loader':'quilt','forge':'forge','neoforge':'neoforge'};

String packPath(String name) {
  final parts=name.split('/');
  if (name.length>512 || parts.length<2 || parts.length>32 ||
      !_folders.contains(parts.first) || parts.any((part)=>part.isEmpty ||
        part=='.' || part=='..' || RegExp(r'[\\:\x00-\x1f]').hasMatch(part)) ||
      (parts.first=='mods' && !name.toLowerCase().endsWith('.jar'))) {
    throw const FormatException('整合包包含不支持的文件路径，未安装');
  }
  return name;
}

({String loader,String revision}) packLoader(Map index,String game) {
  if (index['game']!='minecraft' || index['formatVersion']!=1 || index['files'] is! List) {
    throw const FormatException('不是有效的 Minecraft Modrinth 整合包');
  }
  final deps=index['dependencies'] as Map;
  if (deps['minecraft']!=game) throw FormatException('整合包需要 Minecraft ${deps["minecraft"]}，当前选择 $game');
  final keys=deps.keys.where(_loaderIds.containsKey).toList();
  if (keys.length!=1 || deps.length!=2) throw const FormatException('无法确认整合包所需的加载器');
  final loader=_loaderIds[keys.single]!;
  final revision=deps[keys.single] as String;
  if (!loaderVersions(game,loader).contains(revision)) {
    throw FormatException('整合包要求 $loader $revision，当前版本未适配该组合，未更换加载器');
  }
  return (loader:loader,revision:revision);
}

Future<void> _idle() async {
  if (await _game.invokeMethod<bool>('gameRunning')!=false) throw const FormatException('请先退出游戏');
}

Future<Directory> _dir(Directory parent,String segment) async {
  final directory=Directory('${parent.path}/$segment');
  if (await FileSystemEntity.type(directory.path,followLinks:false)==FileSystemEntityType.notFound) {
    await directory.create();
  }
  if (await FileSystemEntity.type(directory.path,followLinks:false)!=FileSystemEntityType.directory) {
    throw const FormatException('目标目录不可用');
  }
  return directory;
}

Future<String> placeWorld(Directory root,Directory stage,String game,String loader,String name) async {
  final id=instanceName(game,loader);
  if (loader.isNotEmpty && !loadersFor(game).containsKey(loader)) throw const FormatException('无效的加载器');
  if (!await File('${stage.path}/level.dat').exists()) throw const FormatException('地图缺少 level.dat');
  final instance=await _dir(await _dir(root,'instances'),id);
  final saves=await _dir(instance,'saves');
  var base=name.replaceAll(RegExp(r'[^a-zA-Z0-9 _\u4e00-\u9fff-]'),'_').trim();
  if (base.isEmpty) base='World';
  if (base.length>60) base=base.substring(0,60);
  var folder=base;
  for (var i=2;await FileSystemEntity.type('${saves.path}/$folder',followLinks:false)!=FileSystemEntityType.notFound;i++) {
    folder='$base ($i)';
  }
  await stage.rename('${saves.path}/$folder');
  return folder;
}

Future<String> installArchive(File source,String game,bool world,ModrinthClient client,
    void Function(String) report) async {
  await _idle();
  final root=await getApplicationSupportDirectory();
  final prefs=await SharedPreferences.getInstance();
  report('正在检查压缩包');
  final stage=Directory((await _files.invokeMethod<String>('unpack',{
    'game':game,'path':source.path,'world':world,
  }))!);
  if (stage.parent.path!='${await root.resolveSymbolicLinks()}/mod-cache' ||
      !stage.path.split('/').last.startsWith('.unpack-')) throw const FormatException('临时目录无效');
  try {
    if (world) {
      final loader=activeLoader(prefs,game);
      await _idle();
      final name=await placeWorld(root,stage,game,loader,source.uri.pathSegments.last.replaceFirst(RegExp(r'\.zip$',caseSensitive:false),''));
      return '已导入 $name，进入 ${instanceName(game,loader)} 的单人游戏查看';
    }
    final index=jsonDecode(await File('${stage.path}/modrinth.index.json').readAsString()) as Map;
    final target=packLoader(index,game);
    final instance=await _dir(await _dir(root,'instances'),instanceName(game,target.loader));
    final files=<String,File>{};
    final items=(index['files'] as List).cast<Map>().where((e)=>!['optional','unsupported'].contains(e['env']?['client'])).toList();
    if (items.length>1024) throw const FormatException('整合包文件过多');
    var total=0;
    for (final item in items) {
      final name=packPath(item['path'] as String);
      final size=item['fileSize'] as int;
      final digest=item['hashes']['sha512'] as String;
      final url=(item['downloads'] as List).cast<String>().where((link)=>Uri.tryParse(link)?.host=='cdn.modrinth.com').firstOrNull;
      if (url==null || size<=0 || size>maxModFileSize || (total+=size)>2147483648 ||
          files.containsKey(name)) throw FormatException('不支持的下载来源、大小或重复文件：$name');
      report('正在下载并校验整合包 ${files.length+1}/${items.length}');
      // Use an isolated cache key even if multiple paths share a file name.
      final cached=await client.download({'project_id':'mrpack','id':digest.substring(0,64)},
        {'filename':'content.bin','size':size,'hashes':{'sha512':digest},'url':url},(_){},extension:'.bin');
      final file=File('${stage.path}/files/$name');
      await file.parent.create(recursive:true);
      files[name]=await cached.copy(file.path);
      await cached.delete();
    }
    for (final folder in ['overrides','client-overrides']) {
      final base=Directory('${stage.path}/$folder');
      if (!await base.exists()) continue;
      await for(final entry in base.list(recursive:true,followLinks:false)) {
        if (entry is! File) continue;
        final name=entry.path.substring(base.path.length+1);
        if (!_folders.contains(name.split('/').first)) {
          if (name=='options.txt' || name.endsWith('.md') || name.endsWith('.txt')) continue;
          throw FormatException('整合包包含未支持的配置：$name');
        }
        files[packPath(name)]=entry;
      }
    }
    if(!files.keys.any((name)=>name.startsWith('mods/'))) throw const FormatException('整合包没有可安装的客户端 Mod');
    await prepareLoader(game,target.loader,root,client.client,report,revision:target.revision);
    await _idle();
    final installed=<File>[];
    try {
      for(final item in files.entries) {
        final parts=item.key.split('/');
        var dest=instance;
        for(final part in parts.take(parts.length-1)) {dest=await _dir(dest,part);}
        final file=File('${dest.path}/${parts.last}');
        if (await FileSystemEntity.type('${file.path}.disabled',followLinks:false)!=FileSystemEntityType.notFound) {
          throw FormatException('已有停用的同名文件：${item.key}');
        }
        final type=await FileSystemEntity.type(file.path,followLinks:false);
        if(type==FileSystemEntityType.file &&
            await sha256.bind(file.openRead()).first==await sha256.bind(item.value.openRead()).first) continue;
        if(type!=FileSystemEntityType.notFound) throw FormatException('同名文件冲突，未覆盖：${item.key}');
        await file.create(exclusive:true);
        installed.add(file);
        await item.value.rename(file.path);
      }
      if(!await saveLoader(prefs,game,target.loader,revision:target.revision)) throw const FormatException('加载器保存失败');
    } catch (_) {
      for(final file in installed.reversed) {if(await file.exists()) await file.delete();}
      rethrow;
    }
    return '已安装整合包至 $game ${target.loader} ${target.revision}，新增 ${installed.length} 个文件';
  } finally {
    if(await stage.exists()) await stage.delete(recursive:true);
  }
}
