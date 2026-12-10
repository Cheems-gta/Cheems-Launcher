/* Cheems Android surface adapter for the GLFW 3.4 Null platform. */
#include "internal.h"
#include "window.h"

#include <dlfcn.h>

static CheemsWindow *android_window;
static _GLFWwindow *game_window;
static int surface_width, surface_height;

/* Called on the embedded JVM's render thread before GLFW starts. */
GLFWAPI void cheemsGlfwAttach(CheemsWindow *window, int width, int height) {
    android_window = window;
    surface_width = width;
    surface_height = height;
    glfwInitHint(GLFW_PLATFORM, GLFW_PLATFORM_NULL);
}

static GLFWglproc get_proc_address(const char *name) {
    GLFWglproc direct = (GLFWglproc)dlsym(android_window->renderer, name);
    if (direct != NULL) return direct;
    PFNEGLGETPROCADDRESSPROC proc = dlsym(android_window->renderer, "eglGetProcAddress");
    return proc == NULL ? NULL : (GLFWglproc)proc(name);
}

static void make_current(_GLFWwindow *window) {
    const EGLSurface surface = window ? android_window->surface : EGL_NO_SURFACE;
    const EGLContext context = window ? android_window->context : EGL_NO_CONTEXT;
    if (!android_window->make_current(android_window->display, surface, surface, context)) {
        _glfwInputError(GLFW_PLATFORM_ERROR, "Cheems: could not bind the Android context");
        return;
    }
    _glfwPlatformSetTls(&_glfw.contextSlot, window);
}

static void swap_buffers(_GLFWwindow *window) {
    (void)window;
    if (!android_window->swap(android_window->display, android_window->surface)) {
        _glfwInputError(GLFW_PLATFORM_ERROR, "Cheems: could not present the Android surface");
    }
}

static void swap_interval(int interval) {
    PFNEGLSWAPINTERVALPROC swap = dlsym(android_window->renderer, "eglSwapInterval");
    if (swap != NULL) swap(android_window->display, interval);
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
    if (android_window == NULL || game_window != NULL || ctxconfig->share != NULL) {
        _glfwInputError(GLFW_PLATFORM_ERROR, "Cheems: only one Android game window is available");
        return GLFW_FALSE;
    }
    game_window = window;
    window->null.width = surface_width;
    window->null.height = surface_height;
    window->context.makeCurrent = make_current;
    window->context.swapBuffers = swap_buffers;
    window->context.swapInterval = swap_interval;
    window->context.extensionSupported = extension_supported;
    window->context.getProcAddress = get_proc_address;
    window->context.destroy = release_window;
    return GLFW_TRUE;
}
