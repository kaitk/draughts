# UI prototypes

Static HTML pages of the app's screens as they are built, a base to try a new idea on
before building it in Goose. Open a file directly in a browser (`file://`): no server and
no build step. Fonts load from the jsDelivr CDN, so they need internet access. Start at
[index.html](index.html).

| Page | Shows |
| --- | --- |
| `home.html` | Home: the title menu beside the board, the player's chip, the X; Puzzles' row shows today's dots (`?today=N` solved of 4), `?locked=1` the puzzles solved before Today opens |
| `setup.html` | Home's setup for a game against the computer |
| `game.html` | The game screen on move 20 of one game: the way out, the catch, whose turn with the lookout, the hint and undo, the moves panel (a line on a phone, the last move in portrait); `?view=kings\|no\|asked\|giveup\|lost\|drawn` a kings' ending with the draw tile, the computer's refusal and offer, start over's give-up card, and the end's cards (`&friend=1` a friend's game) |
| `loading.html` | The game screen while the board is set up: the board's spot empty with a loading bar in it, five takes (`?take=a\|b\|c\|d\|e`: bar with text, bar alone, full-width at the board's lower edge, rounded bar with text under, as built and the default, and e, a with a faint track); `?p=0.4` freezes the fill, else it loops over 2 s |
| `game-draw.html` | Task 112's takes on the game screen in a kings' ending: the draw tile (`&at=left\|right`), the computer's refusal (`?view=no&no=card\|a\|b`, a card with Continue by default), its own offer (`?view=asked&ask=card\|panel`), start over's give-up card (`?view=giveup`), the end's cards (`?view=lost\|drawn`), and a friend's game (`?view=friend`) |
| `puzzles.html` | The puzzles' library: the draughts switch, a Today row heading it with today's puzzles as tiles (each its level's bars and stars; How to play a tile beside the title, the last row in portrait; the moon when all are solved), and a row per theme; `?today=N` solved of 4, `?locked=1` (How to play first, Today locked last) |
| `puzzle.html` | One puzzle in the game's layout; `?daily=1` one of today's as built, today's dots over next (at its left in portrait) and the warm-up's or the stretch's word under the goal (none for the middle ones); `&slot=0..n-1` the one playing (1), `&n=4\|10` puzzles a day, `&lang=et` in Estonian |
| `results.html` | The results: the rating per draughts, by level, the games played |
| `replay.html` | A past game at move 20, its steps working, with the whole list and the marks' legend; the move shown (a faded piece where it started, its way in dots, the squares it stood on shaded) and the best move ( on the board only when asked for); `?ply=60` a king's capture; a desktop's larger column |
| `players.html` | Who's playing, over home; task 116's takes on more players and badges: `?n=1..8` players, `&max=4\|6\|8` the limit; `&view=sheet` a player's sheet (`&who=K`, `&new=1`) with its sixteen pictures in pages, as chosen (arrows beside the page on a landscape phone, under it on a narrow screen; `&per=N` at most N to a page), or the takes set aside, `&pick=grid\|strip`; `&animals=20`; `&rule=app` the faces' rows as built, overflowing a landscape phone. The ten animals in `placeholder-badges/` are placeholders until task 115's are drawn |
| `settings.html` | Settings beside the preview board: Look, Sound (the Volume row: a speaker and a slider), and Game, with About at its foot; one group at a time on a phone; `?about=mac\|tablet\|a33\|iphone\|flat` About's card open with a device's sample values |
| `tutorial.html` | How to play: a new player's question (`?view=ask`), the steps played on the board (`?view=step&step=N`, `&v=intl\|brazilian\|russian`), and the end's ways on (`?view=done`) |
| `home-learn.html` | Task 113's home: Learn after New game, lit with How to play's steps as its note while the player is learning (`?learning=1`); past the basics Results third and Learn last (`?swap=0` not); Mini-games after Puzzles; portrait laid out as `home.goose` does, the last row scrolling under the fade where it would shrink the board. Takes on the crowding: `?group=tiles` (the three one row of tiles), `?group=fold` (under Practice, opening in place, open while learning), `?fit=1` (portrait: every row fits, the board's old size dashed with both in dp); `?device=mini-portrait` the iPhone 13 mini in the app's dp (500 across) |
| `learn.html` | Task 113's Learn: How to play (lit until played to its end, `?howto=N` steps done), Rules in action, and First steps' Walk, King walk and Take them all, each with its icon and progress; `?view=done` How to play's end card with its ways on (Rules in action, New game, Fewer men) |
| `learn-level.html` | One First steps level, playable: `?set=walk\|king\|take`, `&level=1..6` (moves lit on 1 and 2), `&solved=1`; the last level done offers the mini-game teaching the same (King's chase, Give-away) |
| `puzzles-practice.html` | Task 113's puzzles: Today at the head, open from the start, a row per theme; `?view=theme&theme=captures` a theme's course levels laid out as `picker::page` does, Practice a row under them, its label and one tile with its line beside, as built; `&lang=et` the page in Estonian. The rating beside the title; `?today=N` solved of 4, all solved the moon with no set after it |
| `minigames.html` | Task 113's mini-games: the list (icon, the idea, the best result per side); `?view=pick&game=race\|chase\|giveaway\|fewer` whom to play as New game (a friend, or the computer at a level; `&friend=1`), the side against the computer or the board's turning with a friend, Fewer men's rows, beside the start; `&v=brazilian\|russian` 8 × 8 |
| `minigame.html` | King's chase on the board, its goal and score in the panel: `?side=men\|king` against the computer, `?friend=1` a friend's game, `&view=end` the end's card |

Every page takes the same few parameters, none needed:

- `?season=winter|spring|summer|autumn`: the photograph and the board's theme (else by
  the date).
- `?device=tablet|pixel|iphone`, or with `-portrait` (`pixel-portrait`): the screen at
  that device's size in dp with its safe area's insets, scaled to fit the window;
  `mac|desktop|ultrawide`, a MacBook's, a 27" screen's, and a 34" ultrawide's full window
  in a desktop's dp. Without it the window is the screen. A desktop's large window
  (`min-width: 1700px` and `min-height: 1000px`) lays out no wider than 1.9 times its
  height, as `gui::safe` does. `test/shell/sizes`' others, each with `-portrait` too:
  `fold` (999 × 800), `ipad43` (1067 × 800), `pixel540` (1200 × 540) and `phone169`
  (853 × 480), the two with the Pixel's insets, and `ipadwin-portrait`, the 11" iPad's
  smallest window (499 × 645).

Each page lays out by the size of its screen with container queries: landscape, a phone
in landscape (under 600 dp tall), and portrait. They are drawn from the app's screens and
`docs/architecture/rendering.md`; where the two differ, the app is right.

## Starting a new prototype

Copy the page nearest the idea to a new name (`game-clock.html`), change it, and add a row
to the table above. Keep a take as a URL parameter of that page only while it is being
chosen; once it is chosen and built, fold the page back into the slim set: what was
built goes into the screen's page, and the take's page is removed (git history keeps
it). A prompt for a new page can say: "copy `prototypes/game.html` to
`prototypes/NAME.html` and change ...; keep to `draughts.css` and `draughts.js`".

A page is a `<main class="screen">` (the safe area, 24 px margins; `--w` and `--h` are
the room inside them), its own `<style>`, and a script that draws its boards and calls
`Draughts.init()` last. `<body data-screen="board">` puts the blurred photograph behind a
board, as the game does.

## Shared parts

- `draughts.css`: the four themes, the screen, glass, tiles, marks, and and the board.
- `draughts.js`: the device, the scene and glass, icons (`Draughts.icon(name)`, or
  `data-icon` on an element), `Draughts.board(el, opts)` (squares `a1`..`h8`, or `j10`
  with `n: 10`; `white`, `black`, `kings`, `selected`, `forced`, `targets`, `via`,
  `last`, `error`, `marks`), `Draughts.start(n)`, and one International game's moves
  with their marks (`Draughts.PLIES`, `Draughts.game(24 or 39)`, `Draughts.mark(k)`).

The board and its pieces are plain CSS (gradients and shadows), close to the app's look
but not a copy of its shaders: the prototypes settle layout and controls, and the app is
the reference for how the board looks. There is no raised board and no plain
background; check those in the app.
The photograph is the season's master in `design/backgrounds/masters/`.

## Keeping them fast

Moving or resizing a page must stay smooth, so:

- No CSS `filter` or `backdrop-filter`. Glass and the blurred backdrop are blurred once
  per page into small canvases, as natively, and each glass copies its part into a
  canvas of its own only when it moves.
- Nothing is painted pixel by pixel in script: the board and pieces are CSS.

Use only what the native renderer can draw cheaply: rounded rects, SDF discs,
gradients, the pre-blurred photograph for glass, and baked text
([rendering](../docs/architecture/rendering.md#look)).

## Checking a page

With the `agent-browser` CLI, in a session of its own, at the tablet (1280 × 800), a
phone's landscape (1066 × 480), and its portrait (480 × 1066):

```sh
agent-browser --session draughts set viewport 1066 480
agent-browser --session draughts open "file://$PWD/prototypes/game.html"
agent-browser --session draughts screenshot /tmp/game.png
agent-browser --session draughts errors
```

When handing a page off, include its full absolute `file:///` URL. Design boards from an
image model are kept out of git; their prompt is in git history at fed389b.

Takes that settled a screen were removed once built; they are in git history at
086f47d, which the decisions naming them point to.
