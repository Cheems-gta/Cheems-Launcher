// Isolated phase-4 public-client authorization foundation. Not wired to UI.
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class AuthFailure implements Exception {
  final String reason;
  const AuthFailure(this.reason);
  @override
  String toString() => 'AuthFailure: $reason';
}

class OAuthAttempt {
  final Uri authorizationUri;
  final String _state;
  final String _verifier;
  final DateTime _expires;
  final Object _owner;
  bool _used = false;
  OAuthAttempt._(this.authorizationUri, this._state, this._verifier,
      this._expires, this._owner);
  @override
  String toString() => 'OAuthAttempt(redacted)';
}

class VerifiedSession {
  final String clientId;
  final String? xboxUserId;
  final String profileId;
  final String playerName;
  final String _accessToken;
  final DateTime expiresAt;
  VerifiedSession._(this.profileId, this.playerName, this._accessToken, this.expiresAt, this.clientId, this.xboxUserId);
  bool get isExpired => !DateTime.now().isBefore(expiresAt);
  String accessTokenForLaunch() {
    if (isExpired) throw const AuthFailure('session_expired');
    return _accessToken;
  }
  @override
  String toString() => 'VerifiedSession(redacted)';
}

class MicrosoftAuth {
  final http.Client _client;
  final String _clientId;
  final Uri _redirect;
  final Object _owner = Object();
  static const _scope = 'XboxLive.signin';
  static final _authorize = Uri.https('login.microsoftonline.com', '/consumers/oauth2/v2.0/authorize');
  static final _token = Uri.https('login.microsoftonline.com', '/consumers/oauth2/v2.0/token');

  // An independently registered and approved client ID must be supplied.
  // No default ID, borrowed app identity, client secret or persistence.
  MicrosoftAuth({required http.Client client, required String clientId,
      required Uri redirectUri})
      : _client = client, _clientId = clientId, _redirect = redirectUri {
    if (!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(clientId)
        || clientId == '00000000-0000-0000-0000-000000000000') {
      throw const AuthFailure('application_registration_required');
    }
    if (redirectUri.scheme != 'https' || redirectUri.host.isEmpty ||
        redirectUri.userInfo.isNotEmpty || redirectUri.hasQuery || redirectUri.hasFragment) {
      throw const AuthFailure('invalid_registered_redirect');
    }
  }

  static String _random() {
    final rng = Random.secure();
    return base64Url.encode(List<int>.generate(32, (_) => rng.nextInt(256))).replaceAll('=', '');
  }

  OAuthAttempt begin() {
    final state = _random();
    final verifier = _random();
    final challenge = base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    return OAuthAttempt._(_authorize.replace(queryParameters: {
      'client_id': _clientId, 'response_type': 'code', 'response_mode': 'query',
      'redirect_uri': _redirect.toString(), 'scope': _scope, 'state': state,
      'prompt': 'select_account',
      'code_challenge': challenge, 'code_challenge_method': 'S256',
    }), state, verifier, DateTime.now().add(const Duration(minutes: 10)), _owner);
  }

  Future<VerifiedSession> complete(OAuthAttempt attempt, Uri callback) async {
    if (!identical(attempt._owner, _owner) || attempt._used ||
        !DateTime.now().isBefore(attempt._expires)) {
      throw const AuthFailure('authorization_expired_or_used');
    }
    attempt._used = true;
    if (callback.scheme != _redirect.scheme || callback.host != _redirect.host ||
        callback.port != _redirect.port || callback.path != _redirect.path ||
        callback.userInfo.isNotEmpty || callback.hasFragment ||
        callback.queryParametersAll['state']?.length != 1 ||
        callback.queryParameters['state'] != attempt._state ||
        callback.queryParametersAll['code']?.length != 1 ||
        callback.queryParameters.containsKey('error')) {
      throw const AuthFailure('authorization_rejected');
    }
    final code = callback.queryParameters['code'];
    if (code == null || code.isEmpty) throw const AuthFailure('authorization_rejected');
    final msa = await _request(_token, 'microsoft', form: {
      'client_id': _clientId, 'grant_type': 'authorization_code',
      'redirect_uri': _redirect.toString(), 'code': code,
      'code_verifier': attempt._verifier, 'scope': _scope,
    });
    final xbox = await _request(Uri.https('user.auth.xboxlive.com', '/user/authenticate'), 'xbox', json: {
      'Properties': {'AuthMethod': 'RPS', 'SiteName': 'user.auth.xboxlive.com',
        'RpsTicket': 'd=' + _requiredString(msa, 'access_token')},
      'RelyingParty': 'http://auth.xboxlive.com', 'TokenType': 'JWT',
    });
    final xsts = await _request(Uri.https('xsts.auth.xboxlive.com', '/xsts/authorize'), 'xsts', json: {
      'Properties': {'SandboxId': 'RETAIL', 'UserTokens': [_requiredString(xbox, 'Token')]},
      'RelyingParty': 'rp://api.minecraftservices.com/', 'TokenType': 'JWT',
    });
    final hash = _userHash(xsts);
    if (hash != _userHash(xbox)) throw const AuthFailure('xbox_identity_mismatch');
    final mc = await _request(Uri.https('api.minecraftservices.com', '/authentication/login_with_xbox'), 'minecraft', json: {
      'identityToken': 'XBL3.0 x=' + hash + ';' + _requiredString(xsts, 'Token'),
    });
    final token = _requiredString(mc, 'access_token');
    final expires = mc['expires_in'];
    if (expires is! int || expires <= 0 || expires > 86400 * 7) {
      throw const AuthFailure('invalid_token_expiration');
    }
    final expiration = DateTime.now().add(Duration(seconds: expires));
    final ownership = await _request(Uri.https('api.minecraftservices.com', '/entitlements/mcstore'), 'ownership', bearer: token);
    final items = ownership['items'];
    // Conservative first-release gate. Unknown entitlement variants fail closed.
    if (items is! List || !items.any((item) => item is Map &&
        (item['name'] == 'product_minecraft' || item['name'] == 'game_minecraft'))) {
      throw const AuthFailure('java_ownership_not_verified');
    }
    final profile = await _request(Uri.https('api.minecraftservices.com', '/minecraft/profile'), 'profile', bearer: token);
    final id = _requiredString(profile, 'id');
    final name = _requiredString(profile, 'name');
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(id) ||
        !RegExp(r'^[A-Za-z0-9_]{1,16}$').hasMatch(name)) {
      throw const AuthFailure('invalid_minecraft_profile');
    }
    if (!DateTime.now().isBefore(expiration)) throw const AuthFailure('session_expired');
    final xid = xsts['DisplayClaims']['xui'][0]['xid'];
    return VerifiedSession._(id, name, token, expiration, _clientId,
        xid is String && RegExp(r'^[0-9]+$').hasMatch(xid) ? xid : null);
  }

  static String _requiredString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.isEmpty) throw const AuthFailure('invalid_service_response');
    return value;
  }

  static String _userHash(Map<String, dynamic> map) {
    final claims = map['DisplayClaims'];
    final users = claims is Map ? claims['xui'] : null;
    if (users is! List || users.length != 1 || users.single is! Map) {
      throw const AuthFailure('invalid_xbox_identity');
    }
    final hash = (users.single as Map)['uhs'];
    if (hash is! String || !RegExp(r'^[0-9]+$').hasMatch(hash)) {
      throw const AuthFailure('invalid_xbox_identity');
    }
    return hash;
  }

  Future<Map<String, dynamic>> _request(Uri uri, String stage, {
    Map<String, String>? form, Map<String, dynamic>? json, String? bearer,
  }) async {
    try {
      final request = http.Request(form != null || json != null ? 'POST' : 'GET', uri);
      request.followRedirects = false;
      request.headers['Accept'] = 'application/json';
      if (bearer != null) request.headers['Authorization'] = 'Bearer $bearer';
      if (form != null) {
        request.bodyFields = form;
      } else if (json != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(json);
      }
      final response = await _client.send(request).then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        // Never include provider bodies, callback URLs, tokens or codes.
        throw AuthFailure(stage + '_http_' + response.statusCode.toString());
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) throw const AuthFailure('invalid_service_response');
      return data;
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw AuthFailure(stage + '_network_or_response_error');
    }
  }
}
