import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cheems_launcher/catalog.dart';
import 'package:cheems_launcher/install_components.dart';
import 'package:cheems_launcher/standalone_shader.dart';
import 'package:cheems_launcher/mod_loaders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Account for every candidate through the current component catalog', () async {
    final rows=jsonDecode(File('../audit/loader_matrix/baseline.json').readAsStringSync()) as List;
    final catalog=await ComponentCatalog.read();
    final results=<String,dynamic>{};
    final output=File('live-results.json');
    for(final row in rows){
      final String g=row['mc'],label=row['loader'];
      final id=modLoaders.keys.where((k)=>modLoaders[k]==label).firstOrNull;
      final plans=loadersFor(g).keys.map((k)=>catalog.plan(g,k));
      final routes=<String>[
        if(id!=null && loadersFor(g).containsKey(id)) ...loaderVersions(g,id),
        if(label=='OptiFine' && shaderInstallers.containsKey(g)) 'standalone',
        if(row['kind']=='光影') for (final p in plans)
          if ((p.engineFiles.isNotEmpty && p.engineName==label) || (label=='OptiFine' && p.supportsOptiFine) || (label=='NeOculus' && p.neoFiles.isNotEmpty)) p.loader,
      ];
      final result=<String,dynamic>{'routes':routes};
      results['$g/$label']=result;
    }
    expect(results.length,560);
    final expected=jsonDecode(File('../audit/loader_matrix/inventory-39.23.json').readAsStringSync()) as Map;
    expected['1.18.2/Forge']={'routes':['40.3.12','40.3.11','40.2.9']};
    expected['1.16.5/Oculus']={'routes':['forge']};
    expected['1.18.2/Oculus']={'routes':['forge']};
    expected['1.7.10/Forge']={'routes':['10.13.4.1614-1.7.10']};
    expected['1.8.9/Forge']={'routes':['11.15.1.2318-1.8.9']};
    expected['1.13.2/Forge']={'routes':['25.0.223','25.0.222']};
    expected['1.16.5/Forge']={'routes':['36.2.42','36.2.41']};
    expected['1.14.2/Forge']={'routes':['26.0.63']};
    expected['1.14.3/Forge']={'routes':['27.0.60']};
    expected['1.14.4/Forge']={'routes':['28.2.30']};
    expected['1.15/Forge']={'routes':['29.0.4']};
    expected['1.15.1/Forge']={'routes':['30.0.51']};
    expected['1.15.2/Forge']={'routes':['31.2.62']};
    expected['1.16.1/Forge']={'routes':['32.0.108']};
    expected['1.16.2/Forge']={'routes':['33.0.61']};
    expected['1.16.3/Forge']={'routes':['34.1.42']};
    expected['1.16.4/Forge']={'routes':['35.1.37']};
    expected['1.17.1/Forge']={'routes':['37.1.1','37.1.0','37.0.127','37.0.103']};
    expected['1.18/Forge']={'routes':['38.0.17','38.0.14']};
    expected['1.18.1/Forge']={'routes':['39.1.2','39.1.0']};
    expected['1.7.10/OptiFine']={'routes':['forge']};
    expected['1.18/OptiFine']={'routes':['forge']};
    expected['1.18.1/OptiFine']={'routes':['forge']};
    expected['1.18.2/OptiFine']={'routes':['forge']};
    expected['1.12.2/OptiFine']={'routes':['standalone']};
    expected['1.19.2/Forge']['routes'].add('43.2.14');
    expected['1.19.4/Forge']['routes'].add('45.1.0');
    expected['1.20.1/Forge']['routes'].add('47.2.18');
    expected['1.20.4/Forge']['routes'].add('49.0.31');
    expected['1.21.1/Forge']['routes'].add('52.0.16');
    expected['1.21.11/Forge']['routes'].add('61.0.8');
    expected['1.21.3/Forge']['routes'].add('53.0.25');
    expected['1.21.4/Forge']['routes'].add('54.0.34');
    for(final e in expected.entries){
      expect(results[e.key]['routes'],e.value['routes'],reason:e.key as String);
    }
    output.writeAsStringSync(jsonEncode(results));
  });
}
