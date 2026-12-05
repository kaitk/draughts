# 02: The prototype

Status: in-progress (2026-12-05: the pages and the takes settled; the names proposed in
[names.md](names.md), the user's choice next)

The concept as static pages in `prototypes/`, so the flow can be judged on a screen:
clear, easy and natural, a beginner and a grown-up who plays both finding their way.
Follow `prototypes/README.md`: copy the nearest page, keep to `draughts.css` and
`draughts.js`, check each page with agent-browser at 1280 × 800, 1066 × 480 and
480 × 1066, and hand off with full `file:///` URLs. Takes only where the user has a
choice to make; the first round's prototype (git, 831a176f) is not a model.

- **Home** (`home.html`): Continue, New game, Learn (lit while learning, How to play's
  progress as its note; quiet after), Puzzles, Mini-games.
- **Learn**: How to play, Rules in action, First steps (Walk, King walk, Take them all),
  each row with its icon and progress; one First steps level on the board; How to play's
  end card with its ways on.
- **Puzzles** (`puzzles.html`): Today at the head, the themes with their course levels and
  Practice. Takes for the open questions: with and without More after the day's set, with
  and without Again, and where the rating shows.
- **Mini-games**: the list (each row its icon, the side or sides, the best result); the
  choice of side and level before a game; one game on the board with its goal in the
  panel (King's chase, both sides); its end card. Fewer men's choice of rows.

## Names, last

Once the screens are settled, the names, as one of the last steps:

- **English, chosen with the user**: every place, set and game (Learn, Rules in action,
  First steps and its sets, Mini-games and each game, Practice), weighed against the
  sources' own names: the KNDB course's English and Dutch (*weggeefdammen*, *damspel*),
  Goedemoed's English, the Russian and Ukrainian traditional games (*поддавки*,
  *волк и овцы* / *вовк і вівці*, *уголки*), and chess apps' equivalents.
- **For the Estonian, the user asks another model**; this subtask hands over each English
  name with its meaning and the references to check it against: the app's own
  `strings/et.txt` (the terms already in use), the Estonian Goedemoed translation on
  kabeuudised (*Rahvusvahelise kabe õpik*, kabekursus1.pdf), kabeuudised' rules pages
  (Russian draughts' short rules, the 64-square archive), the Eesti Kabeliit's (the
  Estonian draughts federation) rules and youth material, Estonian Wikipedia's *Kabe*,
  and the Russian and Ukrainian names above, which Estonian club usage often follows.
  Each reference checked to open, with its URL.

## Acceptance criteria

- [x] The pages, checked at the three sizes with no errors
- [x] `prototypes/README.md`'s table updated
- [ ] The English names chosen with the user, and the Estonian references handed over
- [x] The user's choices on the takes recorded in [README.md](README.md), the takes folded
      away
