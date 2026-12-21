import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'fabric.dart';
import 'modrinth_client.dart';

const _channel = MethodChannel('win.cheems/mod-library');

class ShaderManager extends StatefulWidget {
  final String game, initial;
  final ModrinthClient client;
  final Future<void> Function(Directory,String,String,File) save;
  const ShaderManager({super.key,required this.game,required this.initial,required this.client,required this.save});
  @override
  State<ShaderManager> createState()=>_ShaderManagerState();
}

class _ShaderManagerState extends State<ShaderManager> {
  late String loader;
  String get game=>widget.game;
  String engine='Iris';
  String message='', active='';
  bool busy=false, provider=false;
  List<String> files=[];
  List<ModJson> recipe=[];
  Map<String,String> args([String? name])=>{'game':game,'loader':loader,if(name!=null)'name':name};

  @override void initState(){
    super.initState();
    loader=launchTargets(game).containsKey(widget.initial)?widget.initial:launchTargets(game).keys.firstOrNull??'vanilla';
    run(()async=>null);
  }

  Future<void> reload() async {
    final state=await _channel.invokeMapMethod<String,dynamic>('shaders',args());
    final presets=jsonDecode(await rootBundle.loadString('assets/forge/shaders.json')) as Map;
    recipe=((presets['$game-$loader'] as List?)??[]).cast<ModJson>();
    active=state!['active'] as String;
    engine=state['engine'] as String;
    provider=state['provider']==true;
    files=(state['files'] as List).cast<String>();
  }

  Future<void> run(Future<String?> Function() action) async {
    if(busy) return;
    setState((){busy=true;message='';});
    try{
      message=await action()??'';
      await reload();
    }on PlatformException catch(e){message=e.message??'操作失败';}
    catch(e){message=e is FormatException?e.message:'操作失败，请检查网络、所选文件及可用空间。';}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<String?> select(String name) async {
    await _channel.invokeMethod<bool>('selectShader',args(name));
    return name.isEmpty?'光影已关闭，文件保留。':'已选择 $name。下次启动 $game / ${launchTargets(game)[loader]} 生效。';
  }

  Future<String?> importZip() async {
    final input=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'光影包',extensions:['zip'],mimeTypes:['*/*'])]);
    if(input==null)return null;
    final name=modrinthFileName(input.name,extension:'.zip');
    if(await input.length()>maxModFileSize)throw const FormatException('光影包过大');
    final root=await getApplicationSupportDirectory();
    final dir=await root.createTemp('.shader-');
    try{
      final pack=File('${dir.path}/$name');
      await input.saveTo(pack.path);
      await widget.save(root,game,loader,pack);
    }finally{await dir.delete(recursive:true);}
    return '已导入 $name，请选择启用。';
  }

  Future<String?> install() async {
    final names=[for(final v in recipe) v['file']['filename'] as String];
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('为 $game / $loader 安装 $engine'),
      content:SingleChildScrollView(child:Text('从 Modrinth 下载并校验以下模组。图形兼容性取决于设备，若无法启动可在管理 Mod 中停用。\n\n${names.join("\n")}')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('确认安装'))]));
    if(ok!=true)return null;
    final existing=await _channel.invokeListMethod<String>('list',{'game':game})??[];
    final incoming=<String>[];
    for(final v in recipe){
      final file=v['file'] as ModJson;
      final name=file['filename'] as String;
      final prefix=name.split('-').first.toLowerCase()+'-';
      if(existing.any((f)=>f.toLowerCase().startsWith('$loader/$prefix') && f!='$loader/$name')){
        throw FormatException('已有其他版本或停用的 $prefix 模组，请在管理 Mod 中核对后再安装。');
      }
      if(mounted)setState(()=>message='正在下载 $name');
      incoming.add((await widget.client.download(v,file,(_){ })).path);
    }
    await _channel.invokeMethod<int>('import',{...args(),'files':incoming});
    return '已安装 $engine 和对应依赖。请选择光影包并使用此加载器启动。';
  }

  Future<String?> remove(String name)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('删除光影包？'),content:Text(name),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
        TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('删除'))]));
    if(ok==true) await _channel.invokeMethod<bool>('removeShader',args(name));
    return null;
  }

  @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:Scaffold(
    appBar:AppBar(title:Text('管理光影 · $game')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      Wrap(spacing:8,children:[for(final e in launchTargets(game).entries)
        ChoiceChip(label:Text(e.value),selected:e.key==loader,onSelected:busy?null:(_)=>run(()async{
          loader=e.key;provider=false;active='';files=[];recipe=[];return null;}))]),
      const SizedBox(height:10),
      if(loader=='forge') const Text('OptiFine 可在「本地 Mod → 导入 JAR」手动安装。请核对官方标注的 Forge 版本，并先停用 Oculus 及其渲染依赖。'),
      if(!provider&&recipe.isEmpty) Text(loader=='optifine' ? '在「版本 → 光影」选择 OptiFine，导入官网 JAR。'
          : game=='1.12.2' && loader!='forge'
          ? '如需 OptiFine，请选择 Forge 实例。'
          : '此组合暂无自动安装方案。可先保存光影 ZIP，安装兼容引擎后才能启用。')
      else Text(provider?'已检测到 $engine · ${active.isEmpty?"光影关闭":"已选择 $active"}':
        '需要 $engine 和兼容依赖。${recipe.isEmpty?"请在 Mod 页安装适配版本。":"可在下方安装。"}'),
      Wrap(spacing:8,runSpacing:4,children:[
        if(!provider&&recipe.isNotEmpty) FilledButton(onPressed:busy?null:()=>run(install),child:Text('安装 $engine 和依赖')),
        OutlinedButton(onPressed:busy?null:()=>run(importZip),child:const Text('导入光影 ZIP')),
        OutlinedButton(onPressed:busy||active.isEmpty?null:()=>run(()=>select('')),child:const Text('关闭光影')),
        if(loader!='vanilla' && (loader!='optifine' || provider)) TextButton(onPressed:busy?null:()=>run(()async{
          if(!await saveLoader(await SharedPreferences.getInstance(),game,loader)) throw const FormatException('保存失败');
          return '已将 $game 设置为 ${launchTargets(game)[loader]}，首次启动需联网准备加载器。';
        }),child:const Text('设为启动实例')),
      ]),
      if(busy) const LinearProgressIndicator(),
      if(message.isNotEmpty)Text(message),
      const Divider(),
      if(files.isEmpty)const Text('尚无光影包。可在下载中心选择光影，也可导入本地 ZIP。'),
      for(final file in files)ListTile(
        leading:Icon(file==active&&provider?Icons.check_circle:Icons.wb_sunny_outlined),
        title:Text(file),trailing:Row(mainAxisSize:MainAxisSize.min,children:[
          TextButton(onPressed:busy||!provider||active==file?null:()=>run(()=>select(file)),child:Text(file==active?'已选择':'启用')),
          IconButton(tooltip:'删除光影包',onPressed:busy||active==file?null:()=>run(()=>remove(file)),icon:const Icon(Icons.delete_outline)),
        ])),
    ]))));
}
