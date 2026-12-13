import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/browser_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cheems_launcher/game_launch_plan.dart';
import 'package:cheems_launcher/microsoft_auth.dart';

void main() {
  test('verified data, portable libraries, instance isolation, auth gate', () async {
    final root = await Directory.systemTemp.createTemp('cheems-launch-');
    addTearDown(() => root.delete(recursive:true));
    final jar = utf8.encode('synthetic client');
    final library = utf8.encode('synthetic library');
    final index = utf8.encode('{"objects":{}}');
    String hash(List<int> b) => sha1.convert(b).toString();
    Map<String,dynamic> artifact(String path) => {
      'path':path, 'url':'https://libraries.minecraft.net/$path',
      'sha1':hash(library), 'size':library.length,
    };
    final metadata = utf8.encode(jsonEncode({
      'id':'1.21.1','mainClass':'net.minecraft.client.main.Main',
      'javaVersion':{'majorVersion':21},
      'downloads':{'client':{'url':'https://piston-data.mojang.com/client.jar',
        'sha1':hash(jar),'size':jar.length}},
      'assetIndex':{'id':'17','url':'https://piston-meta.mojang.com/index.json',
        'sha1':hash(index),'size':index.length},
      'libraries':[
        {'name':'com.example:portable:1','downloads':{'artifact':artifact('com/example/portable.jar')}},
        {'name':'org.lwjgl:lwjgl:3.3.3','downloads':{'artifact':artifact('org/lwjgl/lwjgl.jar')}},
      ],
      'arguments':{'game':['--username',r'${auth_player_name}','--uuid',r'${auth_uuid}',
        '--accessToken',r'${auth_access_token}','--xuid',r'${auth_xuid}',
        '--userType',r'${user_type}',
        {'rules':[{'action':'allow','features':{'is_demo_user':true}}],'value':'--demo'}]},
    }));
    final v=GameVersion('1.21.1','release','2024-01-01',sha1:hash(metadata));
    Future<void> write(String path,List<int> bytes) async {
      final file=File(root.path + '/' + path);
      await file.parent.create(recursive:true);
      await file.writeAsBytes(bytes);
    }
    await expectLater(prepareAndroidLaunchPlan(v,root),throwsA(isA<LaunchPlanFailure>()));
    await write('versions/1.21.1/1.21.1.json',metadata);
    await write('versions/1.21.1/1.21.1.jar',jar);
    await write('assets/indexes/17.json',index);
    await write('libraries/com/example/portable.jar',library);
    await write('libraries/org/lwjgl/lwjgl.jar',library);
    final progress=<List<int>>[];
    final plan=await prepareAndroidLaunchPlan(v,root,onProgress:(n,total)=>progress.add([n,total]));
    expect(progress.first,[0,3]);
    expect(progress.last,[3,3]);
    expect(plan.javaMajor,21);
    expect(plan.portableClasspath.length,3);
    expect(plan.portableClasspath.any((p)=>p.contains('/org/lwjgl/')),true);
    expect(plan.gameDirectory,endsWith('/instances/1.21.1'));
    expect(plan.gameArgumentTemplates,isNot(contains('--demo')));
    expect(()=>plan.requireVerifiedSession(null),throwsA(isA<LaunchPlanFailure>()));
    SharedPreferences.setMockInitialValues({
      'verified_offline_profile_v1': '0123456789abcdef0123456789abcdef:TestPlayer',
      'launcher_local_profile': 'OtherName',
    });
    final prefs = await SharedPreferences.getInstance();
    await BrowserSignIn.switchToOffline(prefs);
    expect(BrowserSignIn.session, isNull);
    final profile = BrowserSignIn.offlineProfile(prefs)!;
    expect(profile.playerName, 'TestPlayer');
    expect(plan.androidArguments(null, profile)['mode'], 'owned');
    expect(plan.androidArguments(null, profile)['loader'], isEmpty);
    expect(plan.argumentsForOffline(profile), [
      '--username','TestPlayer','--uuid',profile.profileId,'--accessToken','0',
      '--userType','legacy','--disableChat',
    ]);
    expect(OfflineGameProfile.restore(profile.encode())?.playerName,profile.playerName);
    expect(OfflineGameProfile.restore('TestPlayer'),isNull);
    final named = await BrowserSignIn.switchToOffline(prefs, nickname: 'Miner123');
    final args = plan.androidArguments(null, named, loader:'fabric');
    expect(args['mode'], 'owned');
    expect(args['instance'], endsWith('/instances/1.21.1-fabric'));
    expect(plan.argumentsForOffline(named), isNot(contains('--demo')));
    expect(plan.argumentsForOffline(named), containsAll(['Miner123',profile.profileId,'--disableChat']));
    expect(plan.argumentsForOffline(named),isNot(contains('--disableMultiplayer')));
    await BrowserSignIn.signOut(prefs);
    expect(BrowserSignIn.offlineProfile(prefs), isNull);
    await expectLater(BrowserSignIn.switchToOffline(prefs), throwsA(isA<AuthFailure>()));
    final independent = await BrowserSignIn.selectLocal(prefs, 'Builder');
    for (final loader in ['', 'fabric', 'quilt']) {
      final offline = plan.androidArguments(null, independent, loader:loader);
      expect(offline['mode'],'local');
      expect(offline['loader'],loader);
      expect((offline['fields'] as Map)['auth_uuid'],independent.profileId);
      expect((offline['fields'] as Map).containsKey('auth_xuid'),isFalse);
      expect((offline['fields'] as Map)['auth_access_token'],'0');
    }
    expect(plan.argumentsForOffline(independent),isNot(contains('--demo')));
    expect(plan.argumentsForOffline(independent),containsAll(['Builder','--disableChat']));
    expect(plan.argumentsForOffline(independent),isNot(contains('--disableMultiplayer')));
    await BrowserSignIn.selectTrial(prefs, 'OtherName');
    final local = BrowserSignIn.offlineProfile(prefs)!;
    expect(local.playerName, 'OtherName');
    final modded = plan.androidArguments(null, local, loader:'fabric');
    expect(modded['instance'], endsWith('/instances/1.21.1-fabric'));
    expect(plan.androidArguments(null, local, loader:'quilt')['instance'],endsWith('/instances/1.21.1-quilt'));
    expect(() => plan.androidArguments(null,local,loader:'../bad'), throwsA(isA<LaunchPlanFailure>()));
    expect(modded['mode'], 'trial');
    expect(modded['loader'], 'fabric');
    expect(plan.androidArguments(null, local)['instance'], plan.gameDirectory);
    expect(plan.argumentsForOffline(local), containsAll(['--demo', '--disableMultiplayer', '--disableChat']));
    await prefs.reload();
    expect(BrowserSignIn.offlineProfile(prefs)!.profileId, local.profileId);
    await BrowserSignIn.signOut(prefs);
    await prefs.remove('launcher_local_profile');
    await expectLater(BrowserSignIn.switchToOffline(prefs), throwsA(isA<AuthFailure>()));
    expect(BrowserSignIn.offlineProfile(prefs), isNull);
    await write('versions/1.21.1/1.21.1.jar',[0]);
    await expectLater(prepareAndroidLaunchPlan(v,root),throwsA(isA<LaunchPlanFailure>()
      .having((e)=>e.reason,'reason','game_data_not_verified')
      .having((e)=>e.detail,'detail',contains('versions/1.21.1/1.21.1.jar'))));
  });
}
