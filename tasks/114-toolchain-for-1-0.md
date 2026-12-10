# 114: The toolchain for 1.0

Status: todo

Before 1.0's testing round, build on the newest Goose and NoGraphicsAPI, so the release
ships on what upstream holds and the forks carry as little as possible.

## Where things stand (2026-12-08)

- **Goose.** The app is pinned to v2026.4 (`build/goose-v2026.4-*`, `agents/goose.md`,
  `docs/development.md`). v2026.5 came out 2026-12-02 and v2026.6 on 2026-12-08: mostly
  compiler fixes, `mul_hi` and friends in `std`, and `goose run -g` backtraces on a crash.
  Read both releases' notes for anything that changes our code or the blessed `gfx`.
- **goose_gfx.** main pins the fork at `6fbd1c1f`; the submodule's checkout is at
  `d02b2b40` (the fork's main: alpha-to-coverage, the gamepad idle wait in `frame()`,
  `frame()` ending on a lost device, `WINDOW_ONLY`, the MSAA resolve without storing its
  samples, `samples_supported`). The Windows build of 2026-12-08 used that checkout.
- **NoGraphicsAPI.** `sebbbi/NoGraphicsAPI` has a `petafab` branch, soon to be merged:
  Wayland and X11 presentation on Linux, runtime VSync selection, Metal display-link and
  EDR presentation, 16-bit shader roots. The fork `kaitk/NoGraphicsAPI` `ngfx` holds
  `astc-6x6`, `below-26`, `linux-presentation`, `metal-root-hint` (upstream PR 23),
  `msaa`, and `vsync-option`. With petafab in, `linux-presentation` and `vsync-option`
  should be covered upstream; MSAA and building below version 26 stay in the fork. MSAA
  may go later: in `room-light` it is slower in the more complex scenes.

## Plan

1. Goose v2026.6: download it as `docs/development.md` says, move every pin (scripts,
   docs, `agents/goose.md`, CI if any) to it, and build every platform. Record in
   `docs/goose-findings.md` any gap the new release closes.
2. Once petafab is merged: rebase the NoGraphicsAPI fork's branches onto upstream main,
   drop those upstream now covers, rebuild `ngfx` from what is left, and move goose-ngfx's
   submodule and its README's table to it. goose-ngfx's checkout is the user's; commit
   and push there is allowed.
3. goose_gfx: move main's pin to the fork's main (or the commit the new Goose needs),
   with a line in `docs/decisions/` if a pinned behavior changes.
4. Run `test/run_tests.py` and the frame and rest measurements (`agents/testing.md`) on
   the Mac, Windows, Linux, the tablet, and the iPhone, against the numbers recorded
   before; the same pass starts 1.0's testing round.

## Progress

- 2026-12-08, Windows: every pin on v2026.6; the gfx app (`src/main/draughts.goose`) built
  with no change, `test/run_tests.py` 137 passed (127 through TinyCC, 10 at -O2),
  `scripts/test.sh` passed (perft, compare, puzzles). Builds now go through a release copy
  holding goose_gfx's `gfx.goose` (`docs/decisions/README.md`). main pins goose_gfx at
  `d02b2b40`. `--bench 300 --board 3d --screen game` on the RTX 4090, 1280 × 800: waited
  with the shadow map P50 5.03 / P99 8.61 ms, presented 166 fps average. Not yet: the ngfx
  build, the Mac, Linux, Android, iOS.
- 2026-12-10, the Mac, room-light merged with main (goose_gfx `b35a495`): both apps, the
  light tuner and its ngfx build built; room-light's own code needed only `badges` declared
  in the tuners' and `blender_export`'s roots (main's crown map reads the pieces' icons).
  `scripts/test.sh` with NGFX passed, 142 tests (131 through TinyCC, 11 at -O2). The
  tuner's case, corner, table and board views (`--light physical --season autumn --woods
  ours`, 1920 × 1080) byte-identical to room-light's `e8d8e57b` on v2026.4;
  `mac_room_bench.py --views case,corner` at 3840 × 2160, round 2: case 17.5 / 17.5 ms,
  corner 18.3 / 18.3.
- 2026-12-10, the turned wood's cut (`57aa1442`) tried on the Mac for every platform and
  held back: at 3840 × 2160 playing size the walnut pieces visibly lose their grain and the
  maple its fine streaks (app: max 53 levels, 5,328 pixels over 16; tuner's board view 78,
  15,744), at the Mac's 2560 × 1600 window less (20, 71); the marble's finer veins are a
  minor loss (23, 163 at 4K). The tuner's board view at 4K: 22.9 against 22.7 ms, about
  0.2 ms saved. The gate stays on Android until decided.

## Tablet

2026-12-08, the Galaxy Tab A11+ (SM-X230, 90 Hz), the test build
`io.github.kaitk.draughts.test` from main `0226549c` on Goose v2026.6 and goose_gfx
`d02b2b40` (the same code as a release, signed with the PC's debug key):
`tools/perf/device_perf.sh 1000` with the test package's id, Russian, wood, the start, the
device cool (thermal status 0) before each board. Compared with the release of
2026-11-10 (`1448009b`, Goose v2026.4, `docs/architecture/rendering.md`, "The 3D board on
devices" and "The release's frames", landscape 1920 × 1200) and the gfx-only APK of
2026-11-18 (task 065/01: 3D `--bench 60` 9.34 ms waited P50, 94 fps).

| Board, 1920 × 1200 | Waited P50 / P99 | Compositor | Idle program thread (25 s) | PSS |
| --- | --- | --- | --- | --- |
| Flat, 2026-11-10 | | 90 / 90 fps, 0 dropped | 0.04 to 0.08% | 133 to 141 MB |
| Flat, now | 9.90 / 12.08 ms | 90 / 90 fps, 0 of 988 dropped | 0.12% | 177 MB |
| 3D, 2026-11-10 | 9.22 / 12.13 ms | 90 / 90 fps, 0 of 994 dropped | 0.28 to 0.32% | 295 MB |
| 3D, now | 17.87 / 20.07 ms | 60 / 60 fps (asked for 60 Hz), 0 of 880 dropped | 0.84% | 346 MB |

In portrait (1200 × 1920) the same: flat 9.88 / 12.05 ms, 90 / 90 fps, none dropped,
idle 0.12%, 178 MB; 3D 16.85 / 18.72 ms, the slow board's 2× MSAA switched on in the
run (`3D board: too slow for the display, 2x MSAA`), the compositor 70.8 avg / 45 fps 1%
low, 245 of 994 dropped (25%), idle 0.08%, 336 MB.

**The toolchain is not the cause.** The commit before the move to v2026.6 (`7face205`,
Goose v2026.4, goose_gfx `6fbd1c1f`), built the same way into the test package and run
the same way in landscape: flat 9.99 / 11.38 ms, 90 / 90 fps, idle 0.12%, 178 MB; 3D
17.74 / 19.15 ms, 60 / 60 fps, idle 0.80%, 337 MB, within run-to-run spread of v2026.6's.
So the moving 3D board doubled in cost on the tablet between 2026-11-10 and 2026-12-05
(the pass alone 17.0 ms waited), past the 11 ms of 90 Hz, and the app's fallback now
holds it at 60 Hz in landscape; at rest the 3D board's program thread costs about 0.8% of
a core against 0.3%, the flat board's 0.12% against 0.04 to 0.08%, and memory is up by
about 40 to 50 MB on both.

### The 3D board's cost: GPU work, the pieces' wood (2026-12-08)

**It is GPU work, not pacing.** The bench's first two phases (`src/app/bench.goose`)
draw the 3D pass and wait for the GPU before the frame is presented, so "waited" holds
no wait for the display; they also run before the slow board's fallback can act. The
GPU's clock (`/sys/kernel/gpu/gpu_clock`, sampled every 0.5 s) sat at 0.89 to 1.05 GHz
while they ran. `1448009b` itself, built today the same way (Goose v2026.4, its own
goose_gfx `6cfa3dec`, the version code raised to install over the test package), waited
9.55 / 11.16 ms, presented 90 / 90 fps with none of 996 dropped, no `too slow` line, idle
0.32%, 305 MB: today's device, firmware (2026-09) and pacing rules keep it at 90 Hz, as
in November. Today's build with Classic pieces does too (below), so the 60 Hz lock comes
only from the extra GPU time.

**Bisected** on the tablet's 3D board, landscape, `--bench 300`, the device cool, over
main's first-parent line from `1448009b` to `7face205` (776 commits, 8 builds; P50
waited with the shadow map):

| Commit | Date | P50 ms |
| --- | --- | --- |
| `1448009b` | 11-10 | 9.48 |
| `877d5c31` | 11-14 | 9.06 |
| `b5bc2355` | 11-16 | 9.02 |
| `46ad94f9` | 11-18 | 9.11 |
| `8ba0ed6c` | 11-19 | 8.87 |
| `b6076b9e` | 11-20 | 9.10 |
| `9e7220c2` (winter's slab) | 11-20 | 10.63 |
| `9c58490b` | 11-20 | 10.37 |
| `d8939d78` (the table, task 095) | 11-20 | 10.69 |
| **`ed0dfac3`** | 11-20 | **17.47** |
| `3a014076` | 11-22 | 16.8 |
| `7face205` | 12-08 | 17.74 |

Two steps: about +1.5 ms between `b6076b9e` and `9e7220c2`, from `5e9bf2b2` and
`b4084c0b` (task 094: the pieces' faked scattering, wear and a material per look), and
+6.8 ms at `ed0dfac3`, which, besides settings' Look rows and the Table background, gave
autumn's look its turned maple and walnut pieces (`looks::turned`: `PIECES_WOOD`,
`piece_wood` in `shaders.goose` with the varnish coat). The bench scene is `--theme wood`,
autumn's look, so it pays for them in full.

**The cost per part**, main `c939dbf2` (the release's code with 1.0.0's version), the same
bench, landscape unless said:

| Scene | P50 / P99 ms | Presented (app's clock) |
| --- | --- | --- |
| Wood, Matching pieces, photograph | 17.32 / 19.72 | 59 fps, 2× MSAA, then 60 Hz |
| Wood, Classic pieces | 9.53 / 11.42 | 91 / 79 fps |
| Wood, plain background | 17.79 / 19.23 | as the photograph |
| Wood, Table background | 25.24 / 27.51 | 42 / 37 fps |
| Stone (winter, the look from December to February) | 12.13 / 14.42 | 76 / 64 fps |
| Stone, Classic pieces | 9.18 / 11.07 | 91 / 74 fps |
| Portrait, wood | 16.89 / 19.79 | 67 / 54 fps, 2× MSAA |
| Portrait, wood, Classic pieces | 9.57 / 11.76 | 91 / 79 fps |

So the turned wood pieces cost about 7.8 ms a frame on the Mali-G615 MC2, the marble pieces
of winter about 2.9 ms, the table under the board about 8 ms more; the photograph or a
plain fade costs nothing. `piece_wood` runs about a dozen `noise3` calls and the varnish
per piece pixel, most of them fading to their mean at playing size (`fwidth`).

**Portrait's drops.** At 16.9 ms the fallback finds the board slow and draws 2× MSAA; its
frames then come about 13.6 ms apart, under the 13.9 ms (1.25 refreshes at 90 Hz) that
would make it ask for 60 Hz, but over 11.1 ms, so it stays at 90 Hz and misses about one
refresh in four (245 of 994). In landscape 2× is still slower than 13.9 ms, so it asks for
60 Hz and holds a steady 60.

**Options, not taken** (the user's call):

1. Cheaper turned wood on phones and tablets: drop the octaves finer than a pixel at
   playing size (fibres, pores, the fine streaks) and keep the rings and broad figure.
   Look: the grain loses its finest texture when zoomed in.
2. Bake each piece's figure into a small texture at prepare, as the board's squares are
   baked. Look: none at playing size; a little memory and a longer prepare.
3. Classic pieces by default where the board can't hold the display's rate. Look: the
   plain pieces of before task 094 on such devices.
4. The fallback counting missed refreshes rather than the average gap, so 2× that still
   drops frames asks for 60 Hz too. Look: none; portrait steady at 60 rather than a stutter
   at 90.
5. The Table background needs its own budget on tablets (25 ms): offer it only where a
   frame of it fits, or bake more of it.

### Options 4 and 1 done (2026-12-08)

The user took 4 (`f16f7309`, `3f12000b`: slow is more than one missed refresh in twenty
over 60 frames, a gap counting three at most, `model3d`'s `frame_pace`) and 1 (`57aa1442`:
Android's lit shaders leave out the turned wood's fibres, streaks, and pores and the black
marble's finer veins). Each built into the test package from main and run with a copy of
`tools/perf/device_perf.sh 1000` (the test package's id and activity, the theme a
variable, no rest run), the device cool before each scene; the bench's waited P50 / P99
and the compositor's frames.

| Scene | Before | 4 (`3f12000b`) | 4 and 1 (`57aa1442`) |
| --- | --- | --- | --- |
| Wood, landscape | 17.68 / 19.19 ms; 2×, 60 Hz; 60 / 60 fps, none dropped | 17.71 / 19.83; the same | 14.41 / 16.33; 2×, 60 Hz; 60 / 60, none dropped |
| Stone, landscape | 12.21 / 14.23; 4×; 75.2 / 45 fps, 195 of 993 dropped (19.6%) | 12.26 / 14.21; 2× at 90 Hz; 86.8 / 45, 12 (1.2%) | 11.65 / 13.69; 2× at 90 Hz; 87.2 / 90, 7 (0.7%) |
| Wood, portrait | 16.80 / 19.04; 2× at 90 Hz; 71.1 / 45, 242 of 995 (24.3%) | 16.80 / 19.72; 2×, 60 Hz; 60 / 60, none | 14.01 / 15.55; 2×, 60 Hz; 59.9 / 60, 1 |
| Stone, portrait | 11.85 / 14.28; 4×; 77.2 / 45, 165 (16.6%) | 11.89 / 14.18; 2× at 90 Hz; 86.5 / 45, 10 (1.0%) | 11.20 / 13.30; 2× at 90 Hz; 87.3 / 90, 6 (0.6%) |

The drops left at 2× are the first 60 frames', drawn at 4× before the fallback acts. The
turned wood's cut saves about 3.3 ms a frame (17.7 → 14.4 landscape, 16.8 → 14.0
portrait), the marble's about 0.6; the wood is still over 11.1 ms, so it holds a steady
60 Hz both ways. With one missed refresh in ten as the limit (`f16f7309` alone), the cut
wood's 2× in portrait missed about one in 14 and stayed at 90 Hz with 88 of 994 frames
dropped (8.9%), hence one in twenty.

The look, landscape, playing size and zoomed (the zoom button): screenshots on the tablet
before and after the cut differ by at most 14 of 255 at playing size (wood) and 7 to 8
(stone), with no pixel over 15 apart; zoomed in, 24 pixels over 15 apart on the wood, the
maple's and walnut's faces losing a fine streaky texture under the rings, which stay.
The stones look the same.

## Windows (gfx)

2026-12-08, the RTX 4090 PC (2560 × 1440, 165 Hz): `build/windows/draughts.exe` from
`src/main/draughts.goose` on Goose v2026.6 and goose_gfx `d02b2b40` (the app's source as
at `57aef682`), full screen, Russian, wood, the start, `DRAUGHTS_DATA` a scratch folder
(the app's defaults, 4× MSAA on the 3D board). `tools/perf/windows_perf.py 1000` (fixed
here: PresentMon writes the 8th as `2026-12-8`), and `--rest 25` five times each,
medians. Windows counts CPU time in 15.6 ms ticks, 0.06% of 25 s each, so a rest figure
moves a tick or two run to run.

| | Before | Now |
| --- | --- | --- |
| Flat at 165 Hz, PresentMon (2026-11-10, `da102fff`) | 165 / 165 fps, 6.1 / 6.1 ms, none dropped | 165 / 165 fps, 6.1 / 6.1 ms, 0 of 973 dropped, independent flip |
| 3D at 165 Hz | 165 / 165 fps, 6.1 / 6.1 ms, none dropped | the same, 0 of 973 dropped |
| Flat bench, waited P50 / P99 | | 5.91 / 9.70 ms, CPU 0.027 ms a frame, GPU busy 0.73 / 4.62 ms |
| 3D bench, waited P50 / P99 (2026-12-08 above, 1280 × 800) | 5.03 / 8.61 ms | 5.72 / 9.32 ms at 2560 × 1440, CPU 0.036 ms, GPU busy 0.86 / 4.83 ms |
| Rest, home (3D) (rendering.md) | 0.06% | 0.24% (0.12 to 0.36) |
| Rest, a game, flat | 0.06 to 0.18% | 0.12% (0.06 to 0.18) |
| Rest, a game, 3D | 0.06 to 0.18% | 0.24% (0.18 to 0.36) |
| Private bytes at rest, flat / 3D (2026-11-10) | 258 / 477 MB | 270 / 542 MB |
| Peak private bytes through the bench, flat / 3D | | 370 / 652 MB |

Every rest run: 27 loop turns in 25 s and no frame drawn. The flat board's rest is where
it was; the 3D board's (home shows it by default) costs one or two ticks more, about
0.03 s in 25 s, in line with the tablet's 3D board costing more a wakeup than before.

Uncapped (`FLAGS=--no-vsync REST=0`, `--bench 1000`, three rounds, medians) against task
065/02's gfx of 2026-11-12 (goose_gfx `d9645b2`, Goose v2026.4):

| | fps avg / 1% low | CPU ms | GPU busy P50 / P99 |
| --- | --- | --- | --- |
| Flat, 2026-11-12 | 2,422 / 1,781 | 0.020 | 0.39 / 0.52 ms |
| Flat, now | 2,078 / 424 | 0.020 | 0.38 / 2.21 ms |
| 3D 4× MSAA, 2026-11-12 | 1,976 / 1,434 | 0.030 | 0.50 / 0.56 ms |
| 3D 4× MSAA, now | 1,447 / 444 | 0.036 | 0.55 / 2.10 to 2.26 ms |

The median GPU time a frame is the same flat and 10% more in 3D, but one frame in 10 or
so now takes about 2 ms of GPU (54 to 78 of ~700 presents held over a refresh, against
none before), which pulls the averages and the 1% lows down. Flat shows it too, so it is
not the 3D board's added work. Not chased: whether it is the GPU's clocks moving at this
load, something else using the GPU on the PC at the time, or the drawing (a trace with
Nsight or PresentMon's per-frame GPU times against the frame's content would tell). At
165 Hz none of it shows: every frame on time on both boards.

## Windows (ngfx)

2026-12-08, the same PC: `python scripts/windows.py` (`NGFX_SLANGC` set) built
`build/windows/draughts_ngfx.exe`, both renderers, from goose-ngfx `fcea391` (Goose
v2026.6, NoGraphicsAPI `ngfx-petafab`, roots aligned to 64 B, `ngfx::set_vsync`).
`NGFX=... scripts/test.sh`: the app and the ngfx root checked, 137 tests passed (127
through TinyCC, 10 at -O2), perft, compare, and 84 puzzles. The same runs as gfx's above;
ngfx's 3D board now takes 4× MSAA by default (the About card), where 065/02 measured its
SMAA.

- `--renderer auto` takes ngfx (`auto: NVIDIA GeForce RTX 4090|9a4a8000|0.9.5 ...`),
  `--renderer gfx` and `ngfx` take what they name. `DRAUGHTS_RENDERER_TEST=fail` falls
  back to gfx ("ngfx didn't open"); `crash` ends before the first frame, and the next
  start takes gfx ("didn't reach its first frame at the last start") while the marker
  stays; with the marker deleted, auto takes ngfx again and its first frame removes the
  marker.
- The same game shot headless at 1280 × 800 through gfx and ngfx: flat identical, 3D at
  most 14 of 255 apart.
- `--no-vsync` presents uncapped (independent flip, about 2,000 fps), and without it 165.

| | gfx now | ngfx now |
| --- | --- | --- |
| Flat at 165 Hz, PresentMon | 165 / 165 fps, 0 dropped | 165 / 165 fps, 0 of 973 dropped |
| 3D at 165 Hz | 165 / 165 fps, 0 dropped | 165 / 165 fps, 0 dropped, 1 held in 974 (one run of two) |
| 3D bench, waited P50 / P99 | 5.72 / 9.32 ms | 5.69 / 9.05 ms, CPU 0.027 ms |
| Flat bench, waited P50 / P99 | 5.91 / 9.70 ms | 5.97 / 9.69 ms, CPU 0.042 ms |
| Rest, home (3D) | 0.24% | 0.12% (0.06 to 0.42) |
| Rest, a game, flat | 0.12% | 0.18% (0.06 to 0.24) |
| Rest, a game, 3D | 0.24% | 0.30% (0.18 to 0.54) |
| Private bytes at rest, flat / 3D | 270 / 542 MB | 204 / 420 MB |
| Peak private bytes through the bench, flat / 3D | 370 / 652 MB | 226 / 455 MB |

Uncapped, three rounds, medians, against 065/02's ngfx (2026-11-12, goose-ngfx `1cda46e`):

| | fps avg / 1% low | CPU ms | GPU busy P50 / P99 |
| --- | --- | --- | --- |
| Flat, 2026-11-12 | 4,386 / 2,445 | 0.030 | 0.23 / 0.33 ms |
| Flat, now | 2,312 / 537 | 0.035 | 0.30 / 1.84 ms |
| 3D SMAA, 2026-11-12 | 2,660 / 2,289 | 0.031 | 0.36 / 0.42 ms |
| 3D 4× MSAA, now | 1,584 / 406 | | 0.52 / 2.25 ms |

The same tail as gfx's: one present in five or six held over a refresh, the GPU's P99
about 2 ms on both boards and both renderers, so it isn't ngfx's. ngfx's median flat
frame is 0.07 ms more GPU than before, gfx's the same as before; ngfx's 3D frame isn't
comparable (MSAA now against SMAA then). Rest is within a tick or two of gfx's, both
quantized at 0.06%. Memory at rest is 66 to 122 MB under gfx's.

## Windows uncapped tail

2026-12-10, the same PC: is the 2 ms tail above ours? 0.9.5 (`v0.9.5`, Goose v2026.4,
goose_gfx `6fbd1c1f`, gfx alone, built from a `git archive` copy) against main
`a316e175` (Goose v2026.6, goose_gfx `b35a495`), gfx and ngfx (`--renderer ngfx`), in
turn, three rounds, medians. The scene and flags were the same as above (`FLAGS=--no-vsync REST=0`,
`--bench 1000`, `DRAUGHTS_DATA` a scratch folder), with `nvidia-smi
--query-gpu=clocks.gr,clocks.mem,pstate -lms 100` alongside.

| | fps avg / 1% low | CPU ms | GPU busy P50 / P99 |
| --- | --- | --- | --- |
| Flat, 0.9.5 gfx | 2,302 / 834 | 0.021 | 0.40 / 0.88 ms |
| Flat, main gfx | 2,367 / 1,251 | 0.021 | 0.39 / 0.79 ms |
| Flat, main ngfx | 2,727 / 1,158 | 0.032 | 0.30 / 0.83 ms |
| 3D 4× MSAA, 0.9.5 gfx | 1,686 / 876 | | 0.56 / 1.02 ms |
| 3D 4× MSAA, main gfx | 1,695 / 878 | | 0.56 / 0.99 ms |
| 3D 4× MSAA, main ngfx | 1,815 / 696 | | 0.52 / 1.14 ms |

The tail was gone on every build: no present near 2 ms of GPU, the P99 0.8 to 1.1 ms
against 1.8 to 2.3 ms on 2026-12-08. 0.9.5 and main were alike within the spread of the runs
(0.9.5's flat 1% low ran 824 to 1,239), so nothing between them made it. The GPU held
P0 at 2,550 to 2,745 MHz and its memory at 10,501 MHz through every bench, apart from the clock rising at the start of
one run. With the two implicit layers that load without being asked for turned off
(`DISABLE_RTSS_LAYER=1`, `DISABLE_VULKAN_OBS_CAPTURE=1`; neither RTSS nor OBS was
running), two rounds read the same (flat main gfx 0.39 / 0.80 to 0.83 ms, ngfx 0.28 /
0.78 to 0.83 ms). The other implicit layers (Steam's, GOG's, EOS's, RenderDoc's, Nsight
2026.4's) each need an enable variable that isn't set. The driver (617.42, installed
2026-10-06) is the one 065/02 measured on.

So the tail was the PC's state on 2026-12-08, not the code: most likely another
program's work on the GPU that day. Not chased further, because it doesn't come back.
The P99 is still above 2026-11-12's 0.52 ms (1% lows 800 to 1,250 against 1,781), on
0.9.5 as much as on main, so that too is the PC (Windows updates of 2026-11-12 and 11-21,
other programs drawing) rather than ours. At 165 Hz none of it shows. Nothing changed in
the code.

## Linux

2026-12-08, the `draughts-jammy` Docker container on the PC (Ubuntu 22.04, Clang 20.1.8,
CMake 3.31.6, Vulkan SDK 1.4.363.0, no display and no Vulkan driver): main `09bed7f2` on
Goose v2026.6, goose_gfx `d02b2b40`, goose-ngfx `fcea391` with NoGraphicsAPI
`ngfx-petafab` (`1ef5e4b`). `CC=clang-20 scripts/linux.py --release` built both
renderers in 54 s with no change anywhere: petafab's `LinuxWindow` (Wayland and X11
presentation) and goose-ngfx's use of it compiled for the first time, without a warning
under NoGraphicsAPI's `-Wall -Wextra -Wpedantic -Wconversion -Wshadow`.
`Draughts-1.0.0-linux-x64.tar.gz` is 7,083,747 bytes (0.9.4's 6,981,836), the stripped
executable 16,610,376 and asks for `GLIBC_2.35`; SHA-256 `a0a79c15...88974de`.
`test/run_tests.py` 137 passed (127 through TinyCC, 10 at -O2); `NGFX=... scripts/test.sh`
passed (the ngfx build checked, perft, compare, 84 puzzles). Not yet: running it, which
needs a Linux desktop (Bazzite) with a Mesa holding `VK_EXT_descriptor_heap` for ngfx:
`--renderer ngfx` on Wayland and on X11 (`SDL_VIDEO_DRIVER=x11`), resizing, `--no-vsync`
(mailbox on Wayland), the fallback, and the frame and rest numbers against task 010/01's.

## Acceptance criteria

- [ ] Every build on Goose v2026.6, its pins and docs updated
- [ ] goose-ngfx on NoGraphicsAPI upstream main after petafab, the fork reduced to what
      upstream lacks (MSAA, below 26, and whatever else remains), each named in goose-ngfx's
      README
- [ ] main pins goose_gfx at the commit it builds with; the submodule shows no change
- [ ] Tests pass on every platform; frame times and rest CPU no worse than before, the
      numbers recorded here
