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
    private Future<?> pendingLogin;
    private MicrosoftLogin.Session session;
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
        status.setText("开发预览 0.5 · 游戏运行环境待接入");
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

        android.widget.Button controls = new android.widget.Button(this);
        controls.setText("虚拟按键练习");
        controls.setOnClickListener(v -> startActivity(new android.content.Intent(this, TouchActivity.class)));
        actions.addView(controls);
        setContentView(home);
    }
}
