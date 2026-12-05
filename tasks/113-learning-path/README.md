# 113: Learn, Puzzles, and Mini-games

Status: in-progress (2026-12-05: the first round's one path rejected, the user's
decisions below; the second round, the concept without UI, for the user to sign off)

The app teaches in three places that grew apart: How to play (10 rule steps, 11 in
Russian, moves lit), the puzzles' course (Learn's 12 puzzles repeat the same rules
without lit moves, then Captures, Crowning, Shots, King shots and Safe move), and Today's
rated puzzles. A brief for a "draughts school" (2026-12-04, written with ChatGPT, local,
not in git) adds movement and capture drills, mini-games, kings, tactics and endgames.
The user wants the flow designed again from first principles rather than a school added
beside the rest. [research.md](research.md) has the sources found so far.

## The first round, rejected

One path, Learn, replacing How to play and the course: chapters in four parts (rules,
playing, tactics, endgames), each of five kinds of activity (show, try, puzzle, game,
check), mini-games placed as steps of the path, and Puzzles either inside it or beside
it. The user rejected it (2026-12-05): one path everyone must take is wrong for an app
that is for anyone; it threw away a tutorial that works; drills of stars and rocks suit
a four-year-old but not everyone; the mini-games were forced into a progression they
don't have (hare and hounds is harder than the rest); and the prototype's takes, one
door or two, made it confusing. The prototype is in git history at 831a176f.

## Decisions (2026-12-05)

1. **Three things, not one path.**
   - **Learn**: How to play, with any simple first exercises for beginners.
   - **Puzzles**: the more advanced practice. Today's daily puzzles are at its centre,
     and the library lets a player play more.
   - **Mini-games**: a block of their own, perhaps a door of its own if there are enough
     of them. They are not steps of a progression. Learn and Puzzles may link to one at a
     natural point.
2. **For anyone.** The app is for adults and children alike, not built around ages 4 to
   6. Exercises for the youngest beginners are optional, found or pointed to, never on a
   path everyone must take.
3. **How to play stays as Learn's base.** It teaches the rules well and quickly to adults
   and to most children. It changes only where the concept gives a reason.
4. **Mini-games are found, or pointed to.** A player finds them alone, or a trainer or
   parent points to the one a child needs, so each needs a way to be opened directly.
   Offering one from the weak spots in a player's games is a later idea, not now.
5. **Mini-games use the board they need**, whatever draughts is chosen: hare and hounds
   on 8×8 in International too.
6. **No voice for now.** A child who can't read plays with an adult beside them.
7. **Hare and hounds is not a first game.** Even a child who already plays well still
   learns from it.
8. **Puzzles to be rethought** from what lidraughts, lichess, chess.com and the other
   apps do. Today stays at the centre, and playing more should be possible.
9. **The curriculum's baseline** comes from the material found. The Ukrainian
   programmes (the 2015 programme, the 2018 manual, the 2023 and 2025 articles) are to be
   weighed as a baseline beside the KNDB line.
10. **The icons**: [icons/](icons/), six drawn for the brief (the user's download,
    renamed from Estonian to English: liikumine, löömine, mängud, tamm, kavalus,
    lõppmäng). They are used for the matching sections, tuned where they need it.
11. **Order of work.** First the concept, signed off by the user; then a UI prototype;
    then agents build it. Each round runs in a session or agent of its own.

## The concept

[concept.md](concept.md), read as [concept.html](concept.html) with its board diagrams
(`python -I build.py concept.md concept.html` after an edit; a board is a
`<!-- board ... -->` comment in the Markdown). It answers the questions below and asks
the user five of its own.

## Open for the concept

- Where Learn sits on home: before New game or after it.
- Mini-games: a door of their own on home, or one inside another.
- What the puzzles' themed course becomes once Learn is How to play: the Learn theme's
  puzzles, the levels, and Today's opening after the basics.
- The first mini-games to build, their rules, and the computer's play in each.

## Subtasks

To split into files once the concept is signed off: the concept (02), the UI prototype
(03), then the engine, the content, the screens and the docs.

## Acceptance criteria

- [x] The brief checked against its sources, and the 10×10 material found
      ([research.md](research.md))
- [x] The user's decisions on the first round recorded (above)
- [ ] The concept: Learn, Puzzles, and Mini-games, their places on home, the first
      mini-games, with no UI, signed off by the user
- [ ] A UI prototype of the concept, signed off by the user
- [ ] The decisions recorded in `docs/decisions/` and the build split into subtasks
