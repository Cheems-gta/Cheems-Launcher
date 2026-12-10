#include <dlfcn.h>
#include <jni.h>
#include <stdio.h>
#include <stdlib.h>

typedef jint (*CreateVm)(JavaVM **, void **, void *);

static jint run_probe(const char *root) {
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
        JNI_VERSION_1_8, sizeof(options) / sizeof(options[0]), options, JNI_FALSE
    };
    JavaVM *vm;
    JNIEnv *env;
    if (create(&vm, (void **)&env, &args) != JNI_OK) return -14;

    jint result = -15;
    jclass probe = (*env)->FindClass(env, "Probe");
    if (probe != NULL) {
        jmethodID check = (*env)->GetStaticMethodID(env, probe, "check", "()I");
        if (check != NULL) result = (*env)->CallStaticIntMethod(env, probe, check);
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
        JNIEnv *env, jclass type, jstring directory) {
    (void)type;
    const char *root = (*env)->GetStringUTFChars(env, directory, NULL);
    if (root == NULL) return -10;
    jint result = run_probe(root);
    (*env)->ReleaseStringUTFChars(env, directory, root);
    return result;
}
