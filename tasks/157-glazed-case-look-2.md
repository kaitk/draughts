# 157: The glazed case's look, round 2

Status: done

The glazed bookcase on the stove wall reads flat beside the games table and its chairs: the
glass a grey veil, the books dull, the mahogany "red paint" (median HSV saturation 1.00
against the concepts' 0.70). Its analysis: `build/notes/room-perf/case-look/`. This round
tries physical fixes that cost nothing in a frame (the bake, constants, the atlas), each
behind a light tuner flag, for the user to choose from
`build/notes/room-perf/case-look/round-2.html`.

## Acceptance criteria

- [x] The glass's veil told apart from the dark books (`--case-refl` at 1,0.4, 0.5,0.4, 0,0)
- [x] The books' light: the probes' bake, then what really darkens them
- [x] The glass: film, dust, the reflection's level, the Fresnel cap
- [x] The mahogany's colours tunable (`--case-dark`, `--case-mid`, `--case-light`) and a
  browner proposal measured against the concepts
- [x] The polish sharper (`--case-polish 0.95,0.08`) shown, with the pilasters' shimmer
- [x] Frame time before and after
- [x] The user's choice made the defaults (2026-12-09: rounds 2 and 3 approved, the coat
  unchanged; `room_fixed` holds none of these constants, so it is unchanged), and the decision's
  entry no longer "proposed"

## The flags (light tuner; the proposed column is now the default)

| Flag | What | Proposed |
|---|---|---|
| `--case-spines seen` | the glazed shelves' spines' occlusion from the boards over and under them (`books::spines_seen`) | on |
| `--case-hollow on` | the upper storey hollow in the bake (`room_light::glazed_hollow`) | on |
| `--case-refl S,M,FILM,LEVEL` | z the film's share, w the reflection's level (1,0.4,1,0.3) | 1,0.4,0,0 |
| `--case-look` | z the dust (0.2) | 0.04,0.25,0.05,1 |
| `--case-dark/mid/light` | the atlas's colours | 0.0204,0.0086,0.0065 / 0.0939,0.0451,0.0338 / 0.2273,0.1182,0.0818 |
| `--case-polish` | the coat | unchanged (0.95,0.08 shown, not proposed) |
| `--case-veneer 2` | round 3: the doors' and drawers' leaf turned, its grain along the wall, wavy and mottled | on |
| `--case-figure` | round 3: the turned leaf's darks' reach, flecks, sway, bands (0.85,0.04,1,1) | 0.5,0.05,1,0.85 |

## Findings (2026-12-09, 3afbb3e4, room view 2318 × 1932)

- With no reflection at all (`--case-refl 0,0`) the close view's glass median falls only
  from 0.0068 to 0.0052: the veil is a quarter of it, the dark books the rest.
- The hollow bake changes at most 15 levels in 2,112 pixels of the close view: a spine's
  probe lookup lies half a cell (0.15 m) out from it, past the glass, so it never read the
  probes inside. The painted occlusion (0.25 to 0.55 at a spine's top, 0.75 at its foot)
  darkened them: the indirect light alone on grey read 0.0030 on the books against 0.0069
  on the lower doors.
- The coat's cap of 0.4 never binds in these views (1,1 gives identical pixels).
- The case's wood and the panelling oak beside it both read saturation 1.00: the shade's
  light is orange (blue a quarter to two fifths of red after the grade) and the tone curve
  steepens ratios (about a power of 1.25 here). A near-grey albedo (1 : 0.7 : 0.65) still
  read 0.77 to 0.91.
- The refl map is 1024 × 1024 octahedral with six levels (`refl_size`), about 0.2° a texel:
  not the cause of a soft reflection.

| Region (room view) | Before p2 / p50 / p98 | After | Sat before → after | Concept la2 p2 / p50 / p98, sat |
|---|---|---|---|---|
| Glass, left | 0.0012 / 0.0081 / 0.0248 | 0.0001 / 0.0084 / 0.0360 | 0.68 → 0.80 | 0.0035 / 0.0209 / 0.327, 0.59 |
| Glass, right | 0.0013 / 0.0068 / 0.0187 | 0.0001 / 0.0075 / 0.0250 | 0.67 → 0.79 | 0.0046 / 0.0163 / 0.138, 0.64 |
| Drawers | 0.0010 / 0.0025 / 0.0093 | 0.0013 / 0.0030 / 0.0105 | 1.00 → 1.00 | (lower case) 0.0036 / 0.0112 / 0.030, 0.70 |
| Lower doors | 0.0003 / 0.0055 / 0.0106 | 0.0004 / 0.0065 / 0.0120 | 1.00 → 0.83 | |
| Whole case | 0.0003 / 0.0056 / 0.0157 | 0.0001 / 0.0061 / 0.0185 | 0.95 → 0.88 | 0.0036 / 0.0130 / 0.146, 0.68 |

Glass p90 / p10: 5.3 → 13.2 (left), 3.8 → 8.2 (right); the concept's 21.0 and 11.7.

Shimmer (front view, the eye stepped 0.5 mm eight times, `flicker.py`, mean / p99 levels):
pilaster 0.10 / 1.7 before, 0.09 / 1.2 with the proposal and the sharp coat; glass 0.20 /
2.1 → 0.27 / 3.0; the whole case 0.09 / 1.0 → 0.11 / 1.6.

Frame time, one build with the proposal's flags against none, headless 3840 × 2160, 30 s
runs (the other track rendering too): the room view 16.7 / 16.9 ms before (a first run of
30.4 under load left out) against 16.8 / 16.8 / 16.9 after; the front view 17.4 / 17.4
against 17.6 / 17.4. The defaults' shots are byte-identical to 3afbb3e4's (close and room
views).

The comparison page: `build/notes/room-perf/case-look/round-2.html`; its shots, scripts
and measures from the worktree's `build/c2/`.

## Round 3 (2026-12-09)

The user, on round 2: keep the glass, the spines and the coat (0.7/0.17); the wood a little
redder than the proposal, warmer orange lights, darker darks, and the lower doors' figure
horizontal, after library-autumn-02 and the ChatGPT image the user picked
(`build/notes/room-perf/case-look/r3/chatgpt/4-preferred-wood.png`). The analysis:
`round-3-analysis.html`; the result: `round-3.html`, its scripts in the worktree's `build/c3/`.

Proposed, on top of round 2's: `--case-veneer 2 --case-figure 0.5,0.05,1,0.85 --case-dark
0.013,0.0072,0.0042 --case-mid 0.14,0.034,0.013 --case-light 0.50,0.095,0.014`.

| Lower doors' fields (room view) | Before | Round 2 | Round 3 | Image 4 | library-autumn-02 |
|---|---|---|---|---|---|
| Grain, v/h energy, coherence | 88–96°, 0.18–0.33, 0.50–0.72 | 87–96°, 0.19–0.37, 0.46–0.70 | 7–9°, 4.2–5.3, 0.65–0.71 | 0–1°, 3.8–4.2, 0.58–0.62 | 5–17°, 1.8, 0.29–0.36 |
| Light band L* / C* / h | 9.4 / 17.2 / 44 | 10.5 / 12.3 / 53 | 13.1 / 23.0 / 45 | 27.0 / 47.0 / 48 | 16.4 / 25.1 / 48 |
| Middle h; dark / middle L* | 37; 0.45 | 46; 0.46 | 38; 0.37 | 44; 0.68 | 41; 0.37 |
| Middle / panelling L*; > 2× median | 0.82; 0.5% | 0.96; 0.3% | 0.89; 6.8% | 1.61; 7.2% | 0.92; 2.6% |

Our panelling reads Lab h 42 against both references' 47 (the light and the grade), so ours
aim about 5° under them. The defaults' close view is byte-identical to round 2's before.
Flicker (front view, eight 0.5 mm steps, mean / p99 levels): the pilaster 0.10 / 1.7 and the
lower fields 0.03 / 0.7 both before and after; the whole case 0.09 / 1.0 → 0.11 / 1.6 (the
glass, as in round 2). No timing: the changes are in the bake only.
