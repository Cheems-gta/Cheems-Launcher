/* Cheems Android surface adapter for the GLFW 3.4 Null platform. */
#include "internal.h"
#include "glfw-surface.h"

static CheemsGlfwSurface android_surface;
static _GLFWwindow *game_window;
static GLFWbool menu_down;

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
typedef struct { int kind, code; float x, y; } TouchEvent;
static pthread_mutex_t input_lock = PTHREAD_MUTEX_INITIALIZER;
static TouchEvent input[256];
static int pending_count;

JNIEXPORT void JNICALL Java_win_cheems_independent_GameControls_send(
        JNIEnv *env, jclass type, jint kind, jint code, jfloat x, jfloat y) {
    (void)env;
    (void)type;
    pthread_mutex_lock(&input_lock);
    if (pending_count == 256) {
        pending_count = 1;
        input[0] = (TouchEvent){4, 0, 0, 0};
    }
    input[pending_count++] = (TouchEvent){kind, code, x, y};
    pthread_mutex_unlock(&input_lock);
}

static void point_at(double x, double y) {
    _glfwSetCursorPosNull(game_window, x, y);
    _glfwInputCursorPos(game_window, x, y);
}

void cheemsGlfwPollInput(void) {
    TouchEvent events[256];
    pthread_mutex_lock(&input_lock);
    int count = pending_count;
    memcpy(events, input, sizeof(TouchEvent) * count);
    pending_count = 0;
    pthread_mutex_unlock(&input_lock);

    for (int i = 0; i < count && game_window; i++) {
        TouchEvent e = events[i];
        int grabbed = game_window->cursorMode == GLFW_CURSOR_DISABLED;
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
                menu_down = GLFW_FALSE;
                for (int k = 0; k <= GLFW_KEY_LAST; k++)
                    if (game_window->keys[k] == GLFW_PRESS) _glfwInputKey(game_window, k, 0, GLFW_RELEASE, 0);
                for (int b = 0; b <= GLFW_MOUSE_BUTTON_LAST; b++)
                    if (game_window->mouseButtons[b] == GLFW_PRESS) _glfwInputMouseClick(game_window, b, GLFW_RELEASE, 0);
                break;
            case 7:
                _glfwInputScroll(game_window, 0, e.x);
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
