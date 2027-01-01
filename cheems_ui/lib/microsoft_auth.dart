// Official public-client authentication; interactive UI uses device authorization.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/retry.dart';

class AuthFailure implements Exception {
  final String reason;
  final String? correlationVector;
  const AuthFailure(this.reason, {this.correlationVector});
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

enum OfflineKind { local, owned, trial }

class OfflineGameProfile {
  final String profileId, playerName;
  final OfflineKind kind;
  bool get demo => kind == OfflineKind.trial;
  const OfflineGameProfile._(this.profileId, this.playerName, this.kind);

  factory OfflineGameProfile.local(String name) =>
      OfflineGameProfile._named(name, OfflineKind.local);

  factory OfflineGameProfile.trial(String name) =>
      OfflineGameProfile._named(name, OfflineKind.trial);

  factory OfflineGameProfile._named(String name, OfflineKind kind) {
    if (!RegExp(r'^[A-Za-z0-9_]{3,16}$').hasMatch(name)) {
      throw const AuthFailure('invalid_local_name');
    }
    final bytes = List<int>.of(md5.convert(utf8.encode('OfflinePlayer:$name')).bytes);
    bytes[6] = (bytes[6] & 0x0f) | 0x30;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final id = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return OfflineGameProfile._(id, name, kind);
  }

  // A local nickname is scoped to the verified account. Keep the UUID so
  // changing the display name never changes the player's inventory.
  OfflineGameProfile withNickname(String name) {
    if (kind != OfflineKind.owned || !RegExp(r'^[A-Za-z0-9_]{3,16}$').hasMatch(name)) {
      throw const AuthFailure('invalid_local_name');
    }
    return OfflineGameProfile._(profileId, name, OfflineKind.owned);
  }

  static OfflineGameProfile? restore(String? value) {
    final match = RegExp(r'^([0-9a-fA-F]{32}):([A-Za-z0-9_]{1,16})$')
        .firstMatch(value ?? '');
    return match == null ? null : OfflineGameProfile._(match[1]!, match[2]!, OfflineKind.owned);
  }

  // Only the verified account format can be restored to the ownership cache.
  String encode() => kind == OfflineKind.owned ? '$profileId:$playerName' : '${kind.name}:$playerName';
}

class VerifiedSession {
  final String clientId;
  final String? xboxUserId;
  final String profileId;
  final String playerName;
  final String _accessToken;
  // Process memory only. Never expose the refresh grant to the game or preferences.
  final String? _refreshToken;
  bool get canRefresh => _refreshToken != null;
  final DateTime expiresAt;
  VerifiedSession._(this.profileId, this.playerName, this._accessToken, this.expiresAt, this.clientId, this.xboxUserId, this._refreshToken);
  bool get isExpired => !DateTime.now().isBefore(expiresAt);
  OfflineGameProfile get offlineProfile => OfflineGameProfile._(profileId, playerName, OfflineKind.owned);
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
  static const _scope = 'XboxLive.signin offline_access';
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
        user.length > 32 || !RegExp(r'^[A-Za-z0-9-]+$').hasMatch(user) ||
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
    void Function(String)? onStage,
  }) async {
    if (!identical(attempt._owner, _owner) || attempt._used) {
      throw const AuthFailure('authorization_expired_or_used');
    }
    attempt._used = true;
    var interval = attempt.interval;
    var consecutiveFailures = 0;
    while (DateTime.now().isBefore(attempt.expiresAt)) {
      if (cancelled()) throw const AuthFailure('authorization_cancelled');
      final remaining = attempt.expiresAt.difference(DateTime.now());
      final delay = interval * (1 << consecutiveFailures);
      await Future<void>.delayed(delay < remaining ? delay : remaining);
      if (cancelled()) throw const AuthFailure('authorization_cancelled');
      if (!DateTime.now().isBefore(attempt.expiresAt)) break;
      http.Response response;
      try {
        response = await _pollDeviceToken(attempt);
      } on Exception catch (e) {
        if (cancelled()) throw const AuthFailure('authorization_cancelled');
        // Do not retry or bypass TLS validation failures; never expose raw exceptions.
        if (e is TlsException) {
          throw const AuthFailure('device_token_tls_error');
        }
        final String reason;
        if (e is TimeoutException) {
          reason = 'device_token_timeout';
        } else if (e is SocketException || e is HttpException || e is http.ClientException) {
          reason = 'device_token_connection_error';
        } else if (e is FormatException) {
          throw const AuthFailure('invalid_device_token_response');
        } else {
          throw const AuthFailure('device_token_request_failed');
        }
        if (++consecutiveFailures >= 3) throw AuthFailure(reason);
        continue;
      }
      if (cancelled()) throw const AuthFailure('authorization_cancelled');
      if (!DateTime.now().isBefore(attempt.expiresAt)) break;
      // A transient gateway failure is not an OAuth rejection.
      if (const {502, 503, 504}.contains(response.statusCode)) {
        if (++consecutiveFailures >= 3) {
          throw AuthFailure('device_token_http_${response.statusCode}');
        }
        continue;
      }
      consecutiveFailures = 0;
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
        final session = await _finish(data, onStage: onStage);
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
          throw AuthFailure(_deviceError('device_token_rejected', data));
      }
    }
    throw const AuthFailure('authorization_expired');
  }

  Future<http.Response> _pollDeviceToken(DeviceAuthorization attempt) {
    final abort = Completer<void>();
    final request = http.AbortableRequest('POST', _token, abortTrigger: abort.future)
      ..followRedirects = false
      ..headers['Accept'] = 'application/json'
      ..bodyFields = {
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
        'client_id': _clientId, 'device_code': attempt._deviceCode,
      };
    return _client.send(request).then(http.Response.fromStream).timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        abort.complete();
        throw TimeoutException('Microsoft device token request timed out');
      },
    );
  }

  static String _deviceError(String reason, Map<String, dynamic> data) {
    final codes = data['error_codes'];
    if (codes is List && codes.isNotEmpty) {
      final code = codes.first;
      if (code is int && code > 0 && code <= 99999999) {
        return '$reason (AADSTS$code)';
      }
    }
    return reason;
  }

  Future<VerifiedSession> refresh(VerifiedSession previous) async {
    final grant = previous._refreshToken;
    if (previous.clientId != _clientId || grant == null) {
      throw const AuthFailure('reauthorization_required');
    }
    final msa = await _request(_token, 'refresh', form: {
      'client_id': _clientId, 'grant_type': 'refresh_token',
      'refresh_token': grant, 'scope': _scope,
    });
    // Re-run Xbox, XSTS, Java entitlement and profile verification after rotation.
    if (!msa.containsKey('refresh_token')) msa['refresh_token'] = grant;
    final current = await _finish(msa);
    if (current.profileId.toLowerCase() != previous.profileId.toLowerCase() ||
        (previous.xboxUserId != null && current.xboxUserId != previous.xboxUserId)) {
      throw const AuthFailure('refresh_identity_changed');
    }
    return current;
  }

  Future<VerifiedSession> _finish(Map<String, dynamic> msa, {void Function(String)? onStage}) async {
    onStage?.call('xbox');
    final xbox = await _request(Uri.https('user.auth.xboxlive.com', '/user/authenticate'), 'xbox', json: {
      'Properties': {'AuthMethod': 'RPS', 'SiteName': 'user.auth.xboxlive.com',
        'RpsTicket': 'd=' + _requiredString(msa, 'access_token')},
      'RelyingParty': 'http://auth.xboxlive.com', 'TokenType': 'JWT',
    });
    onStage?.call('xsts');
    final xsts = await _request(Uri.https('xsts.auth.xboxlive.com', '/xsts/authorize'), 'xsts', json: {
      'Properties': {'SandboxId': 'RETAIL', 'UserTokens': [_requiredString(xbox, 'Token')]},
      'RelyingParty': 'rp://api.minecraftservices.com/', 'TokenType': 'JWT',
    });
    final hash = _userHash(xsts);
    if (hash != _userHash(xbox)) throw const AuthFailure('xbox_identity_mismatch');
    onStage?.call('minecraft');
    final mc = await _request(Uri.https('api.minecraftservices.com', '/authentication/login_with_xbox'), 'minecraft', json: {
      'identityToken': 'XBL3.0 x=' + hash + ';' + _requiredString(xsts, 'Token'),
    });
    final token = _requiredString(mc, 'access_token');
    final expires = mc['expires_in'];
    if (expires is! int || expires <= 0 || expires > 86400 * 7) {
      throw const AuthFailure('invalid_token_expiration');
    }
    final expiration = DateTime.now().add(Duration(seconds: expires));
    onStage?.call('ownership');
    final ownership = await _request(Uri.https('api.minecraftservices.com', '/entitlements/mcstore'), 'ownership', bearer: token);
    final items = ownership['items'];
    // Conservative first-release gate. Unknown entitlement variants fail closed.
    if (items is! List || !items.any((item) => item is Map &&
        (item['name'] == 'product_minecraft' || item['name'] == 'game_minecraft'))) {
      throw const AuthFailure('java_ownership_not_verified');
    }
    onStage?.call('profile');
    final profile = await _request(Uri.https('api.minecraftservices.com', '/minecraft/profile'), 'profile', bearer: token);
    final id = _requiredString(profile, 'id');
    final name = _requiredString(profile, 'name');
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(id) ||
        !RegExp(r'^[A-Za-z0-9_]{1,16}$').hasMatch(name)) {
      throw const AuthFailure('invalid_minecraft_profile');
    }
    if (!DateTime.now().isBefore(expiration)) throw const AuthFailure('session_expired');
    final xid = xsts['DisplayClaims']['xui'][0]['xid'];
    final grant = msa['refresh_token'];
    return VerifiedSession._(id, name, token, expiration, _clientId,
        xid is String && RegExp(r'^[0-9]+$').hasMatch(xid) ? xid : null,
        grant is String && grant.isNotEmpty ? grant : null);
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
      if (stage == 'xbox' || stage == 'xsts') {
        request.headers['x-xbl-contract-version'] = '1';
      }
      if (bearer != null) request.headers['Authorization'] = 'Bearer $bearer';
      if (form != null) {
        request.bodyFields = form;
      } else if (json != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(json);
      }
      final service = form == null
          ? RetryClient(_client, retries: 2,
              when: (response) => const {502, 503, 504}.contains(response.statusCode),
              whenError: (error, _) => error is http.ClientException)
          : _client;
      final response = await service.send(request).then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        // Never include provider bodies, callback URLs, tokens or codes.
        final reason = stage + '_http_' + response.statusCode.toString();
        final xboxDenied = (stage == 'xbox' || stage == 'xsts') && response.statusCode == 401;
        final vector = xboxDenied ? response.headers['ms-cv'] : null;
        final supportReference = vector != null && vector.length <= 128 &&
            RegExp(r'^(?:[A-Za-z0-9+/]{16}|[A-Za-z0-9+/]{22})(?:\.[0-9]+)+!?$').hasMatch(vector)
            ? vector : null;
        if (stage == 'device_code' || xboxDenied) {
          Map<String, dynamic>? data;
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map<String, dynamic>) data = decoded;
          } on FormatException {
            // Keep the HTTP status when the service returns non-JSON.
          }
          if (data != null && stage == 'device_code') throw AuthFailure(_deviceError(reason, data));
          if (stage == 'xbox' || stage == 'xsts') {
            for (final raw in [data?['XErr'], response.headers['x-err']]) {
              final code = raw is String && RegExp(r'^[0-9]{1,10}$').hasMatch(raw)
                  ? int.tryParse(raw) : raw;
              if (code is int && code > 0 && code <= 0xffffffff) {
                throw AuthFailure('${stage}_401_$code', correlationVector: supportReference);
              }
            }
          }
        }
        throw AuthFailure(reason, correlationVector: supportReference);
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
