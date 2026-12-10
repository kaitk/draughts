// The mini-games' list (prototypes/minigames.html; rendering.md, "Mini-games"): back and
// the title, as the puzzles' library has them but with no draughts switch (each game whose
// draughts matter picks it in its setup), over a glass row per game: its icon on a disc,
// its name, its idea in a line, and the best kept over every draughts (Mini draughts' in
// Russian, the only one it plays), the highest level beaten or King's chase's most men of
// four on either side. A row opens home's setup in the mini-games' mode. No board shows
// behind it.
namespace minis;
import std;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import game from "../game";
import strings from "../../strings";

// What the screen asks for: the shared asks and its own, on from gui::ASK_OWN; frame
// returns the game beside GAME.
let NOTHING = gui::ASK_NOTHING;
let BACK = gui::ASK_BACK;   // home
let GAME = gui::ASK_OWN;     // a game's row tapped

// The widget ids, from gui::MINIS_IDS, each on from the one before; test/gui/ids keeps
// IDS_END inside the range.
let BACK_ID = gui::MINIS_IDS;
let ROW_IDS = BACK_ID + 1;          // a game's row, by game::MINI_RACE..
let LIST = ROW_IDS + game::MINIS;   // the rows' scrolling list
let IDS_END = LIST + 1;

let COLUMN = 520.0;         // dp a row is wide at most, two to a line in landscape
let ROW_H = 140.0;          // dp a row is tall, ROW_PHONE on a phone
let ROW_PHONE = 104.0;
let DISC = 80.0;            // dp across the icon's disc, DISC_PHONE on a phone
let DISC_PHONE = 64.0;

// Declares the list in `area`, the screen's safe area, with the player's bests `best`
// (settings::Settings.mini_best), each draughts'. Returns BACK, GAME with the game tapped,
// or NOTHING.
fn frame(ui_pieces: board::Overlay&, g: gui::Gui&, area: float4, best: i64[2][3][game::MINIS]&) -> i64, i64 {
    let u = g.scale;
    ui_pieces.clear();
    let landscape = area.z >= area.w;
    let phone = gui::phone(area, u);
    let page = gui::inset(area, (if phone { picker::MARGIN_PHONE } else { picker::MARGIN }) * u);
    let gap = gui::PAD * u;
    let row_h = (if phone { ROW_PHONE } else { ROW_H }) * u;
    let cols = if landscape && page.z >= 2.0 * picker::NARROWEST * u + gap { 2 } else { 1 };
    let col_w = min((page.z - (cols - 1) * gap) / cols, COLUMN * u);
    let w = cols * col_w + (cols - 1) * gap;
    let x = page.x + floor(0.5 * (page.z - w) + 0.5);
    // The head over the rows, as wide as they are: back and the title.
    var pick = NOTHING;
    var item = -1;
    var unused = 0;
    let tapped, no_switch, head = picker::head_with_switch(g, BACK_ID, BACK_ID, x, page.y, w, gap, strings::HOME_MINIGAMES,
                                                           unused, -1, false, false);
    if tapped { pick = BACK; }
    // The rows, centered down the room under the head, scrolling where they don't fit.
    let lines = (game::MINIS + cols - 1) / cols;
    let all = lines * row_h + (lines - 1) * gap;
    let list_top = page.y + head;
    let room = page.y + page.w - list_top;
    let view = float4 { area.x, list_top, area.z, g.insets.w + area.y + area.w - list_top };
    let off = gui::scroll_begin(g, LIST, view, all + gui::PAD_WIDE * u);
    let y = list_top + max(0.0, floor(0.5 * (room - all) + 0.5)) - off;
    for mini in game::MINIS {
        let r = float4 { x + (mini % cols) * (col_w + gap), y + (mini / cols) * (row_h + gap), col_w, row_h };
        if row(ui_pieces, g, r, mini, best_over_draughts(best[mini], game::MINI[mini].base), phone) {
            pick = GAME;
            item = mini;
        }
    }
    gui::scroll_end(g);
    return pick, item;
}

// A game's best on each side over every draughts (-1 where none was played): the list
// shows what the player has done in the game, whichever draughts it was in; a game played
// in one draughts only (`base`, Mini.base) its best there.
fn best_over_draughts(best: i64[2][3]&, base: i64) -> i64[2] {
    var most: i64[2] = [-1, -1];
    for d in 3 {
        guard base < 0 || d == settings::draughts_index(base) else { continue; }
        for side in 2 { most[side] = max(most[side], best[d][side]); }
    }
    return most;
}

// A game's row in r: its icon on a disc of the glow at 20%, its name, its idea (not on
// a phone in landscape's short row), and the best kept (`best`, white's or the men's then
// black's or the king's). True when tapped.
fn row(ui_pieces: board::Overlay&, g: gui::Gui&, r: float4, mini: i64, best: i64[2], phone: bool) -> bool {
    let u = g.scale;
    gui::glass(g, r, 24.0);
    let tapped = gui::tile(g, ROW_IDS + mini, r, gui::NO_ICON, gui::ROW, 24.0);
    if mini == 0 { gui::mark_primary(g, ROW_IDS); }     // the keys' first press: the first game
    var c = r;
    gui::cut_left(c, (if phone { 14.0 } else { 24.0 }) * u);
    gui::cut_right(c, (if phone { 14.0 } else { 24.0 }) * u);
    let m = (if phone { DISC_PHONE } else { DISC }) * u;
    let disc = gui::center(gui::cut_left(c, m), m, m);
    gui::glow_fill(g, disc, 0.2, 0.5 * m);
    let s = 0.52 * m;
    gui::glyph_icon(g, gui::center(disc, s, s), game::MINI[mini].icon, gui::PLAIN, 0.0, 1.0);
    gui::cut_left(c, (if phone { 16.0 } else { 20.0 }) * u);
    let name_h = picker::line_h(g, gui::LABEL);
    let idea_h = picker::line_h(g, gui::SMALL);
    let best_h = 28.0 * u;
    let idea = !phone || r.w >= name_h + idea_h + best_h + 30.0 * u;
    let tall = name_h + (if idea { 4.0 * u + idea_h } else { 0.0 }) + 8.0 * u + best_h;
    var b = gui::center(c, c.z, tall);
    let name = strings::get(game::mini_name(mini));
    gui::text(g, gui::face_that_fits(g, gui::LABEL, name, b.z), gui::cut_top(b, name_h), name, 1.0, 0.0, gui::LEFT);
    if idea {
        gui::cut_top(b, 4.0 * u);
        let words = strings::get(game::mini_idea(mini));
        gui::text(g, gui::face_that_fits(g, gui::SMALL, words, b.z), gui::cut_top(b, idea_h), words, 0.66, 0.0, gui::LEFT);
    }
    gui::cut_top(b, 8.0 * u);
    best_line(ui_pieces, g, gui::cut_top(b, best_h), mini, best);
    return tapped;
}

// The best kept in r: King's chase's men of four as the king and as the men, each side's
// piece before it; the others' highest level beaten on either side, a check and its pips
// before its name; or that none has been played, or won.
fn best_line(ui_pieces: board::Overlay&, g: gui::Gui&, r: float4, mini: i64, best: i64[2]) {
    let u = g.scale;
    var c = r;
    let k = 22.0 * u;
    if mini == game::MINI_CHASE && (best[0] >= 0 || best[1] >= 0) {
        // The king's first, as the list's prototype.
        for i in 2 {
            let side = 1 - i;
            guard best[side] >= 0 else { continue; }
            game::add_ui_piece(ui_pieces, gui::cut_left(c, 2.0 * k), 0.5 * k, side, if side == rules::BLACK { board::CROWN } else { 0 },
                               1.0, false);
            gui::cut_left(c, 6.0 * u);
            var n: u8[..64] = [];
            strings::fill_in(n, strings::MINI_OF_FOUR, [best[side]]);
            let w = gui::text_width(g, gui::BODY, n[..]);
            gui::text(g, gui::BODY, gui::cut_left(c, w), n[..], 1.0, 0.0, gui::LEFT);
            gui::cut_left(c, 18.0 * u);
        }
        return;
    }
    let level = max(best[0], best[1]);
    guard level > 0 else {
        let words = strings::get(if level < 0 { strings::MINI_NOT_PLAYED } else { strings::MINI_NOT_WON });
        gui::text(g, gui::BODY, c, words, 0.66, 0.0, gui::LEFT);
        return;
    }
    gui::glyph_icon(g, gui::center(gui::cut_left(c, k), k, k), gui::CHECK, gui::ON, 0.0, 1.0);
    gui::cut_left(c, 8.0 * u);
    gui::pips(g, gui::cut_left(c, 40.0 * u), level, 1.0);
    gui::cut_left(c, 8.0 * u);
    gui::text(g, gui::BODY, c, strings::get(home::LEVEL_KEYS[level - 1]), 1.0, 0.0, gui::LEFT);
}
