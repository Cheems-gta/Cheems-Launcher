import 'dart:convert';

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
  const VirtualControl(id:'w', label:'W', action:'W', x:.15, y:.48),
  const VirtualControl(id:'a', label:'A', action:'A', x:.01, y:.78),
  const VirtualControl(id:'s', label:'S', action:'S', x:.15, y:.78),
  const VirtualControl(id:'d', label:'D', action:'D', x:.29, y:.78),
  const VirtualControl(id:'jump', label:'跳跃', action:'SPACE', x:.95, y:.78),
  const VirtualControl(id:'inventory', label:'背包', action:'E', x:.95, y:.05),
  const VirtualControl(id:'chat', label:'聊天', action:'T', x:.65, y:.05),
];
