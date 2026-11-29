import 'package:flutter_test/flutter_test.dart';
import '../lib/control_layout.dart';

void main() {
  test('key validator matches native supported ASCII keys', () {
    for (final key in ['q', ' Z ', '0', '9', 'SPACE', 'MOUSE_LEFT', 'ESCAPE']) {
      expect(supportedControlKey(key), true, reason: key);
    }
    for (final key in ['W', 'a', 'S', ' d ', '', 'QQ', 'F12', '中文', 'Q!', 'é']) {
      expect(supportedControlKey(key), false, reason: key);
    }
  });
  test('default layout keeps joystick movement separate', () {
    final items=decodeLayout(encodeRuntimeLayout(defaultControls()));
    expect(items.any((c)=>movementKeys.contains(c.action)),false);
    expect(items.any((c)=>c.action=='MOUSE_LEFT'),true);
    expect(items.any((c)=>c.action=='SPACE'),true);
    expect(items.map((c)=>c.action),containsAll(['SCROLL_UP','SCROLL_DOWN']));
  });
  test('legacy migration preserves custom key and saved text without WASD', () {
    final old=[
      const VirtualControl(id:'w',label:'W',action:'W'),
      const VirtualControl(id:'custom',label:'Q',action:'q',x:.8,y:.2,size:1.5),
      const VirtualControl(id:'text',label:'hello',action:'hello',mode:'text'),
    ];
    final migrated=loadControlLayout(null,encodeLayout(old));
    expect(migrated.any((c)=>c.id=='w'),false);
    expect(migrated.any((c)=>c.id=='text'),true);
    final runtime=decodeLayout(encodeRuntimeLayout(migrated));
    expect(runtime.any((c)=>c.id=='text'),false);
    final custom=runtime.singleWhere((c)=>c.id=='custom');
    expect(custom.action,'Q');
    expect(custom.size,1.5);
    expect(custom.x,closeTo(.737, .001));
  });
  test('saved v2 empty layout is respected', () {
    expect(loadControlLayout('[]',encodeLayout(defaultControls())),isEmpty);
  });
}
