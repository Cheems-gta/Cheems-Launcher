package win.cheems.independent;

import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.zip.ZipFile;

final class ModFiles {
    static final long MAX_SIZE = 256L * 1024 * 1024;

    static File directory(File root, String loader) {
        if (!loader.matches("fabric|neoforge|forge|quilt")) {
            throw new IllegalArgumentException("Unknown Mod loader");
        }
        return new File(root, "instances/" + GameInstaller.VERSION + "/" + loader + "/mods");
    }

    static void importJar(InputStream in, File directory, String name, String loader) throws IOException {
        if (name == null || !name.endsWith(".jar") || name.length() > 180
                || name.contains("/") || name.indexOf('\\') >= 0 || name.startsWith(".")
                || name.chars().anyMatch(Character::isISOControl)) {
            throw new IOException("请选择有效的 .jar 文件");
        }
        if (!directory.isDirectory() && !directory.mkdirs() && !directory.isDirectory()) {
            throw new IOException("无法建立 Mod 目录");
        }
        File tmp = File.createTempFile(".import-", ".part", directory);
        try {
            try (java.io.OutputStream out = Files.newOutputStream(tmp.toPath())) {
                byte[] buffer = new byte[32768];
                long count = 0;
                for (int size; (size = in.read(buffer)) != -1; ) {
                    count += size;
                    if (count > MAX_SIZE || Thread.currentThread().isInterrupted()) {
                        throw new IOException("文件太大或导入已取消");
                    }
                    out.write(buffer, 0, size);
                }
            }
            checkLoader(tmp, loader);
            File target = new File(directory, name);
            // Copying a second time must leave the installed file intact.
            Files.move(tmp.toPath(), target.toPath());
        } finally {
            Files.deleteIfExists(tmp.toPath());
        }
    }

    private static void checkLoader(File file, String loader) throws IOException {
        try (ZipFile jar = new ZipFile(file)) {
            boolean matches;
            switch (loader) {
                case "fabric": matches = jar.getEntry("fabric.mod.json") != null; break;
                case "quilt": matches = jar.getEntry("quilt.mod.json") != null
                        || jar.getEntry("fabric.mod.json") != null; break;
                case "forge": matches = jar.getEntry("META-INF/mods.toml") != null; break;
                case "neoforge": matches = jar.getEntry("META-INF/neoforge.mods.toml") != null; break;
                default: throw new IOException("未知加载器");
            }
            if (!matches) throw new IOException("这个 JAR 未声明支持所选加载器");
        } catch (java.util.zip.ZipException invalid) {
            throw new IOException("文件不是可读取的 Mod JAR");
        }
    }

    static void remove(File file) throws IOException {
        File archive = new File(file.getParentFile().getParentFile(), "removed-mods");
        if (!archive.isDirectory() && !archive.mkdirs() && !archive.isDirectory()) {
            throw new IOException("无法创建 Mod 备份目录");
        }
        File backup = File.createTempFile("removed-", ".jar", archive);
        try {
            Files.move(file.toPath(), backup.toPath(), StandardCopyOption.ATOMIC_MOVE,
                    StandardCopyOption.REPLACE_EXISTING);
        } catch (IOException error) {
            Files.deleteIfExists(backup.toPath());
            throw error;
        }
    }
}
