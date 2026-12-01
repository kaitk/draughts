# 134: Autumn view outside: grove impostors, fallen leaves, and sharp horizon

Status: todo

Make the park outside the library's windows read like *Autumn Light in the Manor Library*
under `--light physical` (using the `4b` camera baseline from `2026-11-30`), replacing
both the smeared distant treeline/lake backdrop and the `--park ground` prototype's
confetti-oval leaves that fade abruptly into flat brown soup ~15 m out.

Builds directly on task 113's multi-view impostor architecture (4×3 lit views over the
room's angles, no baked blur) and task 111's lens depth of field, extending it with real
3D curled leaves on the near ground and an anisotropic leaf-carpet tile beyond them.

## Plan

1. **Foreground maple framing and density.** Keep the procedural 3D Norway maple
   (`tree_mesh.goose`, `leaf_atlas::make`) for the near hero tree so wind, backlighting,
   and room shadows stay live. Adjust its placement and lower-crown foliage density so the
   trunk does not bisect the right pane while leaving empty sky beside it; optionally add
   a second lighter procedural tree framing an adjacent window.
2. **Midground grove (12–65 m) as multi-view lit impostors (task 113).** Bake 4–6 distinct
   autumn tree silhouettes (maple, oak, birch, lime — either grown with `tree_whole.goose`
   or rendered in Cycles from open-license 3D tree models into the same 4×3 view atlas
   format: colour + occlusion + coverage, normal + depth, physical foliage reflectance).
   Place 12–18 depth-layered impostors across all three windows so backlit golden-orange
   crowns fill the upper view and dark trunks ground them on the lawn, with shadows cast
   onto the ground.
3. **Near ground (2–12 m): instanced 3D curled leaves.** Reuse the hero maple's curved
   leaf geometry and `leaf_shape` / `leaf_marks` atlas in a single instanced draw call
   reading a fixed storage buffer (`{pos, yaw, pitch, scale, tint}`) built once at room
   setup in natural wind-blown drifts against the house and under the trees. Visible when
   looking down toward the closer ground (e.g. table view); scaled down or omitted on the
   phone tier.
4. **Mid/far ground (6–110 m): anisotropic leaf-carpet tile.** Replace `PARK_FN`'s
   procedural ovals (`park_leaf`) and sharp `far` crossfade to flat `mean` in
   `src/render3d/shaders/outside.goose` with a baked seamless tile of real maple leaves
   over grass and earth (albedo, normal, roughness, mips) sampled with `aniso` and driven
   by large-scale drift, clumping, and tree-shadow fields so the near instanced leaves
   blend smoothly into the distant ground with no soup band.
5. **Sharp distant horizon (>100 m) and DoF-only blur.** Redo the distant treeline/lake
   beyond the midground grove without baked blur (a crisp high-resolution panorama or
   additional distant impostor rows fading into atmospheric haze), remove `OAK_SOFT`,
   `OAK_BLUR`, and `BAND_BLUR` (task 113 step 7), and rely on task 111's lens DoF when
   softening the background relative to the room or board.
6. **Verify and measure.** Check against *Autumn Light in the Manor Library* across the
   reference room view, table view, dusty sunlit menu view (`--view table-window`), and
   window close-up; confirm the default non-physical look is unchanged; record bake time,
   VRAM, and frame cost per tier.

## Progress (branch `room-light`, through `546abb10`)

- Done: Step 1 (hero Norway maple reframed to left pier), Step 2 initial multi-view grove
  impostors + ray-march polish (`6db45b4e`), Step 3 (instanced 3D curled autumn maple leaves
  + full-lawn dense anti-aliased 3D grass tufts, `546abb10`), Step 4 (anisotropic mipmapped
  grass/leaf-carpet ground tile, curving gravel road, and autumn lake glint).
- Findings (2026-11-30):
  - Current `512×512` 1-spp impostors look too soft/blocky at 58 m because they lack MSAA,
    bark texture, and twig ribbons, are magnified ~2× on Retina window zooms, and blend 4
    views `14°×11°` apart (mushing leafy crowns).
  - The local source panoramas and oak in `design/manor/outside/` are already sharp; all
    blur in `outside_band.png` / `outside_oak.png` comes from `BAND_BLUR` / `OAK_BLUR` in
    `tools/materials/outside.py` and `OAK_SOFT` in `view_out.goose`.

## Next steps (updated 2026-11-30)

1. **Solitary hero oak as real 3D geometry (~55–60 m).** Replace the solitary oak impostor
   with a real 3D LOD tree grown from the oak-splat habit (`tree_whole.goose`, ~5–8k wood
   tris + instanced leaf cards) so the closest midground focal point stays crisp at any
   zoom, casts live shadows, sways in wind, and works bare in winter.
2. **Upgraded impostors behind the road (~65–100 m, in front of the lake).** Move the
   closest impostor rows behind the gravel road where they are minified rather than
   magnified, and upgrade `make_grove` / `GROVE_FRAG`:
   - Bake albedo+coverage with MSAA / supersampling, bark detail, and twig ribbons.
   - Tighten the view sector to actual room parallax at 65–100 m (narrow horizontal strip
     `±4°` / 2-view blend instead of `14°×11°` 4-view blending) to eliminate foliage mush.
3. **Far horizon behind the lake (>100 m) & blur timing.** Keep the treeline behind the
   lake as the far background cylinder. Do not rush removing `BAND_BLUR` / `OAK_SOFT`
   until task 111's lens DoF is active on these views (re-baking sharp textures from
   `design/manor/outside/` is straightforward once DoF is ready).
4. **Multi-season support across all outside layers.** Ensure ground, lake, trees, and far
   horizon work cleanly across spring, summer, autumn, and winter:
   - Ground & lake (`PARK_FN`): greener turf / no fallen leaves in spring–summer, maple
     carpet in autumn, snow-covered lawn + **frozen lake** (frosted ice roughness + snow
     drifts instead of water ripples) in winter.
   - 3D hero trees & midground impostors: live-lit seasonal foliage and bare/snow-dusted
     winter branches from `tree_whole.goose`.
   - Far treeline behind the lake: per-season panorama strips or a live-lit procedural
     horizon strip baked at room setup so winter/summer match the rest of the park.
5. **Verify & measure (Step 6).** Check across reference room view, table view,
   `--view table-window`, and window close-up; confirm the non-physical default look is
   unchanged; record bake times, VRAM, and outside-pass frame cost per tier here; update
   `docs/decisions/rendering.md` and `docs/architecture/rendering.md` when baked blur is
   removed.

## Layout after the reference (2026-12-01, the Mac)

The reference is *Golden Autumn Oak Lawn* (`agents/design.md`). Done: the gravel road bent
away from the house to its furthest point (62 m out) just behind the oak (58 m), about 54 m
at the windows' sides and 4 m wide; the ten grove impostors all behind the road, 64-68 m
straight out (`dist` was radial, so the outer ones had stood in front of it), one on the
lake's near shore at 76 m; the lake from 78 m, centred at -2°; with the park, the far tree
line an ellipse 110 m out and 250 m across (`view_out::band_reach`), about 82 m out at ±64°,
never reaching the road. The light tuner's `--shot-frame N`.

Read off the reference (a 70° lens and the horizon at row 500 assumed, so ±20% in metres):
the left wood about 20 broadleaves, a front row of 12 at 57-67 m and a back row of 8 at
75-90 m, from -33° to -17°; the right wood about 8, nearest at the view's edge (a broadleaf
at +34° about 35 m, two Norway spruces at +23° and +27° about 46-52 m) and going back to
85-95 m toward the lake; about 4 trees at +7° to +13°, 90 m, closing the water on the right.
The water shows only from about -17° to -2°.

The user's marked plan and the agreed layout (2026-12-01; all local in
`build/notes/park-plan/`: `park-sketch-user.png`, `park-plan2.png`, the panorama
`park-pano-fields.png`, and `layout.py`, `common.py`, `plan2.py`, `pano.py` writing and
drawing `layout.json`):

- The reference fits the window view as an 88° picture centred on the oak (f 790 px at
  1536 wide), its edges at -38° and +50°; the 70° reading above was wrong. With it the
  sketch's right side matches the picture within 1° (the spruces at 37° and 42°, the two tall
  trees at 40° and 46°, the lone broadleaf at 30°). The left wood, its bushes and its shore
  are turned up to 7° toward the lake, so its front row runs from -35° to -17°; the near
  shore's tree is at -6°.
- About 40 broadleaves, 2 Norway spruces and 2 tall trees (lime or ash by the crown, not
  aspen) in the two woods, with bushes along both shores. The woods are full near the lake
  and thin in clumps into fields from about 38° to 70°. Past them: copses, single trees, and
  a horizon forest strip about 900 m out.
- The lake runs back to the far shore's forest, 280 m out straight behind it and coming in
  to about 120 m at ±45°, where the side woods meet it (`110 + 170 cos⁸ az`). The forest
  behind the lake stays forest.
- Limes in alleys along the road off the picture, every 9 m, 4.5 m either side of the road's
  middle, crowns from about half their height; the one tree on the house's side is the
  first of them. The road 7 m wide; the woods' trees 25-30 m tall.
- From the chair (eye 2.2 m above the lawn) the windows show only -41° to -33°, 2° to 23°
  and 51° to 53°, and the sill hides the lawn nearer than about 24 m. The road and lake are
  thin there: about a degree of water even with the deeper lake.
- Left for later, with the manor's surroundings and rough shape as a whole: the house's side
  of the road (a line of maples along the facade, a gravel walk as in `garden-facade-01`,
  and where the fields begin there). It stays lawn up to the alley for now.

The plan and the panorama give where things stand; the look always comes from the reference
picture, *Golden Autumn Oak Lawn* (`agents/design.md`), rich and complex as it is. Check every
step's shots against it, not against the panorama's blobs, and step back toward it if the
scene strays (the user, 2026-12-01). Start the scene work in a fresh session.

Notes for step 1, found while starting it: the lawn mesh already runs to `LAWN_FAR` 1,200 m,
so the deeper lake and a farther tree line need no new geometry. The lake is drawn per lawn
pixel in `PARK_FN` (`shore_m`, `lake_az`, `far_trees`), the road there too (`path_mask`,
widen its `smoothstep(1.6, 2.5, ...)` to about 3.1-4.0 and the leaves' clearing with it),
and the tree line's reach in `view_out::band_reach`, whose height today grows with the
reach (true metres would let the far shore look far). The woods' near edge and the shore
can go in as small tables every 10 m across, sampled from `layout.json` by `common.py`.
Shader `at`: x metres right as seen looking out, -y out.

Next: the scene from that layout: the far shore's curve, the deeper lake, the wider road
and the woods' outlines; impostors for the trees in front and on the shores (they stand in
front of the water and reflect), with cheap instanced copies for the back rows and a Norway
spruce, lime and ash among the baked species; then the forest behind them and the fields as
billboards, all baked from the same trees once per season.

Step 1 done (2026-12-01, the Mac): the ground and water from the layout. The tree line is
the far shore's forest, `110 + 170 cos⁸ az` (`view_out::band_reach`, PARK_FN's
`park_band_r`), standing in true metres; its picture is laid along the curve's length
(`park_band_u`, cos⁸ integrated), as many metres a picture's width as on the cylinder it was
made for, centred on the water at -5° and mirrored past its ends at about -40° and +22°,
where the side woods hide the seams, so its trees keep their shape at 280 m. The lake runs
from the layout's shore (PARK_FN's `SHORE`, every 5 m across, from
`build/notes/park-plan/tables.py`) back to that forest; the woods' near edges (`EDGE_L`,
`EDGE_R`, the same script) mark a darker leaf-strewn ground under them (`park_woods`: litter,
the canopy's shade, the sun in flecks), fields past the band; the road 7 m wide, its swept
middle with it. The tuner's far plane (600 units, some 157 m at the view out's eighth)
clipped the far shore and the lake past it: OUTSIDE_VERT keeps the far layers just inside
it, as the mesh orders them, not the depth. From the window the road barely shows at its
grazing angle; the water shows across the middle until step 2's trees close it.

Step 2 done (2026-12-01): `view_out::GROVE_TREES` holds the layout's 45 trees (all but the
alleys' limes), written by `build/notes/park-plan/trees.py` farthest first; PARK_FN's
`CARD` the solitary oak and the same 45 in the same order (46 shadows). Heights: the
layout's crowns of 16, 20 and 24 m as trees of 24, 26 and 28 m (±1.5), the spruces 27 m,
the tall trees 31 m, the near shore's lone tree 18 m, smaller in the reference. Broadleaves
are limes and maples most, an oak or a birch among them by a hash; the spruces and tall
trees are limes until step 3 bakes their own. All 45 are impostors for now; the back rows
can become cheaper copies if step 7's numbers ask for it. The water shows from the left
wood (-17°) to the right wood (18°) beside the oak; the reference's small hazy trees at
10-18° past the oak aren't in the layout.

Step 3 done (2026-12-01): eight baked species (`trees::PARK_SPECIES`): maple, oak, lime,
birch, ash (few steep paired limbs, open), Norway spruce, tall lime, and a wider lime. The
spruce is a cone (`Growth.crown_profile` w below 0 now narrows as `(1 - u)^-w`; its x at 1,
as at 0.4 its boughs were stubs), its needles a deep blue-green in the bake. The tints moved
from orange-red toward the reference's gold (lime 0.8, maple 1.0, ash 0.68, oak 1.1).
`trees.py` deals limes and maples most, ash, then an oak or birch; the spruces their own,
the two tall trees an ash and a tall lime. The bake: each species a row of four views 512
texels a side across ±6° at -7° (the room's parallax at 55-120 m), blended two at a time
in GROVE_FRAG, each drawn at 1024 and box-filtered down (`GROVE_DOWN_FRAG`: the albedo
averaged with its coverage, the normal and depth the nearest covered texel's); the twigs
(the wood's ribbons, levels 3-4) baked too, at least 0.7 of a fine texel wide; the bark
furrowed grey-brown per species. The atlases 2048 × 4096, two RGBA8 (64 MiB and the
albedo's mips), as much as the 3072 × 2048 of before plus the two more species. Bake 350 ms
on the Mac for eight species. Left for the fine-tuning: the woods' trunks read pale grey
(their sky AO comes out near 1); the spruces are more columnar and ragged than the
reference's broad cones; close up (a 40° lens from 30 m) the ray-march still streaks.

Step 4 done (2026-12-01): with the grove baked, the view out is made again with the far
trees as cards cut from its atlas in place of the band (`view_out::forest_cards`, `Forest`
the species' bounds and heights from the bake; `MAT_FOREST`, PARK_FN's `park_forest`):
the horizon's forest strip at about 900 m (two rows every 9 m over ±85°), the fields past
the woods (36 places a side from 140 m to 660 m between 40° and 85°, most of them copses of
4-11 trees), and the far shore's forest along `band_reach`, four rows 6 m apart with trees
some 6 m along, patches of spruce among the limes and maples. About 1,000 cards, farthest
first in the mesh; the species' second or third view, mirrored at random; lit flat by the
sky and the sun through the leaves looking toward it, hazed as the lawn is. The band's
picture stays for the park without the grove, and still casts the far shore's shadow. The
band's shade behind its curve now stops at its ends, so the fields past ±64° are lit.

Step 5 done (2026-12-01): the lake mirrors what stands past it (PARK_FN's `park_reflect`):
the reflected ray from each water pixel tried against the woods' trees (CARD's 45 planes,
the nearest hit with the grove's albedo lit as the far cards are) and the far shore's
curve (the band's picture there, hazed for its distance as the cards are), both a few mips
soft, over the sky's reflection. The ray traced is the true one: the water's 0.04 lift of
its reflected sky, against a blown-out horizon, sent it over the treetops. Ripples at 0.6
of before, calm as the reference's water. From the window the strip reads as a soft hazed
mirror; it is less bright than the reference's, whose sky is clearer and sun lower behind.

Step 6 done (2026-12-01): the grove's species are baked for the season shown
(`trees::park_in_season`, `render3d::grove_season`, set by the tuner's `--season` and when
the season changes): autumn as grown; spring's leaves 0.12 on the tint ramp and 0.85 as
many; summer's at -0.25 (the crown's outside and top still add their turn) and full;
winter bare but for the spruce. A change of season bakes again, and the view out's forest
is made again from the new bake (`GroveGpu.bakes`). The grove stays on by default only in
autumn (`--grove on` for the others); under `--light physical` spring and summer still blow
out even in the room (the camera is metered for autumn), and the lawn keeps autumn's leaves,
both for the multi-season work in "Next steps" 4. Shots with `--camera-ev -7`:
`build/b134/s6/seasons.png` (local).

Step 7, the Mac's part (2026-12-01): the park is timed on screen, as headless shots never
draw it (`build/b134/onscreen_bench.sh`, `quick_bench.sh`, local; median ms a frame under
the quiet lock, the user's 5K screen, `--light physical --season autumn --woods ours`):

| View | before task 134 (90567986) | steps 1-6 | grove off | after step 7 |
|---|---|---|---|---|
| outside (`--plan-eye 4.5,7.4,1.6 --plan-at 4.5,40,2.6 --fov 70`) | 39 | 119 | 9 | 59 |
| chair (`--view table-window`) | 35 | 49 | 19 | 42 |

The impostors' march was most of it: 24 steps cost three times as much over 45 trees. Now
10 steps, with the coarsest mip read first along the chord to skip the sky round a crown
(`grove_any`; 77 → 68), and the 17 trees past 95 m are the forest's cards instead of
impostors (`view_out::GROVE_CARD_M`; 68 → 59), keeping their shadows and reflections.
Blending the two views only halfway between them saved nothing (61) and was left out.
The tablet wasn't attached: its numbers (`tools/perf/tablet_room_bench.py`, the chair's
view and the walk's look out) are still to take.

## After step 6: the order (2026-12-01)

The look comes first on laptops and desktops; the tablet waits for later sweeping passes of
optimizing, simplifying or cutting for it (step 7's tablet numbers wait with them). The
results so far: `build/notes/task134/index.html` (local).

The order as the user set it (2026-12-01, a fresh session): one step at a time, each with
on-screen shots checked against *Golden Autumn Oak Lawn*, the Mac's timings
(`build/b134/quick_bench.sh`, the look not traded for speed) and a commit.

0. **Shadows from the trees as they stand** (the user: "it would already look considerably
   better"): the near 3D maple's sun shadow on the park's lawn, long toward the window; the
   far shore's shadow from the forest cards instead of the old band picture and its shafts;
   the woods' shadows taking their crowns' shapes as seen from the sun, not streaks.
1. **The spruce rebuilt as a Norway spruce**: a cone about 0.35 of its height across, a sharp
   leader, limbs in tiers that run level, sag and turn up at the tips, branchlets hanging
   under them (the northern comb habit), needle sprays instead of leaf clumps, a lighter
   blue-grey green, the trunk bare only near the bottom. The target is 3D Shaker's renders in
   `build/notes/spruce-ref/` (Superhive, the Picea pair), a look target only, never data
   (their licence forbids redistribution). Then lime, ash, tall lime, birch and maple compared
   the same way with their Blender Trees collection, listing what differs for each before
   changing it.
2. **The ground's shape and what grows on it**: the solitary oak sitting in the ground, the
   lawn rising round its roots as the maple's does (as in the concepts); the woods' floor
   darker and more shaded under the canopy and not quite level, most of all on the right,
   without overdoing it; a few bushes as an understorey at the woods' edges; perhaps a very
   gentle rise and fall across the park. Shots of the last two go to the user before they
   are kept.
3. **The light against the reference**: backlit and gold under a clearer sky, where ours is
   overcast and grey (this colours the lake's mirror too); with the fine-tuning the old brief
   left for after: bark lighter, impostors darker (to meet in the middle), the woods' pale
   trunks (sky AO near 1), streaks in the impostors' march close up, the road barely showing
   from the window.

Later, in this order: the house's side of the road (left out of the layout steps); the
seasons ("Next steps" 4: spring and summer blow out under `--light physical`, the lawn keeps
autumn's leaves, winter's snow and ice); the hero oak's tablet LOD, the near ground's 3D
leaves and the leaf carpet (the acceptance criteria); the baked blur (`BAND_BLUR`,
`OAK_SOFT`) out once task 111's lens blur works; the tablet's sweeping passes.

Step 0 done (2026-12-01, the Mac): the park's sun map (`render3d::ParkSunGpu`). Each tree
outside is drawn once as the sun sees it (an orthographic view along the sun round its
bounding sphere, 1024 a side box-filtered to a 512 tile, RG8: coverage and the nearest
texel's depth along the sun): the eight species with the grove's bake (unturned and
unmirrored, so a woods tree's shadow is its species' crown), the 3D maple and the 3D oak
from their own meshes (`make_park_sun`, their bounds kept with them, `mesh_bounds`). Then
every tree but the maple, the 45 woods trees, the oak and the 650 far trees short of 700 m
(the fields' copses and the far shore's forest; not the horizon's strip), is drawn as a
sun-facing quad of its tile, multiplied into one R8 map 4096 × 2048 along the sun (about
1,180 × 190 m: 29 cm across the sun, 9 cm up it, so some 35 cm along the ground under a
15° sun). A flat lawn meets each sun ray once, so a ground point's light is the map's
there (`PARK_SUN_FN`, softened 0.6 m), times the maple's own tile, whose penumbra grows
with the distance along the ray to its nearest leaf (0.012 a metre). The near 3D grass and
fallen leaves read the same map in their vertex stages (`NEAR_SUN_FN`); their hand-made
darkening under the maple's crown is gone. The band's shadow, its shafts and the shade
behind it went with the woods' card loop. The sun is 15° up and 12° left of straight out,
so the maple's crown shadow lands on the house (the existing `tree_map` already draws it
through the windows) and on the lawn only its trunk and low limbs: a long streak toward
the window. Remade when the sun, the grove's bake or the drawn trees change: 9 ms on the
Mac (with the grove's bake 350-450 ms). The light is still overcast and soft (step 3), so
the shadows read gently in the lit picture; the sun term alone shows them plainly
(`img/s0-sun-*.jpg`). Water takes the shadow only in its glint, as it should.

| View (Mac, on screen, ms a frame) | before step 0 | after step 0 |
|---|---|---|
| outside | 58.8 | 51.3 |
| chair | 41.3 | 40.7 |

Step 1, the spruce (2026-12-01, the Mac): built whole by `trees::grow_spruce`
(`tree_spruce.goose`) instead of the broadleaf habit: a leader of 28 segments to a point;
whorls of 5-7 boughs every 0.03 of the height (closer toward the top), their reach a cone
0.35 of the height across with the shoots beside them, bare below 0.11; each bough level
to a little up (more up near the top), sagging to its middle and turning up over its last
third; under it hanging comb branchlets (longest low in the crown), beside it short level
shoots; needle sprays (cards of kind `SPRUCE_SPRAY`) along both and the bough's outer part.
The grove's leaf bake draws a spruce card as a spray worked out in the shader (`spray`: a
shoot down its middle, needles combed forward either side, narrowing to the tip, the tips
and outer needles paler), not from the leaf atlas: the needles are under a texel at the
bake's 3 cm, so no atlas cell was spent on it; a 3D spruce seen close would want a spray
texture made as the maple's leaves are. Colour a blue-grey green (linear 0.022, 0.042,
0.034, tips 0.055, 0.082, 0.07). Against the renders (`img/s1-spruce.jpg`): the cone, its
tiers, the leader and the bare foot read; its top third is still thinner and its spray
tips less pale than theirs, partly the overcast light (step 3). Bake 410 ms as before;
outside 52.8 ms, chair 41.7 ms (one run each, the same as after step 0).

Step 1, the broadleaves against Maxtree's renders (the user's picks, 2026-12-01; saved local
in `build/notes/species-ref/`, look references only, never data; our species cut from the
grove's atlas beside them in `build/notes/task134/img/s1-*-compare.jpg`). What differs,
before changing anything (the renders are summer; our autumn colours stay):

- All: our leaf clumps are too big for the bake, so crowns read as blobs of confetti with sky
  and trunk showing through; theirs are full shells with a fine bumpy texture and dark
  interiors. Our trunks show up through the crowns (a leader to the top); theirs vanish in.
- Ash (V146 the user's favourite): ours a narrow vase on a long bare trunk, its crown only in
  the top half; theirs broad and rounded, about as wide as tall, the trunk forking at a
  quarter to a third into a few stout limbs climbing and spreading, the crown from about
  0.25 of the height, airy clumps of pinnate leaves with sky between, a paler grey bark.
- Lime (V100): ours roughly ovate but sparse; theirs a dense ovoid to cone, widest in its
  lower third, a soft point on top, the crown down to about 0.2, the lowest limbs arching out
  and drooping, little sky through.
- Tall lime (V87): ours a narrow column bare to 0.35 and widening upward; theirs a tall dense
  ovoid-cone, widest low (about 0.45 of the height across at a third up), the crown from
  about 0.15, its outline layered in bumps.
- Birch (V146): ours a compact dense ovoid blob; theirs tall and slender (0.3-0.4 of the
  height across), sparse and airy, the white trunk seen to the top, limbs climbing then their
  fine twigs hanging in long curtains, small leaves in a fine stipple, the trunk's foot dark.
- Norway maple (V87, V26): ours round with holes and its leader showing; theirs a broad dome,
  old ones wider than tall, a short trunk forking into several stout limbs, the crown from
  about 0.25 and reaching low at the sides, a dense outer shell of clumps with few gaps.

Step 1, the ash (2026-12-01, the Mac): 23 m, the trunk to 0.3 of the height with eight limbs
from 4.6 m spreading 58° low to 28° high (no leader), so it forks low into stout limbs; the
crown an ellipsoid 20 m across and 17 m high from about 5 m; more branches and twigs
(children 8, 12, 9, 7), smaller leaves (0.13 m) in a 3.3 m shell, leafy 0.95. A codominant
split (`Growth.pipe.z`) was tried first: its fixed stem angles left a V-shaped crown, empty
low at the sides. Sheet: `img/s1-ash-after.jpg` (the grove's bake with its AO, over the
renders' grey). Bake 388 → 460 ms (more leaves); outside 61.6 → 59.2 ms, chair 45.8 → 43.7
ms (one run each, within the noise).

Step 1, the Norway maple (2026-12-01, the Mac): 17 m (was 19), the trunk stopping at 0.25 of
the height so eleven limbs fork from it at 2.6 m (70° low to 30° high) with no leader
showing; the crown 22 m across (1.3 of the height, was 0.93) and from about 2.5 m, more
branches and twigs (children 11, 12, 9, 7), leaves 0.17 m in a 3.4 m shell, leafy 0.92.
Sheet: `img/s1-maple-after.jpg`; from the window (`img/s1-maple-ref.jpg`) the woods on the
right read fuller and more closed. Bake 460 → 533 ms. The Mac was noisier than in the
morning: three runs gave outside 56.0-59.8 ms and chair 41.6-45.3 ms before, 60.6-65.5 and
46.9-49.9 after, so the denser crowns may cost a few ms at the chair.

Step 1, the birch (2026-12-01, the Mac): 22 m (was 18) and 9 m across (0.41 of the height,
was 0.53), the trunk to 0.96 of the height; fifteen limbs from 4 m, climbing (44° low to 22°
high); branchlets and twigs sagging hard (sag 0.5, 0.8, 0.5) and, with
`Growth.hanging_twigs` (attraction -2.2), those from under level wood hanging, into
curtains; leaves 0.1 m (was 0.17) and fewer (leafy 0.62), a yellower tint (autumn 0.72,
was 0.55). Sheet: `img/s1-birch-after.jpg`. Still differs: the trunk straight where theirs
leans and wanders, and its foot not dark. Bake 533 → 553 ms; outside 63.4 → 61.4 ms, chair
44.0 → 45.7 ms (one run each, within the noise).

Step 1, the lime (2026-12-01, the Mac): with `Growth.crown_profile` (1, 0.32, 0.9, -0.55),
an ovoid cone widest at a third of the height, full at its foot and narrowing to a soft
point; 15.6 m across (was 14.8), the leader to 0.74 of the height (was 0.8); eighteen limbs
from 3 m (64° low to 34° high) and denser twigs (children 18, 12, 9, 7, its own copy of
LIME_HABIT), leaves 0.16 m in a 3.2 m shell, leafy 0.92. Sheet: `img/s1-lime-after.jpg`.
Bake 553 → 661 ms (the four species so far have added 270 ms to it, all leaves);
outside 60.2 → 60.2 ms, chair 47.4 → 45.5 ms (one run each).

Step 1, the tall lime (2026-12-01, the Mac): its own branch now (the wide lime keeps the old
one): 28 m, with `Growth.crown_profile` (1, 0.3, 0.9, -0.7) a dense ovoid cone widest at
0.3 of the height, 13 m across, from 3.4 m (was bare to 0.35 of the height and widening
upward); twenty-four limbs (66° low to 34° high), children 24, 12, 9, 7, leaves 0.17 m in a
3.2 m shell, leafy 0.92. Sheet: `img/s1-tall-lime-after.jpg`. Bake 661 → 840 ms. With 7 s
the bench's window lost its frames to the longer start, so `quick_bench.sh` now runs 10 s.

The five broadleaves together (`img/s1-tall-lime-ref.jpg` against `img/s1-ref.jpg`): the
woods read as a fuller, closed canopy, nearer the reference's; the grove's bake 388 → 840
ms, all of it leaves (remade only with the season or the sun); two runs each, outside
57.4-57.9 → 61.5-64.0 ms and chair 44.1-45.8 → 46.2 ms, so the denser impostors cost some
4-6 ms looking out. For the tablet's passes: fewer, larger clumps per twig would cut both.

Step 2, the ground (2026-12-01, the Mac): the park's ground rises over LAWN_Y
(`view_out::ground_m`, PARK_FN's `park_rise` the same, with its slope for the sun's light and
the sun map's ground point): level near the house and at the lake, rising under the woods
(0.8 m on the right, 0.4 m on the left, not quite level); the lawn mesh 96 × 96 so the trees'
feet (`grove_foot`, `forest_card`, `put_sun_tree`) stand on what it draws. A swell across
the open lawn (`SWELL_M`) was tried at 0.3 and 0.6 m and went unseen under the soft light
(`img/g2-swell.jpg`): 0 for now, to try after step 3. The solitary oak on a mound 0.3 m high
round its roots (`mound_m`): its own fine patch (`oak_mound`) drawn with the lawn, then again
after the oak by `draw_mound` at the depth the oak's squeeze gives its true place
(OUTSIDE_MOUND), so its front hides the trunk's foot (`img/g2-oak-mound.jpg`). The woods'
floor darker (WOODS_SKY 0.74, WOODS_SUN 0.1). Bushes at both woods' near edges (`bushes`):
the maple's and the wide lime's cards sunk 0.34 of their height and cut at the ground, shaded
(BUSH_SHADE), drawn after the woods' impostors (`draw_bushes`, OUTSIDE_BUSH); placeholders
until a generator of their own (follow-up 4). Outside 59.3-61.5 → 63.5-64.2 ms, chair
45.5-45.9 → 46.4-47.6 ms (two runs each).

Follow-ups from the user (2026-12-01, after step 1), smaller things:

1. From above (`img/s1-after-above.jpg`) the solitary oak stands on the road, and some of
   the woods' front trees too. Bring the road a little nearer the house and the oak nearer
   still, so both sit clear. The road is PARK_FN's `path_z` (62 m out behind the oak); the
   oak is `view_out::SOLITARY_OAK`, kept equal with PARK_FN's `CARD[0]` and `OAK_FOOT`
   (and `view_out::mound_m` follows it).
2. The birch's bark is too stark and shows from afar: its bake (`GROVE_WOOD_BAKE_FRAG`,
   species 3) draws regular high-contrast horizontal bands. Make it more natural: mostly
   pale with sparse, irregular dark lenticels and patches, darker toward the foot.
3. The maple's lower crown still makes a bowl; the best reference (V87, left) is shaped
   like the clubs suit: lobes bulging out at the lower sides, the top less so. Possibly a
   limit of the habit; fix it if it comes easily (the low limbs' reach, `Growth.hierarchy.w`,
   or a lobed envelope).
4. Bushes: step 2's are the grove's maple and wide lime cards sunk 0.34 of their height,
   which read as small tree crowns (limbs inside, an autumn tree's orange). Real undergrowth
   wants a generator of its own: many stems from the ground, no trunk, small dense leaves,
   greener and shaded; then more of them, placed properly along the woods' edges.

Follow-up 1, the road and the oak (2026-12-01, the Mac): the road 4 m nearer the house (57 m
out behind the oak, 49 m at the window's sides; PARK_FN's `path_z`), the solitary oak 12 m
nearer (46 m, was 58; `SOLITARY_OAK`, PARK_FN's `CARD[0]` and `OAK_FOOT`). From straight
above its crown (some 14 m across) now only reaches the road's near verge, as the
reference's does, and the woods' front trunks keep a strip of floor before the road
(`img/f1-*-top.jpg`, `f1-*-above.jpg`); a first try (road 58, oak 51) left the crown across
the road. From the window the oak reads larger, nearer the reference's (`img/f1-*-ref.jpg`).
Outside 62.2 → 62.9 ms, chair 44.2 → 43.8 ms (one run each).

Follow-up 2, the birch's bark (2026-12-01, the Mac): the grove bake's birch (species 3 in
`GROVE_WOOD_BAKE_FRAG`) no longer draws sine bands. The vertex stage passes the height over
the foot and the branch's radius (`v_hr`, metres); the bark is a pale paper (0.44, 0.42,
0.38, warm and cool by a soft noise), lenticels as short dark dashes across the stem in one
cell of four (25 × 12 cm cells, each dash its own length and place), a few dark patches
from a thresholded noise, the foot black and cracked below some 0.3-3 m with pale islands
left, and wood under 3-7 cm across grey-brown. In the atlas the trunk is only about four
texels wide, so the dashes show as sparse flecks; from the window the birch reads pale with
a dark foot instead of a striped pole (`img/f2-birch-ref-crop.jpg`, before left; sheet
`img/f2-birch-sheet.jpg`, the trunk at 3× `img/f2-birch-trunk.jpg`). A first try with 6 cm
cells was too clean: the marks fell under a texel. Outside 61.1 → 61.1 ms, chair 43.4 →
43.1 ms (one run each).

Follow-up 3, the maple's crown (2026-12-01, the Mac): PARK_MAPLE now grows under
`Growth.crown_profile` (1, 0.4, 0.45, 0.45: widest at 0.4 of the height, under half full at
the fork, a round top) with the low limbs' extra reach (`hierarchy.w` 0.15), the fork at
3.2 m (was 2.6), the highest limbs 18° from upright (was 30°) so the top fills, and a new
`Growth.lobe` (0.22, 0.58, 0.08): a waist cut into the envelope at 0.58 of the height, so
the top reads as its own narrower lobe over the lower sides bulging out, the clubs of V87's
left tree, instead of a dome over a bowl. Five tries (`img/f3-maple-tries.jpg`): the reach
alone at 0.5 grew a haystack to the ground, then a skirt; the waist with a pointed top a
pagoda; rounder, steeper-limbed tops filled it. Sheet `img/f3-maple-sheet.jpg`; from the
window the right woods' maples change subtly (`img/f3-*-ref.jpg`). Outside 61.2 → 61.3 ms,
chair 43.6 → 43.6 ms (one run each).

Step 3, the light against the reference (2026-12-01, the Mac): measured by region against
*Golden Autumn Oak Lawn* (`build/b134/l3/meas.py`, local: mean luma and saturation of the
sky, both woods and the near and far lawn). Ours had pale grey woods (luma 0.49-0.63,
saturation 0.31-0.41, the reference's 0.22-0.35 and 0.62-0.77), a white sky and a flat lawn.
What made them, found by diffing builds and scaling one term at a time:

- The haze and the sky's fill took their colour from `sky()`, the sun's aureole and halo
  with it: toward a low sun that ran several times the open sky (the aureole's 19.5° term
  still 0.66 at 30°), a bright veil on the woods by the sun and fill in the lawn's shade.
  PARK_FN's sky light and haze now take `sky_air`, the sky without the sun's terms; the
  dome still draws them.
- The impostors were lit the same right through: the bake's sky AO is near 1, and the low
  sun reached the up-facing leaves on the crowns' near side. GROVE_FRAG now shades a crown
  by itself: the hit point in the tree's sphere (the ray's crossing of its middle plane moved
  along the view by the bake's depth) and the chord from it toward the sun, `exp(-1.6
  chord)` (GROVE_SELF), on the sun (down to 0.12) and the light through the leaves; their
  sky fill 0.5 of before and warmer, the crowns' interiors down to 0.2 of it. Their
  coverage ramp steeper (0.05-0.35 of the march's alpha, was 0.06-0.65), so less sky
  shows through a crown.
- The far cards (`park_forest`): sky 0.45 (was 0.8), the light through the leaves from
  `pow(alb, 1.3)` as the impostors', 0.35.
- The painted sky a clearer blue (ZENITH 0.28, 0.44, 0.72; HOR_COOL 0.62, 0.70, 0.82;
  HOR_WARM 0.98, 0.82, 0.56); the lawn's sun 1.9 (was 1.5), its sky 0.5 (was 0.45); the
  dome's painted ground below the horizon (`LAWN`) darker to meet the lawn where its mesh
  starts (from just outside the window: 0.353 against 0.343; the sill hides it from inside).
- The solitary oak's bark 1.3 of the shared bark colour (was 0.85, `OAK_BARK`); backlit, its
  trunk stays near a silhouette (`img/l3-oak-bark.jpg`).

Now (`img/l3-vs-reference.jpg`: the reference, before, after): the sky blue overhead and gold
by the sun; the lawn in the reference's light and shadow stripes, the sun through the gap
over the lake as a lit lane; the woods modelled, lit on their tops and shaded on their near
sides, and more saturated (right woods 0.49 → 0.38). Still off: the left woods by the sun
stay paler than the reference's (0.51 against 0.35, the cards have no crown to shade); the
far lawn is in the woods' long shadows (a 25 m tree at 15° throws some 93 m), darker than
the reference's sunlit middle lawn (0.28 against 0.44), which a higher sun would fix but
moves the room's light; the lake's mirror is still grey-white toward the sun. Tried and set
aside: `--season-air clear` (blows the view out); the veils (`--sun-eye`, `--sun-veil`)
change nothing here. Outside 61.6-63.0 → 62.0-62.1 ms, chair 43.4-43.8 → 45.7-45.8 ms (two
runs each: the chair perhaps 2 ms dearer).

## Acceptance criteria

- [ ] Midground park (12–65 m) shows 12–18 multi-view lit impostors from 4–6 distinct
      autumn tree shapes, holding perspective across all three windows and casting ground
      shadows
- [ ] Near ground (2–12 m) shows instanced 3D curled maple leaves reusing `leaf_shape` /
      `leaf_marks` in one draw call with no per-frame allocation
- [ ] Mid/far ground replaces `PARK_FN`'s ovals and flat-`mean` cutoff with an anisotropic
      mipmapped maple-leaf carpet tile that blends smoothly into distance
- [ ] Distant treeline/background has no baked blur; any background softening comes from
      lens DoF (task 111)
- [ ] Outside matches the `--light physical` `4b` camera exposure without local-adaptation
      halos or scorching on interior shots, and the non-physical default look is unchanged
- [ ] Bake time, memory, and outside-pass cost recorded per tier, and `docs/decisions/`
      updated for the removed baked blur

## The splat oak (branch `oak-splat`, 2026-11-30)

The habit-grown 3D oak (`7ab4b170`) read as a maple: 9,423 maple-atlas leaves of 26 cm in
the maple's orange, on the habit task 133 parked as unlike the splat. The light tuner's
`--oak splat[,LEAVES[,LEAF_M[,YAW_DEG]]]` grows the solitary oak from the local splat
instead (`tools/oak_splat.py` writes `build/notes/tree/oak-splat/oak.txt`; the splat has no
license, so its data stays local). It is on by default since 2026-12-01 (`--oak habit` turns
it off); where the file isn't, as on the tablet and in a release, the habit's oak stays:

- Wood: the skeleton's 10,673 nodes as chains of one order (tubes for orders 0-2, ribbons
  past them), radii by the pipe model at exponent 2 fitted to the measured trunk, chain
  ends tapered to 0.35, and three smoothing passes along the chains.
- The trunk's foot: the skeleton's root node lies 0.04 H off on a root and climbs back by
  0.06 H (an S-turn the user flagged). The trunk now stands at the middle of the wood
  splats below 0.05 H and runs straight to the skeleton's first node above 0.10 H. An even
  flare (1.6 times) read as a skirt, "wider in both directions"; tube roots on the lawn
  read as sticks, and can't sink, as the oak draws over the lawn in its own depth range.
  So the trunk's rings swell toward five buttress bearings instead (`buttress` in
  oak.txt, `Tree.buttress` in `tree_mesh.goose`'s tube, 36 sides): the foot's widest way
  in the splat, the skeleton's root, three in the gaps; swell 0.6-1.3 of the girth at the
  ground, easing out cubically by 0.08 H, and an even flare of 0.15 under it. Yaw 90° puts the
  splat's front, as `splats-front.png` shows it, toward the house.
- Leaves: 53,380 rosettes, one per 0.011 H cell of the leaf splats, each a short shoot's
  tip carrying up to 14 separate leaves turned out by the golden angle; 380,000 leaves of
  13 cm asked for, 324,505 made. Tint from the splat's hue (27-54°, median 42°, low
  saturation) onto the ramp's lime to gold, saturation 0.85 of the maple's.
- Cost at setup on the PC: 0.48 s; 45,872 tube and 7,682 ribbon triangles, 324,505 leaf
  cards (the habit oak 28 ms, 5,564 and 1,948, 9,423).
- Still to do: an oak leaf in the atlas (the cards still draw maple outlines, narrowed to
  0.55); the crown still thinner than the splat's; the frame cost per tier; a tablet LOD;
  the habit oak grown to match it for the app (task 133), or the splat's license.
- Fine-tuning for later (the user, 2026-12-01): the oak's bark a little lighter, toward the
  reference's grey-brown trunk, and the impostors a little darker, to meet in the middle
  (not overdone); the lawn rising a little round the oak's roots, as it does round the
  maple's, not flat to the foot.
