package win.cheems.independent;

import android.app.Activity;
import android.app.AlertDialog;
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
    private boolean started;
    private boolean completed;

    static File runtimeFolder(File files) {
        return new File(files, "game-runtime-2");
    }

    static boolean hasRuntime(File folder) {
        String[] required = {"libcheemsprobe.so", "jre/lib/server/libjvm.so", "jre/lib/modules",
                "graphics/liblwjgl.so", "graphics/liblwjgl_opengl.so", "graphics/libglfw.so",
                "graphics/libmobileglues.so"};
        for (String path : required) {
            if (!new File(folder, path).isFile()) return false;
        }
        return true;
    }

    private static native int launchVanilla(String directory, Surface surface, String classpath,
                                            String[] arguments, String logOption, String workingDirectory);

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        Bundle extras = getIntent().getExtras();
        try {
            pending = GameHandoff.take(extras == null ? null : extras.getBinder(HANDOFF));
        } catch (Exception failure) {
            showResult("游戏会话已失效，请回首页重新启动。");
            return;
        }
        FrameLayout layer = new FrameLayout(this);
        SurfaceView game = new SurfaceView(this);
        layer.addView(game);
        game.getHolder().addCallback(new SurfaceHolder.Callback() {
            @Override public void surfaceCreated(SurfaceHolder holder) { }

            @Override public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
                if (!started && width > 0 && height > 0) {
                    startGame(holder.getSurface(), extras.getString("workingDirectory"),
                            layer, game, extras.getString("controlLayout"));
                }
            }

            @Override public void surfaceDestroyed(SurfaceHolder holder) {
                if (controls != null && !completed) GameControls.send(6, 0, 0, 0);
            }
        });
        setContentView(layer);
    }

    private void startGame(Surface surface, String workingDirectory, FrameLayout layer,
                           SurfaceView game, String layout) {
        started = true;
        GameHandoff.Plan plan = pending;
        pending = null;
        File directory = runtimeFolder(getFilesDir());
        new Thread(() -> {
            int result;
            try {
                System.load(new File(directory, "graphics/libglfw.so").getAbsolutePath());
            } catch (LinkageError failure) {
                java.util.Arrays.fill(plan.gameArguments, null);
                complete(-36);
                return;
            }
            try {
                System.load(new File(directory, "libcheemsprobe.so").getAbsolutePath());
                runOnUiThread(() -> {
                    if (!isFinishing() && !isDestroyed()) controls = new GameControls(this, layer, game, layout);
                });
                if (!surface.isValid()) {
                    complete(-17);
                    return;
                }
                result = launchVanilla(directory.getAbsolutePath(), surface, plan.classpath,
                        plan.gameArguments, plan.logOption, workingDirectory);
            } catch (LinkageError failure) {
                result = -30;
            } finally {
                java.util.Arrays.fill(plan.gameArguments, null);
            }
            complete(result);
        }, "CheemsGame").start();
    }

    private void complete(int outcome) {
        runOnUiThread(() -> {
            completed = true;
            if (isFinishing() || isDestroyed()) return;
            if (outcome == 0) {
                finishNormally();
            } else {
                String detail = switch (outcome) {
                    case -11, -12, -13, -14, -22, -30 -> "Java 21 运行环境初始化失败";
                    case -17, -23 -> "游戏图形窗口初始化失败";
                    case -35 -> "无法打开游戏目录";
                    case -36 -> "设备无法加载 GLFW 窗口组件";
                    default -> "Minecraft 客户端启动失败";
                };
                showResult(detail + "（" + outcome + "）\n" + GameExitReport.describe(this, 0));
            }
        });
    }

    private void finishNormally() {
        setResult(RESULT_OK);
        finish();
    }

    private void showResult(String message) {
        setResult(RESULT_OK);
        new AlertDialog.Builder(this).setMessage(message).setPositiveButton("返回首页", (dialog, which) -> finish())
                .setOnCancelListener(dialog -> finish()).show();
    }

    @Override public void onBackPressed() {
        if (controls != null && started && !completed) {
            GameControls.send(0, 256, 1, 0);
            GameControls.send(0, 256, 0, 0);
        } else {
            super.onBackPressed();
        }
    }

    @Override protected void onPause() {
        if (controls != null) controls.release();
        super.onPause();
    }

    @Override protected void onDestroy() {
        super.onDestroy();
        // HotSpot runs once in this private process. Relaunches get a fresh process.
        if (started) android.os.Process.killProcess(android.os.Process.myPid());
    }
}
