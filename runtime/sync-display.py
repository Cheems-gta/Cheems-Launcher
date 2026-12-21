"""Adapt the pinned LWJGL 2 shim before compiling it. Never modify a game jar."""
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text()
needle = '        Window.framebufferSizeCallback.invoke(Window.handle, x[0], y[0]);'
if text.count(needle) != 1:
    raise SystemExit('Unexpected LWJGLX framebuffer initialization')
path.write_text(text.replace(needle, needle + '''
        // Cheems Android: GLFW owns the actual drawable. The first frame is
        // drawn before processMessages() copies latestWidth into displayWidth.
        if (Boolean.getBoolean("cheems.syncLegacyDisplay") && x[0] > 0 && y[0] > 0) {
            displayWidth = latestWidth = x[0];
            displayHeight = latestHeight = y[0];
            mode = new DisplayMode(displayWidth, displayHeight);
            GL11.glViewport(0, 0, displayWidth, displayHeight);
        }'''))
