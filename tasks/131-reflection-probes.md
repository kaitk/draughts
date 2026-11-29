# 131: One reflected world, baked from the room

Status: in-progress

Every glossy surface sees the same room: the room as it is drawn, baked from a point or a few
into a map at the light's bake, blurred into a level for each roughness, and read along the
reflected ray corrected to the room's box (box-projected, "parallax-corrected" probes). It
replaces the analytic box in its three copies (room.goose's `room_seen`, table.goose's
`props_seen_at`, `niche_seen`'s fallback), the sharp/wide smoothstep and each material's own
share of sharpness, and the glass's photograph harmonics.

Why (the user, 2026-11-27, from task 130's floor and `build/notes/reflections/`): the app had
five reflected worlds. Against Cycles' panoramas the analytic box's paper and floor read up to
2× and 4–6× too bright (hand-set albedos), it holds no stove, books, lace or furniture, and each
glossy material needed its own patch. The sun moves only with a rebake, so the reason a cube
map was rejected (2026-11, `docs/decisions/rendering.md`: "a pass per face, and the room
changes with the sun") no longer holds.

Measure each step against Cycles' panoramas (`tools/blender/scene.py --pano X,Y,H`) and the
tuner's `--env-pano`, from the same points.

## Where it stands (2026-11-27)

The floor's wax reads the baked map; nothing else does yet. `--refl off` gives the box back.

- [x] 1. The bake (`render3d_gpu::refl_pass`): the room drawn from the box's middle, 1 m up,
  in six 90° views of 128² (`MIRROR_PASS` with `PHYSICAL_COAT`, the view out first), packed
  into a 256² octahedral RGBA16F map (`REFL_PACK_FRAG`; not a cube: ngfx's translator reads
  only `sampler2D`), baked again on `refl_key`. Against Cycles' panorama, each region over the
  ceiling's ratio: the paper 1.0–1.05 (the old box 1.1–1.9), the wainscot 0.6, the window
  0.73, the floor by the wall 0.4–0.9. It shows the bookcases, doors, lace, stove, table and
  chairs.
- [x] 2. The levels (`REFL_FILTER_FRAG`): six, roughness 0, 0.2 … 1, the GGX lobe in 256
  samples, each from the mip its share of the lobe spans (filtered importance sampling, no
  bias; Křivánek's +1 spread the glow into a haze).
- [x] 3. The lookup (`refl_seen`), and 3b, the grazing lobe: `floor_reflection` takes four
  taps up the reflection's vertical plane at the GGX slope's quartiles, each at the lobe's
  width across (0.7 α × the look's sine), weighted by Fresnel and masking, none under the
  floor, no tilt toward the normal (one round lookup spread each window over the floor:
  5–13× too bright in shade). The floor's image error against Cycles 0.13 (16 importance
  samples 0.26); the shade 1.01× Cycles'; the window corner's glow 8.2 (Cycles 10.7). Page
  `build/notes/reflections/grazing.html`.
- [x] 3c. The floor's pale band (the user, 2026-11-27): in the reference view the floor
  between the rug and the near window's wainscot reads grey-blue, almost as light as the
  lace, where Cycles' is dark and warm. Measured (`build/lace124/meas.py`'s units, the
  stable tuner at 887db847, tree off): by the wainscot 2.07 of Cycles' light, B/R 0.31
  against 0.07; nearer the camera 1.72, B/R 0.30 against 0.09; with `--refl off` 0.90 and
  1.12. The baked reflection's lookup there, not the lace. Crops:
  `build/lace124b/strip.png` (now, `--refl off`, Cycles). Gone with d359e472 (the map
  without the view out, its level narrowed near what it sees): at d44aa4cc the band by the
  wainscot 0.46 of Cycles' light, B/R 0.07 against 0.03, nearer the camera 0.66 (the
  room's diffuse light there is half Cycles', 2026-11-29). The middle window's glow before
  the rug 1.03 of Cycles' (was 2.2).
  - 3d. The floor's view out (2026-11-29): against Cycles' glossy pass taken whole (its
  direct part holds the sky seen in a reflection: Glossy Indirect alone read the floor
  toward the windows 3.6–6× too bright, wrongly) the floor's glossy was 0.26 (window) and
  0.42 (low toward the glow), dark where Cycles has a broad sheen. Cause: the sky by the low
  sun through the middle window, up to 26 times the room's light, reaches the floor through
  the wax's lobe; the view out was one colour of 0.1–0.3. Now `render3d::outside_map` (the
  outside's light by direction through the glazing, the members' fall-off at a slant from
  `room_light::sky_lets`, the lower sash and the upper lights apart), over the glass each
  floor point sees through each niche past the table's top, the chairs' seats and the lace,
  taken in by the lobe as a linearly transformed cosine fitted for alpha 0.25 (within a tenth
  of the lobe's integral where it counts), drawn at a quarter size (`floor_view_pass`).
  Floor glossy mean app/Cycles and the tiles' mean |log2| (HEAD → now): window 0.26 → 0.82
  (2.42 → 0.88), low toward the glow 0.42 → 0.68 (1.91 → 0.75), corner 0.74 → 0.78
  (1.38 → 0.76), reference 0.79 → 0.80 (0.84 → 0.71), stove 0.81 → 0.84 (0.97 → 0.82),
  hall 0.56 and low along the wall 0.77 unchanged; the floor's whole light 0.82–1.06 of
  Cycles' in all seven. Views: `scratchpad`'s `allviews.txt` plus the reference; Cycles at
  B3, 128 samples. Cost at 1440p: down +0.10 ms, corner +0.85, room +0.15; the floor spills
  nothing. Tried and set aside: one point per window (Karis's: 0.4–2.8 of the integral),
  the taps' own directions (no lobe across), the members' share as it is (a third too dark
  straight on), per pixel (+4 ms down, the floor spilling 80 bytes). The quarter-size sheen
  no longer takes each plank's tilt: against the per-pixel version up to 31 levels on
  0.1 % of the pixels (the room view), as Cycles' untilted floor. Page:
  `build/notes/floor-speed/` (the view out).
- [ ] 4. The brass, the gilt, the glaze, the window hardware, the table, chairs, board and
  pieces, the glass on the same lookup; the old box code and its patches removed.
  - 4a. The windows' brass (2026-11-29, the user: ours brown and dark with overdone rails and
    a rusty texture, Cycles' a gold-like brass with quiet highlights). Cycles' material is
    ours (`tools/blender/brass.py` builds task 129's model from the game's tile and wear;
    Diffuse and Glossy Color passes match per pixel on the handle, diffuse 0.163 against
    0.150, its spread 0.55 against 0.52). What differs is the light it reflects. On the
    housing's face, over the paint beside it: Cycles' diffuse 0.234 and glossy 0.157, ours
    0.142 and 0.084 with the map; with `niche_seen` (now) the metal's reflection is
    `room_wide` with the pre-physical albedo on the probes' light, about a tenth of Cycles'.
    Cycles' panorama from the handle (`scene.py --pano 4.5,7.25,1.62`) against the map's
    there (`--env-pano 8`): toward the room at eye height 0.74, down 0.07, up 0.09, sideways
    0.46: the niche's lit lining (reveals, sill, soffit, folded shutters), which the map's
    probe can't see. The rust: the deposits' diffuse and the metal's reflection are each
    mottled and opposite, which cancel in Cycles (reflected light 0.5 to 0.7 of the diffuse)
    and leave dark metal with pale deposits in ours; Cycles' denoiser isn't it (its passes
    recombined without it: mottle 0.16 on the face against 0.15).
    Committed, the material (`METAL_PHYSICAL`): the brass's reflectance env_brdf's over its
    lobe's at f0 1 (Karis's fit 15–20% under GGX's integral at the brass's roughness; this
    within 2% at 0.28, 11% over at 0.58), and the hardware occluded as the brass by its mesh
    alone (the screen's kept 0.65 of the housing's open face, where Cycles' light is the
    paint's beside it, and only on its tarnish and deposits). Left for the map's change (the
    lace session's, without the view out): the brass on the map, a ray toward the glass
    turned back into the room (`build/notes/brass/map.patch`), and the niche's lining for the
    hardware; tried, its probes' light in the niche reads blue (B/G 0.4 against Cycles' 0.21).
    The brass's mean sRGB, Cycles / before / after, the reference recipe (autumn's air,
    `build/notes/brass/`): handle 138,83,32 / 82,52,23 / 98,63,30; rods low 143,88,37 /
    127,91,52 / 149,112,71; rod level 148,93,41 / 113,75,37 / 120,82,43; niche 131,75,21 /
    103,63,25 / 110,69,29; sun on the near window's grip 154,104,54 / 119,85,49 / 140,105,66;
    reference view 130,81,35 / 100,67,33 / 114,79,42. The housing face's mottle (std over mean
    of its linear green) 0.15 / 0.74 / 0.49; the rods' highlight (95th percentile over the
    median, low view) 2.4 / 3.6 / 2.6. Hue still bluer than Cycles' (B/G 0.28–0.47 against
    0.12–0.33): the panes and the probes in the niche. Cost within the bench's noise
    (corner 24.6 ± 3.7 → 21.0, menu 23.7 → 22.3 ms at 3840 × 2160).
    On d359e472's map (without the view out), tried and not committed
    (`build/notes/brass/map2.py`): the curtains' brass on `refl_seen`; the hardware's ray
    toward the glass turned back, into the room meeting a reveal, the sill or the head (the
    map's niche step from inside) or leaving past the lace to the box; and `room_wide` without
    the old albedo in `METAL_PHYSICAL`. Mean sRGB, Cycles / committed / on the map: handle
    138,83,32 / 98,63,30 / 104,63,28; rods low 143,88,37 / 149,112,71 / 123,84,45; rod level
    148,93,41 / 120,82,43 / 145,101,57; keeper 131,75,21 / 110,69,29 / 114,70,29; sunlit grip
    154,104,54 / 140,105,66 / 129,90,51; reference 130,81,35 / 114,79,42 / 133,89,44. The
    highlights stronger than Cycles' and the committed state's (rods low 2.4 / 2.6 / 11.6,
    handle 3.2 / 11.1 / 17.7); the face's mottle 0.15 / 0.49 / 0.42 (handle), 0.49 / 1.34 /
    2.05 (sunlit). Without the lining's sun: little change; without the niche step: highlights
    7.6–11.9 and darker. `room_wide` without the old albedo alone: rods 195,164,129 (B/G 0.62,
    the niche's probes see the sky), highlights 1.6. So the hardware keeps `niche_seen` until
    the niche's probes' light (too blue and bright toward the room) is settled.
    Where the highlights on the map come from (debug builds writing each pixel's reflected
    light, its reflected share, the niche step's room share, roughness): the top 5% of the
    brass's pixels are 91–95% reflection, and 79% (handle) to 87% (rods from below) of them
    are rays that meet the niche's lining, which is 10–15% of the brass's pixels. There the
    reflected light's median is 0.66 and 1.02 against 0.016–0.018 where the ray leaves into
    the room: 40 to 60 times. Cycles' panorama from the handle has the lining sideways about 3
    to 4 times its room at eye height (0.076 against 0.027 green). Not the sun on the lining
    (without it the handle's 95th percentile over the median is 15.5 against 17.7), nor the
    roughness (the highlights' mean 0.44–0.47, all 0.49–0.51), nor the map's level. The lining
    is read where these grazing rays meet it, at the hardware's own depth, beside the glass,
    where the niche's probes see the sky through it; the lace session's check (1.42× Cycles in
    shade) was of the lining as a whole. So the lining's light by the glass, not the lookup,
    makes the sparkle; not committed.
    The lining's light (`niche_lining`, used by the walls' niche step and the hardware): the
    probes at the lining's point beside the glass read the window face on, as if the lining
    looked out of it. Now its view's shares: the glass a from it and the niche's mouth b, each
    ½(1 − a/√(a² + W²)) across the niche's width or height W, the window's light as the probe
    at the glass facing out reads it, the room's as the probe at the face facing in, the
    lining across lit as itself, and the sun as before. In the reference view the paper and
    the coat by the windows that changed (2,616 pixels, all darker, the largest 56 levels)
    read in linear light 0.142, 0.065, 0.020 before, 0.100, 0.041, 0.011 after, Cycles 0.126,
    0.039, 0.005; the menu and sun views move under 30 levels in under 100 pixels. Committed.
    The brass on the map with it: the lining's reflection 30 times the room's (was 40–60;
    Cycles' 3–4), the highlights still over Cycles' and the committed brass's (handle 14.0,
    rods low 9.0, against 11.3 and 2.6; Cycles 3.2 and 2.4) though its colour nears Cycles'
    (R/G 2.1–2.4 against 1.8–2.1 committed, 2.2–3.1 Cycles; the reference 131,87,41 against
    Cycles' 130,81,35). What is left: the window's light reaches the lining beside the glass at
    a grazing angle, through both panes' Fresnel and past the box window's cavity between
    them, not face on as the probe at the glass has it. Not committed.
    The window's light on the lining at its angle (committed): of the glass the lining sees
    (φ from its normal, ½ cos φ dφ each), what lies past the box window's cavity's edge comes
    through both panes' four faces at the glass's incidence (Schlick, f0 0.04), the rest is
    the cavity's lining at half the window's light. In the reference view it changes 162
    pixels (at most 21 levels): linear 0.133, 0.054, 0.011 → 0.098, 0.038, 0.007, Cycles 0.107,
    0.035, 0.006. The brass's lining light by the glass barely moves: there the sun dominates
    (its term 0.38 against the window's 0.04 and the room's 0.01–0.02, the reflected light's
    median), and the sun reaches it: a shadow test (its line from q to the outer glass inside
    the opening) leaves those points lit, while elsewhere it darkened 1,084 pixels of the
    walls by the windows away from Cycles (red 0.090 → 0.067 against 0.130), so not committed.
    What makes the brass's highlight ratio now: less its peaks than its body. Linear green,
    median / 95th percentile, Cycles / committed / on the map: handle 0.068/0.223,
    0.031/0.386, 0.022/0.361; rods low 0.087/0.205, 0.165/0.468, 0.044/0.366; sunlit grip
    0.133/0.371, 0.125/0.521, 0.067/0.468; the reference 0.087/0.376, 0.080/0.397, 0.109/0.392.
    The peaks are 1.0–2.5 times Cycles', the body on the map 2–3 times darker: the
    room-facing reflection (the map from inside the niche, about 0.6 of Cycles' light there
    against the probes' irradiance), which the map's level toward the room sets.
    After 1dbb63b5 (the casements' members as cells), the brass on the map again, median /
    95th percentile, Cycles / committed / on the map: handle 0.068/0.223, 0.031/0.376,
    0.024/0.356; rods low 0.087/0.205, 0.171/0.462, 0.053/0.361; keeper 0.063/0.141,
    0.034/0.305, 0.033/0.347; rod level 0.105/0.205, 0.074/0.342, 0.076/0.356; sunlit grip
    0.133/0.371, 0.127/0.503, 0.072/0.451; the reference 0.087/0.376, 0.084/0.397,
    0.114/0.386. The body on the map 0.35–0.72 of Cycles' in the close views (1.3 in the
    reference), little changed (handle 0.022 → 0.024); not committed.
    Direction by direction from the handle (`hardware_seen` drawn as the tuner's panorama
    against Cycles' from 4.5, 7.25, 1.62; ratios of green, by angle from straight out of the
    window and by height): straight back into the room (150–180°) the map is 0.64–1.02 of
    Cycles' and its level makes little difference (roughness 0 and 0.2 alike): not the
    parallax nor the level. The shortfall is the niche's own surfaces between 90° and 150°,
    which Cycles shows as the folded shutters' panels and the lace bunched beside the opening,
    and the window behind (0–90°): with the outward rays turned back and the lace read as the
    map sees its room side, 0.13–0.30 there and 0.06–0.45 behind. Tried (`map3.py`,
    `fix4.py` in `build/notes/brass/`): the outward rays through the glass (the casement's
    members as the map holds them, the view out through the glazed share at the panes'
    Fresnel, the rest reflected back) and the lace's window side in the window's light:
    0.4–1.0 behind with the sky band 0.41, but the lining and lace overshot 1.8–4× with the
    sun on them unshaded and fell to 0.2–0.8 with `window_open`'s shade, the body swinging
    from 0.4–2.2 of Cycles'. Each of the three (the lining's and lace's sun, the lace's window
    side, the view through the glass) needs its own match against the panorama before the
    brass can follow; not committed.
    The last round (committed, but the view through the glass): one at a time against the
    panorama, then the brass.
    - The sun on the lining (`niche_sun`): the line toward the sun through both casements'
      members and the opening's outline at each glass, past both panes' Fresnel, in place of
      0.75 everywhere. The lining between 90° and 120° from straight out: 0.37–0.79 of
      Cycles' (unshaded it was 1.85–2.9). The walls by the windows in the reference view (4,647
      pixels): linear 0.098, 0.042, 0.012 → 0.103, 0.041, 0.011, Cycles 0.114, 0.035, 0.006.
    - The lace seen from the niche, its window side (`lace_back`, the sun through the
      casements, `lace_shade.w` of the room's on through): 120°–150° from 0.14–0.34 to
      0.45–0.86 of Cycles'.
    - The view through the glass and casement for the hardware's rays toward the window
      (the members as the map holds them, the view out's one colour through the glazed share
      past the panes' Fresnel): 1.8–3.2 of Cycles' below the horizon, 0.41 in the sky: the
      view out's single colour (`lace_light`), lawn and sky alike. Not committed; those rays
      stay turned back into the niche.
    The brass on the map with the first two (`METAL_PHYSICAL`'s map, `hardware_seen`,
    `room_wide` without the old albedo in the metals). Linear green, median / 95th
    percentile, Cycles / before / after: handle 0.068/0.223, 0.031/0.376, 0.024/0.270; rods
    low 0.087/0.205, 0.171/0.462, 0.061/0.328; keeper 0.063/0.141, 0.034/0.305, 0.044/0.309;
    rod level 0.105/0.205, 0.074/0.342, 0.078/0.337; sunlit grip 0.133/0.371, 0.127/0.503,
    0.159/0.468; reference 0.087/0.376, 0.084/0.397, 0.114/0.371. Mean sRGB: handle 138,83,32 /
    97,64,32 / 96,57,23; rods low 143,88,37 / 150,113,72 / 118,77,37; keeper 131,75,21 /
    104,66,29 / 112,69,27; rod level 148,93,41 / 122,85,46 / 132,88,45; sunlit grip 154,104,54 /
    139,105,66 / 159,113,63; reference 130,81,35 / 117,81,43 / 129,85,39. The peaks and the hue
    nearer Cycles' in every view (red over green 2.2–2.5 against 1.7–2.3 before, Cycles 2.2–3.1),
    the body in the close views 0.7–1.2 of Cycles' but the handle's 0.35 (the housing's face,
    reflecting the room straight back, which reads 0.64–0.81 of Cycles' at eye height). The
    highlight ratio stronger than before only on the rods from below (5.4 against 2.7, Cycles
    2.4). Left: the handle's face, and the view out by direction for the rays toward the
    window.
- [ ] 5. Phones (its size, the A33), ngfx at parity, the bake's time; the decision and the
  architecture docs.

## Open

- The bake's floor reads lighter and more orange than the room's.
- The main pass's other spills (2026-11-29, flat-colour builds traced): 272 bytes the table's
  shader (`TABLE_FRAG`), 400 the board's (`LIT_FRAG`); not the walls', paint's, metals' or
  sills'. Unlike the floor's, all their code is reachable: without the table's sharp box
  it spills 240, without the tuner's panorama 432. The table's shader costs 2.45 ms in the
  table view at 1440p (9.70 → 7.25 flat), the board's 0.4. Cutting it would mean the
  table's draw split into pipelines by material (top, base and chairs' wood, seats): a
  choice for the user. The 528 and 32 bytes come from none of the pixel shaders made flat
  (glass and lace, outside, tree, dust, marks, the board's shadow and occlusion) and show
  in the down view too: likely vertex shaders.
- The floor's diffuse light by the near window's wainscot is half Cycles' (0.00015 against
  0.00031 in `build/lace124/meas.py`'s units), the room's light (task 122).
- The main pass's spills at 8fc02268: 80 bytes the walls' (a flat-walls build drops it), 272
  the table's, 400 the board's, and one of 512 that with the floor's view out reads 656
  though no floor shader holds it (a flat floor keeps it); no frame cost shows for it in the
  views without floor. The walls' 80 come from the window wall's reflection (`refl_seen`'s
  `refl_wall` and `refl_lace`): with `refl_look`'s box alone the walls spill nothing. That
  code is reachable (a wall facing the windows reflects them), so there is no lean trim; the
  walls' share of the room view at 1440p is about 2.9 ms (8.05 → 5.11 with the walls flat).
  A cut would be a design change, e.g. the walls' window term at a reduced size as the
  floor's view out is (2026-11-29).

## Handover

0. [x] The floor's cost looking down (2026-11-28; the user saw 72 FPS on a 144 Hz 1440p
   monitor, near 144 elsewhere). The floor's three pipelines spilled 432–496 bytes of
   registers a frame (Metal System Trace) for the analytic box's lookups
   (`room_reflection`, `room_seen`, `niche_seen`), compiled in but unused while the map is
   on. `FLOOR_REFL` pipelines leave them out (`render3d::floor_refl_only`). Shots of the
   four views as two runs of one build (down: 1 level, no pixel over 8). Headless on an
   M1 Pro, ms a frame, before → after (3 rounds alternated):

   | View | 2560×1440 | 3840×2160 |
   |---|---|---|
   | Straight down | 16.8 → 8.2 | 34.2 → 18.1 |
   | Corner | 12.8 → 9.8 | 29.7 → 19.3 |
   | Room | 10.9 → 8.9 | 24.7 → 18.2 |
   | Menu | 11.0 → 9.9 | 21.7 → 20.1 |

   Looking down at 1440p, the steady runs went from 15.2 to 8.1 ms (about 66 → 122 FPS).
   At 4K the GPU switches performance states between runs (base 34 or 44 ms). Each part
   left out, looking down at 1440p (before / after the change, the floor flat 1.7):
   `--refl off` 16.7 / 16.5; no taps 12.6 / 6.1; one tap 13.05 / 6.4; two taps – / 7.3;
   no wood 14.1 / 5.35; no sun 14.25; no table's map 15.2; the probes a constant 13.9; no
   screen occlusion 14.5; no base's or chairs' contact 14.6. The taps stay: one tap
   moves the down view by up to 36 levels (278,000 pixels over 8). The wood's 2.75 ms has
   no cut that keeps the look. Page: `build/notes/floor-speed/`.
1. [x] Step 3c and the floor toward the windows (3d), the glow before the rug (2026-11-29).
2. Step 4, material by material against Cycles' panoramas, removing each one's box code.
3. Step 5, then the docs.

## Acceptance criteria

- [ ] One reflection lookup for every glossy material, no per-material sharpness patches
- [ ] Its panorama within Cycles' (region by region, as `build/notes/reflections/`)
- [ ] The floor's reflections of the doors and the windows read as the concepts' matt floor
      (the shade 1.01× Cycles' on 2026-11-27; the band by the near window open)
- [ ] Bake time, memory and frame cost recorded, on the Mac and the A33
- [x] `docs/decisions/rendering.md` records it replacing the cube map's rejection;
  `docs/architecture/rendering.md` describes it (2026-11-27, bbb393ff; under "The physical
  light", to be widened with steps 4 and 5)
