# 124: One model of the lace's light

Status: in-progress

The lace curtains pass the sun and the sky through their pattern, and scatter some of it.
The renderer, the probe bake, the CPU tracer and the Cycles scene each model this their own
way (`room_light::lace_lets`, `LIGHT_FN`'s `lace_shadow`, a sheet passing 0.72 in Cycles),
with terms tuned by eye. Task 122 can't judge the lace's terms until all of them share one
model.

## Where it stands (2026-11-27)

All under the tuner's `--light physical` (`--lace-light old` for the picture before);
without it the reference, close, room and lace views stay byte-identical. Results page
`build/notes/lace-shade/index.html`; scratch `build/lace124/` and `build/lace124b/`.

The one description, in `model3d::room_light`, taken by the bake, the shaders, the tracer
and Cycles (`scene.py --lace described`, from `scene.json`'s `lace`):

- The open part from the mask: the thread covers `LACE_DENSITY` 0.8 of the cloth where the
  mask is 1, more at a slant: a place of mask m lets (1 − 0.8 m)^(1/max(|cos|, 0.5))
  straight through; over the pattern `lace_open_share` (`LACE_MASK_VALUES`,
  `LACE_MASK_SHARES`; 41% thread square on, against the old sheet's 28%).
- The thread scatters its albedo (`surfaces::LOOK.lace_thread`) diffusely, `LACE_THROUGH`
  of it on through and the rest back. `LACE_THROUGH` is 0.65, from a measured cream sheer
  (below).
- The bake: the plane lets through the mean over the folds (`lace_open`,
  `make_lace_slopes`; 0.45 for today's sun, the tracer through the mesh 0.40) and throws
  what the thread stops on by its forward share (`lace_throws`).
- The shaders' shadow as one flat sheet (`lace_flat`, in `shell_glass.w` and
  `shell_case.y`).
- The cloth's light per vertex after each bake (`render3d::lace_on_vertices`; the shader's
  `LACE_DESCRIBED` mixes the two sides by the forward share): the window side sees the
  glazing's sky, its niche's faces and the window wall's cells (`window_wall_light`,
  1e741853); the room side the probes half a cell out without the lace's own light on the
  wall (`Gathered.lace`, `probe_light(..., without_lace)`), less what the folds beside it
  hide, which show the wall and their thread's light (`lace_glow`; below the sill from the
  vertex's own window side, f2833d20). The room side is the one facing into the room
  (91aa2bbe).
- Not used under the description: `lace_lets`, `LACE_SCATTER`, `LACE_NET_STOPS`,
  `LACE_PATTERN_SHOWN`, `shell_glass.w`'s 0.45, `LACE_GLOW`, the lobe, `lace_light`'s
  constant, `LACE_SKY_VIEW`'s shape, `--lace-shade-fill`, `--lace-fold-ao`, the screen's
  occlusion on the lace. They stay for the app's own light, and for the floor's mirrors of
  the lace (`refl_lace`, `planar_lace`, `--mirror-cheap`; at most 4 to 5 levels off, left).
- Cost: the bake 203 → 246 ms on the Mac, the mesh 158 → 180 ms, each bake 7,068 lace
  vertices' light and the window mesh written again; per pixel a few multiplies less.

How it got here, by conclusion (the full measurements are in git before this trim, in
4e69496a's file):

- Before the description the thread's own light (the lace seen solid) was 1.86 times off
  Cycles' (error factor over seven regions); with it 1.53, then 1.43 with the window side
  reading the wall's cells (the window side under the sill had been 4.5 to 5.9 times the
  tracer's, from a probe seeing the window's sky), 1.40 with the folds' cavity. The solid
  measure is unreliable on lit folds (the unsorted lace at full coverage).
- "Sharp and blocky" shadows on the lit cloth were the solid scratch build's artefact; in
  the real render the bars' shadows match Cycles'.
- The probes' two changes (2026-11-27, night): the lace reads the window wall's probe row
  without the lace's own light (the sky's part there 1.40–1.87 → 0.43–1.26 of the tracer,
  B/R 0.59–0.63 against 0.52–0.65), and the table's sides take the sun
  (`room_light::table_sides`, task 122; the middle window's probes' first bounce 0.31–0.33
  → 0.66–0.70 of the tracer). At those probes the bake's sun patches by surface are 0.8 to
  1.7 of the tracer's first bounce, but the stove's tiles 0 (the tracer 11.6–16.8 × 10⁻⁴ by
  its window, 17 of about 30).

## `LACE_THROUGH` from a measured sheer (2026-11-27, night)

The user chose published data. Kotey, Wright and Collins (2009a, ASHRAE Transactions; their
Table 2 as reproduced in the 2016 ASHRAE Winter Conference paper OR-16-C056) measured nine
drapery fabrics with a spectrophotometer and integrating sphere, solar-weighted, square on.
Their cream sheer: openness (beam-beam) 0.45, beam-total reflectance 0.19, beam-total
transmittance 0.80. Their yarn model takes the yarn's reflectance as the fabric's over
1 − openness (Joong's thesis, eq. 3.3), so the yarn sends 0.355 on and 0.19 back:
`LACE_THROUGH` 0.65 (0.355 / 0.545). The denser white fabrics in the same table split 0.31
(IIIL) to 0.43 (IL, IIL): a thin open yarn scatters more forward. The sheer is the one like
the lace. All three take it from `room_light` (the shaders' uniform, the bake's
`lace_throws` and `lace_glow`, the tracer), the exporter's `scene.json` too; Cycles rendered
with the earlier scene and only `through` changed (`build/lace124b/cyscene65`,
`c/t65-reference*`).

As seen, the app over Cycles at 0.31 → at 0.65: the lit panel 0.62 → 0.73, the middle panel
0.90 → 1.04, the near panel in shade 0.78 → 0.77 (B/R 0.49 against 0.39, bluer: its room
light sent back is 1 − it), the wainscot under the near window 0.77 → 0.87. The room in
shade moved away: the far wainscot 1.41 → 1.57, the floor 1.62 → 1.75, the paper pier 0.69
→ 0.90, the ceiling 0.78 → 0.83; the meter's EV 4.33 → 4.19.

Each renderer with the forward share at 0 (`c/t0-reference*`, a scratch tuner), the light at
0.31 and 0.65 over that at 0:

| Region | App 0.31 | App 0.65 | Cycles 0.31 | Cycles 0.65 |
|---|---|---|---|---|
| Far wainscot | 1.27 | 1.57 | 1.13 | 1.25 |
| Paper pier | 1.54 | 2.13 | 1.06 | 1.13 |
| Floor in shade | 1.19 | 1.39 | 1.10 | 1.20 |
| Ceiling | 1.10 | 1.21 | 1.04 | 1.08 |
| Lit panel | 11.6 | 14.9 | 1.18 | 1.27 |

So the bake throws several times Cycles' share of the lace's forward light into the room
(the pier gains 1.13 of its no-throw light against Cycles' 0.13), and without it the room's
own light is short (the pier 0.48 of Cycles'): the two errors hide each other. Under task
122's hazy air the same holds (the lace adds ×1.67 to the paper in shade, ×1.33 to the
ceiling; the paper still 0.62 of Cycles').

## Decisions (2026-11-27)

- Cycles renders the lace's real mask (`scene.py --lace described`), not a plain sheet: the
  reference for the lace is Cycles with our pattern and our density rule (`LACE_DENSITY`,
  the slant power), which the app, the tracer and Cycles share, so no comparison tests that
  rule.
- `LACE_THROUGH` from a source, not tuned against Cycles (which takes the same value): the
  measured sheer above.
- Both probe changes went ahead (done above).

## The lace as a source against the tracer and Cycles (2026-11-29)

Under B3's air (7c019ca0). Results page `build/notes/lace-room-light/index.html`; scratch
`build/lace-room/` (below).

- The `abs(dot)` was no double count: `lace_glow` is the cloth's own look, not a source of
  the room's light. It gave the lace's window side (the niche, the wall behind the cloth) the
  forward share (0.65) where the thread sends 0.35 that way.
- "Several times Cycles' share" was the comparison: Cycles' `through` 0 keeps the thread's
  light, all sent back into the niche and on into the room past the lace, so it hid most of
  Cycles' own share. Against Cycles with the thread black (`build/lace-room/cysceneA0`) and
  the tuner's `--lace-source 0`, the lace's share at the reference view (over Cycles' whole
  light, app against Cycles) was already near before this change: the ceiling 0.19 against
  0.22, the floor in shade 0.08 against 0.09, the far wainscot 0.27 against 0.29, the
  tapestry 0.21 against 0.27, the rug 0.07 against 0.06.
- Against the path tracer at the probes (the tracer's thread black for the reference, the
  bake's `--lace-source 0`; the season's air in both), the bake's own errors: the paper
  beside the lace took 2.07 times the tracer's light (its lace part 7.7 times), the wall
  behind the lace 1.66. Three causes: the window side's share (above); each band's sky seen
  from its middle with no niche in the way (the band below the sill saw the glass through
  the wall); a band split as a square of its area near a probe, its edge up to 0.1 m past the
  cloth's toward the pier. And the far wainscot by the window wall 1.25 to 1.77: a line
  along the wall at a slant crosses several folds, the bake took one.
- The change (`room_light::lace_side_cosine`, `lace_cell_sky`, `cell_sides`,
  `lace_passes`): the paper beside the lace 2.07 → 1.13 of the tracer (its lace part 7.7 →
  2.5), behind the lace 1.66 → 1.44, the far wainscot's probes 1.25–1.77 → 1.00–1.38. Facing
  the windows mid-room the lace's direct light 0.75–0.90 → 0.90–1.10 of the tracer's; toward
  the other axes 1.5 to 3 times, the L1 probes' lobe (every source from the windows spreads so).
- The light under the lace at the reference view, the lace's share against Cycles' (the
  thread black for both), the ratio after: the ceiling 1.03, the floor in shade 1.01, the
  far wainscot 1.14, the tapestry 0.94, the floor's sun 0.98, the door 0.94, the rug 1.67;
  the paper 0.47 (the end wall) and 0.65 (the pier), short by its print's reflection (task
  122): Cycles' paper there is 0.59 to 0.77 gloss, 60% of it the lit lace.
- The lit flanks: no fault in the shader. The scratch build with `LACE_THROUGH` 0 turned the
  described lace off (the shader's `lace_shade.w > 0` gate), drawing the old path with broken
  values. At 0.001 the near lit panel is 0.73 of Cycles' (0.72 at 0.65) and gains 1.59 times
  from the forward share against Cycles' 1.60; the far one 1.33 against 1.06.
- The other views against Cycles through the same camera (8 × 6 blocks, app over Cycles,
  geometric mean before → after): reference 0.98 → 0.99, close 1.31 → 1.29, lace 0.71 →
  0.68, room 0.88 → 0.89, stove 1.01 → 1.03, low 1.28 → 1.24, along the window wall 1.25 →
  1.22. What moved most: in the lace view the pier's paper beside the lace 0.96 → 0.59 of
  Cycles' (the lace's surplus had hidden the print's missing reflection, 59–75% of Cycles'
  paper there); low, the window wall's corner 1.97 → 1.51 and 1.46 → 1.05; close, the
  pier's top 2.50 → 2.07.

## The folds' draw order and the arch's slits (2026-11-29)

- Low along the window wall (`--plan-eye 5.0,6.45,1.25 --plan-at 2.5,6.95,0.55 --fov 40`) a
  far fold's triangles painted over a near one's in stair-stepped blocks, in every build and
  the default light too: the lace blends with no depth write, and drew in the mesh's own
  order, row by row. Now drawn back to front (`render3d::lace_order`, `lace_ranges`): each
  panel's two grids hold their columns twice, along the wall each way, built with the mesh;
  each draw takes the columns on either side of the eye's foot on the wall from the way
  that runs toward it, the panels farthest first, the hem's grid before the rest when the
  eye is above it. The cloth is a sheet over the wall with the eye always out in the room,
  so a column hides only columns between it and the foot: no fold interpenetrates another
  in that order. Up to four draws a panel (24 for the three windows), the lace's indices
  twice on the GPU (150 KB more), nothing per frame but a few dozen compares.
- The bright diagonal line over the lace's upper part: the wallpaper over each window's arch
  was cut on 16 chords and the band's outer edge on 12, leaving slits up to 2.8 mm between
  them where the view out showed through the wall (in 7c019ca0's build as bright as in
  73a69032's, so not the bake). The paper now takes the band's own 12 segments, tucked
  `PAPER_UNDER` (1 cm) behind it.
- Checked: the reference, lace, close, room, menu, far-side and both grazing views against
  73a69032; the order-only and the paper-only changes apart (`build/notes/lace-order/`).
  Cost at 3840 × 2160: the table view 14.2 → 14.2 ms, the corner 17.5 → 17.6
  (`mac_room_bench.py`'s clean round).

## Open

- The paper's print reflects the room's box, where the lit lace isn't: Cycles' paper in shade
  is 0.53 to 0.77 gloss. Next: the box's window rectangle as the lace's light and extent.
- The lace in shade 1.24 of Cycles' (the near panel's lower part takes 0.44 of Cycles' light
  from the forward share against Cycles' 0.02): `lace_glow` gives each vertex its band's mean
  light, the band's sun in it, so the folds in shade beside a sunlit patch take it too.
- The stove's share at the lace's probe row (window 0's room side 0.33–0.69 of the tracer):
  waits for the new stove (task 122).
- The window side's cavity share is the room side's phase mirrored, not traced (1.15–1.47
  of the tracer under 0.6 m); the per-vertex light carries the cloth's mean colour, not
  each vertex's.
- A scratch build with `LACE_THROUGH` 0 needs the shader's described lace gated apart from it.

## Handover

1. The lace in shade: each vertex's own sun in `lace_glow` (the bake's ray nearest its
   crossing, as `board_sun`), not its band's.

Tools, all scratch (not in git):

- `build/lace-room/lr`: the tracer with the bake run in it (`lr.goose`, from
  `tools/path_trace.goose` and the checkout's `model3d`; `lr-base` on 7c019ca0's bake):
  `lace [--air] [--back-off] [--at IX IZ IH ...]` the probes' light both ways with the lace's
  light on and off, `lacefront --window K` the light before each band, `src --air --at IX IZ
  IH AXIS ...` each probe's light by source (bake: cells and patches; tracer: what each ray
  meets first). `an.py`, `wsplit.py` read them.
- `shot.sh BIN TAG [flags]` (the reference view's tone probes), `vshot.sh BIN TAG` (seven
  views, `views.txt`), `cy.sh SCENE TAG` and `vcy.sh` (Cycles under B3's air), `inc.py`,
  `lin2.py`, `vcmp.py`, `matcmp.py`; `lock.sh` holds the quiet lock. `cysceneA0/` the scene
  with the thread black, `cyscene0/` with `through` 0.
- Older: `build/lace124b/` (dump builds, `pt/ptl`), `build/lace124/`.

## Acceptance criteria

- [x] One description of the lace (open part from its mask, the thread's transmission and
      scattering) used by the bake, the shaders, the CPU tracer and the Cycles scene
      (2026-11-27, `LACE_THROUGH` from a measured sheer the same night)
- [x] The light under the lace in the tuner within a stated error of the reference
      (2026-11-29: the lace's share 0.94 to 1.14 of Cycles' on the ceiling, the floor, the far
      wainscot and the tapestry at the reference view, 1.67 on the rug; the paper short by its
      print's reflection, not the lace's light)
- [x] The lace's hand-tuned terms kept, fitted or removed, as in task 122
