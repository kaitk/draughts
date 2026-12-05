# 07: The next mini-games

Status: todo, after 04

Hare and hounds, Mini draughts on 6×6, Catch the king, and Winning a won position, as
[concept.md](concept.md) gives them, soon after the first set: both sides of each where
they differ. Hare and hounds needs captures off and is small enough to solve whole, the
computer's hounds slipping at easy; Mini draughts needs a 6×6 board in the rules, the
flat and 3D boards and the computer; Catch the king's claims (four kings against one on
10×10, three on 8×8 within the 15-move count) are checked by our own search before the
game says so.

## Acceptance criteria

- [ ] Each game's rules pure and headless, with tests
- [ ] The computer playing each at its levels
- [ ] The endgame claims checked by our own search, the numbers recorded here
- [ ] Checked on the Mac and the tablet
- [ ] `docs/decisions/` and `docs/architecture/` updated
