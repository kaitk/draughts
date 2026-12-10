// First steps (prototypes/learn-level.html; rendering.md, "First steps"): three slow sets
// for the youngest beginners, each six levels on the 8 × 8 board under the player's
// draughts' rules (International's are Brazilian's there). Walk: a man collects the stars
// round rocks; King walk: a king does, stopping on each; Take them all: a man or a king
// takes every piece of the other side. One side moves: the other's pieces stand still,
// and once a move lands the same side moves again. A move from which the goal can't be met
// any more slides back, as a puzzle's wrong move does, and costs nothing; the moves are lit
// on a set's first two levels. A level is done when its goal is met, however many moves it
// took: no score.
//
// The screen copies How to play's (tutorial.goose): the board in the puzzle's layout, the
// left panel back, settings and start over; the right one the set's icon and name, its
// levels as dots, the goal, its line, what is left of it, and next, dim until the goal is
// met. The last level's next is done, back to Learn; King walk's and Take them all's then
// offer the mini-game that teaches the same, King's chase and Give-away.
namespace first_steps;
import std;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import game from "../game";
import strings from "../../strings";

let WALK = 0;
let KING_WALK = 1;
let TAKE_ALL = 2;
let SETS = 3;
let LEVELS = 6;             // a set's
let LIT = 2;                // the first levels, whose moves are lit

// A set's id in the player's file (`first_steps.walk = 3`), its icon, the mini-game its
// last level offers (or -1), and its words (strings::STEPS_WALK + 5 * the set: its name,
// its idea on Learn, the goal, the line under it, and what a level done says).
let IDS = ["walk", "king", "take"];
let ICONS = [gui::WALK, gui::KING, gui::GIVE];
let OFFERS = [-1, game::MINI_CHASE, game::MINI_GIVEAWAY];
fn name_key(set: i64) -> i64 { strings::STEPS_WALK + 5 * set }
fn idea_key(set: i64) -> i64 { strings::STEPS_WALK_IDEA + 5 * set }
fn goal_key(set: i64) -> i64 { strings::STEPS_WALK_GOAL + 5 * set }
fn line_key(set: i64) -> i64 { strings::STEPS_WALK_LINE + 5 * set }
fn well_key(set: i64) -> i64 { strings::STEPS_WALK_WELL + 5 * set }

// A level: its position, white to move (a FEN of the 8 × 8 board), its stars and its
// rocks as squares; a level with no stars is met when every dark piece is taken. Each is
// our own, checked to be solvable in both rules (test/shell/first_steps).
struct Level {
    fen:   const u8[:],
    stars: const u8[:],
    rocks: const u8[:],
}
let LEVEL: Level[18] = [
    // Walk: a straight line, a zigzag, round a rock, round three, then dark men that would
    // carry the man off its way if it came next to them.
    Level { fen: "W:Wc1:B", stars: "d2,e3,f4", rocks: "" },
    Level { fen: "W:We1:B", stars: "d2,c3,d4", rocks: "" },
    Level { fen: "W:Wc1:B", stars: "d2,d4", rocks: "c3" },
    Level { fen: "W:Wc1:B", stars: "e3,f6,d8", rocks: "d4,e5,b2" },
    Level { fen: "W:Wc1:Be5,f6", stars: "d4,b6", rocks: "" },
    Level { fen: "W:Wa1:Bb6", stars: "c3,e5,d8", rocks: "f6" },
    // King walk: two stars on a line, two lines, round rocks, then more of them.
    Level { fen: "W:WKa1:B", stars: "d4,h8", rocks: "" },
    Level { fen: "W:WKc1:B", stars: "a3,f4", rocks: "" },
    Level { fen: "W:WKa1:B", stars: "e5,b8,g3", rocks: "f6,c5" },
    Level { fen: "W:WKe1:B", stars: "b4,h4,e7", rocks: "c3" },
    Level { fen: "W:WKb2:B", stars: "a7,c7,g1", rocks: "d4,f6" },
    Level { fen: "W:WKh2:B", stars: "g1,a7,d8,b4", rocks: "f4,d4,e7" },
    // Take them all: one, two in a move, the last jump backward, backward over the far row,
    // round a square, and a king from afar.
    Level { fen: "W:Wc3:Bd4", stars: "", rocks: "" },
    Level { fen: "W:Wa1:Bb2,d4", stars: "", rocks: "" },
    Level { fen: "W:Wa1:Bb2,d4,f4", stars: "", rocks: "" },
    Level { fen: "W:Wb2:Bc3,e5,e7,c7", stars: "", rocks: "" },
    Level { fen: "W:Wd2:Bc3,c5,e3,e5", stars: "", rocks: "" },
    Level { fen: "W:WKa1:Bc3,f4,d6", stars: "", rocks: "" },
];

// The draughts whose rules First steps plays under on 8 × 8 for the player's: Russian's,
// else Brazilian's (International's on 8 × 8).
fn draughts_of(variant: i64) -> u8 { if variant == rules::RUSSIAN { rules::RUSSIAN } else { rules::BRAZILIAN } }

// The squares of a list ("d2,e3") as bits.
fn squares(v: rules::Variant&, list: const u8[:]) -> u64 {
    var out: u64 = 0;
    for one in split(list, ',') {
        let sq, ok = rules::parse_square(v, trim(one));
        if ok { out |= rules::bit(sq); }
    }
    return out;
}

// Level `level` of set `set` under draughts `variant`'s rules: its position, stars, and rocks.
fn level_of(set: i64, level: i64, variant: u8) -> rules::Position, u64, u64 {
    let lv = LEVEL[clamp(set, 0, SETS - 1) * LEVELS + clamp(level, 0, LEVELS - 1)];
    let p, ok = rules::parse_fen(lv.fen, variant);
    assert(ok);
    let v .= rules::VARIANTS[variant];
    return p, squares(v, lv.stars), squares(v, lv.rocks);
}

// Whether the goal is met: every star collected, or with none, every dark piece taken.
fn met(p: rules::Position&, stars: u64, starred: bool) -> bool {
    return if starred { stars == 0 } else { p.pieces[rules::BLACK] == 0 };
}

// White's moves from p, white to move whoever the position says: the rules' own, less the
// quiet moves through a rock (board::drop_rocks).
fn moves_of(p: rules::Position, rocks: u64, out: rules::Moves&) {
    var q = p;
    q.side = rules::WHITE;
    rules::generate(q, out);
    board::drop_rocks(rules::VARIANTS[q.variant], out, rocks);
}

// Whether the goal can still be met from p with `stars` left to collect (`starred`, the
// level has stars): a search of white's moves alone, each position and stars left seen
// once. A man crowned goes no further unless that meets the goal: a man's level is met as
// a man, not by a king come back for what it left behind. One piece and a few stars or
// men make a few hundred positions at most; past MAX_SEEN it answers yes rather than send
// a good move back.
let MAX_SEEN = 2048;
struct Seen {
    p:     rules::Position,
    stars: u64,
}
fn finishable(p: rules::Position, stars: u64, starred: bool, rocks: u64) -> bool {
    guard !met(p, stars, starred) else { return true; }
    var seen: Seen[..MAX_SEEN] = [];
    var at = 0;                 // the next seen to go on from: the rest wait
    var q = p;
    q.side = rules::WHITE;
    seen.push(Seen { p: q, stars: stars });
    var moves: rules::Moves = [];
    while at < seen.len {
        let s = seen[at];
        at++;
        moves_of(s.p, rocks, moves);
        for m in moves {
            var next = rules::play(s.p, m);
            next.side = rules::WHITE;
            let left = s.stars & ~next.pieces[rules::WHITE];
            guard !met(next, left, starred) else { return true; }
            guard !m.crowned else { continue; }
            var known = false;
            for o in seen {
                if o.stars == left && o.p.pieces[0] == next.pieces[0] && o.p.pieces[1] == next.pieces[1] && o.p.kings == next.kings {
                    known = true;
                }
            }
            guard !known else { continue; }
            guard seen.len < MAX_SEEN else { return true; }
            seen.push(Seen { p: next, stars: left });
        }
    }
    return false;
}

// Where the level is.
let PLAYING = 0;            // the child to move
let LANDING = 1;            // a move made, still showing
let DEAD_END = 2;           // a move from which the goal can't be met, about to slide back
let DONE = 3;               // the goal met: next is lit

let BACK_PAUSE = 0.45;      // seconds a dead end shows before it slides back

// What the screen asks the shell for.
let STAY = gui::ASK_NOTHING;
let BACK = gui::ASK_BACK;   // to Learn
let SETTINGS = gui::ASK_SETTINGS;
let FINISHED = gui::ASK_OWN; // the last level's done: to Learn
let OFFER = gui::ASK_OWN + 1; // the last level's mini-game
// What its panel asks for, besides BACK, SETTINGS, and gui::ASK_RESTART.
let NEXT = gui::ASK_OWN + 2;
let CAMERA = gui::ASK_OWN + 3;

// The ids: next is the panel's (panel::EYE_ID, as How to play's); the offer its own.
// test/gui/ids keeps IDS_END inside the range.
let OFFER_ID = gui::FIRST_STEPS_IDS;
let IDS_END = OFFER_ID + 1;

// What a frame tells the shell: where to go, and the levels of the set done when one was
// done this frame (else -1), for the player's file.
struct Event {
    go:   i64 = STAY,
    done: i64 = -1,
}

struct Run {
    b:       board::Board,
    set:     i64         = WALK,
    level:   i64         = 0,
    variant: u8          = rules::BRAZILIAN, // whose rules, draughts_of the player's
    stars:   u64         = 0,                // the level's, collected or not
    men:     u64         = 0,                // the dark pieces it starts with
    state:   i64         = PLAYING,
    tried:   rules::Move = rules::Move { from: 0, to: 0, crowned: false, captured: 0 }, // the move LANDING or DEAD_END
    at:      f64         = 0.0,              // when a dead end slides back
    glowed:  bool        = false,            // the piece to move has glowed for this turn
    grab:    float2      = float2 { 0.0, 0.0 }, // on the 3D board, a held piece against the finger (board::touch)
    cam:     rig::Rig    = rig::Rig {},         // and the camera its buttons move
    // Done with the keys leading: next takes their focus as it is declared (panel_frame),
    // as a puzzle's does.
    to_next: bool = false,
}

fn new() -> Run {
    var r = Run { b: board::new(rules::BRAZILIAN), .. };
    r.b.by_hand = true;
    return r;
}

// Opens level `level` of set `set` under the rules of the player's draughts `variant`,
// the camera at rest.
fn open(r: Run&, set: i64, level: i64, variant: i64) {
    r.set = clamp(set, 0, SETS - 1);
    r.level = clamp(level, 0, LEVELS - 1);
    r.variant = draughts_of(variant);
    rig::reset(r.cam);
    restart(r);
}

// Plays the level again from its start.
fn restart(r: Run&) {
    let p, stars, rocks = level_of(r.set, r.level, r.variant);
    let b .= r.b;
    b.variant = r.variant;
    b.rocks = rocks;
    b.stars = stars;
    b.hints = if r.level < LIT { board::MOVES } else { board::MISTAKES };
    r.stars = stars;
    r.men = p.pieces[rules::BLACK];
    board::set(b, p);
    r.state = PLAYING;
    r.glowed = false;
    r.to_next = false;
}

// Whether this is the set's last level.
fn last(r: Run&) -> bool { r.level == LEVELS - 1 }

// Whether the level has stars to collect, rather than pieces to take.
fn starred(r: Run&) -> bool { r.stars != 0 }

// The stars not yet collected: those the piece hasn't stood on in the moves played, the
// one a move is going to still there until it lands.
fn stars_left(r: Run&) -> u64 {
    let b .= r.b;
    var stood: u64 = 0;
    for st in b.rec.history { stood |= st.pos.pieces[rules::WHITE]; }
    if !b.moving || b.back { stood |= b.pos.pieces[rules::WHITE]; }
    return r.stars & ~stood;
}

// Whether the child can move.
fn ready(r: Run&) -> bool { r.state == PLAYING && !r.b.moving }

// A tap at p by the app's development flags, as a press and release.
fn tap(r: Run&, l: board::Layout, p: float2, now: f64) {
    let history = r.b.rec.history.len;
    board::press(r.b, l, p, now);
    board::release(r.b, l, p, now);
    if r.b.rec.history.len > history { moved(r); }
}

// A move made: it shows, and is weighed once it lands.
fn moved(r: Run&) {
    r.tried = rules::move_of(r.b.last);
    r.state = LANDING;
    r.glowed = false;
}

// Once a move has landed: its stars collected, and the goal met, or white to move again,
// or a dead end left as it stands (black to move, as the move left it) to slide back. A
// man crowned short of the goal is a dead end, as in finishable: the level is met as a
// man. Returns whether the goal was met.
fn landed(r: Run&, now: f64) -> bool {
    let b .= r.b;
    var p = b.pos;
    p.side = rules::WHITE;
    b.stars = stars_left(r);
    let goal = met(p, b.stars, starred(r));
    if !goal && (r.tried.crowned || !finishable(p, b.stars, starred(r), b.rocks)) {
        r.state = DEAD_END;
        r.at = now;
        return false;
    }
    board::show(b, p);
    r.state = if goal { DONE } else { PLAYING };
    if goal { sound_event::add(b.sound_events, sound_event::SOLVED); }
    return goal;
}

// How many dp taller the play is in portrait, as How to play's.
fn taller() -> f32 { tutorial::taller() }

// One frame, after gui::begin: the level on the board in l and the panels. Returns what
// the shell should do and know, and whether anything on screen changed.
fn frame(r: Run&, g: gui::Gui&, l: panel::Layout, now: f64, ui_pieces: board::Overlay&) -> Event, bool {
    let b .= r.b;
    let input = g.input;
    var changed = board::update(b, now) || input.pressed || input.released;
    ui_pieces.clear();
    var ev = Event {};
    if r.state == LANDING && !b.moving {
        if landed(r, now) {
            ev.done = r.level + 1;
            if g.focus != 0 { r.to_next = true; }
        }
        changed = true;
    }
    if r.state == DEAD_END && !b.moving && now >= r.at + BACK_PAUSE {
        board::slide_back(b, r.tried, now);
        b.stars = stars_left(r);
        r.state = PLAYING;
        changed = true;
    }
    // The piece to move glows; where it must take, the pieces that must pulse.
    if ready(r) && !r.glowed && b.moves.len > 0 {
        if board::must_capture(b) { b.pulse_end = now + board::PULSE; }
        else { board::glow_on(b, b.moves[0].from, now); }
        r.glowed = true;
        changed = true;
    }
    let ask = panel_frame(r, g, l, now, ui_pieces);
    if ask != STAY { changed = true; }
    if ask == BACK || ask == SETTINGS || ask == OFFER { ev.go = ask; }
    if ask == gui::ASK_RESTART {
        restart(r);
        rig::ease_to_rest(r.cam, now);
    }
    if ask == NEXT && r.state == DONE {
        if last(r) { ev.go = FINISHED; }
        else {
            r.level++;
            restart(r);
        }
    }
    let held, turned = board::showcase(r.cam, g, input, l.is_3d, l.pitch, now);
    if turned { changed = true; }
    let mine = !held && !g.press_on_ui && ready(r);
    let history = b.rec.history.len;
    if mine && board::touch(b, l.board, l.is_3d, l.view, input, r.grab, now) { changed = true; }
    if panel::board_keys(g, l, b, mine, now) { changed = true; }
    if mine && b.rec.history.len > history {
        moved(r);
        changed = true;
    }
    return ev, changed;
}

// Whether anything is still moving at `now`; the app draws while it is.
fn animating(r: Run&, g: gui::Gui&, now: f64) -> bool {
    return board::animating(r.b, now) || gui::animating(g) || r.state == LANDING || r.state == DEAD_END
           || rig::moving(r.cam, now);
}

// The levels as dots, `d` dp across and `gap` apart from r's left: those done lit at 60%,
// this one lit.
fn dots(r: Run&, g: gui::Gui&, c: float4, d: f32, gap: f32) {
    let u = g.scale;
    for i in LEVELS {
        let o = float4 { c.x + i * (d + gap) * u, c.y + 0.5 * (c.w - d * u), d * u, d * u };
        if i < r.level { gui::glow_fill(g, o, 0.6, 0.5 * d * u); }
        else if i == r.level { gui::glow_fill(g, o, 1.0, 0.5 * d * u); }
        else { gui::rounded_rect(g, o, float4 { 1.0, 1.0, 1.0, 0.22 }, 0.5 * d * u); }
    }
}

// What is left of the goal in c, from its left: the level's stars, outlined once
// collected; or the dark pieces, faded once taken.
fn left_of(r: Run&, g: gui::Gui&, c: float4, ui_pieces: board::Overlay&) {
    let u = g.scale;
    let k = c.w;
    var x = c.x;
    if starred(r) {
        let left = r.b.stars;
        var all = r.stars;
        while all != 0 && x + k <= c.x + c.z {
            let sq = ctz(all);
            all &= all - 1;
            let on = left & rules::bit(sq) != 0;
            gui::glyph_icon(g, float4 { x, c.y, k, k }, if on { gui::STAR } else { gui::STAR_OFF }, gui::ON, 0.0,
                            if on { 1.0 } else { 0.5 });
            x += k + 4.0 * u;
        }
        return;
    }
    var all = r.men;
    let shown = if r.b.moving { r.b.before } else { r.b.pos };
    while all != 0 && x + k <= c.x + c.z {
        let sq = ctz(all);
        all &= all - 1;
        let here = shown.pieces[rules::BLACK] & rules::bit(sq) != 0;
        game::add_ui_piece(ui_pieces, float4 { x, c.y, k, k }, 0.4 * k, rules::BLACK, 0, if here { 1.0 } else { 0.3 }, false);
        x += k + 4.0 * u;
    }
}

// The set's icon and name, the dots, the goal, its line (or the dead end's, or once met
// what it says after a check), and what is left of it, in c from the top.
fn words(r: Run&, g: gui::Gui&, c: float4, ui_pieces: board::Overlay&, dot: f32, dot_gap: f32) {
    let u = g.scale;
    var rest = c;
    let label_h = g.faces[gui::LABEL].ascent - g.faces[gui::LABEL].descent;
    let head_h = max(label_h, 36.0 * u);
    var head = gui::cut_top(rest, head_h);
    gui::glyph_icon(g, gui::center(gui::cut_left(head, 36.0 * u), 36.0 * u, 36.0 * u), ICONS[r.set], gui::PLAIN, 0.0, 1.0);
    gui::cut_left(head, 12.0 * u);
    let name = strings::get(name_key(r.set));
    gui::text(g, gui::face_that_fits(g, gui::LABEL, name, head.z), head, name, 1.0, 0.0, gui::LEFT);
    gui::cut_top(rest, 12.0 * u);
    dots(r, g, gui::cut_top(rest, dot * u), dot, dot_gap);
    gui::cut_top(rest, 14.0 * u);
    let goal = strings::get(goal_key(r.set));
    let gf = gui::face_that_fits(g, gui::HEADING, goal, rest.z);
    gui::text(g, gf, gui::cut_top(rest, g.faces[gf].ascent - g.faces[gf].descent), goal, 1.0, 0.0, gui::LEFT);
    gui::cut_top(rest, 10.0 * u);
    let said = r.state == DONE;
    let key = if said { well_key(r.set) } else if r.state == DEAD_END { if starred(r) { strings::STEPS_NO_STAR } else { strings::STEPS_NO_TAKE } }
              else { line_key(r.set) };
    let text = strings::get(key);
    // The line in the body's face where it leaves room for what is left, else the small
    // one; on a panel too short for it (the 3D board's, with the offer) left out, and the
    // check over it only where both fit.
    let room = float4 { rest.x, rest.y, rest.z, max(0.0, rest.w - 40.0 * u) };
    let face = if gui::wrapped(g, gui::BODY, room, text, 1.0, gui::LEFT, 1.25, false) <= room.w { gui::BODY } else { gui::SMALL };
    let need = gui::wrapped(g, face, rest, text, 1.0, gui::LEFT, 1.25, false);
    guard need <= rest.w else { return; }
    if said && rest.w >= need + 30.0 * u {
        let s = 24.0 * u;
        var row = gui::cut_top(rest, s);
        gui::glyph_icon(g, gui::cut_left(row, s), gui::CHECK, gui::ON, 0.0, 1.0);
        gui::cut_top(rest, 6.0 * u);
    }
    let h = gui::wrapped(g, face, rest, text, if said { 1.0 } else { 0.72 }, gui::LEFT);
    gui::cut_top(rest, h + 12.0 * u);
    if rest.w >= 26.0 * u { left_of(r, g, gui::cut_top(rest, 26.0 * u), ui_pieces); }
}

// The room the offer's words get in a tile w wide: what is left of it beside the icon.
fn offer_room(g: gui::Gui&, w: f32) -> f32 { w - (14.0 + 32.0 + 12.0 + 10.0) * g.scale }

// The offer's words, "Play" with the game's name, in said.
fn offer_words(r: Run&, said: u8[..64]&) {
    strings::fill_in_word(said, strings::STEPS_PLAY, strings::get(game::mini_name(OFFERS[r.set])));
}

// The face the offer's words take in w, and whether they wrap: one line in the body's
// face or the small one, else wrapped in the small one (a narrow phone's portrait column).
fn offer_face(g: gui::Gui&, said: const u8[:], w: f32) -> i64, bool {
    let f = gui::face_that_fits(g, gui::BODY, said, w);
    return f, gui::text_width(g, f, said) > w;
}

// The offer's height in a tile w wide: a tap's, or two lines' with room round them.
fn offer_h(r: Run&, g: gui::Gui&, w: f32) -> f32 {
    let tap = gui::tap_size() * g.scale;
    var said: u8[..64] = [];
    offer_words(r, said);
    let room = offer_room(g, w);
    let f, wraps = offer_face(g, said[..], room);
    guard wraps else { return tap; }
    return max(tap, gui::wrapped(g, f, float4 { 0.0, 0.0, room, 0.0 }, said[..], 1.0, gui::LEFT, 1.15, false) + 20.0 * g.scale);
}

// The last level's way on to its mini-game in r, once its goal is met: the game's icon
// and "Play" with its name, on two lines where one is too narrow. True when tapped.
fn offer(r: Run&, g: gui::Gui&, c: float4) -> bool {
    let mini = OFFERS[r.set];
    let u = g.scale;
    let tapped = gui::tile(g, OFFER_ID, c, gui::NO_ICON, gui::PLAIN, 22.0);
    var t = c;
    gui::cut_left(t, 14.0 * u);
    gui::cut_right(t, 10.0 * u);
    let k = 32.0 * u;
    gui::glyph_icon(g, gui::center(gui::cut_left(t, k), k, k), game::MINI[mini].icon, gui::PLAIN, 0.0, 1.0);
    gui::cut_left(t, 12.0 * u);
    var said: u8[..64] = [];
    offer_words(r, said);
    let f, wraps = offer_face(g, said[..], t.z);
    guard wraps else {
        gui::text(g, f, t, said[..], 1.0, 0.0, gui::LEFT);
        return tapped;
    }
    let h = gui::wrapped(g, f, t, said[..], 1.0, gui::LEFT, 1.15, false);
    gui::wrapped(g, f, float4 { t.x, t.y + 0.5 * (t.w - h), t.z, h }, said[..], 1.0, gui::LEFT, 1.15);
    return tapped;
}

// Whether the offer shows: the last level met, in a set that has one.
fn offered(r: Run&) -> bool { last(r) && r.state == DONE && OFFERS[r.set] >= 0 }

// Declares the panels: the left one as a puzzle's; the right one with the words and next,
// a tall tile at the foot in landscape, at the right in portrait, the offer over it. Round
// the 3D board, the camera buttons. Returns BACK, SETTINGS, gui::ASK_RESTART, NEXT, OFFER,
// CAMERA, or STAY.
fn panel_frame(r: Run&, g: gui::Gui&, l: panel::Layout, now: f64, ui_pieces: board::Overlay&) -> i64 {
    let u = g.scale;
    var ask = STAY;
    let out = panel::leave(g, l);
    gui::group(g, panel::GROUP_PLAY);
    gui::panel(g, l.right);
    if panel::camera(g, l, r.cam, now) { ask = CAMERA; }
    if out == panel::BACK { ask = BACK; }
    if out == panel::SETTINGS { ask = SETTINGS; }
    if out == panel::RESTART { ask = gui::ASK_RESTART; }
    var right = panel::play_area(g, l);
    let met = r.state == DONE;
    // Done with the keys: next takes their focus, unless the pointer took the lead since.
    if r.to_next && met {
        if g.focus != 0 { g.focus = panel::EYE_ID; }
        r.to_next = false;
    }
    let style = if met { gui::CHOSEN } else { gui::PLAIN };
    let word = strings::get(if last(r) { strings::HOW_FINISH } else { strings::PUZZLE_NEXT });
    let icon = if last(r) { gui::CHECK } else { gui::NEXT };
    let tap = gui::tap_size() * u;
    let space = gui::PAD * u;
    let more = offered(r);
    if panel::columns(l) {
        var next = gui::cut_bottom(right, if l.is_3d { panel::stack_h() * u } else { panel::tall(l, u) });
        gui::cut_bottom(right, space);
        if more {
            if offer(r, g, gui::cut_bottom(right, offer_h(r, g, right.z))) { ask = OFFER; }
            gui::cut_bottom(right, space);
        }
        gui::cut_top(right, 8.0 * u);
        words(r, g, right, ui_pieces, 12.0, 8.0);
        let h .= g.faces[gui::HEADING];
        let arrow = min(48.0, (next.w - h.ascent + h.descent) / u - 16.0);
        if gui::labelled(g, panel::EYE_ID, next, icon, arrow, word, gui::HEADING, gui::STACKED, style, met) { ask = NEXT; }
        return ask;
    }
    // Portrait: the words at the left, next at the right, the offer over it.
    var next = gui::cut_right(right, min(200.0 * u, 0.36 * right.z));
    gui::cut_right(right, space);
    let oh = if more { offer_h(r, g, next.z) } else { 0.0 };
    if more && next.w >= oh + tap + space {
        if offer(r, g, gui::cut_top(next, oh)) { ask = OFFER; }
        gui::cut_top(next, space);
    }
    words(r, g, right, ui_pieces, 10.0, 6.0);
    if gui::labelled(g, panel::EYE_ID, next, icon, 40.0, word, gui::HEADING, gui::STACKED, style, met) { ask = NEXT; }
    return ask;
}
