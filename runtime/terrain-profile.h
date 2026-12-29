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
    if (!dir || compatibility || fixed) return false;
    const char *instance = strrchr(dir, '/');
    if (!instance) return false;
    static const char *const pairs[][3] = {
        {"/1.21.1-fabric","iris-fabric-1.8.8+mc1.21.1.jar","sodium-fabric-0.6.13+mc1.21.1.jar"},
        {"/1.18.2-fabric","iris-mc1.18.2-1.6.11.jar","sodium-fabric-mc1.18.2-0.4.1+build.15.jar"},
        {"/1.18.2-forge","oculus-mc1.18.2-1.6.4.jar","rubidium-0.5.6.jar"}
    };
    for (size_t row=0; row<sizeof(pairs)/sizeof(pairs[0]); ++row) {
        if (strncmp(instance,pairs[row][0],strlen(pairs[row][0]))) continue;
        const char *tail = instance + strlen(pairs[row][0]);
        if (*tail && (*tail!='-' || strcmp(pairs[row][0],"/1.18.2-forge"))) continue;
        for (int i=1; i<=2; ++i) {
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
