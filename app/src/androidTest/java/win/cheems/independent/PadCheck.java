package win.cheems.independent;

import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.ViewGroup;

public final class PadCheck extends Instrumentation {
    @Override public void onCreate(Bundle args) { super.onCreate(args); start(); }

    private static void send(TouchActivity.Pad pad, int action, int... ids) {
        MotionEvent.PointerProperties[] props = new MotionEvent.PointerProperties[ids.length];
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[ids.length];
        for (int i = 0; i < ids.length; i++) {
            props[i] = new MotionEvent.PointerProperties();
            props[i].id = ids[i];
            props[i].toolType = MotionEvent.TOOL_TYPE_FINGER;
            coords[i] = new MotionEvent.PointerCoords();
            coords[i].x = ids[i] == 4 ? pad.stickX()+pad.radius()*.7f : pad.actionX(ids[i]==7);
            coords[i].y = ids[i] == 4 ? pad.baseY() : ids[i] == 7 ? pad.jumpY() : pad.attackY();
        }
        long now = SystemClock.uptimeMillis();
        MotionEvent e = MotionEvent.obtain(now, now, action, ids.length, props, coords,
                0, 0, 1, 1, 0, 0, android.view.InputDevice.SOURCE_TOUCHSCREEN, 0);
        try { pad.dispatchTouchEvent(e); } finally { e.recycle(); }
    }

    @Override public void onStart() {
        Bundle result = new Bundle();
        try {
            TouchActivity activity = (TouchActivity)startActivitySync(new Intent(getTargetContext(), TouchActivity.class)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            waitForIdleSync();
            runOnMainSync(() -> {
                ViewGroup content = activity.findViewById(android.R.id.content);
                TouchActivity.Pad pad = (TouchActivity.Pad)content.getChildAt(0);
                send(pad, MotionEvent.ACTION_DOWN, 4);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (1<<8), 4, 7);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (2<<8), 4, 7, 9);
                if (pad.dx <= 0 || pad.jump != 7 || pad.attack != 9) throw new AssertionError("simultaneous press");
                send(pad, MotionEvent.ACTION_POINTER_UP | (1<<8), 4, 7, 9);
                if (pad.jump != -1 || pad.attack != 9 || pad.dx <= 0) throw new AssertionError("individual release");
                send(pad, MotionEvent.ACTION_CANCEL, 4, 9);
                if (pad.stick != -1 || pad.attack != -1 || pad.dx != 0) throw new AssertionError("cancel");
                activity.finish();
            });
            result.putString("result", "CHEEMS_PAD_OK");
            finish(-1, result);
        } catch (Throwable error) {
            result.putString("error", error.toString());
            finish(0, result);
        }
    }
}
