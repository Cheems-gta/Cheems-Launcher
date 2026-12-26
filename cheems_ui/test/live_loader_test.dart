import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/fabric.dart';
import 'package:cheems_launcher/historical_profile.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/install_components.dart';
import 'package:cheems_launcher/standalone_shader.dart';
import 'package:cheems_launcher/mod_loaders.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class LiveHttp extends HttpOverrides {}
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Verify exact pinned artifacts using the production downloader', () async {
    final rows=jsonDecode(File('../audit/loader_matrix/baseline.json').readAsStringSync()) as List;
    final catalog=await ComponentCatalog.read();
    final results=<String,dynamic>{};
    final output=File('live-results.json');
    final queue=<Future<void> Function()>[];
    final net=HttpOverrides.runWithHttpOverrides(()=>http.Client(), LiveHttp());
    final offline=MockClient((r)=>throw StateError('offline hit network'));
    final root=await Directory.systemTemp.createTemp('cheems-loader-check');
    for(final row in rows){
      final String g=row['mc'],label=row['loader'];
      final id=modLoaders.keys.where((k)=>modLoaders[k]==label).firstOrNull;
      final plans=loadersFor(g).keys.map((k)=>catalog.plan(g,k));
      final routes=<String>[
        if(id!=null && loadersFor(g).containsKey(id)) ...loaderVersions(g,id),
        if(label=='OptiFine' && shaderInstallers.containsKey(g)) 'standalone',
        if(row['kind']=='光影') for (final p in plans)
          if ((label=='NeOculus' && p.neoFiles.isNotEmpty) || (p.engineFiles.isNotEmpty && p.engineName==label) || (label=='OptiFine' && p.supportsOptiFine)) p.loader,
      ];
      final result=<String,dynamic>{'routes':routes};
      results['$g/$label']=result;
      if(id==null || !newKnotTarget(g,id)) continue;
      queue.add(() async {
        final dir=Directory('${root.path}/$g-$id');
        for(int i=0;i<2;i++){
          try {
            final files=await prepareLoader(g,id,dir,net,(_){});
            if(files.isEmpty) throw StateError('empty classpath');
            final cached=await prepareLoader(g,id,dir,offline,(_){});
            expect(cached,files);
            result['verified']=files.length;
            result.remove('error');
            print('Verified $g $id ${routes.first} · ${files.length} jars + offline');
            break;
          }catch(e){
            result['error']=e.toString();
            print('Retry $g $id $e');
          }
        }
        output.writeAsStringSync(jsonEncode(results));
      });
    }
    expect(results.length,560);
    expect(queue.length,42);
    output.writeAsStringSync(jsonEncode(results));
    Future<void> worker() async { while(queue.isNotEmpty) { await queue.removeLast()(); } }
    try{await Future.wait([worker(),worker(),worker(),worker()]);}finally{net.close();offline.close();await root.delete(recursive:true);}
    expect(results.values.where((v)=>v['verified']!=null).length,42);
  },timeout: const Timeout(Duration(minutes:20)));
}
