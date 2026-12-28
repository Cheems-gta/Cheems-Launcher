#include "oculus-depth.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    char buf[4096];
    size_t length=fread(buf,1,sizeof(buf),stdin);
    assert(length>128 && length<sizeof(buf));
    assert(!cheems_depth_source(NULL,0));
    assert(!cheems_depth_source(buf,128));
    char *adapted=cheems_depth_source(buf,(int)length);
    assert(adapted && strlen(adapted)==length);
    assert(!strstr(adapted,"texture2D("));
    assert(strstr(adapted,"texture  (depth, vec2(0.5))"));
    assert(strstr(adapted,"texture  (altDepth, vec2(0.5))"));
    assert(!cheems_depth_source(adapted,-1));
    free(adapted);
    buf[length]=0;
    assert(strstr(buf,"texture2D("));  // unmodified input
    char *version=strstr(buf,"#version 150");
    assert(version);
    memcpy(version,"#version 120",12);
    assert(!cheems_depth_source(buf,-1));
    puts("PASS Oculus 1.4.8 GL3 sampling, explicit lengths and GL2 isolation");
}
