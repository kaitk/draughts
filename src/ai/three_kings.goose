// Kings against a lone king on 8×8 solved whole (docs/architecture/ai.md, "Mini-games"),
// for Catch the king: every position of one to three white kings against one black king
// is a win for its side to move in a number of plies, a loss, or a draw, and the
// evaluation of Catch the king's 8×8 rows is that value, so the search catches the king
// the shortest way, as Petrov's triangle does, and holds out longest as the lone king.
//
// Retrograde, from the ends back, one count of kings after another: a position whose side
// to move has no move is lost; one where it must take is worth what its captures lead to,
// in the table of fewer kings (or the game's end); a position before a lost one is won,
// and one is lost once all its moves lead to won ones; what is never decided is a draw.
// Kings' moves go both ways, so a position's predecessors are found by moving its pieces
// again, and positions are decided in order of their plies. The table is indexed by the
// white kings' squares (a combination of the 32), the black king's square, and the side to
// move: (32 + 496 + 4,960) × 32 × 2 bytes, made the first time such a position is valued,
// in each thread that values one, in about 350,000 positions' moves, again where another
// draughts' row is valued: Brazilian's lone king must take the most, Russian's may not.
namespace three_kings;
import std;
import rules from "../rules";

let SQUARES = 32;           // dark squares of the 8×8 board
let KINGS = 3;              // the most white kings
let COMBOS = 32 + 496 + 4960;   // 32 choose 1, 2 and 3
let SIZE = COMBOS * SQUARES * 2;
let WIN_BIT = 128;          // a value's bit for a win, under it the plies to the end, plus one
let HELD = 255;             // `left` for a position decided at once, or drawn by its captures

// The values: 0 for a draw (or not yet known while solving), else WIN_BIT for a win of
// the side to move plus one more than the plies to the end.
var solved: u8[SIZE];
// For each position not decided at once, its moves not yet known to lose; HELD for one
// decided by its captures or its having none.
var left: u8[SIZE];
// The positions decided by moves from the same count of kings, in the order found, and
// those decided at once by captures, by plies (`first`).
var queue:      i32[SIZE];
var first:      i32[SIZE];
var solved_for: i64 = -1;   // the draughts solved (Variant.base), -1 for none yet

// Each bit's square, 0..31 in bit order, or -1 off the board; each square's bit; n
// choose k for k up to KINGS; where each count of kings' combinations start; and each
// combination's squares as bits.
struct Index {
    square: i64[64],
    bit:    i64[SQUARES],
    choose: i64[SQUARES * (KINGS + 1)],
    start:  i64[KINGS + 2],
    kings:  u64[COMBOS],
}

fn make_index() -> Index {
    var ix = Index { square: [-1; 64], bit: [0; SQUARES], choose: [0; SQUARES * (KINGS + 1)], start: [0; KINGS + 2],
                     kings: [0; COMBOS] };
    let v .= rules::VARIANTS[rules::row_of(rules::RUSSIAN, rules::CATCH_KING)];
    var n = 0;
    for b in 64 {
        guard rules::on_board(v, b) else { continue; }
        ix.square[b] = n;
        ix.bit[n] = b;
        n += 1;
    }
    for i in SQUARES {
        ix.choose[i * (KINGS + 1)] = 1;
        for k in 1..KINGS + 1 {
            ix.choose[i * (KINGS + 1) + k] = if i == 0 { 0 } else { ix.choose[(i - 1) * (KINGS + 1) + k - 1] + ix.choose[(i - 1) * (KINGS + 1) + k] };
        }
    }
    // 32 choose k is (31 choose k) + (31 choose k - 1).
    for k in 1..KINGS + 1 {
        ix.start[k + 1] = ix.start[k] + ix.choose[31 * (KINGS + 1) + k] + ix.choose[31 * (KINGS + 1) + k - 1];
    }
    // Every set of one to three squares, at its place.
    for a in SQUARES {
        ix.kings[combo_of(ix, rules::bit(ix.bit[a]))] = rules::bit(ix.bit[a]);
        for b in a + 1..SQUARES {
            let two = rules::bit(ix.bit[a]) | rules::bit(ix.bit[b]);
            ix.kings[combo_of(ix, two)] = two;
            for c in b + 1..SQUARES {
                let three = two | rules::bit(ix.bit[c]);
                ix.kings[combo_of(ix, three)] = three;
            }
        }
    }
    return ix;
}

// The place of the set of kings `kings` among all the combinations: its count's start and
// its squares in the combinatorial number system.
fn combo_of(ix: Index&, kings: u64) -> i64 {
    var combo = ix.start[popcount(kings)];
    var k = 1;
    var x = kings;
    while x != 0 {
        combo += ix.choose[ix.square[ctz(x)] * (KINGS + 1) + k];
        x &= x - 1;
        k += 1;
    }
    return combo;
}

let INDEX = make_index();

fn place(kings: u64, lone: u64, side: i64) -> i64 {
    return (combo_of(INDEX, kings) * SQUARES + INDEX.square[ctz(lone)]) * 2 + side;
}

// Whether p is one the table holds: one to three white kings against one black king on an
// 8×8 Catch the king row.
fn holds(p: rules::Position&) -> bool {
    let v .= rules::VARIANTS[p.variant];
    guard v.goal == rules::CATCH_KING && v.size == 8 else { return false; }
    let w = p.pieces[rules::WHITE];
    let b = p.pieces[rules::BLACK];
    let n = popcount(w);
    return n >= 1 && n <= KINGS && popcount(b) == 1 && (w | b) & ~p.kings == 0;
}

// The value of p, which the table holds (holds): whether the side to move wins, loses or
// draws (1, -1, 0), and in how many plies the game ends with best play, the winner taking
// the fewest and the loser the most.
fn value(p: rules::Position&) -> i64, i64 {
    if solved_for != rules::VARIANTS[p.variant].base { solve(p.variant); }
    return value_at(place(p.pieces[rules::WHITE], p.pieces[rules::BLACK], p.side));
}

fn value_at(at: i64) -> i64, i64 {
    let found = solved[at] as i64;
    guard found != 0 else { return 0, 0; }
    return if found & WIN_BIT != 0 { 1 } else { -1 }, (found & (WIN_BIT - 1)) - 1;
}

// The value of q, a position after a capture, for its side to move: lost where it has no
// piece left, else the table's.
fn after_capture(q: rules::Position) -> i64, i64 {
    guard q.pieces[q.side] != 0 else { return -1, 0; }
    return value_at(place(q.pieces[rules::WHITE], q.pieces[rules::BLACK], q.side));
}

fn encode(r: i64, plies: i64) -> u8 { ((if r > 0 { WIN_BIT } else { 0 }) + plies + 1) as u8 }

// Solves every position on `row`'s board under its draughts' rules.
fn solve(row: u8) {
    for &x in solved { x = 0; }
    for n in 1..KINGS + 1 { solve_kings(row, n); }
    solved_for = rules::VARIANTS[row].base;
}

// Solves the positions of n white kings, those of fewer being solved.
fn solve_kings(row: u8, n: i64) {
    let v .= rules::VARIANTS[row];
    var moves: rules::Moves = [];
    var count = 0;
    var at_once = 0;
    // The positions decided at once, then sorted by plies into `first`.
    var plies_seen: i64[WIN_BIT] = [0; WIN_BIT];
    for combo in INDEX.start[n]..INDEX.start[n + 1] {
        let kings = INDEX.kings[combo];
        for s in SQUARES {
            let lone = rules::bit(INDEX.bit[s]);
            guard kings & lone == 0 else { continue; }
            for side in 2 {
                let at = (combo * SQUARES + s) * 2 + side;
                let p = rules::Position { pieces: [kings, lone], kings: kings | lone, side: side as u8, variant: row };
                rules::generate(p, moves);
                if moves.len > 0 && moves[0].captured == 0 {
                    left[at] = moves.len as u8;
                    continue;
                }
                // No move, or captures, all into positions known: the best of them.
                left[at] = HELD;
                var r = -1;
                var plies = 0;
                for m in moves {
                    let cr, cp = after_capture(rules::play(p, m));
                    let mine = -cr;
                    if mine > r || (mine == r && ((r > 0 && cp + 1 < plies) || (r < 0 && cp + 1 > plies))) {
                        r = mine;
                        plies = cp + 1;
                    }
                }
                guard r != 0 else { continue; }
                solved[at] = encode(r, plies);
                first[at_once] = at as i32;
                at_once += 1;
                plies_seen[plies] += 1;
            }
        }
    }
    // Those decided at once, by plies, so the walk below meets every position in order of
    // its plies, merging them with those it decides.
    var from: i64[WIN_BIT] = [0; WIN_BIT];
    for i in 1..WIN_BIT { from[i] = from[i - 1] + plies_seen[i - 1]; }
    for i in at_once {
        let _, pl = value_at(first[i]);
        queue[from[pl]] = first[i];
        from[pl] += 1;
    }
    for i in at_once { first[i] = queue[i]; }
    var head = 0;
    var next = 0;
    while head < count || next < at_once {
        var at: i64 = 0;
        if head >= count {
            at = first[next];
            next += 1;
        } else if next >= at_once {
            at = queue[head];
            head += 1;
        } else {
            let _, a = value_at(queue[head]);
            let _, b = value_at(first[next]);
            if a <= b {
                at = queue[head];
                head += 1;
            } else {
                at = first[next];
                next += 1;
            }
        }
        let r, plies = value_at(at);
        let side = at % 2;
        let s = (at / 2) % SQUARES;
        let kings = INDEX.kings[at / (2 * SQUARES)];
        let lone = rules::bit(INDEX.bit[s]);
        let empty = v.mask & ~(kings | lone);
        // The other side's pieces moved back: a position before this one.
        let movers = if side == rules::BLACK { kings } else { lone };
        var x = movers;
        while x != 0 {
            let t = ctz(x);
            x &= x - 1;
            for d in 4 {
                var f = t + v.delta[d];
                while rules::on_board(v, f) && empty & rules::bit(f) != 0 {
                    let moved = (movers & ~rules::bit(t)) | rules::bit(f);
                    let before = if side == rules::BLACK { place(moved, lone, rules::WHITE) } else { place(kings, moved, rules::BLACK) };
                    if solved[before] == 0 && left[before] != HELD {
                        // Before a loss is a win; before a win, one losing move fewer.
                        var decided = r < 0;
                        if !decided {
                            left[before] -= 1;
                            decided = left[before] == 0;
                        }
                        if decided {
                            solved[before] = encode(if r < 0 { 1 } else { -1 }, plies + 1);
                            queue[count] = before as i32;
                            count += 1;
                        }
                    }
                    f += v.delta[d];
                }
            }
        }
    }
}
