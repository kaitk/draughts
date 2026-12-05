// What the computer player knows of a position without searching: its value to the
// side to move, in hundredths of a man, and its Zobrist key for the transposition
// table. Both are plain integer arithmetic over the bitboards, so a search gives the
// same result on every machine.
//
// The value: material (a man 100, a king 300 where kings fly, 150 where they step); men's
// advance, back row, and centre; a runaway man, one nothing can stop from crowning, worth
// most of a king; a king on the main road; a king with no empty square beside it less;
// and men spread over both wings (docs/architecture/ai.md, "Evaluation").
namespace ai;
import std;
import rules from "../rules";

let MAN = 100;
let ROWS = 10;      // the most rows a board has

// The terms of the evaluation for one variant, with the squares they count.
struct Weights {
    king:    i64,           // a king, in hundredths of a man
    back:    i64,           // a man still on its own back row, which keeps kings out
    center:  i64,           // a man on one of the central squares
    adv:     i64[ROWS],     // a man r rows up from its own back row
    run:     i64[ROWS],     // a runaway man, r rows from crowning: nothing can stop it
    road:    i64,           // a king on the long diagonal from a1, the main road
    stuck:   i64,           // a king with no empty square beside it, taken off
    balance: i64,           // per man more on one wing than the other, taken off
    rows:    u64[2 * ROWS], // side * ROWS + r: the squares r rows up from that side's back row
    middle:  u64,           // the central squares
    wing:    u64,           // the left half of the board, columns a to the middle
    diag:    u64,           // the main road
    front:   u64[2],        // the squares a runaway may stand on: the side's far half
    // side * 64 + bit: the squares ahead of a man there out to the far row, which a runaway
    // finds empty, and the two diagonally behind it, from which a man could take it.
    cone:   u64[2 * 64],
    behind: u64[2 * 64],
    near:   u64[64],        // the squares diagonally next to each
}

fn make_weights(variant: u8) -> Weights {
    let v .= rules::VARIANTS[variant];
    var w = Weights { king: if v.flying { 300 } else { 150 }, .. };
    // Men gain as they advance, more near the far row, where they are close to
    // crowning; the far row itself is never held by a man.
    if v.size == 6 {
        w.adv = [0, 2, 6, 11, 16, 0, 0, 0, 0, 0];
        w.back = 4;
    } else if v.size == 8 {
        w.adv = [0, 0, 2, 4, 7, 11, 16, 0, 0, 0];
        w.back = 4;
    } else {
        w.adv = [0, 0, 1, 2, 4, 6, 8, 11, 15, 0];
        w.back = 3;
    }
    w.center = 3;
    // A runaway is nearly a king: the king's worth over a man's, less as it has further
    // to go, which gives the other side's search more room to make it pay.
    for r in 1..ROWS { w.run[r] = (w.king - MAN) / (r + 1); }
    w.road = 10;
    w.stuck = 25;
    w.balance = 2;
    let lo = (v.size - 4) / 2;
    for b in 64 {
        guard rules::on_board(v, b) else { continue; }
        let y = v.y_of[b] as i64;
        let x = v.x_of[b] as i64;
        w.rows[y] |= rules::bit(b);
        w.rows[ROWS + v.size - 1 - y] |= rules::bit(b);
        if x >= lo && x < v.size - lo && y >= lo && y < v.size - lo { w.middle |= rules::bit(b); }
        if x < v.size / 2 { w.wing |= rules::bit(b); }
        if x == y { w.diag |= rules::bit(b); }
        if y >= v.size / 2 { w.front[rules::WHITE] |= rules::bit(b); }
        if y < v.size / 2 { w.front[rules::BLACK] |= rules::bit(b); }
        for d in 4 {
            let n = rules::bit_at(v, x + (if d % 2 == 0 { -1 } else { 1 }), y + (if d < 2 { 1 } else { -1 }));
            if n >= 0 { w.near[b] |= rules::bit(n); }
        }
        for c in 64 {
            guard rules::on_board(v, c) else { continue; }
            let dx = abs(v.x_of[c] - x);
            let dy = v.y_of[c] - y;
            if dy > 0 && dx <= dy { w.cone[rules::WHITE * 64 + b] |= rules::bit(c); }
            if dy < 0 && dx <= -dy { w.cone[rules::BLACK * 64 + b] |= rules::bit(c); }
            if dy == -1 && dx == 1 { w.behind[rules::WHITE * 64 + b] |= rules::bit(c); }
            if dy == 1 && dx == 1 { w.behind[rules::BLACK * 64 + b] |= rules::bit(c); }
        }
    }
    return w;
}

fn make_all_weights() -> Weights[rules::VARIANT_ROWS] {
    var t = [make_weights(0); rules::VARIANT_ROWS];
    for i in 1..rules::VARIANT_ROWS { t[i] = make_weights(i as u8); }
    return t;
}

let WEIGHTS: Weights[rules::VARIANT_ROWS] = make_all_weights();

// What side's pieces are worth to it, their material apart (`material`).
fn side_value(w: Weights&, p: rules::Position&, side: i64) -> i64 {
    let men = p.pieces[side] & ~p.kings;
    let kings = p.pieces[side] & p.kings;
    var v = w.back * popcount(men & w.rows[side * ROWS]);
    for r in 1..ROWS { v += w.adv[r] * popcount(men & w.rows[side * ROWS + r]); }
    v += w.center * popcount(men & w.middle);
    v -= w.balance * abs(2 * popcount(men & w.wing) - popcount(men));
    let occ = p.pieces[0] | p.pieces[1];
    let opp = p.pieces[1 - side];
    // Runaways: with no king of the other side's to catch it, a man in the far half whose
    // way ahead is empty and that no man behind it can take.
    if opp & p.kings == 0 {
        let size = rules::VARIANTS[p.variant].size;
        let back = rules::VARIANTS[p.variant].back_captures;
        var x = men & w.front[side];
        while x != 0 {
            let b = ctz(x);
            x &= x - 1;
            guard w.cone[side * 64 + b] & occ == 0 else { continue; }
            guard !back || w.behind[side * 64 + b] & opp == 0 else { continue; }
            let y = rules::VARIANTS[p.variant].y_of[b] as i64;
            v += w.run[if side == rules::WHITE { size - 1 - y } else { y }];
        }
    }
    var k = kings;
    while k != 0 {
        let b = ctz(k);
        k &= k - 1;
        if w.near[b] & ~occ == 0 { v -= w.stuck; }
    }
    v += w.road * popcount(kings & w.diag);
    return v;
}

// A side's men and kings at their worth.
fn material(w: Weights&, p: rules::Position&, side: i64) -> i64 {
    return MAN * popcount(p.pieces[side] & ~p.kings) + w.king * popcount(p.pieces[side] & p.kings);
}

// The value of p to the side to move, by its row's goal (docs/architecture/ai.md,
// "Mini-games"): a game's and Race to king's the same, its runaways near a win; Give-away's
// the material turned round, fewer pieces being better; King's chase's its score so far
// and the men's way home; Hare and hounds' its solved value (hare_value), and Catch the
// king's on 8×8 too (catch_value), where the end lies within `sight` plies: further off,
// what a level would see there without the table.
fn evaluate(p: rules::Position&, sight: i64 = SEE_ALL) -> i64 {
    let w .= WEIGHTS[p.variant];
    let goal = rules::VARIANTS[p.variant].goal;
    if goal == rules::HARE { return hare_value(p, sight); }
    if goal == rules::CATCH_KING && three_kings::holds(p) {
        let r, plies = three_kings::value(p);
        if r != 0 && plies <= sight { return r * (CATCH_WIN - CATCH_PLY * plies); }
        // A draw, or an end further off: the kings' places alone, well under any win seen.
        let s = side_value(w, p, rules::WHITE) - side_value(w, p, rules::BLACK);
        return if r == 0 { 0 } else if p.side == rules::WHITE { s } else { -s };
    }
    let s = match goal {
        rules::NO_MOVE_WINS => material(w, p, rules::BLACK) - material(w, p, rules::WHITE),
        rules::CHASE => chase_value(w, p),
        _ => material(w, p, rules::WHITE) - material(w, p, rules::BLACK) + side_value(w, p, rules::WHITE)
             - side_value(w, p, rules::BLACK),
    };
    return if p.side == rules::WHITE { s } else { -s };
}

// How far past its search a level reads a solved table by default: all of it (the tests
// and tools that value positions outright).
let SEE_ALL = 1000;

// Hare and hounds' value to the side to move, from its solved table (hare.goose) where the
// end lies within `sight` plies: a win HARE_WIN less a quarter of the plies to it, a loss
// the same turned round, so the search wins the fastest and loses the slowest. Further
// off, what can be seen on the board (hare_guess). Small, within the easier levels'
// margins, so their hounds slip as a child's would and their hare misses a gap.
let HARE_WIN = 30;
fn hare_value(p: rules::Position&, sight: i64) -> i64 {
    let win, plies = hare::value(p);
    guard plies <= sight else { return hare_guess(p); }
    let v = HARE_WIN - plies / 4;
    return if win { v } else { -v };
}

// Hare and hounds' value to the side to move with no table: the hare is better the
// further up it stands and the more squares it can step to, and the hounds better the
// fewer of their men are left behind it. Under the smallest known win (HARE_WIN less 44
// plies' worth), so a win seen in the table always counts for more.
let HARE_ROW = 2;
let HARE_STEP = 1;
let HARE_PASSED = 2;
fn hare_guess(p: rules::Position&) -> i64 {
    let v .= rules::VARIANTS[p.variant];
    let hare = p.pieces[rules::WHITE];
    guard hare != 0 else { return 0; }
    let at = ctz(hare);
    let row = v.y_of[at] as i64;
    let empty = v.mask & ~(p.pieces[rules::WHITE] | p.pieces[rules::BLACK]);
    var steps = 0;
    for d in 4 {
        let to = at + v.delta[d];
        if rules::on_board(v, to) && empty & rules::bit(to) != 0 { steps += 1; }
    }
    // Hounds on the hare's row or below it can no longer stop it.
    var passed = 0;
    var x = p.pieces[rules::BLACK];
    while x != 0 {
        if v.y_of[ctz(x)] <= row { passed += 1; }
        x &= x - 1;
    }
    let s = HARE_ROW * row + HARE_STEP * steps + HARE_PASSED * passed - 8;
    return if p.side == rules::WHITE { s } else { -s };
}

// Catch the king's value on 8×8 (three_kings.goose, read in evaluate): a win CATCH_WIN
// less CATCH_PLY for each ply to it, a loss the same turned round, a draw 0. A ply's step
// is past hard's margin, so a level that sees the end catches the king the shortest way;
// an end past its sight is valued by the kings' places alone (side_value).
let CATCH_WIN = 400;
let CATCH_PLY = 8;

// King's chase's value to white, the men: a man home or taken is a man either way, and a
// man still out is worth more the nearer home it stands.
let CHASE_ADVANCE = 8;
fn chase_value(w: Weights&, p: rules::Position&) -> i64 {
    let men = p.pieces[rules::WHITE];
    let home = p.home as i64;
    let taken = rules::CHASE_MEN - popcount(men) - home;
    var s = MAN * (home - taken);
    for r in 1..ROWS { s += CHASE_ADVANCE * r * popcount(men & w.rows[r]); }
    return s;
}

// Zobrist keys: one per side, kind (man or king), and bit, one for black to move, and one
// for each count of King's chase's men home, none for none.
struct Keys { piece: u64[256], black: u64, home: u64[rules::CHASE_MEN + 1] }

fn make_keys() -> Keys {
    var r = rng { 0x9E3779B97F4A7C15 };
    var k = Keys { .. };
    for i in 256 { k.piece[i] = rand_u64(r); }
    k.black = rand_u64(r);
    for i in 1..rules::CHASE_MEN + 1 { k.home[i] = rand_u64(r); }
    return k;
}

let KEYS = make_keys();

fn piece_key(side: i64, king: bool, b: i64) -> u64 {
    let kind = if king { 1 } else { 0 };
    return KEYS.piece[(side * 2 + kind) * 64 + b];
}

// The key of p, from scratch.
fn key(p: rules::Position&) -> u64 {
    var k: u64 = if p.side == rules::BLACK { KEYS.black } else { 0 };
    for side in 2 {
        var x = p.pieces[side];
        while x != 0 {
            let b = ctz(x);
            x &= x - 1;
            k ^= piece_key(side, p.kings & rules::bit(b) != 0, b);
        }
    }
    return k ^ KEYS.home[min(p.home as i64, rules::CHASE_MEN)];
}

// The key of the position after m, from p's key k.
fn key_after(k: u64, p: rules::Position&, m: rules::Move&) -> u64 {
    let side = p.side as i64;
    let king = p.kings & rules::bit(m.from) != 0;
    var after = k ^ KEYS.black;
    after ^= piece_key(side, king, m.from);
    // A man home comes off the board (King's chase).
    if rules::lifts(p, m) {
        let h = min(p.home as i64, rules::CHASE_MEN - 1);
        after ^= KEYS.home[h] ^ KEYS.home[h + 1];
    } else {
        after ^= piece_key(side, king || m.crowned, m.to);
    }
    var taken = m.captured;
    while taken != 0 {
        let b = ctz(taken);
        taken &= taken - 1;
        after ^= piece_key(1 - side, p.kings & rules::bit(b) != 0, b);
    }
    return after;
}
