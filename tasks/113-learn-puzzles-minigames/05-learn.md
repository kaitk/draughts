# 05: Learn

Status: in-progress (2026-12-05: built and checked on Windows with both renderers; the
Mac and the tablet still to check)

Learn as [concept.md](concept.md) gives it: How to play unchanged, Rules in action (the
puzzles' Learn theme moved here, the same ids and stars, no player's file changed), and
First steps (Walk, King walk, Take them all, about six levels each, on 8×8, moves lit on
the first two levels, no score). Learn's row on home after New game, for good, lit while
`shell::past_basics` says the player is learning; How to play's end offering Rules in
action and Fewer men. It replaces the decisions on How to play's row
(`docs/decisions/rendering.md`) and the course's Learn theme
(`docs/decisions/puzzles.md`).

## The way in

- Learn's list a new screen (a `KINDS` row), on `picker::library`'s pattern; its row on
  home in the named rows 04's step 0 makes. A lit row tries an existing look before a new
  row style in both renderers' widget shaders (`gui.goose:986`).
- Rules in action stays the theme `LEARN`, played on the puzzle screen; its back returns
  to Learn by a `puzzle_from`, as `lesson_from` does. `picker.goose` is 06's: Learn's
  theme row and How to play's leave the library there.
- First steps: a file of its own beside `tutorial.goose`, copying its panel's layout. A
  dead-end move slides back (`board::slide_back`); lit moves on the first two levels
  (`board::MOVES`); one side moves. Rocks: the board drops quiet moves through one
  (`board::between`), the levels keeping rocks out of capture lines. Stars and rocks drawn
  on the flat and 3D boards in both renderers.
- Touches: `shell/` (Learn's and First steps' screens and files, `lessons.goose`, the
  tutorial's end card, `past_basics`, `puzzle_from`), `board.goose` and the renderers'
  drawing, strings, a `gui` id range.

## The build (2026-12-05)

- Screens: Learn's page (`shell/learning.goose`, `shell::LEARN`), home's Learn row
  (`home::LEARN_ROW`, lit by the glow's fill and a `gui::RING` quad), First steps
  (`shell/first_steps.goose`, `shell::FIRST_STEPS`), the shell's side in
  `shell/lessons.goose`; How to play's new end card (`tutorial::end_card`). Rules in
  action is `lessons::open_rules`, its back `leave_rules`, by `Shell.puzzle_from`.
- The board: `Board.stars`, `Board.rocks`, `board::legal` and `drop_rocks` (quiet moves
  through a rock left out), `Marks.star`, `Marks.rock`; drawn in `draw_gpu`'s board
  shader and `shaders::MARKS_FRAG` (the 3D field's `w` 2 a star, 3 a rock). A Walk icon
  (`gui::WALK`); Take them all reuses Give-away's.
- The player's file: `first_steps.walk|king|take = n`, the levels done per set.
- Development flags: `--screen learn`; `--screen steps --set walk|king|take --step N`
  with `--tap`s on the level.
- The new Estonian (*Õpi*, *Reeglid mängus*, *Alustuseks*, the sets' lines) was written
  in the build and is worth a review pass.
- Checked headless at 1280 × 800 and 800 × 1280 on gfx and ngfx: home with Learn lit,
  Learn, a level in play on both boards, a set's end with its offer, How to play's end
  card. No Android device was attached.

The levels' shortest ways (`test/shell/first_steps`, the same in Brazilian's and
Russian's rules), in moves:

| Set | 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Walk | 3 | 3 | 3 | 7 | 5 | 7 |
| King walk | 2 | 3 | 3 | 3 | 7 | 8 |
| Take them all | 1 | 1 | 1 | 1 | 1 | 2 |

King walk's last two were 11 and 14 moves first; a star fewer and a king that starts off
the corner brought them to 7 and 8.

## Acceptance criteria

- [x] Learn's screen and home's row as prototyped
- [x] Rules in action moved, players' stars kept
- [x] First steps' levels, our own, each checked solvable, with their runner and tests
- [ ] Checked on the Mac and the tablet
- [x] `docs/decisions/`, `docs/architecture/` and `docs/product.md` updated
