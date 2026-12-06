# 08: King shots and safe moves in the 8×8 libraries

Status: in-progress (a night run)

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

Found 2026-12-06: the 8×8 libraries were built before the 8×8 courses had either theme,
and never regenerated for them. When 088 built them (15274a08, 2026-11-14), `batch`
skipped the safe kinds and the king kinds of more than one move on 8×8
(`small && (goal == SAFE || kings > 0 && k > 1)`), and `motif` tagged a king's capture on
8×8 as Shots, as Russian's and Brazilian's sets then had no King shots. 8677578f
(2026-11-16) added both themes to the 8×8 courses and lifted the skip and the tag, but
no 8×8 run since asked for them: 04's refills replaced lost puzzles by theme and level
(`pick.py`), and no 8×8 king shot or safe move had been lost; the Windows refill ran no
king or safe kinds on 8×8. So none of the four causes above: 088 did not run every kind.

The kinds work on 8×8 as they stand, men scaled. Russian, seed 5, PER 40, 60 s a kind
(180 for a share of 3), on 6 processes at once:

| Kind (men a side) | Tried | Sound | Seen before | Kept | Time |
|---|---|---|---|---|---|
| king1-8 (5, 6) | 579,563 | 189 | 149 | 40 | 0.8 s |
| king2-9 (5, 6) | 73,515 | 51 | 11 | 40 | 0.4 s |
| king3-10 (6, 7) | 2,783,524 | 182 | 34 | 120 | 27 s |
| king3-12 (7, 8) | 5,583,153 | 215 | 49 | 120 | 46 s |
| safe-10 (6) | 14,889,840 | 15 | 12 | 3 | 60 s |
| safe-15 (9) | 30,808,370 | 479 | 453 | 24 | 180 s |

The first 219 of them (taken while safe-15 still ran) tag as king shots 1 72, 2 43, 3 45,
shots 28, captures 4, and safe move 1 10, 2 3; of the 204 not in the library, the kings
check with `--every` and `PREFERS` passed 182: king shots 148 of 158, safe moves 11 of 13.
The king shots rate 200 to 1,400 (most 600 to 800), the safe moves 400 to 1,200. King
shots come at once; safe moves are scarce, nearly all of safe-15's sound positions seen
before in its own run, so they want more kinds of camp.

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
