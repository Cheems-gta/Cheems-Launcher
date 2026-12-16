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
      final loaded = loadControlLayout(prefs.getString(previousControlStorageKey),
          prefs.getString(legacyControlStorageKey), saved:prefs.getString(storageKey));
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
  Future<void> applyPreset(bool classic) async {
    final name = classic ? 'Cheems 经典布局' : '扩展布局';
    final ok = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text('使用$name？'), content:const Text('当前编辑内容将被替换，保存后生效。'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('使用'))]));
    if (mounted && ok == true) {
      setState(() { controls=classic ? defaultControls() : expandedControls(); selected=null; dirty=true; });
    }
  }

  Future<void> edit(VirtualControl? original) async {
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
            decoration: InputDecoration(labelText: mode == 'key' ? '键名或组合键（如 CTRL+Q）' : '要输入的任意文字')),
          const SizedBox(height: 12), Text('大小 ${(size*100).round()}%'),
          Slider(value:size,min:.65,max:1.6,onChanged:(v)=>change(()=>size=v)),
          const Text('摇杆负责 WASD。绑定 KEYBOARD 可打开输入框，文字动作暂仅保存。'),
          if(invalid!=null) Text(invalid!,style:TextStyle(color:Theme.of(ctx).colorScheme.error)),
        ])),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
          FilledButton(onPressed:(){
            if(label.length>48 || (mode=='key' && !supportedControlAction(action))) {
              change(()=>invalid='标签最多48字；组合键最多8个，不重复，滚轮单独绑定，WASD 由摇杆负责。');return;
            }
            if(original==null && controls.length>=48){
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
    final matches = controls.where((c) => c.id == selected);
    final current = matches.isEmpty ? null : matches.first;
    return Scaffold(
      appBar:AppBar(title:const Text('虚拟按键编辑器'),actions:[
        IconButton(tooltip:"导入 FCL 布局",onPressed:loading||saving?null:importFcl,icon:const Icon(Icons.file_open)),
        TextButton.icon(onPressed:loading||saving?null:save,icon:const Icon(Icons.save_outlined),label:Text(dirty?'保存*':'保存')),
      ]),
      body: loading ? const Center(child:CircularProgressIndicator()) : SafeArea(child: ListView(padding:const EdgeInsets.all(16),children:[
        const Text('拖动调整位置，双击编辑。直接点选或横滑底部物品栏。保存后下次启动生效。'),
        if(warning!=null) Text(warning!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
        const SizedBox(height:12),
        Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:AspectRatio(aspectRatio:16/9,child:
          LayoutBuilder(builder:(context,limits){
            final w=limits.maxWidth,h=limits.maxHeight;
            final r=math.min(w*.036,h*.055);
            final stick=math.min(w*.09,h*.16);
            return Container(clipBehavior:Clip.hardEdge,decoration:BoxDecoration(color:const Color(0xff19283b),borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white24)),
              child:Stack(children:[
                const Center(child:Icon(Icons.add,size:26,color:Colors.white24)),
                Positioned(left:w*.17-stick,top:h*.73-stick,width:stick*2,height:stick*2,
                  child:Container(decoration:BoxDecoration(shape:BoxShape.circle,color:Colors.white12,border:Border.all(color:Colors.white54)),
                    child:Center(child:Container(width:stick*.68,height:stick*.68,decoration:const BoxDecoration(shape:BoxShape.circle,color:Colors.white54))))),
                for(final c in controls)
                  Positioned(key:ValueKey(c.id),left:(c.x*w).clamp(r*c.size,w-r*c.size).toDouble()-r*c.size,top:(c.y*h).clamp(r*c.size,h-r*c.size).toDouble()-r*c.size,width:r*2*c.size,height:r*2*c.size,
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
                          color:c.fclStyle == null ? const Color(0xb827574e) : Color(c.fclStyle!['fillColor']! & 0xffffffff),
                          borderRadius:BorderRadius.circular(c.fclStyle==null ? r*c.size*.7 : c.fclStyle!['cornerRadius']!/10),
                          border:Border.all(
                            color:selected==c.id?Colors.lightBlueAccent:c.fclStyle==null ? const Color(0xff94c7b4) : Color(c.fclStyle!['strokeColor']! & 0xffffffff),
                            width:selected==c.id?2:(c.fclStyle??defaultFclButtonStyle)['strokeWidth']!/10)),
                        child:Text(c.label,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,maxLines:2,
                          style:TextStyle(fontSize:(c.fclStyle??defaultFclButtonStyle)['textSize']!.toDouble(),
                            color:Color((c.fclStyle??defaultFclButtonStyle)['textColor']! & 0xffffffff)))),
                    )),
              ]));
          })))),
        const SizedBox(height:16),
        Wrap(spacing:8,runSpacing:8,children:[
          if (!controls.any((c)=>c.mode=='key' && c.action.trim().toUpperCase()=='KEYBOARD'))
            OutlinedButton.icon(icon:const Icon(Icons.keyboard), label:const Text('补回键盘'),
              onPressed:controls.length>=48 ? null : ()=>setState(() {
                final id='keyboard-${DateTime.now().microsecondsSinceEpoch}';
                final slot=defaultControls().firstWhere((c)=>c.action=='KEYBOARD');
                controls=[...controls,VirtualControl(id:id,label:slot.label,action:slot.action,x:slot.x,y:slot.y)];
                selected=id;
                dirty=true;
              })),
          FilledButton.icon(onPressed:()=>edit(null),icon:const Icon(Icons.add),label:const Text('新增方框')),
          OutlinedButton.icon(onPressed:current==null?null:()=>edit(current),icon:const Icon(Icons.edit),label:const Text('编辑选中')),
          OutlinedButton.icon(onPressed:current==null?null:()=>setState((){controls=controls.where((c)=>c.id!=current.id).toList();selected=null;dirty=true;}),icon:const Icon(Icons.delete_outline),label:const Text('删除选中')),
          TextButton(onPressed:()=>applyPreset(true),child:const Text('恢复经典布局')),
          TextButton(onPressed:()=>applyPreset(false),child:const Text('扩展布局')),
        ]),
        if(current!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text('选中：${current.label} · ${current.mode=='text'?'文本':'键盘'} · ${current.action}')),
        const SizedBox(height:16),
        const Text('推摇杆向前并按住疾跑。支持自动跳跃的版本首次使用预设疾跑键时会开启自动跳跃，可在游戏设置中关闭。先点游戏输入框，再点「键盘」写入。'),
        if(dirty) const Text('布局有未保存修改，请点击右上角保存。'),
      ])),
    );
  }
}
