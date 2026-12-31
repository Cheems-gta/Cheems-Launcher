#include "window.h"
#include "glfw-surface.h"
#include "renderer-lookup.h"
#include "oculus-depth.h"
#include "terrain-profile.h"
#include "region-118.h"
#include "chunk-draw.h"
#include "lab-mixins.h"
#include "lab-softpipe.h"
#include "lab-iris.h"
#include "lab-offscreen.h"

#include <android/native_window_jni.h>
#include <android/log.h>
#include <dlfcn.h>
#include <stdint.h>
#include <stdatomic.h>
#include <limits.h>
#include <errno.h>
#include <sys/stat.h>
#include <unistd.h>
#include <string.h>
#include <jni.h>
#include <stdio.h>
#include <stdlib.h>

typedef jint (*CreateVm)(JavaVM **, void **, void *);

typedef void (*AttachGlfw)(const CheemsGlfwSurface *);

typedef struct {
    jobject activity;
    jmethodID stage;
    int heap_mib;
    bool compatibility;
    int loader;
    bool modern;
    bool mesa;
    bool fixed_gl;
    bool ng;
    int width, height;
} GameStartup;

static void record_stage(JNIEnv *env, const GameStartup *startup, int stage) {
    if (startup->stage == NULL) return;
    (*env)->CallVoidMethod(env, startup->activity, startup->stage, (jint)stage);
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
}

// The isolated game process owns one render surface until the JVM exits.
static LabOffscreen os;
static bool bind_surface(void *handle, bool current) {
    if (os.context) return offscreen_bind(&os,current);
    CheemsWindow *window = handle;
    EGLSurface surface = current ? window->surface : EGL_NO_SURFACE;
    EGLContext context = current ? window->context : EGL_NO_CONTEXT;
    return window->make_current(window->display, surface, surface, context) == EGL_TRUE;
}

// The render thread may belong to HotSpot and must not call Android JNI
// through its own JNIEnv. Publish only successful EGL presentations.
static atomic_int presented;
JNIEXPORT jint JNICALL Java_win_cheems_independent_GameActivity_loaderFrames(
        JNIEnv *env, jclass type) {
    (void)env;
    (void)type;
    return atomic_load_explicit(&presented, memory_order_relaxed);
}

static bool swap_surface(void *handle) {
    bool ok = os.context ? offscreen_present(&os) : cheems_window_swap(handle);
    if (ok && atomic_load_explicit(&presented, memory_order_relaxed) < 8)
        atomic_fetch_add_explicit(&presented, 1, memory_order_relaxed);
    return ok;
}

static void set_interval(void *handle, int interval) {
    if (os.context) return;
    CheemsWindow *window = handle;
    PFNEGLSWAPINTERVALPROC swap = dlsym(window->renderer, "eglSwapInterval");
    if (swap) swap(window->display, interval);
}

typedef void (*ShaderSource)(unsigned int, int, const char *const *, const int *);
static ShaderSource shader_driver;
static bool region118, legacy_iris, iris330;
#if defined(CHEEMS_TERRAIN_LAB) && CHEEMS_TERRAIN_LAB
static int lab_missing_passes;
#endif
static void submit_shader(unsigned int shader, int count, const char *const *source, const int *length) {
    char *fixed = NULL;
    if (count==1 && source) {
        int n=length ? *length : -1;
        if (iris330) {
            fixed=iris_packed_fallback(*source,n);
            if (fixed) __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Iris 1.7.6 packed terrain fallback");
        }
        if (!fixed) fixed=iris330 ? iris_core330_source(*source,n) :
              legacy_iris ? iris_legacy_source(*source,n) : region118 ? compact_region(*source,n) : cheems_depth_source(*source,n);
    }
    if (!fixed) {
        shader_driver(shader, count, source, length);
        return;
    }
    const char *text = fixed;
    int bytes=(int)strlen(text);
    shader_driver(shader, 1, &text, &bytes);
    free(fixed);
    __android_log_print(ANDROID_LOG_INFO, "CheemsRenderer", "%s",iris330 ? "Iris generated core program submitted to GLSL 330" :
                        legacy_iris ? "Iris legacy GLSL overloads namespaced" : region118 ? "1.18.2 compact region offsets" : "Oculus GL3 depth sampling adapted");
}

static DrawOps chunks;
static void *gles_chunks;
static void chunk_batch(unsigned mode,const int *count,unsigned type, const void *const *indices,
                        int draws,const int *bases) {
    static atomic_bool reported;
    bool handled=draw_chunks(&chunks,mode,count,type,indices,draws,bases);
    if (!atomic_exchange(&reported,true)) {
        __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer",
            "Sodium batch mode=%u index=%u draws=%d rebased=%d",mode,type,draws,handled);
    }
    if (!handled) chunks.fallback(mode,count,type,indices,draws,bases);
}

static void inspect_chunk_driver(void *renderer) {
    gles_chunks=dlopen("libGLESv2.so",RTLD_NOW|RTLD_LOCAL);
    if (!gles_chunks) return;
    typedef const unsigned char *(*GetString)(unsigned);
    GetString get_string=(GetString)dlsym(gles_chunks,"glGetString");
    const char *gpu=get_string ? (const char *)get_string(0x1F01) : NULL;
    const char *es=get_string ? (const char *)get_string(0x1F02) : NULL;
    if (!gpu || !es || !strstr(gpu,"SwiftShader") || !strstr(es,"OpenGL ES 3.0")) return;
    DrawOps ops={
        .fallback=(MultiBase)cheems_renderer_proc(renderer,"glMultiDrawElementsBaseVertex"),
        .draw=dlsym(renderer,"glDrawElements"),
        .get=dlsym(gles_chunks,"glGetIntegerv"),
        .attrib=dlsym(gles_chunks,"glGetVertexAttribiv"),
        .pointer=dlsym(gles_chunks,"glGetVertexAttribPointerv"),
        .bind=dlsym(gles_chunks,"glBindBuffer"),
        .integer=dlsym(gles_chunks,"glVertexAttribIPointer"),
        .floating=dlsym(gles_chunks,"glVertexAttribPointer")
    };
    if (ops.fallback && ops.draw && ops.get && ops.attrib && ops.pointer &&
        ops.bind && ops.integer && ops.floating) {
        chunks=ops;
        __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Sodium GLES 3.0 SwiftShader batch probe ready");
    }
}

static void (*find_graphics_proc(void *handle, const char *name))(void) {
    CheemsWindow *window = handle;
    if (chunks.fallback && !strcmp(name,"glMultiDrawElementsBaseVertex")) return (CheemsGraphicsProc)chunk_batch;
    if (shader_driver && !strcmp(name,"glShaderSource")) return (CheemsGraphicsProc)submit_shader;
    if (os.fragment_color && !strcmp(name,"glDispatchCompute")) return NULL;
    if (os.context) return os.proc(name);
    if (window->fixed_gl) {
        PFNEGLGETPROCADDRESSPROC lookup = dlsym(window->fixed_gl, "glXGetProcAddress");
        return lookup ? lookup(name) : NULL;
    }
    void (*direct)(void) = dlsym(window->renderer, name);
    if (direct) return direct;
    PFNEGLGETPROCADDRESSPROC proc = dlsym(window->renderer, "eglGetProcAddress");
    return proc ? proc(name) : NULL;
}

// LWJGL on Linux obtains OpenGL entry points via GLX. The Android window
// remains EGL-owned. Keep the function pointer valid until HotSpot exits.
static PFNEGLGETPROCADDRESSPROC mesa_proc;
static void *scoped_renderer;
void (*glXGetProcAddress(const char *name))(void) {
    if (chunks.fallback && !strcmp(name,"glMultiDrawElementsBaseVertex")) return (CheemsGraphicsProc)chunk_batch;
    if (shader_driver && !strcmp(name,"glShaderSource")) return (CheemsGraphicsProc)submit_shader;
    if (os.fragment_color && !strcmp(name,"glDispatchCompute")) return NULL;
    if (scoped_renderer) return cheems_renderer_proc(scoped_renderer, name);
    return mesa_proc ? mesa_proc(name) : NULL;
}

void (*glXGetProcAddressARB(const char *name))(void) {
    return glXGetProcAddress(name);
}

static bool open_mesa(CheemsWindow *window, ANativeWindow *surface, const char *root) {
    char directory[1024], path[1200];
    snprintf(directory, sizeof(directory), "%s/graphics", root);
    setenv("EGL_PLATFORM","android",1);
    setenv("LIBGL_DRIVERS_PATH",directory,1);
    setenv("MESA_LOADER_DRIVER_OVERRIDE","zink",1);
    setenv("GALLIUM_DRIVER","zink",1);
    setenv("MESA_SHADER_CACHE_DIR",root,1);
    const char *preload[] = {"libcutils.so","libglapi.so"};
    for (unsigned i=0; i<2; i++) {
        snprintf(path,sizeof(path),"%s/%s",directory,preload[i]);
        if (!dlopen(path,RTLD_NOW|RTLD_LOCAL)) {
            __android_log_print(ANDROID_LOG_WARN,"CheemsRenderer","%s: %s",preload[i],dlerror());
            return false;
        }
    }
    snprintf(path,sizeof(path),"%s/libEGL_mesa.so",directory);
    if (!cheems_window_open(window,surface,path,0,0,false)) return false;
    mesa_proc=dlsym(window->renderer,"eglGetProcAddress");
    if (!mesa_proc) return false;
    typedef const unsigned char *(*GetString)(unsigned int);
    GetString get_string=(GetString)mesa_proc("glGetString");
    const unsigned char *name=get_string ? get_string(0x1f02 /* GL_VERSION */) : NULL;
    int major=0,minor=0;
    if (!name || sscanf((const char *)name,"%d.%d",&major,&minor)!=2) return false;
    __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","desktop OpenGL %d.%d",major,minor);
    return major > 3 || (major == 3 && minor >= 2);
}

static void report_exception(JNIEnv *env, const char *root) {
    jthrowable throwable = (*env)->ExceptionOccurred(env);
    (*env)->ExceptionClear(env);
    jclass type = (*env)->GetObjectClass(env, throwable);
    jmethodID message = type == NULL ? NULL :
            (*env)->GetMethodID(env, type, "toString", "()Ljava/lang/String;");
    jstring reason = message == NULL ? NULL : (*env)->CallObjectMethod(env, throwable, message);
    const char *text = reason == NULL ? NULL : (*env)->GetStringUTFChars(env, reason, NULL);
    char path[1024];
    snprintf(path, sizeof(path), "%s/graphics/native-failure.txt", root);
    FILE *report = fopen(path, "w");
    if (report != NULL) {
        fprintf(report, "%s\n", text == NULL ? "Java exception without a printable message" : text);
        fclose(report);
    }
    if (text != NULL) (*env)->ReleaseStringUTFChars(env, reason, text);
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
}

static jint invoke_client(JNIEnv *hotspot, JNIEnv *android, jobjectArray arguments, const GameStartup *startup) {
    const char *main_type = (startup->loader == -1 || startup->loader == 159 || startup->loader == 160) ? "win/cheems/bootstrap/LegacyClient"
                          : startup->loader == -2 ? "com/mojang/minecraft/RubyDung"
                          : startup->loader == -3 ? "com/mojang/rubydung/RubyDung"
                          : startup->loader == 161 ? "win/cheems/bootstrap/StandaloneShaders"
                          : startup->loader >= 3 ? "win/cheems/bootstrap/ForgeClient"
                          : startup->loader == 2 ? "org/quiltmc/loader/impl/launch/knot/KnotClient"
                          : startup->loader == 1 ? "net/fabricmc/loader/impl/launch/knot/KnotClient" : "net/minecraft/client/main/Main";
    jclass entry = (*hotspot)->FindClass(hotspot, main_type);
    if (entry == NULL) return -31;
    jmethodID main = (*hotspot)->GetStaticMethodID(hotspot, entry, "main", "([Ljava/lang/String;)V");
    jclass string_class = (*hotspot)->FindClass(hotspot, "java/lang/String");
    if (main == NULL || string_class == NULL) return -32;

    jsize count = (*android)->GetArrayLength(android, arguments);
    const int size_count = startup->loader < 0 ? 0 : 4;
    jobjectArray args = (*hotspot)->NewObjectArray(hotspot, count + size_count, string_class, NULL);
    if (args == NULL) return -33;
    for (jsize i = 0; i < count; ++i) {
        jstring source = (*android)->GetObjectArrayElement(android, arguments, i);
        if (source == NULL) return -34;
        const jchar *chars = (*android)->GetStringChars(android, source, NULL);
        if (chars == NULL) return -34;
        jstring converted = (*hotspot)->NewString(hotspot, chars, (*android)->GetStringLength(android, source));
        (*android)->ReleaseStringChars(android, source, chars);
        (*android)->DeleteLocalRef(android, source);
        if (converted == NULL) return -34;
        (*hotspot)->SetObjectArrayElement(hotspot, args, i, converted);
        (*hotspot)->DeleteLocalRef(hotspot, converted);
        if ((*hotspot)->ExceptionCheck(hotspot)) return -34;
    }
    // Supply actual buffer dimensions instead of leaving the game with its
    // desktop defaults for logical window size and Android dimensions for pixels.
    char width[16], height[16];
    snprintf(width, sizeof(width), "%d", startup->width);
    snprintf(height, sizeof(height), "%d", startup->height);
    const char *size_args[] = {"--width", width, "--height", height};
    for (jsize i = 0; i < size_count; ++i) {
        jstring value = (*hotspot)->NewStringUTF(hotspot, size_args[i]);
        if (!value) return -34;
        (*hotspot)->SetObjectArrayElement(hotspot, args, count + i, value);
        (*hotspot)->DeleteLocalRef(hotspot, value);
        if ((*hotspot)->ExceptionCheck(hotspot)) return -34;
    }
    (*hotspot)->CallStaticVoidMethod(hotspot, entry, main, args);
    return 0;
}

#include "series26.h"
// Resolve the same video driver for vanilla and modded instances.
static bool matches_id(const char *path, const char *const ids[]) {
    const char *base = strrchr(path, '/');
    if (!base) return false;
    base++;
    for (; *ids; ++ids) {
        size_t size = strlen(*ids);
        if (!strncmp(base, *ids, size) && (!base[size] || !strcmp(base + size,"-fabric"))) return true;
    }
    return false;
}

static jint run_jvm(const char *root, JNIEnv *android, const char *game_classpath,
                    jobjectArray arguments, const char *game_log, const char *working_directory, bool entry_check,
                    const GameStartup *startup) {
    char jvm_path[1024], java_path[1024], home[1024], probe_classpath[4096];
    char *game_option = NULL;
    char jna_path[1024], audio_path[1024];
    char library_path[1024], gl_library[1024], glfw_library[1024], heap[32];
    record_stage(android, startup, startup->compatibility ? 7 : 4);
    snprintf(heap, sizeof(heap), "-Xmx%dm", startup->heap_mib);
    snprintf(jvm_path, sizeof(jvm_path), "%s/jre/lib/server/libjvm.so", root);
    snprintf(java_path, sizeof(java_path), "%s/jre/lib/libjava.so", root);
    snprintf(home, sizeof(home), "-Djava.home=%s/jre", root);
    snprintf(probe_classpath, sizeof(probe_classpath), "-Djava.class.path=%s/classes:%s/graphics/lwjgl.jar:%s/graphics/lwjgl-opengl.jar:%s/graphics/client.jar:%s/graphics/lwjgl-glfw.jar",
            root, root, root, root, root);
    snprintf(library_path, sizeof(library_path), "-Dorg.lwjgl.librarypath=%s/graphics", root);
    snprintf(gl_library, sizeof(gl_library), "-Dorg.lwjgl.opengl.libname=%s/graphics/%s", root,
             startup->ng ? "libng_gl4es.so" : startup->fixed_gl ? "libgl4es.so" : startup->modern ? "libmg201.so" : "libmobileglues.so");
    if (startup->mesa || scoped_renderer)
        snprintf(gl_library,sizeof(gl_library),"-Dorg.lwjgl.opengl.libname=%s/libcheemsprobe.so",root);
    snprintf(glfw_library, sizeof(glfw_library), "-Dorg.lwjgl.glfw.libname=%s/graphics/libglfw.so", root);
    snprintf(jna_path, sizeof(jna_path), "-Djna.boot.library.path=%s/graphics", root);
    snprintf(audio_path, sizeof(audio_path), "-Dorg.lwjgl.openal.libname=%s/graphics/libopenal.so", root);
    void *library = dlopen(jvm_path, RTLD_NOW | RTLD_GLOBAL);
    if (library == NULL) {
        __android_log_print(ANDROID_LOG_ERROR, "CheemsRenderer", "HotSpot load: %s", dlerror());
        return -11;
    }
    if (dlopen(java_path, RTLD_NOW | RTLD_GLOBAL) == NULL) return -12;
    // AWT in early clients loads libfontmanager from the JRE. Bionic
    // cannot resolve its sibling libfreetype by SONAME until it is loaded.
    // Do not override the separate LWJGL FreeType used by modern clients.
    if (startup->loader < 0) {
        char font_path[1024];
        snprintf(font_path,sizeof(font_path),"%s/jre/lib/libfreetype.so",root);
        if (dlopen(font_path, RTLD_NOW | RTLD_GLOBAL) == NULL) {
            __android_log_print(ANDROID_LOG_ERROR, "CheemsRenderer", "Legacy FreeType: %s", dlerror());
            return -39;
        }
    }
    // Android's linker does not search the adjacent JRE directory for libnio's dependency.
    char net_path[1024];
    snprintf(net_path, sizeof(net_path), "%s/jre/lib/libnet.so", root);
    if (dlopen(net_path, RTLD_NOW | RTLD_GLOBAL) == NULL) return -22;
    CreateVm create = (CreateVm)dlsym(library, "JNI_CreateJavaVM");
    if (create == NULL) return -13;

    // The dedicated game process needs writable locations for logs, saves and library caches.
    char working[PATH_MAX], temporary[PATH_MAX];
    char user_home[PATH_MAX + 32], java_tmp[PATH_MAX + 32];
    if (!realpath(working_directory == NULL ? root : working_directory, working) || chdir(working) != 0
            || snprintf(temporary, sizeof(temporary), "%s/tmp", working) >= (int)sizeof(temporary)
            || (mkdir(temporary, 0700) != 0 && errno != EEXIST)
            || setenv("TMPDIR", temporary, 1) != 0 || setenv("HOME", working, 1) != 0) return -35;
    snprintf(user_home, sizeof(user_home), "-Duser.home=%s", working);
    snprintf(java_tmp, sizeof(java_tmp), "-Djava.io.tmpdir=%s", temporary);
    if (game_classpath) {
        static const char prefix[] = "-Djava.class.path=";
        size_t bytes = sizeof(prefix) + strlen(game_classpath);
        game_option = malloc(bytes);
        if (game_option == NULL) return -33;
        snprintf(game_option, bytes, "%s%s", prefix, game_classpath);
    }
    JavaVMOption options[48] = {
        {user_home, NULL}, {java_tmp, NULL}, {home, NULL}, {game_option ? game_option : probe_classpath, NULL},
        {library_path, NULL}, {gl_library, NULL}, {glfw_library, NULL}, {jna_path, NULL},
        {audio_path, NULL}, {"-Djava.awt.headless=true", NULL},
        {"-Xms16m", NULL}, {heap, NULL},
        {"-Dorg.lwjgl.system.allocator=system", NULL}, {"-Xrs", NULL}
    };
    jint option_count = 0;
    while (options[option_count].optionString) option_count++;
    char libraries[PATH_MAX + 64];
    char legacy_width[64], legacy_height[64];
    if (startup->loader == -1) {
        snprintf(legacy_width,sizeof(legacy_width),"-Dcheems.surface.width=%d",startup->width);
        snprintf(legacy_height,sizeof(legacy_height),"-Dcheems.surface.height=%d",startup->height);
        options[option_count++].optionString = legacy_width;
        options[option_count++].optionString = legacy_height;
    }
    char pack_module[PATH_MAX + 64];
    if (startup->loader == 159) {
        options[option_count++].optionString = "-Dcheems.syncLegacyDisplay=true";
        snprintf(pack_module, sizeof(pack_module), "--patch-module=java.base=%s/legacy-pack.jar", root);
        options[option_count++].optionString = pack_module;
        options[option_count++].optionString = "-Djava.security.manager=allow";
    } else if ((startup->loader >= 3 && startup->loader < 159) || (startup->loader >= 162 && startup->loader <= 194)) {
        snprintf(libraries, sizeof(libraries), "-DlibraryDirectory=%s/../../libraries", working);
        options[option_count++].optionString = libraries;
        #include "forge-options.h"
    }
    char lwjgl_name[PATH_MAX + 64], spvc_name[PATH_MAX + 64], spv_name[PATH_MAX + 96], fabric_version[256];
    bool sdl = matches_id(working, sdl_ids);
    if (sdl || matches_id(working, glfw_vulkan_ids))
        options[option_count++].optionString = "-Dorg.lwjgl.vulkan.libname=libvulkan.so.1";
    if (sdl) {
        snprintf(lwjgl_name,sizeof(lwjgl_name),"-Dorg.lwjgl.libname=%s/graphics/libcheemslwjgl.so",root);
        options[option_count++].optionString = lwjgl_name;
        // 3.4.3 maps SPVC to libspirv-cross.so, whereas the Android
        // distribution ships the C API under its upstream shared SONAME.
        snprintf(spvc_name,sizeof(spvc_name),"-Dorg.lwjgl.spvc.libname=%s/graphics/libspirv-cross-c-shared.so",root);
        options[option_count++].optionString = spvc_name;
        // Use the standalone validator. Shader compilation and optimization stay with shaderc.
        snprintf(spv_name,sizeof(spv_name),"-Dorg.lwjgl.shaderc.spirv_tools.libname=%s/graphics/libSPIRV-Tools-shared.so",root);
        options[option_count++].optionString = spv_name;
    }
    // Ornithe's Fabric metadata explicitly requests the historical game ID.
    const char *instance = strrchr(working, '/');
#if defined(CHEEMS_TERRAIN_LAB) && CHEEMS_TERRAIN_LAB
    char pass_jar[PATH_MAX+64], pass_mask[48];
    if (startup->loader==1 && lab_missing_passes && os.context) {
        int n=snprintf(pass_jar,sizeof(pass_jar),"-Dfabric.addMods=%s/cheems-passes.jar",root);
        if (n>0 && (size_t)n<sizeof(pass_jar)) {
            snprintf(pass_mask,sizeof(pass_mask),"-Dcheems.lab.missingPasses=%d",lab_missing_passes);
            options[option_count++].optionString=pass_jar;
            options[option_count++].optionString=pass_mask;
            __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Iris missing pass mask=%d",lab_missing_passes);
        }
    }
#endif
    if (startup->loader == 1 && instance) {
        instance++;
        size_t len = strlen(instance);
        if (len > 8 && len < 129 && !strcmp(instance+len-8,"-ornithe")) {
            snprintf(fabric_version, sizeof(fabric_version), "-Dfabric.gameVersion=%.*s", (int)len-8, instance);
            options[option_count++].optionString = fabric_version;
        }
    }
    // The modern rendering pipeline streams uniform data. Use the LWJGL
    // fallback instead of exposing persistent mappings through GLES.
    if (startup->modern && !startup->mesa) {
        options[option_count++].optionString =
            "-Dorg.lwjgl.opengl.extensionFilter=GL_ARB_buffer_storage,GL_ARB_direct_state_access,GL_ARB_vertex_attrib_binding";
    }
    if (startup->loader == 2) {
        options[option_count++].optionString = "-XX:+UnlockDiagnosticVMOptions";
        options[option_count++].optionString = "-XX:-UseBASE64Intrinsics";
    }
    if (game_log && *game_log) options[option_count++].optionString = (char *)game_log;
    JavaVMInitArgs args = {JNI_VERSION_1_6, option_count, options, JNI_FALSE};
    JavaVM *vm;
    JNIEnv *env;
    jint created = create(&vm, (void **)&env, &args);
    free(game_option);
    if (created != JNI_OK) return -14;

    jint result = -15;
    if (game_classpath) {
        record_stage(android, startup, startup->compatibility ? 6 : 5);
        result = invoke_client(env, android, arguments, startup);
    } else {
        jclass probe = (*env)->FindClass(env, "Probe");
        if (probe != NULL) {
            jmethodID check = (*env)->GetStaticMethodID(env, probe, "check", "()I");
            if (check != NULL) result = (*env)->CallStaticIntMethod(env, probe, check);
        }
    }
    if ((*env)->ExceptionCheck(env)) {
        if (!game_classpath || entry_check) report_exception(env, root);
        else (*env)->ExceptionClear(env);
        result = -16;
    }
    // Non-daemon loader threads may outlive an exception in main(). Notify
    // the host before waiting for them, keeping the EGL surface alive.
    if (startup->loader > 0 && result == -16 && !entry_check)
        record_stage(android, startup, 13);
    (*vm)->DestroyJavaVM(vm);
    return result;
}

static jint run_on_surface(JNIEnv *env, const char *root, jobject surface, const char *classpath,
                           jobjectArray arguments, const char *log_option, const char *working_directory, bool entry_check,
                           GameStartup startup) {
    jint result = -17;
    ANativeWindow *native_window = ANativeWindow_fromSurface(env, surface);
    if (native_window != NULL) {
        CheemsWindow window = {0};
        char renderer[1024], cache[1024];
        bool pair = terrain_pair(working_directory, startup.compatibility, startup.fixed_gl);
        char fixed[1200];
        int written=snprintf(fixed,sizeof(fixed),"%s/graphics/libng_gl4es.so",root);
        startup.ng=pair && startup.fixed_gl && written>0 && (size_t)written<sizeof(fixed) && access(fixed,R_OK)==0;
        bool terrain = pair && !startup.fixed_gl &&
                       terrain_settings(root, cache, sizeof(cache));
        if (terrain) startup.modern = true;
        snprintf(renderer, sizeof(renderer), "%s/graphics/%s", root, startup.modern ? "libmg201.so" : "libmobileglues.so");
        if (!terrain) snprintf(cache, sizeof(cache), "%s/%s", root, startup.modern ? "mg201" : "mobileglues");
        if (startup.modern) mkdir(cache, 0700);
        setenv("MG_DIR_PATH", cache, 1);
        int view_width = ANativeWindow_getWidth(native_window);
        int view_height = ANativeWindow_getHeight(native_window);
        int target_width = view_width;
        int target_height = view_height;
        bool ready = false;
        bool sodium121=lab_sodium_121(working_directory,startup.compatibility,startup.fixed_gl);
        const char *profile=pair ? strrchr(working_directory,'/') : NULL;
        // Sodium 0.5 and 0.6 no longer ship the 0.4 chunk-rendering mixin.
        // Extend the Lab CPU backend only to exact, paired and tested files.
        bool neo_color=profile && !strcmp(profile,"/1.21.1-neoforge");
        bool newer_sodium=sodium121 || (profile &&
            (!strcmp(profile,"/1.20.1-fabric") || !strcmp(profile,"/1.21-fabric")));
        // The embedded Sodium 0.3.0 fork requires WorldRendererExtended,
        // and 0.4.0-alpha5 loses terrain with the low-uniform mixin policy.
        // Keep their native chunk renderer; do not apply the alpha6 profile.
        bool early_sodium=profile && (!strcmp(profile,"/1.17-fabric") ||
                                     !strcmp(profile,"/1.18-fabric"));
#if defined(CHEEMS_TERRAIN_LAB) && CHEEMS_TERRAIN_LAB
        // On MG201 these two pairs lose the block atlas and skin when the
        // pack supplies gbuffer stages. Keep final-only packs on their
        // validated renderer. Do not touch the pack or saved mixin choices.
        lab_missing_passes=0;
        if (profile && !startup.ng && (early_sodium || !strcmp(profile,"/1.17.1-fabric") ||
                                       !strcmp(profile,"/1.18.1-fabric"))) {
            jclass selector=(*env)->FindClass(env,"win/cheems/independent/LabShaderProfile");
            jmethodID check=selector ? (*env)->GetStaticMethodID(env,selector,"inspect","(Ljava/lang/String;)I") : NULL;
            jstring path=check ? (*env)->NewStringUTF(env,working_directory) : NULL;
            if (path) {
                int mask=(*env)->CallStaticIntMethod(env,selector,check,path);
                if (early_sodium) lab_missing_passes=mask & 3;
                else early_sodium=(mask & 4)!=0;
            }
            if (path) (*env)->DeleteLocalRef(env,path);
            if (selector) (*env)->DeleteLocalRef(env,selector);
            if ((*env)->ExceptionCheck(env)) {
                ANativeWindow_release(native_window);
                return -17;
            }
            __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Legacy Iris geometry path=%d",early_sodium);
        }
#endif
        if ((neo_color || early_sodium || newer_sodium || (pair && startup.fixed_gl)) && !startup.ng &&
            view_width>0 && view_height>0) {
            // The Android Zink library can fault before returning from context
            // creation on unsupported Vulkan devices. Keep it off this path.
            const char *driver="softpipe";
            record_stage(env,&startup,12);
            ready=offscreen_open(&os,root,native_window,view_width,view_height,
                                 startup.fixed_gl,driver);
            if (ready) {
                mesa_proc=os.proc;
                // Only the matched Oculus family uses this GLSL capability fix.
                os.fragment_color=os.fragment_color && (neo_color ||
                    (profile && !strncmp(profile,"/1.16.5-forge",13)));
                if (os.fragment_color)
                    __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer",
                        "Oculus GL3 color conversion via built-in fragment shader");
                if (profile && os.glsl330 && !strcmp(profile,"/1.20.1-fabric")) {
                    shader_driver=(ShaderSource)os.proc("glShaderSource");
                    iris330=shader_driver!=NULL;
                }
                if (newer_sodium) {
                    int defaults=lab_view_defaults(working_directory);
                    __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Softpipe view defaults=%d",defaults);
                }
                startup.fixed_gl=false;
            }
        }
        if (startup.fixed_gl) {
            // Up to 1.16.5 the client uses the fixed-function pipeline. Own EGL
            // here and initialize GL4ES only after its GLES context is current.
            snprintf(renderer, sizeof(renderer), "libEGL.so");
            setenv("LIBGL_ES", startup.ng ? "3" : "2", 1);
            setenv("LIBGL_GL", startup.ng ? "31" : "21", 1);
            if (startup.ng) {
                setenv("LIBGL_NORMALIZE","1",1);
                setenv("LIBGL_USE_MC_COLOR","1",1);
            }
        }
        if (!ready && !startup.fixed_gl && startup.mesa && !startup.compatibility && view_width>0 && view_height>0) {
            record_stage(env, &startup, 12);
            ready=open_mesa(&window,native_window,root);
            __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","Zink EGL initialized=%d",ready);
            if (!ready) {
                cheems_window_close(&window);
                window=(CheemsWindow){0};
                mesa_proc=NULL;
                unsetenv("EGL_PLATFORM");
                unsetenv("MESA_LOADER_DRIVER_OVERRIDE");
                unsetenv("GALLIUM_DRIVER");
                unsetenv("LIBGL_DRIVERS_PATH");
                unsetenv("MESA_SHADER_CACHE_DIR");
            }
        }
        startup.mesa=ready;
        if (!ready && !startup.compatibility && view_width > 0 && view_height > 0) {
            record_stage(env, &startup, 2);
            ready = cheems_window_open(&window, native_window, renderer, 0, 0, !startup.fixed_gl || startup.ng);
            if (!ready) cheems_window_close(&window);
        }
        if (!ready && view_width > 0 && view_height > 0) {
            startup.compatibility = true;
            if (startup.ng) {
                startup.ng=false;
                setenv("LIBGL_ES","2",1);
                setenv("LIBGL_GL","21",1);
                unsetenv("LIBGL_USE_MC_COLOR");
                unsetenv("LIBGL_NORMALIZE");
            }
            target_width = (view_width * 2 + 2) / 3;
            target_height = (view_height * 2 + 2) / 3;
            record_stage(env, &startup, 3);
            ready = cheems_window_open(&window, native_window, renderer, target_width, target_height, !startup.fixed_gl || startup.ng);
        }
        // Android may negotiate a different buffer geometry than the one
        // requested above. Use the same drawable pixels for LWJGL, GLFW and touch.
        if (ready && startup.loader == 159) {
            PFNEGLQUERYSURFACEPROC query = dlsym(window.renderer, "eglQuerySurface");
            EGLint width, height;
            if (query && query(window.display, window.surface, EGL_WIDTH, &width) &&
                query(window.display, window.surface, EGL_HEIGHT, &height) && width > 0 && height > 0) {
                target_width = width;
                target_height = height;
            }
            __android_log_print(ANDROID_LOG_INFO, "CheemsRenderer",
                "Forge view=%dx%d EGL=%dx%d", view_width, view_height, target_width, target_height);
        }
        if (ready && startup.fixed_gl) {
            if (!startup.ng) snprintf(fixed, sizeof(fixed), "%s/graphics/libgl4es.so", root);
            window.fixed_gl = dlopen(fixed, RTLD_NOW | RTLD_LOCAL);
            ready = window.fixed_gl && dlsym(window.fixed_gl, "glXGetProcAddress");
            if (!ready) result = -38;
        }
        if (ready) {
            char glfw_path[1024];
            snprintf(glfw_path, sizeof(glfw_path), "%s/graphics/libglfw.so", root);
            void *glfw = dlopen(glfw_path, RTLD_NOW | RTLD_LOCAL);
            AttachGlfw attach = glfw == NULL ? NULL : (AttachGlfw)dlsym(glfw, "cheemsGlfwAttach");
            if (attach == NULL) {
                result = -23;
            } else {
                CheemsGlfwSurface target = {
                    &window, bind_surface, swap_surface, set_interval, find_graphics_proc,
                    target_width, target_height,
                    (double)target_width / view_width, (double)target_height / view_height
                };
                startup.width = target.width;
                startup.height = target.height;
                attach(&target);
                typedef int (*ReadInput)(CheemsEvent *, int);
                typedef void (*AttachSDL)(const CheemsGlfwSurface *, ReadInput);
                AttachSDL attach_sdl = NULL;
                bool sdl = working_directory && matches_id(working_directory, sdl_ids);
                if (sdl) {
                    char library[1024];
                    snprintf(library,sizeof(library),"%s/graphics/libSDL3.so",root);
                    setenv("SDL_VIDEO_DRIVER", "cheems", 1);
                    void *handle = dlopen(library,RTLD_NOW|RTLD_LOCAL);
                    ReadInput input = (ReadInput)dlsym(glfw,"cheemsTakeInput");
                    if (handle && input) attach_sdl = (AttachSDL)dlsym(handle,"cheemsAttachSDL");
                    if (attach_sdl) attach_sdl(&target,input);
                }
                __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer","backend=%s terrain=%d",
                    os.context ? "OSMesa" : startup.mesa ? "Zink" : startup.ng ? "NGGL4ES" : startup.fixed_gl ? "GL4ES" :
                    startup.modern ? "MG201" : "MG", terrain && !startup.mesa);
                int vectors=0;
                if (terrain && !startup.mesa && !startup.compatibility) {
                    // Only count real GLES limits, not the GL wrapper's advertised limits.
                    void *gles=dlopen("libGLESv2.so",RTLD_NOW|RTLD_LOCAL);
                    typedef void (*GetInt)(unsigned int,int *);
                    GetInt read_limit=gles ? (GetInt)dlsym(gles,"glGetIntegerv") : NULL;
                    if (read_limit) read_limit(0x8DFB /* GL_MAX_VERTEX_UNIFORM_VECTORS */,&vectors);
                    if (gles) dlclose(gles);
                }
                if (terrain && !startup.mesa && !startup.compatibility &&
                    !strcmp(strrchr(working_directory,'/'),"/1.21.1-fabric"))
                    inspect_chunk_driver(window.renderer);
                atomic_store(&presented, 0);
                // Window initialization briefly made the context current on this
                // thread. A loader may create GLFW on another render thread.
                if (sdl && !attach_sdl) { result = -41; }
                else if (startup.loader > 0 && !bind_surface(&window, false)) {
                    result = -40;
                } else {
                    const char *instance = working_directory ? strrchr(working_directory, '/') : NULL;
                    // Keep LWJGL on the selected frontend for all chunk draw calls.
                    if ((terrain || (instance && !strncmp(instance, "/26.", 4))) && startup.modern &&
                            !startup.mesa && !startup.fixed_gl && !startup.compatibility) {
                        scoped_renderer = window.renderer;
                        void *lookup = dlsym(scoped_renderer, "glGenTextures");
                        __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer",
                                "scoped GL frontend, texture entry %s",
                                !lookup ? "missing" : lookup == dlsym(RTLD_DEFAULT, "glGenTextures")
                                    ? "shared" : "renderer-local");
                    }
                    if (terrain && !startup.mesa && !startup.compatibility &&
                            instance && !newer_sodium) {
                        if (vectors>0 && vectors<=256 && !test_compact_region(vectors)) {
                            int created=seed_legacy_config(working_directory);
                            __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer",
                                "%s low-uniform fresh instance mixin config=%d",instance+1,created);
                        }
                        if (!strcmp(instance,"/1.19-forge") ||
                                !strcmp(instance,"/1.17-fabric") || !strcmp(instance,"/1.17.1-fabric") || !strcmp(instance,"/1.18-fabric") ||
                                !strcmp(instance,"/1.18.1-fabric")) {
                            shader_driver=(ShaderSource)glXGetProcAddress("glShaderSource");
                            legacy_iris=shader_driver!=NULL;
                        }
                        if (!strncmp(instance,"/1.18.2-",8) && test_compact_region(vectors)) {
                            shader_driver=(ShaderSource)glXGetProcAddress("glShaderSource");
                            region118=shader_driver!=NULL;
                        }
                        __android_log_print(ANDROID_LOG_INFO,"CheemsRenderer",
                            "GLES vertex uniform vectors=%d region adapter=%d",vectors,region118);
                    }
                    // 164 and 166 are the two pinned Forge 1.16.5 profiles.
                    if ((startup.loader == 164 || startup.loader == 166) && working_directory &&
                            !startup.fixed_gl && !startup.compatibility) {
                        char mod[PATH_MAX];
                        int n=snprintf(mod,sizeof(mod),"%s/mods/oculus-mc1.16.5-1.4.8.jar",working_directory);
                        if (n>0 && (size_t)n<sizeof(mod) && access(mod,R_OK)==0) {
                            if (!startup.mesa) scoped_renderer=window.renderer;
                            shader_driver=(ShaderSource)glXGetProcAddress("glShaderSource");
                            if (!shader_driver) scoped_renderer=NULL;
                        }
                    }
                    result = run_jvm(root, env, classpath, arguments, log_option, working_directory, entry_check, &startup);
                    iris330=false;
                    legacy_iris=false;
                    region118=false;
                    shader_driver = NULL;
                    scoped_renderer = NULL;
                }
                chunks=(DrawOps){0};
                if (gles_chunks) dlclose(gles_chunks);
                gles_chunks=NULL;
                if (attach_sdl) attach_sdl(NULL,NULL);
                attach(NULL);
            }
            if (glfw != NULL) dlclose(glfw);
        }
        if (os.context) {
            mesa_proc=NULL;
            offscreen_close(&os);
            unsetenv("VULKAN_PTR");
            unsetenv("GALLIUM_DRIVER");
            unsetenv("MESA_SHADER_CACHE_DIR");
        } else cheems_window_close(&window);
        ANativeWindow_release(native_window);
    }
    return result;
}

JNIEXPORT jint JNICALL Java_win_cheems_independent_PadCheck_probeJava(
        JNIEnv *env, jclass type, jstring directory, jobject surface) {
    (void)type;
    const char *root = (*env)->GetStringUTFChars(env, directory, NULL);
    if (root == NULL) return -10;
    jint result = run_on_surface(env, root, surface, NULL, NULL, NULL, NULL, false, (GameStartup){.heap_mib = 128});
    (*env)->ReleaseStringUTFChars(env, directory, root);
    return result;
}

static jint launch(JNIEnv *env, jstring directory, jobject surface, jstring classpath,
                   jobjectArray arguments, jstring logging, jstring working_directory, bool entry_check, GameStartup startup) {
    if (!directory || !surface || !classpath || !arguments || !logging) return -10;
    const char *root = (*env)->GetStringUTFChars(env, directory, NULL);
    if (root == NULL) return -10;
    const char *jars = (*env)->GetStringUTFChars(env, classpath, NULL);
    const char *log = jars ? (*env)->GetStringUTFChars(env, logging, NULL) : NULL;
    const char *working = log && working_directory ? (*env)->GetStringUTFChars(env, working_directory, NULL) : NULL;
    jint result = log && (!working_directory || working)
        ? run_on_surface(env, root, surface, jars, arguments, log, working, entry_check, startup) : -10;
    if (working) (*env)->ReleaseStringUTFChars(env, working_directory, working);
    if (log) (*env)->ReleaseStringUTFChars(env, logging, log);
    if (jars) (*env)->ReleaseStringUTFChars(env, classpath, jars);
    (*env)->ReleaseStringUTFChars(env, directory, root);
    return result;
}

JNIEXPORT jint JNICALL Java_win_cheems_independent_GameActivity_launchClient(
        JNIEnv *env, jobject activity, jstring directory, jobject surface, jstring classpath,
        jobjectArray arguments, jstring logging, jstring working_directory, jint heap, jboolean compatibility, jint loader, jboolean modern, jboolean mesa, jboolean fixed_gl) {
    jclass type = (*env)->GetObjectClass(env, activity);
    if (!type) return -10;
    jmethodID stage = (*env)->GetMethodID(env, type, "recordStage", "(I)V");
    if (!stage) return -10;
    GameStartup startup = {activity, stage, heap < 512 || heap > 1536 ? 768 : heap, compatibility, loader, modern, mesa, fixed_gl, false, 0, 0};
    return launch(env, directory, surface, classpath, arguments, logging, working_directory, false, startup);
}

JNIEXPORT jint JNICALL Java_win_cheems_independent_PadCheck_probeClientEntry(
        JNIEnv *env, jclass type, jstring directory, jobject surface, jstring classpath,
        jobjectArray arguments, jstring logging) {
    (void)type;
    return launch(env, directory, surface, classpath, arguments, logging, NULL, true, (GameStartup){.heap_mib = 128});
}
