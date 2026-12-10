# 113: The prompt for the Estonian texts

For another model (Gemini), pasted as it stands below the line; its answer comes back to
the user, who has the final say, and the chosen texts then go into `strings/et.txt`.
It covers every key this branch added to `strings/et.txt` (110), with the English from
`strings/en.txt` and the names fixed in [names.md](names.md) (2026-12-05).

---

You are reviewing the Estonian texts of Kabe, a draughts (checkers) app. I am a native
Estonian speaker and will make the final choice. The texts below were added for three new
parts of the app, and some of their Estonian is quite bad: stiff, word-for-word from
English, or grammatically wrong. I need each one checked and, where it needs it, a
better one. Please browse the references below before answering, and tell me plainly
which claims you checked in a source and which are your own feeling for the language.

## The app

The app is for anyone, from a child who has just learnt to read to a grown-up who plays
in a club. It plays three draughts: international (10×10), Brazilian and Russian
(both 8×8). Its Estonian is plain spoken prose that a second-grader reads at once, not
rulebook or federation language. The new parts:

- **Õpi** (Learn): a home door to *Kuidas mängida* (How to play, the existing step-by-step
  tutorial), *Reeglid mängus* (Rules in action: twelve rule puzzles done alone), and
  *Alustuseks* (First steps: three slow, optional sets for the youngest, each a few short
  levels on a board).
- **Ülesanded** (Puzzles): as before, plus *Harjuta* (Practice) on each theme's page.
- **Minimängud** (Mini-games): eight short games with one changed rule, each played
  against a friend on the same device or the computer (easy, medium, hard).

## The app's terms, which win over the federation's

- A piece (man) is ***nupp***; a king is ***tamm***; a capture is ***võtma* /
  *võtmine*** (not the federation's *lööma*, which reads as officialese to a child); a
  shot (combination) is ***löök***. The game itself is ***kabe***. The federation says
  *kivi* for a man and *kabe* for a king; the app does not.
- *Tamm* is also an oak: never a bare "Tamm!" as a title or exclamation.
- The far side is *vastaskülg* / *teise serva*; *diagonaal* is kept, not *viltu*.
- A side in a sentence is singular (*Valge võitis*, *Valge pidi võtma*); *Valged*,
  *Mustad* name the pieces' colors on a tile.
- English "either" is *ükskõik kumb* or *mõlemad*; a bare *kumbki* reads as "neither".
- A saying is used as people say it (*Kaks on parem kui üks!*).
- Texts already in the app that the new ones must agree with: *Uus mäng*, *Ülesanded*,
  *Kuidas mängida*, *Sõber*, *Arvutiga*, *Vastane*, *Sinu nupud* (the color choice's
  title), *Mängi* (start a game), *Kerge*, *Keskmine*, *Raske* (levels on tiles; lower
  case *kerge* inside a sentence), *Valge käik*, *Musta käik*, *Valge võitis*, *Must
  võitis*, *Viik*, *Üksik tamm pidas vastu* (a draw: the lone king held out), *Proovi
  veel*, *Edasi*, *Lahendatud*, *Reiting*, *Võta käik tagasi* (undo move); the puzzle
  themes *Võtmine*, *Tammiks*, *Löögid*, *Tammi löögid*, *Ohutu käik*, *Lõppmäng*; How to
  play's steps *Käik*, *Hüppa ja võta*, *Pead võtma*, *Hüppa edasi*, *Võta nii palju, kui
  saad*, *Saa tammiks*, *Tamm lendab*, *Tamm võtab kaugelt*, *Võida*, its lines such as
  *Hüppa sellest üle tühjale ruudule selle taga.* and *Tamm saab käia diagonaalidel
  ükskõik kui kaugele, edasi või tagasi.*, its praise *Võetud!*, *Sa võitsid!*, and its
  progress note *3 / 10 sammu*.

## The fixed names

I chose these already; keep them exactly. If one has a real problem (wrong, or it clashes
with a term above), say so in your notes, but do not replace it in your list.

| Key | English | Estonian |
| --- | --- | --- |
| learn.title | Learn | Õpi |
| learn.rules | Rules in action | Reeglid mängus |
| learn.first | First steps | Alustuseks |
| steps.walk | Walk | Tähejaht |
| steps.king | King walk | Tammi tee |
| steps.take | Take them all | Võta kõik |
| home.minigames | Mini-games | Minimängud |
| mini.race | Race to king | Kes saab tammiks? |
| mini.chase | King's chase | Põgene tammi eest |
| mini.giveaway | Give-away | Söötmine |
| mini.fewer | Fewer men | Vähem ridu |
| mini.hare | Hare and hounds | Jänes ja hundid |
| mini.small | Mini draughts | Minikabe |
| mini.catch | Catch the king | Tammijaht |
| mini.two_ahead | Two ahead | Kahega ees |
| puzzles.practice | Practice | Harjuta |
| mini.rows | Rows of men | Nuppude read |

## The format and the room

- One line a key: `key = text`. `{}` is a placeholder the app fills in order: a number,
  or a word or name where the note says so. Keep every `{}`, as many as the English has.
- There are no plural forms: a `{}` count takes the same words for every number. Where
  the count can be 1 (or 0), say whether the line still reads right, and if it can't,
  reword it so it does (for example a form that holds for any number, like *{} / 4* or
  *kodus: {}*); don't propose plural rules the app doesn't have.
- The faces (Libertinus Sans), in dp: a row title 30, a group heading 24, a choice's word
  20, a note or tile label 17. A title too long for its room shrinks to a smaller face
  rather than being cut, so a long one turns small and less readable; a few lines
  (marked "wraps") go onto more lines instead. A phone is about 360 dp wide, so a row
  has about 330 dp; for a sense of scale, "Võta nii palju, kui saad" at 26 px is about
  258 px. Give the length in characters of anything you lengthen.
- The fonts hold Latin-1 and Latin Extended-A and general punctuation (õ ä ö ü š ž, ×, …,
  – are fine).

## The texts

Each group says where it shows. A line in the list: key, the English, the current
Estonian, and a note where one helps.

### Home

- `home.minigames`: Mini-games → **Minimängud**. Home's row (30) and the list's title.
  Fixed.

### Learn's page

Three rows, each a title (30) over one line (17, one line in ~330 dp).

- `learn.title`: Learn → **Õpi**. Home's door, lit while the player is learning; the page's
  title. Fixed.
- `learn.how_line`: The rules, step by step → **Reeglid samm-sammult**. Under *Kuidas
  mängida*.
- `learn.rules`: Rules in action → **Reeglid mängus**. Fixed.
- `learn.rules_line`: The rules again, on your own → **Samad reeglid, nüüd ise**.
- `learn.first`: First steps → **Alustuseks**. A heading over the three sets. Fixed.
- `learn.first_line`: Slow and simple, for the youngest → **Aeglaselt ja lihtsalt, kõige
  väiksematele**. Beside or under the heading.

### First steps

Each set is a row on Learn (name 30, idea 17), then its levels: the name over the goal
(24, one line, the panel ~300 dp wide), and under it the line (20, wraps). When a level is
done the line's place says the praise; a wrong move that makes the goal impossible says
the "no" line while the move slides back. After the last level a tile offers the
mini-game that teaches the same. The board's obstacles in Walk are rocks: squares a man
can't stand on (the app draws them as stones).

- `steps.walk`: Walk → **Tähejaht**. Fixed.
- `steps.walk_idea`: A man collects the stars → **Nupp korjab tähed**
- `steps.walk_goal`: Collect every star → **Korja kõik tähed**
- `steps.walk_line`: Your man steps forward on the diagonal. Rocks are in the way. →
  **Sinu nupp astub diagonaalil edasi. Kivid on teel ees.** (Note *kivi* is the
  federation's word for a man; say whether that confuses.)
- `steps.walk_well`: All the stars! → **Kõik tähed!**
- `steps.king`: King walk → **Tammi tee**. Fixed.
- `steps.king_idea`: A king goes far → **Tamm käib kaugele**
- `steps.king_goal`: Collect every star → **Korja kõik tähed**
- `steps.king_line`: A king goes as far as it likes on a diagonal. Stop on each star. →
  **Tamm käib diagonaalil ükskõik kui kaugele. Peatu igal tähel.**
- `steps.king_well`: All the stars! → **Kõik tähed!**
- `steps.take`: Take them all → **Võta kõik**. Fixed.
- `steps.take_idea`: Jump them, one by one → **Hüppa üle, ükshaaval**
- `steps.take_goal`: Take every piece → **Võta kõik nupud**
- `steps.take_line`: Jump over a dark piece onto the free square behind it. Backwards
  too. → **Hüppa üle tumeda nupu tühjale ruudule selle taga. Ka tagasi.** (The player's
  pieces are light, the ones to take dark.)
- `steps.take_well`: You took them all! → **Võtsid kõik ära!**
- `steps.no_star`: From there a star is out of reach. Try another way. → **Sealt ei saa
  kõiki tähti enam kätte. Proovi teist teed.**
- `steps.no_take`: From there a piece is out of reach. Try another way. → **Sealt ei saa
  kõiki nuppe enam võtta. Proovi teist teed.**
- `steps.play`: Play {} → **Mängi: {}**. A tile (20, ~280 dp); `{}` is a mini-game's name,
  e.g. *Kes saab tammiks?* or *Põgene tammi eest*.

### How to play's end card

After the tutorial's last step, three tiles: *Reeglid mängus*, *Uus mäng*, *Vähem ridu*,
each with a short note under its name (17, ~200 dp).

- `how.rules_note`: Try them on your own → **Proovi nüüd ise**. Under *Reeglid mängus*.
- `how.fewer_note`: A short first game → **Lühike esimene mäng**. Under *Vähem ridu*.

### Puzzles: Practice and the rating

On a theme's page, beside its three levels (*Kerge*, *Raskem*, *Kõige raskem*): a panel
with a title (30), a line (20 or 17, wraps), and a play tile (20).

- `puzzles.practice`: Practice → **Harjuta**. Fixed.
- `puzzles.practice_line`: At your level, one after another. → **Sinu tasemel, üks teise
  järel.**
- `puzzles.practice_play`: Play → **Mängi**
- `puzzles.rating`: rating → **reiting**. A small word (17) after the player's rating
  number, beside a title: "1240 reiting".

### The Mini-games list

Each game a row: its name (30, ~280 dp) over its idea (17, one line, ~280 dp), and the
player's best at the right: the hardest level beaten, or a count.

- `mini.race`: Race to king → **Kes saab tammiks?** Fixed. Both sides' men start on their
  back rows; the first to make a king wins.
- `mini.race_idea`: The first king wins → **Esimene tamm võidab**
- `mini.chase`: King's chase → **Põgene tammi eest**. Fixed. One king against four men; a
  man that reaches the far row is home and scores, the king scores each man it takes.
- `mini.chase_idea`: One king against four men → **Üks tamm nelja nupu vastu**
- `mini.giveaway`: Give-away → **Söötmine**. Fixed. Captures are still compulsory, but the
  side left with no move wins.
- `mini.giveaway_idea`: Lose all your pieces to win → **Anna kõik nupud ära ja võida**
- `mini.fewer`: Fewer men → **Vähem ridu**. Fixed. The real game with fewer rows of men.
- `mini.fewer_idea`: A short game with fewer men → **Lühike mäng vähemate nuppudega**
- `mini.hare`: Hare and hounds → **Jänes ja hundid**. Fixed. Four hounds step forward;
  the hare steps any diagonal way; nobody captures. The hare wins by getting past to the
  hounds' row, the hounds by leaving it no move.
- `mini.hare_idea`: Four hounds against one hare → **Neli hunti ühe jänese vastu**
- `mini.small`: Mini draughts → **Minikabe**. Fixed. The whole game on 6×6.
- `mini.small_idea`: A whole game on a small board → **Terve mäng väikesel laual**
- `mini.catch`: Catch the king → **Tammijaht**. Fixed. Several kings must capture a lone
  king within a move limit; the lone king tries to hold out for a draw.
- `mini.catch_idea`: Kings against a lone king → **Tammid üksiku tammi vastu**
- `mini.two_ahead`: Two ahead → **Kahega ees**. Fixed. One side is two men up; it wins by
  taking everything, the other by making a king.
- `mini.two_ahead_idea`: Two men up: finish the win → **Kaks nuppu ees: vii võit lõpuni**
- `mini.not_played`: Not played yet → **Veel mängimata**. The best's place (20).
- `mini.not_won`: Not won yet → **Veel võitmata**
- `mini.of_four`: {} / 4 → **{} / 4**. King's chase's best: men (or men taken) of four.

### The pick screen

Before a game: the game's name, its goal under it (20, one line ~330 dp on a phone; it
shrinks if longer), then groups of tiles (a heading 24 over tiles whose words are 17–20):
the opponent (*Sõber*, *Kerge*, *Keskmine*, *Raske*), the side, and Fewer men's rows.

- `mini.race_goal`: Make a king before the other side does. → **Tee tamm enne vastast.**
- `mini.chase_goal`: The men try to get home, the king to take them. → **Nupud püüavad
  koju jõuda, tamm neid võtta.**
- `mini.giveaway_goal`: Give all your pieces away. You must still take! → **Anna kõik oma
  nupud ära. Võtta tuleb ikka!**
- `mini.fewer_goal`: A real game with fewer men: take them all to win. → **Päris mäng
  vähemate nuppudega: võta kõik, et võita.**
- `mini.hare_goal`: The hare tries to get through, the hounds to trap it. → **Jänes püüab
  läbi pääseda, hundid teda kinni panna.**
- `mini.small_goal`: A real game on a 6×6 board: take them all to win. → **Päris mäng 6×6
  laual: võta kõik, et võita.**
- `mini.catch_goal`: The kings try to catch the lone king, which holds out for a draw. →
  **Tammid püüavad üksikut tammi kinni, see peab viigini vastu.**
- `mini.two_ahead_goal`: The side ahead takes them all, the side behind makes a king. →
  **Ees olev pool võtab kõik, taga olev teeb tammi.**
- `mini.best`: Best {} / 4 → **Parim {} / 4**. Under King's chase's side tiles (17).
- `mini.play_as`: Play as → **Sinu pool**. The side group's heading where the sides differ
  (where they don't, the heading is the existing *Sinu nupud* over *Valged*, *Mustad*).
- `mini.the_king`: The king → **Tamm**. A side tile (17–20, ~140 dp).
- `mini.the_men`: The men → **Nupud**
- `mini.the_hounds`: The hounds → **Hundid**
- `mini.the_hare`: The hare → **Jänes**
- `mini.the_kings`: The kings → **Tammid**
- `mini.the_lone_king`: The lone king → **Üksik tamm**
- `mini.ahead`: Two ahead → **Kahega ees**. Two ahead's stronger side.
- `mini.behind`: Two behind → **Kahega taga**
- `mini.rows`: Rows of men → **Nuppude read**. Fewer men's group heading: how many rows
  each side starts with. Fixed.
- `mini.one_row`: 1 row → **1 rida**. A tile.
- `mini.rows_count`: {} rows → **{} rida**. A tile, `{}` 2 or 3.

### A mini-game's panel

Beside or under the board: whose turn it is, and when the game ends, who won (24, one
line ~300 dp), in the place where the usual game says *Valge käik* / *Valge võitis*;
King's chase's score under it (20). The goal stays on the panel too.

- `mini.score`: {} home, {} taken → **{} kodus, {} võetud**. Men home, men taken.
- `mini.men_win`: The men win → **Nupud võitsid**
- `mini.king_wins`: The king wins → **Tamm võitis**
- `mini.hounds_win`: The hounds win → **Hundid võitsid**
- `mini.hare_wins`: The hare wins → **Jänes võitis**
- `mini.kings_win`: The kings win → **Tammid võitsid**
- `mini.lone_king_wins`: The lone king wins → **Üksik tamm võitis**
- `mini.ahead_wins`: The side ahead wins → **Ees olev pool võitis**
- `mini.behind_wins`: The side behind wins → **Taga olev pool võitis**
- `mini.men_turn`: The men's turn → **Nuppude käik**
- `mini.king_turn`: The king's turn → **Tammi käik**
- `mini.hounds_turn`: The hounds' turn → **Huntide käik**
- `mini.hare_turn`: The hare's turn → **Jänese käik**
- `mini.kings_turn`: The kings' turn → **Tammide käik**
- `mini.lone_king_turn`: The lone king's turn → **Üksiku tammi käik**
- `mini.ahead_turn`: The side ahead's turn → **Ees oleva poole käik**
- `mini.behind_turn`: The side behind's turn → **Taga oleva poole käik**

### A mini-game's end card

A card over the board: the result (30), a line under it (20), and tiles (20, ~200 dp):
play again, and against the computer the other side next.

- `mini.won`: You won! → **Sa võitsid!** Against the computer.
- `mini.lost`: The computer won → **Arvuti võitis**
- `mini.men_home`: {} of 4 men home → **{} nuppu neljast kodus**. King's chase, playing the
  men; `{}` is 0 to 4.
- `mini.king_took`: You took {} of 4 → **Võtsid {} nuppu neljast**. Playing the king; 0
  to 4.
- `mini.beaten`: Beaten so far: {} → **Seni võidetud: {}**. `{}` is the hardest level
  beaten, as on a tile: *Kerge*, *Keskmine*, *Raske*.
- `mini.first_beat`: First win on {}! → **Esimene võit: {}!** `{}` a level as above.
- `mini.best_score`: Your best: {} of 4 → **Sinu parim: {} neljast**
- `mini.new_score`: New best: {} of 4! → **Uus parim: {} neljast!**
- `mini.play_again`: Play again → **Mängi uuesti**
- `mini.play_king`: Play the king → **Mängi tammina**
- `mini.play_men`: Play the men → **Mängi nuppudena**
- `mini.play_hounds`: Play the hounds → **Mängi huntidena**
- `mini.play_hare`: Play the hare → **Mängi jänesena**
- `mini.play_kings`: Play the kings → **Mängi tammidega**
- `mini.play_lone_king`: Play the lone king → **Mängi üksiku tammina**
- `mini.play_ahead`: Play two ahead → **Mängi kahega ees**
- `mini.play_behind`: Play two behind → **Mängi kahega taga**
- `mini.play_white`: Play white → **Mängi valgetega**
- `mini.play_black`: Play black → **Mängi mustadega**
- `mini.men_win_score`: The men win, {} to {} → **Nupud võitsid, {} : {}**. Between
  friends, King's chase: the winner's score first.
- `mini.king_wins_score`: The king wins, {} to {} → **Tamm võitis, {} : {}**
- `mini.draw_score`: Draw, {} to {} → **Viik, {} : {}**

## References

Check these (all opened on 2026-12-05):

- Goedemoed's course in Estonian (translated by Kerdi Pesur):
  https://kabeuudised.wordpress.com/raamatukogu/kabekursus-1/ and its PDF
  https://kabeuudised.wordpress.com/wp-content/uploads/2015/08/kabekursus1.pdf (61 MB);
  course II: https://kabeuudised.wordpress.com/raamatukogu/kabekursus-2/
- kabeuudised' rules: https://kabeuudised.wordpress.com/kabereeglid/ , the short rules of
  Russian draughts
  https://kabeuudised.wordpress.com/kabereeglid/kabemangu-luhireeglid-vene-kabe-jaoks/ ,
  the 64-square archive https://kabeuudised.wordpress.com/category/64/ , Russian
  draughts' endgames https://kabeuudised.wordpress.com/vene-kabe/vene-kabe-loppmangud/
- Eesti Kabeliit: the code https://www.kabeliit.ee/info/?p=kabekoodeks , the 64-square
  rules https://www.kabeliit.ee/uploads/info/EKL64_2016.pdf , the 100-square rules
  https://www.kabeliit.ee/uploads/info/EKL100_Osa1_2021.pdf , materials
  https://www.kabeliit.ee/docs/
- Estonian Wikipedia: https://et.wikipedia.org/wiki/Kabe ,
  https://et.wikipedia.org/wiki/Rahvusvaheline_kabe ,
  https://et.wikipedia.org/wiki/Kabe_m%C3%B5isteid
- Russian Wikipedia: Поддавки https://ru.wikipedia.org/wiki/%D0%9F%D0%BE%D0%B4%D0%B4%D0%B0%D0%B2%D0%BA%D0%B8 ,
  Волк и овцы https://ru.wikipedia.org/wiki/%D0%92%D0%BE%D0%BB%D0%BA_%D0%B8_%D0%BE%D0%B2%D1%86%D1%8B
- The Dutch federation's level 1 course in English:
  https://www.fmjd.org/promo/magic/downloads/en/vdwalcourse.pdf

For everyday wording, also check the Estonian language institute's guidance (EKI's
Sõnaveeb, https://sonaveeb.ee/ , and its language advice) and real Estonian children's
games and apps.

## What I want back

For each key above, in the order given:

- Keep it, or a better Estonian, with a one-line reason: wrong, unnatural, a clash with a
  term above, or too long for its room. Don't change a text that is fine just to vary it.
- Flag anything that won't fit its room, with its length in characters.
- Check that a count reads right for every number it can take (0 to 4 where noted).

Then check across the screens that the same thing has the same word everywhere: a side's
name on its tile, in its turn, in its win, and on the end card's "play as" tile; *võtma*
for captures; how the goals and the ideas are phrased (imperative or statement), and
make them consistent.

Return:

1. Every key as a `key = text` line, all 110 in the order above, ready to paste into the
   file, the fixed names unchanged.
2. A short list of what you changed and why, one line each.
3. Your notes on the fixed names, if any.
4. Which of your claims you checked in a source (with the URL), and which are your own
   feel for the language.
