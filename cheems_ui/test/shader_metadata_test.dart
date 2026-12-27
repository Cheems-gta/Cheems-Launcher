import 'dart:convert';
import 'package:cheems_launcher/install_components.dart';
import 'package:cheems_launcher/shader_releases.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Oculus 1.18.2 selects its exact Forge renderer and can be deselected',() async {
    final c=await ComponentCatalog.read();
    final p=c.plan('1.18.2','forge');
    expect(c.plan('1.16.5','forge').engineFiles.map((f)=>f['id']), ['SPCLqJn1','YDAuLUY8']);
    expect(p.engineName,'Oculus');
    expect(p.jars,isEmpty);
    p.selectShader(true,null);
    expect(p.jars.map((e)=>e['id']),['UynWw2df','9DCa1IzX']);
    final meta=jsonDecode(await rootBundle.loadString('assets/forge/shader-metadata.json')) as Map;
    expect(acceptsShaderRecipe('1.18.2','forge',[p.engineFiles.first],meta),isFalse);
    expect(acceptsShaderRecipe('1.18.1','forge',p.engineFiles,meta),isFalse);
    expect(acceptsShaderRecipe('1.18.2','fabric',p.engineFiles,meta),isFalse);
    p.selectShader(false,null);
    expect(p.jars,isEmpty);
  });

  test('NeoForge uses one engine and its matching renderer',()async {
    final catalog=await ComponentCatalog.read();
    final p=catalog.plan('1.21.1','neoforge');
    expect(validNeoPair(p.neoFiles.take(1).toList()),isFalse);
    expect(catalog.plan('1.21.1','fabric').neoFiles,isEmpty);
    expect(catalog.plan('1.21.2','neoforge').neoFiles,isEmpty);
    p.chooseNeo();
    expect(p.engineName,'NeOculus');
    expect(p.jars.map((e)=>e['id']),['J7b96IEd','ZMibIRkN']);
    p.selectShader(true,null);
    expect(p.engineName,'Iris');
    expect(p.jars.any((e)=>e['id']=='ZMibIRkN'),isFalse);
    p.selectShader(false,null);
    expect(p.jars,isEmpty);
  });

  test('publisher rules are enforced without dropping packs or other loaders', () async {
    final raw = jsonDecode(await rootBundle.loadString('assets/forge/shaders.json')) as Map;
    final c = await ComponentCatalog.read();
    expect(raw.keys.toSet().difference(c.shaders.keys.toSet()), {
      '1.17-quilt', '1.18-quilt', '1.18.1-quilt', '1.19.1-forge',
    });
    for (final id in ['1.17', '1.18', '1.18.1']) {
      expect(c.plan(id, 'fabric').engineFiles, isNotEmpty);
      expect(c.plan(id, 'quilt').engineFiles, isEmpty);
      expect(c.plan(id, 'quilt').packs, contains('BSL'));
    }
    expect(c.plan('1.19.1', 'forge').supportsOptiFine, isTrue);
    expect(c.plan('1.19', 'forge').engineFiles.map((f) => f['id']),
        unorderedEquals(['Ti8TJ58B', 'w6asrex4']));
    expect(c.plan('1.21.1', 'quilt').engineFiles, isNotEmpty);
  });

  test('engine and dependencies must all match the selected instance', () async {
    final c = await ComponentCatalog.read();
    final pins = c.plan('1.19', 'forge').engineFiles;
    final metadata = jsonDecode(
        await rootBundle.loadString('assets/forge/shader-metadata.json')) as Map;
    bool accepted(List files) => acceptsShaderRecipe('1.19', 'forge', files, metadata);
    expect(accepted(pins), isTrue);
    expect(accepted([pins.first]), isFalse);
    expect(accepted([...pins, pins.last]), isFalse);
    expect(acceptsShaderRecipe('1.19.1', 'forge', pins, metadata), isFalse);
    expect(acceptsShaderRecipe('1.19', 'neoforge', pins, metadata), isFalse);
    final rule = metadata['Ti8TJ58B']['dependencies'][0] as Map;
    rule['dependency_type'] = 'incompatible';
    expect(accepted(pins), isFalse);
    rule['dependency_type'] = 'required';
    rule['version_id'] = '6YKudvQ5';
    expect(accepted(pins), isFalse);
    rule['version_id'] = null;
    expect(accepted(pins), isTrue);
    metadata['w6asrex4']['sha512'] = 'changed';
    expect(accepted(pins), isFalse);
    metadata.remove('w6asrex4');
    expect(accepted(pins), isFalse);
  });
}
