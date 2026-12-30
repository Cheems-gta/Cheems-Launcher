#!/usr/bin/env bash
# Linux host test: real Mesa context and GL commands, simulated Android window.
set -euo pipefail
mesa=$(realpath "${1:?supply an absolute path to libOSMesa.so.8}")
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/android" "$work/graphics"
ln -s "$mesa" "$work/graphics/libOSMesa_8.so"
cat > "$work/android/log.h" <<'HEADER'
#define ANDROID_LOG_WARN 5
#define ANDROID_LOG_INFO 4
#define __android_log_print(level,tag,...) do {fprintf(stderr,__VA_ARGS__);fputc('\n',stderr);} while (0)
HEADER
cat > "$work/android/native_window.h" <<'HEADER'
#define WINDOW_FORMAT_RGBA_8888 1
typedef struct { int width,height,stride,format; void *bits; } ANativeWindow_Buffer;
typedef struct { ANativeWindow_Buffer buffer; int fail,posts; } ANativeWindow;
static int ANativeWindow_setBuffersGeometry(ANativeWindow *w,int x,int y,int f) {
    w->buffer.width=x; w->buffer.height=y; w->buffer.format=f; return 0;
}
static int ANativeWindow_lock(ANativeWindow *w,ANativeWindow_Buffer *out,void *unused) {
    (void)unused; *out=w->buffer; return w->fail;
}
static int ANativeWindow_unlockAndPost(ANativeWindow *w) { ++w->posts; return 0; }
HEADER
cat > "$work/check.c" <<'C'
#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include "lab-offscreen.h"
int main(int argc,char **argv) {
    assert(argc==4);
    if (getenv("CHECK_VULKAN_HANDLE")) {
        setenv("VULKAN_PTR","stale",1);
        assert(offscreen_vulkan());
        char *end=NULL;
        void *handle=(void *)(uintptr_t)strtoumax(getenv("VULKAN_PTR"),&end,16);
        assert(handle && end && !*end);
        assert(dlsym(handle,"vkGetInstanceProcAddr") && dlsym(handle,"vkGetDeviceProcAddr"));
        unsetenv("VULKAN_PTR");
        puts("PASS Vulkan handle hex round-trip and both entry points");
    }
    LabOffscreen o={0};
    uint32_t pixels[16][36]={0};
    ANativeWindow win={.buffer={.stride=36,.bits=pixels}};
    assert(!offscreen_open(&o,argv[1],&win,8192,8192,false,argv[2]));
    assert(offscreen_open(&o,argv[1],&win,32,16,atoi(argv[3]),argv[2]));
    assert(o.fragment_color==(!strcmp(argv[2],"softpipe") && atoi(argv[3])!=0));
    assert(offscreen_bind(&o,false));
    assert(offscreen_bind(&o,true));
    void (*color)(float,float,float,float)=(void *)o.proc("glClearColor");
    void (*clear)(unsigned)=(void *)o.proc("glClear");
    void (*enable)(unsigned)=(void *)o.proc("glEnable");
    void (*clip)(int,int,int,int)=(void *)o.proc("glScissor");
    assert(color && clear && enable && clip);
    color(1,0,0,1); clear(0x4000);
    enable(0xc11); clip(0,8,32,8);
    color(0,1,0,1); clear(0x4000);
    assert(offscreen_present(&o) && win.posts==1);
    for(int y=0;y<16;y++) for(int x=0;x<36;x++)
        assert(pixels[y][x]==(x>=32 ? 0u : y<8 ? 0xff00ff00u : 0xff0000ffu));
    win.fail=1; assert(!offscreen_present(&o) && win.posts==1);
    win.fail=0; win.buffer.width=31; pixels[0][0]=0;
    assert(!offscreen_present(&o) && win.posts==2 && !pixels[0][0]);
    offscreen_close(&o);
    assert(!o.library && !o.pixels && !o.context);
    puts("PASS context rebind, colors, orientation, padded stride, lock failure, resize guard, cleanup");
}
C
cc -std=c11 -Wall -Werror -I"$work" -I"$repo/runtime" "$work/check.c" -ldl -o "$work/check"
for legacy in 0 1; do
    "$work/check" "$work" "${DRIVER:-llvmpipe}" "$legacy"
done
