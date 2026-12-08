# 06: Puzzles

Status: in-progress (2026-12-05: built and checked on Windows with both renderers;
2026-12-08: checked on the tablet; the Mac to check)

Puzzles as [concept.md](concept.md) gives it and the prototype settled: Today open from
the start, every theme open, each theme's course levels and a rated Practice at the
player's rating, every library puzzle's first try moving the rating, shown beside the
Puzzles title; no set after the day's (More), the moon still ending the day, and Again
left for later (README.md, decisions 16 to 18). New themes along the KNDB line (Blocking, Endgame, the named shots,
Opening traps) and the 8×8 libraries' top end belong to task 097's refill, which this
makes more urgent.

## The way in

06 owns `picker.goose`: the gate removed, Learn's theme row and How to play's out (05
opens them from Learn), Practice per theme, the rating beside the title. Practice plays
on the puzzle screen as Today does (`puzzle.goose`, `today.goose`), picked by theme in
`puzzles/daily.goose`. It may run beside 04 and 05 from the start; they meet only in
`strings/` ([03](03-code-review.md#report)).

## Acceptance criteria

- [x] Today's gate removed, the themes open, Practice working per theme
- [x] Today's set as now, with no More after it
- [x] The rating beside the Puzzles title, on the library and a theme's page
- [ ] Checked on the Mac and the tablet
- [x] `docs/decisions/puzzles.md` (the gate, the moon, the course) and
      `docs/architecture/puzzles.md` updated

## As built (2026-12-05)

- `picker.goose`: no gate or locks; the library is back, the title, the rating
  (`picker::rating_pill`), the switch, Today's row, and a row per theme but Learn's
  (Rules in action, opened from Learn; How to play's row and tile are gone too). A
  theme's page has the rating in its head and, where the set's library has puzzles of the
  theme (`picker::has_practice`; Russian's and Brazilian's: Captures, Crowning, Shots),
  Practice: a column at the right in landscape, a row at the foot in portrait.
- `today.goose`: `play_practice` picks with `puzzles::pick` as a day of one puzzle in the
  theme, marks it had, and opens it on the puzzle screen (`daily = MAX_DAILY`, no dots);
  `practice_solved` and `daily_solved` share `rate_first_try`; `shown_rating` is the
  rating or, before any, `first_rating`. Next plays on, back goes to the theme's page.
  With the theme all had, Play repeats one had, unrated.
- Home's Puzzles row always shows today's dots (no solved count before Today).
- Dev flags: `--page THEME`, `--practice THEME` (`puzzles::THEME_NAMES`).
- Tests: `test/shell/today.goose` (open from the start; Practice: pick, rating moved once,
  next, back, all had, a theme with no library puzzles), the layout tests with Practice's
  tile on every page size (`picker`, `sizes`).
- Endgame isn't built: new themes belong to task 097's refill.
- Checked headless on Windows with gfx and ngfx at 1280 × 800 and 800 × 1280: the
  library, Captures' page with Practice, and a Practice puzzle. No Android device was
  attached, and the Mac wasn't to hand.

## On the tablet (2026-12-08)

The Galaxy Tab A11+, the test build `io.github.kaitk.draughts.test` on Goose v2026.6, from main `0226549c` and, after the 3D marks fix, `b5f7dd62`, Russian. The library: the rating (350) beside the title,
Today's row open with its four, every theme open with no lock. Captures' and Shots' pages
in landscape and Captures' in portrait: the rating in the head, the three levels and
Practice's row under them. Practice's Play opened a puzzle ("Win 3 men"); back returned
to Shots' page, and leaving it unsolved moved the rating from 350 to 297, as decision 27
says. Nothing wrong found. The Mac is still to check.
