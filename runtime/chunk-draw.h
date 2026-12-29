#ifndef CHEEMS_CHUNK_DRAW_H
#define CHEEMS_CHUNK_DRAW_H
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <dlfcn.h>

// GLES 3.0 SwiftShader may not implement base-vertex or readable index
// mappings. Shift the array offsets instead, leaving the actual index stream
// (including sorted translucent triangles) and program untouched.
typedef void (*MultiBase)(unsigned,const int *,unsigned,const void *const *,int,const int *);
typedef struct {
    MultiBase fallback;
    void (*draw)(unsigned,int,unsigned,const void *);
    void (*get)(unsigned,int *);
    void (*attrib)(unsigned,unsigned,int *);
    void (*pointer)(unsigned,unsigned,void **);
    void (*bind)(unsigned,unsigned);
    void (*integer)(unsigned,int,unsigned,int,const void *);
    void (*floating)(unsigned,int,unsigned,unsigned char,int,const void *);
} DrawOps;

typedef struct {
    unsigned index;
    int size, type, normalized, integer, stride;
    void *pointer;
} ChunkAttribute;

static void set_offsets(const DrawOps *gl, const ChunkAttribute *attrs, int active, int base) {
    for (int i=0;i<active;i++) {
        const ChunkAttribute *a=&attrs[i];
        const void *offset=(const void *)((uintptr_t)a->pointer+(uintptr_t)base*a->stride);
        if (a->integer) gl->integer(a->index,a->size,a->type,a->stride,offset);
        else gl->floating(a->index,a->size,a->type,a->normalized,a->stride,offset);
    }
}

// All guards run before the first mutation. Fall back for any layout other
// than compact, interleaved Sodium chunk vertices.
static bool draw_chunks(const DrawOps *gl, unsigned mode,const int *count,unsigned type,
                        const void *const *indices,int draws,const int *bases) {
    if (mode!=4 || (type!=0x1405 && type!=0x1403) || draws<=0 || draws>4096 ||
            !count || !indices || !bases) return false;
    int maximum=0;
    for (int i=0;i<draws;i++) {
        if (bases[i]<0 || count[i]<0) return false;
        if (bases[i]>maximum) maximum=bases[i];
    }
    int limit=0,element=0,prev=0,buffer=0,active=0,stride=0;
    gl->get(0x8869,&limit); // MAX_VERTEX_ATTRIBS
    gl->get(0x8895,&element); // ELEMENT_ARRAY_BUFFER_BINDING
    if (limit<4 || limit>32 || !element) return false;
    ChunkAttribute attrs[32]={0};
    for (int i=0;i<limit;i++) {
        int enabled=0, binding=0, divisor=0;
        gl->attrib(i,0x8622,&enabled);
        if (!enabled) continue;
        gl->attrib(i,0x889F,&binding);
        gl->attrib(i,0x88FE,&divisor);
        if (!binding || divisor || (buffer && buffer!=binding)) return false;
        buffer=binding;
        ChunkAttribute *a=&attrs[active++];
        a->index=i;
        gl->attrib(i,0x8623,&a->size);
        gl->attrib(i,0x8624,&a->stride);
        gl->attrib(i,0x8625,&a->type);
        gl->attrib(i,0x886A,&a->normalized);
        gl->attrib(i,0x88FD,&a->integer);
        gl->pointer(i,0x8645,&a->pointer);
        if (a->stride<20 || a->stride>80 || (stride && stride!=a->stride) ||
            a->size<1 || a->size>4 || (uintptr_t)a->pointer>=(unsigned)a->stride ||
            (uintptr_t)maximum>(INTPTR_MAX-(uintptr_t)a->pointer)/a->stride) return false;
        stride=a->stride;
    }
    if (active<4 || attrs[0].index!=0 || attrs[0].type!=0x1405 ||
        attrs[0].size!=2 || !attrs[0].integer || attrs[0].pointer) return false;
    gl->get(0x8894,&prev);
    gl->bind(0x8892,buffer);
    int current=0;
    for (int i=0;i<draws;i++) {
        if (!count[i]) continue;
        if (current!=bases[i]) {
            current=bases[i];
            set_offsets(gl,attrs,active,current);
        }
        gl->draw(mode,count[i],type,indices[i]);
    }
    if (current) set_offsets(gl,attrs,active,0);
    gl->bind(0x8892,prev);
    return true;
}
#endif
