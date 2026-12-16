# Release notes

Each version's notes for the GitHub release (the desktop builds) and the stores' "What's
new": Play's in en-GB and et (500 characters each), the App Store's in en-GB alone (no
App Store localization yet, `app-store.md`). Newest first.

## 1.0.1 (Windows, macOS, and Linux, 2026-12-16)

Windows alone: 1.0.0 didn't start on a PC whose Vulkan loader (`vulkan-1.dll`) is older
than 1.4 (task 165). Linux's build carries the same code; it started there already, and
only `--renderer ngfx` on such a loader changes, exiting with why. Since v1.0.0 nothing
else reaches the desktop builds: the other commits are iOS 1.0.1's fix (an SDL patch iOS
alone applies), the Mac App Store's build, CI, and docs. The macOS disk image is built
again only so that the release has every desktop download; it plays as 1.0.0 does.

### GitHub release

```markdown
A fix for Windows: Draughts 1.0.0 wouldn't start on some PCs, stopping at once with "The procedure entry point vkCmdBindIndexBuffer2 could not be located". Nothing else changes.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**Fixed**

- **Windows:** Draughts now starts where the graphics driver's Vulkan loader is older than 1.4. There it draws through SDL_GPU, as 1.0.0 meant to, but Windows stopped it before it could choose. With a loader of 1.4 or later nothing changes.
- `--renderer ngfx`, which forces [NoGraphicsAPI](https://github.com/sebbbi/NoGraphicsAPI), now exits with a line saying why on a Vulkan loader older than 1.4, on Windows and Linux, instead of crashing.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-1.0.1-windows-x64-setup.exe` and run it (no administrator needed; it adds Draughts to the Start menu, and Settings › Apps removes it; it updates 1.0.0 in place), or download `Draughts-1.0.1-windows-x64.zip`, extract it, and run `Draughts.exe`. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed, so Windows shows "Windows protected your PC" once: choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-1.0.1-macos-arm64.dmg`, open it, and drag Draughts to Applications. It is signed and notarized. It plays the same as 1.0.0, so there is no need to update; Draughts is also on the [Mac App Store](https://apps.apple.com/app/id6833900623).

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-1.0.1-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do. Draughts draws through SDL_GPU (Vulkan) here; `Draughts/draughts --renderer ngfx` tries [NoGraphicsAPI](https://github.com/sebbbi/NoGraphicsAPI) instead, which needs `VK_EXT_descriptor_heap` (Mesa RADV 26.2 or later, or NVIDIA's driver).

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-1.0.1-windows-x64-setup.exe`: `a537cd968968b4ee7f658d7e9c6973e92028d5a9467c90cd0f4c2b58f2f172ac`
- `Draughts-1.0.1-windows-x64.zip`: `ae6d9e31a43a0351aac3e68b1f545a949f007e7a7138bff9a2cdf5e10e0c032a`
- `Draughts-1.0.1-macos-arm64.dmg`: `4c2d7ffb3f1c276ae9d4e180bfc772349b15ff013d66ee8cf4e2cac5dced431f`
- `Draughts-1.0.1-linux-x64.tar.gz`: `b31756fd909468ad3bd9b2c8f74cb16539f2d539b267f349c84a375d8b9c7d90`
```

## 1.0.1 (iPhone and iPad)

iOS 27 alone: opened in landscape the screen stayed black or showed a portrait picture at the
left, which the keyboard's opening also did (`patches/SDL/0008`). Nothing else changed.

### App Store, en-GB

```text
Fixed: on iOS 27 the game could open to a black screen, or fill only part of it, in landscape.
```

## 1.0.0 (2026-12-13)

Practice moved under a theme's levels, King shots and Safe move filled in for Russian and
Brazilian draughts (tasks 113 and 097), the draw offer's fixes (task 112), eight players
(task 116), and the fixes of 2026-12-08 to 12-10. Play users
come from 0.9.5; the desktop builds too. App Store users come from 0.9.4, as 0.9.5 was
never uploaded there, so its text takes in 0.9.5's too.

### GitHub release

```markdown
Up to eight players, Practice under a theme's levels, puzzles for every theme in Russian and Brazilian draughts, and fixes to offering a draw.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **Up to eight players** on one device, each picking from sixteen animal pictures, a page of them at a time, turned with arrows, swipes, or keys.
- **King shots and Safe move in Russian and Brazilian draughts** now have Practice and a place in today's puzzles: about 155 more king shots and 45 more safe moves in each library, where there had been none beyond the course.

**Better**

- **Practice** sits right under a theme's levels, as one more row after the hardest, with its line beside a single tile, so the player reads down the levels to the one at their level; it was a panel at the side.
- Russian draughts' library also gains the two Crowning puzzles its easiest level lacked, and Brazilian's the two Captures puzzles.
- Practice's line in Estonian reads "Veel ülesandeid sinu tasemel", more puzzles at your level.
- **Start again** clears everything a player has won or learned, as a new player has it, the mini-games' bests and First steps' levels too, and asks again whether they know how to play; a new player is always asked, even after closing the first sheet.
- **Keys and gamepads:** the first Enter or A on Give up?, No draw, or Draw? presses its lit answer; it went to the side panel's Back and left the game. On the computer's Draw? the lit answer is Play on, so a stray press doesn't agree a draw. On Learn, the mini-games, the puzzle library, and Results the first Enter opens what the screen is for, not Back, and once a puzzle, a step, or a level is done the keys go to Next.
- Undo move is lit only when there is a move to take back.
- A game ended again after an undo keeps its last ending in the history, so home's Replay note and the replay agree.
- Fixed: today's puzzles could run out for good once a young player had had every puzzle open to them; the day now tops up with ones had before.
- Fixed: in International draughts, Next in Safe move went from the hardest puzzles back to the easy ones.
- Fixed: home could offer Continue for a game nobody had set up.
- Fixed: on the 3D board, the draw tile and the zoom button were taken for one control.
- In landscape, a draw's pair of pieces stands beside the Lookout's eye, not over it.
- Fixed: the computer could offer or accept a draw while clearly ahead when its last move had been forced or the game had only just begun; it now judges those by the pieces left.
- Fixed: First steps' squares with stars and rocks were shaded red on the 3D board.
- The toolchain moves to Goose v2026.6.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-1.0.0-windows-x64-setup.exe` and run it (no administrator needed; it adds Draughts to the Start menu, and Settings › Apps removes it), or download `Draughts-1.0.0-windows-x64.zip`, extract it, and run `Draughts.exe`. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed, so Windows shows "Windows protected your PC" once: choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-1.0.0-macos-arm64.dmg`, open it, and drag Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-1.0.0-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do. Draughts draws through SDL_GPU (Vulkan) here; `Draughts/draughts --renderer ngfx` tries [NoGraphicsAPI](https://github.com/sebbbi/NoGraphicsAPI) instead, which needs `VK_EXT_descriptor_heap` (Mesa RADV 26.2 or later, or NVIDIA's driver).

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-1.0.0-windows-x64-setup.exe`: `9fcfeb0ce269514a97fd0f1b2970ae4c85ebc6407808c2fa452530b4a5b07c3d`
- `Draughts-1.0.0-windows-x64.zip`: `8e8bebd817ae5c41a4e9ecbd04acc596d01d30e9af0288ae1d8885e5e5bd805b`
- `Draughts-1.0.0-macos-arm64.dmg`: `8fa5ac5fe250ef33f7619b7e8126dc239454346c9dac493fa2c4bcd07375e6d6`
- `Draughts-1.0.0-linux-x64.tar.gz`: `ea140c08680571daf9c98ff32474556666d812967a8ca2a372b3557d2a79fd81`
```

### Play, en-GB (270 of 500)

```text
• Up to eight player profiles
• More puzzles for Russian and Brazilian draughts
• Fixed: today's puzzles could run out for good
• Fixed: the computer could offer or accept a draw while clearly ahead
• Smoother 3D board on tablets
• Open source: github.com/kaitk/draughts
```

### Play, et (302 of 500)

```text
• Kuni kaheksa mängija profiili
• Lisaülesandeid vene ja Brasiilia kabele
• Parandatud: tänased ülesanded võisid jäädavalt otsa saada
• Parandatud: arvuti võis pakkuda viiki või sellega nõustuda, kuigi oli selgelt juhtimas
• Sujuvam 3D-laud tahvelarvutites
• Avatud lähtekood: github.com/kaitk/draughts
```

### App Store, en-GB

```text
• Learn: How to play, Rules in action, and First steps, three slow sets for the youngest, where one piece collects stars or takes every piece on the board.
• Mini-games: eight short games with one rule changed, against a friend or the computer at three levels: Race to king, King's chase, Give-away, Fewer men, Hare and hounds, Mini draughts on 6×6, Catch the king, and Two ahead.
• Up to eight players, with sixteen animal pictures to choose from.
• Practice on every puzzle theme, right under its levels: its puzzles at your rating, one after another.
• King shots and Safe move in Russian and Brazilian draughts now have Practice and show up in today's puzzles: about 155 more king shots and 45 more safe moves in each.
• Today's puzzles and every theme are open from the start, and today's puzzles never run out.
• How to play in plainer words.
• Start again clears everything a player has won or learned and asks again whether they know how to play.
• Fixed: the computer could offer or accept a draw while clearly ahead.
• Undo move is lit only when there is a move to take back.
• Keyboard: the first Enter on a card presses its lit answer, and on the computer's draw offer that is Play on.
```

## 0.9.5 (2026-12-06)

Learn, the mini-games, and Practice (task 113). Play users come from 0.9.4; the desktop
builds too.

### GitHub release

```markdown
A place to learn the game, eight mini-games, and every puzzle theme open from the start.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **Learn**, a row of its own on home: How to play; Rules in action, the twelve puzzles that were the Learn theme; and First steps, three slow sets for the youngest, where one piece collects stars round rocks or takes every piece on the board.
- **Mini-games**: eight short games with one rule changed, against a friend or the computer at three levels: Race to king, King's chase, Give-away, Fewer men, Hare and hounds, Mini draughts on a 6×6 board, Catch the king, and Two ahead. Each keeps its best; none moves the rating or the results.
- **Practice** on every puzzle theme: its puzzles at the player's rating, one after another, a puzzle left unsolved counting as a miss.

**Better**

- Today's puzzles and every theme are open from the start, and the puzzle rating shows beside the Puzzles title.
- How to play is rewritten in plainer words, in English and Estonian, and its end leads on to Rules in action and a short first game.
- Home puts Results above Learn once a player is past the basics, fits every row on an upright tablet, and gives the board the room left in portrait.
- A theme's row counts the puzzles solved, not the stars.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.9.5-windows-x64-setup.exe` and run it (no administrator needed; it adds Draughts to the Start menu, and Settings › Apps removes it), or download `Draughts-0.9.5-windows-x64.zip`, extract it, and run `Draughts.exe`. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed, so Windows shows "Windows protected your PC" once: choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-0.9.5-macos-arm64.dmg`, open it, and drag Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.9.5-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do. Draughts draws through SDL_GPU (Vulkan) here; `Draughts/draughts --renderer ngfx` tries [NoGraphicsAPI](https://github.com/sebbbi/NoGraphicsAPI) instead, which needs `VK_EXT_descriptor_heap` (Mesa RADV 26.2 or later, or NVIDIA's driver).

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-0.9.5-windows-x64-setup.exe`: `b9599c561af61a103e936aca2630ab5392b3d35d63e891a5a8ef0ac131eccebe`
- `Draughts-0.9.5-windows-x64.zip`: `0267fb4321249960941469713c309d0b69146deb8b4047577162d5b1b6de7374`
- `Draughts-0.9.5-macos-arm64.dmg`: `4f55b947a8afcbd0f805ca5848cad53481283f610d24ef9f87bc1f8df0461a64`
- `Draughts-0.9.5-linux-x64.tar.gz`: `ad7915cdca37cb82417bd787c84b3009b3fbec38c5cdeaeafbbdca98563c9524`
```

### Play, en-GB (351 of 500)

```text
• Learn: How to play, Rules in action, and First steps, three slow sets for the youngest
• Mini-games: eight short games with one rule changed, against a friend or the computer
• Practice on every puzzle theme, at your rating
• Today's puzzles and every theme open from the start
• How to play in plainer words
• Open source: github.com/kaitk/draughts
```

### Play, et (370 of 500)

```text
• Õpi: Kuidas mängida, Reeglid mängus ja Alustuseks, kolm aeglast harjutust kõige väiksematele
• Minimängud: kaheksa lühikest mängu ühe muudetud reegliga, sõbra või arvutiga
• Igal ülesannete teemal Harjuta, sinu reitingu järgi
• Tänased ülesanded ja kõik teemad on algusest peale avatud
• Kuidas mängida lihtsamate sõnadega
• Avatud lähtekood: github.com/kaitk/draughts
```

### App Store, en-GB

```text
• Learn: How to play, Rules in action, and First steps, three slow sets for the youngest, where one piece collects stars or takes every piece on the board.
• Mini-games: eight short games with one rule changed, against a friend or the computer at three levels: Race to king, King's chase, Give-away, Fewer men, Hare and hounds, Mini draughts on 6×6, Catch the king, and Two ahead.
• Practice on every puzzle theme, at your rating.
• Today's puzzles and every theme are open from the start.
• How to play in plainer words.
```

## 0.9.4 (2026-11-22, Android)

Offering a draw and giving up. Play users may come from 0.9.2, so the notes keep
0.9.3's fix. The desktop builds (2026-11-24) come from 0.9.1, so their notes take in
0.9.2's too.

### GitHub release

```markdown
Offering a draw and giving up, the 3D board on a table with the pieces each side has taken beside it, and refilled puzzles.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **Offer a draw** once both sides have a king: the computer accepts or plays on, and may offer a draw itself.
- **Give up** a game against the computer through Start over, from the 5th move; it counts as a loss.
- **The table.** The 3D board can stand on a round wooden table, with the pieces each side has taken laid beside it in towers, carried there on a capture.
- **Settings › Look:** Theme, Board, and Matching or Classic pieces.

**Better**

- The 3D pieces take their material from the board, with a little wear and light through them; winter's stone board is a new slab.
- The puzzle libraries are refilled with checked puzzles, and a wrong move shows its whole line.
- The tutorial can go back a step, and teaches a king's multi-capture; How to play stays on home until a player is past the basics.
- Fixed: lifting a piece on the 3D board could change how the others looked.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.9.4-windows-x64-setup.exe` and run it (no administrator needed; it adds Draughts to the Start menu, and Settings › Apps removes it), or download `Draughts-0.9.4-windows-x64.zip`, extract it, and run `Draughts.exe`. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed, so Windows shows "Windows protected your PC" once: choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-0.9.4-macos-arm64.dmg`, open it, and drag Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.9.4-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do. Draughts draws through SDL_GPU (Vulkan) here; `Draughts/draughts --renderer ngfx` tries [NoGraphicsAPI](https://github.com/sebbbi/NoGraphicsAPI) instead, which needs `VK_EXT_descriptor_heap` (Mesa RADV 26.2 or later, or NVIDIA's driver).

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-0.9.4-windows-x64-setup.exe`: `d5f75cbe13375628280465ed73f7ecce14f86f8592f61295b1e77fa0f4a57c2d`
- `Draughts-0.9.4-windows-x64.zip`: `813df74942b979ad0528c304a244e59c31defd62febc82d5cd2c0742ddaea7c0`
- `Draughts-0.9.4-macos-arm64.dmg`: `653d75da4c5ad1634b33e98106c9c9db84872159af72b9b98c48f29f30146f06`
- `Draughts-0.9.4-linux-x64.tar.gz`: `d7de112a5b4bf197663279dabbd6dd5f10c11d02351092dfd535ae530770263c`
```

### Play, en-GB

```text
• Offer draw once both sides have a king: the computer accepts or plays on, and may offer a draw itself
• Give up a game against the computer through Start over; it counts as a loss
• Fixed: the flat board showed only a few of the pieces
```

### Play, et

```text
• Paku viiki, kui mõlemal poolel on tamm: arvuti nõustub või mängib edasi ning võib ise viiki pakkuda
• Arvutiga mängus saab nupuga Alusta uuesti alla anda; see läheb kirja kaotusena
• Parandatud: lamedal laual olid näha ainult mõned nupud
```

## 0.9.3 (2026-11-22, Android)

Fixes 0.9.2's flat board, which showed only a few of the pieces.

### Play, en-GB

```text
• Fixed: the flat board showed only a few of the pieces
```

### Play, et

```text
• Parandatud: lamedal laual olid näha ainult mõned nupud
```

## 0.9.2 (2026-11-22, Android)

The 3D board's table and taken pieces, settings' Look, and refilled puzzles, on Google Play.

### Play, en-GB (497 of 500)

```text
• The 3D board can stand on a round wooden table, with the pieces each side has taken laid beside it
• Settings › Look: Theme, Board, and Matching or Classic pieces
• The 3D board is ready sooner, with a bar while it sets up
• Settings › About: the app's version and graphics, with Copy for a bug report
• Puzzle libraries refilled with checked puzzles; a wrong move shows its whole line
• The tutorial can go back a step and teaches a king's multi-capture
• Open source: github.com/kaitk/draughts
```

### Play, et (496 of 500)

```text
• Ruumiline kabelaud võib seista ümmargusel puulaual, kummagi poole võetud nupud selle kõrval
• Seaded › Välimus: Teema, Kabelaud ja nupud Laua moodi või Tavalised
• Ruumiline laud on kiiremini valmis ja näitab laadimise ajal riba
• Seaded › Teave: rakenduse versioon ja graafika, nupuga Kopeeri veateate jaoks
• Ülesanded uuendatud ja kontrollitud; vale käik näitab kogu oma jätku
• Õpetuses saab minna sammu tagasi ja see õpetab tammi mitmikvõtmist
• Avatud lähtekood: github.com/kaitk/draughts
```

## 0.9.1 (2026-11-18)

A second renderer on the Mac, iPhone, iPad, and Windows, and Settings › About.

### GitHub release

```markdown
A second renderer on the Mac, iPhone, and iPad, and on Windows: Draughts draws through Metal 4 where the system has it, and through the first renderer elsewhere.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **A second renderer.** On macOS 26 with an M1 or newer, Draughts draws through Metal 4 (goose-ngfx, built on NoGraphicsAPI); on an older Mac it draws as before. It picks one when it starts, and if Metal 4 ever fails to show a frame, the next start uses the other.
- **The second renderer on Windows.** On Windows with Vulkan 1.4, the descriptor heap, and mesh shaders, Draughts draws through the second renderer as well, and through the first elsewhere.
- **Settings › About.** The app's version, the graphics in use, and the 3D board's, with Copy for a bug report.

**Better**

- The window opens fullscreen or not, as it was last left.
- The 3D board's zoomed top view reaches down to the window's foot, about 7% larger.
- Turning the 3D board past its edge turns back from where the pointer stopped.
- Home's Replay says when the last game was won or lost on time.
- Fixed: a frame could show one player's pieces on another's board when switching players.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.9.1-windows-x64-setup.exe` and run it (no administrator needed; it adds Draughts to the Start menu, and Settings › Apps removes it), or download `Draughts-0.9.1-windows-x64.zip`, extract it, and run `Draughts.exe`. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed, so Windows shows "Windows protected your PC" once: choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-0.9.1-macos-arm64.dmg`, open it, and drag Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.9.1-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do.

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-0.9.1-windows-x64-setup.exe`: `68a4f7520ee41597768f16a71c362988c7148c5b0c10d8b8146253374edb1331`
- `Draughts-0.9.1-windows-x64.zip`: `f222f8c1a59f662503c1a6465990aa9300d46d477ef65518dd5f4a9ed9b9c8f3`
- `Draughts-0.9.1-macos-arm64.dmg`: `bda8a7b99e012dd77a74fe036229b84eab3b32008ee5d69e334e53dbf8556481`
- `Draughts-0.9.1-linux-x64.tar.gz`: `3859e63dd45b0b71f6230dd43dff29ae663f5f6d75c52f429ab48a23aff87e29`
```

### Play, en-GB (273 of 500)

```text
• Settings › About: the app's version and graphics, with Copy for a bug report
• Home's Replay says when the last game was won or lost on time
• Fixed: a frame could show one player's pieces on another's board when switching players
• Open source: github.com/kaitk/draughts
```

### Play, et (279 of 500)

```text
• Seaded › Teave: rakenduse versioon ja graafika, nupuga Kopeeri veateate jaoks
• Avalehe Kordus ütleb, kui viimane mäng võideti või kaotati ajaga
• Parandatud: mängijat vahetades võis üks kaader näidata ühe mängija nuppe teise laual
• Avatud lähtekood: github.com/kaitk/draughts
```

## 0.9.0 (2026-11-16)

Sound, a replay that opens where the game turned, more puzzles, and the desktop's 3D board.

### GitHub release

```markdown
Calm sounds, a replay that opens where the game turned, more puzzles, and a better 3D board on the desktop.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **Sound.** A few calm sounds: a wooden knock for a move and a take, a kannel's notes for a crowning and a win, a solved puzzle as three low mallet notes, and the clock's warnings once a game. One sound a move, never a pile of them. Settings has a Sound section, a speaker that mutes and a slider whose thumb is a piece. It is off by default on phones and tablets, and at half on a desktop.
- **Watch replay.** Once a game has ended, home offers its replay in Continue's place. A replay opens at the player's worst move, a lost game where it turned with the best move shown, and lists the player's side first.
- **More puzzles.** Russian and Brazilian draughts gain King shots and Safe move, 20 puzzles each. International draughts gains a third level of Shots, among them the Haarlem shot and a coup Philippe, and safe moves with black to move.

**Better**

- 3, 4, 6, or 8 daily puzzles a day, in place of 3, 4, 5, or 10.
- The screen dims and locks after 15 minutes with nobody playing, instead of staying lit while the app is open.
- On the desktop's 3D board the top view's zoom sits in the middle of the window, the view and zoom are remembered, the board and the panels sit higher, and what each side has taken shows on two round cards that keep clear of the board.
- A tap made while a move is still showing is kept, and the click that brings a desktop window to the front counts.
- Summer's stone 3D board has veins and cracks of its own, and each season's stone cracks differently.
- The results screen shows dates in your own time zone.
- A puzzle theme's levels scroll in landscape when they don't fit.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.9.0-windows-x64-setup.exe` and run it (no administrator needed; it adds Draughts to the Start menu, and Settings › Apps removes it), or download `Draughts-0.9.0-windows-x64.zip`, extract it, and run `Draughts.exe`. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed, so Windows shows "Windows protected your PC" once: choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-0.9.0-macos-arm64.dmg`, open it, and drag Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.9.0-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do.

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-0.9.0-windows-x64-setup.exe`: `54e217d5e1be01894cf7488fa8be49fdc1c7511e5d669bf0534d45fea001785d`
- `Draughts-0.9.0-windows-x64.zip`: `a3a84da2f47eb9f674d1d33a711c025452edfdbd92007805d8b405eb6ebb55fa`
- `Draughts-0.9.0-macos-arm64.dmg`: `c8983ce30e5c8209999d8cad25fad1bb6238bc3f35953ba1ac09a08ec1f57b63`
- `Draughts-0.9.0-linux-x64.tar.gz`: `2b013b2b2a4068e2f9b70dbe0cbc44f5d4646c2cfeb0e3a8c26d22b4c9a63bc0`
```

### Play, en-GB (491 of 500)

```text
• Calm sounds: a wooden knock for each move, a kannel for a crowning and a win; off by default, in Settings › Sound
• Watch replay: a finished game's replay opens at your worst move, with the best move shown
• More puzzles: King shots and Safe move in Russian and Brazilian, harder Shots in International
• 3, 4, 6, or 8 daily puzzles a day
• The screen dims and locks after 15 minutes with nobody playing
• A tap made while a move is showing is kept
• Open source: github.com/kaitk/draughts
```

### Play, et (499 of 500)

```text
• Rahulikud helid: puine klõps käigul, kandleheli tammiks saamisel ja võidul (vaikimisi väljas, Seaded › Heli)
• Vaata kordust: lõppenud mäng avaneb su halvimal käigul ja näitab parimat käiku
• Rohkem ülesandeid: „Tammi löögid“ ja „Ohutu käik“ vene ja Brasiilia kabes, raskemad „Kombinatsioonid“ rahvusvahelises
• 3, 4, 6 või 8 tänast ülesannet päevas
• Ekraan hämardub ja lukustub pärast 15 minutit tegevusetust
• Käigu ajal tehtud puudutus jääb meelde
• Avatud lähtekood: github.com/kaitk/draughts
```

### App Store, en-GB (704 of 4,000)

```text
• Calm sounds: a wooden knock for each move and take, a kannel for a crowning and a win, three low mallet notes for a solved puzzle; off by default, in Settings › Sound
• Watch replay: once a game has ended, home offers its replay, which opens at your worst move, a lost game where it turned with the best move shown
• 3, 4, 6, or 8 daily puzzles a day
• The screen dims and locks after 15 minutes with nobody playing
• A tap made while a move is still showing is kept
• More puzzles: King shots and Safe move in Russian and Brazilian draughts, and a third level of Shots in International draughts
• Summer's stone board has veins and cracks of its own
• Dates on the results screen are in your time zone
```

## 0.8.0 (2026-11-14)

The first release with the daily puzzles; the 0.7.8 pre-release's notes are folded in.
Android, iPhone, and the Mac come from 0.5.0, Windows and Linux from 0.5.1.

### GitHub release

```markdown
Daily puzzles at your level, a stronger computer, and a tidier game screen.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **Daily puzzles.** Once Learn is solved in any draughts, a few puzzles a day in each (4 by default; 3, 5, or 10 in settings) at the player's own level: a warm-up, two at their level, and one a bit harder. They come from a library of over 7,000 puzzles for International, Russian, and Brazilian draughts, among them traps that punish a careless move, reaching well past the course to ones that make a grown-up think. Home shows today's puzzles as dots, and the library's Today's puzzles row holds them; a new set comes each day, and none repeats.
- **A puzzle rating** per player and draughts, started from the stars won in the course (or the best rating the player has in another draughts), moves fast at first and settles with time.

**Better**

- **The computer plays stronger:** it now weighs men running for the crown, kings on the main road, kings that are stuck, and how the men are spread across the board.
- **The replay shows each move** on the board, shaded at every stop with its start faded, and compares it with the best: the bulb, or the line saying what was best, shows the position before the move with the move played and the best one side by side, and play from here plays from there. Marks are closer to lidraughts'.
- On a phone held upright, what each side has taken sits on a card of its own beside the last move, in place of one wide bar.
- The game's move list is only as tall as its moves.
- Results show each game's blunders, and their list fits the games played.
- The puzzles' title sits beside back, and the library stays centred on a tablet's wide screen.
- The win's card says who won, and a long game's move list no longer hides it.
- Desktop windows get a larger replay and results and a layout capped for ultrawide screens, and a new player starts on the 3D board.
- The 3D board takes less memory on phones, and turns under a drag in settings as on the home screen.
- A finished game is no longer offered to continue.
- A puzzle solved with the keys or a controller puts the focus on next.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.8.0-windows-x64.zip`, extract it, and run `Draughts.exe`. Nothing to install. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed yet, so on the first run Windows shows "Windows protected your PC": choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-0.8.0-macos-arm64.zip`, open it, and move Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.8.0-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do.

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-0.8.0-windows-x64.zip`: `0a5965fdea538fd78f8b7a3cb1be2ce7419784f55583d3d3b12a08e35b03b90d`
- `Draughts-0.8.0-macos-arm64.zip`: `2fcc060e109a87debcab3f083c3f9fcf03dec1b4bbb22d08dee91090a5667946`
- `Draughts-0.8.0-linux-x64.tar.gz`: `02c0663f553163aaa3315e2d51c3056ad465488cebebe667aaed576e99a4c150`
```

### Play, en-GB (399 of 500)

```text
• Daily puzzles at your level once Learn is solved: a warm-up, two at your level, and one a bit harder
• Over 7,000 puzzles for International, Russian, and Brazilian draughts
• A puzzle rating that grows with you
• A stronger computer
• The replay shows each move and the best one when asked
• Results show each game's blunders
• Tidier game screen on phones
• Open source: github.com/kaitk/draughts
```

### Play, et (392 of 500)

```text
• Iga päev ülesanded sinu tasemel, kui õppimine on läbi: soojendus, kaks sinu tasemel ja üks veidi raskem
• Üle 7000 ülesande rahvusvahelises, vene ja brasiilia kabes
• Ülesannete reiting, mis kasvab koos sinuga
• Tugevam arvuti
• Kordus näitab iga käiku ja soovi korral parimat
• Tulemustes iga mängu suured vead
• Telefonis selgem mänguvaade
• Avatud lähtekoodiga: github.com/kaitk/draughts
```

### App Store, en-GB (657 of 4,000)

```text
• Daily puzzles at your level once Learn is solved: a warm-up, two at your level, and one a bit harder, new each day
• Over 7,000 puzzles for International, Russian, and Brazilian draughts, among them traps that punish a careless move
• A puzzle rating per player and draughts that grows with you
• A stronger computer
• The replay shows each move on the board, and the best move when asked
• Results show each game's blunders
• On an iPhone held upright, what each side has taken sits on its own card beside the last move
• The win's card says who won
• The 3D board takes less memory

Draughts is open source (MIT or Apache 2.0): github.com/kaitk/draughts
```

## 0.5.1 (2026-11-14, pre-release, Windows and Linux)

### GitHub release

```markdown
A pre-release for Windows and Linux: the replay shows more, and a few fixes.

**Better**

- **The replay shows each move** on the board, shaded at every stop with its start faded, in dots and numbers.
- **The best move, when asked.** The bulb shows the move that was best from that position; tap the line saying what was best to see it there.
- **Marks closer to lidraughts'**, from its curve and cut-offs, with the judge's best move as the hint.
- **Desktop windows** get a larger replay and results, the replay's back in its own row over the board, and a layout capped for ultrawide screens.
- The win's card says who won.
- A long game's move list no longer hides the win's card.
- A desktop's player sheet stays in place while a name is typed, and Return does what done does.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.5.1-windows-x64.zip`, extract it, and run `Draughts.exe`. Nothing to install. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed yet, so on the first run Windows shows "Windows protected your PC": choose **More info**, then **Run anyway**.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.5.1-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (`install.sh --remove` takes it away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do.

**macOS, Android, iPhone/iPad:** 0.5.0 for now.

SHA-256:
- `Draughts-0.5.1-windows-x64.zip`: `07b18cb52fee172e6deb53098aedefc1ed37f2b9cd18735d46fbf572c10fe763`
- `Draughts-0.5.1-linux-x64.tar.gz`: `3a971b04bf8656f338b2a1259767b7a0964fb9a36ac4cb392ebcd6d3faa3cb39`
```

## 0.5.0 (2026-11-13)

### GitHub release

```markdown
A big step from 0.2.0: learn the game in the app, look back over your games, and a 3D board in wood, stone, or carved for every season.

Draughts is open source, under the MIT or Apache 2.0 licence: the code is here, at [github.com/kaitk/draughts](https://github.com/kaitk/draughts). No ads, no tracking, no accounts; it works offline.

**New**

- **How to play.** New players are asked whether they know the game; if not, short steps played on the board teach it, for the draughts you chose (International, Brazilian, or Russian), and lead on to the puzzles or a first game. It is on home and in the puzzles' library too.
- **Replay your games.** Open a past game from Results to step through it beside its move list, each move marked from best to mistake, with a legend for the marks. Tap a move to jump to it, or **Play from here** to try another line: such a game isn't saved and doesn't change your rating.
- **One New game.** Home has a single New game row; its setup chooses the opponent (the computer or a friend) and, for a friend, whether the board turns to whoever plays.
- **Wood, stone, or carved.** Every season's 3D board now comes in three materials, among them weathered stone and a folk-carved frame. Settings shows them as pictures.
- **Settings in one list,** with the board's material, the language, and the move list explained.

**Better**

- Softer, steadier shadows on the 3D board that no longer crawl as a piece moves.
- The 3D board runs smoother on slower phones.
- Phones show the moves as one line that opens into the whole list.
- Layouts fit 4:3 tablets and foldables, and the 3D camera's buttons sit under the board in portrait.
- Dates follow the language: 13 Nov 2026 in English, 13.11.2026 in Estonian.
- The name you type for a player stays above a phone's keyboard.
- The Mac app's icon shows properly on macOS 26.

**Windows** (64-bit, Windows 10 or 11): download `Draughts-0.5.0-windows-x64.zip`, extract it, and run `Draughts.exe`. Nothing to install. Your graphics driver must support Vulkan, which current NVIDIA, AMD, and Intel drivers do. The app is not signed yet, so on the first run Windows shows "Windows protected your PC": choose **More info**, then **Run anyway**.

**macOS** (Apple silicon, macOS 13.3 or later): download `Draughts-0.5.0-macos-arm64.zip`, open it, and move Draughts to Applications. It is signed and notarized.

**Linux** (64-bit, glibc 2.35 or later: Ubuntu 22.04, Debian 12, Fedora 36, SteamOS, and their successors): download `Draughts-0.5.0-linux-x64.tar.gz`, extract it, and run `Draughts/draughts`. To add it to your applications menu, run `Draughts/install.sh` (it copies the app to `~/.local/bin` and adds the menu entry and icon; `install.sh --remove` takes them away). Your graphics driver must support Vulkan, which Mesa and NVIDIA's driver do. It opens a Wayland window where there is one, and an X11 window otherwise.

**Android and iPhone/iPad:** from Google Play and the App Store.

SHA-256:
- `Draughts-0.5.0-windows-x64.zip`: `28727f176106a5e7a3ba3c5fe497d13c6de616ac30baa6c01c7c10a6987053ad`
- `Draughts-0.5.0-macos-arm64.zip`: `7d6c08fa249a773a2eafa429fdfb348307fb67c8f6f0796e342c750314c91d1f`
- `Draughts-0.5.0-linux-x64.tar.gz`: `2c7db053ad3c526d4ba7a06dcacf10df648718970507fe080cd99b037a7a05c4`
```

### Play, en-GB (469 of 500)

```text
• How to play: short steps on the board teach new players each draughts
• Replay past games from Results, every move marked, and play on from any move
• One New game: choose the computer or a friend, and whether the board turns
• Wood, stone, or carved 3D boards for every season
• Softer 3D shadows, smoother on slower phones
• Moves on phones as one line that opens the whole list
• Better layouts on 4:3 tablets and foldables
• Open source: github.com/kaitk/draughts
```

### Play, et (475 of 500)

```text
• Kuidas mängida: lühikesed sammud laual õpetavad algajale iga kabet
• Vaata tulemustest vanu mänge, iga käik hinnatud, ja mängi siit edasi
• Üks uus mäng: vali arvuti või sõber ja kas laud pöörab
• Ruumiline laud igal aastaajal puidust, kivist või nikerdatud
• Pehmemad varjud ruumilisel laual, sujuvam aeglasemal telefonil
• Telefonis käigud ühel real, mis avab kogu loendi
• Paremad paigutused 4:3 tahvlitel ja volditavatel
• Avatud lähtekoodiga: github.com/kaitk/draughts
```

### App Store, en-GB (689 of 4,000)

```text
• How to play: short steps on the board teach new players each draughts, and lead on to the puzzles or a first game
• Replay past games from Results, every move marked from best to mistake, and play on from any move
• One New game: choose the computer or a friend, and whether the board turns
• Wood, stone, or carved 3D boards for every season
• Settings in one list, with the board's material and the language
• Softer, steadier 3D shadows
• Moves on phones as one line that opens the whole list
• Better layouts on iPad and in landscape
• Dates in your language's style
• The name you type stays above the keyboard

Draughts is open source (MIT or Apache 2.0): github.com/kaitk/draughts
```
