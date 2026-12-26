import 'dart:convert';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:cheems_launcher/historical_profile.dart';
import 'package:cheems_launcher/verified_legacy.dart';
import 'package:cheems_launcher/verified_quilt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> profile(String mc, String loader, List<String> paths) => {
  'inheritsFrom':loader=='ornithe'?'$mc-vanilla':mc,
  'mainClass':loader=='quilt'?'org.quiltmc.loader.impl.launch.knot.KnotClient':'net.fabricmc.loader.impl.launch.knot.KnotClient',
  'arguments':{'game':[],'jvm':['-XX:+UnlockDiagnosticVMOptions','-XX:-UseBASE64Intrinsics']},
  'libraries':paths.map((path) {
    final split=path.split('/');
    final i=split.length-3;
    return {'name':'${split.take(i).join(".")}:${split[i]}:${split[i+1]}'};
  }).toList(),
};

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('verified releases and mappings survive alongside prior loaders',() async {
    expect(ornitheAdditions,hasLength(31));
    expect(legacyfabricAdditions,hasLength(4));
    expect(quiltProfiles25,hasLength(7));
    expect(loadersFor('1.14.4').keys,containsAll(['fabric','quilt','ornithe']));
    expect(loadersFor('1.12.2').keys,containsAll(['forge','liteloader','legacyfabric','ornithe']));
    expect(loadersFor('1.7.7'),isNot(contains('ornithe')));
    expect(loadersFor('1.5.2'),isNot(contains('legacyfabric')));
    expect(loaderVersions('26.4.1','quilt'),['0.30.1','0.30.0']);
    expect(versionLibraries('26.4.1','quilt','0.30.2'),throwsA(anything));
    var checked=0;
    for(final pair in {'ornithe':ornitheAdditions.keys,'legacyfabric':legacyfabricAdditions.keys,'quilt':quiltProfiles25.keys}.entries) {
      for(final game in pair.value) {
        final id=pair.key;
        expect(loadersFor(game),contains(id));
        for(final rev in loaderVersions(game,id)) {
          final libs=await versionLibraries(game,id,rev);
          final paths=libs.map((l)=>l.$1).toList();
          if(id=='quilt') {
            expect(paths,hasLength(9));
            expect(paths.any((p)=>p.contains('intermediary')||p.contains('/hashed/')),isFalse);
          }
          final client=MockClient((request) async {
            expect(request.url.host,{'ornithe':'meta.ornithemc.net','legacyfabric':'meta.legacyfabric.net','quilt':'meta.quiltmc.org'}[id]);
            expect(request.url.path, endsWith('/$game/$rev/profile/json'));
            return http.Response(jsonEncode(profile(game,id,paths)),200);
          });
          await checkKnotProfile(client,game,id,rev,paths);
          checked++;
        }
      }
    }
    expect(checked,89);
  });
  test('reject mismatched profiles, omitted and duplicate dependencies and redirects', ()async{
    const game='1.12.2',loader='ornithe',rev='0.16.14';
    final paths=loaderLibraries(game,loader).map((l)=>l.$1).toList();
    final valid=profile(game,loader,paths);
    for(final v in [
      {...valid,'inheritsFrom':'1.12.1-vanilla'},
      {...valid,'mainClass':'wrong'},
      {...valid,'libraries':[]},
      {...valid,'libraries':[...(valid['libraries'] as List),valid['libraries'][0]]},
      {...valid,'libraries':List.of(valid['libraries'])..removeLast()},
    ]){
      await expectLater(checkKnotProfile(MockClient((_)async=>http.Response(jsonEncode(v),200)),game,loader,rev,paths), throwsFormatException);
    }
    await expectLater(checkKnotProfile(MockClient((_)async=>http.Response(jsonEncode(valid),302)),game,loader,rev,paths), throwsFormatException);
  });
}
