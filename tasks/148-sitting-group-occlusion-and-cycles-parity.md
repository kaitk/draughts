# 148: The sitting group's contact AO and reflection blockers, and Cycles' materials brought up to the app

Status: in-progress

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

- [ ] The suite's contact AO in `corner_map`, bake time and shots before and after, no
  seams or over-darkening.
- [ ] The suite's reflection blockers, kept or set aside on measured frame time (4K room
  and corner) and ngfx.
- [x] Cycles' defaults and the bookcases' materials decided on measured render cost;
  `tools/blender/README.md` updated.
- [ ] Before, after and Cycles (with real maps) for the four views on one page in
  `build/notes/`.
- [ ] `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` (with NGFX) pass;
  `docs/decisions/rendering.md` and `docs/architecture/rendering.md` updated.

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
