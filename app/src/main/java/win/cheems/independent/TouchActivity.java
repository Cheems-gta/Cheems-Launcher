package win.cheems.independent;

import android.app.Activity;
import android.os.Bundle;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.View;

public final class TouchActivity extends Activity {
    private Pad pad;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN
                | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
        pad = new Pad();
        setContentView(pad);
    }

    @Override protected void onPause() {
        pad.release();
        super.onPause();
    }

    final class Pad extends View {
        final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        int stick = -1, jump = -1, attack = -1;
        float dx, dy, x = .5f, y = .45f;
        long lastFrame, jumpedAt = -1000, attackedAt = -1000;

        final String[] names = {"Esc", "键盘", "疾跑", "交互", "背包", "潜行", "跳跃", "攻击"};
        final float[] keyX = {.08f, .30f, .78f, .95f, .78f, .95f, .86f, .86f};
        final float[] keyY = {.09f, .09f, .48f, .51f, .88f, .88f, .88f, .65f};
        final int[] owners = new int[names.length];
        boolean bag, lit;
        float jumpY() { return getHeight() * keyY[6]; }
        float attackY() { return getHeight() * keyY[7]; }

        Pad() {
            super(TouchActivity.this);
            java.util.Arrays.fill(owners, -1);
            setContentDescription("虚拟按键练习区");
        }

        float radius() { return Math.min(getHeight() * .16f, getWidth() * .09f); }
        float stickX() { return getWidth() * .17f; }
        float baseY() { return getHeight() * .73f; }
        float actionX(boolean jumping) { return getWidth() * keyX[jumping ? 6 : 7]; }

        void release() {
            java.util.Arrays.fill(owners, -1);
            stick = jump = attack = -1;
            dx = dy = 0;
            lastFrame = 0;
            invalidate();
        }

        @Override public void onWindowFocusChanged(boolean focus) {
            super.onWindowFocusChanged(focus);
            if (!focus) release();
        }

        @Override public boolean onTouchEvent(MotionEvent event) {
            int action = event.getActionMasked(), index = event.getActionIndex();
            int id = event.getPointerId(index);
            if (action == MotionEvent.ACTION_CANCEL) {
                release();
                return true;
            }
            if (action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_POINTER_DOWN) {
                float px = event.getX(index), py = event.getY(index) - baseY();
                if (stick == -1 && Math.hypot(px - stickX(), py) <= radius()) stick = id;
                else {
                    for (int k = 0; k < names.length; k++) {
                        if (owners[k] >= 0 || !bounds(k).contains(px, event.getY(index))) continue;
                        owners[k] = id;
                        switch (k) {
                            case 0: if (bag) bag = false; else finish(); break;
                            case 1:
                                android.widget.EditText input = new android.widget.EditText(TouchActivity.this);
                                android.app.AlertDialog dialog = new android.app.AlertDialog.Builder(TouchActivity.this)
                                        .setTitle("键盘输入练习").setView(input).setPositiveButton("完成", null).create();
                                input.requestFocus();
                                dialog.setOnShowListener(d -> ((android.view.inputmethod.InputMethodManager)
                                        getSystemService(INPUT_METHOD_SERVICE)).showSoftInput(input, 1));
                                dialog.show();
                                break;
                            case 3: lit = !lit; break;
                            case 4: bag = !bag; break;
                            case 6: jump = id; jumpedAt = SystemClock.uptimeMillis(); break;
                            case 7: attack = id; attackedAt = SystemClock.uptimeMillis(); break;
                        }
                        break;
                    }
                }
            }
            if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_POINTER_UP) {
                for (int k = 0; k < owners.length; k++) if (owners[k] == id) owners[k] = -1;
                if (stick == id) { stick = -1; dx = dy = 0; }
                if (jump == id) jump = -1;
                if (attack == id) attack = -1;
            }
            int owner = stick >= 0 ? event.findPointerIndex(stick) : -1;
            if (stick >= 0 && owner >= 0 && radius() > 0) {
                float ax = (event.getX(owner) - stickX()) / radius();
                float ay = (event.getY(owner) - baseY()) / radius();
                float distance = (float)Math.hypot(ax, ay);
                dx = distance < .12f ? 0 : ax / Math.max(1, distance);
                dy = distance < .12f ? 0 : ay / Math.max(1, distance);
            }
            invalidate();
            return true;
        }

        void circle(Canvas c, float cx, float cy, float r, int color) {
            paint.setColor(color);
            c.drawCircle(cx, cy, r, paint);
        }

        void label(Canvas c, String text, float cx, float cy, float size, int color) {
            paint.setColor(color);
            paint.setTextSize(size);
            paint.setTextAlign(Paint.Align.CENTER);
            c.drawText(text, cx, cy - (paint.ascent() + paint.descent()) / 2, paint);
        }

        android.graphics.RectF bounds(int k) {
            float half = Math.min(getHeight() * .055f, getWidth() * .036f);
            float cx = getWidth() * keyX[k], cy = getHeight() * keyY[k];
            return new android.graphics.RectF(cx-half, cy-half, cx+half, cy+half);
        }

        @Override protected void onDraw(Canvas c) {
            long now = SystemClock.uptimeMillis();
            float dt = lastFrame == 0 ? 0 : Math.min(now - lastFrame, 40) / 1000f;
            lastFrame = now;
            float r = radius();
            float speed = owners[5] >= 0 ? 1 : owners[2] >= 0 ? 5 : 3;
            x = Math.max(.04f, Math.min(.96f, x + dx * dt * r * speed / getWidth()));
            y = Math.max(.20f, Math.min(.89f, y + dy * dt * r * speed / getHeight()));
            c.drawColor(lit ? 0xff58746b : 0xff354b46);
            label(c, "触控练习", getWidth()/2f, r*.55f, r*.38f, 0xffeffaf4);
            float cx = x * getWidth(), cy = y * getHeight();
            float t = Math.min(1, (now - jumpedAt)/480f);
            float lift = 4*t*(1-t)*r*.75f;
            circle(c, cx, cy, r*.19f, 0xffa8bcb1);
            if (now - attackedAt < 280) circle(c, cx, cy-lift, r*.48f, 0xffffc76a);
            circle(c, cx, cy-lift, r*.22f, 0xff9fe6bf);
            circle(c, stickX(), baseY(), r, 0x99406d60);
            circle(c, stickX()+dx*r*.58f, baseY()+dy*r*.58f, r*.38f, 0xff83b4a3);
            if (bag) {
                label(c, "背包 · 练习", getWidth()*.5f, getHeight()*.36f, r*.34f, 0xffffffff);
                float slot = r*.43f;
                paint.setColor(0xffa7b8ad);
                for (int n=0; n<9; n++) {
                    float left = getWidth()*.5f + (n-4.5f)*slot;
                    c.drawRect(left, getHeight()*.42f, left+slot-2, getHeight()*.42f+slot, paint);
                }
            }
            for (int k=0; k<names.length; k++) {
                android.graphics.RectF box = bounds(k);
                float corner = box.height()*.35f;
                paint.setColor(owners[k]>=0 ? 0xeb538575 : 0xb827574e);
                c.drawRoundRect(box, corner, corner, paint);
                paint.setColor(0xff94c7b4);
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(Math.max(1, box.height()*.025f));
                c.drawRoundRect(box, corner, corner, paint);
                paint.setStyle(Paint.Style.FILL);
                label(c, names[k], box.centerX(), box.centerY(), box.height()*.33f, 0xfff5fff9);
            }
            if (dx != 0 || dy != 0 || t < 1 || now-attackedAt < 280) postInvalidateOnAnimation();
        }
    }
}
