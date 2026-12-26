import 'dart:convert';

const layoutDocumentKey = 'cheems_controls_v4';
class StickSettings {
  final double x, y, size;
  const StickSettings([this.x=.17,this.y=.73,this.size=1]);
  StickSettings move(double dx, double dy)=>StickSettings(unit(x+dx),unit(y+dy),size);
  Map<String,double> toJson()=>{'x':x,'y':y,'size':size};
  factory StickSettings.fromJson(Map data)=>StickSettings(
    unit((data['x'] as num).toDouble()), unit((data['y'] as num).toDouble()),
    (data['size'] as num).clamp(.6,1.6).toDouble());
}

class LayoutDocument {
  final List<VirtualControl> controls;
  final StickSettings stick;
  const LayoutDocument(this.controls,[this.stick=const StickSettings()]);
  String encode({bool runtime=false})=>jsonEncode({
    'format':'cheems-4','stick':stick.toJson(),
    'buttons':jsonDecode(runtime?encodeRuntimeLayout(controls):encodeLayout(controls)),
  });
  factory LayoutDocument.read(String source) {
    final doc=jsonDecode(source);
    if(doc is! Map || doc['format']!='cheems-4' || doc['buttons'] is! List ||
       (doc['buttons'] as List).length>48) throw const FormatException('布局格式不正确');
    final buttons=decodeLayout(jsonEncode(doc['buttons']));
    final ids=<String>{};
    for(final c in buttons) {
      if(!ids.add(c.id) || c.id.isEmpty || c.label.length>48 ||
         (c.mode=='key' && !supportedControlAction(c.action))) {
        throw const FormatException('布局中存在重复或不支持的按键');
      }
    }
    return LayoutDocument(buttons,StickSettings.fromJson(doc['stick'] as Map));
  }
}

const controlStorageKey = 'virtual_controls_v3';
const previousControlStorageKey = 'virtual_controls_v2';
const legacyControlStorageKey = 'virtual_controls_v1';
const movementKeys = {'W','A','S','D'};
const specialControlKeys = {'SPACE','ESC','ESCAPE','KEYBOARD','SHIFT','CTRL','ALT','TAB','ENTER','BACKSPACE','MOUSE_LEFT','MOUSE_RIGHT','SCROLL_UP','SCROLL_DOWN'};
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
  return keys.length==1 || !keys.any((key)=>key.startsWith('SCROLL_') || key == 'KEYBOARD');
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

double unit(double n) => n.clamp(0.0, 1.0).toDouble();
class VirtualControl {
  final String id, label, action, mode;
  final double x, y, size;
  final double? buttonWidth;
  final double opacity;
  double get width => buttonWidth ?? size;
  final Map<String,int>? fclStyle;
  const VirtualControl({required this.id, required this.label, required this.action,
    this.mode = 'key', this.x = 0.5, this.y = 0.5, this.size = 1, this.buttonWidth, this.opacity=1, this.fclStyle});
  VirtualControl copyWith({String? label, String? action, String? mode, double? x, double? y, double? size, double? width, double? opacity}) =>
    VirtualControl(id: id, label: label ?? this.label, action: action ?? this.action,
      mode: mode ?? this.mode, buttonWidth:(width??buttonWidth)?.clamp(.65,3).toDouble(), opacity:(opacity??this.opacity).clamp(.15,1).toDouble(), fclStyle:fclStyle, x: unit(x ?? this.x), y: unit(y ?? this.y),
      size: (size ?? this.size).clamp(0.65, 1.6).toDouble());
  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'action': action, 'mode': mode, 'x': x, 'y': y, 'size': size, if(buttonWidth!=null)'width':width, if(opacity!=1)'opacity':opacity, if(fclStyle!=null)'fclStyle':normalizeFclButtonStyle(fclStyle)};
  factory VirtualControl.fromJson(Map<String, dynamic> j) => VirtualControl(
    id: j['id'] as String, label: j['label'] as String, action: j['action'] as String,
    mode: j['mode'] == 'text' ? 'text' : 'key',
    buttonWidth:(j['width'] as num?)?.clamp(.65,3).toDouble(), opacity:(j['opacity'] as num? ?? 1).clamp(.15,1).toDouble(),
    fclStyle:j['fclStyle']==null?null:normalizeFclButtonStyle(j['fclStyle']),
    x: unit((j['x'] as num).toDouble()), y: unit((j['y'] as num).toDouble()),
    size: (j['size'] as num).toDouble().clamp(0.65, 1.6).toDouble());
}
String encodeLayout(List<VirtualControl> controls) => jsonEncode(controls.map((c) => c.toJson()).toList());
List<VirtualControl> decodeLayout(String source) => (jsonDecode(source) as List)
  .map((j) => VirtualControl.fromJson(j as Map<String, dynamic>)).toList();
// Normalized centers from Cheems' original independent touch prototype.
const _keyboard = VirtualControl(id:'keyboard', label:'键盘', action:'KEYBOARD', x:.30, y:.09);
const _chat = VirtualControl(id:'chat', label:'聊天', action:'T', x:.70, y:.10);

List<VirtualControl> defaultControls() => [
  const VirtualControl(id:'pause', label:'Esc', action:'ESC', x:.08, y:.09),
  _keyboard,
  const VirtualControl(id:'sprint', label:'疾跑', action:'CTRL', x:.78, y:.48),
  const VirtualControl(id:'use', label:'交互', action:'MOUSE_RIGHT', x:.95, y:.51),
  const VirtualControl(id:'attack', label:'攻击', action:'MOUSE_LEFT', x:.86, y:.65),
  const VirtualControl(id:'inventory', label:'背包', action:'E', x:.78, y:.88),
  const VirtualControl(id:'jump', label:'跳跃', action:'SPACE', x:.86, y:.88),
  const VirtualControl(id:'sneak', label:'潜行', action:'SHIFT', x:.95, y:.88),
];

List<VirtualControl> expandedControls() => [
  const VirtualControl(id:'sprint', label:'疾跑', action:'CTRL', x:.78, y:.50),
  const VirtualControl(id:'sneak', label:'蹲', action:'SHIFT', x:.30, y:.88),
  const VirtualControl(id:'jump', label:'跳跃', action:'SPACE', x:.92, y:.77),
  const VirtualControl(id:'attack', label:'破坏', action:'MOUSE_LEFT', x:.92, y:.43),
  const VirtualControl(id:'use', label:'放置', action:'MOUSE_RIGHT', x:.80, y:.77),
  const VirtualControl(id:'inventory', label:'背包', action:'E', x:.92, y:.16),
  const VirtualControl(id:'pause', label:'暂停', action:'ESC', x:.08, y:.10),
  _chat,
  _keyboard,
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

List<VirtualControl> loadControlLayout(String? current, String? legacy, {String? saved}) {
  if (saved != null) return decodeLayout(saved);
  final controls = current != null ? decodeLayout(current) :
      legacy != null ? migrateLegacyLayout(decodeLayout(legacy)) : defaultControls();
  final oldSlots = controls.where((c) =>
      (c.id=='previousSlot' && c.action=='SCROLL_UP') ||
      (c.id=='nextSlot' && c.action=='SCROLL_DOWN')).toList();
  final kept = controls.where((c)=>!oldSlots.contains(c)).toList();
  // Only upgrade intact presets. A deliberate deletion, empty layout, moved
  // control or imported binding must not be replaced by an unrelated preset.
  final preset = expandedControls();
  if (kept.length == preset.length - 1 &&
      encodeLayout(kept) == encodeLayout(preset.sublist(0, preset.length - 1))) {
    return preset;
  }
  return kept;
}

String encodeRuntimeLayout(List<VirtualControl> controls) {
  final active = controls.where((c) => c.mode == 'key' && supportedControlAction(c.action)).toList();
  if (active.length > 48) throw const FormatException('Too many active controls');
  for (final c in active) {
    if (c.label.length > 48 || !c.x.isFinite || !c.y.isFinite || !c.size.isFinite) {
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
  for (final group in document['viewGroups']) {
    final data = group['viewData'];
    if (data is! Map) continue;
    final directions = data['directionList'];
    if (directions is List) skipped += directions.length;
    for (final button in data['buttonList'] ?? const []) {
      final base = button['baseInfo'];
      final event = button['event']?['pressEvent'];
      final codes = event?['outputKeycodes'];
      final mapped = codes is List && codes.isNotEmpty && codes.length<=8
          ? codes.map((code)=>_fclKeys[code]).toList() : <String?>[];
      final key = mapped.isNotEmpty && mapped.every((k)=>k!=null)
          ? mapped.cast<String>().join('+') : null;
      if (group['visibility'] == 'GONE' || group['visibility'] == 'INVISIBLE' ||
          key == null || !supportedControlAction(key) || base is! Map || controls.length >= 48 ||
          event?['autoKeep']==true || event?['autoClick']==true) { skipped++; continue; }
      double dimension(String axis) {
        if (base['sizeType'] == 'ABSOLUTE') return (base['absolute$axis'] as num).toDouble();
        final part = base['percentage$axis'];
        return (part['reference'] == 'SCREEN_HEIGHT' ? height : width) * (part['size'] as num) / 1000;
      }
      final w = dimension('Width'), h = dimension('Height');
      final x = (base['xPosition'] as num) / 1000, y = (base['yPosition'] as num) / 1000;
      final label = button['text']?.toString() ?? key;
      controls.add(VirtualControl(id:'fcl-${controls.length}', label:label.length > 48 ? key : label, action:key,
        fclStyle:styles[button['style']] ?? defaultFclButtonStyle)
        .copyWith(x:(x*(width-w)+w/2)/width, y:(y*(height-h)+h/2)/height, width:w/(.15*height), size:h/(.15*height)));
    }
  }
  if (controls.isEmpty) throw const FormatException('此布局没有可导入的普通按键或组合键');
  return (controls:controls, skipped:skipped);
}
