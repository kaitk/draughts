// The mini-games (docs/architecture/rules.md, "Mini-games"; rendering.md, "Mini-games"):
// each a row of rules::VARIANTS on a draughts' own board and rules, played as a game is
// but counting for nothing (the shell's trial game), with no hint, lookout, moves' marks,
// or draw offers. The play panel shows the goal in the hint's place, and the end its own
// card: who won in the game's words, the best the shell keeps, back to the list, play
// again, and against the computer the other side.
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
let MINI_HARE = 4;
let MINI_SMALL = 5;         // Mini draughts, on 6×6
let MINI_CATCH = 6;
let MINI_TWO_AHEAD = 7;
let MINIS = 8;

// A mini-game: its name in the player's file (`mini.<id>.<draughts>`), its goal
// (rules::GAME for Fewer men and Mini draughts, games with fewer rows or a smaller
// board), its icon, and its words (strings::MINI_RACE + 3 * the game: its name, idea, and
// goal). Where its sides differ, their names on the setup's tiles (`sides`, white's
// first), on the end's other side (`play`), for who won (`wins`) and whose turn it is
// (`turns`), and how each side's piece shows wherever it shows alone (`looks`): a man (0)
// or crowned (board::CROWN), or its icon (board::HARE, HOUND), as on the board. Whether
// its board or rules depend on the draughts (`draughts`), so its setup offers them: all
// but Hare and hounds, the same game on 8×8 in every draughts, with no captures, and Mini
// draughts, which plays one draughts' rules whatever the player chose (`base`, -1 for the
// player's): Russian's.
struct Mini {
    id:       const u8[:],
    goal:     i64,
    icon:     i64,
    sides:    i64[2] = [strings::COLOR_WHITE, strings::COLOR_BLACK],
    play:     i64[2] = [strings::MINI_PLAY_WHITE, strings::MINI_PLAY_BLACK],
    wins:     i64[2] = [strings::WON_WHITE, strings::WON_BLACK],
    turns:    i64[2] = [strings::TURN_WHITE, strings::TURN_BLACK],
    looks:    i64[2] = [0, 0],
    draughts: bool   = true,
    base:     i64    = -1,
}
let MINI: Mini[MINIS] = [
    Mini { id: "race", goal: rules::KING_WINS, icon: gui::RACE },
    Mini { id: "chase", goal: rules::CHASE, icon: gui::KING, sides: [strings::MINI_THE_MEN, strings::MINI_THE_KING],
           play: [strings::MINI_PLAY_MEN, strings::MINI_PLAY_KING], wins: [strings::MINI_MEN_WIN, strings::MINI_KING_WINS],
           turns: [strings::MINI_MEN_TURN, strings::MINI_KING_TURN], looks: [0, board::CROWN] },
    Mini { id: "giveaway", goal: rules::NO_MOVE_WINS, icon: gui::GIVE },
    Mini { id: "fewer", goal: rules::GAME, icon: gui::FEWER },
    Mini { id: "hare", goal: rules::HARE, icon: gui::HARE, sides: [strings::MINI_THE_HARE, strings::MINI_THE_HOUNDS],
           play: [strings::MINI_PLAY_HARE, strings::MINI_PLAY_HOUNDS], wins: [strings::MINI_HARE_WINS, strings::MINI_HOUNDS_WIN],
           turns: [strings::MINI_HARE_TURN, strings::MINI_HOUNDS_TURN], looks: [board::HARE, board::HOUND], draughts: false },
    Mini { id: "small", goal: rules::GAME, icon: gui::SMALL_BOARD, draughts: false, base: rules::RUSSIAN },
    Mini { id: "catch", goal: rules::CATCH_KING, icon: gui::CATCH, sides: [strings::MINI_THE_KINGS, strings::MINI_THE_LONE_KING],
           play: [strings::MINI_PLAY_KINGS, strings::MINI_PLAY_LONE_KING],
           wins: [strings::MINI_KINGS_WIN, strings::MINI_LONE_KING_WINS],
           turns: [strings::MINI_KINGS_TURN, strings::MINI_LONE_KING_TURN], looks: [board::CROWN, board::CROWN] },
    Mini { id: "two_ahead", goal: rules::TWO_AHEAD, icon: gui::AHEAD, sides: [strings::MINI_AHEAD, strings::MINI_BEHIND],
           play: [strings::MINI_PLAY_AHEAD, strings::MINI_PLAY_BEHIND], wins: [strings::MINI_AHEAD_WINS, strings::MINI_BEHIND_WINS],
           turns: [strings::MINI_AHEAD_TURN, strings::MINI_BEHIND_TURN] },
];
fn mini_name(mini: i64) -> i64 { strings::MINI_RACE + 3 * mini }
fn mini_idea(mini: i64) -> i64 { strings::MINI_RACE_IDEA + 3 * mini }
fn mini_goal(mini: i64) -> i64 { strings::MINI_RACE_GOAL + 3 * mini }

// The row of rules::VARIANTS mini-game `mini` plays on draughts `chosen`, or on its own
// (Mini.base): Fewer men's with `rows` rows of men a side, Mini draughts' Russian 6×6.
fn mini_row(mini: i64, chosen: u8, rows: i64) -> u8 {
    let base = if MINI[mini].base >= 0 { MINI[mini].base as u8 } else { chosen };
    guard mini != MINI_FEWER else { return rules::fewer_row(base, clamp(rows, 1, fewer_most(base))); }
    guard mini != MINI_SMALL else { return rules::small_row(base); }
    return rules::row_of(base, MINI[mini].goal);
}

// The most rows of men Fewer men has on draughts `base`: fewer than the draughts' own.
fn fewer_most(base: u8) -> i64 { min(rules::FEWER_ROWS, rules::VARIANTS[base].rows - 1) }

// Whether the game's sides differ, so a player picks one by its name (King's chase's
// king or men) rather than a color.
fn sides_differ(mini: i64) -> bool { MINI[mini].sides[0] != strings::COLOR_WHITE }

// The look of side `side`'s piece where mini-game `mini` shows it alone (the setup, the
// play panel, the end card): Mini.looks.
fn side_look(mini: i64, side: i64) -> i64 { MINI[mini].looks[clamp(side, 0, 1)] }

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
// idea, or King's chase's score; and its sides' words and pieces where the panel says
// whose turn it is or who won.
fn goal_help(gm: Game&, h: panel::Help&) {
    guard gm.mini >= 0 else { return; }
    // A mini-game's end stands: undo is dim then, as with nothing to take back.
    h.undo = h.undo && !ended(gm);
    h.wins = MINI[gm.mini].wins;
    h.turns = MINI[gm.mini].turns;
    h.looks = [side_look(gm.mini, 0), side_look(gm.mini, 1)];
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
// from the player's side; with a friend who won, by the side's name where the sides
// differ, King's chase's with its score, the winner's first
// (prototypes/minigame.html?view=end&friend=1).
fn mini_title(gm: Game&, won: i64, out: u8[..64]&) {
    out.clear();
    let mine = 1 - gm.computer;
    if gm.mini == MINI_CHASE {
        let men, king = chase_now(gm);
        if gm.computer < 0 {
            let key = if won == rules::WHITE { strings::MINI_MEN_WIN_SCORE } else if won == rules::BLACK { strings::MINI_KING_WINS_SCORE }
                      else { strings::MINI_DRAW_SCORE };
            if won == rules::BLACK { strings::fill_in(out, key, [king, men]); } else { strings::fill_in(out, key, [men, king]); }
        } else if mine == rules::WHITE {
            strings::fill_in(out, strings::MINI_MEN_HOME, [men]);
        } else {
            strings::fill_in(out, strings::MINI_KING_TOOK, [king]);
        }
        return;
    }
    let key = if won < 0 { strings::DRAW } else if gm.computer < 0 { MINI[gm.mini].wins[clamp(won, 0, 1)] }
              else if won == mine { strings::MINI_WON } else { strings::MINI_LOST };
    out.append(strings::get(key));
}

// The mini-game's end card (prototypes/minigame.html?view=end), after a win as soon as
// celebrate's would show and after a draw as draw_card's: King's chase's four men, home
// ones lit and taken ones faint, or the winner's piece (both for a draw), as the side's
// pieces are where the sides differ, else crowned as a game's winner; the title
// (mini_title); the shell's line under it (Game.mini_line); the way back (to the
// mini-games, or Learn: Game.mini_back) and play again, each its icon beside its word; and against the computer the other side, a row
// under them, its piece beside its word. Returns panel::RESTART, panel::BACK, OTHER_SIDE,
// or panel::NOTHING.
let OTHER_SIDE = 9;

// Who met their goal, from the game's winner `won` (-1 a draw): in Catch the king a draw
// is the lone king held out, its goal, so its win on the end card and in its best (the
// user, 2026-12-05).
fn mini_winner(gm: Game&, won: i64) -> i64 { if won < 0 && gm.mini == MINI_CATCH { rules::BLACK } else { won } }

let CARD_ICON = 28.0;       // dp across the end's tiles' icons and the other side's piece
fn mini_card(gm: Game&, g: gui::Gui&, pl: panel::Layout, won: i64, now: f64, ui_pieces: board::Overlay&) -> i64 {
    let at = if won >= 0 { moment(gm, now) - CARD_AT } else { now - gm.drawn_at - DRAW_CARD };
    let met = mini_winner(gm, won);
    guard at >= 0.0 else { return panel::NOTHING; }
    let l = pl.board;
    let u = l.scale;
    let fit, button, narrow = card_size(l);
    let head .= g.faces[gui::LABEL];
    let small .= g.faces[gui::BODY];
    let line = small.ascent - small.descent;
    let other = gm.computer >= 0;
    var title: u8[..64] = [];
    mini_title(gm, met, title);
    let said = gm.mini_line.len > 0;
    let pieces = l.board.z >= 540.0 * u;
    let spot_h: f32 = if pieces { (104.0 + 28.0 - 10.0) * fit * u } else { 0.0 };
    let say = head.ascent - head.descent + (if said { 6.0 * u + line } else { 0.0 });
    let more = if other { (16.0 * fit + gui::tap_size()) * u } else { 0.0 };
    // As wide as the two tiles' words need side by side, within the board.
    let back_word = strings::get(gm.mini_back);
    let again_word = strings::get(strings::MINI_PLAY_AGAIN);
    let gap = 20.0 * fit * u;
    let rim = 40.0 * fit * u;
    let tile_w = max(button * u, max(gui::labelled_width(g, CARD_ICON, back_word, gui::BODY),
                                     gui::labelled_width(g, CARD_ICON, again_word, gui::BODY)));
    let width = min(max(narrow, 2.0 * (tile_w + rim) + gap), l.board.z);
    let first = g.quads.len;
    let card = card_at(gm, pl, width, (80.0 + 28.0) * fit * u + spot_h + say + gui::tap_size() * u + more,
                       if gm.b.has_last { gm.b.last.to } else { -1 });
    gui::panel(g, card);
    var c = gui::inset(card, rim);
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
    let cell_w = 0.5 * (row.z - gap);
    var ask = panel::NOTHING;
    if gui::labelled(g, gui::CARD_IDS, gui::cell(row, 2, 1, cell_w, row.w, gap, 0), gui::BACK, CARD_ICON, back_word, gui::BODY,
                     gui::MIDDLE) {
        ask = panel::BACK;
    }
    if gui::labelled(g, gui::CARD_IDS + 1, gui::cell(row, 2, 1, cell_w, row.w, gap, 1), gui::RESTART, CARD_ICON, again_word,
                     gui::BODY, gui::MIDDLE, gui::PRIMARY) {
        ask = panel::RESTART;
    }
    // The other side's row: its piece beside its word, as the side the player takes next.
    var next_at = float4 { 0.0, 0.0, 0.0, 0.0 };
    let next = gm.computer;
    if other {
        gui::cut_top(c, 16.0 * fit * u);
        let r = gui::cut_top(c, gui::tap_size() * u);
        let word = strings::get(play_side(gm.mini, next));
        if gui::labelled(g, gui::CARD_IDS + 4, r, gui::NO_ICON, 0.0, "", gui::BODY, gui::MIDDLE) { ask = OTHER_SIDE; }
        let s = CARD_ICON * u;
        let shown = gui::face_that_fits(g, gui::BODY, word, r.z - gui::labelled_width(g, CARD_ICON, "", gui::BODY));
        var w = gui::center(r, s + gui::PAD * u + gui::text_width(g, shown, word), r.w);
        next_at = gui::center(gui::cut_left(w, s), s, s);
        gui::cut_left(w, gui::PAD * u);
        gui::text(g, shown, w, word, 1.0, 0.0, gui::LEFT);
    }
    let k = ease_out(clamp(at / 0.7, 0.0, 1.0));
    let drop = card_settle(g, u, first, k);
    let a = k as f32;
    let n = ui_pieces.len;
    if other {
        next_at.y += drop;
        panel::piece(ui_pieces, next_at, 0.5 * next_at.z, next, side_look(gm.mini, next), a, 0.0);
    }
    if pieces {
        spot.y += drop;
        if gm.mini == MINI_CHASE {
            // The four men: those home lit, those taken faint.
            let men, king = chase_now(gm);
            let r = 26.0 * fit * u;
            for i in rules::CHASE_MEN {
                let cell = gui::cell(spot, rules::CHASE_MEN, 1, 2.0 * r, 2.0 * r, 12.0 * fit * u, i);
                panel::piece(ui_pieces, cell, r, rules::WHITE, 0, if i < men { a } else { 0.3 * a }, 0.0);
            }
        } else if met >= 0 {
            let look = if sides_differ(gm.mini) { side_look(gm.mini, met) } else { gm.b.king_look };
            panel::piece(ui_pieces, spot, 44.0 * fit * u, met, look, a, a);
        } else {
            panel::pair(ui_pieces, spot, 44.0 * fit * u, 4.0 * fit * u, a, [side_look(gm.mini, 0), side_look(gm.mini, 1)]);
        }
    }
    for i in n..ui_pieces.len { ui_pieces[i].win.w = 1.0; }   // on the board, as the card is
    return ask;
}

// The words of the end's tile that plays mini-game `mini` again from `side`: by the
// side's name where the sides differ, else by its color.
fn play_side(mini: i64, side: i64) -> i64 { MINI[mini].play[clamp(side, 0, 1)] }
