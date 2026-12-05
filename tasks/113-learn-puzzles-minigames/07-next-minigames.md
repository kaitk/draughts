# 07: The next mini-games

Status: in-progress (2026-12-05: built and checked on Windows with both renderers; the Mac
and the tablet to check)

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
