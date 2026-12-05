# 08: King shots and safe moves in the 8×8 libraries

Status: to do (a night run)

Since 0.9.5 every theme's page offers Practice, its library puzzles at the player's
rating, but only where the set's library holds the theme (`picker::has_practice`). The
Russian and Brazilian libraries hold only Captures, Crowning, and Shots, so a Russian or
Brazilian player has no Practice in **King shots** or **Safe move**, and Today's puzzles
never give one. International's library has both (about 630 king shots, 94 safe moves).

| Library (2026-12-06) | Puzzles | King shots | Safe move | Also short |
|---|---|---|---|---|
| International | 3,666 lines | yes | yes | |
| Russian | 2,343 lines | none | none | crowning 1 (27 of 29), 1600+ (27 of 41) |
| Brazilian | 2,112 lines | none | none | captures 1 (37 of 39), 1600+ (44 of 62) |

The courses (`src/puzzles/russian.txt`, `brazilian.txt`) do have both themes: King shots
4, 3, 3 a level, Safe move 7, 3, 0 (Russian) and 8, 2, 0 (Brazilian), no level 3 on 8×8.

## Why there are none

Not yet known. In 088 (2026-11-14) `batch` ran every kind on 8×8 too, its men scaled to
the board (`(n × 12 + 10) / 20`: king3-10 is 6 against 7 with a king, safe-10 is 6 a
side), and the 8×8 libraries came out with shots, crowning and captures only. 088 noted
that on 8×8 "the camps repeat much more (more than half seen before) … a larger 8×8
library wants new kinds, not more time." 097's 04 refill ran no king or safe kinds on
8×8. Possible causes to check, cheapest first:

1. The kinds find nothing: `batch`'s per-kind pass rates on stderr (its `Stages`) for
   `--kinds king3-10,king3-12,safe-10,safe-15` on Russian, a few minutes.
2. They find puzzles that are tagged another theme: `motif` tags a theme from the line,
   so a king shot on 8×8 may come out as "shots"; `rate`'s output shows the tag.
3. They are found but fail later: `candidates` (the real choice), the kings check, or
   `PREFERS`.
4. The scaled men are too few for a king shot or a threat worth a safe move on 8×8.

## The goal

For Russian and Brazilian each, king shots at levels 1 to 3 and safe moves at levels 1
and 2, as many as a night gives, aiming at about 150 king shots and 40 safe moves a
draughts, spread over the difficulty bands as International's are. Every new puzzle
passes what the library's puzzles pass now: `puzzles::check` (in `batch`), the kings
check and `PREFERS` (`build/puzzles kings --every`, `tools/library.py passed`), and the
real choice (`assemble`); `test/puzzles/library` passes. If the night allows, the short
counts above too (Russian crowning 1 and Brazilian captures 1, and the 1600+ band).

## The way

The pipeline is `docs/development.md`, "Daily puzzles", and 04's "Refilled on the
Windows PC" for running kinds by name. New 8×8 kinds (more men than the scaling gives, a
king on 8×8's long diagonal, a safe move's threat on a crowded centre) go in
`tools/puzzles.goose`'s `KINDS` or a list of their own run on 8×8 alone, leaving
International's batch as it is. `assemble` keeps every puzzle's id; new ones are numbered
after the highest; ids stay under `MAX_LIBRARY` (4,096).
