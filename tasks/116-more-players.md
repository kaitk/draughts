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

1. A prototype first (`prototypes/profiles.html`): the sheet's pictures for twelve or so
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
    iPad's smallest window), six columns in view on a tablet, three on a phone. It shows
    six of fifteen on a phone and needs sideways scrolling, which `gui` doesn't have.
  - `&animals=20` for twenty (five mirrored stand-ins): the grid takes ten by two on a
    tablet, four by five on a 480 dp portrait phone, all of them shown.

## Acceptance criteria

- [ ] The prototype's takes chosen with the user, folded into `profiles.html`
- [ ] The new limit built, every layout fitting (`test/shell/sizes`), every tap 88 dp
- [ ] An install with four players comes up unchanged
- [ ] Checked on the Mac, the tablet, and a phone
