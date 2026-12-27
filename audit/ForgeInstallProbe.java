import java.nio.file.*;
import java.util.*;
import win.cheems.bootstrap.ForgeClient;

/** Test the shipped client processor path without invoking the game or authenticating. */
public final class ForgeInstallProbe {
    public static void main(String[] args) throws Exception {
        var type = ForgeClient.class;
        var field = type.getDeclaredField("plan");
        field.setAccessible(true);
        Properties plan = (Properties)field.get(null);
        try(var stream = type.getResourceAsStream("/"+System.getProperty("cheems.forge")+".properties")) {
            plan.load(stream);
        }
        var install = type.getDeclaredMethod("install");
        install.setAccessible(true);
        install.invoke(null);
        var trace = Path.of("cheems-install.log");
        var previous = Files.readString(trace);
        if (previous.isBlank()) throw new AssertionError("Use a fresh test directory");
        install.invoke(null);
        if (!previous.equals(Files.readString(trace))) throw new AssertionError("Cache missed");
        System.out.println("PASS processors and cache reuse " + System.getProperty("cheems.forge"));
    }
}
