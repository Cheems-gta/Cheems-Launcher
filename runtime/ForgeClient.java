package win.cheems.bootstrap;

import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.security.*;
import java.util.*;
import java.util.jar.*;

/** Runs the pinned client processors, then hands off to the upstream module launcher. */
public final class ForgeClient {
    private static final Path libs = Path.of(System.getProperty("libraryDirectory")).toAbsolutePath().normalize();
    private static final String version = System.getProperty("cheems.forge");
    private static final Properties plan = new Properties();

    private static String[] fields(String key) {
        return plan.getProperty(key).split("[|]");
    }

    private static String fingerprint(Path path, String algorithm) throws Exception {
        MessageDigest md = MessageDigest.getInstance(algorithm);
        try (var input = Files.newInputStream(path)) {
            int n;
            byte[] buffer = new byte[65536];
            while ((n = input.read(buffer)) != -1) md.update(buffer, 0, n);
        }
        return HexFormat.of().formatHex(md.digest());
    }

    private static void processor(int index) throws Exception {
        String[] cp = fields("cp"+index);
        URL[] urls = new URL[cp.length];
        for (int i=0; i<cp.length; i++) urls[i]=libs.resolve(cp[i]).toUri().toURL();
        String main;
        try (JarFile jar = new JarFile(libs.resolve(cp[0]).toFile())) {
            main = jar.getManifest().getMainAttributes().getValue("Main-Class");
        }
        String[] argv=fields("args"+index);
        for (int i=0; i<argv.length; i++) {
            if (argv[i].contains("/")) {
                Path file=libs.resolve(argv[i]).normalize();
                Files.createDirectories(file.getParent());
                argv[i]=file.toString();
            }
        }
        Thread thread=Thread.currentThread();
        ClassLoader context=thread.getContextClassLoader();
        try (var isolated = new URLClassLoader(urls, ClassLoader.getPlatformClassLoader())) {
            thread.setContextClassLoader(isolated);
            isolated.loadClass(main).getMethod("main",String[].class).invoke(null,(Object)argv);
        } finally {
            thread.setContextClassLoader(context);
        }
    }

    private static List<String> fingerprints(List<Path> paths) throws Exception {
        List<String> result=new ArrayList<>();
        for(Path path:paths) result.add(fingerprint(path,"SHA-256"));
        return result;
    }

    private static boolean matchesInstaller(List<Path> outputs) throws Exception {
        if (!plan.containsKey("outputSha1")) return true;
        String[] hashes=fields("outputSha1");
        if (hashes.length != outputs.size()) return false;
        for (int i=0;i<hashes.length;i++)
            if (!hashes[i].equals(fingerprint(outputs.get(i),"SHA-1"))) return false;
        return true;
    }

    private static void install() throws Exception {
        Path installer=libs.resolve(plan.getProperty("installer"));
        Path marker=Path.of(installer+".ready");
        List<Path> outputs=Arrays.stream(fields("outputs")).map(libs::resolve).toList();
        if (Files.isRegularFile(marker) && outputs.stream().allMatch(Files::isRegularFile)) {
            List<String> previous=Files.readAllLines(marker);
            if (previous.equals(fingerprints(outputs)) && matchesInstaller(outputs)) return;
        }
        Files.deleteIfExists(marker);
        try (var jar=new JarFile(installer.toFile()); var input=jar.getInputStream(jar.getJarEntry("data/client.lzma"))) {
            Files.copy(input,Path.of(installer+".lzma"),StandardCopyOption.REPLACE_EXISTING);
        }
        // Each processor writes its own files. Remove partial results from interrupted installations.
        for (int i=0; plan.containsKey("cp"+i); i++) {
            String[] args=fields("args"+i);
            for (int j=0;j<args.length-1;j++) {
                if (Set.of("--output","--slim","--extra").contains(args[j])) Files.deleteIfExists(libs.resolve(args[j+1]));
            }
            Files.writeString(Path.of("cheems-install.log"),"processor "+i+" "+fields("cp"+i)[0]+"\n",
                StandardOpenOption.CREATE,StandardOpenOption.APPEND);
            processor(i);
        }
        if (!matchesInstaller(outputs)) throw new IOException("Forge processor output mismatch");
        Files.write(marker,fingerprints(outputs));
    }

    public static void main(String[] args) throws Exception {
        try (var source=ForgeClient.class.getResourceAsStream("/"+version+".properties")) {
            plan.load(source);
        }
        try {
            install();
            Path config=Path.of("config/fml.toml");
            Files.createDirectories(config.getParent());
            if (!Files.exists(config)) Files.writeString(config,"earlyWindowControl = false\n",StandardOpenOption.CREATE_NEW);
            List<String> launch=new ArrayList<>(Arrays.asList(fields("game")));
            launch.addAll(Arrays.asList(args));
            // Modern Forge constructs its module layer from the class path property.
            // The generated client is available only after the processors finish.
            ClassLoader loader=ForgeClient.class.getClassLoader();
            if (Boolean.parseBoolean(plan.getProperty("addClient"))) {
                System.setProperty("java.class.path",System.getProperty("java.class.path")
                      +File.pathSeparator+libs.resolve(fields("outputs")[0]));
                // Forge also locates the generated Minecraft resource via its parent
                // loader. Use a fresh search path only once the patched file exists.
                List<URL> urls=new ArrayList<>();
                for(String f:System.getProperty("java.class.path").split(File.pathSeparator))
                    urls.add(Path.of(f).toUri().toURL());
                loader=new URLClassLoader(urls.toArray(URL[]::new),ClassLoader.getPlatformClassLoader());
                Thread.currentThread().setContextClassLoader(loader);
            }
            Class.forName(plan.getProperty("main"),true,loader).getMethod("main",String[].class)
                .invoke(null,(Object)launch.toArray(String[]::new));
        } catch (Throwable error) {
            // Do not persist exception messages, command lines or credentials.
            try (var log=Files.newBufferedWriter(Path.of("cheems-install.log"),StandardOpenOption.CREATE,StandardOpenOption.APPEND)) {
                for (Throwable e=error;e!=null;e=e.getCause()) {
                    log.write(e.getClass().getName()+"\n");
                    for (var frame:e.getStackTrace()) log.write(frame.getClassName()+"."+frame.getMethodName()+"\n");
                }
            }
            throw error;
        }
    }
}
