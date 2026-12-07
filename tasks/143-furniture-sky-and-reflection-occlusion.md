# 143: Holistic sky, bounce, and grazing-reflection occlusion for room furniture

Status: in-progress (done on branch `furniture-occlusion`, awaiting the user's look)

Follow-up to tasks 141 and 142. Give the glazed bookcase — and other room furniture — soft
directional sky/bounce shadows on adjacent walls and floor, and stop grazing wall
reflections from leaking through solid furniture, using a scalable mechanism as the room's
furniture list grows.

## Motivation (2026-12-07 review)

Looking along the stove wall past the glazed bookcase toward the window wall, the wallpaper
behind and beside the case has no visible sky shadow:

1. **Unoccluded baked sky/bounce (`src/model3d/room_light.goose`)**: `room_light` blocks
   rays for the tiled stove (`meets_stove`), but not for the glazed bookcase (nor the open
   bookcases or sitting group). Probes right behind and beside the glazed bookcase receive
   unobstructed sky light from the nearby window.
2. **Unoccluded grazing reflections (`src/render3d/shaders/room.goose`)**: at grazing
   angles toward the windows, the wallpaper's gold print (and varnished wainscot) reflects
   `outside_map` via `refl_wall` directly through the bookcase without testing whether
   furniture blocks the reflected ray.
3. **Subtle `corner_map` darkening alone**: `corner_map.goose` includes two AO boxes for
   the glazed bookcase (`low`/`high`), but `corner_map` only applies gentle omnidirectional
   corner darkening within `reach` (~35 cm) on diffuse AO, which cannot produce a
   directional window-sky shadow or mask specular reflections.

## Plan

1. **Audit all room furniture & built-ins holistically**
   - List every piece in the library room (tiled stove, glazed bookcase, two open
     bookcases, games table + medallion chairs, sitting group) and check which ones sit
     near windows or walls where missing sky/bounce or grazing-reflection occlusion is
     visible.
   - Decide on a clean, data-driven occluder list (e.g., an array of static OBB/AABB
     occluders built from the shell & furniture layout) instead of adding one-off
     `meets_<piece>` functions as the furniture list grows.

2. **CPU bake sky & bounce occlusion (`src/model3d/room_light.goose`)**
   - Test window-sky rays (and first-bounce / cell visibility where worthwhile) against the
     furniture occluder list in `room_light` so walls and floor beside/behind tall pieces
     (especially the glazed bookcase near the first window) receive soft directional sky
     shadows.
   - Check probe resolution (`0.3 m` grid) and `settle` near the stove wall so the shadow
     behind the glazed bookcase's 9.5 cm gap and alongside its sides reads cleanly without
     probe-grid banding or leaking into the case's front.

3. **Grazing reflection occlusion (`src/render3d/shaders/room.goose`)**
   - Evaluate how to prevent `refl_wall` / `outside_map` reflections on wallpaper gold
     print and wainscot from shining through solid furniture (e.g., testing reflected rays
     against the small static occluder list or baking a per-wall / probe-derived window
     visibility factor, keeping `ROOM_FRAG` register pressure low).

4. **Verify visuals, parity, and speed**
   - Inspect the stove-wall grazing view behind the glazed bookcase, open bookcases,
     sitting group corners, and main room/corner views in `light_tune` and
     `light_tune_ngfx`.
   - Measure bake time (`room_light` ms) and steady-state frame time
     (`mac_room_bench.py`), run `scripts/test.sh ui`, and update
     `docs/architecture/rendering.md` and `docs/decisions/rendering.md`.

## Results (2026-12-07)

Under `--light physical --season autumn --woods ours`, Mac, 1920 × 1080 shots in
`build/shots/{before,after2}/` (views `grazing`, `grazing_low`, `case`, `case_end`,
`open_case`, `suite`, `corner`, `room`; `build/shots.sh` in the worktree).

- **Audit.** Visible gaps: the glazed case (sky and reflections on the stove wall's paper
  and panelling on its hall side, the floor under it), the open bookcases (a little sky on
  the hall wall between them), the sitting group (the hall wall behind the settee). The
  games table and chairs already shade the probes (discs and legs) and stay as they were.
- **Bake.** One static list, `room_light::make_blockers` (stove, glazed case, two open
  bookcases, sitting group), tested on the probes' sky, the patches' and the cells' bounce
  and the sun; pieces masked by box sides first. The case's front shows no bleed; the
  stove wall's paper and panelling on the case's hall side take a soft directional shade,
  no banding along the probes' rows. Probes inside the case move 1 cm past its nearest face.
  The sitting group stays out of the probes (its own baked occlusion; in them the armchairs
  darkened twice). The meter leaves out the cells the furniture hides (meter 0.001424 before,
  0.001085 with them, 0.001431 without).
- **Reflections.** `glazed_between` in `refl_look`: the gold print's gleam beside the case
  is gone; the panelling's cap streak past the case's front (`grazing_low`) is the part that
  really sees past the case and is darker than before (mean 77 → 49 levels in its box).
- **Bake time:** about 545 ms → 580–610 ms (eight runs 583 to 592 ms, one outlier 752 ms).
- **Frame time (4K, `mac_room_bench.py`):** case 27.90 → 27.95 ms; corner 30.0 → 30.7 ms and
  30.8 → 31.65 in the undisturbed rounds (the Mac was busy: other rounds ran 37 to 85 ms or
  gave no figure), and the bake alone without the shader test times the same as both (32.4
  against 32.2, 30.85 against 30.7), so the test costs nothing measurable; room 28.5 → 27.65
  (noise).
- **Pixels changed (over 8 levels, of 2.07 M):** grazing 206K, grazing_low 300K, case
  213K, case_end 151K, open_case 78K, suite 2K, corner 43K, room 40K.
- **ngfx:** the same bake change (grazing 221K pixels, case 223K, room 42K over 8 levels,
  against gfx's 206K, 213K, 40K); no reflection map there yet (task 131's step 5), so the
  reflection test waits for it in the shared shader.
- `scripts/test.sh ui` passes. The phone tier's shader is unchanged (pixel-identical).
