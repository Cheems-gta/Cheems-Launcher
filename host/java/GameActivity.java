package win.cheems.independent;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import java.io.File;

public final class GameActivity extends Activity {
    static final String HANDOFF = "win.cheems.independent.GAME_HANDOFF";
    private GameHandoff.Plan pending;
    private GameControls controls;
    private boolean started;
    private boolean completed;

    static File runtimeFolder(File files) {
        return new File(files, "game-runtime-1");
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
                                            String[] arguments, String logOption);

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        Bundle extras = getIntent().getExtras();
        try {
            pending = GameHandoff.take(extras == null ? null : extras.getBinder(HANDOFF));
        } catch (Exception failure) {
            showResult("游戏会话已失效，请回首页重新启动。");
            return;
        }
        SurfaceView game = new SurfaceView(this);
        game.getHolder().addCallback(new SurfaceHolder.Callback() {
            @Override public void surfaceCreated(SurfaceHolder holder) { }

            @Override public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
                if (!started && width > 0 && height > 0) startGame(holder.getSurface());
            }

            @Override public void surfaceDestroyed(SurfaceHolder holder) {
                if (started && !completed) GameControls.send(6, 0, 0, 0);
            }
        });
        android.widget.FrameLayout layer = new android.widget.FrameLayout(this);
        layer.addView(game);
        try {
            System.load(new File(runtimeFolder(getFilesDir()), "graphics/libglfw.so").getAbsolutePath());
        } catch (LinkageError error) {
            showResult("设备无法加载游戏窗口组件。");
            return;
        }
        controls = new GameControls(this, layer, game, extras.getString("controlLayout"));
        setContentView(layer);
    }

    private void startGame(Surface surface) {
        started = true;
        GameHandoff.Plan plan = pending;
        pending = null;
        File directory = runtimeFolder(getFilesDir());
        new Thread(() -> {
            int result;
            try {
                System.load(new File(directory, "libcheemsprobe.so").getAbsolutePath());
                result = launchVanilla(directory.getAbsolutePath(), surface, plan.classpath,
                        plan.gameArguments, plan.logOption);
            } catch (LinkageError failure) {
                result = -30;
            } finally {
                java.util.Arrays.fill(plan.gameArguments, null);
            }
            int outcome = result;
            runOnUiThread(() -> {
                completed = true;
                if (isFinishing() || isDestroyed()) return;
                if (outcome == 0) finish();
                else showResult("游戏进程启动失败（" + outcome + "）。");
            });
        }, "CheemsGame").start();
    }

    private void showResult(String message) {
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
