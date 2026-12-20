import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:url_launcher/url_launcher.dart';
import 'optifine.dart';

import 'catalog.dart';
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

  Future<void> chooseEnginePlatform(BuildContext context,String name,List<String> ids) async {
    final index=await pick(context,name,'$name · 选择 Mod 加载器',
        [for(final id in ids) modLoaders[id]!],-1);
    if(!context.mounted || index==null) return;
    await loader(context,ids[index]);
  }

  Future<void> importOptiFine(BuildContext context) async {
    final files=optiFineFiles[plan.game]!;
    final forge=revision.isEmpty?loaderVersions(plan.game,'forge').first:revision;
    final accept=await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
      title:Text('OptiFine · ${plan.game}'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('当前选择 Forge $forge。请从官网获取对应 JAR，以下为官网标注的测试版本。'),
          for(final item in files.entries) ListTile(contentPadding:EdgeInsets.zero,
            title:Text(item.key),subtitle:Text(item.value)),
          if(!files.values.contains('Forge $forge')) const Text('当前 Forge 与官网测试版本不同，兼容性未确认。'),
          const Text('请先停用 Oculus、Rubidium 和 Embeddium。只导入可信来源的文件。'),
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
      const descriptions={'ornithe':'Fabric · 仅限 Ornithe Gen 1 模组','liteloader':'轻量旧版模组','legacyfabric':'旧版模组 · 实验性支持','fabric':'轻量模组','quilt':'兼容部分 Fabric 模组','forge':'经典模组','neoforge':'新一代模组'};
      content.add(grid([
        tile('vanilla','原版','不加载 Mod 和光影',()=>loader(context,''),selected:active.isEmpty),
        for(final id in ids)
          tile(id,modLoaders[id]!,active==id
            ? '${revision.isEmpty?loaderVersions(game,id).first:revision} · 点击更换版本'
            : '${descriptions[id]} · ${loaderVersions(game,id).length} 个版本',
            ()=>loader(context,id),selected:active==id),
      ],compact));
    } else if(engines && plan.engineFiles.isEmpty) {
      final choices=<String,List<String>>{};
      for(final id in ids) {
        final candidate=catalog.plan(game,id);
        if(candidate.engineFiles.isNotEmpty) {
          (choices[candidate.engineName]??=[]).add(id);
        }
        if(candidate.supportsOptiFine) (choices['OptiFine']??=[]).add(id);
      }
      content.add(heading('光影支持 · $game',active.isEmpty
          ? '选光影加载器，再选兼容的 Mod 平台'
          : plan.supportsOptiFine?'可导入官网 JAR，其他平台使用独立实例':'${modLoaders[active]} 暂无自动安装方案'));
      if(choices.isEmpty) content.add(const Text('该版本暂无匹配的光影加载器。可只装 Mod 加载器。'));
      content.add(grid([
        for(final item in choices.entries)
          if(item.key=='OptiFine' && plan.supportsOptiFine)
            tile('OptiFine','OptiFine',plan.optiFine?.name??'官网获取 · 导入本地 JAR',()=>importOptiFine(context),
              selected:plan.optiFine!=null,remove:plan.optiFine==null?null:(){plan.selectShader(false,null);onChange();})
          else
            tile(item.key,item.key,'${item.value.map((id)=>modLoaders[id]).join(" / ")} · ${item.key=="OptiFine"?"手动导入":"自动安装"}',
              ()=>chooseEnginePlatform(context,item.key,item.value)),
      ],compact));
      if(active.isNotEmpty && choices.values.any((list)=>!list.contains(active))) {
        content.add(const Text('切换 Mod 加载器会切换到独立的模组和存档目录。'));
      }
    } else if((showMods && plan.mods.isEmpty) || (!showMods && plan.engineFiles.isEmpty)) {
      final alternatives=[for(final id in ids)
        if(showMods?catalog.plan(game,id).mods.isNotEmpty:catalog.plan(game,id).engineFiles.isNotEmpty) id];
      content.add(heading(showMods?'前置 Mod':'光影包',active.isEmpty
          ? '原版不加载${showMods?"模组":"光影"}，请先选择加载器。'
          : '${modLoaders[active]} $game 暂无可自动安装的${showMods?"前置 Mod":"光影引擎"}。'));
      if(showMods && ids.contains('ornithe')) {
        content.add(const Text('Ornithe 使用独立映射，需选择作者标注支持 Gen 1 的 Mod。'));
      }
      if(!showMods && ids.contains('forge') && catalog.plan(game,'forge').supportsOptiFine && !plan.supportsOptiFine) {
        content.add(grid([tile('OptiFine','OptiFine','使用 Forge · 选择加载器版本',()=>loader(context,'forge'))],compact));
      }
      if(!showMods && plan.supportsOptiFine) {
        content.add(TextButton(onPressed:disabled?null:()=>onTab(InstallTab.shaderLoaders),child:Text(plan.optiFine?.name??'前往光影加载器导入 OptiFine')));
      }
      if(alternatives.isNotEmpty) {
        content.add(grid([
          for(final id in alternatives)
            tile(id,'选择 ${modLoaders[id]}',showMods?'查看可用的前置 Mod':'支持 ${catalog.plan(game,id).engineName} 和光影包',
              ()=>loader(context,id)),
        ],compact));
      } else {
        if(!showMods && game!='1.12.2') content.add(const Text('可下载并保存光影 ZIP。运行光影还需适配的引擎。'));
      }
      if(!showMods && alternatives.isEmpty && plan.packs.isNotEmpty) {
        content.add(grid([
          for(final name in plan.packs)
            tile(name,name,plan.optiFine==null?'下载 ZIP · 不自动启用':'与 OptiFine 一起安装',
              (){plan.pack=name;onChange();},selected:plan.pack==name,
              remove:plan.pack==name?(){plan.pack=null;onChange();}:null),
        ],compact));
      }
      if(!showMods && active.isEmpty && alternatives.isEmpty && game!='1.12.2') {
        content.add(grid([
          for(final id in ids)
            if(catalog.plan(game,id).packs.isNotEmpty)
              tile(id,'选择 ${modLoaders[id]}','选择光影包存放实例',()=>loader(context,id)),
        ],compact));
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
      void select(bool engine,String? pack) {plan.selectShader(engine,pack);onChange();}
      final engine=plan.engineName;
      if(engines) {
        content.add(heading('${modLoaders[active]} · $game','可单独安装光影加载器'));
        content.add(grid([
          tile('不添加光影','不添加光影','保留已安装的文件',()=>select(false,null),selected:!plan.engine && plan.optiFine==null),
          tile(engine,engine,plan.pack==null?'运行光影包，自动补齐依赖':'已选光影包 · ${plan.pack}',
            ()=>select(true,plan.pack),selected:plan.engine),
          if(plan.supportsOptiFine)
            tile('OptiFine','OptiFine',plan.optiFine?.name??'官网获取 · 导入本地 JAR',()=>importOptiFine(context),
              selected:plan.optiFine!=null),
        ],compact));
        if(plan.optiFine==null && plan.packs.isNotEmpty) {
          content.add(Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:disabled?null:()=>onTab(InstallTab.shaders),
            icon:const Icon(Icons.wb_twilight_rounded),label:const Text('选择光影包'))));
        }
      } else if(plan.optiFine!=null) {
        content.add(heading('光影包','OptiFine 安装完成后，在「管理光影」导入光影 ZIP。'));
        content.add(TextButton(onPressed:disabled?null:()=>onTab(InstallTab.shaderLoaders),
          child:const Text('光影加载器 · OptiFine')));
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
    if(showMods || tab==InstallTab.shaders || (engines && plan.engineFiles.isEmpty)) {
      content.add(Padding(padding:const EdgeInsets.only(top:8),
        child:VersionDownloads(game,active,disabled:disabled,mods:showMods,shaders:!showMods)));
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
