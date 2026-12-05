# 02: The prototype

Status: todo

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

## Acceptance criteria

- [ ] The pages, checked at the three sizes with no errors
- [ ] `prototypes/README.md`'s table updated
- [ ] The user's choices on the takes recorded in [README.md](README.md), the takes folded
      away
