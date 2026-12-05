# 113: The prompt for a review of the tutorial's English

For another model (Gemini), pasted as it stands below the line. Its answer comes back
to the user, who has the final say. The chosen English goes into `strings/en.txt`; the
Estonian is reviewed after it, from the new English (2026-12-05).

---

You are editing the teaching texts of Draughts, a draughts (checkers) app. I am the
developer and will make the final choice. I want the English rewritten so that it is
plain, short and exact, and reads as if a careful British editor wrote it, not a chatbot.
An Estonian translation follows from your English, so prefer wording that translates
cleanly: no idioms, puns or wordplay.

## The app and its readers

The app plays international draughts (10×10), Brazilian and Russian draughts (both
8×8). Its readers range from a child who has just learnt to read to an adult club
player. The player always has the white (light) pieces, and the other side's are dark.

The texts below come from two places:

- **How to play**: a tutorial of 10 or 11 steps on a real board. Each step has a
  **title** (the rule's name), a **line** shown while the player does it (the
  instruction), and a **done line** shown once they have played it. The board helps:
  the squares a tapped piece can move to are lit, and a piece that must take pulses red.
- **First steps**: three optional slow sets for the youngest. One piece collects stars
  or takes still pieces. Each set has a **name**, an **idea** (its subtitle in a list),
  a **goal** (shown over the board), a **line** (the instruction) and a **done line**.

## What is wrong now

- Some lines ask for two things at once in one long sentence ("Tap your piece, then a
  lit square. A piece steps one square forward…"): an instruction and a rule mixed.
- They sound like an AI or a children's presenter: over-familiar catchphrases, cheering
  ("You took it!", "Three in one move!"), little jokes ("It wears a crown."), the
  colon-reveal pattern ("That is the game: you move, then they move.").
- "You" is everywhere, often where the rule can simply be stated ("Kings go far.").

## The style I want

- State the rule, impersonally where that reads naturally: "A king moves any distance
  along a diagonal." Keep "you" only where the player must act and nothing else reads
  as well.
- One idea per sentence. The line says what to do now, or the rule, but not three
  things. If the board already shows something (the lit squares, the red pulse), the
  text need not repeat it, but may name it once.
- The done lines confirm what just happened, quietly and factually ("Captured.",
  "Three pieces in one move."). No exclamation marks unless one really earns it (the
  first win, perhaps). No praise and no jokes.
- British spelling and usage. Plain words a seven-year-old can read: no "diagonal" if a
  plainer word does the job, though the game does need it somewhere.
- Use the app's terms: **piece** (a man or a king), **king**, **take** (capture),
  **the far side** (the row where a piece becomes a king). "Man" is used in First steps
  only; say whether it should be "piece" there too.
- Length: a title fits about 24 characters (the longest now, "Kings take from afar", is
  fine). A line fits about 90 characters over two or three lines. A done line, about 40.
  A First steps idea, about 30.

## The texts

Each is `key = text`; `{}` is filled in by the app. Keep the keys.

### How to play: around the tutorial

```
how.ask = Do you know how to play?          (a new player's first question)
how.show = Show me                          (its first answer)
how.known = I know how                      (its second answer)
how.steps = {} short steps                  (under "Show me": "10 short steps")
how.done = You know the moves!              (the end card's title)
how.move_reply = Now the other side moves.  (step 1, while the other side replies)
how.move_again = Your turn again. Move a piece forward.   (step 1, after that reply)
how.rules_note = Try them on your own       (the end card, under a link to Rules in action, 12 puzzles)
how.fewer_note = A short first game         (the end card, under a link to Fewer men, a game with fewer pieces)
```

### How to play: the steps, in order

Title, line, done line. Steps 5 and 11 depend on the draughts: Russian has "Choose any"
in place of "Take the most", and alone has "Crowned on the way".

```
how.move = Move
how.move_line = Tap your piece, then a lit square. A piece steps one square forward on the diagonal.
how.move_well = That is the game: you move, then they move.

how.jump = Jump to take
how.jump_line = A dark piece is next to yours. Jump over it onto the empty square behind it.
how.jump_well = You took it!

how.must = You must take
how.must_line = If you can take, you have to. The piece that must take pulses red.
how.must_well = Right: taking comes first.

how.chain = Keep jumping
how.chain_line = Keep taking as long as you can, backwards too. One move can take many pieces.
how.chain_well = Three in one move!

how.most = Take the most              (international and Brazilian)
how.most_line = Both of your pieces can take. Take with the one that takes more.
how.most_well = Two is more than one.

how.any = Choose any                  (Russian)
how.any_line = Both of your pieces can take. In Russian draughts you choose how many to take.
how.any_well = Either was right in Russian draughts.

how.king = Become a king
how.king_line = Reach the far side and your piece becomes a king.
how.king_well = A king! It wears a crown.

how.fly = Kings fly
how.fly_line = A king moves any number of squares on a diagonal, forward or back.
how.fly_well = Kings go far.

how.afar = Kings take from afar
how.afar_line = A king takes a piece far along its line, and lands on any free square behind it.
how.afar_well = Taken from across the board.

how.king_chain = Kings jump on too
how.king_chain_line = After a king takes, it can take again. Land where it can jump the next piece.
how.king_chain_well = Two in one move, as a king.

how.way = Crowned on the way          (Russian only)
how.way_line = Reach the far side in a capture and you are a king at once: go on jumping as a king.
how.way_well = Crowned, and on as a king.

how.win = Win
how.win_line = Take all the other side’s pieces, or leave them no move. Take the last one!
how.win_well = You won!
```

### Learn's page

```
learn.how_line = The rules, step by step              (under "How to play")
learn.rules_line = The rules again, on your own       (under "Rules in action")
learn.first_line = Slow and simple, for the youngest  (under "First steps")
```

### First steps

Name, idea, goal, line, done line. The three sets: one man walks forward collecting
stars round rocks it can't stand on; a king does the same, going any distance; one piece
takes every still dark piece, backward jumps included.

```
steps.walk = Walk
steps.walk_idea = A man collects the stars
steps.walk_goal = Collect every star
steps.walk_line = Your man steps forward on the diagonal. Rocks are in the way.
steps.walk_well = All the stars!

steps.king = King walk
steps.king_idea = A king goes far
steps.king_goal = Collect every star
steps.king_line = A king goes as far as it likes on a diagonal. Stop on each star.
steps.king_well = All the stars!

steps.take = Take them all
steps.take_idea = Jump them, one by one
steps.take_goal = Take every piece
steps.take_line = Jump over a dark piece onto the free square behind it. Backwards too.
steps.take_well = You took them all!

steps.no_star = From there a star is out of reach. Try another way.   (a wrong move; the piece slides back)
steps.no_take = From there a piece is out of reach. Try another way.  (the same, taking)
steps.play = Play {}                                                  (a button: "Play King's chase")
```

## What I want back

1. A table per section: key, the current text, your proposal, and a few words on why
   (or "keep" where it is already right). Give a second option only where you are
   genuinely torn.
2. Check each How to play line against what the step asks the player to do, and say if
   a line explains a rule the board then doesn't show, or the reverse.
3. Any term you would make consistent across the texts (piece/man, take/capture, far
   side/last row, other side/opponent), with your choice.
4. Anything that will be hard to put into Estonian, flagged.

Keep it compact: tables and short notes, no essays.
