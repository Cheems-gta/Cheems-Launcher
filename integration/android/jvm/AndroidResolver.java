package win.cheems.core;

import com.google.gson.JsonParser;
import org.jackhuang.hmcl.game.*;
import java.nio.file.Files;
import java.nio.file.Path;
import org.jackhuang.hmcl.util.versioning.GameVersionNumber;

/** Runs inside the bundled OpenJDK, with the full pinned HMCLCore runtime. */
public final class AndroidResolver {
    // The Android host supplies one complete version, so no JavaFX-dependent
    // publication of a desktop repository is needed in the game process.
    private static final class SnapshotRepository extends DefaultGameRepository {
        SnapshotRepository(Path path) { super(path); }
        @Override protected DefaultGameRepositoryLayout createLayout(Path root) {
            return new DefaultGameRepositoryLayout(root);
        }
        @Override protected DefaultGameInstance createInstance(DefaultGameRepositorySnapshot snapshot,
                GameInstanceID id, GameInstanceManifest manifest, Path file) {
            return new Instance(snapshot,id,manifest,file);
        }
    }
    private static final class Instance extends DefaultGameInstance {
        /// Read a persisted manifest.
        Instance(DefaultGameRepositorySnapshot snapshot, GameInstanceID id,
                 GameInstanceManifest manifest, Path file) {
            super(snapshot,id,manifest,file);
        }
        /// Retain HMCL's session state when the repository publishes a new snapshot.
        Instance(DefaultGameRepositorySnapshot snapshot, GameInstanceManifest manifest, Instance old) {
            super(snapshot,old.id,manifest,old);
        }
        /// Rebind to the published snapshot.
        @Override protected Instance withNewSnapshot(DefaultGameRepositorySnapshot snapshot) {
            return new Instance(snapshot,manifest,this);
        }
        /// Rebind to the updated manifest.
        @Override protected Instance withManifest(DefaultGameRepositorySnapshot snapshot, GameInstanceManifest next) {
            return new Instance(snapshot,next,this);
        }
        /// Never share the global run directory.
        @Override public Path getRunDirectory() { return getInstanceRoot(); }
    }

    public static String resolve(String file, String game) throws Exception {
        return plan(file,game,null,false)[0];
    }

    public static String[] plan(String file, String game, java.util.Map<String,String> bindings,
                                  boolean sized) throws Exception {
        var json = JsonParser.parseString(Files.readString(Path.of(file))).getAsJsonObject();
        var manifest = GameInstanceManifest.fromJson(json, true);
        var repository = new SnapshotRepository(Path.of(file).getParent());
        var normalized = LaunchManifestNormalizer.repairForLaunch(new DefaultGameRepositorySnapshot(repository,repository.getLayout()).resolve(manifest));
        var components = GameComponentAnalyzer.analyze(normalized, GameVersionNumber.asGameVersion(game));
        if (normalized.javaVersion()!=null && normalized.javaVersion().majorVersion()>Runtime.version().feature())
            throw new IllegalStateException("Incompatible Java runtime");
        if (normalized.libraries().isEmpty() || normalized.mainClass()==null || normalized.mainClass().isBlank())
            throw new IllegalStateException("Incomplete resolved manifest");
        int count=0;
        for (var ignored:components) count++;
        System.out.println("CheemsHMCL resolved upstream=62858009 java="+Runtime.version().feature()
                +" libraries="+normalized.libraries().size()+" components="+count);
        if (bindings == null) return new String[]{normalized.mainClass()};
        // HMCL evaluates launcher rules and selects the actual game arguments.
        // Android keeps only platform JVM flags and session policy switches.
        if (normalized.arguments() == null || normalized.arguments().game() == null)
            throw new IllegalStateException("No upstream game arguments");
        // Use HMCL's effective asset index after manifest normalization.
        // The Android side only supplies the physical assets directory.
        var index = normalized.getAssetIndex();
        if (index == null || index.getId() == null || index.getId().isBlank())
            throw new IllegalStateException("No asset index in resolved game");
        var effective = new java.util.HashMap<>(bindings);
        effective.put("${assets_index_name}", index.getId());
        var args = Arguments.parseArguments(normalized.arguments().game(), effective,
                java.util.Map.of("has_custom_resolution",sized, "is_demo_user",false));
        var plan = new java.util.ArrayList<String>();
        plan.add(normalized.mainClass());
        plan.addAll(args);
        return plan.toArray(String[]::new);
    }
}
