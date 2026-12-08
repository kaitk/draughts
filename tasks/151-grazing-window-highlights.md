# 151: Grazing window highlights on the furniture's bevels against Cycles

Status: in-progress

Cycles shows a crisp line of the window's light along the sofa table's far rim and bright
glints on the games table's rims, urn and knees; the app's polish shows the rims dull. The
suspects were the normal-variance widening in `TABLE_FRAG` (on a bevel `ar` reaches 0.55, which
fades `props_seen_at`'s sharp view out) and the rim's wear (up to 60% less coat, +0.25
roughness), which `tools/blender/scene.py` doesn't port. The painted doors' grazing highlights
are a parallel part of this task in `ROOM_FRAG`'s paint, with its own results added here later.

Views (the light tuner, `--light physical --season autumn --woods ours`, the maple on; Cycles
from a fresh export at its defaults, 256 samples, through `tools/blender/app_camera.py --adapt
edge` at the tuner's EV 1.21), 1536 x 864:

- sofa: `--plan-eye 7.75,0.85,1.35 --plan-at 7.65,2.35,0.55 --fov 60`, the sofa table's far rim
- menu: `--view table-window` (`--plan-eye 4.037,3.75,1.6 --plan-at 4.245,6.737,1.426`)
- room: `--view room`

The page: `build/notes/grazing-highlights/index.html` in the task's worktree.

## What the measurement showed (2026-12-08)

A scratch build drew the table pipeline's `ar`, `sharp`, `cr²` and the rim's wear in the
tuner's SSAO views (`--ssao-view alone|kept --bloom 0,1,1,1 --dust off`).

- The widening bites only on the one or two pixels where a bevel turns: the sofa table's rim
  pixel `ar` 0.57 (`sharp` 0), the next 0.15 (0.89); the games table's bullnose 0.09 to 0.36
  (`sharp` 0.16 to 0.90); its frieze, the urn's body and the legs 0.03 to 0.04 (`sharp` 1).
  Of the table pipeline's pixels, `sharp` is under 0.5 on 1.2% (sofa), 3.8% (menu), 13.7%
  (room).
- Taking `sharp` from the coat's own roughness alone changed no pixel by more than a level:
  the same widened lobe also blurs the windows in `props_seen_at` (its `spread`).
- Cycles' passes at the sofa rim's brightest pixel: glossy colour 0.118 (the app's Fresnel
  times strength 0.057), glossy direct 0.30 (the sky and the view out through the window) and
  glossy indirect (0.34, 0.12, 0.02) (sunlit surfaces); the rim's normal turned 12° to the
  window, as the app's (n·v 0.39 and 0.41).
- The rim's brightest pixel over the window pane's own light (the tuner's `--tone-probe`
  against Cycles' EXR, so the view out's own level, about a third lower in the app's picture,
  is out of it):

  | Build | Rim peak / pane | Note |
  |---|---|---|
  | before | 0.089 | |
  | A: `sharp` from the coat's roughness | 0.089 | within a level everywhere |
  | C: the windows crisp | 0.121 | the rim's line breaks into dashes on a walk |
  | E: blurred by half the pixel's spread, alike both ways | 0.094 | |
  | G: E with the window's light × 2.5 (a probe of the cause) | 0.127 | |
  | H: the footprint on the wall per axis, Fresnel at the coat's roughness | 0.108 | more flicker |
  | J: the footprint per axis (made) | 0.100 | |
  | Cycles | 0.217 | |

- Shimmer, a 2 mm walk along plan x in four frames, the bevels (ar over 0.1, grown 2 px):
  consecutive frames' mean difference and each column's brightest pixel's change frame to
  frame (8-bit levels).

  | Build | Sofa rim: diff, peak change | Sofa table: diff, peak change | Games table (menu): diff, peak change |
  |---|---|---|---|
  | before | 1.23, 0.62 | 1.62, 1.54 | 2.79, 7.03 |
  | C crisp | 1.31, 1.03 | 1.72, 2.65 | 3.26, 7.55 |
  | E | 1.48, 0.65 | 1.78, 1.78 | 3.22, 7.24 |
  | H | 1.26, 0.74 | 1.66, 1.96 | 3.24, 7.29 |
  | J (made) | 1.24, 0.68 | 1.58, 1.77 | 2.73, 7.07 |

- The rim's wear: the games table's edge without it (I) raised its bevels' 95th percentile by
  1.4 levels (Cycles is 39 above). The non-top wear's height test (`TABLE_TOP` less 16 mm and
  up) also wore every chair part above the table's top (the backs, the crest rails), which
  the games table's rim alone was meant to take; off there, those pixels move under half a
  level.
- The bevels by view (ar over 0.1 in the before build), the mean and 95th percentile of their
  luminance (8-bit, the mean of linear light): sofa before 7.4 / 28.5, J 6.6 / 29.7, Cycles
  15.0 / 38.5; menu 40.8 / 45.5, J 40.2 / 45.0, Cycles 45.5 / 84.6; room 21.5 / 36.4, J
  20.7 / 36.4, Cycles 20.1 / 39.0. Where no window is met, the box's walls as `props_seen_at`
  lights them read a little darker than the probes' wide light did. The menu's gap is the
  bullnose's lower half, which sees the room behind the camera (Cycles 32 to 35, the app 15 to
  20 at its middle column).

## Made

`TABLE_FRAG` (`src/render3d/shaders/table.goose`), J: where the mesh's own normal turns across
the pixel (all but the top and the carving) the polish's view of the room fades and blurs at
the coat's own roughness, and `props_seen_at` softens the windows by the pixel's footprint on
the window wall (the reflected ray's `dFdx`, `dFdy`, per axis). The chairs no longer take the
games table's rim wear. `board.goose` passes no footprint (its look unchanged).

Shots against the commit before: sofa 991 pixels over 8 levels (max 39), menu 1347 (29), room
280 (30), all on the bevels and the chairs' frames. ngfx moved the same pixels (sofa 1003 against
gfx's 991, 979 in both; the change differs between the renderers by 0.25 levels on average), and
the gap between the renderers is as before (`--window-map off`).

`board.goose`'s `LIT_FRAG` has the same split (`sharp_coat` from the coat's lobe widened by its
normal's variance): the board's frame and the pieces' bevels likely lose their window the same
way, but Cycles' export has no board to measure against, so it was left.

## The view out by direction

The rest of the gap was the light the polish sees, not its sharpness: `props_seen_at` gave a
window one colour (the view's mean, `lace_light`), where a grazing ray through it sees the sky
above the tree line. Now, under the physical light (`shaders::TABLE_VIEW_OUT`, the HDR tiers'
table pipelines, `outside_map` in slot 13), the turned parts see the view out by direction in
the windows, toward the glass's nearest point inside the opening and through both panes'
Fresnel, as the walls' `refl_wall` does; the footprint's softening and the bars stay as J made
them. Under the games table's top its own top hides those windows (`under_top` along r). ngfx
has no outside map and keeps the mean.

Measured again with one method for all three (the rim's brightest pixel in the sofa view's
band of table pixels, `--tone-probe 16`, over the left window's left pane, `--tone-probe 1`;
Cycles from its EXR): before (J) 0.083, after 0.167, Cycles 0.159. The bevels (ar over 0.1 in
the before build's debug shot, 8-bit, the mean of linear light), before / after / Cycles: sofa
72.1 / 72.2 / 112.4 mean, 122.9 / 122.9 / 203.3 at the 95th percentile; menu 138.5 / 138.6 /
195.1 and 209.4 / 209.4 / 248.4; room 84.8 / 84.9 / 115.5 and 172.3 / 172.3 / 238.6: the
highlights are lines a pixel or two wide, which move the peak, not the bevels' mean. Pixels
over 8 levels against before: sofa 1071, menu 1028, room 216. The urn barely moves (under the
top); its glints in Cycles stay open.

Tried and set aside:

- The room's reflection map (`refl_map`) for the walls the polish sees: from the map's probe
  the sunlit floor and furniture stand before them, and the chairs' arm volutes lit up where
  Cycles shows them dark.
- The map at the glass (the members and the lace as it holds them): the rim's peak didn't move.
- The window's share of the footprint as `refl_wall`'s overlap in place of the softened
  rectangle: with the walls' light it let through, the silhouettes' wide footprints lit a
  dotted line along the games table's frieze foot (also lit by the view out under the top,
  which `under_top` now hides: 92 pixels brighter by over 3 levels there before, 3 after).

Shimmer, an 8-frame strafe (`--walk-frames`, `--walk-path strafe`) on the bevels (grown 2 px):
the second difference over the first, before and after, sofa 1.678 and 1.681, menu 1.703 and
1.703; the consecutive frames' mean difference 7.55 and 7.62 (sofa), 18.06 and 18.11 (menu).
No new shimmer. ngfx (`--window-map off`, sofa and menu) moved no pixel against the first pass's ngfx build.

## Combined branch

`grazing-highlights` at af49f4b6 (tables and doors merged). `scripts/test.sh ui` all passed (100 tests, gfx and ngfx checked), `goose format --verify` on the 6 changed files and `scripts/check_roots.py` pass. `--view room` and `--view hall` shots show nothing broken. Hall walk (12-frame strafe, 1920 x 1080, whole frame), second difference over first: 1.59 here, 1.59 on the doors branch before and after its pass 1.

Timing, 3840 x 2160, `mac_room_bench.py`, one round each (A B), `--light physical --season autumn --woods ours`, load average 3.7 at the start (5.0 at the end), `room-light` (d9900cb6) against HEAD:

| View | room-light ms | HEAD ms | Change |
|---|---|---|---|
| room | 26.00 | 28.30 | +2.30 (+8.8%) |
| hall | 27.55 | 30.55 | +3.00 (+10.9%) |
| corner | 30.70 | 34.00 | +3.30 (+10.7%) |
| table | 22.90 | 25.10 | +2.20 (+9.6%) |

## Open

- The view out is about a third darker in the app's picture than in Cycles' through the same
  camera (the pane's linear mean 0.17 against 0.49), and Cycles' maple shows only in the
  transoms: both apart from this task.
- The board's `sharp_coat` (above).

## The doors

The painted doors saw only the probes' wide light, which holds no window (0.005-0.019
along the bevels' reflection, against 0.05-0.37 from the walls' path). Cycles' paint had
no gloss at all (`painted_wood`'s specular 0). Now the physical light's paint pipeline
(`paint_physical`) reads the reflection map and `outside_map` as the walls do, the view out
takes the maple's cover (`outside_past_maple`), and Cycles' paint has specular 0.5. ngfx has
no reflection map, so its paint keeps the probes' light.

Pass 2: `refl_wall` counted each window by a uniform box footprint, alpha times the distance
each side; GGX's reflected lobe is twice as wide with long tails. At the hall door the box
gave the window 0.46-0.72 of the lobe where GGX gives 0.23-0.28, and none below the sill
where GGX gives 0.03-0.10. The paint now takes GGX's share (`lobe_share`, the slopes'
Student t marginal at twice the width), and the broad roughness mottling is halved on the
doors.

The hall door's glossy over Cycles' by height, top to bottom: 0.07 0.05 0.03 0.03 0.03 0.05
0.07 0.07 before; 1.58 2.40 1.29 0.73 0.43 0.38 0.45 0.67 now (the whole door 0.79, its
flats 0.80, its bevels 0.34). The room's door: flats 0.66, bevels 0.72. Pass 1 at 3840 ×
2160, one noisy run under load: room 30.9 and 32.9 ms, hall 34.1 and 34.9, corner 38.3 and
39.7 (superseded by the combined timing below). No new shimmer on a 12-frame walk (pass 1); ngfx at parity.

Open: the hall door's top 1.6-2.4 times Cycles (`outside_map`'s window level is brighter
than Cycles' window); the walls' and floor's `refl_wall` keep the box and likely err the
same way, to be measured; bevels facing up and down get 0.07-0.17 of Cycles' (the next
panel's sun patch, too near for the map).

## Acceptance criteria

- [x] The cause measured: the widening's fade, the window's blur, the rim's wear, the light seen.
- [x] Before, after and Cycles on a page, with crops and numbers.
- [x] No new shimmer on a short walk; ngfx at parity.
- [x] `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` pass.
- [x] The rims' highlights within about 25% of Cycles' (the sofa rim 0.167 against 0.159, the
  view out by direction, above).
- [x] The doors reflect the windows (above); the hall door's top is still 1.6-2.4 times Cycles'.
