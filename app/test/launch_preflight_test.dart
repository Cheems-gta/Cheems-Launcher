import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/launch_preflight.dart';

void main(){
  final jar=utf8.encode('client');
  final index=utf8.encode('{"objects":{}}');
  String hash(List<int> b)=>sha1.convert(b).toString();
  final metadata=utf8.encode(jsonEncode({'id':'1.21','mainClass':'Example','downloads':{'client':{
    'url':'https://piston-data.mojang.com/client.jar','sha1':hash(jar),'size':jar.length}},
    'assetIndex':{'id':'17','url':'https://piston-meta.mojang.com/index.json','sha1':hash(index),'size':index.length},
    'libraries':[]}));
  final version=GameVersion('1.21','release','2024-01-01',sha1:hash(metadata));
  test('checks absence, complete data and corruption without claiming game is playable',()async{
    final root=await Directory.systemTemp.createTemp('cheems-preflight-');
    addTearDown(()=>root.delete(recursive:true));
    Future<void> write(String path,List<int> bytes)async{
      final file=File('${root.path}/$path');
      await file.parent.create(recursive:true);
      await file.writeAsBytes(bytes);
    }
    expect((await inspectLocalGame(version,root)).dataReady,false);
    await write('versions/1.21/1.21.json',metadata);
    await write('assets/indexes/17.json',index);
    await write('versions/1.21/1.21.jar',jar);
    final progress=<List<int>>[];
    final ready=await inspectLocalGame(version,root,onProgress:(n,total)=>progress.add([n,total]));
    expect(progress.first,[0,1]);
    expect(progress.last,[1,1]);
    expect(ready.dataReady,true);
    expect(ready.message,contains('校验通过'));
    await write('versions/1.21/1.21.jar',List.filled(jar.length,0));
    final bad=await inspectLocalGame(version,root);
    expect(bad.dataReady,false);
    expect(bad.message,contains('versions/1.21/1.21.jar'));
  });
}
