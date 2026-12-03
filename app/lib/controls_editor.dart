import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'control_layout.dart';

class ControlsEditor extends StatefulWidget {
  const ControlsEditor({super.key});
  @override
  State<ControlsEditor> createState() => _ControlsEditorState();
}
class _ControlsEditorState extends State<ControlsEditor> {
  static const storageKey = controlStorageKey;
  List<VirtualControl> controls = defaultControls();
  String? selected;
  bool loading = true, saving = false, dirty = false;
  String? warning;
  int counter = 0;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final loaded = loadControlLayout(prefs.getString(storageKey), prefs.getString(legacyControlStorageKey));
      if (!mounted) return;
      setState(() { controls = loaded; loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { warning = '无法读取布局，已显示默认布局。'; loading = false; });
    }
  }
  Future<void> save() async {
    setState(() => saving = true);
    final snapshot = encodeLayout(controls);
    try {
      encodeRuntimeLayout(controls);
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(storageKey, snapshot)) throw StateError('Save failed');
      if (!mounted) return;
      setState(() { dirty = encodeLayout(controls) != snapshot; warning = null; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('布局已保存')));
    } catch (_) {
      if (!mounted) return;
      setState(() => warning = '保存失败，请重试。');
    } finally { if (mounted) setState(() => saving = false); }
  }
  Future<void> importFcl() async {
    final screen = MediaQuery.sizeOf(context);
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(label: 'FCL JSON', extensions: ['json'], mimeTypes: ['application/json','text/plain'])
      ]);
      if (file == null || !mounted) return;
      if (await file.length() > 4 * 1024 * 1024) throw const FormatException('布局文件超过 4 MB');
      final result = parseFclLayout(jsonDecode(await file.readAsString()), screen.width, screen.height);
      if (!mounted) return;
      setState(() {
        controls = result.controls;
        selected = null;
        dirty = true;
        warning = '已导入 ${controls.length} 个按键（含组合键），跳过 ${result.skipped} 个控件。检查位置后点保存。';
      });
    } catch (error) {
      if (mounted) setState(() => warning = error is FormatException ? error.message : '无法读取 FCL JSON 文件');
    }
  }
  void replace(VirtualControl value) {
    setState(() {
      controls = controls.map((c) => c.id == value.id ? value : c).toList();
      dirty = true;
    });
  }
  Future<void> edit(VirtualControl? original) async {
    if(original?.mode=='direction') {
      double size=original!.size;
      final result=await showDialog<double>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,change)=>AlertDialog(
        title:const Text('摇杆大小'),content:Column(mainAxisSize:MainAxisSize.min,children:[Text('${(size*100).round()}%'),Slider(value:size,min:.65,max:1.6,onChanged:(v)=>change(()=>size=v))]),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,size),child:const Text('确定'))])));
      if(mounted&&result!=null) {
        final value=original.copyWith(size:result);
        setState((){controls=[...controls.where((c)=>c.mode!='direction'),value];dirty=true;selected=value.id;});
      }
      return;
    }
    String label = original?.label ?? '';
    String action = original?.action ?? '';
    String mode = original?.mode ?? 'key';
    String? invalid;
    double size = original?.size ?? 1;
    final result = await showDialog<VirtualControl>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, change) => AlertDialog(
        title: Text(original == null ? '新增虚拟按键' : '编辑虚拟按键'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(initialValue: label, onChanged: (value) => label = value, decoration: const InputDecoration(labelText: '方框文字（任意文字）')),
          const SizedBox(height: 12),
          DropdownButton<String>(value: mode, isExpanded: true,
            items: const [DropdownMenuItem(value:'key',child:Text('键盘按键')), DropdownMenuItem(value:'text',child:Text('输入文字'))],
            onChanged:(v) { if (v != null) change(() => mode=v); }),
          TextFormField(initialValue: action, onChanged: (value) => action = value, maxLines: mode == 'text' ? 3 : 1,
            decoration: InputDecoration(labelText: mode == 'key' ? '键名或组合键（如 CTRL+Q，热栏用 SCROLL_UP / SCROLL_DOWN）' : '要输入的任意文字')),
          const SizedBox(height: 12), Text('大小 ${(size*100).round()}%'),
          Slider(value:size,min:.65,max:1.6,onChanged:(v)=>change(()=>size=v)),
          const Text('摇杆负责 WASD；文字动作暂仅保存，键盘和鼠标动作在运行层生效。'),
          if(invalid!=null) Text(invalid!,style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
        ])),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
          FilledButton(onPressed:(){
            if(label.length>48 || (mode=='key' && !supportedControlAction(action) && !(action=='GROUP'&&(original?.groupBindings.isNotEmpty??false)))) {
              change(()=>invalid='标签最多48字；组合键最多8个，不重复，滚轮单独绑定，WASD 由摇杆负责。');return;
            }
            if(original==null && controls.where((c)=>c.mode!='direction').length>=48){
              change(()=>invalid='最多添加48个自定义按键。');return;
            }
            final base = original ?? VirtualControl(id:'custom-${DateTime.now().microsecondsSinceEpoch}-${counter++}', label:'',action:'');
            Navigator.pop(ctx,base.copyWith(label:label, action:action,mode:mode,size:size));
          },child:const Text('确定'))
        ],
      )));
    if (!mounted || result == null) return;
    if (original != null) {
      replace(result);
    } else {
      setState(() { controls = [...controls,result]; selected=result.id; dirty=true; });
    }
  }
  @override
  Widget build(BuildContext context) {
    final direction=directionControl(controls);
    final groups=controls.where((c)=>c.groupId.isNotEmpty).map((c)=>c.groupName.isEmpty?c.groupId:c.groupName).toSet();
    final matches = [...controls.where((c)=>c.mode!='direction'),direction].where((c) => c.id == selected);
    final current = matches.isEmpty ? null : matches.first;
    return Scaffold(
      appBar:AppBar(title:const Text('虚拟按键编辑器'),actions:[
        IconButton(tooltip:"导入 FCL 布局",onPressed:loading||saving?null:importFcl,icon:const Icon(Icons.file_open)),
        TextButton.icon(onPressed:loading||saving?null:save,icon:const Icon(Icons.save_outlined),label:Text(dirty?'保存*':'保存')),
      ]),
      body: loading ? const Center(child:CircularProgressIndicator()) : SafeArea(child: ListView(padding:const EdgeInsets.all(16),children:[
        const Text('拖动按键或摇杆调整位置，双击编辑大小；布局在下次启动游戏时生效。'),
        if(groups.isNotEmpty) Text('FCL 分组：${groups.join("、")}（编辑时显示全部；游戏内按绑定切换）'),
        if(warning!=null) Text(warning!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
        const SizedBox(height:12),
        Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:AspectRatio(aspectRatio:16/9,child:
          LayoutBuilder(builder:(context,limits){
            final w=limits.maxWidth,h=limits.maxHeight;
            final r=math.min(w*.043,h*.075);
            final stick=directionRadius(direction,w,h);
            final rocker=direction.fclRockerStyle??defaultFclRockerStyle;
            final knob=stick*2*rocker['rockerSize']!/1000;
            return Container(clipBehavior:Clip.hardEdge,decoration:BoxDecoration(color:const Color(0xff19283b),borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white24)),
              child:Stack(children:[
                const Center(child:Icon(Icons.add,size:26,color:Colors.white24)),
                Positioned(left:(w*direction.x).clamp(stick,w-stick).toDouble()-stick,top:(h*direction.y).clamp(stick,h-stick).toDouble()-stick,width:stick*2,height:stick*2,
                  child:GestureDetector(
                    onTap:()=>setState(()=>selected=direction.id),
                    onDoubleTap:()=>edit(direction),
                    onPanUpdate:(d){
                      final latest=directionControl(controls);
                      final moved=latest.copyWith(x:latest.x+d.delta.dx/w,y:latest.y+d.delta.dy/h);
                      setState((){controls=[...controls.where((c)=>c.mode!='direction'),moved];selected=moved.id;dirty=true;});
                    },
                    child:Container(decoration:BoxDecoration(
                      borderRadius:BorderRadius.circular(stick*2*rocker['bgCornerRadius']!/1000),
                      color:Color(rocker['bgFillColor']! & 0xffffffff),
                      border:Border.all(color:selected==direction.id?Colors.lightBlueAccent:Color(rocker['bgStrokeColor']! & 0xffffffff),width:rocker['bgStrokeWidth']!/10)),
                      child:Center(child:Container(width:knob,height:knob,decoration:BoxDecoration(
                        borderRadius:BorderRadius.circular(knob*rocker['rockerCornerRadius']!/1000),
                        color:Color(rocker['rockerFillColor']! & 0xffffffff),
                        border:Border.all(color:Color(rocker['rockerStrokeColor']! & 0xffffffff),width:rocker['rockerStrokeWidth']!/10))))))),
                for(final c in controls.where((c)=>c.mode!='direction'))
                  Positioned(key:ValueKey(c.id),left:(c.x*w).clamp(c.halfWidth(w,r),w-c.halfWidth(w,r)).toDouble()-c.halfWidth(w,r),top:(c.y*h).clamp(c.halfHeight(h,r),h-c.halfHeight(h,r)).toDouble()-c.halfHeight(h,r),width:2*c.halfWidth(w,r),height:2*c.halfHeight(h,r),
                    child:GestureDetector(
                      onTap:()=>setState(()=>selected=c.id),
                      onDoubleTap:(){setState(()=>selected=c.id);edit(c);},
                      onPanStart:(_)=>setState(()=>selected=c.id),
                      onPanUpdate:(d){
                        final latest=controls.firstWhere((item)=>item.id==c.id);
                        replace(latest.copyWith(x:latest.x+d.delta.dx/w,y:latest.y+d.delta.dy/h));
                      },
                      child:Container(alignment:Alignment.center,padding:const EdgeInsets.all(2),
                        decoration:BoxDecoration(
                          color:Color((c.fclStyle??defaultFclButtonStyle)['fillColor']! & 0xffffffff),
                          borderRadius:BorderRadius.circular((c.fclStyle??defaultFclButtonStyle)['cornerRadius']!/10),
                          border:Border.all(
                            color:selected==c.id?Colors.lightBlueAccent:Color((c.fclStyle??defaultFclButtonStyle)['strokeColor']! & 0xffffffff),
                            width:selected==c.id?2:(c.fclStyle??defaultFclButtonStyle)['strokeWidth']!/10)),
                        child:Text(c.label,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,maxLines:2,
                          style:TextStyle(fontSize:(c.fclStyle??defaultFclButtonStyle)['textSize']!.toDouble(),
                            color:Color((c.fclStyle??defaultFclButtonStyle)['textColor']! & 0xffffffff)))),
                    )),
              ]));
          })))),
        const SizedBox(height:16),
        Wrap(spacing:8,runSpacing:8,children:[
          FilledButton.icon(onPressed:()=>edit(null),icon:const Icon(Icons.add),label:const Text('新增方框')),
          OutlinedButton.icon(onPressed:current==null?null:()=>edit(current),icon:const Icon(Icons.edit),label:const Text('编辑选中')),
          OutlinedButton.icon(onPressed:current==null||current.mode=='direction'?null:()=>setState((){controls=controls.where((c)=>c.id!=current.id).toList();selected=null;dirty=true;}),icon:const Icon(Icons.delete_outline),label:const Text('删除选中')),
          TextButton(onPressed:() async {
            final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('恢复默认布局？'),content:const Text('当前编辑内容将被替换，保存后生效。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('恢复'))]));
            if(mounted&&confirmed==true)setState((){controls=defaultControls();selected=null;dirty=true;});
          },child:const Text('恢复默认')),
        ]),
        if(current!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text('选中：${current.label} · ${current.mode=='text'?'文本':current.mode=='direction'?'方向':'键盘'} · ${current.action}${current.groupId.isEmpty?"":" · ${current.groupName.isEmpty?current.groupId:current.groupName} / ${current.visibility}"}')),
        const SizedBox(height:16),
        const Text('游戏内加载已保存的键盘和鼠标布局；文字动作暂未接入。不要将按键放在摇杆上。'),
        if(dirty) const Text('布局有未保存修改，请点击右上角保存。'),
      ])),
    );
  }
}
