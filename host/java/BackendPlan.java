package win.cheems.independent;

import java.io.File;
import java.nio.file.Files;
import java.util.HashSet;
import java.util.Set;

/** One read-only inventory of this instance, never infer a capability from a disabled jar. */
final class BackendPlan {
    private final Set<String> active = new HashSet<>();
    private final boolean fixed, zink;

    BackendPlan(File instance, String game, String loader, int javaMajor, boolean fixed,
                boolean compatibility, boolean vulkan11) {
        this.fixed = fixed;
        File mods = new File(instance,"mods");
        File[] files = loader.isEmpty() || Files.isSymbolicLink(mods.toPath()) ? null :
                mods.listFiles(f -> f.isFile() && !Files.isSymbolicLink(f.toPath()) && f.getName().endsWith(".jar"));
        if (files != null) for (File file : files) {
            active.addAll(ModIdentityCheck.identities(file, loader, game));
            // Unmodified OptiFine jars can omit loader descriptors.
            if (file.getName().matches("(?i)optifine[-_].+[.]jar")) active.add("optifine");
        }
        boolean modern = javaMajor == 25 && game.startsWith("26.") && !game.startsWith("26.1");
        boolean needsVulkan = modern || game.matches("1[.]21[.]([6-9]|1[01])");
        for (String id : new String[]{"iris","oculus","neoculus","sodium","embeddium","rubidium","optifine"})
            needsVulkan |= has(id);
        zink = !fixed && !compatibility && vulkan11 && needsVulkan;
    }

    boolean has(String mod) { return active.contains(mod); }
    boolean mesa() { return zink; }
    boolean fixedFunction() { return fixed; }
}
