// A player's sheet's pictures in pages (shell/player_card.goose), headless, with eight
// players and sixteen animals. On a portrait phone at 480 dp a page is 3 x 3 with the
// arrows under it beside the dots, and the sheet opens on the page holding the player's
// animal (a new player's: the first free one's); the animals other players have are
// dimmed and take no tap. The arrows slide a page, the one at the first or last page dim
// and taking no tap, the frames drawn only while the slide runs. A swipe past a sixth of
// the page turns it, and a flick does; a short slow one doesn't, and the picture it began
// on isn't chosen. With the keys, Right from a page's last column goes on to the next
// page, the same row's next free picture, and Left back, passing over the taken ones;
// every free animal is reached, no taken one. On a landscape phone the arrows stand
// beside the page, and Right past the last page's edge goes to the name. On a tablet a
// page is 4 x 2, eight of the sixteen, with arrows. The players' animals are the badges'
// (badges::NAMES), in the same order.
import std;
import vec;
import badges from "../../src/badges";
import rules from "../../src/rules";
import board from "../../src/board";
import model3d from "../../src/model3d";
import gui from "../../src/gui";
import strings from "../../strings";
import game from "../../src/game";
import ai from "../../src/ai";
import shell from "../../src/shell";
import puzzles from "../../src/puzzles";
import drive from "../drive";

var t: f64 = 0.0;
fn tick() -> f64 {
    t += 1.0;
    return t;
}

// The control id offered this frame, its rect, and whether it was.
fn spot(g: gui::Gui&, id: i64) -> float4, bool {
    for s in g.spots { if s.id == id { return s.rect, true; } }
    return float4 { 0.0, 0.0, 0.0, 0.0 }, false;
}

fn middle(r: float4) -> float2 { float2 { r.x + 0.5 * r.z, r.y + 0.5 * r.w } }

// The animals this frame offers to tap, in order, and the arrows that take a tap.
fn shown(sh: shell::Shell&, g: gui::Gui&) -> u8[>..] {
    var s: u8[>..] = [];
    format(s, "page ", sh.player_card.page + 1, ":");
    for a in players::ANIMALS.len {
        let r, ok = spot(g, player_card::PICTURE_IDS + a);
        if ok { format(s, " ", players::ANIMALS[a]); }
    }
    let b, back = spot(g, player_card::PAGE_BACK_ID);
    let o, on = spot(g, player_card::PAGE_ON_ID);
    format(s, "; arrows", if back { " back" } else { "" }, if on { " on" } else { "" }, if !back && !on { " none" } else { "" });
    return s;
}

// The animal with the keys' focus, or what else has it.
fn focused(g: gui::Gui&) -> const u8[:] {
    let a = g.focus - player_card::PICTURE_IDS;
    if a >= 0 && a < players::ANIMALS.len { return players::ANIMALS[a]; }
    if g.focus == player_card::NAME_ID { return "the name"; }
    if g.focus == player_card::PAGE_BACK_ID { return "back a page"; }
    if g.focus == player_card::PAGE_ON_ID { return "on a page"; }
    return "another control";
}

// Idles past a slide, saying whether frames were drawn while it ran and after.
fn settle(sh: shell::Shell&, g: gui::Gui&, now: f64) -> u8[>..] {
    drive::idle(sh, g, now);
    let during = shell::animating(sh, g, now + 0.1);
    drive::idle(sh, g, now + 0.1);
    drive::idle(sh, g, now + 0.5);
    return str("drawing while it slides ", during, ", at rest ", shell::animating(sh, g, now + 0.6));
}

// A swipe from p by dx pixels over `seconds`, a frame each 0.05 s, then let go.
fn swipe(sh: shell::Shell&, g: gui::Gui&, p: float2, dx: f32, seconds: f64, now: f64) {
    drive::frame(sh, g, p, true, true, false, now);
    let n = max(1, (seconds / 0.05) as i64);
    for k in 1..n + 1 {
        drive::frame(sh, g, float2 { p.x + dx * k / n, p.y }, true, false, false, now + seconds * k / n);
    }
    drive::frame(sh, g, float2 { p.x + dx, p.y }, false, false, true, now + seconds + 0.02);
}

// The animal the keys' `step` moves the focus to from animal a, its page shown at rest
// (-1 where the focus leaves the pictures).
fn from_key(sh: shell::Shell&, g: gui::Gui&, a: i64, step: i64) -> i64 {
    for p in 3 {
        sh.player_card.page = p;
        sh.player_card.slide_at = -1.0;
        drive::idle(sh, g, tick());
        let r, ok = spot(g, player_card::PICTURE_IDS + a);
        if ok { break; }
    }
    g.focus = player_card::PICTURE_IDS + a;
    drive::idle(sh, g, tick());
    drive::key(sh, g, step, false, tick());
    let b = g.focus - player_card::PICTURE_IDS;
    return if b >= 0 && b < players::ANIMALS.len { b } else { -1 };
}

// The shell at size (w, h) at `dp` across its shorter side, with eight players.
fn eight(size: float2, dp: f32, g: gui::Gui&) -> shell::Shell {
    drive::size = size;
    gui::short_dp = dp;
    g.scale = gui::scale_of(size.x, size.y);
    gui::test_faces(g);
    var sh = shell::new(rules::INTERNATIONAL);
    var none: players::Name = [];
    // The fox and then: the owl, the bear, the squirrel, the lynx, the hare, the badger, the deer.
    for a in [3, 2, 6, 11, 1, 14, 12] { shell::add_player(sh, a, none); }
    drive::idle(sh, g, tick());
    return sh;
}

fn open_sheet(sh: shell::Shell&, g: gui::Gui&, index: i64) {
    player_card::open(sh.player_card);
    player_card::sheet_for(sh.player_card, sh.players, index);
    drive::idle(sh, g, tick());
    drive::idle(sh, g, tick());
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    var g = gui::Gui {};
    // The players' animals are the badges', in the same order.
    var same = players::ANIMALS.len == badges::NAMES.len && players::ANIMALS.len == badges::COUNT;
    for name, a in players::ANIMALS { same = same && a < badges::NAMES.len && name == badges::NAMES[a]; }
    print("the players' ", players::ANIMALS.len, " animals are the badges': ", drive::ok(same), ", up to ",
          players::MAX_PLAYERS, " players");

    print("a portrait phone at 480 dp:");
    var sh = eight(float2 { 1080.0, 2400.0 }, 480.0, g);
    // The lynx's sheet: its page, the second.
    open_sheet(sh, g, 4);
    print("  the lynx's sheet: ", shown(sh, g), ", animating ", shell::animating(sh, g, t + 0.01));
    let back, has_back = spot(g, player_card::PAGE_BACK_ID);
    let pic, has_pic = spot(g, player_card::PICTURE_IDS + 9);
    print("  a picture ", whole(pic.z / g.scale), " dp, the arrows under the page: ", drive::ok(back.y > pic.y + pic.w),
          ", ", whole(back.z / g.scale), " x ", whole(back.w / g.scale), " dp");
    // The wolf's free: chosen with a tap. The badger is taken: no tap.
    drive::tap(sh, g, middle(pic), tick());
    print("  the wolf tapped: ", players::ANIMALS[sh.player_card.picture]);
    // Back a page.
    let tapped_at = tick();
    drive::tap(sh, g, middle(back), tapped_at);
    print("  back a page: ", shown(sh, g), "; ", settle(sh, g, tapped_at + 0.05));
    let b2, back_on = spot(g, player_card::PAGE_BACK_ID);
    print("  back again, at the first page: takes a tap ", back_on);
    // A swipe to the left, slow, past a sixth of the page: on a page; the picture it began
    // on not chosen.
    let fox, unused = spot(g, player_card::PICTURE_IDS + 4);
    let u = g.scale;
    swipe(sh, g, middle(fox), -120.0 * u, 0.6, tick());
    print("  swiped 120 dp left: ", shown(sh, g), ", the picture still ", players::ANIMALS[sh.player_card.picture], "; ",
          settle(sh, g, t + 0.7));
    // A short slow swipe back: it stays.
    let wolf, unused2 = spot(g, player_card::PICTURE_IDS + 9);
    swipe(sh, g, middle(wolf), 30.0 * u, 0.6, tick());
    print("  swiped 30 dp right, slowly: ", shown(sh, g), "; ", settle(sh, g, t + 0.7));
    // A flick back: 40 dp in a tenth of a second.
    swipe(sh, g, middle(wolf), 40.0 * u, 0.1, tick());
    print("  flicked 40 dp right: ", shown(sh, g), "; ", settle(sh, g, t + 0.2));

    // The keys: down to the pictures, then Right across the page's edge to the next, the
    // taken animals passed over, and Left back.
    drive::key(sh, g, gui::STEP_DOWN, false, tick());
    drive::key(sh, g, gui::STEP_DOWN, false, tick());
    var line: u8[>..] = [];
    format(line, "  the keys: ", focused(g));
    for k in 3 {
        drive::key(sh, g, gui::STEP_RIGHT, false, tick());
        format(line, ", ", focused(g), " (", sh.player_card.page + 1, ")");
    }
    print(line);
    line.clear();
    format(line, "  and left:");
    for k in 4 {
        drive::key(sh, g, gui::STEP_LEFT, false, tick());
        format(line, " ", focused(g), " (", sh.player_card.page + 1, ")");
    }
    print(line);
    // Every free animal reached with the arrow keys from the player's own, the lynx: each
    // animal reached, tried with each key.
    var reached: bool[16] = [false; 16];
    var queue:   i64[>..] = [11];
    reached[11] = true;
    var k = 0;
    while k < queue.len {
        for step in [gui::STEP_UP, gui::STEP_DOWN, gui::STEP_LEFT, gui::STEP_RIGHT] {
            let b = from_key(sh, g, queue[k], step);
            guard b >= 0 && b < 16 && !reached[b] else { continue; }
            reached[b] = true;
            queue.push(b);
        }
        k++;
    }
    var missed: u8[>..] = [];
    var wrong:  u8[>..] = [];
    for a in 16 {
        let taken = players::taken(sh.players, a, 4);
        if !reached[a] && !taken { format(missed, " ", players::ANIMALS[a]); }
        if reached[a] && taken { format(wrong, " ", players::ANIMALS[a]); }
    }
    print("  every free animal reached with the keys: ", if missed.len == 0 { "yes" } else { missed[..] },
          ", a taken one: ", if wrong.len == 0 { "none" } else { wrong[..] });

    // A new player's sheet: the first free animal's page.
    sh.player_card = player_card::PlayerCard {};
    open_sheet(sh, g, -1);
    print("  a new player's sheet: ", shown(sh, g), ", the picture ", players::ANIMALS[sh.player_card.picture]);

    print("a landscape phone at 480 dp:");
    var wide = eight(float2 { 2400.0, 1080.0 }, 480.0, g);
    open_sheet(wide, g, 4);
    print("  the lynx's sheet: ", shown(wide, g));
    let lb, lb_ok = spot(g, player_card::PAGE_BACK_ID);
    let first, ok = spot(g, player_card::PICTURE_IDS + 8);
    print("  the arrows beside the page: ", drive::ok(lb.x + lb.z <= first.x + 0.5 && lb.y == first.y),
          ", the arrow ", whole(lb.z / g.scale), " x ", whole(lb.w / g.scale), " dp");
    // To the last page's right edge, then on to the name.
    drive::key(wide, g, gui::STEP_DOWN, false, tick());
    drive::key(wide, g, gui::STEP_DOWN, false, tick());
    line.clear();
    format(line, "  the keys: ", focused(g));
    for k in 5 {
        drive::key(wide, g, gui::STEP_RIGHT, false, tick());
        format(line, ", ", focused(g), " (", wide.player_card.page + 1, ")");
    }
    print(line);

    print("a tablet:");
    var tablet = eight(float2 { 1280.0, 800.0 }, 800.0, g);
    open_sheet(tablet, g, 4);
    print("  the lynx's sheet: ", shown(tablet, g));
    let tb, tb_ok = spot(g, player_card::PAGE_BACK_ID);
    let tfirst, tfirst_ok = spot(g, player_card::PICTURE_IDS + 8);
    print("  the arrows beside the page: ", drive::ok(tb.x + tb.z <= tfirst.x + 0.5 && tb.y == tfirst.y));
    // Right from the first page's last column goes on to the second page.
    let back_at = tick();
    drive::tap(tablet, g, middle(tb), back_at);
    settle(tablet, g, back_at + 0.5);
    g.focus = player_card::PICTURE_IDS + 4;
    drive::idle(tablet, g, tick());
    line.clear();
    format(line, "  the keys from the frog: ", focused(g));
    for k in 4 {
        drive::key(tablet, g, gui::STEP_RIGHT, false, tick());
        format(line, ", ", focused(g), " (", tablet.player_card.page + 1, ")");
    }
    print(line);
    gui::short_dp = 800.0;
}

fn whole(x: f32) -> i64 { floor(x + 0.5) as i64 }
