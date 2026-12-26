#!/usr/bin/env bash
# Run Cheems' native event queue against GLFW 3.4 input.c, without a GPU or JVM.
set -euo pipefail
work=$(mktemp -d)
trap 'python3 -c "import shutil,sys;shutil.rmtree(sys.argv[1])" "$work"' EXIT
archive=$work/glfw.tar.gz
if [[ $# -eq 1 ]]; then
    cp "$1" "$archive"
else
    curl -fsSL --retry 2 https://codeload.github.com/glfw/glfw/tar.gz/refs/tags/3.4 -o "$archive"
fi
printf '%s  %s\n' c038d34200234d071fae9345bc455e4a8f2f544ab60150765d7704e08f3dac01 "$archive" | sha256sum -c
tar xzf "$archive" -C "$work" glfw-3.4/src glfw-3.4/include
src=$work/glfw-3.4/src
# Reuse the Android build's GLFW source patch (including the window's IME fields).
sed -n '/^GLFW_SOURCE=.*python3 - /,/^PY$/p' runtime/build-glfw.sh | sed '1d;$d' |
    GLFW_SOURCE="$work/glfw-3.4" python3 -
# Minimal JNI types for this Linux-only harness.
cat > "$work/jni.h" <<'HEADER'
#include <stdint.h>
#define JNIEXPORT
#define JNICALL
#define JNI_FALSE 0
#define JNI_TRUE 1
typedef void JNIEnv;
typedef void *jclass;
typedef int jint;
typedef int64_t jlong;
typedef uint8_t jboolean;
typedef float jfloat;
HEADER
cat > "$work/control.c" <<'TEST'
#include "glfw-android.c"
#include <assert.h>
#include <stdlib.h>
_GLFWlibrary _glfw;
void _glfwInputError(int code,const char *format,...) { abort(); }

static int motions, presses, releases, focused, sizes;
static void dimensions(GLFWwindow *win,int w,int h) {
    assert(w==640 && h==360);
    ++sizes;
}
static void onFocus(GLFWwindow *win,int value) { focused = value; }
static double xpos, ypos;
static void move(GLFWwindow *win,double x,double y) {
    if (motions++ == 0) return; // Simulate first motion dropped after a mode change.
    xpos=x; ypos=y;
}
static void button(GLFWwindow *win,int key,int action,int mods) {
    assert(key == GLFW_MOUSE_BUTTON_LEFT);
    if (action == GLFW_PRESS) {
        assert(xpos == 407 && ypos == 303);
        ++presses;
    } else ++releases;
}
static int wheel[256], ticks;
static void scroll(GLFWwindow *win,double dx,double dy) {
    assert(dx == 0 && (dy == -1 || dy == 1));
    assert(ticks < 256);
    wheel[ticks++] = (int)dy;
}
static void enqueue(int kind,int code,float x,float y) {
    Java_win_cheems_independent_GameControls_send(NULL,NULL,kind,code,x,y);
}
static void send_event(int kind,float x,float y) {
    enqueue(kind,0,x,y);
    cheemsGlfwPollInput();
}
int main(void) {
    _GLFWwindow window = {0};
    window.null.visible = GLFW_TRUE;
    android_surface.width=640; android_surface.height=360;
    window.callbacks.size = window.callbacks.fbsize = dimensions;
    window.callbacks.focus = onFocus;
    window.callbacks.mouseButton = button;
    window.callbacks.cursorPos = move;
    window.callbacks.scroll = scroll;
    game_window = &window;
    android_surface.cursor_scale_x = android_surface.cursor_scale_y = 0.5;
    for (int i=0; i<4; ++i) {
        motions=0;
        xpos=ypos=-1;
        window.cursorMode = GLFW_CURSOR_NORMAL;
        if (i==2) window.virtualCursorPosX=406;
        send_event(8,814,606);
        assert(focused && sizes==2);
        assert(presses == i+1 && window.mouseButtons[0] == GLFW_PRESS);
        window.cursorMode = GLFW_CURSOR_DISABLED;
        send_event(5,0,0);
        assert(releases == i+1 && window.mouseButtons[0] == GLFW_RELEASE);
        send_event(8,814,606);
        send_event(5,0,0);
        assert(presses == i+1 && releases == i+1);
        send_event(4,0,0);
        assert(!focused);
    }
    // A fast menu swipe can arrive entirely between two render polls.
    window.cursorMode = GLFW_CURSOR_NORMAL;
    enqueue(2,0,430,326);
    enqueue(7,1,-1,0);
    enqueue(7,1,-1,0);
    enqueue(7,1,1,0);
    enqueue(7,0,1,0);
    assert(ticks == 0);
    cheemsGlfwPollInput();
    assert(ticks == 4 && wheel[0] == -1 && wheel[1] == -1 && wheel[2] == 1 && wheel[3] == 1);
    assert(xpos == 215 && ypos == 163 && presses == 4 && releases == 4);
    assert(!Java_win_cheems_independent_GameControls_isGrabbed(NULL,NULL));
    assert(Java_win_cheems_independent_GameControls_frameSize(NULL,NULL) == (((jlong)640 << 32) | 360));

    // The game can grab the mouse after enqueue. Drop stale menu scrolls only.
    ticks = 0;
    enqueue(7,1,-1,0);
    enqueue(7,0,1,0);
    enqueue(7,1,1,0);
    enqueue(7,0,-1,0);
    window.cursorMode = GLFW_CURSOR_DISABLED;
    cheemsGlfwPollInput();
    assert(Java_win_cheems_independent_GameControls_isGrabbed(NULL,NULL));
    assert(ticks == 2 && wheel[0] == 1 && wheel[1] == -1);
    window.cursorMode = GLFW_CURSOR_NORMAL;
    cheemsGlfwPollInput();
    assert(ticks == 2);

    // Exactly one full queue preserves every signed tick in order.
    ticks = 0;
    for (int i=0; i<256; ++i) enqueue(7,1,i%3 ? -1 : 1,0);
    cheemsGlfwPollInput();
    assert(ticks == 256);
    for (int i=0; i<256; ++i) assert(wheel[i] == (i%3 ? -1 : 1));

    // Overflow must release a held menu button, then dispatch the newest tick.
    ticks = 0;
    send_event(8,814,606);
    assert(presses == 5 && releases == 4);
    for (int i=0; i<256; ++i) enqueue(7,1,-1,0);
    enqueue(7,1,1,0);
    cheemsGlfwPollInput();
    assert(releases == 5 && window.mouseButtons[0] == GLFW_RELEASE);
    assert(ticks == 1 && wheel[0] == 1);
    return 0;
}
TEST
cc -std=gnu11 -ffunction-sections -fdata-sections -Wl,--gc-sections -I"$src" -I"$work" -Iruntime "$work/control.c" "$src/input.c" "$src/null_window.c" "$src/window.c" "$src/monitor.c" -lm -pthread -o "$work/check"
"$work/check"
echo "GLFW positioning, taps, grab/release, menu and hotbar scroll, queue pressure passed"
