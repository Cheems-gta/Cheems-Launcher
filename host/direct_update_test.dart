import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/app_update.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global=null;
  test('manifest, pause mid-block, restart and verify the entire public APK',() async {
    const channel=MethodChannel('win.cheems/game');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'updateVersion');
      return 1407;
    });
    final dir=await Directory.systemTemp.createTemp('live-update');
    addTearDown(()=>dir.delete(recursive:true));
    final file=File('${dir.path}/update.apk');
    var offset=0;
    for(final pause in [true,false]) {
      final client=HttpClient();
      try {
        final next=(await availableUpdate(client))!;
        expect(next.url.host,'updates.cheems.win');
        expect(next.digest,'a164ad1abe9525d86e0783a6d0b293771a5a2fa9b8e659100c4ee75b518b7f08');
        print('Got ${next.version}, ${next.size} bytes from ${next.url.host}');
        var stop=false;
        final offsets=<int>[];
        await next.download(file,(first,last) async {
          offsets.add(first);
          final res=await getForTest(client,next.url,range:'bytes=$first-$last');
          expect(res.redirects,isEmpty);
          return (range:res.headers.value('content-range'),length:res.contentLength,data:res);
        },(fraction){if(pause && fraction>=0.03) stop=true;},cancelled:()=>stop);
        expect(offsets.first,offset);
        if(pause) {
          offset=await next.savedBytes(file);
          expect(offset,inExclusiveRange(0,AndroidUpdate.blockSize));
          expect(await file.exists(),false);
          print('Closed client at $offset');
        } else {
          expect(await next.valid(file),true);
          expect(await next.savedBytes(file),0);
          await file.copy('${Platform.environment["GITHUB_WORKSPACE"]!}/current.apk');
          print('Resumed at ${offsets.first}, ${offsets.length} requests, verified ${next.digest}');
        }
      } finally {client.close(force:true);}
    }
  });
}
