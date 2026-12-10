// The daily puzzles in the shell (shell/today.goose), headless, on a test
// library of 200 one-move captures written as the generated file is, difficulties 300 to
// 2290, Captures and Shots by turns. Today is open from the start, nothing solved: a new
// day picks today's four at the player's rating, seeded from the course's stars,
// from Captures alone while no Shots puzzle is solved, marks them had, and keeps them in
// the player's file; the same day keeps them, home and the library shown again. A daily
// puzzle opens from its tile in Today's row, and the rest of the row, its mark, words, and
// corners, opens the first unsolved, or the first once all are; it plays on the puzzle screen
// with today's dots over next; its first solve keeps its stars and moves the rating, a replay the same
// day keeps the most stars and leaves the rating; next goes through today's set and after
// the last back to the library, whose mark turns to the moon, and home shows a check in
// place of the dots. The next day picks four more, none had before, from Shots too once one
// is solved in the course; the setting's 6 a day, chosen today, counts from the next day.
// The test library's ids run against its order, so a record by id is read through the
// index. A player's file from before the library had ids, its puzzles kept by their
// lines then, reads today's puzzles and those had as the same puzzles of the built-in
// library, whose first puzzles' ids are those lines. With Russian's Learn solved,
// International's first rating is the best the player has, Russian's course's or
// Russian's rating, whose 900 opens Shots to the pick with no Shots puzzle solved. With Learn alone solved, a rating of 599 opens only
// what the course has (Learn, and Captures always), 600 Crowning, Shots, and King shots
// too, 800 Safe move as well. Three first solves of three stars keep the rating's step
// at its first; a fourth of one star ends that and takes the step by count, and a
// replay leaves both.
// Then the layouts at the tablet's size and a 20:9 phone's at 480 dp in both orientations,
// four and eight a day: the library (every tap 88 dp at least, none off the screen nor over
// another, Today's tiles in the picker's ids) and a daily puzzle (its dots on the screen,
// clear of every tile); and the slot's word under the goal, "Warm-up" on the first and
// "A bit harder" on the last, none on the middle ones nor a course puzzle, inside its
// panel, over nothing, and next as on the middle one, round the 3D board and flat.
// Last, home with all of today's solved at those sizes and the iPhone 13 mini's, in
// English and Estonian: the note that new ones come tomorrow before the check where it
// fits, clear of the row's label, and the check alone where it doesn't. Positions and
// sizes in dp, glyph and quad counts are printed verbose (DRAUGHTS_TEST_VERBOSE); by
// default the checks alone.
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

let DAY = 20406;            // 2025-11-14
let SET = rules::INTERNATIONAL;

// The test library: one capture, 32x21 over 27, at each difficulty, the ids from the
// hardest.
fn library_text() -> u8[>..] {
    var t: u8[>..] = [];
    t.append("# a test library\nvariant international\n");
    for i in 200 {
        let theme = if i % 2 == 0 { "captures 1" } else { "shots 2" };
        format(t, 199 - i, " | ", 300 + 10 * i, " | ", theme, " | take 1 in 1 | W:W32,47:B27,5 | 32x21\n");
    }
    return t;
}

fn overlaps(a: float4, b: float4) -> bool {
    let e: f32 = 0.5;
    return a.x + e < b.x + b.z && b.x + e < a.x + a.z && a.y + e < b.y + b.w && b.y + e < a.y + a.w;
}

// Whether a lies wholly inside b: a tile in the Today row's own, declared after it, which
// takes the presses over it (gui::press_widget, the last under the pointer).
fn within(a: float4, b: float4) -> bool {
    let e: f32 = 0.5;
    return a.x >= b.x - e && a.y >= b.y - e && a.x + a.z <= b.x + b.z + e && a.y + a.w <= b.y + b.w + e;
}

fn dp(r: float4, u: f32) -> u8[>..] {
    return str(floor(r.x / u + 0.5) as i64, ",", floor(r.y / u + 0.5) as i64, " ", floor(r.z / u + 0.5) as i64, "x",
               floor(r.w / u + 0.5) as i64);
}

fn icons(g: gui::Gui&, icon: i64) -> i64 {
    var n = 0;
    for q in g.quads { if q.look.x == gui::ICON && q.look.z == icon { n++; } }
    return n;
}

// Today's tiles in the library: the square picks (the draughts switch's are wider).
fn today_tiles(g: gui::Gui&, out: float4[..16]&) {
    out.clear();
    for q in g.quads {
        guard q.look.x == gui::BUTTON && (q.extra.y == gui::CHOICE || q.extra.y == gui::CHOSEN) else { continue; }
        if abs(q.rect.z - q.rect.w) < 0.5 && out.len < 16 { out.push(q.rect); }
    }
}

// Today's dots: the round fills and rings DOT dp across at most, those in the glow, the
// one ringed, and the rest.
fn dots(g: gui::Gui&, out: float4[..16]&) -> i64, i64, i64 {
    out.clear();
    let d = picker::DOT * g.scale;
    var lit = 0;
    var ringed = 0;
    var dim = 0;
    for q in g.quads {
        let round = abs(q.rect.z - q.rect.w) < 0.5 && abs(q.look.y - 0.5 * q.rect.z) < 0.5;
        guard (q.look.x == gui::FILL || q.look.x == gui::RING) && round && q.rect.z < d + 1.0 else { continue; }
        if out.len < 16 { out.push(q.rect); }
        if q.look.x == gui::RING { ringed++; } else if q.look.z > 0.5 { lit++; } else { dim++; }
    }
    return lit, ringed, dim;
}

// Today's record as the player's file keeps it.
fn record(sh: shell::Shell&) -> u8[>..] {
    let t .= sh.prefs.today[SET];
    var out: u8[>..] = [];
    format(out, "day ", t.day, ",");
    for id, k in t.picked.list {
        let i = puzzles::place_of(puzzles::library, id);
        format(out, " ", puzzles::library.list[i].difficulty, if puzzles::library.list[i].theme == puzzles::SHOTS { "s" } else { "c" },
               ":", t.stars[k]);
    }
    var seen = 0;
    for w in sh.prefs.seen[SET] { seen += popcount(w); }
    format(out, "; rating ", sh.prefs.puzzle_rating[SET], " after ", sh.prefs.puzzle_rated[SET], ", ", seen, " had");
    return out;
}

// What the library shows of Today: its tiles, lit, the moon, the lock.
fn library_line(sh: shell::Shell&, g: gui::Gui&) -> u8[>..] {
    var tiles: float4[..16] = [];
    today_tiles(g, tiles);
    var lit = -1;
    for q in g.quads {
        guard q.look.x == gui::BUTTON && q.extra.y == gui::CHOSEN else { continue; }
        for r, k in tiles { if r == q.rect { lit = k; } }
    }
    return str(tiles.len, " tiles, lit ", lit, ", calendar ", icons(g, gui::TODAY), ", moon ", icons(g, gui::MOON), ", locks ",
               icons(g, gui::LOCK));
}

// What home's Puzzles row shows of today: its dots, or the check.
fn home_line(g: gui::Gui&) -> u8[>..] {
    var at: float4[..16] = [];
    let lit, ringed, dim = dots(g, at);
    return str("dots ", lit, " filled ", dim, " not, check ", icons(g, gui::CHECK));
}

fn inside(a: float4, b: float4) -> bool {
    return a.x >= b.x - 0.5 && a.y >= b.y - 0.5 && a.x + a.z <= b.x + b.z + 0.5 && a.y + a.w <= b.y + b.w + 0.5;
}

// Home's Puzzles row once all of today's are solved: the check, and the note before it
// (its glyphs the row's dimmed ones) where the note fits between the label's end and
// the check, home::TOMORROW_GAP clear of the label; where it doesn't, the check alone.
// The room is what the label's advances leave before the check's gap, in dp; the note
// shows exactly when it wants no more, inside the row, clear of the label and the check.
fn home_note(g: gui::Gui&) -> u8[>..] {
    let u = g.scale;
    var check = float4 { 0.0, 0.0, 0.0, 0.0 };
    for q in g.quads { if q.look.x == gui::ICON && q.look.z == gui::CHECK { check = q.rect; } }
    var row = float4 { 0.0, 0.0, 0.0, 0.0 };
    for q in g.quads {
        guard q.look.x == gui::BUTTON && inside(check, q.rect) else { continue; }
        if row.z == 0.0 || q.rect.z * q.rect.w < row.z * row.w { row = q.rect; }
    }
    var n = 0;
    var box = float4 { 0.0, 0.0, 0.0, 0.0 };
    var label_end: f32 = 0.0;
    for q in g.quads {
        guard q.look.x == gui::TEXT && inside(q.rect, row) else { continue; }
        guard abs(q.color.w - 0.66) < 0.01 else {
            label_end = max(label_end, q.rect.x + q.rect.z);
            continue;
        }
        if n == 0 { box = q.rect; }
        else {
            let x1 = max(box.x + box.z, q.rect.x + q.rect.z);
            box.x = min(box.x, q.rect.x);
            box.z = x1 - box.x;
        }
        n++;
    }
    let label = row.x + (18.0 + 34.0 + 18.0) * u + gui::text_width(g, gui::LABEL, strings::get(strings::HOME_PUZZLES));
    let room = check.x - home::CHECK_GAP * u - label - home::TOMORROW_GAP * u;
    let wants = gui::text_width(g, gui::SMALL, strings::get(strings::DAILY_HOME_TOMORROW));
    var out: u8[>..] = [];
    if drive::verbose {
        format(out, "room ", floor(room / u + 0.5) as i64, " dp, the note wants ", floor(wants / u + 0.5) as i64, ": ");
        if n == 0 { format(out, "the check alone"); } else { format(out, "the note, ", n, " glyphs"); }
    } else {
        out.append(if wants <= room { "room for the note: " } else { "no room for the note: " });
        out.append(if n == 0 { "the check alone" } else { "the note" });
    }
    var wrong: u8[>..] = [];
    if (n > 0) != (wants <= room) { format(wrong, " shown ", n > 0, " where it fits ", wants <= room, ";"); }
    if n > 0 {
        if box.x < label_end + home::TOMORROW_GAP * u - 0.5 { format(wrong, " near the label;"); }
        if box.x + box.z > check.x { format(wrong, " over the check;"); }
    }
    if icons(g, gui::CHECK) != 1 { format(wrong, " no check;"); }
    if wrong.len > 0 { format(out, ";", wrong); } else { format(out, ", in place"); }
    return out;
}

// Home with all of today's solved at the tablet's, a 20:9 phone's at 480 dp, and the
// iPhone 13 mini's sizes, both ways, in English and Estonian: home_note's line each; then
// on the tablet in landscape a note too long for its room, which leaves the check alone.
fn homes(text: const u8[:], g: gui::Gui&) {
    let sizes = [float2 { 1920.0, 1200.0 }, float2 { 1200.0, 1920.0 }, float2 { 2400.0, 1080.0 }, float2 { 1080.0, 2400.0 },
                 float2 { 2436.0, 1125.0 }, float2 { 1125.0, 2436.0 }];
    let dps: f32[6] = [800.0, 800.0, 480.0, 480.0, 500.0, 500.0];
    let insets = [float4 { 0.0, 0.0, 0.0, 0.0 }, float4 { 0.0, 0.0, 0.0, 0.0 }, float4 { 0.0, 0.0, 0.0, 0.0 },
                  float4 { 0.0, 0.0, 0.0, 0.0 }, float4 { 150.0, 0.0, 150.0, 63.0 }, float4 { 0.0, 150.0, 0.0, 102.0 }];
    let names = ["the tablet, landscape", "the tablet, portrait", "a 20:9 phone at 480 dp, landscape",
                 "a 20:9 phone at 480 dp, portrait", "the iPhone 13 mini, landscape", "the iPhone 13 mini, portrait"];
    for lang in [strings::EN, strings::ET] {
        strings::use(lang);
        print("home with all of today's solved, ", strings::LANGUAGES[lang], ":");
        for size, i in sizes {
            gui::short_dp = dps[i];
            drive::size = size;
            g.scale = gui::scale_of(size.x, size.y);
            gui::test_faces(g);
            g.insets = insets[i];
            var sh = fresh(text);
            learn_all(sh);
            home(sh, g, 0.0);
            for k in sh.prefs.today[SET].picked.list.len { sh.prefs.today[SET].stars[k] = 3; }
            home(sh, g, 1.0);
            print("  ", names[i], ": ", home_note(g));
        }
    }
    g.insets = float4 { 0.0, 0.0, 0.0, 0.0 };
    gui::short_dp = 800.0;
    drive::size = sizes[0];
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    strings::use(strings::EN);
    strings::table[strings::DAILY_HOME_TOMORROW] = "New puzzles come tomorrow";
    var sh = fresh(text);
    learn_all(sh);
    home(sh, g, 0.0);
    for k in sh.prefs.today[SET].picked.list.len { sh.prefs.today[SET].stars[k] = 3; }
    home(sh, g, 1.0);
    print("  a longer note, the tablet, landscape: ", home_note(g));
    strings::use(strings::EN);
}

fn library(sh: shell::Shell&, g: gui::Gui&, now: f64) {
    sh.screen = shell::PICKER;
    sh.theme = -1;
    drive::idle(sh, g, now);
}

fn home(sh: shell::Shell&, g: gui::Gui&, now: f64) {
    sh.screen = shell::HOME;
    drive::idle(sh, g, now);
}

// Today's row in the library: its tile round the calendar or the moon, the whole row.
fn head(g: gui::Gui&) -> float4 {
    var mark = float4 { 0.0, 0.0, 0.0, 0.0 };
    for q in g.quads { if q.look.x == gui::ICON && (q.look.z == gui::TODAY || q.look.z == gui::MOON) { mark = q.rect; } }
    for q in g.quads { if q.look.x == gui::BUTTON && inside(mark, q.rect) { return q.rect; } }
    return float4 { 0.0, 0.0, 0.0, 0.0 };
}

// Taps today's tile k in the library and waits out the transition.
fn open(sh: shell::Shell&, g: gui::Gui&, k: i64, now: f64) {
    var tiles: float4[..16] = [];
    today_tiles(g, tiles);
    drive::tap(sh, g, drive::middle(tiles[k]), now);
    drive::idle(sh, g, now + 1.0);
}

fn sq(n: i64) -> u8[>..] {
    let v .= rules::VARIANTS[SET];
    return drive::name(v, v.bit_of[n]);
}

fn tap_sq(sh: shell::Shell&, g: gui::Gui&, n: i64, now: f64) { drive::tap(sh, g, drive::at(sh.out.layout, sq(n)), now); }

// Solves the daily puzzle showing, after `misses` taps on 47, which can't move while a
// capture is due; then lets the stars pop.
fn solve(sh: shell::Shell&, g: gui::Gui&, misses: i64, now: f64) {
    var t = now;
    for m in misses {
        tap_sq(sh, g, 47, t);
        t += 0.5;
    }
    tap_sq(sh, g, 32, t);
    tap_sq(sh, g, 21, t + 0.2);
    drive::idle(sh, g, t + 2.0);
}

// Next on the puzzle screen (back, settings, start over, next), then the transition.
fn next(sh: shell::Shell&, g: gui::Gui&, now: f64) {
    drive::tap(sh, g, drive::tile(g, 3), now);
    drive::idle(sh, g, now + 1.0);
}

fn playing(sh: shell::Shell&, g: gui::Gui&) -> u8[>..] {
    var at: float4[..16] = [];
    let lit, ringed, dim = dots(g, at);
    let screen = if sh.screen == shell::PUZZLE { "the puzzle" } else if sh.screen == shell::PICKER { "the library" } else { "home" };
    return str(screen, ", today's ", sh.puzzle.daily, ", its dots ", lit, " solved ", ringed, " this ", dim, " to come");
}

// Every tap's rect on the screen the last frame declared, with what's wrong.
fn check(g: gui::Gui&, what: const u8[:], extra: const u8[:]) {
    let w = drive::size.x;
    let h = drive::size.y;
    let u = g.scale;
    let safe = gui::safe(g, w, h);
    let n = drive::tiles(g);
    var wrong: u8[>..] = [];
    var below = 0;
    for i in n {
        let r = drive::rect(g, i);
        let across = r.x >= safe.x - 0.5 && r.x + r.z <= safe.x + safe.z + 0.5;
        if across && r.y >= safe.y - 0.5 && r.y + r.w > safe.y + safe.w + 0.5 {
            below++;
        } else if !across || r.y < safe.y - 0.5 || r.y + r.w > safe.y + safe.w + 0.5 {
            format(wrong, " tile ", i, " off the screen;");
        }
        for j in i {
            let q = drive::rect(g, j);
            if overlaps(r, q) && !within(r, q) { format(wrong, " tiles ", j, " and ", i, " overlap;"); }
        }
        if r.z < gui::TAP * u - 0.5 || r.w < gui::TAP * u - 0.5 { format(wrong, " tile ", i, " under 88 dp;"); }
    }
    var at: float4[..16] = [];
    dots(g, at);
    for d in at {
        if d.x < safe.x || d.y < safe.y || d.x + d.z > safe.x + safe.z || d.y + d.w > safe.y + safe.w { format(wrong, " a dot off the screen;"); }
        for i in n { if overlaps(d, drive::rect(g, i)) { format(wrong, " a dot on tile ", i, ";"); } }
    }
    var scrolled: u8[>..] = [];
    if below > 0 && drive::verbose { format(scrolled, ", ", below, " below the foot (the list scrolls)"); }
    else if below > 0 { scrolled.append(", the list scrolls"); }
    if g.quads.len >= gui::MAX_QUADS { format(wrong, " quads at the limit;"); }
    var quads: u8[>..] = [];
    if drive::verbose { format(quads, ", ", g.quads.len, " quads"); }
    print("  ", what, ": ", n, " tiles", extra, scrolled[..], quads[..], if wrong.len > 0 { str(";", wrong) } else { str(", all in place") });
}

// The slot's word under a daily puzzle's goal: its glyphs in the glow (gui::GLOW_TEXT),
// how many and where, and what's wrong: outside the glass panel next is on, or over a
// tile, an icon, or other text; next where it was on the middle puzzle.
fn word(g: gui::Gui&, next_was: const u8[:]) -> u8[>..] {
    let u = g.scale;
    let next = drive::rect(g, 3);
    var n = 0;
    var box = float4 { 0.0, 0.0, 0.0, 0.0 };
    for q in g.quads {
        guard q.look.x == gui::TEXT && abs(q.extra.z - gui::GLOW_TEXT) < 0.01 else { continue; }
        if n == 0 { box = q.rect; }
        else {
            let x1 = max(box.x + box.z, q.rect.x + q.rect.z);
            let y1 = max(box.y + box.w, q.rect.y + q.rect.w);
            box.x = min(box.x, q.rect.x);
            box.y = min(box.y, q.rect.y);
            box.z = x1 - box.x;
            box.w = y1 - box.y;
        }
        n++;
    }
    // The goal's icon and the first star, which the word may push down or shrink.
    var goal = float4 { 0.0, 0.0, 0.0, 0.0 };
    var star = float4 { 0.0, 0.0, 0.0, 0.0 };
    for q in g.quads {
        guard q.look.x == gui::ICON else { continue; }
        if q.look.z == gui::TARGET && goal.z == 0.0 { goal = q.rect; }
        if (q.look.z == gui::STAR || q.look.z == gui::STAR_OFF) && star.z == 0.0 { star = q.rect; }
    }
    var out: u8[>..] = [];
    if drive::verbose { format(out, "goal ", dp(goal, u), ", a star ", dp(star, u), ", "); }
    guard n > 0 else {
        if drive::verbose { format(out, "no word, next ", dp(next, u)); } else { out.append("no word"); }
        return out;
    }
    if drive::verbose { format(out, n, " glyphs in the glow at ", dp(box, u), ", next ", dp(next, u)); }
    else {
        // Which word, by its glyphs: Warm-up's or A bit harder's.
        let warm = strings::get(strings::DAILY_WARMUP).len;
        let stretch = strings::get(strings::DAILY_STRETCH).len;
        if n == warm { out.append("the warm-up's word"); }
        else if n == stretch { out.append("the harder one's word"); }
        else { format(out, "a word of ", n, " glyphs"); }
    }
    var wrong: u8[>..] = [];
    var inside = false;
    for q in g.quads {
        guard q.look.x == gui::GLASS && next.x >= q.rect.x && next.x + next.z <= q.rect.x + q.rect.z && next.y >= q.rect.y &&
              next.y + next.w <= q.rect.y + q.rect.w else { continue; }
        if box.x >= q.rect.x && box.x + box.z <= q.rect.x + q.rect.z && box.y >= q.rect.y && box.y + box.w <= q.rect.y + q.rect.w {
            inside = true;
        }
    }
    if !inside { format(wrong, " outside its panel;"); }
    for i in drive::tiles(g) { if overlaps(box, drive::rect(g, i)) { format(wrong, " on tile ", i, ";"); } }
    var others = 0;
    for q in g.quads {
        let mine = q.look.x == gui::TEXT && abs(q.extra.z - gui::GLOW_TEXT) < 0.01;
        guard !mine && (q.look.x == gui::TEXT || q.look.x == gui::ICON) && overlaps(box, q.rect) else { continue; }
        others++;
    }
    if others > 0 { format(wrong, " over ", others, " other glyphs or icons;"); }
    if dp(next, u) != next_was { format(wrong, " next moved;"); }
    if wrong.len > 0 { format(out, ";", wrong); } else { format(out, ", in place"); }
    return out;
}

// Today's first, a middle one, and the last on the puzzle screen, the board `board`, and
// what each shows of the slot's word; a course puzzle shows none.
fn slots(sh: shell::Shell&, g: gui::Gui&, count: i64, board: i64, now: f64) {
    sh.prefs.board = board;
    shell::apply_prefs(sh);
    var next_was: u8[>..] = [];
    for k in [1, 0, count - 1] {
        shell::play_daily(sh, k, now + k as f64);
        drive::idle(sh, g, now + k as f64 + 1.0);
        if k == 1 { next_was = dp(drive::rect(g, 3), g.scale); }
        let which = if k == 0 { "the first" } else if k == 1 { "the second" } else { "the last" };
        print("    ", if board == settings::RAISED { "3D, " } else { "flat, " }, which, ": ", word(g, next_was[..]));
    }
    shell::play_puzzle(sh, 0, now + 20.0);
    drive::idle(sh, g, now + 21.0);
    print("    ", if board == settings::RAISED { "3D, " } else { "flat, " }, "a course puzzle: ", word(g, next_was[..]));
}

fn layouts(text: const u8[:], g: gui::Gui&, count: i64) {
    let sizes = [float2 { 1920.0, 1200.0 }, float2 { 1200.0, 1920.0 }, float2 { 2400.0, 1080.0 }, float2 { 1080.0, 2400.0 }];
    let names = ["the tablet, landscape", "the tablet, portrait", "a 20:9 phone at 480 dp, landscape",
                 "a 20:9 phone at 480 dp, portrait"];
    for size, i in sizes {
        gui::short_dp = if i < 2 { 800.0 } else { 480.0 };
        drive::size = size;
        g.scale = gui::scale_of(size.x, size.y);
        gui::test_faces(g);
        var sh = fresh(text);
        sh.prefs.daily_count = count;
        learn_all(sh);
        library(sh, g, 0.0);
        var tiles: float4[..16] = [];
        today_tiles(g, tiles);
        var where: u8[>..] = [];
        format(where, ", Today's ", tiles.len);
        if drive::verbose { format(where, " from ", dp(tiles[0], g.scale), " to ", dp(tiles[tiles.len - 1], g.scale)); }
        print(names[i], ", ", count, " a day:");
        check(g, "the library", where[..]);
        open(sh, g, 1, 1.0);
        var at: float4[..16] = [];
        dots(g, at);
        var each: u8[>..] = [];
        format(each, ", ", at.len, " dots");
        if drive::verbose { format(each, " from ", dp(at[0], g.scale), ", next ", dp(drive::rect(g, 3), g.scale)); }
        check(g, "a daily puzzle", each[..]);
        // Round the 3D board, in its corner panels.
        sh.prefs.board = settings::RAISED;
        shell::apply_prefs(sh);
        drive::idle(sh, g, 3.0);
        dots(g, at);
        each.clear();
        format(each, ", ", at.len, " dots");
        if drive::verbose { format(each, " from ", dp(at[0], g.scale), ", next ", dp(drive::rect(g, 3), g.scale)); }
        check(g, "on the 3D board", each[..]);
        // The slot's word, round the 3D board and on the flat one.
        slots(sh, g, count, settings::RAISED, 4.0);
        slots(sh, g, count, settings::FLAT, 30.0);
    }
    gui::short_dp = 800.0;
}

// A shell with the test library and the day, at home.
fn fresh(text: const u8[:]) -> shell::Shell {
    var sh = shell::new(SET);
    puzzles::index_library(text, puzzles::library);
    sh.library = SET;
    sh.library_text = text;
    sh.day = DAY;
    return sh;
}

// Every Learn puzzle of the set solved, with three stars.
fn learn_all(sh: shell::Shell&) {
    for p in puzzles::all.list { if p.theme == puzzles::LEARN { sh.prefs.stars[SET][p.id] = 3; } }
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    let text = library_text();
    var g = gui::Gui {};
    drive::size = float2 { 1920.0, 1200.0 };
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    var sh = fresh(text);
    print("the library: ", puzzles::library.list.len, " puzzles");
    print("Today's tiles' ids ", picker::TODAY_IDS, " to ", picker::TODAY_IDS + puzzles::MAX_DAILY - 1, ", the picker's ", gui::PICKER_IDS,
          " to ", gui::PICKER_IDS + gui::IDS_SPAN[5] - 1, ", Practice's ", picker::PRACTICE_ID);

    // Open from the start: nothing solved, home picks the day.
    sh.changed = false;
    home(sh, g, 0.2);
    print("nothing solved: ", record(sh), "; to save ", sh.changed);
    print("  home: ", home_line(g));
    var written: u8[>..] = [];
    settings::write(sh.prefs, written);
    let back = settings::parse(written);
    print("  read back: day ", back.today[SET].day, ", ", back.today[SET].picked.list.len, " puzzles, the same ",
          back.today[SET].picked.list == sh.prefs.today[SET].picked.list);
    sh.changed = false;
    library(sh, g, 0.3);
    print("  the library: ", library_line(sh, g));
    home(sh, g, 0.4);
    library(sh, g, 0.5);
    print("the same day again: ", record(sh), "; to save ", sh.changed);

    // The first: solved at once, three stars, the rating moved.
    open(sh, g, 0, 1.0);
    print("tile 0: ", playing(sh, g));
    solve(sh, g, 0, 3.0);
    print("  solved: ", playing(sh, g), "; ", record(sh));
    next(sh, g, 6.0);
    print("  next: ", playing(sh, g));
    // Back to the library, then the first again: a miss, two stars, the three kept.
    drive::tap(sh, g, drive::tile(g, 0), 8.0);
    drive::idle(sh, g, 9.0);
    print("  back: ", playing(sh, g), ", the library: ", library_line(sh, g));
    // Today's row by its mark opens the lit one, the first unsolved; tile 0 in it opens
    // its own (below).
    drive::tap(sh, g, float2 { head(g).x + 40.0 * g.scale, drive::middle(head(g)).y }, 9.1);
    drive::idle(sh, g, 9.5);
    print("  Today's row by its mark: ", playing(sh, g));
    drive::tap(sh, g, drive::tile(g, 0), 9.6);
    drive::idle(sh, g, 9.95);
    open(sh, g, 0, 10.0);
    solve(sh, g, 1, 12.0);
    print("  played again with a miss: won ", sh.puzzle.won, "; ", record(sh));
    // On through the rest, the second with two misses.
    next(sh, g, 16.0);
    solve(sh, g, 2, 18.0);
    next(sh, g, 22.0);
    solve(sh, g, 0, 24.0);
    next(sh, g, 28.0);
    print("  the fourth: ", playing(sh, g));
    solve(sh, g, 0, 30.0);
    print("  solved: ", playing(sh, g), "; ", record(sh));
    next(sh, g, 34.0);
    print("  next after the last: ", playing(sh, g), ", the library: ", library_line(sh, g));
    // All solved, Today's row by its bottom right corner, past the tiles, opens the first.
    let row = head(g);
    drive::tap(sh, g, float2 { row.x + row.z - 4.0 * g.scale, row.y + row.w - 4.0 * g.scale }, 35.0);
    drive::idle(sh, g, 35.5);
    print("  Today's row by its corner: ", playing(sh, g));
    home(sh, g, 36.0);
    print("  home: ", home_line(g));

    // Six a day from now, chosen today: today stays four.
    settings::choose(sh.prefs, settings::DAILY_ROW, 2);
    library(sh, g, 37.0);
    print("6 a day chosen: ", record(sh));
    // The next day: six more, none had, still Captures alone.
    sh.day = DAY + 1;
    home(sh, g, 38.0);
    print("the next day: ", record(sh));
    print("  home: ", home_line(g));
    // A Shots puzzle solved in the course: the day after may pick Shots.
    for p in puzzles::all.list {
        guard p.theme == puzzles::SHOTS else { continue; }
        sh.prefs.stars[SET][p.id] = 1;
        break;
    }
    sh.day = DAY + 2;
    library(sh, g, 39.0);
    print("a Shots puzzle solved, the day after: ", record(sh));

    // Starting again clears it all; the puzzles a day stay.
    shell::start_again(sh, 0);
    print("started again: ", record(sh), ", ", sh.prefs.daily_count, " a day");

    // A player's file from before ids, with the built-in library: its record's and its
    // seen bits' puzzles are those of the lines they named then.
    old_file();

    // Learn solved in Russian alone opens Today in International.
    elsewhere(text, g);

    // Themes by the rating, and the step while the record is flawless.
    by_rating(text, g);

    // A theme's Practice.
    practice(text, g);

    // Every puzzle of the themes opened had: Today tops up with ones had before.
    dry(text, g);

    // The layouts.
    layouts(text, g, 4);
    layouts(text, g, 8);

    // Home's note before the check.
    homes(text, g);
}

// Russian's Learn solved, International's not touched, International's set shown: the
// day's rating starts from Russian's course stars, the best the player has; a Russian
// rating of 900 already, it starts from that.
fn elsewhere(text: const u8[:], g: gui::Gui&) {
    let c .= puzzles::course(rules::RUSSIAN);
    for rated in [0, 900] {
        var sh = fresh(text);
        sh.prefs.puzzle_rating[rules::RUSSIAN] = rated;
        for id, i in c.ids { if c.themes[i] == puzzles::LEARN { sh.prefs.stars[rules::RUSSIAN][id] = 3; } }
        home(sh, g, 1.0);
        print("Russian's Learn", if rated > 0 { ", rated 900" } else { "" }, ": ", home_line(g), "; ", record(sh));
    }
}

// The Practice puzzle playing: its theme, its difficulty and theme in the library, and
// whether its first try is still to move the rating; then the record.
fn practice_line(sh: shell::Shell&) -> u8[>..] {
    let i = puzzles::place_of(puzzles::library, sh.puzzle.own.id - 1);
    let e = puzzles::library.list[i];
    return str("practice ", sh.practice, ", ", e.difficulty, if e.theme == puzzles::SHOTS { "s" } else { "c" }, ", to rate ",
               sh.practice_rated, "; ", record(sh));
}

// Practice: Captures' row in the library opens its page, whose last tile is Practice's
// play; it opens one of Captures' library puzzles near the player's rating, not had
// before, marked had, with no dots, and counted a miss while unsolved. Its first solve
// moves the rating from where it stood before instead, and a solve again after start
// over doesn't; next opens another, and back goes to Captures' page. One not had before
// left unsolved keeps its miss: it can't be had again (2026-12-05). With every Captures
// puzzle had, play opens one had before, which moves nothing, the theme's next after the
// one just played, so each comes again before any comes twice; from the page again, Play
// opens the pick near the rating (it opened the next in turn, 2026-12-10). King shots,
// which the test library hasn't, shows no Practice.
fn practice(text: const u8[:], g: gui::Gui&) {
    var sh = fresh(text);
    library(sh, g, 0.0);
    drive::tap(sh, g, drive::tile(g, drive::THEME_ROW), 0.1);
    drive::idle(sh, g, 0.5);
    print("Captures' row: theme ", sh.theme, ", Practice's marks ", icons(g, gui::NEXT));
    drive::tap(sh, g, drive::tile(g, drive::tiles(g) - 1), 0.6);
    drive::idle(sh, g, 1.6);
    print("  play: ", playing(sh, g), "; ", practice_line(sh));
    solve(sh, g, 1, 2.0);
    print("  solved with a miss: won ", sh.puzzle.won, "; ", practice_line(sh));
    drive::tap(sh, g, drive::tile(g, 2), 5.0);              // start over
    solve(sh, g, 0, 5.5);
    print("  again: won ", sh.puzzle.won, "; ", practice_line(sh));
    let first = sh.puzzle.own.id;
    next(sh, g, 8.0);
    print("  next: ", playing(sh, g), ", another ", sh.puzzle.own.id != first, "; ", practice_line(sh));
    solve(sh, g, 0, 9.0);
    print("  solved: ", practice_line(sh));
    drive::tap(sh, g, drive::tile(g, 0), 12.0);             // back
    drive::idle(sh, g, 13.0);
    print("  back: screen ", sh.screen == shell::PICKER, ", theme ", sh.theme);
    shell::play_practice(sh, puzzles::CAPTURES, 13.5);
    drive::idle(sh, g, 14.5);
    print("  play again: ", practice_line(sh));
    drive::tap(sh, g, drive::tile(g, 0), 15.0);             // back, unsolved
    drive::idle(sh, g, 16.0);
    print("  back unsolved: screen ", sh.screen == shell::PICKER, "; ", record(sh));
    for e in puzzles::library.list {
        if e.theme == puzzles::CAPTURES { sh.prefs.seen[SET][e.id / 64] |= rules::bit(e.id % 64); }
    }
    let last = sh.puzzle.own.id;
    print("every Captures puzzle had: play ", shell::play_practice(sh, puzzles::CAPTURES, 17.0), ", not the last ",
          sh.puzzle.own.id != last, "; ", practice_line(sh));
    drive::idle(sh, g, 18.0);
    solve(sh, g, 0, 18.5);
    print("  solved: ", practice_line(sh));
    // On through them: every one of Captures' once before the first again.
    var n = 0;
    for e in puzzles::library.list { if e.theme == puzzles::CAPTURES { n++; } }
    let start = sh.puzzle.own.id;
    var had: u64[puzzles::SEEN_WORDS] = [0; puzzles::SEEN_WORDS];
    var twice = 0;
    var steps = 0;
    var around = false;
    while steps < n + 1 && !around {
        shell::play_practice(sh, puzzles::CAPTURES, 21.0);
        steps++;
        let id = sh.puzzle.own.id - 1;
        if had[id / 64] & rules::bit(id % 64) != 0 { twice++; }
        had[id / 64] |= rules::bit(id % 64);
        around = sh.puzzle.own.id == start;
    }
    print("  on through Captures' ", n, ": back to the first after ", steps, ", none twice before ", twice == 0, ", to rate ",
          sh.practice_rated);
    // Back to the page, and Play there: the pick near the rating, not the next in turn
    // (on through one more where the next in turn is that pick).
    var none: u64[puzzles::SEEN_WORDS] = [0; puzzles::SEEN_WORDS];
    var near = puzzles::Day { list: [] };
    puzzles::pick(puzzles::library, sh.day, shell::playing_id(sh), sh.prefs.puzzle_rating[SET], rules::bit(puzzles::CAPTURES), none, 1, near);
    for _ in 2 {
        let id = sh.puzzle.own.id - 1;
        guard id == near.list[0] || shell::next_in_theme(puzzles::library, puzzles::CAPTURES, id) == near.list[0] else { break; }
        shell::play_practice(sh, puzzles::CAPTURES, 21.0);
    }
    let in_turn = shell::next_in_theme(puzzles::library, puzzles::CAPTURES, sh.puzzle.own.id - 1);
    sh.screen = shell::PUZZLE;
    drive::idle(sh, g, 21.5);
    drive::tap(sh, g, drive::tile(g, 0), 21.6);             // back
    drive::idle(sh, g, 22.6);
    drive::tap(sh, g, drive::tile(g, drive::tiles(g) - 1), 24.9);
    drive::idle(sh, g, 25.9);
    print("  back to the page, play: the pick near the rating ", sh.puzzle.own.id - 1 == near.list[0], ", the next in turn ",
          sh.puzzle.own.id - 1 == in_turn, "; ", practice_line(sh));
    sh.screen = shell::PICKER;
    sh.theme = puzzles::KING_SHOTS;
    drive::idle(sh, g, 26.0);
    print("King shots' page: Practice's marks ", icons(g, gui::NEXT), ", play ", shell::play_practice(sh, puzzles::KING_SHOTS, 26.1));
}

// Today with every puzzle of the themes opened had (Captures alone, nothing solved): the
// day still picks its four, had before, which the library shows as tiles, not the moon,
// and home as dots; and with all but one had, that one and three had before. A day that
// came back short showed the moon for good (2026-12-10).
fn dry(text: const u8[:], g: gui::Gui&) {
    for left in [0, 1] {
        var sh = fresh(text);
        var kept = -1;
        for e in puzzles::library.list {
            guard e.theme == puzzles::CAPTURES else { continue; }
            if kept < 0 && left > 0 { kept = e.id; continue; }
            sh.prefs.seen[SET][e.id / 64] |= rules::bit(e.id % 64);
        }
        home(sh, g, 0.0);
        let picked .= sh.prefs.today[SET].picked.list;
        var has_kept = false;
        for id in picked { if id == kept { has_kept = true; } }
        print("every Captures puzzle had but ", left, ": ", picked.len, " picked", if left > 0 { str(", the one left among them ", has_kept) } else { str("") },
              "; ", record(sh));
        print("  home: ", home_line(g));
        library(sh, g, 0.5);
        print("  the library: ", library_line(sh, g));
    }
}

// The themes the day may pick with Learn alone solved, by the rating; then four first
// solves, three stars thrice and then one, each one's rating and record, beside the
// ratings the step by count alone gives.
fn by_rating(text: const u8[:], g: gui::Gui&) {
    var sh = fresh(text);
    learn_all(sh);
    for rating in [599, 600, 800] {
        let t = shell::opened_themes(sh.prefs.stars[SET], rating);
        var names: u8[>..] = [];
        for name, i in puzzles::THEME_NAMES { if t & rules::bit(i) != 0 { format(names, " ", name); } }
        print("Learn alone, rating ", rating, ":", names);
    }
    home(sh, g, 0.0);
    var by_count = sh.prefs.puzzle_rating[SET];
    var line:  u8[>..] = [];
    var plain: u8[>..] = [];
    for k in 4 {
        let won = if k == 3 { 1 } else { 3 };
        let i = puzzles::place_of(puzzles::library, sh.prefs.today[SET].picked.list[k]);
        by_count = puzzles::rated(by_count, k, puzzles::library.list[i].difficulty, won);
        shell::daily_solved(sh, k, won);
        format(line, " ", sh.prefs.puzzle_rating[SET], if sh.prefs.puzzle_flawless[SET] { " flawless," } else { "," });
        format(plain, " ", by_count);
    }
    print("first solves 3, 3, 3, 1 from ", sh.prefs.today[SET].picked.list.len, ":", line, " by count alone", plain);
    shell::daily_solved(sh, 3, 3);
    print("  the last played again for three: ", sh.prefs.puzzle_rating[SET], " after ", sh.prefs.puzzle_rated[SET], ", flawless ",
          sh.prefs.puzzle_flawless[SET]);
}

// The built-in International library's first lines from before it had ids: the
// line a player's file then named a puzzle by, and its position.
let OLD_LINES = [0, 12, 40, 55, 70];
let OLD_FENS = ["B:W16,21,26,28,32,33,42:B15,20,24,25,29,30,34", "B:W23,31,32,35,36,40,41:B8,11,12,13,14,17,19",
                "W:W35,43,45,47,48,49,50:B9,19,20,25,28,29,30", "B:W22,29,31,34,35,37,38,39:B4,9,10,14,15,19,20,24",
                "W:W18,30,34,35,39,44,46,48:B1,3,12,16,21,23,24,31"];

fn old_file() {
    var sh = shell::new(SET);
    sh.prefs = settings::parse("daily.international = 20406 12:3 40:0 55:0 70:0\nseen.international = 0:1001\n");
    learn_all(sh);
    shell::load_library(sh);
    sh.day = DAY;
    shell::read_daily(sh);
    var same = 0;
    for pz, k in sh.daily.list { if rules::fen(pz.start) == OLD_FENS[k + 1] { same++; } }
    var had = 0;
    var pz = default<puzzles::Puzzle>();
    for line, k in OLD_LINES {
        guard k == 0 || k == 1 else { continue; }
        if puzzles::is_seen(sh.prefs.seen[SET], line) && puzzles::entry_by_id(sh.library_text, puzzles::library, line, pz) &&
           rules::fen(pz.start) == OLD_FENS[k] { had++; }
    }
    print("a file from before ids: today's ", sh.daily.list.len, " read, ", same, " the same puzzles; had ", had, " of 2 the same");
}
