package win.cheems.independent;

import android.app.ActivityManager;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public final class CheemsActivity extends FlutterActivity {
    private static final int GAME_REQUEST = 21;
    private static final int DOCUMENT_REQUEST = 4821;
    private MethodChannel.Result document;
    private boolean multipleDocuments;
    private long gameStartedAt;
    private String gameVersion;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        worker.execute(() -> AppUpdate.cleanInstalled(this));
        if (state != null) {
            gameStartedAt = state.getLong("gameStartedAt");
            gameVersion = state.getString("gameVersion");
        }
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        state.putLong("gameStartedAt", gameStartedAt);
        state.putString("gameVersion", gameVersion);
        super.onSaveInstanceState(state);
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        if (request == DOCUMENT_REQUEST) {
            MethodChannel.Result pending = document;
            document = null;
            if (pending == null) return;
            boolean multiple = multipleDocuments;
            if (result != RESULT_OK || data == null) {
                pending.success(null);
                return;
            }
            var sources = new java.util.LinkedHashSet<android.net.Uri>();
            if (data.getData() != null) sources.add(data.getData());
            var clips = data.getClipData();
            if (clips != null) {
                if (clips.getItemCount() > 64) {
                    pending.error("document","每次最多选择 64 个文件",null);
                    return;
                }
                for (int i=0;i<clips.getItemCount();i++) {
                    var uri=clips.getItemAt(i).getUri();
                    if (uri!=null) sources.add(uri);
                }
            }
            if (sources.isEmpty() || sources.size() > (multiple ? 64 : 1)) {
                pending.error("document", multiple ? "请选择 1 至 64 个文件" : "请选择一个文件",null);
                return;
            }
            worker.execute(() -> {
                var copies = new java.util.ArrayList<File>();
                try {
                    long remaining=536870912L;
                    var root=getFilesDir().getCanonicalFile();
                    for (var uri:sources) {
                        File copy=DocumentImport.copy(getContentResolver(),uri,root,remaining);
                        copies.add(copy);
                        remaining-=copy.length();
                    }
                    var paths = new java.util.ArrayList<String>();
                    for (File file:copies) paths.add(file.getPath());
                    runOnUiThread(() -> {
                        if (isDestroyed() || isFinishing()) DocumentImport.discard(copies);
                        else pending.success(multiple ? paths : paths.get(0));
                    });
                } catch (Exception failure) {
                    DocumentImport.discard(copies);
                    String message = failure.getClass()==IOException.class ? failure.getMessage()
                            : "无法读取文件，请下载到手机本地后再试";
                    runOnUiThread(() -> {
                        if (!isDestroyed() && !isFinishing()) pending.error("document", message, null);
                    });
                }
            });
            return;
        }
        super.onActivityResult(request, result, data);
        if (request != GAME_REQUEST || result == RESULT_OK) return;
        long attempt = gameStartedAt;
        // The activity result can arrive just before Android records the process exit.
        String version = gameVersion;
        getWindow().getDecorView().postDelayed(() -> {
            if (isFinishing() || isDestroyed() || attempt != gameStartedAt) return;
            worker.execute(() -> {
                String reason = GameExitReport.describe(this, attempt, true);
                if (reason.isEmpty()) return;
                File instance = version == null ? null : new File(getFilesDir(), "instances/" + version);
                String stage = instance == null || reason.contains("Java 堆上限") ? "" :
                        GameExitReport.lastStage(instance, attempt);
                String hint = instance == null ? "" : GameExitReport.logHint(instance, attempt);
                String instanceInfo = version == null ? "" : "\n游戏实例 · " + version;
                String report = reason + stage + instanceInfo + hint;
                GameExitReport.remember(this, attempt, report);
                runOnUiThread(() -> {
                    if (!isFinishing() && !isDestroyed() && attempt == gameStartedAt) {
                        GameExitReport.show(this, report, null);
                    }
                });
            });
        }, 1500);
    }

    private final ExecutorService worker = Executors.newSingleThreadExecutor();

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        var messenger = engine.getDartExecutor().getBinaryMessenger();
        new MethodChannel(messenger, "win.cheems/game").setMethodCallHandler((call, result) -> {
            switch (call.method) {
                case "errorHistory":
                case "clearErrorHistory":
                    worker.execute(() -> {
                        try {
                            ErrorHistory history = new ErrorHistory(getNoBackupFilesDir());
                            if ("clearErrorHistory".equals(call.method)) history.clear();
                            var entries = history.read();
                            runOnUiThread(() -> result.success(entries));
                        } catch (IOException | RuntimeException failure) {
                            runOnUiThread(() -> result.error("history", "无法访问报错记录", null));
                        }
                    });
                    break;
                case "pickModDocuments":
                case "pickDocument":
                    if (document!=null) {
                        result.error("document","请先完成文件选择",null);
                        break;
                    }
                    document=result;
                    multipleDocuments="pickModDocuments".equals(call.method);
                    try {
                        startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT)
                                .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                                .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multipleDocuments)
                                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION), DOCUMENT_REQUEST);
                    } catch (RuntimeException unavailable) {
                        document=null;
                        result.error("document","系统文件选择器不可用",null);
                    }
                    break;
                case "unmeteredUpdate":
                    result.success(AppUpdate.unmetered(this));
                    break;
                case "updateFile":
                    result.success(AppUpdate.file(this).getAbsolutePath());
                    break;
                case "updateVersion":
                    try { result.success(AppUpdate.version(AppUpdate.current(this))); }
                    catch (Exception error) { result.error("version", "无法确认当前版本", null); }
                    break;
                case "verifyUpdate":
                case "installUpdate":
                    worker.execute(() -> {
                        try {
                            File apk = AppUpdate.check(this,call.argument("code"), call.argument("sha256"));
                            runOnUiThread(() -> {
                                try {
                                    if (isFinishing() || isDestroyed()) throw new IllegalStateException();
                                    if ("verifyUpdate".equals(call.method)) result.success("verified");
                                    else result.success(AppUpdate.open(this,apk));
                                } catch (Exception error) {
                                    result.error("installer","无法打开安卓安装程序，请检查系统安装权限。",null);
                                }
                            });
                        } catch (Exception error) {
                            result.error("integrity","安装包校验未通过，请重新检查更新。",null);
                        }
                    });
                    break;
                case "gameRunning": {
                    ActivityManager manager = getSystemService(ActivityManager.class);
                    var processes = manager == null ? null : manager.getRunningAppProcesses();
                    boolean running = processes == null;
                    if (processes != null) for (var process : processes) {
                        if ((getPackageName() + ":game").equals(process.processName)) running = true;
                    }
                    result.success(running);
                    break;
                }
                case "prepare":
                    Integer requestedMajor = call.argument("javaMajor");
                    if (requestedMajor == null || (requestedMajor != 21 && requestedMajor != 25)) {
                        worker.execute(() -> GameExitReport.rememberPreparation(this, "不支持所选 Java 版本"));
                        result.error("java_version", "当前支持 Java 21 和 25", null);
                        return;
                    }
                    worker.execute(() -> {
                        try {
                            BundledRuntime.install(this, requestedMajor);
                            runOnUiThread(() -> result.success(null));
                        } catch (IOException failure) {
                            GameExitReport.rememberPreparation(this, "运行组件准备失败");
                            runOnUiThread(() -> result.error("prepare_failed", "运行组件准备失败，请检查设备架构和可用空间", null));
                        }
                    });
                    break;
                case "launch":
                    worker.execute(() -> {
                        try {
                            Intent game = prepareGameLaunch(call);
                            runOnUiThread(() -> {
                                if (isFinishing() || isDestroyed()) {
                                    result.error("launch_cancelled", "启动请求已取消", null);
                                    return;
                                }
                                try {
                                    gameStartedAt = System.currentTimeMillis();
                                    gameVersion = game.getStringExtra("gameVersion");
                                    game.putExtra("gameAttempt", gameStartedAt);
                                    startActivityForResult(game, GAME_REQUEST);
                                    result.success(null);
                                } catch (RuntimeException failure) {
                                    worker.execute(() -> GameExitReport.rememberPreparation(this, "无法打开游戏进程"));
                                    result.error("launch_failed", "无法打开游戏进程", null);
                                }
                            });
                        } catch (Exception failure) {
                            // Never expose the request fields, raw exception or launch arguments.
                            String detail = failure instanceof LaunchFailure ? failure.getMessage()
                                    : failure instanceof IllegalArgumentException ? "游戏启动参数解析失败"
                                    : "启动准备失败（" + failure.getClass().getSimpleName() + "）";
                            GameExitReport.rememberPreparation(this, failure instanceof LaunchFailure
                                    ? detail : "启动准备失败");
                            runOnUiThread(() -> result.error("launch_failed", detail, null));
                        }
                    });
                    break;
                default: result.notImplemented();
            }
        });
        new MethodChannel(messenger, "win.cheems/mod-library").setMethodCallHandler((call, result) ->
            worker.execute(() -> {
                try {
                    Object response = ModLibrary.handle(getFilesDir(), call.method, call.arguments());
                    runOnUiThread(() -> result.success(response));
                } catch (Exception failure) {
                    runOnUiThread(() -> result.error("mod_library", failure.getMessage(), null));
                }
            }));
        new MethodChannel(messenger, "win.cheems/runtime_probe").setMethodCallHandler((call, result) -> {
            if (call.method.equals("status") || call.method.equals("runProbe")) {
                result.success(GameActivity.hasRuntime(GameActivity.runtimeFolder(getFilesDir()))
                        ? "Cheems Java 21 运行组件已就绪" : "Cheems Java 21 将在首次启动游戏时解包");
            } else result.notImplemented();
        });
    }

    private static final class LaunchFailure extends IOException {
        LaunchFailure(String message) { super(message); }
    }

    private Intent prepareGameLaunch(MethodCall call) throws IOException {
        List<String> jars = call.argument("classpath");
        List<String> arguments = LaunchArguments.resolve(call.argument("templates"),
                call.argument("fields"), call.argument("mode"));
        Number expires = call.argument("expires");
        File root = getFilesDir().getCanonicalFile();
        String version = call.argument("version");
        if (!ModLibrary.supportsGame(version)) throw new LaunchFailure("不支持此游戏版本");
        String loader = call.argument("loader");
        int entry = ModLibrary.entry(version, loader, call.argument("forgeRevision"));
        if (entry < 0) throw new LaunchFailure("不支持此版本与加载器组合");
        String instanceId = loader.isEmpty() ? version : version + "-" + loader;
        File instance = new File(root, "instances/" + instanceId).getCanonicalFile();
        if (!instance.getParentFile().equals(new File(root, "instances"))) throw new LaunchFailure("无法确认实例目录");
        if (!instance.getPath().equals(call.argument("instance"))) throw new LaunchFailure("启动实例路径不匹配");
        if (jars == null || jars.isEmpty()) throw new LaunchFailure("游戏依赖列表为空");
        if (expires == null || expires.longValue() <= System.currentTimeMillis()) throw new LaunchFailure("账号会话已过期");
        String profile = GameProfiles.profile(version);
        int major = profile.equals("java25") ? 25 : 21;
        if (!Integer.valueOf(major).equals(call.argument("javaMajor"))) throw new LaunchFailure("Java 版本不匹配");
        if (!GameActivity.hasRuntime(GameActivity.runtimeFolder(root, major))) throw new LaunchFailure("Java 运行组件未就绪");
        boolean early = switch (profile) {
            case "wrapper", "classic", "ruby", "historicalMain" -> true;
            default -> false;
        };
        int index = arguments.indexOf("--gameDir");
        if (early && index < 0) index = arguments.indexOf("--workDir");
        if (index < 0 || index + 1 >= arguments.size() || !instance.getPath().equals(arguments.get(index + 1))) {
            throw new LaunchFailure("启动参数中的游戏目录不匹配");
        }
        for (String jar : jars) {
            File file = new File(jar).getCanonicalFile();
            if (!file.isFile() || !file.getPath().startsWith(root.getPath() + "/")
                    || !file.getPath().endsWith(".jar") || jar.contains(":")) throw new LaunchFailure("依赖库文件或路径无效");
        }
        Files.createDirectories(instance.toPath());
        // A new loader-only instance must have the same directory layout as an
        // instance which had its last Mod removed. Never create placeholder JARs.
        if (entry > 0) ModLibrary.prepareInstanceMods(root, version, loader);
        if (ShaderPacks.hasBundledConflict(instance)) throw new LaunchFailure(ShaderPacks.BUNDLED_CONFLICT);
        String log = call.argument("logging");
        String option = "";
        if (log != null) {
            File file = new File(log).getCanonicalFile();
            if (!file.isFile() || !file.getPath().startsWith(root.getPath() + "/assets/log_configs/")) {
                throw new LaunchFailure("日志配置文件或路径无效");
            }
            option = "-Dlog4j.configurationFile=" + file.toURI().toASCIIString();
        }
        String cp = String.join(":", jars);
        if (early) {
            if ("trial".equals(call.argument("mode")) || (entry != 0 && !(profile.equals("historicalMain") && entry == 1 &&
                    (loader.equals("ornithe") || loader.equals("legacyfabric") && VerifiedLegacy.supports(version,loader)))))
                throw new LaunchFailure("远古版本不支持当前启动方式");
            arguments = new java.util.ArrayList<>(arguments);
            // Old clients predate the current account protocol. No credentials
            // or unsupported modern switches are sent to them.
            arguments.remove("--disableChat");
            int token = arguments.indexOf("--accessToken");
            if (token >= 0) arguments.set(token + 1, "0");
            if (profile.equals("classic") || profile.equals("ruby")) {
                arguments = new java.util.ArrayList<>(arguments.subList(0, 2));
            }
        }
        if (early || profile.equals("lwjgl2")) {
            File shim = new File(GameActivity.runtimeFolder(root), "lwjglx.jar");
            if (!shim.isFile()) throw new LaunchFailure("旧版窗口适配组件未就绪");
            cp = shim.getAbsolutePath() + ":" + cp;
        }
        if (entry==159 || entry==160) {
            arguments = new java.util.ArrayList<>(arguments);
            arguments.add("--tweakClass");
            arguments.add(entry==159 ? ModLibrary.forgeTweaker(version)
                                     : "com.mumfrey.liteloader.launch.LiteLoaderTweaker");
            if (entry==159) {
                arguments.add("--tweakClass");
                arguments.add("1.12.2".equals(version) ? "win.cheems.bootstrap.ForgeRegistryTweaker"
                        : "win.cheems.bootstrap.EarlyRegistryTweaker");
                File config=new File(instance,"config");
                if (!config.equals(config.getCanonicalFile())) throw new LaunchFailure("实例配置路径无效");
                Files.createDirectories(config.toPath());
                File splash=new File(config,"splash.properties");
                if (splash.createNewFile()) Files.write(splash.toPath(), "enabled=false\n".getBytes(java.nio.charset.StandardCharsets.UTF_8));
            }
        } else if (entry >= 3) cp = new File(GameActivity.runtimeFolder(root), "cheems-bootstrap.jar").getAbsolutePath() + ":" + cp;
        List<String> optional = call.argument("optimizationFiles");
        if (optional != null && !optional.isEmpty() && optional.size()<=2 &&
                instanceId.equals("1.21.1-fabric") && major==21 && !arguments.contains("--fabric.addMods")) {
            File[] existing = new File(instance,"mods").listFiles();
            boolean eligible = existing!=null && existing.length==0;
            for (String path : optional) {
                File file = new File(path);
                eligible &= file.isFile() && file.equals(file.getCanonicalFile()) && !path.contains(":")
                        && path.startsWith(new File(root,"mod-cache/library").getAbsolutePath()+"/")
                        && path.endsWith(".jar");
            }
            if (eligible) {
                arguments = new java.util.ArrayList<>(arguments);
                arguments.add("--fabric.addMods");
                arguments.add(String.join(File.pathSeparator, optional));
            }
        }
        var plan = new GameHandoff.Plan(cp, arguments.toArray(new String[0]), option);
        long remaining = expires.longValue() - System.currentTimeMillis();
        Bundle extras = new Bundle();
        extras.putBinder(GameActivity.HANDOFF, new GameHandoff(plan, SystemClock.elapsedRealtime() + remaining));
        String layout = call.argument("controls");
        if (layout == null || layout.length() > 65536) throw new LaunchFailure("按键布局过大或不可用");
        if (Boolean.TRUE.equals(call.argument("touchSprint"))) {
            try {
                TouchOptions.initialize(instance, version);
            } catch (IOException failure) {
                android.util.Log.w("CheemsTouch", "Cannot set initial movement options", failure);
            }
        }
        extras.putString("controlLayout", layout);
        // Only pass an ID to the separate game process, never file paths or pixels.
        extras.putString("scenery", call.argument("scenery"));
        extras.putString("workingDirectory", instance.getPath());
        extras.putString("gameVersion", instanceId);
        extras.putBoolean("legacyListSwipes", "1.12.2".equals(version));
        // Negative values are reserved for allowlisted historical entry points.
        extras.putInt("loader", switch (profile) {
            case "wrapper" -> -1;
            case "classic" -> -2;
            case "ruby" -> -3;
            case "historicalMain" -> entry == 1 ? 1 : -4;
            default -> entry;
        });
        BackendPlan backend = new BackendPlan(instance, version, loader, major,
                early || profile.equals("fixed") || profile.equals("lwjgl2"),
                Boolean.TRUE.equals(call.argument("compatibilityGraphics")),
                android.os.Build.VERSION.SDK_INT >= 29 &&
                    getPackageManager().hasSystemFeature("android.hardware.vulkan.version",0x00401000));
        extras.putBoolean("touchController", backend.has("touchcontroller"));
        extras.putBoolean("mesa", backend.mesa());
        extras.putBoolean("fixedFunction", backend.fixedFunction());
        extras.putInt("javaMajor", major);
        extras.putBoolean("modernGraphics", major == 25 || profile.equals("modern") || version.matches("1[.]21[.]([5-9]|1[01])"));
        boolean compatibility = Boolean.TRUE.equals(call.argument("compatibilityGraphics"));
        extras.putBoolean("compatibilityGraphics", compatibility);
        ActivityManager.MemoryInfo memory = new ActivityManager.MemoryInfo();
        ActivityManager manager = getSystemService(ActivityManager.class);
        if (manager != null) manager.getMemoryInfo(memory);
        extras.putInt("heapMiB", GameMemory.heapMiB(
                memory.totalMem, memory.availMem, memory.threshold, compatibility));
        return new Intent(this, GameActivity.class).putExtras(extras);
    }

    @Override protected void onDestroy() {
        worker.shutdown();
        super.onDestroy();
    }
}
