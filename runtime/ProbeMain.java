import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;

public final class ProbeMain {
    public static void main(String[] args) throws Exception {
        if (args.length != 1) throw new IllegalArgumentException("Expected result path");
        String result = "CHEEMS_JVM_OK\nJava " + System.getProperty("java.version")
                + "\n" + System.getProperty("os.arch");
        System.out.println("CHEEMS_PROBE_ENTERED");
        Files.write(Paths.get(args[0]), result.getBytes(StandardCharsets.UTF_8));
        System.out.println(result);
    }
}
