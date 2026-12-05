# Rules

## Variants

Estonian kabe is Russian draughts on 8×8, and International draughts on 10×10. English
checkers is rarely played in Estonia, so it comes last. The engine takes the variant as
data:

| | Russian | International | Brazilian | English (engine only, for now) |
| --- | --- | --- | --- | --- |
| Board | 8×8 | 10×10 | 8×8 | 8×8 |
| Men capture backward | yes | yes | yes | no |
| Kings | flying | flying | flying | one square |
| Must take the most pieces | no | yes | yes | no |
| Man reaching the last row mid-capture | crowned, keeps capturing as a king | crowned only if the move ends there | crowned only if the move ends there | move ends, crowned |
| Moves first | white | white | white | black |

Brazilian is International's rules on 8×8. International's crowning is FMJD's Official
Rules (Annex 1), art. 3.5 (a man is crowned when it "reaches and stops" on the far row)
and art. 4.15 (one that passes over the far row during a capture and ends elsewhere
"remains a man"); FMJD Annexes, February 2018:
<https://www.ffjd.fr/fichiers/reglements/FMJD_Annexes_2018_en.pdf>. No federation plays
10×10 otherwise; "Polish draughts" is another name for International.

Common to all four: capturing is compulsory, a capture continues while it can, and
captured pieces come off after the whole move, so no piece is jumped twice (the Turkish
strike rule).

Under the majority rule a piece that can take fewer than another has no move, though a
child sees it can take; `rules::can_take_from` tells such a piece from one with no
capture, for the board to say why (rendering.md, "States"; `test/board/several`). A
man's capture that passes the far row shows that square as a stop the piece waits on
(`test/board/stuck`).

Flying kings must land, after a capture, on a square from which the capture goes on, if
any such square exists. Russian states this rule; in International and Brazilian the
majority rule already gives it. A capture is one move per start square, end square, and
set of pieces taken, however many paths lead there.

## Representation

The engine is `rules/` (namespace `rules`): pure Goose with no graphics, so the app, the
computer player, and the tests share it.

- **Bitboards with ghost bits.** One bit per dark square, with an unused bit before each
  odd row. Square (x, y), a1 being (0, 0), is bit `y * h + x / 2 + (y + 1) / 2`, where
  `h` is the dark squares per row (4 or 5): 36 bits for 8×8, 55 for 10×10. Every
  diagonal step is then a fixed shift (up-left `+h`, up-right `+h + 1`, down-left
  `-(h + 1)`, down-right `-h`), and a step off the board lands on a ghost bit or outside
  the board mask. All plain moves of men come from two shifts per direction.
- **Position** (`rules::Position`): pieces per side as two `u64`, kings as one `u64`,
  the side to move, and the variant. It is a value: undo keeps old positions, and
  `rules::play` returns a new one.
- **Variant as data** (`rules::Variant`, in `rules::VARIANTS`): board size, starting rows,
  whether men capture backward, flying kings, the majority rule, what crowning mid-capture
  does, who moves first, and how squares are written, and `base`, the draughts whose
  rules a row plays under: each draughts' own row is its own base, and the draw counts
  go by the base, not the row. English is implemented from the same fields and checked
  by perft, though the app doesn't offer it yet.
- **Move** (`rules::Move`): start and end square, the bitboard of pieces taken, and
  whether it crowns, 16 bytes. `rules::generate` fills a `rules::Moves` buffer the caller
  owns (512 moves), so generating allocates nothing. The most found in any position is
  407, International captures of six by six flying kings (`test/rules/most_moves`).
- **Way** (`rules::Way`): a move with its stops from start to end, for showing it. Only
  the board needs them: `rules::ways` gives every way a piece captures (a move made stop
  by stop may take any), and `rules::way_of` a move's first way, the one generate meets
  first, which the board animates and the move's text (`28x19x10`) writes.

## Draws

A game is drawn at once when a rule's count ends; nobody claims it
([why](../decisions/rules.md#draws)). A *move* is one side's move, a ply. Every count runs side by side and the first to
end draws; a win on that move (the last piece taken, or the opponent left without a move)
is a win.

| | International (FMJD Annex 1) | Russian (sport rules, 2022) | Brazilian (FMJD-64) |
| --- | --- | --- | --- |
| The same position a third time, not necessarily in a row | 6.1 | 5.4.13 | 7.2.3 |
| Only kings moved, nothing taken | 25 moves each (6.2) | 15 each with 4–5 pieces, 25 with 6–7 (6.1.8.8) | 15 each (7.2.5) |
| Both sides with kings, nothing taken or crowned | | 5 each with 2–3 pieces, 30 with 4–5, 60 with 6–7 (6.1.8.6) | 30 each with 4–5, 60 with 6–7 (7.2.6) |
| Three or more kings against a lone king | | the strong side's 15th move (6.1.8.3–4, men beside them allowed) | the strong side's 15th move (7.2.4; men beside them allowed, as in Russian) |
| Three pieces with a king against a lone king | 16 moves each (6.3) | | |
| Two pieces or one, with a king, against a lone king | 5 moves each (6.4) | | the strong side's 5th move (7.2.8) |
| A lone king on the long diagonal a1–h8 against three pieces | | any three, none on it: the strong side's 5th move (6.1.8.5) | three with a king: the strong side's 5th move (7.2.7) |

- A lone-king count runs from the move that made the material, which doesn't count; a
  crowning inside the same material doesn't restart it, a capture that changes it does.
  The strong side needs a king: two men against a king count nothing until one is crowned.
- The long diagonal's count runs from when the position first arises with that material.
  When the lone king leaves the diagonal (or, in Russian, a strong piece steps on it), it
  stops and nothing restarts it; the other counts run on from their own starts.
- A count ends only when the lone king is taken. The federations' exceptions ("unless
  either side can win", "a winning position") need judgment and aren't built, nor is
  Russian 6.1.8.7 (an arbiter's call) or 6.1.10.4 (competition clocks).
- Repetition compares only the positions since the last man's move or capture: none
  before can recur.
- English has repetition only.
- Beside the counts, a draw can be agreed (`rules::DRAW_AGREED`): against the computer
  when it accepts the child's offer or the child its own ([computer player](ai.md#draws-and-giving-up)),
  in a friend's game at once from the draw tile. The game keeps it (`game::Game.ended_by`),
  as the record can't, and undo takes it back.

The sources ([how they were chosen](../decisions/rules.md#draws)): Russian is the 2022 sport rules
(<https://pravo.ppt.ru/pravila/264594>), International FMJD's Annex 1 (fmjd.org's own copy is gone; read from
<https://studfile.net/preview/9635026/page:3/>), Brazilian FMJD's
draughts-64 text (<https://fmjd64.org/rules-of-the-game/>).

In code (`rules/draw.goose`) a `rules::Draw` holds the counts beside a position:
`draw_start` makes it, `draw_after` (from a move) or `draw_between` (from two positions)
carries it through a move, `draw_reason` says whether and why the game is drawn, and
`countdown` gives the count nearest its end within five moves, for the game to show.
Counts are plies, so a test checks each at its edge (`test/rules/draws_*`). The game
keeps no counts of its own: they are folded over its record whenever the position
changes, so undo and a saved game bring them back with no new state.

## Mini-games

A mini-game is a row of `rules::VARIANTS` after the draughts' own, its `base` the
draughts it plays under and its `goal` what ends it:

| Game | Goal | Start |
| --- | --- | --- |
| Race to king | `KING_WINS`: the first king made wins; no move loses | one row of men each |
| King's chase | `CHASE`: men home against men taken | four white men on the first row, a black king in the far row's middle |
| Give-away | `NO_MOVE_WINS`: the side left with no move wins | the draughts' start |
| Fewer men | `GAME` | 1 to 3 rows of men each, at most one fewer than the draughts' |
| Hare and hounds | `HARE`: the hare on black's first row wins; no move loses | on 8×8, a white king (the hare) on e1 against four black men (the hounds) on black's first row, white first |
| Mini draughts | `GAME` | on 6×6, two rows of men each; the app plays Russian's row only |
| Catch the king | `CATCH_KING`: no move loses; the draw counts end it | three white kings (a1, c1, e1) against a black one (f8) on 8×8, four (47 to 50) against one (23) on 10×10 |
| Two ahead | `TWO_AHEAD`: black's first king wins; no move loses | five white men against three black |

`row_of(base, goal)`, `fewer_row(base, rows)` and `small_row(base)` (Mini draughts) find
a row. A row's `captures` (false for Hare and hounds: `generate` skips captures, so
nobody takes), `start_kings` (the start's kings), `promotion` (none for the hounds) and
`flying` (the hare steps one square) carry what a game changes; `road`, the long
diagonal's squares, is set for each board size. Every row plays its
draughts' moves, crowning and draw counts (`base_of`), so a rules function takes any row
as it takes a draughts.

`rules::result` says whether a position is won, lost, drawn or going on for the side to
move, by its row's goal; the search and the board's `winner` both use it.

In King's chase a man reaching the far row comes off the board and counts in
`Position.home`. `rules::chase_score` gives the men's score (men home) and the king's
(men taken); the game ends when no man is left, the king is taken, or the side to move
has no move. Men still on the board then score for the men, or for the king if the men
are the ones with no move. The higher score wins; two each is a draw. King's chase and
Hare and hounds have no draw counts (`draw::no_counts`): each ends by itself.

## The record

A game as played is a `rules::Record`, a value beside the rules (`rules/draw.goose`):
where it began and the position before each move with the move that led to it, at most
512 (`MAX_HISTORY`), the oldest dropped first. Undo pops it (`record_pop`), the draws
fold over it (`record_past`, cached until the record or the position changes, and
`record_past_to` for a move played earlier, which judging needs), the moves panel reads
its moves off it, and the saved game keeps its start and steps. The board holds one
(`board::Board.rec`) beside the position it shows; nothing else of the game's past is
kept in the board or the game screen.

## Text

Positions read and write as in PDN: `W:W31,32,K46:B1,2`, the side to move, then each
side's pieces with `K` before a king. Squares are numbered from the top-left dark square,
row by row (on 10×10, 1 is b10 and 46 is a1). Russian and Brazilian write squares as
a1..h8 instead. Reading accepts either form for every variant, ranges such as `31-50`,
spaces, and a trailing `.`. Moves print as `32-28`, or a capture's stops, `28x19x10`
(`c3:e5:c7` in Russian and Brazilian).

## Checks

Move generation matches the published International perft counts through depth 10
(258,895,763), English through depth 11 (85,242,128), and Brazilian through depth 11:
7, 49, 302, 1469, 7473, 37628, 187302, 907830, 4431766, 21560022, 105491257, the counts
of two independent generators that count a capture once per start, end, and set of
pieces taken (<https://damforum.nl/viewtopic.php?t=2666>). Russian has no published
table: its counts agree with an independent Python generator (`test/perft.py`) through
depth 10: 7, 49, 302, 1469, 7482, 37986, 190146, 929899, 4570586, 22444032. Running and
extending the tests: [development](../development.md#test-the-rules).
