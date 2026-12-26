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

enum InstallTab {
  loaders('加载器', Icons.layers_outlined),
  mods('前置 Mod', Icons.extension_outlined),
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
    final independent=plan.loader=='forge' ? null : shaderInstallers[plan.game];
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
      content.add(Text(active.isEmpty ? '请先选择 Mod 加载器' : '当前组合没有已核实的前置组件'));
    } else if(showMods) {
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
      final standalone=(active.isEmpty || plan.independent) && shaderInstallers.containsKey(game);
      final manual=plan.supportsOptiFine || standalone;
      final engine=plan.defaultEngineName;
      final choices=<String,List<String>>{};
      if(active.isEmpty) for(final id in ids) {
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
      if (!automatic && !manual && choices.isEmpty) {
        content.add(Padding(padding:const EdgeInsets.only(bottom:8),child:Text(
          shaderInstallers.containsKey(game)?'此组合不支持独立光影，请先选择原版':'此版本暂未接入光影引擎')));
      }
      content.add(grid([
        tile('不添加光影','不添加光影','保留已有设置',clear,selected:!selected),
        if(automatic)
          tile(engine,engine,'自动安装所需依赖',
            ()=>select(true,null),selected:plan.engine && !plan.neoSelected),
        if(plan.neoFiles.isNotEmpty)
          tile('NeOculus','NeOculus','含 Embeddium · 与 Iris 二选一',
            (){plan.chooseNeo();onChange();},selected:plan.neoSelected),
        if(manual)
          tile('OptiFine','OptiFine',plan.optiFine?.name??(plan.independent?'独立光影 · 更换文件':standalone?'独立光影 · 导入官网 JAR':'导入官网 JAR'),()=>importOptiFine(context),
            selected:plan.independent || plan.optiFine!=null,remove:plan.optiFine==null?null:clear),
        for(final item in choices.entries)
            if((!automatic || item.key!=engine) && (item.key!='OptiFine'||!manual))
              tile(item.key,item.key,'适用 ${item.value.map((id)=>modLoaders[id]).join(" / ")}',
                ()=>chooseEnginePlatform(context,item.key,item.value)),
      ],compact));
    }
    final body=ClipRect(child:SingleChildScrollView(primary:false,key:ValueKey((game,active,tab)),
      padding:EdgeInsets.symmetric(vertical:compact?4:14,horizontal:compact?10:20),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:content)));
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
