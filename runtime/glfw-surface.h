#ifndef CHEEMS_GLFW_SURFACE_H
#define CHEEMS_GLFW_SURFACE_H

#include <stdbool.h>

typedef struct { int kind, code; float x, y; } CheemsEvent;

typedef struct {
    void *window;
    bool (*bind)(void *window, bool current);
    bool (*swap)(void *window);
    void (*interval)(void *window, int interval);
    void (*(*proc)(void *window, const char *name))(void);
    int width, height;
    double cursor_scale_x, cursor_scale_y;
} CheemsGlfwSurface;

#endif
