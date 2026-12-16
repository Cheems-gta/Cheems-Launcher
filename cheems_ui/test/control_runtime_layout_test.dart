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
    expect(items.map((c)=>c.label),['Esc','键盘','疾跑','交互','攻击','背包','跳跃','潜行']);
    expect(items.map((c)=>c.action),['ESC','KEYBOARD','CTRL','MOUSE_RIGHT','MOUSE_LEFT','E','SPACE','SHIFT']);
    expect(supportedControlAction('KEYBOARD+CTRL'),isFalse);
    final stored=loadControlLayout(encodeLayout(expandedControls()),null);
    expect(stored.any((c)=>c.action.startsWith('SCROLL_')),isFalse);
    final legacy=[...expandedControls().take(8),
      const VirtualControl(id:'previousSlot',label:'上一格',action:'SCROLL_UP'),
      const VirtualControl(id:'nextSlot',label:'下一格',action:'SCROLL_DOWN')];
    expect(encodeLayout(loadControlLayout(encodeLayout(legacy),null)),encodeLayout(expandedControls()));
    legacy.add(const VirtualControl(id:'mine',label:'自定义',action:'Q'));
    expect(loadControlLayout(encodeLayout(legacy),null).last.action,'Q');
    expect(stored.any((c)=>c.action=='KEYBOARD'),isTrue);
    for (final aspect in [4/3,16/9,20/9]) {
      final side = aspect*.072 < .11 ? aspect*.072 : .11;
      for (final a in items) {
        for (final b in items.where((b) => a != b)) {
          expect((a.x-b.x).abs()*aspect >= side || (a.y-b.y).abs() >= side, isTrue);
        }
      }
    }
  });
  test('old presets keep all positions and expose the keyboard only once', () {
    for (final preset in [defaultControls(),expandedControls()]) {
      final old=preset.take(8).toList();
      final updated=loadControlLayout(encodeLayout(old),null);
      expect(encodeLayout(updated.take(8).toList()),encodeLayout(old));
      expect(encodeLayout(loadControlLayout(encodeLayout(updated),null)),encodeLayout(updated));
      final active=decodeLayout(encodeRuntimeLayout(updated));
      expect(active.where((c)=>c.action=='KEYBOARD'),hasLength(1));
      expect(active.any((c)=>c.action=='T'),preset.length==9);
      expect(encodeLayout(loadControlLayout(null,null,saved:encodeLayout(old))),encodeLayout(old));
      old[0]=old.first.copyWith(x:.19);
      expect(encodeLayout(loadControlLayout(encodeLayout(old),null)),encodeLayout(old));
    }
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
  test('FCL press chords survive encoding and keep order', () {
    for(final action in ['CTRL+Q','shift + e','ALT+MOUSE_LEFT']) {
      expect(supportedControlAction(action),true,reason:action);
    }
    for(final action in ['CTRL+CTRL','Q++E','CTRL+SCROLL_UP','CTRL+W','CTRL+F12']) {
      expect(supportedControlAction(action),false,reason:action);
    }
    final item=const VirtualControl(id:'combo',label:'combo',action:'ctrl + q');
    expect(decodeLayout(encodeRuntimeLayout([item])).single.action,'CTRL+Q');
  });
  test('FCL button outputKeycodes list imported without discarding multi-key output', () {
    Map<String,dynamic> button(List<int> keys,{bool autoKeep=false})=> {
      'text':'combo',
      'baseInfo':{'sizeType':'ABSOLUTE','absoluteWidth':50,'absoluteHeight':50,
          'xPosition':800,'yPosition':750},
      'event':{'pressEvent':{'outputKeycodes':keys,'autoKeep':autoKeep}}
    };
    final result=parseFclLayout({'viewGroups':[{'visibility':'VISIBLE','viewData':{
      'buttonList':[button([29,16]),button([16,99999]),button([16,16]),button([16],autoKeep:true)]
    }}]},800,400);
    expect(result.controls.single.action,'CTRL+Q');
    expect(result.skipped,3);
  });
  test('FCL named normal and pressed styles survive import and runtime encoding', () {
    final imported=parseFclLayout({
      'buttonStyles':[{'name':'Custom','fillColor':0x80112233,'fillColorPressed':-65536,
        'strokeWidth':25,'cornerRadius':80,'textColorPressed':-16711936,'textSizePressed':16}],
      'viewGroups':[{'visibility':'VISIBLE','viewData':{'buttonList':[{
        'text':'Q','style':'Custom','baseInfo':{'sizeType':'ABSOLUTE',
          'absoluteWidth':50,'absoluteHeight':50,'xPosition':500,'yPosition':500},
        'event':{'pressEvent':{'outputKeycodes':[16]}}
      }]}}]
    },800,400).controls.single;
    final saved=decodeLayout(encodeRuntimeLayout([imported.copyWith(x:.6)])).single;
    expect(saved.fclStyle!['fillColor'],0x80112233.toSigned(32));
    expect(saved.fclStyle!['fillColorPressed'],-65536);
    expect(saved.fclStyle!['strokeWidth'],25);
    expect(saved.fclStyle!['textSizePressed'],16);
    expect(saved.fclStyle!['textColorPressed'],-16711936);
    expect(saved.fclStyle!['cornerRadius'],80);
    expect(saved.fclStyle!['textSize'],12);
    expect(normalizeFclButtonStyle({'textSize':999,'strokeWidth':-3,'fillColor':'bad'}),
      containsPair('textSize',96));
    expect(normalizeFclButtonStyle({'strokeWidth':-3})['strokeWidth'],0);
  });
  test('saved v2 empty layout is respected', () {
    expect(loadControlLayout('[]',encodeLayout(defaultControls())),isEmpty);
  });
}
