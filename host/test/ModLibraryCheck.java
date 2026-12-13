package win.cheems.independent;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public class ModLibraryCheck {
    public static void main(String[] args) throws Exception {
        Path root = Files.createTempDirectory("cheems-mod-check");
        Path cache = Files.createDirectories(root.resolve("mod-cache"));
        Path source = cache.resolve("Test.jar");
        try (var zip = new ZipOutputStream(Files.newOutputStream(source))) {
            zip.putNextEntry(new ZipEntry("fabric.mod.json"));
            zip.write("{}".getBytes());
            zip.closeEntry();
        }
        for (String version : List.of("1.19.2","1.20.1","1.21.11")) {
            for (String loader : List.of("quilt","fabric")) {
                assert ModLibrary.handle(root.toFile(), "import", Map.of("game",version,"loader",loader,
                        "files",List.of(source.toString()))).equals(1);
                assert Files.isRegularFile(root.resolve("instances/" + version + "-" + loader + "/mods/Test.jar"));
            }
            ModLibrary.handle(root.toFile(),"remove",Map.of("game",version,"name","quilt/Test.jar"));
            assert ModLibrary.handle(root.toFile(),"list",Map.of("game",version)).equals(List.of("fabric/Test.jar"));
        }
        assert !ModLibrary.supportsGame("../1.21.1");
        assert !ModLibrary.supportsGame("1.21.12");
        var target = Map.<String,Object>of("game", "1.21.1");
        var files = Map.<String,Object>of("game", "1.21.1", "loader", "fabric", "files", List.of(source.toString()));
        assert ModLibrary.handle(root.toFile(), "import", files).equals(1);
        assert Files.isRegularFile(root.resolve("instances/1.21.1-fabric/mods/Test.jar"));
        assert !Files.exists(root.resolve("instances/1.21.1/mods/Test.jar"));
        assert ModLibrary.handle(root.toFile(), "import", files).equals(0);
        assert ModLibrary.handle(root.toFile(), "list", target).equals(List.of("fabric/Test.jar"));
        ModLibrary.handle(root.toFile(), "remove", Map.of("game","1.21.1","name","fabric/Test.jar"));
        try {
            ModLibrary.handle(root.toFile(), "import", Map.of("game","1.21.1","loader","fabric",
                    "files", List.of(source.toString(), cache.resolve("missing.jar").toString())));
            throw new AssertionError("Accepted missing dependency");
        } catch (java.io.IOException expected) {
            assert ModLibrary.handle(root.toFile(), "list", target).equals(List.of());
        }
        assert ModLibrary.entry("1.19.2","forge")==5;
        assert ModLibrary.entry("1.20.1","forge")==4;
        assert ModLibrary.entry("1.21.1","neoforge")==3;
        assert ModLibrary.entry("1.21.1","forge")==-1;
        assert ModLibrary.entry("1.19.2","neoforge")==-1;
        assert ModLibrary.entry("1.21.11","")==0;
        try (var zip=new ZipOutputStream(Files.newOutputStream(source))) {
            zip.putNextEntry(new ZipEntry("fabric.mod.json"));
            zip.write("{\"id\": \"iris\"}".getBytes());
        }
        assert ModLibrary.handle(root.toFile(),"import",files).equals(1);
        var pack=root.resolve("instances/1.21.1-fabric/shaderpacks/sun.zip");
        Files.createDirectories(pack.getParent());
        try(var zip=new ZipOutputStream(Files.newOutputStream(pack))){
            zip.putNextEntry(new ZipEntry("shaders/test.fsh")); zip.write(1);
        }
        var shader=Map.<String,Object>of("game","1.21.1","loader","fabric","name","sun.zip");
        var config=root.resolve("instances/1.21.1-fabric/config/iris.properties");
        Files.createDirectories(config.getParent());
        Files.writeString(config,"shadowDistance=12");
        assert ModLibrary.handle(root.toFile(),"selectShader",shader).equals(true);
        assert Files.readString(config).contains("shadowDistance=12");
        assert Files.readString(config).contains("enableShaders=true");
        assert !Files.exists(root.resolve("instances/1.21.1/config/iris.properties"));
        try { ModLibrary.handle(root.toFile(),"removeShader",shader);throw new AssertionError(); }
        catch(java.io.IOException expected){}
        assert ModLibrary.handle(root.toFile(),"selectShader",Map.of("game","1.21.1","loader","fabric","name","")).equals(true);
        assert Files.readString(config).contains("enableShaders=false");
        var disable=Map.<String,Object>of("game","1.21.1","name","fabric/Test.jar");
        assert ModLibrary.handle(root.toFile(),"toggle",disable).equals("fabric/Test.jar.disabled");
        assert !Files.exists(root.resolve("instances/1.21.1-fabric/mods/Test.jar"));
        try { ModLibrary.handle(root.toFile(),"selectShader",shader);throw new AssertionError(); }
        catch(java.io.IOException expected){}
        assert ModLibrary.handle(root.toFile(),"toggle",Map.of("game","1.21.1","name","fabric/Test.jar.disabled")).equals("fabric/Test.jar");
        assert ModLibrary.handle(root.toFile(),"removeShader",shader).equals(true);
        assert !Files.exists(pack);
        try { ModLibrary.handle(root.toFile(),"toggle",Map.of("game","1.21.1","name","../Test.jar"));throw new AssertionError(); }
        catch(java.io.IOException expected){}
    }
}
