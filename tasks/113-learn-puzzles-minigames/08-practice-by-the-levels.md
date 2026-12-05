# 08: Practice by the levels

Status: to do (for a subagent, next session)

## What is wrong

A theme's page (`picker::page`, `src/shell/picker.goose`) lists the course's levels,
each a row: its label (*Kerge*, *Raskem*, *Kõige raskem*; Easy, Harder, Hardest) beside
the level's puzzle tiles. Practice, the library's puzzles of the theme at the player's
rating (06; `shell::play_practice`), is a panel of its own: a column at the right in
landscape (a disc, the name *Harjuta*, its line "Veel ülesandeid sinu tasemel", and a
large Play button), a row at the foot of the page in portrait. The user (2026-12-06)
finds it far from the levels: it reads as something apart, not as one more way to pick
a puzzle by difficulty.

## What the user wants

Practice sits right under the levels, after *Kõige raskem*, as one more choice of the
same list: the player looks down the levels and picks the one at their level, the last
being "at your level". It is not a panel off to the side, in landscape or in portrait.

## The way

1. A take in the prototype first (`prototypes/puzzles-practice.html`, checked with
   `agent-browser`): Practice as a row under the levels, its label and one tile (or a
   single wide tile) lined up with the level rows, in landscape and portrait, on the
   tablet, a phone and the iPhone 13 mini's sizes (`agents/testing.md`). One or two
   variants at most; the user picks. Don't build before the pick.
2. Then build it in `picker.goose`: the row under the levels, the side column and the
   foot row gone, the page's existing fitting (the short landscape phone's head moved
   under back, portrait's label as a mark alone) still working with one more row.
   Practice still shows only where the library has the theme (`has_practice`), and
   plays as now.
3. Shots before and after, headless (`agents/testing.md`), Estonian and English, flat
   and 3D: the theme page at 1280×800, 800×1280, 1066×480, and the iPhone 13 mini both
   ways; a theme without Practice (Russian's King shots, until 097's 08) unchanged.
4. Record the change in `docs/decisions/puzzles.md` (replacing 06's placement, dated,
   with what it rejects) and `docs/architecture/puzzles.md`'s Practice.

The brief: lean, game-like code (`AGENTS.md`); no new strings unless the row needs a
label of its own (then English and Estonian, and say so); report every change a player
would notice.
