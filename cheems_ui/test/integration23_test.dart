import 'dart:convert';
import 'dart:io';
import 'package:cheems_launcher/control_layout.dart';
import 'package:cheems_launcher/controls_editor.dart';
import 'package:cheems_launcher/optimization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('v3 to v4, double tap, resize, drag, save, copy and paste', (t) async {
    t.view.physicalSize=const Size(1000,720);
    t.view.devicePixelRatio=1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    String? copied;
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if(call.method=='Clipboard.setData') copied=call.arguments['text'] as String;
      if(call.method=='Clipboard.getData') return {'text':copied};
      return null;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(SystemChannels.platform,null));
    final old=encodeLayout(defaultControls());
    SharedPreferences.setMockInitialValues({controlStorageKey:old});
    await t.pumpWidget(const MaterialApp(home:ControlsEditor()));
    await t.pumpAndSettle();
    final stick=find.byWidgetPredicate((w)=>w is GestureDetector && w.onDoubleTap!=null && w.onPanUpdate!=null && w.onTap==null);
    expect(stick, findsOneWidget);
    await t.tap(stick);
    await t.pump(const Duration(milliseconds:100));
    await t.tap(stick);
    await t.pumpAndSettle();
    expect(find.textContaining('摇杆大小'),findsOneWidget);
    await t.drag(find.byType(Slider),const Offset(54,0));
    await t.pumpAndSettle();
    await t.tap(find.text('确定'));
    await t.pumpAndSettle();
    await t.timedDrag(stick,const Offset(118,0),const Duration(milliseconds:500));
    await t.pumpAndSettle();
    await t.tap(find.text('保存*'));
    await t.pumpAndSettle();
    final prefs=await SharedPreferences.getInstance();
    final updated=prefs.getString(layoutDocumentKey)!;
    expect(prefs.getString(controlStorageKey),old);
    final doc=LayoutDocument.read(updated);
    expect(doc.stick.x,greaterThan(.17));
    expect(doc.stick.size,greaterThan(1));
    for(final op in ['复制布局 JSON','粘贴布局 JSON']){
      await t.tap(find.byTooltip('布局 JSON'));
      await t.pumpAndSettle();
      await t.tap(find.text(op));
      await t.pumpAndSettle();
      expect(copied,updated);
    }
    expect(find.text('布局已导入，点击保存后生效'),findsOneWidget);
  });
  test('actual pinned optimization files are selected, corruption restores clean launch',() async {
    final root=await Directory.systemTemp.createTemp('clean-instance');
    addTearDown(()=>root.delete(recursive:true));
    final ids=<String>[];
    final pins=jsonDecode(await rootBundle.loadString('assets/forge/optimization.json')) as List;
    for(final item in pins){
      ids.add(item['id'] as String);
      final file=item['file'];
      final uri=Uri.parse(file['url'] as String);
      expect(uri.host,'cdn.modrinth.com');
      expect(uri.scheme,'https');
      final target=File('${root.path}/mod-cache/library/${item["project_id"]}/${item["id"]}/${file["filename"]}');
      await target.parent.create(recursive:true);
      expect((await Process.run('curl',['-fsSL','--retry','3',uri.toString(),'-o',target.path])).exitCode,0);
    }
    SharedPreferences.setMockInitialValues({optimizationKey:ids});
    final prefs=await SharedPreferences.getInstance();
    Future<List<String>> paths()=>optimizationFiles(root,prefs,'1.21.1','fabric','',21);
    final actual=await paths();
    expect(actual,hasLength(2));
    await prefs.setStringList(optimizationKey,[ids.last]);
    expect(await paths(),[actual.last]);
    await prefs.setStringList(optimizationKey,ids);
    final damaged=File(actual.first);
    final contents=await damaged.readAsBytes();
    contents[0]^=1;
    await damaged.writeAsBytes(contents);
    expect(await paths(),isEmpty);
  });
}
