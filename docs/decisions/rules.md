# Rules decisions

The decisions behind the rules engine, dated, with their reasons. How it works now:
[Architecture: Rules](../architecture/rules.md).

## Variants

Russian draughts on 8×8 and International on 10×10 come first, as the two played in
Estonia; English checkers, rarely played there, comes last, built in the engine and
checked by perft but not offered in the app.

The variant is data (`rules::Variant`), not code per variant, so a new one is a row of
fields and Brazilian is International's rules on 8×8.

A row names the draughts it plays under, `Variant.base` (2026-12-05, task 113), and the
draw counts switch on it, not on the position's row: a mini-game's row plays under a
draughts' rules and draws as it does. `VARIANT_COUNT` stays the number of draughts, which
sizes the player's tables. Rejected: switching on the row, which would leave every new
row silently without its draughts' draw counts.

International's crowning follows FMJD's Official Rules (Annex 1), art. 3.5 and 4.15: a
man that passes over the far row during a capture and ends elsewhere stays a man.

The majority rule's piece that can take fewer than another has no move, and
`rules::can_take_from` tells it from a piece with no capture, so the board can say why
a child's tap does nothing. Checked on the board with several capturing pieces, equal and
unequal, a king and a man, and captures through a shared first stop, in International,
Brazilian, and Russian (2026-11-09, `test/board/several`).

## Representation

Bitboards with ghost bits: one bit per dark square, with an unused bit before each odd
row, so every diagonal step is a fixed shift and a step off the board lands on a ghost bit
or outside the mask. Positions are values, so undo is a stack of them.

`rules::generate` fills a buffer the caller owns (`rules::Moves`, 512 moves), so
generating allocates nothing.

A move carries no stops (2026-11-14): `rules::Move` is its ends, the pieces it takes, and
whether it crowns, 16 bytes; the stops are a `rules::Way` that only the board asks for
(`ways`, `way_of`). At 64 bytes with 34 stops inline, the computer's frames took 2 MB;
perft went from 16.7 M to 44.7 M positions a second in International, with the same
counts. `MAX_MOVES` stays 512: a search found a position with 407 moves
(`test/rules/most_moves`). Rejected: stops encoded compactly in the move (still 25
bytes), and a stops query per square for every move generated.

## Draws

A game is drawn at once when a rule's count ends; nobody claims it, since an app has no
arbiter. The federations' exceptions that need judgment ("unless either side can win",
"a winning position"), Russian 6.1.8.7 (an arbiter's call), and 6.1.10.4 (competition
clocks) aren't built.

The sources, where they differ: lidraughts follows IDF's text for Russian, and Brazilian
leaflets give other numbers. The app follows Russia's 2022 sport rules, FMJD's Annex 1
for International (read from a copy, as fmjd.org's own is gone), and FMJD's draughts-64
text for Brazilian.

The game keeps no counts of its own: it folds them over its record whenever the position
changes, so undo and a saved game bring them back with no new state.

The game's record (where it began, the positions before each move, its past for draws) is
a value of the rules', `rules::Record`, held by the board (2026-11-14), not the board
widget's own fields; undo, the draws, judging, and saving work on it. Rejected: putting it
in `game/`, which the board can't import, and keeping the draw counts as they're played,
which undo and a saved game would have to rebuild anyway.

## A draw agreed (2026-11-22)

Beside the rules' counts a game can be drawn by agreement (`rules::DRAW_AGREED`): the
players' choice, not the position's, so no count measures it and no arbiter is needed.
Against the computer the computer agrees or declines ([ai](ai.md#draws-offered-and-giving-up-2026-11-22));
in a friend's game the draw tile ends the game at once. The game keeps how it ended
(`game::Game.ended_by`) beside its record, saved with it, since the record alone can't
tell an agreed draw from a game going on.

## Mini-games (2026-12-05, task 113)

- **A mini-game is a row of `rules::VARIANTS`**: the draughts it plays under (`base`)
  and what ends it (`Variant.goal`: a game, the first king wins, no move wins, or King's
  chase). The rows go goal by goal, a row per draughts (`row_of`), then Fewer men's, one
  per draughts and count of rows of men (`fewer_row`, 1 to 3, at most one fewer than the
  draughts' own). Its board, moves, crowning and draws are then its draughts', with no
  code per game. Rejected: a game kind beside the position, which every rules function
  and the search would have to be handed.
- **One result function**, `rules::result`, says whether a position is won, lost, drawn
  or going on by its row's goal, for both the search and the board's `winner`, so the
  computer and the end card can't disagree.
- **King's chase's men home** come off the board as they reach the far row, counted in
  `Position.home`, a byte the search's key hashes: the score is in the position, so undo,
  the search and the record need nothing more. The saved game's `VERSION` went to 6, and a
  game saved before is dropped once on the update. Rejected: leaving the man on the board
  as a king, which would play on; counting from the record, which the search doesn't
  have. A King's chase has no draw counts: its score ends it.
- **What each side has taken** in a mini-game counts against its own row's start, never
  pieces it didn't have, and King's chase's against its men less those home.
- **King's chase's start**: four white men on the first row (on 10×10 the outer four), a
  black king in the far row's middle, white first. The first guess was kept: played out
  by the deepest search against itself it ends two each in all three draughts, so
  neither side wins by force (`test/ai/chase`).
