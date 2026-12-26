import 'dart:io';
import 'package:cheems_launcher/optimization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('only exact reviewed Java, game, loader and revision',() {
    expect(canOptimize('1.21.1','fabric','',21),isTrue);
    expect(canOptimize('1.21.1','fabric','0.16.14',21),isTrue);
    expect(canOptimize('1.21.1','fabric','0.14.1',21),isFalse);
    expect(canOptimize('1.21.1','neoforge','',21),isFalse);
    expect(canOptimize('1.21.1','fabric','',25),isFalse);
    expect(canOptimize('1.21','fabric','',21),isFalse);
  });
  test('existing or disabled mods, missing files and untrusted IDs skip optimization',()async {
    final root=await Directory.systemTemp.createTemp('opt');
    addTearDown(()=>root.delete(recursive:true));
    final mods=await Directory('${root.path}/instances/1.21.1-fabric/mods').create(recursive:true);
    SharedPreferences.setMockInitialValues({optimizationKey:<String>['N08Z8wog']});
    final prefs=await SharedPreferences.getInstance();
    Future<List<String>> paths()=>optimizationFiles(root,prefs,'1.21.1','fabric','',21);
    expect(await cleanMods(root),isTrue);
    expect(await paths(),isEmpty);
    final jar=await File('${mods.path}/original.jar.disabled').writeAsString('keep');
    expect(await cleanMods(root),isFalse);
    expect(await paths(),isEmpty);
    expect(await jar.readAsString(),'keep');
    await jar.delete();
    await prefs.setStringList(optimizationKey,['unknown']);
    expect(await paths(),isEmpty);
  });
}
