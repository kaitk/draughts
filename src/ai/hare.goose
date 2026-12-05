// Hare and hounds solved whole (docs/architecture/ai.md, "Mini-games"): every position
// reached is worth a win or a loss for its side to move, in a number of plies, and the
// evaluation of a Hare and hounds row is that value, so the search plays the solved moves
// and its levels' margins let the easy hounds slip.
//
// The game can't go round: the hounds only step forward, and they move every other ply,
// so a depth-first walk with a table of the values found ends after at most 57 plies.
// The table (`solved`) is indexed by the hounds' four squares (a combination of the 32),
// the hare's square, and the side to move: 35,960 × 32 × 2 bytes, filled as Hare and
// hounds positions are valued, in each thread that values them.
namespace hare;
import std;
import rules from "../rules";

let SQUARES = 32;           // dark squares of the 8×8 board
let HOUNDS = 4;
let COMBOS = 35960;         // 32 choose 4
let SIZE = COMBOS * SQUARES * 2;
let WIN_BIT = 128;          // a value's bit for a win, under it the plies to the end

// The values found, 0 for none yet: WIN_BIT for a win of the side to move, plus one more
// than the plies to the game's end.
var solved: u8[SIZE];

// Each bit's square, 0..31 in bit order, or -1 off the board, and n choose k for k up to
// HOUNDS: the same for every Hare and hounds row, all on 8×8.
struct Index { square: i64[64], choose: i64[SQUARES * (HOUNDS + 1)] }

fn make_index() -> Index {
    var ix = Index { square: [-1; 64], choose: [0; SQUARES * (HOUNDS + 1)] };
    let v .= rules::VARIANTS[rules::row_of(rules::BRAZILIAN, rules::HARE)];
    var n = 0;
    for b in 64 {
        guard rules::on_board(v, b) else { continue; }
        ix.square[b] = n;
        n += 1;
    }
    for i in SQUARES {
        ix.choose[i * (HOUNDS + 1)] = 1;
        for k in 1..HOUNDS + 1 {
            ix.choose[i * (HOUNDS + 1) + k] = if i == 0 { 0 } else { ix.choose[(i - 1) * (HOUNDS + 1) + k - 1] + ix.choose[(i - 1) * (HOUNDS + 1) + k] };
        }
    }
    return ix;
}

let INDEX = make_index();

// A position's place in the table: its hounds' squares in the combinatorial number system.
fn place(hounds: u64, hare: u64, side: i64) -> i64 {
    var combo = 0;
    var k = 1;
    var x = hounds;
    while x != 0 {
        let s = INDEX.square[ctz(x)];
        x &= x - 1;
        combo += INDEX.choose[s * (HOUNDS + 1) + k];
        k += 1;
    }
    return (combo * SQUARES + INDEX.square[ctz(hare)]) * 2 + side;
}

// The value of p for its side to move: whether it wins, and in how many plies the game
// ends with best play, the winner taking the fewest and the loser the most.
fn value(p: rules::Position&) -> bool, i64 {
    let v .= rules::VARIANTS[p.variant];
    let found = solve(v, p.pieces[rules::BLACK], p.pieces[rules::WHITE], p.side);
    return found & WIN_BIT != 0, (found & (WIN_BIT - 1)) - 1;
}

// The table's value of the position, found depth first where it isn't there yet. A
// position with other than four hounds and one hare (set up by hand) is valued as lost,
// which the search never reaches from a game. The hare is white, the hounds black, who
// step down the board.
recursive fn solve(v: rules::Variant&, hounds: u64, hare: u64, side: i64) -> i64 {
    guard popcount(hounds) == HOUNDS && popcount(hare) == 1 else { return 1; }
    let at = place(hounds, hare, side);
    if solved[at] != 0 { return solved[at]; }
    let empty = v.mask & ~(hounds | hare);
    // The hare on the hounds' first row has won: the hounds, to move, have lost.
    var win = false;
    var plies = 0;
    var moved = false;
    if hare & v.promotion[rules::WHITE] == 0 {
        if side == rules::WHITE {
            let from = ctz(hare);
            for d in 4 {
                let to = from + v.delta[d];
                guard rules::on_board(v, to) && empty & rules::bit(to) != 0 else { continue; }
                let w, n = after(solve(v, hounds, rules::bit(to), rules::BLACK), moved, win, plies);
                moved = true;
                win = w;
                plies = n;
            }
        } else {
            var x = hounds;
            while x != 0 {
                let from = ctz(x);
                x &= x - 1;
                for d in 2..4 {
                    let to = from + v.delta[d];
                    guard rules::on_board(v, to) && empty & rules::bit(to) != 0 else { continue; }
                    let w, n = after(solve(v, (hounds & ~rules::bit(from)) | rules::bit(to), hare, rules::WHITE), moved, win, plies);
                    moved = true;
                    win = w;
                    plies = n;
                }
            }
        }
    }
    let found = (if win { WIN_BIT } else { 0 }) + plies + 1;
    solved[at] = found as u8;
    return found;
}

// The best so far (`win` in `plies`, none before the first move) after a move to a
// position worth `child` to its side: a win the fastest, a loss the slowest.
fn after(child: i64, moved: bool, win: bool, plies: i64) -> bool, i64 {
    let w = child & WIN_BIT == 0;
    let n = child & (WIN_BIT - 1);
    guard moved else { return w, n; }
    if w && win { return true, min(n, plies); }
    if w { return true, n; }
    if win { return true, plies; }
    return false, max(n, plies);
}
