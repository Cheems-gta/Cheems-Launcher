package win.cheems.independent;

import android.app.Activity;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceView;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

/** Sends button transitions and pointer motion into the game's GLFW event loop. */
final class GameControls {
    static native void send(int kind, int code, float x, float y);
    private static final int KEY = 0, BUTTON = 1, ABSOLUTE = 2, RELATIVE = 3, RESET = 4, MENU_CLICK = 5;
    private final Activity activity;
    private final FrameLayout overlay;
    private float lastX, lastY;
    private int pointer = -1;

    GameControls(Activity activity, FrameLayout overlay, SurfaceView game) {
        this.activity = activity;
        this.overlay = overlay;
        game.setOnTouchListener((view, event) -> look(event));
        overlay.setMotionEventSplittingEnabled(true);
        overlay.post(() -> {
            if (activity.isDestroyed()) return;
            int unit = Math.max(36, (int)(overlay.getHeight() * .115f));
            key("Esc", KEY, 256, .06f, .10f, unit);
            key("背包", KEY, 69, .77f, .86f, unit);
            key("疾跑", KEY, 341, .78f, .49f, unit);
            key("攻击", BUTTON, 0, .85f, .65f, unit);
            key("交互", BUTTON, 1, .95f, .50f, unit);
            key("跳跃", KEY, 32, .86f, .86f, unit);
            key("潜行", KEY, 340, .95f, .86f, unit);
            place(new Stick(), .16f, .73f, unit * 2);
        });
    }

    private void place(View view, float x, float y, int size) {
        FrameLayout.LayoutParams params = new FrameLayout.LayoutParams(size, size);
        params.leftMargin = (int)(x * overlay.getWidth()) - size / 2;
        params.topMargin = (int)(y * overlay.getHeight()) - size / 2;
        overlay.addView(view, params);
    }

    private void key(String label, int kind, int code, float x, float y, int size) {
        TextView view = new TextView(activity);
        GradientDrawable background = new GradientDrawable();
        background.setColor(0xaa28534c);
        background.setStroke(2, 0xff94c7b4);
        background.setCornerRadius(size * .3f);
        view.setBackground(background);
        view.setTextColor(0xffffffff);
        view.setText(label);
        view.setGravity(Gravity.CENTER);
        view.setOnTouchListener((v, event) -> {
            switch (event.getActionMasked()) {
                case MotionEvent.ACTION_DOWN: send(kind, code, 1, 0); v.setAlpha(.75f); break;
                case MotionEvent.ACTION_CANCEL:
                case MotionEvent.ACTION_UP: send(kind, code, 0, 0); v.setAlpha(1); break;
            }
            return true;
        });
        place(view, x, y, size);
    }

    private boolean look(MotionEvent event) {
        int action = event.getActionMasked();
        if (action == MotionEvent.ACTION_DOWN) {
            pointer = event.getPointerId(0);
            lastX = event.getX();
            lastY = event.getY();
            send(ABSOLUTE, 0, lastX, lastY);
            send(MENU_CLICK, 0, 1, 0);
        } else if (action == MotionEvent.ACTION_MOVE) {
            int index = event.findPointerIndex(pointer);
            if (index < 0) return true;
            float x = event.getX(index), y = event.getY(index);
            send(ABSOLUTE, 0, x, y);
            send(RELATIVE, 0, x - lastX, y - lastY);
            lastX = x;
            lastY = y;
        } else if (action == MotionEvent.ACTION_CANCEL || action == MotionEvent.ACTION_UP ||
                (action == MotionEvent.ACTION_POINTER_UP && event.getPointerId(event.getActionIndex()) == pointer)) {
            send(MENU_CLICK, 0, 0, 0);
            pointer = -1;
        }
        return true;
    }

    void release() {
        pointer = -1;
        send(RESET, 0, 0, 0);
    }

    private final class Stick extends View {
        final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        final int[] keys = {65, 68, 87, 83};
        final boolean[] down = new boolean[4];
        float x, y;
        Stick() { super(activity); setContentDescription("移动摇杆"); }
        @Override public boolean onTouchEvent(MotionEvent e) {
            float radius = getWidth() / 2f;
            if (e.getActionMasked() == MotionEvent.ACTION_UP || e.getActionMasked() == MotionEvent.ACTION_CANCEL) {
                x = y = 0;
            } else {
                x = (e.getX() - radius) / radius;
                y = (e.getY() - radius) / radius;
                float scale = Math.max(1, (float)Math.hypot(x,y));
                x /= scale;
                y /= scale;
            }
            boolean[] active = {x < -.25f, x > .25f, y < -.25f, y > .25f};
            for (int i = 0; i < keys.length; i++) {
                if (active[i] != down[i]) send(KEY, keys[i], active[i] ? 1 : 0, 0);
                down[i] = active[i];
            }
            invalidate();
            return true;
        }
        @Override protected void onDraw(Canvas c) {
            float radius = getWidth() / 2f;
            paint.setColor(0x88406d60);
            c.drawCircle(radius, radius, radius, paint);
            paint.setColor(0xdd83b4a3);
            c.drawCircle(radius + x*radius*.6f, radius + y*radius*.6f, radius*.35f, paint);
        }
    }
}
