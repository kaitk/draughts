# 146: Glazed bookcase reflections, mahogany material, and architectural detail

Status: in-progress

Follow-up to tasks 131, 137, 138, and 139 on the corner glazed mahogany bookcase. Visual
review of the case in the room turned up four concrete issues: overly simple reflections
(no outside view or curtains in the probe / glass), mirror-shiny glass and mahogany with
too-perfect Rorschach veneer symmetry, strange double-keyhole upper door hardware, and
heavily aliasing, plain side pilasters.

## Goals

1. **Richer room reflection probe and era-appropriate bookcase glass**
   - `refl_pass` (`src/render3d/render3d_gpu.goose`, `src/render3d/render3d.goose`)
     currently renders six `128×128` faces into a `256×256` octahedral map from a single
     probe at room center (`REFL_HEIGHT = 1.0` m) with no outside view (`// No view out`).
     Raise probe resolution (e.g. `REFL_FACE = 256`, `REFL_SIZE = 512`, or evaluate a
     corner/furniture probe if room-center parallax still distorts the bookcase glass)
     and ensure the outside view, curtains/drapes, and sitting group are represented in
     reflections rather than omitted.
   - Fix `case_glass_seen` (`src/render3d/shaders/room.goose`): stop overwriting window
     openings with a single flat `lace_light.rgb` rectangle, which wipes out the lace
     curtains and shows no sky gradient or trees. Sample `outside_map` and `refl_lace`
     (or the enriched probe) cleanly so windows reflect curtains and the outside view.
   - Upgrade `CASE_GLASS` (`src/render3d/shaders/room.goose`) to share task 137's calm
     c. 1900 hand-blown cylinder-glass waviness (`glass_wave_normal` at gentler interior
     pane amplitude) and subtle bead/corner dust film, and reduce excessive grazing /
     window shininess so the glass reads naturally without washing out the books behind it.

2. **Natural mahogany veneer and restrained French-polish sheen**
   - Break the identical Rorschach symmetry in `BAKE_CASE` (`src/render3d/shaders/bake.goose`)
     and `mahogany()` (`src/render3d/shaders/room.goose`). Right now one half-leaf is
     baked and mathematically mirrored (`abs(d)`) identically on both lower doors and both
     drawers. Use asymmetric flitch variation (breaking exact mirroring across the seam,
     distinct leaves/offsets per door and drawer, softer dark chevron contrast) — and
     optionally study or sample reference/scanned antique mahogany furniture (as in
     `design/manor/scans/`).
   - Tone down the French-polish clearcoat from piano-lacquer mirror (`coat_w = 1.0`,
     `coat_r = 0.08`, `ar_env` down to `0.004`) to aged satin-gloss mahogany
     (`coat_w ~ 0.55–0.75`, `coat_r ~ 0.16–0.22`), so the side facing the white door shows
     a soft warm sheen instead of a crisp bright mirror reflection.

3. **Anti-aliased, more interesting side pilasters**
   - `FLUTED` (`src/model3d/glazed_case.goose`) packs three flutes and 24 vertical strips
     (down to 0.8 mm wide) into a 40 mm pilaster, causing heavy shimmer on any camera
     motion despite `walnut_normal`, while `pilaster()`'s stacked boxes look plain.
   - Replace the sub-pixel flutes with wider, cleaner c. 1880–1900 architectural pilasters
     (e.g. 55–65 mm wide with a recessed moulded panel, chamfered edges, moulded capital
     and plinth, and optional carved corbel/bracket under the cornice or subtle brass /
     ebony inlay; or bake any fluting into a mipmapped normal + AO map instead of 0.8 mm
     triangles).

4. **Period-correct upper door lock hardware**
   - Keep key-as-pull on the upper glazed doors (era-appropriate for c. 1870–1910
     European/Baltic bookcases), but fix `glazed_upper()` (`src/model3d/glazed_case.goose`):
     use a **single** escutcheon + keyhole on the active (right) door only (no duplicate
     keyhole on the passive left door), lower it from `ky = 1.55` m to comfortable hand
     height (~1.28–1.35 m), and give the turned key bow clearer silhouette/readability.

## Acceptance criteria

- [ ] Bookcase glass reflections show the curtains/drapes, room furniture, and outside
      gradient/trees rather than flat white rectangles, with calm c. 1900 cylinder-glass
      waviness and restrained shininess.
- [ ] Lower doors and drawers no longer show identical mathematically mirrored Rorschach
      mahogany chevrons; veneer reads organically and naturally up close and from the room.
- [ ] Mahogany clearcoat reflects the white door and windows as an aged French-polish
      satin sheen rather than a crisp mirror.
- [ ] Side pilasters read with richer architectural detail and show no noticeable motion
      shimmer (`build/glazed-mahogany/motion.sh` + `flicker.py` measured before/after).
- [ ] Upper glazed doors have a single lock/escutcheon on the active door at natural hand
      height (~1.28–1.35 m) with a readable turned key.
- [ ] Before/after shots, motion-shimmer numbers, and frame/bake cost recorded here;
      `scripts/test.sh ui` passes (gfx and ngfx) and visual review on Mac (and tablet).

## Pass 1: reflections and the case's glass (2026-12-08)

Goal 1 only, on branch `case-reflections`; shots and crops in `build/notes/case-reflections/`
(`build/case-reflections/shots.sh EXE TAG [NAMES]` in the worktree, `crops.sh`).

Views, all `--light physical --season autumn --woods ours --shot-frame 30`, on screen (the park
drawn), 1920 × 1200 (`--size 960x600`) but the close-up's 816 × 1088:

- front `--plan-eye 3.6,5.56,1.45 --plan-at 0.0,5.76,1.3 --fov 50`
- close `--plan-eye 3.2,5.66,1.3 --plan-at 0,5.83,1.25 --fov 48`
- corner `--plan-eye 8.4,0.6,1.6 --plan-at 2.0,5.0,0.5`
- angled, the upper glass from the room's middle, windows 1 and 2 and their lace in it:
  `--plan-eye 3.0,4.2,1.5 --plan-at 0.3,6.0,1.6 --fov 40`
- group, from by the window wall, the sitting group in the glass (no one view holds both:
  the windows reflect toward +y, the sitting group toward -y):
  `--plan-eye 2.4,6.6,1.5 --plan-at 0.3,5.6,1.55 --fov 40`

What changed (each switchable, at the start, so it shows alone):

- The probe's views 256 texels a side, its map 512 (`render3d::refl_face`, `--refl-face 128`
  as before). Its contents were already complete: a dump of the map as a panorama shows the
  lace, the games table with its chairs, the sitting group, the glazed case, the bookcases and
  the doors; behind the windows' glass it is black, by the 2026-11-29 decision (the view out
  is added where a lookup reaches the glass). So nothing was added to the probe.
- `case_glass_seen` under the physical light: the view out from `outside_map` between the
  casements' members, through both panes at the ray's incidence, and the lace panels before it
  (cloth from the map, 0.59 of what's behind through), in place of `lace_light`'s flat colour
  (`--case-glass 0,1` as before).
- `CASE_GLASS` under the physical light: `glass_wave_normal` at 0.25 of the windows' swell
  (0.5 showed the windows as broad S-curves), `glass_dust_factors` at 0.3 of the outer panes'
  dust, the faces' reflection at 0.8 of their Fresnel and at most 0.4 (`--case-glass 1,0` as
  before). `--case-glass 0,0 --refl-face 128` reproduces the old build byte for byte
  (headless, the angled view).

Numbers (the Mac, 2026-12-08):

| | before | after |
|---|---|---|
| refl bake, median of the shots' bake lines (with the pipelines' making) | 10.7 ms (8.5–22.1, 11 runs) | 11.9 ms (8.0–14.2, 8 runs) |
| reflection textures (`refl_src` and `refl_map` RGBA16F, 6 levels, a view's colour and depth) | 1,561,600 bytes | 6,246,400 bytes |
| front view (`mac_room_bench.py --views case`, 3840 × 2160, 2 rounds) | 31.80 ms (±0.10) | 31.50 ms (±0.15) |

The frame's −0.30 ms is at the bench's noise (0.3 ms); another session's builds had just ended
(load average 17). The bake times overlap: the GPU work they add is under the runs' spread.

The windows' reflection in the angled view, linear light (`--tone-probe 0.25`), left pane:
0.029 before, 0.158 after (5.4×); the books behind 0.004; the window seen straight, its upper
sash's sky 0.42 and the lace over it 0.66. In the shot's sRGB the same patch went from 73 to
143 on average; the glass alone took it from 73 to 66. The view out is `outside_map`'s 5° grid,
so it reads as a gradient: the trees aren't resolved in the reflection.

`scripts/test.sh ui` with NGFX set: passed (99 tests, both apps checked).
