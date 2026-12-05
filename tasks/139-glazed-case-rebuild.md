# 139: The glazed bookcase rebuilt to its references

Status: built; the tablet and the baked light left

Task 138's case read as a toy: squat, a box on a box, oak retinted as mahogany. This
rebuilds its model and wood to the close-up (`build/notes/glazed-case/ref/`) and the spec,
keeping 138's glass (`CASE_GLASS`, its pipelines) and its sun and contact shade. The
comparison and the shots: `build/notes/glazed-case-2/` (local).

## Decided (2026-12-04)

- Size: 2.50 × 1.50 m with a 0.90 m base (the user's pick of five variants,
  `build/notes/glazed-case-3/`, replacing the spec's 2.35 × 1.25 m). The cornice and the
  frieze scale with the height; the rest goes to the glazed doors and the shelves.
- Place: near the window corner, as both concepts have it: its middle 5.83 m from the hall
  wall, 0.33 m clear of the window wall's cap, 1.99 m clear of the door's architrave
  (first 6.27 m, tight against the cap).
- Style-01's case measured again: 1.0–1.15 m wide and 2.1 m high. It reads wider because
  its lower third is hidden and it stands as far from the camera as the door.
- Wood: walnut after the close-up, replacing 138's mahogany (`docs/decisions/rendering.md`);
  French-polished mahogany from 2026-12-05 (below).

## Built

- `src/model3d/glazed_case.goose` rewritten: bracket-foot plinth, raised-panel doors,
  cock-beaded drawers with bails, stepped ledge, fluted pilasters, frieze and cornice, one
  pane a door behind a bead, the meeting astragal, escutcheons, key and hinges; no middle
  upright. `glazed_builder` and `glazed_shelves` are shared with the test.
- `walnut` in `ROOM_FRAG` for the case's two bands; `WALNUT` in the mirror pass.
- `glazed_shade`: four boxes and the pane's window, its numbers named and checked against
  `room_shell::glazed_shade_numbers` by `test/model3d/glazed.goose`.
- `books::fill(sh, uses, dense)`: denser rows of matching sets for the case.
- The corners' map's caps raised to 131,072 triangles and 65,536 charts.
- `tools/perf/mac_room_bench.py`'s `case` view aimed at the case's new place.

## Measured

- The case: 3,218 triangles without books, 216 books (177 at 2.35 × 1.25 m); the shell
  98,696 triangles with books (98,114 at the first size; 138: 96,510), 89,972 without
  (87,998).
- Shelves 92–95% full, spines 38–48 mm behind the glass, none too tall or deep (the test).
- Colour against the close-up's shaded lower door: sRGB 0.246, 0.127, 0.067 against
  0.248, 0.127, 0.064; luminance spread 15–19% of the mean against its 22%.
- Mac, 3840 × 2160, the default light, `mac_room_bench.py --seconds 20`, 138's tuner
  against this one, round 2 (round 1 had an outlier): the old case view 18.5 / 18.4 ms,
  corner 19.2 / 19.0 ms, room 18.9 / 18.7 ms. The case view aimed at the new place, while
  other apps were drawing, three rounds: 31.87 (±1.95) / 26.27 (±7.80) ms. No measurable cost.
- gfx and ngfx (`tools/light_tune_ngfx.goose`) match at the default light.

## The walnut's shimmer and blur, and a new walnut (2026-12-04)

The user saw the upper case's flutes and arrises shimmer in bright dashes under the physical
light, and the doors blurry at distances where the wainscot and the table stay sharp
(`build/notes/glazed-walnut/`, local; `docs/decisions/rendering.md`).

- The shimmer: sub-pixel facets each reflecting the windows on their own. The coat now
  reflects along `walnut_normal` (faded toward the case's face by up to 70% where the
  normal turns a quarter radian a pixel or more) with its lobe widened by the spread; both
  walnuts. The pilaster at the front view, eight quarter-pixel steps of the eye: the worst
  change between frames (99th percentile) 9.1 levels before, 4.9 after, 6.3 supersampled
  3×.
- The blur: `walnut` faded its rings by the field's span against a ring's radial width,
  ignoring the cut's stretch of them: a lower door's field kept 1.5% detail against 5.6%
  supersampled. `walnut_new` filters each term by its own span (`fwidth`): 6.5% against
  7.3%.
- The new walnut (`walnut_new`) is the default; `--glazed-wood today` (the tuner's switch
  under Bookcases and books, printed by P) shows the first for the user to choose. Its mean
  is today's within 2%.
- Speed (`mac_room_bench.py`, 3840 × 2160, the physical light, three rounds A B A B, bf8dfb81 /
  this): the case view 28.30 / 26.70 ms with the new walnut, 26.90 / 27.53 ms with today's;
  the corner 26.23 / 27.60 ms. Rounds spread 1 to 3 ms either way: no measurable cost.

## Wood prototypes (2026-12-05)

The user: the new walnut is much more visible but not yet believable or rich, short of the
games table's top. A study, not a decision (`build/notes/glazed-wood-protos/`, local): what
makes the table read, how such a case was made and finished c. 1870–1910, and five
prototypes behind `--glazed-wood p1..p5` (`walnut_proto` in `ROOM_FRAG`): p1 the table's
way (large warped figure, a full-range stain ramp, blotched polish, pores as grooves), p2
the veneers as laid (crotch fields, burl drawers and frieze in cross-banding with a
string, a quartered frame), p3 new aged, p4 French-polished mahogany, p5 p2 on p1 aged.
The lower door's patch in the close-up's view, the luminance's spread over its mean: the
close-up 0.50, the table's top 0.50, today 0.17, new 0.27, p1 0.31, p2 0.30, p3 0.34, p4
0.34, p5 0.41. The default's shots are unchanged. Speed (`mac_room_bench.py`, the case view,
3840 × 2160, two rounds): new 28.55 ms, p1 28.30, p2 28.40, p3 28.30, p4 29.45, p5 30.10
(+1.5 ms, the rest within the rounds' spread). The recommendation: p5's layout and age, baked
into an atlas of the case's leaves as the table's map is, not per pixel.

## French-polished mahogany (2026-12-05)

The user picked p4 and asked for it finished as the case's wood
(`build/notes/glazed-mahogany/`, local; `docs/decisions/rendering.md`). It is the default
(`--glazed-wood mahogany`); `new` and `today` stay. p1 to p5 left the code, their shots on
the prototypes' page.

- Layout: crotch mahogany book-matched on the doors' fields and the drawers' fronts (the
  drawers now on `veneer_map` too, the leaves 32 world units apart); the rings round them
  moved to the frame band, so only the leaves are figured; quartered ribbon stripe on the
  frame, each moulding's grain along its member, turning at the mitres.
- An atlas baked at startup (`render3d::bake_case`, `BAKE_CASE`): half a leaf mirrored
  about its seam and a repeating ribbon tile with its own gutters, 1024 × 1280 at 0.5 mm,
  albedo and roughness and a normal map with the fibres' lean, read with `textureGrad`.
  Filled pores, the polish's 0.03 mm undulations, chatoyance from the lean, restrained age
  (`mahogany_age`). Coat 1.0 at roughness 0.08, the room looked up as sharp as the coat,
  widened by the mouldings' normals' spread.
- Cost: 13,981,000 bytes with mips (3.5 MB at a phone's half side); baked in 6 to 8 ms,
  0.19 s the first time a machine compiles its pipeline.
- The close-up's view's lower door, the luminance's spread over its mean: 0.495, against
  the close-up's 0.501 and the table's top's 0.495 (new walnut 0.27, p4 0.34). Its mean
  sRGB 0.391, 0.193, 0.098.
- Shimmer, the front view, eight quarter-pixel steps, the pilaster's 99th percentile change
  between frames: 3.1 levels (new walnut 3.6; 6.9 before the room's lookup was widened).
- Speed (`mac_room_bench.py`, 3840 × 2160, the physical light, two rounds, bf8dfb81 /
  glazed-walnut 750a2493 / this): the case view 31.55 (±2.75) / 26.15 (±1.65) / 25.12
  (±1.18) ms, the corner 28.30 / 28.35 / 28.15 ms. No cost.
- gfx and ngfx draw it alike (they differ in the room's light as much as with the walnut);
  the phone's tier draws it on both. `scripts/test.sh ui` with NGFX passes.

## Left

- The tablet over USB.
- The user's look at the mahogany (`build/lt-mahogany`).
- The baked light (`room_light`) doesn't see the case (from 138).
