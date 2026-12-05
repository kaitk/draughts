# 03: The code review

Status: todo, after 02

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

- [ ] A short report in this file: the way in, what to reshape, what to leave
- [ ] The user agrees it; 04 to 07 updated to match
