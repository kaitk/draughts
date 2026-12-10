# 113: The names

Status: done (2026-12-05): the English chosen with the user, the Estonian the user's from
another model's proposals ([below](#the-estonian)).

The chosen names come first, then how they were weighed and the candidates (Part 1), then
the Estonian hand-off (Part 2): what each name means, the terms in `strings/et.txt` it
should agree with, and the references to check it against, each with a URL opened on
2026-12-05. The decision is the epic's 19th ([README.md](README.md)).

## The chosen names

| Name | What it is | Width at 26 px |
| --- | --- | --- |
| Learn | Home's door: How to play, Rules in action, First steps | 61 |
| Rules in action | The rules again as 12 puzzles, no moves lit | 158 |
| First steps | Three slow sets for the youngest | 110 |
| Walk | A man collects the stars | 57 |
| King walk | A king collects the stars, far along its diagonals | 108 |
| Take them all | A piece takes every piece of the other side | 146 |
| Mini-games | Home's door to the short games | 128 |
| Race to king | The first king wins | 133 |
| King's chase | One king against four men | 132 |
| Give-away | The side with no move wins | 115 |
| Fewer men | The real game with fewer rows of men | 118 |
| Hare and hounds | Four hounds against a hare, no captures | 185 |
| Mini draughts | The game on 6×6 | 153 |
| Catch the king | Kings against a lone king | 159 |
| Two ahead | Two men up: take them all, or make a king | 117 |
| Practice | A theme's puzzles at the player's rating | 86 |
| Endgame | The next puzzles theme | 100 |

Where the user chose against Part 1's recommendation: Rules in action and Walk kept; Race
to king for First to the crown (not First king wins); Fewer men kept, because it says
most clearly what it is; Hare and hounds kept for the name and its hare icon, with a
hounds icon of its own (a howling hound's head) a later idea. The rest follow Part 1:
Two ahead replaces Winning a won position.


## The Estonian

The user's choice (2026-12-05), from Gemini's proposals on
[names-et-prompt.md](names-et-prompt.md):

| English | Estonian |
| --- | --- |
| Learn | Õpi |
| Rules in action | Reeglid mängus |
| First steps | Alustuseks |
| Walk | Tähejaht |
| King walk | Tammi tee |
| Take them all | Võta kõik |
| Mini-games | Minimängud |
| Race to king | Kes saab tammiks? |
| King's chase | Põgene tammi eest |
| Give-away | Äraandmine |
| Fewer men | Vähem ridu |
| Hare and hounds | Jänes ja hundid |
| Mini draughts | Minikabe |
| Catch the king | Tammijaht |
| Two ahead | Kahega ees |
| Practice | Harjuta |
| Endgame | Lõppmäng |

*Õpi* moves from the theme (now *Reeglid mängus*) to home's door. Fewer men's "Rows of
men" has no Estonian chosen yet: the build proposes one beside *Vähem ridu* for the user.

Give-away is *Äraandmine* (the user, 2026-12-05, from Estonian web usage), replacing
*Söötmine*, with the user's review of the branch's other Estonian texts.

## How the names were weighed

- **Room**: the narrowest place a name stands is a row in Learn or Mini-games on a phone
  in portrait, 480 wide: the name at 26 px beside a 64 px disc, about 330 px of room in
  the prototype. Every candidate below fits (Libertinus Sans' advances, no kerning; the
  longest, "Winning a won position", 257 px). Check the chosen ones in the real layout,
  as `agents/writing.md` says.
- **Plain**: a child who has just learnt the moves reads it at once, and a grown-up who
  plays doesn't find it childish. Words the app already uses (king, take, men, puzzles,
  How to play's step names) win over new ones.
- **The app's voice**: short and concrete, a verb where it is something to do (*Jump to
  take*, *Take the most*, *Become a king*), a noun where it is a thing (*Puzzles*,
  *Today*).
- **The sources**: the KNDB course's English (Van der Wal, level 1, its *games of the
  week*), Goedemoed's English, lidraughts' variant names, the Russian and Ukrainian
  traditional games, and lichess's and chess.com's equivalents. The URLs are in
  [the references](#references).
- **Estonian**: the king is *tamm*, which is also an oak, so a name that rests on a crown
  translates badly (`agents/writing.md`). That counts against "crown" names.

Source names used below, as each source writes them:

| Idea | KNDB, English (Dutch) | Other draughts | Russian, Ukrainian | Chess |
| --- | --- | --- | --- | --- |
| The rules | Lesson 1 "Draughts" (*het damspel*) | Goedemoed pre-course "the rules" | правила | lichess "Learn chess", chess.com "Lessons" |
| Give-away | "give-away draughts" (*weggeefdammen*) | lidraughts "Antidraughts" | поддавки, обратные шашки; піддавки | lichess "Antichess", chess.com "Giveaway" |
| First king wins | "first to king wins!" | lidraughts "Breakthrough" | "who's first" (programmes, research.md) | "pawn wars" |
| King's chase | "a king's chase" | | | |
| Mini draughts | "mini draughts" | | | |
| Catch the king | "catch the king!" | Goedemoed "catching the king" (Estonian *Kabe püüdmine*) | треугольник Петрова (three against one) | |
| Winning a won position | "winning a winning position" | | | |
| Hare and hounds | | Wikipedia "fox and hounds", also "wolf and sheep", "hounds and hare"; Dutch *schaap en wolf* | волк и овцы (ru Wikipedia: «Овца и волки»); вовк і вівці | |
| Stars to collect | | | | lichess Learn "Grab all the stars!" |
| More at your level | | lidraughts "Practice" | | lichess themes (a feed per theme), lichess "Practice" (set lessons) |

The Dutch names of the other games of the week weren't found online (only the English
course is published); *weggeefdammen* was not found either, beyond the brief.

## Part 1: the candidates weighed

The proposal the user chose from (2026-12-05). Each: the working name, what it is in the app, the candidates with their width at 26 px,
and the recommendation with its reason.

### Places

**Learn** (home's door, the page holding How to play, Rules in action and First steps).

- Learn (61 px), Lessons (83), How to play (kept as the page's title; then the tutorial
  needs another name).
- **Recommend: Learn.** lichess and chess.com use it for the same door, it is one short
  verb, and "Lessons" promises a course the page doesn't hold. The puzzles' theme now
  called Learn becomes Rules in action, so the word is free.

**Rules in action** (the puzzles' Learn theme moved to Learn: 12 puzzles per draughts, the
rules again without the moves lit).

- Rules in action (158), Try the rules (136), Rule puzzles (132).
- **Recommend: Try the rules.** It says what the player does, as How to play's steps do
  (*Jump to take*), and reads at once to a child; "Rules in action" is a grown-up's
  phrase, and "Rule puzzles" sounds like a theme of Puzzles, which it left. How to play's
  end card would then offer "Try the rules · On your own, without the lit moves".

**First steps** (the heading over three slow sets for the youngest).

- First steps (110), Starting out (129).
- **Recommend: First steps.** Its sets are walks, so the name fits literally, and nobody
  has a better one in the sources (Goedemoed calls his children's course the
  "pre-course", which is no name for a row). Its one cost: "steps" is also How to play's
  word ("3 / 10 steps"); the sets count levels, so the two don't meet on one row.

**Mini-games** (home's door and its list of short games with one changed rule).

- Mini-games (128), Fun games (116), Variants (chess.com's and lichess's word).
- **Recommend: Mini-games.** Plain for both ages and true to their size. "Variants"
  clashes with the draughts chosen (International, Brazilian, Russian), and "Games"
  with the games played in Results.

**Practice** (on a theme's page, under its course levels: that theme's library puzzles at
the player's rating, one after another, rated).

- Practice (86), At your level (136), Play on (already `offer.play_on`).
- **Recommend: Practice.** lidraughts uses it, the row's line already says "at your
  level", and it is the one rated way on after Today. Not "Practise" (lichess's British
  verb): the app's English is American, and here it is a noun.

### First steps' sets

**Walk** (a man collects the stars on the board, forward only, round rocks).

- Walk (57), Star walk (101), Collect the stars (175).
- **Recommend: Star walk.** A bare "Walk" reads as an order, and the stars are what a
  child sees and wants; lichess's first stage is "Grab all the stars!". It pairs with
  King walk, the icons telling the man from the king.

**King walk** (a king collects stars, far along its diagonals, round rocks).

- King walk (108), King's walk (123), King hunt (taken by Catch the king's candidates).
- **Recommend: King walk.** Short, and the same shape as Star walk; "King's walk" adds
  nothing.

**Take them all** (a man or a king takes every piece of the other side, which doesn't
move).

- Take them all (146), Jump them all (151).
- **Recommend: Take them all.** It is How to play's verb (*Jump to take*, *Take the
  most*) and the level's goal in three words.

### The first set of mini-games

**First to the crown** (each side's back-row men race; the first king wins).

- First to the crown (191), First king wins (158), Race to king (133).
- **Recommend: First king wins.** It is the KNDB name ("first to king wins!") cut to the
  rule a child needs, and it doesn't rest on a crown: kings can be shown as a stack
  (settings' Kings), and Estonian *tamm* makes crown names awkward. "Breakthrough"
  (lidraughts) is also a modern board game and Goedemoed's lesson on a different idea,
  which the concept set aside.

**King's chase** (one king against four men; men home score for the men, men taken for
the king).

- King's chase (132), King and four men (201).
- **Recommend: King's chase.** It is the KNDB name ("a king's chase"), short, and says
  who hunts; the line under it ("One king against four men") gives the numbers.

**Give-away** (the usual game, captures compulsory; the side with no move wins).

- Give-away (115), Lose to win (123), Antidraughts (142).
- **Recommend: Give-away.** The KNDB name and the Dutch *weggeefdammen* say the same,
  chess.com's chess twin is "Giveaway", and a child knows the words. Keep the hyphen
  as KNDB writes it: it reads "give away" at a glance. "Antidraughts" (lidraughts,
  after lichess's Antichess) is jargon.

**Fewer men** (the real game with each side's men on fewer rows, chosen before it).

- Fewer men (118), Short game (123), Small game (124).
- **Recommend: Short game.** It says what it is for, a quick first game, which is how
  How to play's end card already sells it ("A short first game"); "men" alone reads as
  people to a child, and the rows are chosen on the next screen anyway ("Rows of men").
  Not "Quick game": that suggests a clock.

### The next set

**Hare and hounds** (four hounds stepping forward against one hare stepping either way, no
captures, 8×8).

- Hare and hounds (185), Fox and hounds (171), Wolf and sheep (167).
- **Recommend: Fox and hounds.** It is the English name for this game on the draughts
  board (Wikipedia's "Fox games", which also lists "wolf and sheep" and "hounds and
  hare"); "Hare and hounds" is better known as a paper chase. "Wolf and sheep" is the
  Russian and Ukrainian name (*волк и овцы*, *вовк і вівці*), and the Estonian may
  follow it; the English needn't. The icon (`03-games`) is drawn as a hare: a fox's
  ears and tail if chosen, or keep "Hare and hounds" to keep it.

**Mini draughts** (six men each on 6×6, the whole game small).

- Mini draughts (153), Little draughts (159), 6×6 (as a tag, not a name).
- **Recommend: Mini draughts.** The KNDB name; inside Mini-games the "mini" repeats,
  but it says the board is small, which is the point.

**Catch the king** (four kings against one on 10×10, three against one on 8×8; the lone
king's side holds for a draw).

- Catch the king (159), King hunt (108).
- **Recommend: Catch the king.** The KNDB name and Goedemoed's chapter ("catching the
  king"), and it names the goal for the side most will play; "King hunt" is shorter but
  could be the king hunting, as in King's chase.

**Winning a won position** (two men up: the strong side wins by taking everything, the
other by making a king; composed positions).

- Winning a won position (257), Two ahead (117), Finish the win (153).
- **Recommend: Two ahead.** It says the start in words a child knows and fits any row;
  "won position" is coaching language. Its line carries the goals ("Two men up: take
  them all, or make a king").

### The puzzles' themes

Captures, Crowning, Shots, King shots and Safe move stay: they are in `strings/` in every
language, players know them, and no source gave a reason to change one. "Shots" is
draughts jargon but the established English word (KNDB "Taking shots", Goedemoed's
shots), and the theme's puzzles teach it. **Endgame**, the next theme, is new and takes
the plain word (Goedemoed's "endgame", Estonian *lõppmäng* in his course).

## Part 2: the Estonian hand-off

For the model that proposes the Estonian; the prompt built from it is [names-et-prompt.md](names-et-prompt.md). Give it this part with `strings/et.txt`,
`docs/product.md`, and `agents/writing.md`'s "Reviewing a translation" (its notes on
*tamm*, *nupp*, *võtma* and the second-grader's Estonian), and the names above.
Proposals go to a file, not into `strings/et.txt`.

### What to tell it first

- The app is Kabe in Estonian, for anyone from a child to a grown-up who plays. Its
  Estonian is plain spoken prose a second-grader reads at once, not rulebook language.
- The app's terms (`strings/et.txt`) win over the federation's where they differ: a
  piece is *nupp*, a king *tamm* (the rules and Goedemoed's translation say *kivi* for a
  man and *kabe* for a king; *kabe* in the app is the game), a capture *võtma* /
  *võtmine*, a shot *löök*. Never a bare "Tamm!" nor a crown beside a king: *tamm* is
  also an oak.
- The room: a row's name at 26 px in about 330 px, Libertinus Sans. The longest Estonian
  label now, "Võta nii palju, kui saad", is 258 px; aim at about that or less, and say
  each proposal's length.
- Terms already in use: *Kuidas mängida* (How to play), *Ülesanded* (Puzzles), *Tänased
  ülesanded* (Today's puzzles), *Õpi* (the theme Learn, which becomes Rules in action),
  *Võtmine*, *Tammiks*, *Löögid*, *Tammi löögid*, *Ohutu käik* (the themes), *Uus mäng*,
  *Sõber*, *Arvutiga*, *Kerge*, *Keskmine*, *Raske*, *Valged*, *Mustad*, *Saa tammiks*,
  *Hüppa ja võta*, *Võta nii palju, kui saad*, *Tamm lendab*, *Soojendus*, *Veidi raskem*,
  *Lahendatud*, *samm* / *sammu* (How to play's steps).

### The names

The English the user chose (2026-12-05), each with what it means, the terms it should
agree with, and the names in other languages to weigh. One is the user's own Estonian
already: Fewer men is *Vähem ridu*.

1. **Learn**: home's door to How to play and two small sets of exercises; always there,
   lit while the player is still learning. Agree with *Õpi* (now the theme) and *Kuidas
   mängida*, which stays the tutorial's name inside it. A noun or an imperative, as
   *Ülesanded* and *Uus mäng* are nouns.
2. **Rules in action**: twelve small puzzles that use the rules How to play just taught,
   with no moves lit, so the player finds them alone. Agree with *Kuidas mängida* and
   *Õpi*, which it replaces; How to play's steps (*Hüppa ja võta*, *Pead võtma*) show
   the voice.
3. **First steps**: the heading over three slow, optional sets for the youngest. Avoid a
   clash with *samm* / *sammu*: on Learn's page "3 / 10 sammu" is How to play's note.
4. **Walk**: one man walks forward across the board collecting stars, round rocks it
   can't stand on. Agree with *nupp* and How to play's *Nupp astub diagonaalil ühe ruudu
   võrra edasi*.
5. **King walk**: the same with a king, which goes as far as it likes along a diagonal
   and stops on each star. Agree with *tamm*, *Tamm lendab*, *Tamm saab käia
   diagonaalidel ükskõik kui kaugele*.
6. **Take them all**: one piece takes every piece of the other side, which stand still;
   jumps forward, then backward, then a choice of routes. Agree with *võtma* (*Hüppa ja
   võta*, *Võta nii palju, kui saad*), not *lööma*.
7. **Mini-games**: home's door to short games with one changed rule, each against a
   friend or the computer. Agree with *mäng* (*Uus mäng*); the Russian is *мини-игры*;
   ask whether *minimängud* reads naturally on a door of its own.
8. **Race to king**: both sides' men start on their back rows; whoever makes a king
   first wins. Agree with *Saa tammiks* and *tamm*; mind the oak: no crown. KNDB "first
   to king wins"; Russian games for children name it "who's first" (*кто первый*,
   wording not verified); lidraughts calls it "Breakthrough".
9. **King's chase**: one king against four men; a man that reaches the far row is home
   and scores, the king scores each man it takes. Agree with *tamm* and *nupp*. KNDB "a
   king's chase"; no Russian or Estonian name found.
10. **Give-away**: the usual game, captures still compulsory, but the side left with no
    move wins, so you try to lose your pieces. Agree with *võtma*, *Pead võtma*. Russian
    *поддавки* (also *обратные шашки*), Ukrainian *піддавки*, Dutch *weggeefdammen*;
    Estonian club usage may have a name of its own or borrow *poddavki*: ask the model
    what Estonian players say, and prefer it if it is real and plain.
11. **Fewer men**: the real game with each side's men on fewer rows (one or two on 8×8,
    one to three on 10×10), a short first game. **The user's Estonian: *Vähem ridu*.**
    Its choice of rows ("Rows of men") should agree with it.
12. **Hare and hounds**: four hounds on one edge step forward one square, one a turn; the
    hare steps one square any diagonal way; nobody takes; the hare wins on the hounds'
    row, the hounds by leaving it no move. Its icon is a hare. Russian *волк и овцы* (or
    *овца и волки*), Ukrainian *вовк і вівці*, Dutch *schaap en wolf*, English also "fox
    and hounds". A hare and hounds in Estonian keeps the icon's animal; say whether
    another name is what Estonian children know.
13. **Mini draughts**: the whole game on a 6×6 board, six men each. Agree with *Kabe* (the
    game, `setup.draughts`) and *Vene*, *Rahvusvaheline* (the draughts' names); the
    federation's 64- and 100-square names (*64-ruuduline kabe*) suggest the form.
14. **Catch the king**: several kings (four on 10×10, three on 8×8) against one; they
    must take it within the count, the lone king's side tries to hold out. Agree with
    *tamm* and `draw.lone` (*Üksik tamm pidas vastu*). Goedemoed's Estonian chapter 22 is
    *Kabe püüdmine*, with *kabe* for the king: in the app it would be *tamm*. Russian:
    *треугольник Петрова* (Petrov's triangle) for the method.
15. **Two ahead**: two men up; the stronger side wins by taking everything, the other by
    making a king. Agree with *nupp*, *Saa tammiks*. KNDB "winning a winning position".
16. **Practice**: on a theme's page, that theme's puzzles at the player's level, one after
    another, rated. Agree with *Ülesanded*, *Reiting*, *Soojendus*; the theme's name
    stands beside it.
17. **Endgame**: the next theme, puzzles of king against men, opposition and the long
    diagonal. Goedemoed's Estonian *Lõppmäng*; agree with the other themes' nouns
    (*Võtmine*, *Löögid*).

### References

Each opened on 2026-12-05 (HTTP 200 and the expected page) unless marked.

The app:

- `strings/et.txt`, `strings/en.txt`, and `agents/writing.md` ("Reviewing a
  translation"), in the repository.

Estonian:

- Goedemoed's course in Estonian, *Rahvusvahelise kabe õpik algajatele ja
  edasijõudnutele* (Kerdi Pesur's translation; its title page says *Rahvusvahelise kabe
  kursus*): the page <https://kabeuudised.wordpress.com/raamatukogu/kabekursus-1/>, the
  PDF <https://kabeuudised.wordpress.com/wp-content/uploads/2015/08/kabekursus1.pdf>
  (61 MB). Its terms: *kivi* (man), *kabe* (king), *kabesse* (to the king row), *löök*,
  *kombinatsioon*, *läbimurre*, *lõppmäng*, *Kabe püüdmine* (ch. 22), *Kabe kivide
  vastu* (ch. 34), *Peatee* (ch. 35). Course II's page:
  <https://kabeuudised.wordpress.com/raamatukogu/kabekursus-2/>.
- kabeuudised' rules: the short rules of Russian draughts, *Kabemängu lühireeglid*,
  <https://kabeuudised.wordpress.com/kabereeglid/kabemangu-luhireeglid-vene-kabe-jaoks/>
  (*kivi*, *kabe*, *kabend*, *lööma*, *sundlöömine*); the rules page with its links,
  <https://kabeuudised.wordpress.com/kabereeglid/>; the 64-square archive (category
  "64"), <https://kabeuudised.wordpress.com/category/64/>; Russian draughts' endgames,
  <https://kabeuudised.wordpress.com/vene-kabe/vene-kabe-loppmangud/> (*kabesse
  viimine*, *peatee ületamine*).
- Eesti Kabeliit, the code: <https://www.kabeliit.ee/info/?p=kabekoodeks>; the 64-square
  rules, <https://www.kabeliit.ee/uploads/info/EKL64_2016.pdf> (*kabend*, *kivi*, *kabe*,
  *löömine*, *kabestub*, three kings against one in 15 moves); the 100-square rules,
  <https://www.kabeliit.ee/uploads/info/EKL100_Osa1_2021.pdf>; materials,
  <https://www.kabeliit.ee/docs/>.
- Estonian Wikipedia: *Kabe*, <https://et.wikipedia.org/wiki/Kabe> (*kabend*, *kivi*,
  *kabe*, "rahvapäraselt *tamm*"); *Rahvusvaheline kabe*,
  <https://et.wikipedia.org/wiki/Rahvusvaheline_kabe>; the list of terms, *Kabe
  mõisteid*, <https://et.wikipedia.org/wiki/Kabe_m%C3%B5isteid> (*Peatee*, *Petrovi
  kolmnurk*, *Löömine*, the named shots as *... löök*).

Russian and Ukrainian:

- Поддавки: <https://ru.wikipedia.org/wiki/%D0%9F%D0%BE%D0%B4%D0%B4%D0%B0%D0%B2%D0%BA%D0%B8>
- Волк и овцы (the article is titled «Овца и волки»):
  <https://ru.wikipedia.org/wiki/%D0%92%D0%BE%D0%BB%D0%BA_%D0%B8_%D0%BE%D0%B2%D1%86%D1%8B>
- Уголки: <https://ru.wikipedia.org/wiki/%D0%A3%D0%B3%D0%BE%D0%BB%D0%BA%D0%B8_(%D0%B8%D0%B3%D1%80%D0%B0)>
- Русские шашки: <https://ru.wikipedia.org/wiki/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B5_%D1%88%D0%B0%D1%88%D0%BA%D0%B8>
- Ukrainian Шашки: <https://uk.wikipedia.org/wiki/%D0%A8%D0%B0%D1%88%D0%BA%D0%B8>, and
  Куточки: <https://uk.wikipedia.org/wiki/%D0%9A%D1%83%D1%82%D0%BE%D1%87%D0%BA%D0%B8_(%D0%BD%D0%B0%D1%81%D1%82%D1%96%D0%BB%D1%8C%D0%BD%D0%B0_%D0%B3%D1%80%D0%B0)>

The English sources:

- KNDB level 1 in English (Van der Wal), its games of the week:
  <https://www.fmjd.org/promo/magic/downloads/en/vdwalcourse.pdf>; the series,
  <https://fmjd.org/promo/magic>.
- Goedemoed's courses, every language: <https://fmjd.org/promo/cid.php>.
- lidraughts' variants: <https://lidraughts.org/variant/antidraughts>,
  <https://lidraughts.org/variant/breakthrough>.
- lichess's Learn names (stages, "Grab all the stars!", "Practise"), from lila's
  strings: <https://raw.githubusercontent.com/lichess-org/lila/master/translation/source/learn.xml>.
- chess.com's Giveaway: <https://www.chess.com/variants/giveaway>.
- Fox and hounds: <https://en.wikipedia.org/wiki/Fox_games> (research.md's
  `Fox_and_geese` now redirects here).

Did not open, or not there:

- **kabeuudised.ee** and **kabeuudised.com** don't resolve: the site is
  kabeuudised.wordpress.com.
- **Eesti Kabeliit's youth material**: not found. Its materials page
  (<https://www.kabeliit.ee/docs/>) holds newsletters, results, history and two
  literature items; no rules or exercises for children. Its youth events (mikro-,
  mini-, pisikadetid) play under the same code.
- **Estonian Wikipedia** has no page *Vene kabe*, *Kabend* or *Petrovi kolmnurk* (red
  links from *Kabe* and *Kabe mõisteid*).
- **Ukrainian Wikipedia** has no page for піддавки, and "Вовк і вівці" redirects to a
  2016 film (*Вовк та вівці*), not the game.
- **Dutch Wikipedia** has no *Weggeefdammen*; *Damspel* redirects to *Dammen*
  (<https://nl.wikipedia.org/wiki/Dammen>). No Dutch text of the games of the week was
  found.
- **lichess.org** refuses automated fetches (`/variant/antichess` gave 403); its names
  are from lila's strings above.
