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
about 40 to 50 MB on both. Not chased here: which change since `1448009b` (the piece
materials of task 094, the table, the marks) added the GPU time; a bisect with
`device_perf.sh` on the test package would tell.

## Acceptance criteria

- [ ] Every build on Goose v2026.6, its pins and docs updated
- [ ] goose-ngfx on NoGraphicsAPI upstream main after petafab, the fork reduced to what
      upstream lacks (MSAA, below 26, and whatever else remains), each named in goose-ngfx's
      README
- [ ] main pins goose_gfx at the commit it builds with; the submodule shows no change
- [ ] Tests pass on every platform; frame times and rest CPU no worse than before, the
      numbers recorded here
