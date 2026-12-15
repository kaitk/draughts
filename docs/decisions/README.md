# Decisions

Draughts' design decisions for contributors and agents: each dated, with its reason and
what was rejected. How the app works now is in [Architecture](../architecture/README.md).
A change that contradicts a decision records the new one here in the same change and
updates the architecture; a replaced decision shrinks to a line saying what replaced it,
its full text left to git history (`git log -S '<phrase>' -- docs/decisions`).

One file per area, as the architecture has:

- This file: the stack, the code's layout, the players, and the app's lifecycle
- [layout.md](layout.md): where the programs, their C, the renderers, the platforms, the
  build scripts, and the tools are
- [rules.md](rules.md): the variants, the engine's representation, and the draws
- [ai.md](ai.md): the computer player, its levels, the lookout, and the hint
- [puzzles.md](puzzles.md): the puzzles, their file, and their checks
- [rendering.md](rendering.md): drawing, the UI, the look, the 3D board, frames, memory
- [sound.md](sound.md): which sounds, how they are made and stored, and the Volume row

## The stack

- Goose (2026-11-07). The proof of concept ran on the Galaxy Tab A11+ through Vulkan with
  no change to the compiler or runtime, needing one goose_gfx patch, one SDL patch, one C
  shim, and a shared SDL build ([goose-findings](../goose-findings.md)). Fallback, not
  needed: C99 and sokol. What the stack costs against bare C and sokol is in
  [Architecture](../architecture/README.md#what-the-stack-costs-against-bare-c--sokol).
- Not NoGraphicsAPI on Android (2026-11-07): its Vulkan backend needs
  `VK_EXT_descriptor_heap` and mesh shaders, which mobile GPUs lack.
- Vulkan on Windows (2026-11-10): SDL's default, Direct3D 12, took 5 s at each launch for
  FXC to compile the HLSL; Vulkan takes SPIR-V compiled with the program.
- Direct3D 12 on a branch, not `main` (2026-11-18): it draws as Vulkan does only with a
  Goose built with a cute_spirv patch (storage buffers and HLSL keywords, task 010's
  subtask 03), and no build ships it. The `direct3d12` branch keeps that patch, the one
  for cute_framework, and how to build it; `main` takes the drawing changes that are
  portable anyway (the widgets draw each run from instance 0, as Direct3D 12 needs).
- goose_gfx from the user's fork (2026-11-12): the submodule follows `kaitk/goose_gfx`'s
  `main`, each change also a branch on upstream `main`. It replaces patches applied to
  upstream's `v1` at build time, which kept every change twice. The build takes only
  gfx's C from the submodule; the Goose side is the release's. Upstream's reused upload
  buffer came with it (the 3D board's CPU a frame 0.27 to 0.03 ms on the RTX 4090). SDL
  keeps its patches in `patches/SDL/`.
- goose_gfx's Goose side from the submodule too (2026-12-08, task 114), replacing
  2026-11-12's "the Goose side is the release's": goose reads a blessed package's Goose
  from its own `pkg/`, so every build goes through a copy of the release holding the
  submodule's `gfx.goose` (`native.release_copy`). The fork's C reads structs the release
  lacks (`PipelineDesc.alpha_to_coverage`, one byte past the release's struct), and from
  v2026.6 the release's `gfx.goose` names functions the fork's C doesn't have yet
  (readbacks, buffer and texture copies, indirect draws). main pins the fork at
  `d02b2b40` with Goose v2026.6. Since 2026-12-08 the fork's main is upstream `v5`
  (`73c7122`, what v2026.6 ships) with the five fork branches still missing upstream,
  each one commit named `-2026.6` (iOS run-loop wait, system gamepads, samples supported,
  alpha to coverage, focus on open); main pins it at `b35a495`, its shots byte-identical
  to `d02b2b40`'s on Windows.
- SDL built by `scripts/linux.py` on Linux (2026-11-12, task 076), Wayland and X11 both,
  in place of the release's X11-only `libSDL3.a`: on Wayland the window is sharp at a
  fractional scale and gets 9 to 19% more frames uncapped than through XWayland, for
  about 15 MB on GNOME (libdecor loads GTK). The release still needs only libc and libm,
  glibc 2.35.
- NoGraphicsAPI on older Apple systems by weak links (2026-11-12, task 077): the fork's
  `below-26` branch links Metal 4 weakly, marks the backend available from 26 with
  `-Wunguarded-availability-new` an error, and `create_device` checks
  `@available(macOS 26, iOS 26, *)`, so one executable holds both renderers from iOS 16.
  Rejected: ngfx in a separately loaded framework (a second binary and its signing). A
  Simulator build leaves ngfx out, as its SDK has no Metal 4 types.

## The code's layout

- Packages with no graphics, each tested headless; only `app/` imports `gfx` or calls SDL
  or the platform (2026-11-08), so a second renderer or platform replaces `app/` alone.
  Since 2026-11-18 that is `app/`, the renderers' `gfx/` and `ngfx/`, and the C in
  `native/` ([layout](layout.md)).
  The program is under `src/`, the tests under `test/` (2026-11-09).
- `render3d/` is a package outside `app/` that no game package imports (2026-11-09). Its
  gfx-free half is `model3d/`, tested headless (2026-11-10).
- `poc/` is gone (2026-11-14): its proofs of concept had served, and the 3D prototype's
  last use, settings' board pictures, is `tools/board_shot.goose`, shooting each look with
  the app's renderer and `looks::of`; frame pacing's check is `tools/pace.goose`. The
  prototype stays in git's history.
- The main loop sees `app/host` and `app/render` (2026-11-10): `main` calls nothing of
  gfx, `render::frame` owns the pass, and C hands pixels to the renderer. C fills a
  `draughts_pixels` rather than calling back into Goose: an `export fn` called back
  during an `extern` call overwrites the caller's resizables
  ([goose-findings](../goose-findings.md)).
- Rejected at that seam: a wrapper over single gfx calls (gfx's and goose-ngfx's APIs
  differ too much), and a Clay-like layout engine.
- Each drawer is split into what it draws, renderer-free, and its recording, a `_gpu`
  file per renderer, with `gpu` naming each renderer's handle types (2026-11-11): before,
  `src/ngfx/` held whole copies of eight files that had drifted.
- Both renderers in one executable by facades over a copied tree (2026-11-12, task 073),
  replaced on 2026-11-14 by one seam, `backend::with`, over drawers generic in the
  backend, and a second root ([rendering](rendering.md#two-renderers)). Android stays
  gfx-only and its sources never name ngfx.
- The renderer is chosen at start (2026-11-12, task 073): `--renderer auto|gfx|ngfx`, no
  setting. `auto` takes each platform's measured first choice, not a GPU list: ngfx on
  Windows (26 to 41% less GPU time on the RTX 4090), the Mac, and iOS (2026-11-13, task
  085: about 5% under gfx on the M1 Pro and iPhone 13 mini, replacing gfx there); gfx on
  Linux (RADV ran ngfx 13% slower) and Android. It first checks what needs no window
  (Metal 4 and an Apple7 GPU; Vulkan 1.4 with NoGraphicsAPI's extensions), then opens
  ngfx in gfx's hidden window and falls back to gfx if it won't. A marker naming the GPU,
  driver, and app version stands until ngfx's first frame, after Firefox's
  DriverCrashGuard: a start that finds it takes gfx until one of them changes. Not
  caught: a device lost after the first frame. Rejected: handing one window from ngfx to
  gfx.
- The Windows build delay-loads `vulkan-1.dll` (2026-12-15, task 165): NoGraphicsAPI calls
  Vulkan 1.3 and 1.4 functions straight from the loader, and as static imports a loader
  older than 1.4 stopped 1.0.0 before `main` ("vkCmdBindIndexBuffer2 could not be
  located"), before `auto` could take gfx. Delay-loaded, they resolve at ngfx's first call;
  `scripts/windows.py` passes the linker flags in `LINK`, as Goose's build has no key for
  them, and fails the build if `vulkan-1.dll` is back in the normal import table.
  `--renderer ngfx` checks the loader alone (1.4 or later) and exits with why if not;
  `auto`'s GPU checks stay off that path, so it still forces ngfx for development.
  Rejected: rewriting the executable's import table after linking; NoGraphicsAPI loading
  every function through `vkGetInstanceProcAddr` (the right fix, proposed upstream,
  [findings](../goose-findings.md#vulkan-functions-are-static-imports)).
- The ngfx build's 2D shaders are written from gfx's GLSL at each build
  (`scripts/ngfx_2d_shaders.py`, beside the 3D one, over `ngfx_glsl.py`; 2026-11-12, task
  073), replacing about 1,000 lines of hand ports in Slang. Each 2D module has its own
  root laid out from the GLSL. Still by hand in `src/ngfx/shaders/`: `down`, `mip`, and
  `smaa`.

### The panels in the board package (2026-11-14)

The panels' layout (`src/board/panel.goose`) is part of the board package, beside
`board::Layout`: a puzzle, the lessons, a replay, and how to play lay out by it too, and
as a file of `game/` it reached back into `game` for the moves panel's row sizes. The row
sizes are now the panel's (`panel::MOVES_ROW`, `MOVES_PAD`, `LINE_HEAD`), and
`panel::game` takes `panel::Clocks` (made by `game::clocks`), so the board package builds
on nothing of the screens'. Rejected: a package of its own, which seventy-odd roots
declaring `game` would have to declare too; and `shell/`, which `game` can't import. The
landscape 3D layout's special cases stay: its rows invert the 3D board's fit (`panel::fit_view`),
which no closed rule gives, and the golden layouts must not move.

### The shell's frame and the panel's regions (2026-11-10)

- One screen table, `shell::KINDS`, and one `match`, in place of the dispatch in eight
  places; the shell's frame leaves a `shell::Frame` the app only reads.
- `shell::still` runs the leaving screen's frame in a transition so `shell::blend` fades
  everything it declares: about 28 µs a frame for 0.25 s.
- The panel's regions (`Out`, `Play`) come from pure functions of `panel::Layout`.
  Rejected: filling them into the `Layout` each frame, which would make the shell measure
  words and read the clocks.
- `panel::game` is split by layout, with one declaring sequence, so the quads keep one
  order.
- `gui::stack` serves home's menu and settings' column only; cuts elsewhere (the stack
  moved a printed position in its last decimals).

## Players

Up to four players share one device, local only: no accounts, network, or passwords
(2026-11-09). A player is a badge, an optional name, their game in progress, and the
computer's skill against them (or `ai::adapt` would follow neither child); the language
is the device's. One file per player, so a change rewrites only that one.

Up to eight players, replacing four (2026-12-08, tasks 115 and 116): four was tight for a
larger family or a classroom.

- Each player's animal stays their own: no two players share one, so the animals bound
  the players. Sixteen animals: the six, then ten new ones (squirrel, moose, boar, wolf,
  beaver, lynx, deer, stoat, badger, stork) appended, so every saved index keeps its
  animal (the file names it anyway). The badge wolf is a playful whole body; the hounds'
  howling head stays theirs, as `assets/badges/howling-wolf.svg`.
- Every animal is framed to a common size inside the man's groove: centred three
  quarters on its box's centre and a quarter on its centroid, an ink area of 0.42 of the
  radius squared where it stays within 0.57 of the radius, the hare as it was. The owl and
  the hedgehog come out 8% smaller, the hedgehog lower. Rejected: crossing the groove or
  a larger `BADGE_HALF` to grow the sprawling animals, which changes the piece's look.
- Who's playing keeps wrapping the faces into rows; on a landscape phone, where two rows
  are taller than the screen, the faces shrink (to half the tile at least).
- The sheet's pictures in pages (`prototypes/players.html`, its default take): as many as
  fit without scrolling at 88 to 112 dp, eight at most, a phone's page three rows at
  most; a thin arrow each side of the page where width is spare (a tablet, a landscape
  phone), the arrows under the page either side of its dots where beside it they would
  cost a column (a portrait phone, the iPad's smallest window). Eight at most since
  2026-12-09: sixteen at once on a tablet was too much to choose from; it replaces all
  sixteen on one page, with no arrows, where they fit. The arrows, a swipe, or the keys' focus moving past a page's edge slide a
  page; the sheet opens on the chosen animal's page. A page index and a slide, drawing
  nothing at rest. Rejected: every animal in a grid scrolling down where they don't fit,
  and a strip scrolling sideways, which `gui` doesn't have and which shows fewest at once
  on a phone.
- Start again clears everything (2026-12-10): besides the stars, the ratings, and the
  computer's skill and games, the mini-games' bests, First steps' levels, How to play's
  steps, the win against the computer, and the first start, so the player is asked again
  whether they know how to play, as a new player is: at once when playing, else when
  next played. It replaces clearing only the stars, ratings, skill, and games, which left
  a child started again with home's Learn row gone and the mini-games' levels beaten.
- Later, not now: a classroom's many children on one tablet would need more players,
  perhaps sharing animals, and who's playing paged too.

## The app's lifecycle

- Back on home's menu puts the app in the background with the activity kept
  (`moveTaskToBack`). Rejected: SDL's `SDL_SendAndroidBackButton`, which finished the
  activity on Android 17.
- Back from Android 13 comes through an `OnBackInvokedCallback`, the manifest opting in,
  as Android 16 requires for an app targeting it; no SDL patch.
- Home's X calls `finishAndRemoveTask()` over JNI. Rejected: `finish()`, which leaves a
  card of home in recents.
