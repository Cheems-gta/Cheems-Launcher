package win.cheems.independent;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.net.Uri;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

public final class HomeActivity extends Activity {
    private final ExecutorService authWorker = Executors.newSingleThreadExecutor();
    private final ExecutorService installWorker = Executors.newSingleThreadExecutor();
    private Button install, play;
    private TextView gameProgress;
    private Future<?> pendingLogin;
    private MicrosoftLogin.Session session;
    private VanillaLaunch.Installation gameFiles;
    private AlertDialog loginDialog;
    private TextView account;
    private Button login;

    private void beginLogin() {
        if (pendingLogin != null && !pendingLogin.isDone()) return;
        login.setEnabled(false);
        account.setText("正在向微软获取设备码…");
        pendingLogin = authWorker.submit(() -> {
            try {
                MicrosoftLogin.Session verified = MicrosoftLogin.signIn(BuildConfig.MICROSOFT_CLIENT_ID,
                        (code, verification) -> runOnUiThread(() -> showDeviceCode(code, verification)));
                runOnUiThread(() -> {
                    if (!loginActive()) return;
                    session = verified;
                    completeLogin("已验证 Java 版角色 " + session.name);
                    if (gameFiles != null) showGameReadiness();
                });
            } catch (InterruptedException cancelled) {
                Thread.currentThread().interrupt();
            } catch (Exception error) {
                runOnUiThread(() -> {
                    if (!loginActive()) return;
                    completeLogin(error instanceof MicrosoftLogin.Failure
                            ? error.getMessage() : "微软登录失败，请检查网络后重试");
                });
            }
        });
    }

    private boolean loginActive() {
        return !isDestroyed() && !isFinishing() && pendingLogin != null && !pendingLogin.isCancelled();
    }

    private void showDeviceCode(String code, Uri verification) {
        if (!loginActive()) return;
        account.setText("等待微软和 Minecraft 完成验证…");
        loginDialog = new AlertDialog.Builder(this).setTitle("微软设备码登录")
                .setMessage("请在微软页面输入设备码 " + code + "，授权完成后返回 Cheems。")
                .setPositiveButton("复制并打开微软", null)
                .setNegativeButton("取消", (d, w) -> cancelLogin())
                .setOnCancelListener(d -> cancelLogin()).create();
        loginDialog.show();
        loginDialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            ClipboardManager clipboard = getSystemService(ClipboardManager.class);
            clipboard.setPrimaryClip(ClipData.newPlainText("微软设备码", code));
            startActivity(new Intent(Intent.ACTION_VIEW, verification));
        });
    }

    private void cancelLogin() {
        if (pendingLogin != null) pendingLogin.cancel(true);
        completeLogin(session == null ? "登录已取消" : "Minecraft 角色 " + session.name);
    }

    private void completeLogin(String message) {
        if (loginDialog != null) {
            loginDialog.dismiss();
            loginDialog = null;
        }
        account.setText(message);
        login.setEnabled(true);
    }

    @Override protected void onDestroy() {
        if (loginDialog != null) loginDialog.dismiss();
        authWorker.shutdownNow();
        installWorker.shutdownNow();
        super.onDestroy();
    }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout home = new LinearLayout(this);
        home.setOrientation(LinearLayout.VERTICAL);
        home.setGravity(Gravity.CENTER);
        home.setBackgroundColor(0xffecf4ed);
        TextView title = new TextView(this);
        title.setText("Cheems 独立版");
        title.setTextSize(32);
        title.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        title.setTextColor(0xff204b3c);
        home.addView(title);
        TextView status = new TextView(this);
        status.setText("开发预览 0.9 · Minecraft Java 1.21.1");
        status.setTextSize(16);
        status.setTextColor(0xff395949);
        home.addView(status);
        account = new TextView(this);
        account.setText("微软账号未登录");
        home.addView(account);
        LinearLayout actions = new LinearLayout(this);
        actions.setGravity(Gravity.CENTER);
        home.addView(actions);

        login = new Button(this);
        login.setText("微软正版登录");
        login.setOnClickListener(v -> beginLogin());
        actions.addView(login);
        Button mods = new Button(this);
        mods.setText("Mod 中心");
        mods.setAllCaps(false);
        mods.setOnClickListener(v -> startActivity(new Intent(this, ModActivity.class)));
        actions.addView(mods);

        install = new Button(this);
        install.setText("下载正版游戏文件");
        install.setOnClickListener(v -> installGame());
        actions.addView(install);

        play = new Button(this);
        play.setText("开始游戏");
        play.setEnabled(false);
        play.setOnClickListener(v -> launchGame());
        actions.addView(play);

        gameProgress = new TextView(this);
        gameProgress.setText("Minecraft Java 版 · " + GameInstaller.VERSION);
        home.addView(gameProgress);
        setContentView(home);
        prepareRuntime();
    }

    private void prepareRuntime() {
        install.setEnabled(false);
        gameProgress.setText("正在准备手机运行组件…");
        installWorker.submit(() -> {
            try {
                BundledRuntime.install(this);
                runOnUiThread(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    gameProgress.setText("运行组件已就绪 · Minecraft " + GameInstaller.VERSION);
                    install.setEnabled(true);
                });
            } catch (java.io.IOException error) {
                runOnUiThread(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    gameProgress.setText("运行组件准备失败，请检查存储空间和设备架构");
                });
            }
        });
    }

    private void installGame() {
        install.setEnabled(false);
        play.setEnabled(false);
        GameInstaller installer = new GameInstaller(new java.io.File(getFilesDir(), "minecraft"));
        installWorker.submit(() -> {
            try {
                VanillaLaunch.Installation completed = installer.install(text -> runOnUiThread(() -> {
                    if (!isFinishing() && !isDestroyed()) gameProgress.setText(text);
                }));
                runOnUiThread(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    gameFiles = completed;
                    showGameReadiness();
                    install.setEnabled(true);
                });
            } catch (InterruptedException stopped) {
                Thread.currentThread().interrupt();
                return;
            } catch (Exception failure) {
                runOnUiThread(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    gameProgress.setText("下载未完成，可重试并复用已校验文件");
                    install.setEnabled(true);
                });
            }
        });
    }

    private void launchGame() {
        if (gameFiles == null || session == null || !session.isCurrent()
                || !GameActivity.hasRuntime(GameActivity.runtimeFolder(getFilesDir()))) {
            showGameReadiness();
            return;
        }
        try {
            VanillaLaunch.Plan plan = VanillaLaunch.prepare(gameFiles, session);
            Bundle extras = new Bundle();
            extras.putBinder(GameActivity.HANDOFF, new GameHandoff(plan, session.expiresAt));
            startActivity(new Intent(this, GameActivity.class).putExtras(extras));
        } catch (Exception failure) {
            gameProgress.setText("游戏启动资料未通过检查");
        }
    }

    private void showGameReadiness() {
        play.setEnabled(false);
        if (session == null || !session.isCurrent()) {
            gameProgress.setText("官方游戏文件已校验 · 请登录正版账号");
            return;
        }
        try {
            VanillaLaunch.prepare(gameFiles, session);
            boolean installed = GameActivity.hasRuntime(GameActivity.runtimeFolder(getFilesDir()));
            play.setEnabled(installed);
            gameProgress.setText(installed ? "文件和账号已就绪" : "文件和账号已就绪 · 等待安卓游戏运行层");
        } catch (Exception failure) {
            gameProgress.setText("游戏启动资料未通过检查");
        }
    }
}
