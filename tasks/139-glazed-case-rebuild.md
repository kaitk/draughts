# 139: The glazed bookcase rebuilt to its references

Status: built; the tablet and the baked light left

Task 138's case read as a toy: squat, a box on a box, oak retinted as mahogany. This
rebuilds its model and wood to the close-up (`build/notes/glazed-case/ref/`) and the spec,
keeping 138's glass (`CASE_GLASS`, its pipelines) and its sun and contact shade. The
comparison and the shots: `build/notes/glazed-case-2/` (local).

## Decided (2026-12-04)

- Size: the spec's 2.35 × 1.25 m with a 0.90 m base (the user's choice; library-autumn-02
  shows about 3.0 × 1.55 m, style-01 the spec's size).
- Place: the window corner, as both concepts have it; the corner is free in our room.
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

- The case: 3,218 triangles without books, 177 books; the shell 98,114 triangles with
  books (138: 96,510), 89,972 without (87,998).
- Shelves 92–95% full, spines 38–48 mm behind the glass, none too tall or deep (the test).
- Colour against the close-up's shaded lower door: sRGB 0.246, 0.127, 0.067 against
  0.248, 0.127, 0.064; luminance spread 15–19% of the mean against its 22%.
- Mac, 3840 × 2160, the default light, `mac_room_bench.py --seconds 20`, 138's tuner
  against this one, round 2 (round 1 had an outlier): the old case view 18.5 / 18.4 ms,
  corner 19.2 / 19.0 ms, room 18.9 / 18.7 ms. The case view aimed at the new place, while
  other apps were drawing, three rounds: 31.87 (±1.95) / 26.27 (±7.80) ms. No measurable cost.
- gfx and ngfx (`tools/light_tune_ngfx.goose`) match at the default light.

## Left

- The tablet over USB.
- The baked light (`room_light`) doesn't see the case (from 138).
