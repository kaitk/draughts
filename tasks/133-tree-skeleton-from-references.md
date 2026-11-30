# 133: Tree skeletons measured against real trees, the oak first

Status: paused (parked 2026-11-29; all Step 3 `Growth` switches remain off by default)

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
2. The references are local and kept out of git, in `build/notes/` (on the Mac and the
   Windows PC; a machine without them asks the user). The oak's raw data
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
  skeleton, `tartu-maple-*.jpg`, the user's `user-maple-*.png`, and the three generated
  mature-maple references moved from Downloads: `old-maple-ref-1.png` full bare silhouette,
  `old-maple-ref-2.png` annotated winter branch-order diagram with opposite-branching inset,
  and `old-maple-ref-3.png` dark-background order-coloured skeleton). Round two's sheets in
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

## Step 3: core skeleton rules behind `trees::Growth` switches (2026-11-29)

Implemented all four shared skeleton rules in `src/model3d/tree_whole.goose` and
`src/model3d/tree_skeleton.goose` behind `trees::Growth` switches (all zero / off by
default, byte-identical verified against Step-2 baseline dumps for both oak and maple;
`tree_junctions` shaped wood mesh verified clean on maple at 17.2 ms):

1. **Decurrent trunk & pipe-model cross-section handover (`Growth.pipe`, `--pipe EXP,DEFLECT,TIP_FLOOR,LEN_POW`):**
   `apply_pipe_model` computes radii bottom-up by $r_{\text{before}}^p = r_{\text{after}}^p + \sum r_{\text{child}}^p$
   scaled to `w.girth` above the basal flare, keeping continuous `seg[i].rb == seg[i+1].ra`
   and seamless handover into codominant top limbs (no blunt pole). When `pipe.y > 0`,
   continuation segments deflect slightly away from heavy children proportional to their
   pipe share (natural decurrent Y-forks, keeping every child foot on its `attach` segment).
2. **Continuous correlated crookedness (`Growth.wander`, `--wander AMP,PERSIST,FLAT,DRIFT`):**
   Replaces uncorrelated white-noise `crook` + single-plane `wave` with a bounded
   AR(1)-correlated heading meander around the advancing limb axis (plus slow heading
   drift capped against backward U-turns, and a steadier lower trunk below `fork`),
   scaling with `Habit.crook[level]`. Eliminates spirals/pigtails while reaching oak's
   `path/chord = 1.39` (limbs) / `1.29` (order 2) and mild organic curve (`1.03`) on maple.
3. **Species crown profile, vigor hierarchy, length-proportional children & inter-limb clearing
   (`Growth.crown_profile`, `Growth.hierarchy`, `Growth.clear`):**
   - `crown_profile` replaces the symmetric ellipsoid and hard straight-ray chopping with
     a species height-vs-width profile (`peak_h`, `base_full`, `top_exp`), arc-length
     targeting (`arc_boost`) for crooked limbs, and soft outer-crown + ground-clearance
     guidance.
   - `hierarchy` adds skewed sibling vigor (`0.42 + 1.74 u²`), length-proportional child
     counts (respecting `paired` opposite branching on maple), outward bias on order-2+
     forks, and optional low-limb reach boost.
   - `clear_crowded` runs before `apply_pipe_model` to prune inward-pointing interior
     shoots, trunk-corridor invaders, and weaker order-2/3 branches contesting cells
     already claimed by stronger limbs or siblings, opening dark gaps between major limbs.
4. **Height-aware phototropism & calibrated young-wood gravity droop (`Growth.climb`, `Growth.droop`):**
   - `climb` ramps limb phototropism smoothly from low (`climb.x`) to high (`climb.y`) in
     the crown starting at `climb.z` along each limb.
   - `droop` fixes `bend_by_weight` so reaction-wood recovery applies to each segment's
     own local bend (rather than flipping child tips upward to undo parent limb sag), with
     separate fine-wood gravity scale (`droop.x`) and young/old reaction-wood recovery
     (`droop.y`, `droop.z`).

Measured on Windows (`tools/tree_dump`, `-O2`, seed 11 unless noted; `OAK_HABIT`/`oak_whole`
and `MAPLE_HABIT`/library `whole_tree` unchanged, differing only in `Growth` switches):

- Oak R1–R4 flags: `--gravity 1 --shed 0.25,0.4 --pipe 2.45,0.5,0,1 --wander 3.8,0.52,0.25,0.30 --crown-profile 1.18,0.28,0.88,0.65 --hierarchy 0.85,1.0,0.55,0.12 --clear 0.65,0.060,0.028,0.10 --climb 0.08,0.95,0.20,0.0 --droop 4.0,0.20,0.88,0.25`
- Maple R1–R4 flags: `--preset plates --pipe 2.2,0.40,0,1 --wander 3.2,0.62,0.25,0.18 --crown-profile 1.00,0.58,0.35,0.95 --hierarchy 0.35,1.0,0.35,0.0 --clear 0.45,0.055,0.025,0.07 --climb 0.30,0.72,0.22,0.35 --droop 1.5,0.45,0.80,0.15`

| Measure | Oak splat (ref) | Oak R1 (pipe) | Oak R1+R2 (+wander) | Oak R1–R3 (+prof/hier/clr) | Oak R1–R4 (s11 / s7 / s19) | Maple R1–R4 | Maple base (cand. 5) |
|---|---|---|---|---|---|---|---|
| Growth time (ms) | – | 11.4 | 10.5 | 12.0 | 15.5 / 14.9 / 12.9 | 16.3 | 21.9 |
| Segments / cards | 10,673 nodes | 44,475 / 38,845 | 43,985 / 34,214 | 15,632 / 12,302 | 15,005 / 12,030 | 13,837 / 13,623 | 35,112 / 36,328 |
| Trunk `r@0.45H` / tip | 0.42 / 0.11@0.85H | 0.66 / 0.19@0.87H | 0.59 / 0.20@0.80H | 0.35 / 0.10@0.80H | 0.36 / 0.11@0.80H | 0.45 / 0.12@0.70H | 0.55 / 0.46@0.65H |
| Crown width X, Z / H | 1.24, 1.23 | 1.20, 1.17 | 0.99, 1.10 | 1.34, 1.39 | 1.32, 1.41 | 1.08, 0.85 | 1.03, 0.76 |
| Limb length / H | 0.634 (0.22–1.03) | 0.462 (0.31–0.66) | 0.527 (0.31–0.62) | 0.541 (0.26–0.91) | 0.541 (0.26–0.91) / s7 0.542 (0.43–1.00) | 0.466 (0.30–0.60) | 0.403 (0.34–0.53) |
| Limb fork angle (°) | 88 (63–104) | 76 | 73 | 75 | 77 / s7 92 / s19 81 | 49 (36–54) | 53 (27–70) |
| Limb chord elev (lo/mid/hi) | 0 / 15–35 / 35–50 | 6 / 17 / 25 | 14 / 9 / 16 | 15 / 18 / 25 | 15/21/30 (s7 -1/12/28, s19 19/22/45) | 43 / 53 / 69 | 30 / 35 / 75 |
| Limb path / chord | 1.39 (1.18–1.70) | 1.11 | 1.31 | 1.34 | 1.39 (1.26–1.64) | 1.03 (1.01–1.06) | 1.01 (1.00–1.01) |
| Limb share (`r²/R²`) | 0.26 (0.03–0.48) | 0.17 (0.07–0.58) | 0.16 (0.08–0.49) | 0.19 (0.05–0.73) | 0.20 (0.04–0.58) | 0.31 (0.07–0.79) | 0.21 (0.18–0.26) |
| Limb continuation `r₁/r₀` | 0.95 (0.82–1.00) | 0.94 | 0.95 | 0.93 | 0.94 (0.78–0.98) | 0.95 (0.69–0.99) | 0.98 (0.96–0.99) |
| Order-2 count (`r2`) | 156 | 389 | 395 | 191 | 176 (s7 192, s19 149) | 72 | 141 |
| Order-2 length / parent | 0.20 (0.08–0.57) | 0.28 (0.20–0.37) | 0.27 (0.20–0.33) | 0.23 (0.13–0.49) | 0.25 (0.13–0.49) | 0.44 (0.26–0.63) | 0.43 (0.23–0.59) |
| Order-2 droop (°) | 14 (-34–69) | 24 | 18 | 22 | 12 (-27–55) | 0 (-19–14) | -10 (-30–4) |
| Order-2 path / chord | 1.25 (1.06–1.62) | 1.10 | 1.30 | 1.31 | 1.29 (1.16–1.44) | 1.02 (1.01–1.04) | 1.02 (1.01–1.04) |

Comparison page updated at `build/notes/tree/skeleton-fit/index.html`. Ready for Step 4
(retuning `MAPLE_HABIT` / maple `Whole` against the bare photo and reviewing in `light_tune`
from `--view table-window` and outside).

### Step 3b: visual architecture fixes after side-by-side review (2026-11-29)

Visual review of `Side (all orders)` against the oak splat and mature Norway maple photos
caught four structural defects from chasing 1D statistics: jagged lightning-bolt segment
zig-zags, diving/crossing limbs and bald sectors on some seeds, an interior green/teal twig
fuzzball around the lower trunk, and an upright sparse broom look on the maple instead of
a mature multi-stem rounded dome.

Refined the same `Growth` switches (all still off by default, byte-identical verified;
`tree_junctions` shaped wood mesh verified on the codominant maple at 15.0 ms):
- **Smooth multi-harmonic curvature (`Growth.wander`)**: replaced raw per-step random
  heading jumps with smooth low/mid-frequency 3D curve modes, capped per-segment turn
  (`wander.w`), and ground-dive / trunk-tilt guards so wood bends organically without kinks.
- **Sympodial Y-forking & lateral bough fanning (`Growth.hierarchy`)**: main limbs now
  split into 1–2 acute Y-fork boughs (32–48°) with matching reach while side branches fan
  laterally/outward (`hierarchy.z`) into layered horizontal boughs (no downward spikes);
  main-limb vigor stays coherent across sectors (no bald holes).
- **Codominant crown split (`Growth.pipe.z >= 2`)**: lets a short clean trunk (~0.24–0.26 H)
  divide cleanly into `z` heavy ascending codominant stems (tight V-crotches, pipe model
  giving each stem ~50–65% of trunk thickness) that arch into a broad rounded dome for a
  mature Norway maple, while capping trunk fork deflection on single-leader oaks.
- **Clean interior & outer-shell twigs (`Growth.clear.x`)**: lifts order-2 start off limb
  collars near the trunk and keeps fine order-3/4 twigs on the outer crown shell so inner
  structural wood and dark gaps read clearly.

Measured on Windows (`tools/tree_dump`, `-O2`, flags only, `OAK_HABIT`/`MAPLE_HABIT` unchanged):
- Oak v4 flags: `--gravity 1 --shed 0.25,0.4 --pipe 2.45,0.80,0,1 --wander 3.1,0.85,0.35,0.36 --crown-profile 1.08,0.34,0.82,0.50 --hierarchy 0.78,1.0,0.85,0.12 --clear 0.80,0.055,0.025,0.10 --climb 0.06,0.70,0.22,0.0 --droop 3.5,0.22,0.88,0.20`
- Maple v4 flags (mature 7-stem codominant dome): `--preset plates --pipe 2.2,0.45,7,1 --wander 6.5,0.55,0.35,0.24 --crown-profile 1.02,0.48,0.68,0.48 --hierarchy 0.45,1.0,0.85,0.0 --clear 0.22,0.022,0.010,0.04 --climb -0.04,0.08,0.40,0.05 --droop 1.6,0.42,0.80,0.15`

| Measure | Oak splat (ref) | Oak v4 (seed 11) | Oak v4 (seed 7) | Maple v4 (codom 7) | Maple base (cand. 5) |
|---|---|---|---|---|---|
| Growth time (ms) | – | 15.4 | 14.2 | 19.7 | 21.9 |
| Segments / cards | 10,673 nodes | 13,625 / 12,333 | 12,198 / 10,278 | 15,370 / 14,976 | 35,112 / 36,328 |
| Trunk tip / first big limb | 0.88H / 0.20H | 0.83H / 0.20H | 0.76H / 0.19H | 0.26H / 0.19H | 0.65H / 0.17H |
| Crown width X, Z / H | 1.24, 1.23 | 1.51, 1.39 | 1.23, 1.40 | 1.20, 1.10 | 1.03, 0.76 |
| Limb count / length / H | 22 / 0.634 (0.22–1.03) | 22 / 0.596 (0.33–0.78) | 22 / 0.520 (0.38–0.74) | 7 / 0.595 (0.51–0.67) | 12 / 0.403 (0.34–0.53) |
| Limb fork angle (°) | 88 (63–104) | 81 (57–90) | 68 (54–94) | 33 (23–46) | 53 (27–70) |
| Limb chord elev (lo/mid/hi) | 0 / 15–35 / 35–50 | 22 / 17 / 29 | -5 / 27 / 40 | 45 (codom dome) | 30 / 35 / 75 |
| Limb path / chord & bow | 1.39 / 0.18 | 1.18 / 0.20 | 1.14 / 0.15 | 1.03 / 0.10 | 1.01 / 0.04 |
| Limb share / continuation | 0.26 / 0.95 | 0.29 / 0.91 | 0.23 / 0.93 | 0.38 / 0.92 | 0.21 / 0.98 |
| Order-2 count (`r2`) / droop | 156 / +14° | 195 / +16° | 211 / +13° | 70 / +6° | 141 / -10° |
| Order-2 length / parent | 0.20 (0.08–0.57) | 0.29 (0.16–0.52) | 0.26 (0.14–0.47) | 0.41 (0.21–0.68) | 0.43 (0.23–0.59) |

Updated comparison page at `build/notes/tree/skeleton-fit/index.html`.

### Verdict and parking note (2026-11-29)

Parked after reviewing the v4 comparison side-by-side (`build/notes/tree/skeleton-fit/index.html`):
- **Oak still does not match the splat reference:** real oak order-2 (yellow) branches are
  much thicker and heavier than ours; clearing the interior created an unnatural empty
  donut/ring around the trunk in the top view; and the trunk and order-1 limbs are far too
  smooth/non-curvy compared to the real oak's gnarled twists.
- **Maple still reads odd:** the mature codominant attempt looks awkward compared to real
  old Norway maples (short trunk forking into heavy ascending stems under a lush, broad,
  rounded golden dome).
- **For any followup:** all Step 3 `Growth` switches remain off by default so the app is
  untouched and byte-identical to candidate 5. Look at the three moved mature-maple
  references in `build/notes/tree/photos/`:
  - `old-maple-ref-1.png` — full bare mature Norway maple silhouette (sturdy flared trunk
    tapering gradually through the crown, broad rounded-oval dome of arching limbs and fine
    opposite outer twigs, no empty centre ring).
  - `old-maple-ref-2.png` — annotated winter branch-order diagram (primary, secondary,
    tertiary, twigs, and opposite-branching inset on sinuous old-bark limbs).
  - `old-maple-ref-3.png` — dark-background order-coloured skeleton diagram in the same
    palette as `tools/tree_measure.py` (trunk tapering to ~0.75 H, wide low limbs and
    steeper upper limbs curving outward and up with balanced Y-forking and even crown fill).
  Reconsider whether patching Weber-Penn rod-plus-children can reach real broadleaf
  architecture vs a different growth model (such as space colonization / self-organizing
  buds).
