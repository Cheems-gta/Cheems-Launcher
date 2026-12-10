import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cheems_launcher/downloads.dart';
import 'package:cheems_launcher/game_install.dart';

void main(){
  final clientBytes=utf8.encode('client');
  final libraryBytes=utf8.encode('library');
  final assetBytes=utf8.encode('asset');
  String hash(List<int> bytes)=>sha1.convert(bytes).toString();
  final assetHash=hash(assetBytes);
  final indexBytes=utf8.encode(jsonEncode({'objects':{
    'sound/a':{'hash':assetHash,'size':assetBytes.length},
    'sound/b':{'hash':assetHash,'size':assetBytes.length},
  }}));
  Map<String,dynamic> file(String url,List<int> bytes)=>{'url':url,'sha1':hash(bytes),'size':bytes.length};
  const clientUrl='https://piston-data.mojang.com/client.jar';
  const libUrl='https://libraries.minecraft.net/example.jar';
  const indexUrl='https://piston-meta.mojang.com/index.json';
  final artifact={...file(libUrl,libraryBytes),'path':'example/example.jar'};
  final metadata=utf8.encode(jsonEncode({
    'id':'1.21','mainClass':'Example','downloads':{'client':file(clientUrl,clientBytes)},
    'assetIndex':{...file(indexUrl,indexBytes),'id':'17'},
    'libraries':[
      {'name':'example:library:1','downloads':{'artifact':artifact}},
      {'name':'org.lwjgl:lwjgl:1:natives-linux','downloads':{'artifact':artifact}},
      {'name':'example:windows:1','rules':[{'action':'allow','os':{'name':'windows'}}],'downloads':{'artifact':artifact}},
    ],
  }));
  test('filters desktop natives and Windows-only libraries; deduplicates assets',(){
    final plan=AndroidGamePlan.parse(metadata);
    expect(plan.libraries.length,1);
    expect(AndroidGamePlan.assetObjects(indexBytes).length,1);
    expect(()=>safeInstallPath('../escape'),throwsFormatException);
    expect(()=>safeInstallPath('libraries/../escape'),throwsFormatException);
  });
  test('downloads complete data plan, verifies hashes, and reuses files',() async {
    final root=await Directory.systemTemp.createTemp('cheems-install-');
    addTearDown(()=>root.delete(recursive:true));
    var requests=0;
    final mock=MockClient((req) async {
      requests++;
      if(req.url.toString()==clientUrl) return http.Response.bytes(clientBytes,200);
      if(req.url.toString()==libUrl) return http.Response.bytes(libraryBytes,200);
      if(req.url.toString()==indexUrl) return http.Response.bytes(indexBytes,200);
      if(req.url.host=='resources.download.minecraft.net') return http.Response.bytes(assetBytes,200);
      return http.Response('unexpected',404);
    });
    addTearDown(mock.close);
    final details=VersionDetails.parse(metadata,'1.21');
    final installer=GameInstaller(mock);
    InstallProgress? progress;
    await installer.install(details,root,onProgress:(p)=>progress=p);
    expect(progress!.completed,3);
    expect(await File('${root.path}/versions/1.21/1.21.json').readAsBytes(),metadata);
    expect(await File('${root.path}/versions/1.21/1.21.jar').readAsBytes(),clientBytes);
    expect(await File('${root.path}/libraries/example/example.jar').readAsBytes(),libraryBytes);
    expect(await File('${root.path}/assets/objects/${assetHash.substring(0,2)}/$assetHash').readAsBytes(),assetBytes);
    expect(requests,4);
    await installer.install(details,root,onProgress:(_){});
    expect(requests,4);
  });
  test('free worker starts assets before a slow client finishes',() async {
    final root=await Directory.systemTemp.createTemp('cheems-pool-');
    addTearDown(()=>root.delete(recursive:true));
    final release=Completer<void>();
    var assetStarted=false;
    final mock=MockClient((req) async {
      if(req.url.toString()==clientUrl) {
        await release.future;
        return http.Response.bytes(clientBytes,200);
      }
      if(req.url.toString()==libUrl) return http.Response.bytes(libraryBytes,200);
      if(req.url.toString()==indexUrl) return http.Response.bytes(indexBytes,200);
      assetStarted=true;
      if(!release.isCompleted) release.complete();
      return http.Response.bytes(assetBytes,200);
    });
    addTearDown(mock.close);
    await GameInstaller(mock,concurrency:2).install(VersionDetails.parse(metadata,'1.21'),root,onProgress:(_){}).timeout(const Duration(seconds:10));
    expect(assetStarted,true);
  });
  test('temporary HTTP failure retries and counts only completed bytes',() async {
    final root=await Directory.systemTemp.createTemp('cheems-retry-');
    addTearDown(()=>root.delete(recursive:true));
    var tries=0;
    final mock=MockClient((req) async {
      if(req.url.toString()==clientUrl) {
        tries++;
        return tries==1 ? http.Response('',503) : http.Response.bytes(clientBytes,200);
      }
      if(req.url.toString()==libUrl) return http.Response.bytes(libraryBytes,200);
      if(req.url.toString()==indexUrl) return http.Response.bytes(indexBytes,200);
      return http.Response.bytes(assetBytes,200);
    });
    addTearDown(mock.close);
    InstallProgress? progress;
    await GameInstaller(mock).install(VersionDetails.parse(metadata,'1.21'),root,onProgress:(p)=>progress=p);
    expect(tries,2);
    expect(progress!.bytes,clientBytes.length+libraryBytes.length+assetBytes.length);
    expect(progress!.completed,3);
  });
  test('corrupt game asset blocks completion',() async {
    final root=await Directory.systemTemp.createTemp('cheems-corrupt-');
    addTearDown(()=>root.delete(recursive:true));
    final mock=MockClient((req) async {
      if(req.url.toString()==clientUrl) return http.Response.bytes(clientBytes,200);
      if(req.url.toString()==libUrl) return http.Response.bytes(libraryBytes,200);
      if(req.url.toString()==indexUrl) return http.Response.bytes(indexBytes,200);
      return http.Response.bytes(List.filled(assetBytes.length,0),200);
    });
    addTearDown(mock.close);
    await expectLater(GameInstaller(mock).install(VersionDetails.parse(metadata,'1.21'),root,onProgress:(_){}),throwsFormatException);
    expect(await File('${root.path}/versions/1.21/1.21.json').exists(),false);
  });
}
