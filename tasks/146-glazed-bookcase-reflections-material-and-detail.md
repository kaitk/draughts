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

- [x] Bookcase glass reflections show the curtains/drapes, room furniture, and outside
      gradient/trees rather than flat white rectangles, with calm c. 1900 cylinder-glass
      waviness and restrained shininess.
- [x] Lower doors and drawers no longer show identical mathematically mirrored Rorschach
      mahogany chevrons; veneer reads organically and naturally up close and from the room.
- [ ] Mahogany clearcoat reflects the white door and windows as an aged French-polish
      satin sheen rather than a crisp mirror.
- [x] Side pilasters read with richer architectural detail and show no noticeable motion
      shimmer (`build/glazed-mahogany/motion.sh` + `flicker.py` measured before/after).
- [x] Upper glazed doors have a single lock/escutcheon on the active door at natural hand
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

### Round 2 (2026-12-08)

The user's four points on round 1's shots: the windows' reflection milky (0.158 against the
window's 0.42), the glass too wavy (bars as S-curves, rippling curtains), the lace washed out,
and no trees or sky in the view out. Shots, crops and the units' measurement in
`build/notes/case-reflections/` (each view before, round 1 and round 2); round 2's tuner and
scripts in the worktree's `build/case-reflections/r2/` (`batch1.sh`, `batch2.sh`, `probe.sh`,
`patch.py`).

The cause of the brightness, measured along the same rays in scratch builds (the case's glass
drawing what each source holds along the eye's ray, against the window seen straight that
way): `outside_map` is the bake's light from outside (`room_light::sky_along`), while the
window shows the park's pictures at the view out's exposure, which `--light physical` sets with
`PHYSICAL_OUTSIDE_SCALE` 0.105. `outside_map` read 14 times the window over the trees, 4.5 times
over the lawn, 8.1 times over the middle 500 × 400 px. At the measured pixel the Fresnel weight
was 0.0617 (0.8 of the two faces' Schlick at about 34°; the 0.4 cap didn't act), and
`case_glass_seen` returned 2.41, 5.6 times the window's sky.

What changed (each switchable at run time, `--case-look ROLLS,SEAT,DUST,VIEW` and `--case-refl
SHARE,MOST`; `--case-look 0.25,0.25,0.3,0 --case-refl 0.8,0.4` is round 1, its probe
patch the same 0.1548):

- The view out in the reflection comes from the park's own pictures: `pano_pass` draws the view
  out (sky, park ground, grove and cards, tree card; not the 3D oak and maple) from the room's
  probe in six 256 views into a 512 octahedral map in the room's units (`outside_pano`, 2.1 MB,
  `--pano-face N`), again only when the view out, its light or the park's parts change. The
  faces reflect their full Fresnel (round 1's 0.8 had held back the too-bright view).
- Drawn plate glass: `glass_wave_normal` takes the tilt-and-bow and the rolls' shares apart; the
  case's rolls 0.04, tilt and bow 0.25, its inner panes' dust 0.2 (was 0.3).
- The lace by its pattern (its cover the map's light over its mean nearby) was tried and
  dropped: it drew the folds' edges in the left pane as dark zigzags. The lace lets 0.59
  through, as in round 1.

Numbers (the Mac):

| | before | round 1 | round 2 |
|---|---|---|---|
| angled view, left pane's window patch, linear (tone probe 0.25) | 0.029 | 0.155 | 0.0332 |
| over the window's sky seen straight (upper lights, 0.43) | 7% | 36% | 7.7% |
| panorama's draw | | | 3.58 ms (median of 6, 3.44–3.96) |
| reflection textures | 1,561,600 B | 6,246,400 B | 8,343,552 B |
| case view, 3840 × 2160, `mac_room_bench` 2 rounds | | 25.50 ms | 25.45 ms (±0.05) |

The 7.7% is the two faces' Schlick Fresnel at the pixel's 34° (0.0767) times what the glass
reflects there (0.371, 0.86 of the window's sky); at 45° Schlick gives 8.1%. The user asked for
10–15%; that would need `--case-refl` 1.3–2, so it stays at 1 pending their call. The wavy lines
still in the left pane in the angled view stay with the glass flat (`--case-look 0,0,0.2,1`):
they are the lace's folds as the map holds them. A 1024 panorama (`--pano-face 512`, 8.4 MB)
showed little more in the window's patch.

`scripts/test.sh ui` with NGFX set: passed (99 tests, both apps checked and their shaders compiled).

Closed (the user, 2026-12-08): the reflection stays at the physical value (`--case-refl 1`), the
lace cover is dropped (the left pane as `angled-l-r2view.png`), and the 3D oak and maple stay out
of `outside_pano`. Goal 1 is done; Pass 2 (goals 2 to 4) is next.

## Pass 1 follow-up: antialiased reflections (2026-12-08)

On branch `case-refl-aa`, from `room-light` at 5ffbad3d. The lace before the black window
holes and the casements' bars in the case's glass showed as bead chains and diamond steps.
The octahedral map lays the room's upright edges near the horizon along its diagonals, the
pack took one tap a texel from the views, and the glass magnified the map with one bilinear
tap. Shots, crops and the page at the top of `build/notes/case-reflections/index.html`; the
worktree's `build/aa/` holds the tuners (`before-light_tune`, `final-light_tune`),
`shots.sh EXE TAG [NAMES]` (headless 1920 × 1200: front, angled and group as above, and
close, corner, side, room, low, down, downl), `batch1.sh`, `batch2.sh`, `cmp.sh`, `page.py`.

What changed (each switchable at the start):

- The bake: each map texel takes the views at four places on a rotated grid, each from the
  view whose cube face holds its direction, a quarter each, added across the six views
  (`REFL_PACK4_FRAG`; `--refl-taps 1` the old tap). The panorama packs the same way.
- The sizes: views 1024 and map 1024 (`--refl-face`, `--refl-size`, decoupled; were 256
  and 512); the panorama's views 512 into its 512 map (`--pano-face`, `--pano-size`; were
  256 and 512). The map keeps six levels, so the roughness on each level and every
  lookup's level stay; `refl_src` takes a seventh (16 × 16) for the filter's two roughest
  levels.
- The glass: its two sharp lookups (the room's box, the lace panel) read level 0 by a cubic
  B-spline in four bilinear taps and level 1 bilinear at the old lod 0.3
  (`case_refl_sharp`; `--case-sharp 0` the old tap). A Catmull-Rom clamped at 0 (nine taps)
  kept the beads and rang dark beside the lace (`angled-l` crops); removed.

`--refl-face 256 --refl-size 512 --pano-face 256 --pano-size 512 --refl-taps 1 --case-sharp
0` reproduces 5ffbad3d: front and group byte for byte with `--motes 0`, the angled view but
along the room's corner line (x 1547 to 1621), where two runs of 5ffbad3d differ by up to 21
levels in about 330 pixels too.

Each fix alone (crops on the page): the 1024 map alone resolves the sitting group's chair but
keeps the lace's beads; the bake alone or the cubic alone smooths the beads but leaves the
chair blurred; all three give a straight lace band and the chair's cover's pattern.

The map's outer edge: a scratch build marked the pixels whose B-spline footprint crosses it.
None in front, angled, group, close, corner, side, room or low; 6 in `down` (2.7 m up looking
down, the floor straight below the probe along the world's axes), where the clamped edge
shows nothing. Left clamped.

Numbers (the Mac, under load: other sessions rendering, load average 5 to 15):

| | before | after |
|---|---|---|
| the room's reflection's bake, median of 6 interleaved angled shots | 13.0 ms (12.8–15.6) | 25.3 ms (24.5–37.3) |
| the panorama's draw, the same runs | 1.76 ms (1.41–2.19) | 1.94 ms (1.90–1.98) |
| reflection textures that stay (refl_map and refl_src RGBA16F; the views' colour and depth, 10.5 MB, are made for a bake and released after it) | 6,246,400 B with its views | 22,366,208 B |
| the panorama (its views 0.66 MB before, 2.6 MB after, released after the draw) | 2,097,152 B | 2,097,152 B |
| case view, 3840 × 2160, `mac_room_bench` 3 rounds | 29.40 ms (±0.25) | 29.80 ms (±0.15) |
| the same, after with `--case-sharp 0` against after | 29.67 ms (±0.45) | 29.60 ms (±0.75) |

The frame's +0.40 ms is near the bench's noise under load; the cubic itself costs nothing
measurable. Outside the case the new map moves the rough surfaces by at most 20–21 levels in
3–81 pixels a view, the runs' own noise. On the case's own wood up to 44 levels in 450–730
pixels a view: the satin coat (0.17) reads the first levels, and the window's streak on the
doors' stiles is narrower than the old map's texels drew it.

The probe exists only under the physical light on the desktop tier (`refl_shown` needs the
coat and SSAO, which the phone tier turns off) and not on ngfx: the phone tier is unchanged.

The views (`refl_face`, `refl_depth`) are made at the start of `refl_pass` and released at
its end, as the panorama's are (`pano_pass` now always makes its own), so 22,366,208 B stay
resident, not 32,851,968 B; `refl_bytes()` counts that. Front and group shots are byte for byte
the same as before the change, the angled one differs by 2 to 3 pixels, as two runs of the same
build do. The bake line, Mac under load (other sessions rendering): 26 to 36 ms warm, in place of 25
(the views' creation and release inside it); the first bake of a process 6 s, shader compiling.

The user's calls: the stiles' narrower window streak is kept (it looks cleaner and subtler),
and the map's edge clamp is left as is. No quiet-machine timings.

`scripts/test.sh ui` with NGFX set: passed (100 tests, both apps checked and their shaders compiled).

## Pass 2: pilasters and upper lock (2026-12-08)

Goals 3 and 4, on branch `case-pass2`; shots, crops and the page in `build/notes/case-pass2/`
(`index.html`), the scripts in the worktree's `build/case-pass2/`: `shots.sh EXE TAG [NAMES]`,
`motion.sh EXE TAG [SCALE]`, `flick.sh TAG BOXES`, `crops.sh TAGS`, `page.py`; the tuner before
in `build/case-pass2/before/light_tune` (also the 4K bench's before).

Views, all `--light physical --season autumn --woods ours --shot-frame 30`, on screen, sizes in
points (the shots twice that): front and close as pass 1, and

- lower, the base's doors and drawers straight on, 960x600:
  `--plan-eye 1.75,5.83,0.55 --plan-at 0.0,5.83,0.5 --fov 45`
- side, the side toward the salon door at a slant from the room, 960x600:
  `--plan-eye 3.2,3.6,1.5 --plan-at 0.3,5.3,1.3 --fov 34`
- pilaster, the window side's upper pilaster whole, 500x900:
  `--plan-eye 1.6,6.32,1.64 --plan-at 0.42,6.51,1.64 --fov 62`
- piltop, its capital under the frieze and cornice, 600x600:
  `--plan-eye 1.05,6.2,2.05 --plan-at 0.42,6.51,2.3 --fov 32`
- pilfoot, the base pilaster's capital, the ledge and the upper one's foot, 600x600:
  `--plan-eye 1.05,6.2,1.15 --plan-at 0.45,6.51,0.9 --fov 32`
- lock, the upper doors' meeting from 1.2 to 1.65 m, 960x600:
  `--plan-eye 1.25,5.62,1.45 --plan-at 0.42,5.83,1.42 --fov 30`

The side view shows the side's polish nearly black: the room's probe, looked up from the
room's middle along the side's reflection, doesn't meet the salon door there.

What changed (`src/model3d/glazed_case.goose`):

- The pilasters, both storeys': 60 mm wide (from 40), 8 mm in from the case's side, 12 mm proud
  (from 8). The shaft is one board, its grain up: the arrises chamfered 6 mm, a 9 mm fillet each
  side of a panel sunk 4.8 mm behind a 5.5 mm cove, stopped 50 mm short of the shaft's ends. The
  foot (53 mm: a block 4 mm proud, a torus 6 mm proud, a fillet, a cavetto) and the capital
  (45 mm: a bead, the neck, an ovolo, a square abacus 8 mm proud) are swept round the front and
  both sides as the plinth is (`profiled`). The 8 mm strip of the case's front beside each is
  drawn. No corbel or frieze block: the capital meets the frieze as before. In the front view at
  1920 wide (0.45 px a millimetre) the narrowest features, the chamfer and the cove, are 2.5 to
  2.7 px across; the old flutes' facets were 0.4 to 1 px.
- The doors, drawers and frame start `PILASTER_SPAN` (68 mm) in from each side, 28 mm more than
  before: the upper panes and the lower doors and drawers 28 mm narrower each. `GLAZED_PANE`'s
  outer edge in `ROOM_FRAG` follows (0.5953 to 0.5673; `test/model3d/glazed.goose` checks it).
- The pilasters' backs run 4 mm into the case (`PILASTER_BURY`). Flush, the foot's corners lay on
  the plinth moulding's top edge beside a sliver of it, and `mesh_close` split that triangle and
  rejoined it for ever (the build ran out of its 2 GB data stack).
- The lock: one long escutcheon on the right door's meeting stile, the active door as one faces
  the case (`right_low` picks the low-s door when s runs to the viewer's left); none on the left
  door. The keyhole at 1.32 m (from 1.55): in the asked 1.28 to 1.35, a standing hand's height,
  and its plate (1.27 to 1.37 m) clears the first shelf's top behind the glass (1.264 m) instead
  of standing across its line. The stile runs the doors' whole height with no glazing bar, its
  bottom rail ends at 0.98 m, so nothing moved.
- The key rests as a key does, bit down: a shank turned on eight sides, 16 mm out of the plate
  with a collar 7 mm across, and an oval bow (centre line 18 × 24 mm, its rod 3.6 mm) upright on
  its end in the plane of the shank and the bit, where the old ring hung flat against the plate.
  `brass_tube` takes the bow's plane (`across`), so its rings don't flip as its tangent turns.

Triangles (`test/model3d/glazed.goose`, after `mesh_close`): the case without its books 3,218
before, 3,988 after; the shell 106,406 with the books before, 107,176 after (the corners' map
holds 131,072). By the pieces as built, before `mesh_close`'s splits (76 more): the four
pilasters 352 to 952 (238 each: foot and capital 78 each, the edges 36, the panel 42, the face
4), the strips beside them 8, the lock 332 to 418.

Flicker, the front view at 1600 × 1000 headless, the eye stepped 0.5 mm eight times (about a
quarter pixel at the case), the mean change of luminance between frames and its 99th percentile
(sRGB levels); native and 3× supersampled. The boxes sit on each pilaster's shaft: before on the
40 mm ones, after re-placed on the 60 mm ones (the before series measured in the new boxes too):

| box | before | before, new box | after | before 3× | after 3× |
|---|---|---|---|---|---|
| upper, window side (`pil-l`) | 0.38 / 6.2 | 0.31 / 5.0 | 0.15 / 2.6 | 0.37 / 2.9 | 0.13 / 2.2 |
| upper, far side (`pil-r`) | 0.52 / 9.7 | 0.41 / 7.1 | 0.36 / 6.3 | 0.94 / 8.0 | 0.52 / 7.4 |
| base, window side (`base-l`) | 0.12 / 1.9 | 0.13 / 1.8 | 0.06 / 0.9 | 0.11 / 0.9 | 0.07 / 0.7 |
| base, far side (`base-r`) | 0.30 / 2.4 | 0.27 / 2.4 | 0.18 / 2.3 | 0.29 / 2.6 | 0.19 / 1.7 |
| a lower door's field (control) | 0.05 / 0.7 | | 0.05 / 0.7 | 0.08 / 0.4 | 0.08 / 0.4 |
| the wallpaper (control) | 0.11 / 0.9 | | 0.11 / 0.9 | 0.17 / 1.0 | 0.17 / 1.0 |

Native now changes no more than the supersampled picture on every pilaster, where the old
flutes' did (9.7 against 8.0). What is left on the far upper pilaster is one highlight along its
panel's outer cove (columns 997 to 999, up to 1.4 levels a step), which the 3× picture has too.

`scripts/test.sh ui` with NGFX set: passed (100 tests, both apps checked and their shaders
compiled), with `books.out` and `glazed.out` taking the new triangle counts.

Open, for the mahogany pass (`ROOM_FRAG`'s `mahogany_age`, not changed here): its hands' wear
still sits where the old hardware was, on both meeting stiles at 1.55 m, where the lock is now
on the right one at 1.32 m (`KEY_HEIGHT`, `KEY_ALONG` from the middle, 34.5 mm); and its drawers'
bails and keyholes at 0.351 m from the middle, where the narrower drawers put them at 0.337 m.
The arris wear marks the new chamfers in the front view as gold flecks along the window side's
upper pilaster. The pilasters' foot and capital stand 3.5 mm over the doors' hinge stiles, as
the old capitals did.

The lock centred on the right meeting stile's wood: `KEY_ALONG` 28.6 mm from the middle (was 34.5),
halfway from the astragal's edge to where the sticking's round turns down (`GLAZE_P[2]`); in the
`lock` view's 300% crop (`lock-low-after2`) 75 px of wood left of the plate and 76 right.

## Pass 2: mahogany veneer and coat (2026-12-08)

Goal 2, on branch `case-mahogany`. Shots in `build/notes/case-pass2/shots/`
(`{front,close,lower,side,bay,room}-{before,after}-mahogany.png`, the case-reflections views
plus `bay`, the lower doors square on from 1.15 m, and `room`, the case from the room's far
side); 300% crops in `build/notes/case-pass2/img/` (`lower-seam`, `lower-drawer`,
`lower-sheen`, `side-ledge`, `bay-seam`, each before, after and `-mahogany-cmp`, and
`room-case-mahogany-cmp.png`). The worktree's `build/case-mahogany/` holds the tuners
(`before-light_tune`, `after-light_tune`), `shots.sh` and `crops.sh`.

What changed (switchable at run time; `--case-veneer 0 --case-polish 1,0.08,0.03,1` is the
old case, the lower view within 2 pixels by 2 levels, the others at the reruns' noise):

- Each door and drawer reads the half leaf from a place and at a scale of its own
  (`CASE_LEAVES` in `ROOM_FRAG`, by the field's seam; `veneer_map` numbers the seams in the
  order the fields are made). The left leaf of each pair is a little narrower and lower and
  wanders by a few millimetres, so the broad figure mirrors and the streaks don't; it is
  turned over (fibres leaning the other way, one leaf lighter) and has streaks of its own
  from the atlas's fourth channel.
- The figure: the broad dark chevrons softer, finer feathers between them, the darks easing
  into a deep red-brown instead of clipping to near-black (`--case-veneer`, the bake's
  `light_fig.z`).
- A door's top no longer reads past the leaf into the ribbon tile (the left door's top 2 cm
  showed a band); the old read keeps that fault.
- The coat 0.7, 0.17 (`--case-polish`, was 1, 0.08). Looked at 0.08, 0.13, 0.16, 0.17, 0.19
  and 0.22: up to 0.13 the windows' reflection on the right door and the upper doors' bottom
  rail breaks into crisp blotches, from 0.19 the sheen is all but gone; at 0.17 the window
  stays a soft warm glow. The weight is a thin shellac after a century.

Numbers (the Mac; the close view's lower door, sRGB luminance):

| | reference photo | before | after |
|---|---|---|---|
| mean | 0.248 | 0.247 | 0.242 |
| spread (sd over mean) | 0.501 | 0.463 | 0.492 |
| fine detail (high-pass sd over mean) | 0.314 | 0.134 | 0.204 |
| darkest 5% over mean | 0.56 | 0.28 | 0.29 |
| case bake, median of 6 shots | | 9.0 ms (6.4–10.1) | 9.2 ms (6.8–17.0) |

The atlas keeps its size; the bake still writes 13,981,000 B. The bake times were
read while the other session rendered; the first shot after a build takes about 200 ms,
compiling the pipeline. No frame timing.

Still weak: the four fields come from one baked leaf, so up close their feathers are
recognisably kin; the light-dark step at each seam may read a little strong; the darkest
5% stay well under the reference's (the spread moved into the feathers, it didn't drop).
The coat shows little in most views because the room it reflects is dark; the ledge's round
lip still draws the window as a bright line. No white door shows in the mahogany in any of
the views (the side's reflection is mostly the wall the case stands against).

`scripts/test.sh ui` with NGFX set: passed (100 tests, both apps checked and their shaders
compiled).

### Round 2 (2026-12-08)

A blind review judged the pass better on the veneer, the sheen and from the room, and left
four points. Shots as `NAME-after2-mahogany.png`; crops before, after and after2 side by
side as `img/NAME-mahogany2-cmp.png` (`lower-seam`, `lower-drawer`, `lower-sheen`,
`side-ledge`, `bay-seam`, `bay-drawer-end`). Found by switching each part off in scratch
builds.

- The seam: the two leaves' differences began at the joint, so the stripes broke there,
  and the turned leaf's fibres reversed the chatoyance, a strong step. Now they meet stripe
  for stripe and drift apart over 8 cm; the turned leaf only 4% lighter or darker whole.
- The arcs over the panels and the drawers' ends: the own streaks followed the blend of the
  chevrons' and the flame's lines, which curves across both as concentric arcs. They and the
  fibres now crossfade two sets of lines; the flame's waver is two thirds (the marble).
- The blocks at the stile's foot and on the upper doors' bottom rail: the polish's
  undulations, a few thousandths of slope, stored at 8 bits, so every texel's slope was one
  step either way and the room's reflection jumped between texels along an edge. Kept 8
  times steeper in the atlas.
- The ledge's line: the coat reflecting the window on the lip's upright facet (off with the
  coat's reflection, dimmed by weight or roughness for the whole case). The round is a few
  flat facets, so the arrises' wear can't find it; more wear on the slanted facets and the
  tops was tried and changed nothing there, so it was dropped. Smoothing the profile's
  normals in the model would be the fix.

| close view, lower door | reference | before | after | after2 |
|---|---|---|---|---|
| mean sRGB | 0.248 | 0.247 | 0.242 | 0.235 |
| spread | 0.501 | 0.463 | 0.492 | 0.390 |
| fine detail | 0.314 | 0.134 | 0.204 | 0.155 |
| darkest 5% over mean | 0.56 | 0.28 | 0.29 | 0.31 |

The bake 7.0 to 10.6 ms over the six shots, 13,981,000 B. `--case-veneer 0 --case-polish
1,0.08,0.03,1` matches the before shots pixel for pixel (lower, bay).

`scripts/test.sh ui` with NGFX set: passed (100 tests).

### Combined with the pilasters and the lock (2026-12-08)

`case-mahogany` rebased onto `case-pass2` (the panelled pilasters, the one lock, centred on
the right meeting stile at 28.6 mm from the middle). The wear where hands go now reads the
hardware's places from the model (`GLAZED_HANDS`, `room_shell::glazed_hands_numbers`,
checked by `test/model3d/glazed.goose`): round the lock at 1.32 m, mostly on the right
door's stile (was both meeting stiles at 1.55 m); the base's keyhole on the right door
only; the drawers' bails and keyholes at 0.337 m (was 0.351). The arrises' paler worn wood
is milder (1.3 times, from 1.6, in fewer patches), which took the gold flecks off the
pilasters' chamfers (`img/pilaster-chamfer-combined-cmp.png`, the `pilaster` view's
`-after` and `-combined`). All the views as `NAME-combined.png` (this pass's six and the
pilaster pass's `pilaster`, `piltop`, `pilfoot`, `lock`). `scripts/test.sh ui` with NGFX set: passed (100 tests).

### The ledge's lip (2026-12-08)

The lip was a few long facets, and the coat drew the window on its upright one as a crisp,
cold line. `GLAZED_LEDGE_P`'s lip is now half an ellipse (1.1 cm out, 2 cm down and 2.2 cm
up from its front at 3.3 cm), a point every 15°, so `sweep`'s shared normals roll evenly; its
silhouette is within about 1 mm of the old one, 30 triangles more. In the `side` view
(columns 400 to 640 of the ledge, sRGB luminance) the line's peak stays the window's in the
coat, 125.7 mean over the columns before and 123.7 after (141 at most both), and its edges
soften: the largest one-row step 44.7 to 38.8, its height at half the peak 5.7 to 6.5 rows.
Up close (`pilfoot`) the highlight rolls over the round instead of stopping at the facets'
edges (`img/pilfoot-ledge-lip-cmp.png`, `img/side-ledge-lip-cmp.png`: before, facets, final).

### Final numbers (2026-12-08)

The pass's page is `build/notes/case-pass2/index.html`: per goal, before (ec10ee58) and
final (8d18d4ec) full shots and 300% crops, as `NAME-final.png` and `img/NAME-final.png`
(headless at the on-screen shots' pixels, which matched an on-screen shot within 14 levels
in 11 pixels). The worktree's `build/case-mahogany/` holds the final tuner, `shots-headless.sh`,
`crops-final.sh` and `page-final.py`.

Flicker, as the pilaster pass measured it, in its new boxes (mean / 99th percentile, sRGB
levels):

| box | before | pilasters | final | before 3× | pilasters 3× | final 3× |
|---|---|---|---|---|---|---|
| `pil-l` | 0.31 / 5.0 | 0.15 / 2.6 | 0.13 / 2.1 | 0.26 / 2.5 | 0.13 / 2.2 | 0.11 / 1.9 |
| `pil-r` | 0.41 / 7.1 | 0.36 / 6.3 | 0.28 / 4.6 | 0.68 / 7.2 | 0.52 / 7.4 | 0.41 / 6.0 |
| `base-l` | 0.13 / 1.8 | 0.06 / 0.9 | 0.06 / 0.9 | 0.12 / 1.0 | 0.07 / 0.7 | 0.06 / 0.7 |
| `base-r` | 0.27 / 2.4 | 0.18 / 2.3 | 0.19 / 2.6 | 0.29 / 2.9 | 0.19 / 1.7 | 0.19 / 1.7 |
| field (control) | 0.05 / 0.7 | 0.05 / 0.7 | 0.06 / 0.8 | 0.08 / 0.4 | 0.08 / 0.4 | 0.09 / 0.4 |
| wallpaper (control) | 0.11 / 0.9 | 0.11 / 0.9 | 0.11 / 0.9 | 0.17 / 1.0 | 0.17 / 1.0 | 0.17 / 1.0 |

The pilaster pass's build run again gives byte-identical frames, so these differences are
real, not noise: they come from the mahogany pass (its build before the lip gives the same
numbers as final). The far upper pilaster is calmer; the far base pilaster's tail went up a
little (2.3 to 2.6 native, 1.7 at 3× both), the one box where native now exceeds the
supersampled picture.

| | before | final |
|---|---|---|
| case view, 3840 × 2160, the tuner's default light, `mac_room_bench` 3 rounds | 23.43 ms (29.60, 20.60, 20.10) | 20.43 ms (20.40, 20.50, 20.40) |
| the same, `--light physical --season autumn --woods ours`, under load | 30.02 ms (±4.45) | 29.52 ms (±2.83) |
| the case's mahogany bake, median of 6 interleaved headless shots | 9.4 ms (9.2–46.1) | 8.7 ms (7.0–10.6) |
| the room's mesh made | 265.2 ms | 260.7 ms |
| the corners' map | 445.6 ms | 442.9 ms |
| the room's reflection | 19.8 ms | 18.7 ms |
| the case without its books, triangles | 3,218 | 4,018 |
| the shell with the books, triangles | 106,406 | 107,206 |

The default light's first round for before is a cold start; without it 20.35 against 20.45 ms,
at the noise. The physical light's run was taken under load (8 to 11, other sessions
rendering; rounds 27 to 36 ms) and is no firm number: the frame cost is left to a later
profiling session. The atlas still writes 13,981,000 B.

Still open: the four fields share one baked leaf; the seams' light-dark step may read a
little strong; the darkest 5% stay under the reference's; no white door shows in the
mahogany in any view; the ledge's line is softer but as bright; the far upper pilaster's cove
highlight still steps between frames; the pilasters' foot and capital stand 3.5 mm over the
hinge stiles. The coat criterion stays open (the white door never shows), and so do the
tablet and the user's visual review.

`scripts/test.sh ui` with NGFX set: passed (100 tests), `books.out` and `glazed.out` taking
the lip's 30 triangles.
