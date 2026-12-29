#ifndef CHEEMS_WINDOW_H
#define CHEEMS_WINDOW_H

#include <EGL/egl.h>
#include <android/native_window.h>
#include <stdbool.h>

typedef struct {
    void *renderer;
    void *fixed_gl;
    EGLDisplay display;
    EGLContext context;
    EGLSurface surface;
    PFNEGLMAKECURRENTPROC make_current;
    PFNEGLDESTROYCONTEXTPROC destroy_context;
    PFNEGLDESTROYSURFACEPROC destroy_surface;
    PFNEGLTERMINATEPROC terminate;
    PFNEGLRELEASETHREADPROC release_thread;
    PFNEGLSWAPBUFFERSPROC swap;
} CheemsWindow;

bool cheems_window_open(CheemsWindow *window, ANativeWindow *native_window, const char *renderer, int width, int height, bool es3);
void cheems_window_close(CheemsWindow *window);
bool cheems_window_swap(const CheemsWindow *window);

#endif
