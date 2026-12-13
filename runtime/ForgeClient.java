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

    private static String fingerprint(Path path) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-256");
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

    private static void install() throws Exception {
        Path installer=libs.resolve(plan.getProperty("installer"));
        Path marker=Path.of(installer+".ready");
        List<Path> outputs=Arrays.stream(fields("outputs")).map(libs::resolve).toList();
        if (Files.isRegularFile(marker) && outputs.stream().allMatch(Files::isRegularFile)) {
            List<String> previous=Files.readAllLines(marker);
            if (previous.equals(List.of(fingerprint(outputs.get(0)),fingerprint(outputs.get(1))))) return;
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
        Files.write(marker,List.of(fingerprint(outputs.get(0)),fingerprint(outputs.get(1))));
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
            Class.forName("cpw.mods.bootstraplauncher.BootstrapLauncher").getMethod("main",String[].class)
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
