package win.cheems.bootstrap;

import java.io.File;
import java.net.URL;
import java.net.URLClassLoader;
import java.util.regex.Pattern;

/** LaunchWrapper 1.5/1.6 expects its defining loader to expose getURLs(). */
public final class LegacyClient {
    public static void main(String[] args) throws Exception {
        // Pre-Log4j clients can exit without diagnostics. This
        // log is private to the instance. Never log launch arguments.
        if (!java.util.Arrays.asList(args).contains("--tweakClass")) System.setErr(new java.io.PrintStream(new File("cheems-legacy.log"), "UTF-8"));
        String[] paths = System.getProperty("java.class.path").split(Pattern.quote(File.pathSeparator));
        URL[] urls = new URL[paths.length];
        for (int i = 0; i < paths.length; ++i) urls[i] = new File(paths[i]).toURI().toURL();
        if (java.util.Arrays.asList(args).contains("com.mumfrey.liteloader.launch.LiteLoaderTweaker")) urls=LiteLogging.prepare(urls);
        // Game threads can outlive main. This loader lives until the game process exits.
        URLClassLoader loader = new URLClassLoader(urls, ClassLoader.getPlatformClassLoader());
        Thread.currentThread().setContextClassLoader(loader);
        if (!java.util.Arrays.asList(args).contains("--tweakClass")) {
            args = java.util.Arrays.copyOf(args, args.length + 2);
            args[args.length - 2] = "--tweakClass";
            args[args.length - 1] = "win.cheems.bootstrap.AndroidWindowTweaker";
        }
        Class.forName("net.minecraft.launchwrapper.Launch", true, loader)
                .getMethod("main", String[].class).invoke(null, (Object)args);
    }
}
