#!/usr/bin/env bash
# A preloaded system GLES export must not shadow the chosen renderer.
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat >"$work/frontend.c" <<'C'
#include <string.h>
void glGenTextures(void) {}
static void extension(void) {}
void (*glXGetProcAddress(const char *name))(void) {
    return !strcmp(name,"glAliasEXT") ? extension : NULL;
}
C
cat >"$work/check.c" <<'C'
#include "renderer-lookup.h"
#include <assert.h>
void glGenTextures(void) {}
int main(int argc, char **argv) {
    assert(argc==2);
    void *driver=dlopen(argv[1],RTLD_LOCAL|RTLD_NOW);
    assert(driver);
    assert(dlsym(RTLD_DEFAULT, "glGenTextures") == (void *)glGenTextures);
    CheemsGraphicsProc tex=cheems_renderer_proc(driver,"glGenTextures");
    assert(tex && tex != glGenTextures);
    assert(cheems_renderer_proc(driver,"glAliasEXT"));
    assert(!cheems_renderer_proc(driver,"glUnknownEXT"));
    assert(!cheems_renderer_proc(NULL,"glGenTextures"));
    dlclose(driver);
    return 0;
}
C
cc -Wall -Werror -shared -fPIC "$work/frontend.c" -o "$work/frontend.so"
cc -Wall -Werror -Iruntime -rdynamic "$work/check.c" -ldl -o "$work/check"
"$work/check" "$work/frontend.so"
