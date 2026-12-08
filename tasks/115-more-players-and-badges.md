# 115: More players and badges

Status: todo (the animals from the user first)

Up to four players with six badges is tight for a larger family or a classroom. Raise the
limit and add animals, so each player still has a badge of their own.

## Where things stand (2026-12-08)

- `players::MAX_PLAYERS = 4`; `players::ANIMALS` and `badges::NAMES` hold six (fox, hare,
  bear, owl, frog, hedgehog), and a player's badge is one no other player has, so the
  animals bound the players.
- Who's playing (`player_card::grid`) already wraps the faces into rows; the sheet's
  pictures are a fixed 3 × 2 (2 × 3 beside the name on a landscape phone), which more
  animals won't fit.
- `assets/badges/wolf.svg`, the hounds' howling head in the mini-game, is artistic and
  right for it, but not in the badges' playful style: a badge wolf would be a new,
  playful whole-body silhouette, and the hounds keep theirs.

## The animals

The user makes them with ChatGPT as a 3 × 3 sheet of black silhouettes on white, the
coin sheet and the fox and hare given as the style (the prompt is in the conversation of
2026-12-08; keep it here once it has worked). Candidates, European and each distinct when
40 px across: red squirrel, moose, wild boar, roe deer, beaver, lynx, white stork, stoat
(upright; the one mustelid besides the badger, as stoat, polecat, ferret, and marten blur
together small), badger (one broad white face stripe), and a playful wolf; swan, otter,
woodpecker, seal, and mouse for a second sheet. The raccoon drawn earlier is left out:
not European, and its tail's stripes smear small.

Each sheet is cut into one PNG per animal, traced with
`tools/assets/badge_trace.py <animal> <png>` (ImageMagick and potrace; on the PC neither
is on PATH yet), and blessed (`test/run_tests.py --bless badges`).

## Plan

1. The animals in `assets/badges/`, each checked small on a piece in both renderers,
   flat and 3D, before it goes in.
2. A prototype first (`prototypes/profiles.html`): the sheet's pictures for twelve or so
   animals (more rows, or a strip that scrolls) at every size `test/shell/sizes` covers,
   and who's playing with more faces (three rows in portrait; a landscape phone).
3. The limit chosen with the user from the prototype (6 or 8); `MAX_PLAYERS`, the badge
   tables, the widget ids (`test/gui/ids`), and the badges' baked field sized for it; the
   decision in `docs/decisions/README.md` ("Players") replaced, and
   `docs/architecture/` to match.

## Acceptance criteria

- [ ] The new animals traced into `assets/badges/`, the badges' test blessed
- [ ] The prototype's takes chosen with the user, folded into `profiles.html`
- [ ] The new limit built, every layout fitting (`test/shell/sizes`), every tap 88 dp
- [ ] An install with four players comes up unchanged
- [ ] Checked on the Mac, the tablet, and a phone
