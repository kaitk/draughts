# 122: The room's light rebuilt from physical inputs

Status: in-progress

Task 120's references (a CPU path tracer and a Blender Cycles render, which agree within
0.8 to 1.6) showed the library's shade 2 to 5 times too bright against its lit faces and
the contrast between faces far too small. The causes were the 10× gain on the sun's light
thrown off surfaces with its caps and grey balance, fill terms added to every face whatever
its direction, the probes' L1 lobe spreading the floor's patches, no furniture in the
probes' view, and no floor in the props' bake.

The user's ask (2026-11-26): build the light as a path tracer computes it, ground every
approximation against the path-traced reference, and remove the terms and legacy options
the reference shows aren't needed. Each approximation kept has its measured error against
the reference. Looks tuned under the old light may need retuning, not hacks of their own.
The order (2026-11-27): the concepts set the look, Cycles is made to match them by its
inputs, then the app is made to match Cycles.

The references: Cycles for pictures (`tools/blender_export.goose`, `tools/blender/`), the
CPU tracer (`tools/path_trace.goose`, autumn's air by default) for points and probes. The
terms to judge are listed in `build/review120/report.md`. How the light works now is in
`docs/architecture/rendering.md` ("The physical light"), each step's reason in
`docs/decisions/rendering.md`; the measurements of each step are in this file's history
(4a2fbbd5's file has them all).

## Baseline (2026-11-26)

The tuner before this task, `build/perf/light_tune-before122` (from 7bf87a8b), timed with
`tools/perf/mac_room_bench.py --full --views down,corner,room,menu,table`, two rounds; ms a
frame, the spread between rounds in brackets.

| View | 3840 × 2160 | 5120 × 2880 |
|---|---|---|
| Down | 10.9 (±0.0) | 31.3 (±0.3) |
| Corner | 13.8 (±0.0) | 37.2 (±0.2) |
| Room | 13.1 (±0.0) | 35.5 (±0.1) |
| Menu | 12.7 (±0.0) | 35.0 (±0.7) |
| Table | 12.4 (±0.0) | 33.6 (±2.1) |

## Where it stands (2026-11-29)

Everything is behind the light tuner's `--light physical`; without it the tuner's views and
the app stay byte-identical (checked at each step). Try it with
`build/stable/run-tuner.sh --light physical --season autumn --woods ours`.

Done, each in a line (the decisions file has the numbers):

- The bake at gain 1, no caps; the panes' real transmission; the sun and sky through the
  casements' members with their depth; the rug, the exact near gather, the niches' cells,
  probe volumes in the box windows; L1 probes for the room, L2 for the props.
- The direction-blind fills removed; one sun on every surface, its colour by its height;
  clear coats on the oak and the floor's wax; the paper's print a metal over a matt ground.
- One camera: AgX at a metered exposure, a grade per season (autumn's the light one),
  local adaptation from 4 stops over grey with the glow picked before it.
- Autumn's air (haze 25, air 2, ozone 3): the sun 0.29 of the clear sun, R/G 2.06; VIEW
  0.2411, SKY 2.081, the aureole fitted to Cycles' panorama; the meter's EV 3.42. The
  sun's disc: the user keeps the glow as it is, the disc hidden in its aureole looked at
  straight on (2026-11-29).
- In the bake: the lace as a source on both sides (task 124), the table's top, the chairs'
  seats and legs as occluders, the casements' members as cells, each probe by a wall
  holding its face's own light; a wall reads its own probe layer.
- Bake time on the Mac 498 ms (the members' tables 90 ms of it, once a run); the
  adaptation about 0.9 ms a frame at 3840 × 2160.

The app over Cycles in linear light at the reference view (no tree, autumn's air): the
floor's sun 0.94, the floor in shade 1.03 (before the members' cells, which brightened the
shade 2 to 4%), the paper in shade 0.69, the ceiling 0.83, the wainscot 1.10, the door in
shade 0.78, the tapestry 1.07, the lit lace 0.67, the rug's blocks 1.22 and 1.46. The bake inside the tracer (560 probes × 4 axes, bake over tracer):
toward the windows 1.01, down 0.93, up 0.90, away from the window wall 0.77.

## Open

- The walls' own light facing away from the window wall is about 0.8 of the tracer's (the
  ceiling's and the hall wall's cells). A second bounce (`--bounces 2`, about 20 ms) took
  away 0.79 → 0.84, up 0.90 → 0.99, down 0.94 → 0.98, toward the windows 1.01 → 1.07: a
  quarter of the gap, not made the default. The rest not found.
- The chairs' seat sides (2026-11-29, `build/notes/chair-sides/`, views `--plan-eye
  3.85,4.65,0.95 --plan-at 3.55,5.55,0.42 --fov 34` and `5.25,4.6,1.15` → `5.25,6.0,0.4`
  `--fov 40`): the dark red band under the roll and the front corner's blot were the props'
  L2 probes ringing below zero, fixed (`narrow_ringing`): the roll 0.85 → 0.99 and 0.52 → 0.88
  of Cycles, the sides 0.97 → 1.32 and 0.57 → 0.71, the top 0.96 → 1.00 and 1.00 → 1.01. Left:
  the near chair's faces toward the room and the table too light and too blue (side B/R 0.14
  against Cycles' 0.09; the apron 2.2 times, the back's front pad 1.7 times, its G and B 2 to
  3 times, R 1.1 to 1.7), the far chair's side 0.71; a longer reach for the props' own
  occlusion (1 m) darkened all of it alike and left the colour.
  Against the tracer at the near chair's faces (`build/notes/chair-sides/`, second section):
  the side 0.96, the rail 0.97, the front pad 1.70 of its light, B/R 1.6 to 2.4 times its.
  In free air, facing away from the windows, the narrowed L2 is 0.89 of the tracer at the
  median (×1.46 error, ×8.1 before) but 1.58 times as blue: the windows' sky spread by three
  bands. The pad faces the table, which hides the windows; the open part dims every direction alike.
  The user's call (2026-11-29): `narrow_ringing` stays as it is for now. Open, two fixes:
  - The blue on prop faces turned from the windows (B/R ×1.58 in free air): the windows' sky
    out of the props' L2 and added per pixel, each window's glass an area light past the
    props' occlusion (a few ALU and three rectangles a pixel in `TABLE_FRAG`, which reads 18
    texels already; a decision change). Cheaper and partial: the narrowing driven by green
    alone, B/R ×1.33 but those faces' light 0.77 of the tracer (×1.67 error).
  - The front pad by the table 1.7 times the tracer's: occlusion by direction (a cone from
    the props' bake, a direction and an angle a vertex, 4 more floats) in place of one open
    part. Later.
- The chairs' wood 0.56 to 0.70 of Cycles' light (up 0.31), the tracer against Cycles by
  task 120's measure, below its 0.8 to 1.6 in the props' shade; the table's top away from
  the window 0.57, its base 0.64 to 0.86.
- The lace near white and opaque at a slant: the room view's block (0,0) at 2.92 of Cycles',
  the right window's upper lights and lace seen from the far corner (task 124).
- The stove waits for the new stove: its sunlit tiles throw nothing in the bake (the
  tracer's 11.6 to 16.8 × 10⁻⁴ at the lace's probe row). With it: its outline from
  `stove.goose`, probes inside solids walled, prop faces settled. A trial moving the cells
  behind it onto its faces (`build/members/stove-trial.diff`) is parked until then.
- The paper's print reflection at the room and low views 0.78 and 0.73 of Cycles' glossy
  (the rest 0.83 to 0.97).
- The far wainscot's oak about 0.088 against Cycles' 0.075 (1.17 times): the export's stain.
- The wainscot's panel edges under the windows: the brightest 1% 5.7 times Cycles' (view
  `--plan-eye 4.5,6.1,1.0 --plan-at 4.5,7.4,0.35 --fov 70`; Cycles'
  `build/indirect/c/wainscot.exr`), measured before the bake's later changes.
- The board's colours, measured before the season's air: the sunlit maple 226 175 122
  against the old light's 244 158 88, maple over walnut 2.37 against 3.20.
- The niche's lining 0.75 of Cycles' light in shade, 1.25 lit, bluer (B/G 0.54 against
  0.39); the bake there follows the tracer, so the difference is the tracer's against
  Cycles' in the niche.
- The lace in shade's per-vertex sun (task 124).
- The other seasons' air and grade: only autumn has them.
- The phone tier: the props' light a colour a vertex (`PROPS_VERTEX`), designed only.
- Smaller: the bake's `PAPER_ALBEDO` the old mean; the engraved wallpaper mask, the user's
  call; the sunlit table top paler than Cycles' (AgX's shoulder).
- The blind review's regressions (2026-11-29), open for another session:
- The grazing view under a window runs bright, 1.29 times overall: shutter paint 1.75, stone sill 1.66, chairs 1.86 to 2.00, niche plaster 5.7.
  Measured again on e13e850b (2026-11-29, `build/notes/grazing-window/`): 1.39 overall, the
  sill 1.79, the shutters 1.75, the reveal behind the leaves 5.6 of Cycles; the tracer agrees
  with Cycles there (0.68 to 0.92). The niche's lining reads the L1 probes 0.15 m out in the
  open niche, two to four times the light the shaded surface gets (the reveal 0.020 against 0.59,
  the sill 0.22 against 0.89, the leaf's front 0.14 against 0.67); no settle or `on_layer` in the
  niches. Fix waiting on a call: the lining lit from `niche_lining` with the leaves' cover, or
  faces settled in the niches. The chairs there (1.9 of the tracer) are the props' probes.
- The ceiling by the windows overshoots: the menu view's top strip 3.23 times, the niche arch in the lace view 1.94. Its window patches and block edges were the walls' reflection of the window wall (task 131, fixed 2026-11-29: looking up at it from the room 1.05 → 0.98 of Cycles', its diffuse alone 0.93); the menu view's strip not measured again.
- The paper and oak under the window in the menu view dark (0.65, 0.80); the paper bluer than Cycles' in the window-wall view (B/R 0.25 against 0.09).
- The tie-back cord 3.03 times and grey-taupe instead of warm brown.
- The table's top from afar 3.07 times.
- Pale rings round the tree crowns against the sky (glow plus local adaptation); a hard bright point on the middle window's transom in the menu view.
- The view out: trees 0.55 to 0.6 of Cycles', the lawn below the horizon 1.1 to 1.4.
- Speckles down one lace fold.


## Handover

1. The blind review's regressions (Open), the grazing view under a window first.
2. The chairs' wood and the walls facing away from the window wall, against the tracer.
3. The paper's print at the room and low views, then the wainscot's panel edges.
4. The board's colours under the light grade, measured again before any change.
5. The other seasons' air and grade: ask the user for the order and references.
6. Once the look is settled: the user's pick against the old light, the old options
   removed, the phone tier, the timings against the baseline.

## Acceptance criteria

- [x] The CPU tracer in `tools/` (the room's triangles from `model3d`, physical inputs, a
      points mode and a picture mode), its numbers agreeing with Cycles' as in task 120
      (2026-11-26, `tools/path_trace.goose`)
- [x] Under `--light physical`, the bounce's gain, caps and grey balance gone; exposure and
      white balance set as a camera (2026-11-26; autumn's air and light grade 2026-11-27,
      the air 2026-11-29)
- [x] The direction-blind fills gone, or each kept with its measured need (2026-11-27; the
      bounce onto the pieces' sides kept, the probes don't hold it)
- [ ] The probes' light toward the room side and down within a stated error of the
      reference (2026-11-29: toward the windows 1.01, down 0.93, up 0.90, away from the
      window wall 0.77 of the tracer)
- [ ] Task 120's per-pixel light the default on desktops, the chairs' hand-made occlusion
      removed (both under `--light physical` since 2026-11-26); the sliders for the chairs'
      cloth and wood only if still needed
- [ ] Each term the review listed kept, fitted or removed, with the reference's numbers
- [ ] Shots of the tuner's views against Cycles' on a results page in `build/notes/`, the
      user's pick before the old light's options are removed
- [ ] The low-end Android tier (a colour per vertex, task 120) designed as a define, tuned
      after the desktop look is settled; times with `tools/perf/mac_room_bench.py`
- [ ] The wainscot's panel edges under the windows within a stated factor of Cycles' (5.7
      times on the brightest 1% on 2026-11-27)
- [ ] The board's colours in the board view as rich as the old light's (the sunlit maple
      226 175 122 against 244 158 88, maple over walnut 2.37 against 3.20 on 2026-11-27)
- [ ] The decision in `docs/decisions/rendering.md`, `docs/architecture/rendering.md`
      updated in the same commit (each step so far recorded; the whole when the old light
      goes)
