// The puzzles to pick from (rendering.md, "Controls", Puzzle picker;
// docs/architecture/puzzles.md, "The screen"): the library, a glass row per theme under
// back, the title, the puzzle rating, and the draughts switch, over Today's row and a row
// per theme; and a theme's page, its levels each a row of the puzzles' tiles, and its
// Practice beside them (under them in portrait) where the library has puzzles of the
// theme. Nothing is locked. Learn's theme, Rules in action, is opened from Learn, not
// here. No board shows behind it.
namespace picker;
import std;
import vec;

import gui from "../gui";
import strings from "../../strings";
import puzzles from "../puzzles";

// What the screen asks for: the shared asks (gui::ASK_NOTHING..) and its own, on from
// gui::ASK_OWN; frame returns which puzzle beside PUZZLE and TODAY, the theme beside
// PRACTICE.
let NOTHING = gui::ASK_NOTHING;
let BACK = gui::ASK_BACK;   // home
let SHOWN = gui::ASK_SHOWN; // a theme's page opened or left: drawn again
let SWITCHED = gui::ASK_OWN; // other draughts chosen on the library's switch
let PRACTICE = gui::ASK_OWN + 1; // a theme's Practice played, by the theme
let PUZZLE = gui::ASK_OWN + 2; // a puzzle tapped, by its index in puzzles::all
let TODAY = gui::ASK_OWN + 3; // one of today's puzzles tapped, by its place in them

// The widget ids, from gui::PICKER_IDS, each on from the one before by as many as it
// takes, so no two meet; test/gui/ids keeps IDS_END inside the picker's range.
let BACK_ID = gui::PICKER_IDS;
let THEME_IDS = BACK_ID + 1;        // the themes' rows, one a theme
let SWITCH_IDS = THEME_IDS + puzzles::THEMES; // the draughts switch's tiles (settings::DRAUGHTS)
let TODAY_IDS = SWITCH_IDS + 3;     // today's tiles
let TODAY_ID = TODAY_IDS + puzzles::MAX_DAILY; // Today's row's head, its mark and words (today_row)
let PRACTICE_ID = TODAY_ID + 1;     // a theme's Practice's play
let LIBRARY_LIST = PRACTICE_ID + 1; // the scrolling lists (gui::scroll_begin): the library,
let PAGE_LIST = LIBRARY_LIST + 1;   // and a theme's page, plus the theme
let PUZZLE_IDS = PAGE_LIST + puzzles::THEMES; // a puzzle's tile, by its index in puzzles::all
let IDS_END = PUZZLE_IDS + puzzles::MAX_PUZZLES;

let MARKS = [gui::BOOK, gui::JUMPS, gui::CROWN, gui::TARGET, gui::KING, gui::SHIELD];
let NAMES = [strings::LEARN_RULES, strings::THEME_CAPTURES, strings::THEME_CROWNING, strings::THEME_SHOTS,
             strings::THEME_KING_SHOTS, strings::THEME_SAFE_MOVE];
let LEVEL_NAMES = [strings::PUZZLES_LEVEL1, strings::PUZZLES_LEVEL2, strings::PUZZLES_LEVEL3];
let COLUMN = 600.0;         // dp a column of the library takes at most
let NARROWEST = 420.0;      // and at least where it goes to two in landscape for the width
let MARGIN = 24.0;          // dp round the library and a theme's page, and between back's column and the rest,
let MARGIN_PHONE = 16.0;    // round them on a phone
let HEAD_GAP = 20.0;        // dp between back and the library's title, as settings' head

// How many of a theme's puzzles have stars.
fn solved(stars: const u8[:], theme: i64) -> i64 {
    var n = 0;
    for p in puzzles::all.list { if p.theme == theme && stars[p.id] > 0 { n++; } }
    return n;
}

// Whether half of Rules in action (the course's Learn theme) is solved in any draughts:
// one of the ways a player is past the basics (shell::past_basics).
fn rules_half_solved(s: settings::Settings&) -> bool {
    for set in puzzles::SETS {
        let k, n = learn_solved(s.stars[set], set);
        if n > 0 && k >= (n + 1) / 2 { return true; }
    }
    return false;
}

// How many of the Learn puzzles of the built-in set of `set` have stars, and how many it has.
fn learn_solved(stars: const u8[:], set: i64) -> i64, i64 {
    let c .= puzzles::course(set as u8);
    var k = 0;
    var n = 0;
    for id, i in c.ids {
        guard c.themes[i] == puzzles::LEARN else { continue; }
        n++;
        if id >= 1 && id < stars.len && stars[id] > 0 { k++; }
    }
    return k, n;
}

// Whether a theme has a Practice: the library has puzzles of it (Russian's and
// Brazilian's hold only Captures, Crowning, and Shots).
fn has_practice(theme: i64) -> bool {
    for e in puzzles::library.list { if e.theme == theme { return true; } }
    return false;
}

// The level of today's puzzle k of n, its bars: the warm-up 1, the middle ones 2, the
// stretch 3 (puzzles::target's shape).
fn slot_level(k: i64, n: i64) -> i64 { if k == 0 { 1 } else if k == n - 1 { 3 } else { 2 } }

// Today's dots: n of them DOT dp across and DOT_GAP apart, centered in r,
// those with stars in `won` filled in the glow, puzzle `ring` (or none, -1) ringed in it,
// the rest dim; home's note and over a daily puzzle's next. Smaller where r is narrower
// than they want (ten over a phone's next).
let DOT = 14.0;
let DOT_GAP = 7.0;
fn dots(g: gui::Gui&, r: float4, n: i64, won: const u8[:], ring: i64) {
    let size = DOT * g.scale;
    let space = DOT_GAP * g.scale;
    let k_fit = min(1.0, r.z / max(1.0, n * size + (n - 1) * space));
    let d = floor(size * k_fit + 0.5);
    let gap = space * k_fit;
    for k in n {
        let c = gui::cell(r, n, 1, d, d, gap, k);
        if won[k] > 0 { gui::glow_fill(g, c, 1.0, 0.5 * d); }
        else if k == ring {
            gui::add(g, gui::Quad { rect: c, look: float4 { gui::RING, 0.5 * d, 1.0, 3.0 }, extra: float4 { g.scale, 0.0, 0.0, 0.0 } });
        }
        else { gui::rounded_rect(g, c, float4 { 1.0, 1.0, 1.0, 0.3 }, 0.5 * d); }
    }
}

// How wide n of today's dots want to be, at u pixels a dp.
fn dots_w(n: i64, u: f32) -> f32 { (n * DOT + (n - 1) * DOT_GAP) * u }

// How many of today's puzzles are solved.
fn today_solved(t: settings::Today&) -> i64 {
    var n = 0;
    for k in t.picked.list.len { if t.stars[k] > 0 { n++; } }
    return n;
}

// The first puzzle of a theme without stars, as its index in puzzles::all, or -1.
fn first_open(stars: const u8[:], theme: i64) -> i64 {
    for p, i in puzzles::all.list { if p.theme == theme && stars[p.id] == 0 { return i; } }
    return -1;
}

// The stars won and those there are, for home's note.
fn totals(stars: const u8[:]) -> i64, i64 {
    var won = 0;
    for p in puzzles::all.list { won += stars[p.id]; }
    return won, 3 * puzzles::all.list.len;
}

// How many puzzles a theme's level has, and the index in puzzles::all of its k-th.
fn level_count(theme: i64, level: i64) -> i64 {
    var n = 0;
    for p in puzzles::all.list { if p.theme == theme && p.level == level { n++; } }
    return n;
}
fn level_nth(theme: i64, level: i64, k: i64) -> i64 {
    var n = 0;
    for p, i in puzzles::all.list {
        guard p.theme == theme && p.level == level else { continue; }
        if n == k { return i; }
        n++;
    }
    return -1;
}

fn line_h(g: gui::Gui&, face: i64) -> f32 { g.faces[face].ascent - g.faces[face].descent }

// Declares the screen in `area`, the screen's safe area, with the stars won so far and
// the player's puzzle `rating` beside the title: the library while `theme` is -1, else
// that theme's page. Sets `spot` to the tile of the puzzle tapped, or else of puzzle `at`
// (an index in puzzles::all, or -1 for none: on a page, its Practice's play), which a
// puzzle's board grows out of and shrinks back into. Returns BACK, SHOWN (having set
// `theme`), SWITCHED (having set `variant`, the player's draughts, from the library's
// switch), PUZZLE with the index in puzzles::all of the puzzle tapped, PRACTICE with the
// theme, or NOTHING, and the puzzle (-1 for none).
//
// With `today`, the player's daily puzzles in the set, and `today_at` the one
// playing (its place in them, or -1), whose tile the board grows out of: a tap on one
// returns TODAY and its place.
fn frame(g: gui::Gui&, area: float4, stars: const u8[:], at: i64, theme: i64&, spot: float4&, variant: i64&,
         today: settings::Today&, today_at: i64, rating: i64) -> i64, i64 {
    if theme < 0 {
        let pick, item = library(g, area, stars, at, theme, spot, variant, today, today_at, rating);
        return pick, item;
    }
    let pick, item = page(g, area, stars, at, theme, spot, rating);
    return pick, item;
}

// The puzzle rating as the library's and a theme's head show it
// (prototypes/puzzles-practice.html): the results' bars in the glow, the number, and
// with `worded` the word "rating" after it, on glass RATING_PAD dp in from its sides.
let RATING_ICON = 26.0;
let RATING_GAP = 10.0;
let RATING_PAD = 18.0;
let RATING_H = 64.0;        // dp tall at most, centered down the head's row
fn rating_w(g: gui::Gui&, rating: i64, worded: bool) -> f32 {
    let u = g.scale;
    var n: u8[..16] = [];
    format(n, rating);
    var w = (2.0 * RATING_PAD + RATING_ICON + RATING_GAP) * u + gui::text_width(g, gui::HEADING, n[..]);
    if worded { w += 8.0 * u + gui::text_width(g, gui::SMALL, strings::get(strings::PUZZLES_RATING)); }
    return w;
}
fn rating_pill(g: gui::Gui&, r: float4, rating: i64, worded: bool) {
    let u = g.scale;
    gui::glass(g, r, 22.0);
    var n: u8[..16] = [];
    format(n, rating);
    let word = strings::get(strings::PUZZLES_RATING);
    let nw = gui::text_width(g, gui::HEADING, n[..]);
    var w = (RATING_ICON + RATING_GAP) * u + nw;
    if worded { w += 8.0 * u + gui::text_width(g, gui::SMALL, word); }
    // Narrower than that (under back, beside a phone's levels), the number alone.
    let bars = w <= r.z - 16.0 * u;
    if !bars { w = nw; }
    var c = gui::center(r, w, r.w);
    if bars {
        let s = RATING_ICON * u;
        gui::glyph_icon(g, gui::center(gui::cut_left(c, s), s, s), gui::LEVEL + 2, gui::ON, 0.0, 1.0);
        gui::cut_left(c, RATING_GAP * u);
    }
    gui::text(g, gui::HEADING, gui::cut_left(c, nw), n[..], 1.0, 0.0, gui::LEFT);
    guard worded else { return; }
    gui::cut_left(c, 8.0 * u);
    // The word on the number's baseline.
    let base = c.y + 0.5 * (c.w - line_h(g, gui::HEADING)) + g.faces[gui::HEADING].ascent;
    let sr = float4 { c.x, base - g.faces[gui::SMALL].ascent, c.z, line_h(g, gui::SMALL) };
    gui::text(g, gui::SMALL, sr, word, 0.66, 0.0, gui::LEFT);
}

// Back (gui::back) in r: the arrow and "Back" on a glass tile, side by side or, `stacked`,
// one over the other.
fn back(g: gui::Gui&, r: float4, stacked: bool = false) -> bool {
    return gui::back(g, BACK_ID, r, strings::get(strings::NAV_BACK), stacked);
}

// How wide back is.
fn back_w(g: gui::Gui&) -> f32 { gui::back_width(g, strings::get(strings::NAV_BACK)) }

// A theme's mark, a disc `size` dp across centered in r: its icon on the glow color at
// 20%.
fn mark(g: gui::Gui&, r: float4, theme: i64, size: f32) {
    let m = size * g.scale;
    let disc = gui::center(r, m, m);
    gui::glow_fill(g, disc, 0.2, 0.5 * m);
    let s = 0.57 * m;
    gui::glyph_icon(g, gui::center(disc, s, s), MARKS[theme], gui::PLAIN, 0.0, 1.0);
}

// "n / total" of a theme, into out.
fn count_of(stars: const u8[:], theme: i64, out: u8[..64]&) {
    strings::fill_in(out, strings::PUZZLES_STARS, [solved(stars, theme), puzzles::theme_count(puzzles::all, theme)]);
}

// A theme's row in the library: its mark, name, puzzles solved ("n / total", a check once
// all are), and a bar of them. Puzzles, not stars: a count of stars sends a child back
// over solved puzzles for the last ones. True when tapped.
fn theme_row(g: gui::Gui&, r: float4, theme: i64, stars: const u8[:], phone: bool) -> bool {
    let u = g.scale;
    // A glass card as a level's on a theme's page, lit only while pressed: a plain tile
    // (white at 10%) barely shows over the sharp photograph.
    gui::glass(g, r, 22.0);
    let tapped = gui::tile(g, THEME_IDS + theme, r, gui::NO_ICON, gui::ROW, 22.0);
    var c = r;
    gui::cut_left(c, (if phone { 12.0 } else { 20.0 }) * u);
    gui::cut_right(c, (if phone { 18.0 } else { 26.0 }) * u);
    let size: f32 = min(if phone { 64.0 } else { 88.0 }, r.w / u - 24.0);    // a row given up height keeps 12 dp round it
    mark(g, gui::cut_left(c, size * u), theme, size);
    gui::cut_left(c, (if phone { 18.0 } else { 22.0 }) * u);
    let name_h = line_h(g, gui::LABEL);
    let tall = name_h + 10.0 * u + 8.0 * u;
    var b = float4 { c.x, c.y + 0.5 * (c.w - tall), c.z, tall };
    var top = gui::cut_top(b, name_h);
    gui::cut_top(b, 10.0 * u);
    let name = strings::get(NAMES[theme]);
    // The puzzles solved of those there are, a check before them once all are, and the bar
    // under the name as far as they go.
    let won = solved(stars, theme);
    let all = puzzles::theme_count(puzzles::all, theme);
    var n: u8[..64] = [];
    strings::fill_in(n, strings::PUZZLES_STARS, [won, all]);
    let w = gui::text_width(g, gui::BODY, n[..]);
    gui::text(g, gui::BODY, gui::cut_right(top, w), n[..], 0.66, 0.0, gui::RIGHT);
    if won >= all && all > 0 {
        gui::cut_right(top, 6.0 * u);
        let k = 22.0 * u;
        gui::glyph_icon(g, gui::center(gui::cut_right(top, k), k, k), gui::CHECK, gui::ON, 0.0, 1.0);
    }
    gui::cut_right(top, gui::PAD * u);
    let bar = gui::cut_top(b, 8.0 * u);
    gui::rounded_rect(g, bar, float4 { 1.0, 1.0, 1.0, 0.14 }, 4.0 * u);
    let k = (won as f32) / max(1, all);
    if k > 0.0 { gui::glow_fill(g, float4 { bar.x, bar.y, bar.z * k, bar.w }, 1.0, 4.0 * u); }
    gui::text(g, gui::face_that_fits(g, gui::LABEL, name, top.z), top, name, 1.0, 0.0, gui::LEFT);
    return tapped;
}

// The draughts switch (prototypes/puzzle-set.html): settings' draughts tiles, each
// its name over its board's size, joined on one glass, 4 dp round them and between.
let SWITCH_PAD = 4.0;
fn switch_row_h() -> f32 { gui::tap_size() + 2.0 * SWITCH_PAD } // its tiles, a tap tall, and the glass round them

// How wide draughts tile i wants to be: as settings' tiles, its words with
// gui::word_padding() either side, at least a tap.
fn switch_tile_w(g: gui::Gui&, i: i64) -> f32 {
    let u = g.scale;
    let w = max(gui::text_width(g, gui::BODY, strings::get(settings::DRAUGHTS_KEYS[i])),
                gui::text_width(g, gui::SMALL, strings::get(settings::DRAUGHTS_SIZES[i])));
    return max(gui::tap_size() * u, w + 2.0 * gui::word_padding() * u);
}

// How wide the switch wants to be.
fn switch_width(g: gui::Gui&) -> f32 {
    var w = (settings::DRAUGHTS.len + 1) * SWITCH_PAD * g.scale;
    for i in settings::DRAUGHTS.len { w += switch_tile_w(g, i); }
    return w;
}

// The switch in r, the player's draughts lit; its tiles widened or narrowed in proportion
// to what each wants, their ids from `ids` (the mini-games' list has its own). True when a
// tap chose other draughts, set in `variant`.
fn switch(g: gui::Gui&, r: float4, variant: i64&, ids: i64 = SWITCH_IDS) -> bool {
    let u = g.scale;
    let rim = SWITCH_PAD * u;
    gui::glass(g, r, 22.0);
    let n = settings::DRAUGHTS.len;
    let k = (r.z - (n + 1) * rim) / (switch_width(g) - (n + 1) * rim);
    var x = r.x + rim;
    var chose = false;
    for d, i in settings::DRAUGHTS {
        let w = if i == n - 1 { r.x + r.z - rim - x } else { floor(switch_tile_w(g, i) * k + 0.5) };
        let on = variant == d;
        let tapped, pic = gui::pick(g, ids + i, float4 { x, r.y + rim, w, r.w - 2.0 * rim },
                                    0.0, strings::get(settings::DRAUGHTS_KEYS[i]),
                                    strings::get(settings::DRAUGHTS_SIZES[i]), on, true);
        if tapped && !on {
            variant = d;
            chose = true;
        }
        x += w + rim;
    }
    return chose;
}

// How wide the title wants to be.
fn title_width(g: gui::Gui&) -> f32 { gui::text_width(g, gui::LABEL, strings::get(strings::HOME_PUZZLES)) }

// A list's head over its rows, x to x + w from y (rendering.md, "The way back"): back,
// its id `back_id`, at its left, the title `title_key` HEAD_GAP after it, the player's
// `rating` after the title's words where it is one (the library's, `worded` with its
// word), and the draughts switch, its tiles' ids from `ids`, at the row's right, its
// glass's rim above and below the row. Where they don't fit, back gives up its word for
// a tap's square; where even that doesn't, the switch takes a row of its own under the
// head, as wide as the rows, `gap` under it, and the rating goes to the row's right.
// Without `with_switch` (the mini-games' list, whose games pick their draughts in their
// setup) the head is back and the title alone. Returns whether back was tapped, whether
// the switch set `variant`, and the head's height with the gap under it.
fn head_with_switch(g: gui::Gui&, back_id: i64, ids: i64, x: f32, y: f32, w: f32, gap: f32, title_key: i64,
                    variant: i64&, rating: i64 = -1, worded: bool = false, with_switch: bool = true) -> bool, bool, f32 {
    let u = g.scale;
    let name = strings::get(title_key);
    let sw_w = if with_switch { switch_width(g) } else { 0.0 };
    let sw_h = switch_row_h() * u;
    let rating_room = if rating >= 0 { 16.0 * u + rating_w(g, rating, worded) } else { 0.0 };
    let rest = HEAD_GAP * u + gui::text_width(g, gui::LABEL, name) + rating_room + 24.0 * u + sw_w;
    let back_worded = back_w(g) + rest <= w;
    let beside = !with_switch || back_worded || gui::tap_size() * u + rest <= w;
    let named = back_worded || !beside;
    let tapped, trail, top = gui::head(g, back_id, float4 { x, y, w, gui::tap_size() * u }, strings::get(strings::NAV_BACK),
                                       if named { back_w(g) } else { gui::tap_size() * u },
                                       if named { gui::MIDDLE } else { gui::ARROW_ONLY }, HEAD_GAP * u,
                                       if beside { sw_w } else { 0.0 }, if beside && with_switch { 24.0 * u } else { 0.0 });
    let rim = SWITCH_PAD * u;
    let sw = if beside { float4 { trail.x, trail.y - rim, sw_w, sw_h } }
             else { float4 { x, y + gui::tap_size() * u + gap, w, sw_h } };
    // The title gives up room to the rating.
    var title_w = top.z;
    if rating >= 0 {
        let rw = rating_room - 16.0 * u;
        let tw = min(gui::text_width(g, gui::LABEL, name), top.z - rating_room);
        let rx = if beside { top.x + tw + 16.0 * u } else { top.x + top.z - rw };
        let rh = min(RATING_H * u, top.w);
        rating_pill(g, float4 { rx, top.y + floor(0.5 * (top.w - rh) + 0.5), rw, rh }, rating, worded);
        title_w = max(0.0, rx - 16.0 * u - top.x);
    }
    // Bare on the photograph, over bright bark or snow at some sizes: a soft shadow.
    let face = gui::face_that_fits(g, gui::LABEL, name, title_w);
    gui::shadowed(g, face, gui::center(float4 { top.x, top.y, title_w, top.w }, title_w, line_h(g, face)), name, gui::LEFT);
    let chosen = with_switch && switch(g, sw, variant, ids);
    let head = if beside { gui::tap_size() * u + gap } else { gui::tap_size() * u + gap + sw_h + gap };
    return tapped, chosen, head;
}

// Today's row: its padding, its mark, its gap after the mark, and its head's height
// (today_dp); its tiles a tap square each, TODAY_GAP apart at least, and under the head
// where they don't fit beside it, TODAY_FOOT dp above the row's foot.
let TODAY_GAP = 10.0;
let TODAY_FOOT = 16.0;
fn row_pads(phone: bool) -> f32, f32 {
    if phone { return 12.0, 18.0; }
    return 20.0, 26.0;
}
fn mark_dp(phone: bool) -> f32 { if phone { 56.0 } else { 72.0 } }
fn mark_gap(phone: bool) -> f32 { if phone { 18.0 } else { 22.0 } }
fn today_dp(phone: bool) -> f32 { if phone { gui::tap_size() } else { 104.0 } }

// How wide Today's words want to be: its name, or the longest note.
fn today_words(g: gui::Gui&) -> f32 {
    var left: u8[..64] = [];
    strings::fill_in(left, strings::DAILY_LEFT, [10]);
    return max(gui::text_width(g, gui::LABEL, strings::get(strings::DAILY_TODAY)),
               max(gui::text_width(g, gui::SMALL, strings::get(strings::DAILY_TOMORROW)), gui::text_width(g, gui::SMALL, left[..])));
}

// How wide n of today's tiles are in a line.
fn tiles_w(n: i64, u: f32) -> f32 { n * gui::tap_size() * u + max(n - 1, 0) * TODAY_GAP * u }

// Whether today's n tiles fit beside the head of a row w pixels wide.
fn today_beside(g: gui::Gui&, w: f32, n: i64, phone: bool) -> bool {
    let u = g.scale;
    let l, r = row_pads(phone);
    let head = (l + r + mark_dp(phone) + mark_gap(phone) + 24.0) * u + today_words(g);
    return n == 0 || head + tiles_w(n, u) <= w;
}

// How many of n tiles go in a line of a row w pixels wide, and in how many lines, as even
// as they go.
fn today_lines(w: f32, n: i64, phone: bool, u: f32) -> i64, i64 {
    let l, r = row_pads(phone);
    let fit = max(1, floor((w - (l + r) * u + TODAY_GAP * u) / ((gui::tap_size() + TODAY_GAP) * u)) as i64);
    let lines = max(1, (n + fit - 1) / fit);
    return (n + lines - 1) / lines, lines;
}

// How tall Today's row is, w pixels wide, with n puzzles: today_dp with the tiles
// beside its head, else the head and the tiles' lines under it.
fn today_h(g: gui::Gui&, w: f32, n: i64, phone: bool) -> f32 {
    let u = g.scale;
    let head = today_dp(phone) * u;
    if today_beside(g, w, n, phone) { return max(head, (gui::tap_size() + 2.0 * 8.0) * u); }
    let per, lines = today_lines(w, n, phone, u);
    return head + lines * gui::tap_size() * u + (lines - 1) * TODAY_GAP * u + TODAY_FOOT * u;
}

// Today's mark, a disc `m` pixels across centered in r: the calendar on the glow at 40%,
// the moon once all are solved.
fn today_mark(g: gui::Gui&, r: float4, m: f32, icon: i64) {
    let disc = gui::center(r, m, m);
    gui::glow_fill(g, disc, 0.4, 0.5 * m);
    let s = 0.57 * m;
    gui::glyph_icon(g, gui::center(disc, s, s), icon, gui::PLAIN, 0.0, 1.0);
}

// A name over a note in c, centered down it.
fn name_note(g: gui::Gui&, c: float4, name: const u8[:], note: const u8[:]) {
    let u = g.scale;
    let name_h = line_h(g, gui::LABEL);
    let note_h = line_h(g, gui::SMALL);
    var b = gui::center(c, c.z, name_h + 6.0 * u + note_h);
    let top = gui::cut_top(b, name_h);
    gui::cut_top(b, 6.0 * u);
    gui::text(g, gui::face_that_fits(g, gui::LABEL, name, top.z), top, name, 1.0, 0.0, gui::LEFT);
    gui::text(g, gui::face_that_fits(g, gui::SMALL, note, b.z), b, note, 0.66, 0.0, gui::LEFT);
}

// One of today's puzzles' tiles: its level's bars over its stars, lit if it is the first
// unsolved. True when tapped.
fn today_tile(g: gui::Gui&, k: i64, r: float4, level: i64, won: i64, lit: bool) -> bool {
    let u = g.scale;
    let tapped, pic = gui::pick(g, TODAY_IDS + k, r, 0.0, "", "", lit, true);
    let bars = 26.0 * u;
    let star = 16.0 * u;
    var col = gui::center(r, r.z, bars + 8.0 * u + star);
    gui::glyph_icon(g, gui::center(gui::cut_top(col, bars), bars, bars), gui::LEVEL + level - 1, gui::PLAIN, 0.0, 1.0);
    gui::cut_top(col, 8.0 * u);
    for i in 3 {
        let cell = gui::cell(col, 3, 1, star, star, 1.0 * u, i);
        if i < won { gui::glyph_icon(g, cell, gui::STAR, gui::ON, 0.0, 1.0); }
        else { gui::glyph_icon(g, cell, gui::STAR_OFF, gui::PLAIN, 0.0, 0.28); }
    }
    return tapped;
}

// Today's row in r, open: its mark, its name and note, and its tiles. The row is a tile
// that opens today's lit puzzle, the first unsolved, or the first once all are; each
// puzzle's tile inside it opens its own. Sets `spot` to the tile of puzzle `at`, or of one tapped or
// opened. Returns the place of the one tapped or opened, or -1.
fn today_row(g: gui::Gui&, r: float4, t: settings::Today&, at: i64, spot: float4&, phone: bool) -> i64 {
    let u = g.scale;
    gui::glass(g, r, 22.0);
    let n = t.picked.list.len;
    let done = today_solved(t);
    var c = r;
    let pl, pr = row_pads(phone);
    gui::cut_left(c, pl * u);
    gui::cut_right(c, pr * u);
    let beside = today_beside(g, r.z, n, phone);
    var head = if beside { c } else { gui::cut_top(c, today_dp(phone) * u) };
    let m = mark_dp(phone) * u;
    let mark_at = gui::cut_left(head, m);
    gui::cut_left(head, mark_gap(phone) * u);
    var lines = c;
    if beside { lines = gui::cut_right(head, tiles_w(n, u)); }
    else { gui::cut_bottom(lines, TODAY_FOOT * u); }
    // The row's tile, the whole row: the puzzles' tiles, declared after it, take the
    // presses and the hover over them (gui::press_widget, the last under the pointer).
    let opened = gui::tile(g, TODAY_ID, r, gui::NO_ICON, gui::ROW, 22.0);
    today_mark(g, mark_at, m, if done >= n { gui::MOON } else { gui::TODAY });
    var note: u8[..64] = [];
    if done >= n { note.append(strings::get(strings::DAILY_TOMORROW)); }
    else { strings::fill_in(note, strings::DAILY_LEFT, [n - done]); }
    name_note(g, head, strings::get(strings::DAILY_TODAY), note[..]);
    // The tiles in lines as even as they go, each line spread across the row under the head
    // (TODAY_GAP apart at least, 40 dp at most), or beside it at its right.
    var per = n;
    var unused_lines = 1;
    if !beside { per, unused_lines = today_lines(r.z, n, phone, u); }
    var lit = -1;
    for k in n { if lit < 0 && t.stars[k] == 0 { lit = k; } }
    var pick = if opened && n > 0 { max(lit, 0) } else { -1 };
    let side = gui::tap_size() * u;
    for k in n {
        let line = k / per;
        let in_line = min(per, n - line * per);
        let gap = if beside || in_line < 2 { TODAY_GAP * u }
                  else { clamp((lines.z - in_line * side) / (in_line - 1), TODAY_GAP * u, 40.0 * u) };
        let w = in_line * side + (in_line - 1) * gap;
        let x = lines.x + floor(0.5 * (lines.z - w) + 0.5) + (k - line * per) * (side + gap);
        let y = if beside { lines.y + floor(0.5 * (lines.w - side) + 0.5) } else { lines.y + line * (side + TODAY_GAP * u) };
        let tr = float4 { x, y, side, side };
        if k == at { spot = tr; }
        if today_tile(g, k, tr, slot_level(k, n), t.stars[k], k == lit) { pick = k; }
        if k == pick { spot = tr; }
    }
    return pick;
}

// The library: back, the title, the puzzle rating after it, the draughts switch, and
// Today's row over a row per theme the set has. In landscape the switch stands at the
// title row's right where the two fit, else (in portrait, a small window) in a row of its
// own under the title, and the rating at the title row's right. A tap on the switch sets
// `variant` and returns SWITCHED, the list back at its top.
fn library(g: gui::Gui&, area: float4, stars: const u8[:], at: i64, theme: i64&, spot: float4&,
           variant: i64&, today: settings::Today&, today_at: i64, rating: i64) -> i64, i64 {
    let u = g.scale;
    let landscape = area.z >= area.w;
    let phone = gui::phone(area, u);
    let page = gui::inset(area, (if phone { MARGIN_PHONE } else { MARGIN }) * u);
    var pick = NOTHING;
    var item = -1;
    let gap = gui::PAD * u;
    let n_today = today.picked.list.len;
    let sw_w = switch_width(g);
    let sw_h = switch_row_h() * u;
    // The rating's word only in a landscape not a phone's, as the prototype has it.
    let worded = landscape && !phone;
    let rating_room = 16.0 * u + rating_w(g, rating, worded);
    // The head row tops the rows, as wide as they are and lined up with them
    // (rendering.md, "The way back"): back at its left, the title HEAD_GAP after it, the
    // rating after the title, and the switch at the row's right, its glass's rim above
    // and below the row. Where they don't fit, back gives up its word for a tap's square;
    // where even that doesn't, the switch takes a row of its own under the head, as wide
    // as the rows. Guessed here against the rows' width in portrait (one column) and the
    // page's in landscape, where the head's height only matters on a phone, whose rows
    // take the page's width; settled once it is known.
    let rest = HEAD_GAP * u + title_width(g) + rating_room + 24.0 * u + sw_w;
    let guess_w = if landscape { page.z } else { min(page.z, COLUMN * u) };
    let beside = gui::tap_size() * u + rest <= guess_w;
    var head = if beside { gui::tap_size() * u + gap } else { gui::tap_size() * u + gap + sw_h + gap };
    // A variant's set may leave a theme out (Russian's has no king shots): its row too.
    // Learn's theme, Rules in action, is Learn's.
    var rows = 0;
    for t in puzzles::THEMES { if t != puzzles::LEARN && puzzles::theme_count(puzzles::all, t) > 0 { rows++; } }
    // In portrait the rows give up height to fit the page under the switch's row (a
    // foldable, a 9:16 phone), down to the gui::tap_size() a tap wants; where even that
    // doesn't fit, they keep their height and scroll.
    var row_h = (if phone { 96.0 } else { 124.0 }) * u;
    // Today's row over them, across the columns, as tall as its tiles want at the width
    // of one column, or of the two where there are two.
    let one_w = min(page.z, COLUMN * u);
    var first_h = today_h(g, one_w, n_today, phone);
    var first = first_h + gap;
    let fit = floor((page.w - head - first - (rows - 1) * gap) / rows);
    if !landscape && fit >= gui::tap_size() * u { row_h = min(row_h, fit); }
    let one = first + rows * row_h + (rows - 1) * gap;
    // Two columns in landscape where two fit the width (a tablet, a wide window) or one
    // doesn't fit the height (a phone); one in portrait, scrolling where it must.
    let wide = page.z >= 2.0 * NARROWEST * u + gap;
    let cols = if landscape && rows > 1 && (wide || head + one > page.w) { 2 } else { 1 };
    let per = (rows + cols - 1) / cols;
    // The rows start under the head and center across the page.
    let col_w = min((page.z - (cols - 1) * gap) / cols, COLUMN * u);
    let w = cols * col_w + (cols - 1) * gap;
    first_h = today_h(g, w, n_today, phone);
    first = first_h + gap;
    let y = page.y;
    let x = page.x + floor(0.5 * (page.z - w) + 0.5);
    // The switch at the row's right, ending with the rows.
    let tapped, switched, head_h = head_with_switch(g, BACK_ID, SWITCH_IDS, x, y, w, gap, strings::HOME_PUZZLES, variant,
                                                    rating, worded);
    if tapped { pick = BACK; }
    if switched {
        gui::scroll_set(g, LIBRARY_LIST, 0.0);
        pick = SWITCHED;
    }
    head = head_h;
    // Rows that run past the page's foot (a small window, a phone with its insets) scroll
    // under the title row, shown down to the screen's foot.
    let list_top = y + head;
    let view = float4 { area.x, list_top, area.z, g.insets.w + area.y + area.w - list_top };
    let off = gui::scroll_begin(g, LIBRARY_LIST, view, first + per * row_h + (per - 1) * gap + gui::PAD_WIDE * u);
    var k = 0;
    for t in puzzles::THEMES {
        guard t != puzzles::LEARN && puzzles::theme_count(puzzles::all, t) > 0 else { continue; }
        let r = float4 { x + (k / per) * (col_w + gap), list_top - off + first + (k % per) * (row_h + gap), col_w, row_h };
        k++;
        if at >= 0 && puzzles::all.list[at].theme == t { spot = float4 { r.x, r.y, r.w, r.w }; }
        if theme_row(g, r, t, stars, phone) {
            theme = t;
            pick = SHOWN;
        }
    }
    // Today heading the list, declared after the themes so their tiles keep their order.
    let tapped_today = today_row(g, float4 { x, list_top - off, w, first_h }, today, today_at, spot, phone);
    if tapped_today >= 0 {
        pick = TODAY;
        item = tapped_today;
    }
    gui::scroll_end(g);
    return pick, item;
}

// One puzzle's tile: its stars, lit if it is the first without them. True when tapped.
fn tile(g: gui::Gui&, i: i64, r: float4, won: i64, lit: bool) -> bool {
    let u = g.scale;
    let tapped, pic = gui::pick(g, PUZZLE_IDS + i, r, 0.0, "", "", lit, true);
    let star: f32 = 20.0;
    for k in 3 {
        let cell = gui::cell(r, 3, 1, star * u, star * u, 2.0 * u, k);
        if k < won { gui::glyph_icon(g, cell, gui::STAR, gui::ON, 0.0, 1.0); }
        else { gui::glyph_icon(g, cell, gui::STAR_OFF, gui::PLAIN, 0.0, 0.28); }
    }
    return tapped;
}

// How many tiles `side` across, `gap` apart, fit a row in a level `w` wide, its padding
// `margin` and its label `label` wide beside them taken off.
fn fit_of(w: f32, margin: f32, label: f32, side: f32, gap: f32) -> i64 { floor((w - 2.0 * margin - label + gap) / (side + gap)) as i64 }

// A theme's levels laid out `fit` tiles to a row at most, each level's rows as even as
// they go: their height with `between` before each and `above` over each level's tiles
// (its label), and the widest level's tiles.
fn levels_h(t: i64, fit: i64, side: f32, gap: f32, margin: f32, above: f32, between: f32) -> f32, f32 {
    var h:      f32 = 0.0;
    var widest: f32 = 0.0;
    for l in puzzles::LEVELS {
        let n = level_count(t, l + 1);
        guard n > 0 else { continue; }
        let rows = (n + fit - 1) / fit;
        let per = (n + rows - 1) / rows;
        widest = max(widest, per * side + (per - 1) * gap);
        h += between + rows * side + (rows - 1) * gap + 2.0 * margin + above;
    }
    return h, widest;
}

// How tall theme t's levels are at least on a landscape page w pixels wide, its head in
// the column under back: as page() lays them out.
fn tightest(t: i64, w: f32, short: bool, phone: bool, u: f32) -> f32 {
    let side = (if phone { gui::tap_size() } else { 96.0 }) * u;
    let gap = (if short { 8.0 } else { 10.0 }) * u;
    let pad_x = (if short { 12.0 } else { 16.0 }) * u;
    let pad_y = (if short { 4.0 } else { 14.0 }) * u;
    let between = (if short { 6.0 } else { 14.0 }) * u;
    var label = (if short { 96.0 } else { 120.0 }) * u + 14.0 * u;
    var above: f32 = 0.0;
    var fit = fit_of(w, pad_x, label, side, gap);
    if fit < 4 {
        label = 0.0;
        above = 30.0 * u + 8.0 * u;
        fit = fit_of(w, pad_x, label, side, gap);
    }
    let lv, widest = levels_h(t, fit, side, gap, pad_y, above, between);
    return lv - between;
}

// A theme's Practice (prototypes/puzzles-practice.html): on glass its title, its line,
// and its play, which plays the theme's library puzzles at the player's rating one after
// another. In landscape a column PRACTICE_W wide, the play under the words and a disc
// over them where the page isn't short; in portrait a row under the levels, the words at
// its left and the play PRACTICE_PLAY_W wide at its right.
let PRACTICE_W = 300.0;
let PRACTICE_W_SHORT = 260.0;
let PRACTICE_PLAY_W = 170.0;
let PRACTICE_DISC = 72.0;

// How far in from its sides Practice keeps its words, across and down.
fn practice_pads(landscape: bool, short: bool) -> f32, f32 {
    if !landscape { return 20.0, 18.0; }
    if short { return 16.0, 16.0; }
    return 24.0, 24.0;
}

// Its line's face: the body's in a landscape not short, else the small one.
fn practice_face(landscape: bool, short: bool) -> i64 { if landscape && !short { gui::BODY } else { gui::SMALL } }

// How tall Practice is w pixels wide.
fn practice_h(g: gui::Gui&, w: f32, landscape: bool, short: bool) -> f32 {
    let u = g.scale;
    let px, py = practice_pads(landscape, short);
    let face = practice_face(landscape, short);
    let line = strings::get(strings::PUZZLES_PRACTICE_LINE);
    if !landscape {
        let words_w = w - 2.0 * px * u - (16.0 + PRACTICE_PLAY_W) * u;
        let words = line_h(g, gui::LABEL) + 6.0 * u
                    + gui::wrapped(g, face, float4 { 0.0, 0.0, words_w, 0.0 }, line, 1.0, gui::LEFT, 1.25, false);
        return max(gui::tap_size() * u, words) + 2.0 * py * u;
    }
    var h = 2.0 * py * u + line_h(g, gui::LABEL) + 8.0 * u;
    h += gui::wrapped(g, face, float4 { 0.0, 0.0, w - 2.0 * px * u, 0.0 }, line, 1.0, gui::LEFT, 1.25, false);
    h += (if short { 16.0 + gui::tap_size() } else { 22.0 + 104.0 }) * u;
    if !short { h += (PRACTICE_DISC + 14.0) * u; }
    return h;
}

// Practice in r: true when its play is tapped; `play` set to where the play is.
fn practice(g: gui::Gui&, r: float4, landscape: bool, short: bool, play: float4&) -> bool {
    let u = g.scale;
    gui::glass(g, r, 28.0);
    let px, py = practice_pads(landscape, short);
    let face = practice_face(landscape, short);
    var c = r;
    gui::cut_left(c, px * u);
    gui::cut_right(c, px * u);
    gui::cut_top(c, py * u);
    gui::cut_bottom(c, py * u);
    let name = strings::get(strings::PUZZLES_PRACTICE);
    let line = strings::get(strings::PUZZLES_PRACTICE_LINE);
    if landscape {
        if !short {
            let m = PRACTICE_DISC * u;
            let disc = gui::cut_top(c, m);
            let d = float4 { disc.x, disc.y, m, m };
            gui::glow_fill(g, d, 0.2, 0.5 * m);
            let s = 0.5 * m;
            gui::glyph_icon(g, gui::center(d, s, s), gui::NEXT, gui::PLAIN, 0.0, 1.0);
            gui::cut_top(c, 14.0 * u);
        }
        play = gui::cut_bottom(c, (if short { gui::tap_size() } else { 104.0 }) * u);
        let name_r = gui::cut_top(c, line_h(g, gui::LABEL));
        gui::text(g, gui::face_that_fits(g, gui::LABEL, name, name_r.z), name_r, name, 1.0, 0.0, gui::LEFT);
        gui::cut_top(c, 8.0 * u);
        gui::wrapped(g, face, c, line, 0.66, gui::LEFT);
    } else {
        play = gui::cut_right(c, PRACTICE_PLAY_W * u);
        gui::cut_right(c, 16.0 * u);
        let words_h = line_h(g, gui::LABEL) + 6.0 * u + gui::wrapped(g, face, c, line, 1.0, gui::LEFT, 1.25, false);
        var b = gui::center(c, c.z, words_h);
        let name_r = gui::cut_top(b, line_h(g, gui::LABEL));
        gui::text(g, gui::face_that_fits(g, gui::LABEL, name, name_r.z), name_r, name, 1.0, 0.0, gui::LEFT);
        gui::cut_top(b, 6.0 * u);
        gui::wrapped(g, face, b, line, 0.66, gui::LEFT);
    }
    return gui::labelled(g, PRACTICE_ID, play, gui::NEXT, 36.0, strings::get(strings::PUZZLES_PRACTICE_PLAY), gui::LABEL,
                         gui::MIDDLE, gui::PRIMARY);
}

// A theme's page: back, the theme's head (its mark, name, count, and the puzzle rating),
// its levels, each its label (the level's mark and name) beside its tiles, or over them
// where four tiles don't fit beside it, and its Practice where the library has puzzles of
// the theme, at the right in landscape and under the levels in portrait. Where that
// leaves the page taller than the screen (a phone with its insets), in landscape the mark,
// count, and rating stand under back, the name a line over the levels, in place of the
// head, and in portrait each level's label is its mark alone beside its tiles, spaced as
// on a phone in landscape.
fn page(g: gui::Gui&, area: float4, stars: const u8[:], at: i64, theme: i64&, spot: float4&, rating: i64) -> i64, i64 {
    let u = g.scale;
    let t = theme;
    let landscape = area.z >= area.w;
    let phone = gui::phone(area, u);
    let short = landscape && area.w < gui::PHONE * u;
    var room = gui::inset(area, (if phone { MARGIN_PHONE } else { MARGIN }) * u);
    var pick = NOTHING;
    var item = -1;
    // Practice's room: a column at the right in landscape, a row at the foot in portrait.
    let practice_on = has_practice(t);
    var aside = float4 { 0.0, 0.0, 0.0, 0.0 };
    if practice_on && landscape {
        aside = gui::cut_right(room, (if short { PRACTICE_W_SHORT } else { PRACTICE_W }) * u);
        gui::cut_right(room, (if short { 16.0 } else { MARGIN }) * u);
    }
    if practice_on && !landscape {
        aside = gui::cut_bottom(room, practice_h(g, room.z, false, false));
        gui::cut_bottom(room, gui::PAD * u);
    }
    let worded = landscape && !phone;
    var column = room;
    if landscape {
        // Back as wide as its word wants, or a tap with the word under the arrow where the
        // levels wouldn't fit the height beside that (Shots on a phone with its insets).
        let stacked = tightest(t, room.z - back_w(g) - 24.0 * u, short, phone, u) > room.w;
        column = gui::cut_left(room, if stacked { gui::tap_size() * u } else { back_w(g) });
        if back(g, gui::cut_top(column, gui::tap_size() * u), stacked) { pick = SHOWN; }
        gui::cut_left(room, MARGIN * u);
    }
    let side = (if phone { gui::tap_size() } else { 96.0 }) * u;
    var gap = (if short { 8.0 } else { 10.0 }) * u;
    var pad_x = (if short { 12.0 } else { 16.0 }) * u;
    var pad_y = (if short { 4.0 } else { 14.0 }) * u;
    var between = (if short { 6.0 } else { 14.0 }) * u;
    let head_h = (if !landscape { gui::tap_size() } else if short { 52.0 } else { 72.0 }) * u;
    let label_h = 30.0 * u;
    let words = (if short { 96.0 } else { 120.0 }) * u;
    var label = words + 14.0 * u;       // the label beside the tiles, and its gap
    var above: f32 = 0.0;               // or over them
    var fit = fit_of(room.z, pad_x, label, side, gap);
    if fit < 4 {
        label = 0.0;
        above = label_h + 8.0 * u;
        fit = fit_of(room.z, pad_x, label, side, gap);
    }
    var lv, widest = levels_h(t, fit, side, gap, pad_y, above, between);
    let tall = head_h + lv > room.w;
    let in_column = tall && landscape;
    let icon_only = tall && !landscape && above > 0.0;
    if icon_only {
        label = 30.0 * u + 10.0 * u;
        above = 0.0;
        gap = 8.0 * u;
        pad_x = gui::PAD * u;
        pad_y = 4.0 * u;
        between = 6.0 * u;
        fit = fit_of(room.z, pad_x, label, side, gap);
        lv, widest = levels_h(t, fit, side, gap, pad_y, above, between);
    }
    let name_h = line_h(g, gui::LABEL);
    let h = if in_column { name_h + lv } else { head_h + lv };
    let w = if above > 0.0 { room.z } else { min(room.z, widest + 2.0 * pad_x + label) };
    let x = room.x + floor(0.5 * (room.z - w) + 0.5);
    var y = if landscape { room.y + max(0.0, floor(0.5 * (room.w - h) + 0.5)) } else { room.y };
    let top_y = y;
    var n: u8[..64] = [];
    count_of(stars, t, n);
    let rh = (if short { 52.0 } else { 56.0 }) * u;
    if in_column {
        // The mark, the count in the head's face on glass of its own, as the rating's, so
        // it reads over any photograph, and the rating under back; the name over the levels.
        gui::cut_top(column, gui::PAD * u);
        mark(g, gui::cut_top(column, 52.0 * u), t, 52.0);
        gui::cut_top(column, 6.0 * u);
        let count = gui::cut_top(column, line_h(g, gui::BODY) + 12.0 * u);
        gui::under_tile(g, count, 16.0);
        gui::text(g, gui::face_that_fits(g, gui::BODY, n[..], count.z - 8.0 * u), count, n[..], 0.66, 0.0, gui::CENTER);
        gui::cut_top(column, gui::PAD * u);
        rating_pill(g, gui::cut_top(column, rh), rating, false);
        let name = strings::get(NAMES[t]);
        gui::text(g, gui::face_that_fits(g, gui::LABEL, name, w), float4 { x, y, w, name_h }, name, 1.0, 0.0, gui::LEFT);
        y += name_h;
    } else {
        // The head: back in portrait, the mark, the name, the count, and the rating, the
        // mark left out where the name wouldn't fit beside them (a phone in portrait).
        var head = float4 { x, y, w, head_h };
        y += head_h;
        if !landscape {
            if back(g, gui::cut_left(head, back_w(g))) { pick = SHOWN; }
            gui::cut_left(head, gui::PAD_WIDE * u);
        }
        let rw = rating_w(g, rating, worded);
        rating_pill(g, gui::center(gui::cut_right(head, rw), rw, rh), rating, worded);
        gui::cut_right(head, gui::PAD_WIDE * u);
        let count_w = gui::text_width(g, gui::BODY, n[..]);
        gui::text(g, gui::BODY, gui::cut_right(head, count_w + 8.0 * u), n[..], 0.66, 0.0, gui::LEFT);
        gui::cut_right(head, gui::PAD * u);
        let name = strings::get(NAMES[t]);
        let m: f32 = if short { 52.0 } else if landscape { 60.0 } else { 64.0 };
        if landscape || head.z - (m + gui::PAD_WIDE) * u >= gui::text_width(g, gui::LABEL, name) {
            mark(g, gui::cut_left(head, m * u), t, m);
            gui::cut_left(head, gui::PAD_WIDE * u);
        }
        gui::text(g, gui::face_that_fits(g, gui::LABEL, name, head.z), head, name, 1.0, 0.0, gui::LEFT);
    }
    // In portrait the levels scroll under the head where they run past the page's foot
    // (a small window), shown down to the screen's foot; in landscape too where they run
    // past it (Shots' three levels on a phone), in their own column.
    let scrolls = !landscape || h > room.w;
    if scrolls {
        // Over Practice's row in portrait, the levels end at its top.
        let foot = if practice_on && !landscape { room.y + room.w } else { g.insets.w + area.y + area.w };
        let view = if landscape { float4 { x, y, w, foot - y } } else { float4 { area.x, y, area.z, foot - y } };
        y -= gui::scroll_begin(g, PAGE_LIST + t, view, lv + gui::PAD_WIDE * u);
    }
    let lit = first_open(stars, t);
    for l in puzzles::LEVELS {
        let count = level_count(t, l + 1);
        guard count > 0 else { continue; }
        let rows = (count + fit - 1) / fit;
        let per = (count + rows - 1) / rows;
        y += between;
        let lh = rows * side + (rows - 1) * gap + 2.0 * pad_y + above;
        let level = float4 { x, y, w, lh };
        y += lh;
        gui::glass(g, level, 22.0);
        var c = level;
        gui::cut_left(c, pad_x);
        gui::cut_right(c, pad_x);
        gui::cut_top(c, pad_y);
        gui::cut_bottom(c, pad_y);
        let word = strings::get(LEVEL_NAMES[l]);
        if above > 0.0 {
            var top = gui::cut_top(c, label_h);
            gui::cut_top(c, 8.0 * u);
            gui::glyph_icon(g, gui::center(gui::cut_left(top, 30.0 * u), 30.0 * u, 30.0 * u), gui::LEVEL + l, gui::PLAIN,
                            0.0, 1.0);
            gui::cut_left(top, 10.0 * u);
            gui::text(g, gui::SMALL, top, word, 0.66, 0.0, gui::LEFT);
        } else if icon_only {
            let mark_r = gui::cut_left(c, 30.0 * u);
            gui::cut_left(c, 10.0 * u);
            gui::glyph_icon(g, gui::center(mark_r, 30.0 * u, 30.0 * u), gui::LEVEL + l, gui::PLAIN, 0.0, 1.0);
        } else {
            let r = gui::cut_left(c, words);
            gui::cut_left(c, 14.0 * u);
            let s = 40.0 * u;
            var mid = gui::center(r, r.z, s + 4.0 * u + line_h(g, gui::SMALL));
            gui::glyph_icon(g, gui::center(gui::cut_top(mid, s), s, s), gui::LEVEL + l, gui::PLAIN, 0.0, 1.0);
            gui::cut_top(mid, 4.0 * u);
            gui::text(g, gui::face_that_fits(g, gui::SMALL, word, r.z), mid, word, 0.66, 0.0, gui::CENTER);
        }
        // The tiles from the left, or centered where the level stands over them; a short
        // last row centered under the others.
        let start = if above > 0.0 { c.x + floor(0.5 * (c.z - (per * side + (per - 1) * gap)) + 0.5) } else { c.x };
        for k in count {
            let i = level_nth(t, l + 1, k);
            let row = k / per;
            let in_row = min(per, count - row * per);
            let left = start + 0.5 * (per - in_row) * (side + gap);
            let r = float4 { left + (k % per) * (side + gap), c.y + row * (side + gap), side, side };
            if i == at && pick == NOTHING { spot = r; }
            if tile(g, i, r, stars[puzzles::all.list[i].id], i == lit) {
                pick = PUZZLE;
                item = i;
                spot = r;
            }
        }
    }
    if scrolls { gui::scroll_end(g); }
    if practice_on {
        // Practice's column from the head's top, as tall as it wants, or its row at the foot as
        // wide as the levels; its play is where a Practice puzzle's board grows out of and shrinks
        // back into.
        let r = if landscape { float4 { aside.x, top_y, aside.z, min(practice_h(g, aside.z, true, short), room.y + room.w - top_y) } }
                else { float4 { x, aside.y, w, aside.w } };
        var play = r;
        if practice(g, r, landscape, short, play) {
            pick = PRACTICE;
            item = t;
        }
        if at < 0 { spot = play; }
    }
    if pick == SHOWN { theme = -1; }
    return pick, item;
}
