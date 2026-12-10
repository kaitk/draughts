# 162: The glazed case's view out: from the case, with the 3D trees and the real sun

Status: in-progress (steps 1 and 2 done; stopped 2026-12-10 before step 3)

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
- [ ] Step 3: the maple as its own layer, baked once from the case's glass toward it, met
      on a vertical plane through its crown parallel to the window wall, composited over the
      panorama.
- [ ] Step 4: the sun's disc left out of the panorama's sky and added in the glass shader
      with the outside's disc code, uncapped, through what the view out already passes, behind
      the maple's layer and the panorama's open sky at the sun.
- [ ] Bake time, memory and the case view's 4K frame time measured before and after each
      step; the average frame time unchanged.
- [ ] Shots of the case's angled and close views, sunlit too, against the window seen straight.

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

## Where it stands (2026-12-10) and what is next

Stopped on request after step 2. Not done:

- Step 3, the maple's layer. Found: the existing card (`tree_card`, off by default) can't be
  used as it is: it is drawn from `TREE_CARD_EYE` by the games table, about 3.7 m from the
  case, and its rectangle is cut to what the windows show from there. Its machinery fits:
  `tree_card_place` already puts its plane through the leaves' mean depth parallel to the
  window wall, and `tree_card_view` projects onto it, so the plan is to give both an eye
  (the glass's middle) and the window cut from the glass's four corners, bake through
  `tree_card_pass` into a 1024² RGBA16F texture of its own with mips, and add to `CaseLook`
  the bake's view and the plane's room v, with the texture at binding 7 of the physical case
  glass. The card's pass draws every leaf, with no `tree_sector_visible` culling. Its
  pipelines have no wind: the reflection's maple stands still. The maple stands about 6.8 m
  past the wall (`WHOLE_OUT`), some 11 m from the case at 36°, mostly seen through window 1.
- Step 4, the sun. Plan: `OUTSIDE_PANO` define (the sky's disc left out of `sky_px`, the sky's
  alpha 0 so the view's alpha is the geometry's cover, no `mirror_light` cap) on a pipeline of
  the panorama's own (the tuner's park frags need a third `tuned_frags` entry); the pack for
  the panorama unblended (`BLEND_ADD` keeps the target's alpha), writing the open sky as
  alpha; in the glass shader `sky_px`'s disc lines over `fwidth` of the angle taken before any
  branch, in `CaseLook` (only the physical case glass declares it, ngfx doesn't), with a
  test that the two copies of the lines stay equal.
- Not yet: the 4K frame-time bench (`mac_room_bench.py`, `--views case,corner`), the
  decision entry and `docs/architecture/rendering.md`, the full `scripts/test.sh`.
