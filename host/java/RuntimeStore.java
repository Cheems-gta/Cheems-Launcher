package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.security.*;
import java.util.zip.*;

/** Unpack only a verified ABI payload. A process restart can recover an interrupted exchange. */
final class RuntimeStore {
    private RuntimeStore() {}

    static String checksum(InputStream source) throws IOException {
        try {
            MessageDigest hash = MessageDigest.getInstance("SHA-256");
            byte[] buffer = new byte[65536];
            for (int n; (n = source.read(buffer)) != -1;) hash.update(buffer, 0, n);
            StringBuilder hex = new StringBuilder();
            for (byte b : hash.digest()) hex.append(String.format("%02x", b & 255));
            return hex.toString();
        } catch (NoSuchAlgorithmException e) { throw new AssertionError(e); }
    }

    private static final String[] REQUIRED = {"cheems-bootstrap.jar","libcheemsprobe.so", "jre/lib/server/libjvm.so",
        "jre/lib/modules", "jre/lib/libjava.so", "jre/lib/libnet.so", "graphics/liblwjgl.so",
        "graphics/liblwjgl_opengl.so", "graphics/libglfw.so", "graphics/libmobileglues.so", "graphics/libmg201.so",
        "graphics/liblwjgl_stb.so", "graphics/libjnidispatch.so", "graphics/libopenal.so"};

    static boolean ready(File root, String expected) {
        try (var data = new DataInputStream(new FileInputStream(new File(root, ".installed")))) {
            String fingerprint = data.readUTF();
            if (expected != null && !expected.equals(fingerprint)) return false;
            for (String path : REQUIRED) {
                File file = new File(root, path);
                if (!file.isFile() || file.length() <= 0 || file.length() != data.readLong()) return false;
            }
            return true;
        } catch (IOException unavailable) { return false; }
    }

    interface Archive { InputStream open() throws IOException; }

    static synchronized void install(File root, String expected, Archive archive) throws IOException {
        Path target = root.toPath();
        Path stage = target.resolveSibling(root.getName() + ".staging");
        Path old = target.resolveSibling(root.getName() + ".old");
        if (!Files.exists(target) && Files.exists(old)) move(old, target);
        clear(stage);
        clear(old);
        if (ready(root, expected)) return;
        Files.createDirectory(stage);
        try {
            try (InputStream file = archive.open()) {
                if (!checksum(file).equals(expected)) throw new IOException("运行组件校验失败");
            }
            try (ZipInputStream zip = new ZipInputStream(archive.open())) {
                for (ZipEntry entry; (entry = zip.getNextEntry()) != null;) {
                    Path out = stage.resolve(entry.getName()).normalize();
                    if (!out.startsWith(stage) || out.equals(stage)) throw new IOException("无效组件路径");
                    Files.createDirectories(out.getParent());
                    if (entry.isDirectory()) Files.createDirectories(out);
                    else Files.copy(zip, out);
                }
            }
            try (var data = new DataOutputStream(Files.newOutputStream(stage.resolve(".installed"), StandardOpenOption.CREATE_NEW))) {
                data.writeUTF(expected);
                for (String path : REQUIRED) data.writeLong(Files.size(stage.resolve(path)));
            }
            if (!ready(stage.toFile(), expected)) throw new IOException("运行组件缺失");
            if (Files.exists(target)) move(target, old);
            try { move(stage, target); }
            catch (IOException failure) {
                if (Files.exists(old)) move(old, target);
                throw failure;
            }
            clear(old);
        } finally { clear(stage); }
    }

    private static void move(Path from, Path to) throws IOException {
        Files.move(from, to, StandardCopyOption.ATOMIC_MOVE);
    }

    private static void clear(Path path) throws IOException {
        if (Files.isDirectory(path, LinkOption.NOFOLLOW_LINKS)) {
            try (DirectoryStream<Path> children = Files.newDirectoryStream(path)) {
                for (Path child : children) clear(child);
            }
        }
        Files.deleteIfExists(path);
    }
}
