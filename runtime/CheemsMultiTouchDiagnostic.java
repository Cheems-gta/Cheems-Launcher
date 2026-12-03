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
    private float stickDx=0,stickDy=-.72f;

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
                case 2: stickDx=.55f;stickDy=-.55f;send(MotionEvent.ACTION_MOVE, 0, 2, .54f, .49f); break;
                case 3: send(MotionEvent.ACTION_POINTER_DOWN, 2, 3, .54f, .49f); break;
                case 4: send(MotionEvent.ACTION_MOVE, 0, 3, .61f, .54f); break;
                case 5: send(MotionEvent.ACTION_POINTER_UP, 2, 3, .61f, .54f); break;
                case 6: send(MotionEvent.ACTION_POINTER_UP, 1, 2, .61f, .54f); break;
                case 7: stickDx=0;stickDy=-.72f;send(MotionEvent.ACTION_MOVE, 0, 1, .61f, .54f); break;
                case 8: send(MotionEvent.ACTION_UP, 0, 1, .61f, .54f); break;
                case 9:
                    controls.applyLayout("[{\"label\":\"WASD\",\"action\":\"WASD\",\"mode\":\"direction\",\"x\":0.30,\"y\":0.55,\"size\":1,\"fclWidth\":0.15,\"fclHeight\":0.30}]");
                    if(Math.abs(controls.joystickCenterX()/controls.getWidth()-.30f)>.01f ||
                        Math.abs(controls.joystickCenterY()/controls.getHeight()-.55f)>.01f ||
                        Math.abs(controls.joystickRadius()/controls.getHeight()-.15f)>.01f)
                        throw new IllegalStateException("Imported direction geometry mismatch");
                    downTime = SystemClock.uptimeMillis();
                    send(MotionEvent.ACTION_DOWN, 0, 1, .48f, .45f);
                    break;
                case 10: send(MotionEvent.ACTION_CANCEL, 0, 1, .48f, .45f); break;
                case 11:
                    downTime=SystemClock.uptimeMillis();
                    stickDx=0;stickDy=0;
                    send(MotionEvent.ACTION_DOWN, 0, 1, .48f, .45f);break;
                case 12: stickDx=-.72f;send(MotionEvent.ACTION_MOVE, 0, 1, .48f, .45f);break;
                case 13: stickDx=0;stickDy=.72f;send(MotionEvent.ACTION_MOVE, 0, 1, .48f, .45f);break;
                case 14: stickDy=0;send(MotionEvent.ACTION_MOVE, 0, 1, .48f, .45f);break;
                case 15: send(MotionEvent.ACTION_UP, 0, 1, .48f, .45f);break;
                case 16:
                    // Same JSON parser and overlay as the saved game layout.
                    controls.applyLayout("[{\"id\":\"custom\",\"label\":\"CTRL+Q\",\"action\":\"CTRL+Q\",\"mode\":\"key\",\"x\":0.70,\"y\":0.24,\"size\":1,\"fclWidth\":0.32,\"fclHeight\":0.10,\"groupId\":\"extra\",\"groupVisible\":false},{\"label\":\"show\",\"action\":\"GROUP\",\"mode\":\"key\",\"x\":0.30,\"y\":0.24,\"size\":1,\"groupBindings\":[\"extra:show\"]}]");
                    downTime=SystemClock.uptimeMillis();
                    if(controls.groupIsVisible("extra"))throw new IllegalStateException("FCL hidden group initially visible");
                    customTap(MotionEvent.ACTION_DOWN,.30f);
                    if(!controls.groupIsVisible("extra"))throw new IllegalStateException("FCL group show failed");
                    break;
                case 17: customTap(MotionEvent.ACTION_UP,.30f);break;
                case 18:
                    downTime=SystemClock.uptimeMillis();
                    customTap(MotionEvent.ACTION_DOWN,.82f);break;
                case 19: customTap(MotionEvent.ACTION_UP,.82f);break;
                case 20:
                    controls.applyLayout("[{\"label\":\"+\",\"action\":\"SCROLL_UP\",\"mode\":\"key\",\"x\":0.4,\"y\":0.24,\"size\":1},{\"label\":\"-\",\"action\":\"SCROLL_DOWN\",\"mode\":\"key\",\"x\":0.6,\"y\":0.24,\"size\":1}]");
                    downTime=SystemClock.uptimeMillis();
                    customTap(MotionEvent.ACTION_DOWN,.40f);break;
                case 21: customTap(MotionEvent.ACTION_UP,.40f);break;
                case 22:
                    downTime=SystemClock.uptimeMillis();
                    customTap(MotionEvent.ACTION_DOWN,.60f);break;
                case 23: customTap(MotionEvent.ACTION_UP,.60f);break;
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

    private void customTap(int action,float x) {
        MotionEvent event=MotionEvent.obtain(downTime,SystemClock.uptimeMillis(),action,
            controls.getLeft()+controls.getWidth()*x,
            controls.getTop()+controls.getHeight()*.24f,0);
        event.setSource(InputDevice.SOURCE_TOUCHSCREEN);
        try {
            if(!root.dispatchTouchEvent(event))throw new IllegalStateException("Custom layout tap rejected");
        } finally {event.recycle();}
    }

    private void send(int action, int index, int count, float lookX, float lookY) {
        MotionEvent.PointerProperties[] properties = new MotionEvent.PointerProperties[count];
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[count];
        float[] xs = {(controls.joystickCenterX()+stickDx*controls.joystickRadius())/controls.getWidth(),lookX,.92f};
        float[] ys = {(controls.joystickCenterY()+stickDy*controls.joystickRadius())/controls.getHeight(),lookY,.77f};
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
