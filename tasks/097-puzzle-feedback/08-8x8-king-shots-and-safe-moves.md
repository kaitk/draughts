# 08: King shots and safe moves in the 8×8 libraries

Status: done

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

## One-move lines on 8×8 (2026-12-06)

The safe kinds found plenty but kept few: the generator and `tools/library.py` keep each
puzzle once by its position and by its line, and a safe move's line is one move. 8×8 has
about a hundred quiet man moves, so each process stopped near 40 safe moves whatever its
time (small-safe-11: 25,000 sound in 580 s, 2 kept), and four processes gave 41 and 43
distinct. The same capped 04's crown in 1 and capture in 1 ("the same 9 to 12 positions
on every seed"). Now an 8×8 one-move line is keyed with the men within two squares of its
ends (`NEAR`; `docs/decisions/puzzles.md`); International keys as before.

## Generated on the Windows PC (2026-12-06)

8 processes at most, below normal priority, `batch SEED PER SECONDS --kinds`, per
draughts:

| Run | Processes a draughts | Kinds | PER, SECONDS | Time |
|---|---|---|---|---|
| Probe (Russian) | 6 | king1-8, king2-9, king3-10, king3-12, safe-10, safe-15 | 40, 60 | 4 min |
| 1, kings | 2 | the 4 king kinds and the 5 `small-king` | 40, 300 | 34 and 48 min |
| 1, safe | 2 | safe-10, safe-15 and the 5 `small-safe` | 200, 580 | 87 min |
| 2, safe, the new key | 2 | safe-15, small-safe-10, -11, -9x11, -11x9 | 60, 600 | 18 min |
| 3, short counts | 1 | crown1-7 (Russian), capture-8 (Brazilian) | 30, 600 | under 1 s |
| 4, the hard band | 4 | shot4m-14, shot4m-12; king3-12, small-king3t-9 | 1,000, 750 | 75 min |

Then `merge`, only the themes and levels wanted, `rate` (5 and 3 min), `candidates`,
`kings --every` (11 and 6 min), `passed`, a scratch pick (`build/work/n8/pick8.py`: king
shots 40, 40, 75 and safe moves 20, 25 a level, spread over bands of 200 by
International's shares of that theme and level, a short band made up by the hardest
left; the 2 short of crowning 1 and captures 1), and `assemble`. Every new puzzle passed
`puzzles::check` (in `batch`), the kings check, `PREFERS`, and the real choice;
`test/puzzles/library` checks them all again (0 problems, 0 without a real choice).

| Russian | Found | New | Candidates | Passed | Added |
|---|---|---|---|---|---|
| king shots 1 | 430 | 315 | 282 | 266 | 40 |
| king shots 2 | 337 | 246 | 244 | 217 | 40 |
| king shots 3 | 536 | 436 | 435 | 396 | 75 |
| safe move 1 | 741 | 429 | 429 | 360 | 21 |
| safe move 2 | 168 | 105 | 105 | 83 | 25 |
| crowning 1 | 30 | 30 | 30 | 30 | 2 |

| Brazilian | Found | New | Candidates | Passed | Added |
|---|---|---|---|---|---|
| king shots 1 | 272 | 215 | 186 | 169 | 40 |
| king shots 2 | 279 | 223 | 223 | 208 | 40 |
| king shots 3 | 519 | 453 | 453 | 412 | 75 |
| safe move 1 | 702 | 427 | 427 | 337 | 20 |
| safe move 2 | 191 | 116 | 116 | 84 | 25 |
| captures 1 | 30 | 30 | 25 | 25 | 2 |

Found counts each process's kept puzzles (the same puzzle from two processes twice); new,
once each and not before; safe moves 3 (3 found) left out, as 8×8's courses have no
level 3.

Then run 4 for the 1600+ band: its shots 3 and king shots 3 rated (10 min), those of
1,600 and up checked (Russian 277, Brazilian 320; 2 min), 30 and 28 passed, and 11 added
to each, 7 king shots 3 and 4 shots 3 spread over their difficulties (Russian 1,626 to
2,113, Brazilian 1,606 to 1,844). Russian 2,339 to 2,553 puzzles (ids to 2,703),
Brazilian 2,108 to 2,321 (ids to 2,516); every theme and level at least its count
before 097, and the 1600+ band back to it.

| | 200 | 400 | 600 | 800 | 1000 | 1200 | 1400 | 1600+ |
|---|---|---|---|---|---|---|---|---|
| Russian before 097 | 139 | 69 | 738 | 853 | 292 | 146 | 50 | 41 |
| Russian before | 171 | 72 | 742 | 856 | 290 | 149 | 32 | 27 |
| Russian now | 192 | 80 | 793 | 894 | 351 | 161 | 41 | 41 |
| Brazilian before 097 | 89 | 59 | 726 | 731 | 212 | 148 | 53 | 62 |
| Brazilian before | 105 | 60 | 753 | 741 | 214 | 156 | 35 | 44 |
| Brazilian now | 123 | 68 | 804 | 778 | 277 | 166 | 43 | 62 |

The 8×8 king shots rate lower than International's: level 3 mostly 800 to 1,000 (7 of
396 Russian passed 1,400 or more in runs 1 and 2, 8 of 412 Brazilian), and the kings
check fails most of the hard ones (run 4: 247 of 277, 292 of 320). Left short of before
097: Russian's 1400 band (41 of 50) and Brazilian's (43 of 53).
