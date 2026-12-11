#include "window.h"

#include <dlfcn.h>

bool cheems_window_open(CheemsWindow *window, ANativeWindow *native_window, const char *renderer, int width, int height) {
    static const EGLint config_attributes[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_DEPTH_SIZE, 24, EGL_NONE
    };
    static const EGLint context_attributes[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    *window = (CheemsWindow){0};
    window->renderer = dlopen(renderer, RTLD_NOW | RTLD_LOCAL);
    if (window->renderer == NULL) return false;
    PFNEGLGETDISPLAYPROC get_display = dlsym(window->renderer, "eglGetDisplay");
    PFNEGLINITIALIZEPROC initialize = dlsym(window->renderer, "eglInitialize");
    PFNEGLBINDAPIPROC bind_api = dlsym(window->renderer, "eglBindAPI");
    PFNEGLCHOOSECONFIGPROC choose_config = dlsym(window->renderer, "eglChooseConfig");
    PFNEGLGETCONFIGATTRIBPROC config_attrib = dlsym(window->renderer, "eglGetConfigAttrib");
    PFNEGLCREATEWINDOWSURFACEPROC create_surface = dlsym(window->renderer, "eglCreateWindowSurface");
    PFNEGLCREATECONTEXTPROC create_context = dlsym(window->renderer, "eglCreateContext");
    window->make_current = dlsym(window->renderer, "eglMakeCurrent");
    window->destroy_context = dlsym(window->renderer, "eglDestroyContext");
    window->destroy_surface = dlsym(window->renderer, "eglDestroySurface");
    window->terminate = dlsym(window->renderer, "eglTerminate");
    window->release_thread = dlsym(window->renderer, "eglReleaseThread");
    window->swap = dlsym(window->renderer, "eglSwapBuffers");
    if (!get_display || !initialize || !bind_api || !choose_config || !config_attrib
            || !create_surface || !create_context || !window->make_current
            || !window->destroy_context || !window->destroy_surface
            || !window->terminate || !window->release_thread || !window->swap) return false;

    window->display = get_display(EGL_DEFAULT_DISPLAY);
    if (window->display == EGL_NO_DISPLAY || !initialize(window->display, NULL, NULL)) return false;

    EGLConfig config;
    EGLint matches, format;
    if (!bind_api(EGL_OPENGL_ES_API)
            || !choose_config(window->display, config_attributes, &config, 1, &matches)
            || matches != 1
            || !config_attrib(window->display, config, EGL_NATIVE_VISUAL_ID, &format)
            || ANativeWindow_setBuffersGeometry(native_window, width, height, format) != 0) return false;

    window->surface = create_surface(window->display, config, native_window, NULL);
    if (window->surface == EGL_NO_SURFACE) return false;
    window->context = create_context(window->display, config, EGL_NO_CONTEXT, context_attributes);
    return window->context != EGL_NO_CONTEXT
            && window->make_current(window->display, window->surface, window->surface, window->context);
}

void cheems_window_close(CheemsWindow *window) {
    if (window->display != EGL_NO_DISPLAY) {
        window->make_current(window->display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
        if (window->context != EGL_NO_CONTEXT) window->destroy_context(window->display, window->context);
        if (window->surface != EGL_NO_SURFACE) window->destroy_surface(window->display, window->surface);
        window->terminate(window->display);
        window->release_thread();
    }
    if (window->renderer != NULL) dlclose(window->renderer);
}

bool cheems_window_swap(const CheemsWindow *window) {
    return window->swap(window->display, window->surface) == EGL_TRUE;
}
