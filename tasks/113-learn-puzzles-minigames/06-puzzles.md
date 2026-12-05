# 06: Puzzles

Status: todo, after 03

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

- [ ] Today's gate removed, the themes open, Practice working per theme
- [ ] Today's set as now, with no More after it
- [ ] The rating beside the Puzzles title, on the library and a theme's page
- [ ] Checked on the Mac and the tablet
- [ ] `docs/decisions/puzzles.md` (the gate, the moon, the course) and
      `docs/architecture/puzzles.md` updated
