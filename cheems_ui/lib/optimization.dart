import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'modrinth_client.dart';

/// Opt in per instance. Only CPU/memory mods, no renderer replacements.
/// Fabric consumes --fabric.addMods. We never edit the user's mods or saves.
const optimizationKey='optimization.1.21.1.fabric.1';
bool canOptimize(String game,String loader,String revision,int java) =>
    game=='1.21.1' && loader=='fabric' && java==21 &&
    const {'','0.16.14','0.18.4','0.20.1'}.contains(revision);

Future<List<ModJson>> _pins() async =>
    (jsonDecode(await rootBundle.loadString('assets/forge/optimization.json')) as List).cast<ModJson>();

Future<bool> cleanMods(Directory root) async {
  final dir=Directory('${root.path}/instances/1.21.1-fabric/mods');
  if(await FileSystemEntity.type(dir.path,followLinks:false)==FileSystemEntityType.notFound) return true;
  if(await dir.resolveSymbolicLinks()!=dir.path) return false;
  return dir.list(followLinks:false).isEmpty;
}

Future<List<String>> optimizationFiles(Directory root,SharedPreferences prefs,
    String game,String loader,String revision,int java) async {
  final enabled=prefs.getStringList(optimizationKey)??const <String>[];
  if(enabled.isEmpty || !canOptimize(game,loader,revision,java)) return [];
  try {
    if(!await cleanMods(root)) return [];
    final result=<String>[];
    for(final item in await _pins()) {
      if(!enabled.contains(item['id'])) continue;
      final meta=item['file'] as ModJson;
      final file=File('${root.path}/mod-cache/library/${item["project_id"]}/${item["id"]}/${meta["filename"]}');
      if(!await file.exists() || await file.resolveSymbolicLinks()!=file.path ||
          await file.length()!=meta['size'] ||
          (await sha512.bind(file.openRead()).first).toString()!=meta['hashes']['sha512']) return [];
      result.add(file.path);
    }
    return result.length==enabled.length ? result : [];
  } on IOException { return []; }
}

Future<void> manageOptimization(BuildContext context,String game,String loader,String revision) async {
  final prefs=await SharedPreferences.getInstance();
  final items=await _pins();
  final selected=(prefs.getStringList(optimizationKey)??const <String>[]).toSet();
  final available=canOptimize(game,loader,revision,21);
  if(!context.mounted) return;
  bool busy=false;
  String? message;
  await showDialog<void>(context:context,barrierDismissible:false,builder:(ctx)=>
    StatefulBuilder(builder:(ctx,change){
      Future<void> apply(Set<String> ids) async {
        change((){busy=true;message='正在校验优化组件';});
        final client=ModrinthClient();
        try {
          if(ids.isNotEmpty) {
            if(!available || !await cleanMods((await client.cacheRoot()).parent)) {
              throw const FormatException('只用于空白 1.21.1 Fabric 实例，已保留原配置。');
            }
            for(final item in items) {
              if(ids.contains(item['id'])) await client.download(item,item['file'] as ModJson,(_){});
            }
          }
          if(!ctx.mounted) return;
          if(!await prefs.setStringList(optimizationKey,ids.toList())) throw const FormatException('保存失败');
          if(ctx.mounted) Navigator.pop(ctx);
        } catch(e) {
          if(ctx.mounted) change((){busy=false;message=e is FormatException?e.message:'下载或校验失败，原配置未改变';});
        } finally {client.close();}
      }
      return PopScope(canPop:!busy,child:AlertDialog(
        title:const Text('性能优化 · 1.21.1 Fabric'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(available?'实验选项，未实机验证。仅用于空白实例，检测到其他 Mod 或光影加载器时自动跳过。':
            '请先选择 1.21.1 Fabric 的默认版本。其他实例不受影响。'),
          for(final item in items) CheckboxListTile(
            title:Text(item['name'] as String),value:selected.contains(item['id']),
            subtitle:Text(item['id']=='N08Z8wog'?'游戏逻辑':'内存占用'),
            onChanged:busy||!available?null:(v)=>change((){
              if(v==true){selected.add(item['id'] as String);}else{selected.remove(item['id']);}
            })),
          if(message!=null) Text(message!),
        ])),
        actions:[
          TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:const Text('取消')),
          TextButton(onPressed:busy?null:()=>apply({}),child:const Text('恢复原配置')),
          if(available) TextButton(onPressed:busy?null:()=>apply(selected),child:const Text('应用所选')),
          if(available) FilledButton(onPressed:busy?null:()=>apply(items.map((i)=>i['id'] as String).toSet()),child:const Text('一键优化')),
        ]));
    }));
}
