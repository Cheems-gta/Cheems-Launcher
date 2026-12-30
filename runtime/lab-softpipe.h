#ifndef CHEEMS_LAB_SOFTPIPE_H
#define CHEEMS_LAB_SOFTPIPE_H
#include <fcntl.h>
#include <string.h>
#include <sys/stat.h>
#include <errno.h>
#include <unistd.h>

// Software rasterization shares CPU time with chunk building. Bound the initial
// work queue on new matched Lab instances only. Never rewrite existing choices.
static int lab_view_defaults(const char *dir) {
#if !defined(CHEEMS_TERRAIN_LAB) || !CHEEMS_TERRAIN_LAB
    (void)dir;
    return 0;
#else
    const char *id=dir ? strrchr(dir,'/') : NULL;
    if (!id || (strcmp(id,"/1.21.1-fabric") && strcmp(id,"/1.21-fabric") &&
                strcmp(id,"/1.20.1-fabric"))) return 0;
    int root=open(dir,O_DIRECTORY|O_CLOEXEC|O_NOFOLLOW|O_RDONLY);
    if (root<0) return -1;
    int result=0;
    struct stat st;
    char text[4097];
    if (fstatat(root,"saves",&st,AT_SYMLINK_NOFOLLOW)==0 || errno!=ENOENT ||
        fstatat(root,"logs",&st,AT_SYMLINK_NOFOLLOW)==0 || errno!=ENOENT) goto done;
    int fd=openat(root,"options.txt",O_RDWR|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK|O_APPEND);
    if (fd<0) goto done;
    if (fstat(fd,&st)==0 && S_ISREG(st.st_mode) && st.st_nlink==1 &&
        st.st_size>=0 && st.st_size<(off_t)sizeof(text) &&
        read(fd,text,sizeof(text))==st.st_size) {
        size_t size=(size_t)st.st_size;
        text[size]=0;
        if (!memchr(text,0,size) && !strstr(text,"renderDistance:") &&
            !strstr(text,"simulationDistance:") && !strstr(text,"version:")) {
            static const char settings[]="\nrenderDistance:4\nsimulationDistance:5\n";
            const char *add=settings+(!size || text[size-1]=='\n');
            ssize_t written=write(fd,add,strlen(add));
            result=written==(ssize_t)strlen(add) ? 1 : -1;
            if (result<0 && written>0 && ftruncate(fd,(off_t)size)) result=-2;
        }
    }
    close(fd);
done:
    close(root);
    return result;
#endif
}
#endif
