import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'microsoft_auth.dart';

class BrowserSignIn {
  static const _id = String.fromEnvironment('CHEEMS_MICROSOFT_CLIENT_ID');
  static const _host = String.fromEnvironment('CHEEMS_AUTH_HOST');
  static const available = _id != '' && _host != '';
  static VerifiedSession? _session;
  static bool _inProgress=false;

  static VerifiedSession? get session {
    if (_session?.isExpired == true) _session = null;
    return _session;
  }

  static void signOut() => _session = null;

  static Future<void> signIn() async {
    if(!available) throw const AuthFailure('application_registration_required');
    if(_inProgress) throw const AuthFailure('authorization_in_progress');
    _inProgress=true;
    final client = http.Client();
    try {
      final redirect = Uri.https(_host, '/oauth/callback');
      final auth = MicrosoftAuth(client: client, clientId: _id, redirectUri: redirect);
      final attempt = auth.begin();
      final response = await FlutterWebAuth2.authenticate(
        url: attempt.authorizationUri.toString(),
        callbackUrlScheme: 'https',
        options: FlutterWebAuth2Options(useWebview: false, httpsHost: redirect.host, httpsPath: redirect.path),
      );
      _session = await auth.complete(attempt, Uri.parse(response));
    } finally {
      client.close();
      _inProgress=false;
    }
  }
}
