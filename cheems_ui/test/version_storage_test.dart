import 'dart:io';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/main.dart' show VersionList;
import 'package:cheems_launcher/version_actions.dart';
import 'package:cheems_launcher/version_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late VersionStorage storage;
  late SharedPreferences prefs;
  File file(String path) => File('${root.path}/$path');
  Future<void> put(String path, [String text='ok']) async {
    final item = file(path);
    await item.parent.create(recursive:true);
    await item.writeAsString(text);
  }
  setUp(() async {
    root = await Directory.systemTemp.createTemp('cheems-worlds');
    storage = VersionStorage(root,() async => false);
    SharedPreferences.setMockInitialValues({
      'selected_game_version':'1.21','cheems.loader.1.21':'fabric',
      'game_compatibility_graphics.1.21':true,'cheems.loader.1.21.1':'forge',
    });
    prefs=await SharedPreferences.getInstance();
    await put('versions/1.21/1.21.jar');
    await put('versions/1.21.1/1.21.1.jar');
    await put('instances/1.21-fabric/saves/世界/level.dat');
    await put('instances/1.21-fabric/saves/世界/region/r.0.0.mca');
    await put('instances/1.21-fabric/saves/世界/session.lock');
  });
  tearDown(() async => root.delete(recursive:true));
  test('viewing details or installing alone never selects a home version', () async {
    expect(savedHomeVersion(prefs, {'1.21','1.21.1'}), isNull);
    await prefs.setString(homeVersionKey,'1.21');
    expect(savedHomeVersion(prefs, {'1.21.1'}), isNull);
    expect(savedHomeVersion(prefs, {'1.21','1.21.1'})?.id,'1.21');
    await prefs.reload();
    expect(savedHomeVersion(prefs, {'1.21','1.21.1'})?.id,'1.21');
    await storage.uninstall('1.21',prefs);
    expect(prefs.containsKey(homeVersionKey),isFalse);
  });

  test('remove exactly one version, preserving vanilla and modded saves', () async {
    final removed = ['instances/1.21-fabric/mods/api.jar','instances/1.21/shaderpacks/a.zip',
      'instances/1.21-quilt/mods/x.jar.disabled','instances/1.21-forge/config/a',
      'instances/1.21-neoforge/shaderpacks/b.zip','mod-library/1.21/legacyfabric/mod.jar'];
    final kept = ['instances/1.21.1/shaderpacks/untouched.zip','instances/1.21-pre1/options.txt',
      'assets/objects/a','libraries/b.jar','versions/1.21.1/1.21.1.jar'];
    for(final path in [...removed,...kept,'instances/1.21/saves/Home/level.dat']) { await put(path); }
    await storage.uninstall('1.21', prefs);
    for(final path in [...removed,'versions/1.21/1.21.jar']) { expect(await file(path).exists(),false); }
    for(final path in kept) { expect(await file(path).exists(),true); }
    expect(prefs.getKeys(),{'cheems.loader.1.21.1'});
    final worlds=await storage.worlds();
    expect(worlds,hasLength(2));
    expect(worlds.every((world)=>world.archived),true);
    final world=worlds.singleWhere((w)=>w.name=='世界');
    await storage.copyWorld(world,'1.21.1','forge');
    expect(await file('instances/1.21.1-forge/saves/世界/region/r.0.0.mca').readAsString(),'ok');
    expect(await file('instances/1.21.1-forge/saves/世界/session.lock').exists(),false);
    expect(await storage.copyWorld(world,'1.21.1','forge'),'世界 (2)');
    expect(await world.folder.exists(),true);
  });
  test('copy remains independent and refuses unsafe paths or active game',() async {
    final world=(await storage.worlds()).single;
    await storage.copyWorld(world,'1.21.1','');
    await put('instances/1.21.1/saves/世界/level.dat','updated');
    expect(await file('instances/1.21-fabric/saves/世界/level.dat').readAsString(),'ok');
    await expectLater(storage.uninstall('../1.21',prefs),throwsFormatException);
    await expectLater(VersionStorage(root,()async=>true).uninstall('1.21',prefs),throwsA(isA<FileSystemException>()));
    await Link('${root.path}/instances/1.21-quilt').create(root.path);
    await expectLater(storage.uninstall('1.21',prefs),throwsA(isA<FileSystemException>()));
    expect(await world.folder.exists(),true);
    await Link('${world.folder.path}/link').create(root.path);
    await expectLater(storage.copyWorld(world,'1.21.1',''),throwsA(isA<FileSystemException>()));
    expect(await Directory('${root.path}/instances/1.21.1/saves/世界 (2)').exists(),false);
  });
  testWidgets('installed list shows world and removal actions and requires confirmation', (t) async {
    await t.binding.setSurfaceSize(const Size(640,320));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home:Scaffold(body:VersionList(
      versions:allVersions,installed:const {'1.21'},onlyLocal:true,
      onDetails:(_){},onPick:(_){},onToggle:(_){},onRemoved:(_)=>fail('cancel must not delete'),
    ))));
    expect(find.byTooltip('跨版本存档'),findsOneWidget);
    await t.tap(find.byTooltip('卸载版本'));
    await t.pumpAndSettle();
    expect(find.text('卸载 1.21？'),findsOneWidget);
    expect(find.textContaining('世界会移入跨版本存档库'),findsOneWidget);
    await t.tap(find.text('取消'));
    await t.pumpAndSettle();
    expect(find.byType(InstalledActions),findsOneWidget);
    expect(t.takeException(),isNull);
  });
}
