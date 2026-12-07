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
- [ ] Cycles' defaults and the bookcases' materials decided on measured render cost;
  `tools/blender/README.md` updated.
- [ ] Before, after and Cycles (with real maps) for the four views on one page in
  `build/notes/`.
- [ ] `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` (with NGFX) pass;
  `docs/decisions/rendering.md` and `docs/architecture/rendering.md` updated.
