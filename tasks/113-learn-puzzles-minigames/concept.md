# 113: Learn, Puzzles, and Mini-games, the concept

Status: signed off with the user's answers (2026-12-05, second round), save Puzzles' More
and Again, which the prototype decides. No UI: what each place holds, how a player finds
it, and what to build first and next. The sources are in [research.md](research.md), the
decisions in [README.md](README.md). [concept.html](concept.html) is this page with
pictures.

## In short

Three places beside a game, each with a door on home, none a path anyone must take:

- **Learn** is How to play, kept as it is, with two small sets beside it: Rules in
  action (the puzzles' Learn theme, moved here) and First steps, three slow sets of star
  walks and captures for the youngest, found in the list.
- **Puzzles** keeps Today at its centre, open from the start, and every theme open with
  its course levels and a practice at the player's level. The course's themes grow along
  the KNDB line (the Dutch federation's youth course). Whether a player can also go on
  after the day's set (More) and replay the ones missed (Again) is for the prototype.
- **Mini-games** are a door of their own: games with one changed rule, each played
  against a friend or the computer, from either side where the sides differ. The first
  set: First to the crown, King's chase, Give-away, and Fewer men (one or two rows each).
  The next, soon after: Hare and hounds, Mini draughts, Catch the king, and Winning a
  won position.
- Nothing for trainers or parents: they open the set or game a child needs. Learn links
  to a mini-game where one fits naturally. No web links of any kind.

Home's order: Continue, New game, Learn, Puzzles, Mini-games.

## Home

![Mini-games](icons/03-games.svg)

The doors, top to bottom:

1. **Continue** or **Replay**, as now.
2. **New game**, as now.
3. **Learn**, on home for good, replacing How to play's row. While a player is still
   learning (`shell::past_basics`), it is lit and its note is How to play's progress
   ("3 / 10 steps"); after that it is a quiet row. Its icon is How to play's, the finger
   tapping (`gui::HOW`), as the row it replaces had (2026-12-05).
4. **Puzzles**, as now: today's dots, a check once the day's set is solved.
5. **Mini-games**, a door of its own, with the hare and hounds icon (`03-games`).
6. The games played with the rating, and Settings, as now.

**Learn after New game.** New game is the door most players need on most days, a child
who already plays among them. A new player is already offered How to play on their
player card ("Do you know how to play?"), so Learn needn't be first to be found; and
unlike How to play's row today, which leaves home once the basics are known and moved
the rows under it, Learn never leaves, so the doors keep their places. It stays lit while
the player is learning, which is what the tester who missed the tutorial needed
(2026-11-19). Learn before Puzzles, because a beginner needs it first. Mini-games last of
the three, because they are a side door, found when wanted.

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

Later sets, if the first three are used, under working names (neither is a programme's
official name; both are named when built): one to tap every piece that must take (the
Ukrainian 2015 programme's classroom game, "Be careful!" in translation) and one to take
a man past a blocker to the king row (Goedemoed's pre-course lesson "breakthrough"; not
the modern board game of that name).

### Finding

- Every set has its row in Learn, every mini-game its row in Mini-games, each with its
  icon, so a child who can't read finds them by picture. A parent or trainer opens the
  one a child needs; the app adds nothing for them (2026-12-05).
- Where a set and a mini-game teach the same thing, the set's end may offer the game, as
  How to play's end offers its ways on. Only where it fits naturally.
- Every set and game has a stable id, as puzzles have, which its results are kept by.

### The basics

`shell::past_basics` stays, with one of its three tests renamed: How to play played to its
end in any draughts, a game against the computer won, or half of Rules in action solved in
any draughts. It now decides only whether Learn is lit on home, as it decides How to
play's row now.

**Today is open from the start** (2026-12-05), as the daily puzzles of lichess,
chess.com and lidraughts are, to anyone, signed in or not. (The learning apps, Duolingo
Chess and ChessKid, put their puzzles inside the lessons, which isn't ours.) It
opened once all of Learn was solved in any draughts (2026-11-14), so a grown-up who knew
draughts had to solve 12 easy puzzles to reach it. The day's pick keeps to the themes
opened (Captures, the themes with a course puzzle solved, the rest by the rating), which
keeps a beginner on easy captures. A daily puzzle may still use a rule only Rules in
action showed (the uncrowned pass); it then teaches it, as a puzzle's wrong move shows
why.

The rating's first value (`shell::first_rating`) counts Rules in action's stars with the
course's, as it counted Learn's.

## Puzzles

![Shots](icons/05-tactics.svg) ![Endgame](icons/06-endgame.svg)

The more advanced practice. Nothing in it is locked (2026-12-05): no app studied keeps
its puzzles behind its daily one. In this order:

1. **Today**, at the head: the day's few puzzles at the player's rating, a warm-up, the
   middle, and a stretch, picked as now (`puzzles::pick`), the same all day, gone the
   next.
2. **Themes**, the library: every theme open from the start. A theme's page holds its
   course levels as now (made by hand, in the order the courses teach them, stars by id,
   unrated) and, under them, **Practice**: puzzles of that theme from the library at the
   player's rating, one after another, as lichess's themes run its feed.

**Open, for the prototype to decide** (the user is unsure of both):

- **More**: once the day's set is solved, another set by the same pick, as many times as
  wanted; it would replace "the moon ends the day" (2026-11-14). The others don't do it
  this way: lichess's and chess.com's daily puzzle is one for everyone, and their "more"
  is a rated feed open at any time, not a set after the daily. The nearest in ours is a
  theme's Practice, or a mixed Practice of all themes, lichess's default feed.
- **Again**: the library puzzles whose first try won fewer than three stars, played again
  unrated. lichess keeps this in its dashboard (a replay of the ones missed) and
  chess.com in Custom Puzzles (failed only), both a step away from the main screen, not
  a row of their own.

**The rating** stays Elo's, per player and draughts, moved by a library puzzle's first
try wherever it is played, Today or a theme's practice, as lichess's feed does
(2026-12-05). The course and Rules in action don't move it; they seed it, as now. Where
it shows, a number on the puzzles' head beside the draughts switch or elsewhere, is for
the prototype; still not on the puzzle screen.

**Not now**: a streak of days (rejected 2026-11-14, kept: a missed day is a loss); a
clock (Puzzle Rush, Storm), which rewards guessing and goes against "do not require
speed"; races against other players, which need a network. **Later**: Climb, lichess's
Streak without a clock, unrated: it starts a little under the player's rating and each
puzzle solved steps up, until the first miss, the best run kept, the "play more" for
grown-ups (Today and Practice already keep to the player's rating); and a page of the player's strong and weak
themes, which could later suggest a theme or a mini-game (decision 4's later idea).

**The themes grow along the KNDB line**, our own positions as now, made by
`tools/puzzles.goose`: after Captures, Crowning, Shots, King shots and Safe move come
Blocking (Van der Wal's lesson 7), Endgame (king against men, opposition, the long
diagonal; `06-endgame`), the named shots (Sijbrands), and Opening traps. Russian and
Brazilian take the same themes where their rules allow, their Endgame with three kings
against one. Shots may take the `05-tactics` icon in place of its target.

**Supply.** Practice (and More, if kept) drains the library faster. International's has 3,664
puzzles, 293 rated 1,500 or more; Russian's 2,341, 44 of them; Brazilian's 2,110, 68.
Russian's and Brazilian's libraries hold only Captures, Crowning and Shots. A strong
grown-up who practises a lot runs out at the top in days on 8×8, so the pick steps down when a
band runs dry, as lichess's does, and task 097's refill matters more.

Set against the references:

| | lidraughts | lichess | chess.com | Draughts, proposed |
| --- | --- | --- | --- | --- |
| Daily | One for all, by votes | One for all | One for all, five hearts | A few, at the player's rating |
| More at your level | Rated feed | Rated feed, difficulty offset | Rated, 3 a day free | A theme's practice; More sets, open |
| Themes | None | Many, each a feed | Custom, unrated | Course levels and a rated practice |
| Missed again | No | Dashboard's replay | Custom, failed only | Again, open |
| Timed or races | None | Storm, Streak, Racer | Rush, Battle | None now; Climb later, untimed |
| Which games | International, Frisian, Russian | chess | chess | International, Brazilian, Russian |

## Mini-games

![Mini-games](icons/03-games.svg)

Short games with one changed rule, each teaching one idea of the real game by playing it.
They are a door of their own and not steps of anything: a child finds one, a parent or
trainer opens one, Learn links to one where it fits. Each:

- uses the board it needs, whatever draughts is chosen, and the chosen draughts' rules
  where it keeps them;
- is played against a friend or the computer (easy, medium, hard), the opponents New
  game offers (2026-12-05, replacing "the computer only");
- can be played from either side, and one whose sides differ asks which: each side
  teaches something (2026-12-05);
- keeps the player's results per game and side, which its row shows, and never moves
  the games' rating.

**A friend on the same device** (2026-12-05, replacing "not now" of the same morning):
a trainer or a parent plays the second side at a child's pace with no board to hand. A
friend's game keeps no best result: the row's results are against the computer.

### The first set

The first three use the rules engine as it is, on the boards the app already draws, with
only a start and an end changed; they span a race anyone gets at once, an asymmetric
chase, and a game that turns the rules inside out; all three are Van der Wal's games of
the week, the 10×10 course's own. The fourth, Fewer men, is what trainers use with
beginners, and the cheapest of all.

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
- Linked from: Rules in action's end.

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
- Linked from: First steps' King walk, at its end.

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
- Linked from: First steps' Take them all, at its end.

<!-- board size=10 white=a1,c1,e1,g1,i1,b2,d2,f2,h2,j2,a3,c3,e3,g3,i3,b4,d4,f4,h4,j4 black=a7,c7,e7,g7,i7,b8,d8,f8,h8,j8,a9,c9,e9,g9,i9,b10,d10,f10,h10,j10 caption="Give-away starts as a game does." -->

**Fewer men** (`02-taking` until it has its own). The real game with fewer pieces, as
trainers start beginners.

- Board and start: the draughts' own, each side's men on fewer rows than the game's:
  one or two on 8×8 (three in a game), one to three on 10×10 (four in a game).
- Rules: the draughts' own, the end and the draw rules as in a game.
- For: a beginner past How to play, whose first games are short and whose board isn't
  full; a grown-up teaching a child.
- Sides: the same game for both.
- The computer: the normal search and levels. `rules::make_variant` already takes the
  rows a side starts with, so the start is one value; whether the computer leans on the
  full start anywhere (an opening book, tables) is for the code review.
- Linked from: How to play's end, beside New game.

<!-- board size=8 white=a1,c1,e1,g1,b2,d2,f2,h2 black=a7,c7,e7,g7,b8,d8,f8,h8 caption="Fewer men on 8×8, two rows each." -->

### The next set, soon after

Fixed as the next scope (2026-12-05), in the order to build them, each from either side
where the sides differ:

1. **Hare and hounds** (`03-games`), on 8×8 in every draughts. Four hounds on the far
   row step one square diagonally forward, one hound a turn; the hare steps one square
   any diagonal way and moves first; nobody takes. The hare wins on the hounds' first
   row; the hounds win by leaving it no move. With perfect play the hounds win, so it
   teaches keeping a line together, which matters in every draughts, and even a child
   who plays well learns from it (decision 7). The game is small enough to solve whole:
   the computer's hounds play the solved moves at hard and slip at easy; its hare plays
   the line that keeps the hounds thinking longest. The hare is a king that doesn't fly
   (English's), the hounds men, captures off. Both sides: as the hare, finding the gap;
   as the hounds, keeping the line.
2. **Mini draughts**, six men each on 6×6, the whole game in ten minutes: the closest to
   a real game for a young beginner on 10×10, from Van der Wal's lesson 3. It needs a
   6×6 board (rules, the flat and 3D boards, the computer's tables).
3. **Catch the king** (`06-endgame`): four kings against one on 10×10 (three usually
   can't), three against one on 8×8 (Petrov's triangle, under the 15-move count the app
   already keeps). Both sides; the lone king's side is a draw to hold.
4. **Winning a won position**: two men up, the strong side wins by taking everything,
   the other by making a king. Composed positions per board; both sides.

**Set aside**: Corners (*уголки*), whose moves are along rows and columns, not draughts;
Blockade, found in no source and taught by hare and hounds; the club activities (making
your own combination, draughts with a delay).

## What the engine needs, a first sketch

For the first and the next set. A sketch, not the design: after the prototype, agents
read the rules engine, the computer, the game and the menu code, and say the cleanest way
in, what to reshape and what to leave, with no abstraction added for its own sake.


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
  ...`).
- **Strings** for each game's name, goal and end, in every language.

First steps needs a small runner beside it: one side moves, the other's pieces stay,
the goal is stars reached or everything taken, and a rock is a square left out of the
board for that level (a copy of the variant whose mask the level sets). The next set
needs a captures-off flag in `rules::Variant` (hare and hounds), a 6×6 variant with its
flat and 3D boards (Mini draughts), and composed starts (Catch the king, Winning a won
position).

## Per-draughts differences

| | International | Brazilian | Russian |
| --- | --- | --- | --- |
| How to play | 10 steps, Take the most | as International | 11 steps, Choose any, Crowned on the way |
| First steps | 8×8, its rules there (Brazilian's) | 8×8 | 8×8 |
| First to the crown | 10×10, five men; passing the far row in a capture isn't a king | 8×8, four men; as International | 8×8, four men; crowned on the way wins |
| King's chase | 10×10; the king must take the most | 8×8; the king must take the most | 8×8; the king chooses |
| Give-away | the majority rule decides much of it | as International | free choice, the classic *поддавки* |
| Catch the king (next) | four kings against one | three against one, 15 moves | three against one, 15 moves |
| Puzzle library | 3,664, every theme | 2,110, three themes | 2,341, three themes |
| Curriculum | KNDB line | KNDB line on 8×8 | Russian school's motifs; Ukrainian on-ramp |

## The curriculum's baseline

The KNDB line (Van der Wal, Wiersma, Sijbrands, with Goedemoed's courses) is the baseline
in all three draughts: it orders Puzzles' themes and gives the mini-games. The Ukrainian
programmes were read (research.md): the 2015 programme is a good on-ramp for ages 5 to 7
on 8×8 and ends halfway through Van der Wal's first level, and the 2023 and 2025 articles
are a framework and a study of children's attention, not content. So they sit beside the
KNDB line, not instead of it, and give First steps its walks and its later sets.

From the brief: goal predicates instead of one line, rule profiles kept out of normal
play, one idea per exercise with few pieces, both sides of an asymmetric game, and every
position our own with the source of its idea recorded. Its Russian default and its school
beside the rest are not taken.

## Decided, and still open

Decided by the user (2026-12-05):

1. Learn after New game, for good, lit while learning.
2. Mini-games a door of their own from the first set.
3. Every library puzzle's first try moves the rating, wherever it is played.
4. The first set: First to the crown, King's chase, Give-away, and Fewer men; the next
   set soon after.
5. No pins, no links outside the app, nothing added for trainers or parents.
6. Today open from the start; nothing in Puzzles locked.
7. Mini-games against a friend or the computer, New game's opponents (replacing "the
   computer only", the same day).

Still open, for the prototype: More and Again in Puzzles, where the rating shows, and the
names of everything in English and Estonian.
