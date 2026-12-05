// Two ahead (rules::two_ahead_start): five men against three, the three to crown one of
// theirs before the five take them. The five win with best play: the computer plays it
// against itself at each level, three seeds each, on each draughts, printing each game's
// end, 1 for the five's win, 0 for a draw, -1 for the three's, over its plies. Hard's five
// win every game; the easier levels' let the three through now and then.
import std;
import rules from "../../src/rules";
import ai from "../../src/ai";

let DRAUGHTS = [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN];
let MAX_PLIES = 200;

fn game(e: ai::Engine&, row: u8, skill: i64, seed: u64) -> i64, i64 {
    var p = rules::start(row);
    var past = rules::Past { draw: rules::draw_start(p), before: [] };
    var moves: rules::Moves = [];
    for ply in MAX_PLIES {
        rules::generate(p, moves);
        let r = rules::result(p, moves.len);
        if r != rules::GOING { return if (r == rules::WON) == (p.side == rules::WHITE) { 1 } else { -1 }, ply; }
        if rules::draw_reason(past.draw, p) != rules::NO_DRAW { return 0, ply; }
        let m = ai::think_after(e, past, p, skill, seed + ply as u64);
        let q = rules::play(p, m);
        rules::pass(past, p, m, q);
        p = q;
    }
    return 0, MAX_PLIES;
}

fn main() {
    var e = ai::Engine { .. };
    ai::init(e);
    for d in DRAUGHTS {
        let row = rules::row_of(d as u8, rules::TWO_AHEAD);
        print(rules::VARIANT_NAMES[d], " ", rules::fen(rules::start(row)));
        for level in ai::LEVELS {
            var text: u8[>..] = [];
            for seed: u64 in 1..4 {
                let r, n = game(e, row, ai::mini_skill(ai::level_skill(level), row), seed * 1000);
                format(text, " ", r, "/", n);
            }
            print("  level ", level, " against itself:", text);
        }
    }
}
