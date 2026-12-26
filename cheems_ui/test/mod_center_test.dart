import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cheems_launcher/modrinth_client.dart' show ModrinthClient;
import 'package:cheems_launcher/mod_center.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('required dependencies are checked against exact version conflicts',()async {
    Map<String,dynamic> release(String project,String version,List deps)=>{
      'id':version,'project_id':project,'loaders':['fabric'],'game_versions':['1.21.1'],
      'dependencies':deps,'files':[{'primary':true,'filename':'file.jar'}],
    };
    final client=ModrinthClient(client:MockClient((request)async=>http.Response(
      jsonEncode(release('library','actual',[])),200)));
    addTearDown(client.close);
    Future<List> resolve(String bad,String required)=>client.dependencyTree(release('root','one',[
      {'dependency_type':'required','project_id':'library','version_id':required},
      {'dependency_type':'incompatible','project_id':'library','version_id':bad},
    ]),'1.21.1','fabric');
    expect(await resolve('other','actual'),hasLength(2));
    await expectLater(resolve('actual','actual'),throwsFormatException);
    await expectLater(resolve('other','wrong'),throwsFormatException);
  });

  test('Mod installation requires the exact game version and loader', () {
    final entry = {
      'game_versions': ['1.21', '1.21.1'],
      'loaders': ['fabric', 'quilt'],
    };
    expect(isCompatibleModVersion(entry, '1.21.1', 'fabric'), isTrue);
    expect(isCompatibleModVersion(entry, '1.21.1', 'forge'), isFalse);
    expect(isCompatibleModVersion(entry, '1.21.4', 'fabric'), isFalse);
    expect(isCompatibleModVersion(entry, '1.21.1', ''), isTrue);
  });
}
