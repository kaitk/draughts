# 08: Practice by the levels

Status: built (2026-12-06), `one` picked; checked on the tablet 2026-12-08, a phone still
to check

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

## Steps 2 to 4: built (2026-12-06)

The user picked `one`. `picker::page` draws Practice as one more row after the levels
(`picker::practice`, the labels shared with the levels in `row_label`); the side column
and the foot row, and their `PRACTICE_W`, `practice_h`, `practice_pads`, and
`practice_face`, are gone. `levels_h` and `tightest` count the row where `has_practice`,
so the existing fitting sees it: in landscape where the head doesn't fit over the levels,
the mark, the name (now between the mark and the count, in the heading face or smaller,
shaded), the count, and the rating stand under back, and nothing stands over the levels;
in portrait the labels go to the mark alone as before. The tile is `gui::labelled`,
stacked, primary, the arrow over `puzzles.practice_play` in the body face; the line is
`puzzles.practice_line` in the small face beside it, left out under 110 dp. No new
strings. The prototype is folded to the built take (`wide` and `centre` removed).

Different from the prototype: the app's level marks are its own bars glyph
(`gui::LEVEL + l`), and Practice's is `gui::LEVEL + 2` in `gui::ON` (the glow); the
tile's word is in the body face (20 dp) rather than the prototype's 17.

Where the fitting now moves the head under back (measured in the headless shots): Captures
on the 1066 × 480 phone and the iPhone 13 mini in landscape, as in the prototype, and also
Shots on the tablet in landscape (its three levels of 10, 10, and 6 plus Practice's row
are taller than 800 dp with the head over them), which before had its head over the
levels and Practice at the right. Shots on a phone still scrolls, its back stacked.

Shots, headless with the gfx build (`--frames 300`, the flat and 3D boards alike, since
the page draws no board: before and after are byte-identical between the two), before and
after, Estonian and English, at 1280 × 800, 800 × 1280, 1066 × 480 and 480 × 1066
(`--dp 480`, insets 53,0,0,38 and 0,53,0,38), and the iPhone 13 mini (2436 × 1125 and
1125 × 2436 at `--dp 500`, its insets): Captures, and Russian's King shots (no Practice),
which is byte-identical before and after at every size; and Shots after, in English, at
the tablet, the phone, and the mini in portrait. They are in `notes/app/`
(`{before,after}-{captures,ru-kingshots}-{et,en}-{flat,3d}-{size}.png`,
`after-shots-en-flat-*.png`), untracked, 256 colors.

Tests: `test/run_tests.py` all pass. Blessed: `shell/picker` (Shots' and Safe move's
tiles in fewer rows on the tablet and the phone in landscape, the levels being wider with
no column beside them), `shell/puzzles` and `shell/today` (Practice's `NEXT` icons 1
instead of 2: the disc over the words is gone, the tile's arrow stays). `shell/sizes`
passes unchanged: every tile 88 dp or more, in the safe area, none overlapping.

Not done here: no install on a device. On the tablet and a phone, look at Captures' and
Shots' pages both ways: the Practice row under *Kõige raskem*, its tile lined up with the
levels' first tiles, the line beside it, and in landscape on the phone the name under
back; Play still opens a Practice puzzle, its board growing out of the tile, and back
returns to the page.

## On the tablet (2026-12-08)

The Galaxy Tab A11+, the test build `io.github.kaitk.draughts.test` on Goose v2026.6, from main `0226549c` and, after the 3D marks fix, `b5f7dd62`, Russian: Captures' page in landscape and portrait and Shots'
in landscape (its levels of 6, 5 and 3 plus Practice fit with the head beside back),
the Practice row under Hardest, its tile lined up with the levels' first tiles and the
line beside it; Play opened a Practice puzzle and back returned to the page. Not checked:
a phone, and the board growing out of the tile (a still shot doesn't show it).
