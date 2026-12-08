# 115: More badges

Status: in-progress (built 2026-12-08: sixteen in `assets/badges/`, framed as below; to check small on a piece on the Mac and the tablet)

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
from a sheet of its own; the stork, the 16th, from Gemini's too, closed less (about
0.6%) so its thin legs and beak stay.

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

## Framing (2026-12-08)

The app draws an animal as the prototype does, to within its look: `badges::bake` puts
the viewBox's longer side across the cell, centred, and the UI shader
(`gfx/widgets_gpu.goose`, `animal()`) spans the cell over 2 × `BADGE_HALF` = 1.12 of
the piece's radii, so the viewBox's side is 56% of the piece's width, and anything past
the cell's square is cut off. The man's top has its groove at 0.63 to 0.76 of the
radius (`draw_gpu`'s `man_top`). The badges are drawn only by the UI shader; the 3D
board carves only the hare and the hounds' icons. `prototypes/players.html` drew the
animal at 58% and its pieces' groove at about 0.86 of the radius; both now match the
app (56%, and the groove at 0.61 to 0.75 in `draughts.css`).

The traced files framed each animal by the square round its smallest enclosing circle,
so it reached 0.56 of the radius and no further, and a sprawling animal (the wolf's
tail, the moose's antlers) left most of that circle empty. The rule tried, in
`prototypes/placeholder-badges/` (the six existing as copies; `assets/badges/` is
unchanged):

- Centre: three quarters the shape's bounding box's centre, one quarter its centroid.
- Size: a common ink area, 0.42 of the radius squared (the ink's area in the piece's
  radii; the old framing gave 0.25 to 0.55), but never past 0.57 of the radius, a clear
  gap before the groove at 0.63 at 110 and 44 px alike (the fox and bear already reach
  0.56; 0.62, tried first, put the wolf's nose on the groove), nor 0.55 across or down
  (the cell's square at 0.56).
- The hare keeps its framing as it is.

Measured by drawing each SVG in a browser (scale is the new size over the old; "ring"
where the groove or the cell stops it short of the ink area):

| Animal | Ink before | Ink after | Scale | Limit | Centre moved (of the viewBox) |
| --- | --- | --- | --- | --- | --- |
| fox | 0.41 | 0.42 | 1.01 | area | +0.00, +0.02 |
| hare | 0.36 | 0.36 | 1.00 | kept | none |
| bear | 0.41 | 0.42 | 1.01 | area | -0.01, -0.05 |
| owl | 0.50 | 0.42 | 0.92 | area | +0.00, +0.03 |
| frog | 0.43 | 0.42 | 0.99 | area | -0.01, +0.02 |
| hedgehog | 0.50 | 0.42 | 0.92 | area | -0.01, -0.06 |
| squirrel | 0.55 | 0.42 | 0.87 | area | +0.01, -0.03 |
| moose | 0.32 | 0.30 | 0.97 | ring | +0.01, -0.04 |
| boar | 0.47 | 0.42 | 0.95 | area | +0.00, -0.05 |
| wolf | 0.28 | 0.29 | 1.01 | ring | +0.03, +0.02 |
| beaver | 0.37 | 0.37 | 1.00 | ring | +0.01, -0.01 |
| lynx | 0.36 | 0.38 | 1.02 | ring | +0.02, +0.01 |
| deer | 0.31 | 0.29 | 0.97 | ring | +0.03, -0.02 |
| stoat | 0.25 | 0.25 | 0.98 | ring | +0.03, -0.01 |
| badger | 0.40 | 0.39 | 0.99 | square | -0.02, -0.01 |
| stork | 0.27 | 0.26 | 0.98 | square | -0.05, -0.01 |

With the gap the groove leaves no room to grow: the wolf, lynx, moose, deer, and stoat
stay within 3% of their old size, recentred. What evens them out is the heavy ones (the
squirrel, owl, hedgehog, boar) getting smaller; the hedgehog also comes down 0.06 to the
middle. To make the sprawling ones as big as the compact ones, they would have to cross
the groove (thin parts only, or a bigger `BADGE_HALF` with a narrower groove), which
changes the piece's look. For the existing six in the app this framing would be a
visible change: the owl and hedgehog 8% smaller, the hedgehog lower, the fox, bear, and
frog about as they are, the hare unchanged.

## Built (2026-12-08)

The sixteen SVGs from `prototypes/placeholder-badges/` are in `assets/badges/`, the ten new
ones after the six in `badges::NAMES` (squirrel, moose, boar, wolf, beaver, lynx, deer,
stoat, badger, stork), so saved indexes keep their animals; the six take the framing
above, the hare unchanged. The hounds' head is `assets/badges/howling-wolf.svg`, embedded
by `badges::piece_icon_svg` as before. `badges::COUNT` and the shader's `BADGE_COUNT` are
16, the baked field 96 × 1536 texels (144 KB, R8). The badges' test measures each baked
animal's ink as the table's (33.4% of the cell for 0.42 of the radius squared); the stork
is the thinnest, its legs about one texel at the cell's size.

Still to do: `tools/assets/badge_trace.py` frames a new tracing by its enclosing circle,
not by this rule, so a further animal is reframed by hand as these were.

## Acceptance criteria

- [x] The new animals traced into `assets/badges/` (2026-12-08)
- [ ] Each checked small on a piece in both renderers, flat and 3D, on the Mac and the
      tablet (headless gfx shots on the PC look right; ngfx not built there)
- [x] The badges' test blessed (2026-12-08)
