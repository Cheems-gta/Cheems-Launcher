package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.util.zip.*;

public final class RuntimeStoreCheck {
    public static void main(String[] ignored) throws Exception {
        var directory = Files.createTempDirectory("cheems-test");
        File target = directory.resolve("jre21").toFile();
        var buffer = new ByteArrayOutputStream();
        try (ZipOutputStream out = new ZipOutputStream(buffer)) {
            for (String path : ("cheems-bootstrap.jar libcheemsprobe.so jre/lib/server/libjvm.so jre/lib/modules jre/lib/libjava.so jre/lib/libnet.so "
                + "graphics/liblwjgl.so graphics/liblwjgl_opengl.so graphics/libglfw.so graphics/libmobileglues.so graphics/libmg201.so "
                + "graphics/liblwjgl_stb.so graphics/libjnidispatch.so graphics/libopenal.so").split(" ")) {
                out.putNextEntry(new ZipEntry(path));
                out.write(1);
                out.closeEntry();
            }
        }
        RuntimeStore.Archive good = () -> new ByteArrayInputStream(buffer.toByteArray());
        String hash = RuntimeStore.checksum(good.open());
        RuntimeStore.install(target, hash, good);
        assert RuntimeStore.ready(target, hash);
        RuntimeStore.install(target, hash, () -> { throw new AssertionError("unexpected re-extraction"); });
        Files.write(target.toPath().resolve("jre/lib/modules"), new byte[0]);
        assert !RuntimeStore.ready(target, hash);
        RuntimeStore.install(target, hash, good);
        assert RuntimeStore.ready(target, hash);
        Files.move(target.toPath(), directory.resolve("jre21.old"));
        try { RuntimeStore.install(target,"bad",good); throw new AssertionError(); }
        catch (IOException expected) {}
        assert RuntimeStore.ready(target, hash);
        buffer.reset();
        try (ZipOutputStream out = new ZipOutputStream(buffer)) {
            out.putNextEntry(new ZipEntry("../outside"));
            out.write(1);
        }
        try { RuntimeStore.install(target,RuntimeStore.checksum(good.open()),good); throw new AssertionError(); }
        catch (IOException expected) {}
        assert RuntimeStore.ready(target, hash) && !Files.exists(directory.resolve("outside"));
    }
}
