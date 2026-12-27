package win.cheems.independent;

import java.io.IOException;
import java.nio.file.*;
import java.util.*;
import java.util.zip.*;

/** Scratch-only desktop probe of Android's file handling. Never load mod classes. */
public final class OculusImportProbe {
    static void check(boolean passed) {
        if (!passed) throw new AssertionError();
    }

    public static void main(String[] args) throws Exception {
        String game = args[0];
        Path root = Path.of(args[1]).toRealPath();
        Path cache = root.resolve("mod-cache");
        List<String> files = List.of(cache.resolve(args[2]).toString(),cache.resolve(args[3]).toString());
        var request = Map.of("game",game,"loader","forge","files",files);
        Path folder = Files.createDirectories(root.resolve("instances/"+game+"-forge/mods"));
        Path existing = folder.resolve("test-embeddium.jar");
        try (var zip=new ZipOutputStream(Files.newOutputStream(existing, StandardOpenOption.CREATE_NEW))) {
            zip.putNextEntry(new ZipEntry("META-INF/mods.toml"));
            zip.write("[[mods]]\nmodId=\"embeddium\"\n".getBytes());
            zip.closeEntry();
        }
        byte[] original = Files.readAllBytes(existing);
        try {
            ModLibrary.handle(root.toFile(),"import",request);
            throw new AssertionError("Expected a provider conflict");
        } catch (IOException expected) {
            check(expected.getMessage().contains("Rubidium"));
        }
        check(Arrays.equals(original,Files.readAllBytes(existing)));
        check(Objects.requireNonNull(folder.toFile().list()).length==1);
        Files.move(existing,existing.resolveSibling("test-embeddium.jar.disabled"));
        check(ModLibrary.handle(root.toFile(),"import",request).equals(2));
        check(ModLibrary.handle(root.toFile(),"import",request).equals(0));
        for (String file : files) {
            Path source = Path.of(file);
            check(Files.mismatch(source,folder.resolve(source.getFileName()))==-1);
        }
        var settings=(Map<?,?>)ShaderPacks.handle(folder.getParent().toFile(),"forge","shaders",null);
        check("Oculus".equals(settings.get("engine")));
        System.out.println(game+" Forge: 2 verified files, no duplicates, conflict rolled back, original preserved");
    }
}
