package win.cheems.independent;

import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.util.Properties;
import java.util.zip.ZipFile;

/** Read-only renderer choice for legacy Iris releases in the Lab APK. */
final class LabShaderProfile {
    private static boolean regular(File f) throws IOException {
        return f.isFile() && f.getCanonicalFile().equals(f);
    }

    static boolean needsGeometry(String dir) {
        return inspect(dir) == 4;
    }

    // Bits 0 and 1 request absent geometry and sky stages for Iris 1.1.x.
    // Bit 2 selects desktop GL for legacy packs with explicit geometry.
    static int inspect(String dir) {
        if (dir == null) return 0;
        File root = new File(dir);
        boolean bundled = root.getName().equals("1.17-fabric");
        boolean early = bundled || root.getName().equals("1.18-fabric");
        if (!early && !root.getName().equals("1.17.1-fabric") && !root.getName().equals("1.18.1-fabric"))
            return 0;
        try {
            File settings = new File(root, "config/iris.properties");
            if (!regular(settings) || settings.length() > 1048576) return 0;
            Properties props = new Properties();
            try (InputStream stream = Files.newInputStream(settings.toPath())) {
                props.load(stream);
            }
            String name = props.getProperty("shaderPack", "");
            if (!Boolean.parseBoolean(props.getProperty("enableShaders", "true"))
                    || !name.endsWith(".zip") || name.contains("/") || name.contains("\\")) return 0;
            File pack = new File(root, "shaderpacks/" + name);
            if (!regular(pack)) return 0;
            ShaderPacks.validate(pack);
            try (ZipFile zip = new ZipFile(pack)) {
                if (early) {
                    // Restrict the adapter to simple, single-world programs.
                    // Never cover up malformed pairs, custom world programs,
                    // existing basic fallbacks or an authored sky.
                    if (zip.getEntry("shaders/final.vsh") == null ||
                            zip.getEntry("shaders/final.fsh") == null) return 0;
                    boolean geometry = false, sky = false;
                    var entries = zip.entries();
                    while (entries.hasMoreElements()) {
                        String path = entries.nextElement().getName();
                        if (path.startsWith("shaders/world") || path.startsWith("shaders/gbuffers_basic.")) return 0;
                        if (path.startsWith("shaders/gbuffers_sky")) sky = true;
                        if (path.startsWith("shaders/gbuffers_")) geometry = true;
                    }
                    return (geometry ? 0 : 1) | (bundled && !sky ? 2 : 0);
                }
                // MakeUp 9.0a on 1.17.1 completed two visits on MG201. Routing its
                // deferred pipeline through Softpipe delayed input on the second
                // visit. Limit this adapter to non-deferred programs on 1.17.1.
                if (root.getName().equals("1.17.1-fabric")) {
                    for (String world : new String[]{"shaders/", "shaders/world0/"}) {
                        if (zip.getEntry(world + "deferred.fsh") != null ||
                                zip.getEntry(world + "deferred.vsh") != null) return 0;
                    }
                }
                for (String world : new String[]{"shaders/", "shaders/world0/"}) {
                    for (String pass : new String[]{"terrain", "entities", "textured_lit"}) {
                        String path = world + "gbuffers_" + pass;
                        if (zip.getEntry(path + ".vsh") != null && zip.getEntry(path + ".fsh") != null)
                            return 4;
                    }
                }
            }
        } catch (IOException | IllegalArgumentException invalid) {
            // Leave bad selections to the normal instance checks and Iris diagnostics.
            System.err.println("Lab shader profile: " + invalid.getClass().getSimpleName());
        }
        return 0;
    }
}
