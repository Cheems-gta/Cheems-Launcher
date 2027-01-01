import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cheems_launcher/microsoft_auth.dart';

const id = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
final redirect = Uri.parse('https://example.invalid/oauth/callback');
const routes = [
  '/consumers/oauth2/v2.0/token', '/user/authenticate', '/xsts/authorize',
  '/authentication/login_with_xbox', '/entitlements/mcstore', '/minecraft/profile',
];
Uri callback(OAuthAttempt a) => redirect.replace(queryParameters: {
  'code':'synthetic_code','state':a.authorizationUri.queryParameters['state']!,
});
void main() {
  for (final revoked in [false,true]) {
  test('refresh rotates and rejects ${revoked ? "lost ownership" : "profile substitution"}', () async {
    var grants = 0;
    var ownership = 0;
    final auth = MicrosoftAuth(clientId:id, redirectUri:redirect, client: MockClient((req) async {
      final path = req.url.path;
      if (path == routes[0]) {
        expect(req.followRedirects, isFalse);
        expect(req.bodyFields['scope'], contains('offline_access'));
        if (grants > 0) {
          expect(req.bodyFields['grant_type'], 'refresh_token');
          expect(req.bodyFields['refresh_token'], 'grant-$grants');
        }
        grants++;
        return http.Response('{"access_token":"msa","refresh_token":"grant-$grants"}',200);
      }
      if (path == routes[1] || path == routes[2]) {
        return http.Response('{"Token":"xbox","DisplayClaims":{"xui":[{"uhs":"123","xid":"99"}]}}',200);
      }
      if (path == routes[3]) return http.Response('{"access_token":"mc-$grants","expires_in":3600}',200);
      expect(req.headers['Authorization'] ?? req.headers['authorization'], 'Bearer mc-$grants');
      if (path == routes[4]) {
        ownership++;
        return http.Response(revoked && grants == 3 ? '{"items":[]}' : '{"items":[{"name":"game_minecraft"}]}',200);
      }
      return http.Response(jsonEncode({'id':grants==3 ? 'b'*32 : 'a'*32,'name':'Player'}),200);
    }));
    final request=auth.begin();
    final first=await auth.complete(request,callback(request));
    final second=await auth.refresh(first);
    expect(second.accessTokenForLaunch(),'mc-2');
    expect(second.offlineProfile.encode(),isNot(contains('grant-')));
    expect(second.toString(),isNot(contains('grant-')));
    await expectLater(auth.refresh(second),throwsA(isA<AuthFailure>().having((e)=>e.reason,'reason',revoked ? 'java_ownership_not_verified' : 'refresh_identity_changed')));
    expect(ownership,3);
  });
  }

  test('device authorization recovers from a dropped poll and waits for approval', () async {
    var polls = 0;
    final seen = <String>[];
    final auth = MicrosoftAuth(clientId: id, client: MockClient((req) async {
      final path = req.url.path;
      seen.add(path);
      expect(req.headers['x-xbl-contract-version'],
          (path == routes[1] || path == routes[2]) ? '1' : isNull);
      if (path.endsWith('/devicecode')) {
        expect(req.bodyFields['client_id'], id);
        return http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://www.microsoft.com/link","expires_in":60,"interval":1}',200);
      }
      if (path == routes[0]) {
        expect(req.bodyFields['grant_type'], 'urn:ietf:params:oauth:grant-type:device_code');
        expect(req.bodyFields['device_code'], 'synthetic_device');
        expect(req.bodyFields.containsKey('redirect_uri'), false);
        expect(req.bodyFields.containsKey('client_secret'), false);
        if (++polls == 1) throw http.ClientException('simulated connection loss');
        if (polls == 2) return http.Response('{"error":"authorization_pending"}',400);
        return http.Response('{"access_token":"synthetic_msa"}',200);
      }
      if (path == routes[1] || path == routes[2]) {
        return http.Response('{"Token":"synthetic_xbox","DisplayClaims":{"xui":[{"uhs":"123"}]}}',200);
      }
      if (path == routes[3]) return http.Response('{"access_token":"synthetic_mc","expires_in":3600}',200);
      if (path == routes[4]) return http.Response('{"items":[{"name":"game_minecraft"}]}',200);
      return http.Response('{"id":"0123456789abcdef0123456789abcdef","name":"TestPlayer"}',200);
    }));
    final attempt = await auth.beginDevice();
    expect(attempt.userCode,'TEST-CODE');
    expect(attempt.toString(),isNot(contains('synthetic_device')));
    final stages = <String>[];
    final session = await auth.completeDevice(attempt, cancelled: () => false, onStage: stages.add);
    expect(stages, ['xbox', 'xsts', 'minecraft', 'ownership', 'profile']);
    expect(session.playerName,'TestPlayer');
    expect(session.offlineProfile.encode(), '0123456789abcdef0123456789abcdef:TestPlayer');
    expect(seen, ['/consumers/oauth2/v2.0/devicecode', routes[0], routes[0], ...routes]);
    await expectLater(auth.completeDevice(attempt,cancelled:()=>false),throwsA(isA<AuthFailure>()));
  });
  test('device authorization rejection exposes only the numeric Microsoft error', () async {
    final auth = MicrosoftAuth(clientId: id, client: MockClient((request) async {
      if (request.url.path.endsWith('/devicecode')) {
        return http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://www.microsoft.com/link","expires_in":60,"interval":1}', 200);
      }
      return http.Response('{"error":"invalid_client","error_codes":[7000218],"error_description":"sensitive server details"}', 400);
    }));
    final attempt = await auth.beginDevice();
    await expectLater(auth.completeDevice(attempt, cancelled: () => false),
      throwsA(isA<AuthFailure>().having((e) => e.reason, 'reason',
        'device_token_rejected (AADSTS7000218)')));
  });

  test('device authorization reports persistent transport failures safely', () async {
    var polls = 0;
    final auth = MicrosoftAuth(clientId: id, client: MockClient((request) async {
      if (request.url.path.endsWith('/devicecode')) {
        return http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://www.microsoft.com/link","expires_in":60,"interval":1}', 200);
      }
      expect(request.url.path, routes[0]);
      polls++;
      throw http.ClientException('sensitive transport details');
    }));
    final attempt = await auth.beginDevice();
    await expectLater(auth.completeDevice(attempt, cancelled: () => false),
      throwsA(isA<AuthFailure>().having((e) => e.reason, 'reason',
        'device_token_connection_error')));
    expect(polls, 3);
  });

  for (final scenario in ['socket', 'gateway']) {
    test('device token retry recovers from $scenario before polling approval', () async {
      var polls = 0;
      final auth = MicrosoftAuth(clientId: id, client: MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/devicecode')) {
          return http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://www.microsoft.com/link","expires_in":60,"interval":1}',200);
        }
        expect(p, routes[0]);
        if (++polls == 1) {
          if (scenario == 'socket') throw const SocketException('private transport detail');
          return http.Response('',503);
        }
        return http.Response('{"error":"authorization_declined"}',400);
      }));
      final attempt = await auth.beginDevice();
      await expectLater(auth.completeDevice(attempt, cancelled: () => false),
          throwsA(isA<AuthFailure>().having((e) => e.reason, 'reason', 'authorization_declined')));
      expect(polls, 2);
    });
  }
  test('device token TLS failure is classified without retry or private details', () async {
    var polls = 0;
    final auth = MicrosoftAuth(clientId: id, client: MockClient((req) async {
      if (req.url.path.endsWith('/devicecode')) {
        return http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://www.microsoft.com/link","expires_in":60,"interval":1}',200);
      }
      expect(req.url.path, routes[0]);
      polls++;
      throw const HandshakeException('private certificate detail');
    }));
    final attempt = await auth.beginDevice();
    await expectLater(auth.completeDevice(attempt, cancelled: () => false),
        throwsA(isA<AuthFailure>().having((e) => e.reason, 'reason', 'device_token_tls_error')));
    expect(polls, 1);
  });
  test('failed request for a device code keeps the status and safe error number', () async {
    final auth = MicrosoftAuth(clientId: id, client: MockClient((_) async =>
      http.Response('{"error_codes":[700016],"error_description":"sensitive server details"}', 400)));
    await expectLater(auth.beginDevice(),
      throwsA(isA<AuthFailure>().having((e) => e.reason, 'reason',
        'device_code_http_400 (AADSTS700016)')));
  });

  test('device authorization rejects foreign verification hosts', () async {
    final auth=MicrosoftAuth(clientId:id,client:MockClient((_) async =>
      http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://evil.invalid/link","expires_in":60,"interval":1}',200)));
    await expectLater(auth.beginDevice(),throwsA(isA<AuthFailure>()));
  });
  test('cancelled device authorization does not poll', () async {
    var calls=0;
    final auth=MicrosoftAuth(clientId:id,client:MockClient((_) async {
      calls++;
      return http.Response('{"device_code":"synthetic_device","user_code":"TEST-CODE","verification_uri":"https://www.microsoft.com/link","expires_in":60,"interval":1}',200);
    }));
    final attempt=await auth.beginDevice();
    await expectLater(auth.completeDevice(attempt,cancelled:()=>true),throwsA(isA<AuthFailure>()));
    expect(calls,1);
  });
  test('registration is mandatory', () {
    expect(() => MicrosoftAuth(client: MockClient((_) async => throw StateError('unexpected network')),
      clientId: '', redirectUri: redirect), throwsA(isA<AuthFailure>()));
  });
  test('PKCE/state and full ordered entitlement/profile chain', () async {
    final seen = <String>[];
    late OAuthAttempt attempt;
    final auth = MicrosoftAuth(clientId: id, redirectUri: redirect, client: MockClient((req) async {
      seen.add(req.url.path);
      expect(req.url.scheme, 'https');
      final path = req.url.path;
      if (path == routes[0]) {
        final fields = req.bodyFields;
        expect(fields['client_id'], id);
        expect(fields.containsKey('client_secret'), false);
        final challenge = base64Url.encode(sha256.convert(ascii.encode(fields['code_verifier']!)).bytes).replaceAll('=', '');
        expect(challenge, attempt.authorizationUri.queryParameters['code_challenge']);
        return http.Response('{"access_token":"synthetic_msa"}', 200);
      }
      if (path == routes[1] || path == routes[2]) {
        return http.Response('{"Token":"synthetic_xbox","DisplayClaims":{"xui":[{"uhs":"123"}]}}', 200);
      }
      if (path == routes[3]) return http.Response('{"access_token":"synthetic_mc","expires_in":3600}', 200);
      expect(req.headers['Authorization'] ?? req.headers['authorization'], 'Bearer synthetic_mc');
      if (path == routes[4]) return http.Response('{"items":[{"name":"game_minecraft"}]}', 200);
      return http.Response('{"id":"0123456789abcdef0123456789abcdef","name":"TestPlayer"}', 200);
    }));
    attempt = auth.begin();
    expect(attempt.authorizationUri.queryParameters['prompt'], 'login');
    final session = await auth.complete(attempt, callback(attempt));
    expect(seen, routes);
    expect(session.clientId, id);
    expect(session.xboxUserId, isNull);
    expect(session.playerName, 'TestPlayer');
    expect(session.accessTokenForLaunch(), 'synthetic_mc');
    expect(session.toString(), isNot(contains('synthetic_mc')));
    await expectLater(auth.complete(attempt, callback(attempt)), throwsA(isA<AuthFailure>()));
    expect(seen, routes);
  });
  test('wrong state and callback origin rejected before network', () async {
    final auth = MicrosoftAuth(clientId:id, redirectUri:redirect, client:MockClient((_) async => throw StateError('unexpected network')));
    final a = auth.begin();
    await expectLater(auth.complete(a, redirect.replace(queryParameters:{'code':'fake','state':'wrong'})),
      throwsA(isA<AuthFailure>().having((e)=>e.reason,'reason','authorization_rejected')));
    final b = auth.begin();
    await expectLater(auth.complete(b, Uri.https('other.invalid',redirect.path,{'code':'fake','state':b.authorizationUri.queryParameters['state']!})),
      throwsA(isA<AuthFailure>().having((e)=>e.reason,'reason','authorization_rejected')));
  });
  for (final scenario in ['no_ownership','xsts_denied','xsts_profile','xsts_header','xsts_invalid_reference','xbox_denied','unapproved_app','redirect']) {
    test('fail closed: $scenario', () async {
      final seen = <String>[];
      final auth = MicrosoftAuth(clientId:id, redirectUri:redirect, client:MockClient((req) async {
        final p = req.url.path;
        seen.add(p);
        if (p == routes[0]) return http.Response('{"access_token":"synthetic_msa"}',200);
        if (p == routes[1] || p == routes[2]) {
          if (p == routes[1] && scenario == 'xbox_denied') {
            return http.Response('{"XErr":2148916233}',401,headers:{'ms-cv':'ABCDEFGHIJKLMNOP.3'});
          }
          if (p == routes[2] && scenario == 'xsts_invalid_reference') {
            return http.Response('{"XErr":2148916238}',401,headers:{'ms-cv':'private_token_not_a_reference'});
          }
          if (p == routes[2] && scenario == 'xsts_header') {
            return http.Response('{"XErr":0}', 401, headers: {'x-err':'2148916233'});
          }
          if (p == routes[2] && scenario == 'xsts_profile') return http.Response('{"XErr":2148916233,"Message":"private_detail"}',401,headers:{'ms-cv':'ABCDEFGHIJKLMNOP.2'});
          if (p == routes[2] && scenario == 'xsts_denied') return http.Response('{"error":"private_detail"}',401,headers:{'ms-cv':'ABCDEFGHIJKLMNOP.1.2'});
          return http.Response('{"Token":"synthetic_xbox","DisplayClaims":{"xui":[{"uhs":"123"}]}}',200);
        }
        if (p == routes[3]) {
          if (scenario == 'unapproved_app') return http.Response('{"error":"private_detail"}',403);
          if (scenario == 'redirect') return http.Response('',302,headers:{'location':'https://other.invalid/'});
          return http.Response('{"access_token":"synthetic_mc","expires_in":3600}',200);
        }
        if (p == routes[4]) return http.Response('{"items":[]}',200);
        throw StateError('profile should not be fetched');
      }));
      final a = auth.begin();
      await expectLater(auth.complete(a,callback(a)),
        throwsA(isA<AuthFailure>().having((e)=>e.reason,'safe reason', (scenario == 'xsts_profile' || scenario == 'xsts_header') ? equals('xsts_401_2148916233') : isNot(contains('private_detail')))
            .having((e) => e.correlationVector, 'support reference',
                switch (scenario) {
                  'xsts_denied' => equals('ABCDEFGHIJKLMNOP.1.2'),
                  'xsts_profile' => equals('ABCDEFGHIJKLMNOP.2'),
                  'xbox_denied' => equals('ABCDEFGHIJKLMNOP.3'),
                  _ => isNull,
                })));
      expect(seen, isNot(contains(routes[5])));
      if (scenario.startsWith('xsts_') || scenario == 'xbox_denied') {
        expect(seen, scenario == 'xbox_denied' ? routes.take(2).toList() : routes.take(3).toList());
      }
    });
  }
}
