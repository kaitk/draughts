# 143: Holistic sky, bounce, and grazing-reflection occlusion for room furniture

Status: todo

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
