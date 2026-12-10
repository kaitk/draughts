# 07: The next mini-games

Status: in-progress (2026-12-05: built and checked on Windows with both renderers;
2026-12-08: checked on the tablet; the Mac to check)

Hare and hounds, Mini draughts on 6×6, Catch the king, and Two ahead, as
[concept.md](concept.md) gives them, soon after the first set: both sides of each where
they differ. Hare and hounds needs captures off and is small enough to solve whole, the
computer's hounds slipping at easy; Mini draughts needs a 6×6 board in the rules, the
flat and 3D boards and the computer; Catch the king's claims (four kings against one on
10×10, three on 8×8 within the 15-move count) are checked by our own search before the
game says so.

## The way in

Rows of `rules::VARIANTS` as 04's ([03](03-code-review.md#report)): a `captures` flag
that `generate` skips captures by (`rules.goose:382-387`); a crowning of none for the
hounds; 6×6 rows from `make_variant(6, 2, ...)`, with a 6×6 branch in `make_weights`
(`eval.goose:44`) and the draw counts by `base`. The boards are parametric in `n`; 6×6
is checked on screen. Hare and hounds' solved table is its own; Catch the king's and Two
ahead's starts join 04's table. Records the new fields in `docs/decisions/rules.md`.

## Acceptance criteria

- [x] Each game's rules pure and headless, with tests
- [x] The computer playing each at its levels
- [x] The endgame claims checked by our own search, the numbers recorded here
- [ ] Checked on the Mac and the tablet
- [x] `docs/decisions/` and `docs/architecture/` updated

## Done (2026-12-05)

Rules (`test/rules/minigames`): Hare and hounds, Catch the king and Two ahead are goals,
Mini draughts a 6×6 row per draughts; `Variant` gained `captures`, `start_kings` and
`road`. Mini draughts' perft at depth 10 agrees with `test/perft.py`'s (Russian 361,986,
International and Brazilian 329,982), and `scripts/test.sh` now checks it and compares
random games on 6×6 (about 920 positions each, none differ).

The numbers, from `test/ai/hare`, `test/ai/catch` and `test/ai/two_ahead` (seeds as
there, at -O2 on the PC):

- Hare and hounds solved: from every hare start the hounds win in 44 plies; about 1.8
  million positions, solved in about a second through TinyCC. The hounds' wins out of
  10 against the solved hare and the computer's at easy, medium and hard: easy 0, 1, 0,
  0; medium 0, 5, 1, 1; hard 10, 10, 10, 10 (after the colours turned round, below;
  before, easy 0, 2, 0, 0 and medium 1, 8, 5, 1: the same game mirrored, the seeds'
  slips falling elsewhere).
- Catch the king on 8×8, three kings against one: the start (Ka1, Kc1, Ke1 against Kf8)
  wins in 21 plies, 11 of the kings' moves, inside the 15-move count, in Russian and
  Brazilian; the longest win in the table is 25 plies. Hard's kings win against every
  level in 15 to 21 plies; easy and medium against themselves draw by the count.
- Catch the king on 10×10, four kings against one: a deep search (2 million nodes)
  proves a win in 9 plies from the start (K47 to K50 against K23); hard's kings win in 9
  to 27 plies against every level.
- Two ahead: hard against itself wins every game for the side ahead (13 plies on 8×8, 19
  to 31 on 10×10); medium 2 of 3 in each draughts; at easy the side behind wins 7 of 9.

On screen (Windows, gfx and ngfx, 1280×800 and 800×1280): the list with all eight, the
setup's named sides, Hare and hounds and Catch the king in play, Mini draughts on the flat
and the 3D board (the boards are sized by the row: no new asset), and the end card. The
tablet was not attached; the Mac not checked.

## The pieces (2026-12-05)

The hounds are black and the hare white, the game turned round: the hounds on b8, d8, f8
and h8, the hare on e1, the hare still first, now as white (`docs/decisions/rules.md`).
The hare is a white piece with the players' hare badge's animal on its face in the
crown's place, on the flat and 3D boards of both renderers, on the panel and the end
card, and the game's icon in the list, setup and panel is the same hare (`gui::HARE`);
the hounds are black men with a howling wolf's head in the crown's color
(`assets/badges/wolf.svg`, traced with potrace from the user's drawing, the gold head
with the smooth, toothless mouth; named in `badges::piece_icon_svg`,
`docs/decisions/rendering.md`). Checked on Windows, gfx and ngfx, flat and 3D, 1280×800
and 800×1280, in play and at the end card (the wolf at 1280×800); the Mac and the tablet
not yet.

## Mini draughts in Russian only (2026-12-05)

The user's choice: Mini draughts plays Russian's 6×6 rules whatever draughts the player
last chose, so its setup has no draughts choice (as Hare and hounds) and the list shows
its Russian best. The International and Brazilian 6×6 rows stay in `rules::VARIANTS`,
unused by the app, still checked by perft and the rules' tests.

## Every level beatable (2026-12-05)

The user's rule: on both sides of every mini-game, a strong player beats the computer at
every level. Measured with `tools/minimatch.goose` (`build/minimatch GAME DRAUGHTS 10`):
the strong player plays the solved moves where there is a table (Hare and hounds, Catch
the king on 8×8), else searches at skill 100 with 3 million nodes, no overlooks; the
computer plays each level at its start and its top (easy 8 and 30, medium 40 and 60, hard
90 and 100), as a player's games may have moved it. Ten games a cell, the strong player's
wins (W) and, where the goal is a draw, draws (D).

Before, the strong player won every game at easy, and at medium but in two places (below);
at hard it could not win:

- Hare and hounds, as the hare: 0 at hard and at medium's top (the hounds read the table).
- Catch the king on 8×8, as the lone king: no draw held at hard, 7 of 10 at medium's top.
- Catch the king on 10×10, as the lone king: 1 draw at hard, none at medium's top.
- Two ahead on 8×8, as the side behind: 0 at hard, 1 at medium.
- King's chase as the men, Fewer men with one row, and Mini draughts: 0 at hard's top
  (100), the game a draw with best play.

The change (`docs/decisions/ai.md`, "Every level beatable"): a mini-game plays at most at
skill 80 (`ai::MINI_TOP`), Two ahead on 8×8 at most at 65 (`AHEAD_TOP`); a level reads a
solved table only for ends within its sight past the search, skill less 68 (hard 12, the
rest none), else values the position as it stands. Hard against the strong player, before
(hard's start, 90 / its top, 100) → after (both play at 80, or 65):

| Game | The strong player as | International | Brazilian | Russian |
| --- | --- | --- | --- | --- |
| Race to king | white / black | 7/7 → 10, 6/6 → 10 | 8/7 → 10, 8/8 → 10 | 6/5 → 10, 5/4 → 7 |
| King's chase | the men / the king | 2/0 → 4, 5/5 → 8 | 2/0 → 2, 6/2 → 4 | 2/0 → 2, 6/2 → 4 |
| Give-away | white / black | 5/5 → 9, 9/7 → 10 | 6/5 → 10, 7/8 → 9 | 9/9 → 9, 8/8 → 9 |
| Fewer men, 1 row | white / black | 3/2 → 4, 3/3 → 5 | 0/0 → 3, 0/0 → 2 | 0/0 → 2, 1/0 → 2 |
| Fewer men, 2 rows | white / black | 2/2 → 5, 2/2 → 5 | 0/0 → 4, 2/2 → 5 | 1/1 → 6, 4/4 → 6 |
| Fewer men, 3 rows | white / black | 3/3 → 7, 6/6 → (not measured at 80) | (10×10 only) | |
| Hare and hounds | the hare / the hounds | 0/0 → 2, 10/10 → 10 (one table for every draughts) | | |
| Mini draughts | white / black | 0/0 → 1, 1/0 → 5 | 0/0 → 1, 1/0 → 5 | 0/0 → 3, 0/2 → 2 (since played in Russian only) |
| Catch the king | the kings / the lone king (D) | 10 → 10, D 1/1 → 0 | 10 → 10, D 0/0 → 2 | 10 → 10, D 0/0 → 2 |
| Two ahead | ahead / behind | 10 → 10, 2/2 → 2 | 10 → 10, 0/0 → 6 of 30 | 10 → 10, 0/0 → 3 of 30 |

Easy and medium are as before in every game but the two with tables, whose easier levels
no longer read them: the strong hare wins 10 of 10 at easy and medium (before 10, and 0
at medium's top), the strong lone king holds 10 of 10 on 8×8 (before 10, 7 at medium's
top). Two ahead on 8×8 as the side behind at medium: 3 and 1 of 10 at its start (40),
1 and 1 at its top, as before.

Hard stays clearly stronger than medium: hard against medium's start (40), ten games a
side in Brazilian, hard won 10 of 10 at Race to king, Give-away and Hare and hounds on
both sides, 7 to 9 at King's chase and Mini draughts, 5 and 9 at Fewer men's one row (the
rest drawn), and 9 of 10 at Catch the king's kings; Two ahead's side ahead at hard (65)
beat medium's side behind 9 of 10, and medium's side ahead won 6 of 10 against hard's
side behind, the game being two men up. Medium's kings, which no longer read the table,
catch no lone king on 8×8.

Still not beatable: **Catch the king on 10×10, as the lone king**. The start is a win in 9
plies that every level from about 30 finds with the search alone (no table there): the
strong lone king held 0 of 10 at hard (80) and at medium's top, 3 of 10 at medium's start,
2 of 10 at easy's top. Making it beatable needs hard no stronger than easy's top there, or
another start: the user's call. And the lone king's goal is a draw, which the bests don't
count (they keep a win only), so its best line says "Not won yet" whatever it holds.

## On the tablet (2026-12-08)

The Galaxy Tab A11+, the test build `io.github.kaitk.draughts.test` on Goose v2026.6, from main `0226549c` and, after the 3D marks fix, `b5f7dd62`. Hare and hounds' setup (the hare piece with the hare, the
hounds black with the gold wolf's head) and a game as the hounds against hard, the hare
moving first, on the flat board; the hare and the hounds on the 3D board; Mini draughts
on the 3D board, 6 × 6 inside the board's frame; Catch the king on 8 × 8 to its end card
(04's note). Nothing wrong found. The Mac is still to check.
