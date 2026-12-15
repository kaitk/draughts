# 165: Start on Windows with a Vulkan loader older than 1.4

Status: todo

A tester's PC can't start the 1.0.0 Windows release. Windows stops it before `main` with
"The procedure entry point vkCmdBindIndexBuffer2 could not be located in the dynamic link
library ...\Draughts.exe" (2026-12-15). Their GPU and loader version are not known yet.

## Cause

- The 1.0.0 `Draughts.exe` (from `Draughts-1.0.0-windows-x64.zip`) imports 100 Vulkan
  functions directly from `vulkan-1.dll`, the system's Vulkan loader. Among them are 1.3
  and 1.4 core functions: `vkCmdBindIndexBuffer2`, `vkCmdBeginRendering`,
  `vkCmdPipelineBarrier2`, `vkQueueSubmit2`, `vkGetDeviceBufferMemoryRequirements`, and
  others. A PE import-table dump of the zip's exe shows them.
- They come from NoGraphicsAPI inside goose-ngfx: its `CMakeLists.txt` links
  `Vulkan::Vulkan` (`third_party/NoGraphicsAPI/CMakeLists.txt:76`), and
  `NoGraphicsAPI.cpp` calls the prototypes directly (e.g. `vkCmdBindIndexBuffer2` at line
  4335). goose-ngfx's own `CMakeLists.txt:80` requires the Vulkan SDK 1.4.357.
- Windows resolves every static import at process load. A `vulkan-1.dll` older than 1.4
  lacks `vkCmdBindIndexBuffer2`, so the process dies before any of our code runs. The
  dialog names `Draughts.exe` because that is the importing module.
- The app already handles an old loader under `auto`, but too late:
  `draughts_ngfx_check` (`src/native/renderer.c`) loads `vulkan-1.dll` with
  `LoadLibraryA`, reports "Vulkan's loader is older than 1.4", and
  `src/ngfx/backend.goose` then picks gfx. gfx draws through SDL's GPU API, which loads
  Vulkan dynamically, so it needs no 1.4 loader.
- The gfx-only build (`build/windows/draughts.exe`) imports nothing from `vulkan-1.dll`.
  Only the shipped build (`draughts_ngfx.exe`, gfx and ngfx) is affected.

## Expected behaviour

| Selection         | Loader older than 1.4                          |
|-------------------|------------------------------------------------|
| `auto`            | Falls back to gfx, as it logs today            |
| `--renderer gfx`  | Starts normally                                |
| `--renderer ngfx` | Exits cleanly with a diagnostic, not a crash   |

## Plan

1. **Delay-load `vulkan-1.dll`.** Link the shipped Windows executable with
   `/DELAYLOAD:vulkan-1.dll` and `delayimp.lib`. Each Vulkan import is then resolved at
   its first call, so the process starts and the renderer choice runs before ngfx calls
   into the loader. A linker change only; NoGraphicsAPI stays as it is.
   - First try the `LINK` environment variable (honoured by `link.exe` and `lld-link`)
     on the Goose build call in `scripts/windows.py:152`, scoped to the ngfx build. Find
     out which linker Goose's build runs and whether it passes the environment through.
   - Only if that fails: record the gap in `docs/goose-findings.md` and propose a
     linker-flags key upstream. No post-link PE rewriting.
   - Check that nothing calls a Vulkan function before the renderer is chosen: goose-ngfx's
     init, a static constructor, or a function pointer taken at load. A delay-load
     failure raises an SEH exception (`ERROR_PROC_NOT_FOUND`), not a dialog, so an
     unguarded call crashes.
2. **Guard the forced ngfx path.** `src/ngfx/backend.goose:77` skips
   `draughts_ngfx_check` for `--renderer ngfx`, so with delay-loading the crash would
   only move to ngfx's start. Before opening ngfx there, check the loader's version (1.4
   or later) and exit with a diagnostic if it is older. Don't apply `auto`'s GPU and
   extension checks to the forced path, so it stays useful for development.
3. **Assert the import table in the build.** After linking, `scripts/windows.py` reads
   the executable's PE import table and fails if `vulkan-1.dll` is in the normal one
   (it may be in the delay-import table). It runs on every build, before a release is
   packaged, so a change in Goose, goose-ngfx, or the linker can't bring the static import
   back unnoticed; the build machine's own 1.4 loader would hide it otherwise.
4. **Record the upstream proposal.** In `docs/goose-findings.md`: NoGraphicsAPI built
   with `VK_NO_PROTOTYPES`, loading every function through `vkGetInstanceProcAddr` /
   `vkGetDeviceProcAddr` (volk or a table of its own), so no executable that holds it
   has static Vulkan imports. Not part of this task's fix.
5. **Ask the tester** for their GPU, driver, and Vulkan loader version
   (`vulkaninfo --summary`, or the version of `C:\Windows\System32\vulkan-1.dll`).
   Until a fixed build is out, a driver that ships a 1.4 loader lets 1.0.0 start.

Linux (checked on the 1.0.0 tarball, 2026-12-15): the executable needs `libvulkan.so.1`
and imports the same functions, but it has no `BIND_NOW` (`FLAGS_1` is PIE alone), so
glibc binds them at first call and an old loader doesn't stop it starting; `auto` takes
gfx there. `--renderer ngfx` on an old loader would die at the first missing function,
which step 2's guard, shared code, covers. Without any `libvulkan.so.1` it won't start,
but gfx needs Vulkan through SDL there anyway. The rest (a build with `-z now`,
`LD_BIND_NOW`) belongs in task 075.

## Testing

No PC here has an old loader. Each case is tested on its own:

- **Old loader, capable GPU (required).** Take a known pre-1.4 `vulkan-1.dll` (a 1.3.2xx
  LunarG runtime) and put it next to the executable, where it wins the DLL search over
  System32. First confirm it reproduces the tester's dialog with the 1.0.0 release. Then
  with the fixed build: `auto` starts with gfx and logs "auto: Vulkan's loader is older
  than 1.4", `--renderer gfx` starts, and `--renderer ngfx` exits with its diagnostic.
- **Current loader, GPU without NoGraphicsAPI's needs.** The existing capability
  fallback; checked if a machine or a forced check result allows it.
- **No loader.** A Windows VM without a GPU driver: the app reaches its own startup
  code. Whether gfx then draws depends on the SDL GPU backends there, and is not part of
  this task.

## Acceptance criteria

Implementation:

- [ ] The shipped `Draughts.exe` has `vulkan-1.dll` only in its delay-import table, and
      the Windows build fails if it is ever in the normal import table
- [ ] With a pre-1.4 `vulkan-1.dll` beside it (one that reproduces the tester's dialog
      with 1.0.0), the build starts: `auto` and `--renderer gfx` draw with gfx, and
      `--renderer ngfx` exits with a diagnostic
- [ ] On the PC's RTX 4090, `auto` still picks ngfx, and a `--bench` run's GPU frame time
      is within 2% of the build before the change
- [ ] The decision is recorded next to the renderer-selection one
      (`docs/decisions/README.md`, the renderer chosen at start) with
      `docs/decisions/rendering.md` and `docs/architecture/` to match; the build notes in
      `docs/development.md`; the upstream proposal in `docs/goose-findings.md`

Release:

- [ ] A Windows release with the fix is out
- [ ] The tester confirms it starts
