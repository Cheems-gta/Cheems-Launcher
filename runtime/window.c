#include "window.h"

bool cheems_window_open(CheemsWindow *window, ANativeWindow *native_window) {
    static const EGLint config_attributes[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_DEPTH_SIZE, 24, EGL_NONE
    };
    static const EGLint context_attributes[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    window->display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    window->context = EGL_NO_CONTEXT;
    window->surface = EGL_NO_SURFACE;
    if (window->display == EGL_NO_DISPLAY || !eglInitialize(window->display, NULL, NULL)) return false;

    EGLConfig config;
    EGLint matches, format;
    if (!eglBindAPI(EGL_OPENGL_ES_API)
            || !eglChooseConfig(window->display, config_attributes, &config, 1, &matches)
            || matches != 1
            || !eglGetConfigAttrib(window->display, config, EGL_NATIVE_VISUAL_ID, &format)
            || ANativeWindow_setBuffersGeometry(native_window, 0, 0, format) != 0) return false;

    window->surface = eglCreateWindowSurface(window->display, config, native_window, NULL);
    if (window->surface == EGL_NO_SURFACE) return false;
    window->context = eglCreateContext(window->display, config, EGL_NO_CONTEXT, context_attributes);
    return window->context != EGL_NO_CONTEXT
            && eglMakeCurrent(window->display, window->surface, window->surface, window->context);
}

void cheems_window_close(CheemsWindow *window) {
    if (window->display == EGL_NO_DISPLAY) return;
    eglMakeCurrent(window->display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    if (window->context != EGL_NO_CONTEXT) eglDestroyContext(window->display, window->context);
    if (window->surface != EGL_NO_SURFACE) eglDestroySurface(window->display, window->surface);
    eglTerminate(window->display);
    eglReleaseThread();
}

bool cheems_window_swap(const CheemsWindow *window) {
    return eglSwapBuffers(window->display, window->surface) == EGL_TRUE;
}
