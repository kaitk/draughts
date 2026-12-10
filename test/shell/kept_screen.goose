// The screen a kept game comes back on (saved.goose, shell::KINDS' `kept`): the app
// writes the game whatever screen shows as it is paused or quits, so each screen's image
// must restore, the game in it as it was, on the screen it comes back to. A puzzle comes
// back as the puzzles to pick from, or as Learn when opened from Learn (Rules in action);
// the results, a replay, and how to play as home.
import std;
import vec;
import rules from "../../src/rules";
import board from "../../src/board";
import model3d from "../../src/model3d";
import gui from "../../src/gui";
import game from "../../src/game";
import ai from "../../src/ai";
import shell from "../../src/shell";
import strings from "../../strings";
import puzzles from "../../src/puzzles";

let NAMES = ["home", "game", "settings", "picker", "puzzle", "results", "replay", "tutorial"];

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    let p, ok = rules::parse_fen("W:Wc3,e3:Bd6,f6", rules::RUSSIAN);
    assert(ok);
    for name, screen in NAMES {
        var sh = shell::new(rules::RUSSIAN);
        board::set(sh.game.b, p);
        sh.screen = screen;
        let image = shell::save(sh);
        var next = shell::new(rules::INTERNATIONAL);
        let back = shell::restore(next, image);
        print(name, ": restored ", back, ", comes back on ", NAMES[next.screen], ", ", rules::fen(next.game.b.pos));
    }
    // A puzzle of Rules in action, opened from Learn, comes back on Learn.
    var sh = shell::new(rules::RUSSIAN);
    sh.screen = shell::PUZZLE;
    sh.puzzle_from = shell::LEARN;
    var next = shell::new(rules::INTERNATIONAL);
    let back = shell::restore(next, shell::save(sh));
    print("a puzzle from Learn: restored ", back, ", comes back on ", if next.screen == shell::LEARN { "learn" } else { NAMES[next.screen] });
}
