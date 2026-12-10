// King's chase: a man that takes the king and lands on the far row lifts off the board
// over its last hop and is gone, never crowned, through the hop and the captured king's
// fade after it (board::FADE). In a Russian game the same capture crowns the man from
// the stop where it reaches the far row, and it stays crowned once there.
import std;
import vec;
import math;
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

// The moving piece (drawn last) at `t` seconds into the move: crowned or not, and its
// opacity.
fn show(b: board::Board&, l: board::Layout, since: f64, t: f64) {
    board::update(b, since + t);
    board::build_frame_pieces(b, l, since + t);
    let p = b.pieces[b.pieces.len - 1];
    let crowned = p.look.y == board::CROWN;
    print(t, ": ", if crowned { "crowned" } else { "a man" }, ", opacity ", round(p.look.w * 100.0) / 100.0);
}

fn play(variant: u8, fen: const u8[:], from: const u8[:], to: const u8[:]) {
    let l = panel::corners_in(float4 { 0.0, 0.0, 1280.0, 800.0 }, 8, 1.0).board;
    var b = board::new(variant);
    let p, ok = rules::parse_fen(fen, variant);
    assert(ok);
    board::set(b, p);
    board::build_frame_pieces(b, l, 0.0);
    board::press(b, l, drive::at(l, from), 0.0);
    board::release(b, l, drive::at(l, from), 0.0);
    board::press(b, l, drive::at(l, to), 0.0);
    board::release(b, l, drive::at(l, to), 0.0);
    assert(b.moving);
    let since = b.since;
    for t in [0.1, 0.19, 0.21, 0.3] { show(b, l, since, t); }
}

fn main() {
    strings::use(strings::EN);
    print("King's chase, b6 takes the king on c7 and lands on d8, home:");
    play(rules::row_of(rules::RUSSIAN, rules::CHASE), "W:Wb6:BKc7", "b6", "d8");
    print("Russian, the same capture crowns:");
    play(rules::RUSSIAN, "W:Wb6:BKc7", "b6", "d8");
}
