// The rules of draughts as pure functions over values, with no graphics:
// positions, legal moves, and playing a move. The variant is data
// (docs/architecture/rules.md): Russian 8×8, International 10×10, English 8×8,
// and Brazilian 8×8 differ only in the fields of a `Variant`.
//
// The board is one bit per dark square, with a ghost bit before each odd row,
// so every diagonal step is a fixed shift and a step off the board lands on a
// ghost bit or outside the mask. Square (x, y), with a1 at (0, 0) and dark
// where x + y is even, is bit `y * h + x / 2 + (y + 1) / 2`, h being the dark
// squares per row: 36 bits for 8×8 and 55 for 10×10. Steps: up-left +h,
// up-right +h + 1, down-left -(h + 1), down-right -h.
//
// Nothing here allocates: moves go into a `Moves` buffer the caller owns. A move is
// its ends and the pieces it takes; its stops, which only the board shows, are a `Way`
// (`ways`, `way_of`).
namespace rules;
import std;
import .fen;
import .draw;

let WHITE = 0;
let BLACK = 1;

let RUSSIAN = 0;
let INTERNATIONAL = 1;
let ENGLISH = 2;
let BRAZILIAN = 3;
let VARIANT_COUNT = 4;
// The variants' names, in RUSSIAN.. order, as files and flags write them.
let VARIANT_NAMES = ["russian", "international", "english", "brazilian"];

// The variant a name in VARIANT_NAMES stands for; false for any other name.
fn variant_named(name: const u8[:]) -> u8, bool {
    for n, v in VARIANT_NAMES { if name == n { return v as u8, true; } }
    return 0, false;
}

// What happens when a man reaches the far row in the middle of a capture.
let CROWN_CONTINUES = 0;    // Russian: crowned at once, keeps capturing as a king
let CROWN_AT_END = 1;       // International, Brazilian: crowned only if the move ends there
let CROWN_ENDS_MOVE = 2;    // English: crowned, and the move ends

// Room for the longest move: a capture's stops, from the start square on.
// A 10×10 board has 32 squares a piece can be captured on.
let MAX_PATH = 34;
// Room for every legal move of a position. Flying kings under the majority rule make
// the most: 407 in test/rules/most_moves.goose's International position.
let MAX_MOVES = 512;
// Room for a piece's ways (`ways`), more than its moves where several ways make one.
// Contrived positions can exceed it; the rest are dropped, and the board can't follow
// them stop by stop.
let MAX_WAYS = 512;

// What ends a row's game and who wins it (docs/architecture/rules.md, "Mini-games"): a
// game of draughts, where the side left with no move loses; the first king made wins
// (Race to king); the side left with no move wins (Give-away); King's chase, white's
// men against black's king, scored men home against men taken; Hare and hounds, white's
// hare winning on black's first row, the hounds by leaving it no move; Two ahead, white
// two men up winning as in a game, black by making a king; or Catch the king, white's
// kings against black's lone king, ending as a game does.
let GAME = 0;
let KING_WINS = 1;
let NO_MOVE_WINS = 2;
let CHASE = 3;
let HARE = 4;
let TWO_AHEAD = 5;
let CATCH_KING = 6;
let GOALS = 7;
// The men King's chase starts with: its score is out of them.
let CHASE_MEN = 4;
// The rows of VARIANTS: each draughts' own (RUSSIAN..), then for each goal after GAME a
// row per draughts (row_of), then Fewer men's, a row per draughts for each count of rows
// of men (fewer_row), then Mini draughts', a row per draughts on 6×6 (small_row), played
// as a game is.
let FEWER_ROWS = 3;         // Fewer men's rows of men: 1 to 3
let FEWER_FIRST = GOALS * VARIANT_COUNT;
let SMALL_FIRST = FEWER_FIRST + FEWER_ROWS * VARIANT_COUNT;
let VARIANT_ROWS = SMALL_FIRST + VARIANT_COUNT;
let SMALL_SIZE = 6;         // Mini draughts' board: 6×6, two rows of men a side

// The row of draughts `base` playing to `goal`.
fn row_of(base: u8, goal: i64) -> u8 { (goal * VARIANT_COUNT + base) as u8 }

// Fewer men's row of draughts `base` with `rows` rows of men a side, 1 to FEWER_ROWS.
fn fewer_row(base: u8, rows: i64) -> u8 { (FEWER_FIRST + (clamp(rows, 1, FEWER_ROWS) - 1) * VARIANT_COUNT + base) as u8 }

// Mini draughts' row of draughts `base`.
fn small_row(base: u8) -> u8 { SMALL_FIRST + base }

struct Variant {
    base:          u8,      // the draughts whose rules the row plays under (RUSSIAN..), its draw counts too
    goal:          i64,     // GAME..
    size:          i64,     // squares per side: 8 or 10, Mini draughts' 6
    h:             i64,     // dark squares per row
    rows:          i64,     // rows of men each side starts with
    back_captures: bool,    // men capture backward
    flying:        bool,    // kings move and capture any distance
    majority:      bool,    // a capture must take the most pieces
    crowning:      i64,     // CROWN_*
    first:         u8,      // the side that moves first
    algebraic:     bool,    // squares written a1..h8 rather than numbered
    captures:      bool = true, // pieces take; off in Hare and hounds, where nobody takes
    // Derived by make_variant, the starts set by make_row.
    start_kings: u64 = 0,   // the start's pieces that are kings (King's chase, Hare and hounds, Catch the king)
    road:        u64 = 0,   // the long diagonal from a1, the main road on 8×8 (draw.goose)
    mask:        u64,       // every dark square
    promotion:   u64[2],    // the row each side crowns on
    start:       u64[2],    // each side's men at the start
    delta:       i64[4],    // the four steps: up-left, up-right, down-left, down-right
    bit_of:      u8[51],    // square number (1-based, PDN order) to bit
    number_of:   u8[64],    // bit to square number, 0 for none
    x_of:        u8[64],    // bit to column, from a
    y_of:        u8[64],    // bit to row, from 1
}

// A position: pieces by side, which of them are kings, side to move, variant (a row of
// VARIANTS), and in King's chase the men home, which came off the board.
struct Position { pieces: u64[2], kings: u64, side: u8, variant: u8, home: u8 = 0 }

// A move: where the piece starts and ends, the pieces it takes, and whether it is
// crowned. 16 bytes, kept small for the search and the saves.
struct Move { from: u8, to: u8, crowned: bool, captured: u64 }

type Moves = Move[..MAX_MOVES];
type Path = u8[..MAX_PATH];

// A move with its stops, from first to last, for showing it: a capture made stop by stop
// may take any of a move's ways, and the board animates the one taken.
struct Way { from: u8, to: u8, crowned: bool, captured: u64, path: Path }

type Ways = Way[..MAX_WAYS];

fn move_of(w: Way&) -> Move { Move { from: w.from, to: w.to, crowned: w.crowned, captured: w.captured } }

fn bit(n: i64) -> u64 { (1 as u64) << n }

// A square as its bit, from its column and row (a1 is 0, 0); -1 off the board or on a
// light square.
fn bit_at(v: Variant&, x: i64, y: i64) -> i64 {
    guard x >= 0 && y >= 0 && x < v.size && y < v.size && (x + y) % 2 == 0 else { return -1; }
    return y * v.h + x / 2 + (y + 1) / 2;
}

fn make_variant(base: u8, size: i64, rows: i64, back_captures: bool, flying: bool, majority: bool,
                crowning: i64, first: u8, algebraic: bool) -> Variant {
    let h = size / 2;
    var v = Variant { base: base, size: size, h: h, rows: rows, back_captures: back_captures,
                      flying: flying, majority: majority, crowning: crowning, first: first,
                      algebraic: algebraic, .. };
    v.delta = [h, h + 1, -(h + 1), -h];
    for y in size {
        for x in size {
            let b = bit_at(v, x, y);
            guard b >= 0 else { continue; }
            let number = (size - 1 - y) * h + x / 2 + 1;
            v.mask |= bit(b);
            if x == y { v.road |= bit(b); }
            if y == size - 1 { v.promotion[WHITE] |= bit(b); }
            if y == 0 { v.promotion[BLACK] |= bit(b); }
            if y < rows { v.start[WHITE] |= bit(b); }
            if y >= size - rows { v.start[BLACK] |= bit(b); }
            v.bit_of[number] = b as u8;
            v.number_of[b] = number as u8;
            v.x_of[b] = x as u8;
            v.y_of[b] = y as u8;
        }
    }
    return v;
}

// Draughts `base` with `rows` rows of men a side, or its own rows for 0, on its own board
// or one `size` squares a side.
fn draughts(base: u8, rows: i64 = 0, size: i64 = 0) -> Variant {
    let n = if size > 0 { size } else if base == INTERNATIONAL { 10 } else { 8 };
    let r = if rows > 0 { rows } else if base == INTERNATIONAL { 4 } else { 3 };
    return match base {
        RUSSIAN => make_variant(RUSSIAN, n, r, true, true, false, CROWN_CONTINUES, WHITE, true),
        INTERNATIONAL => make_variant(INTERNATIONAL, n, r, true, true, true, CROWN_AT_END, WHITE, false),
        ENGLISH => make_variant(ENGLISH, n, r, false, false, false, CROWN_ENDS_MOVE, BLACK, false),
        _ => make_variant(BRAZILIAN, n, r, true, true, true, CROWN_AT_END, WHITE, true),
    };
}

// The squares at columns `xs` and rows `ys` (from 0) of v's board, as bits.
fn squares_at(v: Variant&, xs: const i64[:], ys: const i64[:]) -> u64 {
    var s: u64 = 0;
    for x, i in xs { s |= bit(bit_at(v, x, ys[i])); }
    return s;
}

// Hare and hounds on 8×8 in every draughts: black's four hounds, men that step forward
// and never crown, on their first row; white's hare, a king that steps one square, on e1;
// the hare moves first, white as in every draughts, and nobody takes.
fn hare_row(base: u8) -> Variant {
    var v = draughts(base, 1, 8);
    v.goal = HARE;
    v.flying = false;
    v.captures = false;
    v.promotion[BLACK] = 0;
    v.start[WHITE] = squares_at(v, [4], [0]);
    v.start_kings = v.start[WHITE];
    return v;
}

// Catch the king's start (test/ai/catch): white's kings against black's lone king. On
// 8×8 three, holding the main road, which win by Petrov's triangle within the 15 moves.
// On 10×10 three against the king on the long diagonal, a draw with the lone king's best
// play that it holds by staying on it (the user, 2026-12-05, replacing four kings, a win
// in 9 plies that every level found, so the lone king held at none).
fn catch_start(v: Variant&) -> u64[2] {
    guard v.size == 10 else { return [squares_at(v, [0, 2, 4], [0, 0, 0]), squares_at(v, [5], [7])]; }
    return [squares_at(v, [2, 4, 6], [0, 0, 0]), squares_at(v, [5], [5])];
}

// Two ahead's start (tuned by play: test/ai/two_ahead): white's five men at home against
// black's three come forward, so hard's white takes them all and the easier levels'
// don't always.
fn two_ahead_start(v: Variant&) -> u64[2] {
    guard v.size == 10 else { return [squares_at(v, [0, 2, 4, 6, 7], [0, 0, 0, 0, 1]), squares_at(v, [1, 3, 5], [5, 5, 5])]; }
    return [squares_at(v, [0, 2, 4, 6, 8], [0, 0, 0, 0, 0]), squares_at(v, [2, 4, 6], [6, 6, 6])];
}

// King's chase's start (a first guess, tuned by play: test/ai/chase): four white men on
// the first row, on 10×10 its outer four, and a black king in the far row's middle.
fn chase_start(v: Variant&) -> u64[2] {
    var men: u64 = 0;
    let xs = if v.size == 10 { [0, 2, 6, 8] } else { [0, 2, 4, 6] };
    for x in xs { men |= bit(bit_at(v, x, 0)); }
    let king = if v.size == 10 { bit_at(v, 5, 9) } else { bit_at(v, 3, 7) };
    return [men, bit(king)];
}

// Row `row` of VARIANTS: a draughts, a mini-game played under one, Fewer men's, or Mini
// draughts'.
fn make_row(row: i64) -> Variant {
    let base = (row % VARIANT_COUNT) as u8;
    if row >= SMALL_FIRST { return draughts(base, 2, SMALL_SIZE); }
    if row >= FEWER_FIRST { return draughts(base, (row - FEWER_FIRST) / VARIANT_COUNT + 1); }
    let goal = row / VARIANT_COUNT;
    guard goal != HARE else { return hare_row(base); }
    var v = draughts(base, if goal == KING_WINS || goal == CHASE { 1 } else { 0 });
    v.goal = goal;
    if goal == CHASE {
        v.start = chase_start(v);
        v.start_kings = v.start[BLACK];
    }
    if goal == TWO_AHEAD { v.start = two_ahead_start(v); }
    if goal == CATCH_KING {
        v.start = catch_start(v);
        v.start_kings = v.start[WHITE] | v.start[BLACK];
    }
    return v;
}

fn make_rows() -> Variant[VARIANT_ROWS] {
    var t = [make_row(0); VARIANT_ROWS];
    for i in 1..VARIANT_ROWS { t[i] = make_row(i); }
    return t;
}

let VARIANTS: Variant[VARIANT_ROWS] = make_rows();

fn start(variant: u8) -> Position {
    let v .= VARIANTS[variant];
    return Position { pieces: v.start, kings: v.start_kings, side: v.first, variant: variant };
}

// The result of p for the side to move, which has `moves` legal moves: going on, or won,
// lost, or drawn by the row's goal. A draw by the counts is draw_reason's.
let GOING = 2;
let WON = 1;
let DRAWN = 0;
let LOST = -1;
fn result(p: Position&, moves: i64) -> i64 {
    let goal = VARIANTS[p.variant].goal;
    if goal == GAME || goal == CATCH_KING { return if moves == 0 { LOST } else { GOING }; }
    if goal == NO_MOVE_WINS { return if moves == 0 { WON } else { GOING }; }
    if goal == KING_WINS {
        // Only the side that moved can have crowned: the side to move has lost.
        if p.pieces[1 - p.side] & p.kings != 0 { return LOST; }
        if p.pieces[p.side] & p.kings != 0 { return WON; }
        return if moves == 0 { LOST } else { GOING };
    }
    if goal == HARE || goal == TWO_AHEAD {
        // The hare, white, wins on reaching black's first row, and Two ahead's side
        // behind, black, by a king; else the side left with no move loses.
        let runner = if goal == HARE { WHITE } else { BLACK };
        let there = if goal == HARE { VARIANTS[p.variant].promotion[WHITE] } else { p.kings };
        if p.pieces[runner] & there != 0 { return if p.side == runner { WON } else { LOST }; }
        return if moves == 0 { LOST } else { GOING };
    }
    let men, king, over = chase_score(p, moves);
    guard over else { return GOING; }
    let lead = if p.side == WHITE { men - king } else { king - men };
    return if lead > 0 { WON } else if lead < 0 { LOST } else { DRAWN };
}

// King's chase's score in p, the side to move having `moves` legal moves: the men's (men
// home) and the king's (men taken), and whether the game is over. It is over once no man
// is left, the king is taken, or the side to move has no move; then the men left score
// for the men, or for the king where the men have no move.
fn chase_score(p: Position&, moves: i64) -> i64, i64, bool {
    let left = popcount(p.pieces[WHITE]);
    let home = p.home as i64;
    let taken = CHASE_MEN - left - home;
    let over = left == 0 || p.pieces[BLACK] == 0 || moves == 0;
    guard over else { return home, taken, false; }
    if moves == 0 && p.side == WHITE && p.pieces[BLACK] != 0 { return home, taken + left, true; }
    return home + left, taken, true;
}

// Whether m, one of p's legal moves, takes a man home off the board (King's chase): a
// man reaching the far row.
fn lifts(p: Position&, m: Move&) -> bool {
    return m.crowned && p.kings & bit(m.from) == 0 && VARIANTS[p.variant].goal == CHASE;
}

// The number of dark squares, the highest square number.
fn squares(variant: u8) -> i64 { VARIANTS[variant].size * VARIANTS[variant].h }

fn on_board(v: Variant&, n: i64) -> bool { n >= 0 && n < 64 && (v.mask >> n) & 1 != 0 }

fn occupied(p: Position) -> u64 { p.pieces[WHITE] | p.pieces[BLACK] }

// What a capture search keeps fixed while it walks the jumps of one piece.
struct Search {
    side:  u8,
    from:  u8,
    opp:   u64,     // the opponent's pieces, those taken included: they stay until the move ends
    occ:   u64,     // every piece but the one moving
    first: i64,     // where this piece's captures start in the buffer
    best:  i64,     // the most pieces any capture so far takes, under the majority rule
}

// Whether a piece on sq can take anything, with `taken` already taken.
fn can_take(v: Variant&, s: Search&, sq: i64, king: bool, taken: u64) -> bool {
    for d in 4 {
        let step = v.delta[d];
        var n = sq + step;
        if king && v.flying {
            while on_board(v, n) && s.occ & bit(n) == 0 { n += step; }
        } else if !king && !v.back_captures && (d < 2) != (s.side == WHITE) {
            continue;
        }
        guard on_board(v, n) && s.opp & ~taken & bit(n) != 0 else { continue; }
        let l = n + step;
        if on_board(v, l) && s.occ & bit(l) == 0 { return true; }
    }
    return false;
}

// Adds a finished capture, unless the majority rule rules it out: into a `Moves`, once per
// end and pieces taken for the same piece; into `Ways`, every way, a full buffer dropping
// the rest rather than stopping; into a `Find`, the first way of the move it looks for.
fn record(v: Variant&, s: Search&, to: i64, crowned: bool, taken: u64, path: Path&, out) {
    if v.majority {
        let n = popcount(taken);
        if n < s.best { return; }
        if n > s.best {
            s.best = n;
            drop_all(out);
            s.first = 0;
        }
    }
    keep(s, to as u8, crowned, taken, path, out);
}

fn keep(s: Search&, to: u8, crowned: bool, taken: u64, path: Path&, out: Moves&) {
    for i in s.first..out.len {
        if out[i].to == to && out[i].captured == taken { return; }
    }
    assert(out.len < MAX_MOVES);
    out.push(Move { from: s.from, to: to, crowned: crowned, captured: taken });
}

fn keep(s: Search&, to: u8, crowned: bool, taken: u64, path: Path&, out: Ways&) {
    guard out.len < MAX_WAYS else { return; }
    out.push(Way { from: s.from, to: to, crowned: crowned, captured: taken, path: path });
}

// The way to look for (`way_of`): the first of a move's ways, as generate meets them.
struct Find { to: u8, captured: u64, path: Path, found: bool }

fn keep(s: Search&, to: u8, crowned: bool, taken: u64, path: Path&, out: Find&) {
    guard !out.found && to == out.to && taken == out.captured else { return; }
    out.path = path;
    out.found = true;
}

fn drop_all(out: Moves&) { out.clear(); }
fn drop_all(out: Ways&) { out.clear(); }
fn drop_all(out: Find&) {}

// Every way the piece on sq continues its capture, recorded when it can't.
recursive fn jump<T>(v: Variant&, s: Search&, sq: i64, king: bool, crowned: bool, taken: u64,
                     path: Path&, out: T&) {
    var found = false;
    for d in 4 {
        let step = v.delta[d];
        if king && v.flying {
            var n = sq + step;
            while on_board(v, n) && s.occ & bit(n) == 0 { n += step; }
            guard on_board(v, n) && s.opp & ~taken & bit(n) != 0 else { continue; }
            let now = taken | bit(n);
            // A king lands where the capture goes on, if it can anywhere.
            var onward = false;
            var l = n + step;
            while on_board(v, l) && s.occ & bit(l) == 0 {
                if can_take(v, s, l, true, now) { onward = true; break; }
                l += step;
            }
            l = n + step;
            while on_board(v, l) && s.occ & bit(l) == 0 {
                if !onward || can_take(v, s, l, true, now) {
                    found = true;
                    path.push(l as u8);
                    jump(v, s, l, true, crowned, now, path, out);
                    path.pop();
                }
                l += step;
            }
            continue;
        }
        if !king && !v.back_captures && (d < 2) != (s.side == WHITE) { continue; }
        let n = sq + step;
        guard on_board(v, n) && s.opp & ~taken & bit(n) != 0 else { continue; }
        let l = n + step;
        guard on_board(v, l) && s.occ & bit(l) == 0 else { continue; }
        found = true;
        let now = taken | bit(n);
        path.push(l as u8);
        if !king && v.promotion[s.side] & bit(l) != 0 && v.crowning != CROWN_AT_END {
            if v.crowning == CROWN_CONTINUES {
                jump(v, s, l, true, true, now, path, out);
            } else {
                record(v, s, l, true, now, path, out);
            }
        } else {
            jump(v, s, l, king, crowned, now, path, out);
        }
        path.pop();
    }
    if !found && taken != 0 {
        let ends_crowned = crowned || (!king && v.promotion[s.side] & bit(sq) != 0);
        record(v, s, sq, ends_crowned, taken, path, out);
    }
}

fn captures(p: Position, v: Variant&, out: Moves&) {
    let side = p.side;
    let own = p.pieces[side];
    let opp = p.pieces[1 - side];
    let empty = v.mask & ~(own | opp);
    // Men that can take, found for all of them at once: an opponent one step
    // away and an empty square behind it.
    var men: u64 = 0;
    for d in 4 {
        if !v.back_captures && (d < 2) != (side == WHITE) { continue; }
        let step = v.delta[d];
        men |= if step > 0 { (opp >> step) & (empty >> (2 * step)) }
               else { (opp << -step) & (empty << (-2 * step)) };
    }
    var movers = (own & ~p.kings & men) | (own & p.kings);
    var s = Search { side: side, from: 0, opp: opp, occ: 0, first: 0, best: 1 };
    var path: Path = [];
    while movers != 0 {
        let from = ctz(movers);
        movers &= movers - 1;
        s.from = from as u8;
        s.occ = (own | opp) & ~bit(from);
        s.first = out.len;
        path.clear();
        path.push(from as u8);
        jump(v, s, from, p.kings & bit(from) != 0, false, 0, path, out);
    }
}

// Whether the side to move's piece on sq could take anything, legal or not: under the
// majority rule a piece that takes fewer than another has no move, yet it can take.
fn can_take_from(p: Position, sq: i64) -> bool {
    let v .= VARIANTS[p.variant];
    guard v.captures && sq >= 0 && p.pieces[p.side] & bit(sq) != 0 else { return false; }
    let s = Search { side: p.side, from: sq as u8, opp: p.pieces[1 - p.side],
                     occ: occupied(p) & ~bit(sq), first: 0, best: 1 };
    return can_take(v, s, sq, p.kings & bit(sq) != 0, 0);
}

// Every way the side to move's piece on sq captures, into out, which it empties first.
// generate keeps one way per end and pieces taken, but a capture made stop by stop may
// take any of them: a king landing on two squares to take the same pieces on is two ways
// to one move. Under the majority rule only this piece's longest captures.
fn ways(p: Position, sq: i64, out: Ways&) {
    out.clear();
    let v .= VARIANTS[p.variant];
    guard sq >= 0 && p.pieces[p.side] & bit(sq) != 0 else { return; }
    var s = Search { side: p.side, from: sq as u8, opp: p.pieces[1 - p.side], occ: occupied(p) & ~bit(sq),
                     first: 0, best: 1 };
    var path: Path = [];
    path.push(sq as u8);
    jump(v, s, sq, p.kings & bit(sq) != 0, false, 0, path, out);
}

// Move m of p with its stops: a quiet move's two squares, a capture's first way as
// generate meets it.
fn way_of(p: Position, m: Move) -> Way {
    var w = Way { from: m.from, to: m.to, crowned: m.crowned, captured: m.captured, path: [] };
    w.path.push(m.from);
    if m.captured == 0 {
        w.path.push(m.to);
        return w;
    }
    let v .= VARIANTS[p.variant];
    var s = Search { side: p.side, from: m.from, opp: p.pieces[1 - p.side], occ: occupied(p) & ~bit(m.from),
                     first: 0, best: 1 };
    var f = Find { to: m.to, captured: m.captured, path: [], found: false };
    jump(v, s, m.from, p.kings & bit(m.from) != 0, false, 0, w.path, f);
    if f.found { w.path = f.path; } else { w.path.push(m.to); }
    return w;
}

fn quiet(p: Position, v: Variant&, out: Moves&) {
    let side = p.side;
    let own = p.pieces[side];
    let empty = v.mask & ~occupied(p);
    let men = own & ~p.kings;
    for d in 4 {
        guard (d < 2) == (side == WHITE) else { continue; }
        let step = v.delta[d];
        var movers = if step > 0 { men & (empty >> step) } else { men & (empty << -step) };
        while movers != 0 {
            let from = ctz(movers);
            movers &= movers - 1;
            let to = from + step;
            add_quiet(out, from, to, v.promotion[side] & bit(to) != 0);
        }
    }
    var kings = own & p.kings;
    while kings != 0 {
        let from = ctz(kings);
        kings &= kings - 1;
        for d in 4 {
            let step = v.delta[d];
            var to = from + step;
            while on_board(v, to) && empty & bit(to) != 0 {
                add_quiet(out, from, to, false);
                guard v.flying else { break; }
                to += step;
            }
        }
    }
}

fn add_quiet(out: Moves&, from: i64, to: i64, crowned: bool) {
    assert(out.len < MAX_MOVES);
    out.push(Move { from: from as u8, to: to as u8, crowned: crowned, captured: 0 });
}

// Every legal move of p into out, which it empties first. Capturing is
// compulsory, so either every move is a capture or none is; where the row has no
// captures (Hare and hounds) every move is quiet.
fn generate(p: Position, out: Moves&) {
    out.clear();
    let v .= VARIANTS[p.variant];
    if v.captures { captures(p, v, out); }
    if out.len == 0 { quiet(p, v, out); }
}

// The position after m, which must be one of p's legal moves.
fn play(p: Position, m: Move) -> Position {
    var q = p;
    let side = p.side;
    let from = bit(m.from);
    let to = bit(m.to);
    let king = p.kings & from != 0 || m.crowned;
    q.pieces[side] = (q.pieces[side] & ~from) | to;
    q.pieces[1 - side] &= ~m.captured;
    q.kings &= ~(m.captured | from);
    if king { q.kings |= to; }
    if lifts(p, m) {
        q.pieces[side] &= ~to;
        q.kings &= ~to;
        q.home += 1;
    }
    q.side = 1 - side;
    return q;
}

// The number of leaf positions depth moves ahead.
recursive fn perft(p: Position, depth: i64) -> i64 {
    if depth == 0 { return 1; }
    var moves: Moves = [];
    generate(p, moves);
    if depth == 1 { return moves.len; }
    var n = 0;
    for i in moves.len { n += perft(play(p, moves[i]), depth - 1); }
    return n;
}
