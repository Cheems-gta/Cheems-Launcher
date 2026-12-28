#ifndef CHEEMS_OCULUS_DEPTH_H
#define CHEEMS_OCULUS_DEPTH_H
#include <stdlib.h>
#include <string.h>

// Oculus 1.4.8 for 1.16.5 samples depth textures with the removed texture2D
// alias even in its GL3 variant. Use the matching GLSL 1.50 texture overload
// on this single program only. Never change the mod or the user's pack.
static char *cheems_depth_source(const char *src, int length) {
    if (!src) return NULL;
    size_t n = length < 0 ? strlen(src) : (size_t)length;
    if (n < 128 || n > 4096) return NULL;
    char *copy = malloc(n + 1);
    if (!copy) return NULL;
    memcpy(copy, src, n);
    copy[n] = 0;
    if (memchr(copy, 0, n) || !strstr(copy, "#version 150") ||
        !strstr(copy, "#define IS_GL3") || !strstr(copy, "out float oculus_fragColor;") ||
        !strstr(copy, "uniform sampler2D altDepth;") ||
        !strstr(copy, "texture2D(depth, vec2(0.5))") ||
        !strstr(copy, "texture2D(altDepth, vec2(0.5))")) {
        free(copy);
        return NULL;
    }
    // Preserve the caller's explicit byte count and the compiler's offsets.
    for (char *p = copy; (p = strstr(p, "texture2D(")); p += 10)
        memcpy(p + 7, "  ", 2);
    return copy;
}
#endif
