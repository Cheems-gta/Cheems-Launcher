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

double unit(double n) => n.clamp(0.0, 1.0).toDouble();
class VirtualControl {
  final String id, label, action, mode;
  final double x, y, size;
  const VirtualControl({required this.id, required this.label, required this.action,
    this.mode = 'key', this.x = 0.5, this.y = 0.5, this.size = 1});
  VirtualControl copyWith({String? label, String? action, String? mode, double? x, double? y, double? size}) =>
    VirtualControl(id: id, label: label ?? this.label, action: action ?? this.action,
      mode: mode ?? this.mode, x: unit(x ?? this.x), y: unit(y ?? this.y),
      size: (size ?? this.size).clamp(0.65, 1.6).toDouble());
  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'action': action, 'mode': mode, 'x': x, 'y': y, 'size': size};
  factory VirtualControl.fromJson(Map<String, dynamic> j) => VirtualControl(
    id: j['id'] as String, label: j['label'] as String, action: j['action'] as String,
    mode: j['mode'] == 'text' ? 'text' : 'key',
    x: unit((j['x'] as num).toDouble()), y: unit((j['y'] as num).toDouble()),
    size: (j['size'] as num).toDouble().clamp(0.65, 1.6).toDouble());
}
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
  final active = controls.where((c) => c.mode == 'key' && supportedControlKey(c.action)).toList();
  if (active.length > 48) throw const FormatException('Too many active controls');
  for (final c in active) {
    if (c.label.length > 48 || !c.x.isFinite || !c.y.isFinite || !c.size.isFinite) {
      throw const FormatException('Invalid control');
    }
  }
  return encodeLayout(active.map((c) => c.copyWith(action:c.action.trim().toUpperCase())).toList());
}
