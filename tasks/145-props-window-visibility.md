# 145: The props' window sky apart, with each vertex's view of the windows

Status: done (on `props-vis`, 2026-12-07); the seats' bounce stays open (below)

Follow-up to tasks 120 and 143. The props' bake (`model3d::prop_occlusion`) gave each vertex
a scalar open part and a bent normal within 0.5 m, and `TABLE_FRAG` read the probes' 6-axis
ambient cube toward the bent normal times the open part. The armchairs' seats came out
1.3-1.5 times Cycles' light and blue: most of a seat's light comes from the windows, low
past the chair's back, which a half-metre hemisphere doesn't see the back hide. Keep the
windows' sky apart in the probes, and bake per vertex how much of the windows it sees.

A first try baked the open share toward each of the cube's six faces (branch
`props-vis-6axis`, 87704004); it moved the seats the wrong way and is rejected (the appendix
below).

## Acceptance criteria

- [x] `prop_occlusion::bake` keeps the hemisphere (bent normal, open part, `PROPS_REACH`
  0.5 m) and traces rays from each vertex to the three windows' glazing, no reach cap,
  weighed by `max(dot(n, d), 0)` times the cell's solid angle, into `windows` in 0-1; a
  vertex with no window in front takes the open part. Geometry only, never rebaked for the
  sun or the season.
- [x] `room_light` sums the sky through the windows apart from the bounce in
  `props_probes`; the strips' layout checked against where the sky lands.
- [x] `TABLE_FRAG`: `irr = (room toward the bent normal × open + sky at n × windows) ×
  the other terms`; the open part applied once; the reflection as before; `LIT_FRAG` reads
  room plus sky.
- [x] Every reader of `props_probes` right: `grid_probe`'s rows, `grid_light_pair`,
  `grid_light_wall`, `props_seen_at`, ngfx, `render3d`'s sizes.
- [x] The screen's occlusion: plain `min` and the relative form compared on the creases.
- [x] `add_suite`'s double occlusion checked for the probes outside the chairs' boxes.
- [x] Why the tuner baked the props twice; fixed.
- [x] Before, after and Cycles on the boxes; bake and frame time; gfx and ngfx;
  `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` pass.
- [ ] The seats within Cycles' light: closer in colour, now darker than Cycles (below).

## The views and the boxes

App: `build/props-vis/lt` (from `tools/`), `GOOSE_GFX_HEADLESS=1 lt --light physical
--fov 60 --size 1200x700 --shot X.png` with, for the sitting group (`suite`), `--plan-eye
7.75,0.85,1.35 --plan-at 7.65,2.35,0.55`; the side view `--plan-eye 5.4,3.4,1.35 --plan-at
7.7,1.6,0.65`; `--view table-window`, `--view room`, `--view hall`. Cycles for the suite and
the side views as in the appendix (`build/props-vis/cycles/`).

Boxes on the 1200 × 700 `suite` shot, `x0, y0, x1, y1`, means of the 8-bit sRGB values:

| Box | Pixels | What |
|---|---|---|
| `L_back` | 240, 240, 380, 330 | the left armchair's back cushion |
| `L_seat` | 230, 385, 390, 425 | its seat, between the arms |
| `L_crease` | 398, 352, 428, 392 | where its back, seat and right (inner) arm meet |
| `R_back` | 860, 260, 1030, 350 | the right armchair's back cushion |
| `R_seat` | 800, 430, 970, 510 | its seat |
| `R_crease` | 830, 362, 870, 398 | where its back, seat and left arm meet |

## What was built

- `prop_occlusion::bake` takes the panes (`Pane`: a cell's middle and half sides) and the
  window wall's facing. After the 32 hemisphere rays a vertex sends one ray to a point in
  each cell, jittered per vertex across it, any hit stopping it. The neighbours' smoothing
  averages `windows` too. `tools/prop_bake.goose` passes no panes.
- `render3d::window_panes`: 3 × 6 cells a window over the glazing (`room_light::glass_y`,
  the sill to the head, less the frames). 54 cells, against an 8 × 16 reference:

  | Cells a window | Mean error | 99th percentile | Bake |
  |---|---|---|---|
  | 2 × 3 | 0.0133 | 0.184 | 2528 ms |
  | 2 × 4 | 0.0106 | 0.154 | 2652 ms |
  | 3 × 6 (kept) | 0.0061 | 0.118 | 3437 ms |
  | 4 × 8 | 0.0039 | 0.072 | 4465 ms |
  | 8 × 16 | reference | | 10862 ms |

- The strips. All three windows are on the window wall, so the sky reaches the room's
  `+x`, `-x`, `+y`, `-z` and `-y`, never `+z`. Its `-y` is glass below a probe, only for
  probes above the sill (0.83 m): over the probes under 1.4 m it is 1% of the bounce's `-y`
  (0.27 against 27.1, summed), 2% at the 1.05 m row (0.266 against 12.8), at most 17% at one
  probe, and 0.08% of all the sky. It goes into the bounce's `-y`, read with the open part.
  So 8 strips, the bounce's 6 faces in 5 and the sky's 4 in 3: 16 fetches a pixel, against
  18 for the exact 9 strips and 20 for 10. `props_probes` 406 → 649 KB.
- `TABLE_FRAG` (`grid_light_split`) reads the bounce toward the open direction and the sky
  at the pixel's normal; `grid_light_pair` (the board) and `grid_light_wall` add the sky in
  full.
- The tuner baked the props twice at startup: `chairs_on_rug` followed whether the rug's
  map existed, which `room_surfaces` makes after `table_mesh` in the first frame, so the
  chairs' lift changed the next frame, the mesh was rebuilt and the props baked again. It
  now follows `room_on` and the look (the map is never released). One bake, checked.

## Results (2026-12-07)

| Box | Before (545fbb39) | After | Cycles |
|---|---|---|---|
| `L_back` | 28.5, 13.2, 3.4 | 26.7, 10.8, 1.9 | 44.1, 19.8, 5.2 |
| `L_seat` | 40.9, 27.3, 16.1 | 26.1, 9.8, 0.9 | 40.8, 16.8, 2.8 |
| `L_crease` | 18.4, 11.0, 5.3 | 9.4, 2.3, 0.1 | 23.5, 4.4, 0.1 |
| `R_back` | 43.6, 24.8, 10.7 | 41.8, 22.8, 8.8 | 48.3, 22.1, 6.5 |
| `R_seat` | 56.1, 36.2, 20.9 | 38.4, 21.0, 8.3 | 46.6, 22.4, 7.8 |
| `R_crease` | 36.3, 20.4, 10.1 | 24.1, 7.9, 0.5 | 33.3, 10.6, 1.0 |

- The seats lose their blue and come to Cycles' colour, darker than it (the left seat
  0.64 of Cycles' red, the right 0.82). The backs move under 2 levels. The sofa table's
  top 32.1 → 31.6 (Cycles 34.4).
- `windows` at the seat points of the 6-axis try's panoramas (nearest vertex / mean within
  5 cm), against what Cycles' panoramas keep of the windows (with the chairs / without):

  | Point | Open part | `windows` | Cycles, by radiance | Cycles, by solid angle | Windows' share of the chairless light |
  |---|---|---|---|---|---|
  | left, mid (6.965, 2.034) | 0.84 / 0.87 | 0.013 / 0.037 | 0.010 | 0.022 | 0.70 |
  | left, by the back (6.833, 2.203) | 0.40 / 0.44 | 0 / 0 | 0.000 | 0 | 0.71 |
  | right, mid (8.378, 2.252) | 0.83 / 0.85 | 0.022 / 0.023 | 0.002 | 0.029 | 0.60 |
  | right, by the back (8.440, 2.457) | 0.39 / 0.43 | 0 / 0 | 0.000 | 0 | 0.60 |

  The rest of the room's light Cycles' seats keep is 0.62, 0.33, 0.66, 0.41 (the bake's
  open part 0.84, 0.40, 0.83, 0.39): the open part is right by the back, a little high in
  the middle.
- Why the seats are now darker than Cycles: the probes' bounce at the left mid point,
  `+y` face (× π), is (0.0173, 0.0081, 0.0024) against Cycles' chairless rest of the room
  (0.0559, 0.0197, 0.0047), luminance 0.0097 against 0.026, a third to a half; the probes'
  sky is 0.82-0.93 of Cycles' window part. Cycles' rest by where it comes from (luminance):
  the window wall low 0.0638 (mostly the windows' reveals and lace), the ceiling above 60°
  0.0055, 35-60° 0.0086, low from the other sides 0.0094. `--bounces 3` raises the probes'
  `+y` about 15% but the metered picture comes out darker (left seat 22.6). The tapestry's
  own warm bounce (the hidden rays) counts as black in the bake.
- The screen's occlusion on the creases: the plain `min(open × terms, kept)` gave
  `L_crease` 5.2, 1.2, 0.1 and `R_crease` 16.0, 4.1, 0.1 (a near-black line along the
  backs', arms' and seats' joins at 300%; Cycles soft there); the relative
  `terms × min(1, kept / (open × terms))` 9.4, 2.3, 0.1 and 24.1, 7.9, 0.5. The seats and
  backs move under 2 levels between the two. Kept the relative form.
- `add_suite`: the probes don't take the suite's blocker boxes (`probe_pieces` skips them),
  so no double occlusion from them. The seat discs (`under_chairs`, the suite's at 0.44 m)
  and the legs' rings do hide sky from probes under 0.44 m, which the bake's `windows`
  hides again. Probe sky with the discs over without (kept) against `windows`: the
  settee's front low (8.07, 1.24, h 0.085, facing the windows) kept 0.44, `windows` 0.45,
  doubled (the sofa table's disc); the settee's sides at 0.30 m kept 0.66 and 0.76 with
  `windows` 0.65 and 0.78; the left armchair's away side at 0.30 m kept 0.54 with sky about
  0.0005; the right armchair's window-facing back 1.0; the medallion chairs 0.88-0.96 only
  on faces with little sky, 1.0 elsewhere; every vertex over 0.45 m 1.0. Left as is: the
  lowest 0.3 m of the settee by the sofa table, in shade.
- Pixels changed (over 8 levels, of 840,000), before → after: `suite` 64,759 (largest 44),
  side 6,211 (46), `table-window` 2,499 (21), `room` 367 (22), `hall` 682 (27). New black
  pixels: 26 in `suite`, crease edges at 3-6 levels going to 0, no NaN. No seams or banding
  on the medallion chairs' seat rolls.
- ngfx: the boxes on `light_tune_ngfx` equal gfx's (`--window-map off`) to 0.1 level.
- Bake time (`g.props_ms`, alone on the Mac, three runs): 1879-1961 ms before, baked twice
  at startup (about 3.9 s); 3504-3529 ms after, once. 93,911 vertices.
- Frame time (`tools/perf/mac_room_bench.py`, `--extra "--light physical"`, 3840 × 2160,
  two rounds): `table` 26.43 ± 2.07 → 26.85 ± 0.15 ms (+1.6%, in the noise), `corner`
  32.12 ± 0.38 → 33.90 ± 0.20 ms (+5.5%), the 6 fetches more a pixel.

## Open

- The probes' bounce at the seats is a third to a half of Cycles' light from the rest of
  the room; that, not the bake, now keeps the seats dark.
- The tapestry's own bounce (the hidden rays) is black in the bake; a per-vertex colour
  for it would warm the seats and creases.
- If the settee's lowest part matters: the probes skip the suite's seat discs and leg
  rings in `direct_into`'s sky test, as `probe_pieces` skips its boxes, keeping them for
  the cells.

## Appendix: six faces' visibility, rejected

On `props-vis-6axis` (87704004) the bake gave each vertex the open share toward each of the
cube's `±x, ±y, ±z`, each ray weighed by its part along the axis squared, as `eval_cube`
weighs the face, and `TABLE_FRAG` scaled each face toward the pixel's normal.

| Box | Before | Six faces | Cycles |
|---|---|---|---|
| `L_back` | 28.5, 13.2, 3.4 | 26.4, 10.7, 1.9 | 44.1, 19.8, 5.2 |
| `L_seat` | 40.9, 27.3, 16.1 | 43.1, 29.1, 17.7 | 40.8, 16.8, 2.8 |
| `L_crease` | 18.4, 11.0, 5.3 | 19.3, 12.5, 6.9 | 23.5, 4.4, 0.1 |
| `R_back` | 43.6, 24.8, 10.7 | 41.9, 22.9, 9.0 | 48.3, 22.1, 6.5 |
| `R_seat` | 56.1, 36.2, 20.9 | 58.2, 37.6, 21.8 | 46.6, 22.4, 7.8 |
| `R_crease` | 36.3, 20.4, 10.1 | 37.5, 21.1, 11.2 | 33.3, 10.6, 1.0 |

The seats came out brighter and the backs darker, both away from Cycles. Cycles
panoramas at four seat points 1.5 cm over the cushion, with and without the chairs
(`scene.py --pano`, 128 samples; `build/props-vis/pano/`), put 77-82% of an up-facing
seat's chairless light below 30° of elevation, from 25% of the cosine's weight, and 6-8%
above 60°, where `ld.y²` weighs. What a seat keeps (with over without, luminance):

| Point | Bake's open | Bake's `+y` | Cosine | Cube as radiance | Radiance | Cycles |
|---|---|---|---|---|---|---|
| left, mid | 0.78 | 0.90 | 0.81 | 0.69 | 0.18 | 0.19 |
| left, by the back | 0.36 | 0.52 | 0.54 | 0.35 | 0.09 | 0.10 |
| right, mid | 0.77 | 0.90 | 0.80 | 0.71 | 0.25 | 0.27 |
| right, by the back | 0.36 | 0.52 | 0.55 | 0.42 | 0.15 | 0.16 |

Only the light along each direction reproduces Cycles; a weight per face leaves a seat at
0.5-0.9. Splitting off the windows, which carry 60-70% of it from one known place, is that
light along each direction for the part that matters, without tying the bake to the sun.
Reach 0.7 and 0.85 m and smoothing only across near normals changed under 1.2 levels.
