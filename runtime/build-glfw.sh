#!/usr/bin/env bash
set -euo pipefail
staging="$1"
ndk="$2"
abi="${3:-x86_64}"
archive="$staging/glfw.tar.gz"
curl -fLsS --retry 2 --max-time 90 https://codeload.github.com/glfw/glfw/tar.gz/refs/tags/3.4 -o "$archive"
printf '%s  %s\n' c038d34200234d071fae9345bc455e4a8f2f544ab60150765d7704e08f3dac01 "$archive" | sha256sum -c
tar -xzf "$archive" -C "$staging"
GLFW_SOURCE="$staging/glfw-3.4" python3 - <<'PY'
import os
from pathlib import Path
source = Path(os.environ["GLFW_SOURCE"]) / "src"
window = source / "null_window.c"
text = window.read_text()
text = text.replace('#include "internal.h"', '#include "internal.h"\n\n/* Cheems: bind the provided Android Surface instead of creating an offscreen context. */\nGLFWbool cheemsGlfwContext(_GLFWwindow*, const _GLFWctxconfig*);')
start = text.index('        if (ctxconfig->source == GLFW_NATIVE_CONTEXT_API')
end = text.index('        if (!_glfwRefreshContextAttribs', start)
text = text[:start] + '        if (!cheemsGlfwContext(window, ctxconfig))\n            return GLFW_FALSE;\n\n' + text[end:]
text = text.replace('void _glfwPollEventsNull(void)\n{\n}', 'void cheemsGlfwPollInput(void);\nvoid _glfwPollEventsNull(void)\n{\n    cheemsGlfwPollInput();\n}')
# Minecraft can request a desktop window size or fullscreen monitor mode.
# Android owns the buffer size of the one Surface supplied to the bridge.
for name in ("_glfwSetWindowSizeNull", "_glfwSetWindowMonitorNull"):
    begin = text.index("{", text.index("void " + name + "(")) + 1
    text = text[:begin] + "\n    if (cheemsGlfwHasSurface(window))\n        return;\n" + text[begin:]
text = text.replace("GLFWbool cheemsGlfwContext(_GLFWwindow*, const _GLFWctxconfig*);",
                    "GLFWbool cheemsGlfwContext(_GLFWwindow*, const _GLFWctxconfig*);\n"
                    "GLFWbool cheemsGlfwHasSurface(_GLFWwindow*);")
# LWJGL 3.4.1 clients request soft fullscreen and IME hooks. Android
# owns fullscreen and candidates. Keep callback lifetimes tied to GLFWwindow.
def patch_one(file, old, new):
    data = file.read_text()
    if data.count(old) != 1:
        raise RuntimeError(f"Unexpected GLFW source in {file}")
    file.write_text(data.replace(old, new))

window.write_text(text)
window = source / "window.c"
text = window.read_text()
hint = '        case GLFW_RESIZABLE:'
assert text.count(hint) == 3
window.write_text(text.replace(hint, '        case 0x20010: return; // GLFW_SOFT_FULLSCREEN\n' + hint, 1))
patch_one(source / 'init.c', '        case GLFW_JOYSTICK_HAT_BUTTONS:',
          '        case 0x50004: return; // GLFW_MANAGE_PREEDIT_CANDIDATE\n        case GLFW_JOYSTICK_HAT_BUTTONS:')
patch_one(source / 'internal.h', '    int                 cursorMode;', """
    int                 cursorMode;
    int                 cheemsIME, cheemsRect[4];
    void (*cheemsPreedit)(GLFWwindow*, int, unsigned int*, int, int*, int, int);
    void (*cheemsIMEStatus)(GLFWwindow*);
    void (*cheemsCandidates)(GLFWwindow*, int, int, int, int);""")
patch_one(source / 'input.c', '        case GLFW_CURSOR:\n            return window->cursorMode;',
          '        case 0x33007: return window->cheemsIME; // GLFW_IME\n        case GLFW_CURSOR:\n            return window->cursorMode;')
patch_one(source / 'input.c', '        case GLFW_CURSOR:\n        {', """
        case 0x33007:
            if (window->cheemsIME != !!value) {
                window->cheemsIME = !!value;
                if (window->cheemsIMEStatus) window->cheemsIMEStatus(handle);
            }
            return;
        case GLFW_CURSOR:
        {""")
PY
cp runtime/glfw-android.c runtime/glfw-surface.h "$staging/glfw-3.4/src/"
printf '\ntarget_sources(glfw PRIVATE glfw-android.c)\ntarget_link_libraries(glfw PRIVATE dl log)\n' >> "$staging/glfw-3.4/src/CMakeLists.txt"
cmake -S "$staging/glfw-3.4" -B "$staging/glfw-build" \
  -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI="$abi" -DANDROID_PLATFORM=26 -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON -DGLFW_BUILD_X11=OFF -DGLFW_BUILD_WAYLAND=OFF \
  -DGLFW_BUILD_DOCS=OFF -DGLFW_BUILD_TESTS=OFF -DGLFW_BUILD_EXAMPLES=OFF
cmake --build "$staging/glfw-build" --parallel 2
cp -L "$staging/glfw-build/src/libglfw.so" "$staging/graphics/libglfw.so"
