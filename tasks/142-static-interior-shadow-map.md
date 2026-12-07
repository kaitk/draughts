# 142: Prebaked static interior shadow map replacing `contact_lit` and `case_shade`

Status: done

Follow-up to task 141. Replace screen-space `contact_lit` and analytic `case_shade`
(`open_case_shade`, `glazed_shade`, `stove_shade`) with a prebaked static interior shadow
map (redrawn only on sun/shell change, 0 ms/frame at rest), fixing close-up trim/handle
shadow artifacts while recovering `ROOM_FRAG` register pressure and frame time.

## Motivation (2026-12-07 review)

- **Close-up `contact_lit` artifacts** (`src/render3d/shaders/room.goose`): `contact_lit`
  marches 12 jittered steps (~8 mm/step) against the half-resolution `pre_place` buffer
  with nearest-neighbour `texelFetch` and a hard binary hit (`1.0 - contact.x * s.w`).
  Close up, door architraves cast stair-stepped shadows onto adjacent wainscot panels,
  door panel mouldings show 1-bit stipple along their shadow edges, and the brass door
  handle (thin lever ~5.5 cm off the door panel vs `contact.w = 1.5` ≈ 4.9 cm) gets a
  lit hole in the middle of its own shadow.
- **`ROOM_FRAG` register pressure and cost**: in task 141's Mac benchmark (3840 × 2160),
  adding exterior `open_case_shade` + `stove_shade` to `case_shade` cost +1.35 ms in
  `corner` even with tight early-outs, because `ROOM_FRAG` sits near the Mac's register
  limit. `contact_lit` also runs up to 12 screen-space depth taps per sunlit wall, paint,
  and metal pixel every frame.
- **Static geometry**: every interior architectural caster (doors, architraves, wainscot
  panelling, door handles, open bookcases, glazed bookcase, tiled stove) is static, and
  the sun only moves when settings or tuner sliders change.

## Plan

1. **Split static interior casters from window wall and ceiling**
   - Tag or partition `g.room_ib` index ranges so the static interior shadow pass submits
     only interior walls, doors, architraves, handles, bookcases, and stove — excluding the
     window wall (`y = 7`) and ceiling (`z = 4.0`) so they do not shadow the room (the
     window opening pattern stays in `window_open` / `window_map`).
   - Verify whether glazed-case glass panes need to be excluded so sun still enters the
     glazed case interior through the panes (the panes are already in `g.window_ib`, not
     `g.room_ib`, so `g.room_ib` naturally excludes them).

2. **Choose atlas layout and resolution for ~2–3 mm texels on trim and handles**
   - Prototype and compare:
     - **Option A — 4096 × 4096 `DEPTH16` (32 MB, desktop-only)** split into 2×2 or 3
       sun-fitted tiles (e.g., hall wall + open bookcases + hall door, stove corner +
       stove wall + salon door + glazed case, far wall) or one full-room tile (~2.2 mm/texel
       across 9 m).
     - **Option B — Extend `table_map` or add a dedicated `shell_shadow_map`** (`DEPTH16`,
       desktop/high tier, baked only when `shell_shadow_key` changes: sun direction +
       `g.room_vb.id`). Keep the phone tier's memory budget low (either a smaller map or
       keeping analytic `case_shade` on phone tier if 32 MB is too large for mobile).
   - Render in one depth pass using `viewport`/`scissor` in both `render3d_gpu.goose` and
     `render3d_ngfx.goose`, rebaked only on sun or shell change (0 ms/frame at rest).

3. **Replace `contact_lit` and `case_shade` in `ROOM_FRAG`**
   - Sample the prebaked interior shadow map (with seam-clamped PCF and tuned normal-offset
     bias) in `ROOM_FRAG` for walls, paint, metals, stove, and floor (`FLOOR_TABLE` /
     sunlit floor where interior casters reach).
   - Remove `contact_lit` calls (and verify whether `pre_place` is still needed for SSAO
     only) and remove or compile out `open_case_shade`, `glazed_shade`, and `stove_shade`
     on the desktop tier.
   - Check interior shading of both the open bookcases (shelves + books) and the glazed
     bookcase (shelves + books behind the mullions/stiles), which should now fall out
     automatically from real geometry in the depth map.

4. **Verify visuals, parity, and steady-state speed**
   - Inspect close-ups in `light_tune`: salon door architrave + wainscot, hall & salon door
     panel mouldings + brass door handles, open bookcases (interior + exterior), glazed
     bookcase (interior + exterior), and tiled stove corner + returns.
   - Benchmark before vs after with `tools/perf/mac_room_bench.py --full` (both 3840 × 2160
     and 5120 × 2880 across all four views) and record the numbers here — target is net
     *faster* than pre-141 `corner` (18.55 ms) while eliminating `contact_lit` artifacts.
   - Verify both `gfx` and `ngfx` builds and shots, regenerate `room_fixed.goose`, run
     `scripts/test.sh ui`, and update `docs/architecture/rendering.md` and
     `docs/decisions/rendering.md`.

## Acceptance criteria

- [x] Door architraves, panel mouldings, and brass door handles cast crisp, noise-free
      direct-sun shadows with no half-res stairs, stipple, or holes.
- [x] Open bookcases, glazed bookcase (interior + exterior), and tiled stove (including
      returns and proud lower body) cast accurate direct-sun shadows from the prebaked map.
- [x] Window wall and ceiling do not falsely shadow the room; `window_open` / `window_map`
      continues to carry casement, lace, and tree shadows.
- [x] Shadow map only redraws on sun/shell change (0 ms/frame bake cost at rest).
- [x] Steady-state frame cost on Mac (`mac_room_bench.py --full`) is measured and recorded
      here, showing improvement over task 141 (`corner` 20.60 ms at 3840 × 2160).
- [x] Both `gfx` and `ngfx` renderers build and match; `scripts/test.sh ui` passes;
      `docs/architecture/rendering.md` and `docs/decisions/rendering.md` are updated.

## Measurements (2026-12-07, Mac, `mac_room_bench.py --full`, 2 rounds)

| Size | View | Before (task 141) | After (task 142) | Change |
|---|---|---:|---:|---:|
| 3840 × 2160 | `down` | 14.50 ms (±0.10) | 14.20 ms (±0.10) | −0.30 ms (−2.1%) |
| 3840 × 2160 | `corner` | 20.80 ms (±1.00) | 18.80 ms (±0.10) | −2.00 ms (−9.6%) |
| 3840 × 2160 | `room` | 19.00 ms (±0.50) | 16.85 ms (±0.45) | −2.15 ms (−11.3%) |
| 3840 × 2160 | `menu` | 18.15 ms (±0.45) | 16.35 ms (±0.35) | −1.80 ms (−9.9%) |
| 5120 × 2880 | `down` | 46.65 ms (±1.05) | 43.45 ms (±0.55) | −3.20 ms (−6.9%) |
| 5120 × 2880 | `corner` | 47.80 ms (±4.50) | 45.50 ms (±2.50) | −2.30 ms (−4.8%) |
| 5120 × 2880 | `room` | 45.50 ms (±1.90) | 41.45 ms (±0.75) | −4.05 ms (−8.9%) |
| 5120 × 2880 | `menu` | 46.15 ms (±2.15) | 45.90 ms (±2.90) | −0.25 ms (−0.5%) |

- Map layout: single 4096 × 4096 `DEPTH16` (32 MB, desktop tier only via `g.room_ssao`;
  phone tier allocates 0 MB and keeps analytic `case_shade`), tightly fitted in orthonormal
  sun space (`~2.0–2.7 mm/texel`), redrawn only when `shell_map_key` changes (0 ms/frame
  at rest).
- Binding reuse: `shell_depth` (`sampler2DShadow`) takes `pre_place`'s slot in `ROOM_HEAD`
  and `room_textures` (0 extra texture bindings; `pre_place` remains for SSAO and haze).
- Results page with before/after close-ups and 100%/300% crops:
  `build/notes/static-interior-shadow-map/index.html`.
