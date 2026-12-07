# 141: Direct-sun shadows for all room furniture, bookcases, and stove

Status: done

Branch from `room-light` so the finished work merges cleanly back into `room-light`.

Give every interior shadow caster in the library room crisp direct-sun shadows (and
self-shadowing on furniture) at near-zero steady-state frame cost, prebaked only when the
sun or furniture changes.

## What is wrong now (2026-12-07 review)

- **Sitting group** (`src/model3d/sitting_group.goose`: settee, sofa table, two armchairs)
  casts no direct-sun shadows onto the floor, walls, or itself. Its geometry is already
  built into `g.table_vb` / `g.table_ib` after `suite_idx_start`
  (`src/render3d/render3d.goose`), so `table_map_pass` already submits its vertices, but
  `table_map_rows` only bounds the games table and `mesh::CHAIRS`. Sitting ~5 m away near
  the hall/far corner (`x = 6.5..8.9, y = 0.1..2.7`), the sitting group is clipped outside
  `[-1, 1]`, and `floor_pieces` marks the floor beneath it `FLOOR_NO_TABLE`.
- **Games table and its two medallion chairs** (`mesh::CHAIRS`) already cast and
  self-shadow through `table_map`, but `TABLE_MAP_REACH` is capped at 4.0 m (`122.0` world
  units), which can clip the far tail of the chairs' shadows at low sun (~8–10° elevation),
  and self-shadowing bias on the curved cushions and thin legs has not been checked against
  the sitting group's pieces.
- **Built-in open bookcases** on the hall wall (`open_case_shade` in
  `src/render3d/shaders/room.goose`) only shadow their own interior (shelves and books).
  Outside `abs(off) > half_w` or `out_of > depth` the function returns `1.0`, so the 45 cm
  folio base and 30 cm upper case cast no shadow onto the adjacent hall wall wainscot or
  floor.
- **Tiled stove** in the `(0, 0)` corner blocks sun in the CPU bounce bake
  (`room_light::meets_stove`) but has no direct-sun shadow in `ROOM_FRAG`.
- *(Already complete: the freestanding glazed mahogany bookcase on the stove wall already
  casts exterior shadows from 4 AABBs and interior pane/shelf shadows via `glazed_shade`,
  and shallow trim uses `contact_lit`.)*

## Plan

Match each occluder to the cheapest exact representation instead of stretching one coarse
shadow map over the whole 9 × 7 m room (which would degrade texels from 2–3 mm to 5–10 mm,
hurt thin chair legs and self-shadowing, lose `FLOOR_NO_TABLE` on open sunlit floor, and
require splitting `g.room_vb` so the window wall and ceiling don't shadow the room):

1. **Two-tile furniture atlas in `table_map` (`2048 × 2048` `DEPTH16`, 8 MB, +4 MB room-only)**
   - Top half (`2048 × 1024`): games table and its two chairs (`0 .. suite_idx_start`),
     fitted by `table_map_rows` (keeping ~2–3 mm/texel). Check whether `TABLE_MAP_REACH`
     clips low-sun chair shadows and widen if needed.
   - Bottom half (`2048 × 1024`): sitting group (`suite_idx_start .. table_count`), fitted
     by a new `suite_map_rows` from the four pieces' plan bounds and heights, clamped to
     the hall (`y = 0`) and far (`x = 9`) walls so no texels are wasted past the room
     (~2.5–3 mm/texel).
   - Render both halves in one depth pass using `viewport` and `scissor` in both
     `src/render3d/render3d_gpu.goose` and `src/ngfx/render3d_ngfx.goose`, rebaking only
     when `table_map_key` changes (0 ms/frame at rest).
   - Reuse the existing `table_depth` binding slot (no new texture bindings). Add
     `suite_map[3]` (48 bytes) to `Surfaces` (`room.goose`), `Table` (`table.goose`),
     `render3d.goose`, and `scripts/room_fixed.py` (regenerate `room_fixed.goose`), with
     the enable flag in the unused `table_map[3].y`.
   - Update `TABLE_MAP_FN` (`table_map_at`) to test each active tile's bounds and run the
     9-tap PCF only inside a tile that contains `q`, clamping `v` 0.5 texels inside each
     half so PCF never bleeds across the seam. Multiply both if shadows overlap.
   - Extend `floor_pieces` (`SunDerived` in `render3d.goose`, `SUN_CUTS` 8 → 10) and
     `sun_key` with the sitting group's across-sun span so open sunlit floor stays on
     `FLOOR_NO_TABLE` (0 shadow-map taps) while both furniture shadow strips use
     `FLOOR_TABLE`.
   - Inspect self-shadowing in `TABLE_FRAG` (`table.goose`) on curved tapestry upholstery,
     carved frames, and thin legs of both furniture groups; tune the normal-offset bias if
     terminator acne or floor peter-panning appears.

2. **Open bookcase exterior shadows (`open_case_shade` in `room.goose`)**
   - Extend `open_case_shade` so points outside the interior test the two stepped boxes
     (folio base 0.45 m deep to 1.20 m, upper case 0.30 m deep to 2.84 m) using the same
     `glazed_chord` AABB helper and 1 cm penumbra as `glazed_shade`, casting crisp shadows
     onto the hall wall wainscot and floor (0 MB, ~10 ALU ops gated by a tight early-out).

3. **Tiled stove direct-sun shadow (`stove_shade` in `case_shade`, `room.goose`)**
   - Add a compact analytic `stove_shade` matching `room_light::meets_stove`'s chamfered
     prism/slab geometry with a tight bounding early-out near `(0, 0)`, so direct sun
     reaching the stove corner casts onto the hall wall, stove wall, and floor (0 MB,
     ~10 ALU ops).

4. **Docs and verification**
   - Update `docs/architecture/rendering.md` and record the decision in
     `docs/decisions/rendering.md`.
   - Run `scripts/test.sh ui` (and full `scripts/test.sh` before merging), verify both
     `gfx` and `ngfx` builds, and check shots on Mac (and tablet if applicable) covering
     the sitting group close-up (leg shadows + self-shadowing), games table and chairs at
     low sun, the hall-wall bookcase edge, and the stove corner.

## Acceptance criteria

- [x] Sitting group (settee, sofa table, both armchairs) casts crisp direct-sun shadows
      onto the parquet floor, hall/far walls, and neighbouring pieces.
- [x] Armchairs, settee, sofa table, and games-table chairs self-shadow cleanly with no
      visible terminator acne or floor peter-panning at leg contacts.
- [x] Games-table and medallion-chair shadow crispness (~2–3 mm/texel) is unchanged, and
      low-sun chair shadows do not clip prematurely (`TABLE_MAP_REACH` widened 122 → 215).
- [x] Open bookcases cast exterior direct-sun shadows onto the hall wall wainscot and floor,
      while keeping their existing interior shelf/book shading intact.
- [x] Tiled stove casts direct-sun shadows onto the adjacent walls and floor when lit by the
      sun.
- [x] Prebaked atlas only redraws on sun/furniture changes (0 ms/frame bake cost at rest),
      open sunlit floor outside both furniture strips stays on `FLOOR_NO_TABLE`, and
      steady-state frame time delta is measured and recorded here.
- [x] Both `gfx` and `ngfx` renderers build and match; `scripts/test.sh ui` passes;
      `docs/architecture/rendering.md` and `docs/decisions/rendering.md` are updated.

## Measurements (2026-12-07, Mac, `mac_room_bench.py`, 2 rounds, 3840 × 2160)

| View | Before | After | Change |
|---|---:|---:|---:|
| `table` | 15.20 ms (±0.30) | 15.40 ms (±0.20) | +0.20 ms (+1.3%) |
| `corner` | 18.55 ms (±0.05) | 20.60 ms (±0.70) | +2.05 ms (+11.1%) |

- Atlas bake cost at rest: 0 ms/frame (only redraws on `table_map_key` change).
- `corner` split (1-round isolation): +0.70 ms from the 2-tile `table_map` atlas + sitting
  group `FLOOR_TABLE` strip in the foreground; +1.35 ms from `open_case_shade` exterior +
  `stove_shade` register pressure in `ROOM_FRAG` (down from +2.20 ms after skipping
  `case_shade` on `FLOOR_SHADE` and `open_case_shade`/`stove_shade` on `ROOM_SILL`).
- Close-up inspection (`light_tune`, `--light physical --season autumn --woods ours`):
  sitting group leg contacts and curved upholstery self-shadowing clean with existing bias
  (`0.03 + 0.1 * (1 - N·L)` on furniture, `0.06` on room surfaces); low-sun (10°) chair
  shadows extend cleanly without clipping; `light_tune_ngfx` matches `gfx` on sitting group
  shadows.
