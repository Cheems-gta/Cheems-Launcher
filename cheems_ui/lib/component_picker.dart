import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:url_launcher/url_launcher.dart';
import 'optifine.dart';
import 'standalone_shader.dart';

import 'catalog.dart';
import 'historical_profile.dart';
import 'component_icon.dart';
import 'install_components.dart';
import 'mod_loaders.dart';
import 'mod_center.dart' show ModCenter, CatalogSection;

class VersionDownloads extends StatelessWidget {
  final String game,loader;
  final bool disabled;
  final bool mods,shaders;
  const VersionDownloads(this.game,this.loader,{super.key,this.disabled=false,this.mods=true,this.shaders=true});
  @override Widget build(BuildContext context) {
    void open(CatalogSection section) {
      Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>ModCenter(
        gameVersion:game,initialLoader:loader,initialSection:section)));
    }
    return Wrap(spacing:10,runSpacing:4,children:[
      if(mods) OutlinedButton.icon(icon:const Icon(Icons.extension_outlined),
        label:const Text('浏览 Mod'),onPressed:disabled?null:()=>open(CatalogSection.mods)),
      if(shaders) OutlinedButton.icon(icon:const Icon(Icons.wb_twilight_outlined),
        label:const Text('下载光影包'),onPressed:disabled?null:()=>open(CatalogSection.shaders)),
    ]);
  }
}

enum InstallTab {
  loaders('加载器', Icons.layers_outlined),
  mods('Mod', Icons.extension_outlined),
  shaders('光影', Icons.wb_twilight_rounded);
  static const navigation = [loaders, mods, shaders];
  const InstallTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _accent = Color(0xff185d49);
const _ink = Color(0xff173b32);
const _muted = Color(0xff51675f);
const _modHelp = {
  'Legacy Fabric API': '旧版 Fabric 模组所需的基础库',
  fabricApi: '许多 Fabric 模组需要的基础库',
  quiltApi: 'Quilt 专用的模组基础库',
  'Architectury API': '让模组适配多种加载器',
  'Cloth Config': '给模组提供设置界面',
};

class ComponentTile extends StatelessWidget {
  final String art, title, subtitle;
  final bool selected, compact;
  final VoidCallback? onTap, onRemove;
  const ComponentTile({super.key,required this.art,required this.title,required this.subtitle,
    required this.compact,required this.onTap,this.selected=false,this.onRemove});

  @override
  Widget build(BuildContext context) {
    final radius=BorderRadius.circular(14);
    return Semantics(selected:selected, button:true,
      child:Material(
        color:selected ? const Color(0xffe0f4e9) : Colors.white,
        shape:RoundedRectangleBorder(borderRadius:radius,side:BorderSide(
          width:selected ? 1.5 : 1,color:selected ? const Color(0xff398264) : const Color(0xffd9e6df))),
        child:InkWell(onTap:onTap,borderRadius:radius,child:Padding(
          padding:EdgeInsets.fromLTRB(compact?9:15,compact?7:14,compact?8:12,compact?7:14),
          child:Row(children:[
            ComponentIcon(art,size:compact?34:46),
            SizedBox(width:compact?9:14),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(title,style:TextStyle(color:selected?_accent:_ink,fontWeight:FontWeight.w700,
                fontSize:compact?14:17,height:1.25)),
              const SizedBox(height:3),
              Text(subtitle,style:TextStyle(fontSize:compact?12:14,height:1.3,color:_muted)),
            ])),
            const SizedBox(width:4),
            if(onRemove!=null)
              IconButton(tooltip:'取消选择$title',onPressed:onRemove,icon:const Icon(Icons.close_rounded,size:20))
            else Icon(selected?Icons.check_circle_rounded:Icons.add_circle_outline_rounded,
              size:compact?20:24,color:selected?_accent:const Color(0xff628579)),
          ]),
        )),
      ),
    );
  }
}

class ComponentPicker extends StatelessWidget {
  final ComponentPlan plan;
  final ComponentCatalog catalog;
  final bool disabled;
  final String revision;
  final InstallTab tab;
  final ValueChanged<InstallTab> onTab;
  final void Function(String,String) onLoader;
  final void Function(XFile) onStandalone;
  final VoidCallback onChange;
  const ComponentPicker({super.key,required this.plan,required this.catalog,
    required this.disabled,required this.revision,required this.tab,
    required this.onTab,required this.onLoader,required this.onChange,required this.onStandalone});

  Future<int?> pick(BuildContext context,String art,String title,List<String> options,int current) {
    return showDialog<int>(context:context,builder:(dialog)=>SimpleDialog(
      title:Row(children:[ComponentIcon(art,size:32),const SizedBox(width:12),Expanded(child:Text(title))]),
      children:[
        for(int i=0;i<options.length;i++)
          ListTile(title:Text(options[i]),selected:current==i,
            trailing:current==i?const Icon(Icons.check_circle_outline):null,
            onTap:()=>Navigator.pop(dialog,i)),
      ],
    ));
  }

  Future<void> loader(BuildContext context,String id) async {
    if(id.isEmpty) {onLoader('','');return;}
    final versions=loaderVersions(plan.game,id);
    final index=await pick(context,id,'${modLoaders[id]} 加载器版本',
        ['${versions.first} · 默认',...versions.skip(1)],
        id!=plan.loader ? -1 : revision.isEmpty ? 0 : versions.indexOf(revision));
    if(context.mounted && index!=null) onLoader(id,index==0?'':versions[index]);
  }

  Future<void> chooseEnginePlatform(BuildContext context,String name,List<String> ids) async {
    if(ids.length==1) return loader(context,ids.single);
    final index=await pick(context,name,'$name · 选择 Mod 加载器',
        [for(final id in ids) modLoaders[id]!],-1);
    if(!context.mounted || index==null) return;
    await loader(context,ids[index]);
  }

  Future<void> importOptiFine(BuildContext context) async {
    final independent=shaderInstallers[plan.game];
    final files=optiFineFiles[plan.game]??const <String,String>{};
    final forge=independent!=null?'':revision.isEmpty?loaderVersions(plan.game,'forge').first:revision;
    final accept=await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
      title:Text('OptiFine · ${plan.game}'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          if(independent!=null) ...[
            const Text('独立光影实例，不加载其他 Mod。原版和现有 Mod 实例会保留。'),
            const Text('从 OptiFine 官网下载以下文件，再点「选择 JAR」。'),
            SelectableText(independent.$1),
          ] else ...[
          Text('当前选择 Forge $forge。请从官网获取对应 JAR，以下为官网标注的测试版本。'),
          for(final item in files.entries) ListTile(contentPadding:EdgeInsets.zero,
            title:Text(item.key),subtitle:Text(item.value)),
          if(!files.values.contains('Forge $forge')) const Text('当前 Forge 与官网测试版本不同，兼容性未确认。'),
          const Text('请先停用 Oculus、Rubidium 和 Embeddium。只导入可信来源的文件。'),
          ],
        ])),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(dialog),child:const Text('取消')),
        TextButton(onPressed:()=>Navigator.pop(dialog,false),child:const Text('打开官网')),
        FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:const Text('选择 JAR')),
      ]));
    if(!context.mounted || accept==null) return;
    try {
      if(!accept) {
        if(!await launchUrl(Uri.https('optifine.net','/downloads'),mode:LaunchMode.externalApplication)) {
          throw const FormatException('无法打开官网，请访问 https://optifine.net/downloads');
        }
        return;
      }
      final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'OptiFine',extensions:['jar'],mimeTypes:['*/*'])]);
      if(file==null || !context.mounted) return;
      if(independent!=null) {
        if(await file.length()!=independent.$2) throw FormatException('请选择 ${independent.$1}');
        if(context.mounted) onStandalone(file);
        return;
      }
      plan.chooseOptiFine(file);
      onChange();
    } catch(e) {
      if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text(e is FormatException?e.message:'文件选择或打开官网失败')));
    }
  }

  Future<void> mod(BuildContext context,String name) async {
    final choices=plan.options[name]!;
    final index=await pick(context,name,name,['不添加',...choices.map(componentVersion)],
        choices.indexWhere((item)=>item==plan.selected[name])+1);
    if(!context.mounted || index==null) return;
    plan.choose(name,index==0?null:choices[index-1]);
    onChange();
  }

  Widget category(InstallTab item,bool small) {
    final current=tab==item;
    final color=current?_accent:_muted;
    return Semantics(selected:current,button:true,child:Material(
      color:current?const Color(0xffd5eddf):Colors.transparent,
      borderRadius:BorderRadius.circular(12),
      child:InkWell(onTap:disabled?null:()=>onTab(item),borderRadius:BorderRadius.circular(12),
        child:Padding(padding:EdgeInsets.symmetric(horizontal:small?6:14,vertical:small?12:16),
          child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            Icon(item.icon,size:small?20:24,color:color),
            SizedBox(width:small?6:10),
            Flexible(child:Text(item.label,style:TextStyle(fontSize:small?14:16,
              fontWeight:current?FontWeight.w700:FontWeight.w500,color:color))),
          ])),
      )));
  }

  Widget grid(List<Widget> items,bool compact) => LayoutBuilder(builder:(context,box){
    final gap=compact?8.0:12.0;
    final double width=items.length>1 && box.maxWidth>=440 && MediaQuery.textScalerOf(context).scale(14)<=18
        ? (box.maxWidth-gap)/2 : box.maxWidth;
    return Wrap(spacing:gap,runSpacing:gap,children:[
      for(final item in items) SizedBox(width:width,child:item),
    ]);
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder:(context,box) {
    final compact=box.maxHeight<330 || box.maxWidth<850;
    final horizontal=box.maxWidth<510;
    final game=plan.game;
    final active=plan.loader;
    final ids=loadersFor(game).keys;
    final showMods=tab==InstallTab.mods;
    Widget tile(String art,String title,String help,VoidCallback tap,{bool selected=false,VoidCallback? remove}) =>
      ComponentTile(art:art,title:title,subtitle:help,compact:compact,
          onTap:disabled?null:tap,selected:selected,onRemove:disabled?null:remove);
    Widget heading(String title,String help) => Padding(
      padding:EdgeInsets.only(bottom:compact?7:14),
      child:Wrap(spacing:12,runSpacing:3,crossAxisAlignment:WrapCrossAlignment.center,children:[
        Text(title,style:TextStyle(color:_ink,fontSize:compact?16:20,fontWeight:FontWeight.bold)),
        Text(help,style:TextStyle(fontSize:compact?12:14,color:_muted)),
      ]));
    final content=<Widget>[];
    if(tab==InstallTab.loaders) {
      const descriptions={'ornithe':'Fabric · 仅限 Ornithe Gen 1 模组','liteloader':'轻量旧版模组','legacyfabric':'旧版模组 · 实验性支持','fabric':'轻量模组','quilt':'兼容部分 Fabric 模组','forge':'经典模组','neoforge':'新一代模组'};
      content.add(grid([
        tile('vanilla','原版','不加载 Mod 和光影',()=>loader(context,''),selected:active.isEmpty),
        for(final id in ids)
          tile(id,modLoaders[id]!,active==id
            ? '${revision.isEmpty?loaderVersions(game,id).first:revision} · 点击更换版本'
            : newKnotTarget(game,id) ? '已核对发行 · 安卓实机待测'
            : '${descriptions[id]} · ${loaderVersions(game,id).length} 个版本',
            ()=>loader(context,id),selected:active==id),
      ],compact));
      if(ids.isEmpty) {
        content.add(heading(runtimeGap(game)==null?'原版 · 兼容测试':'仅下载游戏文件',
          runtimeGap(game)??(historicalGames.contains(game)
              ? '早期版本使用独立的资源目录，仅测试原版单人游戏。' : '此版本暂未接入 Mod 加载器')));
      }
    } else if(showMods && plan.mods.isEmpty) {
      content.add(heading('前置 Mod',ids.isEmpty ? '$game 暂无可用加载器，可以浏览模组' : active.isEmpty
          ? '先选加载器，再选需要的模组'
          : plan.independent ? '安装 Mod 需切换实例，独立光影将不随之启动' : active=='ornithe' ? '请选择支持 Ornithe Gen 1 的模组' : '此组合没有预设前置，可浏览其他模组'));
      content.add(grid([
        for(final id in ids)
          if(active.isEmpty || plan.independent || catalog.plan(game,id).mods.isNotEmpty)
            tile(id,'选择 ${modLoaders[id]}','选择版本',()=>loader(context,id)),
      ],compact));
    } else if(showMods) {
      content.add(heading('前置 Mod','按模组需要选装，点卡片选择版本'));
      content.add(grid([
        for(final name in plan.mods)
          tile(name,name,plan.selected[name]!=null ? componentVersion(plan.selected[name]!) :
            _modHelp[name]??'选择版本',()=>mod(context,name),selected:plan.selected.containsKey(name),
            remove:plan.selected.containsKey(name)?(){plan.choose(name,null);onChange();}:null),
      ],compact));
      if((plan.needsApi || plan.bundledApi) && !plan.selected.containsKey(fabricApi) &&
          !plan.selected.containsKey(quiltApi)) {
        content.add(const Text('所选组件需要 Fabric API，安装时会自动补齐。'));
      }
    } else {
      final automatic=plan.engineFiles.isNotEmpty;
      final standalone=shaderInstallers.containsKey(game);
      final manual=plan.supportsOptiFine || standalone;
      final engine=plan.engineName;
      final choices=<String,List<String>>{};
      for(final id in ids) {
        final other=catalog.plan(game,id);
        if(other.engineFiles.isNotEmpty) (choices[other.engineName]??=[]).add(id);
        if(other.supportsOptiFine) (choices['OptiFine']??=[]).add(id);
      }
      void select(bool enable,String? name) {plan.selectShader(enable,name);onChange();}
      void clear() {
        select(false,null);
        if (plan.independent) onLoader('','');
      }
      final selected=plan.independent || plan.optiFine!=null || plan.engine || plan.pack!=null;
      content.add(heading('光影与图形组件',automatic
          ? '选择光影包会一起安装 $engine 和所需依赖'
          : standalone ? '独立光影与 Mod 分开启动'
          : manual ? '从官网导入 OptiFine，再选光影包'
          : choices.isEmpty ? '此版本暂未接入光影引擎'
          : active.isEmpty ? '选择引擎，再选支持它的加载器版本' : '${modLoaders[active]} $game 暂无自动安装方案'));
      content.add(grid([
        tile('不添加光影','不添加光影','保留已有设置',clear,selected:!selected),
        if(automatic)
          tile(engine,engine,plan.pack==null?'只装光影引擎，不添加光影包':'已选光影包 · ${plan.pack}',
            ()=>select(true,null),selected:plan.engine),
        if(manual)
          tile('OptiFine','OptiFine',plan.optiFine?.name??(plan.independent?'独立光影 · 更换文件':standalone?'独立光影 · 导入官网 JAR':'导入官网 JAR'),()=>importOptiFine(context),
            selected:plan.independent || plan.optiFine!=null,remove:plan.optiFine==null?null:clear),
        for(final item in choices.entries)
            if((!automatic || item.key!=engine) && (item.key!='OptiFine'||!manual))
              tile(item.key,item.key,'适用 ${item.value.map((id)=>modLoaders[id]).join(" / ")}',
                ()=>chooseEnginePlatform(context,item.key,item.value)),
      ],compact));
      content.add(SizedBox(height:compact?9:16));
      final canActivate=automatic || plan.independent || plan.optiFine!=null;
      content.add(heading('光影包',plan.packs.isEmpty
          ? standalone?'导入独立光影引擎后可选光影包':choices.isEmpty?'可浏览光影包，安装引擎后才能启用':'选择支持的加载器后查看可用光影包'
          : canActivate?'选一个，安装后自动启用':'仅保存光影包，需安装引擎才能启用'));
      if(plan.packs.isNotEmpty) {
        void choosePack(String? name) {
          if(automatic && plan.optiFine==null) {select(true,name);return;}
          plan.pack=name;
          onChange();
        }
        content.add(grid([
          for(final name in plan.packs)
            tile(name,name,!canActivate?'仅下载 ZIP':name=='BSL'?'暖色光照与柔和阴影':'自然光照与天空效果',
              ()=>choosePack(name),selected:plan.pack==name,
              remove:plan.pack==name?(){choosePack(null);}:null),
        ],compact));
      } else if(plan.optiFine!=null || automatic) {
        content.add(const Text('可在「管理光影」导入光影包。'));
      } else if(!standalone && choices.isEmpty && active.isEmpty) {
        content.add(grid([
          for(final id in ids)
            if(catalog.plan(game,id).packs.isNotEmpty)
              tile(id,'选择 ${modLoaders[id]}','选择保存位置',()=>loader(context,id)),
        ],compact));
      }
      if(plan.engine) {
        content.add(const Padding(padding:EdgeInsets.only(top:8),
          child:Text('部分设备开启光影会黑屏或缺少地形，可在「管理光影」关闭。',style:TextStyle(color:Color(0xff915212)))));
      }
    }
    if(showMods || tab==InstallTab.shaders) {
      content.insert((showMods ? plan.mods.isEmpty : plan.packs.isEmpty) ? 1 : content.length,Padding(padding:const EdgeInsets.symmetric(vertical:4),
        child:VersionDownloads(game,active,disabled:disabled,mods:showMods,shaders:!showMods)));
    }
    final body=SingleChildScrollView(key:ValueKey((game,active,tab)),
      padding:EdgeInsets.symmetric(vertical:compact?4:14,horizontal:compact?10:20),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:content));
    if(horizontal) return Column(children:[
      Row(children:[for(final item in InstallTab.navigation) Expanded(child:category(item,true))]),
      Expanded(child:body)]);
    return Row(children:[
      SizedBox(width:compact?110:156,child:ListView(
        padding:EdgeInsets.all(compact?6:12),children:[
          for(final item in InstallTab.navigation) Padding(padding:const EdgeInsets.only(bottom:5),child:category(item,compact)),
        ])),
      const VerticalDivider(width:1,color:Color(0xffdce6e0)),
      Expanded(child:body),
    ]);
  });
}
