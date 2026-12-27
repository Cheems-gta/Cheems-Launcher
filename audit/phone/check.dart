import 'dart:io';
import 'package:flutter/material.dart';
import 'app_update.dart';

// In this test app only, reject Cheems direct and GitHub network routes.
class GiteeOnly extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (uri) =>
        ['gitee.com', 'foruda.gitee.com', 'raw.giteeusercontent.com'].contains(uri.host)
          ? 'DIRECT' : 'PROXY 127.0.0.1:1';
    return client;
  }
}

void main() {
  HttpOverrides.global = GiteeOnly();
  runApp(const MaterialApp(home: Scaffold(
    body: SafeArea(child:HomeUpdate(visible:true)),
  )));
}
