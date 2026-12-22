// Host-side regression for runtime/cheems-sdl.c, using SDL's real structs.
// Copy the Cheems driver into SDL src/video as in runtime/build-sdl.sh.
// gcc -Iinclude -Iinclude/build_config -Isrc -Isrc/video -ffunction-sections
//     -fdata-sections -Wl,--gc-sections /path/to/sdl-window-test.c -o test
#include "cheems-sdl.c"
#include <assert.h>

static int displayed;
static bool current;
static SDL_Window *keyboard, *mouse;
bool SDL_SetError(const char *message, ...) { return false; }
bool SDL_SetKeyboardFocus(SDL_Window *window) { keyboard=window; return true; }
void SDL_SetMouseFocus(SDL_Window *window) { mouse=window; }
static bool bind(void *data, bool enable) { current=enable; return true; }
static bool swap(void *data) { assert(current); displayed++; return true; }

int main(void)
{
    SDL_Window probe = {0}, game = {0}, extra = {0};
    surface = (CheemsGlfwSurface){
        .window=&displayed, .width=1280, .height=720, .bind=bind, .swap=swap
    };
    assert(create_window(NULL, &probe, 0));
    SDL_GLContext gl = create_gl(NULL, &probe);
    assert(gl && current);
    assert(create_window(NULL, &game, 0));
    assert(game.w == 1280 && game.h == 720);
    assert(!create_window(NULL, &extra, 0));
    assert(!bind_gl(NULL, &extra, gl));
    assert(bind_gl(NULL, &game, gl));
    show_window(NULL, &game);
    assert(!present(NULL, &probe));
    assert(present(NULL, &game));
    held = relative = true;
    destroy_window(NULL, &probe);
    assert(owner == &game && keyboard == &game && mouse == &game && held && relative);
    assert(current && present(NULL, &game) && displayed == 2);
    assert(!bind_gl(NULL, &probe, gl));
    assert(release_gl(NULL, gl) && !current);
    destroy_window(NULL, &game);
    assert(!owner && !background && !held && !relative);
    // Aborted replacement restores the first SDL window.
    assert(create_window(NULL, &probe, 0));
    assert(create_window(NULL, &game, 0));
    destroy_window(NULL, &game);
    assert(owner == &probe && !background);
    close_video(NULL);
    assert(!owner && !background);
    return 0;
}
