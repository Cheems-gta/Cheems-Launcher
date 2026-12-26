import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/control_layout.dart';
void main() {
  test('v4 keeps dimensions, stick and opacity without touching the legacy list', () {
    final old=encodeLayout(defaultControls());
    final buttons=decodeLayout(old);
    buttons[0]=buttons.first.copyWith(width:2.2,size:.8,opacity:.5);
    final doc=LayoutDocument(buttons,const StickSettings(.27,.63,1.25));
    final saved=LayoutDocument.read(doc.encode(runtime:true));
    expect(saved.controls.first.width,2.2);
    expect(saved.controls.first.size,.8);
    expect(saved.controls.first.opacity,.5);
    expect(saved.stick.x,.27);
    expect(saved.stick.move(-1,2).y,1);
    expect(saved.stick.size,1.25);
    expect(decodeLayout(old).first.width,1);
    expect(()=>LayoutDocument.read(LayoutDocument([buttons.first,buttons.first]).encode()),throwsFormatException);
  });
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
    expect(decodeLayout(encodeLayout(expandedControls())).length,9);
  });
}
