# Measuring the 3D scene's speed

The standard way to measure and change the room's rendering speed on the Mac, so every
session and tool measures the same way. `agents/testing.md` ("Frame pacing", "GPU
profiling") holds the tools' details; `agents/goose.md` ("Speed") the code's rules.

## Builds

- Run from the repository root (or a worktree's). The ngfx build needs:
  `export NGFX=$HOME/projects/goose/goose-ngfx NGFX_SLANGC=$HOME/projects/goose/slang/bin/slangc`
- The light tuner, where all scene measuring happens: `python3 scripts/mac.py tools/light_tune.goose`
  writes `build/light_tune`. Run it from `tools/`; the room's surfaces, the view out and GTAO
  are on by default (2026-11-23; `--gtao off` gives the standard tier's SSAO).
- The apps: `python3 scripts/mac.py src/main/draughts.goose` (gfx) and
  `python3 scripts/mac.py src/main/draughts_ngfx.goose` (both renderers). Both must build.
- Tests: `scripts/test.sh ui` with NGFX set (it also runs `goose check` on both apps), all
  of `scripts/test.sh` before pushing (`agents/testing.md`). Must pass.
- No other build commands, flags or toolchains. ngfx compiles the same GLSL from
  `src/render3d/shaders/` (`scripts/ngfx_3d_shaders.py`) and stays at parity with gfx.
- At the end of a finished change, once it is on room-light: copy its tuner to
  `build/stable/light_tune.new`, `mv` it over `build/stable/light_tune` (a rename, safe while
  the old one runs), write the short hash to `build/stable/light_tune.commit`, and say what
  it adds in the first line of `build/stable/run-tuner.sh`'s header. One stable binary only,
  no copies named by hash (2026-12-10). The user tries changes with
  `build/stable/run-tuner.sh`, which prints the commit; the physical light's with `--light
  physical --season autumn --woods ours` (no flags shows the old light). While another agent
  renders a review, leave the stable binary alone.

- The phone tier's room shaders take `src/render3d/room_fixed.goose`'s constants. After a change
  to a look, the shell, or the `Surfaces` block, write it again from the tuner's phone tier:
  `--phone-tier --view room --shot X.png --dump-room-block B.bin`, then
  `python scripts/room_fixed.py B.bin src/render3d/room_fixed.goose`. A stale one isn't wrong,
  only slow: the tuner prints `the room's constants are stale at <member>` with `--shot`, and the
  uniform shaders draw. A member the app's state changes goes in the script's `KEEP`.

## Views

Headless (`GOOSE_GFX_HEADLESS=1`), from `tools/`, with the tuner's defaults (GTAO on), at
3840 × 2160 and 5120 × 2880 (the user's screens) unless a task says otherwise:

| View | Flags | Why |
|---|---|---|
| Straight down | `--plan-eye 6.0,3.0,1.7 --plan-at 6.0,3.05,0` | the floor fills the screen |
| Corner | `--plan-eye 8.4,0.6,1.6 --plan-at 2.0,5.0,0.5` | the walk's start: the worst case, nearly everything |
| Room | `--view room` | the room's own view |
| Menu | `--view table-window` | the main menu's view from the table |

`--shot FILE.png` saves a picture. `--fps-seconds S` prints `N ms a frame` each half second
(parse under `LC_ALL=C`; run a fresh binary once before timing it). The first printed
interval can still include startup, before the GPU fills. Use the steady intervals for
the mean. `--view-nudge` does
nothing in headless shots: frame with `--plan-eye`/`--plan-at` (plan metres) instead.

## Measuring

- Only one job on the GPU at a time, across Claude, Codex and the user: hold
  `build/perf/quiet.lock` (in the main checkout) for every batch of renders, timing or shots.
  Take it atomically, never by plain creation: `L=/Users/kaitkasak/projects/personal/draughts/build/perf/quiet.lock;
  until (set -o noclobber; echo "$$ $(date +%s) <who>" > "$L") 2>/dev/null; do sleep 60; done`.
  `<who>` is a fixed tag of yours (a task name), since each shell call has its own `$$`.
  Holding it is the check. Remove it only if it is yours (`grep -q " <who>$" "$L" && rm "$L"`),
  right after the batch. Never overwrite or delete another's lock; one older than
  an hour with no live process of its pid may be stale: report it, don't take it. Never kill a `light_tune` process you didn't start (the user's tuner);
  if one runs, note it, its frames disturb yours.
- `tools/perf/mac_room_bench.py BEFORE AFTER` times builds alternated (A B A B), holding the
  lock itself. The quick check, about a minute, for a small change such as a new prop: one
  view with the object in it (`--views table`, the default; add `corner` if the change can
  reach it), at 3840 × 2160, two rounds. `--full` is the long batch for optimizing work: the
  four views at both sizes, two rounds, about ten minutes. Copy each build to its own name
  first (`build/light_tune` is rebuilt in place). One build against itself agreed to 0.05
  ms; the chairs' round 2 showed as +0.5 ms in the table view (2026-11-25).
- Headless at 5120 × 2880 on this 32 GB Mac, the plain `--fps-seconds` figure measures memory:
  with no swapchain about 60 frames queue, each with SDL's copies of the cleared targets, and
  ioreg's `Alloc system memory` reaches the whole memory (28–32 GB; 21 GB at 3840 × 2160). The
  runs then slow and scatter by up to 20 ms, and a new full-size target looks like a 7–12 ms
  cost (task 155, 2026-12-09). Time 5K with `--fps-wait` (one frame at a time) and compare
  builds only so; the windowed app keeps two in flight.
- Measure at the start and after each finished step, not after every edit; the full batch
  at longer intervals, when optimizing.
- Where the time goes: Metal System Trace (`agents/testing.md`, "Frame pacing"), split by the
  `Render Command N` index in each row's event label (the main pass was N = 11). Or a
  per-part split: scratch builds each without one part, against one whose shader returns a
  flat colour. Parts overlap: they don't add up.
- Register spills: Metal System Trace records the shader compiler's spill events, bytes a
  pipeline. To tell whose shader spills, trace scratch builds with one shader at a time
  made a flat colour. Code that never runs still spills (the floor's analytic box: 432–496
  bytes, twice the floor's time); reachable code that spills needs a design change, such as
  a pipeline of its own or a pass at a reduced size (task 131).
  The events come when a pipeline is made, drawn or not, in an encoder of the first frame
  (`graphics-compiler-spill-events` in the trace's export, one row a pipeline): the stove's
  272 B was its non-physical pipeline, made beside the physical one and never drawn under
  `--light physical` (task 156). Tell whose event it is by a scratch build that makes one
  pipeline's shader return at once, as above.
- A function inlined twice (`box_face_seen` in `room_seen_parts`) doubles its registers: the
  compiler overlaps the copies. A loop of two compiles it once (task 158: the metals 624 to 176
  bytes).
- Delete every trace export (`build/perf/trace/`, XML) once read: the disk filled once.
- A branch around code that stays compiled saves little on the Mac (`agents/goose.md`,
  "Speed"): leave code out with a define or a separate pipeline, and measure both.

## Identical or not

- "No visible change" means the shots of all four views are byte-identical, or differ by at
  most a level or two in a few pixels, as two runs of one build do. Report the largest
  difference in levels and the number of pixels over 8.
- Anything more is a look change: don't make it the default. Put it behind a tuner flag,
  default off, with shots for the user, and ask.
- Check motion where it matters: two shots 1 cm apart (`--plan-eye`) or two `--wind-time`
  values.
- The table-window menu view (`--view table-window`) differs by itself between two runs of
  one build: about 25 pixels up to 14 levels, at the lace top right. Compare it with the
  base's own noise, not with 0.
- On the Mac, cutting one draw of a curved mesh into several, even with the same pipeline and
  the triangles in their order, moves a few hundred pixels along its inner edges by a few
  levels (up to 17 in the props, 2026-12-09): the GPU's screen derivatives there (`dFdx`, a
  texture's mip) follow how the draw is cut, wherever the cuts fall (8 to 1024 triangles
  apart). A probe shader writing only the position's derivatives differed in thousands of edge
  pixels, one writing only the position in none: not the blending, a depth tie or the vertex
  stage. SMAA's edge test turns some into several levels. Such a split is a look change. The
  books' and the oak's groups split off the room's without a change, but the glazed case's
  wood drawn apart from the walls moved 228 pixels by up to 8 levels: shoot each split.

## Results page

`build/notes/<topic>/index.html` (or a named page there): local HTML, opened as a
`file:///` link, never Markdown or a hosted artifact. Dark like
`build/notes/floor-perf/night.html` (copy its `<style>`). Pictures beside the page in
`img/` or inline. In order: what changed, a table of ms before and after for each view and
size, the pixel differences, full shots with 100% and 300% crops where something shows,
open questions with their numbers.

## Recording

- Commit each finished step with one lean sentence: no body, no trailers. Never push.
- While other agents edit the checkout, commit through a private index, only your own
  diff: `git diff -- FILES > my.diff`, then with `GIT_INDEX_FILE` set to a scratch file,
  `git read-tree HEAD`, `git apply --cached my.diff`, `git commit`; afterwards `git reset -q
  -- FILES` in the real index. `git commit -a` or a stale index swept in or reverted others'
  work. In zsh a file list in a variable doesn't split: write the paths out.
- A change that contradicts `docs/decisions/rendering.md` gets a dated entry there saying
  what it replaces, and `docs/architecture/rendering.md` updated, in the same commit.
- The numbers go into the task's file (`tasks/107-manor-scene.md` for the manor's speed).
- Nothing allocates in the frame loop; code lean and plain (`AGENTS.md`).

## On a tablet

`scripts/android.py tools/light_tune.goose --run` installs the tuner beside the app (its own
id); on Android it opens in the touch walk with the phone's tier (task 115).
`python tools/perf/tablet_room_bench.py` times the four views above with each part left out,
after the app's own board view (`--bench`, the baseline with no room; the app installed),
and writes `build/perf/tablet-room/results.json`. The device has no GPU counters, so the split
is the profile. One device at a time; keep it awake and unlocked (`adb shell svc power stayon
usb`), or the tuner runs without a surface.
