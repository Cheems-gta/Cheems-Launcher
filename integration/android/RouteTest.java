package win.cheems.independent;

import java.nio.file.Files;
import java.nio.file.Path;

public final class RouteTest {
    public static void main(String[] args) throws Exception {
        var root = Files.createTempDirectory("routing-").toRealPath();
        // Android may return /data/user/0/… while canonical paths use /data/data/….
        var alias = Files.createSymbolicLink(root.resolveSibling(root.getFileName()+"-alias"),root);
        var files = alias.toFile();
        var instance = root.resolve("instances/1.21.1-fabric");
        var mods = Files.createDirectories(instance.resolve("mods"));
        var mod = Files.writeString(mods.resolve("test.jar"), "unchanged");
        var save = Files.writeString(Files.createDirectory(instance.resolve("saves")).resolve("test"), "level");
        var config = Files.writeString(Files.createDirectory(instance.resolve("config")).resolve("iris.properties"), "enableShaders=true");
        InstanceRoute.bind(files, "1.21.1", "1.21.1", "");
        assert InstanceRoute.lookup(files,"1.21.1").toPath().equals(root.resolve("instances/1.21.1"));
        for (String id : new String[]{"1.21.1-fabric-0.16.14", "1.21.1-fabric-0.16.15", "1.21.1-fabric-0.16.14"}) {
            InstanceRoute.bind(files, id, "1.21.1", "fabric");
            assert InstanceRoute.lookup(files, id).toPath().equals(instance);
        }
        assert InstanceRoute.lookup(root.toFile(),"1.21.1-fabric-0.16.14").toPath().equals(instance);
        Files.createSymbolicLink(root.resolve("core-routes/alias"),root.resolve("core-routes/1.21.1"));
        try {
            InstanceRoute.lookup(files,"alias");
            throw new AssertionError("route link followed");
        } catch (IllegalStateException expected) {}
        assert Files.readString(mod).equals("unchanged");
        assert Files.readString(save).equals("level");
        assert Files.readString(config).equals("enableShaders=true");
        assert InstanceRoute.lookup(files, "not-installed") == null;
        for (String bad : new String[]{"../outside","..","1.21.1-quilt","1.21.10-fabric","."}) {
            try {
                InstanceRoute.bind(files,bad,"1.21.1","fabric");
                throw new AssertionError(bad);
            } catch (java.io.IOException expected) {}
        }
        Files.createSymbolicLink(root.resolve("instances/1.20.1"), root);
        try {
            InstanceRoute.bind(files,"1.20.1","1.20.1","");
            throw new AssertionError("symlink followed");
        } catch (java.io.IOException expected) {}
        System.out.println("PASS aliased app root, vanilla, Fabric revisions, config, saves, mods, invalid and symlink paths");
    }
}
