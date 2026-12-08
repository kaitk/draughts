// The game's end on screen (rendering.md, "Controls", A win, A draw): the win's cheer on
// the board and its card, and the draw's card with why.
namespace game;
import std;
import math;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import strings from "../../strings";

// A win's timing, in seconds since it: the winning piece lifts, a glow passes outward
// across the winner's other pieces, the board dims, and the card slides up.
let LIFT = 0.35;            // the winning piece lifts, easing out
let WAVE_AT = 0.15;         // the glow reaches a piece on the next square then,
let WAVE_STEP = 0.08;       // one a square farther this much later,
let WAVE = 0.6;             // and takes this long to pass it
let DIM_AT = 0.9;           // the board dims to DIM over 0.6 s
let DIM = 0.45;
let CARD_AT = 1.0;          // the card slides up SLIDE dp as it fades in over 0.7 s
let SLIDE = 28.0;
let CROWN_AT = 1.2;         // the crowned piece fades in over 0.5 s
let STILL = 1.7;            // still from here, or once the glow has passed the farthest piece
// A draw's timing: the board dims over DRAW_DIM and the card slides up from DRAW_CARD.
let DRAW_DIM = 0.6;
let DRAW_CARD = 0.1;
let DRAW_STILL = 0.8;

// The celebration's moment at `now`: seconds since the win, or with no winning piece to
// lift (a flag during a move, a position set up already won) from where the board
// dims, so the dim and the card come at once.
fn moment(gm: Game&, now: f64) -> f64 {
    let skip = if gm.won_on < 0 { DIM_AT } else { 0.0 };
    return now - gm.won_at + skip;
}

// The win begins: the winning piece is the last move's, unless the move is still showing
// or there was none. It is still once the glow has passed the winner's farthest piece.
fn start_win_glow(gm: Game&, won: i64) {
    let b .= gm.b;
    let v .= rules::VARIANTS[b.variant];
    gm.won_on = -1;
    gm.win_still_from = STILL;
    gm.win_still_drawn = false;
    guard gm.ended_by != BY_GIVING_UP && b.has_last && !b.moving && b.pos.pieces[won] & rules::bit(b.last.to) != 0 else { return; }
    gm.won_on = b.last.to;
    var left = b.pos.pieces[won];
    while left != 0 {
        let sq = ctz(left);
        left &= left - 1;
        gm.win_still_from = max(gm.win_still_from, WAVE_AT + WAVE_STEP * apart(v, sq, gm.won_on) + WAVE);
    }
}

// How many squares apart two squares are, straight across the board.
fn apart(v: rules::Variant&, a: i64, b: i64) -> f64 {
    let dx = v.x_of[a] as f64 - v.x_of[b];
    let dy = v.y_of[a] as f64 - v.y_of[b];
    return sqrt(dx * dx + dy * dy);
}

// Where t is from a to b, 0..1; eased out; up and back down. Eased in and out is
// board::ease.
fn span(t: f64, a: f64, b: f64) -> f64 { clamp((t - a) / (b - a), 0.0, 1.0) }
fn ease_out(x: f64) -> f64 { 1.0 - (1.0 - x) * (1.0 - x) * (1.0 - x) }
fn bump(x: f64) -> f64 { if x <= 0.0 || x >= 1.0 { 0.0 } else { sin(PI * x) } }

// The win on the board, after board::build_frame_pieces: the board dims, the winning
// piece lifts and is drawn last, and the glow lifts the winner's other pieces a little.
// `share` scales it all as the game screen fades through a transition.
fn cheer(gm: Game&, l: board::Layout, now: f64, share: f32 = 1.0) {
    // Start over's give-up card dims the board at once.
    if gm.card == GIVE_UP_CARD && gm.won_at < 0.0 && gm.drawn_at < 0.0 {
        let b .= gm.b;
        b.dim = DIM * share;
        for &p in b.pieces { p.win.x = b.dim; }
        return;
    }
    if gm.drawn_at >= 0.0 {
        let b .= gm.b;
        b.dim = (DIM * board::ease(span(now - gm.drawn_at, 0.0, DRAW_DIM))) as f32 * share;
        for &p in b.pieces { p.win.x = b.dim; }
        return;
    }
    guard gm.won_at >= 0.0 else { return; }
    let b .= gm.b;
    let v .= rules::VARIANTS[b.variant];
    let t = moment(gm, now);
    let won = winner(gm);
    b.dim = (DIM * board::ease(span(t, DIM_AT, DIM_AT + 0.6))) as f32 * share;
    var top = -1;
    for i in b.pieces.len {
        let p .= b.pieces[i];
        p.win.x = b.dim;
        let sq = board::hit(l, v, float2 { p.at.x, p.at.y });
        guard gm.won_on >= 0 && won >= 0 && sq >= 0 && b.pos.pieces[won] & rules::bit(sq) != 0 else { continue; }
        var k = 0.0;
        if sq == gm.won_on {
            k = ease_out(span(t, 0.0, LIFT));
            p.win.x = 0.0;
            top = i;
        } else {
            let at = WAVE_AT + WAVE_STEP * apart(v, sq, gm.won_on);
            k = bump(span(t, at, at + WAVE));
            p.win.y = k as f32;
        }
        let f = k as f32 * share;
        p.win.y *= share;
        let r = p.at.z;
        p.at.z = r * (1.0 + 0.05 * f);
        p.at.w += 0.12 * r * f;
        p.ring.y = max(p.ring.y, f);
        p.win.z = 0.5 * l.inner.w / p.at.z;
    }
    guard top >= 0 else { return; }
    let p = b.pieces[top];
    for i in top..b.pieces.len - 1 { b.pieces[i] = b.pieces[i + 1]; }
    b.pieces[b.pieces.len - 1] = p;
}

// Where the win's card is centered, and which it keeps inside: the flat board, or the 3D
// board's bounds on screen.
fn card_area(pl: panel::Layout) -> float4 {
    let l = pl.board;
    return if pl.is_3d { pl.view.rect } else { float4 { l.board.x, l.board.y, l.board.z, l.board.z } };
}

// The piece on square `sq` on screen, its middle and its radius in pixels, for a card to
// keep clear of: on the flat board the disc as board::build_frame_pieces draws it, on the
// 3D board its top as the perspective shows it.
fn spot_of(gm: Game&, pl: panel::Layout, sq: i64) -> float2, f32 {
    let l = pl.board;
    let at = board::center(l, rules::VARIANTS[gm.b.variant], sq);
    guard pl.is_3d else { return at, 0.39 * l.inner.w; }
    let s = view3d::on_screen(pl.view, l, at);
    return float2 { s.x, s.y }, s.z;
}

// The end cards' size on board l: 40 dp margins, buttons 112 dp × gui::tap_size() 20 dp
// apart. On a board under panel::BOARD all but the buttons' height shrink with it
// (`fit`), the buttons' width down to gui::tap_size(). Returns fit, button width, card
// width.
fn card_size(l: board::Layout) -> f32, f32, f32 {
    let u = l.scale;
    let fit: f32 = min(1.0, l.board.z / (panel::BOARD * u));
    let button = max(gui::tap_size(), 112.0 * fit);
    return fit, button, (112.0 * fit + 2.0 * button + 20.0 * fit) * u;
}

// A card w × h pixels centered on the board, unless it would cover the piece on `sq`
// (-1 for none; a phone's board): then in the half away from it, as near the middle as
// clears the piece.
fn card_at(gm: Game&, pl: panel::Layout, w: f32, h: f32, sq: i64) -> float4 {
    let area = card_area(pl);
    var card = gui::center(area, w, h);
    guard sq >= 0 else { return card; }
    let at, r = spot_of(gm, pl, sq);
    if at.x + r > card.x && at.x - r < card.x + card.z && at.y + r > card.y && at.y - r < card.y + card.w {
        let middle = area.y + 0.5 * area.w;
        card.y = if at.y >= middle { max(area.y, min(middle, at.y - r) - card.w) }
                 else { min(area.y + area.w - card.w, max(middle, at.y + r)) };
    }
    return card;
}

// A card's last row: back and play again in `row`; then the card, its quads from `first`
// on, faded in k of the way and still `drop` pixels below its place, on the board. Its
// taps are where it is at rest. Returns panel::RESTART, panel::BACK, or panel::NOTHING,
// and the drop.
fn card_end(g: gui::Gui&, row: float4, fit: f32, button: f32, u: f32, first: i64, k: f64) -> i64, f32 {
    var ask = panel::NOTHING;
    let gap = 20.0 * fit * u;
    if gui::button(g, gui::CARD_IDS, gui::cell(row, 2, 1, button * u, gui::tap_size() * u, gap, 0), gui::BACK) { ask = panel::BACK; }
    if gui::tile(g, gui::CARD_IDS + 1, gui::cell(row, 2, 1, button * u, gui::tap_size() * u, gap, 1), gui::RESTART, gui::PRIMARY, 22.0) {
        ask = panel::RESTART;
    }
    return ask, card_settle(g, u, first, k);
}

// A card's quads from `first` on, faded in k of the way and still the drop it returns,
// in pixels, below its place, on the board. Its taps are where it is at rest.
fn card_settle(g: gui::Gui&, u: f32, first: i64, k: f64) -> f32 {
    let drop = floor((1.0 - k) * SLIDE * u + 0.5) as f32;
    gui::fade(g, first, g.quads.len, k as f32, float2 { 0.0, drop });
    gui::on_board(g, first, g.quads.len);
    return drop;
}

// The win's card: the winner's crowned piece and who won over back and play again.
// Returns panel::RESTART, panel::BACK, or panel::NOTHING.
fn celebrate(gm: Game&, g: gui::Gui&, pl: panel::Layout, won: i64, now: f64, ui_pieces: board::Overlay&) -> i64 {
    let t = moment(gm, now);
    guard t >= CARD_AT else { return panel::NOTHING; }
    let u = pl.board.scale;
    let fit, button, width = card_size(pl.board);
    let head .= g.faces[gui::LABEL];
    let small .= g.faces[gui::BODY];
    let line = small.ascent - small.descent;
    // Given up, who gave up under who won.
    let gave_up = gm.ended_by == BY_GIVING_UP;
    let say = head.ascent - head.descent + (if gave_up { 6.0 * u + line } else { 0.0 });
    let first = g.quads.len;
    let card = card_at(gm, pl, width, ((40.0 + 40.0 + 104.0 + 28.0 - 10.0 + 28.0) * fit + gui::tap_size()) * u + say,
                       gm.won_on);
    gui::panel(g, card);
    var c = gui::inset(card, 40.0 * fit * u);
    var spot = gui::cut_top(c, 104.0 * fit * u);
    gui::cut_top(c, (28.0 - 10.0) * fit * u);
    let words = strings::get(if won == 0 { strings::WON_WHITE } else { strings::WON_BLACK });
    gui::text(g, gui::face_that_fits(g, gui::LABEL, words, c.z), gui::cut_top(c, head.ascent - head.descent), words, 1.0, 0.0,
              gui::CENTER);
    if gave_up {
        gui::cut_top(c, 6.0 * u);
        let who = strings::get(if won == 0 { strings::GAVE_UP_BLACK } else { strings::GAVE_UP_WHITE });
        gui::text(g, gui::face_that_fits(g, gui::BODY, who, c.z), gui::cut_top(c, line), who, 0.66, 0.0, gui::CENTER);
    }
    gui::cut_top(c, 28.0 * fit * u);
    let ask, drop = card_end(g, gui::cut_top(c, gui::tap_size() * u), fit, button, u, first, ease_out(span(t, CARD_AT, CARD_AT + 0.7)));
    spot.y += drop;
    let a = board::ease(span(t, CROWN_AT, STILL)) as f32;
    let n = ui_pieces.len;
    panel::piece(ui_pieces, spot, 44.0 * fit * u, won, gm.b.king_look, a, a);
    if ui_pieces.len > n { ui_pieces[n].win.w = 1.0; }   // on the board, as the card is
    return ask;
}

// Why the game was drawn, in words, into out.
fn reason(gm: Game&, draw: i64, out: u8[..64]&) {
    if draw == rules::DRAW_AGREED {
        strings::fill_in(out, strings::DRAW_AGREED, []);
        return;
    }
    let key = match draw {
        rules::DRAW_REPEAT => strings::DRAW_REPEAT,
        rules::DRAW_KINGS => strings::DRAW_KINGS,
        rules::DRAW_BALANCE => strings::DRAW_BALANCE,
        _ => strings::DRAW_LONE,
    };
    strings::fill_in(out, key, [rules::draw_moves(gm.b.pos, draw)]);
}

// The draw's card: both pieces, "Draw", and why, over back and play again, kept off the
// last move's piece; on a board under 540 dp without the pieces. Returns panel::RESTART,
// panel::BACK, or panel::NOTHING.
fn draw_card(gm: Game&, g: gui::Gui&, pl: panel::Layout, draw: i64, now: f64, ui_pieces: board::Overlay&) -> i64 {
    let t = now - gm.drawn_at;
    guard t >= DRAW_CARD else { return panel::NOTHING; }
    let l = pl.board;
    let u = l.scale;
    let fit, button, width = card_size(l);
    let pieces = l.board.z >= 540.0 * u;
    let room = width - 112.0 * fit * u;
    var why: u8[..64] = [];
    reason(gm, draw, why);
    let head .= g.faces[gui::LABEL];
    let small .= g.faces[gui::BODY];
    let line = small.ascent - small.descent;
    let cut = panel::note_break(g, gui::BODY, why, room);
    let lines: f32 = if cut >= 0 { 2.0 } else { 1.0 };
    let say = head.ascent - head.descent + 6.0 * u + lines * line;
    let spot_h: f32 = if pieces { (104.0 + 28.0 - 10.0) * fit * u } else { 0.0 };
    let first = g.quads.len;
    let card = card_at(gm, pl, width, (80.0 + 28.0) * fit * u + spot_h + say + gui::tap_size() * u,
                       if gm.b.has_last { gm.b.last.to } else { -1 });
    gui::panel(g, card);
    var c = gui::inset(card, 40.0 * fit * u);
    var spot = float4 { 0.0, 0.0, 0.0, 0.0 };
    if pieces {
        spot = gui::cut_top(c, 104.0 * fit * u);
        gui::cut_top(c, (28.0 - 10.0) * fit * u);
    }
    let words = strings::get(strings::DRAW);
    gui::text(g, gui::LABEL, gui::cut_top(c, head.ascent - head.descent), words, 1.0, 0.0, gui::CENTER);
    gui::cut_top(c, 6.0 * u);
    if cut >= 0 {
        gui::text(g, gui::BODY, gui::cut_top(c, line), why[..cut], 0.66, 0.0, gui::CENTER);
        gui::text(g, gui::BODY, gui::cut_top(c, line), why[cut + 1..], 0.66, 0.0, gui::CENTER);
    } else {
        gui::text(g, gui::BODY, gui::cut_top(c, line), why, 0.66, 0.0, gui::CENTER);
    }
    gui::cut_top(c, 28.0 * fit * u);
    let k = ease_out(span(t, DRAW_CARD, DRAW_STILL));
    let ask, drop = card_end(g, gui::cut_top(c, gui::tap_size() * u), fit, button, u, first, k);
    guard pieces else { return ask; }
    spot.y += drop;
    let n = ui_pieces.len;
    panel::pair(ui_pieces, spot, 44.0 * fit * u, 4.0 * fit * u, k as f32);
    for i in n..ui_pieces.len { ui_pieces[i].win.w = 1.0; }   // on the board, as the card is
    return ask;
}

// A card in the middle other than the end's (game.goose's *_CARD), over the board as they
// are: icons over the title, a line, and its answers. MIDDLE_W dp wide, less on a small
// board, its answers a tap tall with icon and word.
let MIDDLE_W = 440.0;
let MIDDLE_ICON = 72.0;
struct Middle {
    icons:   i64[2] = [gui::NO_ICON, gui::NO_ICON],
    title:   i64    = 0,        // strings::*
    note:    i64    = -1,       // strings::*, or -1 for none; its inline icon the computer
    answers: i64[2] = [-1, -1], // strings::*, the second -1 for one answer
    marks:   i64[2] = [gui::NO_ICON, gui::NO_ICON],
    primary: i64    = 0,        // which answer is lit
}

// The middle card for `card`.
fn middle_of(card: i64) -> Middle {
    return match card {
        REFUSED_CARD => Middle { icons: [gui::HANDSHAKE_OFF, gui::NO_ICON], title: strings::REFUSED_TITLE,
                                 note: strings::REFUSED_NOTE, answers: [strings::HOME_CONTINUE, -1], .. },
        OFFER_CARD => Middle { icons: [gui::COMPUTER, gui::HANDSHAKE], title: strings::OFFER_TITLE,
                               answers: [strings::DRAW, strings::OFFER_PLAY_ON], marks: [gui::HANDSHAKE, gui::NEXT],
                               primary: 1 },
        _ => Middle { icons: [gui::FLAG, gui::NO_ICON], title: strings::GIVE_UP_TITLE, note: strings::GIVE_UP_NOTE,
                      answers: [strings::GIVE_UP_YES, strings::GIVE_UP_NO], marks: [gui::FLAG, gui::NEXT], primary: 1 },
    };
}

// The middle card for `card` on the board, kept off the last move's piece. Returns the
// answer tapped, 0 or 1, or -1 for none.
fn middle_card(gm: Game&, g: gui::Gui&, pl: panel::Layout, card: i64) -> i64 {
    let m = middle_of(card);
    let l = pl.board;
    let u = l.scale;
    let fit, button, ends = card_size(l);
    let area = card_area(pl);
    let width = min(max(ends, MIDDLE_W * fit * u), area.z);
    let margin = 40.0 * fit * u;
    let head .= g.faces[gui::LABEL];
    let small .= g.faces[gui::BODY];
    let line = small.ascent - small.descent;
    let title = strings::get(m.title);
    let note = if m.note >= 0 { strings::get(m.note) } else { "" };
    let cut = if m.note >= 0 { panel::note_break(g, gui::BODY, note, width - 2.0 * margin) } else { -1 };
    let lines: f32 = if m.note < 0 { 0.0 } else if cut >= 0 { 2.0 } else { 1.0 };
    let say = head.ascent - head.descent + (if m.note >= 0 { 6.0 * u + lines * line } else { 0.0 });
    let h = 2.0 * margin + (MIDDLE_ICON + 18.0 + 28.0) * fit * u + say + gui::tap_size() * u;
    let first = g.quads.len;
    let r = card_at(gm, pl, width, h, if gm.b.has_last { gm.b.last.to } else { -1 });
    gui::panel(g, r);
    var c = gui::inset(r, margin);
    let spot = gui::cut_top(c, MIDDLE_ICON * fit * u);
    let side = MIDDLE_ICON * fit * u;
    let n: i64 = if m.icons[1] != gui::NO_ICON { 2 } else { 1 };
    for i in n {
        gui::glyph_icon(g, gui::cell(spot, n, 1, side, side, 12.0 * u, i), m.icons[i], gui::PLAIN, 0.0, 1.0, 1.6);
    }
    gui::cut_top(c, 18.0 * fit * u);
    gui::text(g, gui::face_that_fits(g, gui::LABEL, title, c.z), gui::cut_top(c, head.ascent - head.descent), title, 1.0, 0.0,
              gui::CENTER);
    if m.note >= 0 {
        gui::cut_top(c, 6.0 * u);
        if cut >= 0 {
            gui::icon_text(g, gui::BODY, gui::cut_top(c, line), note[..cut], gui::COMPUTER, 0.66, gui::CENTER);
            gui::icon_text(g, gui::BODY, gui::cut_top(c, line), note[cut + 1..], gui::COMPUTER, 0.66, gui::CENTER);
        } else {
            gui::icon_text(g, gui::BODY, gui::cut_top(c, line), note, gui::COMPUTER, 0.66, gui::CENTER);
        }
    }
    gui::cut_top(c, 28.0 * fit * u);
    let row = gui::cut_top(c, gui::tap_size() * u);
    let two = m.answers[1] >= 0;
    let gap = 20.0 * fit * u;
    let w = if two { 0.5 * (row.z - gap) } else { row.z };
    var chosen = -1;
    for i in (if two { 2 } else { 1 }) {
        let t = gui::cell(row, if two { 2 } else { 1 }, 1, w, row.w, gap, i);
        let style = if m.primary == i { gui::PRIMARY } else { gui::PLAIN };
        if gui::labelled(g, gui::CARD_IDS + 2 + i, t, m.marks[i], 28.0, strings::get(m.answers[i]), gui::HEADING, gui::MIDDLE, style) {
            chosen = i;
        }
        // The lit answer takes the first key, not the side panel's back.
        if m.primary == i { gui::mark_primary(g, gui::CARD_IDS + 2 + i); }
    }
    gui::on_board(g, first, g.quads.len);
    return chosen;
}
