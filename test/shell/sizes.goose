// Every screen at other proportions than the tablet's, headless: a foldable's
// near-square inner screen, a 4:3 tablet, and a 20:9 phone, each in both orientations,
// in English and Estonian; and the phone's layout at 540 and 480 dp across its shorter
// side (gui::short_dp, the phone scale's floor), with a 9:16 phone at 480, the tightest.
// On each, every tile lies inside the screen and no two overlap; the board lies inside
// it too, clear of the tiles (the win card's excepted, which sits on the board); every
// tile that takes a tap keeps the 88 dp a small hand needs (the clocks only show). A line
// per screen gives its tiles, the smallest tap across and down in dp, and the board in
// dp (0 where none shows), so a layout that moves shows here. The words are the test
// faces' (each character half its face wide), wider than the real font's, so a word
// that fits here fits on screen. The phones again with the Pixel 7a's insets (its
// camera's cutout at the top in portrait and at a side in landscape, either side, and
// its gesture bar at the bottom): every tile and the board inside the safe area, but a
// scrolling list's rows past its foot (the puzzles' library on a 9:16 phone); and
// the 16:10 tablet with its hidden navigation bar at the bottom, and the 13" and 11"
// iPad's landscape with their status bar and home indicator, settings declaring its
// whole list on each. Then on a phone settings' language list opens over the screen and
// the puzzles' crown shows its own tiles. A puzzle's turn
// piece lies in its panel clear of the tiles, icons, and words, over the goal where the
// panel has the room and beside its icon where not. On the game, flat and 3D, what each
// side has taken late in a game lies inside the safe area clear of the tiles, the camera
// buttons, and the board, and the flat screen's panels are the 3D one's, or the line
// says how they differ; the iPad's smallest window too, with home's menu and the setup
// there, its choices scrolling between its head and play.
// A replay's play from here stands in its head beside back, both a tap at least, as tall,
// and the same way, icon beside or over word; the line saying a game from there doesn't
// count lies inside the safe area right over the board, as wide, clear of the tiles and
// every icon and word but its own. The game play from here starts is laid
// out as any game. The results, with twelve games played, are laid out as any screen,
// their list's rows past its foot scrolling into it.
//
// A line with anything wrong fails the test unless the failure is on `ALLOWED` below,
// with its reason: a regression shows as an exit, not only as a line in the diff.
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

// Failures that are known and accepted: the start of the heading the line is under (the
// size, or the run), the line's name, and its failure as printed, whole.
struct Allowed {
    under: const u8[:],
    what:  const u8[:],
    wrong: const u8[:],
}

let ALLOWED = [
    // A small window's (gui::compact) menu rows, the results row with them, are 72 dp,
    // under the floor, accepted for compact only (rendering.md, "Compact").
    // Learn's row is always there (rendering.md, "Learn"), the same for a player still
    // learning.
    Allowed { under: "the iPad's smallest window", what: "home", wrong: " 6 taps under 88 dp;" },
    Allowed { under: "the iPad's smallest window", what: "home, still learning", wrong: " 6 taps under 88 dp;" },
    // Its game bar's three tiles are 72 x 64 dp, the same acceptance.
    Allowed { under: "the iPad's smallest window", what: "the game", wrong: " 3 taps under 88 dp;" },
];

var heading: u8[..160] = []; // what the lines print under now
var failures = 0;           // lines wrong and not allowed

fn head(line: const u8[:]) {
    heading.clear();
    heading.append(line);
    print(line);
}

// Counts the line `what` wrong with `wrong` unless ALLOWED holds it.
fn check(what: const u8[:], wrong: const u8[:]) {
    guard wrong.len > 0 else { return; }
    for a in ALLOWED { if starts_with(heading[..], a.under) && what == a.what && wrong == a.wrong { return; } }
    failures++;
}

fn overlaps(a: float4, b: float4) -> bool {
    let e: f32 = 0.5;           // px: tiles that only touch don't overlap
    return a.x + e < b.x + b.z && b.x + e < a.x + a.z && a.y + e < b.y + b.w && b.y + e < a.y + a.w;
}

// Whether r lies inside a, a rect.
fn inside(r: float4, a: float4) -> bool {
    return r.x >= a.x - 0.5 && r.y >= a.y - 0.5 && r.x + r.z <= a.x + a.z + 0.5 && r.y + r.w <= a.y + a.w + 0.5;
}

fn whole(x: f32) -> i64 { floor(x + 0.5) as i64 }

// The style of the n-th tile the last frame declared, as drive::rect counts them.
fn style(g: gui::Gui&, n: i64) -> f32 {
    var k = 0;
    for q in g.quads {
        guard q.look.x == gui::BUTTON else { continue; }
        if k == n { return q.extra.y; }
        k++;
    }
    return -1.0;
}

// Whether the n-th tile is in a scrolling list (gui::scroll_begin), drawn only inside its
// view: the rows past its foot are reached by scrolling.
fn listed(g: gui::Gui&, n: i64) -> bool {
    var k = 0;
    for q in g.quads {
        guard q.look.x == gui::BUTTON else { continue; }
        if k == n { return q.extra.z >= gui::CLIP; }
        k++;
    }
    return false;
}

// The part of the n-th tile that shows: in a scrolling list, only what lies in its view
// (the last list declared); a row scrolled under the setup's play is hidden there.
fn seen(g: gui::Gui&, n: i64) -> float4 {
    let r = drive::rect(g, n);
    guard listed(g, n) else { return r; }
    let v = g.scroll.view;
    let x = max(r.x, v.x);
    let y = max(r.y, v.y);
    let w = min(r.x + r.z, v.x + v.z) - x;
    let h = min(r.y + r.w, v.y + v.w) - y;
    return if w > 0.0 && h > 0.0 { float4 { x, y, w, h } } else { float4 { 0.0, 0.0, 0.0, 0.0 } };
}

// The tap round tile r: the smallest control the keys' focus was offered whose rect
// holds r, else r itself. A thin tile may have a tap a tap tall round it (the replay's
// line for the best move on a phone, 44 dp, its tap 88).
fn tap_of(g: gui::Gui&, r: float4) -> float4 {
    var best = r;
    var found = false;
    for s in g.spots {
        let q = s.rect;
        guard q.x <= r.x + 0.5 && q.y <= r.y + 0.5 && q.x + q.z >= r.x + r.z - 0.5 && q.y + q.w >= r.y + r.w - 0.5 else { continue; }
        if !found || q.z * q.w < best.z * best.w { best = q; }
        found = true;
    }
    return best;
}

// What the last frame declared on screen `what`: its tiles, the smallest tap across and
// down, the board, and anything out of place. `board_shows` when the screen has a board,
// `card` when the win's card sits on it.
fn report(what: const u8[:], g: gui::Gui&, sh: shell::Shell&, board_shows: bool, card: bool, answers: i64 = 2) {
    let w = drive::size.x;
    let h = drive::size.y;
    let u = gui::scale_of(w, h);
    let safe = gui::safe(g, w, h);
    let n = drive::tiles(g);
    var line = str("  ", what, ": ", n, " tiles");
    var narrow: f32     = 1.0e9;
    var low:    f32     = 1.0e9;
    var wrong:  u8[>..] = [];
    let b = float4 { sh.out.layout.board.x, sh.out.layout.board.y, sh.out.layout.board.z, sh.out.layout.board.z };
    var small = 0;
    for i in n {
        let r = drive::rect(g, i);
        let tap = style(g, i) < gui::CLOCK_RUN || style(g, i) > gui::CLOCK_WARN;
        let t = tap_of(g, r);
        if tap {
            narrow = min(narrow, t.z);
            low = min(low, t.w);
        }
        // A list's rows past the safe area's foot scroll into it (the puzzles' library).
        let below = listed(g, i) && r.y >= safe.y && r.x >= safe.x && r.x + r.z <= safe.x + safe.z;
        if !inside(r, safe) && !below { format(wrong, " tile ", i, " off the safe area;"); }
        // Settings' language list's rows, the last two, lie over the list's tiles, as it does.
        let popup = sh.prefs.languages_open && i >= n - 2;
        for j in i {
            if overlaps(seen(g, i), seen(g, j)) && !(popup && j < n - 2) {
                format(wrong, " tiles ", j, " and ", i, " overlap;");
            }
        }
        if board_shows && b.z > 0.0 && overlaps(r, b) && !(card && i >= n - answers) { format(wrong, " tile ", i, " on the board;"); }
        if tap && (t.z < gui::TAP * u - 0.5 || t.w < gui::TAP * u - 0.5) { small++; }
    }
    if small > 0 { format(wrong, " ", small, " taps under 88 dp;"); }
    if drive::verbose { format(line, ", smallest ", whole(narrow / u), " x ", whole(low / u), " dp"); }
    if board_shows {
        if drive::verbose { format(line, ", board ", whole(b.z / u), " dp"); }
        else { line.append(if b.z > 0.0 { ", a board" } else { ", no board" }); }
        if b.z > 0.0 && !inside(b, safe) { wrong.append(" the board off the safe area;"); }
    }
    if card {
        // The card's buttons (two, or `answers`), on the board.
        let back = drive::rect(g, n - answers);
        if drive::verbose { format(line, ", card buttons ", whole(back.z / u), " x ", whole(back.w / u), " dp"); }
        if !inside(back, b) { wrong.append(" the card off the board;"); }
    }
    line.append(if wrong.len > 0 { ";" } else { ", all in place" });
    line.append(wrong);
    print(line);
    check(what, wrong[..]);
}

// Home's chip (the last tile but one), with no name and with twelve characters, mirrors
// the way out (the last tile): its top level with the X's, and as far from the left of
// the board's side of the screen as the X is from the screen's right (the safe area's
// left in portrait, the column's right edge in landscape: the first glass the frame
// declares); off the column, the way out, and the board (home::player_spot).
fn chip(g: gui::Gui&, sh: shell::Shell&) {
    let u = g.scale;
    let safe = gui::safe(g, drive::size.x, drive::size.y);
    for named in [false, true] {
        sh.prefs.name.clear();
        if named { sh.prefs.name.append("Wwwwwwwwwwww"); }
        at_rest(sh, g);
        let n = drive::tiles(g);
        let c = drive::rect(g, n - 2);
        let way = drive::rect(g, n - 1);
        var col = float4 { 0.0, 0.0, 0.0, 0.0 };
        for q in g.quads { if q.look.x == gui::GLASS { col = q.rect; break; } }
        let b = sh.out.layout.board;
        let sq = float4 { b.x, b.y, b.z, b.z };
        var line = str("  home's chip", if named { ", named" } else { "" }, ":");
        if drive::verbose { format(line, " ", whole(c.z / u), " dp wide, board ", whole(b.z / u), " dp"); }
        var wrong: u8[>..] = [];
        if overlaps(c, col) { wrong.append(" on the column;"); }
        if overlaps(c, way) { wrong.append(" on the way out;"); }
        if b.z > 0.0 && overlaps(c, sq) { wrong.append(" on the board;"); }
        let landscape = drive::size.x >= drive::size.y;
        let side = if landscape { col.x + col.z } else { safe.x };
        let inset = safe.x + safe.z - (way.x + way.z);
        if abs(c.y - way.y) > 0.5 { wrong.append(" not level with the X;"); }
        if abs(c.x - side - inset) > 0.5 { wrong.append(" not mirroring the X;"); }
        if b.z > 0.0 && b.x + 0.5 < side { wrong.append(" the board not on its side;"); }
        // The name's glass pill: inside the chip's tap, none without a name or where the
        // chip is round, its badge alone, for want of room (home::player_spot).
        let round = c.z < gui::TAP * u + 0.5;
        if named && round { line.append(if drive::verbose { ", round" } else { " round" }); }
        var pills = 0;
        for q in g.quads {
            guard q.look.x == gui::GLASS && q.rect.z < c.z else { continue; }
            pills++;
            if q.rect.x < c.x || q.rect.x + q.rect.z > c.x + c.z { wrong.append(" the pill outside the chip;"); }
        }
        if pills != (if named && !round { 1 } else { 0 }) { wrong.append(" the pill wrong;"); }
        let comma = drive::verbose || (named && round);
        line.append(if wrong.len > 0 { ";" } else if comma { ", mirroring the X on the board's side, off the column and the board" }
                    else { " mirroring the X on the board's side, off the column and the board" });
        line.append(wrong);
        print(line);
        check(if named { "home's chip, named" } else { "home's chip" }, wrong[..]);
    }
    sh.prefs.name.clear();
}

// A puzzle's turn piece, the side to move as the game's: its size in dp, over the goal's
// icon or beside it, inside the safe area and the play's panel (the last glass), and clear
// of every tile, icon, and word the frame declared.
fn turn_piece(g: gui::Gui&, sh: shell::Shell&) {
    let u = g.scale;
    guard sh.out.ui_pieces.len == 1 else {
        print("  the turn piece: ", sh.out.ui_pieces.len, " pieces over the UI");
        failures++;
        return;
    }
    let p = sh.out.ui_pieces[0];
    let r = p.at.z;
    let disc = float4 { p.at.x - r, p.at.y - r, 2.0 * r, 2.0 * r };
    var panel = float4 { 0.0, 0.0, 0.0, 0.0 };
    var goal = float4 { 0.0, 0.0, 0.0, 0.0 };
    var wrong: u8[>..] = [];
    for q in g.quads {
        if q.look.x == gui::GLASS { panel = q.rect; }
        if q.look.x == gui::ICON && (q.look.z == gui::TARGET || q.look.z == gui::CROWN || q.look.z == gui::SHIELD) {
            goal = q.rect;
        }
        let kind = q.look.x;
        if (kind == gui::BUTTON || kind == gui::ICON || kind == gui::TEXT) && overlaps(disc, q.rect) {
            format(wrong, " on a ", if kind == gui::BUTTON { "tile" } else if kind == gui::ICON { "icon" } else { "word" }, ";");
        }
    }
    if !inside(disc, gui::safe(g, drive::size.x, drive::size.y)) { wrong.append(" off the safe area;"); }
    if !inside(disc, panel) { wrong.append(" off the panel;"); }
    let where = if disc.y + disc.w <= goal.y + 0.5 { "over" } else { "beside" };
    var size: u8[..16] = [];
    if drive::verbose { format(size, whole(2.0 * r / u), " dp, "); }
    print("  the turn piece: ", size[..], where, " the goal's icon, side ", p.look.x, ", ring ",
          p.ring.y, if wrong.len > 0 { ";" } else { ", in place" }, wrong);
    check("the turn piece", wrong[..]);
}

// A shell showing `screen` at rest, home's column showing `setup`.
fn showing(screen: i64, setup: i64) -> shell::Shell {
    var sh = shell::new(rules::INTERNATIONAL);
    sh.screen = screen;
    sh.setup = setup;
    return sh;
}

fn at_rest(sh: shell::Shell&, g: gui::Gui&) {
    drive::idle(sh, g, 0.0);
    drive::idle(sh, g, 1.0);
}

fn screens(g: gui::Gui&) {
    var home = showing(shell::HOME, home::NO_SETUP);
    at_rest(home, g);
    report("home", g, home, true, false);
    chip(g, home);
    // Home's fullest menu: a game kept, and Learn lit after New game (shell::resume).
    var learning = showing(shell::HOME, home::NO_SETUP);
    learning.prefs.first_start_done = true;
    learning.unset = false;
    at_rest(learning, g);
    report("home, still learning", g, learning, true, false);
    // How to play at its second step, back a step on beside or over next.
    var lesson = showing(shell::HOME, home::NO_SETUP);
    lesson.prefs.learned[lesson.prefs.variant] = 1;
    shell::open_how_to_play(lesson, shell::HOME, 0.0);
    at_rest(lesson, g);
    report("how to play", g, lesson, true, false);
    var learn = showing(shell::LEARN, home::NO_SETUP);
    at_rest(learn, g);
    report("learn", g, learn, false, false);
    // A First steps level with stars and rocks, its set's men listed.
    var steps = showing(shell::HOME, home::NO_SETUP);
    shell::open_first_steps(steps, first_steps::WALK, 0.0);
    first_steps::open(steps.first, first_steps::WALK, 3, steps.prefs.variant);
    at_rest(steps, g);
    report("first steps", g, steps, true, false);
    var friend = showing(shell::HOME, home::NEW_GAME);
    friend.prefs.friend = true;
    at_rest(friend, g);
    report("a friend's setup", g, friend, true, false);
    var computer = showing(shell::HOME, home::NEW_GAME);
    at_rest(computer, g);
    report("the computer's setup", g, computer, true, false);
    var plain = showing(shell::GAME, home::NO_SETUP);
    at_rest(plain, g);
    report("the game", g, plain, true, false);
    var clocked = showing(shell::GAME, home::NO_SETUP);
    game::start(clocked.game, rules::RUSSIAN, clock::RAPID, -1, game::MEDIUM, 50, 0);
    at_rest(clocked, g);
    report("the game on the clock", g, clocked, true, false);
    taken(g);
    var settings = showing(shell::SETTINGS, home::NO_SETUP);
    at_rest(settings, g);
    report("settings", g, settings, true, false);
    var picker = showing(shell::PICKER, home::NO_SETUP);
    at_rest(picker, g);
    report("the puzzles", g, picker, false, false);
    // Learn's page, three levels of four, and Shots', the longest: two levels of ten.
    for t in [puzzles::LEARN, puzzles::SHOTS] {
        var page = showing(shell::PICKER, home::NO_SETUP);
        page.theme = t;
        at_rest(page, g);
        report(if t == puzzles::LEARN { "the puzzles' Learn" } else { "the puzzles' Shots" }, g, page, false, false);
    }
    var one = showing(shell::PUZZLE, home::NO_SETUP);
    puzzle::open(one.puzzle, 0);
    at_rest(one, g);
    report("a puzzle", g, one, true, false);
    turn_piece(g, one);
    // A past game replayed, at its 31st move.
    var replayed = showing(shell::REPLAY, home::NO_SETUP);
    let line = drive::past_line(rules::INTERNATIONAL, 90, 1762826400);
    let gone, read = history::parse_game(line[..]);
    replay::open(replayed.past.replay, gone, line[..]);
    replay::go(replayed.past.replay, 31, 0.0);
    at_rest(replayed, g);
    report("a replay", g, replayed, true, false);
    play_here(g, replayed);
    no_count(g, replayed);
    // Play from here at that move: the game played on from it.
    shell::play_from_here(replayed, 0.0);
    at_rest(replayed, g);
    report("a game from a replay", g, replayed, true, false);
    // The results: the draughts, the rating's panel, and twelve games in the list.
    let file = if is_dir("build") { "build/sizes-history.txt" } else { "sizes-history.txt" };
    var games: u8[>..] = [];
    for i in 12 { games.append(drive::past_line(rules::INTERNATIONAL, 20 + 2 * i, 1762826400 + i * 3600)); games.push('\n'); }
    write_file(file, games);
    var results = showing(shell::RESULTS, home::NO_SETUP);
    results.history_file.append(file);
    at_rest(results, g);
    report("the results", g, results, false, false);
    games_rows(g);
    // Black to move with no move left: white has won, and the card comes at once.
    var won = showing(shell::GAME, home::NO_SETUP);
    won.game = game::new(rules::RUSSIAN);
    let p, ok = rules::parse_fen("B:Wg1:Bh2", rules::RUSSIAN);
    assert(ok);
    board::set(won.game.b, p);
    won.game.turn = won.game.b.pos.side;
    drive::idle(won, g, 0.0);
    drive::idle(won, g, 3.0);
    report("the win", g, won, true, true);
    // A kings' ending against the computer: the draw tile with start over; the computer's
    // refusal, its own offer, and start over's give-up card in the middle; then the win's
    // card after giving up.
    var kings = showing(shell::GAME, home::NO_SETUP);
    kings.game = game::new(rules::RUSSIAN);
    kings.game.computer = rules::BLACK;
    let q, fine = rules::parse_fen("W:WKc1,Ke1:BKh8,Ka7", rules::RUSSIAN);
    assert(fine);
    board::set(kings.game.b, q);
    kings.game.turn = kings.game.b.pos.side;
    at_rest(kings, g);
    report("the draw tile", g, kings, true, false);
    for c in [game::REFUSED_CARD, game::OFFER_CARD, game::GIVE_UP_CARD] {
        game::show_card(kings.game, c);
        at_rest(kings, g);
        report(if c == game::REFUSED_CARD { "the refusal's card" } else if c == game::OFFER_CARD { "the computer's offer" }
               else { "the give-up card" }, g, kings, true, true, if c == game::REFUSED_CARD { 1 } else { 2 });
    }
    kings.game.card = game::NO_CARD;
    kings.game.ended_by = game::BY_GIVING_UP;
    drive::idle(kings, g, 0.0);
    drive::idle(kings, g, 3.0);
    report("given up", g, kings, true, true);
    // A friend's game's draw tile, "Draw", in portrait with the bar's fourth tile.
    var friend = showing(shell::GAME, home::NO_SETUP);
    friend.game = game::new(rules::RUSSIAN);
    board::set(friend.game.b, q);
    friend.game.turn = friend.game.b.pos.side;
    at_rest(friend, g);
    report("a friend's draw tile", g, friend, true, false);
}

// Whether the tile in r has its icon over its word (stacked) rather than beside it.
fn stacked(g: gui::Gui&, r: float4) -> bool {
    var icon = float4 { 0.0, 0.0, 0.0, 0.0 };
    var word = float4 { 0.0, 0.0, 0.0, 0.0 };
    for q in g.quads {
        guard inside(q.rect, r) else { continue; }
        if q.look.x == gui::ICON { icon = q.rect; }
        if q.look.x == gui::TEXT { word = q.rect; }
    }
    return word.y >= icon.y + icon.w - 0.5;
}

// The results' rows, which are taps on the list's glass rather than tiles: how many show,
// each inside the safe area across and starting inside it (the list clips the last), and
// each a tap at least.
fn games_rows(g: gui::Gui&) {
    let u = g.scale;
    let safe = gui::safe(g, drive::size.x, drive::size.y);
    var n = 0;
    var wrong: u8[>..] = [];
    for sp in g.spots {
        guard sp.id >= results::ROW_ID && sp.id < results::IDS_END else { continue; }
        n++;
        let r = sp.rect;
        if r.x < safe.x - 0.5 || r.x + r.z > safe.x + safe.z + 0.5 || r.y < safe.y - 0.5 || r.y >= safe.y + safe.w {
            format(wrong, " row ", n, " off the safe area;");
        }
        if r.w < gui::tap_size() * u - 0.5 { format(wrong, " row ", n, " under a tap;"); }
    }
    if n == 0 { wrong.append(" none;"); }
    print("  the results' rows: ", n, if wrong.len > 0 { ";" } else { ", in place" }, wrong);
    check("the results' rows", wrong[..]);
}

// The replay's head: back and play from here, their sizes, whether the title shows
// between them, and whether both stack their icon over their word. Both in the head, a
// tap at least each, as tall, level, apart, the same way.
fn play_here(g: gui::Gui&, sh: shell::Shell&) {
    let u = g.scale;
    var play = float4 { 0.0, 0.0, 0.0, 0.0 };
    var back = float4 { 0.0, 0.0, 0.0, 0.0 };
    for sp in g.spots {
        if sp.id == replay::PLAY_ID { play = sp.rect; }
        if sp.id == replay::BACK_ID { back = sp.rect; }
    }
    var titled = false;
    for q in g.quads { if q.look.x == gui::TEXT && q.rect.y >= back.y && q.rect.y < back.y + back.w && q.rect.x > back.x + back.z && q.rect.x < play.x { titled = true; } }
    let up = stacked(g, play);
    var wrong: u8[>..] = [];
    if play.z <= 0.0 { wrong.append(" none;"); }
    if abs(play.y - back.y) > 0.5 { wrong.append(" not in the head;"); }
    if min(min(play.z, play.w), min(back.z, back.w)) < gui::tap_size() * u - 0.5 { wrong.append(" under a tap;"); }
    if abs(play.w - back.w) > 0.5 { wrong.append(" not as tall as back;"); }
    if overlaps(play, back) { wrong.append(" on back;"); }
    if up != stacked(g, back) { wrong.append(" not the same way as back;"); }
    if drive::verbose {
        print("  play from here: ", whole(play.z / u), " x ", whole(play.w / u), " dp, back ", whole(back.z / u), " x ",
              whole(back.w / u), ", ", whole((play.x - back.x - back.z) / u), " dp apart",
              if titled { ", the title between" } else { ", no title" }, if up { ", both stacked" } else { "" },
              if wrong.len > 0 { ";" } else { "" }, wrong);
    } else {
        print("  play from here: beside back", if titled { ", the title between" } else { ", no title" },
              if up { ", both stacked" } else { "" }, if wrong.len > 0 { ";" } else { ", in place" }, wrong);
    }
    check("play from here", wrong[..]);
}

// The replay's line saying a game from there doesn't count: its size in dp and whether
// it says why; inside the safe area, right over the board and as wide, and clear
// of every tile and every icon and word not its own.
fn no_count(g: gui::Gui&, sh: shell::Shell&) {
    let u = g.scale;
    let safe = gui::safe(g, drive::size.x, drive::size.y);
    let note = sh.past.replay.note;
    let l = sh.out.layout.board;
    let b = float4 { l.x, l.y, l.z, l.z };
    var wrong: u8[>..] = [];
    if note.z <= 0.0 { wrong.append(" none;"); }
    if !inside(note, safe) { wrong.append(" off the safe area;"); }
    let over = abs(note.y + note.w - b.y) < 0.5;
    if !over || abs(note.x - b.x) > 0.5 || abs(note.z - b.z) > 0.5 { wrong.append(" not over the board;"); }
    if overlaps(note, b) { wrong.append(" on the board;"); }
    for i in drive::tiles(g) { if overlaps(note, drive::rect(g, i)) { wrong.append(" on a tile;"); break; } }
    var words = 0;
    for q in g.quads {
        let kind = q.look.x;
        guard kind == gui::ICON || kind == gui::TEXT else { continue; }
        if inside(q.rect, note) { words++; continue; }
        if overlaps(note, q.rect) { wrong.append(" on an icon or a word;"); break; }
    }
    if words == 0 { wrong.append(" no words;"); }
    var size: u8[..32] = [];
    if drive::verbose { format(size, ": ", whole(note.z / u), " x ", whole(note.w / u), " dp"); }
    print("  the line over the board", if sh.past.replay.why { ", why" } else { ", short" }, size[..],
          if wrong.len > 0 { ";" } else { ", in place" }, wrong);
    check("the line", wrong[..]);
}

// What each side has taken late in a game, 14 white men and a white king and 12 black
// men, on the game screen flat and 3D: how many pieces show and how many are
// kings, each inside the safe area and clear of every tile, camera button, and the
// board; then whether the flat screen's panels are the 3D screen's.
fn taken(g: gui::Gui&) {
    let w = drive::size.x;
    let h = drive::size.y;
    let u = gui::scale_of(w, h);
    let safe = gui::safe(g, w, h);
    var line = str("  taken late in a game:");
    for raised in [false, true] {
        var sh = showing(shell::GAME, home::NO_SETUP);
        if raised {
            sh.prefs.board = settings::RAISED;
            shell::apply_prefs(sh);
        }
        let gm .= sh.game;
        gm.taken = panel::Taken { men: [14, 12], kings: [1, 0] };
        gm.taken_len = gm.b.rec.history.len;
        gm.taken_pos = gm.b.pos;
        at_rest(sh, g);
        let b = float4 { sh.out.layout.board.x, sh.out.layout.board.y, sh.out.layout.board.z, sh.out.layout.board.z };
        var wrong: u8[>..] = [];
        var count = 0;
        var kings = 0;
        for p in sh.out.ui_pieces {
            guard p.at.z < 0.5 * panel::TAKEN_D * u + 0.5 else { continue; }
            count++;
            if p.look.y == board::CROWN { kings++; }
            let r = float4 { p.at.x - p.at.z, p.at.y - p.at.z, 2.0 * p.at.z, 2.0 * p.at.z };
            if !inside(r, safe) { wrong.append(" off the safe area;"); break; }
            var hit = false;
            for i in drive::tiles(g) { if overlaps(r, drive::rect(g, i)) { hit = true; } }
            for q, n in g.quads { if drive::camera_disc(g, n) && overlaps(r, q.rect) { hit = true; } }
            if hit { wrong.append(" on a tile;"); break; }
            let on = if raised { view3d::touches(sh.out.view, r, 0.0) } else { overlaps(r, b) };
            if on { wrong.append(" on the board;"); break; }
        }
        format(line, if raised { "; 3D " } else { " flat " }, count, " pieces, ", kings, " a king");
        line.append(if wrong.len == 0 { ", in place" } else { "" });
        line.append(wrong);
        check(if raised { "taken, 3D" } else { "taken, flat" }, wrong[..]);
    }
    let n = 10;
    let fl = panel::layout_in(safe, n, u, true, true);
    let c3 = panel::corners_in(safe, n, u, panel::PITCH_PORTRAIT, true, true);
    // In portrait the bar and the play sit round boards of different heights: their sizes.
    let wide = panel::columns(fl);
    let alike = if wide { same(fl.left, c3.left) && same(fl.right, c3.right) }
                else { same(sized(fl.left), sized(c3.left)) && same(sized(fl.right), sized(c3.right)) };
    if alike { line.append("; the panels the 3D screen's"); }
    else if !drive::verbose { line.append("; the panels apart from the 3D screen's"); }
    else {
        format(line, "; the panels ", whole(fl.left.z / u), " x ", whole(fl.left.w / u), " and ", whole(fl.right.z / u), " x ",
               whole(fl.right.w / u), " dp, the 3D screen's ", whole(c3.left.z / u), " x ", whole(c3.left.w / u), " and ",
               whole(c3.right.z / u), " x ", whole(c3.right.w / u));
    }
    // A flat puzzle's corner panels in landscape: its left the game's, its play panel
    // where the game's is, only as tall as what it holds.
    if wide {
        let pz = panel::puzzle_in(safe, n, u);
        let at = same(pz.left, fl.left)
                 && same(float4 { pz.right.x, pz.right.y, pz.right.z, 0.0 }, float4 { fl.right.x, fl.right.y, fl.right.z, 0.0 });
        format(line, "; a puzzle's panels ", if at { "the game's" } else { "apart from the game's" });
        if drive::verbose { format(line, ", its play ", whole(pz.right.w / u), " dp tall"); }
        check("a puzzle's panels", if at { "" } else { "apart from the game's" });
    }
    print(line);
}

fn sized(r: float4) -> float4 { float4 { 0.0, 0.0, r.z, r.w } }

fn same(a: float4, b: float4) -> bool {
    return abs(a.x - b.x) < 0.5 && abs(a.y - b.y) < 0.5 && abs(a.z - b.z) < 0.5 && abs(a.w - b.w) < 0.5;
}

// The 11" iPad's smallest window, 374 x 484 pt at 2 px a point with the
// density floor, a 499 x 645 dp compact layout: settings' list, a season's tile, how far
// it scrolls, and the preview over it.
fn small_window(g: gui::Gui&) {
    drive::size = float2 { 748.0, 968.0 };
    gui::display_scale = 2.0;
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    let u = g.scale;
    var settings = showing(shell::SETTINGS, home::NO_SETUP);
    at_rest(settings, g);
    // Back, the language, the background's two, then the theme's five.
    let season = drive::rect(g, 4);
    if drive::verbose {
        print("the iPad's smallest window, ", whole(drive::size.x / u), " x ", whole(drive::size.y / u), " dp: settings' ",
              drive::tiles(g), " tiles, a season ", whole(season.z / u), " x ", whole(season.w / u), " dp, the list scrolling ",
              whole(g.scroll.max / u), " dp in a view ", whole(g.scroll.view.w / u), " dp tall, the preview ",
              whole(settings.out.layout.board.z / u), " dp");
    } else {
        print("the iPad's smallest window: settings' ", drive::tiles(g), " tiles, the list ",
              if g.scroll.max > 0.0 { "scrolling" } else { "still" }, ", ",
              if settings.out.layout.board.z > 0.0 { "a preview" } else { "no preview" });
    }
    head("the iPad's smallest window, home:");
    var home = showing(shell::HOME, home::NO_SETUP);
    at_rest(home, g);
    report("home", g, home, true, false);
    var learning = showing(shell::HOME, home::NO_SETUP);
    learning.prefs.first_start_done = true;
    learning.unset = false;
    at_rest(learning, g);
    report("home, still learning", g, learning, true, false);
    // The setup, too short for its column: its choices scroll between the head and play.
    var setup = showing(shell::HOME, home::NEW_GAME);
    at_rest(setup, g);
    report("the setup", g, setup, true, false);
    if drive::verbose { print("  the setup's choices scroll ", whole(g.scroll.max / u), " dp"); }
    else { print("  the setup's choices ", if g.scroll.max > 0.0 { "scroll" } else { "don't scroll" }); }
    head("the iPad's smallest window, the game:");
    var plain = showing(shell::GAME, home::NO_SETUP);
    at_rest(plain, g);
    report("the game", g, plain, true, false);
    taken(g);
    gui::display_scale = 0.0;
}

// The game's hand-over from portrait to landscape as a window widens at 800 dp tall
// (panel::landscape): landscape once its flat board takes 2/3 of the height less the
// margins, about 981 dp across; the 3D board takes the same choice. Each width's layout
// and its flat and 3D boards in dp.
fn handover() {
    for w in [892.0, 960.0, 980.0, 1000.0, 1066.0] {
        let area = float4 { 0.0, 0.0, w as f32, 800.0 };
        let fl = panel::layout_in(area, 10, 1.0);
        let c3 = panel::corners_in(area, 10, 1.0);
        let wide = panel::columns(fl);
        let wide3 = panel::columns(c3);
        if drive::verbose {
            print("the game at ", whole(w as f32), " x 800 dp: ", if wide { "landscape" } else { "portrait" }, ", board ",
                  whole(fl.board.board.z), " dp; 3D ", if wide3 { "landscape" } else { "portrait" }, ", ", whole(c3.view.rect.z),
                  " x ", whole(c3.view.rect.w), " dp");
        } else {
            print("the game at ", whole(w as f32), " x 800 dp: ", if wide { "landscape" } else { "portrait" }, "; 3D ",
                  if wide3 { "landscape" } else { "portrait" });
        }
    }
}

// On a phone at 480 dp: settings' language button, after back, opens the list of the
// languages over the screen, a row each after the screen's tiles, and the puzzles' Learn
// row opens Learn's page.
fn tabs(g: gui::Gui&) {
    var settings = showing(shell::SETTINGS, home::NO_SETUP);
    at_rest(settings, g);
    let shut = drive::tiles(g);
    drive::tap(settings, g, drive::tile(g, 1), 2.0);
    drive::idle(settings, g, 2.1);
    print("settings' language list: open ", settings.prefs.languages_open, ", tiles ", shut, " then ", drive::tiles(g),
          ", changed ", settings.changed);
    report("settings, the language list open", g, settings, true, false);
    var picker = showing(shell::PICKER, home::NO_SETUP);
    at_rest(picker, g);
    let rows = drive::tiles(g);
    drive::tap(picker, g, drive::tile(g, drive::THEME_ROW), 2.0);
    drive::idle(picker, g, 2.1);
    print("the puzzles' first theme row (Captures): theme ", picker.theme, ", tiles ", rows, " then ", drive::tiles(g));
}

fn main() {
    puzzles::load();
    var g = gui::Gui {};
    let sizes = [float2 { 2208.0, 1768.0 }, float2 { 1768.0, 2208.0 }, float2 { 2048.0, 1536.0 },
                 float2 { 1536.0, 2048.0 }, float2 { 2400.0, 1080.0 }, float2 { 1080.0, 2400.0 }];
    let names = ["a foldable, landscape", "a foldable, portrait", "4:3, landscape", "4:3, portrait",
                 "a 20:9 phone, landscape", "a 20:9 phone, portrait"];
    // A phone's layout at fewer dp: the 20:9 phone at 540 and 480 dp, a 9:16 one at 480.
    let phones = [float2 { 2400.0, 1080.0 }, float2 { 1080.0, 2400.0 }, float2 { 1920.0, 1080.0 },
                  float2 { 1080.0, 1920.0 }];
    let phone_names = ["a 20:9 phone, landscape", "a 20:9 phone, portrait", "a 9:16 phone, landscape",
                       "a 9:16 phone, portrait"];
    for lang in [strings::EN, strings::ET] {
        strings::use(lang);
        print(strings::LANGUAGES[lang], ":");
        gui::short_dp = 800.0;
        for size, i in sizes {
            drive::size = size;
            g.scale = gui::scale_of(size.x, size.y);
            gui::test_faces(g);
            head(str(names[i], ", ", size.x as i64, " x ", size.y as i64, ":"));
            screens(g);
        }
        for dp in [540.0, 480.0] {
            gui::short_dp = dp as f32;
            for size, i in phones {
                guard i < 2 || dp < 500.0 else { continue; }
                drive::size = size;
                g.scale = gui::scale_of(size.x, size.y);
                gui::test_faces(g);
                head(str(phone_names[i], ", ", size.x as i64, " x ", size.y as i64, " at ", dp as i64, " dp:"));
                screens(g);
            }
        }
    }
    // The Pixel 7a's insets in pixels, 118 for the camera and 84 for the gesture bar (the
    // swipe-down strip at the top is left to taps, patches/SDL/0002): portrait, landscape
    // with the camera at the left, and at the right.
    for lang in [strings::EN, strings::ET] {
        strings::use(lang);
        print(strings::LANGUAGES[lang], ", with insets:");
        for dp in [540.0, 480.0] {
            gui::short_dp = dp as f32;
            for size, i in phones {
                guard i < 2 || dp < 500.0 else { continue; }
                drive::size = size;
                g.scale = gui::scale_of(size.x, size.y);
                gui::test_faces(g);
                // Both phones are 1080 px across, as the Pixel is.
                let cut: f32 = 118.0;
                let bar: f32 = 84.0;
                let sides = if size.x > size.y { 2 } else { 1 };
                for k in sides {
                    g.insets = if size.x < size.y { float4 { 0.0, cut, 0.0, bar } }
                               else if k == 0 { float4 { cut, 0.0, 0.0, bar } } else { float4 { 0.0, 0.0, cut, bar } };
                    let e = g.insets;
                    head(str(phone_names[i], ", ", size.x as i64, " x ", size.y as i64, " at ", dp as i64, " dp, insets ",
                             e.x as i64, ", ", e.y as i64, ", ", e.z as i64, ", ", e.w as i64, " px:"));
                    screens(g);
                }
            }
        }
    }
    // The Galaxy tablet's hidden navigation bar, 72 px (48 dp) at the bottom, in both
    // orientations: every tile inside the safe area, and settings declares its whole
    // list, its glass running on over the bar (as many tiles as with no inset).
    gui::short_dp = 800.0;
    for lang in [strings::EN, strings::ET] {
        strings::use(lang);
        print(strings::LANGUAGES[lang], ", the tablet with its navigation bar:");
        for size in [float2 { 1920.0, 1200.0 }, float2 { 1200.0, 1920.0 }] {
            drive::size = size;
            g.scale = gui::scale_of(size.x, size.y);
            gui::test_faces(g);
            g.insets = float4 { 0.0, 0.0, 0.0, 0.0 };
            var bare = showing(shell::SETTINGS, home::NO_SETUP);
            at_rest(bare, g);
            let both = drive::tiles(g);
            g.insets = float4 { 0.0, 0.0, 0.0, 72.0 };
            head(str(size.x as i64, " x ", size.y as i64, ", insets 0, 0, 0, 72 px:"));
            screens(g);
            var inset = showing(shell::SETTINGS, home::NO_SETUP);
            at_rest(inset, g);
            let shown = drive::tiles(g);
            print("  settings: ", shown, " tiles, ", both, " with no inset: ",
                  if shown == both { "the whole list" } else { "part of it" });
            if shown != both { failures++; }
        }
    }
    // The 13" and 11" iPad in landscape with the status bar and the home indicator, in
    // pixels at 2 a point (24 and 20 points): settings declares its whole list there too.
    for lang in [strings::EN, strings::ET] {
        strings::use(lang);
        print(strings::LANGUAGES[lang], ", the iPads in landscape with their bars:");
        for size in [float2 { 2752.0, 2064.0 }, float2 { 2420.0, 1668.0 }] {
            drive::size = size;
            g.scale = gui::scale_of(size.x, size.y);
            gui::test_faces(g);
            g.insets = float4 { 0.0, 0.0, 0.0, 0.0 };
            var bare = showing(shell::SETTINGS, home::NO_SETUP);
            at_rest(bare, g);
            let both = drive::tiles(g);
            g.insets = float4 { 0.0, 48.0, 0.0, 40.0 };
            head(str(size.x as i64, " x ", size.y as i64, ", insets 0, 48, 0, 40 px:"));
            screens(g);
            var inset = showing(shell::SETTINGS, home::NO_SETUP);
            at_rest(inset, g);
            let shown = drive::tiles(g);
            print("  settings: ", shown, " tiles, ", both, " with no inset: ",
                  if shown == both { "the whole list" } else { "part of it" });
            if shown != both { failures++; }
        }
    }
    g.insets = float4 { 0.0, 0.0, 0.0, 0.0 };
    strings::use(strings::EN);
    gui::short_dp = 480.0;
    drive::size = float2 { 1080.0, 2400.0 };
    g.scale = gui::scale_of(drive::size.x, drive::size.y);
    gui::test_faces(g);
    tabs(g);
    gui::short_dp = 800.0;
    small_window(g);
    handover();
    if failures > 0 {
        print(failures, " lines wrong and not allowed");
        exit(1);
    }
}
