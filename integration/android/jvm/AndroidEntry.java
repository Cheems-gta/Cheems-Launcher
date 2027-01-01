package win.cheems.bootstrap;

import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;

/** Only this tiny bootstrap is on the game's classpath. Never pass session data into resolution. */
public final class AndroidEntry {
    static String resolve(Path dir, Path manifest, String game, String expected) throws Exception {
        URL[] urls;
        try (var entries=Files.list(dir)) {
            var jars=entries.filter(p->p.getFileName().toString().endsWith(".jar")).sorted().toList();
            urls=new URL[jars.size()];
            for (int i=0;i<urls.length;i++) urls[i]=jars.get(i).toUri().toURL();
        }
        try (var isolated=new URLClassLoader(urls,ClassLoader.getPlatformClassLoader())) {
            var resolver=isolated.loadClass("win.cheems.core.AndroidResolver");
            String entry=(String)resolver.getMethod("resolve",String.class,String.class)
                    .invoke(null,manifest.toString(),game);
            if (!expected.equals(entry)) throw new IllegalStateException("HMCLCore entry disagrees with Android");
            return entry;
        }
    }
    public static void main(String[] args) throws Throwable {
        var manifest=Path.of(System.getProperty("cheems.hmcl.manifest"));
        String entry;
        try {
            entry=resolve(Path.of(System.getProperty("cheems.hmcl.runtime")),manifest,
                    System.getProperty("cheems.hmcl.game"),System.getProperty("cheems.hmcl.expected"));
        } finally {
            Files.deleteIfExists(manifest);
        }
        try {
            ClassLoader.getSystemClassLoader().loadClass(entry).getMethod("main",String[].class)
                    .invoke(null,(Object)args);
        } catch (java.lang.reflect.InvocationTargetException e) {
            throw e.getCause();
        }
    }
}
