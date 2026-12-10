/* Cheems Android surface adapter for the GLFW 3.4 Null platform. */
#include "internal.h"
#include "glfw-surface.h"

static CheemsGlfwSurface android_surface;
static _GLFWwindow *game_window;

/* Called on the embedded JVM's render thread before GLFW starts. */
GLFWAPI void cheemsGlfwAttach(const CheemsGlfwSurface *surface) {
    android_surface = surface ? *surface : (CheemsGlfwSurface){0};
    if (surface) glfwInitHint(GLFW_PLATFORM, GLFW_PLATFORM_NULL);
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
