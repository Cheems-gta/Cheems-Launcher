import 'package:cheems_launcher/browser_sign_in.dart';
import 'package:cheems_launcher/first_run.dart';
import 'package:cheems_launcher/microsoft_auth.dart';
import 'package:cheems_launcher/offline_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('local profiles cannot inherit ownership, including same-name profiles', () async {
    SharedPreferences.setMockInitialValues({
      'verified_offline_profile_v1':'0123456789abcdef0123456789abcdef:PlayerOne',
    });
    final p = await SharedPreferences.getInstance();
    final a = await BrowserSignIn.selectLocal(p, 'PlayerOne');
    expect(a.demo, true);
    expect(OfflineGameProfile.restore(a.encode()), isNull);
    await BrowserSignIn.selectLocal(p, 'PlayerTwo');
    await p.reload();
    expect(BrowserSignIn.localNames(p), ['PlayerTwo','PlayerOne']);
    expect(BrowserSignIn.offlineProfile(p)!.demo, true);
    final b = await BrowserSignIn.selectLocal(p, 'playerone');
    expect(b.profileId, a.profileId);
    final verified = await BrowserSignIn.switchToOffline(p);
    expect(verified.demo, false);
    expect(verified.profileId, isNot(a.profileId));
    await BrowserSignIn.signOut(p);
    expect(BrowserSignIn.offlineProfile(p), isNull);
    expect(BrowserSignIn.verifiedProfile(p), isNull);
    expect(BrowserSignIn.localNames(p).length, 2);
    await expectLater(BrowserSignIn.selectLocal(p, '../bad'), throwsA(isA<AuthFailure>()));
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
        TextButton(onPressed:()=>chooseOffline(c),child:const Text('choose'))))));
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
