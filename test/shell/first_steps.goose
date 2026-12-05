// First steps (shell/first_steps.goose), headless at the tablet's landscape: each level of
// each set, in both rules it plays under (Brazilian's, for International too, and
// Russian's), parsed with its stars and rocks on empty squares, not met at its start, and
// solved by a search of white's moves alone, its shortest way printed, so a level that
// can't be finished, or whose rocks a move ignores, shows here. Then a level played
// through the shell by taps: a dead-end move sliding back and costing nothing, the stars
// collected, the goal met and kept in the player's settings, next opening the following
// level, and the last level's done going back to Learn.
import std;
import vec;
import rules from "../../src/rules";
import board from "../../src/board";
import model3d from "../../src/model3d";
import gui from "../../src/gui";
import game from "../../src/game";
import strings from "../../strings";
import ai from "../../src/ai";
import shell from "../../src/shell";
import puzzles from "../../src/puzzles";
import drive from "../drive";

var t: f64 = 0.0;
fn tick() -> f64 {
    t += 0.05;
    return t;
}

fn settle(sh: shell::Shell&, g: gui::Gui&, seconds: f64) {
    let end = t + seconds;
    while t < end { drive::idle(sh, g, tick()); }
}

fn spot(g: gui::Gui&, id: i64) -> float4 {
    for s in g.spots { if s.id == id { return s.rect; } }
    print("  no control ", id);
    return float4 { -100.0, -100.0, 1.0, 1.0 };
}

fn press(sh: shell::Shell&, g: gui::Gui&, id: i64) { drive::tap(sh, g, drive::middle(spot(g, id)), tick()); }

// A move as text: from, its stops, and its end, x between them for a capture.
fn said(v: rules::Variant&, m: rules::Way&) -> u8[>..] {
    var s = str(drive::name(v, m.from));
    let sep = if m.captured != 0 { "x" } else { "-" };
    for p in m.path { if p != m.to && p != m.from { format(s, sep, drive::name(v, p)); } }
    format(s, sep, drive::name(v, m.to));
    if m.crowned { s.append("K"); }
    return s;
}

fn squares_of(v: rules::Variant&, bits: u64) -> u8[>..] {
    var s: u8[>..] = [];
    var all = bits;
    while all != 0 {
        let sq = ctz(all);
        all &= all - 1;
        format(s, if s.len > 0 { "," } else { "" }, drive::name(v, sq));
    }
    return s;
}

// The search: every position white's moves reach, each with the stars left, once, and
// the move and position it came from.
struct Node {
    p:     rules::Position,
    stars: u64,
    from:  i64,
    m:     rules::Move,
}

// The shortest way to meet the goal from p, as text, or "none".
fn solve(p: rules::Position, stars: u64, rocks: u64) -> u8[>..] {
    let v .= rules::VARIANTS[p.variant];
    let starred = stars != 0;
    var nodes: Node[>..] = [];
    var q = p;
    q.side = rules::WHITE;
    nodes.push(Node { p: q, stars: stars, from: -1, m: rules::Move { from: 0, to: 0, crowned: false, captured: 0 } });
    var at = 0;
    var moves: rules::Moves = [];
    var end = -1;
    while at < nodes.len && end < 0 {
        let n = nodes[at];
        moves_of_white(n.p, rocks, moves);
        for m in moves {
            guard end < 0 else { break; }
            var next = rules::play(n.p, m);
            next.side = rules::WHITE;
            let left = n.stars & ~next.pieces[rules::WHITE];
            // A man crowned goes no further unless that meets the goal, as on the screen.
            if first_steps::met(next, left, starred) { end = nodes.len; }
            guard end >= 0 || !m.crowned else { continue; }
            var known = false;
            for o in nodes {
                if o.stars == left && o.p.pieces[0] == next.pieces[0] && o.p.pieces[1] == next.pieces[1] && o.p.kings == next.kings {
                    known = true;
                }
            }
            guard !known else { continue; }
            nodes.push(Node { p: next, stars: left, from: at, m: m });
        }
        at++;
    }
    guard end >= 0 else { return str("none (", nodes.len, " positions)"); }
    var way: i64[>..] = [];
    var k = end;
    while nodes[k].from >= 0 {
        way.push(k);
        k = nodes[k].from;
    }
    var s = str(way.len, " moves:");
    var i = way.len - 1;
    while i >= 0 {
        let n = nodes[way[i]];
        let w = rules::way_of(nodes[n.from].p, n.m);
        format(s, " ", said(v, w));
        i--;
    }
    return s;
}

fn moves_of_white(p: rules::Position, rocks: u64, out: rules::Moves&) { first_steps::moves_of(p, rocks, out); }

// Plays move m on the screen's board by taps: its piece, each stop, its end.
fn play(sh: shell::Shell&, g: gui::Gui&, m: rules::Way) {
    let b .= shell::board_on_screen(sh);
    let v .= rules::VARIANTS[b.variant];
    drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, m.from)), tick());
    for p in m.path {
        guard p != m.to && p != m.from else { continue; }
        drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, p)), tick());
        settle(sh, g, 0.6);
    }
    drive::tap(sh, g, drive::at(sh.out.layout, drive::name(v, m.to)), tick());
}

// The board's legal move from `from` to `to`.
fn find(b: board::Board&, from: u8[:], to: u8[:]) -> rules::Way {
    let v .= rules::VARIANTS[b.variant];
    for m in b.moves {
        let w = rules::way_of(b.pos, m);
        if drive::name(v, w.from) == from && drive::name(v, w.to) == to { return w; }
    }
    print("  no move ", from, "-", to);
    return rules::way_of(b.pos, b.moves[0]);
}

let STATES = ["playing", "landing", "dead end", "done"];
fn state(sh: shell::Shell&) -> u8[>..] {
    let r .= sh.first;
    let v .= rules::VARIANTS[r.b.variant];
    return str("level ", r.level + 1, " ", STATES[r.state], ", white on ", squares_of(v, r.b.pos.pieces[rules::WHITE]),
               ", stars left ", squares_of(v, r.b.stars), ", done kept ", sh.prefs.first_steps[r.set]);
}

fn main() {
    strings::use(strings::EN);
    for set in first_steps::SETS {
        print(strings::get(first_steps::name_key(set)));
        for level in first_steps::LEVELS {
            for variant in [rules::BRAZILIAN, rules::RUSSIAN] {
                let p, stars, rocks = first_steps::level_of(set, level, variant as u8);
                let v .= rules::VARIANTS[variant];
                let all = p.pieces[0] | p.pieces[1];
                var wrong: u8[>..] = [];
                if v.size != 8 { wrong.append(" not 8x8"); }
                if stars & all != 0 { wrong.append(" a star under a piece"); }
                if rocks & (all | stars) != 0 { wrong.append(" a rock under a piece or star"); }
                if first_steps::met(p, stars, stars != 0) { wrong.append(" met at its start"); }
                if stars == 0 && p.pieces[rules::BLACK] == 0 { wrong.append(" nothing to do"); }
                print("  ", level + 1, " ", rules::VARIANT_NAMES[variant], ": ", rules::fen(p),
                      if stars != 0 { str(" stars ", squares_of(v, stars)) } else { str("") },
                      if rocks != 0 { str(" rocks ", squares_of(v, rocks)) } else { str("") }, wrong[..]);
                print("    ", solve(p, stars, rocks), ", finishable ", first_steps::finishable(p, stars, stars != 0, rocks));
            }
        }
    }

    // Through the shell: Walk's first level, Brazilian's rules for International.
    var g = gui::Gui {};
    drive::size = float2 { 1280.0, 800.0 };
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    puzzles::load();
    var sh = shell::new(rules::INTERNATIONAL);
    sh.prefs.first_start_done = true;
    drive::idle(sh, g, tick());
    shell::go_to(sh, shell::LEARN, tick());
    settle(sh, g, 0.5);
    press(sh, g, learning::SET_IDS + first_steps::WALK);
    settle(sh, g, 0.5);
    let r .= sh.first;
    print("walk: screen ", sh.screen, " (", shell::FIRST_STEPS, "), rules ", rules::VARIANT_NAMES[r.b.variant], ", moves lit ",
          r.b.hints == board::MOVES, ", ", state(sh));
    // c1-b2 leaves d2 behind a man that can't go back: it slides back.
    play(sh, g, find(r.b, "c1", "b2"));
    settle(sh, g, 0.3);
    print("c1-b2: ", state(sh));
    settle(sh, g, 1.5);
    print("then: ", state(sh), ", moves ", r.b.moves.len);
    for to in ["d2", "e3", "f4"] {
        let b .= r.b;
        let v .= rules::VARIANTS[b.variant];
        let from = drive::name(v, ctz(b.pos.pieces[rules::WHITE]));
        play(sh, g, find(b, from[..], to));
        settle(sh, g, 1.5);
        print("to ", to, ": ", state(sh));
    }
    press(sh, g, panel::EYE_ID);
    settle(sh, g, 0.3);
    print("next: ", state(sh), ", moves lit ", r.b.hints == board::MOVES);
    // Level 3, past the lit ones; its rock on c3 keeps c1's man off it.
    first_steps::open(r, first_steps::WALK, 2, sh.prefs.variant);
    settle(sh, g, 0.3);
    let v .= rules::VARIANTS[r.b.variant];
    var moves: u8[>..] = [];
    for m in r.b.moves {
        let w = rules::way_of(r.b.pos, m);
        format(moves, " ", said(v, w));
    }
    print("level 3: moves lit ", r.b.hints == board::MOVES, ", rocks ", squares_of(v, r.b.rocks), ", moves", moves[..]);
    // Walk's levels 4 and 6 in both rules: the man walked to e7 next to d8's star, a
    // crowning on f8 short of it is a dead end that slides back, not a king sent for d8;
    // e7-d8, crowning on the last star, meets the goal.
    for w in [[3, 0], [5, 1]] {
        let ways = [["c1", "d2", "e3", "f4", "g5", "f6", "e7"], ["a1", "b2", "c3", "d4", "e5", "d6", "e7"]];
        for variant in [rules::BRAZILIAN, rules::RUSSIAN] {
            first_steps::open(r, first_steps::WALK, w[0], variant);
            settle(sh, g, 0.3);
            let way = ways[w[1]];
            for k in 1..way.len {
                play(sh, g, find(r.b, way[k - 1], way[k]));
                settle(sh, g, 1.5);
            }
            print("walk ", w[0] + 1, ", ", rules::VARIANT_NAMES[variant], ", walked to e7: ", state(sh));
            play(sh, g, find(r.b, "e7", "f8"));
            settle(sh, g, 0.3);
            print("  e7-f8 crowns short of d8: ", state(sh));
            settle(sh, g, 1.5);
            print("  then: ", state(sh), ", kings ", r.b.pos.kings);
            play(sh, g, find(r.b, "e7", "d8"));
            settle(sh, g, 1.5);
            print("  e7-d8: ", state(sh));
        }
    }
    // The last level met: done goes to Learn.
    first_steps::open(r, first_steps::TAKE_ALL, 0, rules::RUSSIAN);
    settle(sh, g, 0.3);
    play(sh, g, find(r.b, "c3", "e5"));
    settle(sh, g, 1.5);
    print("take them all 1, Russian: ", state(sh), ", rules ", rules::VARIANT_NAMES[r.b.variant]);
    r.level = first_steps::LEVELS - 1;
    r.state = first_steps::DONE;
    settle(sh, g, 0.3);
    print("the last met: the offer shows ", first_steps::offered(r), ", ways ", drive::tiles(g));
    press(sh, g, panel::EYE_ID);
    settle(sh, g, 0.5);
    print("done: screen ", sh.screen, " (learn ", shell::LEARN, ")");
    // The offer opens Give-away's setup, whose back goes to Learn; played from there, the
    // game's way back says Learn and goes there. From the mini-games' list both go back to
    // it (the user, 2026-12-05).
    for from_list in [false, true] {
        if from_list {
            shell::go_to(sh, shell::MINIS, tick());
            settle(sh, g, 0.5);
            press(sh, g, minis::ROW_IDS + game::MINI_GIVEAWAY);
        } else {
            shell::open_first_steps(sh, first_steps::TAKE_ALL, tick());
            first_steps::open(r, first_steps::TAKE_ALL, first_steps::LEVELS - 1, rules::RUSSIAN);
            r.state = first_steps::DONE;
            settle(sh, g, 0.5);
            press(sh, g, first_steps::OFFER_ID);
        }
        settle(sh, g, 0.5);
        let way = if from_list { "from the list" } else { "the offer" };
        print(way, ": screen ", sh.screen, ", the mini-games' setup ", sh.setup == home::MINI_PICK, ", game ", sh.prefs.mini);
        shell::back(sh, tick());
        settle(sh, g, 0.5);
        print("  back: screen ", sh.screen, " (learn ", shell::LEARN, ", mini-games ", shell::MINIS, ")");
        sh.screen = shell::HOME;
        sh.setup = home::MINI_PICK;
        shell::play_mini(sh, tick());
        settle(sh, g, 0.5);
        print("  played: screen ", sh.screen, ", the card's way back ", strings::get(sh.game.mini_back));
        shell::back(sh, tick());
        settle(sh, g, 0.5);
        print("  back: screen ", sh.screen);
    }
}
