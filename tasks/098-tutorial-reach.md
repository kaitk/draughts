# 098: How to play within reach while learning

Status: in-progress

A tester took the game for checkers, and once they saw it wasn't, found How to play only
in settings and the library: home's row had gone when they answered "I know how" or began
a game. They were also unsure how a king jumps on in a multi-capture, which the tutorial
didn't show.

Home's How to play now stays for a player still learning, a row of its own under Continue
or Replay, until they finish a tutorial in any draughts, win a game against the computer,
or solve the half of Learn that opens the other themes (`shell::past_basics`). "I know
how" only skips the tutorial offered then; `how_to_play = known` is no longer read, and a
win is kept as `won = yes`. A new step, Kings jump on too (`W:WKa1:Bc3,f4`), follows Kings
take from afar in every draughts: the king takes c3 and must land on e5, the one square
from which it takes f4.

The tutorial gained back a step, and its Estonian was rewritten with the user as plain
prose for children (`agents/writing.md`): *võtma* for a capture, *löök* for a shot, a side
in the singular in a sentence. Gemini's passes kept nearly every stiff line; the user's
corrections did the work.

## Acceptance criteria

- [x] How to play shows under Continue while a game is kept, first and lit without one,
  and goes once a tutorial is done, a game against the computer won, or half of Learn
  solved in any draughts (`test/shell/tutorial`).
- [x] The king's multi-capture step in all three draughts, its only moves through e5
  (`test/shell/tutorial`); its strings in English and Estonian, the Estonian checked by
  Gemini (kept as written).
- [x] Every layout fits the four rows (`test/shell/sizes`, "home, still learning"); the
  iPad's smallest window has a fifth row under 88 dp, as its compact rows were accepted.
- [x] Back a step in every layout (`test/shell/sizes`, "how to play"; `test/shell/tutorial`).
- [x] Checked on the Mac: home's rows, the king step, back a step at tablet, phone
  portrait, and phone landscape sizes, flat and 3D.
- [x] Checked on the tablet (2026-12-08).

## On the tablet (2026-12-08)

The Galaxy Tab A11+, the test build `io.github.kaitk.draughts.test` on Goose v2026.6, from main `0226549c` and `b5f7dd62`. Home now reaches How to play through Learn's row (task 113/05),
second under New game in landscape and in portrait, every row fitting under the board in
portrait. In How to play (International, 10 steps), the first step played with its lit
moves; "Kings keep jumping": the king on a1 pulsing, the stop on e5 its only square over
c3, its landings past f4 lit beyond, then "Two pieces taken by a king."; Previous went
back from Win to it. Learn's row was not lit for this test player, who was never asked
whether they know how to play (`resume.learn` needs `first_start_done`).
