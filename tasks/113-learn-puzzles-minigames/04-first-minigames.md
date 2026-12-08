# 04: The first mini-games

Status: in-progress (2026-12-05: built and checked on Windows with both renderers;
2026-12-08: checked on the tablet; the Mac still to check)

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
  computer plays at the level's skill but never moves it (decision 21, as amended); no
  hint, lookout or moves' marks (decision 22).
- The choice before a game is home's setup in another mode, its groups lifted out of
  `choose` into functions both modes call; back goes to the Mini-games list.
- The Mini-games list a new screen (a `KINDS` row), on `picker::library`'s pattern.
- Touches: `rules/`, `ai/eval.goose`, `ai/search.goose`, `ai/ai.goose:370`, `board.goose`
  (winner, a man home lifting off), `game/` (the end's cards; goal and score in
  `board/panel.goose`), `shell/` (the list, home's setup, `past.goose`, prefs
  `mini.<id>.<draughts>`), strings, a `gui` id range. Records `goal`, `base` and the
  position's byte in `docs/decisions/rules.md`, and the trial game in
  `docs/architecture/`.

## The build (2026-12-05)

- Rules: the rows and goals as above (`test/rules/minigames`), the saved game's
  `VERSION` 6. The computer: `ai::evaluate` and the search's end by goal
  (`test/ai/aims`, each level's move in positions where the goal changes the good move).
- Screens: home's Mini-games row; the list (`shell/minis.goose`); home's setup in the
  mini-games' mode (`home::MINI_PICK`, the groups lifted to `setup_head`, `setup_list`,
  `against_group`, `sides_group`, `turns_group`); the game as a trial game
  (`shell/play_mini.goose`, `game/mini.goose`), its goal in the panel's hint place and
  its own end card. Four icons from `prototypes/draughts.js` in `gui` (GAMES, RACE,
  FEWER, GIVE). Development flags `--screen minis`, `--mini <game>` (with `--variant`,
  `--computer`, `--level`, `--rows`), `--go play`.
- The Estonian for "Rows of men", Fewer men's setup group beside *Vähem ridu*:
  *Nuppude read*, its tiles *1 rida*, *2 rida*. The rest of the new Estonian was written
  in the build, plain as `agents/writing.md` asks, and is worth a review pass.
- Checked headless at 1280 × 800 and 800 × 1280 on gfx and ngfx, in English and
  Estonian: the list, the setup, a game in play, the end card. Not checked on the Mac or
  a tablet (none attached).

King's chase's start, the first guess, played by the computer against itself
(`test/ai/chase`, men home : men taken / plies, two seeds a level):

| Draughts | Easy | Medium | Hard | Deepest search |
| --- | --- | --- | --- | --- |
| International | 1:3, 2:2 | 2:2, 4:0 | 1:3, 2:2 | 2:2 / 54 |
| Brazilian | 3:1, 3:1 | 2:2, 1:3 | 2:2, 1:3 | 2:2 / 50 |
| Russian | 3:1, 3:1 | 2:2, 1:3 | 2:2, 1:3 | 2:2 / 50 |

At its best neither side wins, so the start stays. Easy's men win against easy's king.

## Acceptance criteria

- [x] Step 0's three reshapes, committed before 05 starts
- [x] The games' rules pure and headless, with tests
- [x] The computer playing each at its levels, the tuning tests per aim
- [x] The screens as prototyped, in every language's strings
- [ ] Checked on the Mac and the tablet
- [x] `docs/decisions/` and `docs/architecture/` updated

## On the tablet (2026-12-08)

The Galaxy Tab A11+, the test build `io.github.kaitk.draughts.test` on Goose v2026.6, from main `0226549c` and, after the 3D marks fix, `b5f7dd62`, driven with `adb shell input tap` and the app's flags, each
screen shot with `screencap` and looked at. Landscape: the Mini-games list with all
eight, "Not played yet" under each; King's chase's setup (opponents, draughts, the men or
the king, its board drawn beside) and a game against easy on 10 × 10, the men's move
answered by the king, no hint or lookout, "0 home, 0 taken" in the panel; a Catch the
king game (Russian, hard, as the lone king) lost on purpose to its end card, "The
computer won", "Not won yet", Mini-games, Play again and "Play the kings", and back on
the list Catch the king read "Not won yet". Portrait: King's chase's setup under its
board. Nothing wrong found. The Mac is still to check, so the box stays open.
