# 131: One reflected world, baked from the room

Status: in-progress

Every glossy surface sees the same room: the room as it is drawn, baked from a point or a few
into a map at the light's bake, blurred into a level for each roughness, and read along the
reflected ray corrected to the room's box (box-projected, "parallax-corrected" probes). It
replaces the analytic box in its three copies (room.goose's `room_seen`, table.goose's
`props_seen_at`, `niche_seen`'s fallback), the sharp/wide smoothstep and each material's own
share of sharpness, and the glass's photograph harmonics.

Why (the user, 2026-11-27): the app had five reflected worlds. Against Cycles' panoramas the
analytic box's paper and floor read up to 2× and 4–6× too bright, it holds no stove, books,
lace or furniture, and each glossy material needed its own patch. The sun moves only with a
rebake, so the reason a cube map was rejected no longer holds.

Measure each step against Cycles' panoramas (`tools/blender/scene.py --pano X,Y,H`) and the
tuner's `--env-pano`, from the same points; glossy as (Glossy Direct + Glossy Indirect) ×
Glossy Color (`agents/design.md`).

## Where it stands (2026-11-29)

How it works is in `docs/architecture/rendering.md` ("The physical light"), each step's
reason and numbers in `docs/decisions/rendering.md`; the measurements on the way are in
this file's history (e591a1cb's file has them all). `--refl off` gives the box back.

- [x] 1. The bake (`render3d_gpu::refl_pass`): six 90° views from the room's middle packed
  into a 256² octahedral map, now without the view out.
- [x] 2. The levels (`REFL_FILTER_FRAG`): six roughnesses, the GGX lobe by filtered
  importance sampling.
- [x] 3. The lookup: the floor's four taps up its grazing lobe; the level narrowed near
  what it sees; the walls' coat and print read the map too.
  - 3c. The floor's pale band by the near window's wainscot: gone (0.46 of Cycles' light,
    B/R 0.07 against 0.03).
  - 3d. The floor's view out: the outside's light by direction over the glass each point
    sees, the wax's whole lobe, at a quarter size. Floor glossy over Cycles': window 0.82,
    low toward the glow 0.68, corner 0.78, reference 0.80, stove 0.84, hall 0.56, low along
    the wall 0.77; the floor's whole light 0.82–1.06 in all seven views.
  - The floor's `FLOOR_REFL` pipelines: looking down at 1440p 16.8 → 8.2 ms.
- [ ] 4. The brass, the gilt, the glaze, the window hardware, the table, chairs, board and
  pieces, the glass on the same lookup; the old box code and its patches removed.
  - 4a. The brass (done but two points): Cycles' multiscatter GGX, the map, the hardware
    seeing the niche's lining (lit by its view's shares) and the lace's window side.
    Linear green, median / 95th percentile, Cycles / now: handle 0.068/0.223,
    0.024/0.270; rods low 0.087/0.205, 0.061/0.328; keeper 0.063/0.141, 0.044/0.309; rod
    level 0.105/0.205, 0.078/0.337; sunlit grip 0.133/0.371, 0.159/0.468; reference
    0.087/0.376, 0.114/0.371. Mean sRGB at the reference view 129,85,39 against Cycles'
    130,81,35. Pages `build/notes/brass/`.
- [ ] 5. Phones (its size, the A33), ngfx at parity, the bake's time.

## Open

- The brass handle's face 0.35 of Cycles' (the housing's face reflecting the room straight
  back, which the map reads at 0.64–0.81 of Cycles' at eye height).
- The view through the glass for the hardware's rays toward the window: the view out's one
  mean colour, lawn and sky alike, read 1.8–3.2 of Cycles' below the horizon and 0.41 in
  the sky, so those rays stay turned back into the niche. Needs the view out by direction,
  as the floor's `outside_map`.
- The floor's sheen at a quarter size no longer follows each plank's tilt (up to 31 levels
  on 0.1% of the pixels against the per-pixel version, as Cycles' untilted floor). Kept so
  (2026-11-29): the map read where the flat reflection turns as far as the film's (a screen
  shift by the reflection's gradients) cost 0.3 ms looking down at 1440p and moved the
  picture further from the per-pixel version, not nearer (the room view 61,240 pixels over 8,
  up to 72 levels, against the smooth sheen's 10,391; the corner 7,631 against 379), the
  shift also moving the floor point and crossing the map's edges. Per pixel costs 4 ms. With
  Cycles' floor given the app's tilt (the export's film normal, each plank's tilt and cup) the
  user compared, in the tuner, the smooth sheen and one scaled per pixel by the lobe toward the
  view out's main direction with the tilted normal over the flat one (+0.07 ms looking down at
  1440p, no spills; the room +0.75 ms, ±0.75), and picked the smooth one: no difference to see,
  simpler, as Cycles (2026-11-29). Both kept only as patches in that session's scratch folder
  (`scalepatch.py`, `cycles-tilt.patch`); page `build/notes/floor-speed/`.
- The walls' pipeline spills 80 bytes from the window wall's reflection (`refl_seen`'s
  `refl_wall` and `refl_lace`; with `refl_look`'s box alone it spills nothing). The code is
  reachable, so no lean trim; the walls cost about 2.9 ms of the room view at 1440p. A cut
  would be a design change, such as the walls' window term at a reduced size as the floor's
  view out is.
- A main-pass spill of 512 bytes that reads 656 with the floor's view out, though no floor
  shader holds it (a flat floor keeps it), not identified; no frame cost shows for it in the
  views without floor. Likely vertex shaders.
- The table's shader spills 272 bytes and the board's 400; the table's costs 2.45 ms in the
  table view at 1440p. Cutting it would split the table's draw into pipelines by material:
  parked, the user's choice.
- Fixed (2026-11-29): an aliased, stepped dark shape stamped into the floor's sheen between
  the rug and the windows (the user's screenshots `build/notes/floor-speed/img/found-2?.png`).
  The view out cut each window's seen glass at the band the table's top or a seat hides,
  keeping the larger part, and its share jumped where the part kept changed. Now each window's
  light is scaled by the share of its seen glass the discs leave (`disc_hides`), continuous.
  Floor glossy against Cycles: window 0.82 → 0.95 (tiles 0.88 → 0.76), low toward the glow
  0.68 → 1.26 (0.75 → 0.68), the other five unchanged; cost within its spread (+0.58 ±0.48 ms
  looking down at 1440p, timed with the user's tuner open), no new spills.
- Fixed (2026-11-29): the wallpaper's gold print as mirror gold (three tall bands of reflected
  windows on the stove wall, `build/notes/floor-speed/img/found-21.png`) and the ceiling by the
  windows with three bright patches and hard-edged blocks (the user's screenshot, in
  `build/notes/wallpaper-gold/img/`). Both from d359e472's `refl_wall`: the window wall's
  outlines as soft as the lobe gave a window's whole light at half the lobe's width or more, the
  view out's one mean colour through it, and the nearest window's outline and the middle ray's
  face picked per pixel (the blocks). Cycles (`build/notes/wallpaper-gold/c/`, Glossy Direct is
  the view out): the print a smooth glow toward the window side, its glossy 9.2 → 2.2 (×1000)
  across the wall, Direct 0.2–1.2 of it; the ceiling's glossy 6% of its light, Direct 0. Now
  each window, glass and lace by the share of the lobe's footprint (decision in
  `docs/decisions/rendering.md`). The print over Cycles by strip from the window side (strips
  1–9): before d359e472 0.35 0.57 0.74 0.82 0.95 1.02 1.08 1.16 1.17; at 01e97c77 0.60 0.53 0.71
  0.70 0.32 0.34 0.37 0.41 0.43; now 0.73 0.54 0.46 0.37 0.37 0.38 0.39 0.41 0.43; The ceiling over Cycles: 0.79 before d359e472, 1.05 at 01e97c77 (blocks 0.90–1.22, a 1% step
  between columns), now 0.98 (0.91–1.05, steps as Cycles'); the ceiling's diffuse alone 0.93,
  its reflection 0.05 against Cycles' 0.06. The seven views' blocks against Cycles barely move
  (lace view's pier 0.80 → 0.64 and 1.05 → 0.85, room 0.79 → 0.70 at its worst). Cost
  (`mac_room_bench.py`, two rounds, 3840 × 2160): corner +0.8 ms, room +0.6, within the spread;
  the first version, the lining looked up per window and side, cost +4.4 and +9.5. Left: the
  print's reflection of the room 0.37–0.46 of Cycles' away from the windows and on the lace
  view's pier, where Cycles' print sees the lit room near the wall (Glossy Indirect) brighter
  than the map does; the brass's `refl_seen` takes the same footprint shares, not measured
  against `build/notes/brass/` again. Page `build/notes/wallpaper-gold/`.
- The bake's floor reads lighter and more orange than the room's.
- The floor's diffuse light by the near window's wainscot is half Cycles' (task 122).
- The blind review's regressions (2026-11-29), open for another session:
- Brass from afar overshoots 2.4 times in the corner and room views (the door lever glints gold, Cycles' dim brown); the window hardware 2.6 times in the grazing view under a window.
  Measured again with e13e850b (2026-11-29, the review's cameras and masks, `build/notes/brass-far/`): 2.37
  and 2.40, unchanged. With the brass's environment off it is 0, so all of it is the map. Most of it is the
  stove's warming-niche door (2.3 to 5.8 by tile; the curtain rods 1.0 to 2.6, the far door's lever 0.7).
  Its reflection runs along the hall wall 9° down. Cycles meets the bookcase's end and plinth beside the
  stove, in shade; the box-projected map meets the sunlit floor past it (panoramas from the door). Scaling
  the map by the probes' light at the brass over at the map's middle: 2.40 → 2.19 only. Proposed, needs a
  decision since the lookup is recorded as corrected to the room's box: the map's distance in its alpha
  and the metals' lookup corrected against it in two or three steps.
- Speckled brass hinges.


## Handover

1. The print's reflection of the room away from the windows (Open, 0.4 of Cycles'), with
   task 122's chair sides.
2. The brass's two points above, the view through the glass first.
3. Step 4 for the other materials, removing each one's box code.
4. Step 5.

## Acceptance criteria

- [ ] One reflection lookup for every glossy material, no per-material sharpness patches
- [ ] Its panorama within Cycles' (region by region, as `build/notes/reflections/`)
- [ ] The floor's reflections of the doors and the windows read as the concepts' matt floor
      (2026-11-29: the floor's glossy 0.56–0.84 of Cycles' in seven views, the band gone)
- [ ] Bake time, memory and frame cost recorded, on the Mac and the A33
- [x] `docs/decisions/rendering.md` records it replacing the cube map's rejection;
  `docs/architecture/rendering.md` describes it (2026-11-27, bbb393ff; widened with the
  map without the view out, the walls, the brass and the floor's view out on 2026-11-29)
