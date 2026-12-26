package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.zip.*;

public class ModImportCheck {
    private static Path root, cache;
    private static final String GAME = "1.21.1";
    private static final String FABRIC = "fabric.mod.json";

    private static Path mod(String name, String id, String extra, Path embedded) throws IOException {
        Path file = cache.resolve(name + ".jar");
        try (ZipOutputStream jar = new ZipOutputStream(Files.newOutputStream(file))) {
            jar.putNextEntry(new ZipEntry(FABRIC));
            jar.write(("{\"schemaVersion\":1,\"id\":\"" + id + "\",\"version\":\"1.0.0\"" + extra + "}")
                    .getBytes(StandardCharsets.UTF_8));
            jar.closeEntry();
            if (embedded != null) {
                jar.putNextEntry(new ZipEntry("nested.jar"));
                Files.copy(embedded,jar);
                jar.closeEntry();
            }
        }
        return file;
    }

    private static int add(Path... files) throws Exception {
        return (int) ModLibrary.handle(root.toFile(), "import", Map.of("game",GAME,"loader","fabric",
                "files",Arrays.stream(files).map(Path::toString).toList()));
    }

    private static void toggle(String name) throws Exception {
        ModLibrary.handle(root.toFile(),"toggle",Map.of("game",GAME,"name","fabric/"+name));
    }

    private interface Operation { void run() throws Exception; }
    private static void reject(String message, Operation operation) throws Exception {
        try { operation.run(); throw new AssertionError("Expected " + message); }
        catch (IOException issue) { assert issue.getMessage().contains(message) : issue; }
    }

    public static void main(String[] args) throws Exception {
        root = Files.createTempDirectory("cheems-import");
        cache = Files.createDirectory(root.resolve("mod-cache"));
        Path mods = ModLibrary.prepareInstanceMods(root.toFile(),GAME,"fabric").toPath();
        Path library = mod("library","library",",\"provides\":[\"aliaslib\"]",null);
        Path copy = Files.copy(library,cache.resolve("renamed.jar"));
        Path consumer = mod("consumer","consumer",",\"depends\":{\"aliaslib\":\"*\",\"java\":\">=17\","
                + "\"fabricloader\":\"*\",\"minecraft\":[\"=1.20\",\">=1.21 <1.22\"]}",null);
        reject("aliaslib", () -> add(consumer));
        assert !Files.exists(mods.resolve("consumer.jar"));
        assert add(consumer,library,copy)==2;
        assert add(copy)==0 && !Files.exists(mods.resolve("renamed.jar"));
        Path other = mod("other","library",",\"name\":\"different\"",null);
        reject("重复", () -> add(other));
        assert Files.isRegularFile(mods.resolve("library.jar")) && !Files.exists(mods.resolve("other.jar"));
        toggle("library.jar");
        reject("停用", () -> add(copy));
        toggle("consumer.jar");
        reject("aliaslib", () -> toggle("consumer.jar.disabled"));
        assert Files.isRegularFile(mods.resolve("consumer.jar.disabled"));
        toggle("library.jar.disabled");
        toggle("consumer.jar.disabled");
        Path wrong = mod("wrong","wrong",",\"depends\":{\"minecraft\":[\"1.20.x\",\">=1.21.2\"]}",null);
        Path ok = mod("ok","good",",\"depends\":{\"minecraft\":\"1.21.x\"},\"suggests\":{\"optional\":\"*\"}",null);
        reject("版本", () -> add(ok,wrong));
        assert !Files.exists(mods.resolve("ok.jar")) && !Files.exists(mods.resolve("wrong.jar"));
        Path newer=mod("newer","newer",",\"depends\":{\"java\":\">=25\"}",null);
        reject("Java 21", () -> add(ok,newer));
        assert !Files.exists(mods.resolve("ok.jar")) && !Files.exists(mods.resolve("newer.jar"));
        Path blocker=mod("blocker","blocker",",\"breaks\":{\"futureconflict\":\"*\"}",null);
        Path conflict=mod("conflict","futureconflict","",null);
        reject("冲突", () -> add(blocker,conflict));
        assert !Files.exists(mods.resolve("blocker.jar")) && !Files.exists(mods.resolve("conflict.jar"));
        assert add(blocker)==1;
        reject("冲突", () -> add(conflict));
        toggle("blocker.jar");
        assert add(conflict)==1;
        reject("冲突", () -> toggle("blocker.jar.disabled"));
        assert Files.isRegularFile(mods.resolve("blocker.jar.disabled"));
        assert add(mod("advisory","advisory",",\"conflicts\":{\"library\":\"*\"}",null))==1;
        Path broken = Files.writeString(cache.resolve("broken.jar"),"truncated");
        reject("broken.jar", () -> add(ok,broken));
        assert !Files.exists(mods.resolve("ok.jar")) && !Files.exists(mods.resolve("broken.jar"));
        assert Files.isRegularFile(mods.resolve("library.jar"));
        assert add(ok)==1;
        assert add(mod("range","range",",\"depends\":{\"minecraft\":\">=1.21- <1.21.2-\"}",null))==1;
        reject("版本", () -> add(mod("previous","previous",",\"depends\":{\"minecraft\":\"<1.21.1-\"}",null)));
        reject("版本", () -> add(mod("future","future",",\"depends\":{\"minecraft\":\">=1.21.2-\"}",null)));
        Path bundled = mod("nested","bundled","",null);
        Path parent = mod("parent","parent",",\"jars\":[{\"file\":\"nested.jar\"}],\"depends\":{\"bundled\":\"*\"}",bundled);
        assert add(parent)==1;
        assert add(mod("defer","defer",",\"depends\":{\"minecraft\":\"~1.21\"}",null))==1;
        assert add(mod("reuse","reuse",",\"depends\":{\"bundled\":\"*\"}",null))==1;
    }
}
