package win.cheems.independent;

import android.app.Activity;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;

public final class HomeActivity extends Activity {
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
        status.setText("开发预览 0.4 · 游戏运行环境待接入");
        status.setTextSize(16);
        status.setTextColor(0xff395949);
        home.addView(status);
        android.widget.Button controls = new android.widget.Button(this);
        controls.setText("虚拟按键练习");
        controls.setOnClickListener(v -> startActivity(new android.content.Intent(this, TouchActivity.class)));
        home.addView(controls);
        setContentView(home);
    }
}
