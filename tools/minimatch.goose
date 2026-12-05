// Whether a strong player can beat the computer at each level of a mini-game, from each
// side (docs/architecture/ai.md, "Mini-games"): the strong player plays the solved moves
// where the game is solved (Hare and hounds; Catch the king on 8×8), else searches at
// skill 100 with STRONG nodes, overlooking nothing and leaving no chances; the computer
// plays at the level's starting skill and at its top, as a player whose games moved it
// there meets it, through ai::mini_skill as the app does. With --against SKILL the
// "strong" side is the computer at that skill instead, to compare two levels.
//
//   goose build -o build/minimatch tools/minimatch.goose
//   build/minimatch GAME russian|international|brazilian GAMES [--strong NODES] [--side S] [--level L]
//                   [--against SKILL]
//
// GAME is race, chase, giveaway, fewer1, fewer2, fewer3, hare, small, catch or
// two_ahead. Prints, for each side the strong player takes, level and skill, the strong
// player's wins, draws and losses over GAMES games, each with its own seeds. A game ends
// by its row's rules, its draw counts, or after 300 plies (a draw).
import std;
import os;
import rules from "../src/rules";
import ai from "../src/ai";

let MAX_PLIES = 300;
var against = -1;           // --against: the strong side's skill, the computer's, or -1

// The solved best move in p where the game is solved, and whether it is.
fn solved_move(p: rules::Position) -> rules::Move, bool {
    let goal = rules::VARIANTS[p.variant].goal;
    let hare_game = goal == rules::HARE;
    guard hare_game || three_kings::holds(p) else { return rules::Move { .. }, false; }
    var moves: rules::Moves = [];
    rules::generate(p, moves);
    var chosen = 0;
    var most = -100000;
    for m, i in moves {
        let q = rules::play(p, m);
        var v = 0;
        if hare_game {
            var moves_after: rules::Moves = [];
            rules::generate(q, moves_after);
            let r = rules::result(q, moves_after.len);
            if r == rules::LOST { v = 1000; }
            else if r == rules::WON { v = -1000; }
            else {
                let win, plies = hare::value(q);
                v = if win { plies - 200 } else { 200 - plies };
            }
        } else if three_kings::holds(q) {
            // The side to move after m: its loss is m's win, the fastest best.
            let r, plies = three_kings::value(q);
            v = if r < 0 { 500 - plies } else if r > 0 { plies - 500 } else { 0 };
        } else {
            // A capture leaving no white king (the lone king's win) or no black one.
            v = if q.pieces[rules::WHITE] == 0 { if p.side == rules::BLACK { 1000 } else { -1000 } }
                else if p.side == rules::WHITE { 1000 } else { -1000 };
        }
        if v > most {
            most = v;
            chosen = i;
        }
    }
    return moves[chosen], true;
}

// One game from the row's start, the strong player on `strong_side`, the computer at
// `skill`: 1 the strong player won, 0 drawn, -1 lost.
fn game(e: ai::Engine&, row: u8, strong_side: i64, skill: i64, strong_nodes: i64, seed: u64) -> i64 {
    var p = rules::start(row);
    var past = rules::Past { draw: rules::draw_start(p), before: [] };
    var moves: rules::Moves = [];
    for ply in MAX_PLIES {
        rules::generate(p, moves);
        let r = rules::result(p, moves.len);
        if r == rules::DRAWN { return 0; }
        if r != rules::GOING { return if (r == rules::WON) == (p.side == strong_side) { 1 } else { -1 }; }
        if rules::draw_reason(past.draw, p) != rules::NO_DRAW { return 0; }
        var m = rules::Move { .. };
        if p.side == strong_side && against >= 0 {
            e.node_limit = ai::NODE_LIMIT;
            e.overlooks = 100;
            e.gifts = true;
            m = ai::think_after(e, past, p, ai::mini_skill(against, row), seed + 7 + ply as u64);
        } else if p.side == strong_side {
            let best, solved = solved_move(p);
            if solved { m = best; }
            else {
                e.node_limit = strong_nodes;
                e.overlooks = 0;
                e.gifts = false;
                m = ai::think_after(e, past, p, 100, seed + ply as u64);
            }
        } else {
            e.node_limit = ai::NODE_LIMIT;
            e.overlooks = 100;
            e.gifts = true;
            m = ai::think_after(e, past, p, ai::mini_skill(skill, row), seed + ply as u64);
        }
        let q = rules::play(p, m);
        rules::pass(past, p, m, q);
        p = q;
    }
    return 0;
}

fn main() {
    let a = args();
    if a.len < 4 {
        write_stderr("usage: minimatch GAME russian|international|brazilian GAMES [--strong NODES] [--side S] [--level L] [--against SKILL]\n");
        exit(2);
    }
    let named, known = rules::variant_named(a[2]);
    let base: u8 = if known { named } else { rules::INTERNATIONAL };
    let games, okg = parse_int(a[3]);
    var strong_nodes = 3000000;
    var only_side = -1;
    var only_level = -1;
    var k = 4;
    while k + 1 < a.len {
        let n, ok = parse_int(a[k + 1]);
        if ok && a[k] == "--strong" { strong_nodes = n; }
        if ok && a[k] == "--side" { only_side = n; }
        if ok && a[k] == "--level" { only_level = n; }
        if ok && a[k] == "--against" { against = n; }
        k += 2;
    }
    let name = a[1];
    var row = rules::row_of(base, rules::GAME);
    if name == "race" { row = rules::row_of(base, rules::KING_WINS); }
    if name == "chase" { row = rules::row_of(base, rules::CHASE); }
    if name == "giveaway" { row = rules::row_of(base, rules::NO_MOVE_WINS); }
    if name == "fewer1" { row = rules::fewer_row(base, 1); }
    if name == "fewer2" { row = rules::fewer_row(base, 2); }
    if name == "fewer3" { row = rules::fewer_row(base, 3); }
    if name == "hare" { row = rules::row_of(base, rules::HARE); }
    if name == "small" { row = rules::small_row(base); }
    if name == "catch" { row = rules::row_of(base, rules::CATCH_KING); }
    if name == "two_ahead" { row = rules::row_of(base, rules::TWO_AHEAD); }
    var e = ai::Engine { .. };
    ai::init(e);
    for side in 2 {
        guard only_side < 0 || only_side == side else { continue; }
        for level in ai::LEVELS {
            guard only_level < 0 || only_level == level else { continue; }
            for top in 2 {
                let skill = if top == 0 { ai::level_skill(level) } else { ai::LEVEL_TOP[level] };
                var won = 0;
                var drawn = 0;
                var lost = 0;
                for g in games {
                    let r = game(e, row, side, skill, strong_nodes, ((g + 1) * 7919) as u64 * 1000);
                    if r > 0 { won += 1; } else if r < 0 { lost += 1; } else { drawn += 1; }
                }
                print(name, " ", a[2], " strong as ", if side == 0 { "white" } else { "black" }, ", level ", level, " skill ", skill,
                      ": ", won, " won, ", drawn, " drawn, ", lost, " lost");
            }
        }
    }
}
