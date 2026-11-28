package net.kdt.pojavlaunch;

import android.content.Intent;
import android.os.Bundle;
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
    private boolean componentsRequested;

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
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

    private String runProbe() throws Exception {
        if (!Tools.checkStorageRoot(this)) return "运行层存储目录尚未就绪";
        LauncherPreferences.loadPreferences(this);
        if (!componentsRequested) {
            componentsRequested = true;
            AsyncAssetManager.unpackComponents(this);
            AsyncAssetManager.unpackSingleFiles(this);
            return "正在准备运行时组件；准备完成后再次点击执行";
        }
        String runtime = MultiRTUtils.getExactJreName(8);
        if (runtime == null || !new File(Tools.DIR_DATA, "MioLibPatcher/MioLibPatcher.jar").isFile()) {
            return "Java 8 或运行时组件尚未就绪";
        }
        File jar = new File(getCacheDir(), "cheems-probe.jar");
        try (InputStream input = getAssets().open("cheems-probe.jar");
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
        startActivity(intent);
        return "已请求执行固定 Java 测试程序；返回后检查结果";
    }
}
