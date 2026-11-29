# 133: Tree skeletons measured against real trees, the oak first

Status: in progress

Task 117 grew the maple outside the library's windows with Weber-Penn rules plus elbows,
gravity, shedding and hanging twigs (`trees::grow_whole`). The user's verdict
(2026-11-28): the whole tree is still messy, and its shape is wrong against the photos.

Until now the shape was judged by eye against photos. An open-grown oak, reconstructed
from a walk-around video as a Gaussian splat with its branch skeleton extracted, now gives
measured numbers: its large limbs are well defined and its branching is natural. This
task makes our generator grow that oak and checks how well it matches, number by number
and picture by picture. It then carries what it learns to the maple, which the park's
oaks (task 113) and the maple both use.

The oak was captured in autumn with some leaves gone, so its leaf mass is less than in
summer. Use it for the wood, not for leaf density.

## Shared rules, species in data

The goal is the core concepts right, not one tree shape. The maple must stay a maple. Two
generators exist today:
- `trees::grow` (`trees.goose`) has a `Species` table: `BROADLEAF`, `MAPLE`, `LIME`
  and `OAK`.
- `trees::grow_whole` (`tree_whole.goose`), the whole tree task 117 built, has only
  `MAPLE_HABIT`.

So:

- **Rules in code, species in data.** A rule such as a trunk handing over to its limbs,
  bending along a limb, apical control, shedding or gravity is written once and works
  for any species. How much of it a tree gets, and whether it gets it at all, lives in
  that species' `Habit`, `Whole` and `Growth`. No rule may hard-code one species' look.
- **Each species is tuned against its own reference.** The oak is tuned to the splat
  oak's numbers. The maple is tuned to the maple's photos only, never to the oak's
  numbers.
- **The oak tests the rules.** If a rule can grow the oak's measured shape from the oak's
  data, and the maple's photographed shape from the maple's, the rule is general. If a
  rule only fits one of them, it is that species' setting, not a rule.
- **A guard for the maple.** Measure the maple with the step-1 tool before and after each
  new rule. A rule switched off in the maple's data leaves it byte-identical. A rule
  switched on moves it only toward its photos.
- **What should keep them apart**, to check against the references, not to take as
  given:
  - The Norway maple branches in opposite pairs (`paired`). Its limbs climb at acute
    angles, its twigs are fine and many, and its crown is a dense, even shell, taller
    than wide.
  - The open-grown oak branches alternately. Its limbs leave wide (82-93°), are very
    crooked (path over chord 1.39) and long and spreading. Its crown is wider than tall,
    with big gaps between the limbs, and its twigs are thick and stubby.

## Before starting

1. Check out branch `maple-117`, where all of task 117's tree work is. Read:
   - `AGENTS.md`, `agents/goose.md` and `agents/testing.md`;
   - task 117 (`tasks/117-maple-branches-and-leaves.md`), above all "Round two: the
     skeleton and density";
   - task 113's section "Reference: an open-grown oak measured from a splat".
2. The references are local and kept out of git; a copy is in `handoff-117/notes/`. Copy
   `handoff-117/notes/*` to `build/notes/`. The oak's raw data
   (`build/notes/tree/oak-splat/source/`, about 19 MB, no license stated) is on the
   Windows PC only, not in git. Without it, use `results.json` and the pictures, or ask
   the user to copy `source/` over.
3. On Windows: never `git worktree remove --force`, and remove any junction inside a
   worktree (`cmd //c rmdir build\ngfx\goose-ngfx`) before removing it
   (`docs/development.md`).

## The references

- **The oak:** `build/notes/tree/oak-splat/index.html` holds its per-order tables, the
  skeleton's front, side and top views, and a first mapping to our parameters.
  - `results.json` holds the numbers.
  - `src/decode.py` reads the skeleton: N float32 positions (y up), N radii, N int32
    parents (root -1), N int32 orders. `analyze.py` measures it; `render.py` draws it.
    All are pure Python; run them with `python -I`.
  - Trustworthy: the trunk, the limbs and orders 2-3 (lengths, angles, droop, path over
    chord).
  - Not trustworthy: radii above order 2 (modelled, most at a floor), orders 5-6 (noise
    in the leaves), the finest twigs (missing), the rotate angle, and the zig-zag at the
    node spacing (measure every fourth node). A few limbs run along the trunk, and the
    three lowest end on the ground: likely extraction errors.
- **The maple:** the photos in `build/notes/tree/photos/` (`bare-maple/` for the
  skeleton, `tartu-maple-*.jpg`, the user's `user-maple-*.png`). Round two's sheets in
  `build/notes/tree/round-2/branches/`, of which `limb-angle.jpg` puts the bare photo
  beside our trees.
- **The rules already read:** Weber and Penn 1995; Sapling's `utils.py`; ez-tree;
  Palubicki et al. 2009; Stava et al. 2014 (gravity, in `build/notes/tree-gravity/`).
  Task 117's "Round one" section says what each gave.

## What is wrong now (task 117's review, 2026-11-28)

Against the bare maple photo:
- Ours is a lollipop: a short trunk, one leader to the top, many short near-level limbs
  at every height, and a round crown with a tangle of crossing small branches.
- The photo's maple has few long limbs (about 6-10 big ones, each about half the
  height). They climb at 30-45°. The trunk hands over to several upright stems about a
  third of the way up, and the crown is taller than it is wide.
- Round two's limb angle (`--tree-limb-angle 1,90,90`) went the wrong way: it made the
  limbs flatter.
- The hanging twigs read as curtains.
- Elbows show only as 1-3 kinks a limb, while real limbs bend all along.

The oak measures the same faults:
- Few big limbs (22 over 0.15 H) carrying about 20 branches each.
- A trunk that halves its radius by 0.45 H and splits.
- Limbs that leave nearly level but end higher than they start.
- Side branches at 82-93° off their parent, drooping 12-15°.
- Path over chord 1.39 for limbs, 1.25 for branches.

"Messy", made concrete:
- No clear hierarchy: our small branches compete with the limbs.
- Too many mid-size branches cross each other.
- Thickness doesn't step down clearly from order to order.
- The crown is evenly filled, without the gaps between the big limbs.

## The work

1. **A measuring tool for our own trees.** `tools/tree_dump` already writes our grown
   skeleton. Read its dump with the same measures as the oak's `analyze.py`, per order:
   - count, length (absolute, against its parent, against the height);
   - where along its parent it starts;
   - its angle off the parent;
   - droop from start to end;
   - its chord's rise against its height in the tree;
   - path over chord;
   - cross-section share at forks;
   - crown width against height;
   - trunk height to the first limb.

   Put a page beside the oak's (`build/notes/tree/skeleton-fit/index.html`, dark
   background, with its `file:///` URL) showing both trees' tables and pictures from the
   same angles at the same height.
2. **An oak grown by our generator.** Add `OAK_HABIT` and an oak `Whole` (in
   `tree_whole.goose`, or wherever task 113 grows the park's trees) and tune them to the
   oak's numbers. Record which numbers our rules can reach and which they can't, and why.
   That list says what the generator lacks.
3. **What the generator lacks**, each behind a `trees::Growth` switch, off by default,
   and taken one at a time with pictures. Likely candidates (verify against the numbers
   first):
   - A decurrent trunk: the leader hands over to its strongest limbs at a set height,
     its radius shared out. The user had put codominant stems "later" in task 117. Ask
     before building it, showing the oak and the maple photo as the reason.
   - Bending along a limb's whole length (a smooth random walk of direction, measured
     as path over chord) in place of, or under, the 1-3 elbows.
   - Limbs that leave near level and curve up (the oak), by the gravity layer and the
     light, not by the down angle alone.
   - Apical control: fewer, longer limbs and fewer mid-size branches, so the hierarchy
     reads; shedding by shade (Palubicki) to clear the inside.
   - A clear step down in thickness between orders (the pipe model's exponent, the share
     at forks).
4. **The maple.** With what the oak taught, retune `MAPLE_HABIT` and the maple's
   `Whole` against the bare photo:
   - limbs at 30-45° from upright low on the trunk, steeper higher up;
   - about 6-10 long limbs;
   - a crown about 1.3 times as tall as it is wide;
   - more clear trunk;
   - hanging twigs only on the lowest level limbs, and fewer.

   Show it in the light tuner from the chair (`--view table-window`) and from outside.
5. Keep task 117's parts that worked: the gravity layer, the elbows in the limb's plane
   (as an extra over the new bending), the leaves (plates, tilt by season, bent blades),
   shedding at about 0.3, the junctions and roots.

## Boundaries

- Every change behind a switch, off by default, until the user picks. With all switches
  off, the tree is byte-identical to before (`cmp` the dumps and the wood, as task 117
  did).
- Growth under 100 ms on the Mac (78 ms on the Windows PC today with round two's
  settings; the leaves' nudge apart costs 28 ms of it), within `MAX_WHOLE_SEGMENTS` and
  `MAX_CARDS`. Record the times and counts in this file.
- Lean, game-like code (`AGENTS.md`): flat data, fixed buffers, no allocation in the frame
  loop, literal names (the user reads English as a second language).
- Don't touch the bark's material (`tree_bark.goose`, the bark part of `TREE_WOOD_FRAG`):
  task 132 works there. The wood mesh's junctions (`tree_junctions.goose`) are shared:
  change them only if a new skeleton breaks them, and say so.
- Don't copy the oak's third-party data or the viewer's code into git; the measured
  numbers and our own scripts are fine.
- `scripts/test.sh ui` before each commit; all of `scripts/test.sh` before a push.
  Commit messages are one lean sentence with no body and no trailers. Push only when the
  user asks.
- Record each decision in `docs/decisions/rendering.md` and update
  `docs/architecture/rendering.md`.

## Acceptance criteria

- [x] `tools/tree_dump`'s skeleton measured by the same per-order measures as the oak, on
      a page beside it.
- [ ] An oak grown by our generator whose limbs, orders 2-3 and crown shape fall within
      the oak's measured ranges (count of big limbs, their length and rise, the angles
      off the parent, droop, path over chord, crown width against height). Each number
      out of range is listed with the reason.
- [ ] Its silhouettes beside the oak's skeleton from the front, the side and above read
      as the same kind of tree to the user.
- [ ] The maple retuned against its bare photo, with the same measures written down, and
      shown in the light tuner from the chair and from outside.
- [ ] The species differ by data alone: every new rule is shared, set per species in
      `Habit`, `Whole` and `Growth`. The maple and the oak, side by side, read as two
      different trees to the user.
- [ ] The "messy" look gone in the user's eye: a clear hierarchy, few crossing branches,
      and gaps between the big limbs.
- [ ] Times and counts recorded; growth under 100 ms on the Mac.
- [ ] The user has picked the settings; only then do they become the defaults.

## Steps 1 and 2: measuring tool and initial oak baseline (2026-11-29)

- Added `tools/tree_measure.py`, which reads `tools/tree_dump`'s `tree-*-whole.bin`
  with the exact per-order formulas of `build/notes/tree/oak-splat/src/analyze.py`,
  renders height- and framing-matched front/side/top views (orders 0–2 and all orders)
  beside the oak splat, and writes `build/notes/tree/skeleton-fit/index.html`.
- Added `trees::OAK_HABIT` and `trees::oak_whole` (`src/model3d/tree_whole.goose`,
  `Growth` all-off by default) tuned with existing parameters alone, and `--species`,
  `--preset`, `--seed`, and `--skeleton-only` flags to `tools/tree_dump.goose`.

Measured on Windows (`tools/tree_dump`, `-O2`, seed 11; seeds 7 and 19 match within a few
percent):

| Measure | Oak splat (ref) | Our oak (habit+whole) | Our oak (+grav 1, shed 0.3) | Current maple (cand. 5) |
|---|---|---|---|---|
| Growth time (ms) | – | 7.5 | 17.0 | 21.9 |
| Segments / cards | 10,673 nodes | 44,475 / 38,845 | 34,673 / 28,159 | 35,112 / 36,328 |
| Crown width X, Z / H | 1.24, 1.23 | 1.19, 1.18 | 1.23, 1.17 | 1.03, 0.76 |
| Lowest big limb / H | 0.20 (long) | 0.20 | 0.20 | 0.17 |
| Big limbs (≥ 0.15 H) | 22 | 22 | 22 | 12 |
| Limb length / H | 0.634 (0.22–1.03) | 0.459 (0.31–0.66) | 0.496 (0.31–0.66) | 0.403 (0.34–0.53) |
| Limb fork angle (°) | 88 (63–104) | 75 (68–101) | 83 (70–108) | 53 (27–70) |
| Limb start / end elev (°) | 6 / 21 | 13 / 43 | 6 / 31 | 38 / 44 |
| Limb chord elev (low/mid/high) | 0 / 15–35 / 35–50 | 10 / 9 / 26 | 0 / -5 / 16 | 30 / 35 / 75 |
| Limb path / chord | 1.39 (1.18–1.70) | 1.11 (1.05–1.18) | 1.11 (1.05–1.17) | 1.01 (1.00–1.01) |
| Limb continuation `r₁/r₀` | 0.95 (0.82–1.00) | 0.98 (0.96–0.99) | 0.98 (0.96–0.99) | 0.98 (0.96–0.99) |
| Order-2 length / H | 0.147 (0.07–0.51) | 0.135 (0.08–0.20) | 0.139 (0.08–0.20) | 0.175 (0.09–0.26) |
| Order-2 length / parent | 0.20 (0.08–0.57) | 0.28 (0.20–0.37) | 0.27 (0.20–0.36) | 0.43 (0.23–0.59) |
| Order-2 angle (°) | 82 (48–122) | 82 (57–106) | 81 (57–106) | 52 (40–67) |
| Order-2 droop (°) | 14 (-34–69) | 21 (-16–62) | 2 (-32–40) | -10 (-30–4) |
| Order-2 path / chord | 1.25 (1.06–1.62) | 1.09 (1.04–1.20) | 1.08 (1.04–1.16) | 1.02 (1.01–1.04) |

Structural gaps the existing rules cannot reach (both oak and maple show the same root
causes):
1. **No decurrent trunk handover / pipe-model taper:** `tip = 0.6` is hardcoded for the
   trunk and children take zero area from their parent, leaving a thick straight pole
   ending in a blunt stump (at 0.86 H oak, 0.65 H maple) instead of tapering down to
   0.42× by 0.46 H and 0.11× by 0.85 H.
2. **Hard ellipsoid truncation (`crown_ahead` / `inside_crown`):** sets limb arc length
   from straight-line ray distance and hard-breaks segments, capping limbs at ~0.50 H
   (p90 0.66 H) when crooked limbs need 0.63–1.03 H of path length to span the crown.
3. **No continuous random-walk crookedness:** even at `crook = 0.40, wave = 0.30` (7×
   maple's), `path/chord` saturates at 1.11 (limbs) / 1.08 (order 2) because uncorrelated
   per-step noise and single-plane `sin` cancel out (adding 1–3 elbows reaches only 1.13
   with sharp kinks). Maple limbs sit at 1.01.
4. **No length-proportional children or vigor hierarchy:** every limb spawns the fixed
   `h.children[1]` branches regardless of length (`18 (15–18)` oak, `12 (12–12)` maple)
   and siblings share a narrow band of length and radius share (`0.20–0.29` vs oak's
   `0.05–0.49`), creating a dense uniform bottlebrush halo with no gaps between major
   limbs.
5. **Limb climb-by-height & gravity suppressing order-2 droop:** a single `Habit.rise[1]`
   cannot let limbs leave near level at every height while climbing by height in the
   crown; and `gravity = 1` zeroes `Habit.sag` while `CORRECT_YOUNG = 0.85` removes 85%
   of the bend under 2.5 cm radius, dropping order-2 droop from +21° to +2° (oak +14°).
