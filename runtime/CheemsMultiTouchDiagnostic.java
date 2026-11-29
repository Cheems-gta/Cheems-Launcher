package net.kdt.pojavlaunch;

import android.os.SystemClock;
import android.view.InputDevice;
import android.view.MotionEvent;
import android.widget.FrameLayout;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import org.lwjgl.glfw.CallbackBridge;

// Fixed synthetic Android MotionEvents on the real view hierarchy, debug
// diagnostic only. No direct GLFW calls or external input-command interface.
final class CheemsMultiTouchDiagnostic {
    private final FrameLayout root;
    private final CheemsTouchControls controls;
    private final File cache;
    private final long deadline;
    private long downTime;
    private int step;

    CheemsMultiTouchDiagnostic(FrameLayout root, CheemsTouchControls controls, File cache) {
        this.root = root;
        this.controls = controls;
        this.cache = cache;
        deadline = SystemClock.uptimeMillis() + 240000;
    }

    void awaitRequest() {
        if (!BuildConfig.DEBUG || !root.isAttachedToWindow() ||
                SystemClock.uptimeMillis() >= deadline) return;
        if (!new File(cache, "cheems-multitouch-request.txt").isFile() ||
                !root.hasWindowFocus() || !CallbackBridge.isGrabbing()) {
            root.postDelayed(this::awaitRequest, 100);
            return;
        }
        next();
    }

    private void next() {
        if (!root.isAttachedToWindow() || !root.hasWindowFocus() ||
                !CallbackBridge.isGrabbing()) {
            controls.releaseAll();
            android.util.Log.e("CheemsProbe", "Multi-touch diagnostic lost focus or grab");
            return;
        }
        try {
            switch (step++) {
                case 0:
                    downTime = SystemClock.uptimeMillis();
                    send(MotionEvent.ACTION_DOWN, 0, 1, .48f, .45f);
                    break;
                case 1: send(MotionEvent.ACTION_POINTER_DOWN, 1, 2, .48f, .45f); break;
                case 2: send(MotionEvent.ACTION_MOVE, 0, 2, .54f, .49f); break;
                case 3: send(MotionEvent.ACTION_POINTER_DOWN, 2, 3, .54f, .49f); break;
                case 4: send(MotionEvent.ACTION_MOVE, 0, 3, .61f, .54f); break;
                case 5: send(MotionEvent.ACTION_POINTER_UP, 2, 3, .61f, .54f); break;
                case 6: send(MotionEvent.ACTION_POINTER_UP, 1, 2, .61f, .54f); break;
                case 7: send(MotionEvent.ACTION_UP, 0, 1, .61f, .54f); break;
                case 8:
                    downTime = SystemClock.uptimeMillis();
                    send(MotionEvent.ACTION_DOWN, 0, 1, .48f, .45f);
                    break;
                case 9: send(MotionEvent.ACTION_CANCEL, 0, 1, .48f, .45f); break;
                default:
                    Files.write(new File(cache,"cheems-multitouch-dispatched.txt").toPath(),
                        "DISPATCHED".getBytes(StandardCharsets.US_ASCII));
                    android.util.Log.i("CheemsProbe","Synthetic multi-pointer view dispatch complete");
                    return;
            }
            root.postDelayed(this::next, 280);
        } catch (Exception e) {
            controls.releaseAll();
            android.util.Log.e("CheemsProbe","Multi-touch diagnostic failed",e);
        }
    }

    private void send(int action, int index, int count, float lookX, float lookY) {
        MotionEvent.PointerProperties[] properties = new MotionEvent.PointerProperties[count];
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[count];
        float[] xs = {.15f,lookX,.92f};
        float[] ys = {.58f,lookY,.77f};
        for (int i=0;i<count;i++) {
            properties[i] = new MotionEvent.PointerProperties();
            properties[i].id = 3+i*4; // Distinct, non-sequential pointer IDs.
            properties[i].toolType = MotionEvent.TOOL_TYPE_FINGER;
            coords[i] = new MotionEvent.PointerCoords();
            coords[i].x = controls.getLeft()+xs[i]*controls.getWidth();
            coords[i].y = controls.getTop()+ys[i]*controls.getHeight();
            coords[i].pressure = 1;
            coords[i].size = .1f;
        }
        int encoded = action;
        if (action == MotionEvent.ACTION_POINTER_DOWN || action == MotionEvent.ACTION_POINTER_UP)
            encoded |= index << MotionEvent.ACTION_POINTER_INDEX_SHIFT;
        MotionEvent event = MotionEvent.obtain(downTime,SystemClock.uptimeMillis(),
            encoded,count,properties,coords,0,0,1,1,0,0,InputDevice.SOURCE_TOUCHSCREEN,0);
        try {
            if (!root.dispatchTouchEvent(event))
                throw new IllegalStateException("View hierarchy rejected " + MotionEvent.actionToString(encoded));
        } finally {
            event.recycle();
        }
    }
}
