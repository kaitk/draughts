# 122: The room's light rebuilt from physical inputs

Status: in-progress

Task 120's references (a CPU path tracer and a Blender Cycles render, which agree within
0.8 to 1.6) show the library's shade 2 to 5 times too bright against its lit faces and the
contrast between faces far too small: the front pad over the rear pad 5.5 physically,
about 1.7 today; the column toward the window over toward the room 2.4, today 0.8. The
causes, largest first: the 10× gain on the sun's light thrown off surfaces, with its caps
and grey balance; two fill terms added to every face whatever its direction (`room_shade`,
the kept harmonics); the probes' L1 lobe spreading the floor patches' light onto faces
turned from them; no furniture in the probes' view; the floor left out of the props' bake.

The user's ask (2026-11-26): build the light as a path tracer computes it, ground every
approximation against the path-traced reference, and remove the terms and legacy options
the reference shows aren't needed. Some approximations stay (a game can't trace paths a
frame); each one is kept only with its measured error against the reference. Looks that
were tuned under the old light (the curtains, the lace, the props' materials) may need
retuning, not hacks of their own.

The ground truth: physical inputs (bounce gain 1, no caps, the panes' real transmission),
exposure and white balance set as a camera would; Cycles for pictures
(`tools/blender_export.goose`, `tools/blender/`), the CPU tracer (`tools/path_trace.goose`)
for points, probes and each step's check. The terms to judge, each with a verdict (go, fit
to the reference, or a camera or art choice), are listed in `build/review120/report.md`.

The order the user set (2026-11-27): the concepts set the look, Cycles is made to match them
by its inputs, then the app is made to match Cycles.

## Baseline (2026-11-26)

The tuner before this task's changes, `build/perf/light_tune-before122` (from 7bf87a8b),
timed with `tools/perf/mac_room_bench.py --full --views down,corner,room,menu,table` under
the quiet lock, two rounds; ms a frame, the spread between rounds in brackets. The down
view's first run was still warming (22.7 ms), so it is from a second batch of two rounds.

| View | 3840 × 2160 | 5120 × 2880 |
|---|---|---|
| Down | 10.9 (±0.0) | 31.3 (±0.3) |
| Corner | 13.8 (±0.0) | 37.2 (±0.2) |
| Room | 13.1 (±0.0) | 35.5 (±0.1) |
| Menu | 12.7 (±0.0) | 35.0 (±0.7) |
| Table | 12.4 (±0.0) | 33.6 (±2.1) |

## Where it stands (2026-11-27)

Everything is behind the light tuner's `--light physical`; without it the tuner's views and
the app stay byte-identical to the build before each step (checked at every step). Most
detail is on `build/notes/light-physical/index.html` (steps 1 to 7, by anchor `#step2` …
`#step8`) and the pages named below; scratch in `build/review122/`.

The bake (`room_light`):

- Gain 1, no caps or grey balance; the panes' real transmission (two of 0.92). The sun and
  the sky traced through the casements' members with their depth (`members_traced`,
  `sky_through`): the sun into the room at 15° 0.381 of the glazed rectangle (the tracer
  0.369), the bake's sky at the probes 0.84 to 1.33 of the tracer's.
- The rug in the bake, the probes' near limit 0.02 m², the exact gather of near cells
  (`gather_exact`), the table's place (`table_off`), the niches gathering their own cells
  (`niche_faces`), probe volumes in the box windows' spaces (`probe_volumes.goose`,
  `--volumes`), the window wall's settle to 0.8 m (`sill_settle`), the niche's light only
  from its probe at the same height (the floor's halo under the windows, 2026-11-27).
- The stove stops the sun (`stove_stops_sun`) but throws nothing back off its tiles; the
  table's sides take the sun as patches (`table_sides`, task 124).
- The season's air: the sun and the sky by direction from one air (below; autumn's haze 25,
  air density 2, ozone 3 since 2026-11-29).
- L1 probes for the room; an L2 props' atlas (`PROPS_LIGHT`) for the table, chairs and
  board; the lace's light per vertex from task 124's one description.
- Cost on the Mac: the bake 85 to 101 ms at the third step, 178 ms with the volumes,
  246 ms with task 124's lace (the mesh 180 ms).

The surfaces:

- The direction-blind fills gone: `room_shade`, the kept harmonics, the shade's floor of
  the key (step 1); the lace's room-side fill (2026-11-27, then task 124's model); the
  board's harmonics and its window-pattern shade fill (b2f95c62 and the board meter's
  change). Kept, measured: the bounce off the board onto the pieces' sides (the probes
  don't hold it).
- Task 120's light per pixel on, the chairs' hand-made occlusion and the table's two shade
  terms off; the table takes the props' bake's open part alone; the props' sun wrap 0.
- One sun on every surface, its colour by its height (`rooms::sun_color_at`: 3500 K at 10°,
  3950 K at 15°).
- Materials (23f57593 and after): the oak's and the floor wax's clear coat
  (`PHYSICAL_COAT`), the broad sheen off; the table's polish takes its Fresnel share off
  the sun and sees the room's box (`props_seen`, 0d1f3fd4); the wallpaper's print a metal
  over a matt ground, with close-up detail (`--paper-detail`); the woods' toggle
  (`--woods`, ours by default; `picks`, `tuned`); the floor's reflection from task 131's
  baked map.
- ngfx at parity (`tools/light_tune_ngfx.goose`), but for gfx's window light map
  (`build/notes/ngfx-parity/`).

The camera:

- One curve: an AgX fit in `HDR_TONE_FRAG` (grey 0.51 levels off Blender's mean, Cycles
  views 1.2 to 1.5 levels a pixel), no toe.
- The exposure from a meter of the bake's cells (`render3d::meter_of`), no pass; the board
  meter (`board_meter`) takes the exposure down as the board fills the frame (the board view
  −3.57 stops, a walk never).
- A grade per season as data (`render3d::GRADES`): autumn's the light one (white 1.1, 1,
  0.85, power 0.9); winter, spring and summer neutral. The glow's threshold tied to the
  exposure. Local adaptation (`render3d::local_adapt`, below) in place of the window exposure.

## How it got here (2026-11-26 to 27)

Each step's conclusion and the numbers still relevant; the full tables are in git before
this trim (c765addf's file) and on the pages named.

- Step 1, the physical bake and one exposure. Against the tracer's 22 points round the
  table (the props' light over the reference, geometric mean): today 5.18 (1.03–18.7), all
  of step 1 1.27 (0.40–3.60). Three bounces in place of one move them about 3%.
- Step 2, one camera curve and the probes measured. No toe kept (it squares the shade's
  error). The excess was the window: its mesh lets 0.37 of the glazed rectangle's sun in at
  15°, the bake took 0.86.
- Step 3, the casements' depth in the bake and L2 props' probes. What was left was the
  probes' own gather from below (0.14 to 0.21 of the tracer's light downward).
- Step 4, the rug, the near limit, the exact gather, the table's open part: the 22 points
  0.94 (error factor 1.27), the 864 probe values (144 probes × 6 axes) 0.91 (1.32); ideal L2
  of the tracer's light 0.93 and 1.00. The tracer's sun got Cycles' disc.
- Step 4b, the tracer fixed (its sky past the panes, its lace as Cycles'; the props then
  1.03 to 1.07 of Cycles') and the bake's sky through the members: the points 0.74, the
  probes 0.78 (error factor 1.45, 1.39). Left short: the light thrown on (the walls' and
  ceiling's cells about half, the floor's below the probes 0.2 to 0.35).
- Step 4c, the bounced light by source (bake / tracer, summed over the probes): sky 5.05 /
  5.37, the walls' sun 1.48 / 2.18 (the stove's tiles 0.58 / 1.02), the casements' members
  none / 0.82, all 11.82 / 15.20. The table's place and the niches' probes fixed; the points
  and probes unchanged (0.74, 0.78).
- Step 4d, probe volumes: the 11 window-space points seen from the room 0.16 → 1.06 of the
  tracer (error factor 6.34 → 1.36); the frame cost within the runs' spread (under 0.6 ms).
  A bug on the way (15de6719) fixed in 374362c4.
- Step 5, the camera: AgX and the meter (EV 6.77 under the clear sun). The tuner's light
  then 0.44 to 0.72 of Cycles' in sun and shade alike: light, not the camera.
- Step 6, the season's grade (`build/notes/autumn-grade/`): autumn's first grade (EV −3.6,
  white 1.3, 1, 0.6, power 0.8) took the 12 regions of the autumn reference from 1.50 to
  0.80 stops off; one exposure can't hold the reference's flat sun against its shade (its
  floor's sun over shade 8.9, Cycles' 20 or more). Replaced by the light grade with the
  season's air.
- Fixes (`build/notes/stove-and-arc/`): the stove stops the sun (no magenta glaze left); the
  lace's forward cone off; the sills' yellow front band (the probes behind the face) fixed
  by the settle.
- Step 7, varnish and the sun's colour: the sunlit regions' chroma on Cycles' within 0.01.
  Redone for the wallpaper and the table's sun (`#step8`); the wallpaper close up
  (`build/notes/wallpaper-close/`) and engraved (`build/notes/wallpaper-engraved/`,
  `--paper-mask engraved`, the user's call whether the app takes it).
- The woods' toggle (`build/notes/wood-in-app/`): picks or tuned cost the down view 12.7 →
  14.3 ms.
- The lace's room side from the probes, not the old fill (in shade 61.9 times the paper
  before, 2.8 after; `build/notes/curtains-stove/`). The stove's sunlit tiles near white
  (0.981 against the reference's 0.838) are the low sun square on them, not the glaze.
- Cycles takes the app's sun (`room_scene::sun_take`) and wood (`build/notes/latest-look/`).
- The indirect light (`build/notes/indirect-light/`): every probe held 0.52 of the
  tracer's sun bounce, from the tree outside (0.85; the tuner's own shots are compared with
  Cycles under `--tree 0,11,70,1`) and the stove throwing nothing back (0.77). The stove's
  faces as patches (f56d4987) took it to 0.88 but left purple blotches: dropped for the new
  stove. On the surfaces the sky's part read 1.1 to 1.3 over (the lookup half a cell out
  sees more window).
- Tried and dropped: the sun's patches gathered as areas (the probes over the floor's sun
  read too little already, 0.76 → 0.56); the walls' coat seeing the room's box sharply.
- The table's polish sees the room's box: the casement's shadow band on the top 99 64 47 →
  54 23 11 (Cycles 49 21 9).
- The board: its ambient from the props' probes (b2f95c62), the board meter, and its sun
  in the shade by `window_open` alone (`build/notes/board-light/`, `board-meter/`).
- The sun scorching and the outside white (the user, 2026-11-27, night): not a regression
  (the stable builds from 6dd8dc5d to 64458ab1 measure within a few levels; `build/sunreg/`).
  The orange the user tuned was the default light's own sun and curve; the physical
  light's warm look came from its inputs. The season's air and the window exposure (below)
  put the floor's sun and the view out on the reference at the reference view.

## The season's air: the sun, the sky and the view out from one haze (2026-11-27, night)

Results page `build/notes/sky-look/index.html`; scratch `build/sky-look/` (`cy.sh`,
`cam2.py`, `shot.sh`, `lin.py`).

- The warmer room seen earlier that day was no build of the app: the stable builds from
  6dd8dc5d to 64458ab1 measure within a few levels at the reference view. It was Cycles
  through the tuner's camera (`build/notes/app-camera/`, the export at 0d1f3fd4, EV 4.17,
  autumn's grade).
- Cycles had the hazy sun (0.25 of the clear sun) under a clear sky's blue light, the same
  in every direction and under the horizon. Blender's sky model (multiple scattering;
  `tools/blender/sky_model.py` integrates its sun and sky for one aerosol density,
  `scene.py --sky`) gives the sun and the sky from one air: at aerosol 40 the sun is 0.13
  of the clear sun (R/G 1.96, B/G 0.26), the sky toward it about 9 times brighter for that
  sun than the export's and warm. `scene.py --view-out pictures` adds the lawn (albedo 0.08,
  0.10, 0.035), the tree line and the oak as cards lit by the sun and sky; `blender_export
  --tree on` the maple.
- Options through the tuner's camera, metered: with the light grade (white 1.1, 1, 0.85,
  power 0.9) aerosol 40 puts the floor's sun on the reference's (185 133 89 against 191 132
  91, both saturation 0.52), the floor in shade 93 49 18 (79 42 19). The ceiling goes
  orange (saturation 0.80 against 0.50): with ground and trees in place of the plain sky
  under the horizon it is lit by the floor's sun and the warm trees; the maple doesn't
  change it (0.80). The user's picks: aerosol 40, the light grade, the maple in Cycles, a
  camera window exposure.
- The app (`--season-air hazy`, the default under `--light physical` in autumn; `clear` the
  picture before): the sun from the model; the bake's sky by direction,
  `room_light::sky_along` from `model3d::outside_light` (Cycles' panorama of the outside
  from just past the middle window at 1.9 m, 5° cells over ±85° by −30 to 90°, over the
  sun's luminance; `tools/blender/outside_table.py`), in the probes', the cells' and the
  probe volumes' sky gathers; autumn's grade the light one (`render3d::GRADES`,
  `app_camera.py`'s copy); the view out at Cycles' light (`OUTSIDE_PHYSICAL` 2.07 on
  `room.outside`) under the camera's window exposure (`render3d::window_ev`, `--window-ev`,
  −3 by default with the hazy air, the Window EV slider; not on the reflections). Without
  `--light physical` the reference and menu views are byte-identical to 64458ab1.
- The app over Cycles in linear light, the same air (tone probes against Cycles' combined
  light, the reference view, no tree outside): the paper in shade 0.62, the far wainscot
  1.82, the ceiling 0.68, the floor in shade 1.18, the floor's sun 0.90, the lit door 0.82,
  the door in shade 0.89, the lit lace 0.74, the lace in shade 1.37, the view out 0.86, the
  tapestry 1.11, the rug 2.22. Through the camera: the floor's sun 190 137 91 (the
  reference 191 132 91), the view out 195 174 144 (192 151 117). The camera's meter EV
  4.19 → 3.87.
- The lace's thrown light (`--lace-source 0` against 1): the paper in shade ×1.67, the
  ceiling ×1.33, the lace in shade ×1.27, the tapestry ×1.20, the wainscot ×1.14, the rest
  within 5%. The paper is short of Cycles' even with it, so the room's own light is shorter
  still than the 0.62: the two errors still hide each other. The wainscot's and the rug's
  surplus are not the lace's.

## The camera's local adaptation (2026-11-28)

Results page `build/notes/view-out/index.html`; scratch `build/view-out/` (`make.py`,
`page.py`, the batches `b2.sh` to `b7.sh`).

- Undone: the window exposure (`--window-ev` −3) and `OUTSIDE_PHYSICAL` 2.07 (08f53d8c),
  which left the sun looked at straight on a dot in a grey sky. In their place the camera
  adapts locally (option A2 of three; A1 a blurred base left halos on the casements, A3
  exposure fusion flattened the room and smeared the sun's glow): the base the picture's
  stops over grey capped at 9, a quarter of the picture halved three times; over 0.5 stops
  0.75 of the stops taken off, read with 9 taps weighted by how near each is to the pixel's
  level. `app_camera.py --adapt edge` is the same on Cycles: the tuner's probes through it
  give the tuner's shot within 0.30 levels on average, 5 at most (`--aa msaa`, glow off).
- The view out from the season's air, not fits: VIEW 0.3317 (the light on the pictures over
  the sun's luminance: Cycles' panorama lit over the same with the pictures as their own
  light, the median), SKY 2.23 (the panorama's sky 20 to 45° up away from the sun over the
  painted sky there). The pictures then 0.8 to 1.1 of Cycles' by row through the near
  window; the painted sky was 0.4 of Cycles' without SKY. The sun's disc at the air's sun
  over its solid angle: about 21,400 × the sky's colour by it (14.4 stops over it; the look's
  was 8,000 over a sky 2.2 times darker; the sky model's disc in Cycles about 15 stops).
- The reference view's regions with it (the tuner, sRGB): the view out 197 177 146 (the
  concept 192 151 117, the window exposure's 196 175 145), the lit lace 180 160 135 (176 143
  116); away from the windows nothing moves; the lit door 191 → 182, the floor's sun 165 →
  162.
- Cost (`tools/perf/mac_room_bench.py`, the same build with `--adapt 0.5,0,9` against
  without, `--light physical`, 3840 × 2160, two rounds): room 18.3 → 19.1 ms (round 2;
  round 1 disturbed), corner 19.35 → 20.15, menu 19.2 → 20.1, down 18.1 → 19.05: about 0.9 ms.
  Most is likely the tone pass's 9 taps and weights a pixel.
- 4 taps tried and left (2026-11-29): the 2 × 2 texels round the pixel, bilinear and by
  level. The look moved past the tolerance against 9 taps (the reference view 16,866 pixels
  over 8 levels, 62 at most, the casements' bars and the transom by the bright panes; the
  sun view 19,184, 85 at most), and the time saved was within the runs' noise: two
  `mac_room_bench.py` batches, 3840 × 2160, with outliers of 2 to 16 ms in single runs;
  the steady runs 20.4 to 20.7 ms for 9 taps against 20.0 to 20.8 for 4 (menu, corner),
  under half a millisecond if anything.
- Each season's air its own: the inputs in `tools/blender/seasons_air.json`
  (`sky_model.py --season`), `model3d::outside_light` a block a season with `has_air`,
  `sun_of`, `view_of`, `sky_of`, `outside_of` by season (autumn alone); the tuner reads the
  active season's.
- Without `--light physical` the room, menu and straight-down views are byte-identical to
  a9f64ed1's. gfx and ngfx: the sun view within 1 level but for 241 pixels; the reference
  view differs on the floor and stove only (task 131's floor work in the checkout).

## Autumn's air: haze 25, air density 2, ozone 3 (2026-11-29)

Options page `build/notes/autumn-air/index.html`. Haze 40's sun was as orange as the
earlier light's (R/G 1.96 against 1.84); its warm sky, 1.3 times the sun on a level plane,
saturated every face out of the sun (the ceiling 0.79 against the concept's 0.50). The user
picked B3 over B2 (haze 40, ozone 3, a desaturating grade: "white and grey") and the steps
between: the wood warm yellow-orange. The light grade kept.

- The sky model (`sky_model.py --season autumn`): the sun 0.29 of the clear sun, R/G 2.06,
  B/G 0.25; the sky on a level plane 0.81 of the sun, B/R 1.20 (haze 40: 1.30, 0.98).
- `model3d::outside_light`'s autumn block from its panoramas without the maple
  (`build/sky-look/scene`, `--pano 4.5,7.95,1.9 --size 1024x512 --samples 64 --view-out
  pictures` and `emit`): VIEW 0.2411, SKY 2.081; the brightest cell 6.83 over the sun's
  luminance (13.2 under haze 40). The camera's meter EV 3.92 → 3.42 (no tree outside 3.34).
- The tuner against Cycles (`build/view-out/c/ref-autumn-notree`, the reference view, no tree
  on either side, `--tree 0,11,70,1`), linear light, app over Cycles: the paper in shade 0.62,
  the wainscot 1.68, the ceiling 0.67, the floor in shade 1.15, the floor's sun 0.94, the lit
  door 0.83, the door in shade 0.74, the lit lace 0.67, the view out 0.64, the rug 2.18: the
  same pattern as under haze 40. Through the tuner's camera (A2, EV 3.34): the floor's sun
  165 111 65 against 169 114 66, the lit door 185 147 99 against 190 149 100. The tuner's
  probes through `app_camera.py --adapt edge` give its shot within 0.32 levels on average, 6
  at most.

## The sun and the windows' glow back (2026-11-29)

Page `build/notes/sun-glow/index.html`; scratch `build/sun-glow/`. The user on 73a69032: the
sun straight on as through cloud and tinted glass; the old window, its halo and the sills'
bloom better; the bigger disc fine. Against the old look (stable 1512581a) in the sun, sill,
reference and room views: the knee 0.5 → 4 stops, the glow picked before the adaptation.
Mean sRGB, old / 73a69032's / new: the sill's window frame 222 194 156 / 191 160 116 / 218
195 160; a pane by the sill 205 178 148 / 175 146 109 / 201 177 147; the upper pane by the
sun 254 249 241 / 200 192 178 / 241 237 231; the lace by the sun 202 167 133 / 184 150 109 /
209 182 148; the view out at the reference view 226 205 175 / 185 159 117 / 212 192 159.
Away from the windows nothing moves (the floor's sun 121 68 23 in both, the room view's mean
within 3 levels). The view out is again paler than Cycles'.

## The sky by the sun at the air's light (2026-11-29)

The floor's agent measured the drawn view out by the low sun 11 times darker than Cycles'
(task 131). Cycles' panorama (autumn's air, no maple) over the painted sky at VIEW and SKY, by
the angle from the sun: 15.8 at 0 to 4°, 13.6 at 6°, 8.6 at 10°, 5.2 at 15°, 3.3 at 20°, 1.7
at 30°, 0.9 at 45°. Fitted (`outside_table.py`) as two Gaussians, rgb 12.3 7.66 3.09 at 8.5°
and 7.15 4.74 2.48 at 19.5° in the painted sky's units, within 2% to 20° and 13% beyond, and
added to OUTSIDE_FRAG's sky. The sky 2° from the sun in the sun view (light units, the tuner's
probes): 2.5 → 22, Cycles' 38 before the panes. The approved window otherwise within 2
levels (the sill view's frame 218 195 159 → 219 196 161, the reference view's view out 212
192 159 → 213 192 159); the disc now hides in the aureole (`build/notes/sun-glow/`). gfx and
ngfx: the pane round the sun within 1 level on average.

## Open

Numbers are the app over Cycles in linear light at the reference view under the hazy air
(above), unless said.

- The user on the look (2026-11-28), to look at again soon:
  - Hazy air 40 is not quite right: the light before it had a nicer orange, if slightly
    overdone (on the wainscot and elsewhere), while aerosol 25 already turns yellow. Look
    at the air's other inputs and the light grade again, side by side with the concept.
  - The view out's correction undone (2026-11-28, above). The air picked (2026-11-29, below).
- The lace as a source fixed (task 124, 2026-11-29): its window side's share, each band's sky
  through the niche's outline, its split, several folds at a slant. The app over Cycles at the
  reference view (no tree, B3's air; `build/lace-room/lin2.py`), before → after: the paper in
  shade 0.62 → 0.58, the wainscot 1.68 → 1.51, the ceiling 0.67 → 0.70, the floor in shade
  1.15 → 1.13, the floor's sun 0.94, the lit door 0.83, the door in shade 0.74 → 0.76, the lit
  lace 0.67, the lace in shade 1.22 → 1.24, the view out 0.64, the tapestry 1.08 → 1.01, the rug
  2.18. The lace's own share is now 0.94 to 1.14 of Cycles' where it can be told (task 124).
- The room's own light, source by source against the tracer at the probes
  (`build/lace-room/lr src --air`, the bake run inside the tracer; exact clamped cosines, no
  L1): the floor's, the ceiling's and the walls' cells within 0.5 to 1.4 of the tracer's;
  missing, the stove's sunlit tiles (0.0007 to 0.0024 of the tracer's 0.006 to 0.013 at the
  pier and ceiling probes, up to 31% at the pier) and the casements' members and the niches'
  inner faces by the glass (the tracer 0.0015 to 0.0063 against the bake's 0.0002 to 0.0005 at
  probes facing a window, up to 43% of a ceiling probe's light).
- The paper in shade: Cycles' paper there is mostly its print's reflection, 0.53 to 0.77 of
  its light (the end wall's box 0.00145 of 0.00189; 60% of it the lit lace, gone with the thread
  black). The app's print reflects the room's box, whose windows hold the view out, not the
  lace or its extent past the niche. Its diffuse light at the window wall is now 1.13 of the
  tracer's (2.07 before). The tuner's `--ssao-view glossy` gives the print 0.028 to 0.037
  against Cycles' Glossy Color 0.077; to check that both views mean the same before changing it.
- The paper split (2026-11-29, both sides with the print black, `--paper-gold 0,0,0,0.42`):
  its ground 0.61 to 0.92 of Cycles', its print's reflection 0.36 to 0.62 at the reference
  and lace views' boxes; over each view's paper 0.51 to 0.94 with the probes' wide light. A
  trial with the walls reading the floor's room map (`build/lace-room/walls-map.diff`, not
  committed): the print 1.13 to 1.69 (tiles to 2.5), the lace view's pier back (0.59 → 0.81),
  but the panelling's coat 0.85 → 2.0 in the low view. The map from the room's middle has its
  floor and ceiling about 1.8 times brighter against the walls than Cycles' from the pier, and
  holds no lit lace at a grazing look. Which world the walls' gloss reads is open (the user).
- The room map's brightness against Cycles (2026-11-29, `build/lace-room/`): at its own probe
  0.4 to 1.2 of Cycles' GGX-filtered panorama (its windows 0.45); 0.1 m before the pier 5 to 9
  times in every direction: the map's levels carried the windows' light, large and near every
  direction from the room's middle, into lookups made near a wall. Fixed (the decision in
  `docs/decisions/rendering.md`): the map baked without the view out, the view added where a
  ray reaches the glass through its niche; on the walls the niche's sides and the lace's
  cloth; the level narrowed by the distances (the floor agent's). The walls read the map.
  Against Cycles' glossy pass, the print over each view's paper (lace, room, reference, stove,
  low, along the wall): 0.51, 0.69, 0.93, 0.95, 0.80, 1.35 → 0.83, 0.78, 0.90, 0.96, 0.73,
  0.97. The other views' worst blocks went toward Cycles (close 2.07 → 0.85, room 1.85 →
  1.19, low 1.88 → 1.11, along the wall 1.58 → 0.76); the lace view's pier 0.41 and 0.66 →
  1.17 and 1.33. The floor's glossy (the floor agent's seven views, app over Cycles):
  reference 0.78 → 0.84, window 4.82 → 3.57, stove 0.90 → 0.93, hall 0.48 → 0.56, corner
  3.56 → 2.01, low along the wall 1.70 → 0.80, low toward the glow 6.30 → 4.34. Cost
  (`mac_room_bench.py`, 3840 × 2160, two rounds): down +1.05 ms, corner +1.75, room +2.1; no
  Metal System Trace taken. Left: the floor toward the windows 3.6 to 4.3 times (the view's
  one colour where a ray reaches the glass), the niche's lining lit by its probes bluer than
  Cycles' (B/G 0.4 against 0.21 on the brass).
- The far wainscot (2026-11-29, after d359e472; `build/lace-room/`, a scratch build with the
  panelling's coat and sheen off): its gloss now as Cycles' (0.00009 against 0.00009 at the
  reference view's box; over each view's panelling 0.18 to 0.71 of Cycles' glossy pass). The
  tuner's glossy view and Cycles' Glossy Color don't mean the same for the oak (the view shows
  the base's reflectance, not the coat's), so the 0.033 against 0.015 was no surplus. What is
  left (1.41 of Cycles) is diffuse: the oak's colour 0.64 of Cycles' Diffuse Color (0.048
  against 0.075), and the light on it 2.0 to 3.0 times Cycles' across the box (the bake's
  probes there 1.0 to 1.4 of the tracer's, so the tracer reads above Cycles at the far end).
  Next: why Cycles' oak is lighter than the app's (the export's stain), and the tracer against
  Cycles at the far end.
- The CPU tracer on the season's air (2026-11-29; `tools/path_trace.goose` takes autumn's sun
  and the outside's light by direction by default, `--air-clear` the one sky colour before):
  its light against Cycles' light pass at the reference view, scaled on the floor's sun, 0.86
  to 1.04 on the paper, wainscot, ceiling, floor, door and rug, B/G and R/G within 0.03 and
  0.15 (the far wainscot 0.97, B/G 0.54 against 0.53); at the casement view the niche's lining
  1.25 in shade and 0.96 lit, B/G 0.49 against 0.49. The props' light by part and facing
  (task 120's measure) against Cycles': the table's top up 1.01, x- 0.91, away 0.57; the
  table's base 0.64 to 0.86; the chairs' seats 0.75 to 1.04; the chairs' wood 0.56 to 0.70,
  up 0.31 — below task 120's 0.8 to 1.6 in the props' shade, to look into.
- The far wainscot's light and the niche's lining against Cycles through the app, with a
  scratch build whose panelling and plaster are grey 0.5 (no coat, no sheen): the far
  wainscot's light 1.1 to 1.7 of Cycles' across the box and bluer (B/G 0.46–0.65 against
  0.34–0.58), the lining's 1.59 in shade and 1.10 lit (B/G 0.56 against 0.49). The tracer
  agrees with Cycles there, so the surplus is the bake's: at the far end's probe column the
  atlas 1.53 of the tracer toward the wall. The oak's colour: the tuner's `--ssao-view
  diffuse` and `glossy` draw the walls without `PHYSICAL_COAT` (the old oak, no coat), so
  their 0.048 was not the app's oak; from the grey build the app's oak under the physical light
  is about 0.088 against Cycles' 0.075 at the far wainscot (1.17 times).
- The rug (2026-11-29): the chairs' seats in the bake as discs (the decision). The rug's box
  at the reference view still 2.17 of Cycles' (it lies past the chairs); its probes there 1.1
  to 1.9 of the tracer's, its colour Cycles'. Left: what else lights it (the floor's coat on
  the rug, the probes' L1 by the table's base).
- The bake at the far end and in the niche, by source (2026-11-29, `build/lace-room/lr src
  --air`, exact clamped cosines): the far end's probe column toward the wall 0.92 of the
  tracer (sky 0.93, lace 1.37, the niche 1.33, the hall wall 2.1, the floor 0.69, the ceiling
  0.51, the casements' members 0.10); the 1.53 was the tracer's noisy estimate at 1,024 to
  2,048 paths (one probe 0.018 at 2,048, 0.027 at 4,096). So no source over-counts there; the
  far wainscot's 1.1–1.35 of Cycles' light in shade and 1.4–1.7 where Cycles has the sun
  directly are the surface's read of the probes and its sun. The niche's lining with the
  paint grey too (casement view): the shutters and frames in shade 1.42 of Cycles' light,
  B/G 0.58 against 0.55 (the same with `--volumes off`); lit 0.55 of it (Cycles' 79% direct
  sun there). Its colour from the probes is Cycles' within 0.03: the brass's bluer lining
  is not the probes'. The niche's probes toward the reveals take the sky 1.5–1.6 times the
  tracer's (16,1,5 and 13,1,5): the casements' members seen at a slant from inside the niche,
  which the bake's direction tables (`sky_through`) take as from the room — with the
  members as cells, not now.
- The far wainscot's read (2026-11-29, `build/lace-room/lr read --air`, 18 points over the
  reference view's box at 16,384 paths, and a scratch build without the surfaces' own sun):
  in the app it is all the probes' light (no direct sun lands there; Cycles' direct there is
  the sky past the lace). What ROOM_FRAG's `baked_light` reads at the panelling (its point a
  half cell out along the normal, trilinear) is 1.46 of the tracer at the panel's face. Of
  that: the panels stand 3–6 cm proud of the wall, so the lookup takes 10–25% of the next
  column in, 0.45 m out, about twice as bright; the settled probe 0.15 m out holds 1/0.87 of
  the light at the face. Options, each touching every wall: snap the lookup along a face-
  aligned geometric normal to the face's own probe layer (one clamp in `baked_light`, but
  its callers pass the normal-mapped normal), or the near faces' exact terms gathered at the
  face rather than at the probe.
- The walls' light at their faces (2026-11-29, the decision): the reference view's regions,
  app over Cycles, before → after: the far wainscot 1.41 → 1.12, the rug 2.17 → 1.73, the
  floor in shade 1.11 → 1.03, the paper in shade 0.70 → 0.66, the ceiling 0.70 → 0.68, the
  door in shade 0.76 → 0.73; the other views' overshoots toward Cycles (close 3.35 → 2.43,
  lace 1.75 → 1.35, low 2.15 → 1.61, along the window wall 1.45 → 1.08). The bake 277 → 357
  ms. On the way (f688519e) a lace band split near a probe lay on its side; the low view's
  pier beside the lace 0.97 → 0.71 of Cycles: the 0.97 was that band's extra lace light.
- The casements' members and the windows' deep faces (2026-11-29, the tracer's light by the
  face a ray meets first, `build/lace-room/lr src --air`): at the ceiling probe 11,8,12 looking
  down, of the 0.005 the bake lacks, the faces turned sideways (the casements' stiles and the
  reveals beside and past the inner glass) 0.0029, those facing up (the casements' rails, the
  sill between the panes) 0.0012, the room-facing fronts 0.0006; half of it lies past the
  inner glass, between the panes, where the bake has no cells (the niche's cells stop at the
  inner glass). The plan: cells for the space between the panes (its sill, reveals and head,
  as NICHE_CELLS), lit by the sky through the outer glass (sky_on from the outer pane) and the
  sun's rays traced on past the inner glass (sun_patches starts there), seen from the room and
  the niche through the inner pane (PANES, members_let); and the inner casement's stiles and
  rails as sideways and upward cells beside its front's (CASE_C0). Bake time only; about 200
  to 300 lines.
- The casements' members as cells (2026-11-29, built; `room_light::make_member_cells`,
  `member_sun`; the decision in `docs/decisions/rendering.md`). The plan's cells between the
  panes were not built: by the tracer's first hits (`build/lace-room/lr src --air`, binned by
  depth) nothing between the casements' frames (0.43 to 0.55 m in) is seen from the room, the
  inner frame's jambs and foot hide the lining there. What past the inner glass lights the
  room is the outer casement's front, sides and tops, the front lit by the inner casement's
  sunlit back. Built instead: both casements' faces by the way they look (the inner's front,
  ±x sides, tops and back; the outer's front, sides and tops), by a fifth of the height and
  half, 90 cells a window, with geometry-only tables made once from the members' boxes (16
  points a cell): its sky by direction through the panes, the share of its view each other
  member cell fills, and the share a line toward the room passes from by its slopes (17 × 17,
  closer square on); the sun's rays give the face each meets first its share; the sills' noses
  in the room as cells too. Each cell's light against the tracer at its own points (`lr
  mface`, 512 paths): by way 0.75 to 1.21 (the outer's -x sides 0.75, the heads' tops 2 to 3.6,
  little area). The bake inside the tracer at 560 probes × 4 axes (16,384 paths), bake over
  tracer, before → after: toward the windows 0.82 → 1.01 (before the window wall 0.72 →
  0.99), down 0.78 → 0.93, up 0.80 → 0.90, away from the window wall 0.75 → 0.77 (the room's
  own sources short there: the ceiling's and the hall wall's cells about 0.8, one bounce). At
  the ceiling probe 11,8,12 down 0.82 → 1.07, the close probe toward the middle window 14,4,10
  0.59 → 0.90. Through the camera (dba4852a → the commit, `build/lace-room/vcmp.py`,
  `lin2.py`): the reference view's ceiling 0.68 → 0.83 of Cycles, the paper in shade 0.62 →
  0.69, the door in shade 0.73 → 0.78, the tapestry 0.99 → 1.07, the wainscot 1.11 → 1.19, the
  rug 1.73 → 1.76; each view's median block 2 to 4% brighter (reference 0.94 → 1.00, room 0.87
  → 0.92, lace 0.81 → 0.85); the low view's blocks by the pier and lace 0.62 → 0.76 and 0.54 →
  0.63. Not met: blocks that overshot before grow by the same 3 to 4% (close 1.52 → 1.78 and
  2.16 → 2.44 by the chairs' feet, low 2.44 → 2.63, graze 3.03 → 3.29 on the floor's band, room
  2.45 → 2.92 at the ceiling's corner), seven blocks newly over 1.25; the graze view 17 blocks
  away, 5 toward. The bake 342–357 → 442 ms (the tables 90 ms once a run, in the first light;
  the bounces +8, the half grid +17, the probes −20 with the members' patches gone).
- A wall's own probe layer (2026-11-29, e68ae867): under `PHYSICAL_COAT`, outside the floor's
  pipelines and the niches, `baked_light` reads along the geometric normal's axis (when square
  to one) the probe layer within a quarter step of the lookup, the rest of the step spread
  over the half beyond (`on_layer`, continuous). Through the camera (after 1dbb63b5): the
  reference view's wainscot 1.19 → 1.10 of Cycles, the rest within 0.01; the graze view's
  panelling 5 blocks toward Cycles, 1 away; every view's median block unchanged (1.000). A
  first try without the niches left out took the reveals behind the lace in the lace view
  3.09 → 3.44. The walls' spill not measured: no malioc here, and the Metal trace not run.
- The overshoots after 1dbb63b5, by source (`lr src --air`, 65,536 paths):
  - Over the stove's corner the bake's ceiling probes took 1.4 to 3.3 of the tracer's light:
    the hall wall's and stove end's cells behind the stove (the stove's albedo, at the wall's
    plane) and the floor's under it, seen through its body. A trial (`build/members/stove-
    trial.diff`: those cells moved to the stove's faces, the floor's under it left out, no
    line through its body in `seen_through`) took them to 0.69 to 0.87, but through the camera
    the room view's block by the stove 1.01 → 0.79 and the rest within 0.1 stops, the bake 56
    ms longer (the body's test in every gather): not committed. The room view's 2.92 block
    (0,0) is not that corner and was not found.
  - The rug by the chairs' feet and under the table: the probes there take the sky the
    tracer's don't (under the table 0.048 against 0.0007, by chair 1 0.019 against 0.0006).
    Lines from the rug to the windows pass under the table's top's disc and beside the seats'
    discs; in the tracer the chairs' legs, the table's base and feet stop them (some probes
    lie inside a foot). Done (below).
  - The legs as occluders (2026-11-29, `room_light::legs_let`, under `--light physical`):
    each chair's legs a ring of its seat's radius to the seat, the table's legs a ring of 0.3
    m to 0.3 m up, each crossing letting 0.5 through, the table's column and urn a post of 0.1
    m to the top; a probe inside a ring sees out through it once. A first try with solid
    posts of the seats' radius put the probes under the seats at 0 (the tracer's 0.005 to
    0.021). Against the tracer at the rug's probes: by chair 0 3.08 → 1.53, by chair 1 6.13 →
    2.39, under the table 12.6 → 7.2 (that probe likely inside the base in the tracer).
    Through the camera (after e68ae867): the close view's blocks by the chairs' feet 3.19 →
    1.21, 2.48 → 1.52, 1.83 → 1.17, its median 1.14 → 1.03 (error ×1.45 → ×1.35); the low
    view's 2.63 → 1.81 (median 1.13 → 1.07); the reference view's rug blocks 1.80 → 1.22 and
    1.90 → 1.46; the stove view's 1.67 → 1.33. Moved away by more than 0.1 stops: the close
    view's (3,2) 1.07 → 0.86 and two at 0.78 → 0.71, 0.65 → 0.61, the low view's 0.97 → 0.83
    and 0.98 → 0.88, the reference view's 0.99 → 0.90. The bake 442 → 498 ms.
- The room view's block (0,0) at 2.92 of Cycles: the right window's upper lights and lace
  seen from the far corner at a grazing angle. The app's lace there is near white and opaque,
  Cycles' thin with the sky through it. It is the lace's look at a slant (task 124), not the
  bake. Recorded.
- The stove trial stays parked until the new stove comes.
- The walls' spill: the Metal System Trace not run (this session's budget).
  - A second bounce (`--bounces 2`, the bake inside the tracer, 560 probes): away from the
    window wall 0.79 → 0.84 of the tracer, up 0.90 → 0.99, down 0.94 → 0.98, toward the
    windows 1.01 → 1.07; about 20 ms. It closes a quarter of the walls' gap: not made the
    default; the rest of the gap not found.
- The lace in shade's per-vertex sun: not lean (each vertex's own sun through the casement's
  members and the tree), left.
- The niche's lining (2026-11-29, the casement view, Cycles at 128 samples): the app's plaster
  and paint there B/G 0.54 against 0.39 in shade, R/G 1.70 against 2.05; its light 0.75 of
  Cycles' in shade, 1.25 lit. The bake's niche probes against the tracer's at the same points:
  B/G 0.60/0.61, 0.89/0.82, 0.86/0.75, 0.45/0.45. So the bake follows its reference; the
  difference is between the tracer and Cycles in the niche (the outside's colour, the sunlit
  sill's bounce). Not changed.
- The print's reflection at the room and low views 0.78 and 0.73 of Cycles' (the rest 0.83 to
  0.97), left for now.
- The rug 2.18 of Cycles': its colour the same (0.99); the probes round the chairs' feet 4.8
  and 16 times the tracer's light (the sky under the chairs, which the bake doesn't hold), the
  rest of the rug's 1.1 to 1.9.
- The floor's pale band between the rug and the near window's wainscot, 1.7 to 2.1 of
  Cycles' and blue: the baked reflection's lookup (task 131, step 3c).
- The stove's sun waits for the new stove: its sunlit tiles throw nothing in the bake (the
  tracer's 11.6 to 16.8 × 10⁻⁴ at the lace's probe row by its window). With it: its outline
  from `stove.goose` for `meets_stove`, probes inside solids walled, prop faces settled.
- The wainscot's panel edges under the windows shine: the brightest 1% 5.7 times Cycles'
  (0.080 against 0.014 over the sill; view `--plan-eye 4.5,6.1,1.0 --plan-at 4.5,7.4,0.35
  --fov 70`, Cycles' `build/indirect/c/wainscot.exr`). The light on the bevels 1.8 to 2.3
  times the tracer's and bluer explains about 2 of it; not the coat's box reflection nor
  `--panel-ao`. Next: each term at those pixels against Cycles' passes.
- The board's colours against the old light, measured before the season's air: the sunlit
  maple 226 175 122 against 244 158 88, maple over walnut 2.37 against 3.20, the sun over a
  piece's shade 1.79 stops against 1.96. Not yet split into the light's colour, the woods'
  albedo, or AgX near its top.
- The other seasons' air and grade: only autumn has them; winter, spring and summer are
  neutral.
- The phone tier: the props' light a colour a vertex from the props' atlas
  (`PROPS_VERTEX`), designed only; the walls' coat the same define.
- Smaller: the bake's `PAPER_ALBEDO` still the old mean; the engraved wallpaper mask the
  user's call; the sunlit table top paler than Cycles' (AgX's shoulder) to look at again
  under the light grade.

## Handover

In this order:

0. The adaptation's 0.9 ms, if it matters: 4 taps neither halved it nor kept the look
   (above); a cheaper weight or the base at a 16th are the next tries.
1. The paper's print: what it reflects (the box's windows without the lace) against Cycles'
   gloss, the two glossy views checked to mean the same first.
2. The rug and the wainscot by the chairs: the chairs as occluders in the bake (as the
   table's top), or measured to leave; the far wainscot's coat against Cycles'.
3. The casements' members as cells: done (2026-11-29). Left: the overshoots it grew (the rug,
   the floor's band, the ceiling's corner in the room view), the room's own sources at about
   0.8 of the tracer at the walls (a second bounce?).
4. The floor's band (task 131, step 3c), then the wainscot's panel edges.
5. The board's colours under the light grade, measured again before any change.
6. The other seasons' air and grade: ask the user for the order and references.
7. Once the look is settled: the user's pick against the old light, the old options
   removed, the decision and the architecture docs, the phone tier, the timings against
   the baseline.

The stove's sun waits for the new stove.

## Acceptance criteria

- [x] The CPU tracer in `tools/` (the room's triangles from `model3d`, physical inputs, a
      points mode and a picture mode), its numbers agreeing with Cycles' as in task 120
      (2026-11-26: `tools/path_trace.goose`; its points equal the scratch tracer's
      `points-phys.txt` to the last digit or two, its views' means within 0.9 to 1.1 of the
      scratch's; 22 points × 4,096 paths in 0.6 s, a 480 × 270 picture at 64 paths in 10 s
      on the Mac's 10 threads. The old gains' mode is left out: it needs the tree's sun
      factors from the tuner's GPU, and the tuner itself now shows the old light's error)
- [x] Under `--light physical`, the bounce's gain, caps and grey balance gone; exposure and
      white balance set as a camera (2026-11-26: step 1's bake; AgX at a metered exposure;
      a grade per season; 2026-11-27: autumn's air and light grade)
- [x] The direction-blind fills gone, or each kept with its measured need (2026-11-27:
      `room_shade` and the kept harmonics in step 1, the lace's fill, the board's harmonics
      and shade fill; the bounce onto the pieces' sides kept, the probes don't hold it)
- [ ] The probes' light toward the room side and down within a stated error of the
      reference (L2 for the props, the rug and the table in the bake, done; on 2026-11-26
      the 144 probes × 6 axes 0.78 of the tracer, error factor 1.38, down 0.66 to 0.79; the
      sun's bounce 0.52 on 2026-11-27)
- [ ] Task 120's per-pixel light the default on desktops, the chairs' hand-made occlusion
      removed (both under `--light physical` since 2026-11-26); the sliders for the chairs'
      cloth and wood only if still needed
- [ ] Each term the review listed kept, fitted or removed, with the reference's numbers
- [ ] Shots of the tuner's views against Cycles' on a results page in `build/notes/`, the
      user's pick before the old light's options are removed (the pages exist, latest
      `build/notes/sky-look/`; the pick not yet made)
- [ ] The low-end Android tier (a colour per vertex, task 120) designed as a define, tuned
      after the desktop look is settled; times with `tools/perf/mac_room_bench.py`
- [ ] The wainscot's panel edges under the windows within a stated factor of Cycles' (5.7
      times on the brightest 1% on 2026-11-27)
- [ ] The board's colours in the board view as rich as the old light's (the sunlit maple
      226 175 122 against 244 158 88, maple over walnut 2.37 against 3.20 on 2026-11-27)
- [ ] The decision in `docs/decisions/rendering.md`, `docs/architecture/rendering.md`
      updated in the same commit
