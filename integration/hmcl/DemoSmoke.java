package win.cheems.core;

import javafx.application.Platform;
import org.jackhuang.hmcl.game.GameInstanceID;
import org.jackhuang.hmcl.java.JavaRuntime;
import java.nio.file.Path;

/** Run the official demo only in a disposable test repository. */
public final class DemoSmoke {
    public static void main(String[] args) throws Exception {
        Platform.startup(()->{});
        try {
            var repo=new CheemsCore(Path.of(args[0]).toRealPath());
            var process=repo.launchDemo(new GameInstanceID(args[1]),JavaRuntime.getDefault());
            try {
                if (!process.getCommands().contains("--demo")) throw new AssertionError("Demo flag missing");
                if (process.getProcess().waitFor(240,java.util.concurrent.TimeUnit.SECONDS))
                    throw new IllegalStateException("Game exited early: "+process.getExitCode());
                var log=repo.getInstance(new GameInstanceID(args[1])).getRunDirectory().resolve("logs/latest.log");
                String report=java.nio.file.Files.readString(log);
                if (!report.contains("Sound engine started") || !report.contains("Created:"))
                    throw new IllegalStateException("No engine startup evidence");
                if (args[1].endsWith("-fabric") && !(report.contains("miniature-shader-2.19.zip")
                        && report.contains("Sodium") && report.contains("Iris")))
                    throw new IllegalStateException("Missing shader or mod evidence");
                System.out.println("Engine markers observed. Review visuals before accepting rendering.");
            } finally {
                process.stop();
            }
        } finally {
            Platform.exit();
        }
    }
}
