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

## Open

- The user's choice: the map (cheaper, as the room is lit), or keep the box's glints.
- The sharp box's shade floor also lights what the brass, the floor without the mirror and the
  old stove glaze see under the physical light. Not changed here.
