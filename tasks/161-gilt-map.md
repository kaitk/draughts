# 161: The books' gilt on the room's reflection map

Status: in-progress (waiting for the user's look)

Task 155 found the gilt's sharp box costs about 0.8 ms facing the glazed case, and rejected
`--books-gilt wide` because it loses the warm glints. This task puts the gilt on the room's
baked reflection (`refl_seen`), as the stove's cream glaze does since task 156, behind a light
tuner flag, and asks where the glints come from and whether the map keeps them.

## Acceptance criteria

- [x] `--books-gilt map` (light tuner, `render3d::books_gilt_map`): the gilt reads `refl_seen`
  in a books' pipeline without `SHARP_BOX` (`shaders::GILT_MAP`), with the stove's horizon fade
  on the specular occlusion; `sharp` stays the default
- [x] Where the glints come from, measured
- [x] Shots against `sharp`: close-ups of the glazed case and a hall case, the case and room
  views, 300% crops; the glints' peak and size
- [x] 4K frame times, sharp against map
- [ ] Spill bytes: the trace's events didn't come reliably (below)
- [x] ngfx builds (it draws the books with the metals' pipeline, no physical light: unchanged);
  the phone tier untouched
- [x] Round 2: the box's floor off under the physical light; the map's dull gilt found and fixed
- [ ] The user's choice

## What changed

- `ROOM_FRAG` under `GILT_MAP`: the gilt (metal over 0.5) sees `refl_seen(p, rv, ar_env)`, the
  rest of the book `room_wide`, as the sharp box's px 1 gave them. The refl map was already
  bound to the books (the metals' binding 10 under the physical light).
- The stove's horizon fade (`STOVE_PROBE`) also under `GILT_MAP`.
- `render3d_gpu`: `books_physical` with `GILT_MAP` and no `SHARP_BOX`, with and without the sun's
  visibility pass.

## Where the glints come from

Measured, with debug builds (not in the tree) that write the gilt's reflected light alone,
and a panorama of each lookup from the glazed case's gilt (`--env-pano 3` the sharp box, `8`
the map):

- The sharp box's sun (`box_sun`) lights every sun-facing face of the box with
  `1 - room.y` of the full sun (`room.y` is the pattern's 0.85 to 0.9, so 10 to 15%), wherever the
  windows' sun doesn't reach. The room's own surfaces drop that shade floor under the physical
  light (`render3d::shade_fill` 0: the bake holds the bounce). So in the box the hall wall and the
  far end shine warm, while the room draws them dark: from the glazed case's gilt, the far end
  region 0.20 in the box, 0.017 in the map, 0.011 in the box without its sun (linear display
  luminance), and the wall itself as drawn 0.005 to 0.007.
- The gilt's reflected light (mean, linear display luminance over the gilt's pixels), glazed
  close-up: sharp 0.169, the box without its sun 0.084, the box with the shade floor off
  (`sunfill`, the room's own rule) 0.100, the map 0.066. Without the box's windows 0.143.
- The glazed close-up's glints (pixels over level 100, luminance): sharp 635 pixels in 64 glints,
  median 5 pixels, peak (p99.9) 108; the map none, peak 86; the box with the shade floor off none,
  peak 86. So the glazed case's warm glints are the box's shade floor: a light the room doesn't
  have under the physical light.
- The real sun patches are in the map: the floor's patches show in its panorama, and the hall
  case's glints, the sun on the books themselves (the direct lobe), are the same in all three:
  peak 222, 8907 / 8901 / 8822 pixels over 100, 358 / 355 / 363 glints.

No sun term in the map's bake or sun-only lookup is needed for the sun the room has. Keeping
the glazed case's glints would need the shade floor back, which isn't physical.

## Shots

3840 × 2160, `--light physical --season autumn --woods ours`, sharp against map (pixels
differing / over 8 / the largest, in levels):

| View | map | sunfill (box without its shade floor) |
|---|---|---|
| Glazed close-up | 223,714 / 130,860 / 121 | 125,687 / 74,528 / 114 |
| Hall case close-up | 36,316 / 8,351 / 61 | 26,033 / 9,366 / 69 |
| Case | 19,221 / 8,728 / 107 | 12,214 / 4,868 / 100 |
| Room | 186 / 50 / 27 | 96 / 13 / 22 |

## Timing (2026-12-09)

`tools/perf/mac_room_bench.py`, 3840 × 2160, three rounds alternated, the pinned flags, the GPU
otherwise idle (the browsers' GPU helpers at 0% CPU, the device's use 2–3% between runs); the
median of the rounds, ms a frame (each build's rounds in brackets):

| View | sharp | map |
|---|---|---|
| Case | 16.80 (30.05, 16.80, 16.70) | 16.50 (16.40, 16.50, 16.50) |
| Room | 16.40 (16.40, 16.40, 16.40) | 16.40 (16.40, 17.55, 16.40) |
| Corner | 17.40 (17.30, 17.80, 17.40) | 17.30 (17.30, 17.30, 17.30) |

Case −0.3 ms; room and corner within noise. Task 155's 0.8 ms was before task 158's loop, which
took most of it (case 18.40 to 16.85).

## Spills

Not measured for the map's pipeline. The Metal System Trace's spill events came in only one of
eleven traces at 2318 × 1932 (the sharp build, case view: the props' 48, 80, 64 × 17, the metals
176, the books 64, 32, as task 158 left them). The other ten, of the same binary, of copies
under other names, and of builds with the gilt's shader made unique so it compiles afresh, listed
only the props' 48 and 80 for the main pass, with either flag. Why is open.

Page: `build/notes/gilt-map/index.html` in the main checkout.

## Round 2 (2026-12-09)

The user agreed the box's 10% floor should go, but found sunfill's gilt (the box without it)
much nicer than the map's: "The map is dull and similar colour throughout."

### The box's floor removed under the physical light

`box_sun` keeps the shade's floor only where the room keeps one (`room_baked.y`, i.e.
`render3d::shade_fill` over 0): none under the physical light, the non-physical light as before.
Default, not behind a flag. 3840 × 2160, the pinned flags, before against after (pixels differing
/ over 8 / the largest, levels):

| View | Change |
|---|---|
| Glazed close-up (gilt) | 125,687 / 74,528 / 114 (as round 1's sunfill) |
| Hall case close-up | 26,033 / 9,366 / 69 |
| Case | 12,214 / 4,868 / 100 |
| Room | 96 / 13 / 22 (the books) |
| Door handle close-up | 7 / 0 / 1 |
| Curtains' brass close-up (on the map since task 129) | 4 / 0 / 1 |
| Floor in the room view (its map; `--planar 0` the same) | 96 / 13 / 22 (the books) |
| Floor on the box (`--refl off`) | 1,350,746 / 382 / 54 |
| Stove close-up, cream glaze (on the map) | 4 / 0 / 1 |
| Stove close-up, `--stove-glaze old` | 1,070,238 / 197,340 / 108 |
| Stove close-up, `--stove-glaze new` | 1,063,803 / 199,892 / 111 |

The old and new glazes lose some sheen on their shaded front; the door handle and the curtains'
brass don't see the box's sun at all.

### Why the map's gilt was dull

Measured on the glazed close-up's gilt (a mask of the gilt's pixels from two debug outputs, 247,809
pixels), along its two bands across four spines (x 2300–2727, the 300% crop), luminance in
levels per column:

| | upper band, a spine's range | p5–p95 | lower band | p5–p95 |
|---|---|---|---|---|
| sunfill | 13–62 … 15–75 | 17.0–61.3 | 13–61 … 16–70 | 18.1–62.9 |
| map | 14–42 … 16–45 | 23.6–35.8 | 15–37 … 17–38 | 22.9–33.2 |
| map, fixed | 14–68 … 16–79 | 23.7–66.6 | 15–63 … 17–76 | 23.3–65.2 |

The candidates, one at a time (debug builds, not in the tree):

- The map's level: the gilt's alpha (0.144) at 0, a quarter and a half. At 0 the band's p95/p5 was
  the same 4.4×. Not the cause (the level matches GGX: level l holds alpha (l/5)²).
- The range: the map is 16-bit float (`RGBA16F`); nothing clips. Not the cause.
- The stove's horizon fade on spec_ao: off, at most 6 levels in 3,911 pixels, none over 8. Not
  the cause.
- The box projection: the panoramas from the gilt showed it. Toward the window wall the map gave
  one flat brown, the glazed case itself: `glazed_between` (task 143) takes the case as standing
  before the wall, and from a point inside the case the chord starts at once (`enter` 0), so
  `refl_look` took `min(seen, refl_at(p, p))`, the map at the gilt's own place, for every such
  direction. The cause.

The fix, under `GILT_MAP` only: a point inside the case skips it (it looks out through its glass).
The gilt over the whole close-up: mean 36.3 levels sunfill, 32.7 the map, 38.9 fixed; p95 68.5,
55.0, 72.0; pixels over 60: 20,920, 9,214, 26,219. The fixed map is a little less warm (R/B 8.0–8.5
along the bands against sunfill's 11–12): its brightest part is the window's light through the lace,
which the box draws as a plain rectangle.

Fixed map against sunfill (pixels / over 8 / largest): glazed 219,119 / 69,353 / 61; hall
36,824 / 7,370 / 79; case 17,178 / 3,761 / 50; room 147 / 24 / 15.

The same skip for every pipeline also changes the glazed case's shelves' fronts, which then catch
the window wall (glazed close-up 91,373 pixels over 8, up to 43 levels). Not taken: the user's.

### Timing (round 2)

`tools/perf/mac_room_bench.py`, 3840 × 2160, three rounds alternated, the pinned flags, nothing
else rendering; the median, ms a frame:

| View | sharp (before) | sunfill (default now) | map, fixed |
|---|---|---|---|
| Case | 16.70 (29.40, 16.60, 16.70) | 16.70 (16.70, 16.60, 16.70) | 16.40 (16.50, 16.40, 16.40) |
| Room | 16.30 | 16.30 | 16.30 |
| Corner | 17.30 | 17.30 | 17.20 (17.20, 17.25, 17.15) |

The floor's removal costs nothing; the fixed map is 0.3 ms less in the case view.

Page: `build/notes/gilt-map/index.html`, "Round 2".

## Open

- The user's choice: the map (cheaper, as the room is lit), or keep the box's glints.
- The user's choice between the box without its floor (sunfill, default) and the fixed map
  (`--books-gilt map`) for the gilt.
- The inside-the-case skip for the glazed case's shelves too.
