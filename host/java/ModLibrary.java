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
        return version != null && !GameProfiles.profile(version).isEmpty();
    }

    static boolean launchWrapperForge(String game) {
        return "1.7.10".equals(game) || "1.8.9".equals(game) || "1.12.2".equals(game);
    }

    static String forgeTweaker(String game) {
        if (!launchWrapperForge(game)) throw new IllegalArgumentException("Unknown LaunchWrapper profile");
        return "1.7.10".equals(game) ? "cpw.mods.fml.common.launcher.FMLTweaker"
                : "net.minecraftforge.fml.common.launcher.FMLTweaker";
    }

    static int entry(String game, String loader) {
        return entry(game, loader, "");
    }

    static int entry(String game, String loader, String revision) {
        if (!supportsGame(game) || loader == null) return -1;
        if (revision == null) revision = "";
        if (!revision.isEmpty() && !loader.equals("forge") && !loader.equals("neoforge")) return -1;
        if (loader.equals("optifine")) return switch (game) {
            case "1.16.5", "1.16.4", "1.16.3", "1.16.2", "1.16.1", "1.15.2" -> 161;
            case "1.14.4", "1.14.3", "1.14.2", "1.13.2", "1.13.1", "1.13" -> 161;
            case "1.12.2", "1.12.1", "1.12", "1.11.2", "1.11", "1.10.2", "1.10" -> 161;
            case "1.9.4", "1.9.2", "1.9", "1.8.9", "1.8.8", "1.8" -> 161;
            default -> -1;
        };
        if (loader.equals("fabric") && (SnapshotFabric.supports(game) || GameProfiles.profile(game).equals("java25"))) return 1;
        if (revision.isEmpty() && loader.equals("forge") && launchWrapperForge(game)) return 159;
        if (loader.equals("liteloader")) return switch (game) {
            case "1.10", "1.10.2", "1.11", "1.11.2", "1.12", "1.12.1", "1.12.2", "1.8", "1.8.9", "1.9", "1.9.4" -> 160;
            default -> -1;
        };
        if (loader.equals("quilt") && QuiltProfiles25.supports(game) && GameProfiles.profile(game).equals("java25")) return 2;
        if (VerifiedLegacy.supports(game,loader)) return 1;
        if (loader.equals("ornithe") && OrnithePins.supports(game)) return 1;
        if (loader.equals("ornithe")) return switch (game) {
            case "1.13", "1.13.1", "1.11.1", "1.10.1", "1.9.1", "1.9.2", "1.9.3" -> 1;
            default -> -1;
        };
        if (loader.equals("legacyfabric")) return switch (game) {
            case "1.13.2", "1.12.2", "1.11.2", "1.10.2", "1.9.4", "1.8.9" -> 1;
            case "1.8.8", "1.8.7", "1.8.6", "1.8.5", "1.8.4", "1.8.3" -> 1;
            case "1.8.2", "1.8.1", "1.8", "1.7.10", "1.7.9", "1.7.8" -> 1;
            case "1.7.7", "1.7.6", "1.7.5", "1.7.4", "1.7.3" -> 1;
            default -> -1;
        };
        if (!loader.isEmpty() && !(loader.equals("forge") && game.equals("1.13.2"))
                && !game.matches("1[.](1[4-9]|20|21)([.][0-9]+)?")) return -1;
        if ("quilt".equals(loader) && game.startsWith("1.14") && !game.equals("1.14.4")) return -1;
        return switch (loader) {
            case "" -> 0;
            case "fabric" -> 1;
            case "quilt" -> 2;
            case "neoforge", "forge" -> switch (game + "-" + loader + (revision.isEmpty() ? "" : "-" + revision)) {
                case "1.14.2-forge" -> 168;
                case "1.14.3-forge" -> 169;
                case "1.14.4-forge" -> 170;
                case "1.15-forge" -> 171;
                case "1.15.1-forge" -> 172;
                case "1.15.2-forge" -> 173;
                case "1.16.1-forge" -> 174;
                case "1.16.2-forge" -> 175;
                case "1.16.3-forge" -> 176;
                case "1.16.4-forge" -> 177;
                case "1.17.1-forge" -> 191;
                case "1.17.1-forge-37.0.103" -> 192;
                case "1.17.1-forge-37.0.127" -> 193;
                case "1.17.1-forge-37.1.0" -> 194;
                case "1.18-forge" -> 178;
                case "1.18.1-forge" -> 179;
                case "1.21.4-forge-54.0.34" -> 190;
                case "1.21.3-forge-53.0.25" -> 189;
                case "1.21.11-forge-61.0.8" -> 188;
                case "1.21.1-forge-52.0.16" -> 187;
                case "1.20.4-forge-49.0.31" -> 186;
                case "1.20.1-forge-47.2.18" -> 185;
                case "1.19.4-forge-45.1.0" -> 184;
                case "1.19.2-forge-43.2.14" -> 183;
                case "1.18.2-forge-40.2.9" -> 182;
                case "1.18.1-forge-39.1.0" -> 181;
                case "1.18-forge-38.0.14" -> 180;
                case "1.16.5-forge" -> 164;
                case "1.13.2-forge" -> 165;
                case "1.16.5-forge-36.2.41" -> 166;
                case "1.13.2-forge-25.0.222" -> 167;
                case "1.18.2-forge" -> 162;
                case "1.18.2-forge-40.3.11" -> 163;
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
                case "1.21.1-neoforge-21.1.268" -> 43;
                case "1.21.1-neoforge-21.1.267" -> 44;
                case "1.21.1-neoforge-21.1.266" -> 45;
                case "1.20.1-forge-47.4.29" -> 46;
                case "1.20.1-forge-47.4.28" -> 47;
                case "1.20.1-forge-47.4.27" -> 48;
                case "1.19.2-forge-43.5.2" -> 49;
                case "1.19.2-forge-43.5.1" -> 50;
                case "1.19.2-forge-43.5.0" -> 51;
                case "1.19-forge-41.0.113" -> 52;
                case "1.19-forge-41.0.112" -> 53;
                case "1.19-forge-41.0.111" -> 54;
                case "1.19.1-forge-42.0.8" -> 55;
                case "1.19.1-forge-42.0.5" -> 56;
                case "1.19.1-forge-42.0.4" -> 57;
                case "1.19.3-forge-44.1.23" -> 58;
                case "1.19.3-forge-44.1.22" -> 59;
                case "1.19.3-forge-44.1.21" -> 60;
                case "1.19.4-forge-45.4.5" -> 61;
                case "1.19.4-forge-45.4.3" -> 62;
                case "1.19.4-forge-45.4.2" -> 63;
                case "1.20-forge-46.0.13" -> 64;
                case "1.20-forge-46.0.12" -> 65;
                case "1.20-forge-46.0.11" -> 66;
                case "1.20.1-neoforge-47.1.105" -> 67;
                case "1.20.1-neoforge-47.1.104" -> 68;
                case "1.20.1-neoforge-47.1.103" -> 69;
                case "1.20.2-forge-48.0.49" -> 70;
                case "1.20.2-forge-48.0.48" -> 71;
                case "1.20.2-forge-48.0.47" -> 72;
                case "1.20.2-neoforge-20.2.92" -> 73;
                case "1.20.2-neoforge-20.2.91" -> 74;
                case "1.20.2-neoforge-20.2.90" -> 75;
                case "1.20.3-forge-49.0.1" -> 76;
                case "1.20.3-neoforge-20.3.7-beta" -> 77;
                case "1.20.3-neoforge-20.3.6-beta" -> 78;
                case "1.20.3-neoforge-20.3.4-beta" -> 79;
                case "1.20.4-forge-49.2.12" -> 80;
                case "1.20.4-forge-49.2.11" -> 81;
                case "1.20.4-forge-49.2.9" -> 82;
                case "1.20.4-neoforge-20.4.251" -> 83;
                case "1.20.4-neoforge-20.4.250" -> 84;
                case "1.20.4-neoforge-20.4.249" -> 85;
                case "1.20.5-neoforge-20.5.20-beta" -> 86;
                case "1.20.5-neoforge-20.5.19-beta" -> 87;
                case "1.20.5-neoforge-20.5.18-beta" -> 88;
                case "1.20.6-forge-50.2.15" -> 89;
                case "1.20.6-forge-50.2.13" -> 90;
                case "1.20.6-forge-50.2.12" -> 91;
                case "1.20.6-neoforge-20.6.141" -> 92;
                case "1.20.6-neoforge-20.6.139" -> 93;
                case "1.20.6-neoforge-20.6.138" -> 94;
                case "1.21-forge-51.0.32" -> 95;
                case "1.21-forge-51.0.31" -> 96;
                case "1.21-forge-51.0.30" -> 97;
                case "1.21-neoforge-21.0.166" -> 98;
                case "1.21-neoforge-21.0.165" -> 99;
                case "1.21-neoforge-21.0.164" -> 100;
                case "1.21.1-forge-52.1.21" -> 101;
                case "1.21.1-forge-52.1.19" -> 102;
                case "1.21.1-forge-52.1.18" -> 103;
                case "1.21.10-forge-60.1.17" -> 104;
                case "1.21.10-forge-60.1.15" -> 105;
                case "1.21.10-forge-60.1.14" -> 106;
                case "1.21.10-neoforge-21.10.63" -> 107;
                case "1.21.10-neoforge-21.10.62-beta" -> 108;
                case "1.21.10-neoforge-21.10.61-beta" -> 109;
                case "1.21.11-forge-61.2.5" -> 110;
                case "1.21.11-forge-61.2.3" -> 111;
                case "1.21.11-forge-61.2.1" -> 112;
                case "1.21.11-neoforge-21.11.45" -> 113;
                case "1.21.11-neoforge-21.11.44" -> 114;
                case "1.21.11-neoforge-21.11.42" -> 115;
                case "1.21.2-neoforge-21.2.0-beta" -> 116;
                case "1.21.3-forge-53.1.15" -> 117;
                case "1.21.3-forge-53.1.14" -> 118;
                case "1.21.3-forge-53.1.12" -> 119;
                case "1.21.3-neoforge-21.3.97" -> 120;
                case "1.21.3-neoforge-21.3.96" -> 121;
                case "1.21.3-neoforge-21.3.95" -> 122;
                case "1.21.4-forge-54.1.21" -> 123;
                case "1.21.4-forge-54.1.20" -> 124;
                case "1.21.4-forge-54.1.18" -> 125;
                case "1.21.4-neoforge-21.4.158" -> 126;
                case "1.21.4-neoforge-21.4.157" -> 127;
                case "1.21.4-neoforge-21.4.156" -> 128;
                case "1.21.5-forge-55.1.17" -> 129;
                case "1.21.5-forge-55.1.16" -> 130;
                case "1.21.5-forge-55.1.14" -> 131;
                case "1.21.5-neoforge-21.5.98" -> 132;
                case "1.21.5-neoforge-21.5.97" -> 133;
                case "1.21.5-neoforge-21.5.96" -> 134;
                case "1.21.6-forge-56.0.8" -> 135;
                case "1.21.6-forge-56.0.7" -> 136;
                case "1.21.6-forge-56.0.6" -> 137;
                case "1.21.6-neoforge-21.6.19-beta" -> 138;
                case "1.21.6-neoforge-21.6.18-beta" -> 139;
                case "1.21.6-neoforge-21.6.17-beta" -> 140;
                case "1.21.7-forge-57.0.2" -> 141;
                case "1.21.7-forge-57.0.1" -> 142;
                case "1.21.7-forge-57.0.0" -> 143;
                case "1.21.7-neoforge-21.7.24-beta" -> 144;
                case "1.21.7-neoforge-21.7.23-beta" -> 145;
                case "1.21.7-neoforge-21.7.22-beta" -> 146;
                case "1.21.8-forge-58.1.25" -> 147;
                case "1.21.8-forge-58.1.24" -> 148;
                case "1.21.8-forge-58.1.22" -> 149;
                case "1.21.8-neoforge-21.8.54" -> 150;
                case "1.21.8-neoforge-21.8.53" -> 151;
                case "1.21.8-neoforge-21.8.52" -> 152;
                case "1.21.9-forge-59.0.4" -> 153;
                case "1.21.9-forge-59.0.3" -> 154;
                case "1.21.9-forge-59.0.2" -> 155;
                case "1.21.9-neoforge-21.9.15-beta" -> 156;
                case "1.21.9-neoforge-21.9.14-beta" -> 157;
                case "1.21.9-neoforge-21.9.13-beta" -> 158;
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
        if (method.equals("unpack")) {
            if (!supportsGame(game)) throw new IOException("此版本尚未支持启动");
            return DocumentArchive.unpack(root,(String)arguments.get("path"),Boolean.TRUE.equals(arguments.get("world"))).getPath();
        }
        File base = new File(root, "mod-library/" + game);
        if (method.equals("shaders") || method.equals("selectShader") || method.equals("removeShader")) {
            String loader = segment((String) arguments.get("loader"));
            if (loader.equals("vanilla") && (supportsGame(game) || game.matches("[0-9]+(?:[.][0-9]+){1,2}"))) {
                if (method.equals("selectShader")) throw new IOException("原版没有光影引擎");
                File instance = new File(root.getCanonicalFile(),"instances/"+game);
                if (!instance.equals(instance.getCanonicalFile())) throw new IOException("无效的光影目录");
                return ShaderPacks.handle(instance,loader,method,(String)arguments.get("name"));
            }
            if (entry(game,loader) <= 0) throw new IOException("此实例无法加载光影");
            return ShaderPacks.handle(modDirectory(root,game,loader).getParentFile(), loader,method,(String)arguments.get("name"));
        }
        if (method.equals("list")) {
            List<String> entries = new ArrayList<>();
            java.util.Set<String> loaders = new java.util.HashSet<>();
            File[] folders = base.listFiles(File::isDirectory);
            if (folders != null) for (File folder : folders) loaders.add(folder.getName());
            for (String type : new String[]{"fabric","legacyfabric","ornithe","quilt","forge","neoforge","liteloader"}) if (entry(game,type) > 0) loaders.add(type);
            for (String loader : loaders) {
                File folder = modDirectory(root, game, segment(loader));
                File[] jars = folder.listFiles(f -> f.isFile() && f.getName().matches(".*[.](jar|litemod)([.]disabled)?"));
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
            boolean disabled = parts[1].endsWith(".disabled");
            if (!jar.equals(jar.getCanonicalFile()) || !jar.getParentFile().equals(folder) ||
                    !parts[1].matches(".*[.](jar|litemod)([.]disabled)?") || !jar.isFile()) throw new IOException("找不到这个 Mod");
            if (method.equals("toggle")) {
                String next = disabled ? parts[1].substring(0,parts[1].length()-9) : parts[1]+".disabled";
                File target = new File(folder,next);
                if (Files.exists(target.toPath(),java.nio.file.LinkOption.NOFOLLOW_LINKS)) throw new IOException("已存在同名 Mod");
                if (disabled) {
                    if (hasCopy(folder, jar)) throw new IOException("已有内容相同的 Mod 正在使用");
                    ModIdentityCheck.validate(folder, game, parts[0], Collections.singletonList(jar));
                }
                Files.move(jar.toPath(),target.toPath());
                if (disabled && (parts[0].equals("forge") || game.equals("1.17"))) {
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
                        || source.length() > 268435456L || !(source.getName().endsWith(".jar") || (loader.equals("liteloader") && source.getName().endsWith(".litemod"))))
                    throw new IOException("请选择有效的 Mod JAR");
                try (ZipFile jar = new ZipFile(source)) {
                    if (source.getName().equals(arguments.get("optifine")) &&
                            (!loader.equals("forge") || !source.getName().startsWith("OptiFine_" + game + "_HD_U_") ||
                             !ShaderPacks.optifine(jar,launchWrapperForge(game)))) throw new IOException("文件不是对应的 OptiFine 加载器");
                    if (loader.equals("forge") && ShaderPacks.optifine(jar,launchWrapperForge(game))) {
                        File[] others=destination.listFiles(f -> f.isFile() && f.getName().endsWith(".jar")
                                && !f.getName().equals(source.getName()));
                        if (others != null) for (File other : others) {
                            try (ZipFile installed=new ZipFile(other)) {
                                if (ShaderPacks.optifine(installed,launchWrapperForge(game))) throw new IOException("已有 OptiFine，请先停用旧版本");
                            }
                        }
                    }
                    boolean valid;
                    switch (loader) {
                        case "liteloader": valid = jar.getEntry("litemod.json") != null; break;
                        case "fabric": case "legacyfabric": case "ornithe": valid = jar.getEntry("fabric.mod.json") != null; break;
                        case "quilt": valid = jar.getEntry("quilt.mod.json") != null || jar.getEntry("fabric.mod.json") != null; break;
                        case "forge": valid = jar.getEntry("META-INF/mods.toml") != null || jar.getEntry("mcmod.info") != null || ShaderPacks.optifine(jar,launchWrapperForge(game)); break;
                        case "neoforge": valid = jar.getEntry("META-INF/neoforge.mods.toml") != null || jar.getEntry("META-INF/mods.toml") != null; break;
                        default: throw new IOException("此加载器的 Mod 文件管理尚未迁移");
                    }
                    if (!valid) throw new IOException(source.getName()+" 模组声明与所选加载器不符");
                } catch (java.util.zip.ZipException damaged) {
                    throw new IOException(source.getName()+" 不是完整的 Mod 文件，请检查下载", damaged);
                }
                File target = new File(destination, source.getName());
                if (new File(destination,source.getName()+".disabled").exists())
                    throw new IOException("已停用此 Mod，请在管理 Mod 中重新启用");
                if (!target.equals(target.getCanonicalFile())) throw new IOException("无效的模组路径");
                if (target.exists()) {
                    if (!Arrays.equals(digest(source), digest(target))) throw new IOException("已存在同名的不同文件");
                    continue;
                }
                if (hasCopy(destination, source)) continue;
                File temp = File.createTempFile(".import-", ".part", destination);
                try {
                    Files.copy(source.toPath(), temp.toPath(), java.nio.file.StandardCopyOption.REPLACE_EXISTING);
                    Files.move(temp.toPath(), target.toPath(), java.nio.file.StandardCopyOption.ATOMIC_MOVE);
                    added.add(target);
                } finally {
                    Files.deleteIfExists(temp.toPath());
                }
            }
            ModIdentityCheck.validate(destination, game, loader, added);
            if (loader.equals("forge") || loader.equals("neoforge") || game.equals("1.17")) ShaderPacks.checkProviders(destination.getParentFile());
            return added.size();
        } catch (Exception failure) {
            for (File file : added) Files.deleteIfExists(file.toPath());
            throw failure;
        }
    }

    static File prepareInstanceMods(File root, String game, String loader) throws IOException {
        if (entry(game, loader) <= 0) throw new IOException("不支持的加载器实例");
        File mods = modDirectory(root, game, loader);
        Files.createDirectories(mods.toPath());
        return mods;
    }

    private static File modDirectory(File root, String game, String loader) throws IOException {
        String path = entry(game, loader) > 0
                ? "instances/" + game + "-" + loader + "/mods" : "mod-library/" + game + "/" + loader;
        File folder = new File(root.getCanonicalFile(), path);
        if (!folder.equals(folder.getCanonicalFile())) throw new IOException("无效的模组目录");
        return folder;
    }

    // Restrict the scan to this instance, including earlier additions in the same batch.
    // Size is only a cheap filter. An equal size alone never identifies a copy.
    private static boolean hasCopy(File folder, File incoming) throws Exception {
        File[] files = folder.listFiles();
        if (files == null) throw new IOException("无法检查现有 Mod");
        byte[] hash = null;
        boolean enabling = incoming.getName().endsWith(".disabled");
        for (File file : files) {
            boolean disabled = file.getName().endsWith(".disabled");
            if (disabled && enabling || !file.getName().matches(".*[.](jar|litemod)([.]disabled)?")
                    || !file.isFile() || file.length() != incoming.length()
                    || !file.equals(file.getCanonicalFile())) continue;
            if (hash == null) hash = digest(incoming);
            if (!Arrays.equals(hash, digest(file))) continue;
            if (disabled) throw new IOException("相同内容的 Mod 已停用，请在管理 Mod 中查看");
            return true;
        }
        return false;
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
