#include "window.h"

#include <GLES3/gl3.h>
#include <android/native_window_jni.h>
#include <dlfcn.h>
#include <stdint.h>
#include <jni.h>
#include <stdio.h>
#include <stdlib.h>

typedef jint (*CreateVm)(JavaVM **, void **, void *);

static jboolean draw_frame(JNIEnv *env, jclass type, jlong handle) {
    (void)env;
    (void)type;
    CheemsWindow *window = (CheemsWindow *)(intptr_t)handle;
    glClearColor(0.125f, 0.625f, 0.875f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    GLubyte pixel[4];
    glReadPixels(0, 0, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
    if (glGetError() != GL_NO_ERROR || pixel[0] < 30 || pixel[0] > 34
            || pixel[1] < 157 || pixel[1] > 162 || pixel[2] < 220 || pixel[2] > 226) return JNI_FALSE;
    return cheems_window_swap(window) ? JNI_TRUE : JNI_FALSE;
}

static jint run_probe(const char *root, CheemsWindow *window) {
    char jvm_path[1024], java_path[1024], home[1024], classpath[1024];
    snprintf(jvm_path, sizeof(jvm_path), "%s/jre/lib/server/libjvm.so", root);
    snprintf(java_path, sizeof(java_path), "%s/jre/lib/libjava.so", root);
    snprintf(home, sizeof(home), "-Djava.home=%s/jre", root);
    snprintf(classpath, sizeof(classpath), "-Djava.class.path=%s/classes", root);
    void *library = dlopen(jvm_path, RTLD_NOW | RTLD_GLOBAL);
    if (library == NULL) return -11;
    if (dlopen(java_path, RTLD_NOW | RTLD_GLOBAL) == NULL) return -12;
    CreateVm create = (CreateVm)dlsym(library, "JNI_CreateJavaVM");
    if (create == NULL) return -13;

    JavaVMOption options[] = {
        {home, NULL}, {classpath, NULL}, {"-Djava.awt.headless=true", NULL},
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
        JNINativeMethod methods[] = {{"drawFrame", "(J)Z", (void *)draw_frame}};
        if ((*env)->RegisterNatives(env, probe, methods, 1) == JNI_OK) {
            jmethodID check = (*env)->GetStaticMethodID(env, probe, "check", "(J)I");
            if (check != NULL) {
                result = (*env)->CallStaticIntMethod(env, probe, check, (jlong)(intptr_t)window);
            }
        }
    }
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionDescribe(env);
        (*env)->ExceptionClear(env);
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
        if (cheems_window_open(&window, native_window)) {
            result = run_probe(root, &window);
        }
        cheems_window_close(&window);
        ANativeWindow_release(native_window);
    }
    (*env)->ReleaseStringUTFChars(env, directory, root);
    return result;
}
