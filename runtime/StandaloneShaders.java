package win.cheems.bootstrap;

import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.util.*;
import java.util.jar.JarFile;
import java.util.regex.Pattern;

/** Run the publisher's patcher on a local, verified client. Keep vanilla and modded instances untouched. */
public final class StandaloneShaders {
    static URL[] prepare(Path folder, List<Path> classpath) throws Exception {
        Path client = classpath.get(classpath.size() - 1);
        Path installer = folder.resolve("installer.jar");
        Path patched = Files.createTempFile(folder,"patched-",".jar");
        patched.toFile().deleteOnExit();
        try (URLClassLoader tool = new URLClassLoader(new URL[]{installer.toUri().toURL()}, ClassLoader.getPlatformClassLoader())) {
            tool.loadClass("optifine.Patcher").getMethod("process", File.class,File.class,File.class)
                .invoke(null,client.toFile(),installer.toFile(),patched.toFile());
        }
        List<URL> urls = new ArrayList<>();
        try (JarFile file = new JarFile(installer.toFile())) {
            var embedded = file.stream().filter(e->e.getName().matches("launchwrapper-of-[0-9.]+[.]jar")).findFirst();
            if (embedded.isPresent()) {
                Path wrapper = Files.createTempFile(folder,"wrapper-",".jar");
                wrapper.toFile().deleteOnExit();
                try (var input=file.getInputStream(embedded.get())) {
                    Files.copy(input, wrapper, StandardCopyOption.REPLACE_EXISTING);
                }
                urls.add(wrapper.toUri().toURL());
            }
        }
        for (Path p : classpath) urls.add(p.toUri().toURL());
        urls.add(patched.toUri().toURL());
        return urls.toArray(new URL[0]);
    }

    public static void main(String[] args) throws Exception {
        Path folder=Path.of("cheems-shaders").toRealPath();
        if (!folder.getParent().equals(Path.of("").toRealPath())) throw new IOException("Invalid shader instance");
        // Android can kill the JVM before exit handlers get to remove temporary files.
        try (var entries=Files.list(folder)) {
            for (Path p: entries.filter(f->f.getFileName().toString().matches("(patched|wrapper)-[0-9]+[.]jar")).toList())
                Files.deleteIfExists(p);
        }
        var classpath=Arrays.stream(System.getProperty("java.class.path").split(Pattern.quote(File.pathSeparator)))
            .map(Path::of).toList();
        URLClassLoader loader=new URLClassLoader(prepare(folder,classpath),ClassLoader.getPlatformClassLoader());
        Thread.currentThread().setContextClassLoader(loader);
        String[] options=Arrays.copyOf(args,args.length+2);
        options[args.length]="--tweakClass";
        options[args.length+1]="optifine.OptiFineTweaker";
        loader.loadClass("net.minecraft.launchwrapper.Launch").getMethod("main",String[].class).invoke(null,(Object)options);
    }
}
