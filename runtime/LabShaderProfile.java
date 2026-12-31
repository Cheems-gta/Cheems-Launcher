package win.cheems.independent;

import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.util.Properties;
import java.util.zip.ZipFile;

/** Read-only renderer choice for the two legacy Iris releases in the Lab APK. */
final class LabShaderProfile {
    private static boolean regular(File f) throws IOException {
        return f.isFile() && f.getCanonicalFile().equals(f);
    }

    static boolean needsGeometry(String dir) {
        if (dir == null) return false;
        File root = new File(dir);
        if (!root.getName().equals("1.17.1-fabric") && !root.getName().equals("1.18.1-fabric"))
            return false;
        try {
            File settings = new File(root, "config/iris.properties");
            if (!regular(settings) || settings.length() > 1048576) return false;
            Properties props = new Properties();
            try (InputStream stream = Files.newInputStream(settings.toPath())) {
                props.load(stream);
            }
            String name = props.getProperty("shaderPack", "");
            if (!Boolean.parseBoolean(props.getProperty("enableShaders", "true"))
                    || !name.endsWith(".zip") || name.contains("/") || name.contains("\\")) return false;
            File pack = new File(root, "shaderpacks/" + name);
            if (!regular(pack)) return false;
            ShaderPacks.validate(pack);
            try (ZipFile zip = new ZipFile(pack)) {
                for (String world : new String[]{"shaders/", "shaders/world0/"}) {
                    for (String pass : new String[]{"terrain", "entities", "textured_lit"}) {
                        String path = world + "gbuffers_" + pass;
                        if (zip.getEntry(path + ".vsh") != null && zip.getEntry(path + ".fsh") != null)
                            return true;
                    }
                }
            }
        } catch (IOException | IllegalArgumentException invalid) {
            // Leave bad selections to the normal instance checks and Iris diagnostics.
            System.err.println("Lab shader profile: " + invalid.getClass().getSimpleName());
        }
        return false;
    }
}
