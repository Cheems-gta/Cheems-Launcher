import 'dart:convert';
import 'dart:io';
import 'package:cheems_launcher/app_update.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
  final packet={'version':'cheems.38','code':1399,'size':3,'sha256':sha256.convert([1,2,3]).toString()};
  test('fixed release origin and bounded manifest',(){
    final item=AndroidUpdate.parse(jsonEncode(packet));
    expect(item.url.toString(),'https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-38/Cheems-Launcher-cheems.38.apk');
    for(final bad in [{'version':'../test'},{'size':-1},{'sha256':'abc'},{'size':2000000000},{'code':0}]) {
      expect(()=>AndroidUpdate.parse(jsonEncode({...packet,...bad})),throwsFormatException);
    }
  });
  test('valid cache is reusable and a failed update never replaces it',()async{
    final root=await Directory.systemTemp.createTemp('update');
    addTearDown(()=>root.delete(recursive:true));
    final target=File('${root.path}/update.apk');
    final item=AndroidUpdate.parse(jsonEncode(packet));
    await item.save(target,Stream.value([1,2,3]),(_){});
    await expectLater(item.save(target,Stream<List<int>>.error(const SocketException('offline')),(_){}),
        throwsA(isA<SocketException>()));
    expect(await item.valid(target),true);
    expect(await root.list().length,1);
    for (final bytes in [[1],[3,2,1],[1,2,3,4]]) {
      await expectLater(item.save(target,Stream.value(bytes),(_){}),throwsFormatException);
      expect(await item.valid(target),true);
      expect(await root.list().length,1);
    }
  });
}
