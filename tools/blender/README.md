# Blender

The library room in Blender, for reference renders with Cycles to judge the app's light
against a path tracer (task 120). Two steps: the Goose exporter writes the room's meshes
and light from the program's own code, and `scene.py` builds the Blender scene from them
and renders one of the light tuner's views.

## Run

From the repository's root:

```sh
python3 scripts/mac.py tools/blender_export.goose -o build/blender/export   # render3d needs the patched goose_gfx
GOOSE_GFX_HEADLESS=1 build/blender/export   # room.obj, scene.json and the surfaces' maps
/Applications/Blender.app/Contents/MacOS/Blender -b --python-exit-code 1 \
    --python tools/blender/scene.py -- --view close --samples 512
```

The reference has by default everything the tuner's `--light physical` draws by default
(2026-12-08): the room's maps and finished woods, the maple outside (the export's `--tree`),
the season's air (`scene.py --sky autumn`) and the park through the windows (`--view-out
pictures`). Leaving a part out (`--tree off`, `--sky off`, `--view-out off`, `--maps off`,
`--wood off`) is an opt-out for one comparison, to be said beside its numbers.

By default (task 148) the export bakes the surfaces' maps (`--maps on`) and `scene.py`
finishes the woods as the tuner's `--woods ours` (`--wood ours`), so Cycles draws the floor,
the panelling and the open bookcases, the wallpaper, the glazed case, the books and the table
as the app's `--light physical --season autumn --woods ours` does. On an M1 Pro the maps cost
the export about 20 s (21 s against 0.9 s). At 960 × 540 and 512 samples (the room view
before task 148's books and normals) a render took 67 s flat, 67 s with the maps and 68 s
with the finished woods (69, 70 and 74 s from start to end: `--wood ours` reads the stains'
ranges from the maps). At 1920 × 1080 and 512 samples, the defaults now against the flat
room in task 148's four views: 147 / 117 s, 119 / 102 s, 185 / 168 s and 173 / 158 s. The fast flat export is `--maps off`: no maps are written, and
`scene.py` then draws the room's surfaces and woods at their mean albedos, for the light alone
(`--textures off` makes everything matte as well). `--maps off` leaves maps already in the
directory, which `scene.py` then reuses (a cache, if the room's surfaces haven't changed);
export into an empty directory for a flat room. `scene.py --wood off` keeps the maps
unfinished (the panelling's field and the table's maps unstained).

`scene.py` writes `build/blender/<view>.png` (AgX), `.exr` (multilayer: the combined
image and the diffuse passes), `-light.png` (the diffuse light alone, direct and
indirect without the albedo: the light the app's shading puts on a white surface),
`-combined.npy` (the combined light, for `app_camera.py`), and `.json` (the time and the means). Its flags: `--view NAME` (or the tuner's `--plan-eye X,Y,Z
--plan-at X,Y,Z --fov DEG`), `--out PATH`, `--size WxH`
(960x540), `--samples N` (512, denoised), `--exposure EV` (0), `--textures on|off`,
`--device gpu|cpu`, `--pano X,Y,H` (an equirectangular panorama from that plan point in place of a view, 1024 × 512, the window wall in the middle: the truth for the tuner's `--env-pano`), `--save-blend` (a `.blend` beside the render, to open in Blender),
`--caustics on|off` (the glazed case's panes' caustics, on; see Materials),
`--sky SEASON|FILE.json|off` (the sun and the sky from the season's air: `sky_model.py
--season` run into the scene's `sky-SEASON.json` at the export's sun height, two seconds, or
`sky_model.py`'s file; autumn; off the export's sun and one sky colour), `--view-out
pictures|emit|off` (the park through the windows, the lawn, the tree line and the oak lit by
the sun and the sky; pictures; emit their pictures as their own light, for
`outside_table.py`), `--paper physical|look` (the wallpaper as the app's `--light physical` draws it, the default,
with its engraved mask, `--paper-mask engraved|today`), `--wood ours|picks|SPEC.json|off` (the
panelling and the open bookcases, the table and chairs, and the floor as finished woods, as
the tuner's `--woods`; the specs in `woods/`; ours by default, off the maps unfinished).
Hold the GPU lock while rendering (`agents/perf.md`).

The exporter's flags set the room as the tuner's do: `--table-at X,Y`, `--sun AZ,HEIGHT`,
`--sun-take K,H` (the sun's strength over the clear sky's and the height its colour is taken
as: `--light physical`'s autumn sun, 0.25 and 8 degrees, by default; 1,-1 the clear sky's),
`--window-turn DEG`, `--table-turn DEG`, `--lace-hang M`, `--books`, `--chairs`, `--rug
on|off`, `--box-window on|off` (task 127's box window, on; off window B, to be dropped), `--backs on|off` (the casements' backs, which the room's mesh leaves out since they
face away from the room; on, or the space between the panes takes too little light). `--tree on|off` (on) adds the hero maple outside the windows as the tuner's `--tree-draw all` draws it with the
shell (`render3d::grow_drawn_maple`, culled to what the windows show or cast through, at its sun). It is the
Espoo QSM scan (`build/notes/tree/espoo-maple/maple.txt`, written by `tools/qsm_maple.py`, found from
the repository's root or `tools/`) at the tuner's height, yaw and place; `--maple
qsm[,HEIGHT_M[,YAW_DEG[,DX_M[,DZ_M]]]]|habit` is the tuner's flag (`render3d::set_maple`), and `habit`
the procedural maple at the tuner's growth. The export prints the maple it grew, with its
counts and bounds as the tuner's `--shot` log gives them, writes it as `scene.json`'s `maple`
(and `scene.py`'s `.json`), and warns when the scan's file is missing, since Cycles then gets
the procedural maple. The parts: `tree_wood`
(the tubes with their junctions and roots, and the twigs' ribbons at their true width turned to the house) and `tree_leaves` (the
flat cards, uv into `leaf_atlas.png`, written beside room.obj at the leaves' mean tint, each leaf's
own tint over it in the vertex colour); `scene.py` gives the bark `TREE_WOOD_FRAG`'s colour and the
leaves the atlas, cut at half its alpha, `--tree-through` (0.35) of their light on through. `--maps on` (the default) also makes, on the GPU with the app's own code, the pictures the
surfaces read (the defaults are the tuner's at its default placement, less-turned):

- `table_albedo.png` (sRGB, the polish's roughness in alpha) and `table_normal.png` (the
  normal's x and z in r and g, the wear's patches in b): render3d's bake of the table's
  wood (autumn, the flame mahogany, as the tuner).
- `wall_albedo.png` and `wall_normal.png`: the panelling oak's field as render3d bakes it
  (`BAKE_FRAG`'s mode 5, 2048², a tile of `WALL_FIELD`), the roughness in alpha, its slopes
  along u and v in r and g.
- `floor_albedo.png` and `floor_normal.png`: the floor drawn by `ROOM_FRAG` itself, unlit
  (its `SURFACE_OUT` define), laid out in the floor's uv, as the tuner's `--light physical
  --woods ours` draws it (`PHYSICAL_COAT`, `room_woods`' floor finish and plank shape): the
  herringbone, each plank's place in the oak's field, its tone, the patched ones, the wear
  round the table and along the room, the darker wax along the walls, the scratches, all
  stained, the joints' edges rounded and not darkened; the base's roughness in alpha; the
  normal's slopes along u and v in r and g (the grain, the planks' tilt, the rounded joints)
  and the wax film's in b and a (8 bits). A texel is `--floor-mm` millimetres (2: 4500 ×
  3500, about 35 MB).
- `case_albedo.png` and `case_normal.png`: the glazed case's mahogany atlas as render3d
  bakes it (`bake_case`, `BAKE_FRAG`'s mode 6): the figured leaves over the frame's ribbon
  tile, sRGB with the roughness in alpha; the polish's slopes along the field's u and v, the
  fibres' lean in b.

## The frame

Metres, z up, the table's middle (the board's world origin) on the floor at the origin:
x is the table's plan x less the plan's x, y the plan's y less the table's. The plan's own
frame is mirrored against the world's, so the export turns it instead.

## What is exported

`room.obj` has an object for each part and material, named as its material: the shell's
`floor`, `oak` (the wainscot and the open cases), `paper`, `stone`, `plaster`, `ceiling`,
`paint`, `books`, `stove_tile`, `brass`, `cord`; the glazed case's `case_wood` (the oak's
pieces in its bands, `GLAZED_OWN` and `GLAZED_VENEER`) and `case_glass`
(`MAT_CASE_GLASS`, a face a pane); the window's `glass` and `lace`; the
`table_top`, `table_base`, `chair_wood`, `chair_seat`, `chair_trim`, and the `rug`. Each
vertex keeps its normal and its uv as the app makes them (world units on the shell and the
chairs' cloth, the rug's 0 to 1), and a colour: r its occlusion, g its piece's own tone
(the material's fraction). `scene.json` has the sun (toward it, and its irradiance as the
shaders' `sun.light`), the sky's radiance through the windows and the bake's gains, the
albedos from `room_light`, and the named views: `down`, `corner`, `room`, `window`,
`hall`, `stove`, `menu` (the table-window view at less-turned), `front`, `close`, `low`,
`base`, each an eye, a target and a vertical field of view as the tuner frames them.

Each triangle is wound to face its vertices' normals: the app draws both sides and its
winding varies, and a path tracer flips the normal on a back face, which turns a lit
surface black. `scene.py` puts a black box round the shell, unseen by the camera and open
only at the windows' outer openings (`windows` in `scene.json`), since the shell, made for
rasterising, has gaps the sun and the sky would leak through.

`scene.py`'s `.json` also gives the light alone on the table's and the chairs' pixels by
the way each faces (toward the window, away, up, down, along the wall).

## Through the tuner's camera

`scene.py`'s PNG is Blender's AgX at `--exposure`, with no season's grade, so beside the
tuner's `--light physical` shot it differs in the camera as well as the light.
`app_camera.py` (plain Python, numpy and Pillow) writes the picture the tuner's camera
makes of Cycles' light: the tuner's metered exposure from its log, HDR_TONE_FRAG's AgX fit
and the season's grade, with Cycles' radiance taken as the tuner's light as is (units 1,
measured on the sunlit door; the header has how). Shoot both at the same view and size:

```sh
cd tools && GOOSE_GFX_HEADLESS=1 ../build/light_tune --season autumn --light physical --woods ours \
    --plan-eye 6.5,4.3,1.4 --plan-at 2.655,5.403,1.400 --fov 73 --size 1536x1024 --shot ref.png > ref.log
cd .. && Blender -b --python-exit-code 1 --python tools/blender/scene.py -- --wood ours \
    --plan-eye 6.5,4.3,1.4 --plan-at 2.655,5.403,1.400 --fov 73 --size 1536x1024 --out build/x/ref
python3 tools/blender/app_camera.py build/x/ref-combined.npy --log tools/ref.log --out build/x/ref-app.png
```

`--compare tools/ref.png` prints the levels between the two; `--grade none`, `--white`,
`--look` and `--saturation` change the grade, `--ev` the exposure. It takes an older render's
`.exr` too, through Blender's own Python. The port's check, the tuner's `--tone-probe` light
through it against its own shot, is in the header.

## Materials

Each surface at its mean albedo (`room_light`'s) with the shaders' roughness, from
`scene.json`'s `gloss` (the oak, the paper, the plaster, the paint, the stone; the floor's
wax as a clear coat, `rooms::Room.planar`; the brass from `surfaces::LOOK.brass`). The
table's wood from its maps, on the uv the export gives where `TABLE_FRAG` reads them (the
top from above, the edge unrolled, the base its own way, the chairs the plain base's),
recoloured for the base (`render3d::base_wood`, `base_look`) and the chairs (`CHAIR_WOOD`),
under the polish as a clear coat (`tables::Table.coat`), the top with its normal map.
Pictures from `design/materials/`: the chairs' tapestry (`tapestry.png`, 240 mm a tile)
and the rug (`rug.png`), both at a 2.2 gamma. The glass is two panes letting 0.92 each
through without refraction, reflecting 0.6 of Fresnel's; the lace as `room_light` describes
it (`scene.json`'s `lace`, task 124): its mask (`design/materials/lace_f3.png`) on the uv as
`LIGHT_FN`'s `lace_place` lays it, the thread `density` of the cloth where the mask is 1 and
more at a slant, scattering its albedo diffusely, `through` of it on through the cloth and the
rest back (`--lace sheet` the sheet letting `LACE_LETS` through before; `--lace-seen` shows the
thread's own light). The room's surfaces from `--maps on`, as `ROOM_FRAG` reads them, its values in `scene.json`'s
`surfaces`: the floor's pictures over its uv's rectangle (`floor_laid`), finished already, the
oak matte under the wax as a coat of `floor_finish`'s weight and roughness along the film's
normal (`--wood ours` keeps this floor; `picks` lays its own); the
panelling's field a tile of `wall_field` on the uv, each piece's tone and the thresholds by
the vertex colour's g, the grime and roughness by its r; the wallpaper's mask
(`design/materials/wallpaper_mask.png`) a tile of `paper_tile`, mixed from its ground to its
gold print in linear light, their roughness likewise. Without the maps these three keep
their mean albedos.

The glazed case (task 139) as `ROOM_FRAG`'s `mahogany` reads its atlas: the uv is the field's
place, the vertex colour's g each piece's band (the frame's or the figured leaves') and tone
(`case_bands`); the leaves mirrored about their seam every `leaf_period`, the frame's ribbon
tile repeating (`case_atlas`, `case_gutter`, `case_leaf_top`, `case_ribbon`); the grime by the
occlusion, under the French polish (`gloss.case_coat`) along the polish's relief. The fibres'
lean and `mahogany_age`'s wear, wax, fade and dust are left out. Its panes are real glass:
3.5 mm thick (a Solidify modifier on the one face a pane), IOR 1.52, smooth, 0.965 through
square on as `CASE_GLASS` keeps it, each pane's waves and tilt as `CASE_GLASS` draws them by
its own random (the vertex colour's g), a height on the bump. `--caustics on` (the default)
makes them caustics casters and the floor, the books and `case_wood` receivers, the sun and
the sky caustics lights (Cycles' shadow caustics, MNEE, flags on `.cycles` since Blender 3.2,
set where they exist), and keeps Cycles' reflective and refractive caustics on; `off` leaves
all of it off, as before. The first render after the flags change compiles Metal's kernels,
two minutes or so.
The books (task 148) as `ROOM_FRAG` colours them from `design/materials/books_atlas.png`
(`book_spines`): each book's code in the vertex colour's g (`books::material`), its cover and
label from `scene.json`'s `book_cover` and `book_label` (`books::COVER`, `LABEL`, sRGB) and
its fade by `book_fade`; on the spine the atlas's tone, gilt or ink, label and wear mixed in
sRGB as the shader does, the gilt a metal at 0.8 (ink matte), the boards' sides the cover at
0.8, the page edges plain or sprinkled, then a 2.2 power. Cycles' samples average the
atlas over a pixel, as its mips do in the app.
`--textures off` gives every surface its mean albedo, matte, for the light alone; with
textures on, `-light.png` takes off the gloss passes, which are not denoised.

## The antique brass (task 129)

The window's hardware as a mottled, aged brass, as ROOM_FRAG draws it with the light tuner's
`--window-metal LEVEL,MOTTLE,ROUGH,NICHE`: the exporter takes the same flag, writes the game's
tile (`brass_tile.ppm`, from `room_shell::brass_tile`) and the values (`gloss.window_metal_look`),
and `scene.py` puts the material on `window_metal` (`--window-metal flat|LEVEL` overrides the
level). `brass_model.py` holds the model and the levels, `brass.py` the Cycles material (the tile
box-projected by position, the wear from the vertex colour's g), `brass_check.py` the
controlled check: a sphere, the real handle and a plate under neutral light (`--level
LEVEL|clean|flat`, `--turn on` mirrors the light, `--mottle`, `--micro DIR` the concept's
micro-finish). `brass_tile.py` made the concept's tile and solves the levels from the game's:

```sh
GOOSE_GFX_HEADLESS=1 build/blender/export --box-window on --window-metal 4 --maps on
python3 tools/blender/brass_tile.py --levels build/blender/brass_tile.ppm   # brass_model.LEVELS, ROOM_FRAG's BRASS_*
Blender -b --python-exit-code 1 --python tools/blender/brass_check.py -- --level 4
Blender -b --python-exit-code 1 --python tools/blender/scene.py -- --exposure 3.4 \
    --plan-eye 4.3,6.75,1.55 --plan-at 4.5,7.4,1.64 --fov 20 --out build/scratch/handle
```

`scene.py` takes the tuner's `--plan-eye`, `--plan-at` and `--fov` in place of a named view.

The doors' handle (task 135) is on the same metal. Its relief (the palmettes, the rim's inner
bead, the screws' slots) is `handle_relief.ppm`, written by the exporter from the game's own
bake (`room_shell::handle_relief_block`) with its mapping in `scene.json`'s
`gloss.handle_relief`; `brass.py` reads it by the vertices' uv as a tangent normal map and its
height into the wear, and turns the keyhole's cavity (its vertices' occlusion under 0.1) black.
The view `door-handle` frames it.

## Left to do

- The procedural surfaces still flat: the limewash (`plaster_tone.png`), the limestone
  sills, the stove's glaze. Each needs its uv as the shader takes it.
- The board and the pieces.
- The floor's wax per board (`PLANAR_FLOOR`'s `wax`: each board's own, none in the joints,
  thinner where worn), and the sheen lobes on the oak and the paper.
- Gloss: the polish's blotches and the wear tile (scratches, crazing, dents), the key's
  highlight widened to a window's (`coat.w`), the sides' figure drawn out along the grain
  (`SIDE_STREAK`), the sheen lobes; the base's mapping is per vertex, not per pixel.

## Import (planned)

Bringing shapes from Blender's ecosystem into the app (the rule: a downloaded model brings
its shape only; its surfaces take our procedural materials):

- Format: glTF 2.0 (`.glb`) or OBJ from Blender, triangulated, normals and one uv set.
- Our side: positions, normals and uvs into flat vertex and index arrays like
  `mesh::Vertex` or `corner_map::RoomVertex`, embedded in the program (`#embed`, as the
  pictures are) or loaded at startup; a material kind per part, mapped from the Blender
  material's or object's name to our `MAT_*` kinds (`surfaces`, `mesh`, `chairs`).
- A round trip works when both ways share this export's frame (metres, z up, the table at
  the origin), its units, and its object names; an imported part then lands where the
  exported one was, and the room's code turns it into the room's frame as it does the shell
  (`from_room`'s inverse).
