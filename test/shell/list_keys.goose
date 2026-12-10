// The list screens' first Enter with nothing focused (a gamepad's first A): it presses
// the screen's primary (gui::primary_spot), which each list screen names, never back,
// which a screen with none fell back to as the first control declared (2026-12-10).
// Learn: How to play's row while it is lit (not played to its end), else Rules in action.
// The mini-games' list: the first game. The library: Today's row, its first unsolved
// puzzle, while today has puzzles, else (the day not known) the first theme's page. The
// results' list is checked in test/shell/results.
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
import drive from "../drive";

let NAMES = ["home", "the game", "settings", "the library", "a puzzle", "results", "a replay", "How to play", "the mini-games",
             "Learn", "First steps"];

var t: f64 = 0.0;
fn tick() -> f64 {
    t += 0.05;
    return t;
}

fn settle(sh: shell::Shell&, g: gui::Gui&, seconds: f64) {
    let end = t + seconds;
    while t < end { drive::idle(sh, g, tick()); }
}

// A shell on `screen`, settled, nothing focused.
fn on(screen: i64, g: gui::Gui&, how: i64, day: i64) -> shell::Shell {
    var sh = shell::new(rules::INTERNATIONAL);
    sh.prefs.first_start_done = true;
    sh.prefs.learned[rules::INTERNATIONAL] = how;
    sh.day = day;
    shell::apply_prefs(sh);
    drive::idle(sh, g, tick());
    shell::go_to(sh, screen, tick());
    settle(sh, g, 1.0);
    return sh;
}

// Enter with nothing focused, then what it opened.
fn enter(what: const u8[:], sh: shell::Shell&, g: gui::Gui&) {
    g.focus = 0;                // as the mouse or a touch leaves it
    drive::key(sh, g, gui::STEP_NONE, true, tick());
    settle(sh, g, 1.0);
    var s = str(NAMES[sh.screen]);
    if sh.screen == shell::PUZZLE {
        format(s, if sh.puzzle.daily >= 0 { ", today's " } else { ", the course's " },
               if sh.puzzle.daily >= 0 { sh.puzzle.daily } else { sh.puzzle.index }, ", from ", NAMES[sh.puzzle_from]);
    }
    if sh.screen == shell::PICKER { format(s, ", theme ", sh.theme); }
    if sh.screen == shell::HOME { format(s, ", setup ", sh.setup, " mini ", sh.prefs.mini); }
    print(what, ": Enter opens ", s);
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    var g = gui::Gui {};
    for size in [float2 { 1280.0, 800.0 }, float2 { 800.0, 1280.0 }] {
        drive::size = size;
        g.scale = gui::scale_of(size.x, size.y);
        gui::test_faces(g);
        print(if size.x > size.y { "landscape:" } else { "portrait:" });
        let steps = tutorial::count(rules::INTERNATIONAL);
        var sh = on(shell::LEARN, g, 0, -1);
        enter("  Learn, How to play not played", sh, g);
        sh = on(shell::LEARN, g, steps, -1);
        enter("  Learn, How to play played", sh, g);
        sh = on(shell::MINIS, g, 0, -1);
        enter("  the mini-games", sh, g);
        sh = on(shell::PICKER, g, 0, 20406);
        enter("  the library with today's puzzles", sh, g);
        sh = on(shell::PICKER, g, 0, -1);
        enter("  the library, the day not known", sh, g);
    }
}
