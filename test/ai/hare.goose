// Hare and hounds solved (ai/hare.goose) and the computer's levels at it. From every
// hare's start on the far row, the hare moving first, the hounds win with best play; the
// table's positions are counted. Then the computer plays it: its hounds at each level's
// starting skill as a mini-game plays it (ai::mini_skill) against the solved hare (the
// hare's best move, a win the fastest and a loss the slowest), and against the computer's
// hare at each level, ten seeds each, printing the hounds' wins: hard's hounds, reading
// the table only near the end, beat every computer hare and slip now and then against the
// solved one, as every level must be beatable; the easier levels' slip far more.
import std;
import rules from "../../src/rules";
import ai from "../../src/ai";

let SEEDS = 10;

// The solved best move in p.
fn best(p: rules::Position) -> rules::Move {
    var moves: rules::Moves = [];
    rules::generate(p, moves);
    var chosen = 0;
    var most = -1000;
    for m, i in moves {
        let q = rules::play(p, m);
        let win, plies = hare::value(q);
        let v = if win { plies - 200 } else { 200 - plies };
        if v > most {
            most = v;
            chosen = i;
        }
    }
    return moves[chosen];
}

// Whether the hounds win the game from the start, black at skill `hounds` and white at
// `hare`, -1 for the solved moves.
fn hounds_win(e: ai::Engine&, row: u8, hounds: i64, hare: i64, seed: u64) -> bool {
    var p = rules::start(row);
    var moves: rules::Moves = [];
    var n = seed;
    while true {
        rules::generate(p, moves);
        let r = rules::result(p, moves.len);
        if r != rules::GOING { return (r == rules::WON) == (p.side == rules::BLACK); }
        let skill = if p.side == rules::BLACK { hounds } else { hare };
        let m = if skill < 0 { best(p) } else { ai::think(e, p, skill, n) };
        p = rules::play(p, m);
        n += 1;
    }
    return false;
}

fn main() {
    let row = rules::row_of(rules::BRAZILIAN, rules::HARE);
    let v .= rules::VARIANTS[row];
    for x in [6, 4, 2, 0] {
        var p = rules::start(row);
        p.pieces[rules::WHITE] = rules::bit(rules::bit_at(v, x, 0));
        p.kings = p.pieces[rules::WHITE];
        let win, plies = hare::value(p);
        var t: u8[>..] = [];
        rules::format_fen(t, p);
        print(t, ": the hare ", if win { "wins" } else { "loses" }, " in ", plies, " plies");
    }
    var n = 0;
    for b in hare::solved { if b != 0 { n += 1; } }
    print("positions solved: ", n);
    var e = ai::Engine { .. };
    ai::init(e);
    for hounds in ai::LEVELS {
        var t: u8[>..] = [];
        for hare in -1..ai::LEVELS {
            var won = 0;
            for seed: u64 in 1..SEEDS + 1 {
                if hounds_win(e, row, ai::mini_skill(ai::level_skill(hounds), row), if hare < 0 { -1 } else { ai::mini_skill(ai::level_skill(hare), row) }, seed * 1000) { won += 1; }
            }
            if hare < 0 { format(t, "  solved ", won, "/", SEEDS); }
            else { format(t, "  level ", hare, " ", won, "/", SEEDS); }
        }
        print("hounds at level ", hounds, " win against the hare:", t);
    }
}
