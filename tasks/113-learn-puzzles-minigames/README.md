# 113: Learn, Puzzles, and Mini-games

Status: in-progress (2026-12-05: the concept signed off with the user's answers; the
prototype, the English names and the code review settled; the build next)

An epic: the subtasks below, one file each, in order. The app teaches in three places
that grew apart: How to play (10 rule steps, 11 in Russian, moves lit), the puzzles'
course (Learn's 12 puzzles repeat the same rules without lit moves, then Captures,
Crowning, Shots, King shots and Safe move), and Today's rated puzzles. A brief for a
"draughts school" (2026-12-04, written with ChatGPT, local, not in git) adds movement and
capture drills, mini-games, kings, tactics and endgames. The user wants the flow designed
again from first principles rather than a school added beside the rest.

- [research.md](research.md): the sources, the KNDB line (the Dutch federation's youth
  course, Van der Wal, Wiersma, Sijbrands) the baseline, the Ukrainian programmes read,
  other apps' puzzles, the mini-games' rules.
- [concept.md](concept.md), read as [concept.html](concept.html) with its board diagrams
  (`python -I build.py concept.md concept.html` after an edit; a board is a
  `<!-- board ... -->` comment in the Markdown): Learn, Puzzles, Mini-games, home.
- [icons/](icons/): six drawn for the brief, renamed from Estonian to English
  (liikumine, löömine, mängud, tamm, kavalus, lõppmäng), and two more (Race to king,
  Fewer men), redrawn in the app's icon style for the prototype (2026-12-05): one color,
  a 24-unit grid, a light man a ring and a dark man a disc. The brief's originals are in
  git history (c5fb6d7f).
- [names.md](names.md): the names, English candidates with a recommendation each for the
  user to choose, and the Estonian hand-off with its references' URLs (2026-12-05).
- [strings-et-prompt.md](strings-et-prompt.md): the prompt for a review of the Estonian
  of every text this branch added, each with its English, place, and room (2026-12-05).

## Subtasks

| # | Subtask | Status |
| --- | --- | --- |
| 01 | [The concept](01-concept.md) | done |
| 02 | [The prototype](02-prototype.md) | done |
| 03 | [The code review](03-code-review.md) | done |
| 04 | [The first mini-games](04-first-minigames.md) | in-progress: built; the Mac and the tablet to check |
| 05 | [Learn](05-learn.md) | todo, after 04's step 0 |
| 06 | [Puzzles](06-puzzles.md) | in-progress: built; the Mac and the tablet to check |
| 07 | [The next mini-games](07-next-minigames.md) | in-progress: built; the Mac and the tablet to check |
| 08 | [Practice by the levels](08-practice-by-the-levels.md) | built 2026-12-06; the device check is the user's |

04, 05 and 06 run side by side, 05 once 04's step 0 is in
([03](03-code-review.md#report)). Each records its decisions in `docs/decisions/` and
updates `docs/architecture/` as it lands (`AGENTS.md`).

## Decisions (2026-12-05)

The first round, one path replacing How to play and the course, with chapters, kinds of
activity and mini-games as its steps, was rejected: one path everyone must take is wrong
for an app that is for anyone, it threw away a tutorial that works, stars-and-rocks
drills suit a four-year-old but not everyone, and the mini-games don't form a
progression. Its prototype is in git history at 831a176f. Then, on that round and the
concept:

1. **Three things, not one path**: Learn (How to play and simple first exercises),
   Puzzles (the more advanced practice, Today at its centre), and Mini-games (a door of
   their own, not steps of a progression).
2. **For anyone**, adults and children alike, not built around ages 4 to 6. Exercises for
   the youngest are optional, never a path everyone must take.
3. **How to play stays** as Learn's base, changed only where there is a reason.
4. **Nothing for trainers or parents**: no pins, no links outside the app of any kind.
   They open the set or game a child needs. Learn may link to a mini-game where one fits
   naturally. Offering a mini-game from a player's weak spots is a later idea.
5. **Mini-games use the board they need**, whatever draughts is chosen.
6. **Mini-games against a friend or the computer** (the user, 2026-12-05, after the
   prototype's first round; it replaces "against the computer only" of the same morning,
   which held that two people are better served by a real board). Every mini-game offers
   New game's opponents: a friend, or the computer easy, medium or hard. A trainer or a
   parent can then play a child at the child's pace with no board to hand, taking the
   second side to teach, and the choice costs little: New game's setup already has it.
7. **Both sides** of a mini-game whose sides differ are playable: each teaches something.
8. **No voice** for now; a child who can't read plays with an adult beside them.
9. **Hare and hounds is not a first game**: it is harder than the rest.
10. **Learn after New game** on home, for good, lit while the player is learning.
    Mini-games a door of their own from the first set.
11. **Today open from the start**, nothing in Puzzles locked, as in other apps.
12. **The rating** moves with every library puzzle's first try, wherever it is played.
13. **The first set**: Race to king, King's chase, Give-away, and Fewer men (one or
    two rows each, as trainers start beginners). **The next set**, soon after: Hare and
    hounds, Mini draughts on 6×6, Catch the king, Two ahead.
14. **The curriculum's baseline** is the KNDB line in all three draughts; the Ukrainian
    programmes, read, sit beside it for the youngest on 8×8.
15. **Order of work**: concept, prototype, a code review, then the build, each round in
    a session or agent of its own.

On the prototype's takes (2026-12-05):

16. **No More**: Today's set stays as it is, with no further set after it; the moon still
    ends the day. A theme's Practice is the way to play on at the player's level.
17. **Again, not now**: replaying the library puzzles missed is a possible later idea,
    not part of this task.
18. **The rating shows beside the Puzzles title**, on the library and a theme's page;
    still not on the puzzle screen.

On the names (2026-12-05), the English chosen from [names.md](names.md)'s candidates:

19. **The names**: Learn, holding How to play, Rules in action and First steps (Walk,
    King walk, Take them all); Mini-games: Race to king, King's chase, Give-away, Fewer
    men, then Hare and hounds, Mini draughts, Catch the king, Two ahead; a theme's
    Practice; the next theme Endgame. They replace the working names First to the crown
    and Winning a won position. Fewer men says plainest what it is, and its Estonian is
    the user's own, *Vähem ridu*. Hare and hounds keeps its name and the hare icon; a
    hounds icon of its own (a howling hound's head) is a later idea. The rest of the
    Estonian goes to another model with [names.md](names.md)'s hand-off. The user chose the Estonian
    from its proposals (2026-12-05): [names.md](names.md#the-estonian).

On the code review (2026-12-05), [03](03-code-review.md#report)'s questions:

20. **A mini-game is a trial game**: played on the game screen with the game in progress
    set aside, not kept if the app is closed, and not in Results or the history.
21. **The skill is read-only in a mini-game** (the user, 2026-12-05, replacing "the
    computer's skill adapts in a mini-game as in a game", the code review's first
    choice): against the computer a mini-game plays at the level's skill, which sets the
    computer's strength, but its end never moves it. The skill measures the player in
    the game; a mini-game's goals and boards say little about that.
22. **No hint, lookout or moves' marks** in a mini-game.
23. **King's chase's men home** are a byte in `rules::Position`; the saved game's version
    goes up.

On home's crowding (the user, 2026-12-05, from `home-learn.html`'s takes):

24. **Results and Learn change places past the basics**: Learn third and Results last while
    the player is learning, Results third and Learn last once past the basics
    (`shell::past_basics` as it is; a win against a friend doesn't count). It replaces
    decision 10's "for good". Not taken: the three as one row of tiles, or folded under a
    Practice row.
25. **Every home row fits on an upright tablet**, the board in portrait as large as the room
    left, the 3D board most; on a phone too short for that (the iPhone 13 mini) the last
    row scrolls under the fade and the board keeps its size
    ([rendering decisions](../../docs/decisions/rendering.md#learn)).

On the mini-games' levels (the user, 2026-12-05):

26. **Every level beatable by good play**, on both sides of every mini-game, hard still
    clearly stronger than medium: a mini-game plays at most at skill 80 (Two ahead on
    8×8 at 65), and a level reads a solved table only for ends within its sight past its
    search ([ai decisions](../../docs/decisions/ai.md#mini-games-2026-12-05-task-113),
    the numbers in [07](07-next-minigames.md#every-level-beatable-2026-12-05)). Catch the
    king on 10×10 as the lone king was not beatable at medium or hard until 30.

On the testers' round (the user, 2026-12-05):

27. **Leaving a puzzle that can't be continued is a miss**: a Practice puzzle not had
    before counts as its first try failed until it is solved, so leaving it unsolved
    moves the rating as a miss; Today's puzzles, which can be come back to all day,
    count nothing on leaving ([puzzles decisions](../../docs/decisions/puzzles.md)).
28. **A mini-game's back goes where its setup was opened from**: from First steps' or
    How to play's end, Learn; from the mini-games' list, the list
    ([rendering decisions](../../docs/decisions/rendering.md)).
29. **No count in Give-away**: its panel shows none of the draw's counts. A draw there
    comes unannounced, and stays so: a side can always give its pieces to a king.
30. **Catch the king on 10×10 starts drawn**: three kings on 47 to 49 against the lone
    king on 23, on the long diagonal, replacing four kings (decision 26's gap). The lone
    king holds against every level; the kings win against easy's lone king only
    ([rules decisions](../../docs/decisions/rules.md)).
31. **The lone king holding out is its win**, on the end card and in its best
    ([rendering decisions](../../docs/decisions/rendering.md)).

## Acceptance criteria

- [x] The brief checked against its sources, and the 10×10 material found
- [x] The concept, signed off by the user with their answers
- [x] The prototype, signed off by the user (2026-12-05)
- [x] The code review's way in, agreed with the user (2026-12-05)
- [ ] The first set, Learn and Puzzles built and checked on the Mac and the tablet
- [ ] The next set built
