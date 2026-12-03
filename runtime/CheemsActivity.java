package net.kdt.pojavlaunch;

import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import net.kdt.pojavlaunch.multirt.MultiRTUtils;
import net.kdt.pojavlaunch.prefs.LauncherPreferences;
import net.kdt.pojavlaunch.tasks.AsyncAssetManager;

public final class CheemsActivity extends FlutterActivity {
    private static boolean componentsRequested;
    private boolean probeStarted;
    private static final java.util.Set<Integer> modernRequested = new java.util.HashSet<>();
    private static final java.util.concurrent.ConcurrentHashMap<Integer, String> modernErrors = new java.util.concurrent.ConcurrentHashMap<>();
    private int probeMajor = 8;
    private boolean graphicsProbe;
    private final Handler probeHandler = new Handler(Looper.getMainLooper());

    // Only the unpublished debug experiment accepts this fixed smoke-test trigger.
    // No paths, credentials, commands or game/account arguments come from the intent.
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        // Let landscape occupy the cutout area; Flutter SafeArea protects controls.
        if (android.os.Build.VERSION.SDK_INT >= 28) {
            android.view.WindowManager.LayoutParams params = getWindow().getAttributes();
            params.layoutInDisplayCutoutMode = android.os.Build.VERSION.SDK_INT >= 30
                ? android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                : android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(params);
        }
        getWindow().setBackgroundDrawable(new android.graphics.drawable.ColorDrawable(0xfff5f9f7));
        if (!getIntent().getBooleanExtra("cheems.ci.probe", false)) {
            probeHandler.post(new Runnable() {
                final int[] majors = {8, 17, 21};
                int index;
                final long deadline = SystemClock.uptimeMillis() + 600000;
                public void run() {
                    if (isFinishing() || isDestroyed() || SystemClock.uptimeMillis() >= deadline) return;
                    try {
                        if (prepareComponents(majors[index]) == null) index++;
                        if (index < majors.length) probeHandler.postDelayed(this, 1000);
                    } catch (Exception e) { Log.e("CheemsGame", "Runtime preparation failed", e); }
                }
            });
        }
        if (BuildConfig.DEBUG && getIntent().getBooleanExtra("cheems.ci.probe", false)) {
            graphicsProbe = getIntent().getBooleanExtra("cheems.ci.graphics", false);
            probeMajor = graphicsProbe ? 21 : getIntent().getIntExtra("cheems.ci.major", 8);
            if (probeMajor != 8 && probeMajor != 17 && probeMajor != 21) {
                Log.e("CheemsProbe", "Unsupported fixed probe version");
                return;
            }
            final long deadline = SystemClock.uptimeMillis() + 600000;
            probeHandler.postDelayed(new Runnable() {
                @Override public void run() {
                    if (isFinishing() || isDestroyed() || probeStarted) return;
                    try {
                        String status = runProbe();
                        Log.i("CheemsProbe", status);
                        if (probeStarted) return;
                    } catch (Exception e) {
                        Log.e("CheemsProbe", "Fixed Java probe preparation failed", e);
                        return;
                    }
                    if (SystemClock.uptimeMillis() < deadline) probeHandler.postDelayed(this, 3000);
                    else Log.e("CheemsProbe", "Timed out preparing fixed Java probe");
                }
            }, 1000);
        }
    }

    @Override public void onDestroy() {
        probeHandler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "win.cheems/game")
            .setMethodCallHandler((call, result) -> {
                try {
                    if ("prepare".equals(call.method)) {
                        Integer major = call.argument("javaMajor");
                        result.success(prepareComponents(major == null ? 21 : major));
                    } else if ("launch".equals(call.method)) {
                        java.util.List<String> args = call.argument("arguments");
                        java.util.List<String> paths = call.argument("classpath");
                        Number expiry = call.argument("expires");
                        if (args == null || paths == null || expiry == null || expiry.longValue() <= System.currentTimeMillis())
                            throw new IllegalStateException("Missing game session");
                        Intent game = new Intent(this, CheemsGraphicsActivity.class);
                        Bundle extras = new Bundle();
                        Integer major = call.argument("javaMajor");
                        extras.putInt("javaMajor", major == null ? 21 : major);
                        extras.putBinder("session", new GameArgumentBinder(args, expiry.longValue()));
                        extras.putStringArrayList("libraries", new java.util.ArrayList<>(paths));
                        extras.putString("instance", call.<String>argument("instance"));
                        extras.putString("logging", call.<String>argument("logging"));
                        String layout = call.argument("controls");
                        CheemsTouchControls.validateLayout(layout);
                        extras.putString("controls", layout);
                        game.putExtras(extras);
                        startActivity(game);
                        result.success(null);
                    } else result.notImplemented();
                } catch (Exception failure) { result.error("GAME_LAUNCH", "游戏运行层未就绪", null); }
            });
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "win.cheems/runtime_probe")
            .setMethodCallHandler((call, result) -> {
                try {
                    if ("status".equals(call.method)) {
                        File marker = new File(getCacheDir(), "cheems-jvm-result.txt");
                        if (marker.isFile() && marker.length() <= 4096) {
                            String text = new String(Files.readAllBytes(marker.toPath()), StandardCharsets.UTF_8);
                            result.success(text.startsWith("CHEEMS_JVM_OK\n") ? text : "测试结果格式异常");
                        } else {
                            result.success("尚无真实 Java 执行结果");
                        }
                    } else if ("runProbe".equals(call.method)) {
                        result.success(runProbe());
                    } else {
                        result.notImplemented();
                    }
                } catch (Exception e) {
                    result.error("RUNTIME_PROBE", e.getClass().getSimpleName() + ": " + e.getMessage(), null);
                }
            });
    }

    // Install only the bundled, hash-verified archive selected for the process ABI.
    // The completion marker is published after extraction and postPrepare.
    private String prepareModernJava(final int major) throws Exception {
        if (major != 17 && major != 21) throw new IllegalArgumentException("Unsupported runtime");
        if (modernErrors.containsKey(major)) throw new IllegalStateException(modernErrors.get(major));
        if (!android.os.Process.is64Bit()) throw new IllegalStateException("Modern Java preview requires a 64-bit process");
        String abi = android.os.Build.SUPPORTED_64_BIT_ABIS[0];
        if (!"arm64-v8a".equals(abi) && !"x86_64".equals(abi))
            throw new IllegalStateException("Unsupported modern Java ABI");
        final String asset = "cheems-jre" + major + "/" + abi + ".tar.xz";
        final String version;
        try (InputStream input = getAssets().open("cheems-jre" + major + "/" + abi + ".sha256")) {
            version = Tools.read(input).trim();
        }
        if (!version.matches("[0-9a-f]{64}")) throw new IllegalStateException("Invalid modern Java archive digest");
        final String name = "Cheems" + major;
        if (version.equals(MultiRTUtils.readInternalRuntimeVersion(name))
                && MultiRTUtils.forceReread(name).javaVersion == major) return null;
        if (modernRequested.add(major)) {
            new Thread(() -> {
                try (InputStream input = getAssets().open(asset)) {
                    MultiRTUtils.installRuntimeNamed(Tools.NATIVE_LIB_DIR, input, name);
                    MultiRTUtils.forceReread(name);
                    MultiRTUtils.postPrepare(name);
                    if (MultiRTUtils.forceReread(name).javaVersion != major)
                        throw new IllegalStateException("Bundled runtime has wrong Java major");
                    File home = MultiRTUtils.getRuntimeHome(name);
                    Files.write(new File(home, "pojav_version").toPath(), version.getBytes(StandardCharsets.UTF_8));
                    Log.i("CheemsProbe", "Java " + major + " archive installed: " + abi);
                } catch (Throwable t) {
                    String error = "Java " + major + " installation failed: " + t.getClass().getSimpleName();
                    modernErrors.put(major, error);
                    Log.e("CheemsProbe", error, t);
                }
            }, "CheemsJava" + major + "Install").start();
        }
        return "正在准备内置 Java " + major;
    }

    private String prepareComponents(int major) throws Exception {
        if (!Tools.checkStorageRoot(this)) return "运行层存储目录尚未就绪";
        LauncherPreferences.loadPreferences(this);
        if (!componentsRequested) {
            componentsRequested = true;
            AsyncAssetManager.unpackRuntime(getAssets());
            AsyncAssetManager.unpackComponents(this);
            AsyncAssetManager.unpackSingleFiles(this);
            return "正在准备运行时组件；准备完成后再次点击执行";
        }
        String bundledVersion;
        try (InputStream version = getAssets().open("components/jre/version")) {
            bundledVersion = Tools.read(version);
        }
        if (!bundledVersion.equals(MultiRTUtils.readInternalRuntimeVersion("Internal"))) {
            return "正在安装内置 Java 8";
        }
        if (major != 8) {
            String pending = prepareModernJava(major);
            if (pending != null) return pending;
        }
        String runtime = major == 8 ? MultiRTUtils.getExactJreName(8) : "Cheems" + major;
        if (runtime == null || !new File(Tools.DIR_DATA, "MioLibPatcher/MioLibPatcher.jar").isFile()
                || !new File(Tools.DIR_GAME_HOME, "caciocavallo/version").isFile()
                || !new File(Tools.DIR_GAME_HOME, "lwjgl3/3.3.3/version").isFile()
                || !new File(Tools.DIR_GAME_NEW, "launcher_profiles.json").isFile()) {
            return "Java 8 或运行时组件尚未就绪";
        }
        return null;
    }

    private String runProbe() throws Exception {
        if (probeStarted) return "Java 测试已经请求启动";
        String pending = prepareComponents(probeMajor);
        if (pending != null) return pending;
        String runtime = probeMajor == 8 ? MultiRTUtils.getExactJreName(8) : "Cheems" + probeMajor;
        if (graphicsProbe) {
            File marker = new File(getCacheDir(), "cheems-graphics-result.txt");
            if (marker.exists() && !marker.delete()) throw new IllegalStateException("Cannot reset graphics result");
            java.util.List<String> values = new java.util.ArrayList<>();
            values.add(marker.getAbsolutePath());
            File clientJar = new File(getCacheDir(), "cheems-classpath/client.jar");
            if (clientJar.isFile()) values.add(clientJar.getAbsolutePath());
            Bundle diagnostics = new Bundle();
            diagnostics.putBinder("probeArguments", new GameArgumentBinder(values,
                    System.currentTimeMillis() + 600000));
            startActivity(new Intent(this, CheemsGraphicsActivity.class).putExtras(diagnostics));
            probeStarted = true;
            return "已请求执行固定图形测试";
        }
        File jar = new File(getCacheDir(), "cheems-probe.jar");
        try (InputStream input = getAssets().open("cheems-probe-" + probeMajor + ".jar");
             FileOutputStream output = new FileOutputStream(jar)) {
            byte[] buffer = new byte[8192];
            int n;
            while ((n = input.read(buffer)) != -1) output.write(buffer, 0, n);
        }
        File marker = new File(getCacheDir(), "cheems-jvm-result.txt");
        if (marker.exists() && !marker.delete()) throw new IllegalStateException("Cannot reset probe result");
        if (jar.getAbsolutePath().contains(" ") || marker.getAbsolutePath().contains(" ")) {
            return "测试路径不兼容";
        }
        Intent intent = new Intent(this, JavaGUILauncherActivity.class);
        intent.putExtra("javaArgs", "-jar " + jar.getAbsolutePath() + " " + marker.getAbsolutePath());
        intent.putExtra("openLogOutput", true);
        intent.putExtra("cheems.fixedProbe", true);
        intent.putExtra("cheems.fixedMajor", probeMajor);
        Log.i("CheemsProbe", "Launching fixed test with Java " + probeMajor + " runtime " + runtime);
        startActivity(intent);
        probeStarted = true;
        return "已请求执行固定 Java 测试程序；返回后检查结果";
    }
}
