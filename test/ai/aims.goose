// The computer plays to each mini-game's goal (ai/eval.goose's evaluate, search's
// end_value): in positions where the goal changes the good move, every level's choice and
// what a deep search thinks of it, as test/ai/levels does for a game. Race to king: a man
// crowning wins at once. Give-away: giving a man away is good. King's chase: a man steps
// home; the king, to move, keeps the men from home. Hare and hounds: the hounds keep their
// line; the hare takes the gap. Mini draughts plays on 6×6. Catch the king on 8×8: the
// kings catch it by the solved way, the lone king holds out. Two ahead: the side behind
// crowns at once.
import std;
import rules from "../../src/rules";
import ai from "../../src/ai";
import check from "../";

fn move_text(p: rules::Position, m: rules::Move) -> u8[>..] {
    var t: u8[>..] = [];
    rules::format_move(t, p, m);
    return t;
}

fn score_text(v: i64) -> u8[>..] {
    if v > ai::WON { return str("wins in ", ai::WIN - v, " plies (", v, ")"); }
    if v < -ai::WON { return str("loses in ", ai::WIN + v, " plies (", v, ")"); }
    return str(v);
}

// Each level's move in p, with a deep search's score of it, for the side to move.
fn shot(e: ai::Engine&, row: u8, fen: const u8[:]) {
    let p = check::position(row, fen);
    var chosen: rules::Move[ai::LEVELS] = [rules::Move { .. }; ai::LEVELS];
    for level in ai::LEVELS { chosen[level] = ai::think(e, p, ai::mini_skill(ai::level_skill(level), row), 1); }
    ai::begin(e, p, 10, 14, 1000, 300000);
    while e.searching { ai::run(e, 1 << 30); }
    var best = -ai::INF;
    for i in e.root_count { best = max(best, e.score[i]); }
    print(fen, "  best ", score_text(best));
    for level in ai::LEVELS {
        let m = chosen[level];
        var score = 0;
        for i in e.root_count {
            let r = e.plies[0].moves[i];
            if r.from == m.from && r.to == m.to && r.captured == m.captured { score = e.score[i]; }
        }
        print("  level ", level, ": ", move_text(p, m), "  ", score_text(score));
    }
}

fn main() {
    var e = ai::Engine { .. };
    ai::init(e);
    print("Race to king:");
    // c7 crowns and wins at once.
    shot(e, rules::row_of(rules::BRAZILIAN, rules::KING_WINS), "W:Wc7,e3:Bh6,f6");
    // White's a5 is three steps from the far row, black's h4 three from its: white,
    // first, wins the race, whatever black does.
    shot(e, rules::row_of(rules::RUSSIAN, rules::KING_WINS), "W:Wa5,e1:Bh4,d8");
    print("Give-away:");
    // c3-d4 gives white's last man to e5, which must take it: white, left with nothing,
    // has won; c3-b4 gives nothing.
    shot(e, rules::row_of(rules::RUSSIAN, rules::NO_MOVE_WINS), "W:Wc3:Be5,h8");
    // International: 32-28 gives the last man to 23.
    shot(e, rules::row_of(rules::INTERNATIONAL, rules::NO_MOVE_WINS), "W:W32:B23,5");
    print("King's chase, the men:");
    // c7 steps home.
    shot(e, rules::row_of(rules::BRAZILIAN, rules::CHASE), "W:Wc7,a1,c1,e1:BKh2");
    print("King's chase, the king:");
    // b6 is two steps from home: the king keeps it from there.
    shot(e, rules::row_of(rules::BRAZILIAN, rules::CHASE), "B:Wb6,a1,c1,e1:BKh2");
    print("Hare and hounds, the hounds:");
    // g7-h6, g7-f6 and e7-f6 open a gap the hare runs through; the other four keep the
    // line and win.
    shot(e, rules::row_of(rules::BRAZILIAN, rules::HARE), "B:WKd4:Bg7,e7,d8,b8");
    print("Hare and hounds, the hare:");
    // The hounds left a gap: e5-d6 runs through it fastest, e5-d4 too, e5-f4 loses.
    shot(e, rules::row_of(rules::BRAZILIAN, rules::HARE), "W:WKe5:Bh6,f6,d8,b8");
    print("Mini draughts:");
    shot(e, rules::small_row(rules::RUSSIAN), "W:Wa1,c1,e1,b2,d2,f2:Ba5,c5,e5,b6,d6,f6");
    print("Catch the king, the kings:");
    // The start: three kings holding the main road catch the king in 21 plies.
    shot(e, rules::row_of(rules::RUSSIAN, rules::CATCH_KING), "W:WKa1,Kc1,Ke1:BKf8");
    print("Catch the king, the lone king:");
    shot(e, rules::row_of(rules::RUSSIAN, rules::CATCH_KING), "B:WKc3,Kc1,Ke1:BKf8");
    print("Two ahead, the side behind:");
    // f2 crowns on e1 or g1 and wins.
    shot(e, rules::row_of(rules::RUSSIAN, rules::TWO_AHEAD), "B:Wa3,c3,a1,c1,h4:Bf2,b6,d6");
}
