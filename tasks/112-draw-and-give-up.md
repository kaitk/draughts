# 112: Offer a draw and give up

Status: in progress

Testers asked for an "offer draw" option and a way to give up. A kings-only ending runs
its rules' count to the end, 25 moves each in International and up to 60 in Russian
and Brazilian, which drags. Start over already cancels a lost game, but it counts for
nothing, so a loss can be dodged and never reaches the rating.

The chosen takes are folded into `prototypes/game.html` (`?view=kings|no|asked|giveup|lost|drawn`,
`&friend=1`); the page of takes, `game-draw.html`, is in git history (`git log -- prototypes/game-draw.html`).

## Plan

- **The draw tile** shows while both sides have a king, otherwise not at all, with start
  over (in portrait the bar's fourth tile).
  - Against the computer, "Offer draw": the computer answers at once from its last search
    score. It accepts when it isn't winning, backed by a check on the material for the
    kings' endings the score misjudges (two kings against one looks won and is a draw).
    A refusal is a card in the middle, as the end's are, over an undimmed board: the
    handshake crossed out, "No draw", "The computer wants to play on."
    (Estonian "Arvuti tahab edasi mängida.") with the computer's icon in place of "The
    computer" (`refused.note = @ wants to play on.`, a marker each language puts where
    its grammar wants; a small `gui` helper lays the text and `glyph_icon` out on one
    line, and the draw card's `note_break` counts the icon as a word), and Continue
    alone. The tile
    then stays dim for 5 moves before it can be asked again, so tapping until yes
    doesn't work. (The tile answering itself and a line under whose turn were the other
    takes.)
  - In a friend's game, "Draw" ends the game at once with no second player's say. Undo
    takes it back like any other ending. Asking the other player first would be a lot of
    code for a corner case.
- **The computer offers a draw** when its search sees a dead draw with kings on both
  sides: a card in the middle over an undimmed board, as the refusal's, with Draw or Play
  on. It offers once a game: Play on says the player wants to win, so it never asks again
  (the player can still offer).
- **An agreed draw** ends like a rules draw: the draw's card with "Agreed", ½ for the
  rating, the skill unchanged, a line in the history.
- **Giving up** goes through start over, so there's no new tile: from the child's 5th move in
  a game against the computer, start over asks "Give up this game?". Give up counts as a
  loss (history, rating, the skill adapts down) and shows the win's card for the
  computer, "White gave up", with back and play again. Before that, and in a friend's
  game, start over stays free as now. This replaces "a game started over before
  it ends doesn't count" (`docs/architecture/ai.md`, "Skill").

## Acceptance criteria

- [x] The takes chosen in the prototype (2026-11-22): the tile with start over, the
      refusal and the computer's offer as cards in the middle, the crossed handshake,
      the computer's icon in the refusal's line
- [x] The page folded into `game.html` once built
- [x] The decisions recorded in `docs/decisions/ai.md` (giving up, the computer's
      answer) and `docs/decisions/rules.md` (a draw agreed, with no arbiter's count),
      and `docs/architecture/` updated to match
- [x] The computer's answer and its own offer as pure functions over the position and
      score, tested headless on kings' endings it must accept or decline
- [x] The tile, the offer, the give-up card, and the end's cards built, their strings
      in `strings/en.txt` and `strings/et.txt`
- [x] A game given up and a draw agreed counted once in the results and the rating,
      and not again after undo and a second ending
- [x] Checked on the Mac and the tablet in both orientations (the tablet 2026-12-08)

## Built (2026-11-22)

- `src/ai/offer.goose`: `offer::dead_draw`, `accepts_draw` (declines from half a man
  ahead), `offers_draw` (a dead draw, or only kings within a fifth of a man);
  `test/ai/offer.goose` in each draughts. The game keeps `Game.ended_by`, the refusal's
  ply, the offer, and the last score, saved with it (`shell::Saved` version 5, 4 and 3
  read). `test/shell/draw_offer.goose` drives it through the shell: the rating, skill,
  and history count an agreed draw and a give-up once, not again after undo.
- The way out with the draw tile: two over two in landscape (touch and desktop alike, in
  the column's room, so nothing under it moves), the bar's fourth in portrait, an icon
  after back in the compact bar. `test/shell/sizes` lays out the tile, the three middle
  cards, and the given-up card at every size in both languages: all in place.
- `--card refused|offer|give-up|gave-up|agreed` shoots the cards.
- Checked on the Mac (2026-11-22), flat and 3D: the tile at 2560×1600 desktop, 1920×1200
  tablet landscape, 1200×1920 portrait, and narrow windows; every card in English
  landscape and Estonian portrait. Words shrink a face to fit in a few half-width tiles:
  "Alusta uuesti" beside "Paku viiki" in landscape, "Offer draw" in a 1100×700 window,
  "Mängin edasi" on the give-up card in portrait. The compact bar's icon wasn't reached
  on the Mac (the window doesn't go that small).


## On the tablet (2026-12-08)

The Galaxy Tab A11+, the test build `io.github.kaitk.draughts.test` on Goose v2026.6, from main `0226549c` and `b5f7dd62`, Russian against the computer from `--fen` positions with
kings on both sides, driven with taps. Portrait: Offer draw the bar's fourth tile; after
the computer had searched (four kings against one), the offer refused, the card with the
crossed handshake, "No draw", the computer's icon and "wants to play on.", Continue
alone, the tile dimmed; the computer's own offer ("Draw?", Draw, Play on); the give-up
question and the given-up end ("Black wins", "White gave up"). Landscape: the tile two
over two with start over, the refusal and offer cards, Draw on the offer ending in
"Draw, Agreed", the give-up question.

Found, not changed (each changes what a player meets, so the user's call):

- **An offer judged on a score never searched.** `game::answer` keeps `gm.score` only
  when the reply was searched (`ai::search_score`: no search with one legal move), and a
  game set up from a position starts at 0. So from `--fen` with four black kings
  against two, the computer accepted Offer draw before its first move, and after a forced
  capture (its only move) left four kings against one, it offered a draw itself. In play
  this can come up from play from here or a game whose first reply is forced. A fix: offer
  and accept on the score only when one was searched since the position was set, else on
  `dead_draw` alone.
- **Undo after an agreed draw with no move played** (the same `--fen` start) does
  nothing, though the tile is lit.
- **The end's two pieces over the eye** in landscape: after an agreed draw the right
  panel's pair of pieces runs into the lookout's eye beside it (`panel.goose`, the column
  layout's `p.spot` narrowed by the eye only for one piece). Hiding the eye once the game
  has ended, or the pair narrower, would clear it.

## Fixed (2026-12-08)

The three found on the tablet, and two the Windows tester found, on main, checked on
Windows with the gfx build (`--fen`, `--card`, `--keys`, screenshots) and in
`test/shell/draw_offer` and `test/ai/offer`; not yet on the tablet.

- **A score never searched**: `Game.score` is `offer::NO_SCORE` from a game's start,
  start over, and play from here, and after a reply the computer didn't search (its only
  move); then `accepts_draw` and `offers_draw` go by `dead_draw` alone. A score kept
  across undo still answers. Rejected: a short search for the answer, which waits on the
  worker (`docs/decisions/ai.md`). On Windows from `W:WKc1,Kh2:BKa7,Kb8,Kd8,Kf8` Offer
  draw before the computer's first move is refused; after its forced capture from
  `B:WKc3,Kh2:BKa7,Kb8,Kb2,Ke5` (four kings against one) no offer shows.
- **Undo after a draw agreed before a move**: undo move dims once the game has ended
  with nothing take back would take (`game::can_take_back`), as it is dimmed at a
  mini-game's end; after a clock ran out too, where undo already did nothing. After an end
  with moves to take back it stays lit and takes them back, as before.
- **The pair over the eye**: the landscape panel keeps the eye and makes room beside it
  for the draw's pair, smaller where the room is short (`column_play`), as the rest of the
  panel stays and dims at an end rather than going. Clear at 1920×1200 (3D), 1280×800 and
  1100×700 (flat).
- **The first key on a card in the middle** (Give up?, No draw, Draw?) went to the side
  panel's back, and Enter left the game: the lit answer is now the screen's primary
  (`gui::mark_primary`, as the board, the sheet, and home's Continue are), so it is Keep
  playing, Continue, and Draw. The end's cards (win, draw, given up) have none and still
  give the first key to the panel's back, which goes home as their own back does: left.
- **A stray key accepted the computer's offer**: with Draw lit, a first Enter or a
  gamepad's A agreed the draw. Play on is lit on the Draw? card instead, as Keep playing is
  on the give-up card; No draw has Continue alone. On Windows (flat, 1280×800) from
  `W:WKc1,Kh2:BKa7,Kb8,Kd8,Kf8` with `--card offer`: `--keys down` rings Play on, lit;
  `--keys enter` closes the card and play goes on, the cursor on the board.
- **The given-up card's piece** is the winner's king in the board's own king look, a
  stack on the 3D board and a crown on the flat one, as each board's kings are; not a
  slip, left.

## The fixes on the tablet (2026-12-08)

The Galaxy Tab A11+, the test build from main `c939dbf2` (1.0.0, Goose v2026.6), Russian
against the computer. Landscape: from `W:WKc1,Kh2:BKa7,Kb8,Kd8,Kf8` Offer draw before the
computer's first move was refused ("No draw", the tile dimmed); from
`B:WKc3,Kh2:BKa7,Kb8,Kb2,Ke5` the computer's forced capture (b2:d4) left four kings
against one with no offer shown, and Offer draw then was refused too; `--card agreed` on
the flat and the 3D board: the right panel's pair of pieces beside the eye, clear of it,
and undo move dimmed with no move to take back. Portrait: the agreed draw on the 3D board
(the pair and "Draw" in the bar, undo dimmed) and the first position's offer refused. The
card focus fix needs keys and wasn't checked here.
