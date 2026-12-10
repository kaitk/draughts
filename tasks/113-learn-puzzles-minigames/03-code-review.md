# 03: The code review

Status: done (2026-12-05: the report agreed with the user's answers)

Before building, agents read the code the epic touches and say the cleanest way in: the
rules engine (`src/rules/`), the computer (`src/ai/`), the game (`src/game/`), the puzzles
(`src/puzzles/`), How to play (`src/shell/tutorial.goose`), and the menus and screens of
the shell. The aim is to keep the code lean and simple (`AGENTS.md`): no holder classes,
no bloat, no abstraction made for its own sake, and no mess made messier.

Questions to answer, with the concept's engine sketch ([concept.md](concept.md)) as a
starting point, not a design:

- How a mini-game's start, end test and the computer's aim fit the rules and the search:
  a field, a table, or something already there. Whether the computer leans on the full
  start anywhere (Fewer men).
- What the next set needs of `rules::Variant`: captures off, a 6×6 board, and its flat and
  3D boards.
- Whether the menu code composes simply for three new screens and the rows they add to
  home, now and after; what to reshape first if not.
- How First steps' runner sits beside How to play's and the puzzles'.
- What each of 04 to 07 touches, so they can run side by side.

## Acceptance criteria

- [x] A short report in this file: the way in, what to reshape, what to leave
- [x] The user agrees it; 04 to 07 updated to match

## Report

Read on 2026-12-05 at d21dabf2. Scope, as the user narrowed it: fix first only what the
code already gets wrong and this work would make worse, or what is cheap now and dearer
later. Everything else is built as it comes and fixed if it bites.

### The way in

- **A mini-game is a row of `rules::VARIANTS`**, not a field on the search. Every layer
  already carries `Position.variant` (the search's frames, the worker's `game::Ask`, the
  board, undo, the record), so a row's rules and aim reach them all for free. That fits
  the recorded decision that a variant is a row of fields (`docs/decisions/rules.md`,
  "Variants"). Two fields join `Variant` (`rules.goose:54`): `base`, the draughts it
  plays under, and `goal`, one of GAME, KING_WINS, NO_MOVE_WINS or CHASE. There are nine
  rows for the first set, three games times three draughts. Fewer men needs no row.
  `VARIANT_COUNT` stays the number of draughts, which sizes the player's tables
  (`prefs.goose:145-167`, `history.goose:220`).
- **Starts**: `rules::start_rows(variant, rows)` masks `v.start` by rows. Fewer men uses
  1 to 3 rows, Race to king 1 row, Give-away the full start. King's chase starts from a
  FEN.
- **The end test**: one `rules` function gives the result for the side to move from the
  goal and whether it has a move. Three places use it: the search's two loss scores
  (`search.goose:187`, `:207`), `board::winner` (`board.goose:287`) and, through it,
  `game::winner` (`game.goose:279`). The aim's evaluation is a `match` on the goal in
  `ai::evaluate` (`eval.goose:131`). `WEIGHTS` (`eval.goose:87`) is built for every row.
  The levels, margins, the worker, the judge and the hint need no change.
- **King's chase** is the one game whose state isn't only its pieces. A man home comes
  off (a `play` branch, `rules.goose:390`), and the evaluation needs a count of the men
  home, or a man going home looks like a man lost. The plain place for that count is a
  byte in `Position`, which still fits in its 32 bytes. `play` sets it and `ai::key`
  hashes it. The cost: the ten `rules::Position { .. }` literals and `saved.goose`'s
  `VERSION`.
- **Does anything lean on the full start?** The computer doesn't: it has no opening book
  and no tables. Its weights come from the board's geometry (`eval.goose:39-85`), and
  the draw counts start from any position. Two places do:
  - `board::taken` counts pieces lost against `v.start` (`board.goose:938-940`), so it
    is wrong for Fewer men, Race to king and the chase. Count against `b.rec.start`
    instead.
  - A replay rebuilds a game from `rules::start` (`replay.goose:144`). Mini-games stay
    out of the history (below), so this needn't change.
- **A mini-game plays on the game screen** as the replay's "play from here" game does:
  `past.goose`'s `trial` and `park`/`unpark` (`past.goose:21-22`, `:102-125`). The game
  in progress is set aside and comes back. The mini-game isn't written to the history,
  moves no rating or skill, and isn't kept. `trial` becomes a kind (replay or
  mini-game), so back goes to the right screen (`shell.goose:758-767`).
- **The choice before a mini-game** is home's setup in another mode beside the `next`
  board (`home.goose:756`). Its "whom to play" and side groups are lifted out of
  `choose` into functions, which both modes call. Back goes to the Mini-games list.
- **Learn's and Mini-games' lists** are new screens: a row in `KINDS`
  (`shell.goose:62-71`) and an arm in each screen `match`, as the table's comment says.
  They follow `picker::library`'s pattern: `gui::head`, the draughts switch, and a
  scrolling grid.
- **Rules in action** stays the puzzles' theme `LEARN`, with the same ids and stars, and
  plays on the puzzle screen. The puzzle screen's back needs to return to Learn when
  opened from there; today it is fixed to the picker (`KINDS[PUZZLE].up`). Use a
  `puzzle_from`, like `lesson_from`.
- **First steps' runner** is a file of its own beside `tutorial.goose`, not a mode of it.
  How to play's `Lesson` is specific to its steps (`FENS`, the first step's reply,
  `HOW_STEP` keys: `tutorial.goose:29-52`, `:186-200`, `:250-260`). First steps copies
  its panel layout, and a shared panel can come out later if the two drift.
  - A dead-end move slides back with `board::slide_back`, as a puzzle's wrong move does.
  - Lit moves are `b.hints = board::MOVES` on the first two levels.
  - Only one side moves: once the move lands, the position shows again with the same
    side to move.
  - A rock is a square the board's moves may not cross. After each generate, the board
    drops quiet moves through a rock (`board::between` exists, `board.goose:587`). The
    levels keep rocks out of capture lines. Drawing stars and rocks on the flat and 3D
    boards (both renderers) is most of 05's board work.
- **The next set** (07):
  - A `captures` flag: `generate` skips `captures()` when it is off (`rules.goose:382-387`).
  - A crowning of none, for the hounds.
  - 6×6 rows from `make_variant(6, 2, ...)`. The bit layout and the boards are already
    parametric in `n`; 6×6 is unchecked on screen.
  - `make_weights` has only 8 and 10 (`eval.goose:44`); 6×6 needs its own branch.
  - The draw counts switch on `p.variant` (`draw.goose:117-124`, `:148-159`, `:231-243`).
    Once rows exist they must switch on `base`. This lands in 04 with the first rows.

### Reshape first (one small commit before 04 and 05 split)

1. **`board::taken` against the game's own start** (`board.goose:938-940`): wrong today
   for any set-up start, and wrong for three of the four new games.
2. **Home's rows by name, not index.** `ROWS = 4` (`home.goose:39`), `shows`
   (`:398-402`), and the parallel arrays with `i == 0..3` cases (`:559-600`) set the
   rows' order, and the row ids hang off `ROWS` (`:44-46`). 04 and 05 both reorder and
   add rows. Name the rows (Continue, New game, Learn, Puzzles, Mini-games) and size the
   ids once, so the two subtasks don't edit the same index arithmetic.
3. **`draw.goose` and `eval.goose` switch on the draughts through one accessor**
   (`base`) before the first row is added. Otherwise each row silently loses its draw
   counts.

### Leave alone, fix if it bites

- The search's structure, the transposition table and the levels; the worker protocol.
- `picker::library` as one function: copy its pattern for the two lists, and extract a
  shared list page only if a third copy hurts.
- How to play's code (decision 3); the saved game's format, except for the chase's byte.
- Learn's lit row: `gui::row` has primary and outlined only (`gui.goose:986`). Try an
  existing look first; a new row style costs both renderers' widget shaders.

### Each subtask's footprint

| | Touches |
| --- | --- |
| 04 | `rules/` (rows, `goal`, `base`, the result, `start_rows`, the chase's man home and byte), `ai/eval.goose`, `ai/search.goose:183-222`, `ai/ai.goose:370`, `board.goose` (winner, a man home lifting off), `game/` (ending's cards, goal and score in `board/panel.goose`), `shell/` (a Mini-games screen and file, home's setup mode, `past.goose` trial, prefs `mini.<id>.<draughts>`), strings, a `gui` id range |
| 05 | `shell/` (a Learn screen, a First steps file and screen, `lessons.goose`, the tutorial's end card, `past_basics` at `shell.goose:455`, `puzzle_from`), `board.goose` (rocks, stars) and both renderers' drawing, strings, a `gui` id range |
| 06 | `picker.goose` alone (gate, the Learn theme and How to play rows out, Practice, the rating), `puzzle.goose` (a practice stream, as daily), `today.goose`, `puzzles/daily.goose` (pick by theme), prefs |
| 07 | `rules/` (the captures flag, no crowning, 6×6 rows), `eval.goose` 6×6, the hare's solved table, starts for Catch the king and Two ahead in 04's table |

04, 05 and 06 meet only additively: the screen constants and `KINDS` rows in
`shell.goose`, the id ranges at `gui.goose:345-358`, and `strings/`. These merge by hand.
06 owns `picker.goose`: 05 opens Rules in action from its own screen and leaves the
library to 06.

### Questions for the user

1. A mini-game isn't kept: if Android closes the app mid-game, it is gone and the game
   in progress comes back. Is that all right? It is what "play from here" does.
2. Mini-games stay out of Results and the history; their best results live only on
   their rows. Is that all right?
3. Against the computer, does a mini-game use the level's fixed skill, or adapt the
   game's skill as a real game does? The first keeps your games' ladder clean.
4. Are the hint, the lookout and the moves' marks on in a mini-game? They work as they
   are; the panel may want the room for the goal and the score.
5. King's chase: is a byte in the position for the men home acceptable? It changes the
   saved game's version, so a kept game from before is dropped once. Otherwise the
   search would score moves rather than positions, which is subtler code.

### The user's answers (2026-12-05)

1. A mini-game isn't kept when Android closes the app: fine.
2. Mini-games stay out of Results and the history.
3. The computer's skill adapts to the player as in a game, by the level's skill in
   `prefs.skill`. A first choice, to revisit once mini-games are played.
4. The hint, the lookout and the moves' marks are off in a mini-game.
5. King's chase keeps the men home in one byte of `rules::Position`; the saved game's
   `VERSION` goes up, and a game kept before it is dropped once.
