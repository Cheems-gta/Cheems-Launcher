#ifndef CHEEMS_LAB_IRIS_H
#define CHEEMS_LAB_IRIS_H
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Older Iris emits overloads for removed GLSL functions. GLES still reserves
// those names. Give the generated functions and their calls private names,
// leaving their actual sampling operations and the original JAR/pack intact.
static char *iris_legacy_source(const char *source,int length) {
    if (!source) return NULL;
    size_t size=length<0 ? strlen(source) : (size_t)length;
    if (size<80 || size>4*1024*1024 || memchr(source,0,size)) return NULL;
    char *text=malloc(size+1);
    if (!text) return NULL;
    memcpy(text,source,size);
    text[size]=0;
    if (!strstr(text,"vec4 texture2D(sampler2D sampler, vec2 coord) { return texture(sampler, coord); }") ||
            strstr(text,"chIris")) {
        free(text);
        return NULL;
    }
    // Iris 1.2.7's two integer sampler wrappers pass integer vectors to texture().
    // Desktop GLSL permits the implicit conversion to vec2 but GLES does not.
    // Keep normalized sampling, including the existing sampler state.
    const char *integer[]={
        "ivec4 texture2D(isampler2D sampler, ivec2 coord) { return texture(sampler, coord); }",
        "uvec4 texture2D(usampler2D sampler, uvec2 coord) { return texture(sampler, coord); }"
    };
    for (int i=0;i<2;++i) {
        char *hit=strstr(text,integer[i]);
        if (!hit) continue;
        size_t offset=(size_t)(hit-text)+strlen(integer[i])-strlen("coord); }");
        char *expanded=realloc(text,size+7);
        if (!expanded) { free(text); return NULL; }
        text=expanded;
        memmove(text+offset+11,text+offset+5,size-offset-5+1);
        memcpy(text+offset,"vec2(coord)",11);
        size+=6;
    }
    static const char *const names[]={
        "texture2D","texture3D","texture2DLod","texture3DLod","texture2DGrad",
        "texture2DGradARB","texture3DGrad","shadow2D","shadow2DLod",
        "texelFetch2D","texelFetch3D","ftransform"
    };
    for (size_t i=0;i<sizeof(names)/sizeof(names[0]);++i) {
        size_t n=strlen(names[i]);
        char signature[64];
        snprintf(signature,sizeof(signature),"vec4 %s(",names[i]);
        if (!strstr(text,signature)) continue;
        for (char *p=text;(p=strstr(p,names[i]));p+=n) {
            if ((p!=text && (isalnum((unsigned char)p[-1]) || p[-1]=='_')) ||
                    isalnum((unsigned char)p[n]) || p[n]=='_') continue;
            // Preserve source offsets and line numbers in driver diagnostics.
            memcpy(p,"chIris",6);
        }
    }
    return text;
}
#endif
