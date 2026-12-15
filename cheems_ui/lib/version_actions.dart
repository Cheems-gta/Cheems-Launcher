import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fabric.dart';
import 'version_storage.dart';

Future<VersionStorage> _storage() async => VersionStorage(
    await getApplicationSupportDirectory(),
    () async => await const MethodChannel('win.cheems/game').invokeMethod<bool>('gameRunning') ?? true);

Future<bool> _confirm(BuildContext context, String title, String message, String action,
    Future<void> Function() apply, {bool destructive=false}) async {
  var busy = false;
  String? error;
  final result = await showDialog<bool>(context:context,barrierDismissible:false,
    builder:(dialog)=>StatefulBuilder(builder:(context,update)=>PopScope(canPop:!busy,
      child:AlertDialog(scrollable:true,title:Text(title),content:Column(
        mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(message),
        if (busy) const Padding(padding:EdgeInsets.only(top:12),child:LinearProgressIndicator()),
        if (error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      ]),actions:[
        TextButton(onPressed:busy?null:()=>Navigator.pop(dialog,false),child:const Text('取消')),
        FilledButton(
          style:destructive ? FilledButton.styleFrom(backgroundColor:Theme.of(context).colorScheme.error) : null,
          onPressed:busy?null:() async {
            update(() { busy=true; error=null; });
            try {
              await apply();
              if (dialog.mounted) Navigator.pop(dialog,true);
            } catch (e) {
              if (!dialog.mounted) return;
              update(() {
                busy=false;
                error=e is FileSystemException && e.path==null ? e.message :
                    '操作未完成，请检查剩余空间并确保游戏已退出，然后重试。';
              });
            }
          },child:Text(busy?'处理中…':action)),
      ]))));
  return result == true;
}

Future<bool> confirmUninstall(BuildContext context, String game, {VersionStorage? storage}) =>
    _confirm(context,'卸载 $game？',
        '将永久删除此版本的游戏文件、原版和所有加载器实例，包括 Mod、光影、资源包、截图和设置。\n\n世界会移入跨版本存档库。其他版本、账号及共用资源不受影响。',
        '确认卸载',() async {
          final store=storage ?? await _storage();
          await store.uninstall(game, await SharedPreferences.getInstance());
        },destructive:true);

Future<void> showWorldLibrary(BuildContext context,String game,{VersionStorage? storage}) async {
  try {
    final store=storage ?? await _storage();
    final loader=activeLoader(await SharedPreferences.getInstance(),game);
    final destination=instanceName(game,loader);
    final worlds=await store.worlds();
    if (!context.mounted) return;
    await showDialog<void>(context:context,builder:(dialog)=>AlertDialog(
      scrollable:true,title:const Text('跨版本存档'),
      content:SizedBox(width:490,child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('复制到 $destination',style:Theme.of(context).textTheme.titleMedium),
          const Text('复制后两个世界独立保存。切换目标加载器后，请重新打开存档库。'),
          const Divider(),
          if (worlds.isEmpty) const Text('还没有世界。创建并保存世界后，可以在这里跨版本复制。'),
          for (final world in worlds) ListTile(
            contentPadding:EdgeInsets.zero,
            leading:Icon(world.archived?Icons.inventory_2_outlined:Icons.public),
            title:Text(world.name),subtitle:Text('${world.source} · ${world.archived?"已归档":"本地世界"}'),
            trailing: !world.archived && world.source==destination ? const Text('当前实例') :
                OutlinedButton(onPressed:() async {
                  String? copied;
                  final ok=await _confirm(dialog,'复制「${world.name}」？',
                    '从 ${world.source} 复制到 $destination。原世界会保留，同名文件夹会另存。\n\n旧版本可能无法读取新世界。缺少原有 Mod 可能导致方块或物品丢失，请先核对版本和 Mod。',
                    '确认复制',() async { copied=await store.copyWorld(world,game,loader); });
                  if (ok && dialog.mounted) {
                    Navigator.pop(dialog);
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content:Text('已复制 $copied 到 $destination，请在单人游戏中打开。')));
                  }
                },child:const Text('复制')),
          ),
        ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('关闭'))],
    ));
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('存档目录读取失败，请检查存储空间和目录。')));
  }
}

class InstalledActions extends StatelessWidget {
  final String game;
  final VoidCallback? onRemoved;
  const InstalledActions({super.key,required this.game,required this.onRemoved});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize:MainAxisSize.min,children:[
    IconButton(tooltip:'跨版本存档',onPressed:onRemoved==null?null:()=>showWorldLibrary(context,game),
      icon:const Icon(Icons.folder_copy_outlined)),
    IconButton(tooltip:'卸载版本',onPressed:onRemoved==null?null:() async {
      if (await confirmUninstall(context,game) && context.mounted) onRemoved!();
    },icon:const Icon(Icons.delete_outline_rounded)),
  ]);
}
