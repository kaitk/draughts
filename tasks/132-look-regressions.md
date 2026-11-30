# 132: The scene's remaining look regressions

Status: todo

The blind review of 2026-11-29 (`build/notes/blind-review/index.html`) found the regressions
below in the physical light (task 122) and the reflected world (task 131). This file holds
them all, moved from those tasks, with the numbers, camera arguments, causes and fixes
already written there. Ratios are the app over Cycles in linear light unless a line says the
tracer.

## Waiting on the user's decision

Both touch `room.goose`, so one after the other.

1. Brass from afar overshoots 2.4 times in the corner and room views (the door lever glints
   gold, Cycles' dim brown); the window hardware 2.6 times in the grazing view under a window.
   Measured again with e13e850b (2026-11-29, the review's cameras and masks): 2.37 and 2.40,
   unchanged. With the brass's environment off it is 0, so all of it is the map. Most of it is
   the stove's warming-niche door (2.3 to 5.8 by tile; the curtain rods 1.0 to 2.6, the far
   door's lever 0.7). Its reflection runs along the hall wall 9° down. Cycles meets the
   bookcase's end and plinth beside the stove, in shade; the box-projected map meets the sunlit
   floor past it (panoramas from the door). Scaling the map by the probes' light at the brass
   over at the map's middle: 2.40 → 2.19 only.
   - Proposed: the distance-corrected lookup for metals. The bake stores each texel's distance
     in the map's alpha, and the metals' lookup steps against it in two or three steps.
   - It changes a recorded decision in `docs/decisions/rendering.md` (the lookup is corrected
     to the room's box).
   - Page `build/notes/brass-far/index.html`.
2. The grazing view under a window runs bright, 1.29 times overall at first (shutter paint
   1.75, stone sill 1.66, chairs 1.86 to 2.00, niche plaster 5.7). Measured again on e13e850b
   (2026-11-29): 1.39 overall, the sill 1.79, the shutters 1.75, the reveal behind the leaves
   5.6 of Cycles; the tracer agrees with Cycles there (0.68 to 0.92). The niche's lining reads
   the L1 probes 0.15 m out in the open niche, two to four times the light the shaded surface
   gets (the reveal 0.020 against 0.59, the sill 0.22 against 0.89, the leaf's front 0.14
   against 0.67); no settle or `on_layer` in the niches. The chairs there (1.9 of the tracer)
   are the props' probes.
   - Recommended: light the niche lining from the analytic `niche_lining` in `ROOM_FRAG`, with
     the folded leaves' cover added.
   - Alternative: settle the faces inside the niches.
   - Either changes how the niches are lit.
   - Probably also fixes the menu view's ceiling strip (3.33 times, too blue, B/R 0.22 against
     0.11; 3.23 times before) and the niche arch in the lace view (1.94 times), the same cause.
     The ceiling's window patches and block edges were fixed in task 131 (looking up at it from
     the room 1.05 → 0.98 of Cycles', its diffuse alone 0.93).
   - Page `build/notes/grazing-window/index.html`.

## The rest of the review's list

The user picks the order.

3. The paper and oak under the window: the grazing view 0.69 and 1.54 of Cycles; the menu view
   0.65 and 0.80; in the window-wall view the paper bluer than Cycles' (B/R 0.25 against 0.09).
   The niche fix (2) may move them.
4. The print's reflection of the room, about 0.4 of Cycles' away from the windows (0.37 to
   0.46), where Cycles' print sees the lit room near the wall (Glossy Indirect) brighter than
   the map does. The paper in the corner and room views 0.67; the paper's print reflection at
   the room and low views 0.78 and 0.73 of Cycles' glossy (the rest 0.83 to 0.97). The lace
   view's pier went darker with e13e850b: 0.80 → 0.64 and 1.05 → 0.85 (the room 0.79 → 0.70 at
   its worst). The brass's `refl_seen` takes the same footprint shares, not measured against
   `build/notes/brass/` again. Page `build/notes/wallpaper-gold/index.html`.
5. The tie-back cord: 3.03 times and grey-taupe instead of warm brown.
6. The table's top from afar: 3.07 times.
7. Pale rings round the tree crowns against the sky (the glow plus local adaptation).
8. A hard bright point on the middle window's transom in the menu view.

## Parked

Parked by the user's call (2026-11-29).

- The blue on prop faces turned from the windows (`narrow_ringing` stays as it is). The
  chairs' seat sides (`build/notes/chair-sides/`, views `--plan-eye 3.85,4.65,0.95 --plan-at
  3.55,5.55,0.42 --fov 34` and `5.25,4.6,1.15` → `5.25,6.0,0.4` `--fov 40`): the dark red
  band under the roll and the front corner's blot were the props' L2 probes ringing below
  zero, fixed by `narrow_ringing`: the roll 0.85 → 0.99 and 0.52 → 0.88 of Cycles, the sides
  0.97 → 1.32 and 0.57 → 0.71, the top 0.96 → 1.00 and 1.00 → 1.01. Left: the near chair's
  faces toward the room and the table too light and too blue (side B/R 0.14 against Cycles'
  0.09; the apron 2.2 times, the back's front pad 1.7 times, its G and B 2 to 3 times, R 1.1
  to 1.7), the far chair's side 0.71; a longer reach for the props' own occlusion (1 m)
  darkened all of it alike and left the colour. Against the tracer at the near chair's faces:
  the side 0.96, the rail 0.97, the front pad 1.70 of its light, B/R 1.6 to 2.4 times its. In
  free air, facing away from the windows, the narrowed L2 is 0.89 of the tracer at the median
  (×1.46 error, ×8.1 before) but 1.58 times as blue: the windows' sky spread by three bands.
  Page `build/notes/chair-sides/`, second section. Two options:
  - The windows' sky out of the props' L2 and added per pixel, each window's glass an area
    light past the props' occlusion (a few ALU and three rectangles a pixel in `TABLE_FRAG`,
    which reads 18 texels already; a decision change).
  - Cheaper and partial: the narrowing driven by green alone, B/R ×1.33 against ×1.58, but
    those faces' light 0.77 of the tracer (×1.67 error).
- The near chair's back pad by the table (1.7 times the tracer's): occlusion by direction (a
  cone from the props' bake, a direction and an angle a vertex, 4 more floats) in place of one
  open part, which dims every direction alike while the table hides the windows.

## Acceptance criteria

- [ ] Brass from afar and the window hardware within a stated factor of Cycles' (2.4 and 2.6
      times now), the decision recorded in `docs/decisions/rendering.md`
- [ ] The grazing view under a window within a stated factor of Cycles' (1.39 overall, the
      niche plaster 5.6 times now), the menu view's ceiling strip measured again
- [ ] Items 3 to 8 each measured again, then fixed, or kept with their measured error
- [ ] `docs/architecture/rendering.md` updated with each change that alters how the scene
      is lit, in the same commit
