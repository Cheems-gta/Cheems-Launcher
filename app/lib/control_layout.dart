import 'dart:convert';

const controlStorageKey = 'virtual_controls_v2';
const legacyControlStorageKey = 'virtual_controls_v1';
const movementKeys = {'W','A','S','D'};
const specialControlKeys = {'SPACE','ESC','ESCAPE','SHIFT','CTRL','ALT','TAB','ENTER','BACKSPACE','MOUSE_LEFT','MOUSE_RIGHT','SCROLL_UP','SCROLL_DOWN'};
bool supportedControlKey(String action) {
  final key = action.trim().toUpperCase();
  if (movementKeys.contains(key)) return false;
  if (specialControlKeys.contains(key)) return true;
  if (key.length != 1) return false;
  final code = key.codeUnitAt(0);
  return (code >= 65 && code <= 90) || (code >= 48 && code <= 57);
}

// FCL pressEvent.outputKeycodes is an ordered list. Store it in the existing
// layout action field as a '+' separated chord, retaining single-key saves.
List<String> controlActionKeys(String action) =>
    action.split('+').map((part)=>part.trim().toUpperCase()).toList();
bool supportedControlAction(String action) {
  final keys=controlActionKeys(action);
  if(keys.isEmpty || keys.length>8 || keys.toSet().length!=keys.length ||
      !keys.every(supportedControlKey)) return false;
  // Wheel events are one-shot actions rather than held chord keys.
  return keys.length==1 || !keys.any((key)=>key.startsWith('SCROLL_'));
}

// FCL ControlButtonStyle field names and units (colors are signed ARGB,
// stroke and radius are tenths of a dp, text size is sp).
const defaultFclButtonStyle = <String,int>{
  'textColor':-1,'textSize':12,'strokeColor':-12303292,'strokeWidth':10,
  'cornerRadius':100,'fillColor':0,'textColorPressed':-1,'textSizePressed':12,
  'strokeColorPressed':-12303292,'strokeWidthPressed':10,
  'cornerRadiusPressed':100,'fillColorPressed':-3355444,
};
Map<String,int> normalizeFclButtonStyle(dynamic raw) {
  final result=Map<String,int>.of(defaultFclButtonStyle);
  if(raw is! Map)return result;
  for(final key in result.keys.toList()) {
    final n=raw[key];
    if(n is! int)continue;
    if(key.contains('Color')) {
      if(n>=-2147483648 && n<=4294967295)result[key]=n.toSigned(32);
    } else if(key.startsWith('textSize')) {
      result[key]=n.clamp(1,96).toInt();
    } else {
      result[key]=n.clamp(0,1000).toInt();
    }
  }
  return result;
}

// FCL RockerStyle uses permille for size/corners, tenths of dp for strokes.
const defaultFclRockerStyle=<String,int>{
  'rockerSize':400,'bgCornerRadius':500,'bgStrokeWidth':20,'bgStrokeColor':-12303292,'bgFillColor':0,
  'rockerCornerRadius':500,'rockerStrokeWidth':10,'rockerStrokeColor':-12303292,'rockerFillColor':-7829368,
};
Map<String,int> normalizeFclRockerStyle(dynamic raw) {
  final result=Map<String,int>.of(defaultFclRockerStyle);
  if(raw is! Map)return result;
  for(final key in result.keys.toList()){
    final n=raw[key];
    if(n is! int)continue;
    if(key.contains('Color')){
      if(n>=-2147483648&&n<=4294967295)result[key]=n.toSigned(32);
    }else if(key=='rockerSize'){
      result[key]=n.clamp(100,900).toInt();
    }else if(key.endsWith('CornerRadius')){
      result[key]=n.clamp(0,500).toInt();
    }else{
      result[key]=n.clamp(0,1000).toInt();
    }
  }
  return result;
}

double unit(double n) => n.clamp(0.0, 1.0).toDouble();
bool validFclExtent(double? n) => n!=null && n.isFinite && n>=.001 && n<=1;

// FCL view group bindings use groupId, groupId:show and groupId:hide.
bool validGroupId(String id)=>id.isNotEmpty&&id.length<=80&&!id.contains(':');
String fclVisibility(dynamic value)=>value=='IN_GAME'?'IN_GAME':value=='MENU'?'MENU':'ALWAYS';
bool validGroupBinding(String value){
  final parts=value.split(':');
  return parts.length<=2&&validGroupId(parts.first)&&(parts.length==1||parts.last=='show'||parts.last=='hide');
}
class VirtualControl {
  final String id, label, action, mode, groupId, groupName, visibility;
  final bool groupVisible;
  final List<String> groupBindings;
  final double x, y, size;
  // Imported FCL dimensions normalized to the import screen; null retains legacy square sizing.
  final double? fclWidth, fclHeight;
  final Map<String,int>? fclStyle, fclRockerStyle;
  const VirtualControl({required this.id, required this.label, required this.action,
    this.mode = 'key', this.groupId='', this.groupName='', this.visibility='ALWAYS', this.groupVisible=true, this.groupBindings=const [], this.x = 0.5, this.y = 0.5, this.size = 1, this.fclStyle, this.fclRockerStyle, this.fclWidth, this.fclHeight});
  double halfWidth(double width,double fallback) => fclWidth==null?fallback*size:(width*fclWidth!*size/2).clamp(0.0,width/2).toDouble();
  double halfHeight(double height,double fallback) => fclHeight==null?fallback*size:(height*fclHeight!*size/2).clamp(0.0,height/2).toDouble();
  VirtualControl copyWith({String? label, String? action, String? mode, double? x, double? y, double? size,
    String? groupId,String? groupName,String? visibility,bool? groupVisible,List<String>? groupBindings}) =>
    VirtualControl(id: id, label: label ?? this.label, action: action ?? this.action,
      mode: mode ?? this.mode, groupId:groupId??this.groupId, groupName:groupName??this.groupName, visibility:visibility??this.visibility, groupVisible:groupVisible??this.groupVisible, groupBindings:groupBindings??this.groupBindings, fclStyle:fclStyle, fclRockerStyle:fclRockerStyle, fclWidth:fclWidth, fclHeight:fclHeight, x: unit(x ?? this.x), y: unit(y ?? this.y),
      size: (size ?? this.size).clamp(0.65, 1.6).toDouble());
  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'action': action, 'mode': mode, 'x': x, 'y': y, 'size': size, if(groupId.isNotEmpty)'groupId':groupId, if(groupName.isNotEmpty)'groupName':groupName, if(!groupVisible)'groupVisible':false, if(visibility!='ALWAYS')'visibility':visibility, if(groupBindings.isNotEmpty)'groupBindings':groupBindings, if(fclWidth!=null)'fclWidth':fclWidth, if(fclHeight!=null)'fclHeight':fclHeight, if(fclStyle!=null)'fclStyle':normalizeFclButtonStyle(fclStyle), if(fclRockerStyle!=null)'fclRockerStyle':normalizeFclRockerStyle(fclRockerStyle)};
  factory VirtualControl.fromJson(Map<String, dynamic> j) => VirtualControl(
    id: j['id'] as String, label: j['label'] as String, action: j['action'] as String,
    mode: j['mode'] == 'text' ? 'text' : j['mode']=='direction' ? 'direction' : 'key',
    groupId:j['groupId'] as String? ?? '', groupName:j['groupName'] as String? ?? '',
    groupVisible:j['groupVisible']!=false, visibility:fclVisibility(j['visibility']),
    groupBindings:(j['groupBindings'] as List? ?? const []).cast<String>().toList(),
    fclWidth:(j['fclWidth'] as num?)?.toDouble(), fclHeight:(j['fclHeight'] as num?)?.toDouble(),
    fclRockerStyle:j['fclRockerStyle']==null?null:normalizeFclRockerStyle(j['fclRockerStyle']),
    fclStyle:j['fclStyle']==null?null:normalizeFclButtonStyle(j['fclStyle']),
    x: unit((j['x'] as num).toDouble()), y: unit((j['y'] as num).toDouble()),
    size: (j['size'] as num).toDouble().clamp(0.65, 1.6).toDouble());
}
// Adapter of FCL EditViewGroupDialog / ViewManager group editing semantics.
// This flat storage represents nonempty groups by their member controls.
class ControlGroupInfo {
  final String id,name;
  final bool visible;
  const ControlGroupInfo(this.id,this.name,this.visible);
}
List<ControlGroupInfo> controlGroups(List<VirtualControl> controls) {
  final result=<String,ControlGroupInfo>{};
  for(final c in controls){
    if(c.groupId.isNotEmpty)result.putIfAbsent(c.groupId,()=>ControlGroupInfo(c.groupId,c.groupName.isEmpty?c.groupId:c.groupName,c.groupVisible));
  }
  return result.values.toList();
}
List<VirtualControl> assignControlGroup(List<VirtualControl> controls,VirtualControl selected,{
  required String groupId,required String groupName,required bool groupVisible,required String visibility
}) {
  final name=groupName.trim();
  if(groupId.isNotEmpty){
    if(!validGroupId(groupId)||name.isEmpty||name.length>80||
        controlGroups(controls).any((g)=>g.id!=groupId&&g.name==name)){
      throw const FormatException('分组名称不能为空、重复或超过80字');
    }
  }
  if(visibility!='ALWAYS'&&visibility!='IN_GAME'&&visibility!='MENU')throw const FormatException('无效显示规则');
  if(selected.mode=='direction'&&visibility=='MENU')throw const FormatException('摇杆暂不支持仅菜单显示');
  final value=selected.copyWith(groupId:groupId,groupName:groupId.isEmpty?'':name,
    groupVisible:groupId.isEmpty?true:groupVisible,visibility:visibility);
  final result=<VirtualControl>[];
  var replaced=false;
  for(final c in controls){
    if(c.id==selected.id){result.add(value);replaced=true;}
    else if(groupId.isNotEmpty&&c.groupId==groupId){result.add(c.copyWith(groupName:name,groupVisible:groupVisible));}
    else {result.add(c);}
  }
  if(!replaced)result.add(value);
  return result;
}

const defaultDirectionControl=VirtualControl(id:'direction',label:'摇杆',action:'WASD',mode:'direction',x:.15,y:.75);
VirtualControl directionControl(List<VirtualControl> controls) => controls.firstWhere((c)=>c.mode=='direction',orElse:()=>defaultDirectionControl);
double directionRadius(VirtualControl c,double w,double h) => ((c.fclHeight==null ? (w*.09<h*.18?w*.09:h*.18) : h*c.fclHeight!/2)*c.size).clamp(0.0,(w<h?w:h)/2).toDouble();
String encodeLayout(List<VirtualControl> controls) => jsonEncode(controls.map((c) => c.toJson()).toList());
List<VirtualControl> decodeLayout(String source) => (jsonDecode(source) as List)
  .map((j) => VirtualControl.fromJson(j as Map<String, dynamic>)).toList();
List<VirtualControl> defaultControls() => [
  const VirtualControl(id:'sneak', label:'蹲', action:'SHIFT', x:.30, y:.88),
  const VirtualControl(id:'jump', label:'跳跃', action:'SPACE', x:.92, y:.77),
  const VirtualControl(id:'attack', label:'破坏', action:'MOUSE_LEFT', x:.92, y:.43),
  const VirtualControl(id:'use', label:'放置', action:'MOUSE_RIGHT', x:.80, y:.77),
  const VirtualControl(id:'inventory', label:'背包', action:'E', x:.92, y:.16),
  const VirtualControl(id:'pause', label:'暂停', action:'ESC', x:.08, y:.10),
  const VirtualControl(id:'previousSlot', label:'上一格', action:'SCROLL_UP', x:.43, y:.82),
  const VirtualControl(id:'nextSlot', label:'下一格', action:'SCROLL_DOWN', x:.57, y:.82),
  const VirtualControl(id:'chat', label:'聊天', action:'T', x:.70, y:.10),
];

// v1 positions were relative to the remaining rectangle, not its center.
List<VirtualControl> migrateLegacyLayout(List<VirtualControl> old) {
  final result = old.where((c) => c.mode != 'key' || !movementKeys.contains(c.action.trim().toUpperCase()))
    .map((c) => c.copyWith(x: .07*c.size+c.x*(1-.14*c.size),
      y: .12*c.size+c.y*(1-.24*c.size))).toList();
  for (final control in defaultControls()) {
    if (!result.any((c) => c.id == control.id || (c.mode == 'key' && c.action.trim().toUpperCase() == control.action))) {
      result.add(control);
    }
  }
  return result;
}

List<VirtualControl> loadControlLayout(String? current, String? legacy) =>
  current != null ? decodeLayout(current) : legacy != null ? migrateLegacyLayout(decodeLayout(legacy)) : defaultControls();

String encodeRuntimeLayout(List<VirtualControl> controls) {
  final directions=controls.where((c)=>c.mode=='direction').toList();
  if(directions.length>1 || directions.any((c)=>c.action!='WASD')) throw const FormatException('Only one WASD direction control is supported');
  final active = controls.where((c) => c.mode=='direction' || (c.mode == 'key' && (supportedControlAction(c.action)||(c.action=='GROUP'&&c.groupBindings.isNotEmpty)))).toList();
  if (active.length-directions.length > 48) throw const FormatException('Too many active controls');
  final initialGroups=<String,bool>{};
  for (final c in active) {
    if(c.groupId.isNotEmpty){
      if(!validGroupId(c.groupId)||(initialGroups.containsKey(c.groupId)&&initialGroups[c.groupId]!=c.groupVisible)) throw const FormatException('Invalid group');
      initialGroups[c.groupId]=c.groupVisible;
    }
    if(c.groupBindings.length>16||!c.groupBindings.every(validGroupBinding))throw const FormatException('Invalid group binding');
    if (c.label.length > 48 || !c.x.isFinite || !c.y.isFinite || !c.size.isFinite ||
        ((c.fclWidth!=null || c.fclHeight!=null) && (!validFclExtent(c.fclWidth)||!validFclExtent(c.fclHeight)))) {
      throw const FormatException('Invalid control');
    }
  }
  return encodeLayout(active.map((c) => c.copyWith(action:controlActionKeys(c.action).join('+'))).toList());
}

const _fclKeys = <int,String>{
  1: 'ESC',
  2: '1',
  3: '2',
  4: '3',
  5: '4',
  6: '5',
  7: '6',
  8: '7',
  9: '8',
  10: '9',
  11: '0',
  14: 'BACKSPACE',
  15: 'TAB',
  16: 'Q',
  18: 'E',
  19: 'R',
  20: 'T',
  21: 'Y',
  22: 'U',
  23: 'I',
  24: 'O',
  25: 'P',
  28: 'ENTER',
  29: 'CTRL',
  33: 'F',
  34: 'G',
  35: 'H',
  36: 'J',
  37: 'K',
  38: 'L',
  42: 'SHIFT',
  44: 'Z',
  45: 'X',
  46: 'C',
  47: 'V',
  48: 'B',
  49: 'N',
  50: 'M',
  56: 'ALT',
  57: 'SPACE',
  1000: 'MOUSE_LEFT',
  1002: 'MOUSE_RIGHT',
  1003: 'SCROLL_UP',
  1004: 'SCROLL_DOWN',
};

({List<VirtualControl> controls, int skipped}) parseFclLayout(dynamic document, double width, double height) {
  if (document is! Map || document['viewGroups'] is! List) throw const FormatException('请选择 FCL 控制布局 JSON');
  if(!width.isFinite||!height.isFinite||width<=0||height<=0) throw const FormatException('Invalid screen dimensions');
  final controls = <VirtualControl>[];
  final styles=<String,Map<String,int>>{};
  final rawStyles=document['buttonStyles'];
  if(rawStyles is List) {
    for(final style in rawStyles) {
      if(style is Map && style['name'] is String) {
        styles[style['name'] as String]=normalizeFclButtonStyle(style);
      }
    }
  }
  var skipped = 0;
  var hasDirection=false;
  final rockerStyles=<String,Map<String,int>>{};
  final rawDirections=document['directionStyles'];
  if(rawDirections is List){
    for(final style in rawDirections){
      if(style is Map && style['name'] is String && style['styleType']=='ROCKER'){
        rockerStyles[style['name'] as String]=normalizeFclRockerStyle(style['rockerStyle']);
      }
    }
  }
  var groupIndex=0;
  for (final group in document['viewGroups']) {
    final groupId=group['id'] is String&&validGroupId(group['id'] as String)?group['id'] as String:'fcl-group-${groupIndex++}';
    final groupName=(group['name']?.toString()??'');
    final visible=group['visibility']!='GONE'&&group['visibility']!='INVISIBLE';
    final data = group['viewData'];
    if (data is! Map) continue;
    final directions = data['directionList'];
    if (directions is List) {
      for(final direction in directions) {
        if(direction is! Map || hasDirection) {skipped++;continue;}
        final base=direction['baseInfo'], event=direction['event'];
        bool single(dynamic keys,int code)=>keys is List && keys.length==1 && keys.first==code;
        if(base is! Map || event is! Map || base['visibilityType']=='MENU' ||
            !single(event['upKeycode'],17)||!single(event['downKeycode'],31)||
            !single(event['leftKeycode'],30)||!single(event['rightKeycode'],32)) {skipped++;continue;}
        // FCL ControlDirection.getSize uses width alone for a square control.
        final part=base['percentageWidth'];
        final double d;
        if(base['sizeType']=='ABSOLUTE' && base['absoluteWidth'] is num) {
          d=(base['absoluteWidth'] as num).toDouble();
        } else if(part is Map && part['size'] is num) {
          d=(part['reference']=='SCREEN_HEIGHT'?height:width)*(part['size'] as num)/1000;
        } else {skipped++;continue;}
        if(!validFclExtent(d/width)||!validFclExtent(d/height)||
            base['xPosition'] is! num||base['yPosition'] is! num) {skipped++;continue;}
        final x=(base['xPosition'] as num)/1000,y=(base['yPosition'] as num)/1000;
        controls.add(VirtualControl(id:'direction',label:'摇杆',action:'WASD',mode:'direction',
          groupId:groupId,groupName:groupName,groupVisible:visible,visibility:fclVisibility(base['visibilityType']),
          fclWidth:d/width,fclHeight:d/height,fclRockerStyle:rockerStyles[direction['style']]).copyWith(x:(x*(width-d)+d/2)/width,y:(y*(height-d)+d/2)/height));
        hasDirection=true;
      }
    }
    for (final button in data['buttonList'] ?? const []) {
      final base = button['baseInfo'];
      final event = button['event']?['pressEvent'];
      final codes = event?['outputKeycodes'];
      final mapped = codes is List && codes.isNotEmpty && codes.length<=8
          ? codes.map((code)=>_fclKeys[code]).toList() : <String?>[];
      final binds=event?['bindViewGroup'];
      final bindings=binds is List?binds.whereType<String>().where(validGroupBinding).take(16).toList():<String>[];
      final key = mapped.isNotEmpty && mapped.every((k)=>k!=null)
          ? mapped.cast<String>().join('+') : ((codes==null||(codes is List&&codes.isEmpty))&&bindings.isNotEmpty?'GROUP':null);
      if (key == null || (!supportedControlAction(key)&&key!='GROUP') || base is! Map || controls.length-(hasDirection?1:0) >= 48 ||
          event?['autoKeep']==true || event?['autoClick']==true) { skipped++; continue; }
      double dimension(String axis) {
        if (base['sizeType'] == 'ABSOLUTE') return (base['absolute$axis'] as num).toDouble();
        final part = base['percentage$axis'];
        return (part['reference'] == 'SCREEN_HEIGHT' ? height : width) * (part['size'] as num) / 1000;
      }
      final w = dimension('Width'), h = dimension('Height');
      if(!validFclExtent(w/width)||!validFclExtent(h/height)){skipped++;continue;}
      final x = (base['xPosition'] as num) / 1000, y = (base['yPosition'] as num) / 1000;
      final label = button['text']?.toString() ?? key;
      controls.add(VirtualControl(id:'fcl-${controls.length}', label:label.length > 48 ? key : label, action:key,
        groupId:groupId,groupName:groupName,groupVisible:visible,visibility:fclVisibility(base['visibilityType']),groupBindings:bindings,
        fclStyle:styles[button['style']] ?? defaultFclButtonStyle, fclWidth:w/width, fclHeight:h/height)
        .copyWith(x:(x*(width-w)+w/2)/width, y:(y*(height-h)+h/2)/height));
    }
  }
  if (controls.isEmpty) throw const FormatException('此布局没有可导入的普通按键、组合键或 WASD 方向控件');
  return (controls:controls, skipped:skipped);
}
