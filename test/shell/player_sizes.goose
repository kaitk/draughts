// Who's playing and a player's sheet with eight players, headless, at every size
// test/shell/sizes covers and the iPhone mini's, as prototypes/players.html lays them
// out: who's playing with eight (and seven, + in the last row), the second player's
// sheet, a new player's (of seven), and the sheet while the name is typed. On each, every
// tile lies inside the safe area, none overlaps another, and every one is 88 dp at least.
// A line gives the tiles, the faces' share of their tiles, and for a sheet its pages: a
// page's columns and rows, a picture's size in dp, how many pages the sixteen animals
// take, and where the arrows stand. It exits non-zero on any failure.
import std;
import vec;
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

var failures = 0;

fn overlaps(a: float4, b: float4) -> bool {
    let e: f32 = 0.5;
    return a.x + e < b.x + b.z && b.x + e < a.x + a.z && a.y + e < b.y + b.w && b.y + e < a.y + a.w;
}

fn inside(r: float4, a: float4) -> bool {
    return r.x >= a.x - 0.5 && r.y >= a.y - 0.5 && r.x + r.z <= a.x + a.z + 0.5 && r.y + r.w <= a.y + a.w + 0.5;
}

fn whole(x: f32) -> i64 { floor(x + 0.5) as i64 }

// Home's tiles with the card closed; the card's follow them when it is open.
fn home_tiles(sh: shell::Shell&, g: gui::Gui&) -> i64 {
    let was = sh.player_card.state;
    sh.player_card.state = player_card::CLOSED;
    drive::idle(sh, g, 1.0);
    let n = drive::tiles(g);
    sh.player_card.state = was;
    drive::idle(sh, g, 1.0);
    return n;
}

// The card's tiles: how many, the smallest across and down, and anything out of place;
// for a sheet, its pages.
fn report(what: const u8[:], sh: shell::Shell&, g: gui::Gui&) {
    let first = home_tiles(sh, g);
    let u = g.scale;
    let safe = gui::safe(g, drive::size.x, drive::size.y);
    let n = drive::tiles(g);
    var least: f32     = 1.0e9;
    var wrong: u8[>..] = [];
    for i in first..n {
        let r = drive::rect(g, i);
        least = min(least, min(r.z, r.w));
        if !inside(r, safe) { format(wrong, " tile ", i - first, " off the safe area;"); }
        for j in first..i { if overlaps(r, drive::rect(g, j)) { format(wrong, " tiles ", j - first, " and ", i - first, " overlap;"); } }
    }
    if least < gui::TAP * u - 0.5 { format(wrong, " a tap of ", whole(least / u), " dp;"); }
    var s: u8[>..] = [];
    format(s, "  ", what, ": ", n - first, " tiles");
    let w .= sh.player_card;
    if w.state == player_card::PICKING {
        let count, per, rows = player_card::grid(sh.players, safe, u);
        format(s, ", ", per, " a row in ", rows, if rows > 1 { " rows" } else { " row" }, ", faces at ",
               whole(player_card::face_share(safe, u, rows) * 100.0), "%");
    } else if w.state == player_card::SHEET && !w.typing {
        let holds = if w.target < 0 { 0 } else if sh.players.list.len > 1 { 2 } else { 1 };
        let pg = player_card::sheet_pages(g, safe, holds);
        format(s, ", a page ", pg.cols, " x ", pg.rows, " at ", whole(pg.size), " dp, ", pg.count,
               if pg.count > 1 { " pages" } else { " page" }, ", arrows ",
               if pg.count == 1 { "none" } else if pg.below { "below" } else { "beside" });
    }
    print(s, if wrong.len > 0 { wrong[..] } else { ", all in place" });
    if wrong.len > 0 { failures++; }
}

// Every layout of the card at this size.
fn layouts(eight: shell::Shell&, seven: shell::Shell&, g: gui::Gui&) {
    player_card::open(eight.player_card);
    report("who's playing, 8", eight, g);
    player_card::open(seven.player_card);
    report("who's playing, 7", seven, g);
    player_card::sheet_for(eight.player_card, eight.players, 1);
    report("the second player's sheet", eight, g);
    player_card::sheet_for(seven.player_card, seven.players, -1);
    report("a new player's sheet", seven, g);
    eight.player_card.typing = true;
    report("typing", eight, g);
    eight.player_card = player_card::PlayerCard {};
    seven.player_card = player_card::PlayerCard {};
}

fn at(name: const u8[:], size: float2, dp: f32, display: f32, insets: float4, eight: shell::Shell&, seven: shell::Shell&,
      g: gui::Gui&) {
    drive::size = size;
    gui::short_dp = dp;
    gui::display_scale = display;
    g.insets = insets;
    g.scale = gui::scale_of(size.x, size.y);
    gui::test_faces(g);
    let safe = gui::safe(g, size.x, size.y);
    print(name, ", ", whole(safe.z / g.scale), " x ", whole(safe.w / g.scale), " dp safe:");
    layouts(eight, seven, g);
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    var g = gui::Gui {};
    // The prototype's people: Alex the fox, Sam the owl, Grandad the bear, Mia the
    // squirrel, Leo the lynx, Ella the hare, Noah the badger, and Grandma the deer.
    var eight = shell::new(rules::INTERNATIONAL);
    var seven = shell::new(rules::INTERNATIONAL);
    let pictures = [3, 2, 6, 11, 1, 14, 12];
    let names = ["Sam", "Grandad", "Mia", "Leo", "Ella", "Noah", "Grandma"];
    var name: players::Name = [];
    for k in 7 {
        players::set_name(name, names[k]);
        shell::add_player(eight, pictures[k], name);
        if k < 6 { shell::add_player(seven, pictures[k], name); }
    }
    players::set_name(name, "Alex");
    shell::edit_player(eight, 0, 0, name);
    shell::edit_player(seven, 0, 0, name);
    let none = float4 { 0.0, 0.0, 0.0, 0.0 };
    for lang in [strings::EN, strings::ET] {
        strings::use(lang);
        print(strings::LANGUAGES[lang], ":");
        at("a tablet, landscape", float2 { 1280.0, 800.0 }, 800.0, 0.0, none, eight, seven, g);
        at("a tablet, portrait", float2 { 800.0, 1280.0 }, 800.0, 0.0, none, eight, seven, g);
        at("a foldable, landscape", float2 { 2208.0, 1768.0 }, 800.0, 0.0, none, eight, seven, g);
        at("a foldable, portrait", float2 { 1768.0, 2208.0 }, 800.0, 0.0, none, eight, seven, g);
        at("4:3, landscape", float2 { 2048.0, 1536.0 }, 800.0, 0.0, none, eight, seven, g);
        at("4:3, portrait", float2 { 1536.0, 2048.0 }, 800.0, 0.0, none, eight, seven, g);
        // The Galaxy tablet's navigation bar, 72 px at the bottom.
        at("the tablet with its navigation bar, landscape", float2 { 1920.0, 1200.0 }, 800.0, 0.0, float4 { 0.0, 0.0, 0.0, 72.0 },
           eight, seven, g);
        at("the tablet with its navigation bar, portrait", float2 { 1200.0, 1920.0 }, 800.0, 0.0, float4 { 0.0, 0.0, 0.0, 72.0 },
           eight, seven, g);
        for dp in [800.0, 540.0, 480.0] {
            let d = dp as f32;
            at(str("a 20:9 phone at ", dp as i64, " dp, landscape"), float2 { 2400.0, 1080.0 }, d, 0.0, none, eight, seven, g);
            at(str("a 20:9 phone at ", dp as i64, " dp, portrait"), float2 { 1080.0, 2400.0 }, d, 0.0, none, eight, seven, g);
        }
        at("a 9:16 phone at 480 dp, landscape", float2 { 1920.0, 1080.0 }, 480.0, 0.0, none, eight, seven, g);
        at("a 9:16 phone at 480 dp, portrait", float2 { 1080.0, 1920.0 }, 480.0, 0.0, none, eight, seven, g);
        // The Pixel 7a's insets in pixels, 118 for the camera and 84 for the gesture bar.
        for dp in [540.0, 480.0] {
            let d = dp as f32;
            at(str("the Pixel at ", dp as i64, " dp, landscape, its camera at the left"), float2 { 2400.0, 1080.0 }, d, 0.0,
               float4 { 118.0, 0.0, 0.0, 84.0 }, eight, seven, g);
            at(str("the Pixel at ", dp as i64, " dp, landscape, its camera at the right"), float2 { 2400.0, 1080.0 }, d, 0.0,
               float4 { 0.0, 0.0, 118.0, 84.0 }, eight, seven, g);
            at(str("the Pixel at ", dp as i64, " dp, portrait"), float2 { 1080.0, 2400.0 }, d, 0.0, float4 { 0.0, 118.0, 0.0, 84.0 },
               eight, seven, g);
        }
        at("a 9:16 phone at 480 dp with the Pixel's insets, landscape", float2 { 1920.0, 1080.0 }, 480.0, 0.0,
           float4 { 118.0, 0.0, 0.0, 84.0 }, eight, seven, g);
        at("a 9:16 phone at 480 dp with the Pixel's insets, portrait", float2 { 1080.0, 1920.0 }, 480.0, 0.0,
           float4 { 0.0, 118.0, 0.0, 84.0 }, eight, seven, g);
        // The iPhone mini at 3 px a point, its 1125 px laid out 500 dp across (the density
        // floor), with its notch's and home indicator's insets.
        at("the iPhone mini, landscape", float2 { 2436.0, 1125.0 }, 800.0, 3.0, float4 { 150.75, 0.0, 150.75, 67.5 },
           eight, seven, g);
        at("the iPhone mini, portrait", float2 { 1125.0, 2436.0 }, 800.0, 3.0, float4 { 0.0, 150.75, 0.0, 101.25 },
           eight, seven, g);
        // The 11" iPad's smallest window, 374 x 484 pt at 2 px a point.
        at("the iPad's smallest window", float2 { 748.0, 968.0 }, 800.0, 2.0, none, eight, seven, g);
    }
    gui::short_dp = 800.0;
    gui::display_scale = 0.0;
    g.insets = float4 { 0.0, 0.0, 0.0, 0.0 };
    print("failures: ", failures);
    if failures > 0 { exit(1); }
}
