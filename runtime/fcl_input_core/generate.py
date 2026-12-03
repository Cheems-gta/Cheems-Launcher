#!/usr/bin/env python3
"""Extract actual GPL-3.0 FCL input methods from a pinned checkout and adapt their interfaces."""
from pathlib import Path
import subprocess
import sys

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
