# 04: The first mini-games

Status: todo, after 03

Race to king, King's chase, Give-away and Fewer men, as [concept.md](concept.md)
gives them: each on the draughts' own board and rules, against a friend or the computer
at its three levels (New game's opponents), from either side where the sides differ, results kept per game, draughts and
side, never moving the games' rating. The Mini-games door on home and its screen, as the
prototype settled. King's chase's start is a first guess, tuned by play so neither side
wins by force.

## Step 0, before 05 starts

One small commit of the three reshapes ([03](03-code-review.md#report)):

1. `board::taken` counts against the game's own start (`b.rec.start`), not `v.start`
   (`board.goose:938-940`). Reverted the same day: the user rejected it (below).
2. Home's rows by name, not index (`home.goose:39`, `:398-402`, `:559-600`, the ids at
   `:44-46`), sized for Continue, New game, Learn, Puzzles and Mini-games.
3. `rules::Variant` gains `base`, the draughts a row plays under; `draw.goose` and
   `eval.goose` branch on it rather than on `p.variant`.

Done (2026-12-05). What the build needs to know:

- `board::taken` counts against the variant row's `v.start` again (2026-12-05): the
  user rejected counting against `b.rec.start`, since a game set up mid-way or played on
  from a replay must still show the pieces gone from the full set as taken. A mini-game
  counts against its own row's `v.start`, so it never shows pieces it never had, and
  King's chase subtracts the men home.
- Home's rows are named (`home::CONTINUE_ROW`..`MINI_GAMES_ROW`, `ROWS = 5` sizing
  their ids) and shown in `home::ORDER`; `shows` says which show. Mini-games adds its
  row to `ORDER` and its entries to `menu`'s `ways`, `icons` and `keys`; 05 moves Learn
  in `ORDER`. The ids past the rows moved up one (`home_keys`, `gui/ids`).
- `draw.goose` reads the draughts through `base_of(p)`; `eval.goose` had no branch on
  the draughts (its `WEIGHTS[p.variant]` and `VARIANTS[p.variant]` reads are per row, as
  they should be), so it is unchanged. `VARIANTS` and `WEIGHTS` are still sized by
  `VARIANT_COUNT`: the first mini-game row needs a count of rows for both.

## The way in

- Each game a row of `rules::VARIANTS` per draughts with a `goal` (KING_WINS,
  NO_MOVE_WINS, CHASE); Fewer men needs none. `rules::start_rows` for the starts, King's
  chase's from a FEN. One rules function for the result, used by the search
  (`search.goose:183-222`) and `board::winner`; the aim's evaluation a `match` on the
  goal in `ai::evaluate`, `WEIGHTS` built for every row.
- King's chase: a man home comes off in `rules::play`, counted in a byte of
  `rules::Position` that `ai::key` hashes; `saved.goose`'s `VERSION` goes up (README,
  decision 23).
- A mini-game is a trial game, `past.goose`'s `trial` and `park` made a kind: the game in
  progress set aside, nothing kept, nothing in Results or the history (decision 20). The
  computer's skill adapts as in a game (decision 21); no hint, lookout or moves' marks
  (decision 22).
- The choice before a game is home's setup in another mode, its groups lifted out of
  `choose` into functions both modes call; back goes to the Mini-games list.
- The Mini-games list a new screen (a `KINDS` row), on `picker::library`'s pattern.
- Touches: `rules/`, `ai/eval.goose`, `ai/search.goose`, `ai/ai.goose:370`, `board.goose`
  (winner, a man home lifting off), `game/` (the end's cards; goal and score in
  `board/panel.goose`), `shell/` (the list, home's setup, `past.goose`, prefs
  `mini.<id>.<draughts>`), strings, a `gui` id range. Records `goal`, `base` and the
  position's byte in `docs/decisions/rules.md`, and the trial game in
  `docs/architecture/`.

## Acceptance criteria

- [x] Step 0's three reshapes, committed before 05 starts
- [ ] The games' rules pure and headless, with tests
- [ ] The computer playing each at its levels, the tuning tests per aim
- [ ] The screens as prototyped, in every language's strings
- [ ] Checked on the Mac and the tablet
- [ ] `docs/decisions/` and `docs/architecture/` updated
