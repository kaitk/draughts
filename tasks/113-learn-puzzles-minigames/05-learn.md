# 05: Learn

Status: todo, after 04's step 0 (home's rows by name)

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

## Acceptance criteria

- [ ] Learn's screen and home's row as prototyped
- [ ] Rules in action moved, players' stars kept
- [ ] First steps' levels, our own, each checked solvable, with their runner and tests
- [ ] Checked on the Mac and the tablet
- [ ] `docs/decisions/`, `docs/architecture/` and `docs/product.md` updated
