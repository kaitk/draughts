# 148: The sitting group's contact AO and reflection blockers, and Cycles' materials brought up to the app

Status: done (on the suite-occlusion branch, 2026-12-08)

Follow-up to task 143, which gave the glazed bookcase `corner_map` boxes and a reflection
blocker (`glazed_between`, commit 81765f19) and put the sitting group in the bake's blocker
list, but left the suite out of `corner_map` and out of `ROOM_FRAG`'s reflection test. Cycles,
meanwhile, renders the wainscoting, floor, wallpaper and bookcases flat by default.

## Steps

1. **Contact AO.** Add the sitting group's boxes (settee, two armchairs, sofa table, from
   `src/model3d/sitting_group.goose`, placed as `room_light.goose`'s `add_suite()` places
   them, only when the suite is there) to `src/model3d/corner_map.goose`, so the wainscot
   behind the settee and beside `ARM_R` and the parquet under the suite are grounded as in
   Cycles. Baked once at startup: the bake's time stays near today's (~420 ms); no
   over-darkening or seams on the panels and floor.
2. **Reflection blockers.** Extend `box_chord`/`glazed_between` in
   `src/render3d/shaders/room.goose` so grazing window reflections (`refl_wall`,
   `outside_map`) on the wainscot and paper behind and beside the suite don't pass through
   the settee and armchairs, behind one coarse box round the whole group so rays elsewhere
   pay almost nothing. Bench `ROOM_FRAG` with `mac_room_bench.py` (3840 × 2160, room and
   corner views; it is near the Mac's register limit) and check ngfx's translation. Kept
   only if the cost is negligible; otherwise record it and try a leaner form.
3. **Cycles' materials.** In `tools/blender_export.goose` and `tools/blender/scene.py`:
   measure the cost of `--maps on` (or reusing cached room maps) and `--wood ours`, and make
   them the default if modest, with the fast flat flag in `tools/blender/README.md`. Wire the
   bookcases' materials: the glazed case's French-polished mahogany
   (`case_albedo.png`/`case_normal.png`, `CASE_ALBEDO`/`CASE_NORMAL` in `scene.py`), the open
   bookcases' oak, and the book spines if flat.

Compare the app with Cycles at `--fov 60` (`--plan-eye` defaults to 55 degrees).

## Views

- Sofa side: `--plan-eye 7.75,0.85,1.35 --plan-at 7.65,2.35,0.55 --fov 60`
- Side of the group: `--plan-eye 5.4,3.4,1.35 --plan-at 7.7,1.6,0.65 --fov 60`
- `--view room` and `--view hall`: the glazed case, the open bookcases, the wainscot's
  reflections

## Acceptance criteria

- [x] The suite's contact AO in `corner_map`, bake time and shots before and after, no
  seams or over-darkening.
- [x] The suite's reflection blockers, kept or set aside on measured frame time (4K room
  and corner) and ngfx.
- [x] Cycles' defaults and the bookcases' materials decided on measured render cost;
  `tools/blender/README.md` updated.
- [x] Before, after and Cycles (with real maps) for the four views on one page in
  `build/notes/`.
- [x] `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` (with NGFX) pass;
  `docs/decisions/rendering.md` and `docs/architecture/rendering.md` updated.

## Results: steps 1 and 2 (2026-12-08)

Mac, headless, `--light physical --season autumn --woods ours`, 1920 × 1080; shots in
`build/shots/148/{before,after}/` of the worktree (`sofa`, `side`, `room`, `hall`, and two
grazing views: `graze`, `--plan-eye 5.6,0.9,0.9 --plan-at 9.0,0.0,0.6 --fov 60`, along the
hall wall past the settee's left end to the far corner; `graze2`, `--plan-eye 6.6,0.95,1.1
--plan-at 9.0,2.2,0.6 --fov 60`, the far wall beside `ARM_R`), `ngfx-before`/`ngfx-after` the
same from `light_tune_ngfx`.

- **The boxes, shared.** `mesh::suite_boxes()` (`sitting_group.goose`) holds the suite as
  boxes in each piece's own frame, placed from `SUITE_*_PLAN` and the turns: each seat with
  its arms (armchair 0.67 × 0.62 m, 0.22 to 0.63 m up; settee 1.42 × 0.62 m), each backrest
  (armchair 0.60 × 0.18 m, 0.37 to 1.03 m; settee 1.36 × 0.185 m to 1.01 m), the table's top
  (0.98 × 0.68 m, 0.60 to 0.69 m) and, for the corners' map alone, its X-stretcher as a slab
  0.76 × 0.48 m, 0.12 to 0.22 m up, weighed 0.3 as it is mostly open. `room_light::add_suite`
  takes the solid ones, the same numbers as before: the light's bake is unchanged (its log
  lines identical).
- **Step 1, contact AO.** `corner_map` shades a texel within the reach (0.4 m) of the suite's
  bounds by each box's six faces in its own frame: square to the surface as `plane_hides`,
  facing it as a facing plane's share within the reach (1 − (d / reach)²), each by the share
  of the face seen (`span_seen`), fading out with the distance to the box as `box_hides`.
  Only with the sitting group (`g.chairs`, in the room mesh's key). The panelling behind the
  settee and beside `ARM_R` and the parquet under and round the suite darken softly (at
  most 30 levels); no seams, no over-darkening in the shots.
  - Bake: 414–419 ms before (six runs), 442–446 ms after (twelve runs): about +27 ms (+6.5%).
  - Pixels over 8 levels (of 2.07 M), before → step 1: sofa 47, side 24,251, room 0, hall
    11,378, graze 8,901, graze2 19.
- **Step 2, reflection blockers.** `suite_between` in `ROOM_FRAG` (beside `glazed_between`,
  gated on the chairs, `shell_ends.w`): one `box_chord` of the bounds round the group, then
  the settee's seat and backrest as plan boxes and each armchair's two boxes with the line
  turned into its frame, six chords, the larger of its and the glazed case's share kept. The
  panels' and mouldings' gleam of the window behind `ARM_R` (sofa view) and past the settee's
  left end and the far wall's mouldings (graze) go dark where the line meets the suite.
  - Pixels over 8 levels, step 1 → step 2: sofa 1,318, side 1,020, room 1, hall 467, graze
    1,844, graze2 703.
  - Frame time, 4K, `mac_room_bench.py` (step 1's build against step 2's, two rounds): room
    26.05 → 25.52 ms (±0.25), corner 29.90 → 29.75 ms (±0.05): no measurable cost. Kept.
  - `test/model3d/suite.goose` checks the shader's `SUITE_*`/`SETTEE_*` constants against
    `mesh::suite_boxes()` and that the bounds hold every box.
- **All told, before → after** (pixels over 8 levels): sofa 1,857, side 28,148, room 1, hall
  12,812, graze 11,221, graze2 742.
- **ngfx:** the same bake change (before → after over 8 levels: side 24,220, hall 9,198,
  graze 6,299, room 0, against gfx's step 1 24,251, 11,378, 8,901, 0); bake 419–425 →
  447–450 ms. No reflection map there yet (task 131's step 5), so `suite_between` waits for
  it in the shared shader, which ngfx's translation builds.
- `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` (with NGFX) pass.

## Results: Cycles

Step 3, 2026-12-08, on the M1 Pro (Blender 5.3, Metal).

Why Cycles looked flat: the export wrote no maps unless `--maps on`, and `scene.py` then put
the room's mean albedos on the floor (under a full wax coat, a mirror), the panelling and the
open bookcases, the wallpaper and the glazed case; the books were one flat colour always;
`--wood ours` was off, and with it on, our oak and the table's top lost their normal maps.

Cost, measured:

| | flat | maps | maps + `--wood ours` |
|---|---|---|---|
| export | 0.9 s | 21.1 s | 21.1 s |
| room view, 960 × 540, 512 samples (render; start to end) | 67.1 s; 69.0 s | 66.6 s; 69.6 s | 68.3 s; 73.9 s |

The final references, 1920 × 1080 at 512 samples (denoised), the new defaults against the old
ones (render time): sofa 147.2 / 117.1 s (+26%), side 119.3 / 102.3 s (+17%), room 185.2 /
168.4 s (+10%), hall 173.0 / 158.2 s (+9%). The extra over the 960 × 540 numbers is the books'
atlas and the woods' normals. Taken as modest (the export's 20 s once, a render at most about
a quarter slower), so both are the default now: the export's `--maps on` (`--maps off` the
fast flat one, which reuses maps already in its directory) and `scene.py`'s `--wood ours`
(`--wood off` the maps unfinished).

Wired:

- The glazed case's mahogany (`case_albedo.png`, `case_normal.png`) was exported and on
  `case_wood` already (commit 545fbb39), but only with `--maps on`: now by default.
- The open bookcases and the wainscot (`oak`): stained as `--woods ours`, now with the
  field's normal (`wall_normal.png`) and the varnish following a quarter of it, as
  `ROOM_FRAG`'s `PHYSICAL_COAT`; before, `--wood ours` dropped the normal.
- The table's top under `--wood ours` keeps its baked normal, the polish following
  `coat.z` of it (`table_top_normal`).
- The books' spines (`book_spines`): from `books_atlas.png` and each book's code as
  `ROOM_FRAG` colours them (cover, label, gilt or ink, wear, fade, the boards' sides and the
  page edges), the covers and labels exported in `scene.json`.
- `room_scene`'s `room` view had fallen behind the tuner's (eye 8.4,0.6 against 8.0,3.0 since
  the sitting group's commit): now the tuner's.

Through the tuner's camera (`app_camera.py`, the tuner's own meter at each view, against its
`--light physical --season autumn --woods ours` shot, mean levels): sofa 15.5 → 12.6, side
18.3 → 14.2, room 15.8 → 13.3, hall 17.5 → 14.6. What still differs is mostly the light and
the parts Cycles doesn't have: the tuner's sun comes through the maple (dappled; the export's
`--tree` is off) and its windows show the park (`--view-out`); the stove is flat white (its
glaze and relief not exported); the app's floor reflects more of the windows; the suite's
frames read a little lighter and oranger in Cycles.

Shots: `build/shots/148/cycles/` (new defaults) and `cycles-before/` (the old: the flat export
and the old `scene.py`), `sofa`, `side`, `room`, `hall`: `.png` (AgX at EV 0), `-app.png`
(through the tuner's camera), `.exr`, `-combined.npy`; the tuner's shots and logs in
`cycles/tuner/` (this worktree's tuner, without steps 1 and 2).

The merged branch passes `goose format`, `scripts/check_roots.py` and `scripts/test.sh ui`
(100 tests, with NGFX). The page: `build/notes/148-suite-occlusion/index.html`.
