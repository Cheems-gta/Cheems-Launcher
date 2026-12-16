package win.cheems.probe;

import android.app.Instrumentation;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.MotionEvent;

/** Two actual touch pointers on the 1280x720 disposable test emulator. */
public class TouchProbe extends Instrumentation {
    long start;
    private void touch(int action, int count, float y) {
        MotionEvent.PointerProperties[] props = new MotionEvent.PointerProperties[2];
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[2];
        for (int i=0; i<2; i++) {
            props[i]=new MotionEvent.PointerProperties();
            props[i].id=i;
            props[i].toolType=MotionEvent.TOOL_TYPE_FINGER;
            coords[i]=new MotionEvent.PointerCoords();
            coords[i].pressure=1;
            coords[i].size=.05f;
            coords[i].x=i==0?218:998;
            coords[i].y=i==0?y:346;
        }
        MotionEvent event=MotionEvent.obtain(start,SystemClock.uptimeMillis(), action,count,props,coords,
                0,0,1f,1f,0,0,InputDevice.SOURCE_TOUCHSCREEN,0);
        try {
            if (!getUiAutomation().injectInputEvent(event,true)) throw new AssertionError("touch dispatch failed");
        } finally {event.recycle();}
    }
    @Override public void onCreate(Bundle args) { super.onCreate(args); start(); }
    @Override public void onStart() {
        getUiAutomation();
        start=SystemClock.uptimeMillis();
        touch(MotionEvent.ACTION_DOWN,1,526);
        touch(MotionEvent.ACTION_MOVE,1,450);
        SystemClock.sleep(180);
        touch(MotionEvent.ACTION_POINTER_DOWN | (1<<8),2,450);
        SystemClock.sleep(4400);
        touch(MotionEvent.ACTION_POINTER_UP | (1<<8),2,450);
        touch(MotionEvent.ACTION_UP,1,450);
        Bundle out=new Bundle();
        out.putString("result","two pointers released");
        finish(-1,out);
    }
}
