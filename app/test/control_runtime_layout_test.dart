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
  test('FCL rectangular bounds survive runtime encoding and scaling', () {
    final result=parseFclLayout({'viewGroups':[{'viewData':{'buttonList':[{
      'text':'Q','baseInfo':{'sizeType':'ABSOLUTE','absoluteWidth':200,'absoluteHeight':40,
        'xPosition':1000,'yPosition':500},'event':{'pressEvent':{'outputKeycodes':[16]}}
    }]}}]},800,400);
    final c=decodeLayout(encodeRuntimeLayout(result.controls)).single;
    expect(c.fclWidth,.25);
    expect(c.fclHeight,.1);
    expect(c.x,.875);
    expect(c.y,.5);
    expect(c.halfWidth(800,30),100);
    expect(c.halfHeight(400,30),20);
    expect(c.copyWith(size:1.5).halfWidth(800,30),150);
    expect(()=>encodeRuntimeLayout([const VirtualControl(id:'bad',label:'Q',action:'Q',fclWidth:.2)]),throwsFormatException);
    expect(defaultControls().first.halfWidth(800,30),30);
  });
  test('FCL direction imports width-derived square and standard WASD mapping', () {
    Map<String,dynamic> direction(int up)=>{'baseInfo':{'sizeType':'PERCENTAGE','percentageWidth':{'reference':'SCREEN_HEIGHT','size':450},
      'percentageHeight':{'reference':'SCREEN_WIDTH','size':999},'xPosition':50,'yPosition':900,'visibilityType':'IN_GAME'},
      'event':{'upKeycode':[up],'downKeycode':[31],'leftKeycode':[30],'rightKeycode':[32]}};
    final result=parseFclLayout({'viewGroups':[{'viewData':{'directionList':[direction(99),direction(17),direction(17)]}}]},800,400);
    expect(result.skipped,2);
    final c=directionControl(decodeLayout(encodeRuntimeLayout(result.controls)));
    expect(c.mode,'direction');
    expect(c.fclHeight,.45);
    expect(c.fclWidth,.225);
    expect(c.x,closeTo(.15125,.0001));
    expect(c.y,closeTo(.72,.0001));
    expect(directionRadius(c,800,400),90);
    expect(directionRadius(c.copyWith(size:1.5),800,400),135);
    expect(directionControl([]),defaultDirectionControl);
    expect(()=>encodeRuntimeLayout([c,c]),throwsFormatException);
  });
  test('FCL named ROCKER style survives direction import and runtime encoding', () {
    final result=parseFclLayout({'directionStyles':[{'name':'custom','styleType':'ROCKER','rockerStyle':{
      'rockerSize':950,'bgCornerRadius':200,'rockerCornerRadius':-5,'bgStrokeWidth':15,'rockerFillColor':0xff123456}}],
      'viewGroups':[{'viewData':{'directionList':[{'style':'custom','baseInfo':{'sizeType':'ABSOLUTE','absoluteWidth':120,'xPosition':50,'yPosition':900},
      'event':{'upKeycode':[17],'downKeycode':[31],'leftKeycode':[30],'rightKeycode':[32]}}]}}]},800,400);
    final saved=directionControl(decodeLayout(encodeRuntimeLayout(result.controls)));
    expect(saved.fclRockerStyle!['rockerSize'],900);
    expect(saved.fclRockerStyle!['bgCornerRadius'],200);
    expect(saved.fclRockerStyle!['rockerCornerRadius'],0);
    expect(saved.fclRockerStyle!['bgStrokeWidth'],15);
    expect(saved.fclRockerStyle!['rockerFillColor'],0xff123456.toSigned(32));
    expect(saved.fclRockerStyle!['bgFillColor'],0);
    expect(saved.copyWith(x:.5).fclRockerStyle,saved.fclRockerStyle);
  });
  test('FCL hidden groups and show/hide bindings survive import', () {
    Map<String,dynamic> button(List<int> keys,List<String> binds,String visibility)=>{'text':'test','baseInfo':{
      'sizeType':'ABSOLUTE','absoluteWidth':50,'absoluteHeight':40,'xPosition':500,'yPosition':500,'visibilityType':visibility},
      'event':{'pressEvent':{'outputKeycodes':keys,'bindViewGroup':binds}}};
    final result=parseFclLayout({'viewGroups':[
      {'id':'main','name':'Main','viewData':{'buttonList':[button([],['extra:show','extra:hide','extra'],'ALWAYS')]}},
      {'id':'extra','name':'Extra','visibility':'INVISIBLE','viewData':{'buttonList':[button([16],[],'MENU')]}}
    ]},800,400);
    expect(result.skipped,0);
    final saved=decodeLayout(encodeRuntimeLayout(result.controls));
    expect(saved.first.action,'GROUP');
    expect(saved.first.groupBindings,['extra:show','extra:hide','extra']);
    expect(saved.last.groupId,'extra');
    expect(saved.last.groupName,'Extra');
    expect(saved.last.groupVisible,false);
    expect(saved.last.visibility,'MENU');
  });
  test('group editor changes all members and preserves bound group ids', () {
    final q=const VirtualControl(id:'q',label:'Q',action:'Q');
    final e=const VirtualControl(id:'e',label:'E',action:'E');
    final toggle=const VirtualControl(id:'toggle',label:'切换',action:'GROUP',groupBindings:['extra:show']);
    final original=[q,e,toggle];
    var edited=assignControlGroup(original,q,groupId:'extra',groupName:'工具',groupVisible:false,visibility:'MENU');
    edited=assignControlGroup(edited,e,groupId:'extra',groupName:'新工具',groupVisible:true,visibility:'IN_GAME');
    expect(original.first.groupId,isEmpty);
    expect(controlGroups(edited).single.name,'新工具');
    expect(edited.take(2).every((c)=>c.groupVisible&&c.groupName=='新工具'),true);
    expect(edited.first.visibility,'MENU');
    final saved=decodeLayout(encodeRuntimeLayout(edited));
    expect(saved.last.groupBindings,['extra:show']);
    expect(()=>assignControlGroup(edited,e,groupId:'other',groupName:'新工具',groupVisible:true,visibility:'ALWAYS'),throwsFormatException);
    final moved=assignControlGroup(edited,e,groupId:'',groupName:'',groupVisible:false,visibility:'ALWAYS');
    expect(moved[1].groupId,isEmpty);
    expect(moved[1].groupVisible,true);
    expect(controlGroups(moved).single.id,'extra');
  });
  test('saved v2 empty layout is respected', () {
    expect(loadControlLayout('[]',encodeLayout(defaultControls())),isEmpty);
  });
}
