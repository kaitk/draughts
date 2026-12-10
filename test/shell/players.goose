// The players' files (shell/players.goose), headless, in a folder of their own: a
// player's file reads back what was written, picture, name, and first start with the
// rest, the daily puzzles' keys too (an odd one left at its default; a rating still
// flawless marked so, and one from a file without the mark flawless only with none rated);
// a name keeps only
// characters the faces draw, up to 12. A settings.txt from
// before players migrates to player 1 (the fox, no name, the first start done) with
// game.bin as game-1.bin, and settings.txt keeps only the language and the player; the
// app killed after any step migrates again to the same files. A fresh install starts
// with one player at the defaults, its game nobody's (no Continue) when read back after a
// pause, as a new player's is after a switch away and back. Adding a player takes the lowest free id and switches
// to them at the defaults with a new game; switching writes the leaving player's game
// and settings and reads the other's; starting again clears the stars, the daily
// puzzles' rating, its flawless record, the puzzles had, and today's, the computer's skill and games, and the
// saved game, the mini-games' bests, First steps, How to play, the win, and the first
// start, so the player is asked again whether they know how to play (at once when playing,
// else when next played), and keeps the rest (the puzzles a day too); removing deletes the files,
// never the last player, and removing the player who is playing makes the first left
// play.
import std;
import vec;
import rules from "../../src/rules";
import board from "../../src/board";
import model3d from "../../src/model3d";
import gui from "../../src/gui";
import strings from "../../strings";
import game from "../../src/game";
import ai from "../../src/ai";
import shell from "../../src/shell";
import puzzles from "../../src/puzzles";

// A folder for the files: under build/ through TinyCC (run from the repository),
// the build's own folder otherwise.
fn folder() -> u8[>..] {
    let dir = if is_dir("build") { str("build/players-files/") } else { str("players-files/") };
    make_dir(dir);
    var names: u8[>..] = [];
    list_dir(dir, names);
    for name in split(names, '\n') { if name.len > 0 { delete_file(str(dir, name)); } }
    return dir;
}

// The folder's files and what each text file holds, its lines joined by ';'.
fn files(dir: const u8[:]) {
    var names: u8[>..] = [];
    list_dir(dir, names);
    for name in split(names, '\n') {
        guard name.len > 0 else { continue; }
        guard ends_with(name, ".txt") else {
            print("  ", name);
            continue;
        }
        var text: u8[>..] = [];
        read_file(str(dir, name), text);
        for i in text.len { if text[i] == '\n' { text[i] = ';'; } }
        print("  ", name, ": ", text);
    }
}

fn put(dir: const u8[:], name: const u8[:], text: const u8[:]) { write_file(str(dir, name), text); }

// The players as the shell has them: each id, picture, and name, the one playing marked.
fn listed(sh: shell::Shell&) -> u8[>..] {
    var s: u8[>..] = [];
    for p, i in sh.players.list {
        format(s, if i == sh.players.playing { "*" } else { "" }, p.id, " ", players::ANIMALS[p.picture]);
        if p.name.len > 0 { format(s, " ", p.name[..]); }
        s.append(if i + 1 < sh.players.list.len { ", " } else { "" });
    }
    return s;
}

// What the playing player has: the stars won, the computer's skill and games, the
// season, and the game's draughts and moves so far.
fn state(sh: shell::Shell&) -> u8[>..] {
    var won = 0;
    for x in sh.prefs.stars[rules::INTERNATIONAL] { won += x; }
    let v = rules::INTERNATIONAL;
    return str("stars ", won, ", puzzle rating ", sh.prefs.puzzle_rating[v], " ", sh.prefs.puzzle_rated[v], ", seen ",
               sh.prefs.seen[v][0], ", day ", sh.prefs.today[v].day, ", ", sh.prefs.daily_count, " a day, skill ", sh.prefs.skill[0], " ", sh.prefs.skill[1], " ", sh.prefs.skill[2], ", games ",
               sh.prefs.games, ", season ", sh.prefs.season, ", hints ", sh.prefs.hints, ", game ",
               rules::VARIANTS[sh.game.b.variant].size, "x", rules::VARIANTS[sh.game.b.variant].size, " after ",
               sh.game.b.rec.history.len, " moves, language ", sh.prefs.language);
}

// What else the playing player has won or learned, whether their game is one nobody set
// up and home shows Continue, and whether they are being asked if they know how to play.
fn learning(sh: shell::Shell&) -> u8[>..] {
    return str("race best ", sh.prefs.mini_best[game::MINI_RACE][0][rules::WHITE], ", first steps ", sh.prefs.first_steps[0],
               ", how to play ", sh.prefs.learned[rules::INTERNATIONAL], ", won ", sh.prefs.won, ", first start done ",
               sh.prefs.first_start_done, ", nobody's game ", sh.unset, ", Continue ", shell::resume(sh).on, ", asked ",
               sh.player_card.state == player_card::ASKING);
}

// A fresh shell reading the players from dir, as the app does at start.
fn start(dir: const u8[:]) -> shell::Shell {
    var sh = shell::new(rules::INTERNATIONAL);
    var ps = players::Players {};
    sh.prefs = players::load(ps, dir, true);
    sh.players = ps;
    sh.game = game::new(sh.prefs.variant as u8);
    shell::read_game(sh);
    return sh;
}

// Plays a move of the game, so a game read back shows whose it is.
fn play_one(sh: shell::Shell&) {
    board::play_chosen(sh.game.b, 0, 0.0);
    board::update(sh.game.b, 100.0);
}

fn written(sh: shell::Shell&) {
    players::write(sh.players, sh.prefs);
    sh.changed = false;
}

fn main() {
    strings::use(strings::EN);
    // A player's file read and written back.
    var s = settings::Settings {};
    s.picture = 3;
    players::set_name(s.name, "  Jüri-Märt  ");
    players::trimmed(s.name);
    s.first_start_done = true;
    s.season = 1;
    s.stars[rules::INTERNATIONAL][2] = 3;
    // The daily puzzles' keys: the rating and its count, the puzzles had, a
    // day's record, and the puzzles a day.
    s.puzzle_rating[rules::INTERNATIONAL] = 812;
    s.puzzle_rated[rules::INTERNATIONAL] = 14;
    s.puzzle_flawless[rules::INTERNATIONAL] = false;
    s.puzzle_rating[rules::BRAZILIAN] = 1010;
    s.puzzle_rated[rules::BRAZILIAN] = 5;
    s.seen[rules::INTERNATIONAL][0] = 0x3;
    s.seen[rules::INTERNATIONAL][5] = 0x80;
    s.seen[rules::RUSSIAN][63] = 0xFFFFFFFFFFFFFFFF;
    s.today[rules::INTERNATIONAL].day = 20406;
    for i, k in [12, 40, 55, 70] { s.today[rules::INTERNATIONAL].picked.list.push(i); }
    s.today[rules::INTERNATIONAL].stars[0] = 3;
    s.daily_count = 6;
    var out: u8[>..] = [];
    settings::write(s, out);
    print("a player's file:\n", out);
    var again: u8[>..] = [];
    settings::write(settings::parse(out), again);
    print("written again the same: ", again == out);
    let bent = settings::parse("daily_count = 7\npuzzle_rating.russian = 50 2\nseen.brazilian = 64:1 x:2\ndaily.russian = 20406 3:4\n");
    print("odd daily keys: count ", bent.daily_count, ", rating ", bent.puzzle_rating[rules::RUSSIAN], ", seen ",
          bent.seen[rules::BRAZILIAN][0], ", day ", bent.today[rules::RUSSIAN].day);
    let marks = settings::parse("puzzle_rating.international = 812 14\npuzzle_rating.russian = 470 0\npuzzle_rating.brazilian = 1010 5 flawless\n");
    print("flawless: rated 14 without the mark ", marks.puzzle_flawless[rules::INTERNATIONAL], ", none rated ",
          marks.puzzle_flawless[rules::RUSSIAN], ", rated 5 marked ", marks.puzzle_flawless[rules::BRAZILIAN]);
    let odd = settings::parse("picture = unicorn\nname = Aleksander the Great\nfirst_start = maybe\n");
    print("an unknown picture: ", players::ANIMALS[odd.picture], ", a long name: '", odd.name[..], "' (",
          players::length(odd.name[..]), " characters), first start done ", odd.first_start_done);
    var typed: players::Name = [];
    for c in [0x41, 0x09, 0x161, 0x7F, 0x1F600, 0x2019, 0x62] { players::add_char(typed, c); }
    players::erase_char(typed);
    players::add_char(typed, 0x63);
    print("typed A, a tab, š, DEL, an emoji, ’, b, erased one, c: '", typed[..], "'");

    // Migration from before players: settings.txt with every key and game.bin.
    let dir = folder();
    let old = "season = winter\nboard = 2d\nhints = moves\nkings = stack\nlanguage = et\ndraughts = russian\nlevel = hard\ncolor = black\nclock = 5+3\nskill_easy = 12\nskill_medium = 44\nskill_hard = 95\ngames = 7\nstars = 1:3 4:2\n";
    put(dir, "settings.txt", old);
    var before = shell::new(rules::RUSSIAN);
    play_one(before);
    write_file(str(dir, "game.bin"), shell::save(before));
    var sh = start(dir);
    print("migrated: ", listed(sh), "; ", state(sh), ", first start done ", sh.prefs.first_start_done);
    files(dir);
    // Killed after player-1.txt was written: settings.txt and game.bin as they were.
    let kept = folder();
    put(kept, "settings.txt", old);
    write_file(str(kept, "game.bin"), shell::save(before));
    put(kept, "player-1.txt", "picture = fox\nseason = autumn\n");
    sh = start(kept);
    print("killed after player-1.txt: ", listed(sh), "; ", state(sh));
    files(kept);
    // Killed after game.bin was renamed: settings.txt as it was, game-1.bin there.
    let renamed = folder();
    put(renamed, "settings.txt", old);
    write_file(str(renamed, "game-1.bin"), shell::save(before));
    sh = start(renamed);
    print("killed after the rename: ", listed(sh), "; ", state(sh));
    files(renamed);
    // A fresh install.
    let fresh = folder();
    sh = start(fresh);
    print("a fresh install: ", listed(sh), "; ", state(sh), ", first start done ", sh.prefs.first_start_done);
    files(fresh);
    // Its game, which nobody set up, written as the app pauses and read at the next
    // start: still nobody's, so home shows no Continue.
    shell::write_game(sh);
    sh = start(fresh);
    print("started again after a pause: nobody's game ", sh.unset, ", Continue ", shell::resume(sh).on);

    // Adding, switching, starting again, removing.
    let dir2 = folder();
    put(dir2, "settings.txt", old);
    write_file(str(dir2, "game.bin"), shell::save(before));
    sh = start(dir2);
    var name: players::Name = [];
    var none: players::Name = [];
    players::set_name(name, "Mia");
    let pic = players::free_picture(sh.players, -1);
    print("the first free picture: ", players::ANIMALS[pic]);
    shell::add_player(sh, pic, name);
    written(sh);
    print("added: ", listed(sh), "; ", state(sh), ", first start done ", sh.prefs.first_start_done);
    play_one(sh);
    play_one(sh);
    sh.prefs.stars[rules::INTERNATIONAL][5] = 2;
    sh.prefs.puzzle_rating[rules::INTERNATIONAL] = 700;
    sh.prefs.puzzle_rated[rules::INTERNATIONAL] = 3;
    sh.prefs.puzzle_flawless[rules::INTERNATIONAL] = false;
    sh.prefs.seen[rules::INTERNATIONAL][0] = 0x15;
    sh.prefs.today[rules::INTERNATIONAL].day = 20406;
    sh.prefs.today[rules::INTERNATIONAL].picked.list.push(7);
    sh.prefs.daily_count = 8;
    sh.prefs.season = 3;
    written(sh);
    shell::switch_player(sh, 0);
    written(sh);
    print("back to the fox: ", listed(sh), "; ", state(sh));
    shell::switch_player(sh, 1);
    written(sh);
    print("to Mia: ", listed(sh), "; ", state(sh), ", flawless ", sh.prefs.puzzle_flawless[rules::INTERNATIONAL]);
    files(dir2);
    shell::add_player(sh, 2, none);
    written(sh);
    shell::add_player(sh, 5, none);
    written(sh);
    print("four: ", listed(sh), ", free id ", players::free_id(sh.players));
    // Up to eight, each with an animal no other has: a ninth is refused.
    for k in 4 {
        shell::add_player(sh, players::free_picture(sh.players, -1), none);
        written(sh);
    }
    print("eight: ", listed(sh), ", a ninth added ", shell::add_player(sh, players::free_picture(sh.players, -1), none),
          ", free id ", players::free_id(sh.players), ", the first free picture ",
          players::ANIMALS[players::free_picture(sh.players, -1)]);
    // Back to four, the hedgehog playing.
    shell::switch_player(sh, 3);
    written(sh);
    while sh.players.list.len > 4 {
        shell::remove_player(sh, 4);
        written(sh);
    }
    print("four again: ", listed(sh));
    // The fox started again from another player.
    sh.player_card.state = player_card::CLOSED;
    shell::start_again(sh, 0);
    print("  the hedgehog asked ", sh.player_card.state == player_card::ASKING);
    shell::switch_player(sh, 0);
    written(sh);
    print("the fox started again: ", listed(sh), "; ", state(sh));
    print("  ", learning(sh));
    sh.player_card.state = player_card::CLOSED;
    // Mia, playing, started again, after a game set up, a mini-game won, First steps and
    // How to play played, a win against the computer, and the question answered.
    shell::switch_player(sh, 1);
    written(sh);
    sh.unset = false;
    sh.prefs.mini_best[game::MINI_RACE][0][rules::WHITE] = 2;
    sh.prefs.first_steps[0] = 3;
    sh.prefs.learned[rules::INTERNATIONAL] = 4;
    sh.prefs.won = true;
    sh.prefs.first_start_done = true;
    sh.player_card.state = player_card::CLOSED;
    print("Mia before: ", learning(sh));
    shell::start_again(sh, 1);
    written(sh);
    print("Mia started again: ", listed(sh), "; ", state(sh), ", flawless ", sh.prefs.puzzle_flawless[rules::INTERNATIONAL]);
    print("  ", learning(sh));
    files(dir2);
    // Removing the bear (not playing), then Mia (playing): the fox, first left, plays.
    shell::remove_player(sh, 2);
    print("the bear removed: ", listed(sh));
    shell::remove_player(sh, 1);
    written(sh);
    print("Mia removed: ", listed(sh), "; ", state(sh));
    // A new player takes the lowest free id.
    shell::add_player(sh, players::free_picture(sh.players, -1), none);
    written(sh);
    print("added again: ", listed(sh));
    shell::remove_player(sh, 0);
    written(sh);
    print("the fox removed: ", listed(sh));
    shell::remove_player(sh, 0);
    written(sh);
    print("the hare removed: ", listed(sh), ", the last removed ", shell::remove_player(sh, 0), ", still ", listed(sh));
    files(dir2);
    // Read again at start: the same players, the one playing too.
    sh = start(dir2);
    print("read again: ", listed(sh));
    // A player renamed while another plays.
    shell::add_player(sh, 1, none);
    written(sh);
    players::set_name(name, "Isa");
    shell::edit_player(sh, 1, 4, name);
    print("renamed: ", listed(sh));
    files(dir2);

    // An install from when four players were the most, its four with games of their own:
    // it comes up with the same players, ids, pictures, and names, the same one playing
    // with their game, and not one file changed; a fifth then takes id 5 and the first
    // animal none of them has.
    let four = folder();
    let pictures = [3, 0, 5, 2];
    let names = ["Mia", "", "Grandad", "Leo"];
    for k in 4 {
        var p = settings::defaults();
        p.picture = pictures[k];
        players::set_name(p.name, names[k]);
        p.first_start_done = true;
        var text: u8[>..] = [];
        settings::write(p, text);
        put(four, str("player-", k + 1, ".txt"), text);
        var game = shell::new(rules::INTERNATIONAL);
        for m in k + 1 { play_one(game); }
        write_file(str(four, "game-", k + 1, ".bin"), shell::save(game));
    }
    put(four, "settings.txt", "language = en\nplayer = 3\n");
    var before_files: u8[>..] = [];
    snapshot(four, before_files);
    sh = start(four);
    var after_files: u8[>..] = [];
    snapshot(four, after_files);
    print("four from before: ", listed(sh), "; game after ", sh.game.b.rec.history.len, " moves, files unchanged ",
          before_files == after_files);
    shell::add_player(sh, players::free_picture(sh.players, -1), none);
    written(sh);
    print("a fifth: ", listed(sh));
    // Away to another player and back: the fifth's game, which nobody set up, is still
    // nobody's.
    shell::switch_player(sh, 0);
    written(sh);
    shell::switch_player(sh, 4);
    written(sh);
    print("back to the fifth: nobody's game ", sh.unset, ", Continue ", shell::resume(sh).on);
}

// Every file in dir, its name and its bytes, appended to out.
fn snapshot(dir: const u8[:], out: u8[>..]&) {
    var names: u8[>..] = [];
    list_dir(dir, names);
    for name in split(names, '\n') {
        guard name.len > 0 else { continue; }
        var bytes: u8[>..] = [];
        read_file(str(dir, name), bytes);
        format(out, name, ":", bytes.len, ":");
        out.append(bytes[..]);
    }
}
