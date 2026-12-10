// Catch the king (rules::catch_start) is won for the kings, and the computer catches it.
// On 8×8 the solved table (ai/three_kings.goose) values each draughts' start, a win for
// the kings well within the fifteen kings' moves the count allows; on 10×10 a deep search
// proves the kings' win. Then the computer plays it: hard's kings against each level's
// lone king, and each level against itself, two seeds each, printing each game's end, 1
// for the kings' win, 0 for a draw by the count, -1 for the lone king's, over its plies.
import std;
import rules from "../../src/rules";
import ai from "../../src/ai";

let DRAUGHTS = [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN];
let MAX_PLIES = 200;

// Plays one game from the row's start, white at skill `kings`, black at `lone`: 1 white
// won, 0 drawn, -1 black won, and its plies.
fn game(e: ai::Engine&, row: u8, kings: i64, lone: i64, seed: u64) -> i64, i64 {
    var p = rules::start(row);
    var past = rules::Past { draw: rules::draw_start(p), before: [] };
    var moves: rules::Moves = [];
    for ply in MAX_PLIES {
        rules::generate(p, moves);
        let r = rules::result(p, moves.len);
        if r != rules::GOING { return if (r == rules::WON) == (p.side == rules::WHITE) { 1 } else { -1 }, ply; }
        if rules::draw_reason(past.draw, p) != rules::NO_DRAW { return 0, ply; }
        let skill = if p.side == rules::WHITE { kings } else { lone };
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
        let row = rules::row_of(d as u8, rules::CATCH_KING);
        let p = rules::start(row);
        if rules::VARIANTS[row].size == 8 {
            let r, plies = three_kings::value(p);
            var won = 0;
            var lost = 0;
            var drawn = 0;
            for b in three_kings::solved {
                if b == 0 { drawn += 1; } else if b & 128 != 0 { won += 1; } else { lost += 1; }
            }
            print(rules::VARIANT_NAMES[d], " ", rules::fen(p), ": solved, ", if r > 0 { "won" } else if r < 0 { "lost" } else { "drawn" },
                  " in ", plies, " plies; table ", won, " won, ", lost, " lost, ", drawn, " drawn or empty");
        } else {
            e.node_limit = 2000000;
            e.overlooks = 0;
            e.gifts = false;
            ai::think(e, p, 100, 1);
            let s, searched = ai::search_score(e);
            e.node_limit = ai::NODE_LIMIT;
            if s > ai::WON { print(rules::VARIANT_NAMES[d], " ", rules::fen(p), ": searched, won in ", ai::WIN - s, " plies"); }
            else { print(rules::VARIANT_NAMES[d], " ", rules::fen(p), ": searched, not proven (", s, ")"); }
        }
        for level in ai::LEVELS {
            var text: u8[>..] = [];
            for seed: u64 in 1..3 {
                let r, n = game(e, row, ai::mini_skill(ai::level_skill(ai::HARD), row), ai::mini_skill(ai::level_skill(level), row), seed * 1000);
                format(text, " ", r, "/", n);
            }
            var own: u8[>..] = [];
            for seed: u64 in 1..3 {
                let r, n = game(e, row, ai::mini_skill(ai::level_skill(level), row), ai::mini_skill(ai::level_skill(level), row), seed * 1000);
                format(own, " ", r, "/", n);
            }
            print("  hard's kings against level ", level, ":", text, "; level ", level, " against itself:", own);
        }
    }
}
