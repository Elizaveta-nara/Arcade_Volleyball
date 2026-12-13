
CC = mingw64/bin/gcc.exe
SDL = SDL3-3.4.20/x86_64-w64-mingw32
LUA = lua-5.5.1/src

CFLAGS = -Wall -std=c99 -Wpedantic -I$(SDL)/include -I$(LUA)
LDFLAGS = -L$(SDL)/lib -L$(LUA)
LDLIBS = -lSDL3 -llua -lm

SRC = game.c

LUA_SRC = $(addprefix $(LUA)/, \
	lapi.c lauxlib.c lbaselib.c lcode.c lcorolib.c \
	lctype.c ldblib.c ldebug.c ldo.c ldump.c lfunc.c \
	lgc.c linit.c liolib.c llex.c lmathlib.c lmem.c \
	loadlib.c lobject.c lopcodes.c loslib.c lparser.c \
	lstate.c lstring.c lstrlib.c ltable.c ltablib.c \
	ltm.c lundump.c lutf8lib.c lvm.c lzio.c)

.PHONY: all windows unix web clean

all: windows

# ==========================================
# WINDOWS
# ==========================================

windows:
	$(CC) $(SRC) -o program.exe $(CFLAGS) $(LDFLAGS) $(LDLIBS)

# ==========================================
# LINUX / WSL
# ==========================================

UNIX_CC = gcc
UNIX_CURL = curl
UNIX_CMAKE = cmake

UNIX_SDL_VERSION = 3.4.2
UNIX_SDL_URL = https://github.com/libsdl-org/SDL/archive/refs/tags/release-$(UNIX_SDL_VERSION).tar.gz

UNIX_DEPS = build/unix
UNIX_SDL_ARCHIVE = $(UNIX_DEPS)/SDL3.tar.gz
UNIX_SDL_SRC = $(UNIX_DEPS)/SDL-release-$(UNIX_SDL_VERSION)
UNIX_SDL_BUILD = $(UNIX_DEPS)/SDL-build
UNIX_SDL_INSTALL = $(UNIX_DEPS)/SDL-install
UNIX_SDL_STAMP = $(UNIX_SDL_INSTALL)/.installed

UNIX_CFLAGS = -Wall -Wextra -std=c99 -Wpedantic \
	-I$(UNIX_SDL_INSTALL)/include \
	-I$(LUA)

UNIX_LDFLAGS = -L$(UNIX_SDL_INSTALL)/lib \
	-Wl,-rpath,'$$ORIGIN/build/unix/SDL-install/lib'

UNIX_LDLIBS = -lSDL3 -lm

unix: $(UNIX_SDL_STAMP)
	$(UNIX_CC) $(SRC) $(LUA_SRC) -o program $(UNIX_CFLAGS) $(UNIX_LDFLAGS) $(UNIX_LDLIBS)

$(UNIX_SDL_STAMP):
	mkdir -p $(UNIX_DEPS)
	$(UNIX_CURL) -L --fail --retry 3 -o $(UNIX_SDL_ARCHIVE) $(UNIX_SDL_URL)
	tar -xzf $(UNIX_SDL_ARCHIVE) -C $(UNIX_DEPS)
	$(UNIX_CMAKE) -S $(UNIX_SDL_SRC) -B $(UNIX_SDL_BUILD) \
		-DCMAKE_INSTALL_PREFIX=$(abspath $(UNIX_SDL_INSTALL)) \
		-DCMAKE_INSTALL_LIBDIR=lib \
		-DSDL_SHARED=ON \
		-DSDL_STATIC=OFF \
		-DSDL_TESTS=OFF \
		-DSDL_TEST_LIBRARY=OFF \
		-DCMAKE_BUILD_TYPE=Release
	$(UNIX_CMAKE) --build $(UNIX_SDL_BUILD) --parallel
	$(UNIX_CMAKE) --install $(UNIX_SDL_BUILD)
	touch $(UNIX_SDL_STAMP)

# ==========================================
# WEB
# ==========================================

web:
	emcc $(SRC) $(LUA_SRC) -o index.html -I$(LUA) -O2 -sUSE_SDL=3 -sALLOW_MEMORY_GROWTH=1 --preload-file game.lua@/game.lua -lm

# ==========================================
# CLEAN
# ==========================================

clean:
	rm -f program.exe program index.html index.js index.wasm index.data
	rm -rf build/unix
