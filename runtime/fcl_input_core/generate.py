#!/usr/bin/env python3
"""Extract actual GPL-3.0 FCL input methods from a pinned checkout and adapt their interfaces."""
from pathlib import Path
import subprocess
import sys
import json

PIN = "0f94228eb3167dfe179c9ac8dbb094666a548f72"
root = Path(sys.argv[1])
target = Path(sys.argv[2])
if subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip() != PIN:
    raise SystemExit("FCL source revision mismatch")
view = root / "FCL/src/main/java/com/tungsten/fcl/control/view"
direction = (view / "ControlDirection.java").read_text(encoding="utf-8")
button = (view / "ControlButton.java").read_text(encoding="utf-8")
pad = (view / "TouchPad.java").read_text(encoding="utf-8")

def block(source, anchor):
    start = source.index(anchor)
    opening = source.index("{", start)
    depth = 0
    for i in range(opening, len(source)):
        if source[i] == "{":
            depth += 1
        elif source[i] == "}":
            depth -= 1
            if depth == 0:
                return source[start:i + 1]
    raise ValueError(anchor)

def change(source, old, new, count=1):
    if source.count(old) != count:
        raise ValueError("FCL source changed: " + old)
    return source.replace(old, new)

angles = direction[direction.index("private static final double ANGLE_0"):direction.index("private BooleanProperty visibilityProperty;")].strip()
enum = block(direction, "public enum Direction")
angle_method = block(direction, "private void handleAngleEvent(double angle)")
angle_method = change(angle_method, "if (menu != null)", "if (true)")
key_method = block(button, "private void handleKeyEvent(ButtonEventData.Event event, boolean press)")
key_method = change(key_method, "ButtonEventData.Event event", "java.util.List<Integer> keys")
key_method = change(key_method, "event.outputKeycodesList()", "keys", 2)
key_method = change(key_method, "menu.getInput().sendKeyEvent(keycode, press);", "sink.send(keycode, press);")
click_section = pad[pad.index("if (gameMenu.getMenuSetting().getMouseMoveMode() == MouseMoveMode.CLICK)"): ]
click_switch = block(click_section, "switch (event.getActionMasked())")
click_switch = change(click_switch, "event.getActionMasked()", "action")
for name, number in (("ACTION_DOWN", 0), ("ACTION_UP", 1), ("ACTION_CANCEL", 3)):
    click_switch = change(click_switch, "MotionEvent." + name, str(number))
for state in ("true", "false"):
    click_switch = change(click_switch,
        "Choreographer.getInstance().postFrameCallbackDelayed(frameTimeNanos -> gameMenu.getInput().sendKeyEvent(FCLInput.MOUSE_LEFT, " + state + "), 33);",
        "scheduler.schedule(" + state + ", 33);")
header = """// SPDX-License-Identifier: GPL-3.0-only
// Derived from Fold Craft Launcher, FCL-Team and contributors.
// Source: https://github.com/FCL-Team/FoldCraftLauncher/tree/""" + PIN + """
// ControlButton.java, ControlDirection.java, TouchPad.java.
// Interface adaptations only: GLFW key sink, angle mask and scheduling callback.
package net.kdt.pojavlaunch;

final class FclInputCore {
    interface KeySink { void send(int key, boolean pressed); }
    interface ClickScheduler { void schedule(boolean pressed, int delayMillis); }

    static final class DirectionOutput {
"""
body = angles + "\n" + enum + """
        private Direction tempDirection = Direction.DIRECTION_CENTER;
        private int mask;
        int update(double dx, double dy) {
            if (dx == 0 && dy == 0) return reset();
            double angle = Math.toDegrees(Math.atan2(dy, dx));
            if (angle < 0) angle += 360;
            handleAngleEvent(angle);
            return mask;
        }
        int reset() {
            tempDirection = Direction.DIRECTION_CENTER;
            return mask = 0;
        }
        private void handleMoveEvent(boolean up, boolean down, boolean left, boolean right) {
            mask = (up ? 1 : 0) | (right ? 2 : 0) | (down ? 4 : 0) | (left ? 8 : 0);
        }
""" + angle_method + """
    }

    static final class KeyOutput {
        private final KeySink sink;
        private boolean keycodeOutputting = false;
        KeyOutput(KeySink sink) { this.sink = sink; }
        void set(java.util.List<Integer> keys, boolean pressed) {
            handleKeyEvent(keys, pressed);
        }
""" + key_method + """
    }

    static void click(int action, ClickScheduler scheduler) {
""" + click_switch + """
    }
}
"""
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text(header + body, encoding="utf-8")
print("Generated actual FCL-derived input methods from", PIN)

# Retain FCL's actual GradientDrawable setter sequence and units, while
# replacing its JavaFX style properties with a validated JSON adapter.
style_method = block(button, "private void refreshStyle(ControlButtonData data)")
normal_lines = style_method[style_method.index("drawableNormal = new GradientDrawable();"):style_method.index("drawablePressed = new GradientDrawable();")].strip()
normal_lines = normal_lines.replace("drawableNormal", "drawable")
normal_lines = normal_lines.replace("ConvertUtils.dip2px(getContext(),", "dp(context,")
for prop, idx in (("CornerRadius",4), ("StrokeWidth",3), ("StrokeColor",2), ("FillColor",5)):
    normal_lines = change(normal_lines, "data.getStyle().get" + prop + "()", "values[offset+" + str(idx) + "]")
keys = ["textColor","textSize","strokeColor","strokeWidth","cornerRadius","fillColor"]
keys += [k+"Pressed" for k in keys]
default_layout = json.loads((root / "FCL/src/main/assets/controllers/00000000.json").read_text(encoding="utf-8"))
default_style = default_layout["buttonStyles"][0]
defaults = ",".join(str(default_style[k]) for k in keys)
names = ",".join('"' + k + '"' for k in keys)
style_source = """// SPDX-License-Identifier: GPL-3.0-only
// FCL-Team and contributors; adapted ControlButton.refreshStyle.
// Default controller by Tungsten; pinned source: """ + PIN + """
package net.kdt.pojavlaunch;

import android.content.Context;
import android.graphics.drawable.GradientDrawable;
import android.util.TypedValue;
import org.json.JSONObject;

final class FclButtonStyle {
    private static final String[] KEYS = {""" + names + """};
    static int[] defaults() { return new int[]{""" + defaults + """}; }
    static int[] parse(JSONObject json) {
        int[] values=defaults();
        if(json==null)return values;
        for(int i=0;i<KEYS.length;i++){
            Object raw=json.opt(KEYS[i]);
            if(!(raw instanceof Integer) && !(raw instanceof Long))continue;
            long n=((Number)raw).longValue();
            int field=i%6;
            if(field==0||field==2||field==5){
                if(n>=Integer.MIN_VALUE&&n<=0xffffffffL)values[i]=(int)n;
            }else if(field==1)values[i]=(int)Math.max(1,Math.min(96,n));
            else values[i]=(int)Math.max(0,Math.min(1000,n));
        }
        return values;
    }
    private static int dp(Context context,float value){
        return Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP,value,context.getResources().getDisplayMetrics()));
    }
    static int textColor(int[] values,boolean pressed){return values[pressed?6:0];}
    static float textPixels(Context context,int[] values,boolean pressed){
        return TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP,values[pressed?7:1],context.getResources().getDisplayMetrics());
    }
    static GradientDrawable drawable(Context context,int[] values,boolean pressed){
        int offset=pressed?6:0;
        GradientDrawable drawable;
""" + normal_lines + """
        return drawable;
    }
}
"""
target.with_name("FclButtonStyle.java").write_text(style_source,encoding="utf-8")
print("Generated FCL button drawable code and upstream default style")
