#ifndef CHEEMS_LAB_IRIS_H
#define CHEEMS_LAB_IRIS_H
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Iris 1.7.6 TransformPatcher raises even #version 120 to 410, while
// 1.8.8 uses 330. Retarget only its generated core programs on desktop
// GLSL 3.30. No version override, validation bypass or error suppression.
// Leave version-dependent sources, other profiles and extensions alone.
static inline char *iris_core330_source(const char *source,int length) {
    if (!source) return NULL;
    size_t n=length<0 ? strlen(source) : (size_t)length;
    const char prefix[]="#version 410 core";
    if (n<sizeof(prefix) || n>4*1024*1024 || memchr(source,0,n) ||
            memcmp(source,prefix,sizeof(prefix)-1) ||
            !isspace((unsigned char)source[sizeof(prefix)-1])) return NULL;
    char *text=malloc(n+1);
    if (!text) return NULL;
    memcpy(text,source,n);
    text[n]=0;
    if (!strstr(text,"iris_") || strstr(text,"__VERSION__") || strstr(text,"#extension") ||
            strstr(text+1,"#version") ||
            strstr(text,"gl_Tess") || strstr(text,"subroutine") ||
            strstr(text,"gl_InvocationID") || strstr(text,"double")) {
        free(text);
        return NULL;
    }
    // Iris 1.7.6 emits I32VEC4 here, while Sodium 0.5.12's
    // chunk_vertex.glsl and Iris 1.8.8 both declare unsigned components.
    // In 330 the implicit int -> uint assignment to _draw_id is invalid.
    // Preserve the packed bits, all subsequent indexing and line numbers.
    static const char attribute[]="in ivec4 a_LightAndData;";
    char *input=strstr(text,attribute);
    if (input && isspace((unsigned char)input[-1]) &&
            !strstr(input+sizeof(attribute)-1,attribute) &&
            strstr(text,"uint _draw_id;") && strstr(text,"a_LightAndData[3]")) {
        input[3]='u';
    }
    memcpy(text+sizeof("#version ")-1,"330",3);
    return text;
}

// Older Iris emits overloads for removed GLSL functions. GLES still reserves
// those names. Give the generated functions and their calls private names,
// leaving their actual sampling operations and the original JAR/pack intact.
static inline char *iris_legacy_source(const char *source,int length) {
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
