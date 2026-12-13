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
            case "neoforge", "forge" -> switch (game + "-" + loader) {
                case "1.21.1-neoforge" -> 3;
                case "1.20.1-forge" -> 4;
                case "1.19.2-forge" -> 5;
                case "1.19-forge" -> 6;
                case "1.19.1-forge" -> 7;
                case "1.19.3-forge" -> 8;
                case "1.19.4-forge" -> 9;
                case "1.20-forge" -> 10;
                case "1.20.1-neoforge" -> 11;
                case "1.20.2-forge" -> 12;
                case "1.20.2-neoforge" -> 13;
                case "1.20.3-forge" -> 14;
                case "1.20.3-neoforge" -> 15;
                case "1.20.4-forge" -> 16;
                case "1.20.4-neoforge" -> 17;
                case "1.20.5-neoforge" -> 18;
                case "1.20.6-forge" -> 19;
                case "1.20.6-neoforge" -> 20;
                case "1.21-forge" -> 21;
                case "1.21-neoforge" -> 22;
                case "1.21.1-forge" -> 23;
                case "1.21.10-forge" -> 24;
                case "1.21.10-neoforge" -> 25;
                case "1.21.11-forge" -> 26;
                case "1.21.11-neoforge" -> 27;
                case "1.21.2-neoforge" -> 28;
                case "1.21.3-forge" -> 29;
                case "1.21.3-neoforge" -> 30;
                case "1.21.4-forge" -> 31;
                case "1.21.4-neoforge" -> 32;
                case "1.21.5-forge" -> 33;
                case "1.21.5-neoforge" -> 34;
                case "1.21.6-forge" -> 35;
                case "1.21.6-neoforge" -> 36;
                case "1.21.7-forge" -> 37;
                case "1.21.7-neoforge" -> 38;
                case "1.21.8-forge" -> 39;
                case "1.21.8-neoforge" -> 40;
                case "1.21.9-forge" -> 41;
                case "1.21.9-neoforge" -> 42;
                default -> -1;
            };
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
        if (method.equals("shaders") || method.equals("selectShader") || method.equals("removeShader")) {
            String loader = segment((String) arguments.get("loader"));
            if (entry(game,loader) <= 0) throw new IOException("此实例无法加载光影");
            return ShaderPacks.handle(modDirectory(root,game,loader).getParentFile(), loader,method,(String)arguments.get("name"));
        }
        if (method.equals("list")) {
            List<String> entries = new ArrayList<>();
            java.util.Set<String> loaders = new java.util.HashSet<>();
            File[] folders = base.listFiles(File::isDirectory);
            if (folders != null) for (File folder : folders) loaders.add(folder.getName());
            for (String type : new String[]{"fabric","quilt","forge","neoforge"}) if (entry(game,type) > 0) loaders.add(type);
            for (String loader : loaders) {
                File folder = modDirectory(root, game, segment(loader));
                File[] jars = folder.listFiles(f -> f.isFile() && (f.getName().endsWith(".jar") || f.getName().endsWith(".jar.disabled")));
                if (jars != null) for (File jar : jars) entries.add(loader + "/" + jar.getName());
            }
            Collections.sort(entries);
            return entries;
        }
        if (method.equals("remove") || method.equals("toggle")) {
            String name = (String) arguments.get("name");
            String[] parts = name.split("/", -1);
            if (parts.length != 2) throw new IOException("无效的模组路径");
            File folder = modDirectory(root, game, segment(parts[0]));
            File jar = new File(folder, parts[1]);
            boolean disabled = parts[1].endsWith(".jar.disabled");
            if (!jar.equals(jar.getCanonicalFile()) || !jar.getParentFile().equals(folder) ||
                    (!disabled && !parts[1].endsWith(".jar")) || !jar.isFile()) throw new IOException("找不到这个 Mod");
            if (method.equals("toggle")) {
                String next = disabled ? parts[1].substring(0,parts[1].length()-9) : parts[1]+".disabled";
                File target = new File(folder,next);
                if (Files.exists(target.toPath(),java.nio.file.LinkOption.NOFOLLOW_LINKS)) throw new IOException("已存在同名 Mod");
                Files.move(jar.toPath(),target.toPath());
                if (disabled && parts[0].equals("forge")) {
                    try { ShaderPacks.checkProviders(folder.getParentFile()); }
                    catch (IOException e) {
                        Files.move(target.toPath(),jar.toPath());
                        throw e;
                    }
                }
                return parts[0]+"/"+next;
            }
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
                        case "forge": valid = jar.getEntry("META-INF/mods.toml") != null || jar.getEntry("mcmod.info") != null || ShaderPacks.optifine(jar); break;
                        case "neoforge": valid = jar.getEntry("META-INF/neoforge.mods.toml") != null || jar.getEntry("META-INF/mods.toml") != null; break;
                        default: throw new IOException("此加载器的 Mod 文件管理尚未迁移");
                    }
                    if (!valid) throw new IOException("模组声明与所选加载器不符");
                }
                File target = new File(destination, source.getName());
                if (new File(destination,source.getName()+".disabled").exists())
                    throw new IOException("已停用此 Mod，请在管理 Mod 中重新启用");
                if (!target.equals(target.getCanonicalFile())) throw new IOException("无效的模组路径");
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
            if (loader.equals("forge")) ShaderPacks.checkProviders(destination.getParentFile());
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
