package win.cheems.runtime;

import java.io.FileInputStream;
import java.io.IOException;

/** Keeps game arguments off the native JVM command line. Only the pipe descriptor crosses it. */
public final class EmbeddedMain {
    public static void main(String[] args) throws Throwable {
        if (args.length != 2 || !args[1].matches("[0-9]{1,10}"))
            throw new IOException("Invalid launch descriptor");
        String[] values;
        try (FileInputStream pipe = new FileInputStream("/proc/self/fd/" + args[1])) {
            values = JvmArguments.read(pipe);
        }
        if ("graphics".equals(args[0])) {
            win.cheems.diagnostics.GraphicsProbe.main(values);
        } else if ("minecraft".equals(args[0])) {
            Class.forName("net.minecraft.client.main.Main").getMethod("main", String[].class)
                .invoke(null, (Object) values);
        } else {
            throw new IOException("Unknown launch target");
        }
    }
}
