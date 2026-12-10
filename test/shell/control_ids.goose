// No two controls a frame offers share a widget id: gui keeps a press, the keys' focus,
// and Enter by the id, so two controls of one id act as one (the draw tile once shared
// the 3D board's zoom button's, and one Enter agreed a draw and zoomed). Each screen
// with the most at once, on the 3D board where it has one, at the tablet's landscape and
// portrait: home and settings, a friend's game with a king each (the draw tile) with the
// lookout's eye and the moves panel, a game against the computer, and a puzzle. Prints
// each frame's controls and any id two of them share.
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

var t: f64 = 0.0;
fn tick() -> f64 {
    t += 0.1;
    return t;
}

// A shell on the 3D board with the lookout on.
fn raised(variant: u8) -> shell::Shell {
    var sh = shell::new(variant);
    sh.prefs.board = settings::RAISED;
    sh.prefs.lookout = true;
    shell::apply_prefs(sh);
    return sh;
}

// The last frame's controls: how many, and every id two of them share.
fn check(g: gui::Gui&, what: const u8[:]) {
    var shared: u8[>..] = [];
    for s, i in g.spots {
        for j in i {
            if g.spots[j].id == s.id { format(shared, " ", s.id); }
        }
    }
    let verdict: u8[>..] = if shared.len == 0 { str("none share an id") } else { str("WRONG, shared:", shared[..]) };
    print("  ", what, ": ", g.spots.len, " controls, ", verdict);
}

fn idle(sh: shell::Shell&, g: gui::Gui&, seconds: f64) {
    let end = t + seconds;
    while t < end { drive::idle(sh, g, tick()); }
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    let sizes = [float2 { 1280.0, 800.0 }, float2 { 800.0, 1280.0 }];
    let names = ["landscape", "portrait"];
    let kings, ok = rules::parse_fen("W:WK46,K28:BK5", rules::INTERNATIONAL);
    assert(ok);
    for size, k in sizes {
        drive::size = size;
        var g = gui::Gui {};
        g.scale = gui::scale_of(size.x, size.y);
        gui::test_faces(g);
        print(names[k], ":");
        var sh = raised(rules::INTERNATIONAL);
        idle(sh, g, 0.5);
        check(g, "home");
        sh.screen = shell::SETTINGS;
        idle(sh, g, 0.5);
        check(g, "settings");

        // A friend's game, a king each: the draw tile, the eye, the camera's buttons.
        var fr = raised(rules::INTERNATIONAL);
        fr.prefs.friend = true;
        shell::play(fr, tick());
        idle(fr, g, 1.0);
        board::set(fr.game.b, kings);
        fr.game.turn = kings.side;
        idle(fr, g, 1.0);
        print("  the draw tile ", game::draw_tile(fr.game) == game::DRAW_TILE_ON);
        check(g, "a friend's game");

        // Against the computer, the child to move.
        var cp = raised(rules::INTERNATIONAL);
        cp.prefs.friend = false;
        shell::play(cp, tick());
        idle(cp, g, 1.0);
        check(g, "against the computer");

        // A puzzle.
        var pz = raised(rules::INTERNATIONAL);
        shell::play_puzzle(pz, 0);
        idle(pz, g, 1.0);
        check(g, "a puzzle");
    }
}
