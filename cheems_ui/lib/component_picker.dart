import 'package:flutter/material.dart';

import 'catalog.dart';
import 'component_icon.dart';
import 'install_components.dart';
import 'mod_loaders.dart';

enum InstallTab {
  loaders('加载器', Icons.layers_outlined),
  mods('Mod', Icons.extension_outlined),
  shaders('光影', Icons.wb_twilight_rounded),
  shaderLoaders('光影加载器', Icons.wb_twilight_rounded);
  static const navigation = [loaders, mods, shaders];
  const InstallTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _accent = Color(0xff185d49);
const _ink = Color(0xff173b32);
const _muted = Color(0xff51675f);
const _modHelp = {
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
  final VoidCallback onChange;
  const ComponentPicker({super.key,required this.plan,required this.catalog,
    required this.disabled,required this.revision,required this.tab,
    required this.onTab,required this.onLoader,required this.onChange});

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

  Future<void> mod(BuildContext context,String name) async {
    final choices=plan.options[name]!;
    final index=await pick(context,name,name,['不添加',...choices.map(componentVersion)],
        choices.indexWhere((item)=>item==plan.selected[name])+1);
    if(!context.mounted || index==null) return;
    plan.choose(name,index==0?null:choices[index-1]);
    onChange();
  }

  Widget category(InstallTab item,bool small) {
    final current=tab==item || (tab==InstallTab.shaderLoaders && item==InstallTab.loaders);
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
    final engines=tab==InstallTab.shaderLoaders;
    if(tab==InstallTab.loaders || engines) {
      content.add(Padding(
        padding:EdgeInsets.only(bottom:compact?6:12),
        child:Wrap(spacing:8,runSpacing:4,children:[
          for(final kind in [InstallTab.loaders,InstallTab.shaderLoaders])
            ChoiceChip(
              avatar:Icon(kind==InstallTab.loaders?Icons.extension_outlined:kind.icon,size:18,color:_accent),
              label:Text(kind==InstallTab.loaders?'Mod 加载器':kind.label),
              showCheckmark:false,selected:tab==kind,
              selectedColor:const Color(0xffd5eddf),
              visualDensity:compact?VisualDensity.compact:VisualDensity.standard,
              onSelected:disabled?null:(_)=>onTab(kind)),
        ]),
      ));
    }
    if(tab==InstallTab.loaders) {
      const descriptions={'fabric':'轻量模组','quilt':'兼容部分 Fabric 模组','forge':'经典模组','neoforge':'新一代模组'};
      content.add(grid([
        tile('vanilla','原版','不加载 Mod 和光影',()=>loader(context,''),selected:active.isEmpty),
        for(final id in ids)
          tile(id,modLoaders[id]!,active==id
            ? '${revision.isEmpty?loaderVersions(game,id).first:revision} · 点击更换版本'
            : '${descriptions[id]} · ${loaderVersions(game,id).length} 个版本',
            ()=>loader(context,id),selected:active==id),
      ],compact));
    } else if((showMods && plan.mods.isEmpty) || (!showMods && plan.engineFiles.isEmpty)) {
      final alternatives=[for(final id in ids)
        if(showMods?catalog.plan(game,id).mods.isNotEmpty:catalog.plan(game,id).engineFiles.isNotEmpty) id];
      content.add(heading(showMods?'前置 Mod':engines?'选择兼容平台':'光影包',active.isEmpty
          ? '原版不加载${showMods?"模组":"光影"}，请先选择加载器。'
          : '${modLoaders[active]} $game 暂无可自动安装的${showMods?"前置 Mod":"光影引擎"}。'));
      if(alternatives.isNotEmpty) {
        content.add(grid([
          for(final id in alternatives)
            tile(engines?catalog.plan(game,id).engineName:id,
              engines?'${catalog.plan(game,id).engineName} · ${modLoaders[id]}':'选择 ${modLoaders[id]}',
              showMods?'查看可用的前置 Mod':engines?'先选择 ${modLoaders[id]} 版本，再添加光影加载器':'支持 ${catalog.plan(game,id).engineName} 和光影包',
              ()=>loader(context,id)),
        ],compact));
      }
      if(alternatives.isEmpty) {
        content.add(const Text('可到下载中心查找兼容的资源，不会自动更换游戏版本。'));
      }
      if(!showMods && active=='forge') {
        content.add(const Padding(padding:EdgeInsets.only(top:10),
          child:Text('想继续用 Forge？可在「本地 Mod」导入兼容的 OptiFine。',style:TextStyle(color:_muted))));
      }
      if(active.isNotEmpty && alternatives.isNotEmpty) {
        content.add(const Text('换加载器将使用独立的存档和模组目录。',style:TextStyle(color:_muted)));
      }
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
      void select(bool engine,String? pack) {plan.engine=engine;plan.pack=pack;onChange();}
      final engine=plan.engineName;
      if(engines) {
        content.add(heading('${modLoaders[active]} · $game','可单独安装光影加载器'));
        content.add(grid([
          tile('不添加光影','不添加光影','保留已安装的文件',()=>select(false,null),selected:!plan.engine),
          tile(engine,engine,plan.pack==null?'运行光影包，自动补齐依赖':'已选光影包 · ${plan.pack}',
            ()=>select(true,plan.pack),selected:plan.engine),
        ],compact));
        if(plan.packs.isNotEmpty) {
          content.add(Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:disabled?null:()=>onTab(InstallTab.shaders),
            icon:const Icon(Icons.wb_twilight_rounded),label:const Text('选择光影包'))));
        }
      } else {
        content.add(heading('光影包','选包会一并安装 $engine 和所需依赖'));
        if(plan.packs.isEmpty) content.add(const Text('当前版本暂无可自动安装的光影包。'));
        content.add(grid([
          for(final name in plan.packs)
            tile(name,name,name=='BSL'?'暖色光照与柔和阴影':'自然光照与天空效果',
              ()=>select(true,name),selected:plan.pack==name,
              remove:plan.pack==name?(){select(true,null);}:null),
        ],compact));
        content.add(Wrap(spacing:8,children:[
          TextButton(onPressed:disabled?null:()=>onTab(InstallTab.shaderLoaders),
            child:Text('光影加载器 · $engine')),
          if(plan.engine) TextButton(onPressed:disabled?null:()=>select(false,null),
            child:const Text('不添加光影')),
        ]));
      }
      if(plan.engine) {
        content.add(const Padding(padding:EdgeInsets.only(top:8),
          child:Text('部分设备开启光影会黑屏或缺少地形，可在「管理光影」关闭。',style:TextStyle(color:Color(0xff915212)))));
      }
    }
    final body=ListView(key:ValueKey(tab),
      padding:EdgeInsets.symmetric(vertical:compact?4:14,horizontal:compact?10:20),children:content);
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
