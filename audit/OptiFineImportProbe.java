package win.cheems.independent;

import java.nio.file.*;
import java.util.*;

/** Scratch-only desktop probe of Android's file handling. Never load mod classes. */
public final class OptiFineImportProbe {
    static void check(boolean passed) {
        if (!passed) throw new AssertionError();
    }

    public static void main(String[] args) throws Exception {
        String game = args[0];
        Path root = Path.of(args[1]).toRealPath();
        Path cache = root.resolve("mod-cache");
        String name=args[2];
        Path input=cache.resolve(name);
        var request=Map.of("game",game,"loader","forge","files",List.of(input.toString()),"optifine",name);
        Path folder=Files.createDirectories(root.resolve("instances/"+game+"-forge/mods"));
        check(ModLibrary.handle(root.toFile(),"import",request).equals(1));
        check(ModLibrary.handle(root.toFile(),"import",request).equals(0));
        check(Files.mismatch(input,folder.resolve(name))==-1);
        var state=(Map<?,?>)ShaderPacks.handle(folder.getParent().toFile(),"forge","shaders",null);
        check("OptiFine".equals(state.get("engine")) && Boolean.TRUE.equals(state.get("provider")));
        System.out.println(game+" "+name+" PASS");
    }
}
