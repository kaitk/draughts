# 07: The next mini-games

Status: todo, after 04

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

- [ ] Each game's rules pure and headless, with tests
- [ ] The computer playing each at its levels
- [ ] The endgame claims checked by our own search, the numbers recorded here
- [ ] Checked on the Mac and the tablet
- [ ] `docs/decisions/` and `docs/architecture/` updated
