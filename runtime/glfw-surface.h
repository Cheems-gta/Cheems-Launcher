#ifndef CHEEMS_GLFW_SURFACE_H
#define CHEEMS_GLFW_SURFACE_H

#include <stdbool.h>

typedef struct {
    void *window;
    bool (*bind)(void *window, bool current);
    bool (*swap)(void *window);
    void (*interval)(void *window, int interval);
    void (*(*proc)(void *window, const char *name))(void);
    int width, height;
} CheemsGlfwSurface;

#endif
