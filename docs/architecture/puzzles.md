# Puzzles

Puzzles are the package `puzzles/` (namespace `puzzles`): plain text read into a fixed
table at start, and an exact search over [`rules`](rules.md) that says whether a move
solves one. No graphics, tested headless in `test/puzzles/`. The screen that plays them
is in `shell/` ([rendering](rendering.md#controls)).

## The file

Each variant with puzzles has a file of its own: `src/puzzles/international.txt` holds the
International puzzles (International is the default game), `src/puzzles/russian.txt`
the Russian ones ([Russian's set](#russians-set)), and `src/puzzles/brazilian.txt` the
Brazilian ones ([Brazilian's set](#brazilians-set)). They are grouped by theme, each theme
a short curve of its own in three levels, easy to hardest. The
themes are a fixed list in code (`puzzles::THEME_NAMES`, their icons and names in
`src/shell/picker.goose` and `strings/`), in the library's order, International's:

| Theme | What it teaches | Levels 1, 2, 3 |
|---|---|---|
| Learn | The rules in action: the first capture, backward, which capture isn't taken back, the king's long move and where it lands, the majority capture, passing the far row uncrowned. White to move. | 4, 4, 4 |
| Captures | Finding the multi-capture: the double whose last stop is safe, beside one taken back, the route that takes most and lands safe, four jumps, the landing a king picks. | 4, 3, 3 |
| Crowning | To the far row: a capture that ends there, the breakthrough sacrifice, the breakthrough then the race, two men given for a crown. | 4, 4, 4 |
| Shots | Give men, then take more: give one, take three or four (level 1, two moves); the double sacrifice, give two, take four or five (level 2, three moves); shots of three or four moves, the Haarlem shot and coup Philippe among them (level 3). | 10, 10, 6 |
| King shots | The king as a weapon: its zigzag for three or four, a shot that opens the long diagonal for it, the double sacrifice for the king. | 4, 3, 3 |
| Safe move | The one move that doesn't lose to a shot: each threat a give-one-take-two the other side would play, every other move allowing it; levels by how many moves there are to weigh (three, five to seven, eight to twelve). | 3, 6, 5 |

That is 84. 24 of them are black to move: none in Learn, and between a quarter and a
third of each other theme. Endgame and Opening traps come later, as do game finishes.

A puzzle is a block of `key value` lines, a blank line ending it; `#` starts a comment.

```text
variant international           the variant of the puzzles after it

# give one, take three
id 53                           stable, 1 to MAX_PUZZLES (150): stars are kept by it
theme shots                     learn, captures, crowning, shots, king-shots, safe-move
level 1                         1 to 3, easy to hardest
goal take 2                     take N, crown, win, or safe
position W:W21,27,30,31,35,41,45,46,47:B1,4,6,7,11,13,16,23,33
line 21-17 11x22 27x18x29x38    the solver's move, the reply, and so on
source own, motif: give one, take three; found by tools/puzzles.goose find ...
```

- **id** stays with a puzzle for good, and a new puzzle takes the next unused one, so a
  child's stars stay with the puzzle that won them. Learn's ids are below 31, the other
  themes' from 31 on.
- **position** is PDN's FEN, as `rules::parse_fen` reads it; the side to move solves the
  puzzle.
- **line** is a solving line in PDN: moves `32-28`, captures by their stops `28x19x10`
  or only their ends `28x10` when that names one capture. A puzzle lists every move
  that is right at each of the solver's turns along its lines, each its own line, up to
  four. Its moves are the solver's moves in its longest line.
- **source** names the motif or the game. Every position is our own, none copied from
  a collection, so none carries another's license: Learn's composed by hand, the
  others found by `tools/puzzles.goose find` from game-like camps for the motif wanted
  and each verified by the solver, the computer player, and `test/perft.py`. The motifs
  and their order come from the courses that teach them (FMJD's courses, GoDraughts'
  course order, the named shots).

The files are built into the program (`embed_file`). The set of the player's draughts
(`puzzles::set_of`) is read at start into `puzzles::all`, a fixed table, and read again
only when the player's draughts change to another set, on home (below); nothing is read
or allocated while puzzles are shown.

## Russian's set

`src/puzzles/russian.txt` is composed for Russian's own rules, not ported from
International's ([rules](rules.md#variants)): men capture backward, no capture has to
take the most, so the child picks among captures, and a man crowned mid-capture goes on
capturing as a king, which makes the Russian school's shots through the crowning square.
The motifs come from the Russian school's programmes for juniors (the shot onto and
through the crowning square, the free tempo); every position is our own, found by
`tools/puzzles.goose find --variant russian` from game-like camps but the first, made by
hand. Squares are written a1..h8, moves `c3-d4`, captures by their stops `c3:e5:g3`.

| Theme | What it teaches | Levels 1, 2, 3 |
|---|---|---|
| Learn | Russian's rules in action: the first capture, the backward one, two men that can take and the one not taken back, the flying king's landing, the free choice of capture (the double where one is wanted, the single where the double is answered by a double), a capture going on backward, a man crowned mid-capture going on as a king and on with a king's long jump, the king's zigzag, and a sacrifice that opens the way to crown. White to move. | 4, 4, 4 |
| Captures | The double, not the single, among several captures; the route of three that lands safe, among up to five; four jumps, and a man crowned on the far row taking two more as a king. | 4, 3, 3 |
| Crowning | A capture that ends on the far row, or crowns on the way and goes on; the breakthrough sacrifice; two men given for a crown. | 4, 3, 3 |
| Shots | Give one, take three, onto the crowning square too (level 1, two moves); give one and take four through the crowning square, and the free tempo, a quiet move after which every move the other side has gives a man (level 2); give two, then take four or five through the crowning square (level 3, three moves). | 6, 5, 3 |
| King shots | The flying king's long capture of two or three; one man given for the king to take three or four (level 2); two given, then the king takes four or five (level 3). | 4, 3, 3 |
| Safe move | The one move that doesn't lose to a shot, as International's; 8×8 has fewer moves to weigh, so no level 3. | 7, 3, 0 |

That is 66, 18 of them black to move (33% of the 54 outside Learn). The library shows
only the themes a set has. Russian's ids are its own, from 1.

## Brazilian's set

`src/puzzles/brazilian.txt` is composed for Brazilian's rules, International's on the
8×8 board ([rules](rules.md#variants)): men capture backward, a capture must take the
most, so a choice is among captures of the same size, and a man that passes the far row
in a capture and ends elsewhere stays a man, which makes Brazilian's shots past the
crowning square. Russian's positions were each checked again under Brazilian rules
(`tools/puzzles.goose try --variant brazilian`) and kept where the shot still works and
there is still a choice; the rest are found by `find --variant brazilian` from game-like
camps. Squares and moves are written as Russian's.

| Theme | What it teaches | Levels 1, 2, 3 |
|---|---|---|
| Learn | Brazilian's rules in action: the first capture, the backward one, two men that can take and the one not taken back, the flying king's landing, the majority capture (the double where a single is there too, and two doubles where one leaves a man to be taken), a capture going on backward, a man passing the far row uncrowned, the king's zigzag landing safe, and a sacrifice that opens the way to crown. White to move. | 4, 4, 4 |
| Captures | Two captures of the most, the lesser not allowed: the one not taken back, the one that leaves no man to be taken; three jumps up and back down; four past the far row uncrowned; a king's three that lands safe. | 4, 3, 3 |
| Crowning | A capture that ends on the far row; the breakthrough sacrifice; two men given for a crown. | 4, 3, 3 |
| Shots | Give one, take three, onto the crowning square too (level 1, two moves); give one and take four past the crowning square uncrowned, give two in one capture and take five, and the free tempo (level 2); give two, then take four or five, past the far row and crowned, or after giving a king (level 3, three moves). | 6, 5, 3 |
| King shots | As Russian's, in Brazilian's rules, each position its own. | 4, 3, 3 |
| Safe move | As Russian's, each position its own: the camps that make a safe move are few on 8×8, so the two sets share none. | 8, 2, 0 |

That is 66, 19 of them black to move (35% of the 54 outside Learn). 26 of them are
Russian's positions (Learn 9, Crowning 9, Shots 8, and none of Captures, where majority's
rule leaves Russian's choices a single legal move).
Brazilian's ids are its own, from 1. A variant with no set of its own (English, not
offered) is shown International's (`puzzles::set_of`).

## Goals

A move is right when it reaches the goal, or keeps it within reach of the moves left
whatever the other side replies; any line that does counts, listed or not. The search
counts pieces, nothing else, and plays out the captures that are due after a move, since
captures are forced.

- **take N**: the solver's move is a capture, and once the captures due after it are
  played out the solver has taken N more pieces than it has lost. The goal is the
  balance, so a shot that gives a man and takes three is "take 2", which the screen
  says as "Win 2 men" ("Win a man" for one). Every line ends quiet (Checks), so the
  balance is the men won, with nothing still to be taken back.
- **crown**: the move makes a king that the reply doesn't take.
- **win**: the other side is left with no move: everything taken or blocked. Leaving it
  no move reaches any goal.
- **safe**: nothing is lost over the next three plies (a reply, an answer, and the
  reply after it), the captures due after them played out: deep enough to see the
  other side's double sacrifice. A safe puzzle has one such move, and every other move
  loses to a shot (Checks).

The other side's reply, when the puzzle goes on, is the line's when the child has played
the line so far, and otherwise the reply after which the solver needs the most moves.
The piece the hint shows is the line's next move's, or the first right move's off the
lines.

The search keeps each position's moves on one fixed stack in a `puzzles::Solver` the
caller owns, so it allocates nothing and needs little native stack. The 84 puzzles cost
at most 14,507 positions to check (a safe move, whose every other move is searched for
the shot it allows, and its wrong moves' lines played out); the longest line is seven
plies (a shot of four moves), within `MAX_PLIES` (16). Russian's 66 cost at most 2,960
and Brazilian's 2,928.

## The screen

Home's puzzles opens the picker (`src/shell/picker.goose`): a library of the themes, a row
each with its count solved, and a row opens the theme's page, its puzzles as tiles in
its levels. A tile there opens the puzzle (`src/shell/puzzle.goose`), which the shell holds
with its own board and solver beside the game, so a game in progress is kept. A puzzle
for black is played on the turned board, as against the computer, and its panel says
whose puzzle it is. Their look is in [rendering](rendering.md#controls).

- **Stars**: three are at stake. Each miss puts one out, down to one: a wrong move, which
  plays and then slides back by itself, a tap the board flashes as a mistake, or a
  capture left partway (below). A puzzle solved keeps the most stars it has won. Start
  over begins the puzzle again with the misses kept, or afresh once it is solved.
- **A wrong move shows why**: when the other side answers it by
  taking something back, a capture back or a shot's first move, the move is a miss as
  it lands: its square's red ring flashes, its sound plays, and "try again" shows. The
  answer plays on the board 0.4 s later, as a reply does, and the line it starts plays
  on, 0.45 s between moves, until the board shows what it wins; it holds 0.8 s and is
  gone at once, and the wrong move slides back with its ring, "try again" showing 2 s
  from then. A tap on "try again" or the board ends the line at any point; the
  child sees why it was wrong without waiting for it. A move that is wrong without such an answer (one that wins too little, or a
  quiet move that doesn't lead on) slides back 0.35 s after it lands. The answer is
  `puzzles::answer`, the solver's search, not the computer player's, which lives on its
  worker: of the other side's replies, the one after which the solver ends worst over
  three plies and the captures due beyond, if that is less than the solver has after
  its move. Each move after it is `puzzles::answer_next`, each side's best by the same
  search, until no capture is due and the rest of the three plies changes nothing. The
  checks keep it to eight plies (below), about 7 s. It is a miss once, as any wrong
  move; the stars and the hint's glow are as for any miss.
- **Captures of many jumps** are made by hand, as children often make them jump by
  jump. A tap or a drop on a stop leaves the piece waiting there for
  the next jump; it never plays the rest of the way by itself, which would solve the
  puzzle for the child. A tap or a drop on the last square plays the capture when one
  way alone goes there (or it ends just after the stops made), so the capture can
  still be made in one go. Any of a capture's ways counts, and a square the piece only
  passes between stops is no tap at all, so a king's capture tapped square by square
  keeps every star. Stops aren't misses; the capture is judged once played
  ([rendering](rendering.md#board-and-pieces)). A capture must take every piece it can,
  so one left partway is no move: while the piece waits, next wakes (unlit), and
  pressed it is a miss, the piece sliding back from its stop with the red ring and "try
  again", as after a wrong move. Next is the one way to say a move is done, so it is
  where stopping short is caught; leaving for the puzzles, settings, or start over
  isn't an answer and costs nothing. A game makes captures stop by stop too, but shows
  the way ([board and pieces](rendering.md#board-and-pieces)).
- **Help**: after two misses the piece of the next right move glows; there is no hint
  tile. No puzzle shows a selected piece's targets, whatever the move hints setting: the
  child is to find the move ([product](../product.md)). The selection, the
  glow, and a wrong move's flash still show.
- **Themes**: nothing is locked: every theme, Today ([daily puzzles](#daily-puzzles)),
  and every puzzle in a theme are open from the start. Learn's theme plays as Rules in
  action from Learn's page, its back going there ([Learn](rendering.md#learn)), and isn't
  listed in the library. A theme's page lights its first puzzle without stars, and has
  its [Practice](#practice).
- **Next** opens the puzzle after it in its theme, and after the theme's last the
  library. Until the puzzle is solved it is dim and takes no tap, except while a
  capture waits partway, above. Back on a theme's page goes to the library.
- **Kept**: the stars in the player's file (`player-N.txt`,
  [players](README.md#players)), `stars.international = 1:3 4:2` by puzzle id, written
  when a puzzle is solved; each player has their own. Ids are a variant's own, so the key
  names the variant (`stars.russian` for Russian's set, beside International's); a
  file's older `stars` is read as International's. Home's count is over the set: the
  stars of an id no longer in the file aren't counted. A puzzle under way isn't saved
  with the game: when the app is paused on one, it comes back on the picker, or on
  Learn for one of Rules in action opened from Learn.
- **The set** is that of the player's draughts, the setup's choice (`puzzles::set_of`).
  The draughts change in home's setup, in settings, or with the player; home, where
  every way to the puzzles starts, reads the other set then (`shell::sync_puzzles`), and
  the picker starts at its library. A puzzle or the picker reached from settings keeps
  the set it had until home.

## Daily puzzles

A few puzzles a day from a large library, at the player's level, open from the start in
every draughts. The course above stays: it teaches the motifs in order, keeps its stars by
id, and seeds the rating.

**The library** is a file per draughts, `src/puzzles/library-international.txt`,
`library-russian.txt`, and `library-brazilian.txt`, built into the program, one puzzle a
line, sorted by difficulty:

```text
variant international
732 | 737 | shots 1 | take 2 in 2 | B:W20,30,35,38,...:B1,2,K8,10,... | 28-33 38x29 23x34x25x14
```

the puzzle's id, the estimated difficulty, the theme and level, the goal in the solver's
moves, the position, and its one line. The id is given once and kept for good, under
`MAX_LIBRARY` (4,096): a player's file keeps the puzzles had and today's by id, so
puzzles added to a library, wherever their difficulty sorts them, move none of those.
`puzzles::load_library` reads only an index at start and when the player's draughts
change (`shell::sync_puzzles`): each line's id, difficulty, theme, and place, at most
`MAX_LIBRARY`, and a table from id to place; a day's puzzles are read from their lines
by id (`puzzles::entry_by_id`) into a fixed table of at most `MAX_DAILY` (10) when the
day, the set, or the player changes, never while a screen is drawn.

**Made offline**, every position our own: `tools/puzzles.goose batch` places men in
game-like camps for a table of kinds (a capture to find, shots of two to four moves, the
free tempo, crowning, a king's shots, the safe move, among 8 to 15 men a side), keeps
those with exactly one right move at each turn that pass every check above, keeps each
once by its position and by its line (on 8×8 a one-move line with the men within two
squares of it), the course's included, and turns a third for black. Each puzzle's theme and level are read off its line: a safe move, a crown, a
king's capture, men given or a free tempo (shots), else a capture. `tools/puzzles.goose
games` takes positions from the computer's own games, where the material is even and the
side that just moved thought its move even, and the game then won men. `tools/puzzles.goose
rate` estimates each difficulty, and `tools/library.py` joins, dedups, and writes the file
([development](../development.md#daily-puzzles)).

**Traps** are some of the library, not most: the move a player is used to making is
there and loses with best play, and only a quieter one wins: crowning at once (the king
is caught), the bigger of Russian's free choice of captures, a grab that wins a man at a
glance, a man run to the row before crowning and taken. `batch --traps` makes them from
kinds that place a man near crowning or black men white can take, keeping a position
only if `tempts` finds such a move in the checked puzzle. They take the themes their
lines read as, so the pick mixes them in at every level.

**The difficulty** is estimated on the rating's scale, with no play data: how many of the
computer's skills 0, 5, ..., 100 (searching as a hint does) miss the right first move,
the line's shape (the solver's moves, men given, the moves to weigh at the first turn, a
first move forced as a capture, moves that look as good to a shallow search, the pieces
on the board, and a line that lets the other side crown), and the motif's level. A
puzzle of one move where only one legal move meets the goal at a glance, the one capture
that crowns or takes the goal's N, counts no misses: the goal names the move, and the
computer misses it only by reading past the goal. So it rates in the easiest band, under
500. The course rates 280 to about 1,300 and is the floor; the library reaches well past
it.

**A real choice from 500 up**: a puzzle whose first move is a capture and that rates 500
or more (`puzzles::CHOICE_FROM`) must give a real choice, three legal first moves or
more or two of the solver's moves or more (`puzzles::real_choice`). Under 500 a choice
of two captures one move deep stays, a beginner's puzzle. `rate` prints the choice as
its shape's last number, `tools/library.py assemble` leaves out a puzzle rated 500 or
more without one, and `test/puzzles/library` checks every library puzzle.

**The day** is picked by `puzzles::pick` from the local day (days since the epoch by
the local date, which the app reads from the system and passes to the shell), the
player's number, the puzzle rating at the day's start, the themes opened, and the
puzzles already had. The themes opened are Captures, each theme with a puzzle solved in
the course, and those the rating opens (`puzzles::themes_by_rating`): Crowning, Shots,
and King shots from 600, Safe move from 800, of the themes the set has. The day is n puzzles
(the setting, 3, 4, 6, or 8; 4 by default), the first a warm-up 250 under the rating,
the last a stretch 250 over it, those between at it, a theme the day hasn't had yet taken first (within 200 of the target) so a hard day, mostly shots, still mixes; each one of the 60 nearest its
target within 75 of it, chosen by a hash of the day, player, and slot. The same day gives
the same set all day; a missed day's puzzles are gone. Picked puzzles are marked had, so
none comes again while the themes opened have others left; once they have too few, the
day is topped up by the same pick as if none were had, skipping those already picked, so
Today never runs dry (`shell::new_day`). The puzzle screen names the warm-up and the stretch under the goal
("Warm-up", "A bit harder"); the puzzles between say nothing
([rendering](rendering.md)).

**The puzzle rating**, per player and draughts, is Elo's against the puzzle's difficulty:
stars are the score (3 = 1.0, 2 = 0.6, 1 = 0.3), the step 96 at first, falling by 6 a
puzzle to 24, so a child's rating climbs fast while it is new. While every puzzle that
has moved it had three stars, the step stays 96; the first with fewer takes the step by
the count, as if the record had never been flawless. It starts from the best the
player has in any draughts (`shell::first_rating`): a rating there, or else one from that
draughts' course, 350 plus 600 times the share of its stars won. Only a library puzzle's
first try moves it: its first solve, of today's or a [Practice](#practice)'s
(`shell::rate_first_try`), or a Practice puzzle left unsolved, a miss;
a daily puzzle may be played again the same day for stars. It shows beside the title on
the library and a theme's page (`shell::shown_rating`, the first rating before any puzzle
has moved it), not on the puzzle screen.

**Kept** in the player's file beside the stars: `puzzle_rating.international = 812 14`
(the rating and the puzzles that moved it, then `flawless` while every one of them had
three stars; a line without it is flawless only when no puzzle has moved it), `seen.international = 0:3 5:80` (the
library's puzzles had by id, by word of 64, today's and Practice's), `daily.international = 20406 1203:3 877:0
...` (the day, and each of its puzzles' ids with the stars won, 0 unsolved), and `daily_count =
4`. Starting again clears them but the count.

## Practice

A theme's page offers Practice where the set's library has puzzles of the theme
(`picker::has_practice`; Russian's and Brazilian's libraries hold only Captures, Crowning,
and Shots), as a row under its levels laid out as theirs are
([rendering](rendering.md#controls)): that theme's library puzzles at the player's rating, one after another, on the
puzzle screen as today's are, with no dots and no slot's word. Play
(`shell::play_practice`) picks one with `puzzles::pick` as a day of one puzzle, in that
theme alone: of those not had, the nearest the rating, walking out from it where the
band nearest is had, by the same hash of the day and the player; it marks it had. Once
had it can't be had again, so it counts as a miss as it opens, moving the rating as a
first try with no stars: left unsolved, or with the app closed on it, the miss stays.
Its first solve puts the rating back as it stood (`Shell.practice_was`) and moves it by
the solve instead (above); start over and a solve again doesn't. Next opens another, and
back goes to the theme's page. Once every puzzle of the theme is had, Play opens one had
before, which moves nothing: the theme's next in the library's order after the one just
played (`shell::next_in_theme`), so each comes again before any comes twice, or coming
from the page, the pick's near the rating. Today's puzzles stay open all day, so one left
unsolved there counts nothing until it is solved.

## Checks

`puzzles::check` (run by `test/puzzles/set.goose` and `russian_set.goose` on every
puzzle, and by `tools/puzzles.goose`) refuses a puzzle when:

- a line's move isn't right, or a line's last move doesn't reach the goal, or an earlier
  one does;
- the goal can't be forced within the puzzle's moves, or can be in fewer;
- at any of the solver's turns along a line, a move that is right there isn't a line's
  move there: the file lists every way in and every way on, so the screen's hint and
  replies follow a line whichever right move the child finds;
- a line doesn't end quiet: the other side has a capture due after it, or one of its
  replies gives the solver a capture. A puzzle that stops with a capture on the board
  shows the child more to play than it let them. A safe move's replies may still give
  men, since the threat it answers starts with one: the sacrifice is still there to
  make, only no longer wins;
- a safe puzzle isn't one move, has a capture due at the start, or has a move other
  than the right one that loses without a shot: each wrong move must leave the other
  side no capture due and a sacrifice after which the solver ends down
  (`puzzles::shot`), so the puzzle is a threat to see, not a man left hanging; the
  right move leaving no shot is its being right (above);
- a take's line wins more or fewer than its count, or a crown's line ends without a
  king made (a goal reached only by leaving the other side no move);
- a line leaves the other side a king more than it had, by the line's end or the best
  answer after it, as the screen would play it: the puzzle would teach a trade a game
  loses, since the solver counts a king as a man. A king given and taken back, a shot's,
  is fine;
- a wrong first move's line, as the screen plays it, runs more than eight plies: a
  child can't follow the exchanges to what they win;
- along a line, another legal move goes from and to the same squares, which a tap
  couldn't tell apart;
- it has no source.

A move is right by the goal within the puzzle's moves, so a take puzzle turns down a
move that wins as much only a move later, and a child sees a good move refused
([the report behind this](../decisions/puzzles.md#rivals)). `puzzles::rivals` reports those moves: at
each of the solver's turns along a line, a wrong move after which the solver still ends
the count up with best play over the moves left and two plies more, the captures due
beyond. The set tests and `tools/puzzles.goose` print them under their puzzle; they are
a report, not a refusal, until each is decided: a move that wins as much listed as a
line in its own right, or the position changed. A move whose capture is taken back, or
that wins less, is no rival: that is the lesson of Captures' first level, the double
whose last stop is safe. Both sets report none.

`tools/puzzles.goose` adds the computer player's view at full skill: its root scores,
whether the moves it rates best solve the puzzle, a second engine sharing only the
rules with the solver, and whether it scores a right first move as losing material
(under −50, half a man). It plays for material, so it is not asked about crowning.

The solver counts a king as a man, so `build/puzzles kings FILE` checks every puzzle
where a king is made, by either side, on a first move's line: the move itself, the
solver's best play after it over three plies and the captures due, a wrong move's line as
the screen plays it, or a file's line and the answer after it. The computer player at
full skill scores each first move exactly, and the puzzle passes when every right move
scores at least 50 above every wrong one, of the pairs where either makes a king, or
when every right move wins by force. A crown puzzle always passes: its goal is the king,
and the computer player judges by material. Every library puzzle passes
([why](../decisions/puzzles.md#checks)). With `--every` it scores every puzzle's first
moves, kings made or not, and marks `PREFERS` where the computer player scores a wrong
first move 50 or more above a right one, crowning and right moves that win by force
aside: such a puzzle teaches a move weaker than another. Puzzles added to a library pass
it.
`test/perft.py puzzles international src/puzzles/international.txt` (and `russian
src/puzzles/russian.txt`, `brazilian src/puzzles/brazilian.txt`) plays every line with
the independent generator, checking each move and each position's moves against
`build/perft`; for Russian, which has no published perft table, it is the only
independent check. `scripts/test.sh` runs it on all three files.

`tools/puzzles.goose try FEN GOAL MOVES [LINE]` shows the right moves, the line the
screen would play, and what the checks say. `find SIDE GOAL MOVES MINE THEIRS COUNT
[SEED [KINGS [CORE]]]` places both sides' men in game-like camps and keeps positions
with exactly one right move at each turn that pass every check, the game going on after
the line; a take in more moves must be a shot, and a safe move must answer a threat.
CORE is a motif's skeleton for white, filled round with camps; black's puzzles are
white's turned round. Both take `--variant NAME` (International by default); find also
takes `--rows N`, the rows a camp spans, and `--tempo`, a take that starts with a free
tempo.
