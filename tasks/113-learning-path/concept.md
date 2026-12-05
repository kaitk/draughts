# 113: Learn, Puzzles, and Mini-games, the concept

Status: for the user to sign off (2026-12-05, second round). No UI: what each place holds,
how a player finds it, and what to build first. The sources are in
[research.md](research.md), the decisions it builds on in [README.md](README.md).
[concept.html](concept.html) is this page with pictures.

## In short

Three places beside a game, each with a door on home, none a path anyone must take:

- **Learn** is How to play, kept as it is, with two small sets beside it: Rules in
  action (the puzzles' Learn theme, moved here) and First steps, three slow sets of star
  walks and captures for the youngest, found in the list or pointed to.
- **Puzzles** keeps Today at its centre and lets a player go on: another set at their
  level once the day's is done, every theme open with a practice at their level, and the
  puzzles they missed to play again. The course's themes grow along the KNDB line.
- **Mini-games** are a door of their own: games with one changed rule, each played
  against the computer or a friend, from either side. The first three are First to the
  crown, King's chase, and Give-away, all on the draughts' own board with its own rules
  and only the end changed. Hare and hounds, Mini draughts, and Catch the king follow.
- A parent or trainer pins any Learn set or mini-game to a player's home; a link that
  opens one comes later.

Home's order: Continue, New game, Learn, Puzzles, Mini-games.

## Home

![Learn](icons/01-moving.svg) ![Mini-games](icons/03-games.svg)

The doors, top to bottom:

1. **Continue** or **Replay**, as now.
2. A **pinned** set or game, when a parent or trainer has pinned one
   ([pointing](#finding-and-pointing)).
3. **New game**, as now.
4. **Learn**, on home for good, replacing How to play's row. While a player is still
   learning (`shell::past_basics`), it is lit and its note is How to play's progress
   ("3 / 10 steps"); after that it is a quiet row. Its icon is the man walking to a
   target (`01-moving`).
5. **Puzzles**, as now: today's dots, a check once the day's set is solved.
6. **Mini-games**, a door of its own, with the hare and hounds icon (`03-games`).
7. The games played with the rating, and Settings, as now.

**Learn after New game.** New game is the door most players need on most days, a child
who already plays among them. A new player is already offered How to play on their
player card ("Do you know how to play?"), so Learn needn't be first to be found; and
unlike How to play's row today, which leaves home once the basics are known and moved
the rows under it, Learn never leaves, so the doors keep their places. It stays lit while
the player is learning, which is what the tester who missed the tutorial needed
(2026-11-19). Learn before Puzzles, because a beginner needs it first and Today opens only
after the basics. Mini-games last of the three, because they are a side door, found or
pointed to.

Home grows by two rows for a player past the basics (one for a beginner, whose How to play
row becomes Learn). Where the rows don't fit they already scroll; a phone in landscape
scrolls sooner.

## Learn

Learn holds three things, in this order:

1. **How to play**, the tutorial, for the draughts chosen (the switch as in the puzzles'
   library).
2. **Rules in action**, the puzzles' Learn theme moved here: the same rules again
   without the moves lit.
3. **First steps**, three optional sets for the youngest beginners.

Nothing in Learn is locked, and nothing in it is a step everyone must take. Learn
doesn't grow into tactics or endgames: those are Puzzles' themes and the mini-games.

### How to play, step by step

The tutorial teaches the rules well and quickly to adults and to most children, so it
stays as it is. Each step, checked for a reason to change it:

| Step | What changes | Why |
| --- | --- | --- |
| Move, then the answer, then a move again | Nothing | It is the game's turns in one step. |
| Jump to take | Nothing | |
| You must take | Nothing | |
| Keep jumping, backwards too | Nothing | |
| Take the most (International, Brazilian) or Choose any (Russian) | Nothing | The one rule that differs most, taught per draughts already. |
| Become a king | Nothing | |
| Kings fly | Nothing | |
| Kings take from afar | Nothing | |
| Kings jump on too | Nothing | Added 2026-11-19 for a tester; works. |
| Crowned on the way (Russian) | Nothing | |
| Win | Nothing | |
| The end card: Puzzles, New game, Home | Puzzles becomes **Rules in action** | The Learn puzzles it opened move to Learn as Rules in action. |

<!-- board size=8 white=b2,f2 black=c3,g3,g5 path=f2,h4,f6 caption="How to play's Take the most, kept: both men can take, the one on f2 takes two." -->

Two changes were weighed and set aside. A step for International's and Brazilian's man
that passes the far row in a capture and stays a man: Rules in action teaches it, and a
beginner meets it rarely. The board's rows, columns and diagonals before the rules, as the
Ukrainian programme does for five-year-olds: a grown-up doesn't need it, and First steps
does it by walking.

### Rules in action

The puzzles' Learn theme, unchanged: 12 puzzles per draughts, the moves not lit, stars
kept by the same ids under `stars.<draughts>`, so no player's file changes. It is the
bridge from a tutorial with lit moves to puzzles without them. Its end offers First to
the crown ([mini-games](#the-first-three)).

### First steps

![Walk](icons/01-moving.svg) ![Take them all](icons/02-taking.svg) ![King walk](icons/04-king.svg)

For a four- to six-year-old, or anyone who wants the moves slower than How to play gives
them. Three sets, about six levels each, on the 8×8 board in every draughts (a 10×10 board
is a long walk for a small child), under the rules of the player's draughts (International's
on 8×8 are Brazilian's):

- **Walk** (`01-moving`): a man collects the stars on the board, forward only, round
  rocks; later levels set a man of the other side's to avoid.
- **King walk** (`04-king`): a king collects stars, far along its diagonals, round rocks.
- **Take them all** (`02-taking`): a man or a king takes every piece of the other side,
  which doesn't move; two jumps first, then backward ones, then a choice of routes.

<!-- board size=8 white=c1 stars=d2,d4 rocks=c3 path=c1,d2,e3,d4 caption="Walk: the man collects both stars; the rock on c3 sends it round." -->

<!-- board size=8 white=a1 black=b2,d4,f4 path=a1,c3,e5,g3 caption="Take them all: three in one move, the last jump backward." -->

A level is done when its goal is met, however many moves it took; the set shows its
levels done as How to play shows its steps. No stars to win and no par: a score of moves
makes a child grind levels for it (the pitfall in research.md). The moves are lit on a
set's first two levels and not after (fading help, as lichess's arrows). A move that
can no longer reach the goal slides back, as a puzzle's wrong move does, and costs
nothing. These are the brief's movement and
capture drills, the lichess Learn stars, and the Ukrainian programme's walks along a
diagonal, one idea a level.

Later sets, if the first three are used: **Be careful** (tap every piece that must take,
the Ukrainian programme's game) and **Breakthrough** (one man past a blocker to the king
row).

### Finding and pointing

- **Found**: every set has its row in Learn, every mini-game its row in Mini-games, each
  with its icon, so a child who can't read finds them by picture.
- **Pinned**: a parent or trainer on the child's device opens a set or a game and pins
  it to a player. The player's home then shows it as a row under Continue, with its icon,
  until it is unpinned or done (a set's last level, a mini-game won from each side). One
  pin per player, nothing leaves the device.
- **A link**, later: `https://kaitk.github.io/draughts/go/<id>` opens the set or game for
  the player on the device (an Android App Link, an iOS universal link), and a static
  page says what it is and where to get the app. A trainer prints its QR code for a
  club. It needs the page, the links' platform files, and a small hook in the Java class.
- Every set and game has a stable id, as puzzles have, which pins and links name.

### The basics, and what they open

`shell::past_basics` stays, with one of its three tests renamed: How to play played to its
end in any draughts, a game against the computer won, or half of Rules in action solved in
any draughts. It now decides two things:

- whether Learn is lit on home, as it decides How to play's row now;
- whether Today is open. Today opened once all of Learn was solved in any draughts
  (2026-11-14); a grown-up who knows draughts had to solve 12 easy puzzles to reach it.
  Past the basics is enough: the day's pick keeps to the themes opened (Captures, the
  themes with a course puzzle solved, the rest by the rating), which keeps a beginner on
  easy captures. A daily puzzle may still use a rule only Rules in action showed (the
  uncrowned pass); it then teaches it, as a puzzle's wrong move shows why.

The rating's first value (`shell::first_rating`) counts Rules in action's stars with the
course's, as it counted Learn's.

## Puzzles

![Shots](icons/05-tactics.svg) ![Endgame](icons/06-endgame.svg)

The more advanced practice. Today opens once the player is past the basics; the rest is
open from the start. Four parts, in this order:

1. **Today**, at the head: the day's few puzzles at the player's rating, a warm-up, the
   middle, and a stretch, picked as now (`puzzles::pick`), the same all day, gone the
   next.
2. **More**, once the day's set is solved: under the moon, another set of the same size
   by the same pick, as many times as the player wants. It replaces "No one more after
   the day's set: the moon ends the day" (2026-11-14), revisited 2026-12-05: the moon
   still says the day is done, and More is a quiet offer, not a goal.
3. **Again**, once there is any: the library puzzles whose first try won fewer than three
   stars, the newest first, played for stars and unrated; one solved with three leaves.
   Missed puzzles never come back by themselves, as in lichess and chess.com.
4. **Themes**, the library: every theme open from the start, since Learn's gate has left
   with it. A theme's page holds its course levels as now (made by hand, in the order the
   courses teach them, stars by id, unrated) and, under them, **Practice**: puzzles of
   that theme from the library at the player's rating, one after another, as lichess's
   themes run its feed.

**The rating** stays Elo's, per player and draughts, moved by a library puzzle's first
try wherever it is played: Today, More, or a theme's practice. The course and Rules in
action don't move it; they seed it, as now. It shows as a number on the puzzles' head
beside the draughts switch, as the games' rating shows on home, and still not on the
puzzle screen.

**Not now**: a streak of days (rejected 2026-11-14, kept: a missed day is a loss); a
clock (Puzzle Rush, Storm), which rewards guessing and goes against "do not require
speed"; races against other players, which need a network. **Later**: Climb, lichess's
Streak without a clock, unrated, the puzzles getting harder until the first miss, the best
run kept, the "play more" for grown-ups; and a page of the player's strong and weak
themes, which could later suggest a theme or a mini-game (decision 4's later idea).

**The themes grow along the KNDB line**, our own positions as now, made by
`tools/puzzles.goose`: after Captures, Crowning, Shots, King shots and Safe move come
Blocking (Van der Wal's lesson 7), Endgame (king against men, opposition, the long
diagonal; `06-endgame`), the named shots (Sijbrands), and Opening traps. Russian and
Brazilian take the same themes where their rules allow, their Endgame with three kings
against one. Shots may take the `05-tactics` icon in place of its target.

**Supply.** More and Practice drain the library faster. International's has 3,664
puzzles, 293 rated 1,500 or more; Russian's 2,341, 44 of them; Brazilian's 2,110, 68.
Russian's and Brazilian's libraries hold only Captures, Crowning and Shots. A strong
grown-up who plays More runs out at the top in days on 8×8, so the pick steps down when a
band runs dry, as lichess's does, and task 097's refill matters more.

Set against the references:

| | lidraughts | lichess | chess.com | Draughts, proposed |
| --- | --- | --- | --- | --- |
| Daily | One for all, by votes | One for all | One for all, five hearts | A few, at the player's rating |
| More at your level | Rated feed | Rated feed, difficulty offset | Rated, 3 a day free | More sets, rated |
| Themes | None | Many, each a feed | Custom, unrated | Course levels and a rated practice |
| Missed again | No | Dashboard's replay | Custom, failed only | Again, unrated |
| Timed or races | None | Storm, Streak, Racer | Rush, Battle | None now; Climb later, untimed |
| Which games | International, Frisian, Russian | chess | chess | International, Brazilian, Russian |

## Mini-games

![Mini-games](icons/03-games.svg)

Short games with one changed rule, each teaching one idea of the real game by playing it.
They are a door of their own and not steps of anything: a child finds one, a parent or
trainer pins one, Learn and Puzzles link to one at a natural point. Each:

- uses the board it needs, whatever draughts is chosen, and the chosen draughts' rules
  where it keeps them;
- is played against the computer (easy, medium, hard, as New game) or a friend on the
  same device;
- can be played from either side, and an asymmetric one asks which;
- keeps the player's results per game and side, which its row shows.

### The first three

Recommended because all three use the rules engine as it is, on the boards the app
already draws, with only a start and an end changed; they span a race anyone gets at once,
an asymmetric chase, and a game that turns the rules inside out; and all three are
Van der Wal's games of the week, the 10×10 course's own.

**First to the crown** (an icon to draw: two men racing to a crown). The race to a king.

- Board and start: the draughts' own. On 10×10 five men each on the back row; on 8×8 four.
- Rules: the draughts' own; whoever makes a king first wins. A side left with no move
  loses, as ever. In Russian a man crowned in the middle of a capture has made a king; in
  International and Brazilian a man that only passes the far row in a capture has not.
- For: anyone who knows how the men move, from about five; easy to start, with tempo
  and the breakthrough sacrifice in it for a grown-up.
- Sides: the same game for both, white moves first.
- The computer: the normal search with a king made scored as a win, and its levels as in
  a game. Ten men leave hard little it can't see.
- Links: Rules in action's end; the Crowning theme's page.

<!-- board size=10 white=a1,c1,e1,g1,i1 black=b10,d10,f10,h10,j10 caption="First to the crown on 10×10." -->

<!-- board size=8 white=a1,c1,e1,g1 black=b8,d8,f8,h8 caption="First to the crown on 8×8." -->

**King's chase** (`04-king`). One king against four men.

- Board and start: the draughts' own; four white men on the first row, a black king on
  the far row (a first guess, to tune by play so neither side wins by force).
- Rules: the draughts' own. A man that reaches the far row is home: it scores and comes
  off. The king scores each man it takes. If a man takes the king, or the king has no
  move, every man left scores.
  It ends when no man is left; the score is men home against men taken, four in all.
- For: anyone past How to play's kings; from about six. As the king it teaches what a
  flying king reaches and where it stands to be taken; as the men, moving together so
  each covers the other.
- Sides: either; the row keeps the best score from each.
- The computer: the normal search with the score as its evaluation; five pieces, so even
  medium sees far. Easy leaves a man unguarded, as a person does.
- Links: First steps' King walk, at its end; the King shots theme's page.

<!-- board size=10 white=a1,c1,g1,i1 black=Kf10 caption="King's chase on 10×10, a first guess at the start." -->

**Give-away** (`02-taking`). Lose everything to win.

- Board and start: the draughts' own, the usual start.
- Rules: the draughts' own, captures compulsory, the majority rule where the draughts has
  it; the side that has no move, every piece given or blocked, wins. The draw rules as in
  a game.
- For: anyone who knows the capture rules; children laugh at it, and it is a real game
  for grown-ups too. It drills that a capture is forced, and how to force one, which is
  how a shot works.
- Sides: the same game for both.
- The computer: the normal search with the end turned round (no move is a win) and its
  evaluation turned round (fewer pieces and fewer moves are better). Its levels hold.
- Links: First steps' Take them all, at its end; the Shots theme's page (give men, then
  take more).

<!-- board size=10 white=a1,c1,e1,g1,i1,b2,d2,f2,h2,j2,a3,c3,e3,g3,i3,b4,d4,f4,h4,j4 black=a7,c7,e7,g7,i7,b8,d8,f8,h8,j8,a9,c9,e9,g9,i9,b10,d10,f10,h10,j10 caption="Give-away starts as a game does." -->

### Later

In the order to build them:

1. **Hare and hounds** (`03-games`), on 8×8 in every draughts. Four hounds on the far
   row step one square diagonally forward, one hound a turn; the hare steps one square
   any diagonal way and moves first; nobody takes. The hare wins on the hounds' first
   row; the hounds win by leaving it no move. With perfect play the hounds win, so it
   teaches keeping a line together, which matters in every draughts, and even a child
   who plays well learns from it (decision 7). The game is small enough to solve whole:
   the computer's hounds play the solved moves at hard and slip at easy; its hare plays
   the line that keeps the hounds thinking longest. The hare is a king that doesn't fly
   (English's), the hounds men, captures off. Links: First steps' Walk; the Endgame
   theme.
2. **Mini draughts**, six men each on 6×6, the whole game in ten minutes: the closest to
   a real game for a young beginner on 10×10, from Van der Wal's lesson 3. It needs a
   6×6 board (rules, the flat and 3D boards, the computer's tables).
3. **Catch the king** (`06-endgame`): four kings against one on 10×10 (three usually
   can't), three against one on 8×8 (Petrov's triangle, under the 15-move count the app
   already keeps). Both sides; the lone king's side is a draw to hold. Linked from the
   Endgame theme, when it comes.
4. **Winning a won position**: two men up, the strong side wins by taking everything,
   the other by making a king. Composed positions per board; both sides.

**Set aside**: Corners (*уголки*), whose moves are along rows and columns, not draughts;
Blockade, found in no source and taught by hare and hounds; the club activities (making
your own combination, draughts with a delay).

## What the engine needs for the first set

- **`rules` stays as it is.** A mini-game's start is a FEN (`rules::parse_fen`), and
  every move is the draughts' own.
- **A package `minigames/`**, pure and headless like `puzzles/`: a fixed table of the
  games (id, board per draughts, start, sides, the end rule) and the end test over a
  position and the move just played: a king made (First to the crown), no move as a win
  (Give-away), the score and a man home taken off (King's chase). Tested in
  `test/minigames/`.
- **The computer's aim** (`ai`): a field on start choosing the end test and the
  evaluation: the normal game, a king made as a win, the end and the material turned
  round, or the chase's score. The levels' plies and margins stay; the tuning tests run
  per aim.
- **The game** (`game/`) carries the mini-game's id: its panel says the goal, as a
  puzzle's does, its end card says the result in the game's words, and undo and the
  record work as in a game.
- **The board**: a man home in the chase lifts off, as a taken piece does.
- **The player's file**: results per game, draughts and side (`mini.<id>.<draughts> =
  ...`), and the one pin (`pinned = <id>`).
- **Strings** for each game's name, goal and end, in every language.

First steps needs a small runner beside it: one side moves, the other's pieces stay,
the goal is stars reached or everything taken, and a rock is a square left out of the
board for that level (a copy of the variant whose mask the level sets). Hare and hounds
later needs a captures-off flag in `rules::Variant`; Mini draughts a 6×6 variant.

## Per-draughts differences

| | International | Brazilian | Russian |
| --- | --- | --- | --- |
| How to play | 10 steps, Take the most | as International | 11 steps, Choose any, Crowned on the way |
| First steps | 8×8, its rules there (Brazilian's) | 8×8 | 8×8 |
| First to the crown | 10×10, five men; passing the far row in a capture isn't a king | 8×8, four men; as International | 8×8, four men; crowned on the way wins |
| King's chase | 10×10; the king must take the most | 8×8; the king must take the most | 8×8; the king chooses |
| Give-away | the majority rule decides much of it | as International | free choice, the classic *поддавки* |
| Catch the king (later) | four kings against one | three against one, 15 moves | three against one, 15 moves |
| Puzzle library | 3,664, every theme | 2,110, three themes | 2,341, three themes |
| Curriculum | KNDB line | KNDB line on 8×8 | Russian school's motifs; Ukrainian on-ramp |

## The curriculum's baseline

The KNDB line (Van der Wal, Wiersma, Sijbrands, with Goedemoed's courses) is the baseline
in all three draughts: it orders Puzzles' themes and gives the mini-games. The Ukrainian
programmes were read (research.md): the 2015 programme is a good on-ramp for ages 5 to 7
on 8×8 and ends halfway through Van der Wal's first level, and the 2023 and 2025 articles
are a framework and a study of children's attention, not content. So they sit beside the
KNDB line, not instead of it, and give First steps its walks and its later Be careful.

From the brief: goal predicates instead of one line, rule profiles kept out of normal
play, one idea per exercise with few pieces, both sides of an asymmetric game, and every
position our own with the source of its idea recorded. Its Russian default and its school
beside the rest are not taken.

## Questions for the user

1. **Learn after New game, for good, lit while learning?** Recommended: yes, so the doors
   never move. The other way is today's: first and lit until the basics, then below.
2. **Mini-games a door of their own from the first three?** Recommended: yes; three games
   with a growing list are enough, and inside Learn they would read as lessons. The other
   way: a row in Learn until there are six.
3. **Does More move the rating?** Recommended: yes, every library puzzle's first try moves
   it wherever it is played, as lichess's feed does, so the rating keeps up with a player
   who plays a lot. The other way: More and Practice unrated, the rating Today's alone.
4. **The first three: First to the crown, King's chase, Give-away?** Recommended: yes,
   none needing a new board. The other way: Mini draughts in Give-away's place, nearer a
   real game for a young beginner, at the cost of a 6×6 board.
5. **Pointing: the pin first, the link later?** Recommended: yes; the pin works on the
   child's own device with nothing online. The other way: the link first, for clubs
   whose trainer isn't at the child's device.
