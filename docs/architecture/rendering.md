# Rendering

How the app draws: the GPU side, the UI layer, the look of each screen, and what a frame
costs. The values here are what the code does; the reasons are in
[decisions](../decisions/rendering.md), and each screen's prototype in
[`prototypes/`](../../prototypes/README.md).

## Drawing

NoGraphicsAPI's ideas, inside SDL_GPU:

- **Vertex pulling.** All pieces are one instanced draw; the vertex shader reads a storage
  buffer of `{pos, kind, color, lift, glow}`, so there is no vertex layout. The board is
  one pass, the squares worked out in the shader.
- **One upload a frame.** A frame's per-draw data goes into one buffer region per frame in
  flight.
- **SDF shapes.** Pieces, highlights, rounded panels, icons, and their soft shadows are
  signed-distance shapes in fragment shaders: crisp at any resolution, no textures.
- **One screen, no depth.** A frame draws into goose_gfx's screen, an RGBA8 texture the
  window's size that `frame()` blits into the swapchain. Nothing tests depth, so the pass
  has no depth target (`gfx::begin_pass` with `Texture { 0 }`). On Android the fork's gfx
  makes the screen's depth only when asked and never cycles the screen
  (`screen-without-depth`, [findings](../goose-findings.md); [GPU memory](#gpu-memory)).
- **The 3D board** reuses the game state and the flat board's draw lists, with a camera
  and lit meshes in place of the 2D pieces ([Board and pieces](#board-and-pieces)).
- **The 3D shaders** are GLSL pieces, Goose string constants that `embed_shader` joins in
  `src/render3d/render3d_gpu.goose`, one file of `src/render3d/shaders/` a kind of thing
  drawn: `frame` (the block every shader reads, the stages' sets, the full-screen and quad
  vertex shaders), `light` (the sun, the sky and the probes, the shadow map, the tonemap,
  the wind: what every lit surface shares), `board` (the board and the pieces), `table`
  (the games table and its chairs), `room` (the shell and floor), `outside` (the view out),
  `tree`, `air` (the dust and the haze), `passes` (the screen passes), and `bake` (the wood
  baked at startup). `src/render3d/shaders.goose` imports them, all in the one namespace
  `shaders`. The ngfx build writes its Slang from the same pieces
  (`scripts/ngfx_3d_shaders.py`).
- **One frame call.** `render::frame` (`src/app/render.goose`) draws each frame from a
  `render::Frame` of plain values and owns the screen's pass: copies and passes into
  textures first, then the screen's one pass. The app holds no gfx handle
  ([architecture](README.md#code-layout)).

### Two renderers

The build holding goose-ngfx too (`src/main/draughts_ngfx.goose`) ships on macOS, iOS,
Windows, and Linux (where `auto` takes gfx), gfx alone on Android; it draws the same frames through either, chosen at start (`--renderer auto|gfx|ngfx`). The drawers (`draw`,
`scene`, `widgets`, `draw3d`, `render3d`) are shared: each records through a backend
handed to it, `be`, calling the few calls every drawer makes on it (`be.flush()`,
`be.begin_pass(...)`) and its own recorder on a field (`be.draw.board(...)`,
`be.r3d.bake(...)`, `be.host.frame()`). A backend is one struct per renderer holding each
recorder's state: `gpu::Gfx` and `gpu_ngfx::Ngfx`. The drawers are generic over its type,
so each is compiled once per backend and every call goes straight to that renderer's
recorder, with no branch.

The one seam is `backend`, a file per root: `with`, which runs a block on the chosen
backend, and `open`, which chooses it and opens the window. `render.goose`'s calls that
reach the GPU and `host.goose`'s window calls each run their drawer in
`backend::with() { be => ... }`. The gfx build's `src/gfx/backend.goose` hands gfx's
backend; `src/ngfx/backend.goose`, in the second root `src/main/draughts_ngfx.goose`,
makes the choice ([architecture](README.md#code-layout)) and holds both. Both roots run
`src/app/app.goose`'s program.

goose-ngfx's shaders are gfx's GLSL, written as Slang at each build into
`build/ngfx/shaders/` (`scripts/ngfx_2d_shaders.py`, `ngfx_3d_shaders.py`) and compiled
ahead into `build/ngfx/blobs/`, which `src/ngfx/` embeds. `scripts/ngfx.py` also links the
goose-ngfx checkout at `build/ngfx/goose-ngfx`. Every build script writes the app's
version and commit into `build/draughts_version.c` (`scripts/native.py`), which settings'
About shows and the crash marker is keyed by.

## UI layer

A small immediate-mode layer in Goose, drawn as Goose's Mini Minecraft draws its HUD:

- Screens are declared in code each frame. Layout cuts rows, columns, and grids from the
  screen rect, or lays out a row or column of sized and growing children in one pass
  (`gui::stack`): no tree, nothing kept, taps tested against the same frame's rects. A
  screen works out its places in a function that declares nothing (home's and settings'
  `layout`, the panel's `way_out` and `*_play`), and its frame declares into the result.
- `button(id, rect, icon)` returns true on release over the button it went down on. A
  fixed table holds per-id press state (0.12 s, `gui::PRESS`). A press that lands on the
  UI never reaches the board.
- Calls append quads (`panel`, `button`, `icon`, `rounded_rect`, `text`) to one fixed array, reset
  each frame, drawn by instanced draws in order: one pipeline for icons, one for the
  players' faces, one for the rest, each shader at 32 registers
  ([why three](../decisions/rendering.md#ui-layer)).
- `gui/` holds the layer with no graphics (tested headless in `test/gui/`);
  `src/app/widgets.goose` draws it. Each quad pulls `{rect, color, kind, radius, icon,
  pressed, dp, look}` from a storage buffer and its fragment shader draws glass, a tile
  (plain, primary, toggle), or a line icon as distances to its strokes. `game/` is the
  game screen with no graphics (`test/game/`): it declares the panel
  (`src/board/panel.goose`) and hands the pointer to the board only when a press missed the
  UI. Pieces on the UI (the side to move, the winner) are drawn after it by the piece
  pipeline, so they match the board's.
- **Shaded only where it shows.** A quad is only as large as its shadow reaches (glass
  6 dp above, 18 to the sides, 30 below; a tile 0, 6, 12); outside the shape a pixel is the
  shadow alone, more than 3 dp inside the fill alone. The UI drawn live costs about 0.30M
  GPU cycles a frame on the Pixel 7a.
- **Kept while it stands still** (`widgets::prepare`): when a frame's quads, view, theme,
  and textures match the last frame's, they are drawn once into a premultiplied layer the
  screen's size (10 MB on the Pixel 7a) and laid with one fetch a pixel until they change.
  `--keep off` draws the UI and the 3D backdrop every frame, to measure them.

Nuklear (`ui`) is only for developer tools such as a puzzle editor.

### Screen sizes and the safe area

Layouts are in dp, the screen's shorter side 800 dp (`gui::scale_of`, the one place the
scale is computed), so the tablet's 1200 px are 1.5 px a dp. A floor in physical size
keeps a phone's dp at least 0.75 of Android's: `max(short side / 800, 0.75 × display
scale)` (`gui::DENSITY_FLOOR`, [why](../decisions/rendering.md#screen-sizes-and-the-safe-area)),
the display scale being Android's density / 160. The Pixel 7a then lays out about 549 dp
across; the tablet is unchanged. An 88 dp tap is about 10.5 mm on any phone. Layouts are
made for a short side down to 480 dp. A larger tablet lays out the same dp scaled, the
2048 px photograph stretched up to 1.41×. A Mac window stands for a screen of its size in
pixels: its display scale is left out of the floor.

**A desktop** is laid out for a mouse (`gui::desktop_scale`): a
ceiling of 0.75 points a dp (`gui::DESKTOP_DP`), growing from a 1000-point short side to
0.9 at 1440 (`gui::DESKTOP_DP_LARGE`). A larger window keeps its controls that size and
gives the room to the board. `--touch on` lays a desktop window out as a touch screen;
`--size`, `--dp`, and `--inset`, which stand for a device, imply it
([development](../development.md)). On a desktop:

- The landscape game and puzzle stand in a frame (`panel::framed_in`): 4% to 7.5% of the
  height on each side, at most 1.45 times as wide as tall round the flat board and 1.7
  round the 3D one, so the panels stay near the board; `panel::flat_frame` centers it down
  a window whose width limits the board. The 3D board's frame has half its top margin moved
  to the bottom (`panel::FRAME_UP_3D`).
- Home's column stands 40 dp from the top, at least 440 dp wide (`home::DESKTOP_TOP`,
  `DESKTOP_COLUMN_W`).
- No window lays out wider than 1.9 times its height (`gui::WIDEST`): `gui::safe` keeps
  the middle of an ultrawide; the photograph and edge glass (`gui::extend_to_screen_edge`) still fill it.
- Taps are thinner: every tap-sized length is `gui::tap_size()` (88 dp touch, 64 desktop), a
  worded tile's side room `gui::word_padding()` (16 and 12), a tile with its icon over its word
  `gui::stacked_tile_height()` (at least 72 dp). The panels' heights are sums of their rows
  (`panel::corner_h`, `left_h`, `bar_h`, `play_h`), so they follow.

The **safe area** is the window less its insets (camera cutout, gesture bar). SDL reports
them (`SDL_GetWindowSafeArea`, read each frame with the display scale by
`src/native/display.c`). The app draws behind the cutout, so the photograph and glass that
runs off an edge reach the screen's edges; everything else is placed in the safe rect as
in a whole window of that size (`gui::safe`, `shell::frame`). The scale stays the whole
short side's, the same in both orientations. Layouts hold down to a safe area of 443 ×
801 dp. `DraughtsActivity`'s surface keeps the back gesture's side strips and the top swipe
strip inside the safe area, since taps there still reach the window. A change of insets or scale
redraws, as a new size does; when the screen turns, insets and size arrive a frame or two
apart and the layout follows each.

### Small windows

iPadOS 26 resizes any app's window, down to about 374 × 484 pt (499 × 645 dp). Every size
works; the extremes aren't polished.

- **Compact** (`gui::compact`): a portrait safe area under 760 dp tall, which only a small
  window takes (every phone is 801 dp or more). The game's bar is three icon-only tiles
  72 × 64 dp, the play one 112 dp row; home's rows are 72 dp. Settings keeps 88 dp tiles
  and scrolls; a single puzzle keeps its layout.
- **Scrolling** (`gui::scroll_begin`, `scroll_end`): one vertical list a frame, its offset
  kept by the list's id. A press is a tap until it moves 10 dp (`gui::SLOP`), then a drag
  that takes the pointer. The wheel scrolls 40 dp a step; no fling. The list's quads carry
  `gui::CLIP` and the UI shader clips them to the view, still one draw. `test/gui/scroll`
  covers it.
- **A tap while a move shows** (`board::touch`): a press while the last move slides or
  its taken pieces fade is kept and pressed once it has ended, with its release if the
  pointer went up meanwhile. On a desktop the click that brings the window to the front
  counts too (`SDL_MOUSE_FOCUS_CLICKTHROUGH`, `src/native/display.c`).
- **The window control** (iPadOS's three dots at the top left) may sit over back or the
  player's chip; no screen moves for it ([why](../decisions/rendering.md#small-windows)).
  UIKit's corner-adapted safe area reports its reach, should a screen need it.

### Window resizing

While a Mac window's edge is dragged, Cocoa holds the main thread and the frame loop
doesn't run. `src/native/resize.c` keeps the Metal layer's last frame its shape, scaled to
fit, over the window's content view showing the backdrop cover-cropped: the flat game's
blurred photograph or page color, or the 3D board's graded backdrop (`draw3d::cover`).
They are read back to the CPU only at a season or board change (`draw::cover_with`), never
per frame. On mouse-up the frame at the new size fills the window. Android and iOS don't
hold the loop; Windows does and shows the last frame unscaled
([why](../decisions/rendering.md#window-resizing)).

## Look

Frosted glass panels over a scene, thin light borders, flat buttons, after Snowtime's UI
([repo](https://github.com/Snowhound/snowtime)) and the seasonal design boards made with
an image model. The HTML prototypes settled the values; they use only
what this renderer draws cheaply.

### Seasons and themes

The season, picked from the date, chooses the background and the board theme; settings can
override it.

| | Autumn: wood | Winter: stone | Spring: birch | Summer: sunset |
| --- | --- | --- | --- | --- |
| Light square | `#e2b070` | `#d8dee7` | `#e8e2d3` | `#efd9c3` |
| Dark square | `#7a4626` | `#5a6777` | `#6b7f6a` | `#9a6655` |
| Frame | `#3b2112` | `#2a3442` | `#3d4a3c` | `#4a2c26` |
| Light piece | `#f0d4a4` | `#f3eee2` | `#f6f3e7` | `#fbf3e8` |
| Dark piece | `#4a2918` | `#2b3440` | `#3a4a3f` | `#4a2f35` |
| Glow | `#ffd75a` | `#a7d0fb` | `#8fd4ff` | `#ffb08a` |
| Glass tint | `#2b1e18` at 66% | `#1e2f45` at 40% | `#1e2f45` at 40% | `#462828` at 45% |
| Glass copy dimmed to | 0.9 | 0.75 | 0.75 | 0.8 |
| Text | `#f8f3e6` | `#e6f4ff` | `#e6f4ff` | `#fff3ea` |
| Page under the scene | `#1c1410` | `#0b1622` | `#101a14` | `#20140f` |
| Square surface | wood grain | soft mottling | faint fibre | plain sheen |

A light piece's crown is the dark piece's color; a dark piece's is gold (`#e9c46a`) on
every theme. Secondary text is the text color at 66%. The surfaces are faint: a few sines
and value noise in the board shader, never a regular stripe.

### Scene and glass

- **The scene** is a calm Estonian landscape per season (`design/backgrounds/`),
  cover-cropped by its long side, sharp behind home, the puzzles, settings, and the 3D
  board.
- **Behind the flat game it is blurred** and dimmed to 0.8 (`src/app/scene.goose`): when
  the season is picked the sharp texture is averaged down to 512 × 512 on the GPU and
  blurred once (sigma 5.6 texels), a 1 MB texture. A square image cropped by the long side
  needs no new blur for a new screen size.
- **Stored** per season at 2048 × 2048, embedded in the program with C23 `#embed`, as
  ASTC 6 × 6 (1.87 MB each, from the masters with `astcenc`,
  `design/backgrounds/README.md`), sampled as stored, and as JPEG at quality 85, decoded
  ([why 6 × 6](../decisions/rendering.md#scene-and-glass)). Android and iOS embed only the
  ASTC (7.5 MB of `libmain.so`) and no stb_image; Windows and Linux only the JPEG, which
  their GPUs need. The Mac app (the ngfx root, `DRAUGHTS_ASTC_ONLY`) embeds only the
  ASTC; the gfx root embeds both on the Mac, the JPEG for a plain `goose build` with the
  Goose release's own gfx, which lacks compressed formats. A
  checkout without the images still builds and shows the page color (`__has_embed`).
- **Loading**: `src/native/background.c` decodes (no graphics API) and `src/native/photo.c`
  uploads through gfx's C API, with no copy on the data stack. Compressed formats come
  from the fork's `compressed-textures` ([findings](../goose-findings.md)). Where ASTC
  isn't taken, the JPEG is decoded with stb_image into a 16 MB texture. A season loads in
  the frame after its lit tile shows, after a `gfx::flush()`; only the current season is
  resident, and the embedded pages are given back once read (`madvise`).
- **Settings' thumbnails** (`scene::thumbs`): each photograph shrunk on the GPU in turn,
  waiting after each, into one 1280 × 945 texture (4.8 MB) of 160 × 105 px slots, 8
  across: four photographs, four plain fades, and sixteen pictures a season from the
  atlas `design/boards/boards.jpg` / `boards-6x6.astc` (2560 × 420), made by
  `tools/assets/board_thumbs.py` from `tools/board_shot.goose`'s shots of each look: its
  four boards, then on each a light and a dark piece Matching and Classic, and the board on
  its table.
- **The table** (settings' Background row's third tile on the 3D board; the player's
  `table = on`): the 3D board on a round table, the take `tables::for_look`
  gives each look. It stands on a turned pedestal: a ringed column and an urn over a
  drum, and four cabriole legs ending in scroll toes on the floor (`mesh::table_base`),
  made with the top as one mesh and drawn with it, its wood the top's map with the grain
  along the column and the legs. A leg is a bar, a rounded section swept along a curve
  (`mesh::bar`), which other furniture's legs and rails can share. Putting it on or off
  bakes only the table's steps and the photograph's again (`draw3d::table_steps`). Behind it is always the plain fade, never
  the photograph (`settings::photo_shown`).
- **What each side has taken** lies on the table beside the board (`taken3d`): white's
  catch at the board's right as white sees it, black's at its left, both on the near half
  where the landscape panels leave the table in view, the kings apart from the men and
  nearer: the first two side by side, the next three in a line along the outer one, then
  stacked on those. The pieces are the board's (their material, instances in the same
  pass), but out of the shadow map, which covers only the board and shades the table
  too (`TABLE_FRAG`, with the board's outline past it): each is a disc in
  `Frame.discs` (up to 48), and the shaders work out their shadows from them. The table's
  takes each disc swept along the light, a capsule, and darkens the table round its foot
  (`TABLE_FRAG`'s `discs_shadow`); the lit shader, outside the field, traces the light's
  ray against each upright disc, which gives a piece its own shadow and its neighbours',
  and darkens where two meet (`LIT_FRAG`'s `discs_shadow`, `discs_occlusion`). A piece on
  the table takes its contact shading from its own foot. The layout is towers of five in
  a line (`taken3d::TOWERS`); `--taken stacks|row|heap` shows the others, and
  `tools/taken_tune.goose` tunes each. A place
  depends only on the piece's number, so a capture adds one and moves none. A capture's
  pieces stay on the board, see-through, till the last hop, then are carried to their
  places in 0.5 s (`board::CARRY`, in place of the 0.18 s fade), rising 1.2 units and
  growing opaque on the way; an undo carries them back. The flat panels' counts stay.
- **The pieces' finish** (settings' Pieces row on the 3D board; `pieces = matching|classic`):
  Matching is the look's own material; Classic plain pieces of one
  color with a faint mottling (`looks::classic`), which takes only the theme's last step.
- **The plain background** (settings' Background row; the player's `background =
  photo|plain`): a fade matched to the season's board in place of the photograph, from the
  theme's page color at the top to a deep tone of its frame at the foot, a faint light of
  its dark square behind the middle, corners 30% darker, mixed in linear light and
  dithered. It is a function of screen position (`FADE_FN` in
  `src/render3d/shaders/frame.goose`) drawn wherever the photograph would be sampled. No
  photograph is decoded or held.

  | | Autumn | Winter | Spring | Summer |
  | --- | --- | --- | --- | --- |
  | Top | `#1e1510` | `#0c1724` | `#101b15` | `#21150f` |
  | Foot | `#4a2c1a` | `#2c3a4c` | `#2f3d30` | `#4f2e28` |
  | Light | `#7a4626` | `#5a6777` | `#6b7f6a` | `#9a6655` |

- **Glass is a pre-blurred copy, not a live blur**
  ([why](../decisions/rendering.md#scene-and-glass)): two more passes blur the 512 px copy
  into a 256 × 256 one (saturation 1.3); a panel samples it at its screen position, one
  fetch a pixel.
- **Glass layers**, bottom to top: the copy, dimmed as the table says; the glass tint; a
  1 px border of white at 14%; a 1 px top highlight at 12%; a shadow `0 12px 32px -14px`
  of black at 55%. Corner radius 28 px.

### Light

The flat board is flat squares with no light pool. Its pieces have a soft diffuse light
from above and toward the top: the rounded edge lit on its upper side and shaded on its
lower, the groove's wall facing the light lit; the face matte. Shade darkens toward a
deeper tone of the piece's own color. The 3D board has one key light from the top left, a
few terms in its shaders and no lighting pass.

### Controls

`prototypes/` holds one page per screen as built; takes named by file below are in git
history ([where](../decisions/rendering.md#controls)).

- **Buttons** are glass tiles: white at 10%, 24% and scaled to 0.96 while pressed, an
  inset 1 px border at 20% and a top highlight, radius 22 px, at least one tap across
  ([Screen sizes](#screen-sizes-and-the-safe-area)); icons half the tile, strokes 2.4 of
  their 24-unit grid. A primary button is the glow at 22%.
- **Under the mouse** (desktop only), a tile that takes a tap lights faintly in the glow
  (8% and a 1 dp border at 40%), fading over `gui::PRESS`. `gui::press_widget` notes the topmost
  tile each frame and the next frame's `gui::begin` makes it the hovered one. A frame is
  drawn only while the hover changes or fades (`gui::animating`). `--mouse X,Y` holds the
  pointer for a shot.
- **The keys' focus** (`gui::focus_keys`): arrows move a focus among the controls each
  `gui::press_widget` offers (`gui::Spot`), Enter or Space presses it. The focused control is lit
  and ringed (2 dp, 3 dp outside, `gui::RING_W`, `RING_GAP`). The first arrow focuses the
  screen's primary control; later ones go to the nearest control that way, weighting the
  gap across twice. Mouse movement lets the focus go. `--keys down,enter` presses keys for
  a shot. A puzzle solved while the keys hold a focus hands it to next
  (`puzzle::Play.to_next`).
- **The board with the keys** is one control, a grid of squares (`gui::grid`,
  `board::keys`): arrows move a cursor as the screen shows the board, Enter on a dark
  square is a tap (`board::press`), an arrow past the edge leaves for the nearest control.
  The cursor is a glow line round its square; on the 3D board it is drawn with the marks
  over the kept image, so moving it doesn't redraw the board.
- **Groups**: Tab and Shift+Tab step between a screen's groups (`gui::group`), each
  remembering its last control.
- **Fullscreen**: on a desktop Alt+Enter or F11 toggles it (`host::fullscreen_key`);
  settings.txt keeps it (`window = full`) and the next start opens so, as does
  `--size full`. The window's state at closing is kept too, so leaving by macOS's green
  button sticks.
- **A gamepad** is the keys (`host::keys`): D-pad or left stick move, A is Enter, B is
  Escape, the shoulders Shift+Tab and Tab. goose_gfx reads the first gamepad each frame,
  opened with `SYSTEM_GAMEPADS` so the system wakes gfx's idle wait on input (on Windows
  gfx polls every 16 ms while focused, waking the loop only on use).
- **Icons** are Lucide-style line icons on a 24-unit grid; home's tiles use filled shapes.

**The game screen** (`prototypes/game.html`): the board in the middle, leaving the game on
one side and playing it on the other, each control a glass tile with an icon and a word.
Landscape is taken where its flat board fills about 2/3 of the height (`panel::landscape`);
otherwise, and with the 3D board, portrait: a bar above the board and the play below.

- In landscape the flat and 3D boards share the same short corner panels
  (`panel::flat_corners`, `corners_in`; `Layout.corners`): top left back, settings, and
  start over, each its own tile; top right whose turn (a 72 px piece with the glow ring
  over "White's turn") or the clocks, the lookout's eye, the hint, and undo move as a tall
  tile. 232 dp wide, 192 on a phone. A puzzle takes the same panels (`panel::puzzle_in`).
- In portrait the bar holds back, settings, and start over in a row, icon over word on a
  phone; below the board whose turn and undo move.
- **The draw tile** (a handshake) stands with start over while both sides have a king and
  the board is at rest: "Offer draw" against the computer, "Draw" in a friend's game,
  which ends the game at once. In landscape the way out is then two tiles over two (back
  and settings over start over and the draw), in portrait the bar's fourth tile, in a
  small window an icon after back. After a refusal it is dim for the child's next five
  moves.
- **Cards in the middle** over an undimmed board, as the end's cards stand: the
  computer's refusal (the handshake crossed out, "No draw", its icon in the line "@ wants
  to play on.", and Continue) and its own offer (its icon and the handshake, "Draw?",
  Draw and Play on, Play on lit). The board takes no tap while one shows. Start over's
  give-up card, from the child's fifth move against the computer, dims the board: a flag,
  "Give up this game?", "It counts as a loss.", Give up and Keep playing, Keep playing lit.
- **An inline icon** in a line of text: a marker `@` in the string, which each language
  puts where its grammar wants, lays out as `gui::glyph_icon` on the line
  (`gui::text_with_icon`); a line break counts it as a word.
- Undo move takes back one move (against the computer, the child's and the reply); start
  over goes to the game's start; back goes home. There is no move-hints toggle on the
  panel. Against the computer the child's pieces are at the bottom; while it thinks its
  piece pulses and its move comes after a pause, or as a player of its level would spend
  its clock ([computer player](ai.md#in-the-game)).
- **The way back**: one glass tile, arrow and "Back", top left on every screen that
  leaves, going where the screen's way out goes; Android's back and Escape do the same.
  Where its word doesn't fit it is a square with the arrow over the word.
- **Clocks** (`src/game/clock.goose`, saved with the game): each side's piece and m:ss in
  36 px tabular figures. The running clock is lit in the glow; under a minute it turns
  gold, at 0:20 the forced-capture red. It redraws once a second. Time shown is rounded
  up; a flag loses (FMJD). Clocks start after white's first move; a move adds the
  increment; only time with the game on screen counts. Choices: none, 5+3, 10+5.
- **A win**: the winning piece lifts with its ring (0.35 s), a wave of glow passes across
  the winner's other pieces from it, the board dims to 55% from 0.9 s, and a glass card
  slides up from 1.0 s with back and restart, the winner's crowned piece and who won. The
  screen is still from about 1.7 s and draws nothing after. The dim is in the board and
  piece shaders, so the winning piece stays out of it.
- **A draw** ([rules](rules.md#draws)): the clock stops, the board dims, and a card like
  the win's shows both pieces, "Draw" and why ("Agreed" for a draw agreed), over back and
  play again.
- **Given up**: the win's card for the computer at once, with no piece lifting, and under
  who won "White gave up" (the child's side).
- **The countdown** before a draw: in a count's last five moves a line under whose turn
  ("Draw in 3 moves", "White must win in 3 moves", "Same position twice"), with dots in
  landscape; with clocks a short form between them.

**Home** (`prototypes/home.html`): the scene and the board, and one glass column with the
wordmark and rows 88 dp tall: Continue (when there is a game to resume, `shell::resume`),
New game with the setup's opponent at its end, Learn ([Learn](#learn); lit, with a ring in
the glow and How to play's steps played as its note, while the player is still learning:
until a tutorial is played to its end, a game against the computer won, or half of Rules
in action solved, `shell::past_basics`), Replay in Continue's place once the last game has ended
(its note how it ended and against whom, on time where a clock ran out, outlined over New game, which is lit; it opens
that game's [replay](#a-games-replay), whose back goes home), Puzzles (today's dots,
[daily puzzles](puzzles.md#daily-puzzles), smaller where they would come within
16 dp of the label), the games played with the rating
([results](#the-results-screen)), and Settings. Once the player is past the basics the
games played come third, after New game, and Learn last (`home::PAST_ORDER`). A row's
note keeps 12 dp from its label, shrinking to fit down to 80% and left out below that (a
long translation in landscape's 360 dp column). Where the rows don't fit they scroll under
the wordmark, fading at the foot. In portrait settings is a bare gear beside the wordmark,
and the last row joins the sheet wherever the board keeps a room at least 48% of the
width tall under the row of the player's chip and the X (`home::BOARD_LEAST`): every row
fits on an upright tablet, while a phone such as the iPhone 13 mini scrolls its last row
under the fade. The board above the sheet takes the whole room left, 24 dp from the sides
and 16 dp from the sheet and from that row, or rising into the row between the chip and
the X where that makes it larger; the 3D board, narrower at its far edge, rises furthest
(`home::menu_board`).
A bare X in the top right closes the app at once on a touch screen
([why](../decisions/rendering.md#controls)); on a desktop a Quit row replaces it where it
fits, and quitting asks first (`home::ask_quit`). The player's chip mirrors the X at the
top left (`home::player_spot`). The board keeps clear of both and isn't shown under
128 dp (`board::SMALLEST`).

**New game** (`prototypes/setup.html`) opens the setup in the same column: whom to play
(a friend, or the computer easy, medium, hard), which draughts (International, Brazilian,
Russian), the child's pieces against the computer or whether the board turns with a
friend, and the clock; then play. Choices are kept in the player's file. The board beside
it is the game play will start, so nothing jumps; it switches at once rather than
crossfading. Where the choices don't fit they scroll between the head and play.

**Settings** (`prototypes/settings.html`, `src/shell/settings.goose`): back,
the title, and the language button pinned on top, then one scrolling list: **Look**
(Theme; Board: Flat, Raised, Wood, Stone, Carved; then under a heading naming the board
the rows it uses: the 3D board's Pieces, Matching or Classic, and Background, Photo, Plain
or Table; the flat board's Background, Photo or Plain; Kings), **Sound** (Volume:
a speaker and a slider, [sound](sound.md#the-setting)), **Game** (Move hints, Move list),
and the privacy note with a small About row beside it. A new player starts on Raised on
a desktop and on Flat on a phone or a tablet. Pictured rows show a 76 × 50 dp picture
over the word (`gui::choice`). In landscape the list is a 480 dp column at the left and the preview the
rest; in portrait the preview is a band on top. The preview is home's board moved there
(see [Transitions](#transitions)), set to one fixed capture position that shows what the
move hints do; the 3D preview turns under a drag as home's board does (see [Board and
pieces](#board-and-pieces)). The language button opens a small list of the languages in
themselves.
`test/shell/settings_sizes` checks the sizes.

**About** (`prototypes/settings.html?about=tablet`, `src/shell/about.goose`) is a glass card over
the dimmed settings, for a bug report: the version, commit and its date, and the system;
the renderer (gfx or ngfx), its driver, the GPU's name, the display's refresh rate, and
the system's battery saver; and what the 3D board uses now: its antialiasing (with a note
when a slow device lowered it to 2×), its shadow's taps, and its surfaces' side, dim with
a note while the board is flat. Copy puts it all on the clipboard. Two columns where one
doesn't fit (a phone in landscape). The row, Copy, and close are 40 dp tiles, each taking
a tap round it. The app fills the card (`app.goose`'s `fill_about`, `about.c`): the build
at start, the system and the GPU's name (from Metal, or a Vulkan instance of its own) the
first time it opens, the rest each frame it shows.

**The puzzles** (`prototypes/puzzles-practice.html`): a library of themes and a theme's
page, nothing locked. The library has back, the title, the puzzle rating beside it (the
results' bars in the glow and the number on glass, "rating" after it in a landscape not a
phone's; at the head row's right in portrait), the draughts switch (the setup's choice, one
setting), Today's row heading the list ([daily puzzles](puzzles.md#daily-puzzles)), and a
glass row per theme with its mark, its puzzles solved (a check once all are), and a bar.
Learn's theme isn't listed: it is Rules in action, opened from [Learn](#learn). Today's row
holds a tile per puzzle, and the row itself is a tile round them that opens the first
unsolved, or the first once all are (`picker::today_row`). Rows are one column in portrait
and two in landscape where they fit, scrolling where they don't. A theme's page has its
head (the mark, the name, the count, and the rating; where the page is too tall for it in
landscape, a column under back, the name between the mark and the count on glass), its
levels as rows of tiles with 0 to 3 stars, each its label (the level's bars and name)
beside its tiles or over them, scrolling under its head where they run past the foot
(International's three levels of Shots on a small phone in landscape), and its Practice
([puzzles](puzzles.md#practice)) where the library has puzzles of the theme: one more row
under the levels, its label the bars all lit in the glow over "Practice", one primary tile
a puzzle's size with the arrow over Play where the levels' first tiles start, and its line
beside the tile where 110 dp or more are left. A Practice puzzle's board grows out of
Play.

**A puzzle** (`prototypes/puzzle.html`): the game's layout; on the right whose puzzle it
is, the goal's icon and words, the three stars at stake, and next (dim until solved). A
wrong move plays, then slides back with a red flash, "try again" shows for 2 s, and a star
goes out; where the other side would answer it, that answer plays first
([puzzles](puzzles.md#the-screen)). After two misses the piece to move glows. Solved, the
stars pop in and next lights.

**How to play** (`src/shell/tutorial.goose`, `prototypes/tutorial.html`): the rules one
step at a time, each played on the board in a puzzle's layout with the moves shown: ten
steps for International and Brazilian, eleven for Russian. Back a step (an arrow over a word, as next, dim on
the first step) plays the step before again: beside next in landscape, under start over
where the panel is narrower than two taps (a phone), and over next in portrait, whose play
panel grows to hold both. The last opens a card offering
Rules in action, New game (with the opponent its setup keeps), and Fewer men, with back to
Learn under them. Steps played are kept (`learned.<draughts> = n`). Opened from Learn, its
back goes there; from the player's card, home. In portrait with the panel under the board,
the card sits between the top bar and the foot, over the panel (`tutorial::card_room`).

**Players** (`prototypes/players.html`; what a player holds:
[players](README.md#players)): home's chip opens who's playing, a card of up to eight
players' badges with + and a pencil for editing. The faces wrap into rows as even as they
can be (two of four on a tablet, three of three on a portrait phone); on a landscape phone,
where two rows are taller than the screen, the faces shrink, to half their tile's width at
least (`player_card::face_share`). The sheet edits the badge and name (up to 12
characters, SDL's text input) and offers start again and remove as 1.5 s holds, not
dialogs. A new player is asked whether they know how to play.

The sheet's sixteen pictures come in pages (`player_card::sheet_pages`): a page holds as
many as fit without scrolling up to eight, the size from 88 to 112 dp that takes the
fewest pages, three rows at most on a phone. A tablet or foldable takes 4 × 2, two pages,
a thin chevron each side of the page. A portrait phone takes 3 × 3 holding eight, two
pages, its arrows under the page either side of its dots (beside it they would cost a
column); a landscape phone 4 × 2 or so beside the name, a thin chevron each side of the
page and its dots by the heading. Each arrow is a tap across, dim and taking no tap at the
first and last page. The arrows, a swipe (past a sixth of the page, or a flick), or the
keys' focus moving past a page's edge (the sheet takes Left and Right on a picture,
`gui::claim_sideways`) slide to the next page in 0.28 s, eased out; while it slides the
pages show only inside the page's view (`gui::clip_page`, a clip of its own, apart from
the scrolling list's that home under the card uses). The sheet opens on the page holding
its animal. The animals other players have are dimmed and take neither a tap nor the
focus. At rest a page index alone is kept and nothing is drawn; the frame a slide ends on
draws once more, at rest.

**A badge** is a man with an animal in the crown's place (`badge()` in
`src/app/widgets.goose`). The animals are SVGs in `assets/badges/`, baked at start by
`src/badges/badges.goose` into a signed distance field, 96 × 96 per animal (an R8 texture
of sixteen cells, 144 KB). An SVG needs a viewBox and one or more paths (`d` commands M L
H V C S Q T A Z, transforms applied, filled even-odd); fills, strokes, and other elements
are ignored. The viewBox's longer side spans the cell, 1.12 radii (56% of the piece's width), so
each file frames its animal: centred between its box's centre and its centroid, to a
common ink area, inside 0.57 of the radius, clear of the man's groove. `test/badges`
checks each file.

### The lookout and the hint

What they show is in `docs/product.md` and [ai](ai.md#the-lookout).

- **The eye** (`panel::eye`): a floating disc toggling the lookout, at the end of whose
  turn's line.
- **The hint's tile** (`panel::hint_tile`): the bulb, its word, and three pips for the
  hints left; dim with none left or none to give.
- **The marks** on the board (`board::build_frame_pieces`): a piece in danger is drained (greyed, darker,
  tinted red, `board::DRAINED`); a crowning square is shaded red under a ghost of the other
  side's king; the hint's piece takes the glow ring and its square a light ghost, pulsing
  twice then holding. A move clears them. First steps' stars (gold, with a halo, where no
  piece stands) and rocks (grey stones) are marks too (`Marks.star`, `Marks.rock`).
- **On the 3D board** the same state: drained pieces by a negative seed, ghosts as blended
  instances, the shaded square, the stars and the rocks in the still marks' pass. They are part of the scene, so
  they redraw the board once when they change.

### What each side has taken

`game::taken` counts each color's start pieces less those on the board, men and kings
apart (kings from the undo history), once a move has shown. They are drawn as piece
instances over the UI (`panel::taken`): on glass under the left corner panel in flat
landscape, above the board between the corner panels in 3D landscape where it clears
(on a desktop the zoom keeps the whole board under it), under the bar in portrait, each
side's on a card of its own once it has taken something, its ends round.
A puzzle shows none.

### The moves panel

The game's moves (`game::moves_panel`; the player's `moves` setting: off, the moves, the
moves marked). On a tablet or desktop in landscape it is a glass panel under the way out's
tiles, a scrolling list of rows: the move's number, white's and black's move, the latest
lit, each with its mark ([ai](ai.md#judging-a-move)): a star for the best, `?!` gold, `?`
orange, `??` red. The glass grows a row a move up to its room. A marked move explains
itself in a tip (`game::tip`), under the mouse or on a tap.

On a phone the moves show as a line that opens a sheet (`src/game/sheet.goose`): in
landscape the left column's foot, in portrait a pill of glass in the bar's row, between the catches. The sheet lists every
move, each side's accuracy, and the marks' legend (`game::legend`). With the setting off
there is no panel or line.

### The results screen

`src/shell/results.goose`, from home's results row: the draughts as tiles with the
player's rating there, a panel with the rating and the results against each level, and a
scrolling list of the games, newest first: the result, the opponent and date (the day it
ended in the local zone, `history::zone`), the rating's change, and the blunders as `?? n`.
A row opens the game's replay. On a desktop's large window (`gui::large`) it is at most
1640 dp wide and drawn larger.

#### A game's replay

`src/shell/replay.goose` shows a finished game at any move. A game against the computer
opens at the player's first blunder (else first mistake), compared with the best move
there; a friend's game, or one with neither, at its end. The moves' columns put the
player's side first where the board is turned for them. It has four step
tiles (start, back, on, end) beside or under the board, and a glass with the move shown,
its mark and tip, each side's accuracy, and the moves as the moves panel draws them. A
line over the board says a game from here doesn't count. On the board the last move's
squares are shaded, its way drawn in dots with the squares' numbers, and its mark in a
disc. The bulb, or the glass's line saying what was best, compares the move shown with
the best one in its place: the board goes back to the position before the move, its way
still in dots with its mark, and the best move drawn as the game's hint. The comparison
stays on through the steps.
Left and Right step with the keys (`gui::claim_sideways`). The board takes no taps.

The replay has its own board and moves (`shell.replay`): opening it reads the game's line
from the history file (`history::line_of`) and plays it out with the rules into fixed
buffers (513 positions, 512 moves). A frame allocates nothing.

#### A game played from a replay

Play from here (`shell::play_from_here`) starts a game from the position shown: the same
draughts, opponent, and side, no clock, its moves numbered on from the replay's
(`Game.ply0`). It counts for nothing (`shell.trial`, `Game.no_count`): it writes no
history and moves no rating. The game in progress is set aside (`shell::park`) and comes
back on leaving (`unpark`). Start over goes back to the replay's position; the way out
goes back to the replay.

### Learn

Home's Learn row opens Learn's page (`src/shell/learning.goose`, a `KINDS` row with no
board): back, the title and the draughts switch, as the mini-games' list has them, over
How to play (lit until played to its end, its steps as dots), Rules in action (its stars
won of all, and a bar), and First steps' three sets, each with its levels done as dots.
In wide landscape How to play and Rules in action sit side by side and the sets three to
a line; else one column.

**Rules in action** is the puzzles' Learn theme played on the puzzle screen; its back and
the end of its theme go to Learn (`Shell.puzzle_from`). Wherever it is named, Learn's row
and its theme's page alike, the name is `learn.rules`: the theme has no name of its own.

**First steps** (`src/shell/first_steps.goose`, `prototypes/learn-level.html`): Walk (a
man collects the stars, round rocks), King walk (a king does, stopping on each), and Take
them all (a man or a king takes every dark piece), six levels each, on the 8 × 8 board
under the player's draughts' rules (International's are Brazilian's there). The screen is
How to play's: the panel holds the set's icon and name, its levels as dots, the goal, its
line, and what is left of it (the stars, or the dark pieces, faded once taken), with next
dim until the goal is met. Only white moves; the moves are lit on a set's first two
levels. A move from which the goal can't be met any more (`first_steps::finishable`, a
search of white's moves) holds for a moment and slides back, costing nothing. The board
leaves out a quiet move that ends on a rock or passes one (`board::drop_rocks`). The last
level's next is done, back to Learn; King walk's and Take them all's also offer King's
chase and Give-away. The levels done are kept per set (`first_steps.<set> = n`).
`test/shell/first_steps` solves every level in both rules.

### Mini-games

Home's Mini-games row opens their list (`src/shell/minis.goose`, a `KINDS` row with no
board): back and the title, as the puzzles' library has them but with no draughts switch,
over a glass row per game with its icon, name, idea, and the best kept over every
draughts (each side's highest level beaten, or King's chase's most men, in whichever
draughts; Mini draughts' in Russian), two rows to a line in landscape. A row opens home's
setup in the mini-games' mode (`home::MINI_PICK`): the game's icon, name and goal, then
the groups New game's setup has, lifted into functions both call (`against_group`,
`draughts_group`, `sides_group`, `turns_group`): against a friend or the computer at a
level; the draughts, settings' own, for every game but Hare and hounds and Mini draughts
(`game::Mini.draughts`; Mini draughts plays Russian's 6×6 whatever was chosen,
`Mini.base`), each tile's board the game's (bare where the start is composed); against
the computer the side, by its name where the sides differ (`game::Mini.sides`: King's
chase's men or king with the best of each in the draughts chosen, its tiles 100 dp tall
to hold the piece, the name and the best, the hounds or the hare, the kings or the lone
king, two ahead or two behind), else by its color; with a friend the board's turning;
Fewer men's rows of men, their tiles a stacked tap tall. Where the column runs past the
foot (`home::mini_fit`), the draughts' tiles go short (96 dp, their boards 40); in portrait
too short for the board's smallest, they go short too; in a phone's landscape still too
tall, the groups after the draughts and play go to a second column at the right (300 dp at
most), play at its foot, and the board beside shrinks or goes. A goal too long for a line
even in the small face takes two lines (`home::goal_line`). Mini draughts' 6×6 board is the flat and 3D boards' own, sized
by the row's `size`. The board beside it shows the game's start, and back goes where
the setup was opened from (`Shell.mini_from`): the list, or Learn from First steps' and
How to play's ends.

Play (`shell::play_mini`, `src/shell/play_mini.goose`) starts the game on the game screen
as a game played from a replay: the game in progress set aside (`park`), nothing saved,
nothing in Results or the history, no rating moved. `Game.mini` names the game. The
panel shows its goal in the hint's place (King's chase: its score so far), and there is
no hint, lookout, draw tile, or moves: no list, line or marks, the game laid out as with
the moves hidden. Its end card (`game::mini_card`,
`prototypes/minigame.html?view=end`) says won or lost and the best kept (with a friend
who won, King's chase with its score: "The men win, 3 to 1"), over two tiles with their
words, the way back (Mini-games, or Learn where the setup was opened from there,
`Game.mini_back`) and Play again, and against the computer a row under them playing the
other side, its piece beside its word ("Play the king", "Play the hare", "Play black"). Once it has
ended, undo move is dimmed and takes no tap. The way out goes back where the setup was
opened from. In Catch the king a draw is the lone king held out, its win on the card
and in its best (`game::mini_winner`). Give-away shows no draw's count: the side the lone king's count names as
the one to win is the one losing it. Where
the sides differ, the panel and the card name them as the setup does ("The hare's turn",
"The hounds win") and show a side's piece as it is on the board, a king crowned and a
man not, the hare a white piece with its icon and a hound a black man (`game::Mini.wins`,
`.turns`, `.looks`); a game whose sides are alike says White and Black and crowns its
winner, as a game does.

Hare and hounds' pieces carry icons in the crown's place, on both boards and over the UI:
the hare the players' hare badge's animal, the hounds a howling wolf's head
(`assets/badges/howling-wolf.svg`, not the wolf badge's).
`board::look_of` gives a piece's look, `board::HARE` or `HOUND` on that game's rows, else
a king's or a man's. `badges::piece_icons` bakes the icons from their SVGs as the badges
are, a distance field each in a cell a margin wider than the animal, so the field is
outside all round its border, into a texture the flat pieces read in each pixel
(`shaders::PIECE_ICONS_FN`) and the 3D board bakes with the crown into one map, a channel
each. The game's icon (`gui::HARE`) is the same animal from the badges' texture.

The best is kept in the player's file per game, draughts and side
(`mini.<game>.<draughts>`): the highest level beaten, or King's chase's men of four (home
as the men, taken as the king). A friend's game keeps nothing.

### Transitions

Three switches take 0.25 s each way, smoothstep-eased: home and settings, home and the
game, the puzzles and a puzzle. The board slides and resizes between the two screens'
places, over both screens' panels; the screen left fades out and the one come to fades in,
drifting 40 dp the way the board moves. The photograph goes from sharp to blurred into
the game or a puzzle. Only one set of pieces is ever on screen. A tap lands on the screen
come to; back turns a transition round. The clock and the computer wait until it ends.

The shell keeps one transition (`shell::go_to`). Each frame it declares the screen left
with no pointer (`gui::set_input_enabled`, `game::still`), then the screen come to, fades each's
quads (`gui::fade`, a quad's `extra.w`), and cuts the board's rect out of them
(`shell.hole`) but for what lies on the board (`gui::on_board`). The board pass mixes
the sharp and blurred photograph by one uniform. While a transition runs
`shell::animating` is true; the frame after it ends is drawn at rest.

With the 3D board the board is drawn once into its kept image through the larger end's
view, and each frame lays that image moved and scaled between the two ends' bounds
(`shell.place`); both ends share the camera, so the image only scales and shifts.

### The library's light

The library's shell (the light tuner's room) is lit as a room of its own, apart from the
board's light:

- **The sun** through its three windows, its penumbra about the sun's disc and its light on
  the room's surfaces 4.4 times the board's (`rooms::Room.shell_sun`), at 0.6 of the key's
  saturation; the panelling oak takes half of it at the key's saturation
  (`render3d::room_sun`), so the paper and the doors take the stronger sun and the
  wainscot keeps its look. A second, broad lobe of its highlight (roughness 0.8) lies on
  the painted wood and the paper (`render3d::sheen_look`). Its highlight takes
  only what comes through a window (`window_open`); the diffuse also keeps the shade's
  floor (`rooms::Room.pattern`'s x leaves 10% of the key in autumn, of which the room keeps
  a fifth beside its baked light, `render3d::shade_fill`), which stands for light thrown
  back and takes the occlusion. Any shadow inside a sun patch (the bars', the
  table's, the bookcases') removes only the sun: the shade's floor stays under each.
- **Tabletop lighting** (`TABLE_FRAG`) shares one window and tree transmission sample
  between the wood's diffuse light and the polish's highlight. The captured-pieces
  shadow and occlusion loops run inside bounds that include the light's sweep and the
  soft edges. The polish traces the board's silhouette only where the ray can reach it
  within the reflection blur. In the room the polish of the table and its chairs sees the
  room's box (`props_seen_at`) while its lobe is narrow: on the bevels and turned parts,
  whose mesh normal turns across a pixel, at the coat's own roughness, the windows in it
  softened by the pixel's footprint on the window wall, and under the physical light the view
  out in them by direction (`outside_map`, as the walls' coat sees it) where the games
  table's top doesn't hide it; on the top and the carving at the lobe their relief widens,
  the windows the view's mean. Only the games table's rim and edge take the rim's wear.
- **The furniture's own shadow** (`render3d::table_map`): a 2-tile 2048 × 2048 `DEPTH16`
  atlas (8 MB, room-only) rendered in one depth pass using viewport and scissor, redrawn
  only when the sun or furniture changes (0 ms/frame at rest). The top half (2048 × 1024)
  holds the games table and its two medallion chairs (`table_map_rows`, widened to
  `TABLE_MAP_REACH = 215.0` / ~7 m so low-sun chair shadows do not clip); the bottom half
  (2048 × 1024) holds the sitting group (`suite_map_rows`, settee, sofa table, and both
  armchairs) when present (`table_map[3].y > 0.5`). `TABLE_MAP_FN`'s `table_map_at` tests
  each active tile's bounds and runs its 9-tap PCF only inside a tile that contains `q`,
  clamping `v` 0.5 texels inside each half so PCF never bleeds across the seam. The floor,
  the walls, and the furniture itself take it; the floor under the games table's base is
  darker by the drum's and legs' own occlusion (`base_hides`).
- **Baked light** (`model3d::room_light`): a grid of 10,140 probes 0.3 m apart, half a step
  in from every wall, the floor and the ceiling, made on the CPU in about 88 ms when the
  room turns on and again when the sun, the room's light, the tree or the table changes,
  never per frame and held while a slider drags. Each probe holds the sky seen through the
  niches, the sun's patches thrown back, and the light the room throws on after that, as
  a constant and a direction per colour. A probe within 0.35 m of a wall, the floor or the
  ceiling also sums that plane's exact light (the clamped cosine) and turns its direction
  so the plane reads exactly that (`room_light::settle`); two bands alone would give a
  plane a quarter of each light along or behind it. A probe in a niche sees only its own
  window; one inside a wall, past the glass or behind the hall wall takes the light of
  the nearest probe toward the room (`fill_walled`). The light thrown on is bounced once
  more between 1,209 cells over
  the room's surfaces (half a metre on the floor, ceiling and walls, 0.2 m in the niches,
  the table's top) from every source: the sun's rays where they land, the sky through the
  niches on the floor, sills and reveals, the backlit lace; the probes gather it at half
  their density, with the stove end's own row. No surface throws back more than 0.85 of
  the light it gets (`thrown_albedo`), and a sill's or reveal's light leaves its niche
  only through the niche's outline. The lace lets about three quarters through where it
  hangs flat and less where it is gathered toward its tie, and throws on 0.4 of what it
  stops (`LACE_SCATTER`); its sun
  shadow stops about 28% of the sun where it hangs flat (its net a fifth, its motifs
  what the thread keeps), darker where gathered, soft, blurred well past the bars'. They fill a 390 × 78 RGBA16F atlas
  (0.24 MB) that `ROOM_FRAG` reads with six taps. Beside it the
  room keeps a part of the harmonics and of the flat bounce (`rooms::Room.baked`).
- **The games table in the room** takes the baked light too: the probes sampled at four
  heights on its axis after each bake, in its block (`render3d::probes_on_table`), its base
  at the room's exposure, its top at the board's, through the board's tonemap toe (off the
  least channel), as in the game. In the game it keeps the look's harmonics.
- **Static interior shadow map** (`render3d::shell_map`, `ROOM_FRAG`'s `shell_map_at`), on
  the desktop tier (`g.room_ssao`): a prebaked 4096 × 4096 `DEPTH16` shadow map (32 MB,
  ~2.0–2.7 mm/texel across the 9 × 7 m room) fitted tightly in orthonormal sun space and
  redrawn only when the sun or shell changes (0 ms/frame at rest). It renders a dedicated
  interior caster index range appended to `g.room_ib` (`shell_shadow_first`,
  `shell_shadow_count`) containing interior walls, wainscot panelling, hall and salon doors,
  architraves, panel mouldings, brass handles, open bookcases, glazed bookcase (whose glass
  panes sit in `g.window_ib`), tiled stove, and the windows' shutters in their niches (the
  triangles `room_shell::shutter_triangles` records, every pair, folded or ajar; the map's
  depth range reaches to plan y 7.40 m for them, its extent across the sun unchanged),
  excluding the floor, window sills, the rest of the window wall (`py >= 6.80 m`), and
  ceiling/cornice (`pz >= 3.72 m`). Bound as `shell_depth` in
  `pre_place`'s former slot (`pre_place` remains for SSAO and haze), `shell_map_at` runs a
  9-tap edge-clamped 5 × 5 tent PCF with normal-offset bias (`0.06 + 0.08 * (1 - N·L)`)
  only where `open * kept > 0` (skipped on `FLOOR_SHADE`; the sills take it, for the
  shutters' shadows on them). On the phone
  tier (`NO_SSAO`) and in mirror/reflection passes, the 32 MB map is not allocated and
  analytic `case_shade` (`open_case_shade`, `glazed_shade`, `stove_shade`) stays active.
- **The floor's wear** (`ROOM_FRAG`'s floor): its slow noises, the paths' patchiness and
  the wax's thinner patches, from a 1024² RG8 texture a world unit a texel
  (`surfaces::floor_noise`), and its scratches from a 1.57 m repeating tile, 2048² R8 with its
  mips (`surfaces::scratch_tile`), both made with the room's bake; the darker wax runs along
  all four walls, doorways too.
- **The panels** (`surfaces::panel_ring`): their rings shade as their profiles are, smooth
  where they turn by less than 32°, a step under 5 mm wide shaded from the facet before it
  to the one after, the groove's occlusion a thin dip in its first 4 mm.
- **The toes**: each tonemap keeps its own (the room's and the view out's on the
  luminance, the board's and the table's off the least channel).
- **Corners and edges** (`model3d::corner_map`, `rooms::Room.corners`): the
  indirect light darkened by the distance to each of the shell's planes standing square to
  a surface, a plane hiding a half of the light at the line and nothing beyond the reach
  (0.4 m): the floor along the walls, the inside corners, the walls along the floor and
  under the cornice, the ceiling past it, over and under the wainscot's cap, under the
  sills, the windows' niches, the doors' jambs and architraves, round the bookcases. What
  stands out of a wall and ends (the bookcases, the architraves and plinth blocks, the
  sills' noses, the piers beside a niche) is a box whose faces' shade falls off past their
  edges, and the doors' and windows' openings are holes in their walls, so no shade runs on
  past an outside corner. Where the chairs stand, the sitting group's boxes
  (`mesh::suite_boxes`, the bake's too) shade the walls and the floor round it the same way,
  each face in its box's own frame, a face that faces the surface as a facing plane within
  the reach. The windows' shutters are a box a pair (`room_shell::shutter_boxes`,
  the stack turned as the mesh turns it), whose faces over a point's plane hide what
  their form factor says (`corner_map::shutters_leave`, the edges' contour sum, clipped to
  the plane), weighed as a square plane at that distance: the sill at their feet, the
  reveal in the wedge behind the pair ajar, the linings beside them. The charts within
  12 mm of a shutter box (`NEAR_SHUTTERS`: the sills, reveals and linings they stand on)
  take texels of 5 mm at most (`SHUTTER_TEXEL`), so the leaves' turned foot doesn't step.
  The window wall's brass, in no chart, takes the same shade in its vertices' occlusion at
  the mesh's build (`render3d::room_surfaces`, its mean over the six axes' ways). Every
  tier; the sun is never darkened by it. Baked on the CPU
  into an R8 atlas (4096 × 1187, 4.9 MB; RG8, 9.7 MB, only with the glazed case's patina on; about
  650 ms on an M1 Pro with the shutters, about 420 ms without; 2026-12-08) when the shell's mesh
  is made or the corners change: the mesh cut into planar charts, each laid flat at 2.5 mm
  to 2 cm a texel; `ROOM_FRAG` reads it with one tap held inside the vertex's chart.
- **Ambient occlusion from the screen** (`render3d::ssao_pass`, `rooms::Room.ssao`), in
  the standard and high tiers, not on a phone (`render3d::ssao_allowed`): before the
  board's pass the room, the table, the board and the pieces are drawn at half size into
  where each pixel is and which way it faces (`PRE_FRAG`; the lace hides less, the glass
  nothing); each pixel's share of the sky hidden within 0.35 m, eight taps on a spiral
  turned across a 4 × 4 block (`SSAO_FRAG`), blurred over that block by distance
  (`SSAO_BLUR_FRAG`), so a still frame shows no noise. `ROOM_FRAG` and the table's room
  shader read it back by the distance from the eye (`SSAO_FN`) and darken their indirect
  light by the lesser of it and what the mesh and the corners already know, so no plane
  is darkened twice: the books between them and under the shelves, the table's base and
  the floor round it, the curtains' folds, the shutters, the window's frames. The props'
  diffuse, whose bake already darkens the bounce and the sky apart, takes only what the
  screen hides past the bake (the ratio of the two, at most 1), or their creases go black. Not on the
  doors' panels and architraves within a few cm of a recess, whose mm steps it can't
  resolve: their rings' own occlusion and the paint's dirt shade them. Not on the shutters'
  faces toward the room either (the panelled face and the front edges, flagged in the
  paint's material), where it crawled against the window as the eye moved; behind them it
  stays. Five
  half-size targets, 22 bytes a pixel (8.8 MB at 1600 × 1000). The light tuner's Light
  section sets its strength, reach, bias and gain, and shows it alone (`--ssao-view
  alone`) or with all the indirect light keeps (`kept`), and `broken` marks the room's
  non-finite terms red and light over 64 yellow. The high tier, on a desktop, works
  the occlusion out by GTAO instead (`GTAO_FRAG`, `render3d::ssao_gtao`), over the same
  prepass and blur; the standard tier, on a tablet, keeps the SSAO. The tuner opens with
  GTAO; `--gtao off` gives the SSAO.
- **The floor's mirror** (`render3d::planar_pass`, `rooms::Room.planar`), in the standard
  and high tiers, not on a phone (`render3d::planar_allowed`). Both renderers skip the
  mirror draw, resolve and mip generation when all four floor corners, turned with the
  room, lie outside the same camera clip plane, or when the games table's top covers the
  whole screen (`render3d::table_hides_screen`, the board's views). The coverage test
  uses a polygon inside the tabletop's flat surface. Both renderers also omit the exterior
  backdrop when that polygon covers the screen. A frame that can show the floor refreshes
  the full mirror target before the floor samples it. Before the board's pass, the view out,
  the table and the room are drawn mirrored across the floor at a third of the
  screen's size. The clip depth is the height over the floor and clips the geometry
  beneath it. The wall and metal shaders write linear light and omit sharp reflections
  and screen-space maps (`MIRROR_PASS`). A trial behind the light tuner's
  `--mirror-cheap on` (off; gfx only) draws a cheaper world there instead: the room's
  large shapes and the table, each surface at its mean colour, lit by the baked light and
  the sun through the windows' outlines (`MIRROR_CHEAP`), with nothing small drawn. Each
  shader there writes its exposed light before the tonemap (`mirror_light`, held to 16),
  the view out at `planar.w` (6) times its look, as a clear sky is far brighter than the
  tonemap shows. The board and its pieces are left out: from under the floor the table's
  top hides them. A resolve (`PLANAR_RESOLVE_FRAG`) takes a 3 × 3 tent over that picture
  back by the room's exposure, each texel made safe first (NaN, infinity and negatives
  black, the luminance held to 16), with each texel's distance from the floor along the
  reflection from the depth, into an RGBA16F map with six mips, each a tent over the
  level above (`PLANAR_MIP_FRAG`, a pass a level), so a window's bar reads the same
  wherever it falls on their texels. Above the floor's far edge, the resolve fills
  undrawn texels from farther down the same column. The floor samples that fill when
  the reflection blur crosses the edge. The floor
  (`PLANAR_FLOOR`'s `planar_seen`) finds the point its flat reflection shows along the wax
  film's normal (its board's tilt and cup, a quarter of the grain), at the distance the
  map's second mip gives, blurred by the film (half the oak's roughness) as wide as its
  lobe is at that distance and at least three texels across and six down, so the contact
  is sharp but steady as the eye moves and a door's head smeared, drawn out down the
  screen by 1 / n·v in five taps of one mip chosen from those widths, as a grazing look
  stretches it into streaks; each board's wax a little stronger or weaker and its film smoother or
  rougher; where the wax is worn (the paths, scratches, slow patches, the grain's pores)
  the film's mirror turns toward the oak's rough sheen; Fresnel by the view's angle
  through the film; at 0.85 of it. Past the screen's edge it fades to the
  room's light that way. Three targets at a third of the screen's height and at least 1600
  texels across (at most its width, `render3d::planar_least_wide`), about 11 MB at
  1600 × 1000. The light
  tuner's Light section sets its strength, the film and the boards' wax (`--planar`), and
  shows the floor's reflection alone, the map or its distances (`--planar-view
  floor|map|distance`); its walk records a strafe, a turn or a walk forward frame by frame
  (`--walk-frames`).
- **Reflections**: the brass, and on a phone the waxed floor too, see the shell's box (its
  walls, doors, ceiling and floor lit by the probes and the sun) and its windows, worked
  out per pixel. With the floor's mirror, only the brass and the books' gilt see it (the
  metals' shader, `SHARP_BOX`); the rest takes the room's light that way (`room_wide`)
  without that code. Brass inside a window's niche (the shutters' hinges) sees the window's
  light (`lace_light`) instead as it turns to face out of the room. Brass takes neither the
  corners' shade nor the screen's occlusion, only its mesh's own. Its lobe widens by its
  normals' spread over the pixel and it sees the box sharp over half the pixel's spread
  of directions, so the hinges and the levers don't sparkle as the eye moves.
- **What only the sun decides** (`render3d::SunDerived`, worked out by `sun_derived` when
  the sun, the room's turn or the furniture shadow maps change, and only read by both renderers):
  the floor's pieces. The shell's floor is cut along the sun into where no sun reaches it
  through the windows, where it may, and where the table's or sitting group's shadow tile
  may darken that too (up to `SUN_CUTS = 10` lines along the sun at each window's sides and
  both shadow tiles' spans, a band across the room where the openings' heights reach, each
  widened by the penumbra's largest spread), and in the HDR target each kind is drawn with
  a floor shader without what can't show there: `FLOOR_SHADE` without the sun's trace,
  `case_shade`, or the furniture shadow taps, `FLOOR_NO_TABLE` without the furniture shadow
  taps. Elsewhere the floor is one quad with the full shader. The floor shaders trace
  the sun before they work out the view direction, light colour and occlusion.
  In `TABLE_FRAG` a face traces the windows and the table's map first, as the floor's do,
  and only where the wood's wrapped light or the polish can take the sun.
  By default (`props_seat`, on since 2026-12-09; the light tuner's `--props-seat off` turns it
  off) past the games table's top the chairs' tapestry and braid are cut, in their mesh's order,
  into runs of their own (`props_seat_runs`), drawn with `table_seat` (`PROPS_SEAT`), which
  leaves out the wood's, the carving's and the polish's code; a run is long enough that the runs
  fit `PROPS_CUTS` (32 flips), and a short one is drawn as its neighbours are. The mesh is made
  again on the CPU when it changes. Its shading is the same, but splitting the draw at all moves a
  few hundred pixels along the mesh's edges by a few levels on the Mac. It applies wherever the
  HDR pass draws the props with their light (`props_light`); the phone tier draws the table in
  one piece, without that pass, and is as before.
  Under the physical light with SMAA, the props' light, the probe volumes and the table shown
  (`render3d::sun_vis_wanted`; the light tuner's default and the app's standard and high tiers,
  `render3d::sun_vis_on`, `--sun-vis off` turning it off), the sun's visibility is drawn in a
  pass of its own before the HDR pass (`render3d_gpu::sun_vis_pass`): over the HDR pass's depth,
  which that pass clears again, the table (top and base as the main pass splits them), the
  floor's pieces and the room's opaque groups are drawn with shaders that trace only the sun
  (`SUN_VIS_PASS`: the windows, the window's map, the table's map and the shell's), writing
  the share that reaches each pixel into an R16F target at the HDR target's size (`g.sun_vis`,
  9 MB at 2318 × 1932, made with the other targets). In the main pass the same groups' and the
  props' variants (`SUN_VIS`, made by `make_hdr`, so nothing is swapped at draw time) read
  their pixel's share in place of the trace, from the slot the shell's map had (the table's
  after its view out). With the trace gone the shaders keep far fewer registers: at
  2318 × 1932 the corner view 17.95 to 11.55 ms, the glazed case 13.95 to 9.5, straight down
  10.45 to 7.7, the pass itself costing 0.5 to 1 ms of that (task 155). The floor's
  `FLOOR_SHADE` pieces write no sun. The share read is the one its pixel's own trace would give,
  but for a few pixels along edges where the two passes' depth or derivatives differ. Not with
  MSAA (one read for every sample is wrong on an edge), and not on the phone's tier, which has
  no HDR pass; the standard tier waits for a timing on a tablet. ngfx draws the same pass.
- **The window's light map** (`render3d::window_map`, baked by `window_map_pass`): the sun
  through the shell's windows, baked in the window wall's inner face and projected along the
  sun. RGBA8, 2048 × 832 with its mips, over the strip that holds the three windows and
  0.2 m round their niches (a texel about 3.8 mm): r the casements' light through the lace's
  shadow, g the casements' alone, b the tree's light, a the lace's outline for what it
  scatters on. Baked on the GPU when the sun, the shell, the tree's map or whether the tree
  is in changes, never for the wind. The floor, walls, paint, sills and metals take it in
  `shell_open` (`WINDOW_MAP`, in the lace mask's slot): the nearest niche's outline, worked
  out, times the map where the point's ray crosses the face, at the mip that blurs its edges
  as the penumbra has widened by then; the lace's glow with the glazing worked out apart, the
  tree at its own mip. While the leaves move, desktops light them a pixel
  (`WINDOW_MAP_LEAVES`); phones bake them still at one phase of the wind, or leave them out
  (`render3d::phone_leaves`). The glass, the lace, the floor's mirror, the board, the table,
  the dust and the haze trace the windows a pixel, and so does the ngfx renderer.
- **Metal frame captures**: on the Mac, start the light tuner with
  `MTL_CAPTURE_ENABLED=1` and `--gpu-capture /absolute/path.gputrace`. The tuner warms
  up for four frames, records the next frame, and exits. The capture uses a fixed wind
  time and omits the tuner overlay. Open the document in Xcode and enable profiling
  during replay to inspect the draw calls.
- **Oak fields**: the floor and panelling each bake an sRGB albedo map with roughness in
  alpha and a linear RGBA8 normal map, with mip chains for both. The shaders read the two tangent components
  from the normal map. The floor samples both maps with gradients
  rotated into the plank's frame and divided by the field size. The gradients exclude
  the jumps between strips in the field. There is no mip bias. The walls use the gradients
  of their scaled UVs.
  Both use 8× anisotropy.
- **The room's shaders**: one pipeline a material group (`render3d::room_group`), each
  with only its group's code (`ROOM_FRAG` under `ROOM_FLOOR`, `ROOM_WALLS`, `ROOM_PAINT`,
  `ROOM_SILL`, `ROOM_METALS`, `ROOM_STOVE`, `ROOM_GLASS`, `ROOM_LACE`). The floor, walls,
  painted wood, stone, metals, stove, books and panelling oak have index ranges in the opaque
  room mesh. The books are drawn with the metals' pipeline and textures, and the panelling's
  oak (the wainscot, the hall's bookcases, the doors' thresholds) with the walls', but under
  the physical light each with one of their own (`ROOM_BOOKS`, `render3d::GROUP_BOOKS`;
  `WALLS_OAK`, `GROUP_OAK`) without the code the rest of the group needs (the brass and the
  windows' hardware; the paper, the plaster, the cord and the glazed case's mahogany), which
  spilled their registers unused (task 155), the books also without the probe volumes. The light
  tuner's `--books-gilt wide` (an option, off) gives their gilt the room's wide light instead of
  the box seen sharply (no `SHARP_BOX`): 0.8 ms less facing the glazed case at 2318 × 1932, the
  gilt's glints dimmer. Under the physical light the gilt sees the room's baked reflection
  (`refl_seen`, `shaders::GILT_MAP`, `render3d::books_gilt_map`, on; task 161) in a pipeline
  without `SHARP_BOX`, with the stove's horizon fade on the specular occlusion; the tuner's
  `--books-gilt sharp` gives it the box seen sharply again. The box's sun lights its shadowed faces
  with the shade's floor only where the room keeps one (`shade_fill` over 0). Glass
  and lace have separate
  index ranges in the window mesh. Both renderers blend glass first and lace second after
  the opaque surfaces in the room and floor mirror. The lace writes no depth, so it is
  drawn back to front (`render3d::lace_order`, task 124): each panel's two grids hold their
  columns of cells twice, along the wall each way, and each draw takes the columns on
  either side of the eye's foot on the wall from the way that runs toward it, the panels
  farthest first (`lace_ranges`, up to four draws a panel). A phone's pipelines are compiled
  without the screen's maps
  (`NO_SSAO`) and it makes no mirror's; the standard and high tiers' with them, made again
  if the tier changes. A phone's take the room's fixed numbers as constants
  (`room_fixed.goose`, written by `scripts/room_fixed.py` from the light tuner's
  `--dump-room-block`), what the app's state changes still uniforms; where the constants
  aren't the block's any more, the uniform shaders draw (`render3d::room_fixed_stale`). The
  stove's sharp box reflection (and on the phone tier the floor's and metals') reads the
  box's baked light from a map (`render3d::box_map`, baked when the light or the box
  changes). Each shader declares only the textures it reads, in slots without
  gaps (`render3d::room_textures`). The output is tonemapped sRGB, or with `LINEAR_OUT`
  the light itself (the mirror's). The light tuner's views of the room are pipelines of
  their own, made while one is on (`ROOM_VIEWS`).
- **The window's glow**: in 8 bits, a quarter-size bloom of what is near white, added in
  linear light (`render3d::bloom_pass`, `rooms::Room.bloom`); with HDR, the HDR glow below.
- **The scene's resolution budget** (`render3d::scene_size_of`, `HIGH_SCENE_PIXELS`): off by
  default, so the scene draws at the screen's native size. Switched on, the 3D scene drawn
  into a given target (the light tuner's screen; the planned high mode) is drawn at most
  `scene_pixels` pixels (4.1 million, `HIGH_SCENE_PIXELS`) or `scene_scale` of the screen's
  side, keeping its shape, into an RGBA8 target of that size, antialiased there, and scaled
  up to the screen by Catmull-Rom from five bilinear taps (`render3d::upscale_pass`,
  `UPSCALE_FRAG`; 0.30 ms at 3024 × 1890 on an M1 Pro). The UI is drawn over it at the
  screen's pixels. The screen's occlusion and the glow follow the scene's size; the mirror
  keeps its least width. At 3024 × 1890 the 4.1 MP cap draws the scene at 0.85 of its
  side: the frame's GPU work 13.7 to 10.9 ms. The light tuner's N cycles native, 0.85,
  0.75, 0.67 and the cap (`--scene-scale`, `--scene-pixels`), M the filter (`--upscale
  cubic|bilinear`).
- **The oak outside** is blurred once when uploaded (`render3d::soften`), and the tree
  that shades the windows draws its limbs at full width and softer than the game's
  (`rooms::SHELL_LIMBS`).

### The physical light

The light tuner's `--light physical` lights the library from physical inputs. It is
planned as the app's light and not yet shipped: the high tier's first, where it replaces
today's light, the maple drawn as the tuner draws it; the other tiers later if its cost
allows. Every term is measured against a path-traced reference: Blender Cycles
for pictures (`tools/blender_export.goose` writes the room, `tools/blender/scene.py` renders
it) and a CPU tracer for points and probes (`tools/path_trace.goose`). The export bakes the
surfaces' maps with the app's own shaders (the floor, the panelling's oak, the glazed case's
mahogany, the table), and Cycles reads them as `ROOM_FRAG` and `TABLE_FRAG` do, the woods
finished as the tuner's `--woods ours` and the books' spines from their atlas, so only the
light differs (`tools/blender/README.md`).

- **The season's air.** The sun and the light from outside come from one input per season,
  Blender's sky model at an aerosol, air and ozone density. Autumn's (haze 25, air 2, ozone
  3) gives a sun at 0.29 of the clear sun, orange (R/G 2.06), and a warm sky round it, bluer
  overhead. `model3d::outside_light` holds the outside's radiance by direction, in 5° cells
  over the sun's luminance: the sky, the lawn, the tree line and the oak as Cycles draws them
  from just outside the middle window
  (`tools/blender/sky_model.py`, `outside_table.py`), and the view out's light: VIEW on its
  pictures and SKY on its painted sky, over the sun's luminance, the aureole by the sun as
  two Gaussians in the angle from it (AUREOLE), and the sun's disc at the air's sun over its
  solid angle. Each season's inputs are in
  `tools/blender/seasons_air.json` and its block in `model3d::outside_light`. The other
  seasons have no air yet: they keep one sky colour in every direction and the sun at its
  own height's colour.
  `--season-air clear` gives autumn one sky colour and a sun at 0.25 of the clear sun,
  coloured as at 8°.
- **The bake.** The probes, the cells and the windows' probe volumes take the sky by
  direction through the glass (`room_light::sky_along`), less what the maple outside hides of it
  (`room_light::window_sky`: a table of the sky it leaves open from each window's sky samples,
  marched once a bake through a grid of its leaves and wood, `render3d::maple_cover`; its leaves
  and bark show 0.05 of the sky behind them), the sun's patches, and the light
  thrown on at the surfaces' albedos with no gain or caps, the floor, the wallpaper and the
  ceiling at the albedos they are drawn with, bounced three times between the cells. Under the physical light the
  room's furniture stands in the bake as a short list of convex blockers made once from the
  shell's and the furniture's numbers (`room_light::make_blockers`): the stove, the glazed
  bookcase's base, upper case and cornice, the hall wall's two open bookcases and the
  sitting group's seats, backs and table. They hide the sky through the windows from the
  probes, the cells' bounce from each other and from the probes, and the sun's rays. The
  stove throws back the sun it stops: the rays it meets make patches of its own, by the way
  its faces look and a band of height, and a cell a way that carries their light on into the
  bounce (`room_light::stove_met`). Each
  ray tests only the pieces whose boxes it can cross, picked by which side of each box its
  two ends lie on. A probe inside the glazed case moves just past its nearest face (its upper storey is hollow
  instead, `room_light::glazed_hollow`: its back, sides, boards, shelves and the doors' frame, so
  a probe among its books keeps its place and takes the room's light through its compartment's
  panes; `--case-hollow off` for the solid box); one
  inside the stove's or an open bookcase's block keeps its place and sees out, as its books
  and tiles do. The sitting group hides light from the cells and the sun but not the
  probes, whose light its own pieces take through their occlusion baked per vertex; by the
  sitting group the props' faces take the bounce and the windows' sky past its seats' discs and
  legs too, while the room's own terms keep the seats' shade. The
  light tuner's `--furniture-shade off` leaves the furniture out of the bake. The games
  table's sides stop the sun's rays and throw them back as patches. The table's top and the
  chairs' seats (as discs) hide what lies past them from the probes under them; the legs
  under them hide part of it, each ring of legs letting half through. The casements'
  members are cells by the way their faces look, lit by the sky through the panes, the sun
  they catch and each other, and seen from the room past each other's depth. A probe before a
  wall, the floor or
  the ceiling holds that face's own light as it falls on the face. The lace has one description
  shared with the tracer and Cycles: its open share from its mask, its twisted ivory cotton
  thread (linear lum 0.81) sending 0.45 of what it stops on into the room and 0.55 back, with
  cylindrical grazing wrap (`LACE_WRAP_TOWARD` 0.30) and softened multi-bounce fold occlusion
  (`LACE_FOLD_OCCLUSION` 0.45) on its room side. In the bake each band of a panel throws
  that share into the room and the rest toward its window, from the sky its panel sees
  through the niche's outline and the sun that falls on it; a line along the wall at a slant
  crosses its folds more than once. The props read 6-axis ambient cube probes (Valve's basis:
  exact clamped-cosine irradiance on the room's ±x, ±y, ±z faces, non-negative everywhere with
  no spherical-harmonic ringing), with the sky through the windows held apart from the
  room's bounce: the bounce's six faces and the sky's `+x`, `-x`, `+y` and window-wall
  faces, 8 strips, 16 fetches a pixel. Each vertex of the props bakes, besides its open
  part and bent normal within 2 m (past each group's span, as the probes hold none of it,
  every hit hidden in full), the share of the three windows' glazing it sees, by rays to 54
  cells of it with no reach (none where no window is in front of it), and the chairs' cloth
  its hidden rays meet on its front: that cloth's open direction, its share weighed by the
  open part where each ray lands, and its windows' share. The open part counts a level ray
  up to twice a steep one, as what a chair hides and the room's light are mostly level. The
  props take the bounce toward the bent normal, no brighter than toward the normal, times
  the open part, the sky at the normal times the windows' share, and
  the cloth's bounce: the tapestry's mean albedo times the bounce and sky toward the cloth's
  open direction, by those shares, over one less the albedo times the part hidden for its
  further bounces. The board reads the props' probes with the windows in full view.
- **The materials.** Varnish and wax are clear coats (Fresnel 0.04, the sun's lobe at the
  coat's roughness, the room's light along the reflection). The wallpaper's print is a matte
  ochre binder dusted with rough bronze powder (metallic 0.25, roughness 0.60) over a matt
  ground. The brass keeps a metal's light with multiscatter GGX, and the
  windows' hardware is occluded by its mesh alone, as the brass. The curtains' brass and
  the stove's door read the room's map; the windows' hardware uses a unified antique brass
  patina with coloured conductor multiscatter and a room-anchored niche reflection
  (`hardware_seen`) that blends room-facing niche surround, sunlit reveal and lace bounce,
  room reflections by material roughness, and pane glints on smooth rubbed brass. The
  floor's wax, the
  panelling's coat, the wallpaper's print and the painted wood read the room's reflection baked into a map
  from the room's middle (one level per roughness, corrected to the room's box, the level
  narrowed by how much nearer the surface is to what it sees than the map's middle is). The
  map holds no view out: where a ray from the surface reaches a window's glass through its
  niche, the view's light is added there, and on the walls a ray into a niche that misses
  the glass meets its reveal, sill or head, and a ray past a lace panel sees the cloth and
  what it lets through. Where the glazed bookcase stands between a wall's point and the
  window wall, the ray's run through its base, upper case and cornice hands that share of
  the lobe to the map at the case's face, which only ever darkens it (`glazed_between`); the
  paper's print and the panelling's coat beside the case no longer show the window through
  it. A point inside one of the case's boxes (its shelves, its wood, its doors' face, the gilt)
  leaves that box out where the line leaves through its front, soft over the lobe at the
  front's edges, and keeps it where the line meets the case's own side, back or boards
  (`own_box`). A point past the window wall's face (a reveal, a shutter, a casement) is in its
  niche from the start: `refl_wall` bounds its view out by the glass's outline alone. The sitting group does the same where the chairs stand (`suite_between`): one box round
  the group first, then the settee's seat and backrest and each armchair's, turned into its
  frame. On the walls each window, its glass and its lace count by the share
  of the lobe's footprint they cover (the lobe's width at that distance, stretched along the
  wall at a slant), the glass's share narrowed by the reveals, its view the outside's by
  direction through both panes at the ray's incidence. The niche's lining is lit by the shares of its view the glass, the
  niche's mouth and the lining across fill (`niche_lining`): the window's light through
  both panes at the glass's angle and past the box window's cavity, the room's from the
  probe at the mouth, and the sun through both casements as the point sees it. The light
  tuner's `--refl-wall cheap` (an option, off) reads the lining from the reflection map where
  the lobe meets it instead (`REFL_WALL_CHEAP`, on the walls, the oak and the paint): 2.8 ms
  less facing a hall bookcase at 2318 × 1932, a look of its own by the niches (task 155). By
  default (the light tuner's, and the app's, standard and high tiers; `--niche-map off` turns it off) the
  lining stays worked out but takes its light other than the sun's from the niches' map
  (`render3d::niche_map_on`,
  `render3d_gpu::niche_map_pass`, `NICHE_MAP`): `niche_lit` (the two probe lookups and the
  Fresnel's steps) a texel each centimetre on each window's two reveals, sill and head, 30 cm
  past their edges, twelve charts in an RGBA16F target of about 1.2 MB (its alpha the share of
  the view the lining across fills), one from the room's grid for the walls and the oak and one
  from the probe volumes for the paint, baked with the room's reflection; the lobe's point on
  the sill or head and on the reveal each read their face, mixed by their shares, and the sun on
  them is worked out per pixel as before. About 2 ms less in the case, corner and room views at
  2318 × 1932, a few edge pixels changed where two faces meet. On the coated floor the view's light
  is the outside's by direction (`render3d::outside_map`: `model3d::outside_light` through
  the glazing, the casements' members hiding more of it at a slant, the lower sash's and the
  upper lights' apart, less what the maple hides of each window's sky), over the glass each floor point sees through each niche past the
  table's top, the chairs' seats and the lace, taken in by the coat's GGX lobe as a linearly
  transformed cosine (Heitz et al. 2016, fitted for the wax's roughness). The lobe's long
  reach up and down brings the sky by a low sun onto the floor as a broad sheen under the
  windows. It is drawn at a quarter of the picture's size along the flat floor's reflection
  (`floor_view_pass`) and read bilinear by the coated floor. While the map is
  on and the floor has its coat, the floor draws with shaders that hold only the map's
  lookup (`FLOOR_REFL`, one for each of the floor's pieces). The analytic box's lookups
  were never used there, but compiled in, they spilled the floor's registers and doubled
  its time.
- **The camera.** AgX at an exposure metered once at the bake (the room's surfaces'
  log-average to 0.18), or on the board where the board fills the frame. The meter leaves
  out the cells the furniture hides from the room's middle (under the glazed case, behind
  the settee), which no view shows and whose near black took the average down. A season's
  grade follows as a light touch: autumn's white balance 1.1, 1, 0.85 and power 0.9 on AgX's
  curve. The camera adapts locally, as an eye does (`render3d::local_adapt`): a base of the
  picture's stops over grey, capped at 9 and averaged to a 32nd of the picture in four
  passes (`ADAPT_FRAG`), read edge-aware in the tone pass, takes 0.75 of the stops over 4
  off, so the sun's disc shows in its halo and the room keeps its metered exposure. The glow
  is picked from the light before it, so the bright panes and the sun bloom over the frames,
  the lace and the sills.
- **Comparing with Cycles.** `tools/blender/app_camera.py` puts Cycles' light through the
  tuner's camera (its metered exposure, AgX and grade), so only the light differs. At the
  reference view the app's sunlit floor is within 10% of Cycles' light, and the light the
  lace throws into the room within 15% of Cycles' on the ceiling, the floor and the far
  wainscot. The paper in shade is 0.7 of Cycles' light, short of its print's reflection, and
  the ceiling 0.8; the wainscot is 1.1 times it and the rug 1.2 to 1.5. A wall square to an axis
  reads its own probe layer, so panels standing out of it don't take the next layer in.

### The library's bookcases and books

Two open oak bookcases stand built into the hall wall either side of the door
(`room_shell::bookcase_at`, `bookcases.goose`): a folio base 0.45 m deep with its ledge on
the wainscot's line at 1.20 m, an upper case 0.30 m deep to the architrave's head at
2.84 m. They are part of the shell's mesh, made once when the room turns on. Their books
(`model3d::books`) are boxes with rounded spines, about 390 of them at 10 triangles each,
filled onto the shelves by size, sets together in runs of a few volumes, mostly in old
calf and half calf browns. Each spine samples a cell of a mask atlas
(`design/materials/books_atlas.png`, 1024 × 928 RGBA8 with four mips, 5 MB on the GPU;
its cells in `book_cells.goose`, both made by `tools/materials/books.py`), and `ROOM_FRAG`
colours it from a table of covers and labels in the room's block, picked by the code in
the vertex's material, with gilt, wear and the sun's fade. Inside a case the books and
the oak are darker under each shelf and toward the back, and `case_shade` keeps the sun
off what the case's ends, upright, shelves and books hide. The titles are baked into the
atlas; the fonts that set them stay with the baker.

### The library's rug

A rug 3 by 2 m lies under the games table, along the window wall, its middle 0.1 m
farther into the room than the table's. It is no mesh: the floor's shader draws it where
it lies (`ROOM_FRAG`'s rug, in the floor's material group), so it takes the floor's light
as it is: the sun's patches, the table's shadow, the baked probes and the corners' shade.
The shader lifts each floor pixel toward the eye by the rug's 8 mm to find its top, so
from a low eye the rug has a dark side and hides the floor just behind it; round the pile,
on all four sides alike, the floor is darker for 3.5 cm. The
pile is wool and matt: roughness 1 with no reflection at all, as Cycles' rug, and it holds
none of the floor's mirror. Its picture (`design/materials/rug.png`, 1200 × 800 RGBA8
at 2.5 mm a texel with five mips, 5.1 MB on the GPU) is ChatGPT's rug
(`design/manor/pieces/library-rug-01.png`, local) cut from its floor and scaled by
`tools/materials/rug.py`, which adds a little wear where the chairs stand. The pile's
colours are stored at the 2.2 gamma the shader decodes, so the room shows the picture's
own colours.
The light tuner's `--rug off` leaves it out.

### The library's stove

A pale celadon tiled stove stands across the corner of the hall wall and the stove's end
wall (`room_shell::stove`, `stove.goose`). In plan its front, four tiles wide (0.96 m),
faces the room's middle at 45°; from each end of the front a side, one tile with a reeded
pilaster, runs 0.22 m back square to it, and a return turns 45° and runs 0.30 m square
into its wall, ending 6 cm short of it. From the floor up: a tiled plinth and a base
moulding, a lower body 4 cm proud (the stove fired from the hall, so its front has no
door by default; a brass door 0.44 × 0.48 m can stand in the middle of it), the waist (a torus, a plain band and an ovolo, 1.21 to 1.37 m), an upper
body of six rows to 3.01 m, a frieze, and a cornice to the ledge's top at 3.40 m, 13 cm out, with the
crest on its bar set back on it. It is part of the shell's mesh, about 2,200 triangles and
the crest's 7,000: the
bodies are prisms round the outline, their front's two outer corners rounded 15 mm, and
the mouldings are their profiles swept round the same outline with sharp mitres, dying into
the walls 1 cm short of them. Where the returns stop short of the walls, each tiled stage
closes its body with a back out to its own face, seen only down the gap. The wainscot stops 2 cm past the plinth's return on both
walls (1.11 m from the corner). The strips from the corner to there, beside and behind the
stove, are painted plaster from the floor to the stove's top (3.40 m), so no sliver of
paper shows beside the stove; above it the paper runs whole over the stove to the room's
cornice. The paint is the paper's ground mixed with the room's limewash,
0.25 of the limewash (`shell_mesh::strip_tone`), a step lighter than the paper's
ground. ROOM_FRAG reads the mix from the
plaster's fraction.

The tiles are not geometry. Each face carries uv in metres along it and up, scaled to its
whole tiles (a moulding's front in four pieces, their inner joints square to it), and
the glaze (`ROOM_FRAG`'s `MAT_TILE`, in its own `ROOM_STOVE` group, which sees the room's
box sharply via `box_map` without the metals' brass, books, or window probe volumes) draws
them: the front's rows in running bond, the sides and returns stacked; the unglazed back
panels facing the wall gap are matte plaster (`MAT_PLASTER`).
Lime-grout joints that fade to their share under a pixel, each tile tilted up to 1.2°, a
cushion turned 0.6° at its edges and rolled over toward its joints within 8 mm, its glaze
pooled darker in a band inside the roll, its value and hue a little its own. The coat's
roughness is 0.035 on the tiles and 0.06 on the relief, and its sharp reflection's least
spread is 0.003 (0.01 elsewhere), so the windows' images are crisp and break tile by tile.
Within 1 to 1.5 m the glaze is crazed. A cell of the ornament atlas holds a periodic net of
bent cracks and a finer net inside it, as signed distances, with each piece's own value.
Each tile reads it turned, scaled (cracks 12 to 28 mm apart) and moved by its own, in one
tap. The cracks are fine lines stained a little darker, and each piece between them is
turned its own way, so the windows' images jog at the cracks. This crazed celadon is not
the default, nor is the white #cdd5be before it (roughness 0.08, softer images, no crazing:
`room_shell::stove_glaze_old`, the tuner's `--stove-glaze old`); the light tuner's
`--stove-glaze new` gives the celadon. One uniform and the bake's albedo.
The bands in relief are the same profiles, their segments coded per band: the small and
large egg-and-darts, the small eggs under the frieze, the frieze (a wave stem with a
rosette in each 0.32 m repeat, an acanthus spray on the sides) and the waist's running
wave scroll with acanthus along it. Their uv counts whole repeats along each face, and v runs 0 to 1 up the band.
The glaze reads the band's cell in the ornament atlas (`room_shell::stove_relief`,
`tools/materials/stove_ornament.py`'s `design/materials/stove_ornament.png`, which also
holds the doors' handle's relief), turns the normal by its slopes, and pools darker in
its cavity. Where the relief turns within a texel or two, what its normal loses a mip and a
half coarser widens the glaze's lobe and turns its sharp reflection to the room's wide
light, so the rims and grooves don't string dots.
The crest (`stove_crest.goose`) is -03's, 0.86 × 0.16 m over its bar and up to 47 mm
deep: a palmette of nine spoon-like leaves and, either side, two waves, broad bands with
a rounded rim. The inner rolls out of a spiral round a rosette, over the top and down
beside the palmette; its back runs out along the crest to a small curl, with an S-hook
below. The outer starts at the small curl's foot and runs low and long to an end volute.
Every curl rolls the same way, and leaves follow the waves. A flat plate fills the
outline behind it all. The ornament tool draws a half
of it as a height field, from the middle out, in two layers, and puts both on a 5 mm grid
(`design/materials/stove_crest.bin`, built in with `embed_file`): each point's front and
its signed distance to the outline. The shell builds each layer's mesh from the grid,
mirrored for the other half: each grid cell clipped to the outline, its front displaced,
a wall down the outline to the back, the backs left out as they face the corner. The
base stands on the bar. The lip, the wave's rim rolled over its crest, stands
off the base with a real gap behind it. The mesh gives the shape; its fronts' normals are
the crest's plane, and the glaze shades them by the drawing's whole normal, from two atlas
crest cells it reads by the fronts' uv, 0 to 1 out from the middle.
The room's baked light sees the stove as its pale albedo on the two walls behind it
(`room_light::STOVE_ALBEDO`), its crest's up to its outline's top, and under the physical
light it stops the sun's rays, its crest as a slab, and the sky and the bounce
(`room_light::make_blockers`), and throws back the sun it stops off its sunlit tiles, as
patches and a cell for each way its faces look. On the desktop tier, direct-sun shadows for the stove, open
bookcases, and glazed bookcase come
from the prebaked static interior shadow map (`render3d::shell_map`); on the phone tier
(`NO_SSAO`) and in mirror/reflection passes, `ROOM_FRAG`'s analytic `case_shade`
(`stove_shade`, `open_case_shade`, `glazed_shade`) casts them.
The bake reads the strips beside the stove with the same mix,
up to its top (`room_light::strip_albedo`). The light tuner's `--stove off` leaves the stove out,
`--stove-door on` adds the door, `--stove-crest off` leaves the crest off its bar, and
`--strip-tone K` sets the strips' mix.

The stove's defaults since 2026-12-09 (task 156). `--stove-glaze cream`
(`room_shell::stove_glaze_cream`, the stove uniform's x 2) gives a warm cream-white c. 1890
tin glaze, roughness 0.12 and 0.16, whose thickness swells over 7 cm a tile; under the
physical light its pipeline (`shaders::STOVE_PROBE`, `render3d::stove_probe`) reads the
room's reflection map (`refl_seen`) at binding 8 instead of the sharp box, with a horizon
fade where the turned normal reflects under its own face. `--stove-pilaster new`
(`stove_panel_pilaster`) gives framed panel pilasters with an attic base on the waist and a
moulded capital under the cornice, in place of the reeded strips and plain blocks.
`--stove-glaze old` and `--stove-pilaster old` bring the earlier look back.

### The stove wall's glazed bookcase

A freestanding mahogany bookcase stands on the stove's end wall near the window wall, 9.5 cm
off the stove's end, its middle 5.83 m from the hall wall and its side 0.33 m from the
window wall's wainscot cap (`room_shell::glazed_case`, `glazed_case.goose`), 2.50 m high
and 1.50 m wide. Its base,
0.90 m high and 0.42 m deep, stands on a plinth cut out into bracket feet and holds two
cock-beaded drawers with brass bails over two raised-panel doors, under a stepped ledge.
Pilasters stand at both storeys' front corners, 60 mm wide with chamfered edges, a sunk
panel, and a moulded foot and capital. The upper case, 0.32 m deep between them, has two
glazed doors of one pane each meeting at an astragal, one lock with its key on the right
door at 1.32 m, and a frieze and cornice over them; the cornice and the frieze scale with
the case's height (`GLAZED_TOP`), and the other heights follow from it. Five shelves run the whole width, densely filled with sets of leather books from
`books`. It is part of the shell's mesh, its wood in the oak group with the material's
fraction in two bands: the frame, each moulding's grain along its member and turning at
the mitres, and the figured leaves of the doors' fields and the drawers' fronts.

`ROOM_FRAG` draws both bands as French-polished mahogany (`mahogany`), read from an atlas
baked once with the room's oak (`render3d::bake_case`, `BAKE_FRAG`'s `case_at`), 1024 ×
1280 texels at 0.5 mm, half the side on a phone. The atlas holds half a leaf of crotch
mahogany beside its seam, whose feathers rise in chevrons from a darker stem and turn to
flame toward the edges, its darks easing into a deep red-brown rather than black, and a
repeating tile of quartered ribbon-striped mahogany. The fields and the drawers' fronts are
book-matched about their middle from consecutive leaves of one log: each door and drawer
reads the half leaf from a place and at a scale of its own (`CASE_LEAVES`, by its seam's
multiple of `LEAF_PERIOD`). Its two leaves meet stripe for stripe at the seam, and away from
it the left one drifts a little apart from the right one (a percent or two wider or
narrower, a few millimetres higher and wandering) and shows streaks of its own (the atlas's
fourth channel, added on one half and taken off the other); being turned over, it reads a
shade lighter or darker as the eye moves. The frame takes the tile along each member's
grain. The atlas holds the albedo and roughness, and a normal map with the polish's slight
undulations (kept eight times steeper, as 8 bits would round them away) and the fibres'
lean, read with the field's own gradients so its mips filter what a pixel spans. The lean
turns the stripes and flames lighter and darker as the eye moves. Each piece takes a tone
of its own, and the case a century's restrained wear: thinner polish on the arrises and
where hands go (the drawers' bails and keyholes, the right base door's keyhole, and round
the upper lock, most on the right door's meeting stile, where the model puts them:
`GLAZED_HANDS`), dark wax in the coves, the side toward the windows a little faded, dust on
the cornice. A patina can be baked into the corners' map's second byte, which `mahogany`
multiplies its albedo by (`corner_map::patina_at`, the light tuner's `--case-patina`, on
in the app at the middle tone): old wax and grime by how deep a point lies in a recess (the share of its sky
the case's own wood hides within a few centimetres), each piece's stain a shade apart, and
soft blotches 10 to 30 cm across; and a second pass's (`--case-frame`, `--case-stain`,
`--case-grime`): the frame and drawers lifted toward the doors' fields, each board's tone and
blotches read in its own map so they change at its joins, the frieze lighter, and grime in
bands along the inside corners. Its lighter stops are a little redder, its darker browner.
The atlas's own knobs (`--case-grain`; zeros give the look before) make the turned leaf's waves and the frame's straight
grain less regular and add flame streaks. Under the physical light a clear coat of an aged French polish (weight 0.7,
roughness 0.17, `render3d::case_coat`) reflects the room as a soft warm sheen, along the
normal faded toward the case's face where the pilasters' chamfers, the beads and the
arrises turn within a pixel, its lobe and its look into the room widened by their spread,
so they don't break into bright dashes.
The light tuner's `--glazed-wood today|new` shows the two walnuts it replaced (`walnut`,
`walnut_new`), its `--case-wood` and `--case-polish` the atlas's and the polish's knobs,
`--case-dark`, `--case-mid` and `--case-light` the atlas's three colours
(`render3d::case_colours`), `--case-veneer 1` the leaves as task 146
laid them and `0` the one half leaf mirrored alike on every field; the default 2 turns the
leaf, its grain along the wall, wavy and mottled (`--case-figure`). Each book's spine in its
shelves takes the share of the room before it that the boards over and under it leave
(`books::spines_seen`, in two dimensions, the ramp up the spine fitted to its two halves'
means); `--case-spines painted` gives the occlusion painted for the hall's cases.

The panes are a material group of their own (`GROUP_CASE_GLASS`) in the window mesh, drawn
blended before the windows' glass with a `CASE_GLASS` pipeline per tier. They reflect the
room, not the outdoors: box-projected from the reflection map under the physical light,
otherwise the room box's surface the ray meets lit by the room's light. A reflected ray that
reaches a window sees the view out through its bars. Under the physical light a ray that enters
a window's 0.8 m niche meets what stands in it first (`case_niche`): the shutters folded on the
reveal it heads for, the reveal past them, the sill or the arch's head, each lit as the niches'
linings are (the window's light through the glass from the outside's grid straight out, the
room's through the niche's mouth from the map's roughest level, the sun past both casements);
else the inner casement, its members lit by the room through the mouth, and past it the
outer opening, 1.1 m wide, whose reveal hides what lies beyond its edge. That view is
the park's own pictures along the ray through both casements' glass (`outside_pano`: the view
out with the 3D oak and its mound, drawn from the middle of the case's glass in 512 × 512 views
packed at once into a 512 × 512 octahedral map in the room's units by `pano_pass`, 2.1 MB, its
alpha the open sky, drawn again only when the view out or its light changes). The maple over it
is a picture of its own (`case_maple`, 1024 × 1024 with its mips, 11 MB), drawn once from the
glass and met on a vertical plane through its crown parallel to the window wall. The sun's disc
is left out of the panorama, which keeps its halo uncapped; the glass draws the disc with the
view out's own lines where the panorama's sky is open and the maple doesn't cover it, so the
reflected sun matches the sun seen straight, dimmed only by the panes and the glass's Fresnel.
The lace panels before the window are met at their folds (`case_lace`): the reflected ray is
stepped through the folds' depth, a quarter fold at a time, against the panels' own fold shape,
and where it crosses the cloth the lace is lit as its own shader lights it, the sun through the
casements and the trees on the fold's facing and the cloth's mean light on its two sides, more
on a crest than in a valley, at 0.15 of that light (`CASE_LACE_LEVEL`), so the sunlit cloth is
no brighter than the window beside it; its cover from the lace's mask lets the rest of the view through.
The map holds the lace too, as the room's middle sees it on its way to the wall: where that line
crosses a panel, the room's reflection is read on the wall beside the panel (`case_past_lace`),
so the cloth shows once, where the reflected ray crosses it. Each pane is tilted a little and waves a little, so the reflection
breaks pane by pane; under the physical light it is near-flat plate glass (the windows' seating
tilt and bow at a quarter, their rolls at 0.04), keeps a little dust (a quarter of the first version's) along its putty and in its
corners, and reflects its two faces' Fresnel, at most 0.4, the room's reflection read at
level 0 and no film (`render3d::case_refl`'s z and w, 1 and 0.3 before task 157; the
light tuner's `--case-refl`). The reflection map is baked from
1024 × 1024 views into a 1024 × 1024 octahedral map with six levels (22 MB with the filter's source, the
views made for the bake and released after, about 25 ms to bake on the Mac). The views are drawn about twice as dense as
the map, and each map texel takes the views at four places inside it (a rotated grid,
`REFL_PACK4_FRAG`), each from the view whose cube face holds its direction, so the room's edges
come into the map filtered rather than stepped; the panorama is packed the same way. The
case's glass reads the map's sharp level by a cubic B-spline (four bilinear taps,
`case_refl_sharp`), so the lace's and the casements' upright edges stay smooth where the map is
magnified; the other surfaces read it bilinearly. The
reflection exists only on the desktop tier under the physical light (the light tuner's), and not
on ngfx; the phone tier has none. On the desktop tier, direct-sun
shadows on and inside the case come from `render3d::shell_map` (the glass panes live in
`g.window_ib`, so sun enters through them and is shadowed by the real mullions, stiles, and
shelves); on the phone tier (`NO_SSAO`), analytic `case_shade` (`glazed_shade`, checked
against the model by `test/model3d/glazed.goose`) shades it, and the corners' map shades
the floor and the walls round it. Under the physical light the bake takes the case as a
blocker, so the paper and the panelling on its hall side get a soft shade from the window's
sky, and the reflections on them meet the case instead of the window past it. The light
tuner's `--glazed-case off` leaves it out.

### The chairs at the games table

Two oval medallion side chairs of the 1860s stand at the games table, one on the board's
axis behind each player (`mesh::chairs`, `chairs.goose`), as `library-autumn-02` has them:
turned and fluted front legs under square blocks with rosettes, a serpentine apron of
three bands, a plump domed seat, back legs sweeping back to sabre feet and rising in one
piece into a carved frame round an upholstered back, padded in front and behind, a small
crest on its top. The back's line follows the side render's: it leans about 10° at its foot,
14° in its middle and 28° under the crest. The back is built flat and bent along that line.
The frame and the apron are profiles swept along their lines (`mesh::sweep`), the legs
lathes with their flutes pressed into the mesh, the back legs `mesh::bar`s, the pads rings
over the rail's and the frame's lines, about 13,000 triangles a chair. The far player's
chair stands close in, its seat 6 cm off the top's rim; the near player's is pulled 0.25 m
out and turned the other way, so the room looks used. Their feet stand on the rug's top.

The chairs are built into the table's mesh after the table, so every pass that draws the
table draws them too (the depth, the screen occlusion, the floor's mirror, the table's own
shadow map), and `TABLE_FRAG` shades them on the room's probes on the table's axis, at the
room's exposure at every height (`room_light_at`'s `in_room`: the top above its height is
lit at the board's, and the backs rise past it), without the board's shadows, which only
what stands at the top's height takes (`at_top`). Their shade is baked into the vertices'
occlusion, as the probes can't see it: the pads darken toward their rolled edges and the
frame, the braids and the frame's faces turned to the pads are darker, and the apron's
foot and inside and the legs under the seat are in its shade. Their
wood is the base's flame mahogany, darker and a little less red, so it matches the
polished top beside it. Their cloth is a cream floral tapestry, a tileable 240 mm tile
(`design/materials/tapestry.png`, `tools/materials/tapestry.py`, `render3d::put_tapestry`,
slot 8 of the table's room pipelines), matte. A gimp braid edges the cloth where it meets
the wood. The table's map is fitted to the top and both chairs, at 2048 × 1024, so the
chairs cast the sun's shadow and take the table's. The floor darkens round their feet
(`ROOM_FRAG`'s `chair_hides`, as `base_hides` does for the table's legs). Only the room
shows them: the game never builds them, and the light tuner's `--chairs off` leaves them out.

### The library's shutters and doors

Each window's reveals hold a pair of working shutters folded flat
(`shell_mesh::shutters`, `room_shell::SHUTTER_*`): a panelled front leaf 0.325 m wide on
three brass knuckles at the lining, a plain back leaf behind it on two more, the 58 mm
stack outside the daylight, the middle window's right pair standing 14° ajar. Each door's
two leaves hang 1.5 cm behind the wall's face in a rebate, 4 cm thick with 3 mm joints,
the right leaf with a meeting bead and the brass lever furniture, three knuckles a
leaf on the outer jambs (`shell_mesh::door`). The furniture (`room_shell::door_handle`)
is a long escutcheon with arched ends and a raised rim, a stepped boss, a turned lever
with collars, a pear-shaped grip and a finial, domed screws, and a keyhole through an
oval surround into a dark cavity; its palmettes, the rim's inner bead and the screws'
slots are a relief map in the stove's atlas, read by the vertices' uv. They are part of
the shell's one mesh, in its paint and the windows' hardware's metal; the hinges are lathed (`shell_mesh::lathe`), the bead
swept upright, their normals smoothed as the mouldings' are. The baked light sees the
stack's face in front of the lining and the niche's opening narrowed to the stacks'
front edges (`room_light::open_half`). The wainscot's cap returns 1.5 cm into each reveal, its
end square 5 mm before the stack's front edge (`shell_mesh::cap_return`). The light
tuner's `--shutters off` (H) leaves the shutters out and the cap's return 6.5 cm, making
the mesh and the bake again ([why](../decisions/rendering.md)).

### The painted wood

The doors, their linings, architraves and plinth blocks, and the windows' casements,
linings and shutters are old white oil paint on pine, kept quiet: what shows at standing
distance is the joinery's shape, and the paint's own detail shows only close up and in
grazing sun ([why](../decisions/rendering.md)).

- **Shape** (`room_shell`'s `joinery.goose`): every arris that shows is rounded by the
  coats, a fillet strip 1.2 mm on the doors and 0.9 mm on the windows whose normals turn
  from one face's to the other's; the panels' quirks are 40% shallower. Each stile, rail,
  bar, panel and architrave is tilted by its own small angle (0.2°) and each panel's field
  cups 0.8 mm across its width, so the pieces catch the light a little differently.
- **Lines**: each painted vertex carries the distance to the nearest joint and to the
  nearest recess (its uv, metres). The shader draws a 0.3 mm hairline, half as light,
  where a rail meets a stile, a bar a rail, and at the architrave's mitres and its foot,
  and a 3 mm band of grey-brown dirt in the quirks, at the bevels' feet, along the glass,
  where the sashes meet the frame and where the architrave and plinth blocks meet the
  wall; both filtered over the pixel. A fillet's normal, read past its strip's edge, is
  held within 46° of the strip's plane, and a fillet under a pixel takes the normal of the
  face that faces the eye more, so its edge doesn't dot and crawl. The pieces' faces meet
  vertex to vertex, with no cracks for the glass to show through.
- **Relief** (`room_shell::relief_tile`): one 512-texel tile, 256 mm of paint, made at
  startup in about 25 ms (1.4 MB with its mips): brush ridges laid off along the grain in
  64 mm bands, pine latewood every 4 mm and an orange peel, a few micrometres high. Laid on
  each face's plane along the piece's grain (up, or along the wall), it tilts the normal
  (half as much on a window), widens the sheen where its slopes spread under a texel, and
  makes the sheen uneven over tens of centimetres. It never changes the colour.
- **Colour and sheen**: `#c6beae`, each piece's tone a percent either way; roughness 0.36
  on the doors and 0.42 on the windows (`surfaces::Look.paint_quiet`). Under the physical
  light the sheen reflects the room's map and the windows past the glass as the walls do
  (`refl_wall`, the pipeline `paint_physical`), so the doors' stiles and bevels catch the
  windows at a grazing angle, each window by GGX's share of the lobe (its long tails), not a
  box's; under the old light, and in ngfx, which has no map, it reads the probes' wide light.
  The slow tap's roughness mottling is half as strong on the doors as on the windows.
- The material's fraction says a piece's tone, its grain and whether it is a window's
  (`room_shell::paint_mat`). The light tuner's `--paint-relief K` scales the tile.

### The sills

The windows' sills are a Vasalemma-type limestone, a whitish-grey crinoidal stone, honed,
and worn as a sill wears: the detail shows close up, and at standing distance the sills
read as pale stone with a soft nose ([why](../decisions/rendering.md)).

- **Shape** (`room_shell::sill_slab`): a slab 5 cm thick, its nose 8 cm out of the wall
  and 5 cm past the niche each side, over the niche's floor to its back. Its uv carries
  the metres along the wall and the distance from the nose's top arris, back over the top
  and down the nose and under it, which the shader reads for everything below.
- **Speckle** (`room_shell::stone_tile`): one 1024-texel tile, 256 mm of stone at a
  quarter of a millimetre a texel, made the first time the shell shows (5.6 MB with its
  mips). It holds faint clouds, pale and darker crinoid grains of 0.3 to 1.4 mm and a few
  dirt-filled pores, as a factor on the stone's colour (`surfaces::Look.stone`) whose mean
  is 1, so the baked light's albedo for the sills still holds. The tile lies unfolded over
  the top and the nose, so the grains run on round the arris.
- **The polished band**: the top is polished from 25 to 70 mm behind the arris, its edge
  and strength in patches; the roughness falls there from the honed 0.55 to about 0.33.
- **The arris** is eased in the shader, not the mesh: within 4 mm of the arris the normal
  turns toward it, up to 45° at the arris. Where 4 mm is under a pixel, the turn spreads
  over the pixel and weakens, so the edge doesn't dash. About one chip in each 30 cm,
  0.8 to 2.5 mm across the arris, is paler and rougher, its face at an angle of its own;
  it fades as it falls under a pixel.
- **The nose's foot**: the nose darkens toward its foot, by 6% in sRGB at the foot and
  under it.
- **The dust**: a grey, matte line before the inner casement's frame, fading over 2 cm,
  in the tile's patches.

### The window view

What the eye sees of the low sun at the windows, each part in the pipeline it belongs to
and a strength over its look's in `render3d::window_view` and `sun_veil`, 1 as made
([why](../decisions/rendering.md)):

- **The lace's hang**: the panels' inner edges hang 0.15 m further over the openings than
  as made, on all three windows, all along the drop (`room_shell::LACE_HANG`,
  `hang_lace`); the outer edges stay, so a panel hangs wider and less gathered. The mesh,
  the tie's settling, the bounce's lace cells and the probes are made again when it
  changes, and the sun's lace shadow (`LIGHT_FN`'s `lace_edges`) takes the same hang from
  the block (`shell_mids.w`).
- **The tie-back** (`curtains.goose`): a tilted plane sets the lace's gathering
  height, with its low point toward the knot on the room side. The cord follows the hull
  of the panel's folds in that plane (`hug_ring`). The window-side return arc is
  omitted between the sides of the bundle, with the visible ends tucked into the folds.
  A chain settled by Verlet steps gives the slack run to the hook (`settle_tie`).
  The two tails and their tassels hang plumb or rest on the cloth below the tie
  (`hang_tail`).
- **The lace in the sun** (`ROOM_LACE`): the sun on its
  back carries the bars' and leaves' shadows at their full depth, not lifted by the room's
  shade floor, and the lit cloth lets 60% more of the sun through where it falls
  (`LACE_GLOW`). The sky and park it sees behind it (`curtains.goose`'s `sky_behind`, a
  vertex's share) are the casements' glazed opening's, softened 0.1 m for the glass's
  depth behind it, not the niche's arched outline.
- **The lace in the shade** (`ROOM_LACE`): the room's fill on the lace is half where
  neither the sun nor the sky behind the niche reaches it, and less in its folds' valleys,
  by 1.5 times what the folds beside a point hide of the room (`curtains.goose`'s
  `fold_hidden`, baked into the vertex, up to 0.4), so the deepest keep 0.4 of it
  (`render3d::lace_shade`).
- **The lace's light below** (`LIGHT_FN`'s `shell_open`, every group): of the sun the lace
  stops, 0.35 scatters on forward into a cone about 25° across (`LACE_FORWARD`,
  `LACE_CONE`; the panel's outline blurred that wide times its pattern's mean stop, from
  the same `lace_shadow` call), through the casement's mean glazing (0.7), so a soft pale light lies round
  the lace's shadow on the sill, the reveals, the wainscot and the floor, moving with it.
  It comes only from lace the sun reaches through the glass: the cone's light is cut to the
  casements' glazed opening (`glazing`, the blind frame's, blurred as wide as the cone), so
  no light passes the frame, the sashes' surround or the niche's plaster.
- **The lace's shadow**: a little softer than the bars' (`LACE_SOFT`, 0.6 cm a metre over
  the sun's own penumbra), so its pattern shows on the patch's sides where the lace hangs
  in the sun's path through the glass.
- **The sun's veil** (`OUTSIDE_FRAG`): a third, broad term round the sun's disc, a
  gaussian 10° wide at 0.5 of the sky's core colour (`SUN_VEIL`), over the halo's 1.2° and
  4°. No rays.
- **The glass's film and scratches** (`ROOM_GLASS`): a 1024-texel tile 0.512 m across,
  half a millimetre a texel, made in code when the shell first shows (`model3d`'s
  `glass_tile`, 5.6 MB with its mips, about 210 ms on the Mac): 50 cloth wipes laying the
  film, thinner inside each and gathered at its edges, and 35 rubbing arcs and 12
  straight wipes as hairline scratches about 0.35 mm wide. Each window and
  sheet takes it at an offset of its own. The film scatters 0.0015 of the sun through it
  forward (Henyey-Greenstein, g 0.75), so it shows only toward the sun; a scratch glints
  where the sun's light leaves along the cone round its groove (`s = t · (l + v)` near 0,
  its width widened by the pixel's footprint), within about 14° of the sun. Both take the
  sun through the outer bars and the leaves at the glass, add light over what the glass
  shows, and are skipped past 35° from the sun.
- **The board and the table in the room** take the sun through the shell's windows as the
  room's surfaces do (`shell_open`): their room pipelines are compiled with `SHELL_WINDOWS`
  and read the shell's fields and the lace's mask from a block of their own
  (`shaders::LIT_SHELL`, `TABLE_SHELL`, `render3d::ShellBlock`). Without the shell they take
  the game's window, as the game does.
- **Where the table and the board stand**: the shell is built round the games table, its
  middle the room's frame's origin (`room_shell::LIBRARY.table`), and the room's frame turns
  with the key, so the board's turn in the room is the key's azimuth less the sun's turn
  across the wall. Where the table moves, the shell's mesh, its corners' map, the view out
  and the probes are made again (`render3d::Gpu.shell_table`, `light_key`). The room's table
  can turn under the board (`Gpu.table_turn`): its mesh turned about its axis and its top's
  figure read turned back in the room's table pipelines (`TABLE_ROOM`, `TableBlock`'s
  `shape.zw`); the game's table never turns.
- **Dust in the sunbeam** (`DUST_VERT`, compiled with `SHELL_WINDOWS`): the main menu's
  scene's only, never the game's; in the light tuner's table-window view, real dust's points in the sunbeam's own volume over the
  games table (a box sheared along the beam, 1.0 m along the wall, 0.6 m up from the top,
  0.95 m along the beam round the board), denser round the board, each lit by
  `shell_open`'s direct sun at its place and not drawn where none reaches. A point is a
  Gaussian footprint of fixed size on screen carrying the light the mote scatters: the sun
  as the room's surfaces take it × its cross-section × its phase × pixels a metre squared.
  Fibres are projected lines half a point's footprint across (sub-pixel, their light kept),
  and flakes glint for a few frames as they tumble.
  The air moves them in world units: a drift, a rise, settling by size and divergence-free
  swirls. `--dust off|points` (500 points) switches them (D), `--motes N` sets their
  number, `--mote-fibres` the fibres' share (0 none) and `--fibre-width` their width
  across (0.5 of a point's). With the lens on, each point is the lens's disc with its light
  spread over it.
- **Haze in the sunbeam** (`haze_pass`, `HAZE_CROSS_FRAG`, `HAZE_FRAG`; the tuner's `--haze`,
  off by default, with the room's pre-pass): the sun scattered toward the eye by the room's
  air along each view's part inside the beam, added into the HDR target before the glow.
  Every point of the room maps along the sun onto the outer glass's plane, so the beam is
  its cross-section there. A small pass draws that cross-section each frame into an atlas of
  576 × 384, a slot a window: the panes' exact coverage (`render3d::haze_panes`, each sash of
  the outer glass cut by one of the inner glass's and the niche's opening, a product set of
  columns and rows), times the lace and the tree, sharp in red and blurred in green. The
  haze, at the pre-pass's half size, carries each pixel's view from the eye to its surface
  onto that plane, a segment there, and averages the atlas over 12 jittered taps along its
  part in each window's slot, from red to green as the sun's disc widens the bars' shadows
  with the depth from the glass. That lit length × sigma × a Henyey-Greenstein phase × the
  room's sun is the pixel's haze. `--haze off|menu|game` set sigma, the user's levels for
  the main menu's scene (3e-3 a metre, its stripes softer) and the game's (4e-4), `--haze-sigma
  S` any other, `--haze-look G,EVEN,TAPS,SOFT` the phase, the taps and the stripes' softness, `--haze-toward K` softer stripes looking toward the sun, and
  `--haze-res half|full` the size.
- The light tuner's Z switches all of these off and back, Y the hang (0.15 or 0), D the
  dust; `--lace-hang`, `--lace-sun`, `--lace-scatter`, `--sun-veil`, `--glass-film`,
  `--scratches` set each, 0 off, and `--view table-window` is the view from a chair behind
  the games table into the middle window.
- **The maple as geometry** (the light tuner's `--tree-draw off|wood|all`, `all` by default
  in the tuner with `--tree-wind on` and its whole-maple shadow, off in the app; `src/model3d/tree_mesh.goose`, `render3d::tree_geometry`,
  `shaders::TREE_*`): the hero maple, from the Espoo QSM scan where its local file is
  (`trees::grow_qsm_maple`, `--maple qsm[,HEIGHT_M[,YAW_DEG[,DX_M[,DZ_M]]]]`, the default;
  `tools/qsm_maple.py` writes it), else the old-leader maple grown whole (`--maple habit`),
  culled to what the windows show or cast through them, drawn in the board's pass after the
  room's opaque groups. Cycles' export grows the same tree (`tools/blender/README.md`). Its trunk,
  limbs and branches are tubes with a bark tile made at startup; its branchlets and twigs
  ribbons turned to the eye, at least a pixel wide and faded by their true width, drawn
  last and blended. Its leaves are the leaf atlas's cards, one instance each from a
  storage buffer, cut by alpha-to-coverage in gfx's multisampled passes, by a dithered alpha
  test in ngfx and with one sample; lit from the front by the sky and the sun,
  from behind by the sun through the atlas's back colour, stronger toward the sun's own
  way. Every vertex and leaf carries its share of the sun and the sky through the crown,
  from a grid of the whole tree's leaves baked when the tree is grown (about 70 ms on the
  CPU, the atlas and bark 60 ms more once). The crown past the far plane is squeezed in
  front of it in the vertex shader. `--tree-light`, `--tree-look` and `--tree-tint` tune
  its light. Each limb's bark tile starts at a shift of its own. While it draws, the view
  out's near trees (the oak's picture, the park's cards, `tree_seen`) are left out of the
  main view; the far band and the sky stay, and the mirror keeps them all.
- **The maple's bark, junctions and roots** (bark on by default via `trees::bark_maple` and
  `TREE_WOOD_FRAG`, with light-tuner knobs `--tree-relief`, `--tree-scatter`, `--tree-rough`,
  `--tree-detail`, `--tree-albedo`, `--tree-lichen`, `--tree-spec`, `--tree-moss`; junctions
  and roots behind `--tree-junctions`, `--tree-roots`, `--tree-wood-tier`, off by default,
  `trees::shaped_tubes`). The bark tile is grown once at startup as cracks opening over time
  (about 67 ms for `bark_maple`), kept at four ages in two textures (height and cavity) plus
  a third detail texture (fibrous/gritty cork micro-relief, secondary cracks, tonal drift,
  and sparse crustose lichen), blended by the wood's radius so twigs stay smooth and the
  trunk is deeply furrowed. `bark_maple` covers 250 × 1000 mm with narrow ~23 mm ridges, a
  three-level furrow hierarchy, sloping flanks, and chipped crests; `TREE_WOOD_FRAG` applies
  dual-layer world-space anti-tiling (a mirrored, 0.74× stretched second layer sampled with
  `textureGrad`), macro tonal breakup, dark *Acer platanoides* linear albedos, age-scaled
  Oren-Nayar roughness (default `0.82`), grain-coupled vertical-runoff moss (default `0.65`,
  matte), matte specular (`0` default, optional horizon-masked dry GGX), and zero scattering
  on mature bark. The shader takes
  the normal from the height's slope (central slopes on high, forward on standard, screen
  derivatives on phone), darkens the sky in the cavities, shadows the sun in them, and
  supports `--tree-rough` (Oren-Nayar) and `--tree-scatter` (shoots only).
  With junctions on, the wood's tubes are rebuilt with collars, a swelling round each
  branch's foot on its parent, the foot welded under the parent's skin, and the parent's
  grain bent round it; with roots on, the trunk's lowest rings follow the trunk and its
  roots as one surface, out into the lawn. The tube triangles grow from about 17,000 to
  82,000 on high, 30,000 on standard, 20,000 on phone (no roots).
- **The maple's growth past its habit** (the light tuner's `--tree-elbows`,
  `--tree-gravity` and `--tree-shed`, each off by default and in the app;
  `trees::Growth`, `src/model3d/tree_skeleton.goose`; `tools/tree_dump` takes the same as
  `--elbows`, `--gravity`, `--shed`). Broken leaders: in wood 5-35 cm across a limb's axis
  ends as a stub on its old way, and the side shoot takes over, thinner, turned 30-50°.
  The gravity layer, in place of the habit's sag: each segment bends at its foot by the
  wood it carries against a beam's stiffness by r⁴ (Stava et al. 2014), capped by Stava's
  largest angle, then turns back toward the way it grew, young wood most; upright wood
  doesn't bend, twigs turn with the wood they grow on, and leaves with their twig. The
  shedding (Palubicki et al. 2009): a branch whose twigs see less of the sky than a
  threshold, through a grid of the twigs' full-leaf foliage, dies, some branches left as a
  stub. With gravity or shedding on, the tree is grown whole, shed, bent, and only then
  culled to what the windows show or cast; the culled tree is cut from the whole one. All
  three on, the whole tree grows in about 15 ms on the CPU instead of 7.
  `--tree-elbow-plane` turns each broken leader's side shoot in the limb's upright plane,
  down on a rising limb and up on a level one, and back most of the way a segment or two
  on, so the limb steps as a zig-zag. `--tree-limb-angle ON,DOWN,DOWN_V` sets the limbs'
  angle off the trunk by Sapling's down angle, `DOWN - DOWN_V × high²` with `high` the
  share up the trunk's limbs. `--tree-hanging-twigs` makes branches leaving the underside
  of near-level wood hang: each segment turns toward the ground by Weber and Penn's
  AttractionUp times its declination, less in wood thicker than a centimetre.
  (`tools/tree_dump`: `--elbow-plane`, `--limb-angle`, `--hanging-twigs`.)
- **The maple's leaves in plates** (the light tuner's `--tree-plates`, `--tree-tilt`,
  `--tree-bend` and `--tree-leaf-mesh`, each off by default and in the app;
  `src/model3d/tree_leaves.goose`; `tools/tree_dump` takes `--plates`, `--tilt`, `--bend`).
  Each twig's leaves grow only on its current shoots: the tip's pair and one a quarter turn
  below, and short shoots of one pair along it; the lower leaf of a pair is larger on the
  longer stalk, and the stalks spread the blades into one layer, optionally nudged apart in
  plan. Each blade's tilt from level is drawn from measured Norway maple tilts for the
  season (summer to October) and its height in the crown, with a little more sag inside and
  low. Each blade is flat, cupped up, or one of four sagging shapes, by an amount and a
  twist packed into its card; the shapes are bent once when the tree is grown and stored
  before the cards in their storage buffer. The high tier draws each leaf as a 21-vertex
  fan hugging its outline, the standard tier as the card in four rows bent along its
  midrib, phones flat cards; the ngfx build draws flat cards. With gravity on, blades keep
  their way while their twig bends. All on, with the skeleton's switches and three short
  shoots a twig, the whole tree grows in about 52 ms on the CPU, 28 ms of it the nudge,
  and the fan costs about 0.04 ms a frame on a desktop GPU.
- **The maple in the wind** (the light tuner's `--tree-wind off|on`, off by default and in
  the app; `shaders::WIND_FN`, `TREE_WIND`, `TREE_FLUTTER`): the wind that moves the
  room's shadow of the tree (`WIND_FN`, which `LIGHT_FN` and the tree's vertex shaders
  share; `rooms::wind_at` on the CPU) moves the geometry too. Each vertex and each leaf
  takes the shift the shadow lookup uses at its own point on the shadow's map: the layer's
  drift and gust, and the branches' sway for the branch wind, so a leaf and its fleck on
  the floor move by one vector. The trunk stays; a vertex moves toward the leaves' shift
  by its flex. On the high tier (HDR) each leaf also turns a few degrees about its stalk
  (`--tree-flutter DEG,RATE`, 6 and 9); the standard tier's leaves hold still at the
  shadow's moment. Off, the pipelines are made without the wind and draw as before.
- **The maple's card** (shelved until needed, 2026-11-24; the light tuner's `--tree-card off|on|main`, off by default and in
  the app; `render3d::make_tree_card`, `shaders::TREE_CARD`, `CARD_VERT`, `CARD_FRAG`):
  the geometry drawn once, still, into a 1024 × 768 RGBA16F picture with premultiplied
  coverage, 4× multisampled and resolved, with mips, from the main menu's eye onto a plane
  at the leaves' mean depth. It is drawn again only when the tree is grown again or its
  light or the sun's direction changes, never in the steady frame loop. It is drawn as one
  quad in the view out's place: in the floor's mirror (`on`), and in the main view instead
  of the geometry on a phone, which has no mirror, or with `main` to compare the two. Its
  light leaves as the view out's does: the mirror's light, the HDR's toe, or tonemapped
  and dithered.

### HDR and the depth of field's groundwork

The scenic views are drawn for a depth of field to come (the menu's scenes, never the
game), in steps that each show alone in the light tuner
([why](../decisions/rendering.md)):

- **The lens** (`render3d::Lens`): a disc's radius at a distance d along the view is
  aperture × |1 − focus / d| of the scene's width, at most the near cap before the focus
  and the far cap behind it (2.4%, 4.5% and 4.5% by default, the focus in metres). Off,
  nothing reads it; on, the dust's motes take their discs from it, the near cap holding
  the nearest.
- **HDR** (`render3d::hdr_shown`): with the shell's view out, 4× MSAA and the screen's
  maps (the high tier's), the board, the pieces, the table, the room, the view out and
  the motes draw with pipelines of their own (`shaders::HDR_OUT`, `HdrPipelines`) into a
  multisampled RG11B10F target, resolved into one of the scene's size; each writes its
  exposed light with only its tonemap's toe taken off (the room's and the view out's on
  the luminance, the board's and the table's on the least channel). A full-screen pass
  after (`tone_pass`, `HDR_TONE_FRAG`) adds the glow, applies the shoulder, the grade and
  sRGB, with a dither of under half a level, into the picture the upscale takes as
  before. Where RG11B10F can't be drawn into and sampled, RGBA16F. The 8-bit path stays
  for everything else: the game, the standard and phone tiers, the tuner's views of the
  room, the table before the room's light is baked.
- **The glow** (`glow_pass`, `render3d::HdrGlow`): from the resolved HDR light, what is over
  a threshold (1, a soft knee of 0.5) picked into a quarter of the picture (each texel a
  tent over 8 × 8 pixels from sixteen taps, each tap thresholded, so a thin strip of sun
  moving across the texels' rows doesn't pulse), halved five
  times (a dual filter: 5 taps down, 8 up) and widened back, each level blended over the one
  above by the reach (0.65); the tonemap's pass adds it times the strength (0.06). So the
  sun and the sky bleed over the leaves, the bars and the frame in front of them. Six
  RGBA16F levels, 3.8 MB at 3024 × 1890. The light tuner's `--glow
  STRENGTH,THRESHOLD,KNEE,REACH` and `--glow-levels N`.
- **The sun in the view out** (`OUTSIDE_FRAG`, `render3d::SunLook`): its disc's radius,
  limb darkening, edge and brightness over the sky, the haze's halo as a tight core and a
  wider glow round it, and the broad veil; and the tree outside seen against the sky from
  its shadow's map looked up along the view (`tree_seen`: its density, its reach from the
  sun, its leaves' back light, its sharpness), off by default. In HDR the tonemap can add
  the eye's veil round the sun, scaled by how much of the sun the leaves and bars leave
  open (read from the glow's smallest level), faint by default (strength 1, a third of look b's). The light tuner's
  `--sun-look made|veil` and `--sun-disc`, `--sun-glare`, `--sun-tree`, `--sun-eye`.
- **The depth** (`depth_pass`): with HDR, while the lens is on or its view is shown, a 1×
  depth-only pass at the scene's size into a sampled DEPTH32F target (DEPTH16 where that
  can't be sampled): the board and opaque pieces, the table, the room in one draw, and
  the glass and lace's mesh, where the glass writes nothing and the lace writes where its
  thread covers half the pixel or more (`LACE_DEPTH_FRAG`). The view out writes none, so
  it stays at the far plane.
- The light tuner's Lens section holds them: `--hdr on|off` (X; on), `--dof on|off`,
  `--focus M` (0 keeps the focus on the view's target), `--aperture PCT`, `--dof-caps
  NEAR,FAR`, and `--lens-view depth|coc` (1), the distance on a log scale or the lens's signed disc over the picture
  (`DEPTH_SHOW_FRAG`).

At 3024 × 1890 the HDR target's resolve adds 23 MB (RG11B10F; 16 MB at the 4.1 MP budget),
the multisampled target is the 8-bit one's size, and the depth adds as much as the
resolve; ngfx's multisampled targets are transient, so it adds only the 1× ones.

### Board and pieces

- **The flat board**: the theme's squares in a raised lip 1.1% of the board's width,
  corners rounded 1.6%, a soft shadow under it. The lip is the dark square's color with a
  line of the light square's on its outer edge.
- **Pieces** are SDF discs filling 78% of a square, flat-topped and matte, with a groove
  at 70% of the radius, only the outer edge rounded, and a short soft shadow.
- **Kings** are a setting: crown, stack, or auto (the default: a crown on the flat board,
  a stack of two discs on the 3D one). It applies to the game, the winner's piece, and the
  preview.
- **Native form** (`src/app/draw.goose`): the blurred photograph, the board's shadow, lip,
  squares, and marks are one full-screen fragment pass worked out at `gl_FragCoord`; the
  pieces are one instanced draw of quads pulling `{center, radius, lift; black, king,
  selected, opacity; must capture, side to move}` and drawing shadow, side, face, crown,
  and rings, top row first.
- **States**, in the theme's glow: the selected piece lifts and takes a glow ring. With
  move hints on, a target is a dot and a capture's stop a ring. On mistakes only (the
  default, `docs/product.md`) a wrong move flashes a red ring twice and the pieces that
  must capture pulse a red ring (`#ff5a4a`, every 1.4 s); under the majority rule the
  pieces the legal captures take pulse too (`board::outnumbered`). A piece that must
  capture shows how many it takes as pips on its ring (`board::takes`, `board::counting`),
  one larger red pip with the number past five. The last move's squares are tinted with
  the glow at 16%.
- **Multi-jump captures** are tapped or dropped by their last square, or stop by stop along
  any of their ways (`board::follow`, `rules::ways`): the piece waits on each stop, the
  pieces it jumped see-through (`board::TAKEN`) until the capture ends; it is never
  finished by itself. A square merely passed over is nothing (`board::passes`). A wrong
  square leaves the waiting piece (`board::missed`): the first miss pulses what remains to
  take, the second lights the next stops. Undo while a piece waits unwinds the capture
  (`board::unwind`). A puzzle (`Board.by_hand`) shows none of these.

**The 3D board** (`src/board/view3d.goose`, plain math): the
board in perspective, 52.5° down with a 31° field of view, fitted into a screen rectangle
by a scale and shift in clip space; 65° down in portrait (`panel::PITCH_PORTRAIT`). A tap
becomes a square by a ray through the perspective. Each frame's instances are filled from
the flat board's draw lists (`board::build_frame_pieces`), so both views follow one state.

- **The screen round it** (`panel::corners_in`): the corner panels as above, the board as
  large as clears them.
- **The camera buttons** (`gui::floating`): View cycles the rest angle and the top view
  (74°), Zoom frames the playing field (landscape only), Showcase lets a drag turn the
  board ±35° and tip it 35° to 80° (a drag past a limit turns back only from where it
  reached it); each eases over 0.6 s. The camera is plain data in
  `board/rig.goose`; `panel::apply_camera` fits it each frame. The zoom stands at the
  room's bottom at the rest angle and in its middle in the top view; on a desktop the top
  view's room reaches to a gap above the window's foot, and the board sits lower where
  what each side has taken holds it down. The game's view and
  zoom are kept in the player's file and come back at launch (`rig::choose`).
- **Against a friend** the game starts in the zoomed top view (`rig::across_table`); with
  Turns it starts at rest and the board turns 180° after each move, the light keeping its
  place on screen (`render3d::turn_light`).
- **Every screen with a board** shows the 3D board when chosen: home and settings fit it
  into their room (`view3d::square`); a drag that starts on their board, off the UI,
  moves the showcase camera (`rig::drive`, `shell::drag_board`), drawing only on the
  frames it moves. The two screens share the camera (`Shell.cam`), eased back to rest over
  the transition whenever either is left (`shell::dragged_view`), so each opens at rest.
- **Drawn** by `src/render3d/` from `src/app/draw3d.goose`, meshes, looks, and the bake
  from `src/model3d/` (no graphics). The shadow map is drawn only when pieces move; the
  pieces' occlusion of the field goes into a 512² map only where squares changed; a
  king's crown is baked once into a 256² map, the pieces' icons beside it in its other
  channels. One 4× multisampled forward pass (the
  board's shadow, the lit board and pieces with the key light's shadow from a 1024² map,
  filtered more taps on desktop and iOS than on Android; on a desktop the spring stone
  board also lets the key light scatter through its stone) draws into a kept image, only when
  the 3D scene changed (`view3d::changes`); each drawn frame lays it over the backdrop,
  itself kept (`render3d::keep_backdrop`), under the UI.
- **Off the screen** the pass's MSAA targets, the kept backdrop, and the kept depth go
  back: they stay while the board shows, so a move after a pause draws at once, and go at
  the frame's end once a screen without the board shows or the app on a phone or tablet
  goes to the background (`draw3d::release_targets_unless_shown`, `render3d::release_targets`); the next draw makes them
  again (about 4 ms more on an M1 Pro, 13 ms on an iPhone 13 mini).
- **Ambient light** is nine spherical harmonics from the blurred photograph, or from the
  plain fade scaled to a dim ambient (`model3d::no_photo_ambient`).
- **Getting ready** (`draw3d::prepare`) takes a step a frame: the setup, the theme's 44
  steps (the table's 16 skipped without one), the pass's 12 pipelines. Meanwhile the
  board's place shows "Setting up the board…" under a thin white bar with rounded ends
  over a faint track as long as all of it (`gui::loading_bar`), filled by the steps' weight: each step's time
  on a Pixel 7a (`draw3d::theme_ms`, `warm_ms`), as the bake's and the lit pipelines'
  compiles take most of it. The board fades in over 0.3 s. A new season, size, or material keeps the old image, eased toward grey, until the
  new one is ready (`shaders::SHOW_FRAG`).
- **Pulsing marks** (a must-capture ring, a wrong move's flash, a hint's ring) stay out of
  the kept image: each frame adds them over it in one quad (`render3d::marks_over`),
  tested against a 16-bit depth the pass keeps while marks pulse, so a pulse runs the 3D
  pass only at its start and end. Still marks, including the count's pips, are drawn on
  the field by the still marks' pass (`shaders::MARKS_FRAG`).
- **Looks** are data (`src/model3d/looks.goose`). The material (the player's `material =
  auto|wood|stone|carved`) picks each season's look (`looks::of`):

  | Season | Auto | Wood | Stone | Carved |
  | --- | --- | --- | --- | --- |
  | Autumn | wood | maple and walnut in cherry | sandstone and porphyry | rust vines in weathered stone |
  | Winter | stone | limed ash and smoked oak | Cloud breccia with ivory and black marble pieces | a Nordic band in smoked oak |
  | Spring | carved | birch | ivory and jade, veined | the elven stone |
  | Summer | wood | the sunset wood | amber granite, veined and cracked | amber signs in granite |

  `--autumn N`, `--winter N`, `--spring N`, `--summer N`, `--wood N`, and `--marble N`
  pick a look or model over the material, for tuning. A plain stone's hairline cracks and
  veins are laid out by its own seed (`looks::Carving.scale`), so no two share them.
- **Wood and stone are baked** once into 2048² maps with mips (`shaders::BAKE_FRAG`) when
  getting ready and on a theme change, never per frame; on a phone's screen (`gui::phone`,
  a window as narrow too) into 1024² maps, each texel the average of the 2 × 2 the full
  bake has there, the same look at a quarter of the memory (`draw3d::screen_bake`): growth rings round a wandering
  pith with pores and fibre relief, colored by Beer's law, under a finish per look
  (`looks::Finish`); flowing marble as contours of a warped ramp. Winter’s black marble has forked
  seams with clouded mineral pockets. Its frame takes one continuous cut and each dark
  square takes its own. The bake takes 37 ms on an M1
  Pro and about 0.3 s on the Galaxy Tab A11+. On the A33 a wood prepares in about 2.3 s
  and the stones in 2.7 to 2.8, 1.1 s of it the bake pipeline's compile whatever the look
  (2026-11-13); every look bakes into the same targets, so memory is the same. The
  table's two maps add about 45 MB at the full side (2048 square, with mips) and 11 MB on a
  phone, only with the table.
- **Shader variants:** a Mali compiles every branch of a shader, so the bake and the lit
  shader are built in variants and a look compiles only its own. The bake comes in three:
  the board's, the board's with winter's black marble slab, and the table's alone
  (`render3d::bake_kind`). The table's and the slab's pipelines are made the first time
  a look wants them. The lit shader comes in one per pieces' material (classic, turned
  wood, winter's stones, a mineral: `render3d::PIECES_..`) for each shadow filter, and
  the board's scattering only in the desktop's (`SHADOW_16`). The turned wood's fibres, streaks, and
  pores read one small tileable noise texture (`render3d::wood_noise`, 128 × 64 × 32 R8,
  made at setup) on every platform. On Android's filters (4 and 9) the black marble leaves
  out its finer veins, about a pixel or finer at playing size. A theme whose pieces take
  another material makes the lit pipelines again and warms them (`set_pieces`). On the
  Pixel 7a the board gets ready in about 1.9 s, and with the table in about 2.8 s.

## Fonts

**Libertinus Sans** (SIL OFL 1.1), a humanist sans with õ ä ö ü š ž
([why](../decisions/rendering.md#fonts)), regular weight, in `assets/fonts/`. The atlas
bakes Latin-1, Latin Extended-A, and general punctuation.

`src/app/text.goose` bakes it with `ui`'s atlas once per size the UI uses at the screen's
pixel size, so a glyph is a texel a pixel: 64 dp for the wordmark, 30 for labels, 17 for
notes, and so on. The atlas sizes a font by ascent less descent (1.14 em), so each is
baked at 1.14 times its size to match the prototypes' CSS. Glyph boxes go into `gui`'s
fixed tables, which lay text out headless; the coverage goes to the renderer
(`render::upload_text`); the atlas is then destroyed. Baked again only when the scale
changes.

- **The title and figures hold only their characters** (`shell::face_chars`): the 64 dp
  face the app's name in every language, the 36 dp figures the clock's digits and colon,
  and `?`. `test/shell/faces` fails if a string uses a character outside its face's set.
- **One byte a texel, only the rows used**: `ui` bakes RGBA at a power-of-two height
  ([findings](../goose-findings.md)); the app uploads the alpha alone, down to the lowest
  glyph, as R8. The texture is 0.25 to 1.45 MiB from a low-density phone to a 2880 × 1920
  screen, under 2 MiB, so it lives in SDL's shared blocks ([GPU memory](#gpu-memory)).

## GPU memory

On Android all GPU memory comes from SDL_GPU's Vulkan allocator, as patched by
`patches/SDL/0003-large-allocations-at-their-size.patch` ([findings](../goose-findings.md)).
The Mac's Metal leaves allocation to the driver.

- **Up to 2 MiB** (by the driver's requirements): shared 16 MiB blocks, as upstream. The
  storage buffers, text atlas, ASTC photograph, blurred copies, thumbnails, and uniform
  buffers live there, one block on the tablet. An emptied block goes back.
- **Over 2 MiB**: a `VkDeviceMemory` of the resource's exact size, given back soon after
  the resource is released ([why](../decisions/rendering.md#gpu-memory)).
- **Transfer buffers** are their own allocations; each drawn frame makes and frees three
  small ones (gfx's `update_buffer`).
- Large allocations happen at launch, on a resize or rotation, and (with a decoded JPEG)
  on a season change; never in a frame that only draws.
- A released texture is freed only after its submit completes, so the app calls
  `gfx::flush()` between short-lived resources made in a row.

At home on the Galaxy Tab A11+ (1920 × 1200): GL mtrack about 36 MB (the screen 9.6 MiB,
one shared block, about 10 MB of the driver's own), EGL mtrack 55 to 60 MB, native heap
about 27 MB. The swapchain is the driver's minimum: SDL asks for 2 images, but the Mali's
`minImageCount` is 6, so it is most of what is left at every size.

On the CPU, Android's Scudo keeps freed pages resident, so the app calls
`mallopt(M_PURGE_ALL, 0)` once in the first idle frame after launch (`src/native/memory.c`,
about 16 MB, 2 ms). The computer's worker's tables (about 5 MB, [ai](ai.md)) take memory
only once it first plays.

Adding large resources:

- Make and release them at load, a season change, or a resize, never per frame; each over
  2 MiB is one `vkAllocateMemory`.
- A large target SDL cycles (cleared or written with `cycle` while the GPU still reads it)
  keeps extra copies for good; clear without cycling where the GPU can wait. A target
  cleared by its first pass right after it is made is cycled too.
- A pipeline is compiled once per set of target formats (about 0.4 s for the 3D bake's
  on the Pixel 7a), so keep formats shared.
- Reuse one transfer buffer for large per-frame uploads.
- A 4× MSAA target costs four times the screen's bytes: SDL doesn't use Mali's lazily
  allocated memory. The fork's `msaa-resolve-without-store` saves the bandwidth of storing
  samples, not the memory ([findings](../goose-findings.md)).

## The 3D board on devices

Measured with `--bench 300` ([development](../development.md#time-the-3d-board)), idle with
`tools/perf/idle_cpu.sh`, memory with `dumpsys meminfo` at rest, Android with
`tools/perf/device_perf.sh` on a release build, the iPhone with `tools/perf/ios_perf.py`
(`--rest`). How the numbers came to be:
[decisions](../decisions/rendering.md#the-3d-board-on-devices).

| Device | Board | Idle program thread | GL mtrack | EGL mtrack | Total PSS |
| --- | --- | --- | --- | --- | --- |
| Galaxy Tab A11+, 1920 × 1200 | 2D | 0.04 to 0.08% | 37 MB | 55 to 60 MB | 133 to 141 MB |
| Galaxy Tab A11+ | 3D | 0.28 to 0.32% | 210 MB | 32 MB | 295 MB |
| Pixel 7a, 2400 × 1080 | 2D | 0.08% | 45 MB | 73 MB | 159 MB |
| Pixel 7a | 3D | 0.04% | 215 MB | 73 MB | 324 MB |
| Galaxy A33 5G, 2400 × 1080 | 2D | 0.04% | 35 MB | 43 MB | 116 MB |
| Galaxy A33 5G | 3D | 0.04% | 197 MB | 29 MB | 275 MB |
| iPhone 13 mini, 2340 × 1080 | 2D | 0.08% | | | 59 MB footprint |
| iPhone 13 mini | 3D | 0.08% | | | 204 MB footprint |

- **Galaxy Tab A11+** (90 Hz): waited P50 9.22 / P99 12.13 ms, 90 fps with none dropped.
  MSAA 4× adds about 3.2 ms, the shadow map about 2 ms on the frames that draw it.
- **Pixel 7a** (60 Hz): waited P50 13.5 / P99 16.0 ms; the theme ready at launch in
  0.76 s. The moving 3D frame is fragment-bound at 4.70M GPU cycles; the lit fragment
  shader holds 64 registers.
- **Galaxy A33** (90 Hz): the 3D frame waited P50 23.2 ms at 4×; it draws 2×. Its
  Mali-G68 loses the device on a mip level 0 pixels high, so the bake's mips stop at the
  shorter side's 1 pixel (`render3d::baked`; [findings](../goose-findings.md)).
- **A slow 3D board** on Android: once 60 frames of it miss more than one refresh in
  twenty (the display's refreshes in that time less the frames drawn, a gap counting at
  most three, `model3d`'s `frame_pace`), the pass draws 2× MSAA (`render3d::FEW_SAMPLES`); if still slow on a
  display faster than 60 Hz, the app asks for 60 Hz while the 3D board draws
  (`ANativeWindow_setFrameRate`, `src/native/display.c`). The log says `3D board: too slow
  for the display, 2x MSAA`.
- **At rest** the tablet's 3D board spends about 2.7 ms CPU a wakeup against the flat
  board's 0.3.

### The release's frames

The release in a game (Russian, wood, the start), idle 25 s at rest and drawing every
frame (`--bench 1000`); frames as the display showed them (Android's compositor,
Instruments on the iPhone, PresentMon on Windows, the app's bench on Linux), against
11.1 ms at 90 Hz or 16.7 ms at 60 Hz ([development](../development.md#time-the-3d-board)).

| Device | Board | Idle CPU (one core) | Memory | FPS (avg / 1% low) | Frame time (P50 / P99) |
| --- | --- | --- | --- | --- | --- |
| Galaxy Tab A11+, 1920 × 1200, 90 Hz | 2D | 0.08% | 137 MB | 90 / 90 | 11.1 / 11.1 ms |
| Galaxy Tab A11+ | 3D | 0.32% | 295 MB | 90 / 90 | 11.1 / 11.1 ms |
| Pixel 7a, 2400 × 1080, 60 Hz | 2D | 0.08% | 159 MB | 60 / 60 | 16.7 / 16.7 ms |
| Pixel 7a | 3D | 0.04% | 324 MB | 60 / 60 | 16.7 / 16.7 ms |
| Galaxy A33 5G, 2400 × 1080, 90 Hz | 2D | 0.04% | 116 MB | 90 / 90 | 11.1 / 11.1 ms |
| Galaxy A33 5G | 3D | 0.04% | 275 MB | 75 / 45 | 11.1 / 22.2 ms |
| iPhone 13 mini, 2340 × 1080, 60 Hz | 2D | 0.08% | 59 MB | 60 / 60 | 16.7 / 16.7 ms |
| iPhone 13 mini | 3D | 0.08% | 204 MB | 60 / 60 | 16.7 / 16.7 ms |
| Windows PC, 2560 × 1440, 165 Hz | 2D | 0.00% | 258 MB | 165 / 165 | 6.1 / 6.1 ms |
| Windows PC | 3D | 0.12% | 477 MB | 165 / 165 | 6.1 / 6.1 ms |
| Linux PC, 1920 × 1080, 60 Hz, Wayland | 2D | 0.01% | 84 MB | 60 / 58 | – |
| Linux PC, Wayland | 3D | 0.02% | 89 MB | 60 / 58 | – |

Memory is PSS on Android and Linux (Linux's leaves out the GPU's own), the footprint on
the iPhone, and private bytes on Windows. The 3D board's extra memory is GPU memory: 180
to 230 MB against about 36 MB in 2D. The Galaxy A33's 3D frame (15 to 16 ms of GPU work
at 4×) shows 19% of its frames for two refreshes.

### When a frame reaches the screen

goose_gfx records a frame and its blit into the window's image in one command buffer,
committed once SDL has that image (`SDL_WaitAndAcquireGPUSwapchainTexture`, 2 frames in
flight). On Metal the command buffer then waits until the image's surface is free, so a
frame's GPU work must end about 7.5 ms after a refresh at 120 Hz, not 8.3. On an M1 Pro at
2560 × 1600 the moving 3D frame takes 6.2 ms and about 1 frame in 200 is late
([why](../decisions/rendering.md#when-a-frame-reaches-the-screen)).

## Frames and battery

The app draws only when something changed: input, a running animation, the computer's
reply, or a new size, safe area, or scale. (A high mode drawing every frame, on desktops
and on mains power, is planned: [decisions](../decisions/rendering.md#frames-and-battery).) Otherwise goose_gfx's `frame()` neither
presents nor spins; it waits for the next event, up to a second. An idle board costs about
one wakeup a second and no GPU work.

```goose
while gfx::frame() {
    // read input, advance animations; set dirty if anything changed
    if dirty || animating { draw(); dirty = false; }
}
```

This is goose_gfx's `WAIT_WHEN_IDLE` open flag, which `host::open` passes with
`SYSTEM_GAMEPADS`: the fork's `draw-on-demand`, proposed upstream as an opt-in flag
([findings](../goose-findings.md)), in every build (`scripts/android.py`, `ios.py`,
`mac.py`, `windows.py`, `linux.py` build goose_gfx from the fork). Without the flag, and
with the release's own gfx, `frame()` presents every frame. With it, `frame()`:

- presents only if something used the GPU, or the window needs the screen again
  (exposed, restored, resized, back in the foreground);
- after a frame with nothing drawn, waits in `SDL_WaitEventTimeout` up to 1 s;
- retries up to 8 frames when the window has no image yet (after Android recreates the
  surface);
- leaves the wait out of `delta_time()`;
- on Android turns off SDL's poll sentinel, without which the wait spins;
- on iOS waits in the main run loop (`CFRunLoopRunInMode`), woken by a run loop source of
  gfx's own (`ios-run-loop-wait`).

On Android `DraughtsActivity` keeps SDL's Java from listening to the accelerometer, which
would wake the app 52 times a second ([findings](../goose-findings.md)).

The system's battery saver (Android's power save mode, Apple's Low Power Mode, Windows'
battery saver; `draughts_battery_saver`) is read at start and whenever the app gets the
focus back. While it is on, Android's display is asked for 60 Hz (`draughts_cap_60`, the
same request as a slow 3D board's). iOS needs nothing: the app runs at 60 Hz there, and
iOS caps a ProMotion iPad itself in Low Power Mode. A desktop isn't capped.

SDL keeps the screen on while the window is open. After 15 minutes with no touch, key,
or computer move, `host::keep_screen` hands the screen back to the system's own timeout,
which dims and locks it. The next touch keeps it on again. The idle loop's wake-up once
a second is all the check needs.

At rest over 25 s (`--rest 25`):

| Where | Process CPU | `frame()` returns, draws |
| --- | --- | --- |
| Android, Galaxy Tab A11+ | 0.04 to 0.3% of a core | about 1 a second, none |
| iPhone 13 mini, a game, flat or 3D | 0.08% | 26, none |
| iPhone 13 mini, a clock running | 0.52% | 51, 26 |
| Mac, home | 0.03% (8.2% with the release's gfx) | 27, none |
| Mac, a game, flat, gfx or ngfx | 0.02 or 0.04% | 26, none |
| Mac, a clock running | 0.17% | 51, 26 |
| Windows, home | 0.06% | 27, none |
| Windows, full screen, a game, flat or 3D | 0.06 to 0.18% | 27, none |
| Linux, Wayland, home | 0.01% (0.65% with the release's gfx) | 26, none |
| Linux, full screen, a game, flat or 3D | 0.01 to 0.02% | 26, none |
| Linux, a clock running | 0.05% | 53, 27 |

Rules that keep it so:

- **Animations that move the 3D camera** run the 3D pass on each frame of the ease (about
  36 for 0.6 s at 60 Hz) and none once settled (`test/game/camera`). A pulse, a flash, or
  a hint's ring only adds marks over the kept image (`view3d::changes`' MARKS,
  `test/board/scene3d`).
- **The frame after an animation** is drawn too (`board::update` reports it), or the board
  would keep the move's last in-between frame without its marks.
- **A look a frame behind the board**: a screen declares its tiles before the board takes
  the pointer, so when the board's input changes a tile's look the next frame is drawn too
  (`gui::Gui.acted`).
- **A running clock** sets an SDL timer for when its shown time changes
  (`src/native/wake.c`), pushing an event that ends the wait, so the second is drawn within
  5 ms. `--frames` runs end every wait at once (`draughts_wake_now`).
- **Work on another thread**: while the computer thinks its piece pulses, keeping frames
  coming; a longer think against the clock sets the timer for its move (`game::due`). A
  hint or the lookout polls its worker every 20 ms (`HINT_POLL`) drawing nothing
  (`think::frame`).
- **In the background**: Android's SDL blocks the loop while paused; on iOS the loop
  draws nothing while the app hasn't focus, since iOS ends an app that submits GPU work in
  the background.
- **Long work stays off moving frames**: settings' thumbnails load in the first idle frame
  after launch (about 125 ms on the tablet where JPEGs are decoded), which also purges
  malloc's cache; a setting changed by a tap that starts a transition is written once the
  transition ends (13 to 17 ms on the tablet).
