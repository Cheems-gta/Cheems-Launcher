package win.cheems.independent;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.nio.charset.StandardCharsets;

/// Bind FCL's revision-specific version to the directory already owned by Cheems.
/// Two processes read this mapping. Never put credentials or absolute paths in it.
public final class InstanceRoute {
    private InstanceRoute() {}

    private static String checked(String name) throws IOException {
        if (!name.matches("[A-Za-z0-9_.+-]{1,160}") || name.equals(".") || name.equals(".."))
            throw new IOException("Invalid instance identifier");
        return name;
    }

    private static File child(File parent, String name) throws IOException {
        File file = new File(parent, checked(name));
        if (!file.getCanonicalFile().equals(file) || Files.isSymbolicLink(file.toPath()))
            throw new IOException("Invalid instance path");
        return file;
    }

    public static void bind(File files, String id, String game, String loader) throws IOException {
        String instance = checked(game) + (loader.isEmpty() ? "" : "-" + checked(loader));
        if (!id.equals(instance) && !id.startsWith(instance + "-"))
            throw new IOException("Unexpected installer target");
        // Trust only the Android-supplied root. Android may alias /data/user/0
        // to /data/data. Reject symlinks at every component below this root.
        files = files.getCanonicalFile();
        File routes = child(files, "core-routes");
        File key = child(routes, id);
        File target = child(child(files, "instances"), instance);
        Files.createDirectories(target.toPath());
        try { MiniatureCompat.prepare(target); }
        catch(IOException e) { System.err.println("Optional Miniature variant unavailable: "+e.getClass().getSimpleName()); }
        if (!loader.isEmpty()) ModLibrary.prepareInstanceMods(files,game,loader);
        Files.createDirectories(routes.toPath());
        byte[] bytes = instance.getBytes(StandardCharsets.US_ASCII);
        if (key.exists()) {
            if (!java.util.Arrays.equals(bytes, Files.readAllBytes(key.toPath())))
                throw new IOException("Conflicting instance route");
            return;
        }
        var temp = Files.createTempFile(routes.toPath(),"route-",".tmp");
        try {
            Files.write(temp,bytes);
            Files.move(temp,key.toPath(),StandardCopyOption.ATOMIC_MOVE);
        } finally { Files.deleteIfExists(temp); }
    }

    public static File lookup(File files, String id) {
        try {
            files = files.getCanonicalFile();
            File key = child(child(files, "core-routes"),id);
            if (!key.exists()) return null;
            if (key.length()>160) throw new IOException("Invalid route");
            String value = checked(new String(Files.readAllBytes(key.toPath()),StandardCharsets.US_ASCII));
            if (!id.equals(value) && !id.startsWith(value + "-")) throw new IOException("Invalid route");
            return child(child(files, "instances"),value);
        } catch (IOException e) { throw new IllegalStateException("Unable to resolve Cheems instance", e); }
    }
}
