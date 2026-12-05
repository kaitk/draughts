# 113: One learning path: rules, school, and puzzles

Status: in-progress (2026-12-05: research done, the flow prototyped, the choices below
the user's)

The app teaches in three places that grew apart: How to play (10 rule steps, 11 in
Russian, moves lit), the puzzles' course (Learn's 12 puzzles repeat the same rules
without lit moves, then Captures, Crowning, Shots, King shots and Safe move), and Today's
rated puzzles. A brief for a "draughts school" (2026-12-04) adds a fourth: movement and
capture drills, mini-games, kings, tactics and endgames, beside the rest. The user
(2026-12-05) wants the whole flow designed again from first principles rather than a
school added, and the 10×10 teaching material used as the baseline where it exists.

[research.md](research.md) has the sources. In short: 10×10 has a children's
curriculum to follow, the KNDB diploma line (Van der Wal, Wiersma, Sijbrands; FMJD's *The
Magic of Draughts*) with Goedemoed's pre-course beside it, and it covers what the 8×8
preschool programmes cover, mini-games included. The learning apps (Duolingo Chess,
chess.com's Learn Path, ChessKid, Khan Academy Kids) have no tutorial of their own: the
rules are the first unit of one path, puzzles are the path's lessons, and free practice
and a daily feed stay beside it.

## The proposal

**One path, Learn, replacing How to play and the course.** A path of chapters, each one
concept, each a few activities (four to eight, a sitting for a child of five). The path
is the same in every draughts, its chapters by concept; their positions and what they
say are the draughts' own, where the rules differ.

**Puzzles stay as practice beside it**: Today, and the library of puzzles by theme,
which opens theme by theme as the path reaches it. Whether this is a second door on home
or a part of Learn's screen is the first choice below.

### Activities

Five kinds, the hints fading from the first to the last, as lichess's arrows and the
Van der Wal lessons do (shown, then guided, then alone, then mixed):

| Kind | What the child does | Moves lit | Built from |
| --- | --- | --- | --- |
| Show | One rule, played on the board with the moves shown | yes | How to play's steps |
| Try | A goal alone, no other side: reach the star in the fewest moves, take every piece in one move, crown | first two | new (lichess's levels, the brief's drills) |
| Puzzle | A goal against replies, as today | no | the course and the library |
| Game | A mini-game against the computer, either side where it isn't symmetric | no | new (Van der Wal's games of the week) |
| Check | The chapter's mixed puzzles; passing it alone marks the chapter done | no | the chapter's puzzles, mixed |

Three stars as now, never gating: a chapter is done when its activities are, whatever the
stars, so no star needs grinding to go on.

### The chapters

Part 1 opens chapter by chapter and is the old tutorial and Learn together; finishing
it is `past_basics` and opens Today. Part 2 opens with part 1 done, and parts 3 and 4
once half of the part before is; within those parts the chapters are open in any order. The sources for
each step are in [research.md](research.md); VdW is Van der Wal's lesson, Pre
Goedemoed's pre-course lesson.

| Part | Chapter | Concept | Games | Now |
| --- | --- | --- | --- | --- |
| 1 Rules | Moving | a man's step, the board's diagonals | hare and hounds | How to play's Move |
| | Taking | the first capture, backward, must take | first to take | Jump to take, You must take; Learn |
| | Many in one | the chain; take the most (Int., Bra.) or choose (Rus.) | — | Keep jumping, Take the most or Choose any; Learn |
| | Kings | crowning, flying, taking from afar, landing to go on; crowned on the way (Rus.) or passing uncrowned | first to king (VdW 8) | Become a king to Kings jump on too, Crowned on the way; Learn |
| | Winning | take all or block | mini draughts, 6×6 (VdW 1) | Win |
| 2 Playing | Watch your men | attack and defence, the safe move | — | Safe move 1 |
| | Give and take | the first shot, choice of capture | giveaway (VdW 2) | Captures, Shots 1 |
| | Blocking | freezing out | blockade | — |
| | Breakthrough | to king through a gap | first to king, five men (VdW) | Crowning |
| | Kings at work | king against men, catching a king, king shots | king's chase, catch the king (VdW) | King shots |
| 3 Tactics | Tempo | the free move, the stick move, removing, giving a king (Pre 15–22) | — | Shots 2 (free tempo) |
| | Named shots | International: Kung Fu, Philippe, Haarlem, Royal; Russian and Brazilian their own (Turkish strike, through the crowning square) | — | Shots 2–3 |
| 4 Endgames | Opposition | who moves decides | — | — |
| | Kings against a king | 10×10: four kings, the long diagonal; 8×8: three kings, Petrov's triangle | catch the king | — |

Openings and strategy (Roozenburg's level on) come later. Corners (orthogonal steps on
all 64 squares) is left out: the engine has only the dark squares, and the brief calls it
optional.

**Mini-games use the board they need** whatever the draughts: hare and hounds on 8×8 and
mini draughts on 6×6 in International too, as Van der Wal covers the 10×10 board's edges
for its mini draughts.

### What is kept, by reference

Nothing is thrown away; the structure is. How to play's steps become the Show
activities of part 1; Learn's puzzles go to the chapters whose rule they show; the other
themes' puzzles to the chapters in the last column, keeping their ids and stars. Today
and the library stay as they are, the library's themes opening by the path instead of by
Learn's half.

### What the engine needs

- **Goals** past `take N`, `crown`, `win` and `safe`: reach squares (par moves, no
  replies), take all in one move, first to crown, survive N moves, leave no move, have no
  move (giveaway), win the ending within the draw count.
- **Rule profiles** on `rules::Variant` or beside it, never reaching a normal game:
  captures off (hare and hounds, blockade), crowning off, the win reversed (giveaway), and
  a 6×6 board (21 bits). The hare is a one-step king, as English checkers' kings are.
- **The computer in a mini-game** at the child's level: hare and hounds is a won game for
  perfect hounds, so they must miss. Small positions may be searched to the end.
- **Endgames checked by our own search**, not the books' claims: which kings against a
  king win in each draughts within its draw count, before an endgame chapter says so.

## The choices

1. **One door or two.** Home's How to play and Puzzles become Learn alone (Today and the
   library inside it), or Learn beside Puzzles (Today and the library). The apps keep
   practice beside the path; the app has kept Puzzles on home since the MVP.
2. **The path's look**: chapter cards in parts, as the library's rows are now, or a path
   of chapter discs with the next one lit.
3. **Mini-games on their own boards** (hare and hounds on 8×8 in International), or each
   draughts' own board only.
4. **Voice** for pre-readers (`docs/product.md`'s "icons and voice") now or later.
5. The chapter list above, and the Estonian chapter names, with a coach.

## Subtasks

To split into files once the choices are made:

- 01 the flow prototype, `prototypes/learn.html` (done, below);
- 02 the curriculum in full: each chapter's activities per draughts, each existing
  puzzle placed or left to the library;
- 03 the engine: goals, rule profiles, 6×6, the mini-games' computer;
- 04 the content: Try drills and mini-game positions, our own, each verified;
- 05 the endgame search;
- 06 the screens built, How to play and the course's library folded in, the players'
  stars and learned steps carried over;
- 07 the decisions recorded (`docs/decisions/puzzles.md`'s "the themed sets stay as the
  course", `rendering.md`'s How to play, `docs/product.md`'s Learning) and the
  architecture docs.

## Acceptance criteria

- [x] The brief checked against its sources, and the 10×10 material found
      ([research.md](research.md))
- [x] A chapter list across the three draughts, with what of today's each reuses
- [x] `prototypes/learn.html`: home with one door and with two, the path as cards and as
      discs, a chapter's page, a Try drill and a mini-game, checked with agent-browser
- [ ] The user's choices above, recorded in `docs/decisions/`
- [ ] Subtasks 02 to 07 as files
