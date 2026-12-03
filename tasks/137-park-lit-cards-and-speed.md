# 137: Pre-lit park cards, unified bark, oak leaves, and outside speed

Status: todo

Rework the park outside (built in task 134) so it renders much faster and with real 3D
directional shading instead of ray-marched impostors and flat-lit billboards. The camera
stays inside the room, up to a close look out of the window, so 77–118 m trees change
viewing angle by at most 2°–3° and do not need intra-crown ray-marched parallax. The park
layout (`build/notes/park-plan/layout.json`, `view_out::GROVE_TREES`, `SOLITARY_OAK`,
road, lake, far shore, fields) stays roughly as built in task 134, and the result must
work across all four seasons and sun-angle changes (re-baking when season or sun moves).

## Background and findings (2026-12-02)

Measured in task 134 (`build/notes/task134/index.html`, Mac, 3200 × 2000, `--light
physical --season autumn --woods ours`): outside view is 62 ms (9 ms with grove off) and
chair view is 46 ms (19 ms with grove off).

Performance causes in the current code:

- `GROVE_FRAG` (`src/render3d/shaders/outside.goose`) ray-marches 28 overlapping bounding
  cubes (`dist <= 95 m`, `BLEND_PREMULTIPLIED`, `depth_write: false`) across 2 views with
  `grove_any` (3 fetches), 10 march steps, 4 bisection steps, and 2× `grove_nd_smooth`
  (8 fetches) — 30–60+ texture fetches per tree per pixel, with 4–8 trees overlapping in
  the woods.
- `draw_outside` (`src/render3d/render3d_gpu.goose`) runs before the opaque room walls,
  floor, table, and board. In the chair view ~80% of pixels are opaque room geometry, yet
  the sky, lawn, lake, and 300+ `forest_cards` shade the full screen first.
- `park_ground` (`src/render3d/shaders/outside.goose`) runs a 46-tree loop (`CARDS = 46`)
  with `sin`/`cos` and two `exp()` calls per tree per lawn pixel for grounding and
  under-crown leaf density.
- `park_reflect` (`src/render3d/shaders/outside.goose`) runs a 45-tree ray-plane loop per
  lake pixel.

Visual causes in the current code:

- **Flat trunks (AO bug):** `GROVE_WOOD_BAKE_VERT` (`src/render3d/shaders/tree.goose`)
  sets `v_ao = clamp(a_light.y * 0.5 + a_light.z * 0.5, 0.0, 1.0)`. In `WoodVertex`,
  `a_light.z` is branch radius (world units, ~10+ on a trunk), not sky/sun — so every
  grove trunk clamps to `v_ao = 1.0` and ignores `a_light.x` (the crown's sun shadow).
- **Lost 3D self-shadowing:** `trees::crown_grid` computes real Beer-Lambert sun
  transmission (`v_leaf.y`) and 7-direction sky AO (`v_leaf.z`), but `GROVE_LEAF_BAKE_FRAG`
  averages them into one `ao` byte and flips all leaf normals toward the camera.
  `GROVE_FRAG` then fakes self-shadowing with a smooth unit sphere, losing the crisp
  sunlit lobes, shadowed crevices, and canopy shadows on trunks.
- **Flat far cards:** `park_forest` (`src/render3d/shaders/outside.goose`) shades the 17
  back-row woods trees, far shore, and field copses as flat unshaded albedo with no
  normal or self-shadowing.
- **Wasted tile resolution:** `make_grove` (`src/render3d/render3d_gpu.goose`) frames
  each species with `rad = length(half) * 1.02` (3D box diagonal), leaving 50–70% of each
  512 × 512 tile empty on tall species like spruce and lime.
- **Mismatched bark:** Foreground maple (`TREE_WOOD_FRAG`), solitary oak (`oak_block`,
  maple bark × `OAK_BARK = 1.3`), and grove trees (`GROVE_WOOD_BAKE_FRAG`, separate
  brighter procedural bark with broken AO and different sky tint) use three different
  bark palettes and lighting formulas.
- **Maple leaves on the oak & static oak season:** `draw_oak` binds the maple
  `leaf_shape`/`leaf_marks` (`src/model3d/leaf_atlas.goose`), and `oak_geometry`
  (`src/render3d/render3d.goose`) does not rebuild when `grove_season` changes.

## Plan

Keep the foreground maple (~8 m) and the solitary oak (46 m) as real 3D geometry. Replace
all ray-marched grove impostors and flat `forest_cards` with pre-lit, tightly-framed
supersampled cards baked from the real 3D tree lighting on season or sun-angle changes.

### Step 1: Early-Z outside and eliminate per-pixel tree loops

- Move `draw_outside` in `board_pass` (`src/render3d/render3d_gpu.goose`) after the
  opaque room groups (`FLOOR`, `WALLS`, `SILL`, `PAINT`, `METALS`) and before the trees,
  glass, and lace, using `depth_test: true, depth_write: false` (keeping `sky`, lawn,
  and far cards behind the room at far depth as now). Verify nothing in the floor mirror
  or non-room views regresses.
- Replace the 46-tree `CARDS` loop in `park_ground` with a small baked 2D grounding map
  (e.g. 256 × 256 RGBA8 over the park footprint, baked once when the layout builds:
  `sky_kept`, trunk-foot `ring`, and under-crown `under` leaf density).
- Replace the 45-tree loop in `park_reflect` with a cheap lookup (either a pre-baked
  low-res reflection strip of the woods + far shore rendered during the park bake, or a
  coarse spatial grid over the pre-lit cards).
- Measure Mac frame times (outside, chair, window close-up) before and after.

### Step 2: Park +12 m shift, fix grove bake AO, unify bark, and tighten tile framing

- Shift the park layout back by +12 m together (solitary oak 46 → 58 m, road 57 → 69 m,
  near shore, woods edges, grove trees, and far shore shifted back in step so the oak
  and woods' front row keep their clearance from the road; keep `view_out.goose`,
  `outside.goose`, `park_grounding`, and `PARK_REFL_BAKE_FRAG` in sync).
- Fix `GROVE_WOOD_BAKE_VERT` to pass real `a_light.x` (crown sun transmission) and
  `a_light.y` (crown sky AO) separately instead of `a_light.z` (radius).
- Unify the bark linear reflectance palette and lighting model across foreground maple,
  solitary oak, and grove/far species so trunks match in value, hue, and contrast under
  the same sun and sky (while keeping species character: darker furrowed maple, fissured
  grey-brown oak, paler net-bark ash, papery white birch with dark cracked foot,
  red-brown spruce).
- Replace the loose bounding-sphere framing in `make_grove` with tight per-species
  orthographic bounds (separate width and height per species, storing the tight rect so
  quads reconstruct exact world size and foot placement), increasing effective texels on
  trunks and crowns without growing the atlas.

### Step 3: Replace ray-marched impostors with pre-lit multi-azimuth cards

- Bake each species directly with the real 3D tree lighting (sun diffuse + `crown_grid`
  Beer-Lambert sun transmission, sky fill + `crown_grid` sky AO, cylindrical shaded
  trunks with bark relief and canopy shadows, two-sided leaf backlighting + HG lobe) at
  2× (or 4×) supersampling into a single linear HDR (RGBA16F) or scaled RGBA8 atlas with
  mipmaps. Drop `grove_nd` (no normal/depth atlas needed at runtime).
- Bake 3–4 park azimuth sectors spanning the woods (e.g. `-42°`, `-14°`, `+14°`, `+42°`)
  so left-wood trees are genuinely backlit/rim-lit and right-wood trees are side-lit with
  bright sunlit faces and shadowed backs.
- Remove horizontal UV mirroring (`flip` in `view_out::forest_card`) on pre-lit cards so
  the sunlit side never flips; get variety from species, height, scale, subtle hue/value
  tint, and (if needed) 2 tree seeds or yaw rotations baked under the true world sun.
- Replace `draw_grove` (`GROVE_FRAG` bounding cubes) and `park_forest` with one clean
  1-fetch-per-pixel pre-lit card shader (sample pre-lit card + apply distance haze +
  exposure/tonemap), drawing grove trees, far-shore forest, field copses, and bushes in
  sorted back-to-front quads.
- Check side-by-side against the Maxtree / 3D Shaker species renders (looking for clear
  trunk shading and 3D crown volume) and against the *Golden Autumn Oak Lawn* reference
  from the chair, window close-up, and outside views.

### Step 4: Authentic oak leaf atlas (*Quercus robur*) and 3D cluster cards

- Add an English/pedunculate oak leaf atlas in `src/model3d/leaf_atlas.goose` (same
  `shape` + `marks` format with Castaño coverage-preserving mips, zero runtime bloat):
  elongated obovate blade with 5–7 pairs of rounded asymmetric lobes, narrow auriculate
  base and short stalk, pinnate midrib and lateral veins into each lobe, paler underside
  response, and an authentic oak autumn tint ramp (deep green → olive-gold → russet-ochre
  → coppery brown, without maple bright reds).
- Include multi-leaf oak sprig/cluster cards (~0.40–0.50 m across) so the solitary 3D
  splat oak keeps full 3D geometry and parallax while cutting its leaf cards from 326,763
  tiny 13 cm leaves (~9–10 ms/frame) down to ~30k–40k cluster cards (~1–1.5 ms/frame).
- Bind the oak leaf atlas for the solitary 3D oak (`draw_oak`) and for oak species in the
  park card bake (`make_grove` / `sun_tile`).

### Step 4b: Foreground maple leaf and wood speed

Post-Step 4 per-part profiling (3200 × 2000) showed the foreground 3D maple costs 7.6 ms
in Outside and 3.6 ms in Chair, with `LEAF_MESH_FAN` (78 vertices / 26 triangles per
instanced leaf, already drawn in one `draw_instanced` call) costing 5.6 ms in Outside and
1.1 ms in Chair over 6-vertex cards.

- Profile the foreground maple's leaf mesh variants (`fan` 78 verts vs `rows` 24 verts vs
  tighter low-poly bent blade e.g. 8–12 verts / 4–6 tris vs `card` 6 verts), its leaf
  instance count, and its wood/ribbon triangle counts (`draw_tree` tubes, leaves, ribbons)
  in both Chair, Window close-up, and Outside views.
- Check whether switching the high tier from 78-vert `LEAF_MESH_FAN` to a lean bent mesh
  (e.g., 4–6 triangles hugging the maple silhouette, or `rows` / distance-LOD by leaf
  depth/size) and/or trimming unseen back-of-crown leaves/twigs preserves close-up leaf
  curvature and silhouette parity while reclaiming 4–5+ ms in Outside and 1–2 ms in Chair.
- Also check if `draw_near_ground` (3D grass tufts + fallen maple leaves, part of the
  remaining ~6.1 ms in Outside) has an easy overdraw or distance-culling win without
  changing the window/chair look.
- Follow-up: partition foreground maple leaves (`t.cards`) into vertical/horizontal slices
  (e.g. 4 × 2 X/Y sectors with per-sector tight AABBs padded for wind sway) and apply
  per-frame frustum + window-opening/head/sill culling in `draw_tree` only (keeping full
  crown geometry for tabletop and park sun shadow bakes).

### Step 5: All four seasons and sun-angle changes

- Make `oak_geometry` key on `grove_season` (and sun direction) so the solitary 3D oak
  updates foliage density and color across spring, summer, autumn, and winter (bare or
  sparse marcescent brown leaves in winter).
- Make the park ground (`park_ground`, near-ground 3D grass/leaves) follow the season:
  no autumn fallen-leaf carpet or 3D fallen leaves in spring and summer; winter snow/frost
  ground palette; spring fresh green and summer deeper green grass.
- Verify re-baking cleanly handles sun azimuth and elevation changes (both the pre-lit
  tree cards and the park sun map update together without stale shadows or mismatched
  lit sides).
- Shoot all four seasons and at least two shifted sun angles from chair and window views,
  and assemble a comparison page in `build/notes/task137/index.html`.

### Step 6: Performance and device verification

- Measure Mac frame times (3200 × 2000, chair view, window close-up, outside view, and
  bake time on season/sun change) and compare against task 134's baseline (46 ms chair /
  62 ms outside).
- Check visually and measure on the tablet over USB (`docs/development.md`) and record all
  numbers in this task file.
- Run `scripts/test.sh ui` (and full `scripts/test.sh` if shared board/game paths were
  touched).

## Acceptance criteria

- [x] Ray-marched `GROVE_FRAG` impostors and `grove_nd` are removed; midground grove,
      far-shore forest, field copses, and bushes render as pre-lit 1-fetch cards baked
      from real 3D tree lighting across park azimuth sectors (no horizontal UV flip).
- [x] `draw_outside` runs after opaque room geometry with early-Z, and the 46-tree
      per-pixel lawn loop and 45-tree lake reflection loop are replaced by baked lookups.
- [x] Bark color, value, and cylindrical/canopy shading match across the foreground
      maple, solitary oak, and background woods (no flat grey trunks, `v_ao` bug fixed).
- [x] The solitary 3D oak and oak grove species render with authentic *Quercus robur*
      leaves and oak autumn colors.
- [ ] Spring, summer, autumn, winter, and shifted sun angles all re-bake cleanly with
      consistent tree lighting, ground shadows, and seasonal ground/leaves.
- [ ] Chair-view and outside-view frame times on the Mac and tablet are measured and
      recorded here, with a major reduction from task 134's 46 ms / 62 ms baseline.
- [ ] Visual comparison page written to `build/notes/task137/index.html` and
      `scripts/test.sh ui` passes.

## Measurements

### Step 1 (2026-12-02, Mac, headless 3200 × 2000, `--light physical --season autumn --woods ours --fps-wait --fps-seconds 10`, 2 alternated A/B rounds, steady-state median ms/frame)

| View | Flags | Baseline | Step 1 | Delta |
|---|---|---|---|---|
| Chair | `--view table-window` | 59.2 ms | 43.1 ms | −16.1 ms (−27.2%) |
| Window close-up | `--plan-eye 4.5,6.2,1.6 --plan-at 4.5,40,2.2 --fov 55` | 57.1 ms | 44.2 ms | −12.9 ms (−22.6%) |
| Outside | `--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70` | 68.9 ms | 64.6 ms | −4.3 ms (−6.3%) |

Visual parity verified in `build/notes/task137/index.html` (chair, window close-up, outside, shore lake reflections, and room floor mirror).

Solitary oak A/B (Step 1 build, 3200 × 2000, `--fps-wait`): `--oak splat` (326,763 leaf cards, 600 ms build) ~42.5 ms chair / ~65.2 ms outside vs `--oak habit` (9,423 leaf cards, 27 ms build) ~33.5 ms chair / ~56.1 ms outside (~9–10 ms/frame from the 326k sub-pixel leaf cards alone; to be replaced with ~30k–40k 3D oak-leaf cluster cards in Step 4).

### Step 2 (2026-12-02, Mac, headless 3200 × 2000, `--light physical --season autumn --woods ours --fps-wait --fps-seconds 10`, 2 rounds, steady-state median ms/frame)

| View | Flags | Baseline | Step 1 | Step 2 | Delta vs Step 1 |
|---|---|---|---|---|---|
| Chair | `--view table-window` | 59.2 ms | 43.1 ms | 42.7 ms | −0.4 ms (−0.9%) |
| Window close-up | `--plan-eye 4.5,6.2,1.6 --plan-at 4.5,40,2.2 --fov 55` | 57.1 ms | 44.2 ms | 43.3 ms | −0.9 ms (−2.0%) |
| Outside | `--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70` | 68.9 ms | 64.6 ms | 52.9 ms | −11.7 ms (−18.1%) |

Warm bake times (median of 6 runs): park grove 8 species (2048 × 4096) 845 ms; park sun map (714 trees) + lake reflection strip 15.2 ms. Before/after shots (chair, window close-up, outside, shore) appended to `build/notes/task137/index.html`.

### Step 3 (2026-12-02, Mac, headless 3200 × 2000, `--light physical --season autumn --woods ours --fps-wait --fps-seconds 10`, 2 rounds, steady-state median ms/frame)

| View | Flags | Baseline | Step 1 | Step 2 | Step 3 | Delta vs Step 2 | Delta vs Baseline |
|---|---|---|---|---|---|---|---|
| Chair | `--view table-window` | 59.2 ms | 43.1 ms | 42.7 ms | 39.8 ms | −2.9 ms (−6.8%) | −19.4 ms (−32.8%) |
| Window close-up | `--plan-eye 4.5,6.2,1.6 --plan-at 4.5,40,2.2 --fov 55` | 57.1 ms | 44.2 ms | 43.3 ms | 38.3 ms | −5.0 ms (−11.5%) | −18.8 ms (−32.9%) |
| Outside | `--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70` | 68.9 ms | 64.6 ms | 52.9 ms | 31.5 ms | −21.4 ms (−40.5%) | −37.4 ms (−54.3%) |

Warm bake times (median of 6 runs): park grove 8 species (2048 × 4096 RGBA16F, 4 azimuth sectors `-42°`, `-14°`, `+14°`, `+42°`) 788 ms; park sun map (714 trees) + lake reflection strip 15.8 ms. Before/after shots (chair, window close-up, outside, shore/lake, room) appended to `build/notes/task137/index.html`.

### Step 4 (2026-12-03, Mac, headless 3200 × 2000, `--light physical --season autumn --woods ours --fps-wait --fps-seconds 10`, 2 rounds, steady-state median ms/frame)

| View | Flags | Baseline | Step 1 | Step 2 | Step 3 | Step 4 | Delta vs Step 3 | Delta vs Baseline |
|---|---|---|---|---|---|---|---|---|
| Chair | `--view table-window` | 59.2 ms | 43.1 ms | 42.7 ms | 39.8 ms | 28.6 ms | −11.2 ms (−28.1%) | −30.6 ms (−51.7%) |
| Window close-up | `--plan-eye 4.5,6.2,1.6 --plan-at 4.5,40,2.2 --fov 55` | 57.1 ms | 44.2 ms | 43.3 ms | 38.3 ms | 28.2 ms | −10.1 ms (−26.4%) | −28.9 ms (−50.6%) |
| Outside | `--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70` | 68.9 ms | 64.6 ms | 52.9 ms | 31.5 ms | 20.5 ms | −11.0 ms (−34.9%) | −48.4 ms (−70.2%) |

Warm build & bake times (median of 6 runs): solitary 3D oak build 92.8 ms (38,104 *Quercus robur* sprig cluster cards, 6-vertex flat quads, down from 600 ms / 326,763 maple-leaf fans); park grove 8 species (2048 × 4096 RGBA16F) 807 ms; park sun map (714 trees) + lake reflection strip 7.3 ms (down from 15.8 ms). Before/after shots (chair, window close-up, outside, oak close-up, room) appended to `build/notes/task137/index.html`.

Post-Step 4 per-part breakdown (2026-12-03, Mac, 3200 × 2000, `--fps-wait --fps-seconds 8`):
- **Chair (27.5 ms)**: `--outside off` 19.5 ms (room only); `--tree-draw off` 23.9 ms (−3.6 ms maple); `--tree-leaf-mesh card` 26.4 ms (−1.1 ms vs 78-vert `fan`); `--grove off` 25.4 ms (−2.1 ms all park/oak/near-ground); `--oak splat,0` 26.9 ms (−0.6 ms oak leaves); `--aa off` 23.2 ms (−4.3 ms 4× MSAA).
- **Outside (24.4 ms)**: `--grove off --tree-draw off` 13.4 ms (sky/lawn/lake/post); `--tree-draw off` 16.8 ms (−7.6 ms maple); `--tree-leaf-mesh card` 18.8 ms (−5.6 ms vs 78-vert `fan`); `--grove off` 15.4 ms (−9.0 ms park/oak/near-ground); `--oak splat,0` 21.5 ms (−2.9 ms oak leaves); `--aa off` 18.0 ms (−6.4 ms 4× MSAA).

### Step 4b (2026-12-03, Mac, headless 3200 × 2000, `--light physical --season autumn --woods ours --fps-wait --fps-seconds 10`, 2 alternated A/B rounds, steady-state median ms/frame)

| View | Flags | Baseline | Step 1 | Step 2 | Step 3 | Step 4 (A) | Step 4b (B) | Delta vs Step 4 | Delta vs Baseline |
|---|---|---|---|---|---|---|---|---|---|
| Chair | `--view table-window` | 59.2 ms | 43.1 ms | 42.7 ms | 39.8 ms | 28.70 ms | 25.45 ms | −3.25 ms (−11.3%) | −33.75 ms (−57.0%) |
| Window close-up | `--plan-eye 4.5,6.2,1.6 --plan-at 4.5,40,2.2 --fov 55` | 57.1 ms | 44.2 ms | 43.3 ms | 38.3 ms | 27.00 ms | 25.85 ms | −1.15 ms (−4.3%) | −31.25 ms (−54.7%) |
| Outside | `--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70` | 68.9 ms | 64.6 ms | 52.9 ms | 31.5 ms | 19.70 ms | 17.80 ms | −1.90 ms (−9.6%) | −51.10 ms (−74.2%) |

Changes and counts:
- Foreground maple (81,828 tube tris, 49,064 ribbon tris, 36,426 leaves): added 6-triangle / 18-vertex bent `LEAF_MESH_BLADE` (5 lobes + stalk hugging the atlas silhouette with full 5-lobe 3D bend and twist) as the high-tier default, cutting maple leaf geometry 4.33× (947k → 219k tris; 2.84 M → 656k verts).
- Near-ground 3D foliage: trimmed grass tufts from 6 blades (54v) to 4 fuller blades (36v, width 0.145) and trimmed mid-distance density (10,552 → ~6,200 tufts; 190k → 74k tris, 2.55× fewer verts & `near_sun` vertex fetches); replaced 24v / 8-tri 2×2 curled fallen leaves with 12v / 4-tri center-fans (25.6k → 12.8k tris, 2× fewer verts & fetches).
- Before/after full shots and 100%/300% crops appended to `build/notes/task137/index.html`.
- Follow-up (2026-12-03, 2-round A/B vs `518c7118`): reverted 4-blade fuller grass (measured ~0 ms saving) back to original 6-blade fine grass (10,552 tufts) with 3×3 frustum + windowsill/window-opening sector culling (`near_sector_visible`), and anchored maple leaf stalks (`0.42..0.60`) + outward-droop `tilt_way` (`±57°`, `MOST_TILT = 72°`): Chair **25.50 ms** (−0.80 ms vs `518c7118`), Window close-up **26.10 ms** (+0.55 ms), Outside **18.90 ms** (−0.15 ms).
- Visibility-culling follow-up (2026-12-03, 2-round alternated A/B vs `d311ad2b`, 3200 × 2000): added whole-outside window-frustum gate (`outside_visible`), whole-oak AABB + inner/outer window-portal cull (`oak_visible`, 5-plane frustum for `tree_clip`), 4×2 foreground maple leaf sector culling (`tree_sector_visible`, 8 wind-padded storage buffers keeping unculled `g.tree.leaves` for shadow/card bakes), and room-zone frustum culling (`floor_in_frustum`, 5 spatial zones per opaque room group, plus glass/lace AABB culls) across both `draughts` and `draughts_ngfx`:
  - Chair (`--view table-window`): 26.95 → **25.68 ms** (−1.27 ms, −4.7%)
  - Window close-up (`--plan-eye 4.5,6.2,1.6 --plan-at 4.5,40,2.2 --fov 55`): 26.12 → **26.10 ms** (−0.02 ms, −0.1%)
  - Outside (`--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70`): 18.82 → **18.17 ms** (−0.65 ms, −3.5%)
  - Hall facing away (`--plan-eye 4.5,5.0,1.6 --plan-at 4.5,0.0,1.5`): 26.02 → **25.60 ms** (−0.42 ms, −1.6%)
  - Side window (`--plan-eye 1.5,5.5,1.6 --plan-at 1.5,40,2.0 --fov 55`): 23.75 → **22.92 ms** (−0.83 ms, −3.5%)
  - Corner (`--plan-eye 8.4,0.6,1.6 --plan-at 2.0,5.0,0.5`): 25.43 → **25.07 ms** (−0.35 ms, −1.4%)
  - Pixel parity (`--tree-wind off`): Side window byte-identical (max 0); Room, Corner, Hall 0 px > 8 (max 1–3); Chair/Window/Outside 1–4 single-pixel leaf depth-ties > 32. Appended to `build/notes/task137/index.html`.
