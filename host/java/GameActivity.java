package win.cheems.independent;

import android.app.Activity;
import android.app.ActivityManager;
import android.os.Build;
import androidx.annotation.Keep;
import android.os.Bundle;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.widget.FrameLayout;
import java.io.File;

public final class GameActivity extends Activity {
    static final String HANDOFF = "win.cheems.independent.GAME_HANDOFF";
    private GameHandoff.Plan pending;
    private GameControls controls;
    private FrameLayout localControls;
    private SurfaceView viewport;
    private TouchSession touch;
    private boolean externalInput, acceptingGesture;
    private void attachControls(FrameLayout layer, SurfaceView game, String layout) {
        if (controls != null || completed) return;
        localControls = new FrameLayout(this);
        layer.addView(localControls,new FrameLayout.LayoutParams(-1,-1));
        controls = new GameControls(this, localControls, game, layout, workingDirectory);
        localControls.setVisibility(externalInput ? android.view.View.INVISIBLE : android.view.View.VISIBLE);
    }

    private void resetInput() {
        acceptingGesture = false;
        if (touch != null) touch.reset();
        if (controls != null) controls.release();
    }

    private void inputMode(boolean external) {
        if (completed || isDestroyed() || isFinishing() || external == externalInput) return;
        resetInput();
        externalInput = external;
        if (localControls != null)
            localControls.setVisibility(external ? android.view.View.INVISIBLE : android.view.View.VISIBLE);
    }

    @Override public boolean dispatchTouchEvent(android.view.MotionEvent event) {
        int action = event.getActionMasked();
        if (action == android.view.MotionEvent.ACTION_DOWN) acceptingGesture = hasWindowFocus();
        if (!acceptingGesture) return true;
        if (action == android.view.MotionEvent.ACTION_UP || action == android.view.MotionEvent.ACTION_CANCEL)
            acceptingGesture = false;
        if (externalInput && touch != null && controls != null && !completed)
            return touch.dispatch(event,viewport);
        return super.dispatchTouchEvent(event);
    }

    @Override public void onWindowFocusChanged(boolean focus) {
        if (!focus) resetInput();
        super.onWindowFocusChanged(focus);
    }
    private boolean started;
    private boolean completed;
    private volatile int stage;
    private volatile boolean bridgeLoaded;
    private android.view.View loading;
    private LaunchBackdrop backdrop;
    private android.app.AlertDialog stopDialog;
    private static native int loaderFrames();
    private long startedAt;
    private String workingDirectory;
    private int heapMiB, javaMajor;
    private boolean compatibilityGraphics;

    @Keep
    private void recordStage(int value) {
        stage = value;
        if (workingDirectory != null) {
            GameExitReport.rememberStage(new File(workingDirectory), startedAt, stage, heapMiB);
        }
        if (Build.VERSION.SDK_INT >= 30) {
            ActivityManager manager = getSystemService(ActivityManager.class);
            if (manager != null) {
                try {
                    manager.setProcessStateSummary(new byte[]{(byte)value, (byte)(heapMiB >> 8), (byte)heapMiB});
                } catch (RuntimeException unavailable) {
                    // Process summaries are diagnostic only. The local stage still applies.
                }
            }
        }
        if (value == 13) complete(-16);
    }

    static File runtimeFolder(File files) {
        return runtimeFolder(files, 21);
    }

    static File runtimeFolder(File files, int major) {
        if (major != 21 && major != 25) throw new IllegalArgumentException("Unsupported runtime");
        return new File(files, "cheems-runtime-" + major);
    }

    static boolean hasRuntime(File folder) {
        return RuntimeStore.ready(folder, null);
    }

    private native int launchClient(String directory, Surface surface, String classpath,
                                            String[] arguments, String logOption, String workingDirectory,
                                            int heapMiB, boolean compatibilityGraphics, int loader, boolean modern, boolean mesa, boolean fixedFunction);

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        startedAt = getIntent().getLongExtra("gameAttempt", 0);
        Bundle extras = getIntent().getExtras();
        try {
            pending = GameHandoff.take(extras == null ? null : extras.getBinder(HANDOFF));
        } catch (Exception failure) {
            showResult("游戏会话已失效，请回首页重新启动。");
            return;
        }
        heapMiB = extras.getInt("heapMiB", 768);
        compatibilityGraphics = extras.getBoolean("compatibilityGraphics");
        FrameLayout layer = new FrameLayout(this);
        SurfaceView game = viewport = new SurfaceView(this);
        layer.addView(game);
        backdrop = new LaunchBackdrop(this, extras.getString("scenery"));
        layer.addView(backdrop, new FrameLayout.LayoutParams(-1, -1));
        game.getHolder().addCallback(new SurfaceHolder.Callback() {
            @Override public void surfaceCreated(SurfaceHolder holder) { }

            @Override public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
                if (!started && width > 0 && height > 0) {
                    startGame(holder.getSurface(), extras.getString("workingDirectory"),
                            layer, game, extras.getString("controlLayout"));
                }
            }

            @Override public void surfaceDestroyed(SurfaceHolder holder) {
                resetInput();
                if (bridgeLoaded && !completed) GameControls.send(6, 0, 0, 0);
            }
        });
        setContentView(layer);
    }

    private void showForgeStart(FrameLayout layer, SurfaceView game, String layout) {
        long begin = android.os.SystemClock.elapsedRealtime();
        Runnable reveal = () -> {
            if (loading == null || completed || isDestroyed() || isFinishing() ||
                    !bridgeLoaded || loaderFrames() < 2) return;
            hideLoader();
            attachControls(layer,game,layout);
        };
        ForgeStartView panel = new ForgeStartView(this, this::checkLoader, reveal);
        loading = panel;
        layer.addView(panel, new FrameLayout.LayoutParams(-1,-1));
        panel.post(new Runnable() {
            @Override public void run() {
                if (isDestroyed() || isFinishing() || completed || loading != panel) return;
                int frames = bridgeLoaded ? loaderFrames() : 0;
                // GLFW initialization and the static logo can each present a buffer.
                // Leave a manual path to early dialogs even before normal rendering.
                if (frames >= 8) { reveal.run(); return; }
                long elapsed = (android.os.SystemClock.elapsedRealtime() - begin) / 1000;
                String task = switch (stage) {
                    case 0, 1 -> "准备游戏窗口";
                    case 2, 3 -> "初始化图形";
                    case 5, 6 -> frames >= 2 ? "等待游戏刷新画面" : "正在启动 Forge";
                    default -> GameExitReport.stage(stage);
                };
                panel.update(task, elapsed, frames >= 2);
                panel.postDelayed(this, 180);
            }
        });
    }

    private void showLoader(FrameLayout layer, SurfaceView game, String layout, int loader) {
        long begin = android.os.SystemClock.elapsedRealtime();
        String id = new File(workingDirectory).getName();
        String name = loader == 161 ? "OptiFine" : loader == 160 ? "LiteLoader" : loader == 1 ? (id.endsWith("-ornithe") ? "Ornithe" : id.endsWith("-legacyfabric") ? "Legacy Fabric" : "Fabric") : loader == 2 ? "Quilt" :
                id.endsWith("-neoforge") ? "NeoForge" : "Forge";
        var label = new android.widget.TextView(this);
        loading = label;
        label.setGravity(android.view.Gravity.CENTER);
        label.setBackgroundColor(0xe6204039);
        label.setTextColor(0xfff3fbf5);
        label.setTextSize(16);
        label.setPadding(32,22,32,22);
        layer.addView(label, new FrameLayout.LayoutParams(-2,-2,android.view.Gravity.CENTER));
        label.post(new Runnable() {
            @Override public void run() {
                if (isDestroyed() || isFinishing() || completed || loading != label) return;
                // GLFW may swap a single blank buffer when creating a window.
                if (bridgeLoaded && loaderFrames() >= 2) {
                    hideLoader();
                    attachControls(layer,game,layout);
                    return;
                }
                long seconds = (android.os.SystemClock.elapsedRealtime() - begin) / 1000;
                String task = stage == 5 || stage == 6 ? "等待游戏画面" : GameExitReport.stage(stage);
                String detail = seconds >= 60 ? "\n长时间无画面？点这里查看启动状态" :
                        loader >= 3 ? "\n首次启动需要处理客户端文件" : "";
                label.setText(name + " · " + task + " · " + seconds + " 秒" + detail);
                if (seconds >= 60 && !label.hasOnClickListeners())
                    label.setOnClickListener(v -> checkLoader());
                label.postDelayed(this, 250);
            }
        });
    }

    private void hideBackdrop() {
        if (backdrop == null) return;
        if (backdrop.getParent() instanceof FrameLayout parent) parent.removeView(backdrop);
        backdrop = null;
    }

    private void hideLoader() {
        hideBackdrop();
        if (stopDialog != null) { stopDialog.dismiss(); stopDialog = null; }
        if (loading != null) {
            if (loading.getParent() instanceof FrameLayout parent) parent.removeView(loading);
            loading = null;
        }
    }

    private void checkLoader() {
        if (loading == null || completed || (stopDialog != null && stopDialog.isShowing())) return;
        String hint = GameExitReport.logHint(new File(workingDirectory), startedAt);
        stopDialog = new android.app.AlertDialog.Builder(this)
            .setTitle("启动详情")
            .setMessage(GameExitReport.stage(stage) + " · Java 堆上限 " + heapMiB + " MiB" + hint
                + "\n可继续等待，或返回后在设置中切换图形兼容模式。")
            .setNegativeButton("继续等待", null)
            .setPositiveButton("停止并返回", (dialog, which) -> {
                if (loading != null && (!bridgeLoaded || loaderFrames() < (loading instanceof ForgeStartView ? 8 : 2))) finishNormally();
            }).show();
    }

    private void startGame(Surface surface, String workingDirectory, FrameLayout layer,
                           SurfaceView game, String layout) {
        started = true;
        this.workingDirectory = workingDirectory;
        // Set the Android socket before HotSpot snapshots the environment.
        if (getIntent().getBooleanExtra("touchController",false))
            touch = TouchSession.start(this, this::inputMode);
        GameHandoff.Plan plan = pending;
        pending = null;
        javaMajor = getIntent().getIntExtra("javaMajor",21);
        File directory = runtimeFolder(getFilesDir(), javaMajor);
        boolean modern = getIntent().getBooleanExtra("modernGraphics", false);
        int loader = getIntent().getIntExtra("loader", 0);
        if (loader == 159) showForgeStart(layer, game, layout);
        else if (loader > 0) showLoader(layer, game, layout, loader);
        else {
            // Vanilla has no status panel. Never wait indefinitely for frame data.
            long deadline = android.os.SystemClock.elapsedRealtime() + 12000;
            layer.post(new Runnable() {
                @Override public void run() {
                    if (backdrop == null || completed || isDestroyed() || isFinishing()) return;
                    if ((bridgeLoaded && loaderFrames() > 0) || android.os.SystemClock.elapsedRealtime() >= deadline) {
                        hideBackdrop();
                    } else layer.postDelayed(this, 60);
                }
            });
        }
        new Thread(() -> {
            int result;
            recordStage(1);
            if (javaMajor == 25) {
                try {
                    System.load(new File(directory, "graphics/libc++_shared.so").getAbsolutePath());
                } catch (LinkageError failure) {
                    java.util.Arrays.fill(plan.gameArguments, null);
                    complete(-37);
                    return;
                }
            }
            try {
                System.load(new File(directory, "graphics/libglfw.so").getAbsolutePath());
            } catch (LinkageError failure) {
                java.util.Arrays.fill(plan.gameArguments, null);
                complete(-36);
                return;
            }
            try {
                System.load(new File(directory, "libcheemsprobe.so").getAbsolutePath());
                bridgeLoaded = true;
                if (loader <= 0) runOnUiThread(() -> {
                    if (!isFinishing() && !isDestroyed()) attachControls(layer,game,layout);
                });
                if (!surface.isValid()) {
                    complete(-17);
                    return;
                }
                result = launchClient(directory.getAbsolutePath(), surface, plan.classpath,
                        plan.gameArguments, plan.logOption, workingDirectory, heapMiB, compatibilityGraphics, loader, modern, getIntent().getBooleanExtra("mesa", false), getIntent().getBooleanExtra("fixedFunction", false));
            } catch (LinkageError failure) {
                result = -30;
            } finally {
                java.util.Arrays.fill(plan.gameArguments, null);
            }
            complete(result);
        }, "CheemsGame").start();
    }

    private void complete(int outcome) {
        String hint = outcome == 0 || workingDirectory == null ? "" :
                GameExitReport.logHint(new File(workingDirectory), startedAt);
        runOnUiThread(() -> {
            if (completed) return;
            completed = true;
            resetInput();
            if (touch != null) touch.close();
            hideLoader();
            if (isFinishing() || isDestroyed()) return;
            if (outcome == 0) {
                finishNormally();
            } else {
                String detail = switch (outcome) {
                    case -41 -> "SDL 窗口组件初始化失败";
                    case -40 -> "无法将图形窗口交给游戏渲染线程";
                    case -16 -> "Java 客户端启动异常，请检查加载器与模组版本";
                    case -39 -> "旧版字体组件加载失败，请检查运行包";
                    case -11, -12, -13, -14, -22, -30 -> "Java " + javaMajor + " 运行环境初始化失败";
                    case -37 -> "Java 25 的 C++ 运行库无法加载";
                    case -38 -> "旧版 OpenGL 兼容库无法加载";
                    case -17, -23 -> "游戏图形窗口初始化失败";
                    case -35 -> "无法打开游戏目录";
                    case -36 -> "设备无法加载 GLFW 窗口组件";
                    default -> "Minecraft 客户端启动失败";
                };
                showResult(detail + "（" + outcome + "）\n" + GameExitReport.stage(stage)
                        + " · Java 堆上限 " + heapMiB + " MiB\n" + GameExitReport.describe(this, 0) + hint);
            }
        });
    }

    private void finishNormally() {
        setResult(RESULT_OK);
        finish();
    }

    private void showResult(String message) {
        setResult(RESULT_OK);
        String version = getIntent().getStringExtra("gameVersion");
        String report = version == null ? message : message + "\n游戏实例 · " + version;
        // onDestroy terminates :game. Finish writing before the user can dismiss the dialog.
        new Thread(() -> {
            GameExitReport.remember(this, startedAt, report);
            runOnUiThread(() -> {
                if (!isFinishing() && !isDestroyed()) GameExitReport.show(this, report, this::finish);
            });
        }, "CheemsReport").start();
    }

    @Override public void onBackPressed() {
        if (loading != null && !completed) { checkLoader(); return; }
        if (controls != null && started && !completed) {
            GameControls.send(0, 256, 1, 0);
            GameControls.send(0, 256, 0, 0);
        } else {
            super.onBackPressed();
        }
    }

    @Override protected void onPause() {
        resetInput();
        super.onPause();
    }

    @Override protected void onDestroy() {
        hideLoader();
        resetInput();
        if (touch != null) touch.close();
        if (controls != null) controls.detach();
        super.onDestroy();
        // HotSpot runs once in this private process. Relaunches get a fresh process.
        if (started) android.os.Process.killProcess(android.os.Process.myPid());
    }
}
