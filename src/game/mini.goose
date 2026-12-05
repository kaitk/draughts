// The mini-games (docs/architecture/rules.md, "Mini-games"; rendering.md, "Mini-games"):
// each a row of rules::VARIANTS on a draughts' own board and rules, played as a game is
// but counting for nothing (the shell's trial game), with no hint, lookout, moves' marks,
// or draw offers. The play panel shows the goal in the hint's place, and the end its own
// card: who won in the game's words, the best the shell keeps, back to the list, play
// again, and in King's chase the other side.
namespace game;
import std;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import strings from "../../strings";

let MINI_RACE = 0;
let MINI_CHASE = 1;
let MINI_GIVEAWAY = 2;
let MINI_FEWER = 3;
let MINIS = 4;

// A mini-game: its name in the player's file (`mini.<id>.<draughts>`), its goal
// (rules::GAME for Fewer men, which is a game with fewer rows), its icon, and its words
// (strings::MINI_RACE + 3 * the game: its name, idea, and goal).
struct Mini {
    id:   const u8[:],
    goal: i64,
    icon: i64,
}
let MINI: Mini[MINIS] = [
    Mini { id: "race", goal: rules::KING_WINS, icon: gui::RACE },
    Mini { id: "chase", goal: rules::CHASE, icon: gui::KING },
    Mini { id: "giveaway", goal: rules::NO_MOVE_WINS, icon: gui::GIVE },
    Mini { id: "fewer", goal: rules::GAME, icon: gui::FEWER },
];
fn mini_name(mini: i64) -> i64 { strings::MINI_RACE + 3 * mini }
fn mini_idea(mini: i64) -> i64 { strings::MINI_RACE_IDEA + 3 * mini }
fn mini_goal(mini: i64) -> i64 { strings::MINI_RACE_GOAL + 3 * mini }

// The row of rules::VARIANTS mini-game `mini` plays on draughts `base`: Fewer men's
// with `rows` rows of men a side.
fn mini_row(mini: i64, base: u8, rows: i64) -> u8 {
    guard mini != MINI_FEWER else { return rules::fewer_row(base, clamp(rows, 1, fewer_most(base))); }
    return rules::row_of(base, MINI[mini].goal);
}

// The most rows of men Fewer men has on draughts `base`: fewer than the draughts' own.
fn fewer_most(base: u8) -> i64 { min(rules::FEWER_ROWS, rules::VARIANTS[base].rows - 1) }

// Whether the game's sides differ, so a player picks the king or the men rather than a
// color: King's chase.
fn sides_differ(mini: i64) -> bool { mini == MINI_CHASE }

// Starts mini-game `mini` on `row` as start does a game (no clock), counting for
// nothing: no give-up asked, no draw offered, no moves judged.
fn start_mini(gm: Game&, mini: i64, row: u8, computer: i64, level: i64, skill: i64, number: i64) {
    start(gm, row, clock::NONE, computer, level, skill, number);
    gm.mini = mini;
    gm.no_count = true;
    gm.offered = true;
    gm.judge_moves = false;
}

// King's chase's score as the board stands: men home and men taken.
fn chase_now(gm: Game&) -> i64, i64 {
    let b .= gm.b;
    let men, king, over = rules::chase_score(b.pos, b.moves.len);
    return men, king;
}

// The goal in the play panel (panel::Help): the game's icon and name, and under them its
// idea, or King's chase's score.
fn goal_help(gm: Game&, h: panel::Help&) {
    guard gm.mini >= 0 else { return; }
    h.goal_icon = MINI[gm.mini].icon;
    h.goal_name = mini_name(gm.mini);
    h.goal_line.clear();
    if gm.mini == MINI_CHASE {
        let men, king = chase_now(gm);
        strings::fill_in(h.goal_line, strings::MINI_SCORE, [men, king]);
    } else {
        h.goal_line.append(strings::get(mini_idea(gm.mini)));
    }
}

// The end's title: against the computer the player's win or loss, King's chase's score
// from the player's side; with a friend who won, as a game's.
fn mini_title(gm: Game&, won: i64, out: u8[..64]&) {
    out.clear();
    let mine = 1 - gm.computer;
    if gm.computer >= 0 && gm.mini == MINI_CHASE {
        let men, king = chase_now(gm);
        if mine == rules::WHITE { strings::fill_in(out, strings::MINI_MEN_HOME, [men]); }
        else { strings::fill_in(out, strings::MINI_KING_TOOK, [king]); }
        return;
    }
    let key = if won < 0 { strings::DRAW } else if gm.computer < 0 { if won == 0 { strings::WON_WHITE } else { strings::WON_BLACK } }
              else if won == mine { strings::MINI_WON } else { strings::MINI_LOST };
    out.append(strings::get(key));
}

// The mini-game's end card, after a win as soon as celebrate's would show and after a
// draw as draw_card's: King's chase's four men, home ones lit and taken ones faint, or the
// winner's piece (both for a draw); the title (mini_title); the shell's line under it
// (Game.mini_line); back to the list and play again; and in King's chase against the
// computer the other side, a row under them. Returns panel::RESTART, panel::BACK,
// OTHER_SIDE, or panel::NOTHING.
let OTHER_SIDE = 9;
fn mini_card(gm: Game&, g: gui::Gui&, pl: panel::Layout, won: i64, now: f64, ui_pieces: board::Overlay&) -> i64 {
    let at = if won >= 0 { moment(gm, now) - CARD_AT } else { now - gm.drawn_at - DRAW_CARD };
    guard at >= 0.0 else { return panel::NOTHING; }
    let l = pl.board;
    let u = l.scale;
    let fit, button, width = card_size(l);
    let head .= g.faces[gui::LABEL];
    let small .= g.faces[gui::BODY];
    let line = small.ascent - small.descent;
    let other = gm.computer >= 0 && sides_differ(gm.mini);
    var title: u8[..64] = [];
    mini_title(gm, won, title);
    let said = gm.mini_line.len > 0;
    let pieces = l.board.z >= 540.0 * u;
    let spot_h: f32 = if pieces { (104.0 + 28.0 - 10.0) * fit * u } else { 0.0 };
    let say = head.ascent - head.descent + (if said { 6.0 * u + line } else { 0.0 });
    let more = if other { (16.0 * fit + gui::tap_size()) * u } else { 0.0 };
    let first = g.quads.len;
    let card = card_at(gm, pl, width, (80.0 + 28.0) * fit * u + spot_h + say + gui::tap_size() * u + more,
                       if gm.b.has_last { gm.b.last.to } else { -1 });
    gui::panel(g, card);
    var c = gui::inset(card, 40.0 * fit * u);
    var spot = float4 { 0.0, 0.0, 0.0, 0.0 };
    if pieces {
        spot = gui::cut_top(c, 104.0 * fit * u);
        gui::cut_top(c, (28.0 - 10.0) * fit * u);
    }
    gui::text(g, gui::face_that_fits(g, gui::LABEL, title[..], c.z), gui::cut_top(c, head.ascent - head.descent), title[..], 1.0,
              0.0, gui::CENTER);
    if said {
        gui::cut_top(c, 6.0 * u);
        let words = gm.mini_line[..];
        gui::text(g, gui::face_that_fits(g, gui::BODY, words, c.z), gui::cut_top(c, line), words, 0.66, 0.0, gui::CENTER);
    }
    gui::cut_top(c, 28.0 * fit * u);
    let row = gui::cut_top(c, gui::tap_size() * u);
    var ask = panel::NOTHING;
    if other {
        // The other side's row, its word as the side it plays next.
        gui::cut_top(c, 16.0 * fit * u);
        let next = if gm.computer == rules::WHITE { strings::MINI_PLAY_MEN } else { strings::MINI_PLAY_KING };
        if gui::labelled(g, gui::CARD_IDS + 4, gui::cut_top(c, gui::tap_size() * u), gui::NEXT, 28.0, strings::get(next), gui::BODY,
                         gui::MIDDLE) {
            ask = OTHER_SIDE;
        }
    }
    let k = ease_out(clamp(at / 0.7, 0.0, 1.0));
    let end, drop = card_end(g, row, fit, button, u, first, k);
    if end != panel::NOTHING { ask = end; }
    guard pieces else { return ask; }
    spot.y += drop;
    let a = k as f32;
    let n = ui_pieces.len;
    if gm.mini == MINI_CHASE {
        // The four men: those home lit, those taken faint.
        let men, king = chase_now(gm);
        let r = 26.0 * fit * u;
        for i in rules::CHASE_MEN {
            let cell = gui::cell(spot, rules::CHASE_MEN, 1, 2.0 * r, 2.0 * r, 12.0 * fit * u, i);
            panel::piece(ui_pieces, cell, r, rules::WHITE, 0, if i < men { a } else { 0.3 * a }, 0.0);
        }
    } else if won >= 0 {
        panel::piece(ui_pieces, spot, 44.0 * fit * u, won, gm.b.king_look, a, a);
    } else {
        panel::pair(ui_pieces, spot, 44.0 * fit * u, 4.0 * fit * u, a);
    }
    for i in n..ui_pieces.len { ui_pieces[i].win.w = 1.0; }   // on the board, as the card is
    return ask;
}
