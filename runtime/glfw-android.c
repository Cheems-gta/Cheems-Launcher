/* Cheems Android surface adapter for the GLFW 3.4 Null platform. */
#include "internal.h"
#include "glfw-surface.h"

#ifdef __ANDROID__
#include <android/log.h>
#define INPUT_STATUS(...) __android_log_print(ANDROID_LOG_INFO, "CheemsInput", __VA_ARGS__)
#else
#define INPUT_STATUS(...) ((void)0)
#endif

static CheemsGlfwSurface android_surface;
static _GLFWwindow *game_window;
static GLFWbool menu_down, input_focus, size_sent;

/* Called on the embedded JVM's render thread before GLFW starts. */
GLFWAPI void cheemsGlfwAttach(const CheemsGlfwSurface *surface) {
    android_surface = surface ? *surface : (CheemsGlfwSurface){0};
    if (surface) glfwInitHint(GLFW_PLATFORM, GLFW_PLATFORM_NULL);
}

GLFWbool cheemsGlfwHasSurface(_GLFWwindow *window) {
    return game_window == window && android_surface.window != NULL;
}

static GLFWglproc get_proc_address(const char *name) {
    return android_surface.proc(android_surface.window, name);
}

static void make_current(_GLFWwindow *window) {
    if (!android_surface.bind(android_surface.window, window != NULL)) {
        _glfwInputError(GLFW_PLATFORM_ERROR, "Cheems: could not bind the Android context");
        return;
    }
    _glfwPlatformSetTls(&_glfw.contextSlot, window);
}

static void swap_buffers(_GLFWwindow *window) {
    (void)window;
    if (!android_surface.swap(android_surface.window)) {
        _glfwInputError(GLFW_PLATFORM_ERROR, "Cheems: could not present the Android surface");
    }
}

static void swap_interval(int interval) {
    android_surface.interval(android_surface.window, interval);
}

static int extension_supported(const char *extension) {
    (void)extension;
    // OpenGL extension discovery runs through the current context.
    return GLFW_FALSE;
}

static void release_window(_GLFWwindow *window) {
    if (game_window == window) game_window = NULL;
}

GLFWbool cheemsGlfwContext(_GLFWwindow *window, const _GLFWctxconfig *ctxconfig) {
    if (android_surface.window == NULL || game_window != NULL || ctxconfig->share != NULL) {
        _glfwInputError(GLFW_PLATFORM_ERROR, "Cheems: only one Android game window is available");
        return GLFW_FALSE;
    }
    game_window = window;
    size_sent = GLFW_FALSE;
    input_focus = GLFW_FALSE;
    menu_down = GLFW_FALSE;
    window->null.width = android_surface.width;
    window->null.height = android_surface.height;
    window->context.makeCurrent = make_current;
    window->context.swapBuffers = swap_buffers;
    window->context.swapInterval = swap_interval;
    window->context.extensionSupported = extension_supported;
    window->context.getProcAddress = get_proc_address;
    window->context.destroy = release_window;
    return GLFW_TRUE;
}

#include <jni.h>
#include <pthread.h>
#include <string.h>

/* Android writes touch events. Only the GLFW polling thread invokes the game's callbacks. */
typedef CheemsEvent TouchEvent;
static pthread_mutex_t input_lock = PTHREAD_MUTEX_INITIALIZER;
static TouchEvent input[256];
static int pending_count;
// The Android thread must never dereference GLFW's window. Publish only the
// cursor mode snapshot from the polling thread under the existing queue lock.
static int cursor_grabbed;
static jlong frame_size;

JNIEXPORT jlong JNICALL Java_win_cheems_independent_GameControls_frameSize(
        JNIEnv *env, jclass type) {
    (void)env;
    (void)type;
    pthread_mutex_lock(&input_lock);
    jlong size=frame_size;
    pthread_mutex_unlock(&input_lock);
    return size;
}

JNIEXPORT jboolean JNICALL Java_win_cheems_independent_GameControls_isGrabbed(
        JNIEnv *env, jclass type) {
    (void)env;
    (void)type;
    pthread_mutex_lock(&input_lock);
    int grabbed = cursor_grabbed;
    pthread_mutex_unlock(&input_lock);
    return grabbed ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT void JNICALL Java_win_cheems_independent_GameControls_send(
        JNIEnv *env, jclass type, jint kind, jint code, jfloat x, jfloat y) {
    (void)env;
    (void)type;
    pthread_mutex_lock(&input_lock);
    static int traced;
    if (kind == 8 && traced++ < 3) INPUT_STATUS("Touch submitted to GLFW");
    if (pending_count == 256) {
        pending_count = 1;
        input[0] = (TouchEvent){4, 0, 0, 0};
    }
    input[pending_count++] = (TouchEvent){kind, code, x, y};
    pthread_mutex_unlock(&input_lock);
}

GLFWAPI int cheemsTakeInput(CheemsEvent *events, int grabbed) {
    pthread_mutex_lock(&input_lock);
    frame_size = ((jlong)android_surface.width << 32) | (unsigned int)android_surface.height;
    cursor_grabbed = grabbed;
    int count = pending_count;
    memcpy(events, input, sizeof(TouchEvent) * count);
    pending_count = 0;
    pthread_mutex_unlock(&input_lock);
    return count;
}

static void point_at(double x, double y) {
    _glfwSetCursorPosNull(game_window, x, y);
    _glfwInputCursorPos(game_window, x, y);
}

void cheemsGlfwPollInput(void) {
    // Null windows have no OS resize events. Notify both callbacks after
    // registration so the client's GUI and mouse use the same logical area.
    if (!size_sent && game_window && game_window->callbacks.size && game_window->callbacks.fbsize) {
        size_sent = GLFW_TRUE;
        _glfwInputWindowSize(game_window, android_surface.width, android_surface.height);
        _glfwInputFramebufferSize(game_window, android_surface.width, android_surface.height);
    }
    TouchEvent events[256];
    int count = cheemsTakeInput(events, game_window && game_window->cursorMode == GLFW_CURSOR_DISABLED);

    for (int i = 0; i < count && game_window; i++) {
        TouchEvent e = events[i];
        // GLFW Null can focus a window before LWJGL has registered callbacks.
        // Synchronize the first real Android interaction with the game on the poll thread.
        if (!input_focus && e.kind != 4 && e.kind != 6 && game_window->callbacks.focus) {
            if (_glfw.null.focusedWindow == game_window)
                _glfwInputWindowFocus(game_window, GLFW_TRUE);
            else
                _glfwFocusWindowNull(game_window);
            _glfwInputCursorEnter(game_window, GLFW_TRUE);
            input_focus = GLFW_TRUE;
        }
        int grabbed = game_window->cursorMode == GLFW_CURSOR_DISABLED;
        static int reported;
        if (e.kind == 8 && reported++ < 3) {
            INPUT_STATUS("Touch dispatched grab=%d focus=%d motion=%d button=%d size=%dx%d",
                    grabbed, input_focus, game_window->callbacks.cursorPos != NULL,
                    game_window->callbacks.mouseButton != NULL, game_window->null.width, game_window->null.height);
        }
        switch (e.kind) {
            case 0:
                _glfwInputKey(game_window, e.code, 0, e.x ? GLFW_PRESS : GLFW_RELEASE, 0);
                break;
            case 1:
                _glfwInputMouseClick(game_window, e.code, e.x ? GLFW_PRESS : GLFW_RELEASE, 0);
                break;
            case 8: // Menu press and position must be delivered in one poll.
            case 2:
                if (!grabbed) {
                    double x = e.x * android_surface.cursor_scale_x;
                    double y = e.y * android_surface.cursor_scale_y;
                    // The client can discard the first motion on focus change.
                    // GLFW also coalesces identical positions. Establish two
                    // distinct positions *before* the press, never while dragging.
                    if (e.kind == 8 && !menu_down) {
                        double adjacent = x >= 1.0 ? x - 1.0 : x + 1.0;
                        if (game_window->virtualCursorPosX == adjacent)
                            adjacent = x >= 2.0 ? x - 2.0 : x + 2.0;
                        point_at(adjacent, y);
                        point_at(x, y);
                        menu_down = GLFW_TRUE;
                        _glfwInputMouseClick(game_window, GLFW_MOUSE_BUTTON_LEFT, GLFW_PRESS, 0);
                    } else {
                        point_at(x, y);
                    }
                }
                break;
            case 3:
                if (grabbed) _glfwInputCursorPos(game_window, game_window->virtualCursorPosX + e.x,
                                                 game_window->virtualCursorPosY + e.y);
                break;
            case 4:
                if (input_focus) {
                    _glfwInputCursorEnter(game_window, GLFW_FALSE);
                    _glfwInputWindowFocus(game_window, GLFW_FALSE);
                    input_focus = GLFW_FALSE;
                }
                menu_down = GLFW_FALSE;
                for (int k = 0; k <= GLFW_KEY_LAST; k++)
                    if (game_window->keys[k] == GLFW_PRESS) _glfwInputKey(game_window, k, 0, GLFW_RELEASE, 0);
                for (int b = 0; b <= GLFW_MOUSE_BUTTON_LAST; b++)
                    if (game_window->mouseButtons[b] == GLFW_PRESS) _glfwInputMouseClick(game_window, b, GLFW_RELEASE, 0);
                break;
            case 9: // Character commits from Cheems Android IME, never a key macro.
                if (!grabbed && e.code >= 32 && e.code <= 0x10ffff &&
                        (e.code < 0xd800 || e.code > 0xdfff))
                    _glfwInputChar(game_window, (unsigned int)e.code, 0, GLFW_TRUE);
                break;
            case 7:
                // A queued list swipe must never switch a hotbar slot after the menu closes.
                if (!grabbed || e.code == 0) _glfwInputScroll(game_window, 0, e.x);
                break;
            case 6:
                glfwSetWindowShouldClose((GLFWwindow *)game_window, GLFW_TRUE);
                break;
            case 5:
                if (menu_down) {
                    menu_down = GLFW_FALSE;
                    _glfwInputMouseClick(game_window, GLFW_MOUSE_BUTTON_LEFT, GLFW_RELEASE, 0);
                }
                break;
        }
    }
}

// LWJGL 3.4.1 looks up these optional symbols even for a commit-only IME.
// Android keeps composition and candidate selection inside the soft keyboard.
// Only committed code points go through _glfwInputChar above.
typedef void (*PreeditCallback)(GLFWwindow*, int, unsigned int*, int, int*, int, int);
typedef void (*IMEStatusCallback)(GLFWwindow*);
typedef void (*CandidateCallback)(GLFWwindow*, int, int, int, int);

GLFWAPI PreeditCallback glfwSetPreeditCallback(GLFWwindow *handle, PreeditCallback cb) {
    _GLFW_REQUIRE_INIT_OR_RETURN(NULL);
    _GLFWwindow *window = (_GLFWwindow*)handle;
    PreeditCallback old = window->cheemsPreedit;
    window->cheemsPreedit = cb;
    return old;
}

GLFWAPI IMEStatusCallback glfwSetIMEStatusCallback(GLFWwindow *handle, IMEStatusCallback cb) {
    _GLFW_REQUIRE_INIT_OR_RETURN(NULL);
    _GLFWwindow *window = (_GLFWwindow*)handle;
    IMEStatusCallback old = window->cheemsIMEStatus;
    window->cheemsIMEStatus = cb;
    return old;
}

GLFWAPI CandidateCallback glfwSetPreeditCandidateCallback(GLFWwindow *handle, CandidateCallback cb) {
    _GLFW_REQUIRE_INIT_OR_RETURN(NULL);
    _GLFWwindow *window = (_GLFWwindow*)handle;
    CandidateCallback old = window->cheemsCandidates;
    window->cheemsCandidates = cb;
    return old;
}

GLFWAPI void glfwSetPreeditCursorRectangle(GLFWwindow *handle, int x, int y, int w, int h) {
    _GLFW_REQUIRE_INIT();
    int *rect = ((_GLFWwindow*)handle)->cheemsRect;
    rect[0] = x;
    rect[1] = y;
    rect[2] = w;
    rect[3] = h;
}

GLFWAPI void glfwGetPreeditCursorRectangle(GLFWwindow *handle, int *x, int *y, int *w, int *h) {
    _GLFW_REQUIRE_INIT();
    const int *rect = ((_GLFWwindow*)handle)->cheemsRect;
    if (x) *x = rect[0];
    if (y) *y = rect[1];
    if (w) *w = rect[2];
    if (h) *h = rect[3];
}

GLFWAPI void glfwResetPreeditText(GLFWwindow *handle) {
    _GLFW_REQUIRE_INIT();
    // No in-progress composition is delivered to GLFW by the Android keyboard.
    (void)handle;
}

GLFWAPI const unsigned int *glfwGetPreeditCandidate(GLFWwindow *handle, int index, int *count) {
    _GLFW_REQUIRE_INIT_OR_RETURN(NULL);
    (void)handle;
    (void)index;
    if (count) *count = 0;
    return NULL;
}
