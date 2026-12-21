// LWJGL 3.4.2+ queries the Android heap page size at startup.
#include <jni.h>
#include <unistd.h>
JNIEXPORT jint JNICALL Java_org_lwjgl_system_MemoryUtil_ngetPageSize(JNIEnv *env, jclass cls) {
    return (jint)getpagesize();
}
JNIEXPORT jint JNICALL Java_org_lwjgl_system_MemoryUtil_ngetCacheLineSize(JNIEnv *env, jclass cls) {
#ifdef _SC_LEVEL1_DCACHE_LINESIZE
    long bytes = sysconf(_SC_LEVEL1_DCACHE_LINESIZE);
    if (bytes > 0) return (jint)bytes;
#endif
    return 64;
}
// Upcalls in the underlying Android 3.4.1 library live until game-process exit.
JNIEXPORT void JNICALL Java_org_lwjgl_system_Upcalls_shutdown(JNIEnv *env, jclass cls) {}
