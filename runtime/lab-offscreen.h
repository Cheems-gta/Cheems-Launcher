#ifndef CHEEMS_LAB_OFFSCREEN_H
#define CHEEMS_LAB_OFFSCREEN_H
#include <stdbool.h>
#include <stdint.h>
#include <inttypes.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <dlfcn.h>
#include <android/log.h>
#include <android/native_window.h>

// Desktop GL on an offscreen framebuffer; Android owns the displayed buffer.
// Never keep a locked native buffer across JVM calls, resize or thread handoff.
typedef struct {
    void *library, *context, *pixels;
    int width, height;
    bool fragment_color, glsl330;
    ANativeWindow *native;
    unsigned char (*current)(void *,void *,unsigned,int,int);
    void (*destroy)(void *);
    void (*finish)(void);
    void (*store)(int,int);
    void (*(*proc)(const char *))(void);
} LabOffscreen;

static bool offscreen_bind(LabOffscreen *o, bool bind) {
    if (!bind) return o->current(NULL,NULL,0,0,0)!=0;
    return o->current(o->context,o->pixels,0x1401,o->width,o->height)!=0;
}

static void offscreen_close(LabOffscreen *o) {
    if (o->context) {
        offscreen_bind(o,false);
        o->destroy(o->context);
    }
    free(o->pixels);
    if (o->library) dlclose(o->library);
    *o=(LabOffscreen){0};
}

static bool offscreen_present(LabOffscreen *o) {
    ANativeWindow_Buffer dst;
    o->finish();
    if (ANativeWindow_lock(o->native,&dst,NULL)) return false;
    bool ok=dst.bits && dst.width==o->width && dst.height==o->height &&
            dst.stride>=o->width && dst.format==WINDOW_FORMAT_RGBA_8888;
    if (ok) {
        const size_t width=(size_t)o->width*4;
        for (int y=0;y<o->height;y++)
            memcpy((uint8_t *)dst.bits+(size_t)y*dst.stride*4,
                   (const uint8_t *)o->pixels+(size_t)y*width,width);
    }
    return ANativeWindow_unlockAndPost(o->native)==0 && ok;
}

// The Android Zink build resolves vkGet*ProcAddr from a hex dlopen
// handle supplied by its host (ZalithLauncher2, jni/egl_bridge.c).
// Keep libvulkan loaded in this disposable game process. Never accept
// a pointer from a previous run or present a null value to its parser.
static bool offscreen_vulkan(void) {
    static void *vulkan;
    if (!vulkan) vulkan=dlopen("libvulkan.so",RTLD_NOW|RTLD_LOCAL);
    if (!vulkan || !dlsym(vulkan,"vkGetInstanceProcAddr") ||
            !dlsym(vulkan,"vkGetDeviceProcAddr")) return false;
    char handle[2*sizeof(uintptr_t)+1];
    int n=snprintf(handle,sizeof(handle),"%" PRIxPTR,(uintptr_t)vulkan);
    return n>0 && (size_t)n<sizeof(handle) && !setenv("VULKAN_PTR",handle,1);
}

static bool offscreen_open(LabOffscreen *o, const char *root, ANativeWindow *native,
                           int width, int height, bool legacy, const char *driver) {
    if (width<1 || height<1 || width>8192 || height>8192 ||
            (size_t)width*height>16777216) return false;
    char path[2048];
    int n=snprintf(path,sizeof(path),"%s/graphics/libOSMesa_8.so",root);
    if (n<=0 || (size_t)n>=sizeof(path)) return false;
    if (!strcmp(driver,"zink") && !offscreen_vulkan()) goto fail;
    if (setenv("GALLIUM_DRIVER",driver,1)) goto fail;
    setenv("MESA_SHADER_CACHE_DIR",root,1);
    o->library=dlopen(path,RTLD_LOCAL|RTLD_NOW);
    if (!o->library) {
        __android_log_print(ANDROID_LOG_WARN,"CheemsRenderer","OSMesa load: %s",dlerror());
        goto fail;
    }
    void *(*create)(const int *,void *)=dlsym(o->library,"OSMesaCreateContextAttribs");
    const unsigned char *(*string)(unsigned)=dlsym(o->library,"glGetString");
    o->current=dlsym(o->library,"OSMesaMakeCurrent");
    o->destroy=dlsym(o->library,"OSMesaDestroyContext");
    o->store=dlsym(o->library,"OSMesaPixelStore");
    o->finish=dlsym(o->library,"glFinish");
    o->proc=dlsym(o->library,"OSMesaGetProcAddress");
    if (!create || !string || !o->current || !o->destroy || !o->store || !o->finish || !o->proc) goto fail;
    // 1.16.5 still calls fixed-function GL. Modern Sodium needs GL 3.3 core.
    const int attributes[]={0x22,0x1908,0x30,24,0x31,8,0x33,legacy?0x35:0x34,
                            0x36,legacy?2:3,0x37,legacy?1:3,0};
    o->context=create(attributes,NULL);
    if (!o->context) goto fail;
    o->width=width;
    o->height=height;
    o->native=native;
    o->pixels=calloc((size_t)width*height,4);
    if (!o->pixels || !offscreen_bind(o,true)) goto fail;
    o->store(0x11,0); // OSMESA_Y_UP false, same orientation as Android.
    const char *version=(const char *)string(0x1f02);
    const char *gpu=(const char *)string(0x1f01);
    int major=0,minor=0;
    if (!gpu || !version || sscanf(version,"%d.%d",&major,&minor)!=2 ||
        (major<3 || (major==3 && minor<(legacy?2:3))) ||
        (legacy && strstr(version,"Core Profile"))) goto fail;
    // OSMesa returns dispatch stubs even on GL 3.3. Oculus 1.4.8 uses
    // pointer presence as a proxy for the ability to compile #version 430.
    // Determine the actual language version while the context is current.
    const char *glsl=(const char *)string(0x8b8c);
    int glsl_major=0,glsl_minor=0;
    o->fragment_color=glsl && sscanf(glsl,"%d.%d",&glsl_major,&glsl_minor)==2 &&
        (glsl_major<4 || (glsl_major==4 && glsl_minor<30));
    o->glsl330=glsl_major==3 && glsl_minor==30;
    if (ANativeWindow_setBuffersGeometry(native,width,height,WINDOW_FORMAT_RGBA_8888)) goto fail;
    __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","OSMesa %s %s %dx%d %s",gpu,version,width,height,
                        legacy?"legacy":"core");
    return true;
fail:
    __android_log_print(ANDROID_LOG_WARN,"CheemsRenderer","OSMesa %s initialization failed",driver);
    offscreen_close(o);
    unsetenv("VULKAN_PTR");
    unsetenv("GALLIUM_DRIVER");
    unsetenv("MESA_SHADER_CACHE_DIR");
    return false;
}
#endif
