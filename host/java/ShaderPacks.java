package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.util.*;
import java.util.zip.ZipFile;

/** Manage the original ZIP and the shader provider's config in one instance only. */
final class ShaderPacks {
    private static File child(File parent, String name) throws IOException {
        File f = new File(parent, name);
        if (!parent.equals(f.getParentFile()) || !f.equals(f.getCanonicalFile()) || Files.isSymbolicLink(f.toPath()))
            throw new IOException("光影路径无效");
        return f;
    }

    static void validate(File pack) throws IOException {
        if (!pack.isFile() || pack.length() > 268435456L) throw new IOException("光影包不存在或过大");
        try (ZipFile zip = new ZipFile(pack)) {
            if (zip.size() > 32768) throw new IOException("光影包文件过多");
            boolean shader = false;
            long size = 0;
            var entries = zip.entries();
            while (entries.hasMoreElements()) {
                var item = entries.nextElement();
                String path = item.getName();
                if (path.startsWith("/") || path.contains("\\") || Arrays.asList(path.split("/")).contains("..")
                        || item.getSize() < 0 || item.getSize() > 67108864L || (size += item.getSize()) > 536870912L)
                    throw new IOException("光影包目录或大小异常");
                if (path.startsWith("shaders/") && path.matches(".*[.](vsh|fsh|glsl|csh)")) shader = true;
            }
            if (!shader) throw new IOException("ZIP 根目录缺少 shaders 下的着色器");
        }
    }

    static boolean optifine(ZipFile jar, boolean legacy) {
        if (legacy) {
            return jar.getEntry("optifine/OptiFineClassTransformer.class") != null &&
                    jar.getEntry("optifine/OptiFineForgeTweaker.class") != null;
        }
        return jar.getEntry("optifine/OptiFineTransformationService.class") != null &&
            jar.getEntry("META-INF/services/cpw.mods.modlauncher.api.ITransformationService") != null;
    }

    // The 1.17 Iris release already loads its own Sodium fork. Do not
    // silently delete or rename a user's existing standalone Sodium.
    static boolean hasBundledConflict(File instance) throws IOException {
        if (!instance.getName().equals("1.17-fabric") && !instance.getName().equals("1.17-quilt")) return false;
        return child(child(instance, "mods"), "iris-mc1.17-1.1.1.jar").isFile() && provider(instance, "sodium");
    }

    static final String BUNDLED_CONFLICT = "1.17 的 Iris 已内置 Sodium，请在管理 Mod 中停用单独安装的 Sodium。";

    static void checkProviders(File instance) throws IOException {
        if (instance.getName().equals("1.21.1-neoforge")) {
            if (provider(instance,"sodium") && provider(instance,"embeddium"))
                throw new IOException("Sodium 与 Embeddium 不能同时启用");
            if (provider(instance,"oculus") && !provider(instance,"embeddium"))
                throw new IOException("NeOculus 需要 Embeddium，请先启用前置组件");
        }
        if ((instance.getName().equals("1.18.2-forge") || instance.getName().equals("1.16.5-forge")) && provider(instance,"rubidium") &&
                (provider(instance,"embeddium") || provider(instance,"sodium")))
            throw new IOException("Rubidium 不能和 Embeddium 或 Sodium 同时启用");
        if (hasBundledConflict(instance)) throw new IOException(BUNDLED_CONFLICT);
        if (provider(instance,"optifine") && (provider(instance,"oculus") ||
                provider(instance,"embeddium") || provider(instance,"rubidium")))
            throw new IOException("OptiFine 与 Oculus、Embeddium 或 Rubidium 冲突，请先停用另一套。");
    }

    private static boolean provider(File instance, String id) throws IOException {
        File[] jars = child(instance,"mods").listFiles(f -> f.isFile() && f.getName().endsWith(".jar"));
        if (jars == null) return false;
        for (File jar : jars) {
            try (ZipFile zip = new ZipFile(child(jar.getParentFile(), jar.getName()))) {
                if (id.equals("optifine")) {
                    if (optifine(zip,instance.getName().equals("1.12.2-forge") || instance.getName().equals("1.7.10-forge"))) return true;
                    continue;
                }
                for (String meta : new String[]{"fabric.mod.json","META-INF/neoforge.mods.toml","META-INF/mods.toml"}) {
                    var info = zip.getEntry(meta);
                    if (info == null || info.getSize() < 0 || info.getSize() > 1048576) continue;
                    byte[] bytes = new byte[(int)info.getSize()];
                    try (var in = new DataInputStream(zip.getInputStream(info))) { in.readFully(bytes); }
                    String s = new String(bytes, java.nio.charset.StandardCharsets.UTF_8).replaceAll("\\s+","");
                    if (meta.endsWith(".json") ? s.contains("\"id\":\""+id+"\"")
                            : s.split("\\[\\[dependencies",2)[0].contains("modId=\""+id+"\"")) return true;
                }
            } catch (java.util.zip.ZipException invalid) { /* Not a provider. */ }
        }
        return false;
    }

    static Object handle(File instance,String loader,String method,String name) throws IOException {
        File folder=child(instance,"shaderpacks");
        File config=child(instance,"config");
        boolean standalone=loader.equals("optifine");
        boolean opti=standalone || (loader.equals("forge") && provider(instance,"optifine"));
        boolean neo=loader.equals("neoforge") && instance.getName().equals("1.21.1-neoforge") && provider(instance,"oculus");
        boolean oculus=neo || loader.equals("forge") || (loader.equals("neoforge") && instance.getName().equals("1.20.1-neoforge"));
        String engine=opti?"optifine":oculus?"oculus":"iris";
        if (opti) config=instance;
        File settings=child(config,opti?"optionsshaders.txt":engine+".properties");
        Properties values=new Properties();
        if (settings.isFile()) {
            if (settings.length()>1048576L) throw new IOException("光影设置过大");
            try (var stream=Files.newInputStream(settings.toPath())) { values.load(stream); }
        }
        boolean enabled=opti || Boolean.parseBoolean(values.getProperty("enableShaders","true"));
        String active=enabled ? values.getProperty("shaderPack","") : "";
        if (opti && (active.equals("OFF") || active.equals("(internal)"))) active="";
        boolean available=standalone
            ? child(child(instance,"cheems-shaders"),"installer.jar").isFile()
            : !loader.equals("vanilla") && provider(instance,engine);
        if (method.equals("shaders")) {
            var state=new HashMap<String,Object>();
            String[] files=folder.list((f,n)->n.toLowerCase(Locale.ROOT).endsWith(".zip") && new File(f,n).isFile());
            if(files==null) files=new String[0];
            Arrays.sort(files);
            state.put("files",Arrays.asList(files));
            state.put("active",active);
            state.put("engine",opti?"OptiFine":neo?"NeOculus":oculus?"Oculus":"Iris");
            state.put("provider",available);
            return state;
        }
        if (name==null || name.length()>184 || (!name.isEmpty() && !name.toLowerCase(Locale.ROOT).endsWith(".zip")))
            throw new IOException("光影名称无效");
        if (!name.isEmpty()) {
            File pack=child(folder,name);
            if (method.equals("removeShader")) {
                if (active.equals(name)) throw new IOException("请先关闭此光影");
                if (!pack.isFile()) throw new IOException("未找到光影包");
                Files.delete(pack.toPath());
                return true;
            }
            validate(pack);
            if (!available) throw new IOException(standalone ? "请先导入对应版本的 OptiFine 安装包" : "请先启用 "+engine+" 及其依赖");
        }
        if (!method.equals("selectShader")) throw new IOException("操作无效");
        if (!opti) values.setProperty("enableShaders",String.valueOf(!name.isEmpty()));
        values.setProperty("shaderPack",opti && name.isEmpty()?"OFF":name);
        Files.createDirectories(config.toPath());
        Path tmp=Files.createTempFile(config.toPath(),".cheems-",".tmp");
        try {
            try (var out=Files.newOutputStream(tmp)) { values.store(out,null); }
            Files.move(tmp,settings.toPath(),StandardCopyOption.REPLACE_EXISTING,StandardCopyOption.ATOMIC_MOVE);
        } finally { Files.deleteIfExists(tmp); }
        return true;
    }
}
