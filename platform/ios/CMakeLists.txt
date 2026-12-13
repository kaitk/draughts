# The iOS native part: one executable for the app bundle (platform/apple.cmake), with
# main.c, which gives UIKit the main thread. scripts/ios.py configures this for the
# simulator or a device and makes the bundle around the executable.

cmake_minimum_required(VERSION 3.20)
project(draughts_ios C OBJC)

include("${CMAKE_CURRENT_SOURCE_DIR}/../apple.cmake")

target_sources(main PRIVATE main.c)
# main.c's main hands UIKit the thread and SDL calls the program back as SDL_main; the
# Goose program's C defines main.
set_source_files_properties(${GOOSE_PROGRAM_C} PROPERTIES COMPILE_DEFINITIONS "main=SDL_main")
