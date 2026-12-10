// How to play (shell/tutorial.goose), headless at the tablet's landscape: each
// draughts' steps with their positions and every legal move in them, so a step can only
// be played as it teaches; then the whole tutorial played through the shell by taps, the
// first step's answer between the child's two moves, next lit only once a step is played,
// the steps kept in the player's settings, the end's card, and its Rules in action opening
// the Learn theme's first puzzle in the draughts learned, whose back goes to Learn, and
// Learn's Rules in action row opening it still once every puzzle has a star; its New game
// opening home's setup, whose back goes to Learn. Then
// home's Learn row: lit for a player asked and not yet done, plain once done; shown with a
// game kept; and plain for good once a game against the computer is won or half of Learn,
// which opens the other themes, is solved in any draughts.
import std;
import vec;
import rules from "../../src/rules";
import board from "../../src/board";
import model3d from "../../src/model3d";
import gui from "../../src/gui";
import game from "../../src/game";
import strings from "../../strings";
import ai from "../../src/ai";
import shell from "../../src/shell";
import puzzles from "../../src/puzzles";
import drive from "../drive";

let STATES = ["playing", "reply", "played", "end"];
var t: f64 = 0.0;
fn tick() -> f64 {
    t += 0.05;
    return t;
}

// Frames for `seconds`, so what moves lands.
fn settle(sh: shell::Shell&, g: gui::Gui&, seconds: f64) {
    let end = t + seconds;
    while t < end { drive::idle(sh, g, tick()); }
}

fn spot(g: gui::Gui&, id: i64) -> float4 {
    for s in g.spots { if s.id == id { return s.rect; } }
    print("  no control ", id);
    return float4 { -100.0, -100.0, 1.0, 1.0 };
}

fn press(sh: shell::Shell&, g: gui::Gui&, id: i64) { drive::tap(sh, g, drive::middle(spot(g, id)), tick()); }

// A move as text: from, its stops, and its end, x between them for a capture.
fn said(v: rules::Variant&, m: rules::Way&) -> u8[>..] {
    var s = str(drive::name(v, m.from));
    let sep = if m.captured != 0 { "x" } else { "-" };
    for p in m.path { if p != m.to && p != m.from { format(s, sep, drive::name(v, p)); } }
    format(s, sep, drive::name(v, m.to));
    if m.crowned { s.append("K"); }
    return s;
}

// Plays the board's first legal move by taps: its piece, then each stop to its end.
fn play_first(sh: shell::Shell&, g: gui::Gui&) {
    let b .= shell::board_on_screen(sh);
    let v .= rules::VARIANTS[b.variant];
    let m = rules::way_of(b.pos, b.moves[0]);
    drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, m.from)), tick());
    for p in m.path {
        guard p != m.to && p != m.from else { continue; }
        drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, p)), tick());
        settle(sh, g, 0.6);
    }
    drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, m.to)), tick());
    settle(sh, g, 1.5);
}

fn state(sh: shell::Shell&) -> u8[>..] {
    let ls .= sh.lesson;
    return str("step ", ls.step + 1, " ", STATES[ls.state], ", played ", ls.played, ", learned ",
               sh.prefs.learned[sh.prefs.variant], ", next lit ", tutorial::ready(ls) == false && ls.state == tutorial::PLAYED);
}

fn main() {
    strings::use(strings::EN);
    // Each draughts' steps.
    var ls = tutorial::new();
    for v in [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN] {
        print(rules::VARIANT_NAMES[v], ": ", tutorial::count(v as u8), " steps");
        for k in tutorial::count(v as u8) {
            tutorial::open(ls, v as u8, k);
            let s = tutorial::current(ls);
            let vv .= rules::VARIANTS[v];
            var moves: u8[>..] = [];
            for m in ls.b.moves {
                let w = rules::way_of(ls.b.pos, m);
                format(moves, " ", said(vv, w));
            }
            print("  ", k + 1, " ", strings::get(strings::HOW_STEP + 3 * s), ": ", rules::fen(ls.b.pos), ",", moves[..],
                  if board::must_capture(ls.b) { " (must take)" } else { "" });
        }
    }

    // Through the shell: a new player, asked, playing International's tutorial.
    var g = gui::Gui {};
    drive::size = float2 { 1280.0, 800.0 };
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    puzzles::load();
    var sh = shell::new(rules::INTERNATIONAL);
    sh.unset = true;
    sh.prefs.first_start_done = true;
    drive::idle(sh, g, tick());
    print("home's Learn row lit: ", shell::resume(sh).learn);
    press(sh, g, home::ROW_IDS + home::LEARN_ROW);
    settle(sh, g, 0.5);
    print("learn: screen ", sh.screen, " (", shell::LEARN, ")");
    press(sh, g, learning::HOW_ID);
    settle(sh, g, 0.5);
    print("how to play: screen ", sh.screen, " (", shell::TUTORIAL, "), ", state(sh));
    // Next takes no tap before the step is played.
    var takes = false;
    for s in g.spots { if s.id == panel::EYE_ID { takes = true; } }
    print("next before the move takes a tap: ", takes);
    let n = tutorial::count(rules::INTERNATIONAL);
    for k in n {
        play_first(sh, g);
        if k == 0 {
            print("  the first move: ", state(sh));
            settle(sh, g, 1.5);
            let b .= shell::board_on_screen(sh);
            print("  the answer: ", state(sh), ", last ", drive::name(rules::VARIANTS[b.variant], b.last.from), "-",
                  drive::name(rules::VARIANTS[b.variant], b.last.to), ", glowing ",
                  if b.glow >= 0 { drive::name(rules::VARIANTS[b.variant], b.glow) } else { str("none") });
            play_first(sh, g);
        }
        print("  played: ", state(sh), ", changed ", sh.changed);
        press(sh, g, panel::EYE_ID);
        settle(sh, g, 0.3);
    }
    print("the end: ", state(sh), ", the card's ways ", drive::tiles(g));
    print("home's Learn row lit, done: ", shell::resume(sh).learn);
    press(sh, g, tutorial::CARD_RULES);
    settle(sh, g, 0.5);
    print("rules in action: screen ", sh.screen, " (puzzle ", shell::PUZZLE, "), theme ", sh.theme, " (learn ", puzzles::LEARN, ")");
    shell::back(sh, tick());
    settle(sh, g, 0.5);
    print("its back: screen ", sh.screen, " (learn ", shell::LEARN, "), theme ", sh.theme);
    // Every Rules in action puzzle with a star: its row on Learn still opens it, at the
    // theme's first puzzle (levels count from 1, so level 0's first is none).
    var first = -1;
    for q, i in puzzles::all.list {
        guard q.theme == puzzles::LEARN else { continue; }
        if first < 0 { first = i; }
        sh.prefs.stars[puzzles::loaded][q.id] = 1;
    }
    press(sh, g, learning::RULES_ID);
    settle(sh, g, 0.5);
    print("all with a star, its row: screen ", sh.screen, " (puzzle ", shell::PUZZLE, "), the theme's first ",
          sh.puzzle.index == first);
    shell::back(sh, tick());
    settle(sh, g, 0.5);
    print("its back: screen ", sh.screen, " (learn ", shell::LEARN, ")");
    // The end card's New game: home's setup, whose back, on screen or Android's, goes to
    // Learn, as Fewer men's does (the user, 2026-12-10); from home's menu, to the menu.
    for by_key in [false, true] {
        shell::open_how_to_play(sh, shell::LEARN, tick());
        settle(sh, g, 0.5);
        sh.lesson.step = n - 1;
        sh.lesson.state = tutorial::END;
        settle(sh, g, 0.5);
        press(sh, g, tutorial::CARD_NEW_GAME);
        settle(sh, g, 0.5);
        let opened = sh.screen == shell::HOME && sh.setup == home::NEW_GAME;
        if by_key { shell::back(sh, tick()); } else { press(sh, g, home::SETUP_BACK_ID); }
        settle(sh, g, 0.5);
        print("the card's New game: the setup ", opened, "; its back", if by_key { " (Android's)" } else { "" }, ": screen ",
              sh.screen, " (learn ", shell::LEARN, ")");
    }
    shell::go_to(sh, shell::HOME, tick());
    settle(sh, g, 0.5);
    press(sh, g, home::ROW_IDS + home::NEW_GAME_ROW);
    settle(sh, g, 0.5);
    let opened = sh.setup == home::NEW_GAME;
    press(sh, g, home::SETUP_BACK_ID);
    settle(sh, g, 0.5);
    print("home's New game: the setup ", opened, "; its back: screen ", sh.screen, " (home ", shell::HOME, "), setup ", sh.setup,
          " (none ", home::NO_SETUP, ")");

    // Back from it goes where it came from; settings and back return to it.
    var lib = shell::new(rules::INTERNATIONAL);
    drive::idle(lib, g, tick());
    shell::open_how_to_play(lib, shell::PICKER, tick());
    settle(lib, g, 0.3);
    print("from the library: screen ", lib.screen, ", step ", lib.lesson.step + 1);
    shell::back(lib, tick());
    settle(lib, g, 0.3);
    print("back: screen ", lib.screen, " (the library ", shell::PICKER, ")");
    // A tutorial played partway opens at the next step.
    lib.prefs.learned[rules::INTERNATIONAL] = 4;
    shell::open_how_to_play(lib, shell::HOME, tick());
    print("four played: opens at step ", lib.lesson.step + 1);
    // Back a step: the step before, played again from its start; the steps played kept.
    settle(lib, g, 0.3);
    press(lib, g, tutorial::PREV_ID);
    settle(lib, g, 0.3);
    print("back a step: ", state(lib));
    lib.lesson.step = 0;
    tutorial::restart(lib.lesson);
    settle(lib, g, 0.3);
    var dimmed = true;
    for s in g.spots { if s.id == tutorial::PREV_ID { dimmed = false; } }
    print("back on the first step dimmed, taking no tap: ", dimmed);

    // A game kept: Learn after Continue and New game, so a player who began a game
    // before learning still finds it.
    var kept = shell::new(rules::INTERNATIONAL);
    kept.prefs.first_start_done = true;
    kept.unset = false;
    drive::idle(kept, g, tick());
    let r = shell::resume(kept);
    var rows: u8[>..] = [];
    for row in home::ORDER { if home::shows(r, row) { format(rows, " ", row); } }
    var below = false;
    for s in g.spots { if s.id == home::ROW_IDS + home::LEARN_ROW { below = true; } }
    print("a game kept: continue ", r.on, ", rows", rows[..], ", learn declared ", below);
    // Past the basics the games come third and Learn last (home::PAST_ORDER).
    kept.prefs.won = true;
    let past = shell::resume(kept);
    var moved: u8[>..] = [];
    for i in home::ROWS {
        let row = home::row_at(past, i);
        if home::shows(past, row) { format(moved, " ", row); }
    }
    print("a game won: learn lit ", past.learn, ", rows", moved[..]);
    kept.prefs.won = false;
    // Half of Russian's Learn solved opens its other themes: past the basics there too.
    let c .= puzzles::course(rules::RUSSIAN);
    var n = 0;
    for id, i in c.ids { if c.themes[i] == puzzles::LEARN { n++; } }
    var k = 0;
    for id, i in c.ids {
        if c.themes[i] == puzzles::LEARN && 2 * k < n {
            kept.prefs.stars[rules::RUSSIAN][id] = 1;
            k++;
        }
    }
    print("Russian's Learn ", k, " of ", n, " solved: learn lit ", shell::resume(kept).learn);
}
