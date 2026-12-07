# 146: Glazed bookcase reflections, mahogany material, and architectural detail

Status: todo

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
