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
    }
}
