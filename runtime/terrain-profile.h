#ifndef CHEEMS_TERRAIN_PROFILE_H
#define CHEEMS_TERRAIN_PROFILE_H
#include <errno.h>
#include <stdbool.h>
#include <sys/stat.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

// Narrow opt-in for the exact pairs installed by the component picker.
// Never write to the instance, shared MG settings, or its shader packs.
static bool terrain_pair(const char *dir, bool compatibility, bool fixed) {
#if !defined(CHEEMS_TERRAIN_LAB) || !CHEEMS_TERRAIN_LAB
    return false;
#endif
    if (!dir || compatibility) return false;
    const char *instance = strrchr(dir, '/');
    if (!instance) return false;
    static const char *const pairs[][3] = {
        {"/1.16.5-fabric","iris-mc1.16.5-1.4.5.jar","sodium-fabric-mc1.16.5-0.2.0+build.4.jar"},
        {"/1.16.5-forge","oculus-mc1.16.5-1.4.8.jar","rubidium-mc1.16.5-0.2.13.jar"},
        {"/1.21.1-fabric","iris-fabric-1.8.8+mc1.21.1.jar","sodium-fabric-0.6.13+mc1.21.1.jar"},
        {"/1.17.1-fabric","iris-mc1.17.1-1.2.7.jar","sodium-fabric-mc1.17.1-0.3.4+build.13.jar"},
        {"/1.18-fabric","iris-mc1.18.1-1.1.3.jar","sodium-fabric-mc1.18-0.4.0-alpha5+build.9.jar"},
        {"/1.18.1-fabric","iris-mc1.18.1-1.2.0-pre.jar","sodium-fabric-mc1.18.1-0.4.0-alpha6+build.14.jar"},
        {"/1.21.1-neoforge","neoculus-mc1.21.1-1.8.7.jar","embeddium-1.0.15+mc1.21.1.jar"},
        // This release embeds its Sodium fork inside the Iris JAR.
        {"/1.17-fabric","iris-mc1.17-1.1.1.jar",NULL},
        {"/1.19-forge","oculus-mc1.19-1.2.5.jar","rubidium-0.6.1.jar"},
        {"/1.19.1-forge","oculus-mc1.19-1.2.5a.jar","rubidium-0.6.1.jar"},
        {"/1.19.2-forge","oculus-mc1.19.2-1.6.9a.jar","rubidium-mc1.19.2-0.6.2c.jar"},
        {"/1.19-fabric","iris-mc1.19.2-1.6.11.jar","sodium-fabric-mc1.19.2-0.4.4+build.18.jar"},
        {"/1.19.1-fabric","iris-mc1.19.2-1.6.11.jar","sodium-fabric-mc1.19.2-0.4.4+build.18.jar"},
        {"/1.19.3-fabric","iris-mc1.19.3-1.5.2.jar","sodium-fabric-mc1.19.3-0.4.9+build.23.jar"},
        {"/1.20-fabric","iris-mc1.20-1.6.4.jar","sodium-fabric-mc1.20-0.4.10+build.27.jar"},
        {"/1.20.1-fabric","iris-1.7.6+mc1.20.1.jar","sodium-fabric-0.5.12-beta.2+mc1.20.1.jar"},
        {"/1.21-fabric","iris-fabric-1.8.8+mc1.21.1.jar","sodium-fabric-0.6.13+mc1.21.1.jar"},
        {"/1.19.2-fabric","iris-mc1.19.2-1.6.11.jar","sodium-fabric-mc1.19.2-0.4.4+build.18.jar"},
        {"/1.19.4-fabric","iris-mc1.19.4-1.6.11.jar","sodium-fabric-mc1.19.4-0.4.10+build.24.jar"},
        {"/1.18.2-fabric","iris-mc1.18.2-1.6.11.jar","sodium-fabric-mc1.18.2-0.4.1+build.15.jar"},
        {"/1.18.2-forge","oculus-mc1.18.2-1.6.4.jar","rubidium-0.5.6.jar"}
    };
    for (size_t row=0; row<sizeof(pairs)/sizeof(pairs[0]); ++row) {
        if (strncmp(instance,pairs[row][0],strlen(pairs[row][0]))) continue;
        const char *tail = instance + strlen(pairs[row][0]);
        if (fixed != (strncmp(instance,"/1.16.5-",8)==0)) continue;
        if (*tail && strcmp(instance,"/1.18.2-forge-40.3.11") &&
                strcmp(instance,"/1.16.5-forge-36.2.41")) continue;
        for (int i=1; i<=2 && pairs[row][i]; ++i) {
            char path[4096];
            struct stat st;
            int n=snprintf(path,sizeof(path),"%s/mods/%s",dir,pairs[row][i]);
            if (n<=0 || (size_t)n>=sizeof(path) || stat(path,&st) || !S_ISREG(st.st_mode) ||
                    st.st_size<=0 || access(path,R_OK)) return false;
        }
        return true;
    }
    return false;
}

// A Sodium-only control must not fall back to a different renderer when
// Iris is disabled. Do not broaden terrain_pair or seed any mixin settings.
static bool lab_sodium_121(const char *dir, bool compatibility, bool fixed) {
#if !defined(CHEEMS_TERRAIN_LAB) || !CHEEMS_TERRAIN_LAB
    (void)dir; (void)compatibility; (void)fixed;
    return false;
#else
    const char *id=dir ? strrchr(dir,'/') : NULL;
    if (fixed || compatibility || !id || strcmp(id,"/1.21.1-fabric")) return false;
    char file[4096];
    struct stat st;
    int n=snprintf(file,sizeof(file),"%s/mods/sodium-fabric-0.6.13+mc1.21.1.jar",dir);
    return n>0 && (size_t)n<sizeof(file) && !stat(file,&st) &&
           S_ISREG(st.st_mode) && st.st_size>0 && !access(file,R_OK);
#endif
}

static bool terrain_settings(const char *root, char *out, size_t size) {
    char file[4096], temp[4096];
    int n=snprintf(out,size,"%s/mg-terrain-v1",root);
    if (n<=0 || (size_t)n>=size) return false;
    if (mkdir(out,0700) && errno!=EEXIST) return false;
    n=snprintf(file,sizeof(file),"%s/config.json",out);
    if (n<=0 || (size_t)n>=sizeof(file)) return false;
    n=snprintf(temp,sizeof(temp),"%s/.pending",out);
    if (n<=0 || (size_t)n>=sizeof(temp)) return false;
    FILE *f=fopen(temp,"w");
    if (!f) return false;
    // Prefer individual base-vertex draws over software indirect batching.
    bool ok=fputs("{\"multidrawOrderElementsBaseVertex\":\"basevertex,unroll\"}\n",f)>=0;
    if (fclose(f) || !ok || rename(temp,file)) {
        unlink(temp);
        return false;
    }
    return true;
}
#endif
