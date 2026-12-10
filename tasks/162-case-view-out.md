# 162: The glazed case's view out: from the case, with the 3D trees and the real sun

Status: done (2026-12-10)

Under the physical light the glazed case's glass shows the view out through the windows it
reflects from `outside_pano`, a 512 octahedral map baked by `pano_pass` and used only by
the case's glass. Until now it was drawn from the room's middle, left out the 3D oak and
maple (drawing the oak's old flat picture where the park has no grove), and held the sun's
disc capped at `MIRROR_PEAK` 16. This task draws it from the case, puts the oak and its
mound in it, gives the maple a projected layer of its own, and adds the sun's disc in the
glass shader as the outside draws it, uncapped. Desktop tier, physical light only; the phone
tier and ngfx unchanged. Plan approved 2026-12-10; replaces the 2026-12-08 decision that the
3D trees stay out of the panorama (`docs/decisions/rendering.md`).

## Acceptance criteria

- [x] Step 1: the panorama's six views from the middle of the case's glass, looked up by
      direction; still 512.
- [x] Step 2: the 3D oak and its mound in the panorama, in the main view's order, by
      mirror-output pipelines; the oak's flat picture dropped as the main view drops it.
- [x] Step 3: the maple as its own layer, baked once from the case's glass toward it, met
      on a vertical plane through its crown parallel to the window wall, composited over the
      panorama.
- [x] Step 4: the sun's disc left out of the panorama's sky and added in the glass shader
      with the outside's disc code, uncapped, through what the view out already passes, behind
      the maple's layer and the panorama's open sky at the sun.
- [x] Bake time, memory and the case view's 4K frame time measured before and after each
      step; the average frame time unchanged (the bakes each step, the frame time once over
      all four, below).
- [x] Shots of the case's angled and close views, sunlit too, against the window seen straight.

## Views and flags

All `--light physical --season autumn --woods ours --shot-frame 30 --size 960x600`, shots
1920 × 1200 (scripts in the session's scratchpad, the shots in `build/notes/case-view-out/`):

- angled `--plan-eye 3.0,4.2,1.5 --plan-at 0.3,6.0,1.6 --fov 40`
- close `--plan-eye 3.2,5.66,1.3 --plan-at 0,5.83,1.25 --fov 48`
- side, from by the window wall, window 1 in the left door: `--plan-eye 2.2,5.0,1.6
  --plan-at 0.3,6.4,1.7 --fov 45`
- each again with `--place case-sun`, the sun across the case.

## The forest in the reflection (checked first, 2026-12-10)

Reported: in the case's reflection (`build/stable/run-tuner.sh --light physical`) the
background forest looked nearer and bigger than outside. `build/stable` ran
`light_tune-e8d8e57b`, room-light's head, so it was current.

Not a fault of the panorama. With the glass showing the panorama alone (a scratch build),
looked at so that its reflection points 6.6° right of straight out, the far shore's trees'
tops stand 3.9° over the horizon in the reflection and 3.9° through window 2 straight on,
the same rows of trunks under them. The panorama was drawn again once the grove's cards
arrived (two bakes logged, the second with the cards), so it was not stale. What the case
shows of the windows looks out 40° to 60° from straight out (window 1 from the case is 47°
off), where the right-hand wood's near edge stands about 100 m out, some 140 m away: its
trees there stand 8° to 9° high, against the far shore's 3.5° to 4° straight out at about
385 m. From the room one sees out at 0° to 25°, mostly past the maple and the oak, which the
panorama lacked. Steps 2 and 3 put them in.

## Step 1: drawn from the case

`render3d::pano_at`: the plan point `GLAZED_GAP + GLAZED_GLASS` off the stove wall at
`GLAZED_MID`, half way up the glazed doors (`DOORS_LOW` to `DOORS_HIGH`), as the room is
turned; `refl_frame_at` and `refl_pack_at` take it, `pano_key` keys it.

Bake 2.2 to 3.3 ms (2.1 to 3.3 before, 7.0 on a cold first run), 2 MB as before. Shots against before: the case's glass only (angled 998 pixels over 8 levels, the
side view 347, the close view none, its reflection shows no window).

## Step 2: the 3D oak and its mound

`pano_pass` draws, in each view, what the main view draws: the view out's layers as seen
(`draw_outside`'s `as_seen`, `outside_drawn(g, false)`: the oak's flat picture left out
where the 3D trees are drawn; with the grove the two counts are equal), the park's cards,
then, in the views whose frustum holds the oak's box (`room_box_in_frustum`, no portal test),
the oak (`draw_oak_with`) and its mound (`draw_mound`'s `in_mirror`). The oak's pipelines are
the tree card's (`shaders::TREE_CARD`: its light alone, exposed, no toe), now made by
`make_card_pipes`, plus `OakGpu.card_leaf` (`TREE_OAK` with `TREE_CARD`, the plain card
leaves, no wind); its block `oak_block(g, 1)` with `look.x` times the mirror's z, which the
pack divides out. `pano_key` adds the oak's and mound's presence, its mesh and leaf count,
`tree_light`, the shade and tint.

Checked with a scratch build drawing the panorama through the glass by screen position
(`build/notes/case-view-out/s1/dumpoak.png` against `s2/dumpoak.png`): the oak stands in the
panorama, drawn in view 1 (-x) only. From the case it stands about 2° right of straight out,
and the glass reflects only toward the left looking out, so the six case views are unchanged
against step 1 (at most 1 level in 3 pixels). Bake 2.4 to 3.9 ms (2.2 to 3.3 at step 1), 2 MB
as before. The habit oak (no `build/notes/tree/oak-splat/oak.txt` in the worktree) drew with
sparse leaves in the dump: whether the card leaves show the main view's density is not yet
checked.

## The oak's leaves in the panorama (checked 2026-12-10)

With the splat oak loaded (the log's 37974 leaf cards; the tuner reads
`build/notes/tree/oak-splat/oak.txt` from where it runs, so shots run from the checkout's
root), the panorama's oak showed little but its branches against the main view's full crown.
Checked with a scratch build whose case glass shows the panorama along the eye's ray turned a
quarter turn about the vertical, so a camera looking at the case sees the view out as from a
window, against the main view from window 2 the same way (fov 30):
`build/notes/case-view-out/s3/oak-density.png` (the main view, it blurred to the panorama's
resolution, the panorama before, after).

One pass found why. The same leaves drawn as whole quads filled the crown (`s3/oak-dump-quads.png`),
so the cards were there and the cut thinned them. `TREE_CARD`'s leaves have no
alpha-to-coverage and dither the cut, `(s.a - 0.5) / fwidth(s.a) + 0.5` against the pixel's one
hash. A leaf is about 2.5 pixels across at 512 a view: its outline's mip has blurred it to a
mean cover under a half, which the cut turns to nothing, and the leaves overlapping in a pixel
all meet the same threshold, so they cover no more than one. Drawn at 2048 a view the crown came
back only in part (`s3/oak-dump-512-2048.png`, left two). Fixed by `shaders::TREE_FAR_LEAVES`,
on the panorama's oak leaves alone (`OakGpu.card_leaf`): the cut keeps at least the texel's own
alpha (`max(a, s.a)`, the mean cover where the mip blurs it) and dithers by the pixel's hash
offset by the leaf's own seed (`v_leaf.w`), so overlapping leaves add up. The crown is now as
dense as the main view's blurred to the panorama's resolution, if a little darker
(`s3/oak-density.png`, right). The maple's card and the main view are unchanged.

## Step 3: the maple's layer

`render3d::case_maple`, after the panorama, where it is drawn and the maple has its leaves:
the maple drawn as the tree's card is (`tree_card_pass`'s pass, now `draw_card`; the card
pipelines, no wind, still) into `TreeGpu.case_layer`, 1024² RGBA16F with its mips,
premultiplied by its cover, its light over the room's exposure as the panorama holds it.
`tree_card_place` takes its eye and the points its window cut is taken from: the tree's card
its old ones, the case's maple the middle of the case's glass (the panorama's point) and the
four outer corners of its panes (`case_glass_corners`, from `glazed_shade_numbers`'
`GLAZED_PANE`); `tree_card_view_of` projects for either. Keyed as the tree's card plus the
panorama's point and exposure (`case_maple_key`), so it is drawn again only when they change.
The glass (`case_glass_seen`, now given the glass's pixel size) meets its reflected ray with
the card's plane, vertical and parallel to the window wall through the leaves' mean depth,
looks the picture up there and takes `maple.rgb + far.rgb * (1 - maple.a)`, `far` the
panorama, before the panes' loss; outside the picture the panorama alone. Its level from the
glass's pixel carried out to the plane over its finer texels.

Small details decided: `CaseLook` takes, in place of the bake's whole view, the plane's two
rows that give a world point's place on the picture (`maple_u`, `maple_v`: a point on the
card's plane maps to the picture by its own coordinates, so the glass needs no projection),
and `maple_at` with the plane's room v, the texels a world unit and whether it is drawn; the
picture at binding 7 of the physical case glass (`planar_sampler`, trilinear, clamped). Its
rectangle is the cut's, not squared: 47.9 × 20.2 m at 8.63 m from the glass (4.7 by 2 cm
texels); a square one wasted half its rows. ngfx gets an empty `case_maple_pass`, as its
`pano_pass`.

Bake 3.8 to 6.3 ms warm, 74 on the first, cold run of a batch; 11.2 MB kept (the picture and
its mips), and for the bake a 4× multisampled RGBA16F target and its depth (40 MB), given
back after. The panorama 2.7 to 2.9 ms, 2 MB as before.

Shots (`build/notes/case-view-out/s3/`, with the Espoo maple, `build/notes/tree/espoo-maple`
linked into the worktree as the oak's splat; `s2-*.png` step 2's build at the same flags, before the oak's fix, which none of these views
shows):
the close view unchanged (its reflection shows no window); the angled and side views, plain
and sunlit, differ only in the windows' streaks in the glass (1439 to 1559 pixels over 8
levels, up to 80), where the maple's limbs and leaves now cross the sky (`crop-*.png`,
`zoom-*.png` at 400%): no seam or halo where its cover meets the panorama. A flat-mirror dump
of the view out alone (`dumppair-angled.png`, `dumppair-side.png`: step 2, step 3) shows the
maple's trunk and lower limbs standing left of straight out, about a metre thick at some 11 m.
Checked against the window: a scratch build whose glass shows the view out from the glass
along the eye's ray turned a quarter turn, against the main view from the glass toward window
1 the same way (`mpair25.png`, `mcrop.png`): the limbs at the same heights and size.

## Step 4: the sun in the glass

The panorama's view out is drawn by a pipeline of its own, `pano_outside`, with
`shaders::OUTSIDE_PANO` (the tuner's park frags a third `tuned_frags` entry,
`TUNED_OUTSIDE_PANO`, `park_frag`'s `PARK_INTO_PANO`): `sky_px` leaves the disc out and keeps
the halo, the sky writes alpha 0 so a view's alpha is what covers the sky, and the light goes
out uncapped (no `mirror_light`). The six views are drawn into six targets (`pano_views`, the
clear's alpha 0) and packed at once, unblended, by `PANO_PACK_FRAG`: `REFL_PACK4_FRAG`'s four
places a texel, each from the view holding it, and as alpha the open sky, one less their mean
cover. A pack a view, as before, can't sum alpha: `BLEND_ADD` keeps the target's.
`PanoPack` carries the six views' matrices.

The glass (`case_glass_seen`, `CASE_VIEW_OUT` with the panorama) takes the sun's angle from
its reflected ray and `fwidth` of it at the function's top, before any branch, and adds
`case_sun_disc` (`sky_px`'s disc lines, and `CORE`, copied; `test/model3d/glazed` checks the
copies equal) times the colour, times the panorama's alpha there, before the maple's layer,
so the maple covers it by its alpha, and the panes' loss and the glass's Fresnel after, as for
the rest of the view out. `CaseLook` gains `sun_disc`: `SunLook.disc`, its w the disc's light
over its colour in the room's units (`disc.w` times `outside_sky` times the room's `outside`
over `params.x` times `room_exposure`). Only the physical case glass declares it; ngfx and the
phone tier are unchanged.

Small details decided: six 512² RGBA16F targets during the bake (12 MB, given back after, as
the maple's 40 MB) rather than a texture array, which nothing here uses yet; the pack always
at four places (the `refl_taps` 1 path is the room's alone); the disc above the horizon only
(`step(0, r.y)`), as `sky_px` has it.

Bake (14 runs, from the logs): the panorama 2.4 to 5.0 ms against step 3's 2.6 to 3.7 in the
same batch, 2 MB kept as before; the maple 3.6 to 4.9 ms, 11.2 MB, unchanged.

Shots (`build/notes/case-view-out/s4/`, `s3-*.png` step 3's build at the same flags): the
angled, close and side views, plain and with `--place case-sun`, are byte-identical to step
3's: none of them sees the sun in the glass, and the halo's cap never reached them. The
reflected sun: `--place case-sun --fov 10`, the eye at 1.25,3.864,1.182 on the line back from
the glass's 0.403,5.6,1.7 (`sun-reflected.png`; step 3 showed no disc there,
`sun-reflected-s3-s4.png`), against the sun seen straight through window 0 from 0.645,6.1,1.69
(`sun-direct.png`), its linear light by `--tone-probe 0.00001` (`*-probe.png`) and both discs
cropped and scaled to their peak (`discs.png`): the same size (about 32 pixels across, 0.53°)
and round. Its peak 5951, 5448, 4092 against the open sun's 54572, 47932, 35640 (through the
open casement at 40°, `sun-open-probe.png`), 0.11 of it, the hue a little paler. The glass's
Fresnel there (65° off the normal) gives 0.184 and the windows' panes 0.95, 0.175; the rest is
the case's lace, which that line out of window 0 crosses at its left panel (`CASE_LACE_OPEN`
0.59 plus the lace's own light, which pales it): the straight view crosses the real lace there
too, its threads across the disc (0.75 of the open sun through a gap).

## The frame time (2026-12-10)

`tools/perf/mac_room_bench.py build/lt-e8d8e57b build/lt-head --views case,corner --extra
"--light physical --season autumn --woods ours"`, 3840 × 2160, two rounds, quiet (the
lock held, no other tuner running), from the worktree's `tools/` with the oak's and the
maple's data linked under it (the park's sun map logged the scanned maple): room-light's head
before step 1 against step 4's.

| View | Round | Before (ms) | After (ms) |
|---|---|---|---|
| case | 1 | 30.05 | 17.40 |
| case | 2 | 17.30 | 17.40 |
| corner | 1 | 18.00 | 18.10 |
| corner | 2 | 18.00 | 18.10 |

The first case run of the base was its fresh binary's warm-up (the bench's means: case 23.68
against 17.40, corner 18.00 against 18.10). Warm, both views 0.1 ms slower, under the bench's
0.3 ms noise: unchanged. The bakes run only when their keys change, so they don't reach it.

## Where it stands (2026-12-10)

Done: steps 1 to 4, the bench, the decision entry (`docs/decisions/rendering.md`, 2026-12-10)
and `docs/architecture/rendering.md`, the full `scripts/test.sh`. Caustics through the glass
are postponed.
