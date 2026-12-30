#ifndef CHEEMS_LAB_MIXINS_H
#define CHEEMS_LAB_MIXINS_H
#include <fcntl.h>
#include <sys/stat.h>
#include <errno.h>
#include <string.h>
#include <unistd.h>

// Called only on a verified Lab pair. Never replace even an empty config.
// A previous launch, a saved world directory or a symlink is not a fresh instance.
static int seed_legacy_config(const char *dir) {
#if !defined(CHEEMS_TERRAIN_LAB) || !CHEEMS_TERRAIN_LAB
    (void)dir;
    return 0;
#else
    const char *name=dir?strrchr(dir,'/'):NULL;
    if (!name) return 0;
    const char *file;
    if (!strcmp(name,"/1.18.2-fabric") ||
        !strcmp(name,"/1.17-fabric") || !strcmp(name,"/1.17.1-fabric") ||
        !strcmp(name,"/1.18-fabric") ||
        !strcmp(name,"/1.18.1-fabric") ||
        !strcmp(name,"/1.19-fabric") ||
        !strcmp(name,"/1.19.1-fabric") ||
        !strcmp(name,"/1.19.3-fabric") ||
        !strcmp(name,"/1.20-fabric") ||
        !strcmp(name,"/1.19.2-fabric") ||
        !strcmp(name,"/1.19.4-fabric")) file="sodium-mixins.properties";
    else if (!strcmp(name,"/1.19-forge") || !strcmp(name,"/1.19.1-forge") ||
        !strcmp(name,"/1.19.2-forge") || !strcmp(name,"/1.18.2-forge") || !strcmp(name,"/1.18.2-forge-40.3.11"))
        file="rubidium-mixins.properties";
    else return 0;
    int root=open(dir,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
    if (root<0) return -1;
    int result=0;
    struct stat st;
    if (fstatat(root,"logs/latest.log",&st,AT_SYMLINK_NOFOLLOW)==0 || errno!=ENOENT ||
        fstatat(root,"saves",&st,AT_SYMLINK_NOFOLLOW)==0 || errno!=ENOENT ||
        fstatat(root,"config/sodium-options.json",&st,AT_SYMLINK_NOFOLLOW)==0 || errno!=ENOENT ||
        fstatat(root,"config/rubidium-options.json",&st,AT_SYMLINK_NOFOLLOW)==0 || errno!=ENOENT) goto end;
    if (mkdirat(root,"config",0700) && errno!=EEXIST) { result=-1; goto end; }
    int config=openat(root,"config",O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC);
    if (config<0) {result=-1;goto end;}
    int fd=openat(config,file,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC,0600);
    if (fd>=0) {
        static const char line[]="mixin.features.chunk_rendering=false\n";
        ssize_t written=write(fd,line,sizeof(line)-1);
        if (close(fd) || written!=(ssize_t)(sizeof(line)-1)) {
            unlinkat(config,file,0);
            result=-1;
        } else result=1;
    } else if (errno!=EEXIST) result=-1;
    close(config);
end:
    close(root);
    return result;
#endif
}
#endif
