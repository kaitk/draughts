# What the App Store's two builds share, iPhone and iPad (platform/ios/) and the Mac
# (platform/mac/): SDL's static library, and the executable `main` holding a Goose program's
# C (GOOSE_PROGRAM_C, from `goose -o`), the Goose runtime (GOOSE_RUNTIME_C, from `goose
# --emit-runtime`), goose_gfx's gfx, ui, and audio layers, and goose-ngfx. Each platform's
# CMakeLists.txt includes it after project(), and adds its own sources and options.

set(GOOSE_PROGRAM_C "" CACHE FILEPATH "The program's C, from goose -o")
set(GOOSE_RUNTIME_C "" CACHE FILEPATH "The Goose runtime's C, from goose --emit-runtime")
# The program's own C, its include directories, and its defines, from its .build sidecar.
set(GOOSE_PROGRAM_SOURCES "" CACHE STRING "The sidecar's c_sources")
set(GOOSE_PROGRAM_INCLUDE "" CACHE STRING "The sidecar's c_include")
set(GOOSE_PROGRAM_DEFINES "" CACHE STRING "The sidecar's c_defines for the platform")
set(GOOSE_GFX "${CMAKE_CURRENT_LIST_DIR}/../third_party/goose_gfx")
# The scripts' copy of goose_gfx's src/ (scripts/native.py, copy_gfx).
set(GOOSE_GFX_SRC "${GOOSE_GFX}/src" CACHE PATH "goose_gfx's C layers")
# SDL with patches/SDL applied (scripts/native.py, copy_sdl).
set(SDL_SRC "${GOOSE_GFX}/third_party/SDL" CACHE PATH "SDL's sources")

# --- SDL, static, configured as goose_gfx configures it ----------------------------------
set(SDL_SHARED OFF CACHE BOOL "" FORCE)
set(SDL_STATIC ON CACHE BOOL "" FORCE)
set(SDL_TEST_LIBRARY OFF CACHE BOOL "" FORCE)
set(SDL_CAMERA OFF CACHE BOOL "" FORCE)
set(SDL_RENDER OFF CACHE BOOL "" FORCE)
set(SDL_OPENGL OFF CACHE BOOL "" FORCE)
set(SDL_OPENGLES OFF CACHE BOOL "" FORCE)
# No HIDAPI: on iOS it links CoreBluetooth, and App Store Connect refuses a binary that
# references Bluetooth without a purpose string (NSBluetoothAlwaysUsageDescription); in the
# Mac's sandbox it would need the USB and Bluetooth entitlements. The GameController
# framework reads the pads instead (gfx's SYSTEM_GAMEPADS).
set(SDL_HIDAPI OFF CACHE BOOL "" FORCE)
# gfx draws with Metal: without Vulkan, SDL loads no outside library (MoltenVK) at run time.
set(SDL_VULKAN OFF CACHE BOOL "" FORCE)
add_subdirectory("${SDL_SRC}" SDL EXCLUDE_FROM_ALL)

# --- the program -------------------------------------------------------------------------
add_executable(main
    ${GOOSE_PROGRAM_C}
    ${GOOSE_RUNTIME_C}
    ${GOOSE_PROGRAM_SOURCES}
    ${GOOSE_GFX_SRC}/gfx/gfx_device.c
    ${GOOSE_GFX_SRC}/gfx/gfx_resources.c
    ${GOOSE_GFX_SRC}/gfx/gfx_pipeline.c
    ${GOOSE_GFX_SRC}/gfx/gfx_draw.c
    ${GOOSE_GFX_SRC}/audio/audio.c
    ${GOOSE_GFX_SRC}/ui/ui_nuklear.c
    ${GOOSE_GFX_SRC}/ui/ui_core.c
    ${GOOSE_GFX_SRC}/ui/ui_font.c
    ${GOOSE_GFX_SRC}/ui/ui_window.c
    ${GOOSE_GFX_SRC}/ui/ui_widget.c
    ${GOOSE_GFX_SRC}/ui/ui_style.c
    ${GOOSE_GFX_SRC}/ui/ui_draw.c
)
set_target_properties(main PROPERTIES C_STANDARD 11 C_STANDARD_REQUIRED ON MACOSX_BUNDLE OFF)
target_include_directories(main PRIVATE "${GOOSE_GFX}/third_party/nuklear" ${GOOSE_PROGRAM_INCLUDE})
target_link_libraries(main PRIVATE SDL3::SDL3-static)
# SDL is linked in, so the program's C calls it directly (src/native/platform.h).
target_compile_definitions(main PRIVATE DRAUGHTS_SDL_LINKED=1 ${GOOSE_PROGRAM_DEFINES})
# The generated C warns of what Goose has checked already, as goose build compiles it.
set_source_files_properties(${GOOSE_PROGRAM_C} ${GOOSE_RUNTIME_C} ${GOOSE_GFX_SRC}/ui/ui_nuklear.c
                            PROPERTIES COMPILE_OPTIONS "-w")

# --- goose-ngfx, for the build holding both renderers (src/main/draughts_ngfx.goose) -------
# Its CMake builds NoGraphicsAPI and the layer for the SDK, its shaders compiled for it.
# goose.h, which the layer and the program's C include, is the compiler's: the one it wrote
# for the package's build on the Mac (scripts/apple.py finds it).
set(GOOSE_NGFX "" CACHE PATH "A goose-ngfx checkout, for the ngfx build")
set(GOOSE_H_DIR "" CACHE PATH "The folder of the compiler's goose.h, for the ngfx build")
if(GOOSE_NGFX)
    enable_language(CXX OBJCXX)
    add_subdirectory("${GOOSE_NGFX}" goose_ngfx EXCLUDE_FROM_ALL)
    target_include_directories(ngfx PRIVATE "${GOOSE_H_DIR}")
    target_include_directories(main PRIVATE "${GOOSE_H_DIR}")
    target_link_libraries(main PRIVATE ngfx)
endif()

# --- the App Store's build -----------------------------------------------------------------
# Launch arguments and the environment change nothing (src/native/launch.c), and link-time
# optimization folds that in, so the development flags' parser and what only it reaches are
# left out of the executable. gfx and goose-ngfx read test variables of their own
# (GOOSE_GFX_HEADLESS, GOOSE_NGFX_SYNC); theirs go to launch.c's draughts_no_env, which
# finds none.
option(DRAUGHTS_STORE "Build for the App Store" OFF)
if(DRAUGHTS_STORE)
    target_compile_definitions(main PRIVATE DRAUGHTS_STORE=1)
    set_property(TARGET main PROPERTY INTERPROCEDURAL_OPTIMIZATION ON)
    set_source_files_properties(${GOOSE_GFX_SRC}/gfx/gfx_device.c PROPERTIES
                                COMPILE_DEFINITIONS "SDL_getenv=draughts_no_env")
    if(GOOSE_NGFX)
        target_compile_definitions(ngfx PRIVATE getenv=draughts_no_env)
    endif()
endif()
