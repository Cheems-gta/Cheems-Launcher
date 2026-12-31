// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-HMCL
package win.cheems.core;

import org.jackhuang.hmcl.auth.AuthInfo;
import org.jackhuang.hmcl.auth.OAuth;
import org.jackhuang.hmcl.auth.microsoft.MicrosoftService;
import org.jackhuang.hmcl.auth.microsoft.MicrosoftSession;
import org.jackhuang.hmcl.auth.offline.OfflineAccount;
import org.jackhuang.hmcl.download.*;
import org.jackhuang.hmcl.game.*;
import org.jackhuang.hmcl.java.JavaRuntime;
import org.jackhuang.hmcl.launch.DefaultLauncher;
import org.jackhuang.hmcl.util.platform.ManagedProcess;
import org.jackhuang.hmcl.util.CacheRepository;
import org.jetbrains.annotations.NotNullByDefault;
import org.jetbrains.annotations.Nullable;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

/// Standalone OpenJDK backend. Android ART must not load these desktop classes.
@NotNullByDefault
public final class CheemsCore extends DefaultGameRepository {
    /// HMCL fetch tasks capture a process-wide cache. Use a dedicated JVM per root.
    private static @Nullable DefaultCacheRepository processCache;

    /// Initialize once before any downloader captures the upstream singleton.
    private static synchronized DefaultCacheRepository cacheFor(Path root) throws IOException {
        if (processCache == null) {
            processCache = new DefaultCacheRepository(root);
            CacheRepository.setInstance(processCache);
        } else if (!root.equals(processCache.getCommonDirectory()) || CacheRepository.getInstance() != processCache) {
            throw new IOException("Use a separate backend process for a different game repository");
        }
        return processCache;
    }

    /// One dependency manager per repository view.
    private final DefaultDependencyManager manager;

    /// Open an isolated repository without borrowing the active Android instance.
    public CheemsCore(Path root) throws IOException {
        super(Files.createDirectories(root).toRealPath());
        var cache = cacheFor(getBaseDirectory());
        manager = new DefaultDependencyManager(this, new DownloadProvider(), cache);
        refresh();
    }

    /// Use upstream file layout and library addressing.
    @Override protected DefaultGameRepositoryLayout createLayout(Path root) {
        return new DefaultGameRepositoryLayout(root);
    }

    /// Construct snapshot members using upstream manifest resolution.
    @Override protected DefaultGameInstance createInstance(DefaultGameRepositorySnapshot snapshot,
            GameInstanceID id, GameInstanceManifest manifest, @Nullable Path file) {
        return new Instance(snapshot,id,manifest,file);
    }

    /// Keep game data, saves and mods inside the selected instance.
    @NotNullByDefault
    private static final class Instance extends DefaultGameInstance {
        /// Read a persisted manifest.
        Instance(DefaultGameRepositorySnapshot snapshot, GameInstanceID id,
                 GameInstanceManifest manifest, @Nullable Path file) {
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

    /// Create a new instance with an optional explicit loader revision. Fail before replacing any existing entry.
    public synchronized void install(GameInstanceID id, String game, @Nullable GameComponentType loader,
                                     @Nullable String revision) throws Exception {
        if (game.isBlank() || (loader==null)!=(revision==null) || revision!=null && revision.isBlank()
                || loader==GameComponentType.GAME) throw new IllegalArgumentException("Invalid component selection");
        if (hasInstance(id) || Files.exists(getLayout().getInstanceRoot(id), java.nio.file.LinkOption.NOFOLLOW_LINKS))
            throw new IOException("Instance already exists");
        try (var builder=manager.newGameBuilder(id)) {
            builder.enableIsolation().component(GameComponentType.GAME,game);
            if (loader!=null) builder.component(loader,revision);
            builder.buildAsync().run();
        }
    }

    /// Reuse the owner's OAuth callback and let HMCL verify the Microsoft/Xbox/Minecraft response.
    public static MicrosoftSession signIn(OAuth.Callback callback, OAuth.GrantFlow flow) throws Exception {
        return new MicrosoftService(callback).authenticate(flow);
    }

    /// Consume a validated account without serializing tokens to a launch script.
    public ManagedProcess launch(GameInstanceID id, MicrosoftSession session, JavaRuntime java) throws Exception {
        if (!session.hasProfileName() || session.notAfter() <= System.currentTimeMillis())
            throw new IllegalStateException("Expired or incomplete session");
        return start(id,session.toAuthInfo(),java,false,false);
    }

    /// The caller supplies a previously selected local account.
    public ManagedProcess launchOffline(GameInstanceID id, OfflineAccount account, JavaRuntime java) throws Exception {
        return start(id,account.playOffline(),java,true,false);
    }

    /// The isolated lab exercises the official, time-limited demo with no access to user accounts.
    ManagedProcess launchDemo(GameInstanceID id, JavaRuntime java) throws Exception {
        return start(id,new AuthInfo("CoreLab",new java.util.UUID(0,1),"0",AuthInfo.USER_TYPE_LEGACY,"{}"),
                java,true,true);
    }

    /// Apply upstream dependency checks and command construction to the same snapshot.
    private synchronized ManagedProcess start(GameInstanceID id, AuthInfo auth, JavaRuntime java, boolean offline, boolean demo)
            throws Exception {
        var game=getInstance(id);
        var manifest=LaunchManifestNormalizer.repairForLaunch(game.getResolvedManifest());
        if (!offline || demo) manager.checkGameCompletionAsync(game,manifest,true).run();
        var options=new LaunchOptions.Builder().setInstanceId(id).setGameDir(game.getRunDirectory())
                .setProfileName("Cheems").setJava(java).setJavaExecutable(java.getBinary());
        if (demo) {
            options.setMaxMemory(1536).setWidth(960).setHeight(540);
            options.getGameArguments().add("--demo");
        }
        if (offline) options.getGameArguments().add("--disableMultiplayer");
        return new DefaultLauncher(game,manifest,auth,options.create(),null,false).launch();
    }
}
