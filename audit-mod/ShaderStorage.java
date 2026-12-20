package win.cheems.independent;

import java.nio.file.*;
import java.util.*;
import java.io.IOException;

public final class ShaderStorage {
    public static void main(String[] args) throws Exception {
        Path root=Files.createTempDirectory(Path.of(args[0]),"shader-check-");
        Path cache=Files.createDirectories(root.resolve("mod-cache"));
        Map<String,Object> instance=Map.of("game","1.12.2","loader","forge");
        Path forge=root.resolve("instances/1.12.2-forge");
        Path packs=Files.createDirectories(forge.resolve("shaderpacks"));
        for (String release : List.of("G5","F5")) {
            String name="OptiFine_1.12.2_HD_U_"+release+".jar";
            Path jar=Files.copy(Path.of(args[0],name),cache.resolve(name));
            assert ModLibrary.handle(root.toFile(),"import",Map.of("game","1.12.2","loader","forge",
                    "optifine",name,"files",List.of(jar.toString()))).equals(1);
            Map<?,?> info=(Map<?,?>)ModLibrary.handle(root.toFile(),"shaders",instance);
            assert "OptiFine".equals(info.get("engine")) && Boolean.TRUE.equals(info.get("provider"));
            for(int i=1;i<args.length;i++) {
                String zip=Path.of(args[i]).getFileName().toString();
                Files.copy(Path.of(args[i]),packs.resolve(zip));
                Map<String,Object> pick=Map.of("game","1.12.2","loader","forge","name",zip);
                ModLibrary.handle(root.toFile(),"selectShader",pick);
                assert Files.readString(forge.resolve("optionsshaders.txt")).contains("shaderPack="+zip);
                ModLibrary.handle(root.toFile(),"selectShader",Map.of("game","1.12.2","loader","forge","name",""));
                assert Files.readString(forge.resolve("optionsshaders.txt")).contains("shaderPack=OFF");
                ModLibrary.handle(root.toFile(),"removeShader",pick);
                assert Files.notExists(packs.resolve(zip));
                System.out.println(release+" "+zip+" detect, select, disable, remove OK");
            }
            ModLibrary.handle(root.toFile(),"remove",Map.of("game","1.12.2","name","forge/"+name));
        }
        for (String id:List.of("1.13","1.13.1","1.9.1","1.9.2","1.9.3","1.11.1","1.10.1")) {
            assert ModLibrary.entry(id,"ornithe")==1;
            assert ModLibrary.entry(id,"legacyfabric")==-1;
        }
        assert ModLibrary.entry("1.13.2","ornithe")==-1;
        Path stock=Files.createDirectories(root.resolve("instances/1.7.2/shaderpacks"));
        Files.copy(Path.of(args[1]),stock.resolve("Archive.zip"));
        Map<String,Object> input=Map.of("game","1.7.2","loader","vanilla","name","Archive.zip");
        assert ((Map<?,?>)ModLibrary.handle(root.toFile(),"shaders",input)).get("files").equals(List.of("Archive.zip"));
        try {ModLibrary.handle(root.toFile(),"selectShader",input);throw new AssertionError();}
        catch(IOException expected){assert expected.getMessage().contains("原版");}
        ModLibrary.handle(root.toFile(),"removeShader",input);
        assert !Files.exists(stock.resolve("Archive.zip"));
        System.out.println("Archive management OK");
    }
}
