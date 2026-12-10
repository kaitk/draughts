# 162: The glazed case's view out: from the case, with the 3D trees and the real sun

Status: in-progress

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

- [ ] Step 1: the panorama's six views from the middle of the case's glass, looked up by
      direction; still 512.
- [ ] Step 2: the 3D oak and its mound in the panorama, in the main view's order, by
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
