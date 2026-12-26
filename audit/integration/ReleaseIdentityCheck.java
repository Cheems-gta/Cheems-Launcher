package win.cheems.independent;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

/** Offline check of actual release archives, without executing third-party code. */
public final class ReleaseIdentityCheck {
    public static void main(String[] args) throws Exception {
        Path source = Path.of(args[0]);
        Path temporary = Files.createTempDirectory("cheems-identity");
        for (String loader : List.of("fabric", "forge", "neoforge")) {
            String game = loader.equals("forge") ? "1.20.1" : "1.21.1";
            Path directory = temporary.resolve(loader);
            Path mods = Files.createDirectories(directory.resolve("mods"));
            Path file = Files.copy(source.resolve("TouchController-0.3.2+"+loader+".jar"), mods.resolve("unknown.jar"));
            if (!new BackendPlan(directory.toFile(),game,loader,21,false,false,true).has("touchcontroller"))
                throw new AssertionError(loader+" missing");
            Files.move(file,mods.resolve("unknown.jar.disabled"));
            if (new BackendPlan(directory.toFile(),game,loader,21,false,false,true).has("touchcontroller"))
                throw new AssertionError(loader+" disabled");
            System.out.println("PASS " + loader + " enabled and disabled TouchController detection");
        }
        Path cache = Files.createDirectories(temporary.resolve("mod-cache"));
        var files = List.of(Files.copy(source.resolve("embeddium.jar"),cache.resolve("embeddium.jar")).toString(),
                            Files.copy(source.resolve("neoculus.jar"),cache.resolve("neoculus.jar")).toString());
        var params = Map.of("game","1.21.1","loader","neoforge","files",files);
        var imported = ModLibrary.handle(temporary.toFile(),"import",params);
        var state = (Map<?,?>)ModLibrary.handle(temporary.toFile(),"shaders",params);
        if (!"2".equals(String.valueOf(imported)) || !"NeOculus".equals(state.get("engine")))
            throw new AssertionError("unexpected engine state");
        System.out.println("PASS NeOculus and Embeddium import and engine identification");
    }
}
