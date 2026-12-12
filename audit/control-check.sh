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
tar xzf "$archive" -C "$work"
src=$work/glfw-3.4/src
# Unused JNI calling convention types for this Linux-only harness.
cat > "$work/jni.h" <<'HEADER'
#define JNIEXPORT
#define JNICALL
typedef void JNIEnv;
typedef void *jclass;
typedef int jint;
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
static void send_event(int kind,float x,float y) {
    Java_win_cheems_independent_GameControls_send(NULL,NULL,kind,0,x,y);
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
    return 0;
}
TEST
cc -std=gnu11 -ffunction-sections -fdata-sections -Wl,--gc-sections -I"$src" -I"$work" -Iruntime "$work/control.c" "$src/input.c" "$src/null_window.c" "$src/window.c" "$src/monitor.c" -lm -pthread -o "$work/check"
"$work/check"
echo "GLFW first position, repeated taps, scaling, grab and release passed"
