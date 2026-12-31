package win.cheems.core;

import javafx.application.Platform;
import org.jackhuang.hmcl.game.GameComponentType;
import org.jackhuang.hmcl.game.GameInstanceID;

import java.nio.file.Files;
import java.nio.file.Path;

/** Integration check for the packaged JAR and its runtime classpath outside Gradle. */
public final class InstallSmoke {
    public static void main(String[] args) throws Exception {
        if (args.length != 2 || !(args[1].equals("vanilla") || args[1].equals("fabric")))
            throw new IllegalArgumentException("new-directory vanilla|fabric");
        var root=Files.createDirectory(Path.of(args[0]));
        var id=new GameInstanceID("1.21.1-"+args[1]);
        Platform.startup(()->{});
        try {
            var repo=new CheemsCore(root);
            boolean fabric=args[1].equals("fabric");
            repo.install(id,"1.21.1",fabric ? GameComponentType.FABRIC : null,fabric ? "0.16.14" : null);
            var reloaded=new CheemsCore(root);
            var launch=reloaded.getInstance(id).getResolvedManifest();
            String main=launch.mainClass();
            if (fabric ? !main.endsWith(".KnotClient") : !main.equals("net.minecraft.client.main.Main"))
                throw new IllegalStateException("Unexpected launch entry: "+main);
            System.out.println("Verified persisted launch entry "+main);
        } finally {
            Platform.exit();
        }
    }
}
