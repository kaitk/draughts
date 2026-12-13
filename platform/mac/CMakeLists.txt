# The Mac App Store's executable (platform/apple.cmake), which scripts/mac.py --store
# configures and puts in a sandboxed bundle. Every other Mac build is goose build's, which
# takes SDL as the Goose release built it, with Vulkan and HIDAPI, and has no link-time
# optimization to leave the development flags out (docs/decisions/layout.md).

cmake_minimum_required(VERSION 3.20)
project(draughts_mac C OBJC)

include("${CMAKE_CURRENT_SOURCE_DIR}/../apple.cmake")

# What nothing calls goes, ngfx::slang's runs of slangc among it.
target_link_options(main PRIVATE -Wl,-dead_strip)
