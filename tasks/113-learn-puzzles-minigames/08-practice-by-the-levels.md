# 08: Practice by the levels

Status: step 1 done (2026-12-06), the prototype; waiting for the user's pick before step 2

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

## Step 1: the prototype (2026-12-06)

`prototypes/puzzles-practice.html?view=theme&theme=captures` now lays a theme's page out
as `picker::page` does (it had shown the levels as "Level N" panels): back, the head
(mark, name, puzzles solved, rating), and each level a glass row of its label (the
level's bars over its name) beside its tiles, the label over the tiles where four don't
fit, and its mark alone where the page is still too tall in portrait. The tiles show
stars only, 96 dp (a tap on a phone), with the International set's counts per level.
`&lang=et` puts the page in Estonian. Practice is a fourth row under *Kõige raskem*, its
label the three bars in the glow over *Harjuta*, in three takes:

- `&practice=one`: one tile the size of a puzzle's, primary, the arrow over *Mängi*, and
  the line ("Veel ülesandeid sinu tasemel") beside it where 110 dp or more are left. It
  reads as one more level with one puzzle in it.
- `&practice=wide`: a single primary tile as wide as the widest level's tiles, the arrow
  and the line in it as its words. A larger target that says what it does; on Shots it
  runs five tiles wide.
- `&practice=centre` (added the same day, asked for as a third option): the line in the
  middle, the same tile as `one` at the right, ending where the widest level's last
  tile ends. The line wraps where it is narrow and is left out where under 110 dp would
  be left for it (a theme whose widest level has fewer than three tiles; none now), the
  tile staying at the right with the middle empty. At the six sizes, in Estonian on
  Captures and in English on Shots, the line fits on one line every time; Shots scrolls
  as in the other takes.

In `one` and `wide` the tile starts where the levels' first tile does, so it lines up
with them. No new strings: all three use the existing `puzzles.practice`,
`practice_line`, and `practice_play` (wide doesn't use `practice_play`).

One change to the page's fitting was needed: with a fourth row, Captures no longer fit a
phone in landscape with the name a line over the levels (Pixel 7a, 1066 × 480 with its
insets: 448 dp wanted, 411 there). The name now stands in the column under back as well,
between the mark and the count, so the four rows fit (408 dp); on the iPhone 13 mini
(1083 × 500 dp) too. Themes with more puzzles (Shots, 26) still scroll, as now, the
Practice row last under the fade.

Checked with `agent-browser` at the tablet (1280 × 800, both ways), the Pixel 7a
(`pixel`, both ways), and the iPhone 13 mini in the app's dp (`mini`, 1083 × 500, both
ways: the density floor lays its 375 points out 500 dp across, `agents/testing.md`), in
Estonian (Captures) and English (Shots). Fixed on the way: the portrait head's count and
rating squeezed (now fixed width, the name shrinking as `gui::face_that_fits` does), and
the portrait head as wide as the levels, as the app draws it.

Shots, Captures in Estonian, every take at the six sizes, in `notes/`
(`practice-{one,wide,centre}-{tablet,tablet-portrait,pixel,pixel-portrait,mini,mini-portrait}.png`),
and Shots in English for `centre` (`practice-centre-shots-en-*.png`); 256 colors, 70
to 240 KB. They are not in git (no task screenshots are; `AGENTS.md`'s
image rule), so they exist only in this checkout.

The pick suggested: `one`, as the request reads: Practice as one more row of the same
list, its tile the shape of the levels' tiles, the line beside it like a level's
description. `wide` is the fallback if the single tile reads too small beside the levels.
`centre` doesn't change that: its tile ends the row where a level's last tile ends
rather than starting where the levels start, and where the line is left out the middle
of the row stands empty.
