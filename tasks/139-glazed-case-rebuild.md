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
- Wood: walnut after the close-up, replacing 138's mahogany (`docs/decisions/rendering.md`).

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

## Left

- The tablet over USB.
- The user's pick between today's walnut and the new one (`--glazed-wood`).
- The baked light (`room_light`) doesn't see the case (from 138).
