#include <SDL3/SDL.h>
#include <math.h>
#include <stdio.h>
#include "lua.h"
#include "lualib.h"
#include "lauxlib.h"

#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#endif

#define WIDTH 600
#define HEIGHT 420

static SDL_Renderer *renderer;
static bool running = true;
static Uint64 last;
static lua_State *L;

// Фигуры

static void rect(float x, float y, float w, float h) {
    SDL_FRect R = {x, y, w, h};
    SDL_SetRenderDrawColor(renderer, 255, 255, 255, 255);
    SDL_RenderFillRect(renderer, &R);
}

static void circle(float cx, float cy, float r) {
    SDL_SetRenderDrawColor(renderer, 255, 255, 255, 255);
    for (int y = (int)-r; y <= (int)r; y++) {
        float dx = sqrtf(r * r - y * y);
        SDL_RenderLine(renderer, cx - dx, cy + y, cx + dx, cy + y);
    }
}

static void line(float x1, float y1, float x2, float y2) {
    SDL_SetRenderDrawColor(renderer, 255, 255, 255, 255);
    SDL_RenderLine(renderer, x1, y1, x2, y2);
}

// Обёртки Lua

static int lua_rect(lua_State *L) {
    rect(luaL_checknumber(L, 1), luaL_checknumber(L, 2),
         luaL_checknumber(L, 3), luaL_checknumber(L, 4));
    return 0;
}

static int lua_circle(lua_State *L) {
    circle(luaL_checknumber(L, 1), luaL_checknumber(L, 2),
           luaL_checknumber(L, 3));
    return 0;
}

static int lua_line(lua_State *L) {
    line(luaL_checknumber(L, 1), luaL_checknumber(L, 2),
         luaL_checknumber(L, 3), luaL_checknumber(L, 4));
    return 0;
}

static int lua_key(lua_State *L) {
    SDL_Scancode sc = SDL_GetScancodeFromName(luaL_checkstring(L, 1));

    if (sc == SDL_SCANCODE_UNKNOWN) {
        lua_pushboolean(L, false);
        return 1;
    }

    const bool *keys = SDL_GetKeyboardState(NULL);
    lua_pushboolean(L, keys[sc]);
    return 1;
}

// Один кадр игры

static void frame(void) {
    SDL_Event e;

    while (SDL_PollEvent(&e)) {
        if (e.type == SDL_EVENT_QUIT) {
            running = false;
        }
    }

    // Завершаем цикл только при закрытии окна,
    if (!running) {
#ifdef __EMSCRIPTEN__
        emscripten_cancel_main_loop();
#endif
        return;
    }

    Uint64 now = SDL_GetTicks();
    double dt = (now - last) / 1000.0;
    last = now;

    // Защита от слишком большого скачка времени после переключения вкладки.
    if (dt > 0.05) {
        dt = 0.05;
    }

    lua_getglobal(L, "update");
    lua_pushnumber(L, dt);
    if (lua_pcall(L, 1, 0, 0) != LUA_OK) {
        fprintf(stderr, "update: %s\n", lua_tostring(L, -1));
        lua_pop(L, 1);
    }

    SDL_SetRenderDrawColor(renderer, 0, 0, 0, 255);
    SDL_RenderClear(renderer);

    lua_getglobal(L, "draw");
    if (lua_pcall(L, 0, 0, 0) != LUA_OK) {
        fprintf(stderr, "draw: %s\n", lua_tostring(L, -1));
        lua_pop(L, 1);
    }

    SDL_RenderPresent(renderer);
}

int main(void) {
    if (!SDL_Init(SDL_INIT_VIDEO)) {
        fprintf(stderr, "SDL_Init error: %s\n", SDL_GetError());
        return 1;
    }

    SDL_Window *win = SDL_CreateWindow("Volleyball", WIDTH, HEIGHT, 0);
    if (!win) {
        fprintf(stderr, "SDL_CreateWindow error: %s\n", SDL_GetError());
        SDL_Quit();
        return 1;
    }

    renderer = SDL_CreateRenderer(win, NULL);
    if (!renderer) {
        fprintf(stderr, "SDL_CreateRenderer error: %s\n", SDL_GetError());
        SDL_DestroyWindow(win);
        SDL_Quit();
        return 1;
    }

    L = luaL_newstate();
    if (!L) {
        fprintf(stderr, "Could not create Lua state\n");
        SDL_DestroyRenderer(renderer);
        SDL_DestroyWindow(win);
        SDL_Quit();
        return 1;
    }

    luaL_openlibs(L);
    lua_register(L, "rect", lua_rect);
    lua_register(L, "circle", lua_circle);
    lua_register(L, "line", lua_line);
    lua_register(L, "key", lua_key);

    if (luaL_dofile(L, "game.lua") != LUA_OK) {
        fprintf(stderr, "Lua error: %s\n", lua_tostring(L, -1));
        lua_close(L);
        SDL_DestroyRenderer(renderer);
        SDL_DestroyWindow(win);
        SDL_Quit();
        return 1;
    }

    last = SDL_GetTicks();

#ifdef __EMSCRIPTEN__
    // Emscripten вызывает frame() 
    emscripten_set_main_loop(frame, 0, 1);
#else
    
    while (running) {
        frame();
        SDL_Delay(16); 
    }

    lua_close(L);
    SDL_DestroyRenderer(renderer);
    SDL_DestroyWindow(win);
    SDL_Quit();
#endif

    return 0;
}
