package net.kdt.pojavlaunch;

import android.os.Bundle;
import android.os.ParcelFileDescriptor;
import android.util.Log;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import net.kdt.pojavlaunch.multirt.MultiRTUtils;
import net.kdt.pojavlaunch.multirt.Runtime;
import net.kdt.pojavlaunch.prefs.LauncherPreferences;
import net.kdt.pojavlaunch.utils.JREUtils;
import org.lwjgl.glfw.CallbackBridge;

// Non-exported isolated JVM activity for the diagnostic and licensed game.
public final class CheemsGraphicsActivity extends BaseActivity implements SurfaceHolder.Callback {
    private boolean started;
    private CheemsTouchControls controls;
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!BuildConfig.DEBUG) { finish(); return; }
        LauncherPreferences.loadPreferences(this);
        SurfaceView view = new SurfaceView(this);
        view.getHolder().addCallback(this);
        boolean diagnostic = getIntent().getExtras() == null || getIntent().getExtras().getBinder("session") == null;
        android.widget.FrameLayout layout = new android.widget.FrameLayout(this);
        layout.addView(view, new android.widget.FrameLayout.LayoutParams(-1,-1));
        controls = new CheemsTouchControls(this, diagnostic);
        if (!diagnostic) {
            try { controls.applyLayout(getIntent().getStringExtra("controls")); }
            catch (IllegalArgumentException invalid) {
                android.widget.Toast.makeText(this,"虚拟按键布局无效",android.widget.Toast.LENGTH_LONG).show();finish();return;
            }
        }
        layout.addView(controls, new android.widget.FrameLayout.LayoutParams(-1,-1));
        setContentView(layout);
        if (diagnostic) {
            CheemsMultiTouchDiagnostic touch = new CheemsMultiTouchDiagnostic(layout, controls, getCacheDir());
            layout.post(touch::awaitRequest);
        }
        if (diagnostic) controls.post(() -> {
            int[] xy = new int[2]; controls.getLocationOnScreen(xy);
            String bounds = xy[0] + " " + xy[1] + " " + controls.getWidth() + " " + controls.getHeight();
            File file = new File(getCacheDir(), "cheems-touch-bounds.txt");
            try (FileOutputStream out = new FileOutputStream(file)) {
                out.write(bounds.getBytes(java.nio.charset.StandardCharsets.US_ASCII));
            } catch (java.io.IOException e) {
                Log.e("CheemsProbe", "Could not publish touch bounds", e);
            }
        });
    }
    @Override public void surfaceCreated(SurfaceHolder holder) {}
    @Override public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (started || width < 64 || height < 64 || !holder.getSurface().isValid()) return;
        started = true;
        try {
            CallbackBridge.physicalWidth = CallbackBridge.windowWidth = width;
            CallbackBridge.physicalHeight = CallbackBridge.windowHeight = height;
            Tools.LOCAL_RENDERER = "opengles_mobileglues";
            Tools.useSFPEW = false;
            Tools.sLwjglVersion = "3.3.3";
            Tools.iLwjglVersion = 333;
            Tools.lwjglNativesDir = Tools.DIR_DATA + "/lwjgl-3.3.3-natives/" +
                Architecture.archAsStringAndroid(Architecture.getDeviceArchitecture());
            // Native Logger.begin opens an existing file, like JavaGUILauncherActivity.
            // Keep diagnostic output in the app-private cache, independent of external storage.
            File log = new File(getCacheDir(), "cheems-graphics-latestlog.txt");
            if (!log.exists() && !log.createNewFile())
                throw new java.io.IOException("Cannot create graphics log");
            if (!log.isFile() || !log.canWrite())
                throw new java.io.IOException("Graphics log is not writable");
            Logger.begin(log.getAbsolutePath());
            Log.i("CheemsProbe", "Graphics stage: logger ready");
            JREUtils.setupBridgeWindow(holder.getSurface());
            CallbackBridge.nativeSetUseInputStackQueue(true);
            Log.i("CheemsProbe", "Graphics stage: Android surface attached");
            new Thread(this::runEmbeddedJvm, "CheemsGraphicsJVM").start();
        } catch (Throwable t) { Log.e("CheemsProbe", "Graphics probe failed", t); }
    }
    @Override public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (!focused && controls != null) controls.releaseAll();
    }
    @Override protected void onPause() {
        if (controls != null) controls.releaseAll();
        super.onPause();
    }
    @Override public void surfaceDestroyed(SurfaceHolder holder) {
        if (controls != null) controls.releaseAll();
        // The diagnostic runs in a disposable isolated process; do not reuse a dead surface.
        if (started) android.os.Process.killProcess(android.os.Process.myPid());
    }
    private void runEmbeddedJvm() {
        Bundle extras = getIntent().getExtras();
        boolean playing = extras != null && extras.getBinder("session") != null;
        String stage = "runtime preparation";
        try {
            int major = playing ? extras.getInt("javaMajor", 21) : 21;
            Runtime runtime = MultiRTUtils.forceReread(major == 8 ? "Internal" : "Cheems" + major);
            if (runtime.javaVersion != major) throw new IllegalStateException("Java runtime not ready");
            File root = new File(Tools.DIR_GAME_HOME, "lwjgl3/3.3.3");
            if (!new File(Tools.lwjglNativesDir).isDirectory())
                throw new IllegalStateException("LWJGL natives not ready");
            File jar = new File(getCacheDir(), "cheems-graphics.jar");
            try (InputStream in = getAssets().open("cheems-graphics.jar");
                 FileOutputStream out = new FileOutputStream(jar)) {
                byte[] buf = new byte[8192];
                int n;
                while ((n = in.read(buf)) != -1) out.write(buf, 0, n);
            }
            File marker = new File(getCacheDir(), "cheems-graphics-result.txt");
            if (marker.exists() && !marker.delete()) throw new IllegalStateException("Cannot reset graphics marker");
            List<File> portable = new ArrayList<>();
            portable.add(jar);
            File staged = new File(getCacheDir(), "cheems-classpath");
            stage = "classpath preparation";
            if (playing) {
                for (String path : extras.getStringArrayList("libraries")) portable.add(new File(path));
            } else if (staged.isDirectory()) {
                File[] libraries = staged.listFiles((dir, name) -> name.matches("lib-[0-9]{4}\\.jar"));
                if (libraries == null || libraries.length == 0) throw new java.io.IOException("Missing game libraries");
                Arrays.sort(libraries);
                portable.addAll(Arrays.asList(libraries));
                portable.add(new File(staged, "client.jar"));
            }
            String cp = MobileClasspath.for1211(root, portable);
            List<String> args = new ArrayList<>(Arrays.asList(
                "-Djava.library.path=" + Tools.lwjglNativesDir + ":" + Tools.NATIVE_LIB_DIR,
                "-Dorg.lwjgl.librarypath=" + Tools.lwjglNativesDir,
                "-cp", cp, "win.cheems.runtime.EmbeddedMain", playing ? "minecraft" : "graphics"));
            File instance = null;
            if (playing) {
                stage = "game directory preparation";
                instance = new File(extras.getString("instance"));
                if (!instance.isDirectory() && !instance.mkdirs()) throw new java.io.IOException("Cannot create instance");
                if (extras.getString("logging") != null)
                    args.add(0, "-Dlog4j.configurationFile=" + new File(extras.getString("logging")).toURI());
            } else {
                JREUtils.redirectAndPrintJRELog();
            }
            stage = "session handoff";
            try (ParcelFileDescriptor reader = GameArgumentBinder.consume(
                    extras.getBinder(playing ? "session" : "probeArguments"))) {
                args.add(Integer.toString(reader.getFd()));
                stage = "JVM launch";
                if (playing) Log.i("CheemsGame", "Game session handoff complete; starting JVM");
                JREUtils.launchJavaVM(this, runtime, instance, args, "");
            }
        } catch (Throwable t) {
            if (playing) {
                // Exception details can include game arguments. Only report a fixed stage.
                Log.e("CheemsGame", "Game start failed during " + stage);
                runOnUiThread(() -> {
                    android.widget.Toast.makeText(this, "游戏启动失败", android.widget.Toast.LENGTH_LONG).show();
                    finish();
                });
            } else Log.e("CheemsProbe", "Graphics probe failed", t);
        }
    }
}
