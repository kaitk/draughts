// The mini-games' rows of rules::VARIANTS and their goals (rules::result), headless: each
// game's start in every draughts; Race to king won by the first king, a Russian man
// crowned mid-capture winning, an International man that only passes the far row not; a
// side left with no move losing a race; Give-away won by the side with no move left,
// pieces given or blocked; King's chase's man home coming off the board and counted, the
// king taking a man, and its ends: no man left, the king taken (the men left scoring), the
// king blocked, the men blocked (the men left the king's); its draw counts off; Fewer
// men's starts. The next set: Hare and hounds' hare first, no captures, hounds stepping
// forward and never crowned, the hare winning on the hounds' first row, blocked hare and
// blocked hounds losing, no draw counts; Mini draughts on 6×6, a man crowning on its sixth
// row; Catch the king's kings; Two ahead's side behind winning by a king, the side ahead
// by taking all. Positions are small, each made to show the one rule.
import std;
import rules from "../../src/rules";
import check from "../";

let DRAUGHTS = [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN];
let RESULTS = ["lost", "drawn", "won", "going on"];

fn said(r: i64) -> const u8[:] { RESULTS[r + 1] }

// The result of the position for its side to move.
fn result_of(p: rules::Position) -> i64 {
    var moves: rules::Moves = [];
    rules::generate(p, moves);
    return rules::result(p, moves.len);
}

// Plays the move from `from` to `to` (square numbers or names as the FEN writes them) and
// prints the position after it, its men home, and its result.
fn play(p: rules::Position, from: const u8[:], to: const u8[:]) -> rules::Position {
    let v .= rules::VARIANTS[p.variant];
    let a, ok_a = rules::parse_square(v, from);
    let b, ok_b = rules::parse_square(v, to);
    assert(ok_a && ok_b);
    var moves: rules::Moves = [];
    rules::generate(p, moves);
    for m in moves {
        guard m.from == a && m.to == b else { continue; }
        let q = rules::play(p, m);
        print("  ", from, "-", to, ": ", rules::fen(q), ", home ", q.home, ", ", said(result_of(q)));
        return q;
    }
    print("  no move ", from, "-", to);
    assert(false);
    return p;
}

fn main() {
    print("Starts:");
    for d in DRAUGHTS {
        let name = rules::VARIANT_NAMES[d];
        for goal in 1..rules::GOALS {
            let row = rules::row_of(d as u8, goal);
            let v .= rules::VARIANTS[row];
            let p = rules::start(row);
            print("  ", name, " goal ", goal, ": base ", v.base, ", ", rules::fen(p), ", ", said(result_of(p)));
        }
        for rows in 1..rules::FEWER_ROWS + 1 {
            let row = rules::fewer_row(d as u8, rows);
            let v .= rules::VARIANTS[row];
            print("  ", name, " fewer ", rows, ": base ", v.base, ", goal ", v.goal, ", ", rules::fen(rules::start(row)));
        }
        let small = rules::small_row(d as u8);
        let p = rules::start(small);
        print("  ", name, " mini draughts: base ", rules::VARIANTS[small].base, ", goal ", rules::VARIANTS[small].goal, ", ",
              rules::VARIANTS[small].size, "x", rules::VARIANTS[small].size, ", ", rules::fen(p), ", ", said(result_of(p)));
    }

    print("Race to king:");
    let race = rules::row_of(rules::BRAZILIAN, rules::KING_WINS);
    // A man steps onto the far row: black to move has lost.
    play(check::position(race, "W:Wc7:Bh8"), "c7", "b8");
    play(check::position(race, "W:Wc5:Bh8"), "c5", "d6");
    // Russian: a man crowned in the middle of a capture has made a king and wins.
    let rr = rules::row_of(rules::RUSSIAN, rules::KING_WINS);
    play(check::position(rr, "W:Wf6:Be7,c7,h2"), "f6", "b6");
    // International: a man that passes the far row in a capture and ends off it stays a man.
    let ri = rules::row_of(rules::INTERNATIONAL, rules::KING_WINS);
    play(check::position(ri, "W:Wb8:Bc9,e9,j2"), "b8", "f8");
    // A side left with no move loses, as ever: white's man on a1 is blocked.
    print("  white blocked: ", said(result_of(check::position(race, "W:Wa1:Bb2,c3"))));

    print("Give-away:");
    let give = rules::row_of(rules::RUSSIAN, rules::NO_MOVE_WINS);
    // White must take, giving its man; then white has no piece and no move: it wins.
    let g1 = play(check::position(give, "W:Wc3:Bd4,h8"), "c3", "e5");
    let g2 = play(g1, "h8", "g7");
    var gone = check::position(give, "W:Wa1:Bh8");
    gone.pieces[rules::WHITE] = 0;
    print("  white, pieces gone: ", said(result_of(gone)));
    print("  black blocked, to move: ", said(result_of(check::position(give, "B:Wb6,c5:Ba7"))));
    print("  draw counts as Russian's: base ", rules::VARIANTS[g2.variant].base);

    print("King's chase:");
    let chase = rules::row_of(rules::BRAZILIAN, rules::CHASE);
    let start = rules::start(chase);
    print("  start ", rules::fen(start), ", home ", start.home);
    // A man steps home: it comes off, counted.
    let c1 = play(check::position(chase, "W:Wc7,a1,c1,e1:BKh2"), "c7", "b8");
    var c2 = c1;
    c2.pieces[rules::WHITE] = 0;
    print("  no man left, one home: ", said(result_of(c2)), " for black");
    let s_men, s_king, s_over = rules::chase_score(c2, 0);
    print("  score ", s_men, ":", s_king, " over ", s_over);
    // The king takes a man: one taken.
    let c3 = play(check::position(chase, "B:Wc3,a1,e1,g1:BKa5"), "a5", "d2");
    let m3, k3, o3 = rules::chase_score(c3, 1);
    print("  after the take ", m3, ":", k3, " over ", o3);
    // A man takes the king: the three men left score for the men.
    let c4 = play(check::position(chase, "W:Wc3,a1,e1,g1:BKd4"), "c3", "e5");
    let m4, k4, o4 = rules::chase_score(c4, 0);
    print("  king taken ", m4, ":", k4, " over ", o4);
    // The king blocked in the corner, to move: the men left score.
    print("  king blocked: ", said(result_of(check::position(chase, "B:Wb2,c3,e1,g1:BKa1"))));
    // Were the men to move with none left (one king can hardly block them all, so given
    // here as no moves): the men left are the king's.
    let stuck = check::position(chase, "W:Wc3,a1:BKh8");
    let mb, kb, ob = rules::chase_score(stuck, 0);
    print("  men with no move: ", mb, ":", kb, " over ", ob);
    // Even, two each: drawn.
    var even = check::position(chase, "B:Wa1,c1:BKh8");
    even.home = 2;
    even.pieces[rules::WHITE] = 0;
    print("  two home, two taken: ", said(result_of(even)));
    // No draw count runs, though Russian's main road would count a lone king against three.
    let road = check::position(rules::row_of(rules::RUSSIAN, rules::CHASE), "B:Wc1,e3,g1:BKa1");
    var d = rules::draw_start(road);
    d.road = 10;
    print("  Russian main road: drawn ", rules::draw_reason(d, road), ", countdown ", rules::countdown(d, road).kind);

    print("Hare and hounds:");
    let hare = rules::row_of(rules::BRAZILIAN, rules::HARE);
    let hs = rules::start(hare);
    var hm: rules::Moves = [];
    rules::generate(hs, hm);
    print("  start ", rules::fen(hs), ", the hare first: ", hm.len, " moves");
    // Nobody takes: the hare beside a hound with the square behind it empty steps on.
    let h1 = check::position(hare, "W:WKe5:Bf6,h8,d8,b8");
    rules::generate(h1, hm);
    var takes = 0;
    for m in hm { if m.captured != 0 { takes += 1; } }
    print("  hare beside a hound: ", hm.len, " moves, ", takes, " taking");
    // A hound steps forward only, and on the far row stays a man.
    let h2 = check::position(hare, "B:WKa7:Bf2,h8,d8,b8");
    rules::generate(h2, hm);
    print("  hounds' moves: ", hm.len);
    play(h2, "f2", "e1");
    // The hare on the hounds' first row has won.
    play(check::position(hare, "W:WKe7:Bh6,f6,d6,b6"), "e7", "f8");
    // The hare left no move has lost; so have hounds left none.
    print("  hare blocked: ", said(result_of(check::position(hare, "W:WKa1:Bb2,h8,f8,d8"))));
    print("  hounds blocked: ", said(result_of(check::position(hare, "B:WKf6:Bg1,e1,c1,a1"))));
    // No draw count runs, though only the hare, a king, moves among the counts' pieces.
    let hd = check::position(hare, "W:WKe5:Bh8,f8,d8,b8");
    var hdc = rules::draw_start(hd);
    hdc.seen = 3;
    print("  drawn ", rules::draw_reason(hdc, hd));
    for d in DRAUGHTS { print("  ", rules::VARIANT_NAMES[d], ": ", rules::fen(rules::start(rules::row_of(d as u8, rules::HARE)))); }

    print("Mini draughts:");
    // A man on the sixth row is crowned; Russian crowns in the middle of a capture.
    let small = rules::small_row(rules::BRAZILIAN);
    play(check::position(small, "W:Wc5:Bf2"), "c5", "d6");
    play(check::position(rules::small_row(rules::RUSSIAN), "W:Wb4:Bc5,e5,b2"), "b4", "f4");

    print("Two ahead:");
    let two = rules::row_of(rules::RUSSIAN, rules::TWO_AHEAD);
    // The side behind makes a king: it has won.
    play(check::position(two, "B:Wa1,c1,g1:Bd2"), "d2", "e1");
    // The side ahead takes the last piece: the side behind, with no move, has lost.
    play(check::position(two, "W:Wc3,a1,e1:Bd4"), "c3", "e5");
    // The side ahead crowning wins nothing yet.
    play(check::position(two, "W:Wc7,a1,e1:Bd4"), "c7", "d8");
}
