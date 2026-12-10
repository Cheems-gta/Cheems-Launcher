#include "window.h"

#include <android/native_window_jni.h>
#include <dlfcn.h>
#include <stdint.h>
#include <jni.h>
#include <stdio.h>
#include <stdlib.h>

typedef jint (*CreateVm)(JavaVM **, void **, void *);

static jboolean swap_frame(JNIEnv *env, jclass type, jlong handle) {
    (void)env;
    (void)type;
    CheemsWindow *window = (CheemsWindow *)(intptr_t)handle;
    return cheems_window_swap(window) ? JNI_TRUE : JNI_FALSE;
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

static jint run_probe(const char *root, CheemsWindow *window) {
    char jvm_path[1024], java_path[1024], home[1024], classpath[4096];
    char library_path[1024], gl_library[1024];
    snprintf(jvm_path, sizeof(jvm_path), "%s/jre/lib/server/libjvm.so", root);
    snprintf(java_path, sizeof(java_path), "%s/jre/lib/libjava.so", root);
    snprintf(home, sizeof(home), "-Djava.home=%s/jre", root);
    snprintf(classpath, sizeof(classpath), "-Djava.class.path=%s/classes:%s/graphics/lwjgl.jar:%s/graphics/lwjgl-opengl.jar:%s/graphics/client.jar",
            root, root, root, root);
    snprintf(library_path, sizeof(library_path), "-Dorg.lwjgl.librarypath=%s/graphics", root);
    snprintf(gl_library, sizeof(gl_library), "-Dorg.lwjgl.opengl.libname=%s/graphics/libmobileglues.so", root);
    void *library = dlopen(jvm_path, RTLD_NOW | RTLD_GLOBAL);
    if (library == NULL) return -11;
    if (dlopen(java_path, RTLD_NOW | RTLD_GLOBAL) == NULL) return -12;
    // Android's linker does not search the adjacent JRE directory for libnio's dependency.
    char net_path[1024];
    snprintf(net_path, sizeof(net_path), "%s/jre/lib/libnet.so", root);
    if (dlopen(net_path, RTLD_NOW | RTLD_GLOBAL) == NULL) return -22;
    CreateVm create = (CreateVm)dlsym(library, "JNI_CreateJavaVM");
    if (create == NULL) return -13;

    JavaVMOption options[] = {
        {home, NULL}, {classpath, NULL}, {library_path, NULL}, {gl_library, NULL}, {"-Djava.awt.headless=true", NULL},
        {"-Xms16m", NULL}, {"-Xmx128m", NULL}, {"-XX:+UseSerialGC", NULL},
        {"-Xrs", NULL}
    };
    JavaVMInitArgs args = {
        JNI_VERSION_1_6, sizeof(options) / sizeof(options[0]), options, JNI_FALSE
    };
    JavaVM *vm;
    JNIEnv *env;
    if (create(&vm, (void **)&env, &args) != JNI_OK) return -14;

    jint result = -15;
    jclass probe = (*env)->FindClass(env, "Probe");
    if (probe != NULL) {
        JNINativeMethod methods[] = {{"swapFrame", "(J)Z", (void *)swap_frame}};
        if ((*env)->RegisterNatives(env, probe, methods, 1) == JNI_OK) {
            jmethodID check = (*env)->GetStaticMethodID(env, probe, "check", "(J)I");
            if (check != NULL) {
                result = (*env)->CallStaticIntMethod(env, probe, check, (jlong)(intptr_t)window);
            }
        }
    }
    if ((*env)->ExceptionCheck(env)) {
        report_exception(env, root);
        result = -16;
    }
    (*vm)->DestroyJavaVM(vm);
    return result;
}

JNIEXPORT jint JNICALL Java_win_cheems_independent_PadCheck_probeJava(
        JNIEnv *env, jclass type, jstring directory, jobject surface) {
    (void)type;
    const char *root = (*env)->GetStringUTFChars(env, directory, NULL);
    if (root == NULL) return -10;
    jint result = -17;
    ANativeWindow *native_window = ANativeWindow_fromSurface(env, surface);
    if (native_window != NULL) {
        CheemsWindow window;
        char renderer[1024], cache[1024];
        snprintf(renderer, sizeof(renderer), "%s/graphics/libmobileglues.so", root);
        snprintf(cache, sizeof(cache), "%s/mobileglues", root);
        setenv("MG_DIR_PATH", cache, 1);
        if (cheems_window_open(&window, native_window, renderer)) {
            result = run_probe(root, &window);
        }
        cheems_window_close(&window);
        ANativeWindow_release(native_window);
    }
    (*env)->ReleaseStringUTFChars(env, directory, root);
    return result;
}
