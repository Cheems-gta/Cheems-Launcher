package win.cheems.independent;

import android.app.Activity;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.view.*;
import android.widget.*;

/** Above the Surface only while the legacy loader is starting. No estimates of game progress. */
final class ForgeStartView extends FrameLayout {
    private final TextView status;
    private final Button reveal;
    private final float density;

    ForgeStartView(Activity activity, Runnable inspect, Runnable showGame) {
        super(activity);
        density = getResources().getDisplayMetrics().density;
        setClickable(true);
        var scroll = new ScrollView(activity);
        scroll.setFillViewport(true);
        var column = new LinearLayout(activity);
        column.setOrientation(LinearLayout.VERTICAL);
        column.setGravity(Gravity.CENTER);
        column.setPadding(dp(16),dp(12),dp(16),dp(12));
        var card = new LinearLayout(activity);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setGravity(Gravity.CENTER);
        card.setPadding(dp(18),dp(16),dp(18),dp(12));
        var panel = new GradientDrawable();
        panel.setColor(0xf5fbfdf7);
        panel.setCornerRadius(dp(22));
        panel.setStroke(dp(1),0xafffffff);
        card.setBackground(panel);
        var brand = text(activity,"Cheems Launcher",19,true);
        brand.setCompoundDrawablePadding(dp(9));
        brand.setCompoundDrawablesWithIntrinsicBounds(activity.getApplicationInfo().icon,0,0,0);
        card.addView(brand);
        String instance = activity.getIntent().getStringExtra("gameVersion");
        String game = instance == null ? "" : instance.replaceFirst("-forge$", "");
        var title = text(activity,"Minecraft " + game + "  ·  Forge",14,false);
        title.setPadding(0,dp(6),0,dp(6));
        card.addView(title);
        var bar = new ProgressBar(activity,null,android.R.attr.progressBarStyleHorizontal);
        bar.setIndeterminate(true);
        bar.setIndeterminateTintList(android.content.res.ColorStateList.valueOf(0xff23785a));
        card.addView(bar,new LinearLayout.LayoutParams(-1,dp(12)));
        status = text(activity,"正在启动",15,true);
        status.setPadding(0,dp(6),0,dp(2));
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_NONE);
        card.addView(status);
        var row = new LinearLayout(activity);
        row.setGravity(Gravity.CENTER);
        row.addView(action(activity,"启动详情",inspect),new LinearLayout.LayoutParams(0,-2,1));
        reveal=action(activity,"查看游戏",showGame);
        reveal.setEnabled(false);
        reveal.setAlpha(.45f);
        row.addView(reveal,new LinearLayout.LayoutParams(0,-2,1));
        card.addView(row,new LinearLayout.LayoutParams(-1,-2));
        column.addView(card,new LinearLayout.LayoutParams(Math.min(dp(332),Math.max(1,getResources().getDisplayMetrics().widthPixels-dp(32))),-2));
        scroll.addView(column);
        addView(scroll,new FrameLayout.LayoutParams(-1,-1));
    }

    private int dp(int value) { return Math.round(value*density); }
    private TextView text(Activity activity,String value,int size,boolean bold) {
        var view = new TextView(activity);
        view.setText(value);
        view.setTextSize(size);
        view.setGravity(Gravity.CENTER);
        view.setTextColor(0xff174737);
        if (bold) view.setTypeface(Typeface.DEFAULT_BOLD);
        return view;
    }
    private Button action(Activity activity,String caption,Runnable action) {
        var button = new Button(activity,null,android.R.attr.borderlessButtonStyle);
        button.setText(caption);
        button.setTextSize(14);
        button.setTextColor(0xff166649);
        button.setOnClickListener(v -> action.run());
        button.setMinHeight(dp(48));
        return button;
    }
    void update(String task,long seconds,boolean available) {
        String value = task + "  ·  " + seconds + " 秒";
        if (!value.contentEquals(status.getText())) status.setText(value);
        reveal.setEnabled(available);
        reveal.setAlpha(available ? 1f : .45f);
    }
}
