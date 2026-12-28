package win.cheems.bootstrap;

import java.nio.file.Path;
import java.util.List;
import java.util.jar.JarFile;

/** Use an empty scratch folder containing only the publisher's verified installer.jar. */
public final class ShaderPatchProbe {
    public static void main(String[] args) throws Exception {
        var urls=StandaloneShaders.prepare(Path.of(args[0]),List.of(Path.of(args[1])));
        try (var patched=new JarFile(Path.of(urls[urls.length-1].toURI()).toFile());
             var wrapper=new JarFile(Path.of(urls[0].toURI()).toFile())) {
            if (patched.getEntry("optifine/OptiFineTweaker.class")==null ||
                wrapper.getEntry("net/minecraft/launchwrapper/Launch.class")==null ||
                patched.getEntry("net/optifine/shaders/Shaders.class")==null) throw new AssertionError();
            System.out.println("PASS standalone patch, tweaker, shaders and LaunchWrapper");
        }
    }
}
