import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'control_layout.dart';

class ControlsEditor extends StatefulWidget {
  const ControlsEditor({super.key});
  @override
  State<ControlsEditor> createState() => _ControlsEditorState();
}
class _ControlsEditorState extends State<ControlsEditor> {
  static const storageKey = 'virtual_controls_v1';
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
      final raw = prefs.getString(storageKey);
      final loaded = raw == null ? defaultControls() : decodeLayout(raw);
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
  void replace(VirtualControl value) {
    setState(() {
      controls = controls.map((c) => c.id == value.id ? value : c).toList();
      dirty = true;
    });
  }
  Future<void> edit(VirtualControl? original) async {
    final label = TextEditingController(text: original?.label ?? '');
    final action = TextEditingController(text: original?.action ?? '');
    String mode = original?.mode ?? 'key';
    double size = original?.size ?? 1;
    final result = await showDialog<VirtualControl>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, change) => AlertDialog(
        title: Text(original == null ? '新增虚拟按键' : '编辑虚拟按键'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: label, decoration: const InputDecoration(labelText: '方框文字（任意文字）')),
          const SizedBox(height: 12),
          DropdownButton<String>(value: mode, isExpanded: true,
            items: const [DropdownMenuItem(value:'key',child:Text('键盘按键')), DropdownMenuItem(value:'text',child:Text('输入文字'))],
            onChanged:(v) { if (v != null) change(() => mode=v); }),
          TextField(controller:action, maxLines: mode == 'text' ? 3 : 1,
            decoration: InputDecoration(labelText: mode == 'key' ? '键名（如 W、SPACE、ESC）' : '要输入的任意文字')),
          const SizedBox(height: 12), Text('大小 ${(size*100).round()}%'),
          Slider(value:size,min:.65,max:1.6,onChanged:(v)=>change(()=>size=v)),
          const Text('当前仅保存动作配置，不会向游戏发送按键。'),
        ])),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),
          FilledButton(onPressed:(){
            final base = original ?? VirtualControl(id:'custom-${DateTime.now().microsecondsSinceEpoch}-${counter++}', label:'',action:'');
            Navigator.pop(ctx,base.copyWith(label:label.text, action:action.text,mode:mode,size:size));
          },child:const Text('确定'))
        ],
      )));
    // Dialog exit animation may briefly retain its text fields.
    WidgetsBinding.instance.addPostFrameCallback((_) { label.dispose(); action.dispose(); });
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
        TextButton.icon(onPressed:loading||saving?null:save,icon:const Icon(Icons.save_outlined),label:Text(dirty?'保存*':'保存')),
      ]),
      body: loading ? const Center(child:CircularProgressIndicator()) : SafeArea(child: ListView(padding:const EdgeInsets.all(16),children:[
        const Text('拖动方框移动位置，点击选中，双击编辑。布局按相对坐标保存。'),
        if(warning!=null) Text(warning!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
        const SizedBox(height:12),
        Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:AspectRatio(aspectRatio:16/9,child:
          LayoutBuilder(builder:(context,limits){
            final w=limits.maxWidth,h=limits.maxHeight;
            return Container(clipBehavior:Clip.hardEdge,decoration:BoxDecoration(color:const Color(0xff19283b),borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white24)),
              child:Stack(children:[
                const Center(child:Icon(Icons.add,size:26,color:Colors.white24)),
                for(final c in controls)
                  Positioned(key:ValueKey(c.id),left:c.x*(w-w*.14*c.size),top:c.y*(h-h*.24*c.size),width:w*.14*c.size,height:h*.24*c.size,
                    child:GestureDetector(
                      onTap:()=>setState(()=>selected=c.id),
                      onDoubleTap:(){setState(()=>selected=c.id);edit(c);},
                      onPanStart:(_)=>setState(()=>selected=c.id),
                      onPanUpdate:(d){
                        final latest=controls.firstWhere((item)=>item.id==c.id);
                        replace(latest.copyWith(x:latest.x+d.delta.dx/(w-w*.14*c.size),y:latest.y+d.delta.dy/(h-h*.24*c.size)));
                      },
                      child:Container(alignment:Alignment.center,padding:const EdgeInsets.all(2),
                        decoration:BoxDecoration(color:const Color(0xff47617c).withAlpha(185),borderRadius:BorderRadius.circular(4),
                          border:Border.all(color:selected==c.id?Colors.lightBlueAccent:Colors.white54,width:selected==c.id?2:1)),
                        child:Text(c.label,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,maxLines:2,
                          style:const TextStyle(fontSize:13,color:Colors.white))),
                    )),
              ]));
          })))),
        const SizedBox(height:16),
        Wrap(spacing:8,runSpacing:8,children:[
          FilledButton.icon(onPressed:()=>edit(null),icon:const Icon(Icons.add),label:const Text('新增方框')),
          OutlinedButton.icon(onPressed:current==null?null:()=>edit(current),icon:const Icon(Icons.edit),label:const Text('编辑选中')),
          OutlinedButton.icon(onPressed:current==null?null:()=>setState((){controls=controls.where((c)=>c.id!=current.id).toList();selected=null;dirty=true;}),icon:const Icon(Icons.delete_outline),label:const Text('删除选中')),
          TextButton(onPressed:() async {
            final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('恢复默认布局？'),content:const Text('当前编辑内容将被替换，保存后生效。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('恢复'))]));
            if(mounted&&confirmed==true)setState((){controls=defaultControls();selected=null;dirty=true;});
          },child:const Text('恢复默认')),
        ]),
        if(current!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text('选中：${current.label} · ${current.mode=='text'?'文本':'键盘'} · ${current.action}')),
        const SizedBox(height:16),
        const Text('编辑预览：尚未接入 Minecraft 运行层。按键和任意文字动作目前只作为配置保存。'),
        if(dirty) const Text('布局有未保存修改，请点击右上角保存。'),
      ])),
    );
  }
}
