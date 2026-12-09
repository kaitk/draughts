# 155: The room's speed close up

Status: in-progress

On the Mac (M1 Pro, the built-in Retina, a 2318 × 1932 window) the light tuner under the
physical light ran about 50 fps looking down at the floor, far less with one of the
sitting group's chairs filling the view, and 28 fps (36 ms, worst 75) facing a hall
bookcase. First the costs that buy nothing, with no change to the look; a change to the
look is an option for the user, behind a flag, with shots.

## Acceptance criteria

- [x] The diagnosis recorded: where each view's time goes
- [x] The fixes that leave the shots identical applied (`agents/perf.md`, "Identical or not"),
  motion checked
- [x] A second sweep after them, by shader part
- [x] The options that change the look listed with shots for the user

## Diagnosis (2026-12-08, 78c8295c)

Headless at 2318 × 1932 with SMAA, two rounds (headless runs about 0.6 of the windowed
times); `build/notes/room-perf/`. Views: down (perf.md's), chair (a sitting-group chair
filling the screen), case (a hall bookcase filling it).

| View | Frame ms | Main pass ms |
|---|---|---|
| Down | 12.6–13.0 | 8.2 |
| Chair | 24.4–25.3 | 20.5 |
| Case | 21.2–22.4 | 19.7 |

The other passes are small and the same in each view: GTAO and its blur 0.8–0.9, the glow
0.5, the tone 0.5–0.9, SMAA 0.7, the prepass 0.1–0.2. No shadow, window-map or furniture
map pass runs each frame; one command buffer a frame, the encoders back to back, the next
frame's prepass and GTAO overlapping this one's main pass: reordering gains nothing.

Main pass, one term knocked out at a time (ms saved, overlapping):

- Chair: the props' shader 16.4, of it their `window_open` 10 (no window map: each pixel
  traces the three windows, casements, lace and tree), the probe grid's 24 fetches 6.5,
  the seat's reflection 2.1, `table_map_at` 2.2.
- Case: the books 9.5, the walls group (the case's oak) 9.0; the room's `window_open` 7.6,
  `refl_look`'s window wall 6.3 (`refl_wall` 4.8, `refl_lace` 0.6).

Performance limiters over the main pass: in the chair and case views no unit is the bound
(ALU 27%, texture 7–10%, last-level cache 23–25%, occupancy 12%) and the pipelines spill
224–560 bytes; down, ALU 56%. They wait on spilled registers: removing code that never
runs, or a term's state, pays more than its instructions suggest. The worst frames run no
extra work: the GPU's clock drops out of its top state.

## Fixes (identical)

Frame ms headless at 2318 × 1932, two rounds alternated, base 78c8295c. Each fix's shots
against its parent: at most 1 level in under 70 pixels, the menu view within its own noise,
motion (1 cm and two wind times) at most 4 levels and none over 8.

| Commit | Fix |
|---|---|
| 957d1cfc | The props trace the windows and read the table's map only on faces that can take the sun; the tapestry's thrown-away reflection skipped |
| 6ca2037b | The books a group of their own, under the physical light without the brass's and the hardware's code |
| e51deb3e | The panelling's oak a group of its own, without the paper's, the plaster's, the cord's and the glazed case's code |
| f71bcf5e | The props' sun through the windows and the table's map traced at the shader's start, while little else is live |

Together (9817b024, the merge, against 78c8295c): down 10.70 → 10.62, chair 22.65 → 16.85,
case 20.0 → 15.37, corner 21.9 → 20.7.

## Second sweep (2026-12-09, 9817b024)

Metal System Trace, main pass (under the trace): chair 13.0 ms, case 12.1, down 7.4, corner
16.7. Its pipelines still spill each frame: the metals 560 bytes, the books 448, a lit board
or table top 448, the props 320, the paint 320, the stove 272, the walls 224, the oak 176,
the floor 32.

Groups knocked out (frame ms saved; chair 16.85, case 15.4, down 10.6, corner 20.7):

- Chair: the props 8.85, the oak 1.75, the floor 1.5, the paint 0.95, the walls 0.5; all of
  them leaves 3.2 ms.
- Case: the oak 6.5, the books 4.65, the paint 1.55, the floor 0.4.
- Down: the floor 8.0.
- Corner: the walls 5.5, the paint 4.4, the floor 2.75, the props 2.4, the oak 1.2, the
  glass and lace 1.0.

Within the props (chair, overlapping): `window_open` as 1 5.85, the probe grid as a
constant 5.6, their reflection off 4.1, GTAO 0.8, the specular 0.6, the table's map 0.5,
the wood's textures 0.2. Within the room's groups (corner / case / down): `window_open` as
1 5.8 / 5.35 / 2.65, the irradiance as a constant 4.5 / 4.25 / 1.85, the reflection as
`room_wide` 0.7 / 2.05 / 1.85, GTAO about 0.7, the corner map 0.3 at most. The terms
overlap: what is left is register pressure in the uber-shaders, no one term's work.

Tried and dropped: the tapestry without the wood's textures (identical, 0 ms); the walls'
zones without the glazed case drawn without the panelling's code (identical, 0 to 0.15 ms:
the case shares the zones the views see), and the case's wood as a group of its own
(−0.75 ms in the corner and the room, 228 pixels moved by up to 8 levels, too little for an
option).

Draw splits: on the Mac a split of a curved mesh's draw is never identical
(`agents/perf.md`, "Identical or not"): the GPU's derivatives along its inner edges follow
the cuts, wherever they fall. So the props can't be cut by kind without a look change.

## Options (look changes, off by default)

Pages in the main checkout's `build/notes/room-perf/options/`.

| Flag | Commit | ms (off → on) | Look | Page |
|---|---|---|---|---|
| `--refl-wall cheap` | 06dd197c | case 15.2 → 12.4 | the niches' sides in the walls' gloss flatter, darker: up to 42 levels, room 5471 px over 8 | `refl-wall-cheap/` |
| `--props-runs on` (retired 2026-12-09: with `--props-seat` on it did nothing, and the sun's visibility pass took the trace it skipped) | 8d6bd7ee | chair 16.85 → 15.2, menu 15.9 → 14.95 | 250 to 700 edge pixels, up to 12 levels, 3 over 8 | `props-runs/` |
| `--sunless on` (made the default 2026-12-09 at the user's choice; retired the same day: with the sun's visibility pass on, off was no slower, corner 11.65 → 11.5, case 9.5 → 9.4) | 56eed1ec | corner 21.6 → 20.6, room 17.85 → 16.3 | single pixels along thin frames, up to 33 levels, 103 over 8 | `sunless/` |
| `--props-seat on` (made the default 2026-12-09 at the user's choice) | f85d989a | chair 16.9 → 11.7, corner 20.7 → 19.8, menu 15.8 → 15.0 | about 530 edge pixels, up to 7 levels, none over 8 in the chair | `props-seat/` |
| `--niche-map on` (made the default 2026-12-09 at the user's choice) | a2b4de4a | case 14.85 → 12.95, corner 19.35 → 16.75, room 16.35 → 14.3; corner 29.6 → 26.4 at 3840 × 2160 | the niches' sides in the walls' gloss: single edge pixels, up to 40 levels, room 18 over 8; a window's close-up up to 32 levels, 257 over 8 | `niche-bake/` |
| `--sun-vis on` (made the default 2026-12-09 at the user's choice) | rp-sunvis | corner 17.95 → 11.55 (10.8 with the niches' map), case 13.95 → 9.5 (8.95), chair 7.85 → 6.75 (6.6), down 10.45 → 7.7 (7.65); corner 28.05 → 19.15 (17.9) at 3840 × 2160 | about 1 level in the sun's patches; single edge pixels, down up to 23 levels, 158 over 8, corner 28 over 8 | `sun-visibility/` |

`--props-window-map` was dropped (`props-window-map/`): slower than the trace once the trace
moved to the shader's start.
`--books-gilt wide` stays off: the gilt's warm glints are worth keeping. The gilt's sharp box
costs about 0.8 ms in the case view: a target for later, by another way than the wide light.
The standard tier has the sun's visibility pass and the niches' map on, untimed on devices
until the room is complete.

## Closing bench (2026-12-09, 78c8295c against 20b0c15c)

The close views, headless at 2318 × 1932, two rounds alternated (frame ms); the shots against
78c8295c at most 1 level in 68 pixels, the menu within its own noise:

| View | 78c8295c | 20b0c15c | Main pass ms, before → after |
|---|---|---|---|
| Down | 10.70, 10.70 | 10.70, 10.70 | 8.2 → 7.4 |
| Chair | 22.60, 22.65 | 16.80, 16.90 | 20.5 → 13.0 |
| Case | 19.90, 19.95 | 15.35, 15.30 | 19.7 → 12.1 |
| Corner | 21.90, 21.90 | 20.70, 20.70 | – → 16.7 |

`tools/perf/mac_room_bench.py --full` (mean ms, spread between rounds): perf.md's four views
change by 0.15 ms at most at 3840 × 2160 (down 15.25 → 15.20, corner 21.05 → 20.90, room
18.60 → 18.65, menu 18.90 → 18.90), and within their spread of up to 1.3 ms at 5120 × 2880
(down 42.35 → 43.50, corner 43.35 → 42.90, room 42.70 → 43.15, menu 41.08 → 42.08). The
fixes are in the props and the bookcases, which those views barely show.

What is left is the uber-shaders' register pressure: the room's groups spill 176 to 560
bytes, and the props spill 320. Splitting them further by material is a look change on the
Mac, as the options show.

## Final bench (2026-12-09, room-perf 6e11eaa2 against b9ebb1c9)

Headless, SMAA, `--light physical --season autumn --woods ours`; the base with `--props-seat on
--sunless on` (its pinned flags), room-perf on its defaults (the sun's visibility pass, the niches'
map, `--props-seat`; `--sunless` and `--props-runs` are gone). Two rounds alternated, GPU
quiet (ioreg 3 % before). Close views at 2318 × 1932, frame ms (round 1, round 2):

| View | b9ebb1c9 | room-perf | Change |
|---|---|---|---|
| Down | 10.4, 10.4 | 7.6, 7.6 | −2.8 (−27%) |
| Chair | 7.7, 7.7 | 6.5, 6.5 | −1.2 (−16%) |
| Case | 14.1, 14.1 | 8.9, 8.9 | −5.2 (−37%) |
| Corner | 17.8, 17.7 | 10.7, 10.6 | −7.1 (−40%) |

`tools/perf/mac_room_bench.py --full` (mean ms, spread between rounds):

| View | Size | b9ebb1c9 | room-perf | Change |
|---|---|---|---|---|
| Down | 3840 × 2160 | 18.25 (±0.05) | 13.78 (±0.08) | −4.47 (−24%) |
| Corner | 3840 × 2160 | 30.25 (±2.45) | 17.62 (±0.12) | −12.62 (−42%) |
| Room | 3840 × 2160 | 24.05 (±0.25) | 16.45 (±0.05) | −7.60 (−32%) |
| Menu | 3840 × 2160 | 27.42 (±0.22) | 18.40 (±0.75) | −9.02 (−33%) |
| Down | 5120 × 2880 | 41.55 (±0.85) | 46.65 (±1.85) | +5.10 (+12%) |
| Corner | 5120 × 2880 | 47.62 (±0.78) | 51.25 (±2.15) | +3.62 (+8%) |
| Room | 5120 × 2880 | 43.45 (±1.75) | 52.35 (±1.25) | +8.90 (+20%) |
| Menu | 5120 × 2880 | 45.73 (±0.02) | 50.95 (±1.65) | +5.23 (+11%) |

**At 5120 × 2880 the headless bench measures memory, not the pass** (2026-12-09). Headless,
no swapchain holds the CPU back, so about 60 frames queue on the GPU (Metal's queue takes 64
command buffers), each with its own copies of the cleared full-size targets (SDL cycles a target
still in use). At 5K the GPU's allocation (ioreg's `Alloc system memory`) reaches 28 GB with the
pass off and 32 GB with it on, the Mac's whole memory: the pass's R16F target and the depth's
second copy are 59 MB a frame, 4 GB over the queue. The runs then slow and scatter by up to
20 ms within a run; at 3840 × 2160 the queue holds 21 GB and the runs are steady. The first
second of each 5K run, before the queue fills, has the pass ahead: room 34–37 ms against 39
without it and 40–44 for the base. Timed with `--fps-wait` (each frame waited for, as a window's
swapchain limits it to two in flight), room-perf is faster at 5K too:

| View at 5120 × 2880, `--fps-wait` | b9ebb1c9 | room-perf | room-perf `--sun-vis off` |
|---|---|---|---|
| Room | 55.1, 54.5 | 45.6, 48.1 | 50.7, 50.7 |
| Corner | 61.4 | 47.1 | – |

No change to the pass. The windowed app keeps two frames in flight, so this never reaches it.
`agents/perf.md` says how to time 5K. Unexplained: under `--fps-wait` the allocation still grows
(to about 100 GB of address space, 10 GB in use) and every build's frame drifts from about 42 to
50 ms over a run.

Spills, one Metal System Trace of the corner view at 2318 × 1932, bytes a pipeline in the
frame's order (the shader compiler's events carry no pipeline name):

| | Spill events, bytes | Total |
|---|---|---|
| b9ebb1c9 | 48, 448, 320 × 17, 32, 32, 224, 176, 320, 560, 448, 272, 32 | 8032 |
| room-perf | 48, 80, 64 × 17, 624, 448, 224, 32 | 2544 |

The 17 early passes fell from 320 to 64 B and the events between them and the main pass from
32, 32, 224, 176, 320 to nothing; the main pass's own (not attributed by name) 624 and 448 B
remain. Trace and export deleted. Phone tier: `room_fixed.goose` checked,
not stale.

## Follow-up targets

- The books' pipeline split by material (leather, gilt, the rest), judged justified by the
  user: the next step for the books' spill (about 432 B with the sun moved out, `probe2.1`).
- The metals still spill about 592 B and the stove about 304 B with the sun moved out. The
  stove's is odd for what it draws: find what makes it costly when it is redesigned. (Task 156: the stove's event is its non-physical pipeline, made but not drawn under the
  physical light; the physical stove spills nothing.)
- The gilt's sharp box, about 0.8 ms in the case view (above); the wide light is not the way.
- Half precision (fp16) in the shaders waits on upstream (`docs/goose-findings.md`).
