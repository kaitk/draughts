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

## Acceptance criteria

- [ ] The prototype's takes chosen with the user, folded into `profiles.html`
- [ ] The new limit built, every layout fitting (`test/shell/sizes`), every tap 88 dp
- [ ] An install with four players comes up unchanged
- [ ] Checked on the Mac, the tablet, and a phone
