// Who's playing (prototypes/players.html; rendering.md, "Home"): home's face
// beside the wordmark opens a glass card over the dimmed home with a face per player, its
// name under it, the player playing lit with the glow ring, then + while there is room.
// A face switches to that player and closes the card. The pencil puts a badge on each
// face, and a face then opens its sheet; + opens the sheet for a new player. The faces
// wrap into rows; where the rows are too tall for a landscape phone, the faces shrink.
//
// The sheet: back (to the card), the face and name or "New player", and done; the
// pictures, those other players have dimmed, in pages (`Pages`) where they don't all fit
// at once: the arrows, a swipe, or the keys' focus moving past a page's edge slide to the
// next, and the sheet opens on the page holding the chosen animal. Then the name, a field
// a tap tall that brings up the keyboard; and for a player already there, start again and
// remove, each a hold of 1.5 s (remove only while there is another player). On a phone
// in landscape the pictures stand at the left, the arrows either side of them, and the
// name and the holds at the right. While the name is typed the card stands at the top of
// the screen, clear of the keyboard.
//
// Done on a new player's sheet, and on a fresh install's first, asks "do you know how to
// play?" (prototypes/tutorial.html, ask a): the player's face over the question
// and two answers, show me (how to play, lit) and I know how; back or a tap outside
// closes it unanswered, and home's How to play row stays for them (shell::resume).
namespace player_card;
import std;
import vec;

let CLOSED = 0;
let PICKING = 1;            // who's playing
let SHEET = 2;              // a player's sheet
let ASKING = 3;             // a new player's "do you know how to play?"

// What the card asks the shell for.
let NOTHING = gui::ASK_NOTHING;
let CHANGED = gui::ASK_CHANGED; // only the card changed
let SWITCH = gui::ASK_OWN;  // to the player at the index given
let CREATE = gui::ASK_OWN + 1; // a new player with the sheet's picture and name
let SAVE = gui::ASK_OWN + 2; // the sheet's picture and name for its player
let AGAIN = gui::ASK_OWN + 3; // start the sheet's player again
let REMOVE = gui::ASK_OWN + 4; // remove the sheet's player
let LEARN = gui::ASK_OWN + 5; // how to play, from the question
let KNOWN = gui::ASK_OWN + 6; // the player knows how

// The widget ids, from gui::WHO_IDS, each on from the one before by as many as it takes,
// so no two meet; test/gui/ids keeps IDS_END inside who's range.
let OUTSIDE_ID = gui::WHO_IDS;      // round the card,
let CARD_ID = OUTSIDE_ID + 1;       // the card,
let BACK_ID = CARD_ID + 1;          // its back,
let EDIT_ID = BACK_ID + 1;          // its pencil,
let FACE_IDS = EDIT_ID + 1;         // and the players' faces, then the new player's
let SHEET_BACK_ID = FACE_IDS + players::MAX_PLAYERS + 1; // a player's sheet: back,
let DONE_ID = SHEET_BACK_ID + 1;    // done,
let PICTURE_IDS = DONE_ID + 1;      // the pictures, one an animal,
let PAGE_BACK_ID = PICTURE_IDS + players::ANIMALS.len; // the pages' arrows,
let PAGE_ON_ID = PAGE_BACK_ID + 1;
let SWIPE_ID = PAGE_ON_ID + 1;      // a swipe across the page, holding the pointer,
let NAME_ID = SWIPE_ID + 1;         // the name,
let AGAIN_ID = NAME_ID + 1;         // start again,
let REMOVE_ID = AGAIN_ID + 1;       // and remove
let SHOW_ID = REMOVE_ID + 1;        // the question's show me,
let KNOWN_ID = SHOW_ID + 1;         // and I know how
let IDS_END = KNOWN_ID + 1;

let HOLD = 1.5;             // seconds start again and remove are held

// The parts, in dp: the head, the name's field, and the holds are gui::tap_size() tall.
let EDGE = 16.0;            // the card keeps from the safe area's edges
let PAD = 24.0;             // the card's sides; 20 above, 24 below
let GAP = 14.0;             // between the head and the rest
let TILE_GAP = 12.0;        // between the faces
let WIDEST = 900.0;         // the faces' room at most
let FACE:       f32 = 0.72; // a face's share of its tile's width,
let LEAST_FACE: f32 = 0.5;  // and the least it shrinks to where the rows are too tall
let PIC_GAP = 10.0;
let TITLE_H = 28.0;         // a dim name over the pictures and over the name
let ROW_GAP = 10.0;
// The pictures' pages: a picture LEAST_PIC (a tap) to MOST_PIC dp across, at most
// PHONE_ROWS rows on a phone, PAGE_MOST pictures to a page; a page's arrows each a tap
// across, reaching ARROW_IN dp into the card's side, or in landscape ARROW_IN_WIDE into
// the gap before the name;
// PAGE_GAP dp between pages as they slide, SLIDE seconds; the page dots DOT dp across,
// DOT_GAP apart. A swipe turns the page past a sixth of it, or a flick: FLICK dp in
// FLICK_TIME seconds.
let MOST_PIC = 112.0;
let PHONE_ROWS = 3;
let PAGE_MOST = 8;
let ARROW_IN = 16.0;
let ARROW_IN_WIDE = 24.0;
let ARROW_ICON = 40.0;      // a chevron's room beside the page,
let BAR_ICON = 36.0;        // and under it
let ARROW_STROKE = 1.4;     // its stroke, of the icons' 24-unit grid: thin
let PAGE_GAP = 32.0;
let SLIDE = 0.28;
let DOT = 9.0;
let DOT_GAP = 7.0;
let FLICK = 30.0;
let FLICK_TIME = 0.25;

struct PlayerCard {
    state:    i64           = CLOSED,
    editing:  bool          = false,    // the pencil: a face opens its sheet
    target:   i64           = -1,       // the player the sheet is for, or -1 for a new one
    picture:  i64           = 0,        // the sheet's picture and name as chosen so far
    name:     players::Name = [],
    typing:   bool          = false,    // the name takes the keyboard's characters
    keyboard: i64           = 0,        // the name's taps, so the app brings the keyboard up again
    first:    bool          = false,    // the first run's sheet, for the one player there is
    // The pictures' page shown, -1 for the chosen animal's once laid out; how far the
    // pages stand off it, in pixels, as a slide to it began (`slide_from`, at `slide_at`);
    // a swipe: whether a press on the page may become one, where and when it went down,
    // and whether it has; and whether the sheet took Left and Right for its own pages
    // (gui::claim_sideways) last frame.
    page:       i64  = -1,
    slide_from: f32  = 0.0,
    slide_at:   f64  = -1.0,
    armed:      bool = false,
    swiping:    bool = false,
    swipe_x:    f32  = 0.0,
    swipe_at:   f64  = 0.0,
    sideways:   bool = false,
}

// The sheet's pictures laid out: a picture's side in dp, the columns and rows of a page,
// how many pictures a page holds and how many pages they take, and where the arrows
// stand: under the page, either side of its dots (`below`), or beside it; none with one
// page.
struct Pages {
    size:  f32  = 0.0,
    cols:  i64  = 1,
    rows:  i64  = 1,
    per:   i64  = 1,
    count: i64  = 1,
    below: bool = false,
}

// A fresh install's first run: the sheet for the one player there is, so the child picks
// their badge and perhaps a name; done, back, or a tap outside it keeps them and asks
// whether they know how to play.
fn first_run(w: PlayerCard&, ps: players::Players&) {
    sheet_for(w, ps, 0);
    w.first = true;
}

// Opens who's playing.
fn open(w: PlayerCard&) {
    w.state = PICKING;
    w.first = false;
    w.editing = false;
    w.typing = false;
}

// Android's back: the sheet goes back to the card, the card closes; the first run's
// sheet goes on to the question, as done does. True then, for the shell to save the
// sheet's picture and name (SAVE).
fn back(w: PlayerCard&) -> bool {
    w.typing = false;
    if w.state == SHEET && w.first {
        finish(w, false, true, NOTHING);
        return true;
    }
    w.state = if w.state == SHEET { PICKING } else { CLOSED };
    return false;
}

// A face's tile on the card: its width in dp, and its height, the face `face` of the
// width over the name.
fn tile_w(area: float4, u: f32) -> f32 { if gui::phone(area, u) { 120.0 } else { 156.0 } }
fn tile_h(area: float4, u: f32, face: f32) -> f32 { face * tile_w(area, u) + 58.0 }

// The face's share of its tile's width for `rows` rows: FACE, less where the card would
// be taller than the safe area (two rows on a landscape phone), in hundredths, down to
// LEAST_FACE.
fn face_share(area: float4, u: f32, rows: i64) -> f32 {
    let room = area.w / u - 2.0 * EDGE;
    let rest = 20.0 + gui::tap_size() + GAP + 24.0 + rows * 58.0 + (rows - 1) * TILE_GAP;
    let fits = floor((room - rest) / (rows * tile_w(area, u)) * 100.0) / 100.0;
    return clamp(fits, LEAST_FACE, FACE);
}

// The faces' tiles: how many there are, how many a row holds, and how many rows, so
// those that don't fit in one row go into rows as even as they can be.
fn grid(ps: players::Players&, area: float4, u: f32) -> i64, i64, i64 {
    let count = ps.list.len + (if ps.list.len < players::MAX_PLAYERS { 1 } else { 0 });
    let t = tile_w(area, u);
    let room = min(area.z / u - 2.0 * EDGE - 2.0 * PAD, WIDEST);
    let fit = max(1, floor((room + TILE_GAP) / (t + TILE_GAP)) as i64);
    let per = if count <= fit { count } else { (count + (count + fit - 1) / fit - 1) / ((count + fit - 1) / fit) };
    return count, per, (count + per - 1) / per;
}

// Declares the card over home for this frame: the screen dimmed (`screen`, the whole
// window), the card in the safe area `area`. Returns what it asks for and, for SWITCH,
// the player's place in the list.
fn frame(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, area: float4, screen: float4) -> i64, i64 {
    gui::rounded_rect(g, screen, float4 { 0.0, 0.0, 0.0, 0.42 }, 0.0);
    // A tap on the dimmed home outside the card closes it.
    let outside, unused = gui::press_widget(g, OUTSIDE_ID, screen, false);
    var ask = NOTHING;
    var index = -1;
    if w.state == SHEET {
        ask, index = sheet(w, ps, g, area);
    } else if w.state == ASKING {
        ask = asking(w, ps, g, area);
    } else {
        ask, index = picker(w, ps, g, area);
    }
    // The first run's sheet goes on to the question, as done does.
    if ask == NOTHING && outside && w.state == SHEET && w.first { return finish(w, false, true, NOTHING); }
    if ask == NOTHING && outside {
        w.state = CLOSED;
        w.typing = false;
        return CHANGED, -1;
    }
    return ask, index;
}

// The card's glass in r, which takes a press on it so it never reaches the dimmed home.
fn card(g: gui::Gui&, r: float4) {
    gui::glass(g, r, 32.0);
    gui::press_widget(g, CARD_ID, r, false);
}

// A glass round tile a tap across with an icon, as settings' back: true when tapped.
fn glass_tile(g: gui::Gui&, id: i64, r: float4, icon: i64, style: i64) -> bool {
    gui::glass(g, r, 22.0);
    return gui::tile(g, id, r, icon, style, 22.0);
}

// Who's playing: back, the title, the pencil; the faces.
fn picker(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, area: float4) -> i64, i64 {
    let u = g.scale;
    let count, per, rows = grid(ps, area, u);
    let t = tile_w(area, u);
    let face_k = face_share(area, u, rows);
    let th = tile_h(area, u, face_k);
    let title = strings::get(strings::PLAYERS_WHO);
    let room = area.z - 2.0 * (EDGE + PAD) * u;
    let tiles = per * t + (per - 1) * TILE_GAP;
    let head = (2.0 * gui::tap_size() + 32.0) * u + gui::text_width(g, gui::LABEL, title);
    let width = min(max(tiles * u, head), room) + 2.0 * PAD * u;
    let height = (20.0 + gui::tap_size() + GAP + rows * th + (rows - 1) * TILE_GAP + 24.0) * u;
    let r = gui::center(area, width, height);
    card(g, r);
    var c = float4 { r.x + PAD * u, r.y + 20.0 * u, r.z - 2.0 * PAD * u, r.w - 44.0 * u };
    var ask = NOTHING;
    var row = gui::cut_top(c, gui::tap_size() * u);
    gui::cut_top(c, GAP * u);
    if glass_tile(g, BACK_ID, gui::cut_left(row, gui::tap_size() * u), gui::BACK, gui::PLAIN) {
        w.state = CLOSED;
        ask = CHANGED;
    }
    if glass_tile(g, EDIT_ID, gui::cut_right(row, gui::tap_size() * u), gui::PENCIL, if w.editing { gui::ON } else { gui::PLAIN }) {
        w.editing = !w.editing;
        ask = CHANGED;
    }
    gui::cut_left(row, gui::PAD_WIDE * u);
    gui::cut_right(row, gui::PAD_WIDE * u);
    let face = gui::face_that_fits(g, gui::LABEL, title, row.z);
    if gui::text_width(g, face, title) <= row.z { gui::text(g, face, row, title, 1.0, 0.0, gui::LEFT); }
    // The faces, row by row, each row centered.
    for i in count {
        let line = i / per;
        let in_line = min(per, count - line * per);
        let x0 = c.x + 0.5 * (c.z - (in_line * t + (in_line - 1) * TILE_GAP) * u);
        let tr = float4 { x0 + (i % per) * (t + TILE_GAP) * u, c.y + line * (th + TILE_GAP) * u, t * u, th * u };
        let add = i == ps.list.len;
        let tapped = gui::tile(g, FACE_IDS + i, tr, gui::NO_ICON, if w.editing && !add { gui::QUIET } else { gui::ROW }, 24.0);
        var inner = gui::inset(tr, gui::PAD * u);
        let fs = face_k * t * u;
        // A face with no name under it (add, a player not named) in the tile's middle.
        let named = !add && ps.list[i].name.len > 0;
        let fr = if named { gui::center(gui::cut_top(inner, fs), fs, fs) } else { gui::center(inner, fs, fs) };
        if named { gui::cut_top(inner, 8.0 * u); }
        if add {
            gui::player_badge(g, fr, -1, 1.0, false);
        } else {
            let p .= ps.list[i];
            gui::player_badge(g, fr, p.picture, 1.0, i == ps.playing);
            let nf = gui::face_that_fits(g, gui::BODY, p.name[..], inner.z);
            gui::text(g, nf, inner, p.name[..], 1.0, 0.0, gui::CENTER);
            if w.editing {
                // A dark disc with a light rim under the pencil, so it reads over the
                // face's light picture.
                let b = float4 { tr.x + tr.z - 48.0 * u, tr.y + 8.0 * u, 40.0 * u, 40.0 * u };
                gui::rounded_rect(g, b, float4 { 1.0, 1.0, 1.0, 0.85 }, 20.0 * u);
                gui::rounded_rect(g, gui::inset(b, 2.0 * u), float4 { 0.16, 0.12, 0.10, 0.95 }, 18.0 * u);
                gui::glyph_icon(g, gui::center(b, 22.0 * u, 22.0 * u), gui::PENCIL, gui::PLAIN, 0.0, 1.0);
            }
        }
        guard tapped else { continue; }
        if add {
            sheet_for(w, ps, -1);
            ask = CHANGED;
        } else if w.editing {
            sheet_for(w, ps, i);
            ask = CHANGED;
        } else {
            w.state = CLOSED;
            guard i != ps.playing else { return CHANGED, i; }
            return SWITCH, i;
        }
    }
    return ask, -1;
}

// Opens the sheet for the player at `index`, or -1 for a new one with the first free
// picture, on the page holding its picture.
fn sheet_for(w: PlayerCard&, ps: players::Players&, index: i64) {
    w.state = SHEET;
    w.target = index;
    w.typing = false;
    w.name.clear();
    if index >= 0 {
        w.picture = ps.list[index].picture;
        w.name = ps.list[index].name;
    } else {
        w.picture = players::free_picture(ps, -1);
    }
    w.page = -1;
    w.slide_at = -1.0;
    w.armed = false;
    w.swiping = false;
    w.sideways = false;
}

// How many pictures `q` dp across fit in a row `room` dp wide.
fn columns(room: f32, q: f32) -> i64 { floor((room + PIC_GAP) / (q + PIC_GAP)) as i64 }

// The width in dp a page's arrows take beside it, apart from the pictures by
// arrow_gap, less what they reach into the card's side and, on a landscape phone
// (`wide`), into the gap before the name.
fn arrows_cost(wide: bool) -> f32 {
    return 2.0 * (gui::tap_size() + arrow_gap(wide)) - ARROW_IN - (if wide { ARROW_IN_WIDE } else { ARROW_IN });
}

// The gap in dp between a page and an arrow beside it: PIC_GAP, as between the pictures,
// on a tablet or desktop; none on a landscape phone, where it would cost the pictures'
// size.
fn arrow_gap(wide: bool) -> f32 { if wide { 0.0 } else { PIC_GAP } }

// A page's grid of pictures `q` dp across in `cap` by `tall` dp: its columns, rows, and how
// many it holds, a phone's (`phone`) no taller than PHONE_ROWS rows. It holds PAGE_MOST at
// most, in two rows where its grid has more (4 x 2 on a tablet), or in a phone's three
// rows with a gap at the end.
fn shape(cap: f32, tall: f32, q: f32, phone: bool) -> i64, i64, i64 {
    var rows = max(floor((tall + PIC_GAP) / (q + PIC_GAP)) as i64, 1);
    if phone { rows = min(rows, PHONE_ROWS); }
    var cols = max(columns(cap, q), 1);
    let per = min(cols * rows, PAGE_MOST);
    rows = min(rows, max(2, (per + cols - 1) / cols));
    cols = min(cols, (per + rows - 1) / rows);
    return cols, rows, per;
}

// The sheet's pictures in a column `full` dp wide at most, with `high` dp for the page
// and the arrows under it: the size from a tap to MOST_PIC dp that takes the fewest
// pages, the larger of equals. The arrows stand under the page where beside it they would
// cost a column (a portrait phone), else beside it (a tablet; a landscape phone, `wide`,
// always). Every animal on one page has no arrows, its rows balanced.
fn pages_in(full: f32, high: f32, phone: bool, wide: bool) -> Pages {
    let n = players::ANIMALS.len;
    let tap = gui::tap_size();
    let cost = arrows_cost(wide);
    let under = high - tap - ROW_GAP;
    let at_tap, unused_rows, unused_per = shape(full, under, tap, phone);
    let below = !wide && at_tap > columns(full - cost, tap);
    let cap = if below { full } else { full - cost };
    let tall = if below { under } else { high };
    var best = Pages { below: below, .. };
    var fewest = n + 1;
    let steps = (MOST_PIC - tap) as i64 + 1;
    for k in steps {
        let q = MOST_PIC - k;
        guard (tall + PIC_GAP) / (q + PIC_GAP) >= 1.0 || k == steps - 1 else { continue; }
        let cols, rows, per = shape(cap, tall, q, phone);
        let count = (n + per - 1) / per;
        guard count < fewest else { continue; }
        fewest = count;
        best = Pages { size: q, cols: cols, rows: rows, per: per, count: count, below: below };
    }
    if best.count == 1 {
        best.rows = (n + best.cols - 1) / best.cols;
        best.cols = (n + best.rows - 1) / best.rows;
        best.per = n;
        best.below = false;
    }
    return best;
}

// How far the pages stand off the one shown, in pixels, while a slide to it runs: eased
// out, from `slide_from` to none over SLIDE seconds.
fn slid(w: PlayerCard&, now: f64) -> f32 {
    guard w.slide_at >= 0.0 && now < w.slide_at + SLIDE else { return 0.0; }
    let t = clamp((now - w.slide_at) / SLIDE, 0.0, 1.0) as f32;
    let k = 1.0 - t;
    return w.slide_from * k * k * k;
}

// Shows page `to`, sliding to it from where the pages stand, `step` pixels a page.
fn turn(w: PlayerCard&, now: f64, to: i64, step: f32) {
    guard to != w.page else { return; }
    w.slide_from = slid(w, now) + (to - w.page) * step;
    w.slide_at = now;
    w.page = to;
}

// Whether the sheet's pages are sliding or being swiped: the app draws while they are.
fn animating(w: PlayerCard&, now: f64) -> bool {
    return w.state == SHEET && (w.swiping || (w.slide_at >= 0.0 && now < w.slide_at + SLIDE));
}

// The keys' Left or Right on a picture, which the sheet took for its own (pages): to the
// next free animal that way in its row, on its page or past the page's edge on the pages
// that way, which slide in; where its row has none there, to the free one on the next
// page nearest its row, on the near side. Past the last page's right edge on a landscape
// phone (`wide`), to the name beside the pictures. Animals other players have take no
// focus, as they take no tap.
fn step_sideways(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, pg: Pages, step: i64, px: f32, wide: bool) {
    let n = players::ANIMALS.len;
    let a = g.focus - PICTURE_IDS;
    guard a >= 0 && a < n else { return; }
    let i = a - w.page * pg.per;
    let row = i / pg.cols;
    let dir = if step == gui::STEP_RIGHT { 1 } else { -1 };
    var page = w.page;
    var col = i % pg.cols + dir;
    while page >= 0 && page < pg.count {
        while col >= 0 && col < pg.cols {
            let b = page * pg.per + row * pg.cols + col;
            if b < n && !players::taken(ps, b, w.target) {
                turn(w, g.now, page, px);
                g.focus = PICTURE_IDS + b;
                return;
            }
            col += dir;
        }
        page += dir;
        col = if dir > 0 { 0 } else { pg.cols - 1 };
    }
    let next = w.page + dir;
    if next >= 0 && next < pg.count {
        var best = -1;
        var least = n * n;
        for b in next * pg.per..min(n, (next + 1) * pg.per) {
            guard !players::taken(ps, b, w.target) else { continue; }
            let j = b - next * pg.per;
            let side = if dir > 0 { j % pg.cols } else { pg.cols - 1 - j % pg.cols };
            let d = abs(j / pg.cols - row) * pg.cols + side;
            if d < least {
                least = d;
                best = b;
            }
        }
        if best >= 0 {
            turn(w, g.now, next, px);
            g.focus = PICTURE_IDS + best;
            return;
        }
    }
    if dir > 0 && wide { g.focus = NAME_ID; }
}

// A swipe across the page `view` (a press there that moves SLOP dp sideways, holding the
// pointer so no picture is tapped): the pages follow it, and let go past a sixth of a
// page, or flicked, it turns to the next page that way, `step` pixels on. Returns how far
// the pages stand off the one shown this frame, in pixels.
fn swipe(w: PlayerCard&, g: gui::Gui&, view: float4, pg: Pages, step: f32) -> f32 {
    let i = g.input;
    let u = g.scale;
    if i.pressed && gui::inside(view, i.at) && pg.count > 1 {
        w.armed = true;
        w.swipe_x = i.at.x;
        w.swipe_at = g.now;
    }
    if w.armed && i.down && !w.swiping && abs(i.at.x - w.swipe_x) > gui::SLOP * u {
        w.swiping = true;
        // From where a slide still running stands.
        w.swipe_x -= slid(w, g.now);
        w.slide_at = -1.0;
        g.active = SWIPE_ID;
        g.press_on_ui = true;
    }
    guard !i.down else { return if w.swiping { i.at.x - w.swipe_x } else { slid(w, g.now) }; }
    w.armed = false;
    if w.swiping {
        w.swiping = false;
        let dx = i.at.x - w.swipe_x;
        let flick = abs(dx) > FLICK * u && g.now - w.swipe_at < FLICK_TIME;
        let to = if abs(dx) > step / 6.0 || flick { clamp(w.page - (if dx > 0.0 { 1 } else { -1 }), 0, pg.count - 1) } else { w.page };
        w.slide_from = dx + (to - w.page) * step;
        w.slide_at = g.now;
        w.page = to;
    }
    return slid(w, g.now);
}

// A page's arrow, its tap r with a thin chevron `size` dp across in it, dim and taking no
// tap at the first page or the last (`on` false). True when it is tapped.
fn arrow(g: gui::Gui&, id: i64, r: float4, icon: i64, size: f32, on: bool) -> bool {
    let u = g.scale;
    guard on else {
        gui::claim_press(g, r);
        gui::glyph_icon(g, gui::center(r, size * u, size * u), icon, gui::PLAIN, 0.0, 0.2, ARROW_STROKE);
        return false;
    }
    let tapped, p = gui::bare(g, id, r);
    let s = size * u * (1.0 - 0.04 * p);
    gui::glyph_icon(g, gui::center(r, s, s), icon, gui::PLAIN, p, 0.75, ARROW_STROKE);
    return tapped;
}

// The pages' dots in r, `count` of them DOT dp across, centred, the page shown lit.
fn page_dots(g: gui::Gui&, r: float4, count: i64, on: i64) {
    let d = DOT * g.scale;
    for k in count {
        let c = gui::cell(r, count, 1, d, d, DOT_GAP * g.scale, k);
        if k == on { gui::glow_fill(g, c, 1.0, 0.5 * d); } else { gui::rounded_rect(g, c, float4 { 1.0, 1.0, 1.0, 0.3 }, 0.5 * d); }
    }
}

// Animal a's picture in `cell`, `size` dp across, dimmed where another player has it, lit
// where chosen; `live` one takes taps and the keys' focus, one on a page sliding away
// neither. True when it is tapped.
fn picture(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, a: i64, cell: float4, size: f32, live: bool) -> bool {
    let free = !players::taken(ps, a, w.target);
    let saved = g.input;
    let off = g.input_off;
    if !live {
        g.input = gui::Input { at: float2 { -1.0e9, -1.0e9 }, .. };
        g.input_off = true;
    }
    let tapped, unused = gui::pick(g, PICTURE_IDS + a, cell, 0.0, "", "", a == w.picture, free);
    g.input = saved;
    g.input_off = off;
    let s = (size - 22.0) * g.scale;
    gui::player_badge(g, gui::center(cell, s, s), a, if free { 1.0 } else { 0.3 }, false);
    return tapped && live;
}

// How wide a hold's tile wants to be: its icon, its word, and "hold" under it.
fn hold_width(g: gui::Gui&, key: i64) -> f32 {
    let u = g.scale;
    let words = max(gui::text_width(g, gui::BODY, strings::get(key)),
                    gui::text_width(g, gui::SMALL, strings::get(strings::PLAYERS_HOLD)));
    return (16.0 + 30.0 + 12.0 + 16.0) * u + words;
}

// The width of the holds side by side, in pixels: start again, and remove with `holds` 2.
// Where they don't fit, they stand one over the other.
fn holds_width(g: gui::Gui&, holds: i64) -> f32 {
    var both = hold_width(g, strings::PLAYERS_START_AGAIN) + gui::PAD * g.scale;
    if holds == 2 { both += hold_width(g, strings::PLAYERS_REMOVE); }
    return both;
}

// The sheet's pictures' pages in the safe area `area`, with `holds` holds (0 to 2): in
// what the head, the name, and the holds leave, beside the name on a landscape phone,
// over it elsewhere.
fn sheet_pages(g: gui::Gui&, area: float4, holds: i64) -> Pages {
    let u = g.scale;
    let tap = gui::tap_size();
    let wide = area.z > area.w && area.w < gui::PHONE * u;
    let room = area.z / u - 2.0 * (EDGE + PAD);
    let both = holds_width(g, holds) / u;
    let full = if wide { room - 24.0 - max(300.0, both) } else { min(room, 1000.0) };
    let holds_h = if holds == 0 { 0.0 } else if holds == 2 && both > room { ROW_GAP + 2.0 * tap + ROW_GAP } else { ROW_GAP + tap };
    let name_h = TITLE_H + ROW_GAP + tap + holds_h;
    let high = area.w / u - 2.0 * EDGE - (20.0 + tap + GAP + 24.0) - TITLE_H - ROW_GAP - (if wide { 0.0 } else { GAP + name_h });
    return pages_in(full, high, gui::phone(area, u), wide);
}

// The sheet: back, the face and name or the title, done; the pictures, the name, and
// for a player already there the holds.
fn sheet(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, area: float4) -> i64, i64 {
    let u = g.scale;
    let tap = gui::tap_size();
    var ask = NOTHING;
    // The characters typed this frame go into the name before the head shows it; Return
    // is done.
    let changed, entered = typed(w, g);
    if changed { ask = CHANGED; }
    let edit = w.target >= 0 && !w.first;
    let holds = if !edit { 0 } else if ps.list.len > 1 { 2 } else { 1 };
    let wide = area.z > area.w && area.w < gui::PHONE * u;
    // An on-screen keyboard is up while the name is typed on a touch screen; a desktop's
    // sheet stays as it is, where it is.
    let keys = w.typing && gui::desktop_scale <= 0.0;
    // While the name is typed on a phone its field comes up clear of the keyboard: in
    // portrait the pictures step aside, in landscape the card is the head alone, the
    // field in the title's place.
    let bare = keys && !wide && gui::phone(area, u);
    let line = keys && wide;
    let room = area.z / u - 2.0 * (EDGE + PAD);
    let both = holds_width(g, holds);
    let pg = sheet_pages(g, area, holds);
    if w.page < 0 || w.page >= pg.count { w.page = w.picture / pg.per; }
    let grid_w = pg.cols * pg.size + (pg.cols - 1) * PIC_GAP;
    let grid_h = pg.rows * pg.size + (pg.rows - 1) * PIC_GAP;
    let beside = pg.count > 1 && !pg.below;
    let col_w = grid_w + (if beside { arrows_cost(wide) } else { 0.0 });
    let view_h = grid_h + (if pg.below { ROW_GAP + tap } else { 0.0 });
    // The head: back, the face (editing) and the name or the title, done.
    // The name while it is typed, so it shows where the keyboard covers the field.
    let title = if edit || (keys && w.name.len > 0) { w.name[..] } else { strings::get(strings::PLAYERS_NEW) };
    let head = (2.0 * tap + 32.0 + (if edit { 72.0 } else { 0.0 })) * u + gui::text_width(g, gui::LABEL, title);
    var content: f32 = 0.0;
    var right:   f32 = 0.0;   // wide: the right column's width
    if wide {
        right = clamp(both, 300.0 * u, room * u - (col_w + 24.0) * u);
        content = max((col_w + 24.0) * u + right, head);
    } else {
        content = clamp(max(head, both), col_w * u, room * u);
    }
    let stacked = holds > 0 && both > (if wide { right } else { content }) + 0.5;
    let holds_h = if holds == 0 { 0.0 } else if stacked && holds == 2 { 2.0 * tap + ROW_GAP } else { tap };
    let name_h = TITLE_H + ROW_GAP + tap + (if holds > 0 { ROW_GAP + holds_h } else { 0.0 });
    let pics_h = TITLE_H + ROW_GAP + view_h;
    let body = if wide { max(pics_h, name_h) } else if bare { name_h } else { pics_h + GAP + name_h };
    let height = (if line { 20.0 + tap + 24.0 } else { 20.0 + tap + GAP + body + 24.0 }) * u;
    var r = gui::center(area, content + 2.0 * PAD * u, height);
    // Clear of the keyboard while the name is typed.
    if keys { r.y = min(r.y, area.y + EDGE * u); }
    card(g, r);
    var c = float4 { r.x + PAD * u, r.y + 20.0 * u, r.z - 2.0 * PAD * u, r.w - 44.0 * u };

    var row = gui::cut_top(c, tap * u);
    gui::cut_top(c, GAP * u);
    // Back on the first run's sheet goes on to the question, as done does.
    let back = glass_tile(g, SHEET_BACK_ID, gui::cut_left(row, tap * u), gui::BACK, gui::PLAIN);
    if back && !w.first {
        w.state = PICKING;
        w.typing = false;
        ask = CHANGED;
    }
    let done = glass_tile(g, DONE_ID, gui::cut_right(row, tap * u), gui::CHECK, gui::PRIMARY) || entered || (back && w.first);
    gui::cut_left(row, gui::PAD_WIDE * u);
    gui::cut_right(row, gui::PAD_WIDE * u);
    if line {
        if field(w, g, row) { ask = CHANGED; }
        return finish(w, edit, done, ask);
    }
    if edit {
        gui::player_badge(g, gui::center(gui::cut_left(row, 56.0 * u), 56.0 * u, 56.0 * u), w.picture, 1.0, false);
        gui::cut_left(row, gui::PAD_WIDE * u);
    }
    let tf = gui::face_that_fits(g, gui::LABEL, title, row.z);
    if gui::text_width(g, tf, title) <= row.z { gui::text(g, tf, row, title, 1.0, 0.0, gui::LEFT); }

    // The pictures, and the name with the holds: one over the other, or side by side.
    var left = c;
    var rest = c;
    if wide {
        left = gui::cut_left(rest, col_w * u);
        gui::cut_left(rest, 24.0 * u);
    } else if !bare {
        left = gui::cut_top(rest, pics_h * u);
        gui::cut_top(rest, GAP * u);
    }
    if !bare {
        // The page dots beside the heading where the arrows stand beside the page.
        if beside {
            let dw = (pg.count * DOT + (pg.count - 1) * DOT_GAP) * u;
            page_dots(g, float4 { left.x + left.z - 12.0 * u - dw, left.y, dw, TITLE_H * u }, pg.count, w.page);
        }
        heading(g, left, strings::PLAYERS_PICTURE);
        if pictures_paged(w, ps, g, left, pg, grid_w, grid_h, col_w, wide) { ask = CHANGED; }
    }

    heading(g, rest, strings::PLAYERS_NAME);
    if field(w, g, gui::cut_top(rest, tap * u)) { ask = CHANGED; }
    if holds > 0 {
        gui::cut_top(rest, ROW_GAP * u);
        var hr = gui::cut_top(rest, holds_h * u);
        let first = if stacked || holds == 1 { gui::cut_top(hr, gui::tap_size() * u) } else { gui::cut_left(hr, 0.5 * (hr.z - gui::PAD * u)) };
        if stacked { gui::cut_top(hr, ROW_GAP * u); } else { gui::cut_left(hr, gui::PAD * u); }
        if hold(g, AGAIN_ID, first, gui::RESTART, strings::PLAYERS_START_AGAIN, false) { ask = AGAIN; }
        if holds == 2 && hold(g, REMOVE_ID, hr, gui::TRASH, strings::PLAYERS_REMOVE, true) {
            w.state = PICKING;
            w.typing = false;
            return REMOVE, w.target;
        }
    }
    return finish(w, edit, done, ask);
}

// The pictures in `left`, under their heading: the page shown, and while a slide or a
// swipe moves it the pages beside it, drawn only inside the page's view; with more than
// one page the arrows, beside the page or under it either side of the dots. `col_w` is
// the pictures' column with the arrows beside, in dp. True when a picture was chosen or
// the page turned.
fn pictures_paged(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, left: float4, pg: Pages, grid_w: f32, grid_h: f32,
                  col_w: f32, wide: bool) -> bool {
    let u = g.scale;
    let tap = gui::tap_size();
    let n = players::ANIMALS.len;
    let step = (grid_w + PAGE_GAP) * u;
    var changed = false;
    // Left and Right on a picture, which the last frame took for the pages.
    let key = g.pointer.step;
    if w.sideways && (key == gui::STEP_LEFT || key == gui::STEP_RIGHT) {
        let was = w.page;
        step_sideways(w, ps, g, pg, key, step, wide);
        changed = w.page != was;
    }
    w.sideways = false;
    let x = if pg.count == 1 { left.x } else if pg.below { left.x + 0.5 * (left.z - grid_w * u) }
            else { left.x + 0.5 * (left.z - col_w * u) + (tap + arrow_gap(wide) - ARROW_IN) * u };
    let view = float4 { x, left.y, grid_w * u, grid_h * u };
    // Under half a pixel off is at rest: the pages beside it show only while clipped.
    var shift = swipe(w, g, view, pg, step);
    if abs(shift) < 0.5 { shift = 0.0; }
    // A slide just ended: this frame, at rest, must draw, though nothing else changed.
    if w.slide_at >= 0.0 && g.now >= w.slide_at + SLIDE {
        w.slide_at = -1.0;
        changed = true;
    }
    let first = g.quads.len;
    for k in pg.count {
        let dx = (k - w.page) * step + shift;
        guard k == w.page || abs(dx) < step else { continue; }
        for a in k * pg.per..min(n, (k + 1) * pg.per) {
            let i = a - k * pg.per;
            let cell = float4 { view.x + dx + (i % pg.cols) * (pg.size + PIC_GAP) * u, view.y + (i / pg.cols) * (pg.size + PIC_GAP) * u,
                                pg.size * u, pg.size * u };
            if picture(w, ps, g, a, cell, pg.size, k == w.page) && a != w.picture {
                w.picture = a;
                changed = true;
            }
        }
    }
    // Moving, the pages show only inside the view (and the focus ring round it).
    if abs(shift) >= 0.5 { gui::clip_page(g, first, gui::inset(view, -(gui::RING_GAP + gui::RING_W) * u)); }
    guard pg.count > 1 else { return changed; }
    let gap = arrow_gap(wide);
    var back = float4 { view.x - (tap + gap) * u, view.y, tap * u, view.w };
    var on = float4 { view.x + view.z + gap * u, view.y, tap * u, view.w };
    var size: f32 = ARROW_ICON;
    if pg.below {
        var bar = float4 { view.x, view.y + (grid_h + ROW_GAP) * u, view.z, tap * u };
        back = gui::cut_left(bar, tap * u);
        on = gui::cut_right(bar, tap * u);
        page_dots(g, bar, pg.count, w.page);
        size = BAR_ICON;
    }
    if arrow(g, PAGE_BACK_ID, back, gui::PREV, size, w.page > 0) {
        turn(w, g.now, w.page - 1, step);
        // The keys' focus on an arrow gone dim moves to the other.
        if w.page == 0 && g.focus == PAGE_BACK_ID { g.focus = PAGE_ON_ID; }
        changed = true;
    }
    if arrow(g, PAGE_ON_ID, on, gui::FWD, size, w.page + 1 < pg.count) {
        turn(w, g.now, w.page + 1, step);
        if w.page + 1 == pg.count && g.focus == PAGE_ON_ID { g.focus = PAGE_BACK_ID; }
        changed = true;
    }
    // A picture with the keys' focus: Left and Right are the sheet's, to step past the
    // page's edge (step_sideways).
    let f = g.focus - PICTURE_IDS;
    if !g.input_off && f >= w.page * pg.per && f < min(n, (w.page + 1) * pg.per) {
        gui::claim_sideways(g);
        w.sideways = true;
    }
    return changed;
}

// The sheet's answer: done creates or saves, else ask.
fn finish(w: PlayerCard&, edit: bool, done: bool, ask: i64) -> i64, i64 {
    if done {
        players::trimmed(w.name);
        w.typing = false;
        w.state = if edit { PICKING } else { ASKING };
        guard w.target >= 0 else { return CREATE, -1; }
        return SAVE, w.target;
    }
    return ask, w.target;
}

// A dim name over a part of the sheet, cut from the top of c.
fn heading(g: gui::Gui&, c: float4&, key: i64) {
    let u = g.scale;
    var r = gui::cut_top(c, TITLE_H * u);
    gui::cut_top(c, ROW_GAP * u);
    gui::cut_left(r, 4.0 * u);
    gui::text(g, gui::SMALL, r, strings::get(key), 0.66, 0.03 * gui::FACE_DP[gui::SMALL] as f32 * u, gui::LEFT);
}

// While the keyboard is up the characters typed go into the name, Return closing it and
// standing for done. Whether any came, and whether Return did.
fn typed(w: PlayerCard&, g: gui::Gui&) -> bool, bool {
    var changed = false;
    var entered = false;
    for c in g.input.typed {
        guard w.typing else { break; }
        if c == gui::ERASE { players::erase_char(w.name); }
        else if c == gui::ENTER { w.typing = false; entered = true; }
        else { players::add_char(w.name, c); }
        changed = true;
    }
    return changed, entered;
}

// The name's field in r: a pencil, then the name, or "Name" faint while there is none and
// it isn't typed; a caret after it while it is. A tap brings up the keyboard (`typed`,
// above, takes what it types). True when the tap came.
fn field(w: PlayerCard&, g: gui::Gui&, r: float4) -> bool {
    let u = g.scale;
    var changed = false;
    gui::rounded_rect(g, r, float4 { 0.0, 0.0, 0.0, 0.18 }, 20.0 * u);
    if gui::tile(g, NAME_ID, r, gui::NO_ICON, if w.typing { gui::CHOSEN } else { gui::QUIET }, 20.0) {
        w.typing = true;
        w.keyboard++;
        changed = true;
    }
    var c = r;
    gui::cut_left(c, 20.0 * u);
    gui::cut_right(c, 20.0 * u);
    gui::glyph_icon(g, gui::center(gui::cut_left(c, 28.0 * u), 28.0 * u, 28.0 * u), gui::PENCIL, gui::PLAIN, 0.0, 0.6);
    gui::cut_left(c, 14.0 * u);
    if w.name.len == 0 && !w.typing {
        gui::text(g, gui::LABEL, c, strings::get(strings::PLAYERS_NAME), 0.45, 0.0, gui::LEFT);
    } else {
        gui::text(g, gui::LABEL, c, w.name[..], 1.0, 0.0, gui::LEFT);
    }
    if w.typing {
        let f .= g.faces[gui::LABEL];
        let x = c.x + gui::text_width(g, gui::LABEL, w.name[..]) + 2.0 * u;
        let h = f.ascent - f.descent;
        gui::rounded_rect(g, float4 { floor(x + 0.5), c.y + 0.5 * (c.w - h), 2.0 * u, h }, float4 { 1.0, 1.0, 1.0, 0.85 }, 1.0 * u);
    }
    return changed;
}

// A hold's tile in r: its icon, its word, and "hold" under it; removing's in the
// forced-capture red toward the text color. True on the frame its ring is full.
fn hold(g: gui::Gui&, id: i64, r: float4, icon: i64, key: i64, red: bool) -> bool {
    let u = g.scale;
    let fired, k = gui::hold_tile(g, id, r, 20.0, HOLD, red);
    let word = strings::get(key);
    let note = strings::get(strings::PLAYERS_HOLD);
    let body = g.faces[gui::BODY].ascent - g.faces[gui::BODY].descent;
    let small = g.faces[gui::SMALL].ascent - g.faces[gui::SMALL].descent;
    let words = max(gui::text_width(g, gui::BODY, word), gui::text_width(g, gui::SMALL, note));
    var c = gui::center(r, min((30.0 + 12.0) * u + words, r.z - gui::PAD_WIDE * u), r.w);
    gui::glyph_icon(g, gui::center(gui::cut_left(c, 30.0 * u), 30.0 * u, 30.0 * u), icon,
                    if red { gui::CLOCK_LOW } else { gui::PLAIN }, 0.0, 0.85);
    gui::cut_left(c, gui::PAD * u);
    var t = gui::center(c, c.z, body + small);
    let color = if red { float4 { 1.0, 0.644, 0.610, 1.0 } } else { float4 { 1.0, 1.0, 1.0, 1.0 } };
    if red { gui::colored(g, gui::BODY, gui::cut_top(t, body), word, color, gui::LEFT); }
    else { gui::text(g, gui::BODY, gui::cut_top(t, body), word, 1.0, 0.0, gui::LEFT); }
    gui::text(g, gui::SMALL, t, note, 0.66, 0.0, gui::LEFT);
    return fired;
}

// The question for the player playing, a player just added or a fresh install's first:
// their face, "do you know how to play?", and the two answers, side by side where they
// fit, else one over the other. Returns LEARN, KNOWN, or NOTHING.
let ANSWER_W = 240.0;
let ANSWER_H = 150.0;
let ANSWER_GAP = 16.0;
fn asking(w: PlayerCard&, ps: players::Players&, g: gui::Gui&, area: float4) -> i64 {
    let u = g.scale;
    let title = strings::get(strings::HOW_ASK);
    let room = area.z - 2.0 * EDGE * u;
    let pair = (2.0 * ANSWER_W + ANSWER_GAP) * u;
    let beside = pair + 2.0 * PAD * u <= room;
    let tile_w = if beside { ANSWER_W * u } else { min(room - 2.0 * PAD * u, 2.0 * ANSWER_W * u) };
    let tile_h = (if beside { ANSWER_H } else { 1.5 * gui::tap_size() }) * u;
    let tiles_w = if beside { pair } else { tile_w };
    let tiles_h = if beside { tile_h } else { 2.0 * tile_h + ANSWER_GAP * u };
    let line = g.faces[gui::LABEL].ascent - g.faces[gui::LABEL].descent;
    let fs = 104.0 * u;
    let width = min(max(tiles_w, gui::text_width(g, gui::LABEL, title)) + 2.0 * PAD * u, room);
    let height = (28.0 + 18.0 + 24.0 + 28.0) * u + fs + line + tiles_h;
    let r = gui::center(area, width, height);
    card(g, r);
    var c = gui::inset(r, PAD * u);
    gui::cut_top(c, 4.0 * u);
    let p .= ps.list[ps.playing];
    gui::player_badge(g, gui::center(gui::cut_top(c, fs), fs, fs), p.picture, 1.0, true);
    gui::cut_top(c, 18.0 * u);
    gui::text(g, gui::face_that_fits(g, gui::LABEL, title, c.z), gui::cut_top(c, line), title, 1.0, 0.0, gui::CENTER);
    gui::cut_top(c, 24.0 * u);
    var tiles = gui::center(gui::cut_top(c, tiles_h), tiles_w, tiles_h);
    let a = if beside { gui::cut_left(tiles, tile_w) } else { gui::cut_top(tiles, tile_h) };
    let b = if beside { gui::cut_right(tiles, tile_w) } else { gui::cut_bottom(tiles, tile_h) };
    let arrange = if beside { gui::STACKED } else { gui::MIDDLE };
    let size: f32 = if beside { 52.0 } else { 36.0 };
    if gui::labelled(g, SHOW_ID, a, gui::HOW, size, strings::get(strings::HOW_SHOW), gui::LABEL, arrange,
                     gui::CHOSEN) {
        w.state = CLOSED;
        return LEARN;
    }
    if gui::labelled(g, KNOWN_ID, b, gui::CHECK, size, strings::get(strings::HOW_KNOWN), gui::LABEL, arrange) {
        w.state = CLOSED;
        return KNOWN;
    }
    return NOTHING;
}
