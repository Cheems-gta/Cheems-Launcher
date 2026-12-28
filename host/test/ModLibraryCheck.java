package win.cheems.independent;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public class ModLibraryCheck {
    public static void main(String[] args) throws Exception {
        for (String id : List.of("24w14a","24w14potato","26w14a")) {
            assert ModLibrary.entry(id,"fabric")==1 : id;
            assert ModLibrary.entry(id,"forge")==-1;
            assert ModLibrary.entry(id,"fabric","unknown")==-1;
        }
        assert ModLibrary.entry("b1.7.3","fabric")==-1;
        assert ModLibrary.entry("24w14fake","fabric")==-1;
        for(String id : List.of("26.2","26.3","26.4","26.4.1","26.3-snapshot-4")) {
            assert ModLibrary.entry(id,"fabric")==1;
            assert ModLibrary.entry(id,"forge")==-1;
        }
        for (String id : List.of("1.6.4","1.7.2","1.12.2","1.13.2")) {
            assert ModLibrary.entry(id,"ornithe")==1;
            assert ModLibrary.entry(id,"legacyfabric")==1;
        }
        assert ModLibrary.entry("1.14.4","ornithe")==1;
        assert ModLibrary.entry("1.7.7","ornithe")==-1;
        assert ModLibrary.entry("1.5.2","legacyfabric")==-1;
        assert ModLibrary.entry("1.13","legacyfabric")==-1;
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
        for (String loader : List.of("fabric", "quilt")) {
            Path mods = ModLibrary.prepareInstanceMods(root.toFile(), "1.17", loader).toPath();
            Files.copy(source, mods.resolve("iris-mc1.17-1.1.1.jar"));
            Path extra = mods.resolve("extra.jar.disabled");
            try (var zip = new ZipOutputStream(Files.newOutputStream(extra))) {
                zip.putNextEntry(new ZipEntry("fabric.mod.json"));
                zip.write("{\"id\":\"sodium\"}".getBytes());
                zip.closeEntry();
            }
            assert !ShaderPacks.hasBundledConflict(mods.getParent().toFile());
            try {
                ModLibrary.handle(root.toFile(),"toggle",Map.of("game","1.17","name",loader+"/extra.jar.disabled"));
                throw new AssertionError("Duplicate Sodium permitted");
            } catch (java.io.IOException conflict) {
                assert conflict.getMessage().equals(ShaderPacks.BUNDLED_CONFLICT);
            }
            assert Files.isRegularFile(extra) && !Files.exists(mods.resolve("extra.jar"));
            Files.move(extra, mods.resolve("extra.jar"));
            assert ShaderPacks.hasBundledConflict(mods.getParent().toFile());
        }
        assert ModLibrary.entry("26.1.2","fabric")==1;
        for (String game:List.of("26.1","26.1.1","26.1.2","26.2","26.3","26.4","26.4.1"))
            assert ModLibrary.entry(game,"quilt")==2;
        assert ModLibrary.entry("26.3-snapshot-4","quilt")==-1;
        assert ModLibrary.entry("1.12.2","legacyfabric")==1;
        assert ModLibrary.entry("1.12.2","fabric")==-1;
        for(String game:List.of("1.12.2","26.1.2")) {
            String loader=game.equals("1.12.2")?"legacyfabric":"fabric";
            assert ModLibrary.handle(root.toFile(),"import",Map.of("game",game,"loader",loader,"files",List.of(source.toString()))).equals(1);
            assert ModLibrary.handle(root.toFile(),"list",Map.of("game",game)).equals(List.of(loader+"/Test.jar"));
        }
        assert !ModLibrary.supportsGame("../1.21.1");
        assert !ModLibrary.supportsGame("1.21.12");
        for (String type : List.of("fabric","quilt","forge","neoforge")) {
            Path folder = ModLibrary.prepareInstanceMods(root.toFile(), "1.21.1", type).toPath();
            assert folder.equals(root.resolve("instances/1.21.1-" + type + "/mods"));
            try (var entries = Files.list(folder)) { assert entries.findAny().isEmpty(); }
            Files.writeString(folder.resolve("keep.jar.disabled"), "disabled");
            ModLibrary.prepareInstanceMods(root.toFile(), "1.21.1", type);
            assert Files.readString(folder.resolve("keep.jar.disabled")).equals("disabled");
            ModLibrary.handle(root.toFile(), "remove", Map.of("game","1.21.1","name",type+"/keep.jar.disabled"));
            assert ModLibrary.prepareInstanceMods(root.toFile(), "1.21.1", type).isDirectory();
        }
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
        assert ModLibrary.entry("1.21.1","forge","52.1.19")>42;
        assert ModLibrary.entry("1.21.1","forge","21.1.268")==-1;
        assert ModLibrary.entry("1.21.1","neoforge","21.1.268")>42;
        for (String game : List.of("1.7.10","1.8.9","1.12.2")) {
            assert ModLibrary.entry(game,"forge")==159;
            assert ModLibrary.entry(game,"forge","40.3.12")==-1;
        }
        assert ModLibrary.forgeTweaker("1.7.10").startsWith("cpw.mods.fml.");
        assert ModLibrary.forgeTweaker("1.8.9").startsWith("net.minecraftforge.fml.");
        assert ModLibrary.entry("1.8.8","forge")==-1;
        assert ModLibrary.entry("1.13.2","forge")==165;
        assert ModLibrary.entry("1.13.2","forge","25.0.222")==167;
        assert ModLibrary.entry("1.13.2","fabric")==-1;
        assert ModLibrary.entry("1.13.1","forge")==-1;
        assert ModLibrary.entry("1.16.5","forge")==164;
        assert ModLibrary.entry("1.16.5","forge","36.2.41")==166;
        assert ModLibrary.entry("1.16.5","forge","25.0.222")==-1;
        assert ModLibrary.entry("1.18.2","forge")==162;
        assert ModLibrary.entry("1.18.2","forge","40.3.11")==163;
        assert ModLibrary.entry("1.14.2","forge")==168;
        assert ModLibrary.entry("1.14.3","forge")==169;
        assert ModLibrary.entry("1.14.4","forge")==170;
        assert ModLibrary.entry("1.15","forge")==171;
        assert ModLibrary.entry("1.15.1","forge")==172;
        assert ModLibrary.entry("1.15.2","forge")==173;
        assert ModLibrary.entry("1.16.1","forge")==174;
        assert ModLibrary.entry("1.16.2","forge")==175;
        assert ModLibrary.entry("1.16.3","forge")==176;
        assert ModLibrary.entry("1.16.4","forge")==177;
        assert ModLibrary.entry("1.18","forge")==178;
        assert ModLibrary.entry("1.17.1","forge")==191;
        assert ModLibrary.entry("1.17.1","forge","37.0.103")==192;
        assert ModLibrary.entry("1.17.1","forge","37.0.127")==193;
        assert ModLibrary.entry("1.17.1","forge","37.1.0")==194;
        assert ModLibrary.entry("1.18.1","forge")==179;
        assert ModLibrary.entry("1.21.4","forge","54.0.34")==190;
        assert ModLibrary.entry("1.21.3","forge","53.0.25")==189;
        assert ModLibrary.entry("1.21.11","forge","61.0.8")==188;
        assert ModLibrary.entry("1.21.1","forge","52.0.16")==187;
        assert ModLibrary.entry("1.20.4","forge","49.0.31")==186;
        assert ModLibrary.entry("1.20.1","forge","47.2.18")==185;
        assert ModLibrary.entry("1.19.4","forge","45.1.0")==184;
        assert ModLibrary.entry("1.19.2","forge","43.2.14")==183;
        assert ModLibrary.entry("1.18.2","forge","40.2.9")==182;
        assert ModLibrary.entry("1.18.1","forge","39.1.0")==181;
        assert ModLibrary.entry("1.18","forge","38.0.14")==180;
        assert ModLibrary.entry("1.17","forge")==-1;
        assert ModLibrary.entry("1.18.2","forge","41.1.0")==-1;
        assert ModLibrary.entry("1.19.2","forge")==5;
        assert ModLibrary.entry("1.20.1","forge")==4;
        assert ModLibrary.entry("1.21.1","neoforge")==3;
        assert ModLibrary.entry("1.21.1","forge")>5;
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
        assert ModLibrary.entry("1.13","optifine")==161;
        assert ModLibrary.entry("1.13","optifine","unlisted")==-1;
        assert ModLibrary.entry("26.4.1","optifine")==-1;
        var standalone=root.resolve("instances/1.13-optifine");
        var optiArgs=Map.<String,Object>of("game","1.13","loader","optifine","name","sun.zip");
        Files.createDirectories(standalone.resolve("shaderpacks"));
        Files.copy(pack,standalone.resolve("shaderpacks/sun.zip"));
        try {
            ModLibrary.handle(root.toFile(),"selectShader",optiArgs);
            throw new AssertionError("Missing provider");
        } catch(java.io.IOException expected) {assert expected.getMessage().contains("OptiFine");}
        Files.createDirectories(standalone.resolve("cheems-shaders"));
        Files.createFile(standalone.resolve("cheems-shaders/installer.jar"));
        assert ModLibrary.handle(root.toFile(),"selectShader",optiArgs).equals(true);
        assert Files.readString(standalone.resolve("optionsshaders.txt")).contains("shaderPack=sun.zip");
        assert !Files.exists(root.resolve("instances/1.13/optionsshaders.txt"));
        assert !Files.exists(root.resolve("instances/1.13-ornithe/optionsshaders.txt"));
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
        var forge=root.resolve("instances/1.20.1-forge");
        var impostor=cache.resolve("OptiFine_1.20.1_HD_U_I6.jar");
        try(var zip=new ZipOutputStream(Files.newOutputStream(impostor))) {
            zip.putNextEntry(new ZipEntry("META-INF/mods.toml"));zip.closeEntry();
        }
        try {
            ModLibrary.handle(root.toFile(),"import",Map.of("game","1.20.1","loader","forge",
                "optifine",impostor.getFileName().toString(),"files",List.of(impostor.toString())));
            throw new AssertionError();
        } catch(java.io.IOException expected) {assert expected.getMessage().contains("OptiFine");}
        var opti=cache.resolve("OptiFine_test.jar");
        try(var zip=new ZipOutputStream(Files.newOutputStream(opti))) {
            zip.putNextEntry(new ZipEntry("optifine/OptiFineTransformationService.class")); zip.closeEntry();
            zip.putNextEntry(new ZipEntry("META-INF/services/cpw.mods.modlauncher.api.ITransformationService"));zip.closeEntry();
        }
        assert ModLibrary.handle(root.toFile(),"import",Map.of("game","1.20.1","loader","forge","files",List.of(opti.toString()))).equals(1);
        assert ((Map<?,?>)ShaderPacks.handle(forge.toFile(),"forge","shaders",null)).get("engine").equals("OptiFine");
        Files.createDirectories(forge.resolve("shaderpacks"));
        try(var zip=new ZipOutputStream(Files.newOutputStream(forge.resolve("shaderpacks/Pack.zip")))) {
            zip.putNextEntry(new ZipEntry("shaders/test.vsh"));zip.closeEntry();
        }
        ShaderPacks.handle(forge.toFile(),"forge","selectShader","Pack.zip");
        assert Files.readString(forge.resolve("optionsshaders.txt")).contains("shaderPack=Pack.zip");
        ShaderPacks.handle(forge.toFile(),"forge","selectShader","");
        assert Files.readString(forge.resolve("optionsshaders.txt")).contains("shaderPack=OFF");
        var oculus=cache.resolve("Oculus.jar");
        try(var zip=new ZipOutputStream(Files.newOutputStream(oculus))) {
            zip.putNextEntry(new ZipEntry("META-INF/mods.toml"));zip.write("modId=\"oculus\"".getBytes());zip.closeEntry();
        }
        try { ModLibrary.handle(root.toFile(),"import",Map.of("game","1.20.1","loader","forge","files",List.of(oculus.toString())));throw new AssertionError(); }
        catch(java.io.IOException expected){assert expected.getMessage().contains("冲突");}
        assert !Files.exists(forge.resolve("mods/Oculus.jar"));
        try { ModLibrary.handle(root.toFile(),"toggle",Map.of("game","1.21.1","name","../Test.jar"));throw new AssertionError(); }
        catch(java.io.IOException expected){}
    }
}
