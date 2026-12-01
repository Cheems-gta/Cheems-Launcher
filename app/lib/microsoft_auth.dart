// Official public-client authentication; interactive UI uses device authorization.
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

class DeviceAuthorization {
  final String userCode;
  final Uri verificationUri;
  final String _deviceCode;
  final DateTime expiresAt;
  final Duration interval;
  final Object _owner;
  bool _used = false;
  DeviceAuthorization._(this.userCode, this.verificationUri, this._deviceCode,
      this.expiresAt, this.interval, this._owner);
  @override
  String toString() => 'DeviceAuthorization(redacted)';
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
  final Uri? _redirect;
  final Object _owner = Object();
  static const _scope = 'XboxLive.signin';
  static final _authorize = Uri.https('login.microsoftonline.com', '/consumers/oauth2/v2.0/authorize');
  static final _token = Uri.https('login.microsoftonline.com', '/consumers/oauth2/v2.0/token');

  // An independently registered and approved client ID must be supplied.
  // No default ID, borrowed app identity, client secret or persistence.
  MicrosoftAuth({required http.Client client, required String clientId,
      Uri? redirectUri})
      : _client = client, _clientId = clientId, _redirect = redirectUri {
    if (!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(clientId)
        || clientId == '00000000-0000-0000-0000-000000000000') {
      throw const AuthFailure('application_registration_required');
    }
    if (redirectUri != null && (redirectUri.scheme != 'https' || redirectUri.host.isEmpty ||
        redirectUri.userInfo.isNotEmpty || redirectUri.hasQuery || redirectUri.hasFragment)) {
      throw const AuthFailure('invalid_registered_redirect');
    }
  }

  static String _random() {
    final rng = Random.secure();
    return base64Url.encode(List<int>.generate(32, (_) => rng.nextInt(256))).replaceAll('=', '');
  }

  OAuthAttempt begin() {
    if (_redirect == null) throw const AuthFailure('invalid_registered_redirect');
    final state = _random();
    final verifier = _random();
    final challenge = base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    return OAuthAttempt._(_authorize.replace(queryParameters: {
      'client_id': _clientId, 'response_type': 'code', 'response_mode': 'query',
      'redirect_uri': _redirect.toString(), 'scope': _scope, 'state': state,
      'prompt': 'login',
      'code_challenge': challenge, 'code_challenge_method': 'S256',
    }), state, verifier, DateTime.now().add(const Duration(minutes: 10)), _owner);
  }

  Future<VerifiedSession> complete(OAuthAttempt attempt, Uri callback) async {
    if (!identical(attempt._owner, _owner) || attempt._used ||
        !DateTime.now().isBefore(attempt._expires)) {
      throw const AuthFailure('authorization_expired_or_used');
    }
    attempt._used = true;
    final redirect = _redirect;
    if (redirect == null || callback.scheme != redirect.scheme || callback.host != redirect.host ||
        callback.port != redirect.port || callback.path != redirect.path ||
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
    return _finish(msa);
  }

  Future<DeviceAuthorization> beginDevice() async {
    final data = await _request(Uri.https('login.microsoftonline.com',
        '/consumers/oauth2/v2.0/devicecode'), 'device_code',
        form: {'client_id': _clientId, 'scope': _scope});
    final code = _requiredString(data, 'device_code');
    final user = _requiredString(data, 'user_code');
    final uri = Uri.tryParse(_requiredString(data, 'verification_uri'));
    final expires = data['expires_in'], interval = data['interval'];
    // Never open a URL supplied by an unexpected host, or a URL containing credentials.
    if (uri == null || uri.scheme != 'https' ||
        !{'microsoft.com', 'www.microsoft.com', 'login.microsoftonline.com',
          'login.live.com'}.contains(uri.host) ||
        uri.userInfo.isNotEmpty || uri.port != 443 || uri.hasQuery || uri.hasFragment ||
        user.length > 32 || !RegExp(r'^[A-Za-z0-9-]+(Uri.https('user.auth.xboxlive.com', '/user/authenticate'), 'xbox', json: {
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
).hasMatch(user) ||
        expires is! int || expires <= 0 || expires > 1800 ||
        interval is! int || interval <= 0 || interval > 60) {
      throw const AuthFailure('invalid_device_authorization');
    }
    return DeviceAuthorization._(user, uri, code,
        DateTime.now().add(Duration(seconds: expires)),
        Duration(seconds: interval), _owner);
  }

  Future<VerifiedSession> completeDevice(DeviceAuthorization attempt, {
    required bool Function() cancelled,
  }) async {
    if (!identical(attempt._owner, _owner) || attempt._used) {
      throw const AuthFailure('authorization_expired_or_used');
    }
    attempt._used = true;
    var interval = attempt.interval;
    while (DateTime.now().isBefore(attempt.expiresAt)) {
      if (cancelled()) throw const AuthFailure('authorization_cancelled');
      await Future<void>.delayed(interval);
      if (cancelled()) throw const AuthFailure('authorization_cancelled');
      if (!DateTime.now().isBefore(attempt.expiresAt)) break;
      http.Response response;
      try {
        final request = http.Request('POST', _token)
          ..followRedirects = false
          ..headers['Accept'] = 'application/json'
          ..bodyFields = {
            'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
            'client_id': _clientId, 'device_code': attempt._deviceCode,
          };
        response = await _client.send(request).then(http.Response.fromStream)
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        throw const AuthFailure('device_token_network_or_response_error');
      }
      if (cancelled()) throw const AuthFailure('authorization_cancelled');
      if (!DateTime.now().isBefore(attempt.expiresAt)) break;
      if (response.statusCode != 200 && response.statusCode != 400) {
        throw AuthFailure('device_token_http_' + response.statusCode.toString());
      }
      Map<String, dynamic> data;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) throw const FormatException();
        data = decoded;
      } catch (_) {
        throw const AuthFailure('invalid_device_token_response');
      }
      if (response.statusCode == 200) {
        final session = await _finish(data);
        if (cancelled()) throw const AuthFailure('authorization_cancelled');
        return session;
      }
      switch (data['error']) {
        case 'authorization_pending': continue;
        case 'slow_down':
          interval += const Duration(seconds: 5);
          continue;
        case 'authorization_declined':
        case 'access_denied':
          throw const AuthFailure('authorization_declined');
        case 'expired_token':
          throw const AuthFailure('authorization_expired');
        default:
          throw const AuthFailure('device_token_rejected');
      }
    }
    throw const AuthFailure('authorization_expired');
  }

  Future<VerifiedSession> _finish(Map<String, dynamic> msa) async {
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
