import 'package:cheems_launcher/browser_sign_in.dart';
import 'package:cheems_launcher/first_run.dart';
import 'package:cheems_launcher/microsoft_auth.dart';
import 'package:cheems_launcher/offline_picker.dart';
import 'package:flutter/material.dart';
import 'package:cheems_launcher/mod_center.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(BrowserSignIn.endTrial);

  test('independent names have stable IDs without creating a Microsoft session', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final player = await BrowserSignIn.selectLocal(prefs, 'Builder');
    expect(player.kind, OfflineKind.local);
    expect(player.demo, isFalse);
    expect(player.profileId,'a1b1b4de45be3659b2e15c9a1693e63b');
    expect(OfflineGameProfile.restore(player.encode()), isNull);
    expect(() => player.withNickname('Other'), throwsA(isA<AuthFailure>()));
    expect(BrowserSignIn.verifiedProfile(prefs), isNull);
    expect(BrowserSignIn.session, isNull);
    await prefs.reload();
    expect(BrowserSignIn.offlineProfile(prefs)!.profileId,player.profileId);
    expect((await BrowserSignIn.selectLocal(prefs,'Other')).profileId,isNot(player.profileId));
    expect((await BrowserSignIn.selectLocal(prefs,'builder')).profileId,player.profileId);
    await BrowserSignIn.selectTrial(prefs,'Builder');
    expect(BrowserSignIn.offlineProfile(prefs)!.kind,OfflineKind.trial);
    BrowserSignIn.endTrial();
    expect(BrowserSignIn.offlineProfile(prefs)!.kind,OfflineKind.local);
    await BrowserSignIn.signOut(prefs);
    expect(BrowserSignIn.offlineProfile(prefs), isNull);
    expect(BrowserSignIn.localNames(prefs), contains('Builder'));
  });

  test('local and cached players stay separate even with identical names', () async {
    SharedPreferences.setMockInitialValues({
      'verified_offline_profile_v1':'0123456789abcdef0123456789abcdef:Builder',
    });
    final prefs = await SharedPreferences.getInstance();
    final owner = BrowserSignIn.verifiedProfile(prefs)!;
    final independent = await BrowserSignIn.selectLocal(prefs,'Builder');
    await prefs.reload();
    expect(BrowserSignIn.offlineProfile(prefs)!.kind,OfflineKind.local);
    expect(independent.profileId,isNot(owner.profileId));
    expect((await BrowserSignIn.switchToOffline(prefs)).profileId,owner.profileId);
    expect(BrowserSignIn.offlineProfile(prefs)!.kind,OfflineKind.owned);
  });

  test('a local profile stays bound to the cached account and never silently becomes a trial', () async {
    SharedPreferences.setMockInitialValues({
      'verified_offline_profile_v1':'0123456789abcdef0123456789abcdef:Owner',
      'launcher_local_login':true,
      'launcher_local_profile':'OldDemo',
    });
    final prefs = await SharedPreferences.getInstance();
    final owner = BrowserSignIn.offlineProfile(prefs)!;
    expect(owner.demo, false);
    expect(owner.playerName, 'Owner');
    final local = await BrowserSignIn.switchToOffline(prefs, nickname:'Builder');
    expect(local.profileId,owner.profileId);
    expect(local.playerName, 'Builder');
    expect(local.demo, false);
    await prefs.reload();
    expect(BrowserSignIn.offlineProfile(prefs)!.playerName, 'Builder');
    final demo = await BrowserSignIn.selectTrial(prefs, 'Builder');
    expect(demo.demo, true);
    expect(() => demo.withNickname('Builder'), throwsA(isA<AuthFailure>()));
    BrowserSignIn.endTrial();
    expect(BrowserSignIn.offlineProfile(prefs)!.demo, false);
    await BrowserSignIn.signOut(prefs);
    expect(BrowserSignIn.offlineProfile(prefs), isNull);
    await expectLater(BrowserSignIn.switchToOffline(prefs,nickname:'Builder'),
      throwsA(isA<AuthFailure>()));
  });

  testWidgets('first offline selection returns a playable local profile without a browser', (t) async {
    OfflineGameProfile? selected;
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c) =>
        TextButton(onPressed:() async { selected = await chooseOffline(c); },child:const Text('choose'))))));
    await t.tap(find.text('choose'));
    await t.pumpAndSettle();
    expect(find.textContaining('试玩'), findsNothing);
    await t.enterText(find.byType(TextField), 'Builder');
    await t.tap(find.text('创建并离线登录'));
    await t.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(BrowserSignIn.localNames(prefs), ['Builder']);
    await prefs.reload();
    expect(BrowserSignIn.localPlayer(prefs), 'Builder');
    expect(selected?.kind,OfflineKind.local);
    expect(BrowserSignIn.offlineProfile(prefs)!.profileId,selected!.profileId);
    expect(BrowserSignIn.verifiedProfile(prefs), isNull);
    expect(BrowserSignIn.session, isNull);
  });

  testWidgets('local mod import is accessible without a catalog request', (t) async {
    int requests = 0;
    final client = MockClient((r) async { requests++; return http.Response('',503); });
    await t.pumpWidget(MaterialApp(home:ModCenter(gameVersion:'1.21.1', localOnly:true, httpClient:client)));
    await t.pumpAndSettle();
    expect(find.text('管理 Mod'), findsOneWidget);
    expect(find.text('导入 JAR'), findsOneWidget);
    expect(find.text('准备并启用 Fabric'), findsOneWidget);
    expect(requests, 0);
  });

  test('local profiles cannot inherit ownership, including same-name profiles', () async {
    SharedPreferences.setMockInitialValues({
      'verified_offline_profile_v1':'0123456789abcdef0123456789abcdef:PlayerOne',
    });
    final p = await SharedPreferences.getInstance();
    final a = await BrowserSignIn.selectTrial(p, 'PlayerOne');
    expect(a.demo, true);
    expect(OfflineGameProfile.restore(a.encode()), isNull);
    await BrowserSignIn.selectTrial(p, 'PlayerTwo');
    await p.reload();
    expect(BrowserSignIn.localNames(p, trial:true), ['PlayerTwo','PlayerOne']);
    expect(BrowserSignIn.offlineProfile(p)!.demo, true);
    final b = await BrowserSignIn.selectTrial(p, 'playerone');
    expect(b.profileId, a.profileId);
    final verified = await BrowserSignIn.switchToOffline(p);
    expect(verified.demo, false);
    expect(verified.profileId, isNot(a.profileId));
    await BrowserSignIn.signOut(p);
    expect(BrowserSignIn.offlineProfile(p), isNull);
    expect(BrowserSignIn.verifiedProfile(p), isNull);
    expect(BrowserSignIn.localNames(p, trial:true).length, 2);
    await expectLater(BrowserSignIn.selectTrial(p, '../bad'), throwsA(isA<AuthFailure>()));
  });

  testWidgets('consent precedes launcher, scrolls and persists on a short display', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(640, 300);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const app = MaterialApp(home:FirstRun(child:Text('ready')));
    await t.pumpWidget(app);
    await t.pumpAndSettle();
    expect(find.text('ready'), findsNothing);
    for (final item in ['用户协议','隐私政策']) {
      await t.ensureVisible(find.text(item));
      await t.tap(find.text(item));
      await t.pumpAndSettle();
      expect(find.text('返回'), findsOneWidget);
      await t.tap(find.text('返回'));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('同意并继续'));
    await t.tap(find.text('同意并继续'));
    await t.pumpAndSettle();
    expect(find.text('ready'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getBool(agreementKey), true);
    expect(t.takeException(), isNull);
  });

  testWidgets('create and reselect a trial profile without opening Microsoft', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c) =>
        TextButton(onPressed:()=>chooseOffline(c,trial:true),child:const Text('choose'))))));
    await t.tap(find.text('choose'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'DemoName');
    await t.tap(find.text('创建并选择试玩档案'));
    await t.pumpAndSettle();
    await t.tap(find.text('choose'));
    await t.pumpAndSettle();
    expect(find.text('DemoName'), findsOneWidget);
    await t.tap(find.text('DemoName'));
    await t.pumpAndSettle();
    expect(BrowserSignIn.session, isNull);
    expect(BrowserSignIn.offlineProfile(await SharedPreferences.getInstance())!.demo, true);
  });
}
