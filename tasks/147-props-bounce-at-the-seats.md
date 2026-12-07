# 147: The props' bounce at the seats, and the fabric's own bounce

Status: todo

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

## Acceptance criteria

- [ ] Where the seats' bounce is lost is measured and fixed; the seats' and backs' boxes
  within about 15% of Cycles' light.
- [ ] The left chair's creases dim orange as in Cycles, no pure black; no seams or
  striping on the cushions and rolls.
- [ ] The suite's discs and rings in the probes' sky test decided, with numbers.
- [ ] Before, after and Cycles on the boxes; bake and frame time; gfx and ngfx;
  `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` pass.
