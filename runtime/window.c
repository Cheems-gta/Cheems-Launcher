#include "window.h"

#include <dlfcn.h>
#include <android/log.h>
#include <string.h>

bool cheems_window_open(CheemsWindow *window, ANativeWindow *native_window, const char *renderer, int width, int height, bool es3) {
    const bool mesa = strstr(renderer,"/libEGL_mesa.so") != NULL;
    const EGLint config_attributes[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, mesa ? EGL_OPENGL_BIT : (es3 && !strcmp(renderer,"libEGL.so")) ? 0x0040 /* EGL_OPENGL_ES3_BIT */ : EGL_OPENGL_ES2_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_DEPTH_SIZE, 24, EGL_NONE
    };
    const EGLint es_attributes[] = {EGL_CONTEXT_CLIENT_VERSION, es3 ? 3 : 2, EGL_NONE};
    const EGLint desktop_attributes[] = {EGL_CONTEXT_CLIENT_VERSION, 3, 0x30FB /* minor */, 3,
                                        0x30FD /* profile mask */, 1 /* core */, EGL_NONE};
    const EGLint *context_attributes = mesa ? desktop_attributes : es_attributes;
    *window = (CheemsWindow){0};
    window->renderer = dlopen(renderer, RTLD_NOW | RTLD_LOCAL);
    if (window->renderer == NULL) {
        __android_log_print(ANDROID_LOG_WARN,"CheemsRenderer","load: %s",dlerror());
        return false;
    }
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

    if (mesa) __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Mesa display");
    window->display = get_display(EGL_DEFAULT_DISPLAY);
    if (window->display == EGL_NO_DISPLAY || !initialize(window->display, NULL, NULL)) return false;

    if (mesa) __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Mesa config");
    EGLConfig config;
    EGLint matches, format;
    if (!bind_api(mesa ? EGL_OPENGL_API : EGL_OPENGL_ES_API)
            || !choose_config(window->display, config_attributes, &config, 1, &matches)
            || matches != 1
            || !config_attrib(window->display, config, EGL_NATIVE_VISUAL_ID, &format)
            || ANativeWindow_setBuffersGeometry(native_window, width, height, format) != 0) return false;

    if (mesa) __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Mesa surface %d",format);
    window->surface = create_surface(window->display, config, native_window, NULL);
    if (window->surface == EGL_NO_SURFACE) return false;
    if (mesa) __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Mesa context");
    window->context = create_context(window->display, config, EGL_NO_CONTEXT, context_attributes);
    // Some Android Vulkan drivers expose only the compatibility profile.
    // Retry without the core profile mask, keeping the requested desktop API.
    PFNEGLGETERRORPROC error=dlsym(window->renderer,"eglGetError");
    if (mesa && window->context == EGL_NO_CONTEXT) {
        __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","core context unavailable: %x",error ? error() : 0);
        const EGLint compatible[] = {EGL_CONTEXT_CLIENT_VERSION,3,EGL_NONE};
        window->context = create_context(window->display, config, EGL_NO_CONTEXT, compatible);
    }
    bool current = window->context != EGL_NO_CONTEXT &&
            window->make_current(window->display, window->surface, window->surface, window->context);
    if (mesa && !current)
        __android_log_print(ANDROID_LOG_WARN,"CheemsRenderer","desktop context unavailable: %x",error ? error() : 0);
    return current;
}

void cheems_window_close(CheemsWindow *window) {
    if (window->display != EGL_NO_DISPLAY) {
        window->make_current(window->display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
        if (window->context != EGL_NO_CONTEXT) window->destroy_context(window->display, window->context);
        if (window->surface != EGL_NO_SURFACE) window->destroy_surface(window->display, window->surface);
        window->terminate(window->display);
        window->release_thread();
    }
    if (window->fixed_gl != NULL) dlclose(window->fixed_gl);
    if (window->renderer != NULL) dlclose(window->renderer);
}

bool cheems_window_swap(const CheemsWindow *window) {
    return window->swap(window->display, window->surface) == EGL_TRUE;
}
