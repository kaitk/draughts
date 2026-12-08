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
2. The limit chosen with the user from the prototype: 8 (below).
3. Built: `MAX_PLAYERS`, the badge tables (`players::ANIMALS`, `badges::NAMES`,
   `badges::svg`), the widget ids (`test/gui/ids`), and the badges' baked field sized for
   it; the decision in `docs/decisions/README.md` ("Players") replaced, and
   `docs/architecture/` to match.

## Decided (2026-12-08)

- Up to 8 players for now.
- Each player's animal stays their own: no two players share one.
- 16 animals: today's six and task 115's ten.
- The sheet's pictures in pages (`&pick=pages`, below), with no scrolling. Where width is
  spare (a landscape phone) a thin arrow at each side of the page and its dots by the
  heading; on narrow screens, where arrows at the sides would cost a column (a portrait
  phone, the iPad's smallest window), the arrows under the page, either side of its dots,
  so a portrait phone's page is 3 × 3 or 4 × 2 and the 16 take 2 pages. Where all 16 fit
  one page (tablets, foldables) there are no arrows.
- Who's playing stays the rows it wraps into now, shorter faces on a landscape phone when
  there are two rows.

## The prototype's takes (2026-12-08)

`prototypes/players.html`, with sixteen animals (the ten new ones placeholders in
`prototypes/placeholder-badges/`, candidates traced from the draft sheets, framed as
task 115 proposes) and every size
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
  - `&pick=pages`, chosen and the page's default: pages of a grid that fits without
    scrolling; the arrows (each a thin chevron with a tap 88 dp across, dim at the first
    and last page) or a swipe slide a page, and the sheet opens on the chosen animal's
    page. A page holds what takes the fewest pages at 88 to 112 dp, no more than three
    rows on a phone; `&per=N` caps it, to see a tablet paged. Pictures a page, where the
    arrows stand, and pages for 16 and 20 animals (`&animals=20`, four mirrored
    stand-ins), editing the second of eight players:

    | Size | A page | Arrows | 16 | 20 |
    | --- | --- | --- | --- | --- |
    | Tablet and 4:3, landscape | all, 8 × 2 at 112 dp | none | 1 | 1 |
    | Foldable, landscape | all, 8 × 2 at 106 dp (20: 7 × 2 a page) | none (20: below) | 1 | 2 |
    | Tablet and 4:3, portrait | all, 4 × 4 at 112 dp | none | 1 | 1 |
    | Foldable, portrait | all, 6 × 3 at 111 dp | none | 1 | 1 |
    | 20:9 phone at 480 dp, landscape | 4 × 2 at 93 dp | beside | 2 | 3 |
    | 20:9 phone at 540 dp, landscape | 4 × 2 at 112 dp (20: 5 × 2) | beside | 2 | 2 |
    | iPhone mini, landscape | 3 × 2 at 105 dp | beside | 3 | 4 |
    | 9:16 phone, landscape | 2 × 2 at 89 dp | beside | 4 | 5 |
    | 20:9 phone at 480 dp, portrait | 3 × 3 at 112 dp | below | 2 | 3 |
    | 20:9 phone at 540 dp, portrait | 3 × 3 at 112 dp (20: 4 × 3) | below | 2 | 2 |
    | 9:16 phone, portrait | 4 × 2 at 92 dp | below | 2 | 3 |
    | The iPad's smallest window | 4 × 1 at 93 dp (a new player's: 4 × 2) | below | 4 | 5 |

    The 9:16 phone in landscape is the tightest: its name column leaves the page two
    columns; the iPad's smallest window, editing, has the room for one row.
  - `&pick=grid` and `&pick=strip`, set aside: the grid shows every animal and scrolls
    down where they don't fit; the strip scrolls sideways (arrows and dragging), which
    `gui` doesn't have, and shows fewest at once on a phone. Pages won as a page index
    and a slide, drawing nothing at rest, which keyboard and controller focus (task 072)
    can step through a page at a time.

## Later

- A classroom, a teacher with many children on one tablet, would need more than 8
  players and perhaps animals shared between players, and who's playing paged the same
  way as the pictures. Out of scope for now.

## Acceptance criteria

- [ ] The prototype's takes chosen with the user, folded into `players.html`
- [ ] The new limit built, every layout fitting (`test/shell/sizes`), every tap 88 dp
- [ ] An install with four players comes up unchanged
- [ ] Checked on the Mac, the tablet, and a phone
