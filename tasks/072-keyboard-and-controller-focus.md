# 072: Keyboard and controller focus

Status: in-progress (built and merged into main 2026-11-12, the gamepad in goose_gfx; its
rest on the Mac, the tablet and iOS to measure)

Every screen played with the keyboard alone, and a gamepad, as a desktop game is expected
to be: arrow keys move a visible focus between the controls, Enter presses the focused
one, Escape goes back (`host::back`). Built once in `gui` (`gui::focus_keys`,
`gui::Spot`, `gui::grid`, `gui::group`), described in `docs/architecture/rendering.md` and
decided in `docs/decisions/rendering.md`: the focus ring, home's Quit row on a desktop,
held keys repeating, the board's cursor, Tab between groups, and the gamepad (D-pad or
stick, A, B, LB and RB) through goose_gfx's `SYSTEM_GAMEPADS` (the fork's `gamepad-wake`).
The app shows no key names, so there are no gamepad glyphs to replace.

At rest with a PS5 pad on Windows (`--rest 25`): 0.14 s of CPU in 25 s, nothing drawn.
Before the gamepad moved into goose_gfx, the Mac's pad cost 0.01 s in 20 s through the
GameController framework's change handler.

## Left

1. By hand on the Mac: the held-key repeat, Enter holding a hold tile, the board with the
   keys flat and 3D, Tab (`--keys` can't hold a key).
2. By the user: a real pad's buttons, D-pad, stick, and shoulders, and `--rest` with it on
   the Mac, the tablet, and iOS (the Apple code only syntax-checked).
3. A focused control scrolled into view (`test/gui/scroll`) never seen in the app, as no
   list scrolled at the sizes tried.

## Windows (2026-12-08, `4af4ebc2`)

The gfx build on Goose v2026.6, the RTX 4090 PC. Headless shots with `--keys` at
2560 × 1440 (no player's data touched), and one windowed run with real key events
(`keybd_event` with scan codes; without them SDL drops the arrows) and `DRAUGHTS_DATA` set
to a scratch folder:

- The focus moves and shows on home (the rows; Enter on Continue opens the game with the
  board's cursor), settings (the look's tiles; Tab to the next group), Mini-games (the
  first key on Back, then the cards, right across, Enter opens a setup), Learn, Puzzles,
  a theme's page, Results, First steps, the game (Tab to the side panel, up and right
  across it, flat and 3D), and the About card (Tab to Copy).
- Real keys, windowed: a tap shows the focus on Back, Down held 1.2 s repeats down the
  cards to the last row and stops there, Escape goes home with the focus on Continue.
- **The middle cards:** with Give up?, No draw, or Draw? up, the first key focuses the side
  panel's Back, not the card; Enter on it leaves the game for home with the question
  dropped. The card's answers are reached by arrows (down, down, right, right from Back)
  and Enter on Keep playing resumes the game. `ending::middle_card` marks none of its
  answers primary. The end cards leave the first key on the side Back likewise, which does
  what their own back does. Not changed: where the first key lands is the user's call.
- The PS5 pad (DualSense, USB `054C:0CE6`) is known to Windows but wasn't connected:
  `Get-PnpDevice` lists it not present, and SDL's `SDL_GetJoysticks` and
  `SDL_GetGamepads` (a scratch program linking the release's SDL) list none. goose_gfx's
  own window test at the pinned `d02b2b40` passes here: the virtual pad fills a slot, a
  press let go before `frame()` counts, an event at 200 ms ends the idle wait at 201 ms,
  and with a pad open the wait is 15 ms. (The clone's `main`, `15de5e0`, holds a newer
  test expecting a full second's wait with a pad open; run against `d02b2b40`'s library
  it fails three wait checks, as it should.)

Left for hands: the pad connected (USB or Bluetooth), its buttons, D-pad, stick, and
shoulders through the menus and the board, and `--rest 25` with it connected.

## Acceptance criteria

- [x] Home's menu worked with the arrow keys and Enter on the Mac, the focus visible and
      its look agreed with the user.
- [x] The Quit row on a desktop's landscape column only; never on Android, iOS, or with
      `--touch on`; the corner X shown only where the row isn't; a touch screen's layout
      unchanged.
- [ ] Every screen but the board worked with the keyboard alone.
- [ ] A focus that rests draws nothing; a key press draws one frame
      (`docs/architecture/rendering.md`), and the frame loop allocates nothing.
- [x] A test drives the keys through home and a setup and checks the focus and the pick
      (`test/gui/focus`, `test/shell/home_keys`).
- [x] The board played with the keyboard, the look agreed 2026-11-12
      (`test/game/board_keys`).
- [ ] A gamepad does all of it (with task 064): built, checked against SDL's virtual
      gamepad; a real one's buttons to try.
- [x] `docs/architecture/rendering.md` and `docs/decisions/rendering.md` updated.
