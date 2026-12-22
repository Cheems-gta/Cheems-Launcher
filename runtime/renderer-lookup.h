#ifndef CHEEMS_RENDERER_LOOKUP_H
#define CHEEMS_RENDERER_LOOKUP_H
#include <dlfcn.h>
#include <string.h>

// Use the selected OpenGL frontend even when Android loaded GLES first.
// Keep extension aliases that the frontend resolves only through GLX.
typedef void (*CheemsGraphicsProc)(void);
typedef CheemsGraphicsProc (*CheemsGraphicsResolver)(const char *);
static CheemsGraphicsProc cheems_renderer_proc(void *renderer, const char *name) {
    if (!renderer || !name || !name[0]) return NULL;
    CheemsGraphicsProc proc = (CheemsGraphicsProc)dlsym(renderer, name);
    if (proc) return proc;
    CheemsGraphicsResolver alias = (CheemsGraphicsResolver)dlsym(renderer, "glXGetProcAddress");
    return alias ? alias(name) : NULL;
}
#endif
