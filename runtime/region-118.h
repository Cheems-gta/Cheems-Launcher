#ifndef CHEEMS_REGION_118_H
#define CHEEMS_REGION_118_H
#include <stdlib.h>
#include <string.h>

// Lab 119 lost terrain on Iris and Rubidium failed to bind the uniform
// block. Keep the experiment reproducible but off in all shipped presets.
static int test_compact_region(int vectors) {
#if defined(CHEEMS_TERRAIN_LAB) && CHEEMS_TERRAIN_LAB && defined(CHEEMS_REGION_PROBE) && CHEEMS_REGION_PROBE
    return vectors > 0 && vectors <= 256;
#else
    (void)vectors;
    return 0;
#endif
}

// Only for the known 1.18.2 8x4x8 RenderRegion layout. The source game
// still binds its uniform block. Its first entry is the zero origin; all
// other offsets can be derived exactly from the packed index. Do not use
// the newer Sodium ordering (its Y and Z fields are laid out differently).
static char *compact_region(const char *src, int length) {
    if (!src) return NULL;
    size_t size = length < 0 ? strlen(src) : (size_t)length;
    if (size < 160 || size > 65536) return NULL;
    static const char lookup[] = "Chunks[_draw_id].offset.xyz";
    static const char value[] =
        "(Chunks[0].offset.xyz + 16.0 * vec3(float((_draw_id >> 5u) & 7u),"
        "float((_draw_id >> 3u) & 3u),float(_draw_id & 7u)))";
    char *copy = malloc(size + sizeof(value) - sizeof(lookup) + 1);
    if (!copy) return NULL;
    memcpy(copy,src,size);
    copy[size]=0;
    char *repl=strstr(copy,lookup);
    char *table=strstr(copy,"DrawParameters Chunks[256];");
    if (!repl || !table || memchr(copy,0,size) ||
        !strstr(copy,"layout(std140) uniform ubo_DrawParameters") ||
        !strstr(copy,"_draw_id = uint(a_PosId.w)") ||
        !strstr(copy,"#define _draw_translation Chunks[_draw_id].offset.xyz") ||
        !strstr(copy,"u_RegionOffset") ||
        strstr(repl+sizeof(lookup)-1,lookup)) {
        free(copy);
        return NULL;
    }
    // Reject extra uses or modified declarations; no rewriting arbitrary packs.
    unsigned uses = 0;
    for (char *p=copy;(p=strstr(p,"Chunks"));p+=6) ++uses;
    if (uses!=2) {
        free(copy);
        return NULL;
    }
    memcpy(strchr(table,'[')+1,"1  ",3);
    size_t tail=(size_t)(repl-copy)+sizeof(lookup)-1;
    memmove(repl+sizeof(value)-1,copy+tail,size-tail+1);
    memcpy(repl,value,sizeof(value)-1);
    return copy;
}
#endif
