// How to play's step and a First steps level played with the keys (shell/tutorial.goose,
// first_steps.goose), headless, as a puzzle solved with them (test/shell/puzzle_keys):
// the first arrow focuses the board, Enter on each square of the move plays it, and once
// the step is played or the level done next has the focus, so Enter (a gamepad's A)
// goes on to the next step or level. The focus stayed on the board, and Enter there did
// nothing (2026-12-10). Played by taps, nothing is focused.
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

var t: f64 = 0.0;
fn tick() -> f64 {
    t += 0.05;
    return t;
}

fn settle(sh: shell::Shell&, g: gui::Gui&, seconds: f64) {
    let end = t + seconds;
    while t < end { drive::idle(sh, g, tick()); }
}

fn focus(g: gui::Gui&) -> const u8[:] {
    if g.focus == panel::EYE_ID { return "next"; }
    if g.focus == panel::BOARD_ID { return "the board"; }
    return if g.focus == 0 { "none" } else { "another control" };
}

// Enter on square bit `sq` of the board on screen: the cursor put there, then Enter.
fn enter_on(sh: shell::Shell&, g: gui::Gui&, sq: i64) {
    let l = sh.out.layout;
    let v .= rules::VARIANTS[shell::board_on_screen(sh).variant];
    let p = drive::at(l, drive::name(v, sq));
    let cx = floor((p.x - l.inner.x) / l.inner.w) as i64;
    let cr = floor((p.y - l.inner.y) / l.inner.w) as i64;
    g.cell = cr * l.n + cx;
    drive::key(sh, g, gui::STEP_NONE, true, tick());
}

// Move m played by Enter on its piece, each stop, and its end.
fn play_keys(sh: shell::Shell&, g: gui::Gui&, m: rules::Way) {
    enter_on(sh, g, m.from);
    for p in m.path {
        guard p != m.to && p != m.from else { continue; }
        enter_on(sh, g, p);
        settle(sh, g, 0.6);
    }
    enter_on(sh, g, m.to);
    settle(sh, g, 1.5);
}

// The board's legal move from `from` to `to`.
fn find(b: board::Board&, from: const u8[:], to: const u8[:]) -> rules::Way {
    let v .= rules::VARIANTS[b.variant];
    for m in b.moves {
        let w = rules::way_of(b.pos, m);
        if drive::name(v, w.from) == from && drive::name(v, w.to) == to { return w; }
    }
    print("  no move ", from, "-", to);
    return rules::way_of(b.pos, b.moves[0]);
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    var g = gui::Gui {};
    drive::size = float2 { 1280.0, 800.0 };
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    var sh = shell::new(rules::INTERNATIONAL);
    sh.prefs.first_start_done = true;
    sh.prefs.board = settings::FLAT;
    shell::apply_prefs(sh);
    drive::idle(sh, g, tick());

    // How to play's second step, a capture, by the keys.
    sh.prefs.learned[rules::INTERNATIONAL] = 1;
    shell::open_how_to_play(sh, shell::LEARN, tick());
    settle(sh, g, 1.0);
    let ls .= sh.lesson;
    drive::key(sh, g, gui::STEP_DOWN, false, tick());
    print("How to play, step ", ls.step + 1, ": the first arrow focuses ", focus(g));
    play_keys(sh, g, rules::way_of(ls.b.pos, ls.b.moves[0]));
    print("  played by Enter: played ", ls.state == tutorial::PLAYED, ", focus on ", focus(g));
    drive::key(sh, g, gui::STEP_NONE, true, tick());
    settle(sh, g, 0.5);
    print("  Enter: step ", ls.step + 1);
    // By taps, nothing focused.
    let m = rules::way_of(ls.b.pos, ls.b.moves[0]);
    let v .= rules::VARIANTS[ls.b.variant];
    drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, m.from)), tick());
    drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, m.to)), tick());
    settle(sh, g, 1.5);
    print("  step ", ls.step + 1, " played by taps: played ", ls.state == tutorial::PLAYED, ", focus on ", focus(g));

    // First steps' Walk, its first level, by the keys: c1 to f4.
    shell::go_to(sh, shell::LEARN, tick());
    settle(sh, g, 1.0);
    first_steps::open(sh.first, first_steps::WALK, 0, sh.prefs.variant);
    shell::go_to(sh, shell::FIRST_STEPS, tick());
    settle(sh, g, 1.0);
    let r .= sh.first;
    drive::key(sh, g, gui::STEP_DOWN, false, tick());
    print("First steps, Walk ", r.level + 1, ": the first arrow focuses ", focus(g));
    for w in [["c1", "d2"], ["d2", "e3"], ["e3", "f4"]] { play_keys(sh, g, find(r.b, w[0], w[1])); }
    print("  walked by Enter: done ", r.state == first_steps::DONE, ", focus on ", focus(g));
    drive::key(sh, g, gui::STEP_NONE, true, tick());
    settle(sh, g, 0.5);
    print("  Enter: level ", r.level + 1);
}
