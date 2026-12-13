import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/control_layout.dart';
void main() {
  test('custom text, key bindings and layout survive serialization', () {
    final control = const VirtualControl(id:'custom',label:'任意文字🙂',action:'你好 Minecraft',mode:'text').copyWith(x:2,y:-1,size:9);
    final decoded=decodeLayout(encodeLayout([control])).single;
    expect(decoded.label,'任意文字🙂');
    expect(decoded.action,'你好 Minecraft');
    expect(decoded.mode,'text');
    expect(decoded.x,1.0);
    expect(decoded.y,0.0);
    expect(decoded.size,1.6);
    expect(decodeLayout(encodeLayout(defaultControls())).length,8);
    expect(decodeLayout(encodeLayout(expandedControls())).length,10);
  });
}
