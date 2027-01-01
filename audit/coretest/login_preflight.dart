// Run only on explicit request. Never display codes, open URLs or poll for tokens.
import 'dart:io';
import 'package:cheems_launcher/microsoft_auth.dart';
import 'package:http/http.dart' as http;

Future<void> main() async {
  final client = http.Client();
  try {
    final auth = MicrosoftAuth(
      client: client,
      clientId: Platform.environment['CHEEMS_MICROSOFT_CLIENT_ID'] ?? '',
    );
    await auth.beginDevice();
    stdout.writeln('Microsoft accepted the device authorization request. '
        'No sign-in, token exchange, XSTS or game entitlement tested.');
  } on AuthFailure catch (failure) {
    final reason = failure.reason;
    final safe = RegExp(r'^(application_registration_required|invalid_device_authorization|device_code_http_[0-9]{3})$');
    stderr.writeln(safe.hasMatch(reason) ? reason : 'Authorization request failed');
    exitCode = 1;
  } catch (_) {
    stderr.writeln('Device authorization could not be checked');
    exitCode = 1;
  } finally {
    client.close();
  }
}
