# 113: The prompt for a review of the tutorial's Estonian

For another model (Gemini), pasted as it stands below the line. Its answer comes back
to the user, a native speaker, who has the final say; the chosen Estonian goes into
`strings/et.txt`. Built from the reviewed English ([tutorial-en-prompt.md](tutorial-en-prompt.md),
2026-12-06).

---

You are editing the Estonian teaching texts of Kabe, a draughts (checkers) app. I am a
native Estonian speaker and the developer, and will make the final choice. The English
has just been rewritten to be plain, short and exact; the Estonian is older, translated
from a chattier English, and in places reads clumsily or like a machine translation. I
want Estonian that a careful Estonian editor of children's schoolbooks would write:
natural, short, correct, and not a word-for-word copy of the English.

## The app and its readers

The app plays international draughts (10×10), Brazilian and Russian draughts (both
8×8). Its readers range from a child who has just learnt to read (a second-grader must
read it at once) to an adult club player. The player always has the white (light)
pieces; the other side's are dark.

- **How to play** (*Kuidas mängida*): a tutorial of 10 or 11 steps on a real board.
  Each step has a **title** (the rule's name), a **line** shown while the player does it
  (the instruction), and a **done line** shown once they have played it. The board
  helps: the squares a tapped piece can move to are lit, and a piece that must take
  pulses red.
- **First steps** (*Alustuseks*): three optional slow sets for the youngest. One piece
  collects stars round rocks, or takes still dark pieces. Each set has a **name**, an
  **idea** (its subtitle in a list), a **goal** (shown over the board), a **line** (the
  instruction) and a **done line**.

## The style I want

The same as the new English:

- State the rule plainly. Estonian's impersonal forms (*tuleb võtta*, *nupp liigub*,
  *võetakse*) are welcome where they read naturally; keep *sina* (*sa*, *sinu*,
  imperatives) only where the player must act or is spoken to directly ("Kas sa oskad
  mängida?", "Sinu kord.", "Sa võitsid!").
- One idea per sentence; no line that piles an instruction and a rule together.
- Done lines confirm quietly and factually. No praise, cheering or jokes, and no
  exclamation marks except "Sa võitsid!". No colon-reveal sentences ("Õige: …").
- Not a calque of the English: if Estonian says it better another way, say it that way.
- Plain words a second-grader reads at once.

## The app's terms, which must be kept

- A piece (man) is ***nupp***; a king is ***tamm***; to become one is ***tammiks
  saama***; a capture is ***võtma* / *võtmine*** (not *lööma*). ***Löök*** means a shot
  (a combination) elsewhere in the app, so it must not mean an ordinary capture here
  (the current `how.king_chain_well` uses *löögiga*: wrong). The game is ***kabe***.
- *Tamm* is also an oak: never a bare "Tamm!" as a title.
- Kept as they are, unless one is clearly wrong: *Kuidas mängida*, *Õpi*, *Reeglid
  mängus*, *Alustuseks*, *Tähejaht*, *Tammi tee*, *Võta kõik*, *Vähem ridu*, *Põgene
  tammi eest*; the step titles *Saa tammiks*, *Hüppa ja võta*, *Pead võtma*, *Võta nii
  palju, kui saad*, *Tamm lendab* may change if the new English asks for it.
- Directions: *diagonaal* is used now; say if a plainer phrase (*viltu*, *põiki*) reads
  better for a child, and use one consistently.
- Length: a title fits about 26 characters ("Võta nii palju, kui saad" is the longest
  that fits). A line fits about 100 characters over two or three lines. A done line,
  about 40. A First steps idea, about 30.

## The texts

Each is a key, the new English (`en`) and the current Estonian (`et`). `{}` is filled
in by the app. Keep the keys and the `{}`.

### How to play: around the tutorial

```
how.ask   (a new player's first question)
  en: Do you know how to play?
  et: Kas sa oskad mängida?

how.show   (its first answer)
  en: Show me
  et: Näita

how.known   (its second answer)
  en: I know how
  et: Ma oskan

how.steps   (under "Show me": "10 short steps")
  en: {} short steps
  et: {} lühikest sammu

how.done   (the end card's title)
  en: Ready to play
  et: Käigud on sul selged!

how.finish   (the last step's button)
  en: Done
  et: Valmis

how.step_count   (How to play's progress)
  en: {} / {} steps
  et: {} / {} sammu

how.home   (the end card's way home)
  en: Home
  et: Avaleht

how.back   (back a step)
  en: Previous
  et: Eelmine

how.move_reply   (step 1, while dark replies)
  en: Dark replies.
  et: Nüüd käib vastane.

how.move_again   (step 1, after the reply)
  en: Your turn. Move another piece forward.
  et: Jälle sinu kord. Käi nupuga edasi.

how.rules_note   (the end card, under a link to Rules in action (12 puzzles))
  en: Practise on your own
  et: Proovi nüüd ise

how.fewer_note   (the end card, under a link to Fewer men (Vähem ridu))
  en: A short first game
  et: Lühike esimene mäng
```

### How to play: the steps, in order

Title, line, done line for each step.

```
how.move
  en: Move
  et: Käik

how.move_line
  en: A piece moves one square diagonally forward. Tap a piece, then a lit square.
  et: Puuduta oma nuppu ja seejärel valgustatud ruutu. Nupp astub diagonaalil ühe ruudu võrra edasi.

how.move_well
  en: The sides take turns.
  et: Nii mäng käibki: sina käid, siis vastane.

how.jump
  en: Jump to take
  et: Hüppa ja võta

how.jump_line
  en: Jump over a dark piece onto the empty square behind it.
  et: Tume nupp on sinu oma kõrval. Hüppa sellest üle tühjale ruudule selle taga.

how.jump_well
  en: Piece taken.
  et: Võetud!

how.must
  en: Taking is compulsory
  et: Pead võtma

how.must_line
  en: If a piece can take, it must. That piece pulses red.
  et: Võtmine on kohustuslik. Nupp, mis peab võtma, vilgub punaselt.

how.must_well
  en: Taking always comes first.
  et: Õige: kõigepealt tuleb võtta.

how.chain
  en: Keep jumping
  et: Hüppa edasi

how.chain_line
  en: A piece must keep taking while it can, including backwards.
  et: Võtta tuleb nii palju, kui saab. Võtmine on lubatud ka tahapoole. Ühe käiguga saad võtta mitu nuppu.

how.chain_well
  en: Three pieces in one move.
  et: Kolm ühe käiguga!

how.most   (international and Brazilian only)
  en: Take the most
  et: Võta nii palju, kui saad

how.most_line   (international and Brazilian only)
  en: Where there is a choice, take the most pieces.
  et: Mõlemad su nupud saavad võtta. Vali see, mis võtab rohkem.

how.most_well   (international and Brazilian only)
  en: Two taken instead of one.
  et: Kaks on parem kui üks!

how.any   (Russian only)
  en: Choose any
  et: Vali kumb tahes

how.any_line   (Russian only)
  en: In Russian draughts, taking the most is not required. Choose either.
  et: Mõlemad su nupud saavad võtta. Vene kabes võid ise valida, mitu nuppu võtad.

how.any_well   (Russian only)
  en: Either was allowed.
  et: Vene kabes sobivad mõlemad.

how.king
  en: Become a king
  et: Saa tammiks

how.king_line
  en: A piece that reaches the far side becomes a king.
  et: Jõua vastasküljele ja su nupust saab tamm.

how.king_well
  en: Crowned.
  et: Nüüd on sul tamm!

how.fly
  en: How kings move
  et: Tamm lendab

how.fly_line
  en: A king moves any distance diagonally, forwards or backwards.
  et: Tamm saab käia diagonaalidel ükskõik kui kaugele, edasi või tagasi.

how.fly_well
  en: Kings go far.
  et: Tamm jõuab kaugele.

how.afar
  en: Kings take at a distance
  et: Tamm võtab kaugelt

how.afar_line
  en: A king can take from a distance and land on any empty square beyond.
  et: Tamm saab nuppu võttes maanduda ükskõik millisele vabale ruudule selle taga.

how.afar_well
  en: Taken from across the board.
  et: Võtsid üle terve laua!

how.king_chain
  en: Kings keep jumping
  et: Ka tamm saab võtta mitu

how.king_chain_line
  en: A king must keep taking too. Land on a square in line with the next piece.
  et: Kui tamm on võtnud, saab ta uuesti võtta. Maandu sinna, kust saad ka järgmise nupu kätte.

how.king_chain_well
  en: Two pieces taken by a king.
  et: Kaks ühe löögiga!

how.way   (Russian only)
  en: Crowned on the way
  et: Tammiks poolel teel

how.way_line   (Russian only)
  en: A piece that reaches the far side mid-move is crowned at once and goes on taking as a king.
  et: Vastasküljele jõudes saad kohe tammiks: jätka liikumist tammina.

how.way_well   (Russian only)
  en: Crowned mid-move.
  et: Tammiks ja edasi tammina.

how.win
  en: Win
  et: Võida

how.win_line
  en: The game is won by taking every piece or leaving none able to move. Take the last one.
  et: Võta vastaselt kõik nupud või jäta ta ilma ühegi käiguta. Võta viimane!

how.win_well
  en: You won!
  et: Sa võitsid!
```

### Learn's page

```
learn.how_line   (under "Kuidas mängida" on Learn's page)
  en: The rules, step by step
  et: Reeglid samm-sammult

learn.rules_line   (under "Reeglid mängus")
  en: Practise the rules on your own
  et: Samad reeglid, nüüd ise

learn.first_line   (under "Alustuseks")
  en: Slow and simple, for the youngest
  et: Aeglaselt ja lihtsalt, kõige väiksematele
```

### First steps

Name, idea, goal, line, done line for each set.

```
steps.walk
  en: Walk
  et: Tähejaht

steps.walk_idea
  en: A piece collects the stars
  et: Nupp korjab tähti

steps.walk_goal
  en: Collect every star
  et: Korja kõik tähed kokku

steps.walk_line
  en: Move one square diagonally forward. Go round the rocks.
  et: Sinu nupp astub diagonaalil edasi. Kivid on teel ees.

steps.walk_well
  en: All stars collected.
  et: Kõik tähed!

steps.king
  en: King walk
  et: Tammi tee

steps.king_idea
  en: A king moves far
  et: Tamm käib kaugele

steps.king_goal
  en: Collect every star
  et: Korja kõik tähed kokku

steps.king_line
  en: A king moves any distance diagonally. Stop on each star.
  et: Tamm käib diagonaalil ükskõik kui kaugele. Peatu igal tähel.

steps.king_well
  en: All stars collected.
  et: Kõik tähed!

steps.take
  en: Take them all
  et: Võta kõik

steps.take_idea
  en: Take pieces one by one
  et: Hüppa üle, ükshaaval

steps.take_goal
  en: Take every piece
  et: Võta kõik nupud

steps.take_line
  en: Jump over a dark piece onto the empty square behind it, forwards or backwards.
  et: Hüppa üle tumeda nupu tühjale ruudule selle taga. Võid hüpata ka tagasi.

steps.take_well
  en: All pieces taken.
  et: Võtsid kõik ära!

steps.no_star   (a wrong move; the piece slides back)
  en: From there a star is out of reach. Try another way.
  et: Sealt ei saa kõiki tähti enam kätte. Proovi teist teed.

steps.no_take   (the same, taking)
  en: From there a piece is out of reach. Try another way.
  et: Sealt ei saa kõiki nuppe enam võtta. Proovi teist teed.

steps.play   (a button: "Mängi: Põgene tammi eest")
  en: Play {}
  et: Mängi: {}
```

## What I want back

1. A table per section: key, the current Estonian, your proposal, and a few words on
   why (or "keep" where it is already right). Give a second option only where you are
   genuinely torn.
2. Where the English and the Estonian should differ (a title better as an imperative in
   Estonian, say), say so rather than forcing the English shape.
3. Any term you would make consistent across the texts, with your choice.

Keep it compact: tables and short notes, no essays.
