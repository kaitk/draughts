// Every control pressed, headless: for a fresh player, one part of the way, one who has
// done everything, and four players, in each draughts, in portrait and landscape, every
// screen reached from home by pressing (a state only play reaches, a solved puzzle, a
// First steps level done, a game won, is seeded once its screen is reached), and on each,
// each control the frame offers (g.spots) pressed in turn from the same moment of the
// screen: tapped at its middle (held for a hold tile), or pressed with Enter where its
// middle is out of its list's view or the tap did nothing. A press that changes nothing
// a player could see (the screen, a card, the settings and progress, the players, the
// board, the screen's play, the scroll, the controls' layout, any quad, or what the frame
// tells the app) is a finding unless `allowed` says why it is meant to, so a row that
// does nothing in some state of progress, as Learn's Rules in action did once every
// puzzle had a star (fixed 2026-12-09), can't go unseen. Each screen's back (Escape,
// Android's back) is pressed too, and where it went printed. No press may crash. The
// summary is per state and screen over the three draughts and two sizes; each finding in
// full, with where it happened.
import std;
import vec;
import os;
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

let DAY = 20406;
let SETTLE = 0.8;           // seconds after a step of a walk for what it starts to land, past shell::DURATION
let AFTER = 2.6;            // seconds from a swept screen's rest to its look after a press: past a hold's 1.5 and a transition

// The states.
let FRESH = 0;
let PART = 1;
let FULL = 2;
let MANY = 3;
let STATES = 4;
let STATE_NAMES = ["fresh player", "part of the way", "everything done", "four players"];
let DRAUGHTS = [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN];
let SCREEN_NAMES = ["home", "game", "settings", "puzzles", "puzzle", "results", "replay", "how to play", "mini-games",
                    "learn", "first steps"];

// The views: a screen as a walk from home reaches it.
let V_HOME = 0;
let V_SETUP = 1;
let V_GAME = 2;
let V_CONTINUE = 3;
let V_SETTINGS = 4;
let V_LANGS = 5;
let V_ABOUT = 6;
let V_CARD = 7;
let V_SHEET = 8;
let V_NEW_SHEET = 9;
let V_ASK = 10;
let V_LIBRARY = 11;
let V_THEME = 12;           // themes 1..5: 12..16
let V_PUZZLE = 17;
let V_PRACTICE = 18;
let V_TODAY = 19;
let V_SOLVED = 20;
let V_MINIS = 21;
let V_MINI_SETUP = 22;      // the eight mini-games: 22..29
let V_MINI_GAME = 30;
let V_RESULTS = 31;
let V_REPLAY = 32;
let V_TRIAL = 33;
let V_LAST_GAME = 34;
let V_LEARN = 35;
let V_TUTORIAL = 36;
let V_TUTORIAL_END = 37;
let V_RULES = 38;
let V_RULES_SOLVED = 39;
let V_FIRST = 40;           // the three sets: 40..42
let V_FIRST_DONE = 43;      // each set's last level done: 43..45
let V_WON = 46;
let V_THEME_LAST = 47;      // a theme's last puzzle solved (seeded)
let V_PRACTICE_SOLVED = 48;
let V_TODAY_LAST = 49;      // today's last solved (seeded)
let V_RULES_LAST = 50;      // Rules in action's last solved (seeded)
let V_GAME_SETTINGS = 51;   // settings from the game
let VIEWS = 52;
let VIEW_NAMES = ["home", "home: new game's setup", "game (new, against the computer)", "game (continued)", "settings",
                  "settings: languages", "settings: about", "who's playing", "who's playing: the player's sheet",
                  "who's playing: a new player's sheet", "who's playing: do you know how to play", "puzzles: library",
                  "puzzles: captures", "puzzles: crowning", "puzzles: shots", "puzzles: king shots", "puzzles: safe move",
                  "puzzle (a theme's first)", "puzzle (practice)", "puzzle (today's first)", "puzzle, solved (seeded)",
                  "mini-games", "mini setup: race", "mini setup: king's chase", "mini setup: give-away", "mini setup: fewer men",
                  "mini setup: hare", "mini setup: mini draughts", "mini setup: catch", "mini setup: 8th", "mini-game (race)",
                  "results", "replay (results' first)", "game from a replay", "replay (home's last game)", "learn",
                  "how to play", "how to play: the end's card", "rules in action", "rules in action, solved (seeded)",
                  "first steps: walk", "first steps: king walk", "first steps: take them all",
                  "first steps: walk's last level done (seeded)", "first steps: king walk's last level done (seeded)",
                  "first steps: take them all's last level done (seeded)", "game won (seeded)",
                  "puzzle, a theme's last, solved (seeded)", "puzzle (practice), solved (seeded)",
                  "puzzle (today's last), solved (seeded)", "rules in action's last, solved (seeded)", "settings from the game"];

// The screen each view is on, to check the walk got there.
fn view_screen(v: i64) -> i64 {
    if v == V_HOME || v == V_SETUP || v == V_CARD || v == V_SHEET || v == V_NEW_SHEET || v == V_ASK { return shell::HOME; }
    if v >= V_MINI_SETUP && v < V_MINI_SETUP + game::MINIS { return shell::HOME; }
    if v == V_GAME || v == V_CONTINUE || v == V_MINI_GAME || v == V_TRIAL || v == V_WON { return shell::GAME; }
    if v == V_SETTINGS || v == V_LANGS || v == V_ABOUT { return shell::SETTINGS; }
    if v == V_LIBRARY || (v >= V_THEME && v < V_THEME + 5) { return shell::PICKER; }
    if v == V_PUZZLE || v == V_PRACTICE || v == V_TODAY || v == V_SOLVED || v == V_RULES || v == V_RULES_SOLVED { return shell::PUZZLE; }
    if v == V_THEME_LAST || v == V_PRACTICE_SOLVED || v == V_TODAY_LAST || v == V_RULES_LAST { return shell::PUZZLE; }
    if v == V_GAME_SETTINGS { return shell::SETTINGS; }
    if v == V_MINIS { return shell::MINIS; }
    if v == V_RESULTS { return shell::RESULTS; }
    if v == V_REPLAY || v == V_LAST_GAME { return shell::REPLAY; }
    if v == V_LEARN { return shell::LEARN; }
    if v == V_TUTORIAL || v == V_TUTORIAL_END { return shell::TUTORIAL; }
    return shell::FIRST_STEPS;
}

// The controls pressed with no change that are meant to do nothing, each with why: the
// reason, or "" for a finding. The summary counts them.
fn allowed(state: i64, id: i64, sh: shell::Shell&, g: gui::Gui&, s: gui::Spot) -> const u8[:] {
    // The board takes the keys' focus as one grid control; its taps are the board's,
    // tested in test/board and test/game, and a tap on its middle square may find no
    // piece of the side to move.
    if id == panel::BOARD_ID { return "the board: its taps are the board's, tested in test/board and test/game"; }
    // A choice tile lit as the one chosen (gui::CHOSEN): choosing it again keeps it.
    if chosen(g, s) { return "a choice already chosen, chosen again"; }
    // The replay's move it shows, tapped again.
    if id >= replay::MOVE_ID && id < replay::IDS_END && id - replay::MOVE_ID + 1 == sh.past.replay.ply {
        return "the move the replay shows, tapped again";
    }
    // The sheet's picture already chosen for the player.
    let w .= sh.player_card;
    if id >= player_card::PICTURE_IDS && id < player_card::PAGE_BACK_ID && id - player_card::PICTURE_IDS == w.picture {
        return "a sheet's picture already chosen, chosen again";
    }
    // Start over before any move (a puzzle, How to play, First steps, a game from a
    // replay): it plays the screen again from its start, where it already is.
    let b .= shell::board_on_screen(sh);
    if id == gui::PANEL_IDS + 2 && b.rec.history.len == 0 && b.steps.len == 0 {
        return "start over before any move: it starts again where it already is";
    }
    return "";
}

// Whether spot s is a choice tile drawn as chosen: its tile's quad in the CHOSEN style.
fn chosen(g: gui::Gui&, s: gui::Spot) -> bool {
    for q in g.quads {
        guard q.look.x == gui::BUTTON && q.rect == s.rect else { continue; }
        return q.extra.y == gui::CHOSEN;
    }
    return false;
}

// --- The pointer, frame by frame, with what each frame told the app gathered.

var size = float2 { 1280.0, 800.0 };
var t: f64 = 0.0;
fn tick() -> f64 {
    t += 0.1;
    return t;
}

// What frames told the app beyond the screen (Frame's quit, copy_about, typing and the
// keyboard, sounds), mixed over a press's frames.
var said: u64 = 0;

fn frame(sh: shell::Shell&, g: gui::Gui&, input: gui::Input, now: f64) {
    gui::begin(g, input, gui::scale_of(size.x, size.y), now);
    let out .= shell::frame(sh, g, size.x, size.y, now);
    drive::dropped(g);
    said = hmix(said, flag(out.quit));
    said = hmix(said, if out.copy_about { 2 } else { 0 });
    said = hmix(said, if out.typing { 3 } else { 0 });
    said = hmix(said, out.keyboard);
    said = hmix(said, out.sound_events.len);
}

let AWAY = float2 { -1.0, -1.0 };
fn idle(sh: shell::Shell&, g: gui::Gui&) { frame(sh, g, gui::Input { at: AWAY, .. }, tick()); }

// Frames until `end`.
fn settle_until(sh: shell::Shell&, g: gui::Gui&, end: f64) { while t < end - 0.01 { idle(sh, g); } }

fn settle(sh: shell::Shell&, g: gui::Gui&, seconds: f64) {
    let end = t + seconds;
    while t < end { idle(sh, g); }
}

fn tap_at(sh: shell::Shell&, g: gui::Gui&, p: float2) {
    frame(sh, g, gui::Input { at: p, down: true, pressed: true, .. }, tick());
    frame(sh, g, gui::Input { at: p, released: true, .. }, tick());
    idle(sh, g);
}

// Held at p for `seconds` (a hold tile), then let go.
fn hold_at(sh: shell::Shell&, g: gui::Gui&, p: float2, seconds: f64) {
    frame(sh, g, gui::Input { at: p, down: true, pressed: true, .. }, tick());
    let end = t + seconds;
    while t < end { frame(sh, g, gui::Input { at: p, down: true, .. }, tick()); }
    frame(sh, g, gui::Input { at: p, released: true, .. }, tick());
    idle(sh, g);
}

// Enter on control id: the focus put on it, as the arrows would, then let go after.
fn key_on(sh: shell::Shell&, g: gui::Gui&, id: i64) {
    g.focus = id;
    frame(sh, g, gui::Input { at: AWAY, confirm: true, held: true, .. }, tick());
    g.focus = 0;
    idle(sh, g);
    idle(sh, g);
}

fn spot_at(g: gui::Gui&, id: i64) -> i64 {
    for s, i in g.spots { if s.id == id { return i; } }
    return -1;
}

fn inside(p: float2, r: float4) -> bool { p.x >= r.x && p.y >= r.y && p.x < r.x + r.z && p.y < r.y + r.w }

// Whether a spot's middle is where a finger can tap it: on the screen, and in its list's
// view.
fn tappable(g: gui::Gui&, s: gui::Spot) -> bool {
    let m = drive::middle(s.rect);
    guard inside(m, float4 { 0.0, 0.0, size.x, size.y }) else { return false; }
    guard s.list != 0 else { return true; }
    return g.scroll.id == s.list && inside(m, g.scroll.view);
}

fn is_hold(id: i64) -> bool { id == player_card::AGAIN_ID || id == player_card::REMOVE_ID }

// Presses spot s the way a child would: a tap at its middle (held for a hold tile), or
// Enter where the middle can't be tapped. Returns whether it was Enter.
fn press(sh: shell::Shell&, g: gui::Gui&, s: gui::Spot, by_key: bool) {
    if by_key { key_on(sh, g, s.id); }
    else if is_hold(s.id) { hold_at(sh, g, drive::middle(s.rect), player_card::HOLD + 0.3); }
    else { tap_at(sh, g, drive::middle(s.rect)); }
}

// Walks one step: presses control id, which must be offered, and lets it land.
fn go(sh: shell::Shell&, g: gui::Gui&, id: i64) -> bool {
    let i = spot_at(g, id);
    guard i >= 0 else { return false; }
    let s = g.spots[i];
    press(sh, g, s, !tappable(g, s));
    settle(sh, g, SETTLE);
    return true;
}

// --- What a player could see, as hashes by kind.

fn flag(x: bool) -> i64 { if x { 1 } else { 0 } }

let KINDS = ["screen", "card", "settings", "players", "board", "play", "scroll", "layout", "quads", "app"];
let NKINDS = 10;
struct Print { h: u64[NKINDS] = [0; NKINDS] }

fn hmix(h: u64, v: i64) -> u64 { (h ^ (v as! u64)) * 1099511628211 }
fn hmixf(h: u64, f: f32) -> u64 { hmix(h, round(f * 8.0) as i64) }
fn hmixs(h: u64, s: const u8[:]) -> u64 {
    var x = h;
    for c in s { x = hmix(x, c); }
    return x;
}
fn hmixr(h: u64, r: float4) -> u64 { hmixf(hmixf(hmixf(hmixf(h, r.x), r.y), r.z), r.w) }
let SEED: u64 = 14695981039346656037;

fn snapshot(sh: shell::Shell&, g: gui::Gui&) -> Print {
    var p = Print {};
    var h = SEED;
    for v in [sh.screen, sh.setup, sh.theme, sh.puzzle_from, sh.lesson_from, sh.mini_from, sh.back, sh.from] { h = hmix(h, v); }
    p.h[0] = h;
    let w .= sh.player_card;
    h = SEED;
    for v in [w.state, flag(w.editing), w.target, w.picture, w.page, flag(w.typing),
              flag(sh.quitting), flag(sh.out.quit), flag(sh.prefs.languages_open),
              flag(sh.prefs.about_open)] { h = hmix(h, v); }
    h = hmixs(h, w.name[..]);
    p.h[1] = h;
    var text: u8[>..] = [];
    settings::write(sh.prefs, text);
    h = hmixs(SEED, text);
    for v in [sh.prefs.mini, sh.prefs.mini_side, sh.prefs.mini_rows, sh.prefs.language, sh.prefs.volume] { h = hmix(h, v); }
    p.h[2] = h;
    h = SEED;
    for pl in sh.players.list {
        h = hmix(hmix(h, pl.id), pl.picture);
        h = hmixs(h, pl.name[..]);
    }
    p.h[3] = hmix(h, sh.players.playing);
    let b .= shell::board_on_screen(sh);
    h = hmixs(SEED, rules::fen(b.pos));
    h = hmix(hmix(hmix(h, b.selected), b.steps.len), b.rec.history.len);
    let l = sh.out.layout;
    h = hmix(hmixr(h, l.board), flag(l.flip));
    h = hmixr(hmix(h, flag(sh.out.raised)), sh.out.view.rect);
    h = hmix(hmix(h, flag(rig::top(sh.game.cam))), flag(rig::zoomed(sh.game.cam)));
    p.h[4] = h;
    h = SEED;
    let ls .= sh.lesson;
    let r .= sh.first;
    let pl .= sh.puzzle;
    for v in [ls.step, ls.state, ls.played, r.set, r.level, r.state, pl.index, pl.daily, pl.state, pl.misses, pl.won, sh.practice,
              flag(sh.past.trial), flag(sh.past.from_home), sh.past.variant, replay::on_board(sh.past.replay),
              flag(game::ended(sh.game)), flag(sh.game.lookout_on), sh.game.computer, sh.game.mini,
              sh.game.b.hints, sh.game.hint_request_id, sh.game.hint_stage] { h = hmix(h, v); }
    p.h[5] = h;
    p.h[6] = hmixf(hmix(SEED, g.scroll.id), g.scroll.offset);
    h = SEED;
    for s in g.spots { h = hmixr(hmix(h, s.id), s.rect); }
    p.h[7] = h;
    h = SEED;
    for q in g.quads { h = hmixr(hmixr(hmixr(hmixr(h, q.rect), q.color), q.look), q.extra); }
    p.h[8] = h;
    p.h[9] = said;
    return p;
}

// The kinds that differ, by name, or "" for none.
fn differ(a: Print&, b: Print&) -> u8[>..] {
    var s: u8[>..] = [];
    for k in NKINDS {
        guard a.h[k] != b.h[k] else { continue; }
        if s.len > 0 { s.append(","); }
        s.append(KINDS[k]);
    }
    return s;
}

// --- The states, seeded.

// A history of a few games in each draughts, for the results and a replay.
fn history_file() {
    let file = if is_dir("build") { "build/sweep-history.txt" } else { "sweep-history.txt" };
    var text: u8[>..] = [];
    for v, i in DRAUGHTS {
        for k in 3 {
            text.append(drive::past_line(v as u8, 20 + 6 * k, 1762826400 + (3 * i + k) * 3600));
            text.push('\n');
        }
    }
    write_file(file, text);
    history_path.append(file);
}
var history_path: u8[..64] = [];

fn seed(state: i64, v: u8) -> shell::Shell {
    var sh = shell::new(v);
    let p .= sh.prefs;
    p.variant = v;
    p.first_start_done = true;
    sh.unset = true;
    sh.day = DAY;
    // What the app fills in for settings' About.
    sh.about.filled = true;
    sh.about.version.append("1.0");
    if state == FRESH {
        shell::apply_prefs(sh);
        return sh;
    }
    sh.history_file.append(history_path[..]);
    if state == PART || state == MANY {
        for set in puzzles::SETS {
            let c .= puzzles::course(set as u8);
            for id, i in c.ids { if i % 3 == 0 && id >= 1 && id <= puzzles::MAX_PUZZLES { p.stars[set][id] = 2; } }
        }
        for k in rules::VARIANT_COUNT { p.learned[k] = 3; }
        p.first_steps = [3, 1, 0];
        p.mini_best[game::MINI_RACE][settings::draughts_index(v)][rules::WHITE] = 2;
        p.mini_best[game::MINI_CHASE][0][rules::WHITE] = 1;
        // A friend's game, two moves played in it at home (at_home).
        game::start(sh.game, v, 0, -1, 0, p.skill[0], 0);
        sh.unset = false;
    }
    if state == MANY {
        for k in 1..4 { sh.players.list.push(players::Player { id: k + 1, picture: k, .. }); }
        let n .= sh.players.list[2].name;
        n.append("Mia");
    }
    if state == FULL {
        for set in puzzles::SETS {
            let c .= puzzles::course(set as u8);
            for id in c.ids { if id >= 1 && id <= puzzles::MAX_PUZZLES { p.stars[set][id] = 3; } }
        }
        for k in rules::VARIANT_COUNT { p.learned[k] = tutorial::count(k as u8); }
        p.first_steps = [first_steps::LEVELS; first_steps::SETS];
        for m in game::MINIS { for d in 3 { for side in 2 { p.mini_best[m][d][side] = 3; } } }
        // Every library puzzle had, so a Practice has none new.
        for set in rules::VARIANT_COUNT { for k in puzzles::SEEN_WORDS { p.seen[set][k] = 0xFFFFFFFFFFFFFFFF; } }
        p.won = true;
    }
    shell::apply_prefs(sh);
    return sh;
}

// A position where black, to move, has none: white has won.
fn won_position(v: u8) -> rules::Position {
    let fen = if rules::VARIANTS[v].size == 10 { "B:Wi1:Bj2" } else { "B:Wg1:Bh2" };
    let p, ok = rules::parse_fen(fen, v);
    assert(ok);
    return p;
}

// Ends the game against the computer on the game screen: the computer, black, has no move.
fn win_game(sh: shell::Shell&, g: gui::Gui&) {
    board::set(sh.game.b, won_position(sh.game.b.variant));
    sh.game.turn = sh.game.b.pos.side;
    settle(sh, g, 3.0);
}

// The state at home, at rest: today's picked, then part or all of it solved; for
// everything done, the last game won, so home offers its replay.
fn at_home(sh: shell::Shell&, g: gui::Gui&, state: i64) {
    settle(sh, g, 0.3);
    let td .= sh.prefs.today[puzzles::loaded];
    if state == PART || state == MANY {
        td.stars[0] = 3;
        shell::go_to(sh, shell::GAME, t);
        settle(sh, g, 0.5);
        play_first(sh, g);
        play_first(sh, g);
        shell::go_up(sh, shell::HOME, t);
    }
    if state == FULL { for k in td.picked.list.len { td.stars[k] = 3; } }
    if state == FULL {
        let p .= sh.prefs;
        game::start(sh.game, p.variant as u8, 0, rules::BLACK, 0, p.skill[0], p.games);
        shell::apply_prefs(sh);
        sh.unset = false;
        shell::go_to(sh, shell::GAME, t);
        settle(sh, g, 0.5);
        win_game(sh, g);
        shell::go_up(sh, shell::HOME, t);
    }
    sh.changed = false;
    settle(sh, g, SETTLE);
}

// --- The walks.

fn row(r: i64) -> i64 { home::ROW_IDS + r }

// The first puzzle of theme `th` in the set loaded, as its index, or -1.
fn first_of(th: i64) -> i64 {
    for q, i in puzzles::all.list { if q.theme == th { return i; } }
    return -1;
}

// The last puzzle of theme `th` in the set loaded, as its index, or -1.
fn last_of(th: i64) -> i64 {
    var last = -1;
    for q, i in puzzles::all.list { if q.theme == th { last = i; } }
    return last;
}

// Plays the board's first legal move by taps: its piece, each stop, its end.
fn play_first(sh: shell::Shell&, g: gui::Gui&) {
    let b .= shell::board_on_screen(sh);
    guard b.moves.len > 0 else { return; }
    let v .= rules::VARIANTS[b.variant];
    let m = rules::way_of(b.pos, b.moves[0]);
    tap_at(sh, g, board::center(sh.out.layout, v, m.from));
    for p in m.path {
        guard p != m.to && p != m.from else { continue; }
        tap_at(sh, g, board::center(sh.out.layout, v, p));
        settle(sh, g, 0.6);
    }
    tap_at(sh, g, board::center(sh.out.layout, v, m.to));
    settle(sh, g, 1.5);
}

// Settings from home: its gear, or in landscape its row.
fn to_settings(sh: shell::Shell&, g: gui::Gui&) -> bool {
    return if spot_at(g, home::GEAR_ID) >= 0 { go(sh, g, home::GEAR_ID) } else { go(sh, g, home::SETTINGS_ID) };
}

// Walks from home at rest to view v; false where a step's control isn't offered.
fn reach(sh: shell::Shell&, g: gui::Gui&, v: i64) -> bool {
    if v == V_HOME { return true; }
    if v == V_SETUP { return go(sh, g, row(home::NEW_GAME_ROW)); }
    if v == V_GAME { return go(sh, g, row(home::NEW_GAME_ROW)) && go(sh, g, home::PLAY_ID); }
    if v == V_CONTINUE { return go(sh, g, row(home::CONTINUE_ROW)); }
    if v == V_SETTINGS { return to_settings(sh, g); }
    if v == V_LANGS { return to_settings(sh, g) && go(sh, g, settings::LANGUAGE_ID); }
    if v == V_ABOUT { return to_settings(sh, g) && go(sh, g, settings::ABOUT_ID); }
    if v == V_CARD { return go(sh, g, home::CHIP_ID); }
    if v == V_SHEET { return go(sh, g, home::CHIP_ID) && go(sh, g, player_card::EDIT_ID) && go(sh, g, player_card::FACE_IDS); }
    if v == V_NEW_SHEET { return go(sh, g, home::CHIP_ID) && go(sh, g, player_card::FACE_IDS + sh.players.list.len); }
    if v == V_ASK {
        return go(sh, g, home::CHIP_ID) && go(sh, g, player_card::FACE_IDS + sh.players.list.len) && go(sh, g, player_card::DONE_ID);
    }
    if v == V_LIBRARY { return go(sh, g, row(home::PUZZLES_ROW)); }
    if v >= V_THEME && v < V_THEME + 5 { return go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::THEME_IDS + 1 + v - V_THEME); }
    if v == V_PUZZLE || v == V_SOLVED {
        guard go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::THEME_IDS + puzzles::CAPTURES) else { return false; }
        guard go(sh, g, picker::PUZZLE_IDS + first_of(puzzles::CAPTURES)) else { return false; }
        if v == V_SOLVED { solve(sh, g); }
        return true;
    }
    if v == V_THEME_LAST {
        guard go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::THEME_IDS + puzzles::CAPTURES) else { return false; }
        guard go(sh, g, picker::PUZZLE_IDS + last_of(puzzles::CAPTURES)) else { return false; }
        solve(sh, g);
        return true;
    }
    if v == V_PRACTICE_SOLVED {
        guard go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::THEME_IDS + puzzles::CAPTURES) else { return false; }
        guard go(sh, g, picker::PRACTICE_ID) else { return false; }
        solve(sh, g);
        return true;
    }
    if v == V_TODAY_LAST {
        guard go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::TODAY_IDS + sh.daily.list.len - 1) else { return false; }
        solve(sh, g);
        return true;
    }
    if v == V_RULES_LAST {
        // Rules in action opened from Learn, then its last puzzle, which only next reaches.
        guard go(sh, g, row(home::LEARN_ROW)) && go(sh, g, learning::RULES_ID) else { return false; }
        shell::play_puzzle(sh, last_of(puzzles::LEARN), t);
        settle(sh, g, SETTLE);
        solve(sh, g);
        return true;
    }
    if v == V_GAME_SETTINGS {
        return go(sh, g, row(home::NEW_GAME_ROW)) && go(sh, g, home::PLAY_ID) && go(sh, g, gui::PANEL_IDS + 1);
    }
    if v == V_PRACTICE {
        return go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::THEME_IDS + puzzles::CAPTURES) && go(sh, g, picker::PRACTICE_ID);
    }
    if v == V_TODAY { return go(sh, g, row(home::PUZZLES_ROW)) && go(sh, g, picker::TODAY_IDS); }
    if v == V_MINIS { return go(sh, g, row(home::MINI_GAMES_ROW)); }
    if v >= V_MINI_SETUP && v < V_MINI_SETUP + game::MINIS {
        return go(sh, g, row(home::MINI_GAMES_ROW)) && go(sh, g, minis::ROW_IDS + v - V_MINI_SETUP);
    }
    if v == V_MINI_GAME { return go(sh, g, row(home::MINI_GAMES_ROW)) && go(sh, g, minis::ROW_IDS) && go(sh, g, home::PLAY_ID); }
    if v == V_RESULTS { return go(sh, g, row(home::RESULTS_ROW)); }
    if v == V_REPLAY { return go(sh, g, row(home::RESULTS_ROW)) && go(sh, g, results::ROW_ID); }
    if v == V_TRIAL { return go(sh, g, row(home::RESULTS_ROW)) && go(sh, g, results::ROW_ID) && go(sh, g, replay::PLAY_ID); }
    if v == V_LAST_GAME { return go(sh, g, row(home::CONTINUE_ROW)); }
    if v == V_LEARN { return go(sh, g, row(home::LEARN_ROW)); }
    if v == V_TUTORIAL { return go(sh, g, row(home::LEARN_ROW)) && go(sh, g, learning::HOW_ID); }
    if v == V_TUTORIAL_END {
        guard go(sh, g, row(home::LEARN_ROW)) && go(sh, g, learning::HOW_ID) else { return false; }
        for k in 40 {
            guard sh.lesson.state != tutorial::END else { break; }
            if sh.lesson.state == tutorial::PLAYED { go(sh, g, panel::EYE_ID); } else { play_first(sh, g); }
        }
        settle(sh, g, SETTLE);
        return sh.lesson.state == tutorial::END;
    }
    if v == V_RULES || v == V_RULES_SOLVED {
        guard go(sh, g, row(home::LEARN_ROW)) && go(sh, g, learning::RULES_ID) else { return false; }
        if v == V_RULES_SOLVED { solve(sh, g); }
        return true;
    }
    if v >= V_FIRST && v < V_FIRST + first_steps::SETS {
        return go(sh, g, row(home::LEARN_ROW)) && go(sh, g, learning::SET_IDS + v - V_FIRST);
    }
    if v >= V_FIRST_DONE && v < V_FIRST_DONE + first_steps::SETS {
        guard go(sh, g, row(home::LEARN_ROW)) && go(sh, g, learning::SET_IDS + v - V_FIRST_DONE) else { return false; }
        let r .= sh.first;
        r.level = first_steps::LEVELS - 1;
        first_steps::restart(r);
        r.state = first_steps::DONE;
        settle(sh, g, SETTLE);
        return true;
    }
    if v == V_WON {
        guard go(sh, g, row(home::NEW_GAME_ROW)) && go(sh, g, home::PLAY_ID) else { return false; }
        win_game(sh, g);
        return true;
    }
    return false;
}

// The puzzle showing marked solved, three stars, as its last right move leaves it.
fn solve(sh: shell::Shell&, g: gui::Gui&) {
    sh.puzzle.state = puzzle::SOLVED;
    sh.puzzle.won = 3;
    sh.puzzle.at = t;
    settle(sh, g, 2.0);
}

// --- Names.

fn control_name(id: i64) -> u8[>..] {
    if id == home::GEAR_ID { return str("home's gear"); }
    if id >= home::ROW_IDS && id < home::ROW_IDS + home::ROWS {
        return str("home's row ", ["continue/replay", "learn", "new game", "puzzles", "mini-games", "results"][id - home::ROW_IDS]);
    }
    if id == home::SETTINGS_ID { return str("home's settings row"); }
    if id == home::QUIT_ROW_ID { return str("home's quit row"); }
    if id == home::CHIP_ID { return str("home's player chip"); }
    if id == home::CROSS_ID { return str("home's X"); }
    if id == home::SETUP_BACK_ID { return str("setup's back"); }
    if id >= home::AGAINST_IDS && id < home::DRAUGHTS_IDS { return str("setup's opponent ", id - home::AGAINST_IDS); }
    if id >= home::DRAUGHTS_IDS && id < home::COLOR_IDS { return str("setup's draughts ", id - home::DRAUGHTS_IDS); }
    if id >= home::COLOR_IDS && id < home::TURNS_IDS { return str("setup's color ", id - home::COLOR_IDS); }
    if id >= home::TURNS_IDS && id < home::CLOCK_IDS { return str("setup's turns ", id - home::TURNS_IDS); }
    if id >= home::CLOCK_IDS && id < home::PLAY_ID { return str("setup's clock ", id - home::CLOCK_IDS); }
    if id == home::PLAY_ID { return str("setup's play"); }
    if id >= home::ROWS_IDS && id < home::IDS_END { return str("setup's rows of men ", id - home::ROWS_IDS + 1); }
    if id >= gui::HOME_IDS && id < gui::HOME_IDS + 80 { return str("home id ", id - gui::HOME_IDS); }
    if id == settings::BACK_ID { return str("settings' back"); }
    if id == settings::LANGUAGE_ID { return str("settings' language"); }
    if id >= settings::LANGUAGE_ROWS && id < settings::OUTSIDE_ID { return str("settings' language row ", id - settings::LANGUAGE_ROWS); }
    if id == settings::OUTSIDE_ID { return str("settings' languages' outside"); }
    if id == settings::POPUP_ID { return str("settings' languages' list"); }
    if id >= settings::TILE_IDS && id < settings::MUTE_ID {
        return str("settings' row ", (id - settings::TILE_IDS) / settings::MOST_TILES, " tile ", (id - settings::TILE_IDS) % settings::MOST_TILES);
    }
    if id == settings::MUTE_ID { return str("settings' speaker"); }
    if id == settings::SLIDER_ID { return str("settings' volume slider"); }
    if id == settings::ABOUT_ID { return str("settings' about"); }
    if id == settings::ABOUT_OUTSIDE_ID { return str("about's outside"); }
    if id == settings::ABOUT_CARD_ID { return str("about's card"); }
    if id == settings::ABOUT_COPY_ID { return str("about's copy"); }
    if id == settings::ABOUT_CLOSE_ID { return str("about's close"); }
    if id == player_card::OUTSIDE_ID { return str("card's outside"); }
    if id == player_card::CARD_ID { return str("card's body"); }
    if id == player_card::BACK_ID { return str("card's back"); }
    if id == player_card::EDIT_ID { return str("card's pencil"); }
    if id >= player_card::FACE_IDS && id < player_card::SHEET_BACK_ID { return str("card's face ", id - player_card::FACE_IDS); }
    if id == player_card::SHEET_BACK_ID { return str("sheet's back"); }
    if id == player_card::DONE_ID { return str("sheet's done"); }
    if id >= player_card::PICTURE_IDS && id < player_card::PAGE_BACK_ID { return str("sheet's picture ", id - player_card::PICTURE_IDS); }
    if id == player_card::PAGE_BACK_ID { return str("sheet's page back"); }
    if id == player_card::PAGE_ON_ID { return str("sheet's page on"); }
    if id == player_card::SWIPE_ID { return str("sheet's swipe"); }
    if id == player_card::NAME_ID { return str("sheet's name"); }
    if id == player_card::AGAIN_ID { return str("sheet's start again (held)"); }
    if id == player_card::REMOVE_ID { return str("sheet's remove (held)"); }
    if id == player_card::SHOW_ID { return str("question's show me"); }
    if id == player_card::KNOWN_ID { return str("question's I know how"); }
    if id == picker::BACK_ID { return str("puzzles' back"); }
    if id >= picker::THEME_IDS && id < picker::SWITCH_IDS { return str("puzzles' theme row ", id - picker::THEME_IDS); }
    if id >= picker::SWITCH_IDS && id < picker::TODAY_IDS { return str("puzzles' draughts ", id - picker::SWITCH_IDS); }
    if id >= picker::TODAY_IDS && id < picker::TODAY_ID { return str("puzzles' today tile ", id - picker::TODAY_IDS); }
    if id == picker::TODAY_ID { return str("puzzles' today row"); }
    if id == picker::PRACTICE_ID { return str("theme's practice"); }
    if id >= picker::PUZZLE_IDS && id < picker::IDS_END { return str("theme's puzzle tile ", id - picker::PUZZLE_IDS); }
    if id == results::BACK_ID { return str("results' back"); }
    if id >= results::DRAUGHTS_ID && id < results::LIST { return str("results' draughts ", id - results::DRAUGHTS_ID); }
    if id >= results::ROW_ID && id < results::IDS_END { return str("results' game row ", id - results::ROW_ID); }
    if id == replay::BACK_ID { return str("replay's back"); }
    if id >= replay::STEP_ID && id < replay::LIST { return str("replay's step ", id - replay::STEP_ID); }
    if id == replay::PLAY_ID { return str("replay's play from here"); }
    if id == replay::BULB_ID { return str("replay's bulb"); }
    if id == replay::BEST_LINE_ID { return str("replay's best line"); }
    if id >= replay::MOVE_ID && id < replay::IDS_END { return str("replay's move ", id - replay::MOVE_ID); }
    if id == tutorial::CARD { return str("end card's body"); }
    if id == tutorial::CARD_RULES { return str("end card's rules in action"); }
    if id == tutorial::CARD_NEW_GAME { return str("end card's new game"); }
    if id == tutorial::CARD_FEWER { return str("end card's fewer men"); }
    if id == tutorial::CARD_LEARN { return str("end card's learn"); }
    if id == tutorial::CARD_OUTSIDE { return str("end card's outside"); }
    if id == tutorial::PREV_ID { return str("how to play's back a step"); }
    if id == minis::BACK_ID { return str("mini-games' back"); }
    if id >= minis::ROW_IDS && id < minis::LIST { return str("mini-games' row ", id - minis::ROW_IDS); }
    if id == learning::BACK_ID { return str("learn's back"); }
    if id >= learning::SWITCH_IDS && id < learning::HOW_ID { return str("learn's draughts ", id - learning::SWITCH_IDS); }
    if id == learning::HOW_ID { return str("learn's how to play"); }
    if id == learning::RULES_ID { return str("learn's rules in action"); }
    if id >= learning::SET_IDS && id < learning::LIST { return str("learn's first steps ", id - learning::SET_IDS); }
    if id == first_steps::OFFER_ID { return str("first steps' offer"); }
    if id == panel::EYE_ID { return str("panel's eye/next"); }
    if id == panel::HINT_ID { return str("panel's hint"); }
    if id == panel::DRAW_ID { return str("panel's draw"); }
    if id == panel::BOARD_ID { return str("the board"); }
    if id == puzzle::AGAIN_ID { return str("puzzle's try again"); }
    if id == game::LINE_ID { return str("game's moves line"); }
    if id == game::SHEET_HEAD { return str("moves sheet's head"); }
    if id == game::SHEET_DIM { return str("moves sheet's dim"); }
    if id >= gui::PANEL_IDS && id < gui::PANEL_IDS + 4 {
        return str("panel's ", ["back", "settings", "start over", "undo"][id - gui::PANEL_IDS]);
    }
    if id >= gui::PANEL_IDS && id < gui::PANEL_IDS + 20 { return str("panel id ", id - gui::PANEL_IDS); }
    if id >= gui::CARD_IDS && id < gui::CARD_IDS + 5 { return str("game card id ", id - gui::CARD_IDS); }
    return str("id ", id);
}

fn combo_name(v: i64, portrait: bool) -> u8[>..] {
    return str(["international", "brazilian", "russian"][v], if portrait { " portrait" } else { " landscape" });
}

// --- The tally.

struct Line {
    reached: i64       = 0,
    missing: u8[..200] = [],
    least:   i64       = 1000,
    most:    i64       = 0,
    pressed: i64       = 0,
    inert:   i64       = 0,
    allowed: i64       = 0,
    keyed:   i64       = 0,
    back:    u8[..200] = [],
}
var lines: Line[STATES * VIEWS] = [Line {}; STATES * VIEWS];

struct Finding {
    state:  i64       = 0,
    view:   i64       = 0,
    what:   u8[..200] = [],
    combos: i64       = 0,
}
var findings: Finding[..400] = [];

fn add_finding(state: i64, view: i64, what: const u8[:], combo: i64) {
    for &f in findings {
        if f.state == state && f.view == view && f.what[..] == what {
            f.combos |= 1 << combo;
            return;
        }
    }
    guard findings.len < 400 else { return; }
    let f .= findings.push(Finding { state: state, view: view, .. });
    f.what.append(what[..min(what.len, 200)]);
    f.combos = 1 << combo;
}

// Adds `word` to a short list of distinct words.
fn note(list: u8[..200]&, word: const u8[:]) {
    var rest: const u8[:] = list[..];
    while rest.len > 0 {
        let one, after, found = split_once(rest, ';');
        if trim(one) == word { return; }
        rest = after;
    }
    guard list.len + word.len + 2 <= 200 else { return; }
    if list.len > 0 { list.append("; "); }
    list.append(word);
}

fn combos(bits: i64) -> u8[>..] {
    if bits == 63 { return str("all six"); }
    var s: u8[>..] = [];
    for k in 6 {
        guard (bits >> k) & 1 != 0 else { continue; }
        if s.len > 0 { s.append(", "); }
        s.append(combo_name(k / 2, k % 2 == 0));
    }
    return s;
}

// --- The sweep of one view.

// Sweeps view v from the shell `at` at rest on it: each control pressed from a copy, and
// back.
fn sweep(at: shell::Shell&, ag: gui::Gui&, state: i64, v: i64, combo: i64) {
    let line .= lines[state * VIEWS + v];
    let start = t;
    let loaded = puzzles::loaded;
    let lib = puzzles::library_loaded;
    // What the frames leave with nothing pressed, at the same moments as a press's.
    var b = at;
    var bg = ag;
    said = 0;
    settle_until(b, bg, start + AFTER);
    let base = snapshot(b, bg);
    let n = ag.spots.len;
    line.least = min(line.least, n);
    line.most = max(line.most, n);
    for i in n {
        let s = ag.spots[i];
        let name = control_name(s.id);
        if drive::verbose { print("    ", name); }
        var by_key = !tappable(ag, s);
        var changed: u8[>..] = [];
        var tap_missed = false;
        for attempt in 2 {
            t = start;
            restore(loaded, lib);
            var sh = at;
            var g = ag;
            said = 0;
            press(sh, g, s, by_key);
            settle_until(sh, g, start + AFTER);
            var after = snapshot(sh, g);
            changed = differ(after, base);
            guard changed.len == 0 && !by_key else { break; }
            by_key = true;
            tap_missed = true;
        }
        line.pressed++;
        if by_key { line.keyed++; }
        if tap_missed && changed.len > 0 {
            add_finding(state, v, str(name, ": a tap at its middle did nothing, Enter on it did")[..], combo);
        }
        guard changed.len == 0 else { continue; }
        let why = allowed(state, s.id, at, ag, s);
        if why.len > 0 {
            line.allowed++;
            continue;
        }
        line.inert++;
        add_finding(state, v, str(name, ": nothing changed, by tap or Enter")[..], combo);
    }
    // Back.
    t = start;
    restore(loaded, lib);
    var sh = at;
    var g = ag;
    said = 0;
    let took = shell::back(sh, tick());
    settle_until(sh, g, start + AFTER);
    let after = snapshot(sh, g);
    let moved = differ(after, base);
    var where: u8[>..] = [];
    if !took { where.append("not taken (the system's)"); }
    else if sh.screen != at.screen { where.append(SCREEN_NAMES[sh.screen]); }
    else if moved.len == 0 { where.append("NOTHING"); }
    else { format(where, "stays, ", moved); }
    note(line.back, where[..]);
    if took && moved.len == 0 { add_finding(state, v, "back: taken but nothing changed", combo); }
    t = start;
    restore(loaded, lib);
}

fn restore(loaded: u8, lib: u8) {
    if puzzles::loaded != loaded { puzzles::load(loaded); }
    if puzzles::library_loaded != lib { puzzles::load_library(lib); }
}

fn main() {
    strings::use(strings::EN);
    puzzles::load();
    history_file();
    var g0 = gui::Gui {};
    for combo in 6 {
        let v = DRAUGHTS[combo / 2] as u8;
        let portrait = combo % 2 == 0;
        size = if portrait { float2 { 800.0, 1280.0 } } else { float2 { 1280.0, 800.0 } };
        drive::size = size;
        g0 = gui::Gui {};
        g0.scale = gui::scale_of(size.x, size.y);
        gui::test_faces(g0);
        for state in STATES {
            if drive::verbose { print(combo_name(combo / 2, portrait), " ", STATE_NAMES[state]); }
            t = 0.0;
            puzzles::load();
            puzzles::load_library();
            var start_sh = seed(state, v);
            var hg = g0;
            at_home(start_sh, hg, state);
            let home_t = t;
            let loaded = puzzles::loaded;
            let lib = puzzles::library_loaded;
            for view in VIEWS {
                t = home_t;
                restore(loaded, lib);
                var sh = start_sh;
                var g = hg;
                let line .= lines[state * VIEWS + view];
                if drive::verbose { print("  ", VIEW_NAMES[view]); }
                let got = reach(sh, g, view);
                guard got && sh.screen == view_screen(view) && sh.from < 0 else {
                    note(line.missing, combo_name(combo / 2, portrait)[..]);
                    continue;
                }
                line.reached++;
                sweep(sh, g, state, view, combo);
            }
        }
    }
    for state in STATES {
        print(STATE_NAMES[state], ":");
        for view in VIEWS {
            let line .= lines[state * VIEWS + view];
            guard line.reached > 0 else {
                print("  ", VIEW_NAMES[view], ": not reached");
                continue;
            }
            var s = str("  ", VIEW_NAMES[view], ": ", line.reached, "/6, controls ", line.least);
            if line.most != line.least { format(s, "-", line.most); }
            format(s, ", pressed ", line.pressed, " (by Enter ", line.keyed, "), allowed ", line.allowed, ", inert ", line.inert,
                   "; back: ", line.back[..]);
            if line.reached < 6 { format(s, "; not reached in ", line.missing[..]); }
            print(s);
        }
    }
    print("findings: ", findings.len);
    for f in findings {
        print("  [", STATE_NAMES[f.state], "] ", VIEW_NAMES[f.view], " · ", f.what[..], " (", combos(f.combos), ")");
    }
}
