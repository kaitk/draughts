// King's chase's start is fair (rules::chase_start): the computer plays it against
// itself, at each level and at a deep search, from each draughts' start, and prints each
// game's score, men home against men taken. Tuned so neither side wins by force: with
// both sides at their best the games end level or split.
import std;
import rules from "../../src/rules";
import ai from "../../src/ai";

let DRAUGHTS = [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN];
let MAX_PLIES = 200;

// Plays one game from the row's start, white at skill `men`, black at `king`, and
// returns its score and plies.
fn game(e: ai::Engine&, row: u8, men: i64, king: i64, seed: u64) -> i64, i64, i64 {
    var p = rules::start(row);
    var moves: rules::Moves = [];
    for ply in MAX_PLIES {
        rules::generate(p, moves);
        if rules::result(p, moves.len) != rules::GOING {
            let m, k, over = rules::chase_score(p, moves.len);
            return m, k, ply;
        }
        let skill = if p.side == rules::WHITE { men } else { king };
        let m = ai::think(e, p, skill, seed + ply as u64);
        p = rules::play(p, m);
    }
    let m, k, over = rules::chase_score(p, 1);
    return m, k, MAX_PLIES;
}

fn main() {
    var e = ai::Engine { .. };
    ai::init(e);
    e.node_limit = 200000;
    for d in DRAUGHTS {
        let row = rules::row_of(d as u8, rules::CHASE);
        print(rules::VARIANT_NAMES[d], " ", rules::fen(rules::start(row)));
        for level in ai::LEVELS {
            let s = ai::mini_skill(ai::level_skill(level), row);
            var text: u8[>..] = [];
            for seed: u64 in 1..3 {
                let m, k, plies = game(e, row, s, s, seed * 1000);
                format(text, " ", m, ":", k, "/", plies);
            }
            print("  level ", level, " against itself:", text);
        }
        var text: u8[>..] = [];
        e.node_limit = ai::NODE_LIMIT;
        let m, k, plies = game(e, row, 100, 100, 1000);
        format(text, " ", m, ":", k, "/", plies);
        e.node_limit = 200000;
        print("  deep against itself:", text);
    }
}
