package win.cheems.bootstrap;

import java.nio.file.Path;

public final class ResolverTest {
    public static void main(String[] args) throws Exception {
        Path dir=Path.of(args[0]), input=Path.of(args[1]);
        System.out.println(AndroidEntry.resolve(dir,input,"1.21.1",args[2]));
        try {
            AndroidEntry.resolve(dir,input,"1.21.1","wrong.Target");
            throw new AssertionError("Incorrect main class accepted");
        } catch (IllegalStateException mismatch) {
            if (!mismatch.getMessage().contains("disagrees")) throw mismatch;
            System.out.println("Rejected incorrect main class");
        }
    }
}
