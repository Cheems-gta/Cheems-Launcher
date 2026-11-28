package net.kdt.pojavlaunch;

import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/** Classpath for 1.21.1. JREUtils selects the system allocator in place of jemalloc. */
public final class MobileClasspath {
    private MobileClasspath() {}

    public static String for1211(File components, List<File> portableClasspath) throws IOException {
        List<String> paths = new ArrayList<>();
        for (String name : new String[] {
                "lwjgl.jar", "lwjgl-3.3.3-merged-modules.jar", "lwjgl-freetype.jar",
                "lwjgl-openal.jar", "lwjgl-stb.jar", "lwjgl-tinyfd.jar"}) {
            append(paths, new File(components, name));
        }
        for (File entry : portableClasspath) append(paths, entry);
        append(paths, new File(components, "lwjgl-lwjglx.jar"));
        return String.join(File.pathSeparator, paths);
    }

    private static void append(List<String> paths, File jar) throws IOException {
        String path = jar.getCanonicalPath();
        if (!jar.isFile() || jar.length() == 0 || path.indexOf(File.pathSeparatorChar) >= 0) {
            throw new IOException("Invalid classpath entry: " + jar.getName());
        }
        paths.add(path);
    }
}
