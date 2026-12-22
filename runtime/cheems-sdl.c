// Cheems single Surface backend for SDL3. Built in SDL's src/video directory.
// The Android Activity owns EGL and supplies input via the existing Cheems queue.
#include "../SDL_internal.h"
#include "SDL_sysvideo.h"
#include "../events/SDL_keyboard_c.h"
#include "../events/SDL_mouse_c.h"
#include "../events/SDL_windowevents_c.h"
#include "glfw-surface.h"

static CheemsGlfwSurface surface;
static int (*drain)(CheemsEvent *, int);
// RenderPearl creates a temporary GL window, then moves the context to
// the game window before destroying the first one. Both have the same
// underlying Android Surface. Only the foreground window gets input.
static SDL_Window *owner, *background;
static bool relative, held;
static int interval;
extern void SDLCALL SDL_SetMainReady(void);

SDL_DECLSPEC void cheemsAttachSDL(const CheemsGlfwSurface *target, int (*readEvents)(CheemsEvent *, int))
{
    if (target) {
        SDL_SetMainReady();
        surface = *target;
        drain = readEvents;
    } else {
        SDL_zero(surface);
        drain = NULL;
        owner = background = NULL;
        held = relative = false;
    }
}

static bool set_relative(bool enabled)
{
    relative = enabled;
    return true;
}

static bool init_video(SDL_VideoDevice *device)
{
    if (!surface.window || !drain) return SDL_SetError("Cheems Surface missing");
    SDL_DisplayMode mode = {0};
    mode.format = SDL_PIXELFORMAT_XRGB8888;
    mode.w = surface.width;
    mode.h = surface.height;
    mode.refresh_rate = 60;
    SDL_GetMouse()->SetRelativeMouseMode = set_relative;
    return SDL_AddBasicVideoDisplay(&mode) != 0;
}
static void destroy_device(SDL_VideoDevice *device) { SDL_free(device); }
static void close_video(SDL_VideoDevice *device)
{
    owner = background = NULL;
    held = relative = false;
}
static bool attached(SDL_Window *window)
{
    return surface.window && window && (window == owner || window == background);
}
static void resize_window(SDL_VideoDevice *device, SDL_Window *window)
{
    SDL_SendWindowEvent(window, SDL_EVENT_WINDOW_RESIZED, surface.width, surface.height);
}
static bool create_window(SDL_VideoDevice *device, SDL_Window *window, SDL_PropertiesID props)
{
    if (!surface.window || background) return SDL_SetError("No free Cheems Surface window slot");
    background = owner;
    owner = window;
    window->w = surface.width;
    window->h = surface.height;
    window->x = window->y = 0;
    return true;
}
static void show_window(SDL_VideoDevice *device, SDL_Window *window)
{
    if (!attached(window)) return;
    if (window != owner) {
        background = owner;
        owner = window;
    }
    SDL_SetKeyboardFocus(window);
    SDL_SetMouseFocus(window);
}
static void destroy_window(SDL_VideoDevice *device, SDL_Window *window)
{
    if (window == owner) {
        held = relative = false;
        owner = background;
        background = NULL;
    } else if (window == background) {
        background = NULL;
    }
}

static bool load_gl(SDL_VideoDevice *device, const char *path) { return surface.window != NULL; }
static void unload_gl(SDL_VideoDevice *device) {}
static SDL_FunctionPointer get_gl(SDL_VideoDevice *device, const char *proc)
{
    return surface.proc(surface.window, proc);
}
static bool bind_gl(SDL_VideoDevice *device, SDL_Window *window, SDL_GLContext context)
{
    if (!surface.window || (context && (!attached(window) || context != (SDL_GLContext)surface.window))) return false;
    return surface.bind(surface.window, context != NULL);
}
static SDL_GLContext create_gl(SDL_VideoDevice *device, SDL_Window *window)
{
    if (!attached(window) || !surface.bind(surface.window, true)) return NULL;
    return (SDL_GLContext)surface.window;
}
static bool release_gl(SDL_VideoDevice *device, SDL_GLContext context)
{
    return !surface.window || surface.bind(surface.window, false);
}
static bool set_interval(SDL_VideoDevice *device, int value)
{
    if (value < 0) return false;
    surface.interval(surface.window, value);
    interval = value;
    return true;
}
static bool get_interval(SDL_VideoDevice *device, int *value) { *value = interval; return true; }
static bool present(SDL_VideoDevice *device, SDL_Window *window)
{
    return window == owner && surface.swap(surface.window);
}

static SDL_Scancode scan_key(int key)
{
    if (key >= 'A' && key <= 'Z') return (SDL_Scancode)(SDL_SCANCODE_A + key - 'A');
    if (key >= '1' && key <= '9') return (SDL_Scancode)(SDL_SCANCODE_1 + key - '1');
    switch (key) {
        case 48: return SDL_SCANCODE_0;
        case 32: return SDL_SCANCODE_SPACE;
        case 256: return SDL_SCANCODE_ESCAPE;
        case 257: return SDL_SCANCODE_RETURN;
        case 258: return SDL_SCANCODE_TAB;
        case 259: return SDL_SCANCODE_BACKSPACE;
        case 340: return SDL_SCANCODE_LSHIFT;
        case 341: return SDL_SCANCODE_LCTRL;
        case 342: return SDL_SCANCODE_LALT;
        default: return SDL_SCANCODE_UNKNOWN;
    }
}

static void pump_input(SDL_VideoDevice *device)
{
    if (!owner || !drain) return;
    CheemsEvent events[256];
    int count = drain(events, relative);
    for (int i=0; i<count && owner; ++i) {
        const CheemsEvent e = events[i];
        switch (e.kind) {
            case 0: {
                SDL_Scancode key = scan_key(e.code);
                if (key != SDL_SCANCODE_UNKNOWN) SDL_SendKeyboardKey(0, 0, e.code, key, e.x != 0);
                break;
            }
            case 1:
                SDL_SendMouseButton(0, owner, 0, e.code ? SDL_BUTTON_RIGHT : SDL_BUTTON_LEFT, e.x != 0);
                break;
            case 8:
            case 2:
                if (!relative) {
                    SDL_SendMouseMotion(0, owner, 0, false, (float)(e.x*surface.cursor_scale_x), (float)(e.y*surface.cursor_scale_y));
                    if (e.kind == 8 && !held) {
                        SDL_SendMouseButton(0, owner, 0, SDL_BUTTON_LEFT, true);
                        held = true;
                    }
                }
                break;
            case 3:
                if (relative) SDL_SendMouseMotion(0, owner, 0, true, e.x, e.y);
                break;
            case 4:
                SDL_ResetKeyboard();
                SDL_SendMouseButton(0, owner, 0, SDL_BUTTON_LEFT, false);
                SDL_SendMouseButton(0, owner, 0, SDL_BUTTON_RIGHT, false);
                held = false;
                break;
            case 7:
                SDL_SendMouseWheel(0, owner, 0, 0, e.x, SDL_MOUSEWHEEL_NORMAL);
                break;
            case 9:
                if (!relative && e.code >= 32 && e.code <= 0x10ffff && (e.code < 0xd800 || e.code > 0xdfff)) {
                    char text[5];
                    *SDL_UCS4ToUTF8((Uint32)e.code, text) = 0;
                    SDL_SendKeyboardText(text);
                }
                break;
            case 5:
                if (held) SDL_SendMouseButton(0, owner, 0, SDL_BUTTON_LEFT, false);
                held = false;
                break;
        }
    }
}

static SDL_VideoDevice *create_device(void)
{
    SDL_VideoDevice *device = SDL_calloc(1, sizeof(*device));
    if (!device) return NULL;
    device->VideoInit = init_video;
    device->VideoQuit = close_video;
    device->CreateSDLWindow = create_window;
    device->SetWindowSize = resize_window;
    device->ShowWindow = show_window;
    device->DestroyWindow = destroy_window;
    device->PumpEvents = pump_input;
    device->GL_LoadLibrary = load_gl;
    device->GL_UnloadLibrary = unload_gl;
    device->GL_GetProcAddress = get_gl;
    device->GL_CreateContext = create_gl;
    device->GL_MakeCurrent = bind_gl;
    device->GL_DestroyContext = release_gl;
    device->GL_SetSwapInterval = set_interval;
    device->GL_GetSwapInterval = get_interval;
    device->GL_SwapWindow = present;
    device->free = destroy_device;
    return device;
}
VideoBootStrap Cheems_bootstrap = {"cheems", "Cheems Android Surface", create_device, NULL, false};
