package win.cheems.bootstrap;

import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.security.*;
import java.util.*;
import java.util.jar.*;

/** Runs the pinned client processors, then hands off to the upstream module launcher. */
public final class ForgeClient {
    // ModLauncher 2 and 8 resolve services with the system loader. The 2.x
    // utility also expects a URLClassLoader, otherwise it reflects into a
    // removed JDK field. Keep service classes and their interfaces together.
    public static final class LegacySystem extends URLClassLoader {
        public LegacySystem(ClassLoader original) throws IOException {
            super(new URL[0], ClassLoader.getPlatformClassLoader());
            for (String entry : System.getProperty("java.class.path").split(File.pathSeparator))
                addURL(Path.of(entry).toUri().toURL());
        }
        @Override protected Class<?> findClass(String name) throws ClassNotFoundException {
            String profile=System.getProperty("cheems.forge","");
            if (!name.equals("cpw.mods.modlauncher.TransformerClassWriter$SuperCollectingVisitor")
                    || !(profile.startsWith("1.13.2-forge") || profile.startsWith("1.14.")
                        || Set.of("1.15-forge","1.15.1-forge","1.15.2-forge").contains(profile)))
                return super.findClass(name);
            URL location=findResource(name.replace('.','/')+".class");
            if (location==null) throw new ClassNotFoundException(name);
            try (InputStream in=location.openStream()) {
                byte[] adapted=ForgeVisitor.forJava21(in.readNBytes(4096));
                return defineClass(name,adapted,0,adapted.length);
            } catch (IOException ex) { throw new ClassNotFoundException(name,ex); }
        }
        public void addBootstrap(URL entry) { addURL(entry); }
    }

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

    // Vignette 0.2.0.16 emits SRG classes in parallel completion order.
    // Its --stable mode needs a system-wide Jimfs provider, unavailable to
    // isolated processors. Reorder only this intermediate archive on disk.
    // The final binary patch must match the independent --stable SHA-256.
    private static void orderVignetteClasses(Path source) throws IOException {
        Path sorted=Files.createTempFile(source.getParent(),"ordered-", ".jar");
        try {
            try (JarFile input=new JarFile(source.toFile());
                 JarOutputStream out=new JarOutputStream(new BufferedOutputStream(Files.newOutputStream(sorted)))) {
                out.setLevel(0);
                var entries=input.stream().filter(e -> !e.isDirectory())
                    .sorted(Comparator.comparing(JarEntry::getName)).toList();
                for (JarEntry entry:entries) {
                    var copy=new JarEntry(entry.getName());
                    copy.setTime(628041600000L);
                    out.putNextEntry(copy);
                    try (var in=input.getInputStream(entry)) { in.transferTo(out); }
                    out.closeEntry();
                }
            }
            Files.move(sorted,source,StandardCopyOption.REPLACE_EXISTING);
        } finally {
            Files.deleteIfExists(sorted);
        }
    }

    private static List<String> fingerprints(List<Path> paths) throws Exception {
        List<String> result=new ArrayList<>();
        for(Path path:paths) result.add(fingerprint(path,"SHA-256"));
        return result;
    }

    private static boolean matchesInstaller(List<Path> outputs) throws Exception {
        if (version.startsWith("1.17.1-forge")) {
            if (!plan.containsKey("outputDigests") || outputs.size()!=3) return false;
            String[] pins=fields("outputDigests");
            return pins.length==3
                && pins[0].equals(fingerprint(outputs.get(0),"SHA-256"))
                && pins[1].equals(fingerprint(outputs.get(1),"SHA-1"))
                && pins[2].equals(fingerprint(outputs.get(2),"SHA-1"));
        }
        if (!plan.containsKey("outputSha1")) return true;
        String[] hashes=fields("outputSha1");
        if (hashes.length != outputs.size()) return false;
        for (int i=0;i<hashes.length;i++)
            if (!hashes[i].equals(fingerprint(outputs.get(i),"SHA-1"))) return false;
        return true;
    }

    // Forge 1.13–1.16 ships the ModLauncher service and universal jar inside
    // the installer. Validate only the two pinned entries before cache reuse.
    private static void prepareEmbedded(Path installer) throws Exception {
        if (!plan.containsKey("embedded")) return;
        String[] names=fields("embedded"), hashes=fields("embeddedHashes");
        if (names.length!=2 || hashes.length!=2) throw new IOException("Invalid embedded Forge files");
        try (var source=new JarFile(installer.toFile())) {
            for (int i=0; i<names.length; i++) {
                Path target=libs.resolve(names[i]).normalize();
                if (!target.startsWith(libs) || !target.getParent().equals(installer.getParent())
                        || Files.isSymbolicLink(target)) throw new IOException("Invalid Forge path");
                if (Files.isRegularFile(target) && hashes[i].equals(fingerprint(target,"SHA-256"))) continue;
                var entry=source.getJarEntry("maven/"+names[i]);
                if (entry==null || entry.getSize()<=0 || entry.getSize()>8388608)
                    throw new IOException("Missing Forge bootstrap library");
                Path stage=Files.createTempFile(target.getParent(),".forge-",".part");
                try (var in=source.getInputStream(entry)) {
                    Files.copy(in,stage,StandardCopyOption.REPLACE_EXISTING);
                    if (!hashes[i].equals(fingerprint(stage,"SHA-256")))
                        throw new IOException("Corrupt Forge bootstrap library");
                    Files.move(stage,target,StandardCopyOption.ATOMIC_MOVE,StandardCopyOption.REPLACE_EXISTING);
                } finally {
                    Files.deleteIfExists(stage);
                }
            }
        }
    }

    private static void install() throws Exception {
        Path installer=libs.resolve(plan.getProperty("installer"));
        prepareEmbedded(installer);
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
                if (Set.of("--output","--slim","--extra","--out-jar","--jar-out").contains(args[j])) Files.deleteIfExists(libs.resolve(args[j+1]));
            }
            Files.writeString(Path.of("cheems-install.log"),"processor "+i+" "+fields("cp"+i)[0]+"\n",
                StandardOpenOption.CREATE,StandardOpenOption.APPEND);
            processor(i);
            if (i==3 && version.startsWith("1.17.1-forge")) {
                int dest=Arrays.asList(args).indexOf("--jar-out");
                if (dest<0) throw new IOException("Missing Vignette output");
                orderVignetteClasses(libs.resolve(args[dest+1]));
            }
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
            if (plan.containsKey("bootstrap")) {
                Path entry=libs.resolve(plan.getProperty("bootstrap"));
                loader=ClassLoader.getSystemClassLoader();
                // JVM constructs the system loader with the original application loader.
                loader.getClass().getMethod("addBootstrap",URL.class).invoke(loader,entry.toUri().toURL());
                System.setProperty("java.class.path",System.getProperty("java.class.path")+File.pathSeparator+entry);
                Thread.currentThread().setContextClassLoader(loader);
            } else if (Boolean.parseBoolean(plan.getProperty("addClient"))) {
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
