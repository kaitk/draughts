# 115: More badges

Status: todo (the animals from the user first)

New animals for the players' badges, so task 116 can raise the number of players and each
still has a badge of their own.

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

16 animals are wanted (2026-12-08): the six and ten new ones, for task 116's eight
players with an animal each. The candidates so far, still placeholders in
`prototypes/placeholder-badges/`, are traced with the prototype's tracer (2026-12-08):
squirrel, beaver, and badger from ChatGPT's sheet, which traced cleanly; wolf (sitting),
wild boar, lynx, stoat, and moose from Gemini's, a JPEG whose thin white lines (between
legs and body, fur strokes) were closed (a closing of about 1.2% of the shape) and whose
small holes were filled, the boar's eye kept, with the fur's edges smoothed; and a deer
from a sheet of its own. The stork is dropped; the swan is the stork mirrored until one
is drawn.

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

## Acceptance criteria

- [ ] The new animals traced into `assets/badges/`, each checked small on a piece in both
      renderers, flat and 3D
- [ ] The badges' test blessed
