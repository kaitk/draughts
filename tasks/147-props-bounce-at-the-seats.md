# 147: The props' bounce at the seats, and the fabric's own bounce

Status: done (2026-12-08; the backs and the right seat moved to task 150)

Follow-up to task 145, which kept the windows' sky apart in the props' probes and baked each
prop vertex's view of the windows. The seats' window light now matches Cycles (the bake's
`windows` 0.01-0.04 at mid-seat against Cycles' 0.002-0.03), and their colour is right, but
the armchairs came out darker than Cycles. A blind review against Cycles agreed: closer than
before in colour and creases, the seats 20-40% too dark, worst on the left chair, whose creases
go nearly black.

Task 145's file has the views, the measuring boxes and their numbers, the Cycles panoramas
from the seats, and how to render the reference; start there. Shoot the app with `--fov 60`
to match `scene.py`'s: without it `--plan-eye` uses 55 degrees and the chairs move 30-50 px.

Where the sitting group's view stands (8-bit sRGB means, task 145's boxes):

| Box | App | Cycles |
|---|---|---|
| L_back | 26.7, 10.8, 1.9 | 44.1, 19.8, 5.2 |
| L_seat | 26.1, 9.8, 0.9 | 40.8, 16.8, 2.8 |
| L_crease | 9.4, 2.3, 0.1 | 23.5, 4.4, 0.1 |
| R_back | 41.8, 22.8, 8.8 | 48.3, 22.1, 6.5 |
| R_seat | 38.4, 21.0, 8.3 | 46.6, 22.4, 7.8 |
| R_crease | 24.1, 7.9, 0.5 | 33.3, 10.6, 1.0 |

## Steps

1. Find why the probes' bounce at the seats is a third to a half of Cycles' light from the
   rest of the room (luminance 0.0097 against 0.026 at the left mid-seat). Compare the
   probes' bounce faces there with task 145's Cycles panoramas without the chairs, minus
   the windows' part, before changing anything. Fix it in `room_light` where it is lost.
2. Give the bake's hidden rays the fabric's own bounce: today a ray the chair hides counts
   as black, so a crease gets nothing from the warm tapestry round it. A hit could take the
   hit surface's albedo times its light, as a per-vertex colour, geometry and albedo only
   if it can stay so (`prop_occlusion` is never rebaked for the sun or the season). Aim at
   the left chair's black creases (about 4-7 against Cycles' 14-16; 31% pure black in the
   inner corner by the right armrest, none in Cycles).
3. If the settee's lowest part matters after 1 and 2: the probes skip the suite's seat
   discs and leg rings in `direct_into`'s sky test, as `probe_pieces` skips its boxes,
   keeping them for the cells. Today they hide sky from probes below them, which the bake's
   `windows` then hides again: the settee's low front keeps 0.44 with `windows` 0.45, its
   sides 0.66-0.76; the medallion chairs 0.88-0.96, on faces with little sky.

Seen in the same review, outside this task: the table top about 40% too dark and too red,
with smeared grain and a stippled rim highlight; the side view's sunlit chair back 82
against Cycles' 197; a light band under the backrest's top frame where Cycles is darker.

## Step 1: where the seats' bounce was lost (2026-12-08)

Measured before changing anything. Cycles: task 145's chairless panoramas from the seats, a
new one from the ceiling over them (6.5, 2.5, 3.97), each pixel labelled by the surface it
sees (a Blender ray cast from the same point). The app: each probe's light split by source at
the same points (a scratch build, `build/seat-bounce/with-split-tools.diff` in the worktree).
`s0` is plan x 6.965 (`SUITE_ARM_L`, the right armchair in the `suite` view, task 145's
"left"), `s1` plan x 8.378 (the left one, the `L_*` boxes). Luminance of E.

Where it went, at `s0` mid, up face (Cycles' rest of the room 0.0263, the probes 0.0080):

- The maple outside stops 52% of the sun before the glass in the bake (211 → 101 on the
  glazing, red), and the window's members 61% of the rest (101 → 39.5; with no tree 85.7,
  and the sunlit floor then matches Cycles' within 10%). Cycles' reference scenes have no
  tree. Without it the probes give 0.0139. Every comparison below is with `--tree-draw off`
  in the app, Cycles at the app's metered exposure (`app_camera.py`).
- The cells' light: the ceiling, the largest source over a seat (0.0134 of Cycles' 0.0263),
  at a third of Cycles' radiance. From the ceiling over the seats, Cycles' E is 0.062 (the
  floor 40%, the lace 13%, the view out 9%, the white paint 16%); the cells' floor 2.16
  times short, the paper 3.7 to 4.4. The bake's floor albedo was (0.078, 0.045, 0.022), the
  floor as drawn (0.150, 0.067, 0.026), Cycles' diffuse colour on it; the paper (0.064,
  0.048, 0.034) against (0.114, 0.085, 0.068). One bounce: the second and third add 13-16%
  at the seats.
- The suite's seat discs (`under_chairs`): the half grid's probe under the seat (h 0.15)
  sees nothing up, and the probes at the seat's height take half of it: the exact gather at
  `s0` mid 0.0192 against 0.0150 from the atlas. The probes at seat height don't see the
  floor round the seat either: toward the chair's front 0.0115 against Cycles' 0.0265.

The fix (`room_light`, `tools/light_tune.goose`): under `--light physical` the bake takes the
floor and paper at their drawn albedos (`DRAWN_FLOOR_ALBEDO`, `DRAWN_PAPER_ALBEDO`), three
bounces (`PHYSICAL_BOUNCES`), and within 1.5 m of a suite seat and under 1.4 m the props'
bounce faces gather the cells (`gather_half`) and the sun's patches (`bake`) without the
suite's discs; the room's terms and the props' sky keep them.

The probes against Cycles' chairless panoramas (E, luminance; up: the bounce faces against
Cycles' rest; front: the chair's facing, bounce plus sky against all of Cycles'):

| Point | Up, before (tree) | Up, before | Up, after | Cycles | Front, before | Front, after | Cycles |
|---|---|---|---|---|---|---|---|
| `s0` mid | 0.0080 | 0.0139 | 0.0223 | 0.0263 | 0.0180 | 0.0302 | 0.0265 |
| `s0` back | 0.0094 | 0.0164 | 0.0237 | 0.0276 | 0.0257 | 0.0424 | 0.0344 |
| `s1` mid | 0.0064 | 0.0109 | 0.0166 | 0.0214 | 0.0078 | 0.0122 | 0.0276 |
| `s1` back | 0.0072 | 0.0123 | 0.0173 | 0.0218 | 0.0083 | 0.0129 | 0.0277 |

The boxes, 8-bit means, each against Cycles at its own exposure (EV 1.52 → 0.66 with no
tree, 2.07 → 1.27 with it), and the light (levels back through the camera's curve, app over
Cycles):

| Box | Before | Cycles | After | Cycles | Light before → after |
|---|---|---|---|---|---|
| `L_back` | 29.8, 11.8, 1.8 | 41.1, 17.7, 3.9 | 26.5, 7.4, 0.3 | 30.9, 9.8, 0.6 | 0.58 → 0.77 |
| `L_seat` | 28.7, 10.9, 0.9 | 38.1, 14.7, 1.8 | 26.4, 7.6, 0.2 | 28.4, 6.9, 0.0 | 0.67 → 0.98 |
| `L_crease` | 11.2, 2.6, 0.1 | 21.0, 3.3, 0.0 | 9.8, 1.6, 0.0 | 11.5, 1.0, 0.0 | 0.66 → 1.03 |
| `R_back` | 46.3, 24.1, 9.0 | 45.0, 20.0, 5.1 | 41.1, 18.5, 4.7 | 34.1, 11.9, 1.1 | 1.18 → 1.53 |
| `R_seat` | 40.4, 21.3, 7.9 | 43.4, 20.3, 6.3 | 35.0, 15.7, 4.3 | 32.8, 12.1, 1.7 | 1.02 → 1.28 |
| `R_crease` | 28.3, 9.5, 0.7 | 30.8, 8.8, 0.5 | 27.8, 7.2, 0.2 | 21.1, 3.3, 0.0 | 0.93 → 1.59 |

With the tree (the tuner's default) against Cycles without it: `L_*` 0.39-0.41 → 0.48-0.59,
`R_*` 0.59-0.84 → 0.83-0.98.

- The left chair's seat and crease reach Cycles; its back is at 0.77. The right chair goes
  over: its probes toward its front are 1.14-1.23 of Cycles' (the sunlit floor round it,
  now seen), its back 1.53. Every box comes out 1.2 to 1.7 times its probes' share of
  Cycles' light (the right back 1.53 on 1.14-1.23, the left 0.77 on 0.44-0.47; the seats
  1.28 and 0.98 on up faces at 0.85 and 0.79 of Cycles' whole), so the rest lies after the
  probes, in how the props take them (the open part toward the bent normal, which Cycles'
  chairs keep less of, and the fabric's own bounce: step 2).
- `s1`'s front is still 2.2 times short: the hall wall it faces is darker than Cycles' (the
  books 1.67, the oak 1.42, the paint 2.1, the paper 2.3, with the suite out of the bake),
  and the settee, which the probes see through, shades it (0.0145 → 0.0103).
- The rest of the room moves toward Cycles (no tree; 6 × 4 tiles, app over Cycles' light):
  the `hall` view's median 0.70 → 0.86 (tiles within 15%: 25% → 46%), `side` 0.75 → 0.83,
  `suite` 0.69 → 0.80, `room` 0.58 → 0.60 (its view-out tiles differ either way); no tile
  moved away from Cycles by more than the chairs' boxes. The ceiling over the seats 0.032 →
  0.047 against Cycles' 0.061. The meter takes the brighter room 0.8 stop down.
- Bake (`the room's light`, alone on the Mac, three runs): 601-606 → 673-676 ms, the two
  bounces 76 ms. `scripts/check_roots.py` and `scripts/test.sh ui` pass.
- Pictures: `build/notes/seat-bounce/index.html` in the worktree.

## Step 2: the cloth's own bounce, and the right chair's excess (2026-12-08)

Measured first, with the step 1 build and `--tree-draw off`: a scratch build wrote each of
`TABLE_FRAG`'s terms as linear light (`--tone-probe`), set against Cycles' diffuse passes of
the `suite` view (`build/props-vis/cycles/suite.exr`), and Cycles panoramas from the six
boxes' points (1.5 cm off the cloth, with and without the chairs, each pixel labelled by what
it sees; `build/seat-bounce-2/pano/` in the worktree). The albedos agree within 2-7%.

Where the right chair's excess came from (E/π × 1000, luminance, step 1):

| Box | Room's bounce | Windows' sky | Sum | Cycles | Open, windows |
|---|---|---|---|---|---|
| `L_back` | 3.36 | 0.79 | 4.15 | 5.20 | 0.86, 0.86 |
| `R_back` | 6.69 | 3.09 | 9.77 | 6.12 | 0.88, 0.88 |
| `R_seat` | 5.69 | 3.76 | 9.45 | 7.47 | 0.90, 0.31 |
| `R_crease` | 3.88 | 0.57 | 4.45 | 2.77 | 0.52, 0.25 |

- The windows' sky where no window is in front: the backs face away from the windows, and
  with no pane in front the bake gave `windows` the open part, so the sky's side faces came
  in at the normal. A third of `R_back`'s light (3.09 of 9.77), a fifth of `L_back`'s;
  Cycles' panoramas from there see nothing through the glass or the lace. It weighs more on
  the right chair, whose normal turns toward the sky's `+x` face.
- The reach's fade: what the panoramas keep of the chairless light against the bake.

  | Point | Cycles keeps | Seen past the chairs | The chairs' bounce | Open, 0.5 m fade | Open, every hit | Open × light toward the bent normal, fade / every hit |
  |---|---|---|---|---|---|---|
  | `L_back` | 0.56 | 0.54 | 0.08 | 0.91 | 0.70 | 0.89 / 0.63 |
  | `L_crease` | 0.39 | 0.17 | 0.27 | 0.42 | 0.26 | 0.38 / 0.23 |
  | `R_back` | 0.66 | 0.67 | 0.09 | 0.92 | 0.71 | 0.86 / 0.63 |
  | `R_crease` | 0.55 | 0.24 | 0.35 | 0.41 | 0.25 | 0.77 / 0.55 |

  The probes hold none of the props (`probe_pieces` leaves out the sitting group, and the
  games table is no blocker), yet the bake faded hits from 0 at the vertex to none at
  0.5 m: the backs 0.91 open where the chairs fill 0.30 of the hemisphere (the bake's own
  0.86-0.90). In the creases the fade stood in for the cloth's bounce, 0.27-0.35 of the
  chairless light in Cycles.
- The left chair has the same factor in its take-up (it keeps 0.81 of its probes' light
  where Cycles keeps 0.56; the right 0.78 against 0.66), hidden by its probes: toward
  `L_back`'s front they give 0.39 of Cycles' chairless light, toward `R_back`'s 0.79
  (step 1's short hall wall).

The change (`prop_occlusion`, `render3d::bake_props_open`, `TABLE_FRAG`):

- Every hit within `PROPS_REACH`, now 2 m (past each group's span), hides its ray in full;
  `windows` is 0 where no window is in front.
- Each hemisphere ray that hits the front of a cloth face (mat 6 or 7, the hit triangle's
  normals against the ray) brings that cloth's open part, open direction and windows'
  share. Per vertex: the cloth's mean open direction times its share of the rays (each
  weighed by the open part where it lands), and its windows' share, smoothed as the rest;
  `props_open` is two `float4`s a vertex. Geometry only.
- `TABLE_FRAG` adds `albedo × (bounce toward the cloth's direction × share + sky toward it
  × windows' share) / (1 - albedo × (1 - open))`, the tapestry's mean albedo from its last
  mip (0.397 red, against the pixels' 0.402); `grid_light_split` evaluates the cube and the
  sky toward one more direction from the fetches it has.

Tried on the way (linear light over Cycles, no tree):

| Variant | `L_back` | `L_seat` | `L_crease` | `R_back` | `R_seat` | `R_crease` | `L_crease` red ≤ 2 |
|---|---|---|---|---|---|---|---|
| Step 1 | 0.80 | 1.04 | 1.06 | 1.60 | 1.27 | 1.61 | 25% |
| + cloth by the vertex's own light, fade kept | 0.82 | 1.17 | 1.65 | 1.64 | 1.31 | 2.03 | 16% |
| + no sky without a window in front | 0.65 | 1.10 | 1.63 | 1.13 | 1.23 | 1.83 | 16% |
| + every hit hidden, 0.5 m | 0.64 | 1.10 | 1.54 | 1.06 | 1.20 | 1.72 | 10% |
| + cloth lit toward its own open direction | 0.64 | 1.02 | 1.55 | 1.04 | 1.15 | 1.52 | 1% |
| + 2 m | 0.58 | 0.98 | 1.54 | 0.96 | 1.12 | 1.45 | 1% |
| + cloth hit on its front only | 0.58 | 0.98 | 1.12 | 0.96 | 1.12 | 1.37 | 8% |
| + the cloth's further bounces (kept) | 0.59 | 0.99 | 1.17 | 0.97 | 1.12 | 1.41 | 4% |

The front-only test: a vertex at the seat's back seam sent rays through the seam onto the
back cushion's underside, whose open direction points down to the sunlit floor, a
one-pixel line along the seam at 7 times its neighbours' bounce. Without the series the arm's
inner face in the left crease stayed at red 2-10 against Cycles' 11-13.

The boxes, no tree, 8-bit means and the light (levels back through the camera's curve,
app over Cycles), at the same metered exposure before and after (EV 0.66):

| Box | Step 1 | After | Cycles | Light, step 1 → after |
|---|---|---|---|---|
| `L_back` | 26.5, 7.4, 0.3 | 23.1, 4.0, 0.0 | 30.9, 9.8, 0.6 | 0.77 → 0.57 |
| `L_seat` | 26.4, 7.6, 0.2 | 26.2, 6.9, 0.1 | 28.4, 6.9, 0.0 | 0.98 → 0.93 |
| `L_crease` | 9.8, 1.6, 0.0 | 11.8, 1.4, 0.0 | 11.5, 1.0, 0.0 | 1.03 → 1.10 |
| `R_back` | 41.1, 18.5, 4.7 | 34.8, 11.0, 0.4 | 34.1, 11.9, 1.1 | 1.53 → 0.98 |
| `R_seat` | 35.0, 15.7, 4.3 | 33.3, 14.0, 3.2 | 32.8, 12.1, 1.7 | 1.28 → 1.12 |
| `R_crease` | 27.8, 7.2, 0.2 | 27.6, 5.5, 0.0 | 21.1, 3.3, 0.0 | 1.59 → 1.44 |

- With the tree (EV 1.27) against Cycles without it: `L_*` 0.48, 0.56, 0.59 → 0.31, 0.53,
  0.61; `R_*` 0.98, 0.91, 0.83 → 0.50, 0.79, 0.66. To be set against the maple's reference.
- `L_crease` at red 2 or under: 25% → 5% (Cycles 1%), at 1 or under in every channel 11% →
  0.7% (Cycles 0); with the tree 30% → 9%. Its red percentiles (5, 10, 25, 50th) 3, 3, 5,
  10 against Cycles' 3, 4, 7, 10.5. No seams or striping on the cushions and rolls at 300%.
- Within 15% of Cycles: both seats and the right back. The left back at 0.57 is its probes
  (0.39 of Cycles toward its front). The creases and backs still take 1.2 to 1.45 times
  what Cycles keeps of the probes' light: the cube read toward the bent normal takes in light
  from the hidden side (the panoramas' last column against "seen past the chairs").
- Other views, 6 × 4 tiles' median over Cycles, unchanged: `side` 0.83, `room` 0.60,
  `hall` 0.86; `suite` 0.80 (its box tiles move toward Cycles). The `table-window` view: 37
  pixels over 8 levels, the largest 13, on the games table's chairs.
- ngfx: the boxes on `light_tune_ngfx` equal gfx's (`--window-map off`).
- Bake (`the props' occlusion`, three runs alternated, a Cycles render running beside):
  3718-3831 → 3917-4239 ms.
- `goose format`, `scripts/check_roots.py` and `scripts/test.sh ui` pass.
- Pictures: `build/notes/seat-bounce/step2.html` in the worktree.

## Cycles with the maple (2026-12-08)

The user's call: Cycles' reference has the maple, as the tuner draws it by default. Since
f802c2bb the reference takes by default everything the tuner's `--light physical` draws (the
maple, autumn's air, the view out; `docs/decisions/rendering.md`), and the new references use
those defaults: the export of f802c2bb as is (`--chairs off` for the panoramas), `scene.py` with
no flags but the camera. The `suite` and `side` views as task 145's, `--fov 60`, 1200 × 700 at
256 samples; `room` and `hall` at 128; the chairless panoramas at the four seat points,
1024 × 512 at 128. The suite and the panoramas again with `--tree off`, for the maple alone. A
view took 94 s (101 s without the maple), a panorama 41-50 s (33-37 s). Scratch:
`build/seat-bounce-cycles/` in the worktree.

The maple in Cycles stands where the tuner draws it, its trunk and limbs in the same places
through the windows; its bark reads paler than the app's.

How much of the sun the maple lets through to the glass, on the bake's 1080 sun rays (three
windows, 12 × 30 points on the inner glass; in Cycles by ray casts against the export's bark
and leaves, the leaves cut at half the atlas's alpha as `scene.py` draws them):

| | All | Left window (plan x 1.5) | Middle (4.5) | Right (7.5) |
|---|---|---|---|---|
| Bake | 0.479 | 0.722 | 0.243 | 0.471 |
| Cycles | 0.425 | 0.722 | 0.242 | 0.311 |

They agree but at the right window, by the sitting group: there the bake's map lets 0.61-0.63
through the top two fifths, Cycles 0.18-0.38. After the maple the window's members pass 0.39 of
the sun in the bake (101 → 39.5) and 0.44 in Cycles, where the members stop 0.46 and the outer
reveal and head 0.09. Through both, 0.187 of the sun in the bake and 0.188 in Cycles. Cycles'
leaves also send 0.35 of their light on through, diffusely, which this leaves out.

At the seats the maple keeps less of Cycles' light than of the bake's (with over without):
Cycles' rest of the room on an up face 0.44-0.46, what the seats see through the windows
0.31-0.45; the probes' up bounce 0.57-0.58, their sky through the windows the same with or
without the maple (`model3d::outside_light` is made without it). On the boxes the maple keeps
0.39-0.43 of Cycles' light and 0.55-0.69 of the app's.

The app with the maple (its default) against Cycles with it, at the app's exposure (EV 1.27):
f802c2bb (step 1's app) and 2c58dba3 (step 2's):

| Box | Step 1 | Step 2 | Cycles | Light, step 1 → step 2 |
|---|---|---|---|---|
| `L_back` | 24.0, 7.8, 0.8 | 19.6, 3.3, 0.0 | 22.5, 3.8, 0.0 | 1.31 → 0.88 |
| `L_seat` | 23.5, 7.2, 0.4 | 23.3, 6.5, 0.3 | 20.3, 2.6, 0.0 | 1.44 → 1.39 |
| `L_crease` | 8.2, 1.6, 0.0 | 9.6, 1.4, 0.0 | 5.4, 0.3, 0.0 | 1.66 → 1.72 |
| `R_back` | 38.5, 19.2, 6.1 | 29.6, 8.5, 0.1 | 27.9, 6.6, 0.1 | 2.32 → 1.15 |
| `R_seat` | 34.7, 17.3, 6.1 | 32.7, 15.4, 4.8 | 26.3, 6.4, 0.2 | 2.05 → 1.80 |
| `R_crease` | 23.9, 6.4, 0.3 | 22.2, 3.9, 0.0 | 11.2, 0.9, 0.0 | 2.59 → 2.10 |

The probes (step 2 leaves them as they were):

| Point | Up, app | Cycles | Front, app | Cycles |
|---|---|---|---|---|
| `s0` mid | 0.0129 | 0.0112 | 0.0184 | 0.0143 |
| `s0` back | 0.0136 | 0.0117 | 0.0237 | 0.0177 |
| `s1` mid | 0.0097 | 0.0087 | 0.0076 | 0.0136 |
| `s1` back | 0.0101 | 0.0088 | 0.0081 | 0.0137 |

- With the maple in both, the app is brighter than Cycles on every box but the left back
  (0.88): the seats 1.4 and 1.8 times, the creases 1.7 and 2.1. The probes' up faces are
  1.11-1.16 of Cycles', the right chair's front 1.29-1.34, the left chair's front 0.56-0.59
  (the hall wall, as in step 1). The maple makes about 1.5 times of the gap (0.55-0.69 kept
  against 0.39-0.43): the bake takes its stop smaller at the right window and leaves it out of
  the windows' sky.
- Without the maple the new defaults barely move the reference: step 1's treeless boxes
  against it 0.86, 1.03, 1.09, 1.55, 1.27, 1.81 (against task 145's reference 0.79, 0.98,
  1.01, 1.57, 1.24, 1.54).
- The rest of the room (6 × 4 tiles, app over Cycles' light, the maple in both; step 2):
  `suite` median 1.19 (33% of tiles within 15%), `side` 1.10 (42%), `room` 0.98 (33%),
  `hall` 0.97 (62%).
- Pictures: `build/notes/seat-bounce/index.html` in the worktree, "Cycles with the maple".

## The maple's stop and the windows' sky (2026-12-08)

Two causes, both measured before changing anything.

- **Cycles grew another maple.** `blender_export`'s `add_tree` grew the maple's baseline habit
  (`Growth{..}`), not the tuner's growth (gravity, shedding, the leaves in plates), and left out
  the wood's junctions and roots. The right window's 0.471 against 0.311 was Cycles' error, not
  the bake's. The export now grows the maple as the tuner does (`render3d::grow_drawn_maple`,
  factored out of `tree_geometry`, at `render3d::tree_growth` with `tree_wood`). The sun let
  through to the glass, on the bake's 1080 rays:

  | | All | Left (1.5) | Middle (4.5) | Right (7.5) |
  |---|---|---|---|---|
  | Cycles, old export | 0.425 | 0.722 | 0.242 | 0.311 |
  | Cycles, the tuner's maple, leaves opaque | 0.428 | 0.708 | 0.153 | 0.422 |
  | Cycles, the tuner's maple, leaves pass 0.15 | 0.446 | 0.722 | 0.165 | 0.451 |
  | Bake | 0.479 | 0.722 | 0.243 | 0.471 |

  The right window now agrees within 0.02. The middle one takes 47% more in the bake: the map
  draws the limbs half as wide (2026-11-21, a look decision); a scratch map at full width
  gives 0.178. Left as it is.
- **The windows' sky had no maple.** `model3d::outside_light` is made without it, so the
  seats' probes took 2.1-3.1 times Cycles' light through the windows (0.0526 against 0.0241
  at `s0` mid). The bake now marches a grid of the maple once, from each window's 40 sky
  samples along 49 × 49 slopes, into a table of the sky left open (`trees::cover_grid`,
  `trees::through_grid`, `render3d::maple_cover`). `room_light::window_sky` reads it where
  `sky_along` was read (`direct_into`, `sky_on`, `member_sky_on`, and `probe_volumes`'
  `outer_sky` and `cavity_probe`). Where the maple hides the sky its leaves and bark show
  `MAPLE_SEEN` 0.05 of it: Cycles' panoramas give 0.06 where leaves and bark mix and
  0.02-0.03 on the trunk. Against a ray cast through the export's cards and bark, the grid's
  open share from the seats is within 0.01-0.04. On by default under `--light physical`;
  `--maple-sky off` leaves it out. The old light is pixel for pixel as before.

Tried and dropped: 17 even slopes (the trunk smeared, `s1` mid kept 0.567 against 0.43), the
wood as thin lines only (0.519), and 0.25 seen behind the maple from the panoramas' class
means (partly covered pixels biased it).

New Cycles references from the tuner's maple, the rest as before: `suite` 94 s, `side` 111 s,
`room` 64 s, `hall` 67 s, the chairless panoramas 42-46 s. Scratch: `build/seat-bounce-3/` in
the worktree. Before is 2c58dba3 at its EV 1.27; after is at its EV 1.62 (the darker room
meters higher).

| Box | Before | After | Cycles (after's EV) | Light, before → after |
|---|---|---|---|---|
| `L_back` | 19.6, 3.3, 0.0 | 20.9, 3.4, 0.0 | 24.7, 4.7, 0.0 | 0.99 → 0.82 |
| `L_seat` | 23.3, 6.5, 0.3 | 24.5, 6.2, 0.0 | 22.6, 3.6, 0.0 | 1.52 → 1.22 |
| `L_crease` | 9.6, 1.4, 0.0 | 10.4, 1.3, 0.0 | 6.4, 0.4, 0.0 | 1.93 → 1.58 |
| `R_back` | 29.6, 8.5, 0.1 | 31.5, 9.3, 0.2 | 28.4, 6.3, 0.1 | 1.46 → 1.26 |
| `R_seat` | 32.7, 15.4, 4.8 | 31.7, 13.3, 2.9 | 29.1, 8.9, 0.7 | 1.88 → 1.31 |
| `R_crease` | 22.2, 3.9, 0.0 | 24.3, 4.4, 0.0 | 13.4, 1.4, 0.0 | 2.26 → 1.98 |

The probes against the chairless panoramas (E, luminance; before, after, Cycles):

| Point | Windows | Up, the rest of the room | Front |
|---|---|---|---|
| `s0` mid | 0.0526, 0.0256, 0.0241 | 0.0129, 0.0109, 0.0107 | 0.0184, 0.0132, 0.0084 |
| `s0` back | 0.0569, 0.0294, 0.0268 | 0.0136, 0.0116, 0.0111 | 0.0237, 0.0172, 0.0103 |
| `s1` mid | 0.0258, 0.0091, 0.0082 | 0.0097, 0.0081, 0.0083 | 0.0076, 0.0057, 0.0096 |
| `s1` back | 0.0268, 0.0100, 0.0089 | 0.0101, 0.0084, 0.0084 | 0.0081, 0.0061, 0.0098 |

The rest of the room (6 × 4 tiles, app over Cycles' light; the share of tiles within 15%):
`suite` 1.36 (12%) → 0.97 (42%), `side` 1.23 (29%) → 0.93 (67%), `room` 1.19 (25%) → 0.93
(46%), `hall` 1.12 (42%) → 0.89 (50%).

- The probes now match: the windows within 6-12%, the up faces within 5%. The boxes don't
  yet: the seats 1.22 and 1.31, the backs 0.82 and 1.26, the creases 1.58 and 1.98. With the
  probes right, what is left is how the props take the probes up (the bent normal's read).
  Not fixed here.
- The fronts: the left chair's (`s1`) at 0.59-0.62 of Cycles, the short hall wall as in
  step 1; the right chair's (`s0`) at 1.57-1.67 against the new reference (1.29-1.34 against
  the old one). Not fixed here.
- Bake, one run each: the tree 310 → 396 ms, of which the maple's cover 65-66 ms; the room's
  light 663 → 673 ms; the props' occlusion 3802 → 3784 ms. The table is 1.15 MB, fixed.
  Nothing changes in the frame loop.
- Winter, spring and summer bake; the tree off, `--maple-sky off` and the old light equal
  2c58dba3 pixel for pixel; ngfx's boxes equal gfx's (`--window-map off`).
- `goose format`, `scripts/check_roots.py` and `scripts/test.sh ui` pass.
- Pictures: `build/notes/seat-bounce/index.html#maple-sky` in the worktree.

## The probes' fronts (2026-12-08)

Where each front's error came from, by source and direction: the probes' faces against chairless
Cycles panoramas at the seats, each pixel labelled by the surface it sees (Blender's ray cast
over the export), and the app's faces split by the cell or patch each share comes from
(scratch instrumentation, not committed).

- **The front number reads the cube toward a diagonal.** The front above is the bounce and sky
  faces read toward the chair's front, `n.x² (x faces) + n.z² (z faces)`. Toward the right
  chair's −52° that sums two wide faces: Cycles' own faces read the same way give 1.62-1.73
  times Cycles' true front (bounce only, chairless), 0.83 at the left chair's −107°. So `s0`'s
  1.57-1.67 is the cube's read, not light the probes hold too much of: their true front at
  `s0` is short (0.55-0.62 chairless). How the props read the cube is the shader's (not here).
- **The chairless reference leaves out the suite's shade.** It lights the hall wall behind the
  settee and the floor round the suite, which the app's cells and sun keep shaded (task 143).
  With the suite hidden from Cycles' camera only (`visible_camera` off), the reference fits
  probes that see through the suite. The app with the suite out of its bake overshoots it
  (`s0` −y 1.11-1.14), so the suite's shade stays.
- **The stove dropped the sun it stopped.** Its blocker stopped about 19% of the sun in the
  room (6.65 of 35.8, the suite 1.22) and threw none back: toward `s1` mid's front the
  stove end gave 0.50 of Cycles', on its −x face 0.55. Now `room_light::stove_met` finds the
  face a stopped ray enters by and `sun_patches` makes the stove's sunlit tiles patches
  (`STOVE_BIN0`, 9 ways by 16 bands, 17 more on the afternoon) and a cell a way for the
  bounce (`STOVE_FACE_C0`, set each bake). The patches at the seats match Cycles' sunlit
  tiles (`s0` mid −x 2.34 against 2.20, `s1` mid 1.58 against 1.35, ×10⁻³). Tried first:
  the light into the stove and hall walls' cells beside the stove (their normal and place
  wrong, the meter took the wall beside the stove as sunlit); and no cell (the up faces stayed
  at 0.72).

The faces, bounce only, against Cycles with the suite hidden from its camera, before → after:

| Point | Front | −x (the stove) | −y (the hall) | Up |
|---|---|---|---|---|
| `s0` mid | 0.77 → 0.78 | 0.78 → 0.87 | 0.86 → 0.90 | 0.72 → 0.78 |
| `s0` back | 0.82 → 0.84 | 0.78 → 0.87 | 0.89 → 0.93 | 0.68 → 0.74 |
| `s1` mid | 0.69 → 0.84 | 0.69 → 0.80 | 0.69 → 0.77 | 0.74 → 0.80 |
| `s1` back | 0.70 → 0.84 | 0.73 → 0.85 | 0.69 → 0.78 | 0.79 → 0.85 |

Toward `s1` mid's front by source: the stove end 0.50 → 0.91, the ceiling 0.74 → 0.84, the
far wall 0.62 → 0.70, the hall 0.84 → 0.85, the floor 0.68 → 0.69. `s0`'s front faces away
from the stove: the hall 0.79 and the floor 0.73 are what is left, the floor and panelling
round the suite.

The task's numbers against the chairless panoramas, before → after (Cycles): front `s0` mid
0.0132 → 0.0135 (0.0084), back 0.0172 → 0.0177 (0.0103), `s1` mid 0.0057 → 0.0063 (0.0096),
back 0.0061 → 0.0067 (0.0098); up 0.0109 → 0.0119 (0.0107), 0.0116 → 0.0126 (0.0111), 0.0081
→ 0.0087 (0.0083), 0.0084 → 0.0090 (0.0084). The up number takes the lace, the niches and the
window wall with the room (1.22 of Cycles' by source), the ceiling and walls under (0.91-1.01).

The boxes, light over Cycles' at the after build's EV 1.37 (before at 1.62): `L_back` 0.82 →
0.90, `L_seat` 1.22 → 1.33, `L_crease` 1.58 → 1.70, `R_back` 1.26 → 1.33, `R_seat` 1.31 →
1.39, `R_crease` 1.98 → 2.09. The seats and creases were over already; the props' read of the
probes is the other agent's.

The rest of the room, 6 × 4 tiles (share within 15%): `suite` 0.97 (42%) → 1.02 (38%),
`side` 0.93 (67%) → 0.98 (79%), `room` 0.93 (46%) → 1.06 (54%), `hall` 0.89 (50%) → 0.96
(54%). By the way Cycles' normal faces, the walls 0.79 → 0.98 (`room`), 0.82 → 0.91 (`hall`),
0.71 → 0.79 (`suite`); the floors 1.00 → 1.09, 0.89 → 0.97; the ceiling 1.06 → 1.38 and 1.11 →
1.27. The ceiling stood over the walls before (1.06 against 0.79); the stove's light lifts the
whole room, the ceiling with it. Why the ceiling stands over is open.

- The camera's meter rises with the room (EV 1.62 → 1.37).
- Bake, one run, not quiet: the room's light 712 → 698 ms, the props' occlusion 3982 → 3893 ms.
  Nothing changes in the frame loop.
- The old light is untouched (the stove's blocker exists only under the physical light).
- ngfx's boxes equal gfx's (`--window-map off`); `goose format`, `scripts/check_roots.py` and
  `scripts/test.sh ui` pass.
- Pictures: `build/notes/seat-fronts/index.html` in the `seat-fronts` worktree.

## The props' read of the probes (2026-12-08)

Measured first, on 18 points on the chairs' visible cloth (three on each box, picked by the
suite camera's rays), each a Cycles panorama with and without the chairs (64 samples, about
25 s each), every pixel labelled by a ray cast against the chairs' wood, cloth and trim as
hidden or open (chair hits within 2 m, as the bake's). Kept share: the light the cloth takes
over the light the same place would take without the chairs, the windows' glass apart. The
app's is its take-up (the bounce part and the cloth's) over its own probes toward the
normal, from debug shots of each term; so it holds whatever the probes do.

- **The bake's open part is right.** Cycles' geometric open part against the bake's: 0.72
  against 0.72, 0.79 against 0.79, 0.81 against 0.79, the creases 0.25-0.31 against
  0.22-0.32.
- **Reading toward the bent normal is what over-reads.** With Cycles' own chairless light
  as perfect probes (its six faces' irradiance), the open part times the cube toward the
  bent normal over the light Cycles' open rays bring: the backs and seats 1.11 (12 points,
  0.86-1.42), the creases 1.79 (4 points, 1.61-2.23). The cube's blend isn't it: the exact
  irradiance toward the bent normal gives 1.12 and 1.71. In a crease the bent normal turns
  40-60° from the normal, and its lobe takes light from behind the surface and from the side
  the cushion faces: toward the bent normal the cube gave up to twice what it gave toward
  the normal.
- **The open part as an even share.** What a chair hides is mostly level (its wings, back and
  arms), and the room's light comes mostly level (the windows, the lace, the walls they light).
  The left back takes 65% of its chairless light from a 45° span toward the hall near the
  horizon, the left seat 51% from the windows' side.
- **Tried and dropped** (same test; all 16 points, then the creases): six weights by the open
  rays' cosines 1.44, 1.77; the cube sharpened by the hidden part 1.37, 2.33; sharper blends
  (|d|⁴, or by the open rays' spread) 1.25, 1.85-1.86; an unsharp read 1.10, 1.39 with the
  right back at 0.74; an elevation profile from the cube 1.12, 1.66; the floor's own shade
  under the chairs as a weight (the probes' floor cells already hold the suite's boxes).
- **The cloth's share** is near at the backs and seats (0.02-0.11 of the probes' light
  against Cycles' 0.04-0.10) and under in the creases (0.06-0.18 against 0.15-0.31). There,
  60% of two crease points' hidden rays land on a cloth face's back, lit in Cycles at 0.4 of
  the light; the bake gives those nothing, as step 2 decided for the seat's back seam. Not
  changed.
- **The wood** the hidden rays meet is 0.01-0.06 of the hemisphere, together at most 0.02 of
  the light: left as it is.

The change: `grid_light_split` reads the bounce toward the bent normal no brighter than
toward the normal (one more cube evaluation, from the same 16 fetches), and the bake counts
a level ray up to twice a steep one in the open part, 1 + (1 - |up|)⁴ (`HORIZON` 1); the bent
normal is the open rays' plain mean as before. With perfect probes the take-up over Cycles'
open rays goes 1.11 → 1.09 at the backs and seats and 1.79 → 1.01 in the creases (the cap
alone 1.11 and 1.17; a weight of 2 gives 1.07 and 0.91; log RMS over all 16 points 0.33 →
0.16).

Kept share, before → after (Cycles): left back 0.826 → 0.789 (0.569), left seat 0.795 →
0.757 (0.716), left crease 0.423 → 0.350 (0.538), right back 0.826 → 0.792 (0.732), right
seat 0.832 → 0.807 (0.848), right crease 0.574 → 0.475 (0.409). Over Cycles: 1.45, 1.11, 0.79,
1.13, 0.98, 1.40 → 1.39, 1.06, 0.65, 1.08, 0.95, 1.16.

| Box | Before | After | Cycles | Light, before → after |
|---|---|---|---|---|
| `L_back` | 20.9, 3.4, 0.0 | 20.3, 2.9, 0.0 | 24.7, 4.7, 0.0 | 0.82 → 0.78 |
| `L_seat` | 24.5, 6.2, 0.0 | 23.4, 5.7, 0.0 | 22.6, 3.6, 0.0 | 1.22 → 1.15 |
| `L_crease` | 10.4, 1.3, 0.0 | 8.4, 1.0, 0.0 | 6.4, 0.4, 0.0 | 1.58 → 1.33 |
| `R_back` | 31.5, 9.3, 0.2 | 31.2, 8.6, 0.1 | 28.4, 6.3, 0.1 | 1.26 → 1.21 |
| `R_seat` | 31.7, 13.3, 2.9 | 31.2, 12.9, 2.8 | 29.1, 8.9, 0.7 | 1.31 → 1.27 |
| `R_crease` | 24.3, 4.4, 0.0 | 21.9, 3.5, 0.0 | 13.4, 1.4, 0.0 | 1.98 → 1.71 |

- What is left: the left back keeps 1.39 times Cycles' share; no single open part or turn of
  the read fixes it without breaking the right back (with perfect probes the left back is
  1.13-1.42 under every model tried). The creases' boxes are over where the cushions meet the
  arms: Cycles draws a dark wedge there that the vertices' light, spread over the cushions'
  large triangles, can't hold (the right crease's box 2.6 times Cycles' light where the open
  part is 0.15-0.25, 1.2 at 0.35-0.5). The rest of the boxes' excess is the probes' (the
  fronts, being fixed apart).
- The left crease at red 2 or under 8.2% → 14.8%, every channel 1 or under 1.6% → 4.5%;
  Cycles through the same camera 18.6% and 6.2%. Dim orange at 300%, no seams or striping on
  the cushions and rolls. 0.27% of the frame's pixels change by more than 2 levels, nearly
  all on the chairs.
- Bake (not quiet): the props' occlusion 3.93 s before, 3.52-3.92 s after. The frame adds one
  cube evaluation a prop pixel.
- ngfx's boxes equal gfx's (`--window-map off`). `goose format`, `scripts/check_roots.py` and
  `scripts/test.sh ui` pass.
- Pictures: `build/notes/seat-bounce/index.html#props-read` in the worktree; scratch in
  `build/seat-bounce-4/`.

## The merged branch, the limbs, the ceiling and the discs (2026-12-08)

The merge of `seat-fronts` (1c1b7d40), measured together for the first time: light over
Cycles' on the boxes `L_back` 0.86, `L_seat` 1.25, `L_crease` 1.44, `R_back` 1.27, `R_seat`
1.35, `R_crease` 1.81 (EV 1.37); the probes' up faces 1.05-1.13 of Cycles', windows
1.06-1.12. By the way Cycles' normal faces (`room`, `hall`): the walls 0.98, 0.91, the floor
1.09, 0.97, the ceiling 1.38, 1.27. `scripts/test.sh ui` passes.

### The maple's limbs at full width

The user's call: `rooms::SHELL_LIMBS` 0.5, 3 → 1, 3. The sun let through to the glass, on
the bake's 1080 rays: the middle window 0.243 → 0.177 (Cycles 0.165), the right 0.471 →
0.453 (0.451), all three 0.479 → 0.451 (0.446). Cycles' maple doesn't read the map, so its
numbers stand. `test/model3d/tree_whole`'s shadow passes 42% → 39% (blessed). Shots of
`room` and `table-window` side by side on the page: the streaks stay soft, a little wider.

### The ceiling

With `--ceiling-tint 1,1` the ceiling came to 1.02 and 0.92 of Cycles' light, level with the
walls (0.97, 0.89): the light on it was right, and the drawn ceiling 1.4 times the albedo the
bake and Cycles took (the tuner's physical tint, 1.4 lightness at 0.35 saturation, over
LOOK's limewash). The meter takes none of it that shows (EV unchanged). The bake and the
export now take the drawn albedo, (0.572, 0.542, 0.491) against (0.446, 0.383, 0.279)
(`room_light::ceiling_base`, `ceiling_tinted`). New Cycles references with it: the four
views and the four chairless panoramas.

- The ceiling 1.38 → 1.03 (`room`), 1.25 → 0.94 (`hall`); the walls 0.96, 0.88, the floor
  1.01, 0.93. Tiles' median `room` 0.98 (71% within 15%), `hall` 0.91 (54%).
- The probes' up faces rise 19%, Cycles' 21%: now 1.00-1.07 of Cycles'. The camera's meter
  EV 1.41 → 1.21.
- Boxes, against Cycles with the same ceiling: 0.84 → 0.80, 1.21 → 1.07, 1.39 → 1.35, 1.23 →
  1.20, 1.32 → 1.22, 1.75 → 1.61.

### The suite's discs in the probes' sky (the task's step 3)

By the sitting group the props' probes now take the windows' sky past the suite's discs and
leg rings, as their bounce faces already did; the room's terms keep them. The props hide
the sky from themselves per vertex with the suite's own triangles, so the discs hid it
twice. The probes' sky toward the windows before the settee's low front rises 1.73 times,
the armchairs' low fronts 1.43-1.50 (faces with a fifth of their light from the sky), their
backs and sides and the settee's sides 1.00-1.08. The boxes don't move (they lie above the
discs). The pixels that change are the suite's legs and lower rails: 0.55 → 0.80 of Cycles'
light in `hall`, 0.36 → 0.56 in `suite`, 0.81 → 1.25 in `side`. Kept.

### Where it ends

Boxes, light over Cycles' (with the drawn ceiling), before (8cf3d22a, EV 1.62) → after (EV
1.21): `L_back` 0.72 → 0.80, `L_seat` 0.93 → 1.07, `L_crease` 1.32 → 1.35, `R_back` 1.16 →
1.20, `R_seat` 1.07 → 1.22, `R_crease` 1.63 → 1.61. The after room is brighter (the stove's
light and the ceiling), and the meter takes it down 0.4 stop.

| Point | Windows | Up | Front |
|---|---|---|---|
| `s0` mid | 1.06 | 1.07 | 1.57 |
| `s0` back | 1.10 | 1.07 | 1.67 |
| `s1` mid | 1.11 | 1.00 | 0.65 |
| `s1` back | 1.12 | 1.01 | 0.67 |

(The probes over Cycles' chairless panoramas; the front is the cube's read toward the
chair's facing, which over-reads toward `s0`'s diagonal, as "The probes' fronts" found.)

- Tiles' median (within 15%): `suite` 0.92 (46%), `side` 0.95 (62%), `room` 0.98 (71%),
  `hall` 0.91 (54%).
- The left crease at red 2 or under 20.9%, every channel 1 or under 7.6%; Cycles through the
  same camera 29.0% and 11.2%. Dim orange at 300%, no seams.
- Quiet, after only, `room` view: the room's light baked in 686 ms (ngfx 710), the props'
  occlusion 3816 ms (3843), the tree 372 ms; the frame at 3840 × 2160 27.3-28.5 ms on gfx,
  about 170 ms on ngfx.
- ngfx's boxes equal gfx's (`--window-map off`) after each step. `goose format`,
  `scripts/check_roots.py` and `scripts/test.sh ui` pass.
- Pictures: `build/notes/seat-bounce/index.html#finish` in the worktree.

## Acceptance criteria

- [ ] Where the seats' bounce is lost is measured and fixed; the seats' and backs' boxes
  within about 15% of Cycles' light. Open: at the end only the left seat is (1.07); the
  left back 0.80, the right back 1.20 and the right seat 1.22 are not; moved to task 150.
- [x] The left chair's creases dim orange as in Cycles, no pure black; no seams or
  striping on the cushions and rolls (20.9% at red 2 or under against Cycles' 29.0%).
- [x] The suite's discs and rings in the probes' sky test decided, with numbers.
- [x] Before, after and Cycles on the boxes; bake and frame time; gfx and ngfx;
  `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` pass (the frame time
  after only).
