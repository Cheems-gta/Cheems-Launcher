#ifndef CHEEMS_WINDOW_H
#define CHEEMS_WINDOW_H

#include <EGL/egl.h>
#include <android/native_window.h>
#include <stdbool.h>

typedef struct {
    EGLDisplay display;
    EGLContext context;
    EGLSurface surface;
} CheemsWindow;

bool cheems_window_open(CheemsWindow *window, ANativeWindow *native_window);
void cheems_window_close(CheemsWindow *window);
bool cheems_window_swap(const CheemsWindow *window);

#endif
