# 116: More players

Status: todo (after task 115's animals)

Up to four players is tight for a larger family or a classroom. Raise the limit once there
are animals enough (task 115), so each player keeps a badge of their own.

## Where things stand (2026-12-08)

- `players::MAX_PLAYERS = 4`, and a player's badge is one no other player has, so the
  animals bound the players.
- Who's playing (`player_card::grid`) already wraps the faces into rows. The sheet's
  pictures are a fixed 3 × 2 (2 × 3 beside the name on a landscape phone), which more
  animals won't fit.

## Plan

1. A prototype first (`prototypes/players.html`): the sheet's pictures for twelve or so
   animals (more rows, or a strip that scrolls) at every size `test/shell/sizes` covers,
   and who's playing with more faces (three rows in portrait; a landscape phone).
2. The limit chosen with the user from the prototype (6 or 8).
3. Built: `MAX_PLAYERS`, the badge tables (`players::ANIMALS`, `badges::NAMES`,
   `badges::svg`), the widget ids (`test/gui/ids`), and the badges' baked field sized for
   it; the decision in `docs/decisions/README.md` ("Players") replaced, and
   `docs/architecture/` to match.

## The prototype's takes (2026-12-08)

`prototypes/players.html`, with fifteen animals (the nine new ones placeholders in
`prototypes/placeholder-badges/`, traced from the draft sheet) and every size
`test/shell/sizes` covers (`?device=`, `prototypes/README.md`). Checked with
`agent-browser` at each size: nothing outside the safe area, nothing overlapping, every tap
88 dp or more, but where said below.

- Who's playing: `?n=6&max=6`, `?n=8` (`&n=7` shows + in the last row), `&rule=app`
  for the rows as built. Tablets and foldables: two rows of four, 708 × 499 dp. Portrait
  phones and the iPad's smallest window: three rows of three, 444 × 603 dp. A landscape
  phone holds six faces in a row (828 dp wide) but not seven: two rows are 447 dp tall,
  past the 411 dp a 480 dp phone with the Pixel's insets leaves (and the iPhone mini's
  438), so the faces shrink there, to 0.57 of the tile on the Pixel. On the 9:16 phone six
  already take two rows.
- The sheet's pictures, `&view=sheet&who=2`:
  - `&pick=grid`: every animal, rows balanced, a tap to 112 dp: eight by two on tablets
    and foldables in landscape (a card 966 to 1014 dp wide), five by three in portrait,
    four by four on a portrait phone. Where they don't fit (landscape phones, the 9:16
    phone in portrait, the iPad's smallest window) the grid scrolls down, cut through a
    row so the next shows. That is the vertical scrolling `gui::scroll_begin` already
    does.
  - `&pick=strip`: two rows scrolling sideways with half a column peeking (one row in the
    iPad's smallest window), six columns in view on a tablet, two on a 480 dp phone. Thin
    arrows at its sides move it a view's columns, and it drags. It needs sideways
    scrolling, which `gui` doesn't have.
  - `&pick=pages`: pages of a grid that fits without scrolling, a thin chevron at each
    side (its tap 88 dp across and as tall as the page, dim at the first and last page),
    the page's dots by the heading; the arrows or a swipe slide a page, and the sheet
    opens on the chosen animal's page. A page holds the most that fit at 88 to 112 dp, no
    more than three rows on a phone. Where every animal fits one page there are no arrows
    (`&per=12` shows a tablet paged). Pictures a page, and pages for 15 and 20 animals:

    | Size | A page | 15 | 20 |
    | --- | --- | --- | --- |
    | Tablet, 4:3, foldable, landscape | all, 5 × 3 at 108 dp (20: 7 × 3) | 1 | 1 |
    | The same in portrait | all, 4 × 4 at 112 dp (20: 4 × 5, the foldable 5 × 4) | 1 | 1 |
    | 20:9 phone at 480 dp, landscape | 4 × 2 at 93 dp | 2 | 3 |
    | 20:9 phone at 540 dp, landscape | 5 × 2 at 97 dp | 2 | 2 |
    | iPhone mini, landscape | 3 × 2 at 105 dp | 3 | 4 |
    | 9:16 phone, landscape | 2 × 2 at 89 dp | 4 | 5 |
    | 20:9 phone at 480 dp, portrait | 2 × 3 at 112 dp | 3 | 4 |
    | 20:9 phone at 540 dp, portrait | 3 × 3 at 98 dp | 2 | 3 |
    | 9:16 phone, portrait | 2 × 3 at 96 dp | 3 | 4 |
    | The iPad's smallest window | 2 × 2 at 90 dp | 4 | 5 |

    The arrows' 176 dp is what keeps a portrait phone to two columns.
  - `&animals=20` for twenty (five mirrored stand-ins): the grid takes ten by two on a
    tablet, four by five on a 480 dp portrait phone, all of them shown.

## Acceptance criteria

- [ ] The prototype's takes chosen with the user, folded into `players.html`
- [ ] The new limit built, every layout fitting (`test/shell/sizes`), every tap 88 dp
- [ ] An install with four players comes up unchanged
- [ ] Checked on the Mac, the tablet, and a phone
