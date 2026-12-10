# 161: The books' gilt on the room's reflection map

Status: done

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
- [x] The user's choice: the fixed map, the default (2026-12-10)
- [x] Round 3: the inside-the-case fix for every surface it fits, and every reader of the map
  surveyed for the same bug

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

## Round 3 (2026-12-10)

The user approved the fixed map as the gilt's default, and the inside-the-case fix wherever it
makes sense ("I think all will benefit from it").

### What changed

- `render3d::books_gilt_map` on: the gilt sees the map; `--books-gilt sharp` or `wide` turns it off.
- `glazed_between`'s `own_box`, for every pipeline (round 2's skip under `GILT_MAP` alone is gone):
  a box of the case that holds the point is left out where the line leaves through its front,
  soft over the lobe's width at the front's edges (a hard switch drew a step along a shelf's
  front); it stays where the line leaves through a side, the back, or a top or bottom board (the
  case's own wood). The case's other boxes hide the room as before.
- `refl_wall` for a point past the window wall's face (in a niche): the line is in that niche from
  its start, the glass's outline alone bounds the view out, and past the inner glass the line meets
  the glass at once, its view out along the line. Before, the niche was worked out from where the
  line had crossed the face behind the point, with negative lobe widths, and the rest read the map
  at the point itself.

### The survey

A debug build (not in the tree) marked each pixel whose `refl_look` started inside a glazed case's
box, inside a sitting group's box, or past the room's box, at 1920 × 1080 in 15 views (glazed
close-up, case, room, hall close-up, corner, stove, window, sitting group, menu, the case's side, the
case by the window, the case's base low, the gap beside the case, the sofa, along the hall wall).

| Surface | Result |
|---|---|
| Glazed case: shelves' fronts, inner and outer wood, base's doors, cornice, door frames | hit, fixed (`own_box`) |
| Glazed case's gilt | hit, fixed (round 2's skip, now `own_box`) |
| Glazed case's other book surfaces | not hit (the room's wide light, not the map) |
| Window niches: reveals, shutters, casements, the head | hit, fixed (`refl_wall`) |
| The hall door's reveal | hit in lines (828 pixels in the hall close-up); left: nothing past the door's face is modelled, the map at the point (its own reveal) is the nearest stand-in |
| Wainscot and paper beside and behind the glazed case | not hit; behind it they keep its shade |
| Hall cases and their books | not hit (no occluder test for them) |
| Stove (cream glaze) | not hit |
| Floor near the cases | not hit (its taps leave the occluders out) |
| Sitting group (`suite_between`) | not hit (no room surface stands in its boxes: 0 to 24 pixels, edges) |
| Table and chairs | not readers (their own reflection) |

Split of the change at 1920 × 1080, before (the branch at round 2, the sharp gilt) against after
(pixels differing / over 8 / largest, levels), by the survey's masks; "rest" is mostly the gilt:

| View | case | niche | rest |
|---|---|---|---|
| Glazed close-up | 84,428 / 18,718 / 43 | 0 | 56,203 / 16,654 / 60 |
| Case | 65,532 / 663 / 41 | 56,170 / 4,108 / 36 | 54,752 / 11,890 / 30 |
| Room | 13,119 / 361 / 21 | 30,616 / 2,906 / 54 | 11,437 / 2,161 / 45 |
| Hall close-up | 0 | 0 | 10,131 / 1,792 / 54 |
| Corner | 10,697 / 947 / 65 | 20,266 / 840 / 30 | 12,333 / 1,284 / 36 |
| Stove | 14,966 / 117 / 24 | 40,552 / 7,524 / 52 | 21,491 / 5,062 / 38 |
| Window | 36,737 / 6,810 / 74 | 36,558 / 2,271 / 46 | 16,466 / 1,436 / 46 |
| Menu | 10 / 1 / 66 | 94,414 / 14,223 / 77 | 25,610 / 7,744 / 53 |
| Base, low | 472,786 / 36,212 / 86 | 0 | 5,753 / 1,200 / 71 |
| Case by the window | 4,760 / 0 / 5 | 80,498 / 68 / 32 | 236,958 / 74,253 / 51 (the shutter, past the flagged pixels, and the gilt) |
| Sofa | 0 | 5,982 / 226 / 33 | 3,272 / 81 / 33 |
| Along the hall wall | 0 | 0 | 37,783 / 472 / 74 (the hall case's gilt) |

### Shots

3840 × 2160, the pinned flags, before (round 2's branch, the sharp gilt) against after (pixels
differing / over 8 / largest):

| View | Change |
|---|---|
| Glazed close-up | 556,244 / 141,843 / 61 (the gilt 67,082 over 8 up to 61; the rest 75,597 up to 43) |
| Case | 706,241 / 71,634 / 65 |
| Room | 217,493 / 22,700 / 55 |
| Hall close-up | 36,824 / 7,370 / 79 (the gilt alone; the same as round 2's fixed map) |

Against round 2's fixed map (`--books-gilt map`), the glazed close-up's gilt moved in 5,191 pixels
over 8, up to 21 (where the line meets the case's own sides and boards): mean 45.0 to 44.6 levels,
p95 75.3 to 75.1. The sharp gilt before: 42.5, 71.6. No new step along the shelves' fronts: 43
pixels in the close-up's shelf rows gained a column-to-column step over 4 levels, all at geometry
edges. The phone tier (`room_fixed.goose`; case and room views) is byte-identical before and after;
its constants were already stale before this task (`plank`). ngfx has no room's reflection
(`refl_pass` empty) and draws the books with the metals' pipeline: unchanged.

### Timing (round 3)

`tools/perf/mac_room_bench.py`, 3840 × 2160, the pinned flags, room-light at 5222b85d against this
branch merged with it, three rounds alternated, ms a frame (the rounds in brackets):

| View | before | after |
|---|---|---|
| Case | 16.83 (16.70, 16.70, 17.00; a first batch 33.80, 16.80, 16.70) | 17.57 (17.50, 17.40, 17.80; a first batch 28.30, 17.40, 17.50) |
| Corner | 17.43 (17.40, 17.50, 17.40; a first batch 17.50, 17.50, 20.40) | 18.07 (18.00, 18.10, 18.10; a first batch 18.40, 18.00, 28.55) |
| Room (first batch only) | 16.60, 19.90, 22.80 | 17.10, 17.20, 17.30 |

### Follow-up

The change costs about 0.6–0.7 ms in the case and corner views, steady to ±0.2 ms. The GPU wasn't
quiet (WindowServer, Chrome). The cost likely sits in the shared walls and paint code, not the gilt
map (round 2: the map 0.3 ms less than the box). Left for the room's later remeasure.

## Open

- The room's reflection on ngfx (task 131's step 5) would bring these fixes there.
