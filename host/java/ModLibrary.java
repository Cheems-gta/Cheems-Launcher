package win.cheems.independent;

import java.util.Map;
import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.zip.ZipFile;

/** Stores mods separately for each game version and loader while loaders are migrated. */
final class ModLibrary {
    static boolean supportsGame(String version) {
        return version != null && version.matches("1\\.(19(?:\\.[1-4])?|20(?:\\.[1-6])?|21(?:\\.(?:[1-9]|1[01]))?)");
    }

    static int entry(String game, String loader) {
        if (!supportsGame(game) || loader == null) return -1;
        return switch (loader) {
            case "" -> 0;
            case "fabric" -> 1;
            case "quilt" -> 2;
            case "neoforge" -> game.equals("1.21.1") ? 3 : -1;
            case "forge" -> game.equals("1.20.1") ? 4 : game.equals("1.19.2") ? 5 : -1;
            default -> -1;
        };
    }

    private static String segment(String value) throws IOException {
        if (value == null || !value.matches("[a-zA-Z0-9][a-zA-Z0-9_.+-]{0,127}"))
            throw new IOException("无效的版本或加载器名称");
        return value;
    }

    static Object handle(File root, String method, Map<String, Object> arguments) throws Exception {
        String game = segment((String) arguments.get("game"));
        File base = new File(root, "mod-library/" + game);
        if (method.equals("list")) {
            List<String> entries = new ArrayList<>();
            java.util.Set<String> loaders = new java.util.HashSet<>();
            File[] folders = base.listFiles(File::isDirectory);
            if (folders != null) for (File folder : folders) loaders.add(folder.getName());
            for (String type : new String[]{"fabric","quilt","forge","neoforge"}) if (entry(game,type) > 0) loaders.add(type);
            for (String loader : loaders) {
                File folder = modDirectory(root, game, segment(loader));
                File[] jars = folder.listFiles(f -> f.isFile() && f.getName().endsWith(".jar"));
                if (jars != null) for (File jar : jars) entries.add(loader + "/" + jar.getName());
            }
            Collections.sort(entries);
            return entries;
        }
        if (method.equals("remove")) {
            String name = (String) arguments.get("name");
            String[] parts = name.split("/", -1);
            if (parts.length != 2) throw new IOException("无效的模组路径");
            File folder = modDirectory(root, game, segment(parts[0]));
            File jar = new File(folder, parts[1]).getCanonicalFile();
            if (!jar.getParentFile().equals(folder) || !jar.getName().endsWith(".jar") || !jar.isFile())
                throw new IOException("找不到这个 Mod");
            Files.delete(jar.toPath());
            return true;
        }
        if (!method.equals("import")) throw new IOException("不支持的操作");
        String loader = segment((String) arguments.get("loader"));
        File destination = modDirectory(root, game, loader);
        Files.createDirectories(destination.toPath());
        File cache = new File(root, "mod-cache").getCanonicalFile();
        List<?> paths = (List<?>) arguments.get("files");
        if (paths == null || paths.isEmpty()) throw new IOException("请选择文件");
        List<File> added = new ArrayList<>();
        try {
            for (Object path : paths) {
                File source = new File((String) path).getCanonicalFile();
                if (!source.getPath().startsWith(cache.getPath() + "/") || !source.isFile()
                        || source.length() > 268435456L || !source.getName().endsWith(".jar"))
                    throw new IOException("请选择有效的 Mod JAR");
                try (ZipFile jar = new ZipFile(source)) {
                    boolean valid;
                    switch (loader) {
                        case "fabric": valid = jar.getEntry("fabric.mod.json") != null; break;
                        case "quilt": valid = jar.getEntry("quilt.mod.json") != null || jar.getEntry("fabric.mod.json") != null; break;
                        case "forge": valid = jar.getEntry("META-INF/mods.toml") != null || jar.getEntry("mcmod.info") != null; break;
                        case "neoforge": valid = jar.getEntry("META-INF/neoforge.mods.toml") != null || jar.getEntry("META-INF/mods.toml") != null; break;
                        default: throw new IOException("此加载器的 Mod 文件管理尚未迁移");
                    }
                    if (!valid) throw new IOException("模组声明与所选加载器不符");
                }
                File target = new File(destination, source.getName());
                if (target.exists()) {
                    if (!Arrays.equals(digest(source), digest(target))) throw new IOException("已存在同名的不同文件");
                    continue;
                }
                File temp = File.createTempFile(".import-", ".part", destination);
                try {
                    Files.copy(source.toPath(), temp.toPath(), java.nio.file.StandardCopyOption.REPLACE_EXISTING);
                    Files.move(temp.toPath(), target.toPath(), java.nio.file.StandardCopyOption.ATOMIC_MOVE);
                    added.add(target);
                } finally {
                    Files.deleteIfExists(temp.toPath());
                }
            }
            return added.size();
        } catch (Exception failure) {
            for (File file : added) Files.deleteIfExists(file.toPath());
            throw failure;
        }
    }

    private static File modDirectory(File root, String game, String loader) throws IOException {
        String path = entry(game, loader) > 0
                ? "instances/" + game + "-" + loader + "/mods" : "mod-library/" + game + "/" + loader;
        File folder = new File(root.getCanonicalFile(), path);
        if (!folder.equals(folder.getCanonicalFile())) throw new IOException("无效的模组目录");
        return folder;
    }

    private static byte[] digest(File file) throws Exception {
        MessageDigest hash = MessageDigest.getInstance("SHA-256");
        try (var in = Files.newInputStream(file.toPath())) {
            byte[] buffer = new byte[32768];
            for (int n; (n = in.read(buffer)) != -1;) hash.update(buffer, 0, n);
        }
        return hash.digest();
    }
}
