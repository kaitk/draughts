# 156: The stove's pilasters and a c. 1890 glaze

Status: done

The stove's glaze read mirror-like: under the physical light it saw the room through the
analytic sharp box, so the windows stamped sharp rectangles on the tiles, even in shade. Its
side pilasters' 24 reeded strips shimmered at grazing angles, and their plain two-step blocks
looked boxy. Two options for the user, each behind a light tuner flag; approved and made the defaults
on 2026-12-09. Review page: `build/notes/stove-pilasters-glaze/` (main checkout).

## Acceptance criteria

- [x] `--stove-glaze cream`: a warm cream-white tin glaze, rougher, gently undulating, crazed,
  under `--light physical` seeing the room's baked reflection (`refl_seen`), completing task
  131 step 4 for the stove
- [x] `--stove-pilaster new`: framed panel pilasters with moulded bases and capitals
- [x] Shots, flicker, spills and frame times before and after on the review page
- [x] The user's choice of glaze and pilaster (2026-12-09: both); the defaults switched, the
  old code kept behind `--stove-glaze old` and `--stove-pilaster old`

## What changed

- The cream glaze (`room_shell::stove_glaze_cream`, the stove uniform's x 2): sRGB 0.855,
  0.835, 0.770 (linear R/G 1.06, B/G 0.83; the old white 0.92, 0.77), the bake's albedo
  0.61, 0.58, 0.48. Roughness 0.12 on the tiles and 0.16 on the relief (0.08 both before).
  The old 10 mm roll, the celadon's cushion and crazing kept, the pooled glaze a warm grey.
  Each tile's glaze swells and thins: two value noises 7 cm across as its slopes, up to
  1.1°, faded out where a swell is under a few pixels and added to the lobe's spread there.
- Under the physical light the cream glaze has its own pipeline (`shaders::STOVE_PROBE`,
  `render3d::stove_probe`): no `SHARP_BOX` or `BOX_MAP`, the reflection map at binding 8,
  `refl_seen(p, rv, ar_env)`. Where the turned normal sends the reflection under its own
  face, a horizon fade on the specular occlusion.
- The panel pilasters (`stove_panel_pilaster`): a shaft 17 cm wide, 16 mm proud, arrises
  rounded 6 mm; an 18 mm frame round a panel sunk 8 mm by an ovolo and a chamfer, a band of
  vertex occlusion inside the step; an attic base on the waist (plinth, torus, fillet,
  cavetto) and a capital up to the cornice (bead, ovolo, abacus with a rounded arris).
  About 30 broad faces a pilaster for the reeds' 24 strips and 4 boxes.
- With either option the mesh's own normals' spread over the pixel widens the glaze's lobe,
  as the paint's does.

## Spills

One Metal System Trace of the corner view at 2318 × 1932. The main pass's encoder lists six
events, 448, 256, 80, 512, 272, 32 B before. The stove's event (272 B) is not the pipeline
the physical light draws: with the non-physical stove pipeline (`h.stove`) made a flat colour
it goes, with the old glaze and the cream alike, and with the physical one flat
(`STOVE_PROBE` returning at once) it stays. The compiler reports spills when a pipeline is
made, drawn or not; the non-physical stove's pipeline is made beside the physical one. So
the physical stove spills 0 B, before and after, with the sharp box or the probe: task 155's
"about 304 B" was the unused pipeline. With the cream code in the shared glaze it is 288 B
(the non-physical light and ngfx draw it).

## Numbers

Flicker (`flicker.py`, the mean change of luminance in levels between frames, the eye stepped
about a quarter pixel 8 times, 1600 × 1000): the side pilaster from the room's far end 0.17
before, 0.09 with the new pilaster, 0.07 with both; up close (an oblique 2.3 m off) 0.07,
0.06, 0.07, the reeds there several pixels wide. The sunlit side and the front unchanged.

Frame ms, `mac_room_bench.py`, headless 3840 × 2160, two rounds alternated, before against
both options (2026-12-09, the GPU shared with another session's renders between batches):
corner 17.90 → 17.85 (round 2; round 1's 32.3 a cold start), room 16.85 → 16.95, stove
17.95 → 17.90, crown 16.05 → 15.50, craze 12.85 → 14.43. The craze view's +1.6 ms is the
crazing, which the old white glaze lacks, and the swell's two noises, with the tiles filling
the screen at 0.45 m; nothing from 1.5 m off.

## Open, to judge in the tuner later

From `build/notes/stove-pilasters-glaze/blind-review.md`. The user hasn't accepted these as
they stand and will look at them in the tuner first. Things to check:

- The gloss is more matte than the concepts.
- The cream turns red-brown in deep shade.
- The pilaster fades at room distance.
- The capital is a boxy slab that runs into the frieze.
- The base has stair-step edges, and the plinth's left end stops abruptly.
- The crazing cells are too large and soft, with jagged bright pieces.
- There is a stray bright speck on the shaded tiles.
