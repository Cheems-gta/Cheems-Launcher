import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/downloads.dart';

void main() {
  const id = '1.21';
  final data = utf8.encode('test client bytes');
  final hash = sha1.convert(data).toString();
  const metadataUrl = 'https://piston-meta.mojang.com/test.json';
  const clientUrl = 'https://piston-data.mojang.com/test.jar';
  final metadata = utf8.encode(jsonEncode({'id':id,'mainClass':'example.Main','javaVersion':{'majorVersion':21},
    'downloads':{'client':{'url':clientUrl,'sha1':hash,'size':data.length}}}));
  final version = GameVersion(id,'release','2024-01-01',url:metadataUrl,sha1:sha1.convert(metadata).toString());
  test('rejects traversal and non-official urls', () {
    expect(() => safeVersionId('../x'), throwsFormatException);
    expect(() => trustedUri('http://piston-data.mojang.com/x', {'piston-data.mojang.com'}), throwsFormatException);
    expect(() => trustedUri('https://example.com/x', {'piston-data.mojang.com'}), throwsFormatException);
  });
  test('checks metadata, downloads and reuses verified file', () async {
    final temp = await Directory.systemTemp.createTemp('cheems-test-');
    addTearDown(() => temp.delete(recursive:true));
    var requests = 0;
    final client = MockClient((req) async {
      if(req.url.toString()==metadataUrl) return http.Response.bytes(metadata,200);
      requests++;
      return http.Response.bytes(data,200);
    });
    addTearDown(client.close);
    final service = DownloadService(client);
    final details = await service.details(version);
    expect(details.javaMajor,21);
    final file = await service.downloadClient(details,temp);
    expect(await file.readAsBytes(),data);
    await service.downloadClient(details,temp);
    expect(requests,1);
  });
  test('rejects corrupt client and does not leave final file', () async {
    final temp = await Directory.systemTemp.createTemp('cheems-test-');
    addTearDown(() => temp.delete(recursive:true));
    final client = MockClient((req) async => http.Response.bytes(List.filled(data.length,0),200));
    addTearDown(client.close);
    final service=DownloadService(client);
    final details=VersionDetails.parse(metadata,id);
    await expectLater(service.downloadClient(details,temp),throwsFormatException);
    expect(await File('${temp.path}/versions/$id/$id.jar').exists(),false);
  });
  test('rejects corrupt metadata', () async {
    final client=MockClient((req) async => http.Response('{}',200));
    addTearDown(client.close);
    await expectLater(DownloadService(client).details(version),throwsFormatException);
  });
}
