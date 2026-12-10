# Rendering decisions

The decisions behind drawing, the UI, the look, the 3D board, and frames, dated, with
their reasons and what they rejected. The headings follow
[Architecture: Rendering](../architecture/rendering.md), which says how it works now.
Superseded entries are one line; the full history is in git (`git log -S` on a phrase).

## Drawing

The screen's pass has no depth target, and on Android gfx never cycles the screen (the
fork's `screen-without-depth`): together they kept SDL from a second 64 MiB block after
the first rotation, about 70 MB on the tablet.

### Two renderers

One seam between the app and its renderer (2026-11-14), replacing the facades and copied
tree of 2026-11-12 ([decisions](README.md#the-codes-layout)). The drawers take a backend
`be` and are generic over its type: each calls its recorder on a field
(`be.draw.board(...)`, `be.r3d.bake(...)`), which Goose resolves by the field's type, so
each drawer is compiled once per backend and calls that renderer directly. The choice is
one `if`, in `backend::with`, one file per root (`src/gfx/backend.goose` for gfx alone,
`src/ngfx/backend.goose` holding both); the ngfx build is a second root
(`src/main/draughts_ngfx.goose`) over the same program (`src/app/app.goose`). Goose 150
lines fewer, Python 85, the gfx executable 16 KB smaller; `--bench 60` and shots on both
renderers unchanged. Rejected: splitting at `render::frame`, each renderer drawing the
whole frame (duplicates about 2,000 lines of shared drawers); a list of pass commands
each renderer replays (the wrapper over single GPU calls rejected 2026-11-10, plus a copy
of every draw's data); and the facades kept in the repository, needing a forwarding
facade per recorder in the gfx build too.

## UI layer

- The UI's shader is built three times (base kinds, icons, players' faces), each at 32
  registers where one shader held 64; quads are shaded only where they show (2026-11-10,
  task 063). The UI drawn live went from 0.61M to 0.30M GPU cycles a frame on the Pixel
  7a. Rejected: interpolated atlas places, quads read in the fragment shader, `mediump`
  varyings.
- The UI is kept as a layer while it stands still (task 059): its quads were a quarter of
  the 3D frame's GPU cycles on the Pixel 7a while only the board moved.
- Layout stays rect-cutting with `gui::stack` (weighed again 2026-11-10). If it outgrows
  that, copy [Clay](https://github.com/nicbarker/clay)'s model rather than link it: its
  API is C macros Goose can't call.

### Screen sizes and the safe area

- The density floor is 0.75 (2026-11-08): an 88 dp tap is then about 10.5 mm on any
  phone, against 7.0 mm on the Pixel 7a without a floor. At 1 every layout would have to
  work 360 dp across; at 0.69 taps are 9.3 mm for most of the same work.
- A desktop is laid out for a mouse (2026-11-11, task 068): the scale's ceiling grows from
  0.75 points a dp at a 1000-point shorter side to 0.9 at 1440; `--touch on` gives touch
  sizes. Rejected: a second set of desktop sizes (about 330 dp values in 16 files).
- A desktop's tiles are 64 dp tall with 12 dp beside their words (`gui::tap_size()`,
  `gui::word_padding()`, 2026-11-11, task 069): 72, 64, and 56 were shot, 64 picked. Tiles with
  an icon over their word stay at 72 at least (`gui::stacked_tile_height()`).
- On a desktop the landscape board and its corner panels stand in a frame (2026-11-11)
  that grows with the window's height, 4% a side at 1000 points to 7.5% at 1440, at most
  1.45 times as wide as tall round the flat board and 1.7 round the 3D one, so the
  board's top stays level with the panels'.
- No desktop window lays out wider than 1.9 times its height (2026-11-14, task 087): one
  cap in `gui::safe` rather than a width per screen, so an ultrawide works.
- A large desktop window (`gui::large`, 1700 × 1000 dp) centers the replay and results
  and sets their words a face larger (the next baked face, not scaled glyphs), 2026-11-14.
- On a desktop, home's menu notes (the opponent, the level, the rating, new puzzles
  tomorrow) are in the body face rather than the small face, still at 66% (2026-11-14):
  the desktop's scale ceiling leaves the small face about 13 px at 1080p, which a TV
  across a room can't read. Brighter notes, at 80%, looked worse. Rejected for now: a
  larger layout when a controller is in use.
- On a desktop in landscape the replay's back is a row over the board at its left, as
  every screen has back at the top left (2026-11-14). The tablet keeps its layout: the
  row would cost its board 14%.
- The replay's move shown and best move (2026-11-14, task 087): glow dots along the way,
  the squares' numbers at its stops, and the best move drawn as the game's hint, shown
  only while asked for. They are UI over the board, so the board's shader is unchanged.
  Rejected: white dots to a dashed ring, the best move in words only.
- The replay's best move is the one in place of the move shown, compared with it
  (2026-11-14), replacing the bulb's best next move above. The bulb, and the glass's line
  "The best was 34-29" (or "This was the best move"), turn on a comparison: the board at
  the position before the move shown, the move's way in dots and its mark, the best move
  as the hint, both from the same position. It stays on through the steps, each step at
  once; it is dimmed where the move was forced, at the start, and in games with no best
  moves kept. Play from here plays from the position on the board. The best next move
  showed one turn's move under lines about the other's, so after a mistake the bulb
  showed the opponent's reply; the line's tap went back a move, which nothing said.
  Rejected: the best move drawn as a ghost on the position after the move (its piece may
  have moved, a capture's men may be gone), and keeping the best next with the line only
  made to look like a tap.

### Small windows

iPadOS 26's resizable windows get the compact layout (2026-11-09, task 050).

- Compact's controls are under the 88 dp floor, accepted for compact only.
- No fling in scrolling lists (2026-11-09).
- No screen moves out of the way of iPadOS's window control (2026-11-09): back and the
  chip are large enough beside the dots, and a control that moves in a window only is
  worse. A margin clear of the dots was built and taken out.

### Window resizing

A Mac window being resized shows the last frame scaled over a cover of the backdrop
(task 058). Rejected: drawing live during the drag (the loop run from SDL's expose
inside gfx's `frame()`, and Metal's frame lags the size by one), and a cover removed
after the next frame (it flickered). Windows' modal size loop shows the last frame
unscaled, black where the window grew (2026-11-10): the Mac's look would need a gfx
patch.

## Look

The HTML prototypes settled the look's values on 2026-11-07, the seasons' from the design
boards; summer takes the photograph's evening sky, where the boards' sea greens were cold.
The pieces' light is soft, from above and toward the top; a strong light pool was set aside.

### Themes kept for later

Set aside, not rejected, for another season or a theme setting:

| | Sand and pine | Sea (the design boards' summer) |
| --- | --- | --- |
| Light / dark square | `#e6cfa6` / `#56603f` | `#c7d5c6` / `#2e5546` |
| Frame | `#33361f` | `#1d3a30` |
| Light / dark piece | `#f7efdf` / `#b5603f` | `#f6f1e4` / `#b56a57` |
| Crown on a light piece | `#56603f` | `#2e5546` |
| Glow | `#ffc67a` | `#86e7d3` |
| Glass tint, copy dimmed to | `#3a2a1e` at 50%, 0.8 | `#1e4a4a` at 40%, 0.75 |
| Text, page | `#fbf3e6`, `#1e1a12` | `#f4f8f2`, `#0d1c1c` |
| Square surface | soft mottling, like sand | plain sheen |

### Scene and glass

- The flat game's photograph is blurred (2026-11-07). Rejected: the sharp photograph
  (busy behind the board), a painted tabletop, generated tabletop pictures (task 016).
- The 3D board floats in front of the scene with no room or table modelled.
- Photographs are ASTC 6 × 6 (2026-11-08): it looks as the JPEG and 4 × 4 do and is
  nearer the master than the JPEG (44 to 45 dB against 40 to 41). Rejected: PNG (about
  5 MB a season), AVIF (libavif and an AV1 decoder to save about 1 MB).
- One photograph size for every screen (2026-11-08): sizing by density saves at most 1 MB.
- Windows and Linux embed no ASTC (2026-11-17): their GPUs mostly can't sample it, so it
  was 7.5 MB of dead weight; the Windows program went from 17.3 to 9.7 MB.
- The Mac app ships ASTC alone (2026-11-20), replacing "the Mac keeps both" of
  2026-11-17: a release carries only the format it uses. The Apple GPU samples ASTC as
  the iPhone's does, at 1.9 MB a season against the JPEG's 16 MB texture and its decode;
  the disk image went from 17.2 to 13.2 MB with LZMA. The gfx root keeps both until the
  compressed formats are upstream in goose_gfx, so a plain `goose build` still shows the
  photograph. Rejected: JPEG alone (about 8.6 MB to download, 14 MB more resident, and
  another path than the iPhone's).
- The backgrounds stay the Lanczos-enlarged originals (2026-11-17, task 014 cancelled):
  3840 px masters redrawn with Qwen-Image 2.1 img2img and upscaled with SeedVR2 lost the
  originals' mesh and had more detail, but looked faker, the detail wrong. Their steps,
  the app's 4K desktop loading, and the results are on branch `bg-4k`; the masters are
  kept locally (`design/backgrounds/masters/<season>-01-3840.png`, gitignored).
- The photograph loads in the frame after the lit tile, after a `gfx::flush()`: a season
  change's longest frame on the tablet went from 54 to 66 ms to 22.
- Glass is a copy blurred once, not a live blur: Snowtime measured live blur costing more
  than its weather animation. The copies stay as they are (2026-11-08): they are
  1.25 MiB inside SDL's shared block and blur only on a season change, so smaller copies,
  a Kawase chain, a mip, or offline copies would save nothing measurable.

### Controls

The prototypes were cut to one plain page per screen on 2026-11-13; every take these
entries name is in git history at 086f47d.

On 2026-11-14 they were cut again, to what building a new screen needs: the takes already
chosen and built (`new-game.html`, `settings-takes.html`, the tutorial's, the replay's
numbers switch) and `design-boards-prompt.md` went, and the board and pieces became
plain CSS, close to the app's but not a copy, with no raised board and no plain
background. The shader port painted every board and piece in script, so a page took 260
to 340 ms to load in Chrome on the Mac; plain CSS takes 50 to 65. The app is the
reference for how the board looks. Rejected: keeping the port at a fixed small size (100
of its 300 lines for a look the app shows anyway). All of it is in git history at
fed389b.

**Input**

- The tile under the mouse lights on a desktop (task 066, 2026-11-11): the chosen tile's
  glow at 8% and a 1 dp border at 40%, faded over 0.12 s, never a motion, which would
  make the screen busy. Never on Android or with `--touch on`, where the pointer stays
  at the last touch. The hovered tile is the topmost found over a frame.
- Arrow keys move a focus by the controls' rects, Enter presses (task 072, 2026-11-11),
  built once in `gui`. The focus is a glow ring outside the control: the hover's light
  was too faint, a stronger fill read as chosen.
- Enter with nothing focused focuses and presses the screen's primary (2026-11-12): a
  gamepad's first press doing nothing looked broken.
- A puzzle solved with the keys gives next their focus (2026-11-14), so Enter or a
  gamepad's A goes on. The keys lead while a focus is held (`gui::Gui.focus` not 0),
  which the mouse or a touch lets go, so a pointer's solve focuses nothing. Rejected:
  focusing next always, which rings it on a touch screen.
- The board is one grid control whose cursor visits every square (task 072). Rejected: a
  cursor jumping between movable pieces (it gives away which must capture), dark squares
  only (up and down then need a rule). Enter is a tap, one path through `board::press`.
  The cursor is a glow line inside its square, drawn over the 3D board's kept image.
- Tab and a gamepad's shoulders step between the game screen's three groups (2026-11-11).
  Fullscreen is Alt+Enter or F11, borderless at the desktop's resolution (2026-11-12),
  and the device's settings.txt remembers it for the next start (2026-11-16).
- goose_gfx owns the gamepad (2026-11-12, replacing 2026-11-11's `src/native/pad.c`). With
  `SYSTEM_GAMEPADS` (the fork's `gamepad-wake`) the system wakes the idle wait on Apple's
  systems and Android; on Windows the idle wait reads the pads every 16 ms, about 0.5% of
  a core. Rejected: SDL's own reading (5% of a core idle on the Mac), waking 30 times a
  second (1.5% on the Mac, 4.3% on Windows). `host::keys` keeps the stick as a D-pad.

**The game screen**

- Each control a glass tile with an icon and a word (`game.html`, 2026-11-07): icons
  alone confused. The icon and word are centered on every tile (2026-11-11).
- Landscape only where the flat board fills about 2/3 of the height, else portrait
  (2026-11-09). Rows are 88 dp, the floor for small hands (2026-11-08).
- The flat game takes the 3D screen's corner panels (task 054, 2026-11-09), a puzzle too
  (2026-11-11), its play panel as tall as it holds, 504 dp.
- The child's pieces are at the bottom against the computer (2026-11-08).
- One way back on every screen that leaves (`back.html` take b, 2026-11-09), replacing
  buttons named for where they went, which children read as different controls; take
  back became "Undo move".
- Black's clock starts after white's first move (2026-11-08); the running clock goes gold
  under a minute and red at 0:20 (2026-11-09).
- In landscape the way out's tiles stand alone, each on glass's tint (`gui::under_tile`)
  with no glass border or shadow (2026-11-13): on full glass they looked too glassy. A
  panel only where it holds what isn't a tile; a small window's compact bar keeps its.
- On every touch screen in landscape the way out is back and settings side by side over
  start over, 204 dp tall (2026-11-13): the board fits better. A desktop keeps the three
  stacked.
- A tablet squarer than 3:2 in landscape takes a phone's 192 dp panels on the 3D board
  (2026-11-13): 4:3's board grows from 693 to 762 dp.
- In portrait the camera buttons are a row under the board at the right (2026-11-13); in
  landscape a row centered under the play or moves panel, or a column at the right edge.

**Home**

- `home.html` (2026-11-07). The bare gear in portrait (2026-11-08): the 88 dp tile looked
  too big beside the wordmark.
- Continue says whose game it is ("A friend", "The computer · easy") and isn't shown for a
  game nobody set up with no move played (`Saved.unset`, 2026-11-12).
- Continue isn't shown for a game won or drawn (2026-11-15): it is done, its replay in the
  results, and continuing it only showed its end again. New game is the first row then.
- Watch replay takes Continue's place once the last game has ended (2026-11-16), replacing
  the empty place above: the game just played is the one a player wants to look back on,
  and the results list was two taps from it. It opens that game's replay at its end, its
  back going home. Its note says how it ended against whom ("You won · easy", "White
  wins" for a friend's), and, for a game ended by a clock run out, that it was on time
  ("You lost on time · easy", 2026-11-17): a one-move "You lost" read as a bug. Only home's
  note says it; the history doesn't record how a game ended, so the replay and the results
  don't, which is enough while the note is where a player sees the game just played.
  Rejected: "Last game" and *Viimane mäng* (flat), *Viimase mängu tulemused* (too long),
  "Show results" (read as the Results row), *Vaata üle* (unclear in Estonian), and going
  back to the ended game's screen (the 2026-11-15 reason). Its icon is Lucide's history,
  restart's arrow round a clock's hands (`gui::REPLAY`): the replay's to-the-start
  chevron, tried first, read as a letter K. Rejected from eight takes: the arrow round a
  play triangle, play in a circle (reads as playing a game), a list with play, a piece in
  the arrow, rewind, a clapperboard, and a board with play.
- The row is named "Replay" (*Kordus*), not "Watch replay" (*Vaata kordust*), since
  2026-11-17: in the tablet's landscape column the longer label left "Võitsid · raske"
  shrunk to its least, and "Kaotasid · raske", "You lost on time · medium", or any note
  on time was left out (`gui::row`); the short label keeps every note, the longest "Kaotasid ajaga ·
  keskmine", on the tablet and a 20:9 phone in both orientations.
- The X closes the app at once on touch screens (2026-11-08/09). Rejected: a last row (it
  costs the portrait board), a door, a power sign.
- On a desktop's landscape column the way out is a Quit row (task 072, 2026-11-11), the X
  only where the row doesn't fit. Quitting on a desktop asks first (2026-11-12): a
  gamepad's B going back had closed the window.
- On iOS home has no way out (task 043, 2026-11-09): Apple's guidelines say an app never
  quits itself.
- One New game row, the opponent chosen in the setup (2026-11-13, task 080, `new-game`
  take c), replacing the A friend and The computer rows: a friend's game is rare, and two
  rows made it as prominent as the common one. The setup's first row is A friend, Easy,
  Medium, Hard; the opponent is kept. Where the column is short the choices scroll with
  Play pinned. Rejected: an Opponent row (overflowed the tablet's landscape), a switch in
  the head row (no room on a phone).
- Whether a friend's game turns the board is the setup's (2026-11-13), Stays by default:
  it is a choice about that game, not a look, and in settings it read as always applying.
- The language is only in settings (2026-11-07).
- The results screen is a row on home's menu (2026-11-12), named Results: Games blurred
  with the rows that start a game. Where the row would shrink the board, the menu scrolls.

**Settings**

- One list that scrolls, no tabs (2026-11-13, task 080, `settings-takes` take b): Look
  (Background, Theme, Board, Kings), Game (Move hints, Move list), the privacy note. A
  480 dp column in landscape; the preview a band at the top in portrait. It replaces the
  two glass groups and their tabs. Rejected: a Material row shown only while raised, a
  material per season.
- The board's material is in the Board row: Flat, Raised (the season's, "auto"), Wood,
  Stone, Carved, each a picture of the board (2026-11-13).
- Look's rows (2026-11-20, take b of the settings prototype, changed on review): Theme,
  then Board, the main choice, then under a small heading naming the board only the rows
  that board uses: the 3D board's Pieces and Background with a third tile, Table; the
  flat board's Background; Kings. Replaces Background first (2026-11-13 above). The 3D
  board's two rows add three tiles, judged fine. Rejected: a 3D board card the Board row
  opens (no cards in settings), a Look group per board, the 3D board's rows dimmed on the
  flat board, Table as a row of its own.
- A board on the table has the plain fade behind it, never the season's photograph
  (2026-11-20): a landscape behind a grounded table read as odd. A floor or a room is to
  come (task 095).
- The 3D pieces follow the board (2026-11-20): Matching (Laua moodi), the look's own
  material, or Classic (Tavalised), the plain pieces of before task 094, each a picture of
  a light and a dark piece on the board chosen. Rejected: Auto with a material picked
  apart from the board (the pieces belong to the board); the words Natural and Smooth
  (Looduslik, Sile), which said too little. Winter stone's own pieces are black marble,
  over the honed slate: this replaces the satin ivory and dark slate pieces of the Cloud
  breccia entry (2026-11-19, under "Board and pieces").
- No draughts row (2026-11-11): home's setup and the library choose it, and here it read
  as changing the game in progress.
- The preview is in the draughts of the board settings opened over, not the one a new
  game would start in (2026-11-15): home's game in progress in International beside a
  Brazilian setup made the board change size between the two, the 3D board's buttons
  jumping during the transition.
- The move list's setting is here alone (task 078, 2026-11-13), a line under the chosen
  tile saying what it shows.
- The language is a button in the title row, the globe, its code and a chevron opening a
  list (2026-11-13), replacing tiles that grew with each language.
- A drag on the 3D preview turns and tips it as on home (2026-11-14): one camera for both
  screens (`Shell.cam`), eased back to rest whenever either is left, so each opens at
  rest. The choices take their presses first, so a tap on one never moves the board and a
  drag from the board never presses one. Rejected: the angle carried between home and
  settings, which would leave a turned board in a screen opened to change something else.
- A drag past the showcase's limits keeps what it asked (`Rig.asked`, 2026-11-17): the
  board stops at ±35° or at 35° and 80° down, and turns back only once the pointer is
  back where it reached the limit, so through a drag the pointer keeps its place on the
  board. Turning back at once with the pointer's first move back made a drag to the edge
  feel as if the board slipped from under the pointer.

- About, a small row at the list's foot beside the privacy note (2026-11-17, task 092,
  `prototypes/settings.html?about=tablet`), opens a card of the build, the graphics, and what the
  3D board uses, with Copy for a bug report. It shows, it sets nothing. Rejected: a
  Graphics section with the antialiasing and the shadows as choices. The renderer is
  chosen at start, SMAA looks as MSAA does and costs more, and the 3D board's knobs are
  tuned per device (below); a player's choice would mostly undo that. Its tiles are 40 dp,
  a rare choice's size, each with a tap round it; the card's notes say only what the app
  lowered by itself (2× MSAA), not what it asked for.
- The battery saver caps the frames, not the look (2026-11-17, task 092): with the
  system's saver on, Android asks for 60 Hz; the 3D board's antialiasing and shadows stay.
  iOS caps itself and a desktop's GPU costs little, so neither is capped. Rejected: a
  saver setting of the app's own, and a lower 3D board in saver mode before a measurement
  shows it saves enough.

**The puzzle picker**

- A library list (`puzzles.html` take a, 2026-11-09). Rejected: large theme tiles (shrink
  long Estonian names), a library beside the theme (two scrolling panes).
- No tap is lost to an animation or to the window's focus (2026-11-16): a press while a
  move still shows waits for its end, and on a desktop the click that activates the
  window counts. A tap right after the computer's reply, or after working in another
  window, took two. Rejected: letting the press through mid-move (it would choose on a
  board still changing), and the Mac's usual first click that only activates (a board
  click only chooses a piece; a menu row's is what the player meant).
- Rows are glass, lit while pressed; the draughts switch on one glass (2026-11-09).
- The title row tops the rows, back at their left, the switch at the right; where the
  worded back doesn't fit, back keeps its arrow only (2026-11-14).

**A puzzle**: `puzzle.html` take c (2026-11-08). A selected piece's targets never show.

**Players** (`profiles.html` take a, 2026-11-09)

- The name on a glass pill; the chip mirrors the X, giving the board back its room.
- A badge is home's king with its animal in the crown's place.
- While a name is typed on a phone the field stays above the keyboard (2026-11-13). SDL
  doesn't give the keyboard's height on Android, so the sheet hides its pictures in
  portrait and shrinks to the head in landscape. A desktop's sheet doesn't move.

### How to play

Task 026, `tutorial.html`, 2026-11-13, replacing the earlier first-start pages:

- A new player is asked "Do you know how to play?" on their card; the tutorial teaches
  their own draughts rather than asking which (one question; the library's switch reaches
  the others).
- How to play is lit in Continue's place on home until learned, skipped, or a game begun,
  and always the library's first row. Rejected: a row on home always, the library alone.
- Each step is played on the board. The icon is a finger tapping.
- Home's How to play stays for a player still learning, under Continue or Replay where one
  shows, else first and lit, until they have played a tutorial to its end in any draughts,
  won a game against the computer, or solved the half of Learn that opens the other themes
  (2026-11-19, task 098; `shell::past_basics`). It replaces "until learned, skipped, or a
  game begun": a tester who took the game for checkers answered "I know how" or began a
  game, and then found the tutorial only in settings and the library. "I know how" now
  only skips the tutorial offered then. Rejected: the row on home for good, which clutters
  the menu once the rules are known. A win against a friend doesn't count, since
  pass-and-play always has a winner.
- A step for a king's multi-capture, after Kings take from afar, in every draughts
  (2026-11-19, task 098): a flying king may land on any free square behind a piece, but
  must land where it can take on, which the same tester found confusing.
- Back a step in the tutorial (2026-11-19, task 098): a player who missed something can
  look again. Beside next in landscape; under start over on a phone's narrow panel, which
  has no room beside or over next; over next in portrait, the play panel about 16 dp
  taller for it (`tutorial::taller`), the board that much smaller. Rejected: beside next
  in portrait, which squeezed the line to about 100 dp on a phone, and tapping a step's
  dot, each about 25 dp to hit.
- Russian has its own steps where its rules differ.

### Learn

Task 113, `learn.html`, `learn-level.html`, `home-learn.html`, 2026-12-05:

- **Learn's row on home, after New game, for good**, replacing How to play's row, which
  showed only while the player was learning: the doors keep their places, and the rules
  stay one tap away once known. While the player is still learning
  (`shell::past_basics`, unchanged) the row is lit and its note is How to play's steps
  played. The lit look is the glow's faint fill with a ring in it, which both renderers'
  widget shaders already draw. Rejected: a row style of its own for one row.
- **Results and Learn change places past the basics** (2026-12-05, `home-learn.html`'s
  base take): while the player is learning, Learn is third, after New game, and Results
  last; once they are past the basics (`shell::past_basics`, unchanged: How to play
  played to its end in any draughts, a game won against the computer, or half of a Rules
  in action set solved; a win against a friend still doesn't count), Results is third and
  Learn last. It replaces "after New game, for good" above: once the rules are known the
  games played are opened more often, and Learn stays one tap away as the last row, the
  one a phone's menu scrolls to. Not taken from the same prototype: Learn, Puzzles and
  Mini-games as one row of three tiles, or folded under a Practice row.
- **Every home row fits on an upright tablet, the portrait board as large as the room
  left** (2026-12-05, `home-learn.html`'s `fit` take). In portrait the menu's last row
  joins the sheet wherever that leaves the board a room under the row of the player's
  chip and the X at least 48% of the width tall (`home::BOARD_LEAST`); else it scrolls
  under the fade as before. The board then takes the whole room: across the width less
  24 dp each side, from 16 dp under that row to 16 dp above the sheet, or rising into the
  row between the chip and the X, 16 dp from each, where that makes it larger. The 3D
  board, narrower at its far edge, rises until its outline at the row's foot comes within
  16 dp of them (`home::menu_board`). The chip keeps its name unless the room under the
  row is under the line and the badge alone makes the board an eighth larger at least.
  It replaces, in portrait, "where the row would shrink the board, the menu scrolls"
  (2026-11-12) and the board's caps there (80% of the width, 60% of the height, 40 dp
  above and below), which left the 3D board a room only as tall as the flat square. The
  line at 48%: the tablet less its 48 dp navigation bar leaves the board 50% of the width
  with every row, and 16 dp of slack; the iPhone 13 mini, 500 × 1083 dp, would leave it
  28% with Continue's row (139 dp, a 3D board 200 dp across of 500) and 46% without, too
  small, so there the last row stays under the fade and the board keeps 229 dp with
  Continue. At 800 × 1280 the flat board goes from 502 dp (the last row scrolled) to 448
  with every row, the 3D board from 732 × 502 to 653 × 448 beside a name and about
  724 × 496 beside a badge alone. A 20:9 phone 540 dp across (the Pixel 7a) fits every
  row too, its flat board 349 dp → 284. The setup's board in portrait and landscape are
  as they were.
- **Learn's page** holds How to play, Rules in action, and First steps' three sets, on
  the mini-games' list's pattern (back, the title, the draughts switch). How to play is
  lit while it isn't played to its end. Rules in action shows its stars, as a theme in the
  library does; First steps' sets show their levels done as dots.
- **Rules in action is the puzzles' Learn theme**, played on the puzzle screen, its back
  and its end going to Learn (`Shell.puzzle_from`, as `lesson_from` does for How to play).
- **How to play's end card** offers Rules in action (lit, the keys' first), New game with
  the opponent its setup keeps, and Fewer men, with back to Learn under them. It replaces
  Puzzles, New game, and Home: the Learn puzzles it opened are Rules in action now, and
  Fewer men is a short first game for a child who has just learned the moves. Opened from
  Learn, How to play's back goes to Learn.
- **First steps** copies How to play's screen: the board in a puzzle's layout, the panel
  with the set's name, its levels as dots, the goal, its line, and what is left of it.
  One side moves; the moves are lit on a set's first two levels. A move from which the
  goal can't be met any more slides back as a puzzle's wrong move does, costing nothing;
  a search of the one side's moves finds it, a few hundred positions at most. A man
  crowned on the way goes no further in that search unless the crowning meets the goal:
  else a man stepped past a star could crown and come back for it as a king, and nothing
  would ever slide back. Rocks stop a quiet move that ends on one or passes one; a capture
  ignores them, and the levels keep rocks out of capture lines. A level done needs no
  score. The levels done are kept per set, not per draughts (`first_steps.walk = 3`):
  every draughts plays them on 8×8 with the same goals.
- **Stars and rocks** on the board: a gold star with a soft halo, and a grey stone with
  its shadow, drawn by the board shader on the flat board and by the still marks' pass on
  the 3D board, in both renderers. A star goes once a piece stops on it.
- On the 3D board's shorter panel, a level's line under the goal is left out where it
  doesn't fit beside the last level's offer, rather than run under it.

### The lookout and the hint

`coach.html` round 3 take a (2026-11-09). In compact, hint and undo go to icons where
words would crowd whose turn (2026-11-10).

### What each side has taken

Task 052, `game-captured.html` take a in its `row` look (2026-11-09).

In portrait each side's catch is on a glass card of its own, as wide as it, only once it
has taken something, with the last move's pill on glass between (2026-11-14, the user):
the tiles above stand without a bar, so the row under them shouldn't have one either.
Replaces one strip of glass across the bar's width under both catches and the pill.

On the 3D board's table (2026-11-20, task 099) the catch also lies on the table, by the
side of the board of the one who took it, mirrored across the board's middle rather than
turned about it: turned, black's catch lay at the far left, under the landscape's way out
and moves panels. Short askew stacks (`taken3d::STACKS`) chosen over a loose row (it ran
past the board's length by 20 pieces and still read as ordered) and a heap (good, but it
reads as tipped out rather than set down), first built with short askew stacks; towers
of five in a line chosen on review (2026-11-20), the kings past two along the outer line
only, where they clear the towers, and stacked past five. Their shadows are worked out
from discs, in the table's shader and traced in the lit shader for the pieces themselves
(their own shadow and each other's), not by widening the shadow map over the table, which
would have cost the board's shadows a third of their resolution and cut the towers at
its edge. In portrait the table beside the board is off screen; nothing lies in front
of or behind it, where the controls are.
The panels' counts stay: in portrait the table beside the board is off screen.

What each side has taken counts against the draughts' full start, not the game's own
(2026-12-05, task 113): a game set up mid-way or played on from a replay still shows the
pieces gone from the full set as taken, as a player sees them. Counting against the
record's start, tried the same day, showed only what was taken since and was rejected as
wrong.

### The moves panel and the results screen

Task 074 (2026-11-11) and 078 (2026-11-13):

- The moves panel stands under the way out on a tablet and a desktop (2026-11-13): moves
  usually sit at the left and the screen was right-heavy. On a tablet squarer than 3:2 it
  stands above the 3D board where three rows fit. Its glass grows a row a move up to its
  room (2026-11-14); the layout keeps the room, so the board doesn't move.
- The panel scrolls through the whole game (2026-11-12). Before the first move it says
  "No moves yet", centered (2026-11-12/13). The panel and a phone's line have a "Move
  list" head (2026-11-13).
- No accuracy summary at the panel's foot (the user, 2026-11-16): each side's accuracy
  shows in a phone's sheet and the replay, after the moves; a running score beside a game
  in progress adds little for a child. Rejected: the prototype's summary of accuracy and
  marks counted under the panel.
- The results' dates are the day a game ended in the local zone (2026-11-16), the app
  reading the zone's offset as it reads the local day; they were UTC, a day off near
  midnight.
- A phone's moves (task 078's A, `history.html` take d): in landscape a line under what
  each side has taken, opening a sheet beside the board, which stays playable; in
  portrait only the last move in the bar, opening a sheet from the foot under a dim
  layer. Rejected: a strip under the play row (the iPhone's board 256 to 192 dp).
- Marks explained (task 078's B): a legend at the foot of lists one opens, a tip on the
  always-shown panel. The tip's next tap only closes it.
- Who's playing has no results tile (2026-11-13): the games are home's row.
- A face, a new player, or a removal on who's playing takes effect at the next frame's
  start (`shell::change_player`, 2026-11-17), not in the frame that laid home out for the
  player before: that frame drew the new player's pieces on the old size's board, and the
  3D board kept that image while it was prepared for the new size.
- A past game replays on its own screen, opened from its results row (task 078's C). It
  opens at the game's end, on the flat board even with 3D chosen, and its positions are
  played out from the kept moves. Its list's moves are 34 dp taps: a miss shows the next
  move, which the steps correct. Left and Right step the moves from anywhere.
- A replay of a game against the computer, won or lost, opens at the player's first
  blunder (else first mistake), with the bulb on (2026-11-16): the review is for a grown-up
  improving, and that move is what they came to see. A friend's game, or one with
  neither, opens at the end. Rejected: a won game at its end (a child rarely opens the
  review at all).
  The moves' columns put the player's side first where the board is turned for them, so
  a row reads the reply before the move it answers.
- Play from here (2026-11-13): a game from any move of a replay that is neither saved nor
  rated. It shares the replay's head with back; start over returns to the replay's
  position and back to the replay. The game in progress waits in `shell.parked` (53 KB)
  rather than a second `game::Game` (132 KB). Its moves are numbered on from the replay's
  (`Game.ply0`).
- That such a game doesn't count is one dim line over the replay's board (2026-11-13):
  read before the board, as what the position is for. It replaced, the same day, a pill
  on the way out, a note under the button, an info sign with a card, and a line under
  the board (`git log --grep 'replay' --since 2026-11-13`).
- Mini-games (2026-12-05, task 113): a door on home of their own, a list screen as the
  puzzles' library is laid out, and the choice before a game as home's setup in another
  mode, its groups (against, sides, turns) lifted into functions both modes call; back
  from it goes to the list. A mini-game is played on the game screen as a game from a
  replay is (a trial game): the game in progress set aside, nothing saved, nothing in
  Results or the history, no rating moved. Its goal takes the hint's place in the panel,
  and there is no lookout or moves' marks, since the point is to work the goal out. Its
  end card says won or lost, and the best kept so far. Rejected: a game screen of its
  own, which would repeat the board, the panel and the moves.
- A mini-game's end (2026-12-05, task 113's 07): the card's tiles carry their words as
  the prototype has them (Mini-games, Play again, and against the computer the other
  side, in every mini-game since each plays from either side), replacing the game end's
  two icon tiles, which said too little on a card a child reads. Once it has ended, undo
  move is dimmed and takes no tap, as the hint is at a game's end: a mini-game's end is
  kept at once, its best with it, and its card says what comes next. A game's undo
  still takes its ending back ([ai](ai.md)).
- A mini-game's back goes where its setup was opened from (the user, 2026-12-05):
  opened from First steps' set end or How to play's end card, the setup's back and the
  game's way out go to Learn, and the end card's way back says Learn; from the
  mini-games' list, back to it. It replaces back from a setup always going to the list
  (above), which took a learner who never opened the list there.
- No count in Give-away (the user, 2026-12-05): its panel shows none of the draw's
  counts, as "White must win in 3 moves" names as the side to win the one losing.
  Checked against the rest: Race to king ends at the first king, so no count can start;
  King's chase and Hare and hounds run none; in Catch the king the lone king's count is
  the goal itself; Fewer men, Mini draughts and Two ahead are games whose counts mean
  what they say. A draw in Give-away comes unannounced, kept so (the user, 2026-12-05):
  a side that wants to lose can always give its pieces to a king, so the draw only
  meets one trying to win.
- Catch the king's lone king holding out is its win (the user, 2026-12-05): a draw in
  that game is the lone king's goal met, so the end card says won (with a friend, "The
  lone king wins") and the best keeps the level beaten (`game::mini_winner`). It replaces
  bests keeping wins only, under which the lone king's side said "Not won yet" whatever
  it held. Every other mini-game's draw still keeps nothing.
- King's chase's "new best" only above 0 (2026-12-05): a first result of none taken or
  home said "New best: 0 of 4!"; it now says the best as it stands.
- The testers' layout faults (2026-12-05): a mini-game's setup fits its groups, play
  included, where it ran past the foot: its draughts' tiles go short (96 dp) before
  anything scrolls, and on a phone in landscape the groups after the draughts and play
  go to a second column (at most 300 dp) rather than scroll, as the name stays in the
  head; on a phone in portrait the board shows above, smaller, as in the other setups,
  rather than going. Fewer men's rows tiles are a stacked tap tall, not a board's. A goal
  too long for one line even in the small face wraps to two, the rest kept on one as
  before. How to play's end card in portrait sits between the top bar and the
  foot over the panel. A theme's page with its head a column keeps the name over the
  levels and the count in the body face on glass. A side-by-side tile's word too wide
  even in the small face breaks onto two lines beside its icon (Estonian's undo).
- The next four mini-games (2026-12-05, task 113's 07) join the list as rows of their
  own, eight in all, with icons drawn as the others': Hare and hounds the Mini-games
  door's (`03-games`, four hounds over the hare; since replaced by the hare, below), Catch the king the concept's endgame
  icon (`06-endgame`), Mini draughts a small board, Two ahead a plus and two men. A
  game's sides, their names and how their pieces look are data on `game::Mini`, so the setup's
  tiles and the end's other side need no code per game. Mini draughts' 6×6 board needed
  nothing new on either board: both are sized by the row.
- A mini-game's sides by their names (2026-12-05): where its sides differ, the play
  panel and the end card say whose turn it is and who won by the sides' names ("The
  hounds win", a friend's King's chase "The men win, 3 to 1"), and show each side's
  piece as the board has it, rather than a game's White and Black and a crowned winner,
  which showed the hounds' win as a crowned light piece under "White wins".
- The draughts in a mini-game's setup (2026-12-05), replacing the draughts switch on the
  mini-games' list: the list's games don't all depend on the draughts, and a switch over
  Hare and hounds said otherwise. The setup offers the draughts beside whom to play and
  the side for each game whose board or rules depend on them: Race to king, King's chase,
  Give-away, Fewer men and Two ahead (the board), and Catch the king (three kings in
  both, their places and the counts differing). Hare and hounds is the same game in every draughts, 8×8 with no
  captures, and shows none. Mini draughts plays Russian's rules only (the user, the same
  day, replacing a choice of three that played Russian's 6×6 and the others' alike), so
  it shows none either and its list's best is its Russian best (`game::Mini.base`). The
  list shows each game's best over every draughts, which is honest whichever draughts was
  played and needs nothing remembered about the last setup; the bests are still kept per
  draughts. The setup's draughts is settings' own, as the switch's was.
- King's chase's side tiles are 100 dp tall (2026-12-05, `home::SIDE_NOTED_H`): their
  piece, the side's name and its best ("Best 2 / 4") need about 80 dp, and a stacked
  tile's 72 put the piece over the tile's top and clipped the best at its foot. The other
  games' side tiles, a piece and a name, keep the 72.
- No moves in a mini-game (2026-12-05), replacing its moves' list: a mini-game keeps no
  moves, so its list said "No moves yet" above the board all game, even at the end. It
  is laid out as a game with the moves hidden is, whatever the Moves setting.
- Hare and hounds' pieces carry icons (2026-12-05), replacing a crowned black hare and
  white hounds: the hare is a white piece with the players' hare badge's animal on its
  face in the crown's place and color, on both boards and wherever its piece shows alone
  (the setup, the panel, the end card); the hounds are black men with a howling wolf's
  head there (2026-12-05: `assets/badges/wolf.svg`, since 2026-12-08 `howling-wolf.svg`, the
  name `wolf` going to the badge's; traced from the user's drawing, its
  mouth smooth and open, with no teeth). The
  game's icon in the list, the setup and the panel is the same hare (`gui::HARE`),
  replacing four men over a ring, which stays the Mini-games door's. The user chose the
  badge's hare over a new drawing. The icons are baked as the badges are
  (`badges::piece_icons`, a distance field per icon from its SVG), into a small texture
  the flat pieces' pipeline reads and the 3D board bakes into the crown's map, in its
  other channels (RGBA16F); the UI's icon reads the badges' own texture. The wolf is its
  SVG named in `badges::piece_icon_svg`, the crown's map's third channel. A piece's look takes two values for them
  (`board::HARE`, `HOUND`), its own whatever the Kings setting, so the hare is one disc
  with its icon on a board of stacked kings too. Rejected: a hare drawn in strokes for
  the purpose, which the user set aside for the badge's. Each icon's cell is the
  animal's with the distance's spread round it (`badges::ICON_CELL`, 2026-12-05): the
  cell ended inside the crown's map, its distance jumping there to the outside value, and
  the face's screen derivative across the jump filled stripes along the cell's edge in
  the crown's color on the hounds and lit a square round the hare. Rejected: clamping
  the icon's distance in the shader, which leaves the jump where a shape nears its cell's
  edge.

### Board and pieces

**The flat board**: the lip, flat-topped pieces with one groove, and calm warm wood follow
the close-up boards chosen 2026-11-07. Kings are a stack of two discs, as in Estonian
play; a stack's rings go round its foot (2026-11-08).

**The 3D board**

- The game screen round it is `game3d.html`'s `corners`; the portrait camera at 65° down
  (2026-11-09).
- The pieces' occlusion of the field goes into a map only where squares changed (task
  059), centered on the piece and reaching 5 × 5 squares (task 086, 2026-11-13): 3 × 3
  cut it off in a line.
- The crown is a 256² map drawn once (task 059): evaluated live it was a third of a frame
  with 16 kings on the Pixel 7a. The backdrop is kept as an image: its grade was 7% of
  the frame. A dark king's crown is gold, as on the flat board (2026-11-12).
- With the plain fade, the board's ambient is dimmed as a theme without a photograph.
- Getting ready is a step a frame (task 042).
- The raised board's material is one choice for every season (task 080, 2026-11-13):
  Auto, Wood, Stone, or Carved (`looks::of`), kept as the player's `material`. Rejected:
  a material per season, which matters only to a child liking one season's stone and
  another's wood.
- The twelve looks as built stand (the user, 2026-11-16), summer's stone given veins and
  cracks of its own, tuned in the 3D prototype's panel. Set aside: task 041's temple take,
  the amber reading as an inlay, and the carved motifs' size against the images'.
- Settings' board pictures are shots baked into one atlas in git
  (`tools/assets/board_thumbs.py`): 640 × 420 and 117 KB as ASTC, then 2560 × 420 and
  478 KB with the Pieces and Table pictures (2026-11-20), each season's sixteen. The
  thumbnails lay their slots 8 across (2026-11-20): in one column, 72 slots were 7560 px
  tall, past the 4096 some phones' GPUs take. Rejected: drawing them at run time (every
  look baked), a second texture (another binding in the UI's shader).
- The 180° turn keeps its size and eases on a sine over 0.7 s (2026-11-12): refitting it
  at each angle drew the eye. The flat board's turn fades its pieces 0.15 s each way.
- A friend's game doesn't turn the board by default, and on the 3D board begins in the
  top view (2026-11-12): the far player would watch it spin every move.
- The zoom sits at the room's bottom at the rest angle and in its middle in the top view
  (2026-11-16): at the bottom the top view looked low on a desktop. Centered it is a bit
  smaller where the panels and buttons stand in the way (a tablet's field 735 dp, was 796).
  On a desktop the top view's zoom reaches down past the frame margin to a gap above the
  window's foot, and sits lower where the middle isn't clear (2026-11-16): held down by
  what each side has taken, it left the space under it empty (field about 7% larger at
  1204 × 758 pt). The rest angle and a tablet stay as they were.
- The game's view and zoom are kept in the player's file (`view = top`, `zoom = on`) and
  come back at launch and with each game (2026-11-16), but not those a friend's game
  across the table sets for itself.
- On a desktop the 3D game's frame is raised by half its top margin (2026-11-16): the
  board, its near edge low and thick, looked low at rest and zoomed. What each side has
  taken above it is two cards either side of the middle, as in portrait, and the zoom keeps
  the whole board under them, frame and all; on a tablet, with no margin to give, only the
  field, else its top view's zoom was no larger than the board at rest.

**States and captures**

- A capture's count is pips (`count=a`); a number needs a child who reads digits. It shows
  on a mistake while a capture is due, and stays, counting down, to the capture's end
  (2026-11-12).
- The must-capture pulse ends once a move is played (2026-11-09).
- A capture of many jumps is never played by itself in a game (2026-11-09), so the child
  learns the way. The 3D board lights a missed capture's next stops.
- A puzzle's board makes captures by hand with none of the game's help (2026-11-08).
- Pieces a capture has jumped go see-through (0.35) until it ends (2026-11-12): a king's
  capture turning back had them in its way.
- Taps during a capture (2026-11-11): any of its ways may be taken (`rules::ways`); a
  square passed on the way is no stop and no mistake (`board::passes`); a last square
  further on plays the capture when every way there takes the same pieces; a stop shows
  the piece hopping (`board::hop`); a tap on the selected piece puts it down.

- Winter stone uses Cloud breccia on the dark squares and frame, with satin ivory
  and dark slate pieces at 0.3 roughness (2026-11-19). The subdued veins keep the
  pieces distinct while the close view shows the mineral pockets. This replaces
  the slate squares and grey-cloud marble frame. Marble 2 remains selectable.
  The frame keeps its marble through the rounded edge because the blue tint and
  outer line gave it a halo. The ivory and slate pieces use zero scattering. Its
  pieces are now black marble (2026-11-20, "The 3D pieces follow the board", under
  "Controls").
- The sun's micro-shadowing on the field leaves out the pieces' occlusion of it (2026-11-22,
  task 107, builder 31's candidate D, `build/notes/builder-31/`): Filament's term scaled the
  sun by `nl / sqrt(1 - ao)` with the pieces' share of `ao` in it, which darkened a halo on
  each piece's lit side, where nothing blocks the sun (the shadow map draws the real
  shadow), most at the menu's low sun. The pieces' occlusion still darkens the field's
  ambient light. This changes the game's look. Rejected: the halo's strength or reach
  turned down (`--halo`, `--halo-reach`, 0.6 and 0.35), which kept a lighter ring.

## Fonts

Libertinus Sans, in the style of Optima. Tenor Sans (the proof of concept's), Belleza, and
Marcellus were compared in Estonian; Tenor Sans is the runner-up, one weight only. One
face, for one atlas.

The title and figures faces hold only their characters (they were 71% of the atlas), and
the atlas is R8 with only the rows used: on the Pixel 7a 1.0 MiB where every glyph in
power-of-two RGBA took 16 MiB.

## GPU memory

- Large allocations are their own size (`patches/SDL/0003`), not upstream's shared 64 MiB
  blocks, and exact, not rounded (2026-11-08): SDL makes the new screen before releasing
  the old, so a freed block can't be reused, and rounding wastes 10 to 22 MiB.
- `gfx::flush()` between short-lived resources took the tablet's GL mtrack at home from
  60.7 to 36.4 MB; `mallopt(M_PURGE_ALL, 0)` after launch the native heap from 42.6 to
  26.7 MB.
- The 3D bake doesn't clear its surfaces (2026-11-09): each kept a cycled copy, 85 MB on
  the Pixel 7a.
- The 3D board gave back its pass's targets a second after it last drew (2026-11-11);
  replaced on 2026-11-14: it keeps them while it is on screen, giving them back once a
  screen without the board shows or the app goes to the background (iOS at the first
  frame without focus). The second's release cost every move after a pause +4 ms on the
  M1 Pro and +13 ms on the iPhone 13 mini, and allocations on every turn, for memory no
  other app wanted while ours was in front; the headless 3D game at 1280 × 800 holds 171
  MB at rest against 144 (ngfx, memoryless 4× targets, 153 against 146). On the iPhone 13
  mini the 3D game left for the app switcher and for other apps four times, once over 10 s,
  and came back each time, not ended for the release's GPU work. Rejected: a longer delay.
- A phone bakes the plan and the frame map at 1024 texels a side (2026-11-14), each texel
  the average of the full bake's 2 × 2 samples (`BAKE_FRAG`'s `tone.w`): its field spans
  about a thousand pixels, so 2048 gave two texels a pixel. Baked at 1024 plainly, the
  wood came out twice as coarse (98 of 255 off the 2048 bake); averaged, 35 to 45. Memory
  at the Pixel 7a's size 149 → 116 MB on gfx, 140 → 91 on ngfx. Phones are `gui::phone`,
  so a narrow desktop window takes 1024 too. Rejected: the plan's normal as RG8, whose
  dropped channels change the look.
- Not done: drawing straight into the swapchain (9.6 MiB for a large gfx patch), halving
  the worker's tables (3 MB).
- Antialiasing is 4× MSAA on both renderers (gfx; ngfx from 2026-11-12, task 077): SMAA
  looks the same and costs more (M1 Pro 3.05 against 3.49 ms; Pixel 7a 11.4 against
  12.5; 2026-11-16, an AMD Radeon iGPU on Windows, Vulkan, 2880×1800 uncapped, median
  of 5: 4.12 against 4.40 ms, memory at rest the same, so x86 desktops keep MSAA too).
  SMAA, none, and 2 × 2 supersampling stay for comparing (`--aa`, the A key).
- The manor room antialiased by SMAA, the board alone still by 4× MSAA (2026-11-24, task
  115; this narrows the entry above to the board). MSAA shades an edge pixel once a triangle
  touching it, so its cost is the edge pixels times the shader there; the room's books,
  mouldings and bars are many edges under its dearest shaders. SMAA's three flat passes
  cost less: the Galaxy Tab 1 to 10 ms less, the Pixel 7a 1.5 to 3 (even straight down), the
  4090 at 5120 × 2880 0.2 with HDR on in both. Its look is close to MSAA's. With HDR, SMAA
  runs after the tonemap, on the 8-bit picture (before, HDR came only with MSAA, so the
  desktop's first SMAA runs also skipped HDR). The light tuner's default; the app shows no
  room yet, so its default stays MSAA until it does.
  ngfx's FXAA is gone: it blurred surfaces.
- 2× MSAA for a slow device (task 081, 2026-11-13): on Android, a 3D board too slow for
  the display drops the pass to 2× (`render3d::FEW_SAMPLES`), and asks for 60 Hz only if
  still slow. The A33's Mali-G68 draws 2× a quarter cheaper. Rejected: a list of slow
  GPUs, SMAA or none as the fallback, switching back mid-game. Slow was 60 frames
  averaging over 1.25 refreshes until 2026-12-08 (below).
- Slow is missing refreshes (2026-12-08, task 114), replacing task 081's average over
  1.25 refreshes: over 60 frames of the ready 3D board, the display's refreshes in that
  time less the frames drawn, more than one in twenty, each gap counted as at most three
  refreshes so one long frame can't (`frame_pace`, now in Goose and tested headless; the
  C only reads the rate and asks for 60 Hz). On the Galaxy Tab A11+ in
  portrait the turned wood's frames at 2× came 13.6 ms apart, 1.22 refreshes, so the old
  rule kept 90 Hz and a quarter of the frames showed for two refreshes; a steady 60 looks
  smoother than 90 missing one refresh in four. One in ten was tried first: with the
  pieces' finest figure left out on Android (below), portrait's 2× missed about one in 14
  and stayed at 90 Hz with 9% of its frames dropped. A board missing one in twenty or
  fewer keeps the display's rate (the tablet's winter stones at 2×, about 1 to 3%). Rejected: counting each gap over 1.5 refreshes as a miss
  (the loop's clock jitters a gap long and the next short with nothing missed).

## The 3D board on devices

The current numbers are in [the architecture](../architecture/rendering.md); how they came
to be is in tasks 042, 059, 071, 081, and 086.

- Shader variants per material (2026-11-20, task 094): the pieces' materials and the
  winter slab and the table in one bake and one lit shader took the Pixel 7a from 1.6 s
  to 3.0 s to get the board ready, almost all of it the driver compiling branches the
  look never takes. Each look now compiles only its own variant (the bake in three, the
  lit shader in four per shadow filter, the board's scattering only in the desktop's),
  1.9 s. Rejected: fewer call sites alone (`plan`'s second call was cheap), and Vulkan
  specialization constants, which goose_gfx doesn't offer and which ngfx's offline
  Slang compile would need as variants anyway.

- A bar while the 3D board gets ready (2026-11-20, task 101): the words alone left a
  phone's 2 to 3 s without a sign of how long. The words stay, under a thin white bar
  with rounded ends over a faint track: take d of five in `prototypes/loading.html`,
  chosen on review over take a (the bar under the words, a tick at each end), which was
  built first; not the bar alone, nor one across the board's foot. It fills by each step's time on the Pixel 7a, fixed in the code:
  counted by steps, it stalled at its start on the bake's 0.85 s compile and ran through
  the 40 quick bands after. Rejected: timing the steps on the device as they run (the
  first run has nothing to go by). On the Mac the setup takes most of the time (1.5 s
  headless on an M1 Pro), so the bar waits at its start there.

- 60 Hz for a slow 3D board (task 056): the timing above asks for 60 Hz on the surface
  (`ANativeWindow_setFrameRate`) while the 3D board draws. The A33 ignores it.
- Baking the field's shadow with the shadow map was dropped (2026-11-09): the camera's
  turn went to 8.4 ms but every frame drawing the shadow map to 11.5.
- The shadow map's pass culls nothing (task 086, 2026-11-13, replacing task 084's
  back-face culling): culling leaked light through single texels where a piece's top
  curves away; both faces cost the A33 about 0.15M cycles on a moving frame. Front-face
  culling left acne on the pieces' feet.
- Shadow taps by platform (tasks 081 and 086, 2026-11-13): 16 over 7 × 7 texels on a
  desktop and iOS (`SHADOW_MANY`), 9 over 5 × 5 on an Android tablet, 4 over 3 × 3 on an
  Android phone (`gui::phone`, `render3d::set_shadow`), the 4 saving the A33 7% of its
  frame. Told by screen, not timed: timing starts a phone on the 9. Rejected: one shader
  branching on a uniform (the 9's registers on the A33), 9 taps over a wider grid
  (stippled), an analytic disc shadow (discs only).
- The shadow map is fitted to the board along the light (`render3d::plan_light`, task
  086), 2.1× the field's texels, for the same cost on the A33. Rejected: baking the
  field's shadow when pieces move (8.7M cycles on the A33), PCSS, VSM family, shadow
  volumes; the list is in task 086.
- Three shadow filters kept (2026-11-14, reviewed): two would put the Android tablet on
  the 4, whose steps crawl on its larger pieces, or the 16, 0.5 to 0.6 M cycles a frame
  over the 9 on a Mali. They cost an `#ifdef` and a Slang module each; one lit pipeline
  pair is ever made. Rejected: one filter for phones and tablets by screen size alone.
- The table takes the key's shadow map where it covers it (2026-11-21, task 107), with
  the same filter and its own pipeline per filter, min() with the board's outline swept
  along the light; before, the outline alone, whose soft edge left the board floating.
  The map isn't widened; the pieces on the table keep their discs.
- The games table stands on a pedestal with four scroll legs (2026-11-21, task 107;
  option A of `build/notes/games-table/`, the closest to style-01's): built with the top
  as one mesh and drawn in the game too, where the top hides it, for 6,480 more
  triangles (the column at 24 segments, its silhouette's chord under a millimetre; a leg
  41 sections of 12 points). The legs are swept sections (`mesh::bar`), not extruded
  outlines with flat faces, so a curl like the scroll needs no triangulation. The room's
  floor takes the base's shadow analytically (the column and three segments a leg), as
  it did the turned foot, which it replaces; the base takes the top's shadow the same
  way, and none from the shadow map. The top's size (the game's 1.05 m or task 109's
  0.80 m) is left open: the light tuner's `--table-top`. Rejected for now: Poly Haven's
  column (option B, the fallback if the urn reads heavy) and a tripod (C, which tips).
- The library's shell is lit as a room of its own (2026-11-21, task 107's light round,
  against ChatGPT repaints of our own room): its indirect light is baked on the CPU when
  the room turns on and again when the sun, the room's light, the tree or the table's top
  changes, never per frame (`model3d::room_light`, `render3d::bake_room_light`, about
  57 ms on an M-series Mac, into fixed buffers). A grid of 12,555 probes 0.3 m apart
  (31 × 27 × 15 over the plan, into the niches) keeps per colour a constant and a
  direction (two bands of spherical harmonics, the clamped cosine folded in), in a
  465 × 81 RGBA16F atlas of 0.3 MB that `ROOM_FRAG` reads with six taps. Two sources: the
  sky seen through each niche's outline, past the lace, the table's top shading what is
  under it (the room's large-scale occlusion); and the sun's patches thrown back once,
  from 1,080 rays traced through the three windows' glazing into 0.25 m bins on the floor,
  walls, sills, reveals and table, their colour taken 60% to grey (an amber sun off
  orange oak alone turned the ceiling peach). The fine occlusion stays the mesh's own per
  vertex and the floor's analytic bands. The probes replace most of the harmonics and the
  flat bounce on the room's surfaces only (`rooms::Room.baked`); the board, the table and
  the game keep their light, and the game's shot is unchanged. Rejected: SSAO (a pass a
  frame, and it darkens only what the screen shows, not the light the room throws back);
  per-vertex light (the floor and walls are a few large quads, so a patch's bounce has
  nowhere to land); a lightmap per surface (an unwrap of the shell, and the curtains and
  table left out); baking on the GPU (a pipeline and passes in both renderers for what
  the CPU does in tens of milliseconds once).
- The shell's sun is sharper and stronger than the game's window (2026-11-21,
  `rooms::Room.shell_sun`): its penumbra widens 0.0055 a unit of distance, about the sun's
  disc (0.0047), not the game's 0.012, and the sun on the room's surfaces is 2.2 times the
  board's, so its patches read against the room's exposure as the references' do.
- The window's glow is a small bloom (2026-11-21, `render3d::bloom_pass`): the room's image
  shrunk to a quarter, what is near white kept (the least channel over 0.72, so the
  glass, the sky and the backlit lace glow and the board's sunlit maple doesn't), blurred,
  and added back in linear light. Only where the pass draws into another target than the
  kept image (the tuner's), as the app shows no shell yet. No rays or shafts.
- The waxed floor and the curtains' brass reflect the room analytically (2026-11-21, after
  the gilt and brass study's proposal): the reflected ray meets the shell's box, whose
  surface there (wainscot, paper, the doors' paint, plaster, the floor's mean) is lit by
  the probes and the sun through the windows, and on the window wall the three windows as
  soft rectangles with their bars and the view out's light; mixed toward the room's light
  that way as the lobe widens. Only the floor and the brass see it sharply: the
  panelling's grain aliased a window's edge. About 1.1 ms a frame at 1600 × 1000 on the
  Mac, the heaviest part of the round. The polished table (TABLE_FRAG, the game's shader)
  is left for later. Rejected: a cube map (a pass per face, and the room changes with the
  sun), screen-space reflections (a frame's pass, and the windows are often off screen).
- The brass is antialiased by its normals' spread (2026-11-23): its lobe's alpha² grows by
  the normal's screen derivatives, `|dFdx n|² + |dFdy n|²` (Tokuyoshi and Kaplanyan's
  kernel, its variance half a pixel), at most 0.5, where the room's other surfaces keep
  0.3 of it to at most 0.3; and it sees the room's box sharp over half its pixel's spread
  of reflected directions, not a quarter. The door's lever broke its highlights into
  dashes and the hinges sparkled (the sun's leaves on the walls they reflect) as the eye
  moved; now they hold, the brass a little softer close up. The books' gilt keeps the old
  values. Rejected: the kernel alone at the paper's half-pixel variance (the lever's dashes
  and the hinges' sparkles stayed), the full pixel's spread (the brass went dull, its
  windows gone).
- The oak outside is blurred once when put on the GPU (2026-11-21, `render3d::soften`,
  sigma 3.5 texels, `view_out::OAK_SOFT`), as out of focus as the band's trees: the user
  found it too crisp. Rejected for now: depth of field over the frame.
- The library's probes sit half a step in from every surface (2026-11-21, task 107's
  leftovers; replaces the grid above, 31 × 27 × 15 from the far wall, the window wall and
  the floor): 30 × 26 × 13 probes from 0.15 m in, 10,140 in a 390 × 78 atlas, about 45 ms
  to bake. The old grid put probes in the end walls' and the floor's planes, and a
  surface's lookup half a step out mixed them with the next row. A probe within 0.2 m in
  front of a sun patch's surface takes none of that patch (`room_light::OWN_ROW`): that
  row is what the surface reads, a flat surface doesn't light itself, and two bands of
  harmonics with a strong patch behind ring dark on the far side, which showed as a soft
  dark band across the doors. The cost: the floor and walls within 0.2 m of a corner miss
  a little of the other surface's bounce. Rejected: clamping the direction to the
  constant (no negatives, but a strong patch behind still eats the rest of the light).
- The shell's tree casts finer, softer limbs than the game's (2026-11-21,
  `rooms::SHELL_LIMBS`, `trees::View.wood`): its trunk and limbs drawn half as wide and
  blurred three times as much in the map, so they cross the sun's patches as soft streaks
  like the blurred oak outside, not bold bars. The game's tree is unchanged. Rejected:
  moving the crown so no limb crosses a window (the limbs fan from a trunk behind a pier
  across all three). The half width is replaced by full width (2026-12-08, below).
- The floor before a door's opening keeps no darker wax band (2026-11-21): people walk
  through there; its contact line sits at the threshold's nose (3 cm out), not the
  plinth's lip (5 cm), and the wainscot's dark band is fainter there. The plinth and the
  wainscot's cap are mitred into the room's inside corners, not overlapped square.
- The library's bookcases are two tall open oak cases built into the hall wall either
  side of the door (2026-11-21, task 107; option B of `build/notes/bookcases/`,
  `room_shell::bookcase_at`, `bookcases.goose`): 1.2 m wide with 8 cm of papered wall to
  the architrave, a folio base 0.45 m deep whose 35 mm ledge carries the wainscot cap's
  line at 1.20 m, an upper case 0.30 m deep whose 140 mm cornice is the architrave
  head's band (2.70 to 2.84 m), two bays a case, pilaster strips with sunk panels, the
  wainscot's oak and plinth. They are openings of the shell's own kind, so the wainscot
  and the paper stop at their sides as at a door; the wainscot's cap runs into the ledge,
  and the strip of wall left by the door is paper over a plain plinth. Built with the
  shell, one mesh, one draw. Small choices made here: the shelves stand 4 mm back from
  the case's face; the sunk panels are 6 mm deep inside a 12 mm rim; the backs, shelves
  and sides inside carry a fixed occlusion (0.35 to 0.55); no busts or urns on the tops
  yet. The baked light sees the cases' fronts as a dark surface on the hall wall
  (`room_light::CASE_ALBEDO`, the sun's patches met at their fronts), and the floor's
  reflection sees them dark. Rejected: the low case (A, reads as a sideboard) and the
  concepts' glazed case here (C, kept for the stove wall).
- The library's rug is drawn by the floor's shader, not as a mesh (2026-11-24, task 107,
  `build/notes/rug-build/`): a rectangle in the room's frame round the table, its picture
  sampled where the eye's ray meets its top 8 mm up, its side where the ray meets the
  floor under it. The rug then takes all of the
  floor's light for one texture tap and a few comparisons in the floor's shader, and adds
  no draw, pipeline or material group; the floor's mirror and the herringbone's joints
  and wax fade out under it. Its size and place (3 by 2 m along the window wall, its middle 0.1 m into the room from
  the table's, so 0.2 m of floor shows before the window wall) are task 109's plan; the
  0.1 m is a choice made here. Rejected: a mesh of its own with the floor's lighting in a
  new group (a second floor shader and pipeline for a few millimetres of side), and the
  rug in the room's probes' bake (the floor's mean albedo stands for it).
- The rug's picture is ChatGPT's (`design/manor/pieces/library-rug-01.png`), cut from its
  floor and scaled to the pile (2026-11-25, task 107, `build/notes/rug-swap/`; replaces
  the 2026-11-24 choice of a design drawn by our own baker, which the user found read as
  clip-art beside it). The rug went from 3 by 2.2 m to 3 by 2 m so the picture keeps its
  3:2. The baker (`tools/materials/rug.py`) keeps only what the picture lacks: a little
  more wear where the chairs stand and along the walk. The fringes were removed at the
  user's word (2026-11-25, `build/notes/rug-swap/no-fringe/`): the rug ends at its pile,
  with no cream end band or tufts, and the contact shadow runs round all four sides. The
  pile's colours are stored at the shader's 2.2 gamma, not sRGB's curve, so its darks
  aren't darkened by the decode; no tint or scale goes on the albedo (a grey stand-in
  lit in its place gave the room's light, and the rug under it reads as the picture
  within the tone curve's toe). The edge as the concepts: the side at 0.3 of the pile,
  the floor's contact to 0.4 over 3.5 cm, the floor's mirror stopping at the rug.
  Rejected: our own drawn design (too clean, graphic) and the first download-based bake (a
  photograph with wrinkles in its colour).
- The rug's pile is matt, as Cycles' rug (`scene.py`'s Principled at Specular IOR Level 0,
  roughness 1, no sheen, a sharp-edged box): no reflection at all, the windows' and the
  sun's included, and the picture's colour unchanged to its edge (2026-12-08, the rug's
  parity with Cycles; replaces the pile's dielectric reflection of f0 0.04, a quarter
  brighter toward grazing as a faint sheen, and darkened over its last 4 mm as rolled
  over). Those had nothing in Cycles behind them: the rug shone at grazing where Cycles'
  is dull. The side keeps its 0.3, which stands in for the box's side the floor's shader
  lights as the top.
- The library's stove is option A of `build/notes/stove/` (2026-11-24, task 107,
  `build/notes/stove-build/`; `room_shell::stove`): a pale celadon corner stove with a cut
  front corner, 3.42 m to its crest's top, in the corner of the hall wall and the stove's
  end wall, 6 cm off both, the brass warming-niche door on face A (toward the room's
  length, which the views see) rather than the windows' face where style-01 has it. Part
  of the shell's mesh (about 1,200 triangles), its tiles, joints, tilts and relief drawn by
  the glaze in the metals' material group, which already sees the room's box sharply, so
  no group, pipeline or draw is added; the relief comes from a 256 × 256 atlas made in
  Goose at startup, as the paint's relief tile is, not from a baked PNG. The crown is a
  part that can be swapped (`stove_crown`: A's crest, or B's flat top with ball finials,
  the light tuner's `--stove-crown`). The baked light takes the stove as its albedo on the
  walls' planes behind it; it casts no sun shadow and the corners' map doesn't shade it.
  Small choices made here: the wainscot stops 1.13 m from the corner on both walls (2 cm
  past the plinth's torus), its cap returned; the colour is the research's #cdd5be, the
  grout #a8a698; the crest's plates aren't pierced yet and the glaze has no crazing.
  Rejected: the tiles as geometry (four times the triangles, and a tile's tilt and roll
  are what the shader does better), and a material group of its own for the glaze (more
  pipelines per tier and in the mirror for a few percent of one view's pixels).
- The library's stove is rebuilt as round 2 of `build/notes/stove-2/` (2026-12-05, task 107,
  `build/notes/stove-3/`), replacing option A's corner stove above: after `style-01` and
  `library-stove-01` for its shape and bands, `library-stove-03` for its frieze, cornice and
  crest. It stands across the corner, a front of four tiles (0.96 m) turned 45° to face the
  room's middle, sides 0.22 m square to it with reeded pilasters, and returns 0.30 m square
  into the walls, 6 cm short of them; heights as `-01`: the waist 1.38 to 1.54 m, six rows
  of 0.245 m to 3.01 m, the ledge's top at 3.40 m. The brass door is the built one, hinges
  on its left seen from the room, centred on the front at 0.40 to 0.70 m. The cornice's
  profile is read from `-03`'s corner, where every member is full and none is recessed
  deeply: a fillet under the ledge where the paper design had a cyma, and the small and
  large egg-and-dart ovolos full, their fullest high, under fillets that stand nearly as
  far out. Small choices made here: the wainscot stops 1.11 m from the corner on both
  walls; the mouldings die into the walls 1 cm short; the front's tiles in running bond,
  the sides' and returns' stacked; the lower body's 0.26 × 0.27 m. Rejected: keeping the
  old stove behind a switch (the old binary gives the comparison).
- After the user's review of the rebuilt stove (2026-12-05, task 107, `build/notes/stove-3/`),
  three changes replace the entry above's heights, door and paper. The waist moves 17 cm
  down to 1.21–1.37 m, where style-01 has it. Under it are three rows of 0.30 m, and over it
  six rows of 0.27 m to 3.01 m.
  The door is 0.44 × 0.48 m at 0.36–0.84 m: style-01's height and place, with a width
  between style-01's 0.40 m and library-stove-01's 0.50 m. Its hinges stay on its left seen
  from the room. By default the door is left out, since the stove was likelier fired from the
  hall (the user's choice); the tuner's `--stove-door on` brings it back.
  The wainscot and the paper stay as the entry above has them, the wainscot stopping
  1.11 m from the corner on both walls. Only the strips from the corner to the
  wainscot's ends, beside and behind the stove, carry no paper. There they are plaster
  painted flat, from the floor to the cornice's foot. The paint is the paper's ground mixed
  with the room's limewash, 0.25 of the limewash (`shell_mesh::strip_tone`, the tuner's
  `--strip-tone`; `room_light::strip_albedo`): a warm brown in the paper's hue, a step
  lighter than its ground, so the strip reads as painted to sit with the paper. It replaces
  0.7, a grey-beige near the stove's cream, which the user found too white beside the paper
  (2026-12-07): Padise's band is the paper's own colour, not a light one. The cue is Padise manor's Green room,
  where a plain painted band runs behind the corner stove (`agents/design.md`). The sources on the page agree that the wall behind a stove
  was a plastered masonry fire wall, but differ on whether paper then covered it.
  Rejected: paper up to the stove, as style-01 draws it, because the user found the
  slivers of paper beside the stove odd. Also rejected: a limewashed plaster field 1.30 m
  out, running on to the salon door's architrave, because the user wanted the wainscot
  and the paper kept as they were. Also rejected: the strips in the paper's own ground,
  which read as a dark gap, and at first 0.3 and 0.5 of the limewash as too quiet, until
  the darker strip was asked for (above).
  The strips' height is replaced by the entry after next: they stop at the stove's top.
- The stove's bands in relief come from an atlas baked in Python and built into the
  program (2026-12-05, task 107 stage 2, `build/notes/stove-4/`), replacing the atlas made
  in Goose at startup that the 2026-11-24 entry above chose. The motifs (acanthus,
  rosettes, egg-and-dart) are too fine to write by hand in Goose, and the lace's mask has
  the same precedent. `tools/materials/stove_ornament.py` draws each band's repeat as
  heights in metres and writes `design/materials/stove_ornament.png`: 1024² RGBA, with the
  slopes along and up the band, the height, and the cavity. The cells are the frieze's
  0.32 m repeat, the sides' acanthus spray, the large egg-and-dart (40 mm), the small one
  (25 mm), the small eggs (20 mm) and the waist's running acanthus (0.14 m). The doors'
  handle's relief is still made at startup, and goes into the atlas's spare corner, so no
  texture is added. Each face holds whole repeats from its corners, so the mitres fall
  between them, and the returns count from their inner corner. The relief shades only, as
  normals and pooled glaze; no geometry is added. Rejected: -01's round pearls under the
  ledge (-03's small egg-and-dart rules there), and, for now, -03's half palmettes at the
  front's ends.
- After stage 2's review (2026-12-05, task 107, `build/notes/stove-4/`), two changes.
  First, the painted strips beside and behind the stove stop at the stove's top (3.40 m,
  `STOVE_TOP`), and the paper runs whole over the stove from there to the room's cornice.
  This replaces the entry before last's "from the floor to the cornice's foot": the user
  found the wall over the stove odd without paper, and a precedent photo has the paper
  running over a stove whose strips frame it. The strips end at the ledge's top, not the
  crest's: the crest stands free in the middle of the ledge, and a line at the ledge reads
  as the stove's own outline. The bake's strip albedo stops at the same height.
  Second, the atlas's acanthus is one broad blade with its edge cut into fleshy rounded
  lobes leaning toward the tip, each lobe's end rolled up, a pipe to each notch, and the
  blunt tip curled over, about 1.5 times as wide as before. The frieze is fuller and
  deeper: -03's eight-petalled rosette over a lower ring with a beaded boss, a bud at each
  curl's end, a leaf off each curl. The relief reaches 20 mm, so the atlas's slope scale is
  2.5 (`STOVE_SLOPE`). Rejected: lobes as separate leaves off the rib (they read as
  scales or shells) and a knob on each lobe's end (it read as a bead).
- The stove's crest is a relief mesh built at startup from a grid the ornament tool bakes
  (2026-12-05, task 107 stage 3, `build/notes/stove-5/`; round 2's plan). The tool draws a
  half from the middle out at 0.5 mm, placed from -03's pixels: the waves first, then the
  fluting, lobes and flowers, with the bands' broad, rolled acanthus and Meyer's spoon-like
  palmette leaves. It puts the drawing out twice. The first is a 5 mm grid of each point's
  front and signed distance to the outline, `design/materials/stove_crest.bin`, 12 KB,
  built in with `embed_file`, so the shell's tests build the same mesh without the
  program's C. The second is the relief finer than that grid, as two atlas cells, so the
  ornament atlas grows to 1024 × 1280 (7.0 MB on the GPU, from 5.6). Each grid cell is
  clipped to the outline where the distance crosses zero, so the outline runs between the
  points, and walls run down it to the back. There are two layers: the lip, the big
  scroll's edge rolled back over its crest, stands off the base with a real gap behind it,
  which one height field can't hold. The backs face the corner and are not drawn. About
  7,800 triangles, more than the plan's 5.5k, which counted no walls. Holes the parts
  close round are filled with a low ground up to 1.5 cm²; larger ones stay open.
  Rejected: an extruded drawing (a flat plate with an atlas, no real silhouette or
  overlaps); a finer grid (the 5 mm grid's outline is already smooth at the crest's
  distance, and the atlas carries the rest); the Zenodo acanthus scan (CC BY 4.0), not
  used even as a reference, since -03 and Meyer gave enough and its style is a Rococo
  mirror frame's.
- The crest's scrollwork is waves first, and a plate fills its outline (2026-12-05, the
  user's review of stage 3, `build/notes/stove-6/`; replaces the entry above's scrolls and
  its open holes). The stage 3 scrolls read as ribbons with leaves stuck on, while -03's
  crest, like the carved crests of the time (`real-crest-scroll-03`), is mostly one
  undulating wave a side round the rosette and the palmette. So each half is now one
  S-scroll, a broad band swelling to 48 mm at its crest. It rises from the volute round the
  rosette up beside the palmette, breaks over at its crest and runs out and down in a long
  tail that rolls up into the end volute. Its section is a carved scroll's: a thick
  rounded rim along one edge, a hollow falling from it, a groove, and a smaller bead on
  the other edge. The rim is the same edge all along, so through the S it runs round the
  outside of the rosette's volute and along the tail's top. The tail's underside is cut
  into lobes, the leaves growing from the wave. Under it, three elongated leaves spring
  from under the volute and sweep out along it, each a small wave with a lobed edge and
  its end rolled over. A smaller wave breaks off the tail's back. The lip is the rim
  rolled over the crest. A plate 12 mm thick fills the outline: every hole, what lies
  between the parts and the bar, and the space between the palmette's foot and the wave,
  so nothing behind shows through. About 7,400 triangles. Rejected: the rim on each
  curl's convex side, which flipped sides through the S and broke the band's line; the
  stage 3 hole fill up to 1.5 cm², since the user wants no light through the crest.
- The bands' acanthus follows the crest's waves (2026-12-05, the same review,
  `build/notes/stove-6/`; replaces the waist's separate blades of the entry after stage
  2's review). The waist is a running wave scroll, two waves to its 0.14 m repeat: each
  springs from under the last one's volute, swells as it rises, breaks over and rolls
  into its own volute, with the crest's section (the rim along its top), its underside
  cut into broad rolled lobes and a broad rolled leaf along under it. The tiles' joints
  cross each wave low on its rise, clear of the volutes. The frieze keeps -03's layout,
  but its stem is the same band, its rim along the top, swelling over the crests and
  thinning in the troughs, and the curls under it are small waves rolling into the buds.
  The leaves keep the broad rolled lobes.
- The crest has two waves a side, and its fronts are shaded by the drawing's whole normal
  (2026-12-05, the user's second review, `build/notes/stove-7/`; replaces the one S-scroll
  of the entry before last, and stage 3's finer relief in the atlas). -03 has two waves a
  side, traced on it on the page: the upper springs from the palmette's foot, rises
  beside it, arches out over the rosette and curls down round it, the rosette in its curl;
  the lower grows from behind it where it rolls in and runs out low and long to the end
  volute, leaf tips flicking up off its back. The upper is in front where they cross, its
  outer side cut into leaves, three long rolled leaves streaming out from its crest and
  two between the waves. Both spines are -03's pixels. The palmette is a tenth smaller, as
  -03's is beside the whole. 6,962 triangles.
  The crest looked choppy, its 5 mm grid showing as facets and steps. The atlas isn't
  compressed (RGBA8), the mips were right, and the grid's 8-bit heights step 0.2 mm, so
  none of those was it. The fronts were shaded by the grid's normals (differences over
  10 mm, smoothed across the fanned triangles) turned by the atlas's slopes of the drawing
  less the grid's bilinear surface. The two don't add up to the drawing: the mesh is
  neither that bilinear surface nor its normals, so each cell's mismatch printed as a
  facet. The grid's occlusion per point added the steps. Now the fronts' normals are the
  crest's plane, and the crest cells hold the drawing's whole normal at 0.86 × 0.66 mm a
  texel (its parts along and up in R and G), so the mesh gives the shape and the atlas all
  the shading; the occlusion is the cells' cavity, the shade under the lip with it. The
  cost is nothing in memory: the same cells, the atlas 1.0 MB and 7.0 MB on the GPU.
  Rejected: a finer grid or 16-bit heights (neither was the cause, and both cost),
  smoothing the grid's normals (the mismatch with the cells stays).
- The crest's two waves follow the user's drawing of -03's parts (2026-12-05, their third
  review, `build/notes/stove-8/`; replaces the breakdown of the entry above, whose upper
  wave rolled in under the rosette and handed over to the lower there). The inner wave rolls
  out of a spiral round the rosette, up its far side, over the top and down beside the
  palmette to the bar; off it its back runs out along the crest to the small curl two-
  thirds out, and an S-hook below. The outer wave starts at the small curl's foot, where
  the inner ends, and runs low and long to the end volute, a hook flicking down off it.
  Every curl rolls the same way as it runs, as -03's do: on the left half, clockwise out of
  the rosette's spiral and clockwise into the small curl, the S-hook and the end volute,
  each rising on its outer side and rolling over its top toward the middle. Only the outer
  wave's hook turns the other way, flicking down, as -03's and the drawing's do. The
  earlier leaves and leaf tips rolled the other way and are gone. Leaves follow the waves:
  one breaking down inside the spiral's top, two inside its far side and bottom, one out
  under the back with its tip rolled as the small curl. The spines are in -03's pixels
  (`CREST_INNER` and its kin in the ornament tool). 7,026 triangles.
- The stove's relief widens its glaze's lobe by what its normal loses a mip and a half
  coarser (2026-12-05, the user's review of the crest, `build/notes/stove-9/`). Up close
  the crest's rims and grooves were strung with bright dots and stepped orange edges. They
  were the sharp reflection (room_seen) alone: with the room's wide light there instead,
  every one went, while the sun and the contact shadows changed none. The atlas turns the
  normal by 12° a texel at the median and 37° at the 90th percentile, so a groove or a
  steep side lies within a texel or two. Seen close, bilinear filtering bends such a turn at
  each texel, and a mirror's edge follows the bends. So the shader samples the cell again a
  mip and a half coarser, and takes the normal's difference as its spread there (Toksvig's
  variance, from the mips; the slopes' for the bands). The spread widens the lobe (the
  variance plus half of it) and floors the sharp reflection's spread at twice its root, so
  `room_reflection` turns to the room's wide light where the relief is finer than the
  atlas, and keeps the glints on the broad, smooth parts. It is smooth across texels and
  pixels, unlike the screen's derivatives, which change per 2 × 2 pixel quad and stepped the
  edges too. It costs one more texture read on the relief's pixels. Rejected: softening the
  drawing's normals in the tool (0.9 mm blurred the rosette and left the steps); scaling
  the screen's normal variance by the texels a pixel spans (it thinned the dots, but its
  quads kept the steps); a variance channel (the atlas's four are taken); finer cells
  (memory, with the same steps closer in).
- The stove's glaze as round 2 planned it (2026-12-05, task 107's stage 4,
  `build/notes/stove-9/`; replaces option A's colour #cdd5be and its glaze without
  crazing, above). The tiles' coat has roughness 0.035 and the relief's 0.06, so the relief
  still reads by its shading. The sharp reflection's least spread is 0.003 on the glaze
  (`STOVE_LEAST`), against 0.01 for the rest: at 0.01 that floor alone kept the windows'
  images soft at any roughness, and -01's are crisp. Each tile is a cushion, its normal
  turned 0.6° at its edges, and rolls over within 8 mm of a joint (10 before). Both are
  faded with the roll where a tile is a few pixels. The glaze is crazed, each tile its
  own net: Voronoi cells 12 to 28 mm across with their borders bent by noise, and a finer
  net half as dark inside them. The cracks are lines stained a little darker, at their
  share of the pixel, and each piece of glaze between them is turned up to 0.1° its own
  way, so the windows' images jog at the cracks as -03's do. All of it fades out from 0.8
  to 1.6 mm a pixel, about 1.5 m off at the app's width, where it costs nothing. The
  colour is #bcd5c1 (STOVE_GLAZE 0.739, 0.835, 0.756; the bake's `STOVE_ALBEDO` 0.44,
  0.58, 0.46 with it). Measured against a neutral surface in the same light (the door's
  paint, its albedo divided out), the old #cdd5be rendered -01's hue (R/G 0.97, B/G 0.74,
  linear), and with the sun's and the room's warm light it read cream. The new one is
  greener than -03's so that it reads celadon under that light: its albedo R/G 0.76, and
  0.84 (B/G 0.78) as rendered, its coat's warm reflection added, against -03's 0.92 (0.82).
  It reads grey-green in shade, pale on the sunlit tiles. The room's light is unchanged. A darker 0.698, 0.789,
  0.714 read olive in the crown's shade and was set aside. The crest is in the bake too.
  `meets_stove` (the stove's blocker in `make_blockers` since task 143) stops the sun at a
  slab its width and depth up to its highest, and the
  walls' albedo behind it is the stove's up to its outline's top (`room_shell::crest_top`),
  its middle at the corner and its ends at the stove's reach. The sun can't reach it: the
  windows' heads are 3.55 m and the crest stands 3.43 to 3.60 m some 6 m from them, so no
  descending ray meets it. Its shade on the walls is past the corners' map's 0.4 m reach,
  as the crest stands 0.55 to 0.85 m off them. So neither shows. Rejected: a crest
  occluder in the probes' sky gather (the stove's body isn't in it either, and a 0.16 m
  crest is a third of a 0.5 m wall cell). The glaze before it is kept behind a switch,
  `room_shell::stove_glaze_old` (the light tuner's `--stove-glaze old`; 2026-12-05, the
  user, who may use it or go back to it): #cdd5be and its bake albedo 0.53, 0.58, 0.45,
  roughness 0.08 on the tiles and the relief, no cushion, the 10 mm roll, the least spread
  0.01, and no crazing; the crest stays in the bake. It is one uniform (`SurfacesBlock`'s
  `stove`) and a constant in the bake, not a second shader. The old white glaze was the default
  again (2026-12-07, the user: the celadon may be more accurate, but the white fits the room
  better; replaced 2026-12-09 by the cream glaze below); the celadon stays behind the tuner's `--stove-glaze new` (or a number under
  `--light physical`).
- The glaze's crazing is a tiling cell of the ornament atlas, read once a pixel, and fades
  out from 1 to 1.5 m off as well as past 1.6 mm a pixel (2026-12-05, task 107's measuring,
  `build/notes/stove-10/`; replaces the entry above's crazing, worked out in the shader).
  Worked out in the shader, two Voronoi nets cost 20 ms a frame with the crazed tiles
  filling a 3840 × 2160 screen, and 2.3 ms in the crown's view, where pixels that small kept
  it on past 2 m. One net in one pass still cost 3 to 20 ms up close. The cell sits in the
  atlas's free corner (768, 832), 256 × 192, so it adds no texture, binding or memory. Its
  core is 240 × 176 texels of 0.8 mm (a 192 × 141 mm period), wrapped 8 texels round so a
  tap and its mips wrap cleanly. R and G hold the distances to the net's cracks and to a
  finer net's, out to 2 mm. Each is signed by which side of the crack, the lower-numbered
  piece's or the other's, so the filtered value crosses zero at the crack and the line
  stays fine up close; unsigned, the filtering never reached zero and the lines faded. B
  holds the piece's own value, which turns its glaze, and A the crack's strength. Each tile
  turns the cell by its own angle, scales it from 0.6 to 1.4 and moves it, so no repeat
  shows. It costs about 1.7 ms with crazed tiles filling a 3840 × 2160 screen at 0.45 m,
  and 0.2 to 0.3 ms in the crown's view. The finer net shares the tap: the build
  without it was no faster. Rejected: a texture of its own (a new binding in every
  metals layout, in both renderers), and coverage stored instead of distance (soft lines
  0.8 mm wide up close).
- The stove's c. 1890 tin glaze and framed panel pilasters are the defaults (2026-12-09,
  task 156, the user approved both on `build/notes/stove-pilasters-glaze/`; replaces the
  2026-12-07 entry above that made the old white glaze the default, which stays behind
  `--stove-glaze old`, as the reeds stay behind `--stove-pilaster old`). The glaze (`--stove-glaze cream`, `room_shell::stove_glaze_cream`, now the default) is a warm
  cream-white, sRGB 0.855, 0.835, 0.770 (the bake's albedo 0.61, 0.58, 0.48), as rough as a
  hand-dipped glaze (0.12 on the tiles, 0.16 on the relief), its thickness swelling over 7 cm
  (slopes up to 1.1°), with the celadon's cushion and crazing and the old white's 10 mm roll.
  Under the physical light it sees the room's baked reflection map (`refl_seen`, task 131's
  step 4 for the stove) in a pipeline without the sharp box (`STOVE_PROBE`), so the windows'
  images soften across a tile instead of stamping sharp rectangles on the shaded tiles.
  The pilasters (`--stove-pilaster new`, the default) replace the 24-strip reeds and the two plain blocks
  a side with a 17 cm shaft, its arrises rounded, a frame round a sunk panel, an attic base
  and a moulded capital: the reeds' turns under a pixel shimmered as the eye moved (the far
  view's pilaster 0.17 levels a frame, 0.07 with both options). With both the
  mesh's own normals' spread widens the glaze's lobe, as the paint's. Rejected: the cream
  glaze on the sharp box (it keeps the crisp rectangles the glaze is meant to lose) and the
  probe for the old glazes (it would change their look without asking).
- The stove wall's bookcase is a freestanding glazed mahogany case, as the concepts
  library-autumn-02 and style-01 have it (2026-12-04, task 138, the user's choice over the
  2026-11-25 plan's built-in oak case; `room_shell::glazed_case`, `glazed_case.goose`): 1.6 m
  wide, 2.64 m to its cornice's top, its back 9.5 cm off the wall with its middle 4.5 m
  from the hall wall; a base 0.50 m deep of two drawers over two panelled doors, an upper
  case 0.36 m deep of two glazed doors over five compartments a side, books from `books`
  behind the glass. Part of the shell's mesh, its wood the oak group's with a mahogany band
  of the material's fraction (0.901 to 0.923, above the panelling's 0.9 and below the
  thresholds' 0.95), so it adds no group for the wood. The panes are a material group of
  their own, `GROUP_CASE_GLASS`, in the window mesh after the window glass, drawn blended
  before it with its own pipeline per tier (`CASE_GLASS` over `ROOM_GLASS`), culled by its
  own box. The glass is a room's glass, not the windows': it reflects the room box-projected
  from the reflection map under the physical light, or, without the map, the box's surface
  the ray meets (ceiling, panelling, paper, floor) lit by the room's SH times its albedo;
  where the reflected ray meets a window's face it sees the view out through the casement's
  bars. Fresnel with a pane's two faces, a slight tilt and waviness per pane, and a faint
  film; no glass tile, no sun glint, no refraction of the books. The sun's shade is analytic
  in `case_shade` (three boxes, and inside the upper case the light only through the
  glass under the shelf above), the floor and walls' contact shade in the corners' map. The
  mirror and the refl bake leave the case's panes out. Rejected: the built-in oak case (the
  user wanted the concepts' furniture), the windows' glass shader for the panes (its view
  out and glass tile don't belong to glass seen in a room, and it costs more), and a
  rendered reflection (a probe or a planar pass for a few percent of one view's pixels).
  The baked light doesn't see the case yet. Its size, place, model and mahogany are
  replaced by the next entry (task 139); its glass, pipelines and shading stand.
- The glazed case rebuilt to the close-up and the spec (2026-12-04, task 139,
  `build/notes/glazed-case-2/`), replacing task 138's size, place, model and mahogany:
  - Size and place: 2.35 m high, 1.25 m wide, a base 0.90 m high and 0.42 m deep under an
    upper case 0.32 m deep, as the spec and style-01 have it (the user's choice over
    library-autumn-02's 3 m case); in the window corner as both concepts put it, its middle
    6.27 m from the hall wall, 1.5 cm short of the window wall's wainscot cap.
  - Model to the close-up: a bracket-foot plinth returned along the sides; raised-panel
    lower doors; two cock-beaded drawers with brass bails and keyhole plates; a stepped
    ledge; fluted pilasters with stepped capitals and feet; a frieze and a four-part
    cornice; one pane a door in a rebate behind a bead, a meeting astragal, no middle
    upright, so the five shelves run the whole width; two long escutcheons and a ring-bow
    key at the meeting, butt hinges on the outer edges. The brass is the window hardware's.
    3,218 triangles without the books.
  - Wood: walnut, as the close-up's case is (chocolate with a restrained red), not
    mahogany. Task 138's wood was the panelling's oak retinted, so it kept the oak's ray
    fleck and its large cathedral rings, its grain ran across the lower doors, and it was
    too light and orange: that read as childish. The walnut is procedural in `ROOM_FRAG`
    (`walnut`), its own bands of the oak group's fraction (0.901 to 0.911 the frame, 0.912
    to 0.922 the figured veneer): growth rings round a pith per board, near straight on
    the frame (rails across, stiles up) and in quiet cathedrals on the doors' fields and
    the drawers' fronts, bookmatched on two-board leaves; long streaks, pores along the
    grain, each board's tone and redness; the rings and pores faded where a pixel spans
    them. Its face is flat under the coat (no oak relief); under `--light physical` a
    shellac coat (weight 0.85, roughness 0.17) over a substrate of roughness 0.42, else
    the substrate at 0.6 of that. Tuned against the close-up: a shaded lower door measures
    sRGB 0.246, 0.127, 0.067 against its 0.248, 0.127, 0.064. Rejected: a walnut texture
    (a map to make and ship for one case), and keeping mahogany (the close-up sets the
    finish).
  - Books: `books::fill`'s dense mode for the case (92 to 95% of each shelf filled, runs of
    matching leather sets, no lean mid-row), the spines 38 to 48 mm behind the glass.
  - The sun's shade (`glazed_shade`) is four boxes (base, ledge, upper case, cornice) and
    inside the upper case only the pane's window under the shelf over it. Its numbers
    (`GLAZED_AT`, `_DEEP`, `_UP`, `_IN`, `_PANE`, `_TOPS`) repeat the model's,
    `room_shell::glazed_shade_numbers`, and `test/model3d/glazed.goose` reads them out of
    the shader to check they agree; the corners' map takes the model's constants directly.
  - The corners' map holds 131,072 triangles and 65,536 charts (from 98,304 and 49,152):
    the shell is 98,114 triangles with the case's books.
  - Its size and place are replaced by the next entry.
- The glazed case made 2.50 m high and 1.50 m wide and moved away from the window corner
  (2026-12-04, task 139, `build/notes/glazed-case-3/`, the user's pick of five variants),
  replacing the 2.35 × 1.25 m in the corner: its middle 5.83 m from the hall wall, its
  side 0.33 m from the window wall's cap, 1.99 m clear of the salon door's architrave.
- The glazed case's walnut: its shimmer, its blur at a distance, and a new walnut
  (2026-12-04, task 139, `build/notes/glazed-walnut/`), changing the previous entries' wood:
  - The shimmer: the pilasters' flutes (8 mm, three to a 40 mm shaft), the beads and the
    stiles' arrises turn their normals through 50 to 90° within a pixel or two from across
    the room; the pixel's middle meets one facet, and the facets facing the windows reflect
    them in the coat, so the flutes broke into bright dashes that crawled as the eye moved.
    Widening the coat's lobe by the normals' spread (as the base's lobe already was) alone
    hardly helped: even at roughness 0.74 those facets reflect the windows. So the coat
    reflects along `walnut_normal`: the vertex normal faded toward the face it stands on
    (the case's front where it faces it at all, else its side or top) by up to 70%, from a
    quarter radian a pixel to one, and its lobe widens by the spread. The diffuse light keeps
    the vertex normal, so the flutes still read. Measured at the front view: the pilaster's
    worst frame-to-frame change over eight quarter-pixel steps (99th percentile) 9.1 levels
    before, 4.9 after, 6.3 for the same build supersampled 3×. Close up, where the flutes
    span many pixels, nothing changes (the lower door's view within a level). Rejected: the full
    fade (calm, but the flutes lost all their lines, the shaft 2.6 levels under the
    supersampled picture against 0.8), and fading the coat's grazing Fresnel by a facet's
    cover of the pixel (no measurable change). Both walnuts take it.
  - The blur: `walnut` faded its rings by the field's span of a pixel against a ring's width
    in radius, from a quarter of a ring. A cut across the rings stretches them on the face,
    five to fifteen times near a cathedral's crown, so the figure a pixel could still hold
    went flat first, and the fields kept only the long streaks: at the front view a lower
    door's field kept 1.5% detail (the luminance's spread about a 5 px blur, over its mean)
    against 5.6% in the same walnut supersampled.
  - The new walnut (`walnut_new`, the default; `render3d::glazed_new`, the light tuner's
    `--glazed-wood today|new` and its switch under Bookcases and books): each term filtered
    by its own span over the pixel (`fwidth`, exact for the late wood's band,
    `band_cover`), so it fades only when a pixel really spans it; the frame's rings finer
    and nearer quarter-sawn; the fields and drawers crown-cut leaves book-matched about
    their middle, the log tilted to the knife so the rings rise in arches; every few rings a
    darker or paler run of years, which still shows across the room; pores in dashes,
    more in the early wood; broad and fine streaks of the heartwood's colour, warmer in the
    light ones and greyer in the dark, a few dark mineral streaks. Its mean is today's
    (`WALNUT`, which the mirror and the cheap passes keep): the close-up's view's lower door
    0.314, 0.160, 0.080 against 0.308, 0.155, 0.078. The field keeps 6.5% detail against
    7.3% supersampled, and doesn't flicker more than the supersampled picture. Today's
    walnut stays selectable for the user to compare. The mahogany of the next entry replaces
    both as the default.
  Style-01's case measured again is only 1.0–1.15 m wide and 2.1 m high (by its door
  leaves and its wainscot), but it reads wider there: furniture hides its lower third, and
  it stands about as far from the camera as the door, while ours stands 4 m farther along
  the wall. In style-01 it takes 45% of the wall from the window's corner to the door's
  architrave; 1.50 m was the user's pick for that look, over 1.32, 1.40 and 1.40 × 2.65 m.
  The base stays 0.90 m; the cornice and the frieze scale with the height (`GLAZED_TOP` /
  2.35); the rest of the height goes to the glazed doors and the five compartments, a fifth
  each; pilasters, stiles, rails and mouldings keep their sizes. 216 books; the shell is
  98,696 triangles with books, 89,972 without.
- The glazed case is French-polished mahogany baked into an atlas (2026-12-05, task 139,
  `build/notes/glazed-mahogany/`), replacing the walnut of the two entries before as the
  default. The user picked the mahogany prototype (p4) of five
  (`build/notes/glazed-wood-protos/`), which had come closest to the games table's top.
  The period research allows it, though walnut or oak was the commoner choice for a case
  of 1890–1905. The architecture reference asks for walnut or mahogany furniture in the
  library, and a manor's mahogany pieces date from the century's first half (Palmse's
  Empire and Biedermeier furniture). French polish was the period's finish for fine
  furniture: flat, the grain filled, deep in colour and chatoyant. The two walnuts stay
  behind the light tuner's `--glazed-wood today|new` for the user to compare.
  - Veneers laid as a cabinetmaker laid them. Crotch mahogany on the doors' fields and the
    drawers' fronts, book-matched about each leaf's middle: its feathers rise in chevrons
    from a darker stem and give way to the table's flame toward the leaf's edges.
    Quartered ribbon-striped mahogany on the frame: each moulding's grain runs along its
    member and turns at the mitres. The rings round the fields and the drawers' fronts
    are now frame (`GLAZED_OWN`); only the leaves are figured (`mitred_ring` returns the
    field's first vertex). The drawers' fronts took `veneer_map` as the fields do, and
    its leaves are now 32 world units apart (`room_shell::LEAF_PERIOD`, from 16): the
    walnuts' fields read the same.
  - Baked at startup into one atlas (`render3d::bake_case`, `BAKE_FRAG`'s `case_at`
    under `BAKE_CASE`), as the table's top is, not drawn per pixel. It holds half a leaf
    beside its seam, mirrored by `ROOM_FRAG`, and a tile of the ribbon stripe that
    repeats across the atlas's width and along a period of its own, with a gutter of its
    own repeat at each end so its mips meet. It is 1024 × 1280 texels at 0.5 mm; the
    phone's tier bakes half the side, two samples a side a texel. Albedo and roughness
    (sRGB) and a normal map with the fibres' lean are read with `textureGrad` on the
    field's place unwrapped, so its mips filter what a pixel spans and nothing fades by
    `fwidth`. The pores are filled, a shade darker and a few microns deep. The polish's
    undulations (0.03 mm) are in the normal, and the coat follows them on top of
    `walnut_normal`. The fibres' lean darkens and lightens the stripes and the flames as
    the half way between the eye and the windows tips along the grain (chatoyance). The
    cost: 14.0 MB with mips (the phone's 3.5 MB), baked in 6 to 8 ms, 0.19 s the first
    time a machine compiles its pipeline. Rejected: a map file (a picture to make, ship
    and load, which could not follow the leaves' sizes or the phone's half side), and
    per-pixel noise (task 139's prototypes: it costs every frame, and it must fade by
    `fwidth` where the atlas's mips filter).
  - The polish: coat weight 1.0, roughness 0.08 (`render3d::case_coat`). The room it
    reflects is looked up as sharp as the coat, where the walnuts read it at the wood's
    roughness, which blurred the coat's reflection to the room's average. It is widened
    by the spread over the pixel of the mouldings' own normals, so the flutes don't
    sparkle. The pilaster at the front view, eight quarter-pixel steps of the eye: the
    worst change between frames (99th percentile) 3.1 levels, against the new walnut's
    3.6; looked up without the widening it was 6.9.
  - Restrained age (`mahogany_age`). The polish is thin and paler on the arrises and
    where hands go (the bails, the keyholes, the upper doors' meeting stiles). Old wax
    is dark in the coves and corners. The side toward the windows is a little paler and
    more golden, as mahogany fades, and there is dust on the cornice's top.
  - The colours run from near black-red (linear 0.019, 0.006, 0.004) through
    0.098, 0.030, 0.014 to gold (0.242, 0.080, 0.034). The figure's middle sits at 0.36
    of that ramp (`render3d::case_wood`, the light tuner's `--case-wood` and
    `--case-polish`), for the close-up's spread. The close-up's view's lower door
    measures 0.495 as the luminance's spread over its mean, against the close-up's
    0.501 and the table's top's 0.495; the new walnut measured 0.27.
- The glazed case's glass under the physical light sees the view out and the lace in the
  windows it reflects, and takes the windows' cylinder glass and dust (2026-12-08, task
  146's first pass, `build/notes/case-reflections/`), replacing for that light the
  glass of the 2026-12-04 entry above: its flat light over the casements' glass, its own
  waves, no glass tile, and both faces' Fresnel in full. The user had seen the windows
  in it as flat rectangles that wiped out the lace and showed no sky.
  - Where the reflected ray passes a window's face and meets its glass, `case_glass_seen`
    adds the view out along the ray (`render3d::outside_map`, the lower sash's or the
    upper lights', as the walls' `refl_wall` takes it), through both panes at the ray's
    incidence, between the casements' members that the map holds over black. The lace
    panels before the window (`lace_edges`) show the cloth as the map holds it and let
    through 0.59 of what is behind, as `refl_lace` does. In the shots' angled view the
    windows' reflection measures 5.4 times the flat light's (linear 0.158 against
    0.029).
  - Each pane waves with the windows' `glass_wave_normal` at a quarter of their swell
    (half showed the window as broad S-curves), in its own metres from `GLAZED_PANE`'s
    window, which moved out of the phone tier's block for it. The windows' inner panes'
    dust (`glass_dust_factors` at 0.3 of the outer panes') lies along the putty and in
    the corners, lit by the room. The faces reflect 0.8 of their Fresnel and at most 0.4.
  - The room's reflection's views are 256 texels a side and its map 512 (from 128 and
    256): 6.2 MB in place of 1.6 MB, the sitting group and the lace sharper in it. Its
    contents stay as they were: the probe already drew the lace, the props and the
    sitting group, and the view out stays out of the map, as the walls' entry of
    2026-11-29 has it, so the glass adds it where it looks.
  - The light tuner's `--case-glass WINDOWS,GLASS` (0 as before, at the start) and
    `--refl-face 128` show each change alone. The phone's and the old light's case glass
    and ngfx's are unchanged.
  - Round 2 (2026-12-08) replaces the view out's source, the waves, the Fresnel share and the
    lace's open share above. The user saw the windows milky, the bars bent into S-curves
    and the lace washed out. Measured along the same rays, `outside_map` (the bake's light
    from outside) read 4.5 to 14 times the window seen straight, whose pictures the
    physical light shows at `PHYSICAL_OUTSIDE_SCALE` 0.105. So the view out in the case's
    glass now comes from the park's own pictures: `pano_pass` draws the view out from the
    room's probe into an octahedral map in the room's units (`outside_pano`, 512, 2.1 MB,
    3.6 ms, drawn again only when the view out, its light or the park's parts change),
    without the 3D oak and maple. The faces reflect their full Fresnel. The glass is drawn
    plate glass: the windows' rolls at 0.04, their tilt and bow at 0.25, the dust at 0.2.
    The lace lets through the same 0.59 as before. In the angled view
    the window's patch measures 0.0332, 7.7% of the window's sky seen straight (round 1
    36%), the two faces' Fresnel at 34°. The walls and the floor keep `outside_map`, which
    the bake's own light is. `--case-look ROLLS,SEAT,DUST,VIEW` and `--case-refl
    SHARE,MOST` (a uniform block of the case's glass alone) give round 1 at
    `0.25,0.25,0.3,0` and `0.8,0.4`. The reflection stays at the physical value, not the
    10-15% first asked for, and the 3D oak and maple stay out of the panorama: the grove
    and the tree cards are enough (the user, 2026-12-08). A cover for the lace from the
    map's light over its mean nearby was tried and dropped: it drew the folds' edges as
    dark zigzags.
- The room's reflection on the desktop tier is antialiased (2026-12-08, task 146's Pass 1
  follow-up, `build/notes/case-reflections/`), replacing that entry's 256 views into a 512
  map. The user saw the lace and the casements' upright edges in the case's glass as stair
  steps. The octahedral map lays the room's upright edges near the horizon along its
  diagonals; the views were packed one tap a texel, which baked the steps in, and the glass
  magnified the map with one bilinear tap, which draws a diagonal edge as diamonds.
  - The views are 1024 texels a side and the map 1024 (`render3d::refl_face`,
    `refl_size`, decoupled), the views about twice as dense as the map near the horizon.
    The pack takes each texel's four places on a rotated grid, each from the view whose cube
    face holds its direction, a quarter each, added across the views (`REFL_PACK4_FRAG`, the
    views' ownership by the largest axis so no place is counted twice or missed). The view
    out's panorama is packed the same way from 512 views into its 512 map.
  - The map keeps six levels, so each level's roughness and every lookup's level stay as
    they were; `refl_src` takes a seventh, so the filter's taps for the two roughest levels
    still find a mip as wide as their share of the lobe. The satin surfaces that read the
    first levels (the mahogany's coat) show the window's streak a little narrower: the old
    map's texels had blurred it.
  - The case's glass reads the first level by a cubic B-spline in four bilinear taps
    (`case_refl_sharp`). A Catmull-Rom clamped at 0 (nine taps) was tried and rejected: it
    passes through the texels, so the lace kept its beads, and it rang dark beside the bright
    lace. The B-spline's footprint crosses the map's outer edge (the floor straight below the
    probe along the world's axes) only from a view 2.7 m up looking down, where the clamped
    edge doesn't show; the edge is left clamped.
  - No part alone was enough: the larger map alone resolved the sitting group's chair but
    kept the lace's beads; the supersampled pack alone or the cubic alone smoothed the beads
    but left the chair as blurred as before. Together the lace is straight and the chair's
    cover is resolved, a little softer than the larger map alone draws it. The bake takes 25 ms in place of 13 and the reflection's
    textures 22 MB in place of 6.2 (the views' 10.5 MB are made for each bake and released, 2026-12-08); the case view at
    4K moved +0.4 ms, within the bench's noise under load, and the cubic alone 0 ms. The light
    tuner's `--refl-face 256 --refl-size 512 --pano-face 256 --pano-size 512 --refl-taps 1
    --case-sharp 0` gives the old build's shots pixel for pixel. The probe exists only under
    the physical light on the desktop tier, not on the phone tier or ngfx.
- The glazed case's pilasters are panelled and its upper doors have one lock (2026-12-08,
  task 146's second pass, `build/notes/case-pass2/`), replacing the 2026-12-04 entry's
  fluted pilasters with stepped capitals and feet and its two long escutcheons at the
  doors' meeting. The user saw the pilasters shimmer and look plain, and the doubled
  keyhole as strange.
  - Each pilaster, both storeys', is 60 mm wide (from 40), set 8 mm in from the case's side
    and 12 mm proud of its front (from 8), as a c. 1880–1900 case has them: the arrises
    chamfered 6 mm, a panel sunk 4.8 mm behind a 5.5 mm cove between 9 mm fillets, stopped
    50 mm short of the shaft's ends, the shaft one board with its grain up; a moulded foot
    (a plain block 4 mm proud, a torus, a cavetto, 53 mm) and capital (a bead, the neck, an
    ovolo, an abacus 8 mm proud, 45 mm), swept round the front and both sides as the case's
    plinth is. Every feature is two pixels or more across in the front view at 1920 wide,
    where the flutes' facets were under one. The doors, drawers and frame give up the
    width: the upper panes are 28 mm narrower each, the lower doors and drawers 28 mm.
    The pilasters' backs run 4 mm into the case: where the foot's corners lay on the
    plinth moulding's top edge, `mesh_close` split a sliver of it back and forth for ever.
  - The pilaster at the front view, eight quarter-pixel steps of the eye (the 99th
    percentile of the change between frames): the window side's 6.2 levels before, 2.6
    after (3× supersampled 2.9 before, 2.2 after); the far one's is a highlight along the
    panel's cove that the supersampled picture shows too (6.3 native, 7.4 supersampled).
    Rejected: flutes baked into a normal map (a map to bake and filter for two shafts, and
    the user asked for a richer pilaster, not the same flutes smoother).
  - One escutcheon and its key on the right door's meeting stile, the active door as one
    faces the case; the left door is bolted inside and shows none. Its keyhole is at 1.32 m
    (from 1.55), a standing hand's height, its plate from 1.27 to 1.37 m clear of the
    first shelf's front behind the glass (1.26 m), on the stile the whole height, with no
    glazing bar in the way. The key rests as a key does with its bit down: a turned shank
    16 mm out of the plate with a collar, the oval bow (24 × 18 mm) upright on its end in
    the plane of the shank and the bit, not hung flat against the plate.
  - The case is 3,988 triangles without its books, from 3,218.
- The glazed case's leaves are book-matched from consecutive leaves of one log, and its polish
  is an aged French polish (2026-12-08, task 146's second pass, `build/notes/case-pass2/`),
  replacing in the 2026-12-05 mahogany entry above the one half leaf mirrored alike on every
  field and the coat of weight 1.0 and roughness 0.08. The user saw the doors and drawers
  as a Rorschach blot: the same half leaf mirrored exactly about each seam, alike on both
  doors and both drawers, in broad near-black chevrons; and the polish as a piano's.
  - Each field reads the atlas's half leaf from a place and at a scale of its own
    (`ROOM_FRAG`'s `CASE_LEAVES`, by its seam's multiple of `LEAF_PERIOD`, which
    `veneer_map` now numbers in the order the fields are made): the doors 7 to 12% shorter
    and lower in the leaf, the right one 10% wider, the drawers from lower and higher up.
    The two leaves of a pair meet stripe for stripe at the seam, as consecutive slices do;
    over the first 8 cm from it the left one drifts apart: read 1.5% narrower and taller, a
    millimetre and a half lower, wandering by a few millimetres on slow waves of its own,
    and with streaks of its own from the atlas's fourth channel (unused before), laid on one
    half and taken off the other. Being turned over it reads 4% lighter or darker as the eye
    moves. All of it in the shader's read and the bake's one channel:
    the atlas keeps its size and its bake time (median 9.2 ms against 9.0, six
    shots each, the other session rendering). Rejected: an atlas with a leaf per field or
    per half (1.8 times the texels, and its layout tied to the fields' sizes).
  - The leaf's figure (`case_at` with the knob `light_fig.z`): the broad bands at 1.45 for
    2.4 and the whole at 0.85, finer feathers between them, the darks easing toward the
    ramp's 0.18 (a deep red-brown, 0.05 linear) instead of clipping to its near-black, the
    golds toward the gold, the middle 0.05 higher to keep the mean, the flame toward the
    edges wavering two thirds as much (it read as marble). The streaks and fibres follow the
    chevrons and the flame each, crossfaded: taken along the two's blended lines they drew
    concentric arcs across the figure. The close view's lower door measures 0.39 as the
    luminance's spread over its mean (0.46 before).
  - The doors' fields begin 4 cm up their map, past the raised panel's bevel, so with the
    foot's offset a door's top read past the atlas's leaf into the frame's ribbon tile (the
    left door's top 2 cm showed it). The new reads stay inside the leaf; `--case-veneer 0`
    keeps the old read with its fault.
  - The coat: weight 0.7, roughness 0.17 (`render3d::case_coat`). At 0.08 the windows' and
    the lit room's reflection broke into crisp blotches on the right door and the upper
    doors' bottom rail; 0.13 still showed them; 0.19 to 0.22 left almost no sheen; 0.16 to
    0.17 leaves the window a soft warm glow. The weight is a thin polish after a century,
    the wear's thinning on top of it (`mahogany_age`). The ledge's lip still catches the
    window as a bright line: its round is a few flat facets, the line on the upright one,
    so neither the normals' turning nor their slant can mark it for more wear.
  - The polish's undulations are kept eight times steeper in the atlas (`CASE_SLOPE`): a
    few thousandths, 8 bits rounded them to one step either way, and the room's reflection
    broke into blocks where it crossed an edge (the right door's stile, the upper doors'
    bottom rail).
  - `--case-veneer 0 --case-polish 1,0.08,0.03,1` gives the old case (the lower and bay
    views pixel for pixel).
  - The wear where hands go follows the hardware as the model places it (`GLAZED_HANDS`,
    from `room_shell::glazed_hands_numbers`, checked by `test/model3d/glazed.goose`),
    replacing the 2026-12-05 entry's upper doors' meeting stiles at 1.55 m and its bails
    at 0.351 m: round the upper lock at 1.32 m on the right door's stile, a little on the
    left one's beside it; the base's keyhole on the right door only; the drawers' bails and
    keyholes at 0.337 m. The arrises' worn polish shows its paler wood mildly (1.3 times,
    from 1.6, in fewer patches): on the pilasters' 6 mm chamfers, a pixel or two wide, it
    showed as gold flecks.
- The glazed case's books, glass and mahogany (2026-12-09, task 157, the user approved
  rounds 2 and 3, `build/notes/room-perf/case-look/round-2.html` and `round-3.html`). They
  are the defaults and replace the 2026-12-08 entry's colours, its upright leaf and its
  glass's film and dust above; its coat (weight 0.7, roughness 0.17) stays. Round 2's
  sharper coat (0.95, 0.08) was rejected. The old values stay behind the light tuner's
  flags.
  - The books' spines see the room past the boards over and under them (`books::spines_seen`;
    `--case-spines painted` for the hall cases' painted 0.25 to 0.75, which halved the
    light the probes in front of the glass gave).
  - The upper storey hollow in the bake (`room_light::glazed_hollow`; `--case-hollow off`).
    No cost in a frame, 5 ms more in the bake.
  - The glass without its faint film, read from the reflection's sharpest level, its dust at
    a quarter (`--case-refl 1,0.4,0,0`, `--case-look 0.04,0.25,0.05,1`): the darkest glass
    falls to the darkest wood's level, as in both concepts.
  - The mahogany browner and warmer, after library-autumn-02 and the ChatGPT image the user
    picked: `--case-dark 0.013,0.0072,0.0042`, `--case-mid 0.14,0.034,0.013`, `--case-light
    0.50,0.095,0.014`, and the doors' and drawers' leaf turned, its grain along the wall,
    wavy and mottled (`--case-veneer 2`, `--case-figure 0.5,0.05,1,0.85`).
- The games table's chairs are oval medallion side chairs of the 1860s (2026-11-25, task
  107, `build/notes/chairs-2/` and `-build/`, the user's choice of its six
  recommendations; `mesh::chairs`), as `library-autumn-02` has them, measured from ChatGPT's
  `library-chair-01` and `-02`. They replace the first version's Neo-Rococo balloon-back in
  grey-green velvet (same day, `build/notes/chairs-build/`), which didn't match the concept.
  Carved walnut-toned mahogany (the table's wood, darkened and desaturated to match the
  top on screen, since the same albedo read lighter and redder on the chairs) and cream
  floral tapestry, a 240 mm tile baked by its own tool from ChatGPT's swatch. The back
  follows the render's curve, traced from its outline, not a straight lean. Its rear is
  upholstered too, the flutes are in the mesh (32 segments round), and the crest is small.
  Two, on the board's axis where the players sit (task 109's plan): the far one close in,
  the near one 0.25 m out and turned 14° against the other's 6°. Procedural, in the
  table's mesh and shader rather than the shell's, so they take the table's probes and
  every pass that draws the table. They cast the sun's shadow: the table's own map is
  fitted to the top and both chairs and doubled to 2048 × 1024, so its texels stay about
  as fine as before (2.5 mm at the worst sun) for 3 MB more. This replaces the earlier
  "the chairs cast no sun shadow". They take the room's exposure at every height, though
  the top above its height is lit at the board's: a back crossing that height showed a
  line where the two met. Their shade is baked into the vertices' occlusion (the pads'
  rolled edges, under the seat), since the probes alone left them flat. Built only where the room shows (`Gpu.chairs`, the light
  tuner's), so the game's views and costs don't change. Rejected: a converted Poly Haven
  chair (no mesh loader), the balloon-back (not the concept's), flutes in a normal map
  (they read at the camera's distance, and the mesh is cheap), and the back's rear left as
  bare wood (the renders upholster it).
- The library's windows have working shutters (2026-11-21, task 107; option A of
  `build/notes/shutters/`, the user's agreement; `room_shell::SHUTTER_*`,
  `shell_mesh::shutters`): two leaves a side of 0.325 m, as the shell's plan had them and
  as a real manor hall shows (the precedent photo, Eesti Sõjamuuseum), folded flat against
  the reveal from 2 cm in to the lining at 0.345 m, as tall as the casement (0.805 to
  3.24 m). The front leaf (30 mm, three raised panels toward the window's middle) hangs
  on the lining by three brass knuckles at its back edge; the back leaf (28 mm, plain)
  hangs on its front edge by two and lies behind it. The 58 mm stack stands inside the
  blind frame's 0.16 m, so the daylight stays 0.98 m. Closed, the two would span the
  0.65 m to the middle, their plain backs to the room. The middle window's right pair
  (as seen from the room, toward the stove's end; the one style-01 looks at) stands 14° ajar, as
  result-2 and the precedent show, a choice made here. The wainscot's cap returns 1.5 cm
  into the reveal, its end square 5 mm before the leaves' front edges, its underside closed
  round the corner (`shell_mesh::cap_return`, the user: a shorter return rather than none;
  replaces its stopping square at the pier's corner, earlier the same day; the cap stands
  9 cm off the reveal and the stack 58 mm, so a longer return would cut into the leaves). The baked light takes
  them: the reveals' cells and the sun's rays on the reveals meet the stack's painted face
  in front of the lining, and the sky and the bounce pass the niche only inside the
  stack's front edges (`room_light::open_half`, `past_shutters`); the ajar pair is taken
  as folded there, and the sun's shader test (`shell_open`) still sees the whole niche,
  since the stack stands outside the daylight. The light tuner's `--shutters off` (H)
  leaves them out, the cap's return 6.5 cm as before. Replaces one 0.265 m box a side from
  7.5 cm in, which covered 41% of its half of the niche and could not close (the user:
  "tiny").
- The library's doors are hung in their frames (2026-11-21, task 107; part 2 of
  `build/notes/shutters/`; `shell_mesh::door`, `DOOR_*`): the leaves' face 1.5 cm behind
  the wall's (2 cm before: their plane 4.5 cm in, the stiles 2.5 cm off it), 4 cm thick, a
  3 mm joint round each leaf and between them with a dark stop behind, a 28 mm meeting
  bead 8 mm proud on the right leaf, three brass knuckle hinges with ball finials a leaf
  on the outer jambs at 0.30, 1.35 and 2.40 m (14 mm across, 120 mm long, the axis 7 mm
  before the face), and a lever on a 35 × 220 mm escutcheon on the right leaf, 6 cm from
  the meeting at 1.05 m. The doors open into the library as planned; the hall side stays
  unbuilt. `corner_shade` takes the leaf's face at 1.5 cm (it took the plane's 4.5). The
  brass is the curtains' (`surfaces::LOOK.brass`). Replaces the two leaves as one panelled
  face 2 cm in, with no joint, edge or ironmongery, which read as a panel in a shallow
  box.
- Brass reads as brass in a window's niche (2026-11-21, builder 19b; the user found the
  shutters' hinges too dark): brass (metal 1, not the books' gilt) takes neither the
  screen's occlusion nor the corners' shade, only its mesh's own, and inside a niche its
  reflection turns to the window's light (`lace_light`) by how far it faces out of the
  room, from 15% facing the room to all of it facing the glass or across the reveal. Two
  lines in `ROOM_FRAG`, +0.3 to 0.5 ms a frame at 1600 × 1000 on the Mac. Out of the niches
  only the occlusion goes: the doors' hinges a touch lighter in their joints, the lever and
  the curtain rod as they were. Replaces the dark marks kept the same day: the brass saw
  the room's box, which behind the glass gave the dark wainscot and paper, and the screen's
  occlusion made the lining's knuckles near black in their corner; the reflection alone
  didn't help while the occlusion stayed. Rejected: the occlusion line alone (the cheaper
  half, the knuckles only dark brown).
- The books are boxes on the shelves with a rounded spine sampling a mask atlas, coloured
  per book by `ROOM_FRAG` from a small table (2026-11-21, task 107; option B of
  `build/notes/books/`, `model3d::books`): `design/materials/books_atlas.png`, 1024 × 928
  RGBA at 0.7 texels a millimetre (the tone, gilt or ink, the label, wear; 194 designs,
  one a volume of 51 titles), and its cells and the 32 covers' and 8 labels', gilt's,
  ink's and page edges' colours in `book_cells.goose`, both made by
  `tools/materials/books.py`. A book's material carries its cover, label, gilt or ink and
  how faded it is (12 bits in `mesh::Vertex.mat`'s fraction), so one cell serves many
  books and a set reused elsewhere in the room comes in other colours. A shelf is filled
  as a library's is (`books::fill`): its own formats first (folios in the base with
  quartos and octavos, a quarto shelf, three octavo shelves, duodecimos at the top), the
  least used sets first, sets whole and in order (a long one may run on), then odd
  volumes, to 85 to 92%; now and then a book out and its neighbour leaning into the gap,
  the last book leaning on the side on about a third of the shelves, a few small piles
  lying flat; volume 1 on the reader's left. The sun's fade grows toward the door's side,
  which faces the middle window squarely, and a little up high. 10 triangles a book,
  about 390 books. The spine titles are baked art in period languages (German, Estonian
  and Latvian in Fraktur, French and Latin in roman caps), not UI strings: they are a
  picture of old books, never shown as text, so they stay out of `strings/` (an
  assumption, to confirm). The OFL fonts that set them stay with the baker in
  `tools/materials/fonts/` with their licences; only the PNG goes into the program. No
  hero books yet. The light tuner's Bookcases and books section turns the books off and
  scales their fade. Rejected: a baked colour atlas (A, every copy its own texels) and
  spines drawn at load (C, a font rasteriser in the app).
- The books are retuned toward `library-autumn-02`'s case (2026-11-21, task 107,
  `build/notes/books-tone/`), which the first fill missed: it read as a decorator's set,
  long runs of like volumes in saturated blue, green, red and tan, lit evenly deep into
  the case. The covers are now mostly calf and half calf browns, aged dark (sRGB #3e2616
  to #765236), the cloth's and half leather's green, blue and red muted and rarer, the
  labels dark; the spines' tone a little lower (0.4 + tone, was 0.45 + 1.1 tone), each
  volume a shade of its own, darker at the head and tail, rubbed more at the head. A long
  set stands as a run of two to eight volumes (whole now and then), and a shelf's sets
  mix their heights. Inside the case: the spines' occlusion falls toward the head under
  the shelf over them (0.25 to 0.55 by the room left over them, 0.75 at the foot) and
  near the case's sides; the back 0.22, the shelves' undersides 0.3; and `ROOM_FRAG`'s
  `case_shade` keeps the sun off what the case and its books hide (the ray out through
  the open front, between the ends and the upright, under the shelf over it, over a
  block standing for the books), the cases' heights repeated there from
  `bookcases.goose`. The shelves' mean colour now measures as the concept's
  (sRGB 0.27, 0.17, 0.10 against 0.26, 0.16, 0.10). Replaces the first palette and the
  sets kept whole; the cases' casting no shadow of their own in the sun above.
- The library's wallpaper repeats every 0.9 m (2026-11-21, `surfaces::PAPER_TILE`),
  replacing style-01's 1.4 m: the flowers finer and still readable. A real paper's
  0.65 m was rejected for now: at that scale the mask's flowers filter into the ground
  and the wall reads muddier. The light tuner keeps the tile on a slider.
- The panelling oak is three times lighter and greyer (0.6 of its colour about its
  luminance), and the ceiling and its cornice have a limewash of their own, at 0.75 of the
  walls' light and 1.5 times their colour (#aa9e86 to #baaf9a) (2026-11-21): the
  references' panelling is lighter and greyer than the stain's dark red-brown, and
  `library-autumn-02`'s ceiling is darker and amber. Chosen on the light tuner's tints
  (`--oak-tint 3,0.6 --ceiling-tint 0.75,1.5`), then baked: the oak's tint is the last
  step of its bake (`surfaces::Oak.tint`, `BAKE_FRAG`'s `oak_finish`), the ceiling's
  colours are `surfaces::LOOK`'s, and the probes' albedos for the wainscot and the
  bookcases and the reflections' wainscot, cases and ceiling follow them. Replaces the
  wainscot's dark red-brown (sRGB about 14, 5, 2 in style-01's shade) and the ceiling in
  the walls' limewash. The tuner's tints are 1,1 at this look.
- The curtains' tie-back is a soft cord as in the concepts (2026-11-21,
  `curtains.goose`'s `tie_back`): a 9 mm cream cord, its three strands shaded on it,
  once round the bundle at 0.95 m, which it gathers to about three quarters of its width
  and half its depth, knotted on the front toward the hook, two short tails with small
  tassels, and its run hanging slack in a catenary (5.5 cm of sag) to a small brass hook
  turned up at its end, at ±0.95 m and 1.0 m on the pier. It replaces option A's cord
  drawn tight from a pin at ±0.80 m round the bundle and back, which read as a stiff U.
  About 920 triangles a tie-back (5,544 for the six), swept tubes and two balls for the
  knot.
- The tie-back is settled once by a simulation when the room is built (2026-11-21, task
  107; `curtains.goose`'s `settle_tie`), replacing the loop drawn level at 0.95 m and the
  knot as two balls: the cord's loop was perfectly horizontal. The cord is a chain of 68
  points (the loop, the run to the hook, two tails) in Verlet steps at 240 a second, 150
  steps of 10 iterations over fixed buffers, about 4.5 ms on an M-series Mac, once for all
  six tie-backs. The bundle is a soft ellipse a section, its waist gathered round 0.95 m
  where the cord was tied (to 0.74 of its width and half its depth over ±0.13 m), giving
  back a tenth of the cord's way in an iteration; the loop never longer than that waist's
  girth (drawn in without adding speed); the knot held where it was tied round the bundle
  (its front, toward the hook) and the lace gripping the cord along it (a move up or down
  held back by 0.2 of how hard the bundle pushed). The knot's and tails' weight drag their
  side down the waist's lower flank: the knot settles at 0.91 m, the loop's back at
  0.94 m, the run hanging slack to the hook. The cloth then gathers round the loop where it
  settled, per angle round the bundle (its height and how far it draws in), standing out
  a little above and below; the panel's rows close up round the tie (20 rows over the
  hem's 6, from 14 and 5). The knot is an overhand, a trefoil swept as the cord, about
  25 mm across. Rejected: placing the tilt by hand (it misses what gravity does to the cloth), the
  frictionless bundle (the run's pull turned the knot round to the wall's side and the
  loop slid 7 cm down), and longer steps (unstable at 80 a second).
- The tie-back's loop is drawn tight and its tails hang on each panel's cloth (2026-11-23,
  task 107, `build/notes/lace-cord/`; `curtains.goose`'s `hug_ring`, `hang_tail`): the
  settled chain's loop kinked up and down by ±2.5 cm where it had slack and floated off
  the folds, and the tails lay on the simulation's ellipse, not on the cloth drawn, so on
  the panels hung wider (the 0.15 m hang) they stood off it or sank into it. The
  simulation stays for where gravity puts the knot and the loop's tilt; the loop drawn is
  its heights' mean and first harmonic round the bundle (a plane's tilt, down toward the
  knot), each point on the convex hull of the panel's own cloth at that height, grown by
  the cord's radius, so it lies on the folds' crests and bridges their valleys as a cord
  under tension does. Each tail, with its tassel as two more links as wide as its head and
  skirt, is relaxed from straight down (24 steps of 4 passes: fall, keep the links' length
  from the knot, stay in front of the cloth's front along the tail's line), so it hangs
  plumb where free and lies along the cloth bulging below the tie; the tassel turns with
  its last links. The run to the hook keeps its catenary, moved with the knot. The cloth
  still gathers round the chain's loop as it settled: the lace's pattern climbs from the
  hem, so gathering it round the loop drawn tight would move the pattern all the way up the
  drop. Triangles unchanged.
- The tie-back's cord takes its colour from the lace's thread, a shade deeper (2026-11-23,
  task 107, `build/notes/lace-cord-ivory/`; `ROOM_FRAG`'s cord under `ROOM_WALLS`): half
  the thread's linear albedo (`surfaces::LOOK.lace_thread`, #ddd3bf), so about #a19a8b,
  and where its strands are under a pixel or two it fades to their mean (0.91), not to
  their brightest. It replaces three quarters of the thread's (about #c2b9a8), fading to
  1.0: opaque, it read white beside the lace, which shows only as much of its thread as
  it covers. Both renderers share the shader and the table.
- The tie-back's knot dips below the back of the loop and the hook (2026-11-23,
  task 107, `build/notes/tieback-real/`). This replaces the chain-derived loop tilt and
  the cloth's kinked gathering in the 2026-11-23 entry on drawing the loop tight, and
  supersedes the simulation's loop placement in the 2026-11-21 entry. One tilted plane
  sets the heights of both the gathering and the tight cord on each panel's fold hull.
  The nominal ellipse drops 3.8 cm from its centre toward the knot. The lace pattern
  shifts along the drop because its vertical texture coordinate follows the cloth from
  the hem. The existing chain solve supplies the slack run to the hook and the tails
  are laid against the panel below the lowered knot.
- The return arc disappears behind the gathered lace (2026-11-23, task 107,
  `build/notes/tieback-real/`). This replaces drawing the full loop around the fold hull
  in the 2026-11-23 entry on drawing the loop tight. The cord mesh leaves out the
  window-side arc between the bundle's two sides and tucks the ends into the folds.
  This matches the reference's disappearing strand and preserves the lace's mesh and
  motif. Increasing the lace's opacity would also darken the view through the gathered
  folds.
- The curtains' folds hang round at the hem (2026-11-21): from 0.83 m down a panel has
  12 columns a fold, not 6 (whose hexagon read as a zigzag of points seen from above),
  and the hem's line lifts at each fold's turn, scalloping between them. The two grids
  meet on the 0.83 m row, the finer one's extra points on the coarser one's edges, so no
  crack opens. 1,512 triangles a panel (1,152 before, 2,160 more for the six). Rejected:
  the whole panel at 12 a fold (2,304 a panel, where only the hem is seen end on).
- The curtains' lace is way f3 (2026-11-21, `surfaces::LACE_WAYS`' first), replacing f2,
  the first of the four ways baked from the lace library: chosen on the curtains in the
  room. Ways f2, f and d stay built in, on the light tuner's `--lace` and C, while the
  light and later changes may favour another (about 2.1 MB of PNGs in every build).
- The games table's top is 0.95 m across, in the game and the room (2026-11-21, task 107;
  `mesh::TABLE_R`, 14.48 units), replacing the 1.05 m it was and closing the choice left
  open above: between a period games table's 0.80 m and the game's 1.05 m, with room for
  the score sheet at a near corner (task 103); a choice for now. What each side has
  taken still fits, its furthest
  piece 0.36 m from the middle (`build/notes/games-table/src/fit.py`). The wood's map keeps
  the 1.05 m top's extent (`mesh::TABLE_MAP_R`), so the figure keeps its scale and the
  game shows the same top wherever its rim is out of the frame: at 1280 × 800, 800 × 1280,
  a tablet either way and 16:9, the game's shot is unchanged. On a 9:19.5 phone in
  portrait the near rim now shows across the bottom under the panel, with the plain fade
  past it, and at 9:16 a corner of it; the 1.05 m top's showed only at the far corners.
  The light tuner's `--table-top 1.05|0.80` shows the others.
- The shell's swept mouldings shade as curves (2026-11-21, task 107; `shell_mesh`'s
  `sweep`): a profile point's normal is the mean of its two segments' where they turn by
  less than 37°, so the cornice's cove, the caps' ovolos and beads and the plinth's
  rounded edge shade smoothly, and each segment keeps its own at a sharper turn, so the
  fillets and steps stay crisp. It replaces a flat normal a segment, which showed the
  cornice's long cove as bands. No triangles more: each segment had its own vertices.
- A bound book's spine is a curve of five columns, four strips (2026-11-21, task 107;
  `books::spine_at`), replacing two strips meeting at a crest: from below a shelf each
  spine read as two flat facets with a dark line down its middle. Its columns stand back
  on a parabola (the edges 0.12 of the thickness), and their normals turn a quarter further
  than `bulge`'s, rounder than the curve (54° at the edges), so the roundness reads across
  the room and the edges roll into the boards. Flat boards and wrappers keep their slight
  turn. Four triangles more a book (1,536 for the 384).
- The panelled wall's mouldings and the raised panels' rings shade as curves too
  (2026-11-21; `surfaces::strip`, `surfaces::panel_ring`, the rule of the swept mouldings
  above, `surfaces::CREASE`): the wainscot's, the doors' and the shutters' panels. The
  ring's faces take the profile's own normal, which also turns the groove's inner wall to
  face the panel's middle, where the facing toward the side had turned it into the
  moulding. No triangles more.
- The wainscot stops against a door's architrave with no gap, and the architrave stands
  on a plinth block wider and deeper than itself (2026-11-21, task 107; `shell_mesh`'s
  `BLOCK_PAST`, `BLOCK_DEEP`): the block 2 cm past the architrave's outer edge and 6.5 cm
  out (the architrave 5), over the skirting's end; the cap ends square against the
  architrave's side. Replaces a 1 cm gap between the wainscot and the architrave, where
  nothing covered the wall from the block up to the wainscot's top (it showed a thin olive
  sliver), and a block only a centimetre past the architrave and 6 cm out.
- The sun's highlight takes only the sun that comes through a window (2026-11-21, task
  107; `LIGHT_FN`'s `window_open`): the window's pattern keeps out `room.y` of the key in
  its shade (`window_light`), so the rest, 10% in autumn, lit every surface's GGX highlight
  through the walls; on the pier between two windows the wainscot's waxed cap and the floor
  showed the sun's sheen in shade. In `ROOM_FRAG` and, with the room shown, `TABLE_FRAG`
  the highlight now takes `window_open` (0 to 1, a wall keeps all the sun out); the
  diffuse keeps the shade's floor as before, in the room as light thrown back, so it takes
  the occlusion as the probes do. The game, which shows no room, keeps its light exactly.
  The room in shade is darker where the false sheen lit it: style-01's camera's mean 3%,
  the far wall's paper beside the windows a fifth. Rejected for now: dropping the floor
  from the room's diffuse too (the hall view's mean a further 7% down, the look as tuned
  lost); a choice for the light's next round, when the probes carry all of the shade.
- The games table casts its own shadow in the room from a map of its own (2026-11-21,
  task 107; `render3d::table_map`, `shaders::TABLE_MAP_FN`): its top and base drawn into a
  1024 × 512 DEPTH16 map (1 MB) projected along the key onto the floor round the table,
  fitted to the top and its shadow's reach (up to 4 m), with the key's pipeline; drawn
  again only when the key or the table changes, never in the game. The floor, the walls
  it reaches and the base (the top's frieze over it, the column over the legs, the legs
  over one another) take it with the 9-tap filter, its texels about 3 mm on the floor; the
  analytic shadows (`table_shade`, `under_top`) stay where the map isn't drawn. Before,
  the floor took the base's shadow worked out from the column and three straight pieces
  a leg, which met the scroll toes a few centimetres off, and the base none of its own:
  the table floated. Rejected: the table in the key's map (fitted to the board, 2.1× the
  field's texels; the table's shadow on the floor reaches 2.3 m at autumn's sun, and the
  top in it would shade itself where it takes the board's); a blocker search for the
  penumbra (the sun's disc widens it about 1 cm over the table's height, near the
  filter's 1.5 cm).
- Under the games table the floor is darker by its base's own occlusion (2026-11-21,
  `ROOM_FRAG`'s `base_hides`): the drum and each leg as spheres along its curve, a sphere
  of radius r at distance d as high over the floor as h hiding r²h/d³ of the sky
  (Quilez's sphere occlusion), the nearest point of each leg's pieces taken, so the
  scroll standing on the floor darkens it most, tight round the toe. It replaces a round
  blob at each toe.
- The library's corners and edges are darkened analytically, in every tier (2026-11-21,
  task 107; `ROOM_FRAG`'s `corner_shade`, `rooms::Room.corners`): the shell is a box of
  known planes, so a point's distance to each plane standing square to its surface gives
  the share of the room's light that plane hides within a reach, the segment of the
  hemisphere's projected disc beyond d / reach (a half at the plane), times a strength.
  The floor along the walls (to the plinth's face), the walls into the inside corners,
  along the floor and under the cornice, the ceiling past the cornice (half, a cove; the
  cornice keeps its profile's per-vertex shade), the wall over and under the wainscot's
  cap and under the sills, the windows' niches (reveals, sill, the casements' frames,
  head), the doors (jambs, leaf, architrave), round the bookcases (sides, fronts, tops).
  Strength 1 and reach 0.4 m in autumn, against the ChatGPT repaints of our room
  (`02-style-01`, `03-autumn-02`): a soft shade about 0.2 m wide, half the light at the
  line, none past 0.35 m. It darkens the indirect light only (the probes, the harmonics,
  the shade's floor), never the sun. It replaces the floor's band along the walls (0.45 at
  the wall over 0.3 m); the dark line at the plinth's lip stays. Where the probes, 0.3 m
  apart, can't follow an edge, this does, for a few operations a pixel. Rejected: SSAO
  for the room's planes (a pass a frame, and only what the screen shows; it comes in the
  next step for what the box doesn't know: the furniture, the books, the curtains' folds);
  per-vertex occlusion on the shell (its walls and floor are a few large quads).
- What stands out of the library's walls and ends is a finite box in `corner_shade`
  (2026-11-21, task 107; `box_hides`, `holed_wall`, `span_seen`): the bookcases (base and
  upper case), the doors' plinth blocks, architrave legs and heads, the sills' noses, and
  the piers either side of a niche (its reveals, from the wall's face to the glass). Each
  face hides `plane_hides` at its distance times the share of its extent the point sees
  along each of the face's axes (the angle the span takes of the half turn across the
  surface, of the quarter turn along its normal), so the shade falls off past an edge and
  wraps softly round an outside corner, and fades out as the point's distance to the box
  nears the reach. A door's opening and a niche are holes in their wall's face (the leaf
  1.5 cm behind it since the doors were hung, 4.5 before; the niche open), so the floor before an opening and a sill's nose take
  no wall that isn't there. Replaces the endless planes: a case's side and front, the
  architraves' and the sills' edges cut at their ends, which left a 90° wedge of shade on
  the floor off each case's outside corner and hard lines along the openings' edges.
  The boxes go through one loop whose count the compiler can't know, the hall wall folded
  about the door's middle (the trims and the cases are symmetric), and a wall's opening
  is worked out only within the reach: unrolled, the nine boxes made the room's shader
  157 ms a frame at 1600 × 1000 on an M-series Mac (5.6 before), even where it returned
  at once; now 6.0.
- The library's corner and edge shade is baked, not worked out a pixel (2026-11-21, task
  110; `model3d::corner_map`). It depends only on the shell's planes and a surface's place
  and normal, so when the shell's mesh is made (and again when `rooms::Room.corners`
  changes, not while a slider is held) the CPU works the same function out once a texel
  into one R8 atlas, 4096 × 1013 texels (4.1 MB), in about 300 ms on an M1 Pro; `ROOM_FRAG`
  and the mirror's pass read it with one bilinear tap. The mesh is cut into charts, the
  triangles sharing a plane and their vertices (16,623; vertices copied where charts meet,
  47,608 to 73,044), each laid flat with 16 texels along each side, from 2.5 mm to 2 cm a
  texel, so a narrow jamb or a sill's nose keeps its steep shade; each texel takes the
  shade at the nearest point of its chart's triangles with the normal the GPU interpolates
  there, a texel no triangle reaches its neighbour's. A room vertex carries its place in the
  atlas and its chart's first and last texel (56 bytes, 40 before), and the tap is held
  inside the chart, as a pixel's middle past a triangle's edge would read another chart.
  Measured headless at 3024 × 1890, the room view, two rounds: the main pass 23.6 to 18.3
  ms, the mirror's room 1.8 to 1.2, the frame 27.6 to 21.7. The look: a mean difference of
  0.03 to 0.1 levels against 1.3 to 2.5 for the shade itself, one-pixel lines along edges
  seen at a grazing angle, a step a term makes inside a face softened over a texel; the
  game unchanged. Replaces the per-pixel `corner_shade` above (its model stays, in Goose).
  Rejected: a bake on the GPU (the same shader text, a few ms, but new pipelines in both
  renderers and holes where no texel's middle falls inside a thin triangle); per-vertex
  values (the walls and floor are a few large quads); a texture a plane in plan
  coordinates (a plane's faces overlap in plan at other depths, and the swept mouldings
  aren't planes); 1 cm texels on the large charts (9.6 MB, 860 ms, for a third fewer
  pixels over 8 levels).
- With the floor's mirror, the room's box is seen sharply only by the brass and the books,
  drawn with a pipeline of their own (2026-11-22, task 110's fix 2; `shaders::ROOM_SHARP`,
  `render3d::sharp_last`). In that shader only a metal ever took the sharp path (any
  other surface's `px` is 1, so its `sharp` 0), yet `room_seen`'s code alone made the
  main pass 18.3 ms against 14.9 without it at 3024 × 1890 on an M1 Pro, the room's
  shader being near the register limit: most of it the second probe lookup at the hit
  (2.2 ms), then the windows' loop (1.2), the sun through the windows at the hit almost
  nothing alone. When the mesh is made the brass's and books' triangles go last in the
  room's index buffer, and the board's pass draws them with `ROOM_SHARP`, the rest with
  `room_wide`, which is what `room_reflection` gave them. The main pass 18.3 to 15.1-15.4
  ms, the frame 21.7 to 18.4-18.7; the look unchanged but for one pixel at a brass edge;
  one pipeline more, made with the mirror's. Replaces the one shader for the whole room
  with the mirror on (the 2026-11-21 analytic reflection above stays as it was, and
  whole in the room's shader without the mirror, whose floor sees the box). Rejected:
  rearranging the code (one call site of the probes' lookup in a loop for the diffuse, the
  wide and the hit, 1.7 ms slower; the reflection worked out before the diffuse, 5.5
  slower; the window loops counted by a uniform, within 0.5), a cheaper hit (one layer
  of probes saves 1.6 ms, but changes the brass's reflections; a baked table of the box's
  walls goes stale as the leaves move and takes the last texture slot), both short of
  drawing the few triangles that need the code apart.
- The room is drawn with a pipeline per material group, each shader holding only its
  group's code, compiled per tier (2026-11-22, task 110's fix 3; `render3d::room_group`,
  `by_group`, `room_textures`, `make_room_tier`; `shaders::ROOM_FLOOR`, `ROOM_WALLS`,
  `ROOM_METALS`, `ROOM_GLASS`). The groups: the floor; the walls' surfaces (the panelling
  oak, the paper, the plaster and the ceiling, the paint and the sills, the cord); the
  metals (the brass, the books with their gilt), which see the room's box sharply
  (`SHARP_BOX`, as the floor does without the mirror); the glass and the lace, a mesh of
  their own. When the mesh is made its triangles are sorted into the first three groups'
  index ranges, and the board's pass draws each range with its pipeline. Why: the one
  room shader was near the Mac's register limit, so every pixel paid for the code of every
  material and path (fix 2's finding). Measured headless at 3024 × 1890, the room view, on
  an M1 Pro, two rounds, with the views below: the main pass 14.8 to 10.8-10.9 ms, the
  frame's GPU parts 18.1 to 13.7, the fps counter 17.3-17.9 to 12.9 ms a frame; at
  1512 × 945 the main pass 5.0 to 3.6, the frame 6.8 to 5.2. Each group alone in the main
  pass: the floor 5.7 ms, the walls 3.4, the glass 0.8, the metals 0.1. The look unchanged
  (17 shots within a level, as two runs of one build are; the game's unchanged).
  - The tiers are compiled, not switched by uniforms: the phone's pipelines leave out the
    screen's occlusion and the contact shadows (`NO_SSAO`) and make no mirror's; the
    standard and high tiers' have both. The pipelines are made for `ssao_allowed` and made
    again when it changes.
  - The floor's mirror draws the walls' and metals' ranges with their own pipelines
    (`MIRROR_PASS`: linear light, no screen maps, nothing seen sharply) and not the floor,
    which lies under its clip plane: the mirror's pass 1.3 to 0.73-0.78 ms.
  - The tonemap is a define (`LINEAR_OUT`, `ROOM_FRAG`'s `room_out` and `TABLE_FRAG`'s
    end): tonemapped sRGB for today's 8-bit targets, or the light itself, as the mirror's
    room and table now take it (the table's in place of its uniform switch, `ssao.w`
    -1). The HDR step can give the main pass's pipelines `LINEAR_OUT`; the view out still
    switches by its uniform.
  - Each group's shader declares only the textures it reads, without gaps (gfx counts a
    shader's samplers from 0; ngfx's root takes them in that order): at most 11 of
    ngfx's 16 (the walls with the screen's maps), so a new material's textures fit.
  - The light tuner's views (the screen's occlusion, the indirect light, the sun's
    highlights, the floor's reflection alone) cost 0.55 ms as uniform-off code, so they are
    pipelines of their own made while a view is on (`ROOM_VIEWS`, `room_views_on`).
  Replaces the one room shader with its `ROOM_SHARP` split above (the metals' group keeps
  that split), and the table's mirror switch by uniform. Rejected: splitting the walls
  further (their shader with only the plaster's code drew them 0.1 ms faster, without the
  oak's 0.26: less than a draw and a pipeline more pay for); keeping every texture in
  every shader at fixed slots (15 of 16 taken already); the views as uniforms.
- Glass and lace use separate pipelines and index ranges (2026-11-23, task 107).
  This replaces the shared `ROOM_GLASS` shader and draw from the material grouping
  above. `ROOM_GLASS` and `ROOM_LACE` compile each material's shading separately so
  a fragment never selects between the glass and cloth code. Both renderers blend the
  glass before the lace in the room and its floor reflection. The order of triangles
  within each material follows the window mesh. See task 107 for the Mac timings and
  image comparisons.
- The lace is drawn back to front (2026-11-29, task 124), replacing the window mesh's own
  triangle order above for the lace. It blends without writing depth, and from low along
  the window wall a far fold's triangles painted over a near one's. Each panel's grids
  (the hem's and the rest) hold their columns twice, along the wall each way, built with
  the mesh; a draw takes the columns on each side of the eye's foot from the way that runs
  toward it, the panels farthest from the eye first. The cloth is a sheet over the wall,
  the eye always out in the room, so a column hides only columns between it and the foot.
  Rejected: sorting triangles each frame (an upload a frame, and wrong between long
  triangles); writing depth for the thread (the lace's soft edge and its alpha lost);
  weighted blended OIT (another target and pass for one material).
- The high tier draws the 3D scene under a budget of 4.1 million pixels and scales it up to
  the screen with Catmull-Rom; the UI over it keeps the screen's pixels (2026-11-22, task
  110's fix 4; `render3d::scene_size_of`, `HIGH_SCENE_PIXELS`, `upscale_pass`,
  `shaders::UPSCALE_FRAG`). The room's passes cost about their pixels (the main pass
  10.9 ms at 3024 × 1890, 3.6 at 1512 × 945 on an M1 Pro), and a Retina or 4K screen
  draws more than the look needs. A screen over the budget draws the scene at the scale
  that fits it, keeping its shape (0.85 of a 3024 × 1890 screen's side, 0.70 of 4K's);
  under it, nothing changes. Measured headless at 3024 × 1890, the room view, two rounds,
  GPU ms by Metal's encoder labels: the main pass 10.9 at native, 8.2 at 0.85, 6.6 at 0.75,
  5.5 at 0.67; the frame's parts 13.7, 10.9, 9.1-9.2 and 7.9 (the last with nine taps);
  the fps counter 12.9, 10.1, 8.4 and 7.2 ms a frame. The upscale itself 0.30 ms
  (Catmull-Rom from five bilinear taps; nine taps 0.44 for the same look within a level,
  bilinear 0.11). The 0.85 keeps the lace's net and the board's grain close to
  native at 100%; 0.75 and under soften them visibly. The budget is the one constant to
  change; the light tuner's N cycles it against fixed scales and M the filter
  (`build/notes/builder-24/` shows the crops).
  - Everything the scene's frame draws follows its size: MSAA's or SMAA's targets (the
    antialiasing is done before the upscale, which keeps its edges), the screen's
    occlusion at half the scene, the glow at a quarter. The floor's mirror keeps its least
    width of 1600 texels, so at these scales its map is the same and its cost falls only by
    the pixels reading it (0.77 to 0.64 ms at 0.85).
  - Only `draw()` into a given target scales (the light tuner's screen, and the high mode
    when it draws every frame); the app's kept image is drawn at the screen's size, so the
    standard tier and phones are as they were: the 3D board at native pixels with 4× MSAA
    (2× on a slow Android device), and no room yet. The game's shot is unchanged.
  - Rejected: bilinear (0.2 ms cheaper, but at a scale it kept a quarter to a third less
    of the high-frequency detail than Catmull-Rom, the lace's net and the grain smeared);
    FSR1's EASU and RCAS (an edge-adaptive filter of twelve taps and a second pass at the
    screen's size, for the softness 0.85's Catmull-Rom hardly shows); a fixed scale (a
    pixel budget caps the cost on any screen, and a smaller window stays native); folding
    the upscale into the glow's add (0.15 ms, both shaders' code for it).
- The scene's resolution budget is off by default: the 3D scene draws at the screen's native
  size on every screen (2026-11-22). It replaces the budget's default above; the code stays
  (`render3d::scene_size_of`, `scene_pixels`, `scene_scale`, `HIGH_SCENE_PIXELS`,
  `upscale_pass`), and the light tuner switches it on with `--scene-pixels`, `--scene-scale`
  and N. It is meant to become a "render scale" setting: native by default; an auto mode
  that lowers the scale only while frames miss the display's refresh; and a fixed 4.1 MP
  cap as a manual choice. A cap chosen for one Mac's Retina screen doesn't fit a 4K monitor,
  an ultrawide or a desktop GPU, which may draw native at full rate; only a measured miss
  should cost the picture its sharpness.
- The doors' and windows' painted wood takes the paint research's quiet variant, drawn
  with a pipeline of its own (2026-11-22, task 107; `build/notes/paint-research/`,
  `room_shell`'s `joinery.goose` and `relief.goose`, `shaders::ROOM_PAINT`,
  `render3d::GROUP_PAINT`). Old oil paint on pine reads quiet: soft rounded arrises, dirt
  in the quirks, a hairline at each joint, each piece catching the light a little
  differently, and brush and grain only in the sheen under grazing light. So, in the order
  the research gives, each step judged in shots: (1) the shape in the mesh: fillets 1.2 mm
  on the doors and 0.9 mm on the windows, the quirks 40% shallower, each piece tilted
  about 0.2° and each panel cupped 0.8 mm; (2) the lines from distances the mesh carries in
  its uv: a 3 mm dirt band in the recesses (−9 to −14%, toward a warm grey, rougher) and a
  0.3 mm hairline at the joints, both filtered over the pixel; (3) one relief tile made in
  code at startup, driving the normal and the sheen, never the colour. Sheen 0.36 on the
  doors and 0.42 on the windows; the colour `#c6beae`, a percent's tone a piece. The
  tile's heights are twice the research's quiet ones (a 5 µm brush): at its own they made
  at most 7 levels' difference in a close-up at 0.2 mm a pixel in the sun, nothing to see.
  - Its own pipeline: the walls' shader lost the paint's code and the paint's has only
    its own (the sills' stone stays with the walls), so the quiet paint's cost falls on
    its pixels. Measured headless at 3024 × 1890 on an M1 Pro, the room view, GPU ms by
    Metal's encoder labels, two rounds alike: the main pass at native scale 10.86 before,
    10.66 with the split alone, 11.10-11.11 with the quiet paint; at the 4.1 MP budget
    8.19 and 8.41-8.43; the salon door's view at native 5.43 and 5.68; the frame's parts
    13.68 and 13.99-14.00; the fps counter 12.8-12.9 and 13.1 ms a frame. Of the quiet
    paint's 0.44 over the split, its mesh 0.18 (the fillets 0.12) and its shader 0.25
    (the tile's fetch 0.05). The mesh 35,074 to 37,906 triangles (made in the same 12-14
    ms), the corners' map 16,623 to 18,159 charts in the same 0.29 s, the tile 25 ms and
    1.4 MB.
  - A fillet's normal turns through 90° over a millimetre; a pixel's middle past the
    strip's edge reads it far beyond, and the arrises shaded in dashes. The shader holds
    it within 46° of the strip's own plane. Some dashing stays where a 0.9 mm fillet is a
    fraction of a pixel (a casement's cover strip at 2 mm a pixel).
  - Under a pixel the fillet takes the normal of the face that faces the eye more
    (2026-11-23, `build/notes/paint-edges/`): the sunlit casements' edges and bars showed
    bright dots that crawled as the eye moved, the strip being a few of a pixel's samples
    shaded at its middle. Faded in as the mesh's normal turns 0.8 to 2.2 of its 1.41 within
    a pixel, so at a metre's distance (two pixels at 4K) the eased edge still catches the
    light. Rejected: the strip's own plane (a lit 45° line the samples still dashed) and the
    face on the pixel's middle's side (it flips along a slanted edge: the dashes again).
  - The mesh is closed where it cracked (2026-11-23): side faces along the grain and the
    fillets beside them are split where the front's edge is, and fillets across the grain
    are whole, so no vertex lies on another face's edge; a fillet's end that meets no
    other rounded edge is closed out to the box's corner. The T-junctions showed the
    glass through as single dots at the outer casement's stiles. The shell 37,906 to
    40,182 triangles.
  - The whole shell closed once it is built (2026-11-24, `src/model3d/mesh_close.goose`):
    vertices under 0.1 mm apart welded, then every triangle with a vertex inside one of its
    edges split there. The wainscot's frame had 645 T-junctions with nothing behind them
    (no wall is built behind the wainscot), a likely cause of the oak's single bright
    pixels; with the bookcases', the paint's, the plaster's and 405 mitre gaps, 0 left. About
    0.2 s a build on the PC; the shell 38,262 to 49,148 triangles. Rejected: closing each
    piece by hand (the wainscot's was, first), a chain of further splits. The headless
    check that found them (T-junctions, gaps, open and shared edges, a ray through each
    seam for what it shows; `CRACKS_ALL=1` lists each) is removed; it is
    `test/model3d/cracks.goose` at 94f13070. Left open: edges of more than two triangles
    (57 to 638 after the pass) and free open edges (oak 136 to 186), not looked into.
  - The light tuner keeps the old paint one key away (J, `--paint old`) and switches each
    step alone (`--paint-off fillets,tilt,dirt,joints,tile`, `--paint-relief K`), in a
    shader of its own (`PAINT_STEPS`) used only while a switch is off, so the app's has no
    switches.
  - Rejected: the materials pass's paint (`build/exp/materials`, 2026-11-21, judged far
    worse): the wainscot oak's coarse figure as relief under the paint (joinery here was
    pine, its pores filled by many coats), 0.2 m value-noise "brush" cells that read as
    soft streaks a few centimetres wide at every distance, relief in the diffuse at full
    strength rather than in the sheen, and edges and the hand's zone worn to dark oak by
    screen-space curvature, which crawls and reads as dirt or rust. Also left out for now:
    the research's lived extras (chips to an older coat, hand grime and burnish, kick
    scuffs, a per-leaf door map), the user's to choose.
- The painted wood under the physical light reflects the room's map and the windows past the
  glass as the walls do (2026-12-08, `build/notes/grazing-doors/`; `shaders::PAINT_PHYSICAL`,
  the pipeline `paint_physical`, ROOM_FRAG's `refl_seen`), replacing for that light the
  probes' wide light (`room_wide`), which holds no window. The doors' bevels and stiles
  lacked the windows' grazing shine Cycles shows. Measured, three causes:
  - Cycles' paint had no gloss: `painted_wood` was built on `diffuse(..., spec=0)`
    (Specular IOR Level 0), its glossy pass about 0, so the edges' brightness in the
    reference was diffuse light. It takes f0 0.04 now (`spec=0.5`), as the shaders do.
  - The app's paint read `room_wide`: 0.005 to 0.019 along the bevels' reflection and 0.009
    on the hall door's flats, where the walls' path reads 0.05 to 0.37.
  - `outside_map`, the view out past the glass, ignored the maple (`room_light::sky_along`)
    while the bake lights the room through it (`window_sky`). On the hall door the view out
    made 0.79 of the glossy, and the flats' glossy came out 2.0 times Cycles'. The map now
    averages `window_sky` over each half's sky samples (`render3d::outside_past_maple`); the
    walls, the floor and the case read the same map and move with it.
  - The doors' glossy against Cycles' (glossy direct and indirect times its colour, the
    classes split by its normals), before → after: the hall door's flats 0.05 → 1.31, its
    bevels 0.07 → 0.52; the room's door's bevels 0.67 → 0.72, its flats 0.41 → 0.66. The
    hall door's whole light on its flats 0.88 → 1.07.
    Measured under load, one run of two rounds at 3840 × 2160 on the Mac: room +1.9 ms, hall
    +0.8, corner +1.4 a frame (30.9 → 32.9, 34.1 → 34.9, 38.3 → 39.7; the rounds' spread up to
    2.4 ms). The walls' map path cost about as much (2026-11-29).
    On the light tuner's walk (12 frames strafing and turning) the doors' frame-to-frame change
    keeps its proportions (second difference over first 1.61 against 1.62 on the hall door): the
    brush's grain catches the window and moves with the view, with no new flicker.
  - Rejected: the sills' `niche_seen` (analytic for a point in a niche, not for a door across
    the room); the view out from the park's pictures (`outside_pano`, the case glass's): the
    walls and the floor keep `outside_map`, the bake's own light, and the paint follows them.
  - Pass 2 (2026-12-08, the user's review): the paint counts each window by GGX's share of
    the lobe, not a box's (ROOM_FRAG's `lobe_share` in `niche_cover`, under ROOM_PAINT): the
    share of a footprint is the GGX slopes' marginal, a Student t of 2 degrees in closed form,
    at twice `lobe_spread`'s width, as the reflected ray turns twice the normal's tilt.
    Replaces for the paint the uniform box alpha times the distance each side. Modelled from
    the hall door at the paint's alpha 0.13 (`build/gd/py/footprint.py`), the box gave the
    window 0.46 to 0.72 of the lobe where the middle ray met it, against GGX's 0.23 to 0.28,
    and nothing below the sill, against 0.03 to 0.10; the t share is within 4 to 11% of GGX's.
    The hall door's glossy over Cycles' by height, top to bottom in eight bands, 1.95 4.50
    3.14 1.64 0.69 0.26 0.10 0.10 → 1.58 2.40 1.29 0.73 0.43 0.38 0.45 0.67 (the whole door
    1.29 → 0.79, its flats 0.80, its bevels 0.34, its whole light on the flats 1.00); the
    room's door unchanged (flats 0.66, bevels 0.72). The broad tap's roughness mottling is
    halved on the pieces that are neither a window's, a shutter's front nor a sill's top
    (the doors, their linings and architraves, the stove's painted strip, the shutters' backs
    and edges): at full it broke the window's reflection into patches. Not timed.
  - Left: the hall door's top bands 1.6 to 2.4 times Cycles', the windows' level in
    `outside_map` brighter than the window Cycles shows (the case glass's round 2 above
    measured 4.5 to 14 times); the walls' and the floor's `refl_wall` keep the box, matched to
    Cycles with it (2026-11-29) and likely off the same way, to be measured before a change;
    the bevels facing up and down in the room's view, lit by the next panel's sun patch, at
    0.07 to 0.17; the bevels' diffuse 0.65 to 0.89 of Cycles' (the mesh's occlusion and the
    dirt band). ngfx has no map (task 131), so its `paint_physical` keeps the probes' light.
- The window view's first steps, each in the pipeline it belongs to (2026-11-22, task 107;
  the plan `build/notes/window-view/`, built by builder 27, `build/notes/builder-27/`): the
  lace hung 0.15 m further over the openings on all three windows, so the low sun reaches
  its inner folds; the sun's shadows on the lace at their full depth, a little stronger
  than the room's lifted shade gave them, and the lit cloth glowing 60% more; a soft share
  (0.35) of the sun the lace stops scattered on below it in a cone about 25° across; a
  broad veil of about 10° round the sun in the sky; dust motes over the games table, lit
  by the sun at each mote through the bars, the lace and the leaves, a pixel or two
  across, only in the view from the table; and the glass's wiped film and cleaning
  scratches from a tile made in code, faint, showing only toward the sun.
  - No god rays: the dust is particles lit where they are, never light scattered in the
    air, which is what draws shafts; and no starburst round the sun.
  - No tree is drawn through the glass and no new wind (the plan's W4 and W6): the tree
    is a research of its own (`build/notes/tree/`). The veil is only the sky's.
  - Each step is a strength over its look's (`render3d::window_view`, `sun_veil`; 1 as
    made, 0 off), not a tuner-only shader variant: at 0 the room matches the build before
    exactly (one pixel of the room view by a level), the old paint and stone too, and the
    game's shot is unchanged in both renderers. The light tuner's Z switches them all.
  - The lace's light below lives in `LIGHT_FN`'s `shell_open`, which every room group
    shares, from the same `lace_shadow` call as the shadow (the outline blurred wide times
    the pattern's mean stop): a second call cost 1.05 ms on and 0.39 off. It still costs
    0.70 ms of the room view's main pass at 3024 × 1890, the most of the steps, because
    every pixel it reaches shades the sun; kept on as asked, its cost an open choice.
  - The scratches follow Raymond et al.'s cone (a groove glints where `t · (l + v)` is
    near 0), the film a Henyey-Greenstein lobe (g 0.75); both are skipped past 35° from the
    sun. Rejected: the plan's per-pane turn of the tile (each window and sheet takes an
    offset of its own), the near, out-of-focus dust discs (the dust is to be a few pixels
    at most).
  - Costs, headless 3024 × 1890 on an M1 Pro, the main pass, two rounds alike: the room
    view 10.95 before, 11.08 with every step at 0, 11.94-11.95 with all; the table-window
    view 4.58, 4.75, 5.04-5.05; at the 4.1 MP budget the room 8.28-8.32 and 9.04-9.05,
    the table-window view 3.59 and 3.94 (each step's share in task 110).
  - The scratches thinner and half as many, the film a quarter fainter (2026-11-22, task
    107, builder 31): from the table a millimetre texel drew 3-4 px hairlines at 3024 ×
    1890, so the tile is half a millimetre a texel (1024 texels, 5.6 MB with its mips,
    about 210 ms to make once), 35 arcs and 12 straight wipes; the film scatters 0.0015
    of the sun, was 0.002. Rejected: a finer tile repeating every 0.256 m (it would
    repeat inside a pane). The main pass unchanged.
- The lace's room-side fill is lowered in the shade and in its folds' valleys (2026-11-23,
  task 107, `build/notes/lace-shade/`; `render3d::lace_shade`, the light tuner's
  `--lace-shade-fill` and `--lace-fold-ao`): where neither the sun nor the sky behind the
  niche reaches the cloth its fill is half (0.5), and the folds beside a point take 1.5 times
  their baked depth off it (`curtains.goose`'s `fold_hidden`, up to 0.4, so the deepest
  valleys keep 0.4 of it). The user's pick, by eye against the references there: the lace
  read far more realistic, its folds deep where the room's light can't reach. Replaces the
  fill at full strength everywhere (1 and 0, the tuner's first defaults).
- The board and the table in the room take the sun through the shell's own windows
  (2026-11-22, task 107, builder 29, `build/notes/builder-29/`), as the room's surfaces do
  (`LIGHT_FN`'s `shell_open`; `shaders::LIT_SHELL`, `TABLE_SHELL`). Before, they took the
  game's window, whose opening stands on the line from the board's middle to the sun: a
  sun turned 30° across the window wall lit the board through the pier beside the
  window, and at today's 20° the board, behind the casements' frame, was still lit. The
  game keeps its window; only the room's pipelines changed (the HDR lit and table ones, the
  room's table and its mirror, and an 8-bit `lit_shell` made when the shell shows), so the
  game's shot is unchanged in both renderers.
  - The box window bounds the sun's angle: its two casements 0.2 m apart in a 0.8 m wall
    narrow an oblique beam, so the board at the table as made is lit within about ±10°
    across the wall, to about 25° with the table moved along the wall, hardly past that.
    The sun's turn and height and the table's place are the user's choice from six options
    the light tuner's `--sun-check` verified (`--table-at` moves the table); none is the
    default yet.
  - Costs, headless 3024 × 1890 native on an M1 Pro, the main pass, two rounds: the
    table-window view (option 2's sun, the dust off) 8.18-8.28 to 8.84-8.90 ms, `shell_open`
    on the board's and the table's pixels; the room view unchanged within the rounds'
    spread (11.73-11.90 to 11.87-11.90).
- Light through the shell's windows lands only where the glass lets it (2026-11-22, task
  107, builder 30, `build/notes/builder-30/`). The lace's light below came from the niche's
  arched outline, not the glass: a faint arch of light, with the tree's dapple in it, stood
  round every sun patch on the wainscot, the doors, the floor and the games table, where the
  frame, the sashes' surround and the plaster round the niche should have kept it out; and
  the lace glowed in the same arch from the sky it took to see through the whole niche. Now
  the cone's light is cut to the casements' glazed opening at both glass planes, blurred as
  wide as the cone (`LIGHT_FN`'s `glazing`), and the lace sees the sky only through that
  opening (`sky_behind`). The lace's own shadow had been blurred 3 cm a metre over the
  sun's penumbra, 0.3 m at the far wall, so the panels' inner edges over the glass left no
  trace in the patch; at 0.6 cm a metre (`LACE_SOFT`) their pattern shows on the patch's
  sides where the lace hangs in the sun's path. Which rays the lace meets is geometry: at a
  sun square to the wall only the patch's far part comes through the glass the hung lace
  covers (the upper sash's outer panes), an oblique sun covers more on one side.
  - The game's shot is unchanged in both renderers (all of it is `SHELL_WINDOWS` code).
    Main pass at 3024 × 1890 native, two rounds: the room view 11.84-11.85 to 11.98 ms,
    the table-window view 9.02 to 8.95-8.97.
- The menu scene's sun, table and board start from library-home-01's sun and sit two
  players across the beam (2026-11-22, task 107, builder 30, `build/notes/builder-30/`).
  - The concept's sun is about 20° across the window wall, from the left as seen from the
    room, and about 12° up: its level camera puts the disc 20° left of its axis and 12°
    above it at a 60° lens (9-15° up for 75-50°). Seen from the table-window view's chair
    the same pane needs it 29° up. With the table as made, `--sun-check` lights none of the
    board's field at either height (0 of 81 points): the oblique beam ends on the sash and
    the frame of the 0.8 m deep box window. Moving the table 0.375 m toward the stove's end
    (4.125, 5.8: still 1.2 m from the wall, its middle in front of the middle window) lights
    all of it (81 of 81) at both heights; between 12° and 29° up the height changes nothing,
    all of it the lower sash. So the concept's sun stays, the table moves; past about 25°
    across the wall no place lights the whole field (72 of 81 at 25°).
  - The players sit across the beam: the board's own axis between them square to the
    sun's way across the floor, the board turned by minus the sun's turn (-20° for the
    concept's). Both get side light; neither faces the glare or shades the board; and the
    field, seen along the beam, is 0.28 m wide, inside one leaf's 0.37 m of glass (square
    to the wall it is 0.36 m, a stile's shadow across two corners: 73 of 81). Each chair
    has 0.9 m behind the table's edge (its 0.5 m and room to pull it out) clear of the
    walls, the sills, the lace, the doors' swing and the bookcases; no chairs are modelled
    yet. Rejected: across the wall (the window-side chair has 0.725 m to the
    wall, too little, that player's back shades the board and the other faces the glare);
    the concept's table in front of the pier (`concept-pier`, 3.625: lit, but its middle
    0.225 m past the niche, against the plan) kept only as an option.
  - The table's top turns 25° under the board, so its figure no longer runs square to the
    board's; its base turns with it. The room's table only, a tuner's value for now.
  - Six placements, each verified by `--sun-check`, are on the light tuner's A key and its
    `--place` flag; none is the app's yet, the user picks. Costs: as before within the
    rounds' spread (task 107).
  - The menu scene's placement is `less-turned` for now (2026-11-22): the sun 12° across
    the wall and 15° up, the table at 4.4, 5.8 (0.1 m off the plan's place), the board
    turned -12°, the top 25° under it. The tuner starts there without `--place`; `--place
    free` gives the other flags' own. The other five stay on A.
- The table-window view's dust is flakes and lint in the sunbeam (2026-11-22, task 107,
  builder 29), replacing builder 27's round points in a box as the default: irregular
  flakes and short fibres a pixel or a few across at 3024 × 1890, each tumbling slowly on an
  axis of its own and glinting as a face (a fibre's length) turns square to the sun and the
  eye, dim between; placed in the beam's own volume over the table round the board (sheared
  as the sun comes in), lit only by the sun straight through the glass, never by the shade's
  floor or the lace's scattered light, and not drawn where unlit. Three densities (40, 90,
  220 motes); the old round points stay a switch away. Measured as above: 0.0-0.1 ms over
  the dust off whatever the density, the old points 0.04-0.19.
  - The beam's haze, an experiment off by default (2026-11-22; it relaxes the "no god
    rays" rule above for this one switch only): 900 faint, even sprites 8 cm across in the
    motes' volume, lit as they are, so a slight in-scatter shows the beam with the bars'
    stripes. It costs 0.8 ms of the main pass (9.72-9.74 against 8.90-8.98), the sprites'
    overdraw; a strength of 0.0004 is subtle, 0.001 reads as smoke. A ray-marched in-scatter
    over the beam's volume would be the alternative if it is kept. Replaced on 2026-11-22 by
    the analytic haze below.
- The table-window view's dust is real dust's points (2026-11-22, task 107, builder 33,
  `build/notes/builder-33/`), replacing builder 29's motes as the default (they stay as
  `--dust motes`, matching their old picture within a level). Each mote is a fixed Gaussian
  footprint (sigma 0.75 px) at any size and distance, carrying the light it really scatters:
  the sun's irradiance as the room's surfaces take it × its cross-section × its phase
  (Henyey-Greenstein g 0.7 with a fifth isotropic, plus a narrow lobe toward the sun) ×
  pixels a metre squared, so its brightness is energy-conserving over the footprint. Sizes
  are log-normal; 15% are fibres, 10 µm thick and 0.5-3 mm long, drawn as projected lines a
  pixel wide; flakes glint for a few frames as they tumble. They drift, rise where the air is
  warm, settle by size and swirl in four divergence-free waves, all in world cm a second and
  none random a frame. Three densities, 250, 500 and 1000 points in the beam's volume, denser
  round the board. With the lens on each point is the lens's disc, its light spread over it.
  - Exact points are about 40× too faint to see against the shaded wainscot; a factor of 40
    (`--mote-bright`) stands for the camera exposed for the window, where the larger motes
    show. They then read about as visibly as the old motes.
  - Measured as above (the menu view, two rounds): the main pass 9.87-9.92 ms against
    9.81-10.06 with the dust off and 9.83-9.90 with the old motes; the dust's own pass
    0.24-0.34 ms whatever the dust. The points cost nothing measurable.
  - The lens's discs are drawn in the scene's pass for now; they move after the depth of
    field's blur when it comes.
- The beam's haze is analytic (2026-11-22, task 107, builder 33), replacing the sprite haze;
  an experiment off by default, in the light tuner only (`--haze`), needing the room's
  pre-pass. The sun is one direction and the glass flat, so how much sun reaches any point
  is what passes the beam's cross-section where the point maps along the sun onto the outer
  glass's plane. A small pass draws that cross-section each frame into an atlas, a slot a
  window: the panes' coverage, exact (each sash of the outer glass cut by one of the inner
  glass's and the niche's opening is a product set of columns and rows), times the lace and
  the tree, sharp and blurred. The haze, at the pre-pass's half size, carries each pixel's
  view onto that plane, where it is a segment, and averages the atlas over 12 jittered taps
  along it; the stripes blur with the depth from the glass as the sun's disc widens the
  bars' shadows. That lit length × sigma × the phase (g 0.7, a fifth isotropic) × the room's
  sun is added into the HDR target before the glow. Strengths: the air's sigma 5e-5, 1.5e-4,
  4e-4 a metre (clean, lived-in, just dusted, the research's estimates) and 3e-3 with its
  stripes four times as soft (the ChatGPT study's beam).
  - Looking toward the sun the stripes converge on it and read as light shafts; a softness
    that grows toward the sun (`--haze-toward`, 4 in the study's preset) melts them into
    the beam, which keeps to the "no god rays" rule above.
  - Rejected: walking the panes exactly for every pixel. Its first version, a few hundred
    rectangles a pixel, cost 3.7-4.0 ms at half size (14.9 at full); walking the product
    sets instead made the clip cheap but the pass stayed at 3.4 ms, the lace's and tree's
    code costing registers even where it never ran (2.1 ms without it). With the atlas the
    haze's three passes take about 0.7 ms at 3024 × 1890 (the cross-section 0.15, the haze
    at half size 0.34-0.37, its add 0.18-0.22; two rounds, the menu and the room views
    alike, every strength), the frame's GPU sum 0.5-1.0 ms over the same view without; at
    full size 1.5-1.8.
  - The old soft stripes, the panes grown and shrunk, added light where a shrunk pane
    vanished: about 40% more than the sharp beam. The blurred atlas keeps the sharp beam's
    light, so the study's sigma went from 2e-3 to 3e-3 for the same look.
- The dust and the haze are the main menu's scene's only, never the game's (the user,
  2026-11-22; task 107, builder 34, `build/notes/builder-34/`). The light tuner keeps only
  the points (`--dust off|points|points-few|points-many`, D cycles them): builder 27's
  round points in a box and builder 29's flakes and lint were taken out of the tuner, the
  shader and `render3d::Dust`, which replaces the two entries above for the dust's ways.
  - The fibres among the points read as stripes: they are now half a point's footprint
    across (sigma 0.375 px at 3024 × 1890), sub-pixel, with their light kept, so each is a
    fainter, thinner line (`--fibre-width`, 1 the old width; `--mote-fibres 0` none). The
    points themselves are unchanged.
  - The haze's levels, the user's (2026-11-22): the main menu's scene at the study's (sigma
    3e-3 a metre, its stripes four times as soft and softer toward the sun, 4) with the
    motes; the game's own scene, should it get haze, at just dusted (4e-4; the user's slider
    sat at about 4.5e-4, "certainly not more"). The tuner's `--haze menu` and `--haze game`
    give them; the haze stays off by default and nothing of it is in the app yet.
- The depth of field's groundwork for the scenic views (2026-11-22, task 111; the plan
  `build/notes/bokeh/`'s B0 to B2, built by builder 28, `build/notes/builder-28/`): one lens
  for every pass that will blur, the scenic views drawn in HDR, and a sampled depth of the
  scene. Nothing blurs yet. The user's choices: depth of field only for artistic scenes
  (the menu's and a few more, never the game), on the high tier; tablets the cheap
  fallback later, phones none; the concept's flat disc the default lens; a fixed aperture
  per scene, the focus pulled in dioptres over about 2.2 s.
  - The lens is a thin lens written as a tuner wants it: a disc's radius aperture ×
    |1 − focus / d| of the width, the aperture the radius at infinity (independent of the
    field of view), capped before and behind the focus. The motes already followed that
    shape, so they take it when it is on.
  - HDR: 4× MSAA in RG11B10F (as many bytes as the 8-bit target, MSAA kept for the bars,
    twigs and the leaves' coverage), RGBA16F MSAA where RG11B10F can't be drawn into;
    rejected 1× RGBA16F with SMAA. Measured headless at 3024 × 1890 on an M1 Pro, two
    rounds alike: the room view's main pass 11.93-11.96 ms in 8 bits, 11.63-11.64 in HDR,
    the tonemap's pass 0.45-0.46 after it, the frame's GPU parts 14.90-14.93 to
    14.82-14.84; the table-window view 5.02-5.04 to 4.65-4.66 and 0.43-0.44 (7.46-7.58 to
    7.39-7.48); at the 4.1 MP budget the room 9.02-9.03 to 8.81-8.82 and 0.35, the frame
    11.87 to 11.85-11.86. The pipelines gain what they no longer tonemap; the pass costs
    about that again. RGBA16F's main pass 0.1 ms dearer and its targets 114 MB more at that size.
  - Each pipeline keeps its own tonemap's toe (the room's on the luminance, the board's and
    the table's on the least channel) and the shoulder, grade and dither move to the pass
    after: the toe only lowers the darkest 4%, which no disc will show, and one tonemap for
    all stays an open choice (the toes' switch above). The surfaces then match the
    8-bit picture within 2-3 levels (the dither and RG11B10F's steps). What differs is
    what blends: the lace and the glass over the sky now mix in linear light, so the lace
    reads lighter and more opaque, and the glass's film and scratches, added at the sRGB
    curve's slope over a bright sky (0.5) in 8 bits, add their light linearly, by the
    curve's slope about three times stronger over the darker tree than over the sky; the thin bars against the sky
    resolve in linear light, a little thinner. These are left for the user to retune in
    HDR (the shots page), not hidden by a compensating factor.
  - The glow keeps reading the tonemapped picture for now: from the HDR light it needs its
    threshold retuned, and it belongs after the depth of field (B4).
  - The depth is its own 1× pass (the main pass's is multisampled, which SDL can't
    sample), DEPTH32F, the lace written where its thread covers half the pixel; the view out
    writes none (its own layer gets the tree's depths in B3). The tuner's views (the
    distance, the lens's signed disc) are drawn from it. It costs 0.19 ms at 3024 × 1890 in
    either view (0.16 at the budget), its view 0.13; 23 MB at native, as the HDR resolve.
  - Kept in the tuner only: the app draws no scenic view yet (`hdr_allowed` is off), so the
    game, the standard and phone tiers and the app's kept image are unchanged; the game's
    shot is identical in both renderers. ngfx has the same pipelines, passes and
    targets (its multisampled one transient), not yet run in a scene.
  - A NaN in the glass's scratches (`atan(0, 0)` where no groove is) dropped those pixels'
    added light in 8 bits and blacked them in HDR; fixed, 34 pixels of the table-window
    view gain their glint (up to 7 levels).
- The scenic views' glow is drawn from the HDR target's linear light, before the tonemap
  (2026-11-22, task 107, builder 32, `build/notes/builder-32/`; `render3d::glow_pass`,
  `HdrGlow`, `shaders::GLOW_DOWN_FRAG`, `GLOW_UP_FRAG`). This replaces, in HDR, the window's
  glow of 2026-11-21, which read the tonemapped picture's near-white and so could not tell
  the sun from a white sky; the 8-bit path keeps that one as its fallback. Light over a
  threshold (1, a soft knee of 0.5) is picked into a quarter of the picture (a 4 × 4 block a
  texel), halved five times with Bjorge's dual filter (5 taps down, 8 up) and widened back,
  each level blended over the one above by the reach (0.65), so the levels' shares sum to
  one; the tonemap's pass adds it times the strength (0.06), which round the windows looks
  like the old glow. One step, not a one-off for the sun: the bokeh's composite (B4) takes
  it. Rejected: a Gaussian at a quarter (the old glow's, too short a reach for a sun's
  bleed without many taps) and an energy-based glow with no threshold (it softens the
  whole room). Cost at 3024 × 1890 on an M1 Pro, two rounds: the glow's passes 0.38-0.44 ms
  (the first pick, reading the whole target, 0.23-0.24), the tonemap's pass 0.08-0.10 ms
  cheaper as it now writes the target itself, so the frame is 0.08-0.28 ms cheaper than with
  the old glow; six RGBA16F levels, 3.8 MB. ngfx has the same passes,
  built but not yet run in a scene, as the rest of HDR.
- The glow's first pick is a tent over 8 × 8 pixels a texel, each tap thresholded before
  the average (2026-11-23, task 107, `build/notes/glow-steady/`; `shaders::GLOW_DOWN_FRAG`'s
  `GLOW_FIRST`). This replaces the entry above's first pick, a 4 × 4 block a texel averaged
  from four bilinear taps with the threshold and knee applied to the average: a strip of sun a
  few pixels tall (the sill, the window's reveals) changed its blocks' averages as it crossed
  their rows, and the threshold amplified it, so the glow pulsed when the eye moved up or
  down or toward the window and stayed steady moving sideways. Now each of sixteen bilinear
  taps (two pixels' weights 1 3 5 7 7 5 3 1 a row) takes its own light over the threshold,
  and the texels overlap, so a strip fades from one row to the next. At 3840 × 2160, about
  3.5 m from the middle window, ten 2 mm steps up: the glow's halo round the strips varied
  about its trend by 6.9, 7.7, 2.4 and 5.0% (the left and right leaves' reveals, the two sill
  patches), now 3.5, 3.4, 2.0 and 1.8%; ten 5 mm steps toward, 2.6-4.6% now 2.1-2.5%;
  sideways under 0.5% both. The strips' own light over the threshold varies 1.8-2.9% over the
  same steps, so what is left is the strips' edges, not the glow. The levels below (Bjorge's
  dual filter) are unchanged: they didn't show the pulse. The look at rest is the same: the
  sun's disc and its glow within 3 levels, the views' mean within 0.04 of a level; only the
  thin strips' edges take a little more of the tight glow (up to 45 levels in a few pixels,
  2,895 over 8 of the room view's 8.3 million), unseen at 100%; the threshold and strength
  stay. Rejected: thresholding the taps alone (half the gain: 6.5, 6.1, 2.0, 1.7%), a tent of
  Jimenez 2014's reach (12 × 12 pixels, 36 taps; no steadier: 3.1, 2.6, 2.5, 2.6%), Jimenez's
  13 taps themselves (made for a halving; at a quarter they leave gaps between their 2 × 2
  taps, or need a half-size level first), and Karis's luma weighting (no single pixel
  flickers here). Cost on an M1 Pro at 5120 × 2880, menu view, Metal System Trace, two
  rounds: the first pick's encoder 0.17 ms of fragment time, now 0.25-0.26 (about +0.08 ms);
  the four views' frames at 3840 × 2160 and 5120 × 2880 the same to the counter's whole
  millisecond (10, 14, 13, 12 and 18, 23, 21-22, 21 ms).
- The sun in the view out has a look of its own, picked by the user from builder 32's
  presets (2026-11-22: open; `render3d::SunLook`, the light tuner's `--sun-look`): the
  disc's radius, limb darkening, edge and brightness, the haze's halo as a tight core and a
  wider glow. Until the pick, the made look: the disc 0.27° at 30 times the sky. With a
  brighter disc the glow above is what bleeds it over the leaves, the bars and the frame.
  Today's tree is seen against the sky round the sun from its shadow's own map, looked up
  along the view (`OUTSIDE_FRAG`'s `tree_seen`, off in the made look), so the leaves over
  the sun are the ones whose shadows dapple the board, moved by the same wind; seen in the
  whole window it costs the menu view's main pass 0.35-0.45 ms.
- The sun keeps the made look with builder 32's HDR glow (2026-11-22, task 107; replaces
  the open pick above): the glow alone shows where the sun is. Builder 32's presets (real,
  tight, concept, soft) are dropped, as are the sun research's looks
  (`build/notes/window-view/refs/research-sun.html`, `build/notes/builder-34/`) a, c and d.
  Look b, the eye's veil round the sun in the tonemap (`HDR_TONE_FRAG`, scaled by the sun's
  open share), stays as a switch, off by default (the light tuner's `--sun-look veil`): it
  looked overdone against open sky but may suit a sun behind thick leaves, to be tried
  again with the new maple. Rejected: hairline needles out of the sun (look d), and a
  narrow forward lobe in the lace toward the sun (the lace near the sun already glows in
  the HDR glow without it).
- The eye's veil is on by default at a third of look b's strength (2026-11-22, task 107;
  replaces "off by default" above): `--sun-eye 1,1.5,20,1`, the user's pick in the app.
  Look b's full veil (3) stays the `--sun-look veil` switch, overdone but for corner cases.
- The windows' sills are a Vasalemma-type limestone, drawn with a pipeline of their own
  (2026-11-22, task 107; `build/notes/paint-research/`'s sill section,
  `room_shell`'s `limestone.goose` and `shell_mesh::sill_slab`, `shaders::ROOM_SILL`,
  `render3d::GROUP_SILL`). Of the research's three stones (the materials pass's clouds and
  round specks, a Saaremaa-type dolomite, a Vasalemma-type crinoidal limestone) the
  Vasalemma one, for its speckle, which the concept's sill shows; with the wear a sill
  gets: a patchy band polished by hands, an eased arris with a few chips, a darker nose
  toward its foot, a dust line before the glass. Nothing else of the research's
  (laminae, stylolites, fossils, rust) is in it.
  - Its own material (`surfaces::MAT_STONE`) and pipeline, the walls' shader without the
    stone's code: the shaders where they belong, no one shader for everything. This ends
    the stone's place in the walls' group, which the painted wood's split above kept.
    Drawn before the paint, as in the walls' draw, so faces that tie in depth resolve as
    before.
  - The speckle is a tile made in code when the shell first shows (1024 texels over
    256 mm, 67 ms, 5.6 MB with its mips), its albedo over the stone's mean: the
    stone's colour stays the old one's (`Look.stone`, `#b6b2a8`), so the baked light's
    albedo for the sills (`room_light::STONE_ALBEDO`) still holds and the room's bounce
    doesn't change. The research's Vasalemma base was a little paler, `#bdb9b0`.
  - The arris is eased in the shader, not the mesh (4 mm, the normal turned toward the
    arris by the distance the mesh carries in its uv, spread over the pixel when it is
    under one): the mesh keeps its triangles, and it filters where the paint's
    millimetre fillets in the mesh dash. Chips, about one in 30 cm, 0.8 to 2.5 mm.
  - The nose 6% darker at its foot in sRGB (13% of its linear albedo; at 6% linear it
    moved 4 levels, nothing to see); the band from 25 to 70 mm back, its roughness 0.55
    to about 0.33; the dust's line fading over 2 cm (12 mm showed only as a hairline
    beside the frame's contact shade).
  - Measured headless at 3024 × 1890 on an M1 Pro, GPU ms by Metal's encoder labels, two
    rounds alike: the room view's main pass at native scale 11.11 before, 10.92-10.93
    with the split alone, 10.94-10.95 with the limestone; a sill close up 5.93-5.94,
    5.76 and 5.78-5.79; at the 4.1 MP budget the room 8.41 and 8.28, the sill 4.58 and
    4.47; the fps counter 13.1 and 12.9-13.0 ms a frame (room, native). The split saved
    0.18 (the walls' shader without the stone's code), the limestone costs 0.02-0.03 over
    it. The mesh the same 37,906 triangles.
  - The light tuner keeps the old stone one key away (I, `--sill old`) and switches each
    part alone (`--sill-off speckle,band,arris,nose,dust`), in a shader of its own
    (`SILL_STEPS`) in the room and the floor's mirror, used only while a switch is off.
    The old stone matches before within a level but for a few dots along the nose's sharp
    arris (up to 21 levels at 7 pixels of 1.6 million, derivatives at the edge compiled in
    another shader); the game's shot unchanged (both renderers).
- The library's baked light bounces three times (2026-11-21, task 107;
  `room_light::first_light`, `bounce_once`, `gather_half`): the room's surfaces as 1,208
  cells, about 0.5 m a side on the floor, the ceiling and the four walls (a door's leaf, a
  bookcase's front, the paper, the wainscot and the cornice each by its share of the cell,
  the windows' openings left out), 0.2 m in the niches (sills, reveals, heads), the
  table's top one more, and the lace before each niche in four bands a panel as a source
  only. Every source goes in: the sun's rays deposit into the cells they land on, the sky
  through the niches lights every cell it reaches (the floor, the sills, the reveals), the
  lace throws on what it stops. Each bounce gathers cell to cell (each a small lambertian
  light, the distance kept to about the cells' size, no cell taking more than the whole
  room's light), the thrown light taken toward grey as the sun's patches are. The probes
  keep the sun's patches exactly as before and gather the rest on a grid of half their
  density (15 × 13 × 7), spread trilinearly over all 10,140. Cells finer than half a
  metre were rejected: the probes read the light at 0.3 m and half a step out, so finer
  cells change nothing they show and cost the square. Replaces the single bounce of the
  sun's patches with the sky's light ending where it landed. The bake takes about 87 ms
  on an M-series Mac (47 before), into fixed buffers (about 0.2 MB), still never per
  frame. Against the ChatGPT repaints of our room (`02-style-01`, `03-autumn-02`, sRGB
  luma): the hall wall's wainscot in shade 8 to 10% (theirs 10), 7 to 9% (8); the paper
  in shade 11 to 17% (18), 15 to 21% (18); the ceiling 49 to 53% (49), 49 to 53% (40);
  the window wall's wainscot 6 to 7% (15), 4 to 5% (13). The exposure stays: lifting it
  for the window wall would take the ceiling and the paper past the references; that wall
  is dark because the floor's sun patches it would see are a tenth of theirs.
- The curtains' lace in the baked light and its sun shadow (2026-11-21, task 107;
  `room_light::lace_lets`, `LIGHT_FN`'s `lace_shadow`): the lace lets 0.72 through where
  a panel hangs at its 2× fullness (0.55 m wide, at the rod) and that to the power of how
  many times narrower it is gathered, about a third at the tie and 0.6 at the hem, for the
  sun's rays, the sky and the bounces alike; of what it stops, 0.4 it throws on into the
  room as a soft source (its thread near white, half of it scattered forward). Its sun
  shadow follows the same rule, its pattern half washed out (the lace scatters forward
  much of what it doesn't let straight through) and blurred by 3 cm a metre past the
  sun's disc, so it reads faint, soft and dappled beside the bars' crisp ones: on the
  floor it now stops 13% on average where it falls, at most half under the gathered
  folds. Replaces the flat 0.72 everywhere and a shadow as sharp as the bars', its
  densest parts stopping two thirds at the sun's own softness.
- The games table takes the room's baked light in the room (2026-11-21, task 107;
  `render3d::probes_on_table`, `TABLE_FRAG`'s `room_light_at`): the probes sampled on the
  CPU after each bake at four heights on the table's axis (0.15 m, then 0.3 m apart up to
  just over the top), each colour's constant and direction turned into the world's, ride
  in the table's block; `TABLE_FRAG` mixes them by height, with the harmonics and the even
  bounce the room keeps, at the room's exposure under the top and the board's over it (the
  room's lifted the top's shade grey and drowned the sun's dapple on it). The polish
  reflects that light by the room's mean albedo, 0.2, as `ROOM_FRAG`'s rough reflections
  do. The base in shade no longer reads near black; the top in `library-menu-01`'s camera
  13% luma (9 before, the repaint 34). It is a variant of the table's shader by a define
  (`shaders::TABLE_ROOM`, its own pipeline in both renderers, made with the room's): the
  room's branch in the one shader moved a pixel of the game's shot by one level, and a
  Mali compiles every branch; the game's table shader is as it was, its shot unchanged. Rejected: the probes' texture in the table's pipeline
  (a binding more in both renderers' roots for a table 0.95 m across, which four samples
  cover). The shade's floor of the key (10% in autumn) stays on the room's surfaces and
  the table beside the baked light (`render3d::shade_fill`, the tuner's `--shade-fill`):
  without it the hall wall's wainscot in shade fell from 11 to 6% at style-01's camera
  (the repaint's 10), the paper from 18 to 13% (18), the floor from 18 to 13% (27); the
  probes don't carry that much yet.
- The library takes screen-space ambient occlusion in the standard and high tiers
  (2026-11-21, task 107; `render3d::ssao_pass`, `shaders::PRE_FRAG`, `SSAO_FRAG`,
  `SSAO_BLUR_FRAG`, `SSAO_FN`, `rooms::Room.ssao`), for what the box's corners and the
  probes can't know: between the books and under the shelves, the table's base and the
  floor round it, the curtains' folds, the shutters, the window's frames and the sill's
  nose, and later the props. Replaces "no SSAO" (the light's round 1 and the corners'
  entries above), whose reasons were the planes' light, which the probes and
  `corner_shade` keep. Before the board's pass, the room, the table, the board and the
  pieces are drawn at half size into where each pixel is from the eye (RGBA16F, world
  units) and its normal (RGBA8), with a 16-bit depth for the test alone; each pixel's
  occlusion after McGuire's Alchemy obscurance, eight taps on a spiral out to the reach
  (0.35 m), each turned its own way across a 4 × 4 block, then a 4 × 4 blur weighted by
  the distance from the eye, which takes all sixteen turns, so a still frame has no
  noise; the room's and the table's shaders read it back by the distance-weighted four
  texels round the pixel and darken their indirect light only (the probes, the
  harmonics, the shade's floor, the reflections' occlusion), never the sun. It meets the
  analytic shade as `min(known × corners, SSAO)` times the floor's own narrow lines (its
  joints, the plinth's lip), where known is the mesh's and the analytic terms (the
  table's shade on the floor, the cases' shelves, the board's foot on the table): a plane
  the box already darkens isn't darkened twice, and SSAO adds only where it finds more.
  The lace hides 0.4 of what it covers in it, and glass nothing. Strength 1, reach
  0.35 m, bias 0.05 (the cosine over a plane that hides nothing, over the half floats'
  steps: 4 mm at 8 m), gain 3, in autumn only, as the corners are. It costs about
  0.5 ms a frame at 1600 × 1000 on an M-series Mac (1 ms when the GPU is waited for) and
  8.8 MB of targets at that size. Phones keep it off (`render3d::ssao_allowed`, the app's
  `!phone`). Rejected: GTAO (slices in view space, a view matrix the block lacks, for the
  same look after the blur at this tap count); the pass's own depth (multisampled, not
  sampled, and written by the pass that needs the occlusion); a better depth (the
  occlusion reads the half floats, not the depth buffer); normals rebuilt from the
  positions (the rounded spines and the lace's folds lose them at half size); temporal
  accumulation (the app draws only when something changes, so a still frame would never
  settle); full size (four times the cost for detail the blur takes); the board itself
  taking it (its shader is the game's, whose shot stays as it was).
- The screen's occlusion stays off the doors' panels' and architraves' profiles (2026-11-23):
  the painted wood (`ROOM_PAINT`) fades it out within 2 cm of a recess (the paint's dirt
  distance, so all of a panel's ring and the leaf's edge at its frame) and back by 4.5 cm.
  The profiles step by a few mm, under the half-size map's texel, so its lines crept along
  the insets in dashes as the eye moved; the rings' own occlusion and the dirt shade them.
  The windows' paint keeps it (their casements' inner corners), and so do the wainscot's
  oak panels (their bands came out smooth, no dashes), the sills, the niches and the cap's
  corner. Rejected: a full-size map for those profiles (four times the pass for a few cm).
- The screen's occlusion stays off the shutters' faces toward the room (2026-11-24, the
  user; extends the doors' entry above, which kept it on all of the windows' paint). The
  front leaf's panelled face and the front edges take a half more in the paint's fraction
  (`joinery::paint_mat`'s `screen_ao`, `Piece.screen_ao`), and `ROOM_PAINT`'s fade line
  multiplies by one less that flag, so there is no new branch. Seen against the bright
  window, the occlusion crawled over those faces as the eye moved. The rings' own occlusion
  and the dirt shade the panels. The back leaf's back and head (toward the reveal), the
  lining and the reveal keep it, so the gap behind stays shaded. Rejected: marking the
  shutters as a door's paint (its look, and only 2 to 4.5 cm off by the recesses); a flag in
  the vertex's occlusion (every room shader clamps it); temporal accumulation for now
  (task 107: a still frame drawn only on change would never settle).
- The library's waxed floor reflects the room by a planar mirror in the standard and high
  tiers (2026-11-21, task 107; `render3d::planar_pass`, `shaders::MIRROR_PASS`,
  `PLANAR_FLOOR`, `PLANAR_RESOLVE_FRAG`, `rooms::Room.planar`). Replaces, for the floor,
  the analytic room-box reflection above, which stays for phones
  (`render3d::planar_allowed`, the app's `!phone`) and for the curtains' brass: the box had
  no curtains, table, bookcases or backlit lace to reflect, and its doors' hard edges read
  overdone. Before the board's pass, the view out, the table and the room are drawn
  mirrored across the floor at half size: the view times the mirror, the eye under the
  floor, the clip's z replaced by the height over a plane 1.5 mm above the floor (an
  oblique near plane), so nothing under it draws and depth grows along each ray; the
  table's winding turned. The room's shader there leaves out its sharp reflections and the
  screen's occlusion and keeps its corners, which shape the contact line (0.2 ms). The
  board and its pieces are left out: from under the floor the table's top hides them. The
  pass draws what the screen would show; a resolve takes it back through the room's
  tonemap (its shoulder, whose mix toward white the peak gives back, and its toe) and
  exposure, so every shader draws there unchanged, and puts each texel's distance from the
  floor along the reflection, from the depth, in its alpha; where nothing of the room drew
  (past the floor's far edge) it takes the wall's foot below, or the floor's edge pulled in
  the sky. The floor reads it at the point its own board's tilted normal reflects to,
  through the wax's film (half the oak's 0.42 roughness): blurred as wide as the film's lobe
  is at that distance (six mips), drawn out down the screen by 1 / n·v through a 16×
  anisotropic sampler, as a grazing look streaks a waxed floor's reflections; each board
  ±12% in strength and its film ±5%; Fresnel by the film; 0.85 of it, the doors a little
  weaker than the box drew them; no occlusion of its own on top. Half size (a third since
  2026-11-23, below), not quarter:
  the contact lines stay sharp, and quarter saved 0.1 ms. About 0.7 ms a frame at
  1600 × 1000 on an M-series Mac and 8.3 MB of targets at that size; the room without it
  is the same shader as before, the planar floor a variant of its own. Rejected:
  screen-space reflections (they reflect only what the frame holds, and the windows and the
  curtains' backlit sides are what the floor shows most and are often off the frame, under
  the camera or above its top; a march a pixel, noisy at grazing angles, and with drawing
  on change no frames to accumulate over); the oak's own roughness for the blur (it
  smeared the doors away, and its Fresnel left the floor dull against the references);
  mips alone (they blur across as much as down, losing the streaks); a uniform switch in
  the room's one shader (its unused code cost 0.9 ms with the mirror off); the board and
  pieces in the mirror (never seen).
- The games table's sun shadow in the library takes only the sun (2026-11-21, task 107;
  `ROOM_FRAG`'s and `TABLE_FRAG`'s `vis` and `pattern`): inside a sun patch any shadow
  only removes the sun, and the light thrown back there is the same either side of its
  edge. The table's map and the bookcases' shade now keep the shade's floor of the key
  (`room.y`) as the window's bars do, where before they kept out all of it; and in the
  room the floor under the table loses its broad darkening (0.55 at the column to nothing
  1.4 radii out), leaving the probes, the screen's occlusion and `base_hides`' contact at
  the drum and toes. On a grey floor at style-01's camera the table's shadow beside a bar's
  in the same patch measured 130 against 144 (sRGB, 10% darker) before and 140 against 144
  after, the rest the floor's own gradient there. Replaces "the table's top is solid: its
  shadow keeps all the key out" for the room; the game keeps its light exactly.
- The library floor's mirror is steadied for a moving eye (2026-11-21, task 107;
  `PLANAR_RESOLVE_FRAG`, `planar_seen`): its half-size picture has no antialiasing, so a
  nearly level edge (a threshold, a door's foot, a moulding) showed in steps that crawled
  along the edge as the eye moved. The resolve takes a 3 × 3 tent over what the pass drew,
  the floor reads at least two of the map's texels across and four down the screen (the
  way the streaks run), the reflection's distance comes from the map's first mip, so the
  point found doesn't jump where the distances do, and the wax film's normal takes each
  board's tilt and cup and only a quarter of the grain's relief. Rejected: multisampling
  the mirror pass (its depth is read back, which a multisampled target can't give
  without a resolve of its own); drawing it at full size (four times the pass).
- The library floor's mirror reads its blur from the widths alone and keeps its map clean
  (2026-11-21, task 107; `PLANAR_RESOLVE_FRAG`'s `kept_light`, `planar_seen`): five taps
  down the screen of one mip, the mip chosen from the lobe's width across (at least three
  of the map's texels) and down (at least six), so the blur grows smoothly with the
  distance; the reflection's distance from the second mip. The resolve makes a NaN, an
  infinity or a negative channel black before the mips and holds a texel's luminance to
  16, keeping its hue; above the floor's far edge it takes the nearest drawn texel below
  (in doubling steps past the first eight), and the floor falls back to the room's box
  where a read still goes wrong. A few bad texels had made the mips' wide blurs into large
  black blotches on the floor. Replaces the same day's anisotropic read (`textureGrad`
  through a 16× sampler, at least two texels across and four down), whose taps and mip
  the filter picked from the gradient, and the empty texels left black. The view out
  stays 6 times its look in the mirror ("Sky in mirror"): it is what greys the floor by
  the windows (at style-01's camera sRGB 76, 48, 31 at 1×, 83, 58, 45 at 3×, 93, 70, 60 at
  6×, 68, 40, 22 with the mirror off), the user's choice.
- The library floor's mirror no longer boils as the eye strafes or turns (2026-11-21, task
  107; `shaders::PLANAR_MIP_FRAG`, `render3d::planar_size_of`, `planar_least_wide`): its
  mips are made by passes of their own, each texel a 4 × 4 tent [1 3 3 1] of the level above
  in four bilinear reads, and the map is at least 1600 texels across (at most the screen's
  width), half the screen's height. The floor's blur reads a coarse mip, whose 2 × 2 box
  texels were tied to the screen: a window's bar slid over them fell into one texel or
  across two, and the windows' reflections pulsed several times a second as the eye moved
  (in a strafe at 1600 × 1000 the error against a dense reference changed 0.11-0.21% of the
  windows' light a frame, 0.02% after, as the reference itself). Half the width of a
  1600-pixel screen was the rest: the bars, a few texels wide and drawn without
  antialiasing, stepped a whole texel. The pulsing was there from the first mirror and
  became plain with its light kept before the tonemap and the view out at 6× (5a52e485).
  The cost is not yet measured: every timing so far was taken with other renders sharing
  the GPU (about 0.3 ms for the wider map at 1600 × 1000 there). On a 3200-pixel (Retina)
  screen the map stays half size, which was already steady once the mips were tents.
  Turns measured too (a near view 2.2 m from the windows and one from the bookshelves, 0.4°
  and 1° a frame, at 1600 × 1000 and 3200 × 2000): the reflection's frame-to-frame change
  is the dense reference's own, and the error against it changes 1.20 levels a frame on a
  floor pixel at 3200 × 2000 (0.96 with the map at full size). Rejected for now: the whole
  mirror at full size (a quarter less of that error, its cost not yet measured; kept as the
  tuner's `--planar-size 1` for the planned high mode); more taps of a finer mip in the floor (the
  room's shader is at its register limit; 20 taps two mips finer halved the pulsing only);
  a temporal accumulation of the map while the eye moves (the last frame's map reprojected
  through the depth, held within the neighbours' range, 0.8 of it kept): built and
  measured, it changed neither the strafe's nor the turns' error, clamped or not, for a
  second map (8.5 MB at 1600 × 1000); lowering the view out's 6× (it is the user's look,
  and the error was there at 1× too, only fainter); the wax's worn patches (no change
  without them). The table's dark disc in the floor near it is the table hiding the
  windows' reflection, as on a real waxed floor; lighting its underside by the floor's
  bounce changed the floor by at most 1/255.
- The library floor's mirror is drawn at a third of the screen, not half (2026-11-23,
  task 107; `render3d::planar_scale`, the tuner's `--planar-size`): it replaces the half
  size of the entries above, and the least width of 1600 texels stays. It saves 0.4-0.6 ms
  a frame at 3840 × 2160 and 1.4 at 5120 × 2880 on an M-series Mac. The windows' streaks
  in the floor are a little blurrier (the room view's largest change 35 levels) and shimmer
  a little more as the eye moves; the user accepts that for the time. The half size stays
  as `--planar-size 2`, full as `1`.
- Skip the library floor's mirror when the floor is outside the camera frustum
  (2026-11-23, task 107, `render3d::floor_in_frustum`). This limits the earlier
  per-frame mirror pass to views that can show the floor. Both renderers reject the
  floor only when all four corners lie outside the same clip plane, with a margin
  for rounding. This keeps grazing views and views with corners behind the eye safe.
  The corners are turned by the room's frame, as `ROOM_VERT` turns the floor (2026-11-23):
  unturned, the test missed the floor in about one view in eight, walking toward the
  stove-end door among them, and the floor popped to its sharp box reflection.
  A returning floor gets a fresh mirror before the room draws. The tuner's
  full-screen mirror preview still renders the map because it displays it directly.
- The SSAO stays as it is: the half-size position and normal targets and the four-texel
  read-back (2026-11-23, task 110; branch codex-ssao, 423b66a1, dropped; page
  `build/notes/ssao-rework/`, local). Depth alone with an R8 mask for the lace was 0.3-1.3 ms
  slower and changed the door, the handle and the sills; one bilinear read-back saved
  0.2-0.4 ms at 4K but changed the sills by up to 146 levels; neither was steadier. At the
  4K corner the SSAO costs about 2.3 ms: prepass 0.2, occlusion 0.8, blur 0.24, the room's
  read-back 1.0. GTAO was not tried then (see the next entry).
- The light tuner opens with the room's surfaces and GTAO on (2026-11-23, the user): every
  measurement and the user's runs passed `--room-surfaces on`, a switch left from when the
  oak bake was new, and GTAO is wanted on high-end machines, as the tuner's are; `off` keeps
  either out (`--gtao off` for the standard tier's SSAO). Replaces both flags' off default.
- The SSAO's targets and passes stay as they are, and GTAO is a light-tuner trial, `--gtao
  on`, off by default, for the user to judge (2026-11-23, task 110; branch ssao-gtao; page
  `build/notes/ssao-gtao/`, local). The occlusion pass is bound by how many texels it fetches
  and the maths on them, not by their bytes, so two trials for the same look were slower:
  the places kept as one distance a pixel (R16F, then R32F holding the places' half-float
  rounding) and rebuilt along each pixel's ray was 0.23-0.32 ms slower at 4K and 0.46-0.67
  at 5K (the 4K corner's trace: prepass 0.22 to 0.26 ms, occlusion 0.81 to 0.95), and moved
  the sun's contact shadows along the doors' panels (up to 88 levels, 23,524 pixels over 8
  in the door's view); octahedral RG8 normals were left untried, as they only save bytes.
  The places split into sixteen blocks, so each block's spiral reads neighbouring texels
  (deinterleaved), was byte-identical, but its own pass (0.26 ms) and a slower blur (0.25 to
  0.38) cost more than the occlusion saved (0.81 to 0.68). GTAO (`shaders::GTAO_FRAG`,
  Jimenez et al. 2016 after XeGTAO): three slices of three taps a side over the same prepass,
  turned across the 4 × 4 block, the same distance-weighted blur as its denoise, the
  visibility to the power 1.5 (`--gtao-power`); the slices' directions from the screen's
  steps in the world (`render3d::screen_steps`), so no view matrix (the 2026-11-21 entry's
  reason). It costs 0.81 to 1.37 ms in the 4K corner's occlusion pass, 0.1-0.56 ms a frame
  at 4K and 1.0-1.4 at 5K. Behind the door's handle its grain (what a 9-pixel box blur
  takes out of the occlusion alone) falls from 0.23 to 0.16 levels and the pixels that
  change by more than 8 over a 1 cm eye move from 646 to 70; on the sill from 0.56 to 0.39
  and 2,174 to 1,370, but the sill is lighter (its occlusion's mean 190 to 205 of 255: its
  back corner shades less). The four views change by up to 101 levels at 4K.
- The high tier's occlusion is GTAO, the standard tier's SSAO (2026-11-23, task 110, the
  user: GTAO looks better): `render3d::ssao_gtao` follows the desktop (`!mobile`) beside
  `ssao_allowed` in `app::follow_screen`, in both renderers; a tablet keeps SSAO for its
  cost, a phone has neither. Replaces GTAO as a tuner trial only (the entry above).
- Keep the full mirror target when the floor can show (2026-11-23, task 107).
  Rejected scissoring the mirror draw, resolve and mips to the projected floor bounds
  plus 64 or 192 texels. The experiment fell back to the full target at 70% coverage
  and clamped samples to drawn texels. The tilted plank normal and sampled reflection
  distance move the lookup through reprojection, and the blur widens at shallow
  projected depth. Edge clamping changes reflections when those taps reach past the
  scissor. The 64-texel trial saved 1.06 ms in the 3840 × 2160 thin-strip view with an
  identical capture, but changed the corner by up to 218 levels. Padding by 192
  texels still changed 90,659 menu pixels by more than eight levels and saved
  0.24 ms in the thin-strip view, below the 0.3 ms threshold. Both trials were
  reverted. The timing and captures are in task 107's results page.
  Retried the same day with the floor's corners turned with the room (6aa05f8d), which the
  first trial lacked: it failed again, so the scissor is dropped (task 110).
- Skip the floor's mirror too when the games table's top fills the screen (2026-11-23, task
  110, `render3d::table_hides_screen`): the board's views from over the table show no
  floor, yet the frustum test passed them, as the floor lies under the top. The test is
  conservative: a 24-sided polygon inscribed in the top at 0.97 of its radius, every
  vertex in front of the eye within the depth range, the eye over the top, and the screen's
  four corners inside the polygon; anything less draws the mirror as before. Measured
  headless (Metal System Trace, the mirror's seven passes): the board view 1.55 ms to none
  at 3840 × 2160, 1.95 to none at 5120 × 2880; its frame 28.7 to 27.5 ms at 4K (two
  rounds), 49.6 to 47.7 by the trace at 5K. The four views draw the mirror as before (the
  floor shows in each) and their shots match within a level, as two runs of one build do;
  the board view's is byte-identical. Both renderers (`draw` is theirs).
- Skip the exterior backdrop when the tabletop fills the screen (2026-11-23, task 110).
  Both renderers share the mirror's coverage test. This tightens the test above to keep its
  polygon inside the top's flat surface for every rim profile, including thick tuner
  edges. Every sample has opaque geometry over the exterior. The exterior's pipeline has
  no depth test and runs before the table. The board shot is byte-identical at both sizes.
  Two alternating rounds saved about 0.19 ms at 3840 × 2160 and 5120 × 2880.
- Share the tabletop's window transmission between diffuse light and the polish
  (2026-11-23, task 110, `TABLE_FRAG`). The room's table used to evaluate the same ray
  twice. Both terms now read one result and keep their existing lighting formulas.
  With the exterior already skipped, board view frame time fell from 27.16 to 22.19 ms at
  3840 × 2160 and from 45.80 to 37.15 ms at 5120 × 2880. Both shots were byte-identical.
- Bound the captured pieces' tabletop shadows (2026-11-23, task 110, `TABLE_FRAG`).
  Compute the captured pieces' bounds with their height range when placing them. Sweeping
  the bounds along the light and padding for both shadow and sky occlusion lets the
  tabletop return full light outside them. The existing per-piece calculation runs inside
  the bounds. Board frame time fell from 22.19 to 19.64 ms at 3840 × 2160 and from 37.15 to
  32.69 ms at 5120 × 2880. Both shots were byte-identical.
- Reject tabletop reflection rays that cannot reach the board (2026-11-23, task 110,
  `board_seen`). A ray can close at most its horizontal travel toward the board's outline.
  Its upward travel limits how far the board's top can still fall within the blur. If
  even those limits cannot meet, the old trace would return zero. Board frame time fell
  from 19.64 to 19.20 ms at 3840 × 2160 and from 32.69 to 31.89 ms at 5120 × 2880.
  Both shots were byte-identical.
- Keep the floor mirror's standard edge fill; the first-row preview was removed
  (2026-11-23, task 110; tried in 3c98fc6d, the user: its extra pass, target and pipeline
  bought no visible change). The standard resolve's
  downward search can land on several parts of the room and repeat them in stacked
  strips above the far floor edge. The preview records the first covered depth row
  of each column in a one-row R32F target and extends that row into the empty area
  above it. The standard search still fills holes below the first covered row.
  The map loses the stacked repeats. The floor's blurred reflection changes by up
  to five RGB levels at 4K and eight at 5K in the corner view. Alternating timing
  rounds changed direction at both sizes. The timing and capture
  counts are in [task 110](../../tasks/110-manor-costs.md#floor-mirror-edge-fill-preview).
- A cheap mirror world as a trial behind the light tuner's `--mirror-cheap on`, off by
  default (2026-11-23, task 110; `MIRROR_CHEAP`, `CHEAP_TABLE`, `render3d::mirror_cheap`).
  It replaces nothing yet: the user decides on the default. In the floor's mirror the room's
  shell from the walls on (the trims, the shelves, the books, the doors and the window
  frames; not the cord) is one indexed draw (`cheap_from`, `cheap_count`), and the table
  one, through one cheap shader each. Each surface takes its mean colour (its map's last
  mip, or its look's colours mixed by their mask's mean; the brass one tint), lit by the
  baked light and the corners' shade, and by the sun through each window's outline at its
  casements' and lace's mean share and one blurred tap of the tree (`cheap_open`): no
  highlights, no reflections, no small shapes. The casement means (0.84 the lower sash,
  0.6 the upper, after the transom and the meeting stiles cut geometrically) were set by
  matching the full shader's lit patches; a single mean for both sashes lit them about 1.3
  times too bright. Measured headless (Metal System Trace, the mirror's seven passes): the
  mirror 0.99 to 0.57 ms straight down, 1.22 to 0.79 in the corner, 1.15 to 0.78 in the
  room and 0.74 to 0.66 at the menu at 3840 × 2160, and 1.34 to 0.74, 1.50 to 1.05, 1.41
  to 1.04, 1.02 to 0.86 at 5120 × 2880; the frame 0.2-0.6 ms less (two rounds). The look
  changes only in the reflection: the menu and straight-down shots within 2 levels, the
  corner, the grazing view and the room's up to about 50 levels on 1.5-2.6% of the pixels,
  where reflected window light and highlights on the frames and books go flat. gfx only:
  ngfx keeps the full mirror until the default is chosen. Tried and set aside: the window
  glass and the lace drawn cheaply too (no saving: the glass is a few large quads), and a
  sheen share on the paint and the paper (the grazing view nearer, the corner further).
- The library floor's mirror keeps the light before the tonemap (2026-11-21, task 107;
  `TONE_FN`'s `mirror_light`, `OUTSIDE_FRAG`, `rooms::Room.planar.w`): the room, the table
  and the view out write their exposed linear light into the mirror pass's RGBA16F
  target, held to 16 (the sun's disc), and the resolve takes back only the exposure. It
  replaces taking the tonemapped picture back through the inverse tonemap, whose inverse
  grows without bound toward white (held at 0.9995) and which put the table back through
  the room's curve instead of the board's. In the mirror the view out is `planar.w` (6) times its look: the
  look's exposure is set through the tonemap's shoulder, where the sky reads white
  whatever it is, and a clear sky by a low sun is some 13 times or more a sunlit dark oak
  floor, the look's about 3; the backlit lace keeps the light the room gives it, well
  under the sky. Where the wax is worn thin (the paths, the scratches, slow patches waxed
  less, the grain's open pores) the film's mirror turns into the oak's own rough sheen
  (the film's roughness toward the oak's, the mirror 30% weaker at most), so the windows'
  bright sheen shows the floor's surface; strong wear stays for the materials pass.
- The library's door thresholds are oak boards 2 cm proud of the floor with a rounded nose
  3 cm into the room, the grain along them, swept as the mouldings are, paler and smoother
  than the stained panelling (2026-11-21, task 107; `shell_mesh::THRESHOLD_OWN`). Replaces
  a square box in the panelling's oak, which read as an unfinished dark bar. Their middle's
  wear is the materials pass's.
- The library's paint is eggshell and its wallpaper has a slight sheen (2026-11-21, task
  107; `surfaces::LOOK`): the doors', windows' and shutters' paint 0.38 rough (0.45
  before), the paper's ground 0.66 (0.85) and its print 0.52 (0.6), so the sun's GGX
  highlight through the window shows on them as a soft sheen. At style-01's camera the
  sun's highlight is still small: about 2% of the door's sunlit diffuse and a fifth of
  the paper's, as the sun skims those walls away from the mirror direction; the
  references' sun patches read whiter mostly by their whiter sun.
- The games table in the room keeps the board's tonemap toe, off the least channel, as in
  the game (2026-11-21, task 107; `TABLE_FRAG`'s `tonemap`): the game's own table look is
  the anchor (the top in shade sRGB 67, 33, 9 at table-01's camera, the base 40, 16, 2).
  Replaces the room's toe on the luminance for the table in the room, the same day, which
  took the base from 52, 24, 6 to 29, 16, 10 at style-01's camera but also a third of the
  top's light and most of its colour. The base's orange cast in the shade is for its own
  light to fix, not the tonemap.
- The curtains' lace stops about 28% of the sun where its beam crosses a flat panel
  (2026-11-21, task 107; `LIGHT_FN`'s `lace_shadow`, `LACE_NET_STOPS`,
  `LACE_PATTERN_SHOWN`): the net ground a fifth, the motifs what the thread keeps
  (`Room.opening.w`), the pattern at three quarters of its contrast, the folds and the
  gathering toward the tie darker as before. Replaces about 11% at the same place (the
  pattern half washed out and the ground letting all through), which hardly showed; a
  real machine lace's net stops 20 to 30%, its motifs 50 to 70%. Still much lighter and
  softer than the bars' shadows.
- The library's panels shade as their profiles are, with a thin dip at the groove
  (2026-11-21, task 107; `surfaces::panel_ring`, `panel_ao_scale`, `panel_ao_width`,
  `panel_crease`, `THIN_STEP`): the rings' crease at cos 32° (0.85), so the wainscot's
  7.8° bevel, which met its 44.5° fillet just inside the old 37°, is a flat facet and no
  longer shades as a ramp running to black on the side away from the sun; the rings'
  baked occlusion at 0.6 of what it was and its dip held to the groove's first 4 mm (a
  ring point put in up the bevel), not across the whole bevel. A step narrower than 5 mm
  with a crease each side (the doors' 2 mm fillet into the field, the wainscot's riser)
  shades from the facet before it to the one after: its own sharp normal, a fraction of a
  pixel wide, rasterized as the faint dashed line round the doors' fields. Replaces the
  37° crease, the full-strength occlusion ramp and the fillet's own normal. Every facet
  flat (crease over 1) banded the ovolo; a narrower bevel rose steeper and fell under the
  crease again: both rejected (build/notes/panels-shade/).
- The sun casts contact shadows in the library in the standard and high tiers (2026-11-21,
  task 107; `ROOM_FRAG`'s `contact_lit`, `render3d::contact_look`): 12 steps along 3 world
  units (10 cm) toward the sun over the SSAO's half-size map of positions (`pre_place`),
  counted by a uniform, a surface there taken 1.5 units thick, 0.8 of the sun stopped: the
  architraves' shadow on the recessed leaves, the caps' and mouldings' on the wainscot,
  which the window's pattern can't cast. Only where the SSAO's map is drawn; off on a
  phone. Its edge steps at the map's texels close up (a depth-aware upsample would fix
  it). Replaces no small shadows at all.
- The floor takes no contact shadow (2026-11-22, task 107, `build/notes/floor-perf/`): the
  shots of the room's, the table-window's and a straight-down view were byte-identical
  without it, and it cost 1.8 ms of a 17.4 ms frame looking straight down at the parquet
  (3024 × 1890). Replaces the contact shadows on the floor; the walls, the joinery and the
  metals keep theirs.
- The floor's scratches come from a repeating tile, and its darker wax along the walls runs
  across the doorways (2026-11-23, task 107, `build/notes/floor-perf/options.html`, the
  user's picks): the tile is 1.57 m square (`surfaces::scratch_tile`, 2048² R8 with its mips,
  made with the room's bake) with the same scratches, a little softer and repeating, which
  the herringbone and the wear hide; the band and the plinth's contact line no longer stop
  at a door. Looking straight down the frame went from 13.3-13.7 to 9.9 ms (3024 × 1890).
  Replaces the scratches worked out in 3 × 3 cells a pixel and the gaps before the doors.
- Planned (2026-11-23, task 107; built the same day for the floor, the next entry): what depends only on the sun is
  worked out at the room's bake, in one place, and the shaders skip what the bake proves
  empty. The sun moves only with a rebake (and the season's transitions will rebake), so
  where each shadow can fall is known then: each window's opening projected along the sun
  onto the floor and widened by the penumbra's largest spread (the only area `shell_open`
  needs), the table's outline projected likewise and clipped to those (the table map's
  square fitted to it). One function in `render3d` fills one sun-derived block from the sun
  and the room; both renderers' passes only read it, and each new sun-only saving adds a
  field and a line there. Measured first: looking straight down, the sun through the
  windows cost about 4.5 ms and the table's nine taps 1.4 ms though no shadow of it showed.
- The floor is drawn in pieces cut along the sun (2026-11-23, task 107,
  `build/notes/floor-perf/night.html`; `render3d::SunDerived`, `sun_derived`,
  `floor_pieces`): when the sun, the room's turn or the table's map changes, the shell's floor
  is cut into where no sun reaches it through the windows, where it may, and where the table's
  map may darken that too, each drawn with a floor shader holding only what it needs
  (`shaders::FLOOR_SHADE`, `FLOOR_NO_TABLE`), in the HDR target. The cuts are lines along the
  sun at each window's sides and the table map's, and the band of the floor the openings'
  heights reach, each widened by the penumbra's largest spread and a centimetre, so each
  piece's shader gives what the full one would; the pieces share their corners exactly, so the
  floor stays whole. Looking straight down the frame went from 15.8 to 12.5 ms at 3840 × 2160
  (27.5 to 21.6 at 5120 × 2880), the room's corner view 17.7 to 16.5; shots differ only in a
  few dozen single pixels on the boards' joints, where an attribute interpolated over another
  triangle rounds across a joint. Rejected: skipping `shell_open` behind a test in the
  shader, which leaves its code compiled: an early return always taken saved two thirds of
  what removing it did, and a test of each window's reach hoisted before the loop saved
  nothing more over the pieces; a floor-space mask texture, a tap a pixel for what the cuts
  give for free.
- Keep the floor's lighting and reflection composite in the main render pass
  (2026-11-23, task 110). Splitting the mirror lookup, probes and corner shade into
  passes would add full-resolution intermediate stores and reads. The renderers
  lack tile-local attachment reads ([Goose findings](../goose-findings.md)).
  A bake-time floor map remains a proposal for the lighting work in task 114.
- The shell's sun through the windows comes from the window's light map (2026-11-24, task
  116; `render3d::window_map`, `shaders::WINDOW_MAP`): the pattern the casements, the lace
  and the still tree let through is baked on the GPU in the window wall's inner face, where
  the sun's ray from a point crosses it, whenever the sun, the shell or the tree's map
  changes, and the room's groups take the niche's outline and a tap of it, its mip by how
  far past the face the point is, in place of tracing the ray a pixel. It cost 9 to 16 ms of
  the tablet's frame (task 115), and the phone tier's floor traced it twice. Moving leaves
  are lit a pixel on desktops; the phone tier bakes them at one phase of the wind or leaves
  them out. Replaces the trace for the floor, walls, paint, sills and metals; the glass, the
  lace, the mirror, the board, the table and the dust still trace. Rejected: baking the
  tree into the casements' channels (their mip blurred its dapple away), and baking the map
  each frame while the wind moves (kept to the still parts, for simplicity).
- The phone tier's room shaders take the room's fixed numbers as constants (2026-11-24, task
  115; `src/render3d/room_fixed.goose`, `render3d_gpu::room_frag_fixed`): a Valhall Mali
  holds 128 uniform components in registers, and the room's shaders read 56 to 100 vec4s of
  them, each past the registers a load a pixel, so they were bound by those loads, not their
  math. `scripts/room_fixed.py` writes the `Surfaces` block's members from the light tuner's
  dump in the phone's tier as GLSL constants, after `ROOM_HEAD`, each sent there by a
  `#define`, so the block's layout and the CPU's side don't change. What the app's state
  changes (the sun and the tint on the room, the baked light's switches, the view out's
  light, the table's map) stays uniform (its `KEEP`), so one set of shaders serves every
  season. When the room's pipelines are made the renderer checks the constants' bytes against
  the block it would bind, and where one differs (looks tuned since) it draws with the
  uniform shaders and the tuner names the member (`render3d::room_fixed_stale`). The
  tablet's frame 36 to 28, 41 to 33 and 38 to 32 ms (straight down, corner, room); all
  constants would save under a ms more. Only the phone tier (`NO_SSAO`): ngfx, a desktop's,
  keeps the uniforms and draws the same picture. Rejected: a packed block per material group
  (no folding into the math, which halved the floor's), constants for every member (a set
  of shaders per season and time of day, slow pipeline builds on a Mali at each change), and
  FP16 alone (`mediump` everywhere gave 74% half precision and the same cycles: the
  conversions rose as the math fell).
- The phone tier's sharp box reflection reads the box's baked light from a map (2026-11-24,
  task 115; `render3d::box_map`, `render3d_gpu::box_map_pass`): the probes' irradiance on
  the shell box's six faces, a texel each 4 cm in RGBA16F, baked again when the probes, the
  sun, the window's light map or the box's surfaces change, one tap where a reflected ray
  ends in place of the probes' lookup. The surface there (`box_albedo`) and the sun through
  the windows (`box_sun`) stay per pixel, and the window wall's windows stay traced. The
  tablet's frame 1.8, 0.6 and 0.4 ms faster (straight down, corner, room), the picture the
  same. With the constants only (`room_frag_fixed`, which it needs for its variants), so not
  on ngfx. Rejected: the whole light leaving the box in the map (the surface's and the sun
  patches' sharp edges blurred to 4 cm, up to 60 levels off in 1500 pixels of a view), a
  finer map (2 cm still blurred them) and tracing hits nearer than 8 texels exactly (the
  branch cost what the map saved).
- The niches' linings in the walls', the oak's and the paint's reflection take their light
  other than the sun's from a map (2026-12-09, task 155; made the default the same day, its look
  approved, in the light tuner and the app, the standard tier too (2026-12-09, at the user's word,
  untimed on devices until the room is complete), the phone's drawing no HDR; `--niche-map off` turns it off; `render3d::niche_map_on`, `render3d_gpu::niche_map_pass`,
  `build/notes/room-perf/options/niche-bake/`): `niche_lining`'s two probe lookups and its
  Fresnel's steps depend on the light and the shell alone, so they are baked a texel a
  centimetre on each window's reveals, sill and head (RGBA16F, the room's grid's and the probe
  volumes' maps, about 1.2 MB each) with the room's reflection, and read in two taps where a
  ray's lobe meets a reveal and the sill or the head, mixed by their shares. The sun on the
  lining stays worked out per pixel, as the box's map keeps its sun (above). Case 14.85 to
  12.95 ms, corner 19.35 to 16.75, room 16.35 to 14.3 at 2318 × 1932, corner 29.6 to 26.4 at
  3840 × 2160; the shots differ in single edge pixels (up to 40 levels in the room view, 18 over
  8) and, in a window's close-up, by up to 32 levels in 257 pixels where the two faces meet,
  as the mix of two faces' light stands in for the light at their mixed point. Replaces
  `niche_lining`'s light worked out a pixel; `--refl-wall cheap` (the reflection map at the
  lining, up to 42 levels in 5471 pixels of the room view) stays an option. Rejected: the sun
  in the map too (its patches' casement members as sharp as a few millimetres, and their
  share of the lobe's width (`niche_sun`'s `soft`) a third dimension).
- Trace the floor's sun before evaluating the view direction, light colour and
  occlusion (2026-11-23, task 110). The M1 Pro's straight-down view went from
  10.87 to 10.53 ms at 4K and from 18.39 to 17.82 ms at 5K. All four views at
  both sizes and both 1 cm motion checks matched their baseline pixels. The
  planar variants' register counts stayed at 72, 116 and 128. Half precision
  for wax and wear and a three-tap mirror were set aside at the pixel check.
- The floor's joints stay flat lines (2026-11-23, task 107; `build/notes/floor-perf/night.html`,
  `joints.html`). Tried and removed, kept for a later look: a deep version (each board's edge
  rounded over 2.5 mm in the shading and the wax's normal, the gap darker at its bottom with
  a fringe; commit 2f427b12), which aliased and was far too strong, and an eased one (a
  0.08 tilt faded by the pixel's footprint, a faint shade along the gap where the pixel is
  wider; fd982f90), alias-free but hardly seen, 0.15 ms straight down at 4K. To revisit,
  start from fd982f90: the concept's deep gaps may need the low sun and close views it
  shows.
- The library's light retuned for a larger sun-to-shade range, with today's toe (2026-11-21,
  task 107; `rooms::AUTUMN`'s `shell_sun` and `baked`, `render3d::shade_fill`,
  `room_light::bounce_grey`, `room_light::BOUNCES`, `render3d::room_sun`,
  `render3d::sheen_look`): the sun on the room twice what it was (shell_sun.y 4.4, from
  2.2), the probes' bounce of the sun's patches and the shade's fill halved and a fifth
  (baked.y 6 from 12, shade_fill 0.2 from 1), so the patches gain about a stop and the
  shade stays near where it was; the sun's saturation on the room and in its bake 0.6 of
  the key's; the bounce taken a quarter of the way to grey (0.6 before: the light thrown
  off oak, paper and wax is warm); one bounce (three before: two and three changed no
  patch by more than a level and cost the bake two steps); a broad second lobe of the
  sun's highlight (roughness 0.8, ×2) on the painted wood and the paper, which gives the
  paper's sun patch its sheen. The panelling oak keeps the sun as it was (half the
  room's, at the key's saturation, no broad sheen; `room_sun`'s y, z, w), as the user
  asked the stronger sun only on the paper and the doors: its sunlit patch stays at
  217, 137, 87 sRGB in the wainscot close-up (the panels' fixes alone, 217, 137, 87;
  before them 232, 155, 104), where the broad sheen and the doubled sun turned it pink
  (248, 189, 154 against result-2's 190, 131, 93). At style-01's camera against result-2:
  the paper in sun 147, 116, 89 (146, 117, 90; 101, 71, 45 before), the door in sun 222,
  186, 153 (217, 192, 168; 238, 186, 138), the door in shade 157, 126, 99 (155, 127, 99;
  180, 144, 111); the wainscot in shade darker, 31, 15, 8 on the end wall (40, 23, 13;
  44, 24, 14). The room's exposure (1.8) and its toe stay; the tone is for after the
  materials pass. The no-toe set (the sun three times, exposure 1.55) is the tuner's.
  Replaces the sun 2.2 times the board's, the fill at 1, the bounce 12 and three bounces.
- The library's probes give the walls, the floor and the ceiling their exact light
  (2026-11-21, task 107; `room_light::settle`, `fill_walled`, `probe_place`,
  `thrown_albedo`, `LACE_SCATTER`): a probe gathers, beside its constant and direction,
  the clamped cosine sum for each room plane it stands within 0.35 m of, and its direction
  is turned along that plane's normal so the plane reads exactly its own light. Two bands
  alone gave a wall a quarter of each light along it or behind it and the floor a quarter
  of every low light: the floor read 1.3-2× its light away from the walls, and a wall's
  own sun patch rang dark round itself (the black half disc at the hall door's foot). A
  probe inside a wall, past the inner glass or behind the hall wall takes the light of the
  nearest probe toward the room, and one in a niche sees only its own window: the window
  wall's corners and the floor and ceiling along it read the sky through the piers. A
  sunlit sill's or reveal's light leaves its niche only through the niche's outline. No
  surface throws back more than 0.85 of the light it gets (the patches' gain had made the
  white doors, reveals and sills throw 2.8-3.4×), the lace throws on only its own share
  of the sun it stops (0.4, without the gain), and the half grid has the stove end's own
  row: together they were the stove end's light band by window 1 (+28% over the wall,
  +9% now, as a 12.5 cm reference bake rises there). Against that reference
  (`tools/light_ref.goose`, the tuner's `--light-ref`) the bake's error went from 0.79 to
  0.14 rms in log₂. The indirect light is about half what it was, so the darks come back;
  the probes' bounce is 10 (baked.y, from 6; the tuner's "Probes' bounce"), now lifting
  only the floor, the oak and the paper, one bounce as before. The bake takes about
  10 ms more on the CPU (78 to 88 ms). Replaces the probe row that took none of its surface's own patch
  (`OWN_ROW`, above) and the lace's light lifted by the patches' gain.
- The tonemaps' toes switch only in the light tuner (2026-11-21, task 107;
  `shaders::TOE_FN`, `render3d::tone_toe`, `render3d_gpu::tuned_frags`; `--toe`,
  `--table-toe`, `--board-toe`, `--toe-off`): the tuner embeds its own fragment shaders
  with the switch (the board's and pieces', the table's, the room's, the mirror's, the
  view out's) and uses them only when a toe flag is given; the app's keep their own toes,
  unchanged. A uniform switch in the app's shaders cost the room 0.7 ms a frame on the
  Mac (0.45 without a branch), and any change to the lit shader's text moved two pixels of
  the game's shot by 7 levels; a Mali would compile every branch of it too.
- The library's maple drawn as GPU geometry, behind the light tuner's `--tree-draw
  off|wood|all`, default off (2026-11-23, task 107's step 3, T2 and T3;
  `src/model3d/tree_mesh.goose`, `render3d::tree_geometry`, `shaders::TREE_*`,
  `build/notes/tree/gpu.html`). The culled old-leader tree (`trees::grow_whole`) as one
  mesh: tubes of 12, 9 and 6 sides for the trunk, limbs and branches, eye-facing ribbons
  for branchlets and twigs kept a pixel wide and faded by their true width (Persson's
  phone-wire antialiasing), blended last without depth writes; a bark tile made at
  startup. The leaves are the atlas's instanced cards, cut by a dithered alpha test on
  alpha sharpened to a pixel, lit from the front by the sky and the sun and from behind
  through the atlas's back colour with a Henyey-Greenstein lobe (g 0.3). Each vertex and
  leaf takes its sun and sky share from a 64³ grid of the whole crown's leaves, baked once
  (Beer-Lambert). The far crown past 0.85 of the far plane is squeezed in front of it in
  the vertex shader, leaving the room's depths alone. Under 0.1 ms a frame in the four
  views at 3840 × 2160 and 5120 × 2880; off, the shots are byte-identical. Not the
  default until the user has seen it. Rejected for now: alpha-to-coverage (no
  `PipelineDesc` field in goose_gfx or goose-ngfx, no `gl_SampleMask` in embed_shader's
  GLSL; `docs/goose-findings.md`), and coverage written by the shader as a sample mask
  for the ribbons (the same gap).
- The maple's geometry moves in the shadow's own wind, behind the light tuner's
  `--tree-wind off|on`, default off (2026-11-24, task 107's T4; `shaders::WIND_FN`,
  `TREE_FN`'s `tree_moved` and `tree_leaf_move`, `build/notes/tree/wind-card.html`). One
  wind: `WIND_FN` is split out of `LIGHT_FN` and shared by the room's shaders and the
  tree's vertex shaders, so a leaf moves by the shift the shadow lookup uses at the leaf's
  point on the shadow's map (its layer's drift and gust, plus the branches' sway for the
  branch wind), found by a fixed point of two steps since the lookup is at the moved
  point; `rooms::wind_at` is unchanged. A wood vertex moves toward the leaves' shift by
  its flex (none at the trunk). The high tier (HDR) adds a flutter, each leaf turning
  about its stalk (6 degrees in the room's mild wind, 9 radians a second of the wind,
  `--tree-flutter`); the standard tier holds the leaves at the shadow's moment. Per tier
  by defines (`TREE_WIND`, `TREE_FLUTTER`), the pipelines made again when the switch
  changes; off, the shaders are the ones before and the four views are byte-identical.
  +0.05 to 0.1 ms over the still geometry. Rejected: following the noise wind's ruffle
  (it reshapes the flecks rather than moving them, so no geometry can follow it; the
  flutter stands in for it).
- The maple's card: the geometry drawn once into a picture for the floor's mirror and for
  phones, behind the light tuner's `--tree-card off|on|main`, default off (2026-11-24,
  task 107's T5; `render3d::make_tree_card`, `shaders::TREE_CARD`, `CARD_VERT`,
  `CARD_FRAG`, `build/notes/tree/wind-card.html`). 1024 × 768 RGBA16F with mips (8.4 MB),
  premultiplied coverage, light exposed with no toe; drawn 4× multisampled from the main
  menu's eye (`TREE_CARD_EYE`) onto a plane at the leaves' mean depth, cut to what the
  windows show from that eye and from the mirror's, in about 9-12 ms with the GPU waited
  for, only when the tree is grown again or its light or the sun's direction changes.
  Drawn as one quad an eighth of the way from the eye, as the view out's pictures are, and
  given out as the view out is (the mirror's light, the HDR's toe, or tonemapped and
  dithered). It takes the place of W4's planned CPU-baked layers, which were never built.
  Still (no wind) and from one eye, so far from the menu's eye its parallax is wrong, and
  at 3840 wide a card texel covers 4 to 6 pixels, too soft for a desktop's main view; in
  the mirror +0.2 ms, in the main view +0.55 ms (3840 × 2160) to +0.95 ms (5120 × 2880) on
  the M1 Pro, more than the geometry (+0.05). The card in a phone's main view is the
  intent; a phone has not measured it yet.
- The maple's leaves are cut by alpha-to-coverage in gfx (2026-11-24, task 107;
  `shaders::TREE_COVERAGE`, `build/notes/tree/look.html`), replacing the dithered alpha
  test of 2026-11-23 there: the fork's `PipelineDesc.alpha_to_coverage` (goose_gfx
  `d02b2b4`) takes the leaf's alpha, sharpened to a pixel, as the share of its 4 samples
  covered. The dithered test stays in a pass of one sample (the tree block's samples, a
  uniform branch) and in ngfx, which has no alpha-to-coverage (`docs/goose-findings.md`).
  The leaves' edges are smooth instead of a dither; the menu view at 3840 × 2160 with the
  tree 13.64 to 13.68 ms, the look up into the crown 10.60 to 10.55 (A B A B means). The
  desktop builds take the fork's `gfx.goose` with its C, whose wider `PipelineDesc` the
  release's `gfx.goose` passed short: the C read a byte past it, and the lace in the room
  view took alpha-to-coverage at random (553,109 pixels over 8 at 3840 × 2160 against the
  fixed build). `scripts/test.sh` checks with that copy.
- The view out's near trees are left out of the main view while the maple is geometry
  (2026-11-24, task 107; `render3d::near_trees_left_out`, `view_out::build`'s far count):
  with `--tree-draw wood` or `all`, the oak's picture (the park's cards with `--park`) and
  the maple seen from its shadow's map (`tree_seen`, the `veil` sun look) are not drawn;
  the sky and the far band are. The mirror keeps them, as no geometry is drawn there. Off,
  the four views are byte-identical. Open: the park's cards still cast their shadows on
  the lawn.
- The maple's branch skeleton is reshaped after growth, behind the light tuner's
  `--tree-elbows`, `--tree-gravity` and `--tree-shed`, each off by default (2026-11-26,
  task 117's step one; `trees::Growth`, `tree_skeleton.goose`,
  `build/notes/tree/branches/compare.html` and `build/`). The method chosen from four CPU
  studies (space colonisation, Palubicki et al. 2009, our Weber-Penn generator, Gao and
  Newberry's forks), by the pictures: our Weber-Penn generator kept (trunk, hero limbs,
  envelope, culling, dice per branch, one leader), with broken leaders added (in 5-35 cm
  wood a stub, the side shoot 22 % thinner turned 30-50°, 1-3 a hero limb, its count the
  tuner's until the user has seen it), Stava et al. 2014's bending under the carried wood
  with a beam's stiffness by r⁴ and the growth's correction upward (85 % in young wood,
  25 % in old; Almeras and Fournier 2009) in place of `Habit.sag`, and Palubicki's shedding
  of shaded branches, half left as stubs. The bend's stiffness is an effective 2·10⁷ Pa,
  set by eye: green maple's 10 GPa barely bends in one pass, as real limbs sag over years.
  The shedding's light comes from a grid of the twigs' full-leaf foliage, not the season's
  leaves, so a bare tree sheds as a leafy one. With gravity or shedding on, culling waits
  until the skeleton is reshaped (a branch bent into view is kept), costing the whole
  tree's growth: all three on, about 15 ms on the CPU instead of 6.5-7, under the 100 ms
  budget. Off, the trees are byte-identical. Rejected: Gao and Newberry's forks as the main
  rule (they make a round bush; this replaces the task's path through them), space
  colonisation (a vase of rising limbs), and Palubicki's growth whole (natural limbs only
  with gravity each year, coarse twigs, about 60 ms at low detail).
- The maple's leaves sit in plates on the shoot tips, tilted by season and height, and
  bent, behind the light tuner's `--tree-plates`, `--tree-tilt`, `--tree-bend` and
  `--tree-leaf-mesh`, each off by default (2026-11-26, task 117's step two;
  `trees::add_plates`, `trees::leaf_shapes`, `shaders::TREE_LEAF_VERT`,
  `build/notes/tree/leaves/`). Placement replaces the habit's four pairs along each twig:
  only each twig's current shoots carry leaves, the tip's two decussate pairs and short
  shoots of one pair, the lower leaf of a pair larger on the longer stalk (Weisse 1895),
  the blades spread level, optionally nudged apart in plan (the study's mosaic, 14 ms of
  growth). Tilt: drawn per blade from Chianucci et al. 2018's measured Norway maple tilts
  (Raabe et al. 2015) by season and height, the top flattest in summer and steeper in
  autumn, with a small tunable sag inside and low in the crown (weakly supported: shade
  leaves are thinner and larger; nothing measures it in Norway maple); October, the
  default, matches today's tilts. The season will follow the tree's season once all
  seasons are shown. Bend: six shapes (flat, cupped up, midrib drooping, edges down, lobe
  tips down, sagging) bent at startup by arcs along the palmate leaf's rays, so the outline
  doesn't stretch; each leaf a shape, an amount and a twist packed into its card's `face.w`
  (the card stays four vec4s), most flat, a few cupped in the sun, more sagging in the
  shade, on big blades and in autumn, so no uniform droop. The shapes are triangle lists
  put before the cards in their storage buffer, drawn without an index buffer, so neither
  renderer needs a new binding. A define per tier: flat cards on phones (which draw the
  tree's card), the card in four rows bent along its midrib on the standard tier (24
  vertices drawn), a 21-vertex fan hugging each leaf's outline on the high tier (78 drawn;
  45 % of it blade against the card's 27 %). Rejected: an index buffer per mesh (a second
  path in each renderer for no gain at these counts), a uniform droop by position, the
  study's per-lobe noise per leaf (the amount and twist give enough variety). Fixed on the
  way: `add_cards` gave every card a trunk segment, so leaves neither moved with their twig
  under gravity nor fell with shed wood.
- The maple's bark is a tile made at startup in four ages plus junctions in the mesh,
  never displacement, behind the light tuner's `--tree-bark`, `--tree-scatter`,
  `--tree-rough`, `--tree-junctions` and `--tree-roots`, each off by default (2026-11-26,
  task 117's step three, the user's choice; `tree_bark.goose`, `tree_junctions.goose`,
  `build/notes/tree/bark-roots/`). The tile is a fracture growth (Lefebvre and Neyret
  2002) whose snapshots are the ages, height and cavity one age a channel, blended by the
  wood's radius, so young wood is smooth and old wood deeply furrowed; 35 ms once. The
  normal comes from the height's slope in the shader, its taps by tier (5, 3, screen
  derivatives). The plastic look is tried two ways, each its own switch: a wrap term for
  light scattered past the terminator, and Oren-Nayar roughness (the wood had no
  specular). Junctions swell and weld the branch's foot into its parent, the parent's
  grain flowing round it; the trunk's lowest rings are the level lines of trunk and roots
  together, so the roots join without a seam and run out into the lawn. Rejected:
  displacing the mesh by the tile (triangles everywhere for what a normal shows from the
  room), a separate mesh per root welded to the trunk (the seam of round one), and grain
  from world position (it stretched on the collar).
- The maple's bark material follows the user's spec, geometry and normals first
  (2026-11-27, task 117's round two; `trees::bark_detail`, `TREE_WOOD_FRAG`'s `tree_skin`,
  `build/notes/tree/round-2/bark.html`), each part behind the light tuner's
  `--tree-detail`, `--tree-albedo`, `--tree-lichen` and `--tree-spec`, off by default until
  seen on the Mac and the tablet. A third bark texture, grown with the age layers, holds the
  cork's fine relief and secondary cracks (added to the height, so the plates are no longer
  smooth) and the colour's drift and lichen as masks of their own; the plates' edges are
  jagged by noise when the tile is grown. The specular is a GGX lobe with F0 0.034 and
  roughness by age (0.55 to 0.9), on the sun alone: the sky's reflection on top of an
  albedo matched to photos greyed the overcast trunk by half again. This replaces the
  scattering of step three above in part: the wrap now falls with age to none on wood over
  about 2 cm, as the spec asks (barely any on old bark, never leaf-like backlighting), and
  stays off, as it showed no gain; 0.5 on the whole trunk read fleshy against the light.
  The detail costs about 22 ms once at startup and nothing measurable a frame on the PC.
  Rejected: subsurface scattering on the trunk, the sky's specular, a pale lichen that read
  as paint.
- The maple's bark rebuilt to read as real old Norway maple and made the default, removing
  the legacy `bark_tile`, round 1/2 `bark_layers`, and `--tree-bark` switch (2026-11-28,
  finalised 2026-11-29, task 132; `trees::bark_maple`, `TREE_WOOD_FRAG`,
  `build/notes/tree/bark-4/index.html`). Round two read white, chalky, clay-like and visibly
  tiled because `seen_outside` (1.8) times the sun blew out a 0.155–0.20 linear ridge
  albedo, 54 mm rounded-dome plates with a binary height step read as wide white slabs with
  black outlines, Voronoi domes read as plaster, and unmasked GGX specular lifted sunlit
  crevices and sparked white along backlit silhouettes. Round three still read too light in
  direct sun (7 m median 122) and showed a 3× repeating horizontal ring and triangle landmark
  across the trunk's circumference. Round four tightens plates to ~23 mm with calmer lean
  (0.26), blends a second mirrored (`-v_uv.x`, preserving integer wrap) and 0.74× vertically
  stretched layer in world space using `textureGrad` (killing repeating rings and triangles
  with zero mip seams), lowers linear albedos into the dark half of Juola et al. 2022's
  0.05–0.15 *Acer platanoides* range (crests 0.067/0.059/0.051, flanks 0.039/0.035/0.029,
  furrows 0.018/0.015/0.013; 7 m sunlit median 84, near-window 38), couples vertical-runoff
  moss colonies (`tree_moss = 0.65`, deep forest green, darker damp edge, zero specular) to
  the bark's grain before thresholding, and sets Oren-Nayar roughness `0.82`, `detail/albedo/
  lichen = 1`, matte specular `0`, and zero scattering on mature bark as the defaults (all
  still tunable via light-tuner flags). Startup 66.8 ms on the PC; 2560 × 1600 HDR frame
  1.30 ms on RTX 4090. Rejected: lowering `Room.outside` (moves the sky and leaves),
  `sin`-based 3D shader hashing (cell-boundary seam on Vulkan), scaling `v_uv.x` by a
  non-integer (seams odd-`rounds` limbs), smooth single-layer vertical slip alone (still
  repeated rings around the 7 m trunk), soft noise-multiplied moss masks (camo blobs),
  weathered-top brightening, and keeping legacy bark implementations after the user picked
  the matte maple bark baseline.
- The maple's skeleton, round two, behind the light tuner's `--tree-elbow-plane`,
  `--tree-limb-angle` and `--tree-hanging-twigs`, each off by default, and its density
  retuned by the existing `--tree-shed` and `--tree-plates` (2026-11-27, task 117;
  `trees::Growth`, `build/notes/tree/round-2/branches.html`). A broken leader's side shoot
  turns in the limb's upright plane, down on a rising limb and up on a level one, and turns
  back most of the way a segment or two on, so the limb steps as the photos' zig-zags and
  keeps its way; the step-one turn any way round read as noise at the tree's size, and a
  turn without the turn back sent limbs out of the envelope and cost a crown's worth of
  leaves. The limbs leave the trunk at Sapling's down angle (Blender's add-on, Weber and
  Penn 1995's down angle and its variation: `DOWN - DOWN_V × high²`), 90,90 recommended,
  Sapling's Japanese maple: level low on the trunk, steep at the top; not by more of the
  gravity layer, which saturates at Stava's largest angle by design. Branches leaving the
  underside of near-level wood hang by Weber and Penn's AttractionUp (negative, as
  Sapling's weeping willow), less in wood thicker than 1 cm (ez-tree's force over the
  section's radius), so thick wood arches and thin wood hangs; the step-two density then
  needed shedding at 0.3 (not 0.45) and three short shoots a twig (not two) to see as many
  leaves from the room as before step one. Rejected: a hanging rule of our own by
  position, and pulling the twigs themselves down (they collapsed into vertical strands;
  the photos' fans spread). With all on, the whole tree grows in about 52 ms on the PC, the
  plates' nudge 28 ms of it.
- Each limb's bark tile is shifted round and along by dice of its own (2026-11-24, task
  107; `trees::tube`), so neighbouring limbs' tiles don't line up. A stand-in until a
  real fix of the tile's repeat (stochastic or two-scale sampling, and the bare maple's
  darker colour), noted in task 107.
- The maple's card (`--tree-card`, 2026-11-24 above) is shelved until needed (2026-11-24,
  the user): it was for phones and low-end tablets, which are unlikely to run this room
  mode. Its code stays behind `--tree-card off`; no more work on it.
- A new player starts on the 3D board on a desktop and flat on a phone or tablet
  (2026-11-14, `settings::default_board`); a player's file keeps the board they had.
- The spring stone board scatters light through its stone on a desktop only
  (2026-11-19, task 094; `looks::Theme.board_scatter`, `render3d::scatter_allowed`): 16
  shadow taps over a disc sized by each channel's reach, the square's figure seen a
  little below the surface, its painted cracks and veins keeping their pigment.
  Measured +0.35 ms in the board pass at 1280 × 800 on an M1 Pro (5.42 to 5.77 ms
  median over eight alternating runs). Phones and tablets keep it off until timed.
  Rejected: scattering along the frame's cracks (they are thin painted lines), and
  tying it to the 16-tap shadow filter (it would turn on for iOS).
- The library's wainscot is cut where its pieces' corners meet each other's edges, so it
  has no pinholes (2026-11-23, task 107; `surfaces::board_cut`, `room_shell::sweep_cut`).
  The single white dots on the dark oak of the wainscot, by the bookcases, and on the
  window wall in shade were the view out seen through one-pixel cracks: a stile ran from
  the plinth to the cap with no vertex where the rails' and panels' corners lay on its
  edges, and the plinth's top and the cap's foot none where the stiles' and rails' corners
  did, nor the rails where the plinth's and cap's 2 m lengths joined. The two rasterized
  such an edge apart, and one MSAA sample of the sunlit park, averaged in HDR, made a dot.
  Found by elimination in the light tuner (Vulkan, Windows): no broken value (the new
  `--ssao-view broken` marks non-finite terms red and light over 64 yellow, and marked
  nothing there), the dots stayed with HDR, SSAO and GTAO off, and were added after the
  room's shaders, taking the view out's colour. Each piece is now cut at those places,
  its cells sharing vertices: one chart in the corners' map as before, its attributes
  affine, so it interpolates as before. The plinth and the cap cut every row of their
  profile but the one against the floor or the paper, whose segment is a fan. At 3840 ×
  2160 the cracks went from 29 to 0 by the hall's bookcases and from 147 to 122 close to
  the window wall (the rest on the windows' bright edges); the four views move by a level
  in 5,000-20,000 pixels (the wainscot and its reflection) besides the dots, and straight
  down not at all. 7,764 triangles more in the shell, no work more a pixel. Left: the
  doors' and shutters' painted panels (`painted`) have the same junctions, on white paint.
  Rejected: a backing behind the wainscot (hides cracks but keeps them, and its charts
  would move the atlas), and cutting only the profile's rows at the frame (the next row's
  edge then lacked the cuts).
- The lace draws nothing past its hem's last row, and its mask's read stays inside the
  mask's bottom edge (2026-11-23, task 107; `ROOM_FRAG`'s `ROOM_LACE`). The thin light line
  along the window wall's base behind the hem was the lace's own cloth: the hem's tips reach
  the mask's last row, where `lace_place` holds everything below, and the repeating
  sampler's mips and anisotropic taps there took in the pattern's dense top row. It stayed
  with the mirror, the corners' map, the contact shadows, SSAO, GTAO and HDR each off. Near
  the edge the gradients are scaled to the distance to it; the hem is unchanged, only the
  line (500-1,100 pixels over 8 a view) and the floor's reflection of it (a level) move. A
  few operations a pixel more in the lace's shader. Rejected: a clamping sampler (a texture
  slot more, and the pattern's seam would change), and empty rows in the mask (the hem's tips
  are in its last row).
- The corners' map shades a texel lying on a boundary as touching it (2026-11-24, task 107;
  `corner_map::TOUCH`). With SSAO off the user saw light along the cap's top against the
  paper and into a corner: each chart's edge texel lies on the boundary it meets, where the
  shade's comparisons were strict (over the cap, under its foot, a holed wall's face, a
  box's), so it came out 1, and ROOM_FRAG's bilinear tap spread it a texel in: half discs
  on the paper over the cap, the stiles' top 2 cm (their texels are 2 cm), the paper's edge
  at the reveals, the architraves and the bookcases. Now a point within TOUCH of the face
  takes its shade at distance 0. Only those lines change, all darker; no work more a pixel
  (the map is baked once). Rejected: insetting each chart's texels from its edge (the
  atlas would move, and the shade would stop short of the corner).
- The library's light is grounded against a path-traced reference (2026-11-26, tasks 120 and
  122): physical inputs (bounce gain 1, no caps, the panes' real transmission), exposure and
  white balance set as a camera; a CPU tracer for points and probes, Blender Cycles for
  pictures, the two within 0.8 to 1.6 of each other. Every approximation the renderer keeps
  states its error against it. Replaces tuning the light by eye against ChatGPT repaints
  (2026-11-21 above), which left the shade 2 to 5 times too bright against the lit faces.
  Rejected: sliders that darken the props by hand under the old light.
- L2 probes (nine numbers a colour) only for the props, on desktop tiers (2026-11-26, task
  122): the table and chairs, later the other props, read L2 in `TABLE_FRAG`; the walls and
  floor keep L1 in `ROOM_FRAG`. Measured against the path tracer, ideal L1 is off by 0.33 to
  2 by direction on the props' faces, ideal L2 within 0.9 to 1.1; the walls are large flat
  quads, where L1's error shows less, and `ROOM_FRAG` is near the Mac's register limit. The
  low-end Android tier takes the props' light as a colour a vertex (task 120), so L2 costs
  it only at the bake. To revisit when optimizing: the props' 18 texel reads a pixel
  against L1's 6, and whether the walls need L2 after all. Rejected for now: L2 everywhere.
- The props' probes use Valve's 6-axis ambient cube (2026-12-07), replacing the nine-harmonic
  L2 probes (2026-11-26) and `room_light::narrow_ringing` (2026-11-29). L2's clamped-cosine
  ringing trough (-0.04 at 122°) still wiped out the real room bounce on faces turned ~120–135°
  from a bright window whenever room bounce was ~4% of the window lobe, because the sum stayed
  barely above zero so `narrow_ringing` did not trigger: the right sitting-group armchair's
  backrest (`ARM_L`) read dark red `(18.5, 2.1, 0.0)` while Cycles put it brighter than the
  left armchair's (`(40.6, 16.7, 3.4)` vs `(34.0, 13.6, 2.2)`). Six axis-aligned clamped-cosine
  irradiance faces in the room's frame (`±x, ±y, ±z`, 18 floats in 5 RGBA16F strips vs L2's 27
  in 7) are strictly non-negative, exact on the room's axis-aligned walls, floor, ceiling and
  windows, cut `props_probes` from 568 to 406 KB and 14 to 10 fetches per pixel in
  `grid_light_pair`, and drop the 64-direction `narrow_ringing` pass (~30 ms faster bake).
  `ARM_L` backrest moves to `(45.1, 25.4, 11.1)` and `ARM_R` to `(31.5, 15.2, 4.4)`, matching
  Cycles' ordering and colour, while `room` and `table-window` stay within 0.5–0.9 mean levels.
  Rejected: Geomerics non-linear L1 SH (flattened `ARM_R`'s sunlit-floor side bounce on its
  backrest to `(21.6, 4.7, 0.0)` and leaked more sideways light onto upward-facing seats).
- The props' probes keep the windows' sky apart from the room's bounce, and the props' bake
  gives each vertex how much of the windows it sees (2026-12-07, task 145;
  `src/model3d/prop_occlusion.goose`, `room_light.goose`, `render3d.goose`,
  `shaders/table.goose`). Replaces, for the props' sky, task 120's open part times the cube
  toward the bent normal, and the 2026-12-07 cube's 5 strips (above). `room_light` sums the
  sky through the windows into faces of its own (`Gathered.sky_*`); the windows all lie on
  one wall, so the sky reaches `+x`, `-x`, `+y` and the window wall's `-z` only, and its `-y`
  (glass below a probe, 2% of the `-y` face in the rows the props read) goes into the
  bounce's `-y`. `props_probes` is 8 strips, the bounce's six faces in 5 and the sky's four
  in 3, 16 fetches a pixel against 18 for an exact nine or 20 for ten (649 KB). Each vertex
  traces, after its 32 hemisphere rays (reach 0.5 m, as before), one ray to each of 54
  cells of the three windows' glazing (3 × 6 a window, a point jittered per vertex in each),
  with no reach, weighed by the cell's solid angle and the vertex's cosine; the seen share
  is `windows`, 0 to 1, the open part where no window is in front of it. `props_open` packs
  `(bent × open, windows)`, so the vertex stream stays one `float4`. `TABLE_FRAG` lights the
  diffuse as `(room toward the bent normal) × open + (sky at the normal) × windows`, the
  reflection as before; `LIT_FRAG` reads room plus sky at full view. The bake stays
  geometry only, never redone for the sun or the season. Reason: 70% of a seat's light
  without the chairs comes from the windows, low past the back, which the chairs' backs and
  arms hide; an open part from a half-metre hemisphere keeps 0.84 of it at a seat's middle,
  Cycles 0.01 to 0.03. The bake's `windows` at the armchairs' seats, 0.01 to 0.04 at the
  middle and 0 by the back, matches what Cycles' panoramas keep of the windows (0.00 to
  0.03). The armchairs' seats move to Cycles' colour, darker than it: left
  `(26.1, 9.8, 0.9)` against `(40.9, 27.3, 16.1)` before and Cycles' `(40.8, 16.8, 2.8)`,
  right `(38.4, 21.0, 8.3)` against `(56.1, 36.2, 20.9)` and `(46.6, 22.4, 7.8)`; the
  backs stay within 2 levels. What is left is the probes' bounce at the seats, a third to
  a half of Cycles' light from the rest of the room, and the tapestry's own warm bounce,
  which the bake counts as black. Bake 3.5 s once, against 1.9 s baked twice before; a frame
  at 3840 × 2160 on the Mac 26.4 → 26.9 ms in the `table` view (in the noise) and 32.1 →
  33.9 ms (+5.5%) in the `corner` view, from the 6 fetches more a pixel. The
  screen's occlusion keeps the relative form (`min(1, kept / (open × terms))`): the plain
  `min` of the two drew a near-black line where the armchairs' backs, arms and seats meet
  (`L_crease` 5.2 against Cycles' 23.5, 9.4 relative). 54 cells: 3 × 6 errs 0.006 on
  average against 8 × 16, 2 × 3 0.013 for 1 s less, 4 × 8 0.004 for 1 s more.
  Rejected: the bake's open share toward each of the cube's six faces, weighed by the
  axis squared (branch `props-vis-6axis`): the seats came out brighter and the backs darker,
  both away from Cycles; panoramas from the seats put 77-82% of an up-facing seat's light
  below 30°, where `ld.y²` weighs little, so any per-face weight leaves a seat 0.5-0.9 kept
  where Cycles keeps 0.1-0.27.
- The physical light's bake takes the floor and the wallpaper at the albedos they are drawn
  with, bounces three times between its cells, and lets the props' bounce faces see past the
  sitting group's seats (2026-12-08, task 147; `room_light.goose`, `tools/light_tune.goose`).
  Replaces, under `--light physical`, the bake's mean albedos for the floor (0.078, 0.045,
  0.022) and the paper (0.064, 0.048, 0.034), and the one bounce of `room_light::BOUNCES`
  (two and three changed no patch by more than a level under the old light's gain and grey).
  Reason: the probes' bounce at the armchairs' seats was a third to a half of Cycles' light
  from the rest of the room. Cycles' chairless panoramas from the seats and one from the
  ceiling over them, each pixel split by the surface it sees, put the loss in the cells'
  light: the ceiling, the largest source over a seat, at a third of Cycles' radiance, its
  view of the floor 2.2 times short and of the paper 3.7 to 4.4 times. Our waxed floor is
  drawn at (0.150, 0.067, 0.026) (Cycles' diffuse colour on it; its map's mean 0.154, 0.069,
  0.027), the engraved paper at (0.114, 0.085, 0.068). The second and third bounces raise the
  ceiling over the seats from 0.040 to 0.047 (Cycles 0.061) and a seat's up face by 13 to
  16%, for 76 ms more bake. The seats' discs (`under_chairs`), which the props' probes did not
  skip as they skip the suite's boxes, hid what lies under 0.44 m: the half grid's probes
  under a seat, which the probes at seat height take half of, and the sunlit floor round a
  seat (toward the right armchair's front 0.0115 → 0.0216, Cycles 0.0265). Within 1.5 m of a
  seat and under 1.4 m, the props' faces gather the cells and the sun's patches without them;
  the room's terms keep the seats' shade, and the props' sky still meets them. Not changed
  here: the maple outside stops half the sun in the bake (211 → 101 on the glass), which
  Cycles' reference scenes leave out.
- The physical light's bake takes the maple outside off the windows' sky, and Cycles' export
  grows the maple the tuner draws (2026-12-08, task 147; `trees::cover_grid`,
  `render3d::maple_cover`, `room_light::window_sky`, `tools/blender_export.goose`). Replaces,
  under `--light physical`, the sky through the glass as `room_light::sky_along` alone
  (`model3d::outside_light` is made without the maple), and an export that grew the maple's
  baseline habit, not the tuner's growth (gravity, shedding, plates), without its junctions and
  roots. Reason: with the maple in both, the seats' probes took 2.1-3.1 times Cycles' light
  through the windows (0.0526 against 0.0241 at the right mid-seat), and the right window let
  0.471 of the sun through in the bake against 0.311 in Cycles. Cycles' tree was the wrong one:
  grown as the tuner grows it, it lets 0.422 through there (0.451 with the leaves passing 0.15
  as the bake's map takes them). How: once a bake, with the maple grown whole, a 64³ grid of
  its leaves (as `crown_grid` has them) and wood (a thin limb by its side, a thick one solid),
  marched from each window's 40 sky samples along 49 × 49 slopes, closer near level, into a
  table of the sky left open (about 65 ms, 1.15 MB). Where the maple hides the sky its leaves
  and bark show 0.05 of the sky behind them (Cycles' panoramas: 0.06 where leaves and bark
  mix, 0.02-0.03 on the trunk). The grid's open share from the seats is within 0.01-0.04 of a
  ray cast through the leaves' cards and the bark; the probes' windows part comes to 1.06-1.12
  of Cycles'. On by default under `--light physical` (`--maple-sky off` leaves it out); the old
  light is unchanged. Rejected: 17 even slopes (smeared the trunk: 0.567 left open at the left
  seat against 0.43), the wood as thin lines only (0.519), and 0.25 seen behind the maple from
  the panoramas' class means (partly covered pixels biased it). Not changed: the map's
  half-width limbs (2026-11-21) let the middle window take 0.243 of the sun where Cycles
  gives 0.165 (a full-width map 0.178).
- The props' bake hides every hit within 2 m in full, gives no window sky to a vertex with
  no window in front of it, and brings back the chairs' cloth that its hidden rays meet
  (2026-12-08, task 147; `prop_occlusion.goose`, `render3d.goose`, `shaders/table.goose`).
  Replaces task 120's 0.5 m reach with hits fading as 1 - (t / reach)², and task 145's
  `windows` taking the open part where no window is in front (2026-12-07, above). Each
  vertex keeps, for the hits on the front of a cloth face, that cloth's open direction, its
  share of the rays weighed by the open part where each lands, and its windows' share:
  `props_open` is two `float4`s a vertex. `TABLE_FRAG` adds the tapestry's mean albedo
  times the bounce and the sky toward that direction by those shares, over
  `1 - albedo × (1 - open)` for the cloth's further bounces. Geometry and the cloth's place
  only; the albedo is the shader's. Reason: against Cycles' diffuse passes, the right
  armchair's back took 1.6 times Cycles' light and its seat 1.27, the left one's crease a
  quarter at red 2 or under. A third of the right back's light was the windows' sky,
  though no window is in front of it (Cycles: none through the glass or the lace from
  there). The probes hold none of the props, but the fade left the backs 0.91 open where
  the chairs fill 0.30 of the hemisphere; and the cloth round a crease, 0.27-0.35 of the
  light there without the chairs in Cycles' panoramas, came in as black. Boxes over
  Cycles' light (no maple), before → after: left back 0.77 → 0.57, seat 0.98 → 0.93,
  crease 1.03 → 1.10; right back 1.53 → 0.98, seat 1.28 → 1.12, crease 1.59 → 1.44; the
  left crease at red 2 or under 25% → 5% (Cycles 1%). Hits on a cloth face's back bring
  nothing: through the seat's back seam they met the back cushion's underside, which faces
  the sunlit floor, a one-pixel line 7 times its neighbours. Bake 3.7-3.8 → 3.9-4.2 s.
  What is left: the room's light toward the bent normal still takes in some from the hidden
  side (at the backs 0.63 of the chairless light against 0.54-0.67 Cycles sees past the
  chairs, in the creases 0.23-0.55 against 0.17-0.24), and the left back's probes give
  0.39 of Cycles' light toward its front.
- The props read the room's bounce toward the bent normal no brighter than toward the
  normal, and the bake counts a level ray up to twice a steep one in the open part, 1 + (1 -
  |up|)⁴ (2026-12-08, task 147; `prop_occlusion.goose`'s `HORIZON`, `shaders/table.goose`'s
  `grid_light_split`). Replaces, for the bounce, task 120's open part as an even cosine
  share times the cube toward the bent normal; the bent normal stays the open rays' plain
  mean, and the board, which reads toward its normal, is unchanged. Reason: with Cycles'
  chairless light as perfect probes, that read gave the chairs' backs and seats 1.11 times
  the light Cycles' open rays bring and the creases 1.79; the exact irradiance toward the bent
  normal gave 1.12 and 1.71, so the cube's blend wasn't it. In a crease the bent normal turns
  40-60° away and its lobe took light from behind the surface, up to twice the cube's toward
  the normal; and what a chair hides, its wings, back and arms, is mostly level, as is the
  room's light. Now 1.09 and 1.01 (log RMS over 16 points 0.33 → 0.16). Kept share of the
  props' own probes over Cycles', before → after: left back 1.45 → 1.39, seat 1.11 → 1.06,
  crease 0.79 → 0.65; right back 1.13 → 1.08, seat 0.98 → 0.95, crease 1.40 → 1.16. Boxes over
  Cycles' light with the maple: left back 0.82 → 0.78, seat 1.22 → 1.15, crease 1.58 → 1.33;
  right back 1.26 → 1.21, seat 1.31 → 1.27, crease 1.98 → 1.71. One more cube evaluation a
  prop pixel, from the same fetches; the bake's time unchanged. Rejected: six weights by the
  open rays' cosines (1.44 over all points), the cube sharpened by the hidden part (1.37),
  sharper blends (1.25), an unsharp read (the right back 0.74), the floor's shade under the
  chairs as a weight (the probes' floor cells hold it already), and a level weight of 2
  (creases 0.91). Wood met by the hidden rays stays black: at most 0.02 of the light. What is
  left: the left back keeps 1.39 times Cycles' share under every model tried, and the
  creases' dark wedges where the cushions meet the arms fall between the cushions' vertices.
- The shell's maple casts its limbs at full width in its map, blurred three times as before
  (the user, 2026-12-08, task 147; `rooms::SHELL_LIMBS` 1.0, 3.0). Replaces the 2026-11-21
  entry's limbs drawn half as wide. Reason: the game will draw the maple as the tuner does
  (the 2026-12-08 entry on moving to the physical light), so its shadow should stop what the
  maple stops. At half width the middle window let 0.243 of the sun through to the glass
  against Cycles' 0.165 with the same maple; at full width 0.177 (all three windows 0.479 →
  0.451, Cycles 0.446). The blur keeps the streaks across the sun's patches soft.
- The physical bake and Cycles' reference take the ceiling at the albedo it is drawn with
  (2026-12-08, task 147; `room_light::ceiling_base`, `ceiling_tinted`,
  `PHYSICAL_CEILING_TINT`, `tools/blender_export.goose`): `CEILING_ALBEDO` under the tuner's
  ceiling tint, 1.4 times its luminance at 0.35 of its colour, (0.572, 0.542, 0.491)
  against (0.446, 0.383, 0.279). Replaces, under `--light physical`, the bake's and the
  export's ceiling at LOOK's mean, which the 2026-11-30 tint left behind when it lightened
  the drawn ceiling. Reason: the ceiling stood over Cycles (light over Cycles' 1.38 in the
  `room` view, 1.25 in `hall`, the walls 0.97 and 0.89). With the tint off it came to 1.02
  and 0.92: the light on it was right, its drawn albedo 1.4 times what the bake and Cycles
  threw on. Taking the drawn one everywhere keeps the look the tint chose and lights the
  room with it: the ceiling now 1.03 and 0.94 against Cycles with the same albedo, the
  seats' probes' up faces up 19% (Cycles' 21%) and within 7% of Cycles', the camera's meter
  EV 1.41 → 1.21. Rejected: drawing the ceiling at LOOK's albedo, which undoes the look
  the 2026-11-30 tint chose.
- By the sitting group the props' probes take the windows' sky past its seats' discs and leg
  rings too (2026-12-08, task 147; `room_light::bake`'s `near_suite` gather, the sky in it).
  Replaces the step of the earlier 2026-12-08 entry where the props' sky still met them.
  Reason: the props hide the sky from themselves per vertex (`prop_occlusion`'s windows
  share, the suite's own triangles in it), so the discs hid it twice. Without them the
  probes' sky toward the windows before the settee's low front (0.15-0.35 m) rises 1.73
  times; the settee's sides and the armchairs' backs and sides by 1.00-1.08; the armchairs'
  low fronts 1.43-1.50 on faces that take a fifth of their light from the sky. The pixels
  that change are the suite's legs and lower rails: against Cycles' light 0.55 → 0.80 in the
  `hall` view (952 pixels), 0.36 → 0.56 in `suite` (179), 0.81 → 1.25 in `side` (1051, the
  sunlit armchair's front leg among them). The seats' and backs' boxes stand above the discs
  and don't move. The room's own terms keep the discs and rings.
- The light tuner bakes the props once at startup (2026-12-07, task 145): the chairs' lift
  onto the rug followed whether the rug's map existed, which the room's first frame makes
  after the table's mesh, so the next frame rebuilt the mesh and baked again.
  `chairs_on_rug` now follows the room and the look, the map never being released.
- One camera under `--light physical`: AgX (a degree-8 fit to Blender's, within 1.5 levels
  of it on Cycles' pictures) at an exposure metered once at the bake, the room's surfaces'
  log-average to 0.18 (2026-11-26, task 122). Replaces the old toe and shoulder with their
  per-surface exposures (`room_exposure`). Rejected: metering the picture (a pass, a delay,
  pumping as the eye walks). The board view meters the board where it fills more than 3% of
  the frame (`render3d::board_meter`, 2026-11-27): one exposure took the sunlit maple 5 stops
  over grey. Rejected there: a hue-keeping shoulder (the maple turned orange) and local
  exposure for the whole picture.
- A grade per season over AgX, as data (`render3d::GRADES`; 2026-11-26): stops over the
  meter, white balance gains, and a look on AgX's curve. Autumn's was fitted to the autumn
  reference (white 1.3, 1, 0.6, power 0.8). Replaced on 2026-11-27 (below) by a light touch,
  since the colour now comes from the light.
- Varnish and wax as physical coats (2026-11-26, task 122): Fresnel 0.04 over the wood, the
  sun's lobe at the coat's roughness widened by the sun's disc, the environment as the light
  arriving along the reflection. Replaces the broad sheen (roughness 0.8, strength 2) on the
  paper and paint, which no reference has, and the coat's highlight widened to a window's.
  The wallpaper's print is bronze powder, a metal over a matt ground (the same day).
- The sun's colour from the atmosphere by its height (`rooms::sun_color_at`, 2026-11-26):
  replaces the key's colour at 0.6 of its saturation.
- One description of the lace for the bake, the shaders, the tracer and Cycles (2026-11-27,
  task 124): its open share from the mask and the density rule, its thread sending
  `LACE_THROUGH` 0.65 of what it stops on and the rest back, from a measured cream sheer
  (Kotey, Wright and Collins 2009: openness 0.45, reflectance 0.19, transmittance 0.80).
  Replaces `lace_lets` with `LACE_SCATTER` and the old 1 : 0.45 split, tuned by eye. Its
  room side is lit from the probes, not the old harmonics and bounce.
- Cotton lace in shade (2026-12-06, task 124): replaces `LACE_THROUGH` 0.65 and the old
  `surfaces::LOOK.lace_thread` (linear lum 0.655, tuned before the split) with twisted ivory
  cotton yarn (`LACE_THROUGH` 0.45, `lace_thread` sRGB 0.94, 0.91, 0.84, linear lum 0.81),
  keeping the tie-back cord at its original albedo (`0.40 * lace_thread` in `ROOM_FRAG`),
  and in `render3d::lace_into_mesh` takes `max(probe_light(+1), probe_light(0.30))` for
  cylindrical thread grazing wrap and `0.45` fold-valley occlusion for pale multi-bounce.
  With 0.65 and 0.655, the thread's front reflectance was 0.23 (darker than the half-albedo
  cord), making shaded lower skirts and pier folds read charcoal-brown; the new values lift
  the shaded lace ~+0.8–1.0 stop (`near_shade / door_shade` 0.24 → 0.43 against the concept's
  0.52) while keeping backlit lace and room bounce within 1%. Rejected: using the raw 3D
  fold normal `v.normal` in `probe_light` (drove the bottom hem black where `light_lace_wall`
  over-subtracted `v.x`).
- Cycles is the look's reference, made to match the concepts by its inputs, and the app made
  to match Cycles by the same inputs (2026-11-27, task 122). Cycles takes the app's sun,
  materials and woods (`tools/blender_export.goose`, `tools/blender/scene.py`), and is
  compared through the tuner's own camera (`tools/blender/app_camera.py`), so only the light
  differs. The grade stays a light camera touch, not where the colour comes from. Replaces
  fitting the grade to a repaint, which had to carry the colour the light lacked.
- Cycles renders the room with its real maps and finished woods by default (2026-12-08, task
  148): `blender_export` bakes the surfaces' maps unless `--maps off`, and `scene.py` takes
  `--wood ours` unless `--wood off`, so the reference shows the floor, the panelling and open
  bookcases, the wallpaper, the glazed case's mahogany, the books' spines and the table as the
  tuner's `--light physical --woods ours` does. The cost is modest against a reference render
  (taken as: the export's once, and a render at most about a quarter slower): the export 21 s
  against 0.9 s, once per export; at 1920 × 1080 and 512 samples on an M1 Pro a render 9 to 26%
  slower than the flat one (15 to 30 s on 102 to 185 s), most of it the books' atlas and the
  woods' normals (the maps and stains alone cost 2% at 960 × 540). Replaces the flat default, which put mean albedos on these surfaces and made a reference
  whose wood and paper looked unlike the app's. Rejected: reusing cached maps by default (they
  go stale when a surface changes; `--maps off` still reuses what is there).
- Cycles' reference has by default everything the light tuner's `--light physical` draws by
  default (2026-12-08, task 147): the maple outside (`blender_export --tree`, on), the
  season's air (`scene.py --sky autumn`, made from `seasons_air.json` at the export's sun
  height) and the park through the windows (`--view-out pictures`), besides the maps and
  woods above. Leaving a part out (`--tree off`, `--sky off`, `--view-out off`) is an opt-out
  for one comparison, said beside its numbers. Replaces the maple and the view out off by
  default and the export's one sky colour, which made task 145's and 147's references
  treeless: in the bake the maple stops half the sun before the glass, so the app's tuner
  (the maple on) was compared with a brighter room than its own. The game draws the maple's
  shadow and not its geometry (`render3d::tree_draw`), but the light is the same. Left off
  on purpose: `--sun-seen` (the app's sun is a drawn look, short rays and glare, that the
  model's bare disc doesn't match; it shows only where the sun is in view) and
  `app_camera.py`'s rough `--glow`. Not exported yet: the board, the pieces, the stove's glaze.
- Cycles' maple is the tuner's hero maple, the Espoo QSM scan by default, chosen by one
  `--maple qsm[,HEIGHT_M[,YAW_DEG[,DX_M[,DZ_M]]]]|habit` flag that the export and the tuner
  parse alike (2026-12-08; `render3d::set_maple`, `tools/blender_export.goose`). Both grow it
  through `render3d::grow_drawn_maple`, so the export already drew the scan; what was missing
  was a way to choose it and to see which one was grown. Checked by count and bounds: at the
  default placement the tuner's `--shot` log and the export give the same 466,220 tube and
  25,750 ribbon triangles, 11,512 leaves and bounds (the scan), and 81,828, 49,064 and 36,470
  (`--maple habit`). The export prints the maple it grew, writes it into `scene.json`, and
  warns when the scan's file is missing, since Cycles then gets the procedural maple without
  saying so. The near grass and leaves round the scan's foot (`hero_maple_park_at`) have no
  counterpart in Cycles' plain lawn.
- The season's air (2026-11-27, task 122): the sun and the light from outside come from one
  input, Blender's sky model (multiple scattering) at an aerosol density per season. Autumn
  takes 40: the sun 0.13 of the clear sun at about 3000 K, a bright warm sky round it. The
  bake takes the outside's radiance by direction (`model3d::outside_light`, 5° cells from
  Cycles' panorama of the sky, the lawn, the tree line and the oak). Replaces autumn's sun at
  0.25 of the clear sun coloured as at 8° under a plain clear-sky colour in every direction,
  including under the horizon. That sky lit the ceiling blue from below the horizon and
  left the shade bluer than Cycles'. Rejected: 25 (less orange) and the old sky. Autumn's
  grade becomes white 1.1, 1, 0.85 and power 0.9, about a third of the fitted one, which
  over-warmed the shade under the new sky.
- The view out drawn at Cycles' outside light under the season's air, with the camera's own
  exposure for the windows, 3 stops under the room's (`render3d::window_ev`, 2026-11-27).
  The park lies 5 stops and more over a room exposed for itself, so the view went white
  and its grass and trees lost their colour; the concepts hold it about 2 stops over, as an
  HDR photograph does. A camera choice, not light: the reflections of the outside keep the
  room's exposure. Replaces the view out's own exposure riding up with the room's meter.
  Rejected: physics alone (the near maple in Cycles covers only the upper panes and the
  view stays pale).
- The camera adapts locally under `--light physical`, as an eye adapts to where it looks
  (2026-11-28, task 122; `render3d::local_adapt`, `ADAPT_FRAG`, `HDR_TONE_FRAG`'s
  `adapt_gain`): the picture's stops over grey, capped at 9 so the sun's disc doesn't drive
  it, averaged to a 32nd of the picture; over 0.5 stops over grey, 0.75 of the stops taken
  off; read edge-aware (each pixel weighs the base's 3 × 3 texels by how near each is to its
  own level), so a pane takes the sky's level and its bars the room's. The glow's pick takes
  the same gain before its cap. One rule for the whole picture: the windows, the lace in the
  sun and the sun itself ease alike; `tools/blender/app_camera.py --adapt edge` runs the same
  on Cycles. With it the view out's pictures, its painted sky and the sun's disc come from
  the season's air, not fits: `model3d::outside_light`'s VIEW (the light on the pictures,
  Cycles' panorama lit over the same panorama with the pictures as their own light) and SKY
  (the panorama's sky over the painted one), and the disc at the air's sun over its solid
  angle, about 14 stops over its sky in place of the look's 4.4. Replaces the window
  exposure 3 stops under the room's and the view out's 2.07 fit (above, 2026-11-27): it
  dimmed the sun looked at straight on to a dot in a grey sky, and the fit held only for
  one air. Rejected (`build/notes/view-out/`): a blurred base (the casements and shutters by
  a bright pane darken), and exposure fusion (several times the cost, the room flatter, the
  sun's glow smeared over the panes). It costs about 0.9 ms a frame at 3840 × 2160 on the
  Mac.
- Autumn's air is haze (aerosol) 25, air density 2 and ozone 3 (2026-11-29, task 122;
  `tools/blender/seasons_air.json`): the sun 0.29 of the clear sun, R/G 2.06, B/G 0.25; the
  sky on a level plane 0.81 of the sun, B/R 1.20. More air reddens the sun with less haze, and
  ozone cools the sky's light, so the wood (wainscot, floor, tables) keeps a warm yellow-orange
  without the yellow-brown fill haze 40's warm sky gave every face out of the sun. The light
  grade stays (white 1.1, 1, 0.85, power 0.9). Replaces aerosol 40 alone (2026-11-27, above).
  Rejected (`build/notes/autumn-air/`): 40 with ozone 3 and a desaturating grade (the room
  white and grey, "ACES-like"), haze 15 with air 3 (overdone), and the steps between.
- Autumn's air is haze (aerosol) 1.5, air density 3 and ozone 3 (2026-12-07;
  `tools/blender/seasons_air.json`, `src/model3d/outside_light.goose`,
  `src/render3d/shaders/outside.goose`, `tools/light_tune.goose`): the sun 0.97 of the clear
  sun (R/G 2.05, B/G 0.22), sky/sun 0.31 (B/R 1.86), and a compact aureole (0.58 at 19.5° +
  0.09 at 44.5°, brightest cell 0.62). `outside_table.py`'s painted sky is synced to
  `OUTSIDE_FRAG`'s deeper `ZENITH`/`HOR_COOL`/`HOR_WARM`, horizon warmth hugs low elevations
  (`ang / 28`, `exp(-el / 14)`), `SUN_VEIL` is skipped when the physical aureole is active,
  and `PHYSICAL_OUTSIDE_SCALE` is rebalanced to `0.105` for the stronger clear-air sun.
  Replaces aerosol 25, air 2, ozone 3 (2026-11-29, above), whose heavy haze cut the sun to
  0.28, clipped the middle window sky to white, and washed the room in a flat yellow-brown
  fill.
- The camera's adaptation starts at 4 stops over grey, and the glow is picked from the light
  before it (2026-11-29, task 122; `LocalAdapt.knee`, `.glow`; `build/notes/sun-glow/`):
  the panes, the lace in the sun, the sun's warm halo and the bloom on the sills read as they
  did before the adaptation, while the sun's disc, at the air's strength, still shows in its
  halo. Replaces the knee at 0.5 stops with the glow picked after it (2026-11-28, above),
  which left the sun looked at straight on as if through cloud and tinted glass and no halo
  or bloom by the windows. The view out is brighter than Cycles' again (its grass and trees
  paler), the price of the old window. Rejected: no adaptation (the disc lost in the white),
  a knee at 3 (more disc, panes duller than before).
- The view out's sky by the sun takes the air's aureole (2026-11-29, task 122;
  `model3d::outside_light`'s AUREOLE, OUTSIDE_FRAG): two Gaussians in the angle from the sun
  fitted to Cycles' panorama over the painted sky (8.5° and 19.5° wide for autumn), so the
  window as drawn agrees with the outside's table the floor reflects. The painted sky was 15
  times short of Cycles' within 8° of the sun. Looked at straight on the pane round the sun
  goes white with its bloom and the disc hides in its aureole. Rejected: a stronger
  adaptation by the sun to keep the disc (it shows only with the glow picked after the
  adaptation, which loses the halo and the sills' bloom).
- The park outside lights by the sky's air alone (2026-12-01, task 134): PARK_FN's sky light
  and haze colour take `sky_air`, the painted sky without the sun's disc, halo and aureole;
  the sky dome still draws them. With them the haze and the fill toward a low sun ran several
  times the open sky's, so the woods by the sun read pale and the lawn's shade flat, unlike
  *Golden Autumn Oak Lawn*. The painted sky is a clearer blue (ZENITH 0.28, 0.44, 0.72;
  HOR_COOL 0.62, 0.70, 0.82; HOR_WARM 0.98, 0.82, 0.56), so it no longer matches Cycles'
  autumn table overhead; the room's light still comes from the table. The grove's crowns
  shade themselves by the chord toward the sun through their sphere (GROVE_SELF), as their
  bake's sky AO is near 1. Rejected: `--season-air clear`, which blew the view out; the
  sun higher, which would move the room's light.
- Each season's air is its own (2026-11-28): its sky model's inputs in
  `tools/blender/seasons_air.json` (`sky_model.py --season`), its block in
  `model3d::outside_light` (the sun, VIEW, SKY, the outside's table), its grade in
  `render3d::GRADES`. The camera's adaptation is global and reads the active season's air; a
  season without one keeps the sky's one colour, its own sun, and the view out as made.
- The room's reflections from a map baked from the room (task 131, 2026-11-27): six 90°
  views from the room's middle packed octahedrally, one level per roughness, read along the
  reflected ray corrected to the room's box; the floor's grazing lobe as four taps up its
  vertical plane. Replaces the analytic box and each material's own sharpness, and the
  earlier rejection of a cube map ("a pass per face, and the room changes with the sun"):
  the sun moves only with a rebake.
- The brass under the physical light keeps a metal's light as Cycles' multiscatter GGX does
  (2026-11-29, task 131 step 4a; `shaders::METAL_PHYSICAL`): its reflectance is env_brdf's
  over its lobe's at f0 1, as Karis's fit reads 15–20% under GGX's integral at the brass's
  roughness. The windows' hardware takes its mesh's occlusion alone, as the brass does,
  whatever its state: the screen's darkened its tarnish and deposits only, 0.65 on the
  housing's open face. The antique brass's model stays Cycles' own; what the metal reflects
  (`niche_seen`, the map) is left for the map without the view out.
- The brass reads the room's map under the physical light (2026-11-29, task 131 step 4a;
  `METAL_PHYSICAL`, `hardware_seen`): the curtains' brass along its reflection, the windows'
  hardware from inside its niche: a ray into the room meets the niche's lining or the lace's
  window side or leaves to the room's box; a ray toward the window is turned back into the
  niche (the view out's one colour read 1.8–3.2 of Cycles' below the horizon). The lining's
  sun goes through both casements as the point sees it (`niche_sun`), not 0.75 everywhere;
  the metals' `room_wide` takes the probes' light without the old albedo. Replaces
  `niche_seen` and the analytic box for the brass under the physical light; the app keeps
  them. Rejected: the probes' light along the reflection alone (far too pale), the lining by
  the probe at its point (40–60 times the room's light by the glass).
- The lace as a source in the bake follows its description on both sides (2026-11-29, task
  124; `room_light::lace_side_cosine`, `lace_cell_sky`, `cell_sides`, `lace_passes`): of what
  its thread stops, 0.65 leaves its room side and the rest its window side, toward the niche
  and the wall behind it; a band's sky is the mean of what nine places across its panel see of
  the glazing through the niche's outline; near a probe a band splits as its panel's width by
  its height; and a line along the wall at a slant crosses the folds' depth more than once.
  Replaces the forward share thrown to both sides (`niche_faces`, 2026-11-27), the band's
  sky seen from its middle through the wall, and one crossing at every slant. Against the
  path tracer at the probes the window wall's paper beside the lace took 2.1 times the
  tracer's light, now 1.1; behind the lace 1.7, now 1.4. Its print's reflection is left: Cycles'
  paper in shade is 0.5 to 0.75 the print's gloss, much of it the lit lace, which the app's
  reflection doesn't hold.
- The walls read the room's reflection map, and the map holds no view out (2026-11-29, task
  124 with 131; `refl_pass`, ROOM_FRAG's `refl_look`, `refl_wall`, `refl_lace`,
  `refl_glass_view`): the panelling's coat and the wallpaper's print take the map as the floor
  does, its level narrowed by the surface's distance to what it sees over the map's middle's;
  the view out's light is added only where a ray reaches the glass through its niche, the
  niche's reveal, sill or head lit by the probes and the sun where it misses the glass, and the
  lace panels' cloth where a ray passes them (the floor's four taps read the box, the view once
  for their middle ray). From the room's middle the windows are large and near every
  direction, so the map's levels carried their light into every lookup made near a wall
  (5 to 9 times Cycles' 0.1 m before the pier). Replaces the walls' probes' wide light and the
  map with the view out baked in. Against Cycles' glossy pass the print over each view's paper
  0.51–0.95 → 0.73–0.97; the floor's glossy toward the windows 4.8 → 3.6 (window), 6.3 → 4.3
  (low toward the glow), 3.6 → 2.0 (corner), 1.7 → 0.8 (low along the wall); about 1 to 2 ms a
  frame at 3840 × 2160 on the Mac.
- The window wall in a rough reflection takes each window by the share of the lobe's footprint
  it covers (2026-11-29, task 131; ROOM_FRAG's `refl_wall`, `refl_lace`, `lobe_spread`,
  `niche_cover`): replaces the outlines as soft as the lobe, which gave a window's whole light at
  half the lobe's width or more and kept it where the middle ray met the wall alone. The user saw
  the wallpaper's print as mirror gold (three tall bands of reflected windows on the stove wall)
  and three bright patches with hard-edged blocks on the ceiling by the windows; Cycles shows
  neither (the print a smooth glow toward the window side, the ceiling's glossy 6% of its light,
  none of it the view out). The footprint is alpha times the distance across, stretched along the
  wall as slant as the ray meets it; each window's share is its overlap with the niche's outline
  at the face and, at the glass, with the face's outline moved by the ray's slant, so the reveals
  hide the glass; every window counts, not the nearest, and the niche and the lace count wherever
  the ray meets the box, so nothing ends at a midpoint or a corner. The view out is the outside's
  by direction through the glazing (`outside_map`, now also the walls'), through both panes'
  Fresnel at the ray's incidence; the lining is looked up once, in the niche with the largest
  share, at its sides' middles once the footprint is as wide as the niche (the light volume's
  cells change sharply between and inside the niches), its sun's patch blurred by the footprint.
  The stove wall's print from the window end (build/notes/wallpaper-gold/), over Cycles' by strip
  from the window side: 0.60 0.53 0.71 0.70 0.32 0.34 0.37 0.41 0.43 → 0.73 0.54 0.46 0.37 0.37
  0.38 0.39 0.41 0.43, the bands gone (largest strip over smallest 9.4 → 5.4, Cycles' 3.2); the
  ceiling by the windows 1.05 (blocks 0.90–1.22) → 0.98 (0.91–1.05), its steps gone. Cost within
  the batch's spread (corner +0.8, room +0.6 ms at 3840 × 2160). Left: the print's reflection of
  the room 0.4 of Cycles' away from the windows (the map near a wall).
- The wallpaper's print under `--light physical` is a matte ochre binder dusted with rough
  bronze powder (`Metallic 0.25`, `Roughness 0.60`, print sRGB `0.63, 0.54, 0.38`) over a matt
  ground (`Specular IOR Level 0` on ground and binder), in both `ROOM_FRAG` (`render3d::paper_metallic`,
  packed into `SurfacesBlock.tile.w`) and Cycles (`tools/blender/scene.py`, `--paper-metallic`)
  (2026-11-30). Replaces the 2026-11-26 100% metal print (`Metallic 1.0`, `Roughness 0.42`, sRGB
  `0.686, 0.612, 0.43`), which looked warm and calm only while walls read the blurry L1 probes
  (`room_wide`); once walls read the directional reflection map (`d359e472`, `e13e850b`), a pure
  conductor read as bright gold paint toward the windows (glare-to-wall p95 ratio 1.98× in the
  app, 1.55× in Cycles) and went dark away from them (0.37–0.43 of Cycles'). With 75% diffuse
  ochre and 25% rough bronze dust, the glare-to-wall p95 ratio drops to 1.06× (Cycles 0.92×),
  and the stove wall's print strips 1–9 match Cycles at 0.76–0.92 (overall 0.81, max/min 1.37
  against Cycles' 1.38). Also keeps corner AO and SSAO on wallpaper print texels where `m > 0.9`
  (previously skipped by the `metal > 0.9` brass guard). Default non-physical app look unchanged
  (0 pixel difference). Rejected: 100% metal at higher roughness 0.65 (still 1.68× glare and dark
  away from windows), and pure matte ochre (`Metallic 0`, no subtle lustre when walking). Page
  `build/notes/wallpaper-ochre/index.html`.
- The chairs' seats in the bake (2026-11-29, task 122; `room_light::chair_seats`,
  `under_chairs`, under `--light physical`): each seat a disc of 0.21 m at 0.44 m, placed at
  each bake from `mesh::CHAIRS` through the room's frame, hides the sky, the cells and the
  patches from the probes under it, as the table's top does. Against the tracer the rug's
  probes under the chairs 3.8 → 1.5 and 4.7 → 1.9 of its light; through the camera the blocks
  by the chairs' feet in the close and low views 3.6 → 1.9, 3.4 → 2.4 and 4.0 → 2.8 of Cycles',
  the rest unchanged. Rejected: the chairs' backs and legs (a disc holds most of what they
  hide from the rug).
- A probe before a wall, the floor or the ceiling holds that face's own light as it falls on
  the face (2026-11-29, task 122; `room_light::faces_at_wall`, `face_point`, under `--light
  physical`): the exact term settle turns its direction to is gathered a centimetre out of the
  face, on the half grid for the bounced light and at each probe for the sky and the sun's
  patches; a probe whose face point lies in a niche's opening keeps its own. Replaces that term
  taken at the probe, 0.15 m out, where more of the room shows: at the far end's panelling the
  probe held 1.16 of the tracer's light at the face, now 0.90. Through the camera every
  overshoot moved toward Cycles (the far wainscot 1.41 → 1.12, the rug 2.17 → 1.73, the floor
  in shade 1.11 → 1.03); the shade 1 to 4% darker overall, the paper 0.70 → 0.66 and the
  ceiling 0.70 → 0.68, the room's own shortfall. The bake about 80 ms longer.
- The casements' members are cells of the bake (2026-11-29, task 122;
  `room_light::make_member_cells`, `member_sun`, under `--light physical`): both casements'
  faces by the way they look (the inner's front, sides, tops and back toward the outer; the
  outer's front, sides and tops), by a fifth of the height and half, 90 a window. Tables made
  once from the members' boxes give each cell its sky by direction through the panes, the
  share of its view each other member cell fills, and the share a line toward the room passes
  from, by its slopes; the sun's rays light the face each meets first. The sills' noses in the
  room are cells too. Replaces the inner casement's front cells and its sunlit tops' and
  sides' patches. Rejected: cells for the lining between the panes, which the room doesn't see
  (the inner frame hides it); what lights the room from past the inner glass is the outer
  casement, lit by the inner's sunlit back. Against the tracer the probes toward the windows
  0.82 → 1.01 of its light, down 0.78 → 0.93; the reference view's ceiling 0.68 → 0.83 of
  Cycles', the paper in shade 0.62 → 0.69. The shade 2 to 4% brighter, so the overshoots from
  other causes (the rug, the floor's band) grow by as much. The bake 90 ms longer once a run
  for the tables.
- A wall reads its own probe layer (2026-11-29, task 122; `ROOM_FRAG`'s `on_layer`, under
  `PHYSICAL_COAT`, not the floor's pipelines or the niches): along the geometric normal's
  axis, when square to one, a lookup within a quarter step of a probe layer takes that layer,
  the rest of the step spread over the half beyond, so the panels standing 3 to 6 cm out of
  their wall don't take 10 to 25% of the next layer in, about twice as bright. The wainscot
  at the reference view 1.19 → 1.10 of Cycles'. Rejected: a hard snap (a step across
  mouldings), and the niches too (their reveals took the walled probes' neighbours).
- The legs under the chairs' seats and the table's top hide part of what lies past them in
  the bake (2026-11-29, task 122; `room_light::legs_let`, under `--light physical`): each
  chair's legs a ring of the seat's radius, the table's a ring of 0.3 m to 0.3 m up, each
  crossing letting half through, the table's column a solid post. The close view's blocks by
  the chairs' feet 3.19 → 1.21 of Cycles', the low view's 2.63 → 1.81. Rejected: solid posts
  of the seats' radius, which put the rug under each seat in the dark.
- The coated floor's view out is the outside's light by direction over the glass it sees,
  taken in by the wax's whole lobe, at a quarter of the picture's size (2026-11-29, task 131;
  `render3d::outside_map`, `floor_view_pass`, ROOM_FRAG's `floor_view`): replaces the view's
  one colour added once for the floor's taps' middle ray (above). Against Cycles' glossy pass
  taken whole (its direct part holds the sky seen in a reflection) the floor toward the windows
  was 0.26 (window) and 0.42 (low toward the glow), dark where Cycles has a broad sheen: the
  sky by the low sun reaches the floor through the lobe's long reach, up to 26 times the room's
  light through the middle window. Now 0.82 and 0.68; the other views within 0.77–0.84 as
  before, the tiles' error down by a third to two thirds. Tried and set aside: a point per
  window (Karis's representative point: 0.4–2.8 times the lobe's integral), the taps' own
  directions (no lobe across), the members' share as it is (the panes read a third darker
  than Cycles' straight on; it is kept for the fall-off at a slant), per pixel (4 ms looking
  down at 1440p, the floor's registers spilling again). At a quarter size it costs about
  0.1 ms looking down, and the sheen no longer takes each plank's tilt (Cycles' floor has
  none).
- The coated floor draws with pipelines that hold only the map's lookup while the map is on
  (2026-11-28, task 131; `FLOOR_REFL`, `render3d::floor_refl_only`, one for each of the
  floor's pieces). The analytic box's lookups (`room_reflection`, `room_seen`,
  `niche_seen`) never run there, but compiled in, they made the floor's three pipelines
  spill 432 to 496 bytes of registers (Metal System Trace). Looking down at 2560 × 1440
  on the Mac, 16.8 → 8.2 ms a frame; the shots unchanged. `--refl off` and the floor
  without its coat keep the full shader.
- A window niche's lining is lit by the shares of its view (2026-11-29, task 131;
  ROOM_FRAG's `niche_lining`, under `--light physical`): the glass, the niche's mouth and
  the lining across, each by the angle it fills from the point. The window's light comes
  through both panes at the glass's angle of incidence (Schlick's Fresnel on each of the
  four faces) and only past the box window's cavity; the rest of the glass's share sees
  the cavity's lining, at half the window's light. The room's light is the probe at the
  niche's mouth facing in, and the sun goes through both casements as the point sees it
  (`niche_sun`). The walls' reflections into a niche and the windows' hardware read it.
  Replaces the probes at the lining's own point, which beside the glass read the window
  face on, as if the lining looked out of it: 40 to 60 times the room's light there
  against Cycles' 3 to 4. The paper and coat by the windows in the reference view, linear
  light: 0.142, 0.065, 0.020 → 0.098, 0.038, 0.007 (Cycles 0.107, 0.035, 0.006). Rejected:
  a shadow test of the sun from the lining to the outer glass (it darkened the walls by
  the windows away from Cycles).
- The wallpaper over a window's arch is cut on the band's own segments and tucked 1 cm
  behind it (2026-11-29, task 124; `shell_mesh::wallpaper`, `PAPER_UNDER`). Cut on 16
  chords against the band's 12, it left slits up to 2.8 mm wide that showed the view out
  as a bright line over the lace.
- The windows' hardware under the physical light uses a unified antique brass patina,
  coloured conductor multiscatter GGX (Fdez-Agüera) and a room-anchored `hardware_seen`
  reflection (2026-11-30; `shaders::METAL_PHYSICAL`, `ROOM_FRAG`, default
  `WINDOW_METAL_PHYSICAL` level 1.5). Replaces the 2026-11-29 decision for the windows'
  hardware (keeping Cycles' 0.1–0.9 deposit-over-metal split, scalar `fc /= kept`, and
  turning window-facing rays back into `niche_lining` and `niche_sun`); the curtains'
  brass, the stove's door and the non-physical path stay unchanged. The 0.1–0.9 metalness
  jump turned any diffuse/reflection imbalance into high-contrast camouflage, scalar
  `fc /= kept` boosted white grazing Fresnel, and turning rays back into unblurred
  `niche_lining` spiked side faces 5–8×. The patina keeps metalness in 0.64–0.95 and
  roughness in 0.17–0.50 over a mip-biased tile (`+0.55`), fades to the patina-darkened
  mean at distance, and deepens with slight bronze desaturation at higher `--window-metal`
  levels. `hardware_seen` anchors niche light to the room-facing irradiance at `p`
  (`room_irradiance(lp, -out_w)`), bounds the diffuse bounce to `1.45×` that anchor, adds
  sunlit-vs-shaded reveal and lace bounce from `light_dir`, and splits material roughness
  (for the room/niche skirt) from curvature-AA roughness (for suppressing sub-pixel pane
  glints) so thin 8 mm rods at 3–4 m keep their darker room reflections instead of glowing.
- The doors' handle is rebuilt after the user's concept ("Antique Brass Handle on Manor
  Door", local) for its design and the door specification's section 06 for its sizes
  (2026-12-01, task 135; `room_shell::door_handle`, `door_handle.goose`): a 250 × 38 mm
  escutcheon with arched ends and shoulder scallops, a raised half-round bead stepped down to its
  field, a stepped boss 34 mm across and 11 mm proud, a lever reaching 121 mm from the
  spindle on an axis 50 mm before the door's face (its neck bent out of the boss, two
  collars, a pear-shaped grip swelling to 24 mm with a softly oval section, a bead and a
  finial), domed screws at both ends, and a bit-key keyhole 78 mm under the spindle through
  a 22 × 35 mm oval surround into a cavity 2.8 mm deep, dark by its vertices' occlusion.
  What only shades is a relief map baked at startup below the stove's in its atlas
  (`handle_relief_block`): the anthemions at both ends, the rim's inner bead, the screws'
  slots, the surround's bead; its height rubs the brass's wear (the relief brighter, the
  slots darker). The metal is the windows' hardware's (`WINDOW_HARDWARE`, its wear in the
  fraction; the curtains' brass without the box window); Cycles reads the same relief from
  the export's `handle_relief.ppm` by the vertices' uv. About 4,100 triangles a handle: the
  shell's limit (`corner_map::MAX_TRIANGLES`) goes from 65,536 to 81,920, its triangles
  64,382 → 72,406. Replaces the lever of 2026-11-21 below: a box escutcheon of 35 × 220 mm
  and a bent tube with a ball in the curtains' brass.
- The library's maple geometry, its matching whole-maple shadow, and its wind (`--tree-draw
  all`, `--tree-grow whole`, `--tree-wind on`, candidate 5 plates growth, junctions, roots,
  and rebuilt Norway maple bark) all default on together in the light tuner so tree and
  shadow move in lockstep, while remaining off in the app (`render3d::tree_draw = TREE_OFF`,
  `render3d::tree_wind = false`) (2026-11-29, tasks 117 / 133; `tools/light_tune.goose`).
  The tuner's deprecated standalone shadow-tree and noise-leaves controls (`Shadow tree`,
  `Noise leaves`, `Leaves by`, `Shadow from`) are removed; the relevant shadow and wind
  controls (`Seed`, `Shadow blur`, `Leaf lets`, `Wind`) live in the `Tree` section. Replaces
  the light tuner's default-off switches above (`2026-11-23` and `2026-11-24`); pass
  `--tree-draw off` (or `--tree 0,11,70,1`) for tuner shots or Cycles comparisons without
  the maple.
- The game moves to the physical light in time (the user, 2026-12-08, task 147; not
  scheduled). The high tier goes first, the desktop look the light tuner is built for, and
  there `--light today` goes. The standard and phone tiers keep today's light for a while,
  and follow if the physical light's cost on them comes right. The game then draws the room
  as the tuner does, the maple's geometry with its shadow; the board view may hide it or draw
  it cheaper where little of it shows. So the tuner's defaults, and Cycles' reference with
  them, are the game's scene to come, not a look of their own. Until then the app keeps
  `render3d::tree_draw = TREE_OFF` (above).
- Autumn's physical camera uses neutral white balance (`1, 1, 1`), `-4.9 EV`, AgX look power
  `0.78`, neutral ceiling tint (`1.4, 0.35`), outside foliage reflectance scale `0.184`
  (`outside-exposure` ~0.45), sun-only bloom (`0.015, 16, 8, 0.65`), and turns off both
  `--adapt` and `--board-meter` by default (2026-11-30; `render3d::GRADES`,
  `tools/blender/app_camera.py`, `tools/light_tune.goose`). Replaces the `2026-11-27` warm
  grade (`-3.6 EV`, `white 1.1, 1, 0.85`, `power 0.9`), `--board-meter on`, and the
  `2026-11-29` 1/32-resolution bilateral local adaptation (`PHYSICAL_ADAPT` `share 0.75`).
  The warm grade plus baked amber ceiling tint double-tinted white surfaces (ceiling,
  curtains, chairs) orange; exposing for the dark room at `-3.6 EV` pushed the sunlit board
  into AgX's white-desaturation shoulder in wide/medium shots; and lighting the already-lit
  sRGB outside textures at `0.241 × sun` over-brightened the park while the 1/32-res
  bilateral upsample drew stepped halos along the blurred tree line. Default non-physical
  app look is unchanged. Page `build/notes/physical-look-cmp/index.html`.
- The board and pieces under `--light physical` (`PROPS_LIGHT`) calibrate their display-tuned
  albedos (`pow(albedo, 1.15) * 0.65`), use Lambertian diffuse (`props_look.y` wrap), drop the
  double-counted piece-side `bounce`, tighten `sharp_env` (`smoothstep(0.04, 0.20, a)`) so matte
  squares don't catch a window reflection veil, and re-enable `--board-meter on` by default with
  `BOARD_SHARE = 0.08..0.25`, `BOARD_KEY = 3.25`, and `board_weight`-blended AgX power (`0.78`
  to `1.0`) (2026-12-04; `src/render3d/shaders/board.goose`, `src/render3d/render3d.goose`,
  `tools/light_tune.goose`). Updates `--board-meter off` in the 2026-11-30 entry above: under
  the room's single physical sun and `-4.9 EV` / `power 0.78` grade, the sunlit board's
  old-lighting albedos read bleached (`81.9%, 62.2%, 47.2%` mean sRGB against the old renderer's
  `55.3%, 30.7%, 13.4%`); with these changes it reads `49.7%, 29.4%, 13.5%`, while wide room
  views (`room`, `table-window`) keep `board_weight = 0` and unchanged room lighting, and the
  non-physical renderer is pixel-identical.
- **Two-tile furniture shadow atlas and analytic bookcase/stove direct-sun shadows**
  (2026-12-07, task 141; `src/render3d/render3d.goose`, `render3d_gpu.goose`,
  `src/ngfx/render3d_ngfx.goose`, `shaders/table.goose`, `shaders/room.goose`):
  `table_map` is expanded from a single `2048 × 1024` tile to a 2-tile `2048 × 2048`
  `DEPTH16` atlas (8 MB, +4 MB room-only), rendering games table + medallion chairs in the
  top half and the sitting group in the bottom half in one depth pass (redrawn only on
  sun/furniture change, 0 ms/frame at rest). `TABLE_MAP_REACH` is widened from 122 (~4 m)
  to 215 (~7 m) so low-sun chair shadows do not clip, `SUN_CUTS` grows from 8 to 10 so
  open sunlit floor outside both furniture strips stays on `FLOOR_NO_TABLE`, `open_case_shade`
  adds stepped exterior box shadows via `glazed_chord` (`box_chord` since task 143), and
  `stove_shade` adds an analytic
  chamfered-prism shadow matching `room_light::meets_stove` (now the stove's blocker in
  `make_blockers`) (`case_shade` is skipped on
  `FLOOR_SHADE` and `open_case_shade`/`stove_shade` on `ROOM_SILL`).
  Rejected: stretching one shadow map across the whole 9 × 7 m room (would degrade texels
  from 2–3 mm to 5–10 mm, hurt thin chair legs and self-shadowing, lose `FLOOR_NO_TABLE`
  on open sunlit floor, and require splitting `g.room_vb` so the window wall and ceiling
  don't shadow the room).
- **Prebaked static interior shadow map replacing `contact_lit` and desktop `case_shade`**
  (2026-12-07, task 142; `src/render3d/render3d.goose`, `render3d_gpu.goose`,
  `src/ngfx/render3d_ngfx.goose`, `shaders/room.goose`): replaces screen-space
  `contact_lit` and desktop analytic `case_shade` (`open_case_shade`, `glazed_shade`,
  `stove_shade` from task 141) with a dedicated 4096 × 4096 `DEPTH16` static interior
  shadow map (`render3d::shell_map`, 32 MB, desktop tier only via `g.room_ssao`, redrawn
  only on sun/shell change, 0 ms/frame at rest). A static caster index range appended to
  `g.room_ib` (`shell_shadow_first`, `shell_shadow_count`) renders interior walls,
  wainscot, doors, architraves, panel mouldings, brass handles, open/glazed bookcases, and
  tiled stove while excluding the floor, window sills, window wall (`py >= 6.80 m`), and
  ceiling/cornice (`pz >= 3.72 m`). Bound as `shell_depth` in `pre_place`'s former slot
  (0 extra bindings) and sampled only where `open * kept > 0` (skipped on `ROOM_SILL` and
  `FLOOR_SHADE`), it eliminates half-res `contact_lit` stair-stepping, moulding stipple,
  and handle shadow holes while recovering `ROOM_FRAG` register pressure (−2.00 ms in 4K
  `corner`, −2.15 ms in 4K `room`, −4.05 ms in 5K `room`). Phone tier (`NO_SSAO`) and
  mirror passes keep analytic `case_shade` at 0 MB extra memory. Updates the 2026-12-07
  task 141 entry for desktop interior casters while keeping `table_map` unchanged for
  furniture.
- **The windows' shutters in the corners' map and the static interior shadow map**
  (2026-12-08, task 149; `model3d::corner_map`, `shell_mesh`, `render3d::shell_map`,
  `shaders/room.goose`; `build/notes/niche-shadows/`): measured first against Cycles at the
  ajar pair's close-up, both stacks, the middle niche, the room, the corner and the menu
  view, at the default sun and with it ±35° across the wall at 25°. Missing, and now there:
  the shutters' contact shade on the sill and in the wedge behind the pair ajar (a box a
  pair in the corners' map, its faces' form factor, baked once with the mesh: +130 ms on
  the Mac's 420 ms bake, 0 ms a frame, no memory), and their sun shadows (every pair's
  triangles among the shell map's casters, the map's depth range to plan y 7.40 m, the
  sills sampling the map: with the sun turned 35° the reveal behind the ajar leaf and the
  2 cm strip in front of the folded stack, sunlit before, are shaded as Cycles shades
  them). The phone tier keeps no map and gains nothing but the corners' shade; the 4K
  `menu`, `corner` and `room` frames are unchanged. Left as they were, since they already
  match: the casements' and the mouldings' sun shadows (`casement()`'s analytic rails step
  as Cycles' do; the map adds nothing at the moulding's scale), the sills' sun patches and
  task 142's wainscot. The ajar leaf moves a sun patch's side edge on the floor by a pixel
  at 1200 × 800, inside Cycles' softer penumbra. Replaces task 142's leaving the whole
  window wall out of the casters, and the shutters entry's (2026-11-21) "the sun's shader
  test (`shell_open`) still sees the whole niche" for the desktop tier. Rejected: the
  screen's occlusion back on the shutters' faces (it crawled, 2026-11-24), the ajar pair
  alone as casters (loses the folded stack's strip at −35°), and a separate niche map
  (memory on a tier that has the shell map already). Not fixed here: the niche's casements
  and linings read about half Cycles' indirect light, and the panels' shaded faces turn
  cyan under a raking sun (both on the page, for their own tasks).
  After the user's review of the ajar crops (the same day): the charts within 12 mm of a
  shutter box take 5 mm texels (`corner_map::SHUTTER_TEXEL`), which ends the sill's
  stepping under the turned foot and gives the contact line under its front edge (+76
  atlas rows, 0.3 MB on every tier, the bake 550 → 650 ms; a 10 cm margin took in the
  wall's face too, +351 rows). The window wall's brass takes the corners' shade, the
  shutters' boxes with it, in its vertices' `ao`, its mean over the six axes (along the
  vertex normal the crémone's guide banded by facet); SSAO stays off it and no brass
  enters the atlas. Kept the `2 * plane_hides(far)` weight: the bare form factor faded
  near reach, as `box_hides` fades, darkened the open sill by the foot to 0.92 of the sill
  beyond (Cycles 1.01, kept 0.95) and left the wedge's gradient where it was. Rejected:
  supersampling the shutters' term (the 5 mm texels already read smooth at 300%).
- **Furniture in the room's bake as one static blocker list, and the glazed case in the
  walls' reflections** (2026-12-07, task 143; `src/model3d/room_light.goose`,
  `src/render3d/render3d.goose`, `shaders/room.goose`, `tools/light_tune.goose`): under the
  physical light, `room_light::make_blockers` builds once per bake, from `room_shell`'s and
  the furniture's own constants, a fixed list of convex blockers (at most 20 plane sets in 8
  pieces): the stove (replacing `meets_stove`), the glazed case's base, upper case and
  cornice, the two open bookcases on the hall wall, and the sitting group's seats, backs and
  table. They hide the window's sky from the probes, the cells' bounce from each other and
  the probes, and the sun's rays. Each test first masks the pieces by which sides of their
  boxes its two ends lie on (7 bits a piece, cached for every probe, cell and patch), so
  most rays test no piece at all. The bake goes from about 545 ms to 580–610 ms on the Mac
  (`--light physical --season autumn --woods ours`). A probe inside the glazed case moves
  1 cm past its nearest face, so the wall behind reads the 9.5 cm gap's light, not the case's
  inside; the stove's and the open bookcases' blocks let a point inside see out (their tiles
  and books are lit as before). The sitting group shades the cells and the sun but not the
  probes, as its pieces already take their own occlusion baked per vertex; with it in the
  probes the armchairs' seats went dark twice over. The camera's meter leaves out the cells
  the furniture hides from the room's middle: about ten of them near black (under the case,
  behind the settee) took the log-average down 24% and brightened every view. In
  `ROOM_FRAG`'s desktop physical tier (`REFL_MAP`), a reflection toward the window wall that
  runs through the glazed case's three boxes (`glazed_between`, gated on the case being in
  and a range check) hands that share of the lobe, soft over the lobe's width, to the map at
  the case's face, never brighter than what it replaces; the gold print's gleam beside the
  case is gone. Frame time at 4K: case view 27.90 → 27.95 ms, corner 30.0 → 30.7 ms and 30.8
  → 31.65 in the undisturbed rounds (the Mac was busy: other rounds ran 37 to 85 ms or gave
  no figure), and the bake alone without the shader test times the same as both (32.4
  against 32.2, 30.85 against 30.7), so the test costs nothing measurable; room 28.5 → 27.65
  (noise). The phone tier and `room_fixed` are unchanged; ngfx takes the bake as gfx does
  and the reflection test with its reflection map (task 131's step 5). The sun's analytic
  `glazed_chord` and the new test share one `box_chord`. `--furniture-shade off` leaves the
  furniture out of the bake. Rejected: a `meets_<piece>` function per piece (the list grows
  with the room); per-probe visibility baked into a texture for the reflections (memory and
  a bake pass for one case's shade, where three box tests run only in the case's range);
  testing every blocker on every ray without the side masks (+225 ms a bake); and the open
  bookcases and the sitting group in the reflection test (their shelves are open and the
  suite stands low, away from the walls' grazing view of the windows).
- **The sitting group in the corners' map and in the walls' reflection test** (2026-12-08,
  task 148; `src/model3d/sitting_group.goose`, `corner_map.goose`, `room_light.goose`,
  `src/render3d/render3d.goose`, `shaders/room.goose`): the suite's boxes live in one table,
  `mesh::suite_boxes()` (each piece's seat with its arms and its backrest, the sofa table's top
  and, for the corners' map alone, its X-stretcher weighed 0.3), placed from its plan places
  and turns; the light's bake takes the solid ones as before (unchanged). Where the chairs
  stand, `corner_map` shades the shell's texels within its 0.4 m reach of the suite by each
  box's faces in the box's own frame, a face square to the surface as `plane_hides`, one
  facing it as a facing plane's share within the reach, both by the share of the face seen:
  the panelling behind the settee and beside the right armchair and the parquet round the
  suite take the contact shade Cycles shows, the probes still leaving the suite out. The map
  bakes in about 444 ms instead of 416 on the Mac. In `ROOM_FRAG`'s physical desktop tier
  `suite_between` tests a reflection toward the window wall against one box round the group,
  then the settee's two boxes and each armchair's two turned into its frame, as
  `glazed_between` does the glazed case's; the window's gleam behind the right armchair and
  past the settee's ends goes. Frame time at 4K: room 26.05 → 25.52 ms, corner 29.90 → 29.75
  (noise). This replaces the 2026-12-07 entry's rejection of the sitting group in the
  reflection test: from beside the suite the wainscot's grazing view of the windows does pass
  through it. The shader's numbers are checked against the table by
  `test/model3d/suite.goose`. Rejected: the sofa table's top in the reflection test (it stands
  in the room's middle, away from the walls) and its legs as boxes (thin; the stretcher's slab
  stands for them).
- **The stove throws back the sun it stops** (2026-12-08, task 147;
  `src/model3d/room_light.goose`): under the physical light a sun ray that the stove's
  blocker stops no longer goes out of the bake. `room_light::stove_met` finds the face it
  enters by, and `sun_patches` makes the stove's sunlit tiles patches (`STOVE_BIN0`: 9 ways,
  the plan's 8 and up, by `WALL_BINS_H` bands of height, at the glaze's `STOVE_ALBEDO`, 1 cm
  off the face) and, for the bounce, a cell a way (`STOVE_FACE_C0`: where the sun meets that
  way by power, the area it lights, set each bake, a hole where none). On the autumn
  afternoon the stove stopped about 19% of the sun in the room and threw none back; the
  probes at the left armchair saw its sunlit end at half of Cycles' (0.50) and their front
  at 0.69 of Cycles' panorama with the suite hidden from its camera, 0.84 now, the right
  armchair's 0.77 now 0.78. The room's level rises about 8% (tile medians, light over
  Cycles': room 0.93 → 1.06, hall 0.89 → 0.96, side 0.93 → 0.98, suite 0.97 → 1.02) and
  the camera's meter with it (EV 1.62 → 1.37). This replaces the 2026-12-07 entry's
  stove that only stops the sun's rays. Rejected: the stove's thrown light in the stove
  and hall walls' cells beside it (the cells' normal and place were wrong, and the wall
  beside the stove glowed in the meter), and leaving it out of the bounce (the probes' up
  faces stayed at 0.72 of Cycles').
- **The furniture's polish keeps the coat's sharpness on bevels** (2026-12-08, task 151,
  `TABLE_FRAG`): where the mesh's own normal turns across a pixel (the tables' rims, the urn,
  the legs, the chairs' frames) the polish sees the room's box (`props_seen_at`) at the coat's
  own roughness, and the windows in it are softened by the pixel's footprint on the window
  wall (`dFdx` and `dFdy` of the reflected ray, each axis apart) in place of the lobe widened by
  the normal's turn. The widened lobe had faded the sharp view out (`sharp` 0 to 0.4) on the
  one or two pixels of each bevel and blurred the windows there. The top and the carving keep
  their relief's widening. The chairs no longer take the games table's rim wear, which a
  height test gave every chair part above the table's top. On the sofa table's far rim the
  window's highlight rose from 0.089 to 0.100 of the window's own light (Cycles 0.217); the
  games table's rims and urn moved by a level or less. Rejected: the window seen crisp (0.121,
  but the rim's line broke into dashes on a 2 mm walk, its peaks' change frame to frame 0.62 to
  1.03 levels), the footprint taken alike in both axes (0.094), the Fresnel term at the coat's
  own roughness too (0.108, more flicker on the front's bevels), and the games table's edge
  without its wear (its bevels 1.4 levels brighter at the 95th percentile against Cycles' 39
  more). The rest of the gap was the light the window gave: `props_seen_at` showed each window
  as one mean colour (`lace_light`), where Cycles' rim sees the sky over the tree line.
  Under the physical light (`shaders::TABLE_VIEW_OUT`, the HDR tiers' table pipelines) the
  turned parts now see the view out by direction in the windows (`outside_map`, toward the
  glass's nearest point inside the opening, through both panes' Fresnel), as the walls'
  `refl_wall` does; the top and the carving keep the mean. Measured over the left window's
  left pane, the sofa rim's peak went from 0.083 to 0.167 of it (Cycles 0.159). Under the
  games table's top, its own top hides those windows (`under_top` along r), or the frieze's
  foot showed a dotted line of them. Rejected: the room's reflection map (`refl_map`) for
  the walls seen (from its probe the sunlit floor and furniture stand before them: the
  chairs' arm volutes lit up where Cycles shows them dark) and at the glass (the rim's peak
  unchanged); the window's share of the footprint as `refl_wall`'s overlap (with the walls'
  light it let through, the silhouettes' wide footprints lit a dotted line). ngfx has no
  outside map and keeps the mean.
- **The sun's visibility is drawn in a pass of its own** (2026-12-09, task 155,
  `render3d_gpu::sun_vis_pass`, `shaders::SUN_VIS_PASS`, `SUN_VIS`; on in the light tuner and
  the app's standard and high tiers, `--sun-vis off` turning it off): the room's opaque groups, the floor's
  pieces and the table are drawn first with shaders that trace only the sun, writing the share
  that reaches each pixel (open times kept) into a full-size R16F target, and the HDR pass's
  shaders of the same surfaces read it at their pixel in place of the trace. The trace (the
  windows, the window's map, the table's map, the shell's map) held registers the whole uber-
  shader paid for: the main pass's room groups and props then hold fewer. At 2318 × 1932, two rounds
  alternated: the corner view 17.95 to 11.55 ms, the glazed case 13.95 to 9.5, a chair 7.85 to
  6.75, straight down 10.45 to 7.7; the corner 28.05 to 19.15 at 3840 × 2160. With the niches'
  map on as well, 10.8, 8.95, 6.6, 7.65 and 17.9. The pass costs 0.5 to 1 ms at 2318 × 1932 and
  1.75 at 3840 × 2160; its target 9 MB at 2318 × 1932, 16.6 MB at 3840 × 2160. The shots: about
  1 level in the sun's patches (fp16 against fp32), and single pixels along the floor's pieces'
  edges and at silhouettes where the two passes' surfaces differ (straight down up to 23
  levels, 158 over 8; the corner 25, 28 over 8; the other views none over 8), nothing that
  crawls with a 1 cm move or the wind. Gated on SMAA (a pixel's one read is wrong on a
  multisampled edge), the props' light, the probe volumes and the table shown (its map makes
  open times kept the only way the shaders use the two). Replaces the trace inline in those
  shaders; the faces that never take the sun drawn first without its terms (`--sunless`, no
  slower off once the pass is on, so retired with their depth-tie ordering) and the props cut
  by shade (`--props-runs`, its trace now one fetch). Rejected: a G-buffer prepass with
  positions and a surface tag, shaded once in a full-screen pass (RGBA16F positions are about
  4 mm at 9 m, coarser than the shell map's 2 to 2.7 mm texels and its 6 cm bias, and RGBA32F
  at full size is 72 MB; drawing the geometry again keeps each surface's own rules with no tag);
  RG16F to keep open and kept apart for the table-map-less case (the gate covers it); a read per
  sample for MSAA. The phone's tier has no HDR pass and keeps the trace; the standard tier's
  waits for a timing on a tablet. ngfx draws the same pass.
- **The box's two faces in a loop** (2026-12-09, task 158): `room_seen_parts` inlined
  `box_face_seen`, the box's sun through the windows with it, twice (the face met, then the next
  one at a corner), and the compiler overlapped the copies: the books' pipeline spilled 448 bytes,
  the brass 624, the stove 224. Drawn once in a loop of two faces, they spill 64 to 176 bytes; the
  floor's and the props' are unchanged. The case view went 18.40 to 16.85 ms at 4K; the room and
  corner views stayed within noise. The shots: a few pixels on the brass's rims round differently
  (the door handle: 6 pixels over 8 levels, up to 14). Tried and rejected: splitting the books'
  pipeline by material, the gilt's spines with the sharp box and the rest without it. It timed
  the same as the loop alone, and only moved edge pixels between spines (as any cut of a draw
  does, `agents/perf.md`). Also rejected: the gilt's sharp box worked out first, while little
  else is live (no gain once the loop is in); the gilt without the box's sun or without the second
  face (each ends the spill, but the glints change: the close-up case up to 109 and 62 levels).
- **The books' gilt sees the room's baked reflection** (2026-12-10, task 161; the user approved
  the fixed map as the gilt's default; `shaders::GILT_MAP`, `render3d::books_gilt_map`, on; the
  light tuner's `--books-gilt sharp` and `wide` still select the others): under the physical light
  the gilt reads `refl_seen`, as the stove's cream glaze since task 156, in a books' pipeline
  without `SHARP_BOX`, the rest of the book the room's wide light, with the stove's horizon fade
  on the specular occlusion. Where the glazed case's warm glints came from was measured: the
  sharp box's sun lit every sun-facing face of the box with the shade's floor, `1 - room.y` (10 to
  15%) of the full sun, a light the room's own surfaces don't have under the physical light
  (`shade_fill` 0; the floor's entry below). The sun the room has, its patches and the sun on the
  books, the map holds: the hall case's glints are the same. No sun term in the map's bake was
  needed. The map's first gilt was dull, one flat brown toward the window wall, because
  `glazed_between` took the case as standing before the gilt (the next entry); with that fixed,
  the glazed close-up's gilt reads mean 44.6 levels, p95 75.1 (the sharp box without its floor
  42.5 and 71.6), across a spine 14–79 levels against the dull map's 14–45. Against the old sharp
  box at 3840 × 2160 (pixels over 8, largest): the glazed close-up's gilt 67,082 up to 61, the hall
  case's close-up 7,370 up to 79, the case view 71.6k and the room 22.7k with the next entry's.
  The map alone was 0.3 ms faster than the box in the case view (16.70 to 16.40 ms at 4K).
  Replaces the gilt's sharp box (`SHARP_BOX` in the metals' and then the books' pipeline, the
  2026-11-22 room groups' entry, kept by the 2026-12-09 entry on the box's two faces in a loop)
  and the two proposals of 2026-12-09 (task 161's rounds 1 and 2). ngfx draws the books with the
  metals' pipeline and no room's reflection: unchanged. Rejected: the box's warm glints kept (they
  need the shade's floor back, which the room doesn't have), `--books-gilt wide` (its glints dimmer).
- **A point inside its own occluder looks out of it in the room's reflection** (2026-12-10, task
  161; the user approved the fix wherever it makes sense; `own_box` in `glazed_between`, and
  `refl_wall`): every surface that reads `refl_look` was surveyed with a debug build that marks a
  pixel whose lookup started inside an occluder or past the room's box. Two cases hit:
  - The glazed case's own surfaces: its shelves' fronts, its inner and outer wood, the base's
    doors (2 cm inside the ledge's lip box), the cornice's face and the gilt. From inside a box of
    the case the chord starts at once (`enter` 0), so every direction toward the window wall read
    the map at the point itself, the case seen from the probe. Now a box that holds the point is
    left out where the line leaves through its front (the doors, the upper case's glass), soft
    over the lobe's width at the front's edges; where it leaves through a side, the back, or a top
    or bottom board the box stays (the case's own wood), and the case's other boxes hide the room
    as before. The shelves' fronts and the doors catch the window wall's light (glazed close-up,
    not the gilt: 75.6k pixels over 8, up to 43 levels, at 3840 × 2160; a low view of the base 36k,
    up to 86, at 1920 × 1080).
  - The window niches' own surfaces: the reveals, the shutters and the casements past the wall's
    face. From there the room's box is behind the line (`t` 0, the map at the point itself) and
    `refl_wall` worked the niche out from where the line had crossed the face behind the point,
    with negative lobe widths. Now a point past the face is in its niche from the start: the
    glass's outline alone bounds the view out, the rest meets the lining, and past the inner
    glass the line meets the glass at once (its view out along the line). The reveals darken a
    little and the shutters lighten by about 5 levels (the menu view at 1920 × 1080: 14k pixels
    over 8, up to 77 levels, on the niches).
  Not hit: the wainscot and the paper next to and behind the case (behind it they keep its
  shade), the hall cases and their books, the stove, the floor (its taps leave the occluders
  out), the sitting group (no room surface stands in its boxes), the table and the chairs (their
  own reflection, not the map). The hall door's reveal hits in a few hundred pixels (lines) and is
  left: the room's box ends at the door's face and nothing past it is modelled, so the map at the
  point (its own reveal) is the nearest stand-in. The phone's tier and ngfx have no room's
  reflection: unchanged. This replaces, for these two cases, the 2026-12-07 entry's test as it
  was (a point inside the case was its own occluder) and round 2's skip under `GILT_MAP` alone.
  With the gilt's map, at 4K: the case view 16.83 to 17.57 ms, the corner 17.43 to 18.07, steady
  to ±0.2 ms on a GPU not quiet; likely the shared walls' and paint's code, left for the room's
  later remeasure (task 161).
- The sharp box's sun keeps the shade's floor only where the room keeps one (2026-12-09, task
  161, round 2; the user agreed the 10% floor should go): `box_sun` lights the box's shadowed
  faces with `1 - room.y` of the sun only while `render3d::shade_fill` is over 0, so under the
  physical light the box is as dark there as the room draws it, and the non-physical light keeps
  its fill. It replaces the box's floor everywhere. The glazed case's gilt (sharp) loses its warm
  glints (75k pixels over 8 levels in its close-up); the brass, the cream stove glaze and the
  floor with its map don't change; the old and new stove glazes lose some sheen on their shaded
  faces (a close-up: 200k pixels over 8, up to 111 levels), the floor on the box (`--refl off`)
  a little (382 over 8).
- Android's phones and tablets leave out the pieces' finest figure (2026-12-08, task 114):
  the turned wood's fibres, streaks, and pores (four of its ten noise lookups) and the black
  marble's finer veins (a second cell search), in the lit shader's variants without
  `SHADOW_MANY`; desktops and iOS keep them. The turned wood had taken the Galaxy Tab A11+'s
  3D board from about 9.5 to 17.7 ms a frame; without them it draws in 14.4 ms
  (landscape, `--bench`), winter's stones 12.3 → 11.7. The rings, the broad figure, the
  end grain, and the varnish stay; at playing size the tablet's screenshots differ by at
  most 14 of 255, and zoomed in the maple and walnut faces lose a fine streaky texture.
  Rejected for now: baking each piece's figure at prepare (no look cost, more memory and
  a longer prepare), Classic pieces by default on slow devices.
- The turned wood's fine figure comes from a noise texture on every platform
  (2026-12-10, task 163), replacing the wood's part of the 2026-12-08 cut above: its four
  `noise3` calls read one 128 × 64 × 32 R8 texture of random lattice bytes (256 KB, made at
  setup), the fraction smoothstepped before one trilinear fetch, the same value noise, so
  Android draws the full figure again. The Pixel 7a's wood board, portrait, 300 frames
  twice each: waited P50 12.9 and 13.2 ms against the cut's 13.6 and 13.9, 60 fps and none
  dropped either way; the Mac at 4K 5.00 → 4.63 ms. The black marble's finer veins stay out
  on Android: their cell edges would need about 100 texels a cell. Rejected: baking each
  piece's figure at prepare (10 to 130 MB), and the cut on every platform (the walnut loses
  its grain at 4K playing size, `build/notes/wood-cut/`). The Tab A11+ is not yet timed.
- Open: at rest the tablet's 3D board spends about 2.7 ms CPU a wakeup against the flat
  board's 0.3 (task 042).

### Oak texture sampling

- Keep the room's floor and panelling normals in RGBA8 (2026-11-23, task 107).
  Both renderers can bake and sample RG8, and the oak shaders read just the two
  tangent components. RG8 saved 21.33 MiB across the full-resolution fields and
  matched the original image within repeat-run noise. The warmed Mac runs showed
  no repeatable frame-time gain, so the bake retains its existing format.

- Use 8× anisotropy for the floor and wall oak (2026-11-23, task 107). At 4×,
  grazing views lose some grain detail and differ beyond repeat-run noise.
  `--oak-aniso-4` lets the light tuner preview both fields at 4×.

- Use the projected pixel footprint for the floor's oak mips (2026-11-23, task
  107). The shader rotates the room gradients into each plank's frame and scales
  them by the sampled field size. The sampler uses those gradients without a bias.
  A coarser mip bias would blur detail within that footprint.
- Compare offline block compression as a separate trial (2026-11-23, task 107).
  The oak bake uses fixed fields and can export all mip levels. The color map needs
  sRGB filtering and the roughness in alpha. The sampled normal components need
  linear encoding. A GPU encoder would also add work when the room opens.

- **The glazed case's patina, middle tone** (2026-12-10, task 159; `render3d::case_patina`,
  `case_patina_shape`, `case_frame`, `case_stain`, `case_grime`, `case_grain`). The defaults
  are `--case-frame 0.4,0.45,0.5,0 --case-stain 0.5,0.25,0.6,0 --case-grime 0.9,0.02,0.6,0
  --case-grain 1,0.5,1,0 --case-patina 0.4,0.03,0,0 --case-patina-shape 0.3,0,0.12,0`, the
  user's choice of round 2's middle tone. Rejected: the target tone (0.8 stops), which was
  borderline overdoing it, the reference image being in a clearly more lit-up room. Replaces
  the earlier entries that left the patina and the second pass off in the app (zero values
  still give that look). The corners' map is RG8 (9.7 MB against 4.9) wherever the mahogany is
  drawn, every tier including the phone's, which reads the same shader; R8 where it isn't
  (`glazed_wood` other than 2).
- **The glazed case's mahogany calmer, take 2** (2026-12-10; `render3d::case_wood`,
  `case_figure`, `case_grain`, `case_colours`; `build/notes/case-tone/`). The case was overdone
  for its dark corner: the references the earlier rounds matched were of a lighter room. The
  defaults are take 2 of that page: the turned leaf at about half its contrast (`--case-wood
  1.75,1.5,0.25,0.36 --case-figure 0.25,0.03,1,0.85 --case-grain 1,0.25,1,0`) with the
  colours from before task 157 (`--case-dark 0.022,0.0054,0.003 --case-mid 0.112,0.0265,0.0122
  --case-light 0.27,0.072,0.0295`). This replaces the 2026-12-09 task 157 entry's palette and
  its turned leaf's strength (`--case-wood 3.5,1.5,0.25,0.36 --case-figure 0.5,0.05,1,0.85`),
  and the patina entry's flames (`--case-grain 1,0.5,1,0`); those values stay behind the
  flags. Kept: the turned leaf itself, task 157's glass and spines, the patina at its middle
  tone. Chosen over take 1 (the same leaf with task 157's colours) and over the upright leaf
  with all the old values.
- **The glazed case's glass: the lace once, the niches in depth** (2026-12-10;
  `case_past_lace`, `case_niche` in `shaders::ROOM_FRAG`; `build/notes/case-tone/`). Replaces
  two parts of the 2026-12-08 task 146 entry's way of reflecting the windows. The lace's sunlit
  blobs showed twice: the room's reflection read at the window wall's plane holds the lace as
  the map's probe sees it, and the lace term adds it again where the reflected ray crosses it.
  Now, where the probe's line to that wall point crosses a panel, the map is read at the point
  mirrored about the panel's outer edge, the wall beside the cloth; no lookup more. And the
  windows looked flat in the wall, their casements' sunlit edges thin bright lines: a ray
  entering a window's face now meets the folded shutters, the reveal, the sill or the head,
  lit from what the glass has (the outside's grid in three taps straight out, the map's
  roughest level toward the room, the sun past both casements), else the casements at the
  inner glass, their members lit by the room through the niche's mouth, the view out between
  them. Rejected: reading the map at the casements' plane, which the probe sees through the
  lace for most of the nearest window; the map drawn a second time without the lace, 11 MB
  more; and the lace's cover in the map's alpha, which the room's pipelines' blending can't
  give. Checked against a camera on the glass along the reflected ray, the reflection shown
  unattenuated: the shutters' face measures sRGB 153, 142, 128 there; one tap of the grid
  straight out at 15° read 215, 205, 190, the three taps (-30°, 0°, 45°, weighted 0.2, 0.6, 0.2
  as a vertical face's cosine shares the sky, the horizon and the ground) 141, 111, 91.
- **The glazed case's glass: the lace met at its folds** (2026-12-10; `case_lace` in
  `shaders::ROOM_FRAG`; `build/notes/lace-refl/`). Replaces the lace term of the entry above
  and of task 146's: the cloth read from the room's map where the reflected ray crosses one
  plane, over 0.59 of what is behind. The user saw that lace flat, without the casements'
  sun shadow the lace seen straight shows. The map holds both, as its probe in the room's
  middle sees them, but at that read they are a dim blur: with the reflection shown
  unattenuated the lace was the view out at 0.59 with a faint brown wash, no pattern, no
  folds, no shadow (a camera on the glass along the reflected ray shows all three). Now the
  glass meets the panel's folds itself: the line is stepped through their depth a quarter fold
  at a time (4 to 16 steps) against curtains.goose's fold shape (six folds holding 1.2 m of
  cloth across `lace_edges`, each its own depth, the phase wandering over the drop; not the
  gather at the tie), the crossing taken between two steps. There the lace is lit as its own
  shader lights it: the sun through the casements and the trees (`window_open` from the
  lace's plane, so not the flat sheet's own shadow) on the fold's facing, the cloth's means on
  its two sides (`physical`, `lace_back`), a crest taking 0.3 more of the room's side and a
  valley 0.3 less; its cover from the lace's mask at the pixel's footprint, wider across the
  gathered folds, denser on their flanks. Cost, only on rays toward a panel: the steps' fold
  sums (a sine and a few hashes each), one mask lookup, one `window_open`; one map lookup
  fewer. Rejected: the shadow alone computed at the old plane (the folds stay flat, which the
  user called the worse fault); the map at a finer level (its probe's view is from the other
  side of the room, so it still lands on one plane). Not timed; the scene is rebenched later.
  Its light at 0.15 (`CASE_LACE_LEVEL`, the same day): the user found the reflected lace an
  almost opaque cream sheet, more visible than the window. Nothing the rest of the
  reflection takes was skipped (the same units, Fresnel and mix; lit as the lace's own
  shader), but with the reflection at 0.12, near linear, the sunlit cloth measured 0.219
  against the reflected window's sunlit niche paint 0.038 and the view out 0.013 (the user's
  view), and 0.362 against the window's 0.214 where the sun is behind it. At 0.15 it is
  0.038 and 0.205: no brighter than the window in either view.
- **The glazed case's glass: the windows' outer opening** (2026-12-10; `case_niche`'s
  `CASE_OUTER`). Past the casements a reflected ray now meets the outer opening's reveal, 1.1 m
  wide at 0.65 m into the 0.8 m wall, where it heads past its edge: the step's face or the
  reveal, lit as the niche's lining, in place of the view out, so the glass no longer shows a
  sun or sky the reveal hides. `test/model3d/glazed` checks the numbers against the model.
- **The glazed case's view out: from the case, with the 3D trees and the real sun**
  (2026-12-10, task 162; `render3d::outside_pano`, `case_maple`, `shaders::OUTSIDE_PANO`).
  Replaces the 2026-12-08 entry's choice that the 3D oak and maple stay out of the panorama
  and its sun, the sky's disc held to `MIRROR_PEAK` 16 as the floor's mirror keeps it. The
  user saw the woods in the case's reflection nearer and bigger than outside: the panorama
  was right, but the windows the case shows look out 40° to 60° off straight, onto the
  right-hand wood's near edge, while the room's own view is mostly the maple and the oak,
  which the panorama lacked.
  - The panorama is drawn from the middle of the case's glass, not the room's probe, so
    what stands near the house slides least across the glass. It draws the 3D oak and its
    mound as the main view does, by the tree card's pipelines; the oak's far leaves keep
    their cover at the panorama's size (`TREE_FAR_LEAVES`).
  - The maple is a layer of its own, baked once from the glass toward it (1024², 11 MB) and
    met on a vertical plane through its crown parallel to the window wall: drawn into the
    direction map it would stand at the wrong distance and slide wrongly across the glass.
  - The panorama leaves the sun's disc out and keeps its halo, uncapped, and holds the open
    sky as its alpha. The glass draws the disc with the view out's own lines, uncapped,
    times the panorama's open sky there and under the maple's cover, then through what the
    view out already passes: the windows' panes and the glass's Fresnel. In the panorama's
    512 texels the disc would be two texels across, and a cap held it far below the sun's
    light; now it matches the sun seen straight in size and colour, 0.11 of its light where
    the case's line out crosses the lace.
  - Rejected: the 3D trees drawn into the direction map (the maple at the wrong place); a
    larger panorama for the disc; a disc kept in the panorama with its cap raised. The
    desktop tier under the physical light only; the phone tier and ngfx are unchanged.

## When a frame reaches the screen

goose_gfx records a frame and its blit into the window's image in one command buffer.
Submitting the frame before the wait and the blit apart was worse: the window has 3
surfaces and the compositor holds two, so the blit waited for one and the frame for the
blit.

## Frames and battery

- A drop that leaves a piece waiting draws the frame after too (2026-11-08): a puzzle's
  next stayed dim on the Pixel 7a.
- A high mode that draws all the time (the user, 2026-11-20; planned in the epic 107, not
  built): the wind in the window's pattern, dust in the beam, and the clock's seconds hand
  move continuously, so every frame draws. It is the high render tier's: on by default
  on desktops; on laptops and tablets while on mains power, back to drawing on change on
  battery; a setting forces it on or off. In the game the clock ticks and the window's
  pattern sways only gently, its dapple kept off the squares; the full wind and the dust
  stay on the home screen and menus. Drawing on change (below) stays the default
  everywhere else and the only mode on phones. Rejected: the high mode by device alone
  (a plugged-in tablet could afford it) and a setting alone (desktops would start
  still).
- A running clock has its own wake timer (2026-11-08): without it the tablet drew the
  clock 6 ms later each second and skipped a second every two and a half minutes.
- goose_gfx `d02b2b40` (2026-12-08, task 114), from `6fbd1c1f`: a drawn frame that got
  no image is tried again at each wakeup of the idle wait, not dropped; the idle wait
  happens only with `WAIT_WHEN_IDLE`, and `delta_time()` leaves out just the wait's own
  time; window events count only for gfx's own window; the window is raised as it opens
  (SDL on macOS 14+ opened it unfocused); Android's poll sentinel is turned off after
  video starts, as `close()` resets it. `PipelineDesc.alpha_to_coverage` and
  `samples_supported` are there, unused. The gamepad's idle wait, `frame()` ending on a
  lost device, `WINDOW_ONLY`, and the MSAA resolve without storing samples were in
  `6fbd1c1f` already.
