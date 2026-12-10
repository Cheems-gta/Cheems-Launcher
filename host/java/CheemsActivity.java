package win.cheems.independent;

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
    private final ExecutorService worker = Executors.newSingleThreadExecutor();

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        var messenger = engine.getDartExecutor().getBinaryMessenger();
        new MethodChannel(messenger, "win.cheems/game").setMethodCallHandler((call, result) -> {
            switch (call.method) {
                case "prepare":
                    if (!Integer.valueOf(21).equals(call.argument("javaMajor"))) {
                        result.error("java_version", "当前支持 Java 21", null);
                        return;
                    }
                    worker.execute(() -> {
                        try {
                            BundledRuntime.install(this);
                            runOnUiThread(() -> result.success(null));
                        } catch (IOException failure) {
                            runOnUiThread(() -> result.error("prepare_failed", "运行组件准备失败，请检查设备架构和可用空间", null));
                        }
                    });
                    break;
                case "launch":
                    try {
                        launch(call);
                        result.success(null);
                    } catch (Exception failure) {
                        result.error("launch_failed", "启动资料无效或账号会话已过期", null);
                    }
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

    private void launch(MethodCall call) throws IOException {
        List<String> jars = call.argument("classpath");
        List<String> arguments = call.argument("arguments");
        Number expires = call.argument("expires");
        File root = getFilesDir().getCanonicalFile();
        File instance = new File(root, "instances/1.21.1");
        if (!instance.getPath().equals(call.argument("instance")) || jars == null || jars.isEmpty()
                || arguments == null || expires == null || expires.longValue() <= System.currentTimeMillis()
                || !GameActivity.hasRuntime(GameActivity.runtimeFolder(root))) throw new IOException();
        int index = arguments.indexOf("--gameDir");
        if (index < 0 || index + 1 >= arguments.size() || !instance.getPath().equals(arguments.get(index + 1))) {
            throw new IOException();
        }
        for (String jar : jars) {
            File file = new File(jar).getCanonicalFile();
            if (!file.isFile() || !file.getPath().startsWith(root.getPath() + "/")
                    || !file.getPath().endsWith(".jar") || jar.contains(":")) throw new IOException();
        }
        Files.createDirectories(instance.toPath());
        String log = call.argument("logging");
        String option = "";
        if (log != null) {
            File file = new File(log).getCanonicalFile();
            if (!file.isFile() || !file.getPath().startsWith(root.getPath() + "/assets/log_configs/")) {
                throw new IOException();
            }
            option = "-Dlog4j.configurationFile=" + file.toURI().toASCIIString();
        }
        var plan = new GameHandoff.Plan(String.join(":", jars), arguments.toArray(new String[0]), option);
        long remaining = expires.longValue() - System.currentTimeMillis();
        Bundle extras = new Bundle();
        extras.putBinder(GameActivity.HANDOFF, new GameHandoff(plan, SystemClock.elapsedRealtime() + remaining));
        String layout = call.argument("controls");
        if (layout == null || layout.length() > 65536) throw new IOException();
        extras.putString("controlLayout", layout);
        startActivity(new Intent(this, GameActivity.class).putExtras(extras));
    }

    @Override protected void onDestroy() {
        worker.shutdown();
        super.onDestroy();
    }
}
