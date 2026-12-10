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

        Pad() {
            super(TouchActivity.this);
            setContentDescription("虚拟按键练习区");
        }

        float radius() { return Math.min(getHeight() * .16f, getWidth() * .09f); }
        float stickX() { return getWidth() * .17f; }
        float baseY() { return getHeight() * .73f; }
        float actionX(boolean jumping) { return getWidth() * (jumping ? .85f : .69f); }

        void release() {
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
                else if (jump == -1 && Math.hypot(px - actionX(true), py) <= radius() * .72f) {
                    jump = id;
                    jumpedAt = SystemClock.uptimeMillis();
                } else if (attack == -1 && Math.hypot(px - actionX(false), py) <= radius() * .72f) {
                    attack = id;
                    attackedAt = SystemClock.uptimeMillis();
                }
            }
            if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_POINTER_UP) {
                if (stick == id) { stick = -1; dx = dy = 0; }
                if (jump == id) jump = -1;
                if (attack == id) attack = -1;
            }
            int owner = event.findPointerIndex(stick);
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

        @Override protected void onDraw(Canvas c) {
            long now = SystemClock.uptimeMillis();
            float dt = lastFrame == 0 ? 0 : Math.min(now - lastFrame, 40) / 1000f;
            lastFrame = now;
            float r = radius();
            x = Math.max(.04f, Math.min(.96f, x + dx * dt * r * 3 / getWidth()));
            y = Math.max(.20f, Math.min(.89f, y + dy * dt * r * 3 / getHeight()));
            c.drawColor(0xffecf4ed);
            label(c, "虚拟按键练习", getWidth()/2f, r*.55f, r*.44f, 0xff204b3c);
            float cx = x * getWidth(), cy = y * getHeight();
            float t = Math.min(1, (now - jumpedAt)/480f);
            float lift = 4*t*(1-t)*r*.75f;
            circle(c, cx, cy, r*.19f, 0xffa8bcb1);
            if (now - attackedAt < 280) circle(c, cx, cy-lift, r*.48f, 0xffffc76a);
            circle(c, cx, cy-lift, r*.22f, 0xff246c52);
            circle(c, stickX(), baseY(), r, 0xffacc9b9);
            circle(c, stickX()+dx*r*.58f, baseY()+dy*r*.58f, r*.38f, 0xff386751);
            for (int i=0; i<2; i++) {
                boolean jumping = i==0;
                float bx = actionX(jumping);
                circle(c, bx, baseY(), r*.72f, (jumping ? jump : attack)>=0 ? 0xff337b59 : 0xff34574b);
                label(c, jumping ? "跳跃" : "攻击", bx, baseY(), r*.37f, 0xffffffff);
            }
            if (dx != 0 || dy != 0 || t < 1 || now-attackedAt < 280) postInvalidateOnAnimation();
        }
    }
}
