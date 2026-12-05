// Learn (prototypes/learn.html; rendering.md, "Learn"): back, the title, and the draughts
// switch, as the puzzles' library has them, over How to play and Rules in action side by
// side, then First steps' heading and its three sets. Each row a glass card: its icon on
// a disc, its name, a line saying what it is, and its progress, How to play's steps and a
// set's levels as dots (a check once all are done), Rules in action's stars with a bar.
// Nothing is locked. How to play's row is lit, a ring in the glow round it, until it is
// played to its end in the draughts shown. In portrait one column, the switch under the
// title. No board shows behind it.
namespace learning;
import std;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import game from "../game";
import strings from "../../strings";

// What the screen asks for: the shared asks and its own, on from gui::ASK_OWN; frame
// returns the set beside SET.
let NOTHING = gui::ASK_NOTHING;
let BACK = gui::ASK_BACK;   // home
let SWITCHED = gui::ASK_OWN; // other draughts chosen on the switch
let HOW = gui::ASK_OWN + 1; // How to play's row
let RULES = gui::ASK_OWN + 2; // Rules in action's
let SET = gui::ASK_OWN + 3; // a First steps set's, with the set

// The widget ids, from gui::LEARN_IDS, each on from the one before; test/gui/ids keeps
// IDS_END inside the range.
let BACK_ID = gui::LEARN_IDS;
let SWITCH_IDS = BACK_ID + 1;       // the draughts switch's tiles (settings::DRAUGHTS)
let HOW_ID = SWITCH_IDS + 3;
let RULES_ID = HOW_ID + 1;
let SET_IDS = RULES_ID + 1;         // a set's row, by first_steps::WALK..
let LIST = SET_IDS + first_steps::SETS; // the rows' scrolling list
let IDS_END = LIST + 1;

let WIDEST = 1180.0;        // dp the rows take across at most
let BIG_H = 128.0;          // dp How to play's and Rules in action's rows are tall,
let SET_H = 120.0;          // a set's,
let SHORT_H = 92.0;         // either in a short landscape (under SHORT dp tall),
let SHORT = 600.0;
let PORTRAIT_H = 104.0;     // and either in one column
let DISC = 72.0;            // dp across a row's icon's disc, DISC_SHORT in a short landscape
let DISC_SHORT = 56.0;
let DOT = 11.0;             // the progress's dots,
let DOT_GAP = 6.0;
let GOT_H = 22.0;           // and their line, the check's size

// What each row shows: How to play's steps played of those it has, lit until all are;
// Rules in action's stars won of those there are; and each set's levels done.
struct Progress {
    how:       i64 = 0,
    how_steps: i64 = 10,
    won:       i64 = 0,
    stars:     i64 = 0,
    sets:      i64[first_steps::SETS] = [0; first_steps::SETS],
}

fn line_h(g: gui::Gui&, face: i64) -> f32 { g.faces[face].ascent - g.faces[face].descent }

// The title in r, bare on the photograph, as the library's.
fn title(g: gui::Gui&, r: float4) {
    let name = strings::get(strings::LEARN_TITLE);
    let face = gui::face_that_fits(g, gui::LABEL, name, r.z);
    gui::shadowed(g, face, gui::center(r, r.z, line_h(g, face)), name, gui::LEFT);
}

// Declares the page in `area`, the screen's safe area, showing `got` in draughts
// `variant`, the switch's. Returns BACK, SWITCHED (having set `variant`), HOW, RULES, SET
// with the set tapped, or NOTHING.
fn frame(g: gui::Gui&, area: float4, got: Progress&, variant: i64&) -> i64, i64 {
    let u = g.scale;
    let landscape = area.z >= area.w;
    let phone = gui::phone(area, u);
    let short = landscape && area.w < SHORT * u;
    let page = gui::inset(area, (if phone { picker::MARGIN_PHONE } else { picker::MARGIN }) * u);
    let gap = (if short { 12.0 } else { 16.0 }) * u;
    let across = (if short { 14.0 } else { 20.0 }) * u;
    let wide = landscape && page.z >= 2.0 * picker::NARROWEST * u + across;
    let w = min(page.z, WIDEST * u);
    let x = page.x + floor(0.5 * (page.z - w) + 0.5);
    // The head over the rows, as the mini-games' list's: back, the title, the switch at
    // the right, or under them in a row of its own where they don't fit.
    let sw_w = picker::switch_width(g);
    let sw_h = picker::switch_row_h() * u;
    let rest = picker::HEAD_GAP * u + gui::text_width(g, gui::LABEL, strings::get(strings::LEARN_TITLE)) + 24.0 * u + sw_w;
    let worded = picker::back_w(g) + rest <= w;
    let beside = worded || gui::tap_size() * u + rest <= w;
    let named = worded || !beside;
    var pick = NOTHING;
    var item = -1;
    let tapped, trail, top = gui::head(g, BACK_ID, float4 { x, page.y, w, gui::tap_size() * u }, strings::get(strings::NAV_BACK),
                                       if named { picker::back_w(g) } else { gui::tap_size() * u },
                                       if named { gui::MIDDLE } else { gui::ARROW_ONLY }, picker::HEAD_GAP * u,
                                       if beside { sw_w } else { 0.0 }, if beside { 24.0 * u } else { 0.0 });
    if tapped { pick = BACK; }
    let rim = picker::SWITCH_PAD * u;
    let sw = if beside { float4 { trail.x, trail.y - rim, sw_w, sw_h } }
             else { float4 { x, page.y + gui::tap_size() * u + gap, w, sw_h } };
    title(g, top);
    if picker::switch(g, sw, variant, SWITCH_IDS) {
        gui::scroll_set(g, LIST, 0.0);
        pick = SWITCHED;
    }
    let head = if beside { gui::tap_size() * u + gap } else { gui::tap_size() * u + gap + sw_h + gap };
    // The rows: two lines and the heading between them side by side, or one column.
    let big_h = (if !wide { PORTRAIT_H } else if short { SHORT_H } else { BIG_H }) * u;
    let set_h = (if !wide { PORTRAIT_H } else if short { SHORT_H } else { SET_H }) * u;
    let heading_h = if wide { line_h(g, gui::LABEL) } else { line_h(g, gui::LABEL) + 2.0 * u + line_h(g, gui::SMALL) };
    let lead = (if short { 2.0 } else { 8.0 }) * u;     // over the heading, past the gap
    let all = if wide { big_h + gap + lead + heading_h + gap + set_h }
              else { 2.0 * big_h + gap + lead + heading_h + gap + 3.0 * set_h + 3.0 * gap };
    let list_top = page.y + head;
    let room = page.y + page.w - list_top;
    let view = float4 { area.x, list_top, area.z, g.insets.w + area.y + area.w - list_top };
    let off = gui::scroll_begin(g, LIST, view, all + gui::PAD_WIDE * u);
    var y = list_top + (if wide { max(0.0, floor(0.5 * (room - all) + 0.5)) } else { 0.0 }) - off;
    let half = if wide { floor(0.5 * (w - across) + 0.5) } else { w };
    let how_r = float4 { x, y, half, big_h };
    let rules_r = if wide { float4 { x + w - half, y, half, big_h } } else { float4 { x, y + big_h + gap, w, big_h } };
    y = rules_r.y + big_h + gap + lead;
    // How to play, lit until it is played to its end; Rules in action.
    let lit = got.how < got.how_steps;
    if row(g, HOW_ID, how_r, gui::HOW, strings::HOW_TITLE, strings::LEARN_HOW_LINE, lit, short && wide) { pick = HOW; }
    progress_dots(g, got_line(g, how_r, short && wide), got.how, got.how_steps);
    if row(g, RULES_ID, rules_r, gui::BOOK, strings::LEARN_RULES, strings::LEARN_RULES_LINE, false, short && wide) { pick = RULES; }
    rules_got(g, rules_r, got.won, got.stars, short && wide);
    // First steps' heading, its line beside it, or under it in one column.
    var hr = float4 { x + 4.0 * u, y, w - 8.0 * u, heading_h };
    let name = strings::get(strings::LEARN_FIRST);
    let line = strings::get(strings::LEARN_FIRST_LINE);
    if wide {
        let nw = gui::text_width(g, gui::LABEL, name);
        gui::shadowed(g, gui::LABEL, gui::cut_left(hr, nw), name, gui::LEFT);
        gui::cut_left(hr, 14.0 * u);
        let sf = gui::face_that_fits(g, gui::BODY, line, hr.z);
        let lr = float4 { hr.x, hr.y + g.faces[gui::LABEL].ascent - g.faces[sf].ascent, hr.z, line_h(g, sf) };
        gui::shadowed(g, sf, lr, line, gui::LEFT);
    } else {
        gui::shadowed(g, gui::face_that_fits(g, gui::LABEL, name, hr.z), gui::cut_top(hr, line_h(g, gui::LABEL)), name, gui::LEFT);
        gui::cut_top(hr, 2.0 * u);
        gui::shadowed(g, gui::face_that_fits(g, gui::SMALL, line, hr.z), hr, line, gui::LEFT);
    }
    y += heading_h + gap;
    // The sets, three in a line or one under another.
    let third = if wide { floor((w - 2.0 * across) / 3.0) } else { w };
    for set in first_steps::SETS {
        let r = if wide { float4 { x + set * (third + across), y, if set == 2 { x + w - (x + 2.0 * (third + across)) } else { third }, set_h } }
                else { float4 { x, y + set * (set_h + gap), w, set_h } };
        // A short landscape's narrow row leaves its line out.
        let narrow = short && wide;
        if row(g, SET_IDS + set, r, first_steps::ICONS[set], first_steps::name_key(set), first_steps::idea_key(set), false, narrow,
               narrow) {
            pick = SET;
            item = set;
        }
        progress_dots(g, got_line(g, r, narrow, narrow), got.sets[set], first_steps::LEVELS);
    }
    gui::scroll_end(g);
    return pick, item;
}

// Where a row's words go in r: past its padding, its disc, and their gap.
fn words_of(g: gui::Gui&, r: float4, short: bool) -> float4 {
    let u = g.scale;
    var c = r;
    gui::cut_left(c, (if short { 16.0 } else { 22.0 }) * u);
    gui::cut_right(c, (if short { 16.0 } else { 22.0 }) * u);
    gui::cut_left(c, (if short { DISC_SHORT } else { DISC }) * u);
    gui::cut_left(c, (if short { 14.0 } else { 18.0 }) * u);
    return c;
}

// How tall a row's words are: the name, its line (not where it is left out), and the
// progress's line under them.
fn words_h(g: gui::Gui&, short: bool, no_line: bool) -> f32 {
    let u = g.scale;
    return line_h(g, gui::LABEL) + (if no_line { 0.0 } else { line_h(g, gui::SMALL) }) + (if short { 6.0 } else { 8.0 }) * u + GOT_H * u;
}

// The progress's line in row r, under its name and line.
fn got_line(g: gui::Gui&, r: float4, short: bool, no_line: bool = false) -> float4 {
    let c = words_of(g, r, short);
    let h = words_h(g, short, no_line);
    let top = c.y + floor(0.5 * (c.w - h) + 0.5);
    return float4 { c.x, top + h - GOT_H * g.scale, c.z, GOT_H * g.scale };
}

// A row in r: a glass card, its icon on a disc of the glow (at 40% `lit`, then a ring in
// the glow round the card; else 20%), its name, and its line (left out with `no_line`).
// True when tapped.
fn row(g: gui::Gui&, id: i64, r: float4, icon: i64, name_key: i64, line_key: i64, lit: bool, short: bool,
       no_line: bool = false) -> bool {
    let u = g.scale;
    gui::glass(g, r, 24.0);
    let tapped = gui::tile(g, id, r, gui::NO_ICON, gui::ROW, 24.0);
    if lit { gui::add(g, gui::Quad { rect: r, look: float4 { gui::RING, 24.0 * u, 1.0, 2.0 }, extra: float4 { u, 0.0, 0.0, 0.0 } }); }
    var c = r;
    gui::cut_left(c, (if short { 16.0 } else { 22.0 }) * u);
    let m = (if short { DISC_SHORT } else { DISC }) * u;
    let disc = gui::center(gui::cut_left(c, m), m, m);
    gui::glow_fill(g, disc, if lit { 0.4 } else { 0.2 }, 0.5 * m);
    let s = 0.53 * m;
    gui::glyph_icon(g, gui::center(disc, s, s), icon, gui::PLAIN, 0.0, 1.0);
    let w = words_of(g, r, short);
    let h = words_h(g, short, no_line);
    var b = float4 { w.x, w.y + floor(0.5 * (w.w - h) + 0.5), w.z, h };
    let name = strings::get(name_key);
    gui::text(g, gui::face_that_fits(g, gui::LABEL, name, b.z), gui::cut_top(b, line_h(g, gui::LABEL)), name, 1.0, 0.0, gui::LEFT);
    if !no_line {
        let words = strings::get(line_key);
        gui::text(g, gui::face_that_fits(g, gui::SMALL, words, b.z), gui::cut_top(b, line_h(g, gui::SMALL)), words, 0.66, 0.0,
                  gui::LEFT);
    }
    return tapped;
}

// Progress as dots in r: `done` of `n` lit, a check before them once all are.
fn progress_dots(g: gui::Gui&, r: float4, done: i64, n: i64) {
    let u = g.scale;
    var c = r;
    if done >= n && n > 0 {
        let k = GOT_H * u;
        gui::glyph_icon(g, gui::center(gui::cut_left(c, k), k, k), gui::CHECK, gui::ON, 0.0, 1.0);
        gui::cut_left(c, 8.0 * u);
    }
    let d = DOT * u;
    for i in n {
        let o = float4 { c.x + i * (DOT + DOT_GAP) * u, c.y + 0.5 * (c.w - d), d, d };
        guard o.x + d <= c.x + c.z else { break; }
        if i < done { gui::glow_fill(g, o, 1.0, 0.5 * d); }
        else { gui::rounded_rect(g, o, float4 { 1.0, 1.0, 1.0, 0.22 }, 0.5 * d); }
    }
}

// Rules in action's stars in row r: a star and "won / all" at the name's right, and a bar
// under the name as far as they go.
fn rules_got(g: gui::Gui&, r: float4, won: i64, all: i64, short: bool) {
    let u = g.scale;
    let w = words_of(g, r, short);
    let h = words_h(g, short, false);
    var top = float4 { w.x, w.y + floor(0.5 * (w.w - h) + 0.5), w.z, line_h(g, gui::LABEL) };
    var n: u8[..64] = [];
    strings::fill_in(n, strings::PUZZLES_STARS, [won, all]);
    let tw = gui::text_width(g, gui::BODY, n[..]);
    gui::text(g, gui::BODY, gui::cut_right(top, tw), n[..], 0.8, 0.0, gui::RIGHT);
    gui::cut_right(top, 6.0 * u);
    let k = 18.0 * u;
    gui::glyph_icon(g, gui::center(gui::cut_right(top, k), k, k), gui::STAR, gui::ON, 0.0, 1.0);
    let line = got_line(g, r, short);
    let bar = gui::center(line, line.z, 8.0 * u);
    gui::rounded_rect(g, bar, float4 { 1.0, 1.0, 1.0, 0.12 }, 4.0 * u);
    let k2 = (won as f32) / max(1, all);
    if k2 > 0.0 { gui::glow_fill(g, float4 { bar.x, bar.y, bar.z * k2, bar.w }, 1.0, 4.0 * u); }
}
