// The app's screens, with no graphics, and which one shows (docs/architecture/
// rendering.md, "Home", "Game screen"; puzzles.md, "The screen"): each frame declares the
// screen showing, switches when it asks, through a transition where KINDS says so, and
// tells the app where the board goes and what changed. Tests run it headless. The kept
// game is in saved.goose, the players in roster.goose, the results and replays in
// past.goose, Learn, How to play, and First steps in lessons.goose.
namespace shell;
import std;
import vec;
import os;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import game from "../game";
import strings from "../../strings";
import ai from "../ai";
import puzzles from "../puzzles";
import .home;
import .settings;
import .picker;
import .puzzle;
import .players;
import .player_card;
import .saved;
import .roster;
import .history;
import .record;
import .results;
import .replay;
import .tutorial;
import .past;
import .lessons;
import .today;
import .minis;
import .play_mini;
import .first_steps;
import .learning;

let HOME = 0;
let GAME = 1;
let SETTINGS = 2;
let PICKER = 3;             // the puzzles to pick from
let PUZZLE = 4;             // one puzzle
let RESULTS = 5;            // the games played (results.goose)
let REPLAY = 6;             // a past game replayed (replay.goose)
let TUTORIAL = 7;           // how to play (tutorial.goose)
let MINIS = 8;              // the mini-games' list (minis.goose)
let LEARN = 9;              // Learn's page (learning.goose)
let FIRST_STEPS = 10;       // a First steps level (first_steps.goose)
let SCREENS = 11;

// What sets the screens apart where the shell runs none of their code: whose board each
// shows (board_of; home's setup shows its own), how blurred it shows the photograph,
// where back goes, which switches to or from it are drawn as a transition, and the screen
// a game kept on it comes back on (saved.goose). Their code is chosen in the three
// functions after the table, its frame, its still frame, and whether it moves: a new
// screen is a row here and an arm in each.
struct Kind {
    board: i64,     // GAME the game's, SETTINGS the preview, PUZZLE the puzzle's, REPLAY the replay's, TUTORIAL and FIRST_STEPS their own
    blur:  f32,     // 0 the photograph as it is, 1 blurred and dimmed
    up:    i64,     // where back goes: a screen, NO_WAY on home's menu, RETURN where it was opened from
    with:  i64,     // the screens it switches to and from through a transition, a bit each
    kept:  i64,     // the screen a game kept while it shows comes back on
}
let NO_WAY = -1;
let RETURN = -2;            // sh.back
let KINDS: Kind[SCREENS] = [
    Kind { board: GAME, blur: 0.0, up: NO_WAY, with: (1 << GAME) | (1 << SETTINGS), kept: HOME },     // HOME
    Kind { board: GAME, blur: 1.0, up: HOME, with: 1 << HOME, kept: GAME },                           // GAME
    Kind { board: SETTINGS, blur: 0.0, up: RETURN, with: 1 << HOME, kept: SETTINGS },                 // SETTINGS
    Kind { board: PUZZLE, blur: 0.0, up: HOME, with: 1 << PUZZLE, kept: PICKER },                     // PICKER
    Kind { board: PUZZLE, blur: 1.0, up: PICKER, with: 1 << PICKER, kept: PICKER },                   // PUZZLE
    Kind { board: PUZZLE, blur: 0.0, up: HOME, with: 0, kept: HOME },                                 // RESULTS
    Kind { board: REPLAY, blur: 1.0, up: RESULTS, with: 0, kept: HOME },                              // REPLAY
    Kind { board: TUTORIAL, blur: 1.0, up: RETURN, with: 0, kept: HOME },                             // TUTORIAL
    Kind { board: PUZZLE, blur: 0.0, up: HOME, with: 0, kept: HOME },                                 // MINIS
    Kind { board: PUZZLE, blur: 0.0, up: HOME, with: 0, kept: HOME },                                 // LEARN
    Kind { board: FIRST_STEPS, blur: 1.0, up: LEARN, with: 0, kept: HOME },                           // FIRST_STEPS
];

let DURATION = 0.25;        // seconds a transition takes
let DRIFT = 40.0;           // dp the screens' UI drifts along with the board in one

// What a frame of the shell leaves for the app, each field set every frame (frame) but
// `quit`. The app reads it and writes none of it; it lives in the shell (Shell.out) and
// is passed by reference, so its pieces aren't copied.
struct Frame {
    changed: bool = false,          // anything on screen changed
    screen:  i64  = HOME,           // the screen showing
    // The screen whose board shows: in a transition between home and settings, home's.
    board_screen: i64 = HOME,
    layout:       board::Layout,     // where the board is
    ui_pieces:    board::Overlay = [],    // the screen's pieces over the UI
    // How blurred the photograph is: 0 as it is (home, settings, the puzzles to pick
    // from), 1 blurred and dimmed (the game, a puzzle), between in a transition.
    blur: f32 = 0.0,
    // Where the UI is hidden for the board passing in a transition (x, y, size, corner
    // radius; size 0 at rest), `tall` pixels tall (0 as tall as wide; the 3D board's
    // bounds are wider).
    hole: float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    tall: f32    = 0.0,
    // The 3D board this frame (settings::raised, on a screen showing a board), and the
    // view the app draws it through, `layout` then the flat square it plays on
    // (view3d::square); where on screen the view's bounds (view.rect) go and how opaque:
    // the bounds and 1 at rest, moving between the ends' in a transition, which `hold`s
    // the image as drawn once.
    raised: bool         = false,
    view:   view3d::View = view3d::View {},
    place:  float4       = float4 { 0.0, 0.0, 0.0, 0.0 },
    fade:   f32          = 1.0,
    hold:   bool         = false,
    // A player's name typed (who's playing): the keyboard up, and brought up again each
    // time `keyboard` counts a tap on the name.
    typing:   bool = false,
    keyboard: i64  = 0,
    // The settings changed, and no transition runs: the app writes them and applies what
    // is its own (the language, the season's photograph). Once a transition is over for
    // a change made by the tap that started it: the write flushes to disk, too long for
    // the frame that starts it moving.
    save: bool = false,
    quit: bool = false,             // home's way out was tapped: the app stops (stays set)
    // Settings' About is open: the app fills Shell.about (settings::About) and keeps it
    // current; and its Copy was tapped this frame: the app puts its text on the clipboard.
    about:      bool = false,
    copy_about: bool = false,
    // What is heard this frame (board/sound_event.goose), one sound a move: the game's, a
    // puzzle's, and How to play's boards, and the volume's own sound in settings.
    sound_events: sound_event::Events = [],
}

// What the app does with the 3D board before a frame (board3d): it is chosen, so the app
// gets it ready; it isn't, but settings show (it may be chosen again there) or a
// transition runs, so the app keeps it; or the app gives it back.
let WANTED = 0;
let KEPT = 1;
let DROPPED = 2;

struct Shell {
    screen:      i64 = HOME,
    game:        game::Game,
    preview:     board::Board,                // the board beside settings, as they make it
    next:        board::Board,                // the board beside home's setup: the game its play starts
    prefs:       settings::Settings      = settings::Settings {}, // the playing player's, and the device's language
    about:       settings::About         = settings::About {},    // what settings' About shows, the app's to fill
    players:     players::Players        = players::Players {},
    player_card: player_card::PlayerCard = player_card::PlayerCard {}, // who's playing, over home's menu
    // The card's switch, new player, or removal, done at the next frame's start (who_card).
    card_ask:            i64  = player_card::NOTHING,
    card_index:          i64  = -1,
    quitting:            bool = false,                    // a desktop's quit asks first, over home's menu (home::ask_quit)
    changed:             bool = false,                    // prefs changed since the app last wrote them (Frame.save)
    drawn:               i64  = -1,                       // the screen the last frame declared
    back:                i64  = HOME,                     // where settings goes back to
    setup:               i64  = home::NO_SETUP, // home's column: the menu, or a setup
    showing_setup_board: bool = false, // home shows `next`, having declared a setup this frame
    // The game is one nobody set up, there being none kept (read_game: a fresh install, a
    // new player), until a game is set up or a move played in it (resume). Kept with the
    // game (saved.goose).
    unset: bool = false,
    out:   Frame,                             // this frame's, for the app
    // Handed in by the app each frame (frame): whether the 3D board, when chosen, is
    // ready to draw (else it gets ready a step a frame, taps on it left alone), and
    // whether an image of it shows meanwhile (else a mark in its place, gui::loading_bar,
    // filled as far as progress3d, 0 to 1, which the app sets).
    ready3d:    bool = true,
    shown3d:    bool = true,
    progress3d: f32  = 0.0,
    // Each end's 3D view this frame, rect.z 0 for none (raise).
    from_view: view3d::View = view3d::View {},
    to_view:   view3d::View = view3d::View {},
    puzzle:    puzzle::Play,                  // the puzzle playing, or last played
    // How to play, and the screen it was opened from, where its back goes:
    // Learn or home (a new player's question); the screen a
    // puzzle's back goes to, the puzzles to pick from or Learn (Rules in action); and the
    // First steps level playing, or last played.
    lesson:      tutorial::Lesson,
    lesson_from: i64 = HOME,
    puzzle_from: i64 = PICKER,
    first:       first_steps::Run,
    theme:       i64 = -1,                    // the theme the picker shows, -1 its library
    // The theme of the Practice puzzle playing, else -1; and whether its first try is still
    // to move the puzzle rating (a puzzle not had before, not yet solved), counted a miss
    // until it is, from the rating as it stood (today.goose's play_practice).
    practice:       i64      = -1,
    practice_rated: bool     = false,
    practice_was:   Standing = Standing {},
    // Where a mini-game's setup was opened from, where its back and the game's go: the
    // mini-games' list, or LEARN from First steps' or How to play's end (the user,
    // 2026-12-05).
    mini_from: i64 = MINIS,
    // A transition: the screen it leaves, or -1, and when it began; and this frame, how
    // far it has gone, eased, 0..1, and where the screen left and the one come to put the
    // board. `setup_when_left` is home's column as home had it when left, a setup whose
    // play started the game.
    from:            i64 = -1,
    since:           f64 = 0.0,
    mix:             f32 = 1.0,
    from_layout:     board::Layout,
    to_layout:       board::Layout,
    setup_when_left: i64 = home::NO_SETUP,
    // Home's and settings' 3D board as a drag on it left it: the showcase's swing and tilt
    // (rig::drive), kept while the screen stays open, eased back to rest as it is left, so
    // either screen opens at rest.
    cam: rig::Rig = rig::Rig {},
    // The setup's board turning once round when a friend's board is switched to Turns, to
    // show what it does: the 3D board eases a full turn, the flat one shows black's side
    // for the middle half of it.
    demo: rig::Ease = rig::Ease { soft: true, .. },
    // The game last written to the player's history, its marks perhaps still coming
    // (record.goose), and the time now in seconds since the epoch where a test sets it,
    // else -1 for the clock's.
    kept: Kept = Kept {},
    wall: f64  = -1.0,
    past: Past,                               // the results, a replay, and a game from it (past.goose)
    // A file the games are read from in place of the playing player's history, for
    // screenshots (the app's --history), or empty.
    history_file: u8[..512] = [],
    // The daily puzzles (today.goose): the local date, days since the epoch, as
    // the app hands it in (frame's `day`; a test sets it here), -1 while unknown; the set
    // whose library is read (puzzles::load_library), -1 none, and its text, the library's
    // built-in file (a test may index its own into puzzles::library and set it here); and
    // today's puzzles read from it.
    day:          i64         = -1,
    library:      i64         = -1,
    library_text: const u8[:] = "",
    daily:        Daily       = Daily {},
}

// The screen showing for this frame, taking the pointer and doing what it asks: `fresh`
// its first frame, `crossing` in a transition to it. Returns whether anything on screen
// changed.
fn screen_frame(sh: Shell&, g: gui::Gui&, area: float4, now: f64, fresh: bool, crossing: bool) -> bool {
    return match sh.screen {
        GAME => game_screen(sh, g, area, now, crossing),
        SETTINGS => settings_screen(sh, g, area, now, fresh),
        PICKER => picker_screen(sh, g, area, now),
        PUZZLE => puzzle_screen(sh, g, area, now),
        RESULTS => results_screen(sh, g, area, now, fresh),
        REPLAY => replay_screen(sh, g, area, now, fresh),
        TUTORIAL => tutorial_screen(sh, g, area, now),
        MINIS => minis_screen(sh, g, area, now),
        LEARN => learn_screen(sh, g, area, now),
        FIRST_STEPS => first_steps_screen(sh, g, area, now),
        HOME => home_screen(sh, g, area, now),
        _ => no_screen(sh.screen),
    };
}

// Declares `screen`, the one a transition leaves, as it stands, its pieces over the UI
// put in `ui_pieces`, and sets l to where it puts the board. It acts on nothing: the
// caller has taken the pointer away, and the game's clocks are paused.
fn still(sh: Shell&, g: gui::Gui&, screen: i64, area: float4, now: f64, ui_pieces: board::Overlay&,
         l: board::Layout&) {
    var room = float4 { 0.0, 0.0, 0.0, 0.0 };
    match screen {
        GAME => {
            let p = game_layout(sh, area, g.scale, now);
            game::still(sh.game, g, p, now, ui_pieces);
            l = p.board;
            if p.is_3d { sh.from_view = p.view; }
        },
        SETTINGS => {
            settings::frame(sh.prefs, ui_pieces, g, l, area, strings::current, room, rules::VARIANTS[sh.preview.variant].size,
                            sh.about);
            sh.from_view = dragged_view(sh, raise_in(sh, room, l.n, g.scale, l), room, now);
        },
        PICKER => {
            var spot = float4 { 0.0, 0.0, 0.0, 0.0 };
            var variant = sh.prefs.variant;
            declare_picker(sh, g, area, spot, variant);
            l = in_tile(sh, spot, g.scale);
        },
        PUZZLE => {
            let p = puzzle_layout(sh, area, g.scale, now);
            puzzle::panel_frame(sh.puzzle, g, p, now, ui_pieces);
            l = p.board;
            if p.is_3d { sh.from_view = p.view; }
        },
        RESULTS => {
            var variant = sh.past.variant;
            results::frame(g, area, sh.prefs, sh.past.games, variant);
            l = board::layout_at(-2.0 * area.z, 0.0, 0.5 * area.z, g.scale, l.n);
        },
        HOME => {
            home::frame(ui_pieces, g, l, rules::VARIANTS[board_of(sh, HOME).variant].size, area, sh.setup_when_left, sh.prefs, room, resume(sh));
            l.flip = board_flipped(sh, sh.setup_when_left);
            sh.from_view = dragged_view(sh, raise_in(sh, room, l.n, g.scale, l), room, now);
        },
        // The replay and how to play switch through no transition (KINDS' `with`).
        _ => no_screen(screen),
    }
}

// Whether anything is still moving at `now`; the app draws while it is.
fn animating(sh: Shell&, g: gui::Gui&, now: f64) -> bool {
    if sh.from >= 0 { return true; }
    return match sh.screen {
        GAME => game::animating(sh.game, g, now) || flat_fade(sh, now) <= 1.0,
        PUZZLE => puzzle::animating(sh.puzzle, g, now),
        TUTORIAL => tutorial::animating(sh.lesson, g, now),
        FIRST_STEPS => first_steps::animating(sh.first, g, now),
        REPLAY => replay::animating(sh.past.replay, now) || gui::animating(g),
        HOME, SETTINGS, PICKER, RESULTS, MINIS, LEARN => board::animating(board_on_screen(sh), now) || gui::animating(g) || rig::moving(sh.cam, now)
                                           || player_card::animating(sh.player_card, now)
                                           || (sh.screen == HOME && rig::moving(sh.demo, now)),
        _ => no_screen(sh.screen),
    };
}

// Traps a screen the dispatch above has no arm for: a row added to KINDS needs one in each.
fn no_screen(screen: i64) { abort(str("shell: no arm for screen ", screen)); }

fn new(variant: u8) -> Shell {
    let g = game::new(variant);
    let l = panel::layout(1.0, 1.0, rules::VARIANTS[variant].size).board;
    var sh = Shell { game: g, preview: board::new(variant), next: board::new(variant), out: Frame { layout: l, .. },
                     puzzle: puzzle::new(), lesson: tutorial::new(), first: first_steps::new(), from_layout: l, to_layout: l, past: Past { replay: replay::new(), parked: default<Parked>(), .. }, .. };
    // One player, the fox, until the app reads the players (players::load).
    sh.players.list.push(players::Player { id: 1, .. });
    apply_prefs(sh);
    return sh;
}

// Puts the player's settings where they act: the game's move hints, lookout, and the 3D
// board's view and zoom, the
// kings on the game's board and the puzzle's, and the skill whose plain threats the
// lookout leaves to the player (against the computer the game's, against a friend the
// player's on their level). Called whenever the settings change, the shell's own
// changes and another player's settings read, and whenever a game starts or the puzzle
// is new; the app calls it once the flags have set the settings at launch.
fn apply_prefs(sh: Shell&) {
    let p .= sh.prefs;
    let gm .= sh.game;
    gm.b.hints = p.hints;
    gm.b.king_look = king_look(sh);
    sh.puzzle.b.king_look = king_look(sh);
    sh.lesson.b.king_look = king_look(sh);
    sh.first.b.king_look = king_look(sh);
    gm.lookout_on = p.lookout;
    rig::choose(gm.cam, p.top, p.zoom);
    gm.moves_shown = p.moves;
    gm.turns = p.turns;
    gm.lookout_skill = if gm.computer >= 0 { gm.skill } else { p.skill[clamp(p.level, game::EASY, game::HARD)] };
    // A mini-game has no lookout and keeps no moves: no list, no line, no marks.
    if gm.mini >= 0 {
        gm.lookout_on = false;
        gm.moves_shown = settings::MOVES_HIDDEN;
    }
}

// The characters a face draws, for the faces baked with only those (rendering.md,
// "Fonts"): the title, the app's name in every language (home's wordmark), and the
// figures, a clock's time. False for a face that holds every glyph.
fn face_chars(face: i64, set: gui::Chars&) -> bool {
    set.clear();
    if face == gui::TITLE {
        for code, lang in strings::LANGUAGES { gui::add_chars(set, strings::text_of(lang, strings::APP_NAME)); }
        return true;
    }
    if face == gui::FIGURES {
        gui::add_chars(set, clock::CHARS);
        return true;
    }
    return false;
}

// Whether a switch between screens a and b is drawn as a transition.
fn animates(a: i64, b: i64) -> bool { (KINDS[a].with >> b) & 1 != 0 }

// How blurred a screen shows the photograph.
fn blurred(screen: i64) -> f32 { KINDS[screen].blur }

// How far the transition is at `now`, 0..1; 1 when there is none.
fn progress(sh: Shell&, now: f64) -> f64 {
    return if sh.from < 0 { 1.0 } else { clamp((now - sh.since) / DURATION, 0.0, 1.0) };
}

// Switches to screen `to` at `now`, through a transition where one is drawn. Going back
// to the screen a transition is leaving turns it round where it is.
fn go_to(sh: Shell&, to: i64, now: f64) {
    let p = progress(sh, now);
    let back = sh.from == to && p < 1.0;
    if sh.screen == HOME { sh.setup_when_left = sh.setup; }
    if sh.screen == HOME || sh.screen == SETTINGS { rig::ease_to_rest(sh.cam, now, DURATION); }
    sh.from = if animates(sh.screen, to) { sh.screen } else { -1 };
    sh.since = if back { now - (1.0 - p) * DURATION } else { now };
    sh.screen = to;
}

// Goes back up to screen `to` at `now`: home, come back to, shows its menu.
fn go_up(sh: Shell&, to: i64, now: f64) {
    go_to(sh, to, now);
    if to == HOME { sh.setup = home::NO_SETUP; }
}

// Opens settings at `now` from screen `from`, where their back goes.
fn open_settings(sh: Shell&, from: i64, now: f64) {
    go_to(sh, SETTINGS, now);
    sh.back = from;
}

// Opens puzzle `index` of puzzles::all at `now`: from the puzzles to pick from through
// a transition, from another puzzle at once.
fn play_puzzle(sh: Shell&, index: i64, now: f64 = 0.0) {
    puzzle::open(sh.puzzle, index);
    sh.practice = -1;
    sh.theme = puzzles::all.list[index].theme;
    go_to(sh, PUZZLE, now);
}

// Android's back, or Escape on the Mac, at `now`: what the screen's own back or home
// control does. A setup goes back to home's menu, the game, settings, and the puzzles to
// pick from where their tiles go (home, or where settings came from), a puzzle to its
// theme's page, a theme's page to the library. On home's menu, which has no way back, a
// desktop asks whether to quit (home::ask_quit), and back again cancels that; elsewhere
// it is false, changing nothing: there back leaves the app as the system's does. In a
// transition it acts on the screen come to, as a tap does.
fn back(sh: Shell&, now: f64) -> bool {
    // The game's moves' sheet, or a mark's tip, closes first; so do settings' language
    // list and About.
    if sh.screen == GAME && game::close_sheet(sh.game) { return true; }
    if sh.screen == SETTINGS && sh.prefs.languages_open {
        sh.prefs.languages_open = false;
        return true;
    }
    if sh.screen == SETTINGS && sh.prefs.about_open {
        sh.prefs.about_open = false;
        return true;
    }
    // A game from the replay goes back to it.
    if sh.screen == GAME && sh.past.trial {
        leave_trial(sh, now);
        return true;
    }
    // How to play goes back where it was opened from, its end's card too; a puzzle where
    // it was opened from, Learn or the puzzles to pick from.
    if sh.screen == TUTORIAL {
        go_up(sh, sh.lesson_from, now);
        return true;
    }
    if sh.screen == PUZZLE && sh.puzzle_from == LEARN {
        leave_rules(sh, now);
        return true;
    }
    if sh.screen == HOME && sh.player_card.state != player_card::CLOSED {
        let w .= sh.player_card;
        if player_card::back(w) { edit_player(sh, w.target, w.picture, w.name); }
    } else if sh.screen == HOME && sh.quitting {
        sh.quitting = false;
    } else if sh.screen == HOME {
        guard sh.setup != home::NO_SETUP else {
            guard home::asks_quit() else { return false; }
            sh.quitting = true;
            return true;
        }
        // A mini-game's setup goes back where it was opened from.
        if sh.setup == home::MINI_PICK { go_to(sh, sh.mini_from, now); }
        sh.setup = home::NO_SETUP;
    } else if sh.screen == PICKER && sh.theme >= 0 {
        sh.theme = -1;
    } else {
        let up = if sh.screen == REPLAY { replay_up(sh) } else { KINDS[sh.screen].up };
        if up == RETURN { go_to(sh, sh.back, now); } else { go_up(sh, up, now); }
    }
    return true;
}

// Back with the keys on the game's or a puzzle's board (board::keys): a piece chosen there
// is put down, as a desktop's Escape lets go of what it holds, rather than the screen
// left (back). False, changing nothing, with none chosen or one partway through a capture.
fn put_down(sh: Shell&, g: gui::Gui&) -> bool {
    guard (sh.screen == GAME || sh.screen == PUZZLE || sh.screen == TUTORIAL || sh.screen == FIRST_STEPS) && g.focus == panel::BOARD_ID else { return false; }
    return board::put_down(board_on_screen(sh));
}

// Starts a new game as home's setup stands, replacing the one there was, and goes to it.
// Against the computer it is counted, for the computer's seeds.
fn play(sh: Shell&, now: f64) {
    let p .= sh.prefs;
    let computer = if p.friend { -1 } else { 1 - p.color };
    game::start(sh.game, p.variant as u8, p.clock, computer, p.level, p.skill[p.level], p.games);
    if computer >= 0 {
        p.games += 1;
        sh.changed = true;
    }
    apply_prefs(sh);
    // The transition shows the setup leaving; home, come back to, shows this game rather
    // than the setup's board.
    go_to(sh, GAME, now);
    sh.setup = home::NO_SETUP;
    sh.showing_setup_board = false;
    sh.unset = false;
}

// Whether a player is past the basics, and home's Learn row no longer lit: they have
// played How to play to its end in any draughts, won a game against the computer, or
// solved half of Rules in action (the puzzles' Learn theme) in any draughts.
fn past_basics(p: settings::Settings&) -> bool {
    for v in rules::VARIANT_COUNT { if p.learned[v] >= tutorial::count(v as u8) { return true; } }
    return p.won || picker::rules_half_solved(p);
}

// What home's continue goes back to: the game and whose it is; none while the game is
// one nobody set up (`unset`) with no move played.
fn resume(sh: Shell&) -> home::Resume {
    let gm .= sh.game;
    // A game won, drawn, or lost is done: nothing to continue, its replay in its place
    // once it is in the history.
    let on = (!sh.unset || gm.b.rec.history.len > 0 || gm.computer >= 0) && !game::ended(gm);
    let replay = game::ended(gm) && gm.end_sent_for_history;
    // A player still learning: Learn lit on home; one past the basics: the games third on
    // home and Learn last.
    let p .= sh.prefs;
    let past = past_basics(p);
    let learn = p.first_start_done && !past;
    // A game won or lost on a clock run out says so (on_time).
    let won = game::winner(gm);
    let on_time = gm.clock.flag >= 0;
    let ended_note = if won < 0 { strings::LAST_DRAW }
                     else if gm.computer < 0 { (if on_time { strings::WON_TIME_WHITE } else { strings::WON_WHITE }) + won }
                     else if won == gm.computer { if on_time { strings::LAST_LOST_TIME } else { strings::LAST_LOST } }
                     else if on_time { strings::LAST_WON_TIME } else { strings::LAST_WON };
    let ended_opponent = if gm.computer < 0 { strings::LEVEL_FRIEND } else { strings::LEVEL_EASY + clamp(gm.level, game::EASY, game::HARD) };
    return home::Resume { on: on, note: home::resume_note(gm.computer, gm.level), learn: learn, past: past, learned: learned(sh),
                          steps: tutorial::count(p.variant as u8), replay: replay,
                          ended_note: ended_note, ended_opponent: ended_opponent };
}

// One frame, after gui::begin, on a screen width × height pixels, each screen laid out in
// its safe area (gui::safe, the insets in g). The app hands in what only it knows: whether
// the 3D board, when chosen, is ready to draw, and whether an image of it shows
// (Shell.ready3d), the local date (Shell.day; -1 leaves it as it is), and the local zone's
// offset from UTC in seconds, which the games' dates are shown in (history::zone).
// Returns what the frame leaves for the app (Frame).
fn frame(sh: Shell&, g: gui::Gui&, width: f32, height: f32, now: f64, ready3d: bool = true,
         shown3d: bool = true, day: i64 = -1, zone: i64 = 0) -> Frame& {
    sh.ready3d = ready3d;
    sh.shown3d = shown3d;
    if day >= 0 { sh.day = day; }
    history::zone = zone;
    // A switch happens in a frame that declared the old screen, so the first frame of the
    // new one is a change, however long ago the tap was.
    let fresh = sh.drawn != sh.screen;
    sh.drawn = sh.screen;
    let switched = change_player(sh);
    let changed = declare(sh, g, gui::safe(g, width, height), now, fresh) || switched;
    keep_marks(sh);
    let out .= sh.out;
    out.changed = changed || fresh;
    out.screen = sh.screen;
    out.typing = sh.player_card.typing && sh.screen == HOME;
    out.keyboard = sh.player_card.keyboard;
    out.save = sh.changed && sh.from < 0;
    out.about = sh.screen == SETTINGS && sh.prefs.about_open;
    out.copy_about = sh.prefs.copy_about;
    sh.prefs.copy_about = false;
    gather_sound_events(sh, out);
    return sh.out;
}

// Takes this frame's sound events off the boards that play (a replay and the boards of home and
// settings say nothing heard), and keeps one sound a move.
fn gather_sound_events(sh: Shell&, out: Frame&) {
    out.sound_events.clear();
    // The computer's man crowned has a sound of its own: the side that moved, the one not
    // to move now, is the computer's.
    let gb .= sh.game.b;
    let computer_moved = sh.game.computer >= 0 && 1 - gb.pos.side == sh.game.computer;
    for c in gb.sound_events {
        let kind = if c.kind == sound_event::CROWN && computer_moved { sound_event::CROWN_COMPUTER } else { c.kind };
        sound_event::add(out.sound_events, kind, c.step);
    }
    for c in sh.puzzle.b.sound_events { sound_event::add(out.sound_events, c.kind, c.step); }
    for c in sh.lesson.b.sound_events { sound_event::add(out.sound_events, c.kind, c.step); }
    for c in sh.first.b.sound_events { sound_event::add(out.sound_events, c.kind, c.step); }
    if sh.prefs.play_sample { sound_event::add(out.sound_events, sound_event::MOVE); }
    sh.prefs.play_sample = false;
    sh.game.b.sound_events.clear();
    sh.puzzle.b.sound_events.clear();
    sh.lesson.b.sound_events.clear();
    sh.first.b.sound_events.clear();
    sh.preview.sound_events.clear();
    sh.next.sound_events.clear();
    sh.past.replay.b.sound_events.clear();
    sound_event::one_per_move(out.sound_events);
}

// The app has written the settings Frame.save asked it to.
fn wrote(sh: Shell&) { sh.changed = false; }

// What the app does with the 3D board before this frame: WANTED, KEPT, or DROPPED.
fn board3d(sh: Shell&) -> i64 {
    return if settings::raised(sh.prefs) { WANTED } else if sh.screen == SETTINGS || sh.from >= 0 { KEPT } else { DROPPED };
}

// How many squares a side the board the last frame laid out has (before the first, the
// player's draughts'): the 3D board the app gets ready.
fn board_n(sh: Shell&) -> i64 { if sh.out.layout.n > 0 { sh.out.layout.n } else { rules::VARIANTS[sh.prefs.variant].size } }

// The game's clocks count nothing until the frame after the next (game::pause): the app
// lost focus or was paused.
fn pause(sh: Shell&) { game::pause(sh.game); }

// Seconds from `now` until the app should wake to draw though nothing else wakes it, or
// -1 for none: on the game screen, a running clock's next change of what it shows, the
// computer's move once due, or a look soon for the hint's answer, which no frame of its
// own waits for (`poll` seconds).
fn wake_in(sh: Shell&, now: f64, poll: f64) -> f64 {
    guard sh.screen == GAME else { return -1.0; }
    var next = clock::until_next(sh.game.clock);
    let due = game::due(sh.game, now);
    if due >= 0.0 && (next < 0.0 || due < next) { next = due; }
    if game::awaiting(sh.game) && (next < 0.0 || next > poll) { next = poll; }
    return next;
}

// The players and the playing player's settings as the app read them at launch, before
// the development flags change any.
fn launch(sh: Shell&, prefs: settings::Settings, ps: players::Players&) {
    sh.prefs = prefs;
    sh.players = ps;
}

// After the flags: the settings put where they act, the playing player's game brought
// back with the screen it was on, and on a fresh install's first run (`first`) the sheet
// of its one player, to pick a badge.
fn open(sh: Shell&, first: bool) {
    apply_prefs(sh);
    read_game(sh);
    if first && sh.players.fresh { player_card::first_run(sh.player_card, sh.players); }
}

// The puzzles are the set of the player's draughts (puzzles::set_of), and its library of
// daily puzzles beside it. The draughts change in home's setup, in settings,
// or with the player; home, where every way to the puzzles starts, reads the other set
// then, and the picker starts at its library. The library's own switch reads it at once
// (load_set). Then today's puzzles (sync_daily).
fn sync_puzzles(sh: Shell&) {
    if sh.screen == HOME { load_set(sh); }
    if (sh.screen == HOME || sh.screen == PICKER) && sh.library != puzzles::loaded { load_library(sh); }
    sync_daily(sh);
}

// Reads the set of the player's draughts where another is loaded: no puzzle is open, and
// the picker is at its library.
fn load_set(sh: Shell&) {
    guard puzzles::set_of(sh.prefs.variant as u8) != puzzles::loaded else { return; }
    puzzles::load(sh.prefs.variant as u8);
    load_library(sh);
    sh.puzzle = puzzle::new();
    sh.theme = -1;
    apply_prefs(sh);
}

// Reads the library of daily puzzles of the set loaded, today's to be read again from it.
fn load_library(sh: Shell&) {
    puzzles::load_library(puzzles::loaded);
    sh.library = puzzles::loaded;
    sh.library_text = puzzles::library_file(puzzles::loaded);
    sh.daily.set = -1;
}

fn declare(sh: Shell&, g: gui::Gui&, area: float4, now: f64, fresh: bool) -> bool {
    sync_puzzles(sh);
    sh.from_view = view3d::View {};
    sh.to_view = view3d::View {};
    // Time away from the game screen isn't on the clock.
    if sh.screen != GAME { game::pause(sh.game); }
    // In a transition the screen left is declared first, with no pointer, then the screen
    // come to over it. The frame after it ends is drawn, at rest.
    var ended = false;
    if sh.from >= 0 && progress(sh, now) >= 1.0 {
        sh.from = -1;
        ended = true;
    }
    let was = sh.screen;
    let from = sh.from;
    let crossing = from >= 0;
    let e = board::ease(progress(sh, now)) as f32;
    var gone: board::Overlay = [];
    let first = g.quads.len;
    if crossing {
        gui::set_input_enabled(g, false);
        still(sh, g, from, area, now, gone, sh.from_layout);
        gui::set_input_enabled(g, true);
    }
    let middle = g.quads.len;
    let changed = g.input.pressed || g.input.released;
    // The 3D board not ready yet: a press is the UI's, never the board's (game and puzzle
    // touch the board only when the UI didn't take it); the panels work as ever.
    if waiting3d(sh) && g.input.pressed { g.press_on_ui = true; }
    let asked = screen_frame(sh, g, area, now, fresh, crossing);
    sh.to_layout = sh.out.layout;
    sh.mix = 1.0;
    // Between home and settings the board is home's all the way: settings show their
    // preview once the board is there, and home's board as soon as they are left, so one
    // set of pieces is ever on screen.
    sh.out.board_screen = if crossing && was == SETTINGS { from } else { was };
    if crossing { blend(sh, g, first, middle, gone, e, if sh.out.board_screen == was { sh.to_layout } else { sh.from_layout }); }
    sh.out.hole = if crossing { sh.out.layout.board } else { float4 { 0.0, 0.0, 0.0, 0.0 } };
    sh.out.tall = 0.0;
    raise(sh, g, crossing, e);
    // With no image of it yet, a mark where the 3D board goes until it shows.
    if sh.out.raised && waiting3d(sh) && !sh.shown3d {
        gui::loading_bar(g, sh.out.place, strings::get(strings::BOARD_PREPARING), sh.progress3d);
    }
    sh.out.blur = if crossing { blurred(from) + (blurred(was) - blurred(from)) * e } else { blurred(was) };
    // A switch this frame shows what was declared, and what the app fills and draws
    // agrees with it: the start of a transition, the screen left as it stands; one turned
    // round, the same moment of it the other way.
    if sh.screen != was && sh.from >= 0 { sh.mix = if crossing { 1.0 - sh.mix } else { 0.0 }; }
    return changed || asked || ended || crossing;
}

// How the boards draw kings: the 3D board's auto is a stack.
fn king_look(sh: Shell&) -> i64 {
    return if settings::raised(sh.prefs) { settings::raised_king_look(sh.prefs) } else { settings::king_look(sh.prefs) };
}

// The 3D board this frame, once both ends of a transition are declared: at rest the
// screen's view; in a transition the image drawn once through the larger end's view and
// moved from the bounds at one end to the other's, `e` of the way. An end with no 3D
// board (a puzzle's tile) gives the bounds fitted into its flat square, the image fading
// in or out there. sh.out.layout follows the drawn view, so the scene stays the same while
// the image moves.
fn raise(sh: Shell&, g: gui::Gui&, crossing: bool, e: f32) {
    sh.out.raised = false;
    sh.out.hold = crossing;
    sh.out.fade = 1.0;
    let a = if crossing { sh.from_view } else { view3d::View {} };
    let b = sh.to_view;
    let has_a = a.rect.z > 0.0;
    let has_b = b.rect.z > 0.0;
    guard has_a || has_b else { return; }
    sh.out.raised = true;
    sh.out.view = if has_a && has_b { if a.k > b.k { a } else { b } } else if has_a { a } else { b };
    // At rest the screen's flat layout stays, which its camera's view may have moved away
    // from (panel::apply_camera); in a transition the drawn view's square.
    guard crossing else {
        sh.out.place = sh.out.view.rect;
        return;
    }
    let flip = sh.out.layout.flip;
    sh.out.layout = view3d::square(sh.out.view, g.scale);
    sh.out.layout.flip = flip;
    let ra = if has_a { a.rect } else { tile_rect(sh.out.view.rect, sh.from_layout.board) };
    let rb = if has_b { b.rect } else { tile_rect(sh.out.view.rect, sh.to_layout.board) };
    sh.out.place = float4 { ra.x + (rb.x - ra.x) * e, ra.y + (rb.y - ra.y) * e, ra.z + (rb.z - ra.z) * e,
                        ra.w + (rb.w - ra.w) * e };
    let fa: f32 = if has_a { 1.0 } else { 0.0 };
    let fb: f32 = if has_b { 1.0 } else { 0.0 };
    sh.out.fade = fa + (fb - fa) * e;
    sh.out.hole = float4 { sh.out.place.x, sh.out.place.y, sh.out.place.z, 0.0 };
    sh.out.tall = sh.out.place.w;
}

// Bounds of r's shape fitted into the flat square sq (x, y, size), centered.
fn tile_rect(r: float4, sq: float4) -> float4 {
    guard r.z > 0.0 else { return float4 { sq.x, sq.y, sq.z, sq.z }; }
    let h = sq.z * r.w / r.z;
    return float4 { sq.x, sq.y + 0.5 * (sq.z - h), sq.z, h };
}

// The 3D board fitted into `room`, as large as it fits and in its middle, when it is
// chosen (else a view with no bounds), and l set to the flat square it plays on, keeping
// l's turn: home's board and settings' preview.
fn raise_in(sh: Shell&, room: float4, n: i64, u: f32, l: board::Layout&) -> view3d::View {
    guard settings::raised(sh.prefs) && room.z > 0.0 && room.w > 0.0 else { return view3d::View {}; }
    let v = view3d::fit(view3d::Camera {}, n, room, view3d::MIDDLE);
    let flip = l.flip;
    l = view3d::square(v, u);
    l.flip = flip;
    return v;
}

// Where the game puts the board and its panels, turned when the computer plays white:
// round the 3D board when it is chosen (settings::raised), seen as its camera has it at
// `now` (panel::apply_camera), else the flat board's. A mini-game's as with the moves
// hidden, since it keeps none.
fn game_layout(sh: Shell&, area: float4, u: f32, now: f64) -> panel::Layout {
    let n = rules::VARIANTS[sh.game.b.variant].size;
    let moves = sh.prefs.moves != settings::MOVES_HIDDEN && sh.game.mini < 0;
    var l = if settings::raised(sh.prefs) { panel::corners_in(area, n, u, panel::PITCH_PORTRAIT, true, true, moves) }
            else { panel::layout_in(area, n, u, true, true, moves) };
    l.board.flip = sh.game.computer == rules::WHITE || (!l.is_3d && flat_board_flipped(sh) != (flat_fade(sh, now) < 0.0));
    panel::apply_camera(l, sh.game.cam, now);
    return l;
}

// The game for this frame, `frozen` while its transition runs. Returns whether anything
// on screen changed.
fn game_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64, frozen: bool) -> bool {
    var l = game_layout(sh, area, g.scale, now);
    sh.out.layout = l.board;
    let p .= sh.prefs;
    let ev, changed = game::frame(sh.game, g, l, now, sh.out.ui_pieces, frozen);
    // Its eye turned on or off: kept in the player's file.
    if ev.lookout_toggled {
        p.lookout = sh.game.lookout_on;
        sh.changed = true;
    }
    // The view and the zoom chosen: kept too, but not a friend's game's across the table.
    if ev.camera_tapped && !sh.game.cam.across && (p.top != rig::top(sh.game.cam) || p.zoom != rig::zoomed(sh.game.cam)) {
        p.top = rig::top(sh.game.cam);
        p.zoom = rig::zoomed(sh.game.cam);
        sh.changed = true;
    }
    aimed(sh, l, sh.game.cam, now);
    // A game from the replay counts for nothing: its end and start over change nothing
    // kept, and its way out goes back to the replay. A mini-game's end keeps its best but
    // moves no skill (mini_events), and its way out goes back to their list.
    if sh.past.trial {
        if sh.game.mini >= 0 && mini_events(sh, ev, now) { return true; }
        if ev.go == game::HOME {
            leave_trial(sh, now);
            return true;
        }
        if ev.go == game::SETTINGS {
            open_settings(sh, GAME, now);
            return true;
        }
        return changed;
    }
    // A game against the computer ended: won or lost, the child meets a stronger or weaker
    // one next; drawn, the same, a game played on its level all the same.
    let gm .= sh.game;
    if ev.ended_for_history { keep_game(sh, ev.winner); }
    if ev.ended {
        let k = clamp(gm.level, game::EASY, game::HARD);
        sh.prefs.skill[k] = ai::adapt(sh.prefs.skill[k], k, ev.result, sh.prefs.played[k]);
        sh.prefs.played[k] += 1;
        if ev.result > 0 { sh.prefs.won = true; }
        sh.changed = true;
    }
    // Played again or started over: a new game, at its level's skill as it is now, and
    // counted as home's play counts one. The app asks the computer for a move only after
    // shell::frame (think::frame comes after it in the app's loop), so the computer
    // thinks at the new skill from the first move.
    if ev.restarted {
        if gm.computer >= 0 {
            gm.skill = p.skill[clamp(gm.level, game::EASY, game::HARD)];
            gm.number = p.games;
            p.games += 1;
            sh.changed = true;
        }
    }
    if ev.ended || ev.restarted { apply_prefs(sh); }
    if ev.go == game::HOME {
        go_up(sh, HOME, now);
        return true;
    }
    if ev.go == game::SETTINGS {
        open_settings(sh, GAME, now);
        return true;
    }
    return changed;
}

// Where a puzzle puts the board and its panels, turned when black is to move, so the side
// to move plays from the bottom: round the 3D board when it is chosen, as the game's.
fn puzzle_layout(sh: Shell&, area: float4, u: f32, now: f64) -> panel::Layout {
    let pl .= sh.puzzle;
    return side_layout(sh, area, u, pl.b.variant, puzzle::current(pl).start.side == rules::BLACK, pl.cam, now);
}

// The puzzle's layout, which how to play shares, for a board of `variant`, turned with
// `flip`, seen through camera `cam` at `now`: round the 3D board when it is chosen, else
// the flat board with its panels beside it. It keeps its own play panel's height in a
// small window.
fn side_layout(sh: Shell&, area: float4, u: f32, variant: u8, flip: bool, cam: rig::Rig&, now: f64,
               taller: f32 = 0.0) -> panel::Layout {
    let n = rules::VARIANTS[variant].size;
    var l = if settings::raised(sh.prefs) { panel::corners_in(area, n, u, panel::PITCH_PORTRAIT, false, false, false, taller) }
            else { panel::puzzle_in(area, n, u, taller) };
    l.board.flip = flip;
    panel::apply_camera(l, cam, now);
    return l;
}

// After a screen round a board has taken its frame: the board drawn through camera `cam`
// as the frame left it (a button tapped, a showcase drag, the board facing the side to
// move shows at once), and the 3D board's view, where it is one, for the transition.
fn aimed(sh: Shell&, l: panel::Layout&, cam: rig::Rig&, now: f64) {
    panel::apply_camera(l, cam, now);
    if l.is_3d { sh.to_view = l.view; }
}

// The puzzle for this frame. Returns whether anything on screen changed.
fn puzzle_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    let pl .= sh.puzzle;
    var l = puzzle_layout(sh, area, g.scale, now);
    sh.out.layout = l.board;
    let ev, changed = puzzle::frame(pl, g, l, now, sh.out.ui_pieces);
    aimed(sh, l, pl.cam, now);
    // Solved: the stars kept are the most it has won; one of today's, or of a Practice,
    // moves the rating the first time.
    if ev.solved && sh.practice >= 0 { practice_solved(sh, pl.won); }
    else if ev.solved && pl.daily >= 0 { daily_solved(sh, pl.daily, pl.won); }
    if ev.solved && pl.daily < 0 {
        let id = puzzle::current(pl).id;
        if pl.won > sh.prefs.stars[puzzles::loaded][id] {
            sh.prefs.stars[puzzles::loaded][id] = pl.won as u8;
            sh.changed = true;
        }
    }
    if ev.go == puzzle::PUZZLES {
        // Today's back to the library, a Practice's to its theme's page.
        if pl.daily >= 0 && sh.practice < 0 { sh.theme = -1; }
        if sh.puzzle_from == LEARN { leave_rules(sh, now); } else { go_to(sh, PICKER, now); }
    }
    if ev.go == puzzle::SETTINGS {
        open_settings(sh, PUZZLE, now);
    }
    if ev.go == puzzle::NEXT && sh.practice >= 0 {
        // On through the theme's Practice, and back to its page once it has none.
        if !play_practice(sh, sh.practice, now) { go_to(sh, PICKER, now); }
    } else if ev.go == puzzle::NEXT && pl.daily >= 0 {
        // On through today's, and after the last back to the library.
        daily_next(sh, pl.daily, now);
    } else if ev.go == puzzle::NEXT {
        // On inside the theme, and after its last back to the library.
        let i = pl.index + 1;
        if i < puzzles::all.list.len && puzzles::all.list[i].theme == sh.theme { play_puzzle(sh, i, now); }
        else if sh.puzzle_from == LEARN { leave_rules(sh, now); }
        else {
            sh.theme = -1;
            go_to(sh, PICKER, now);
        }
    }
    return changed || ev.go != puzzle::STAY;
}

// The board of the puzzle playing, small in its tile on the puzzles to pick from, which
// it grows out of and shrinks back into in a transition.
fn in_tile(sh: Shell&, spot: float4, scale: f32) -> board::Layout {
    let pl .= sh.puzzle;
    var l = board::layout_at(spot.x, spot.y, spot.z, scale, rules::VARIANTS[pl.b.variant].size);
    l.flip = puzzle::current(pl).start.side == rules::BLACK;
    return l;
}

// The puzzles to pick from declared in `area`, as the screen and a transition's still
// frame both show them: `spot` the tile the board grows out of, `variant` the switch's.
fn declare_picker(sh: Shell&, g: gui::Gui&, area: float4, spot: float4&, variant: i64&) -> i64, i64 {
    let pick, item = picker::frame(g, area, sh.prefs.stars[puzzles::loaded], sh.puzzle.index, sh.theme, spot, variant,
                                   today_of(sh), sh.puzzle.daily, shown_rating(sh));
    return pick, item;
}

// The puzzles to pick from for this frame. Returns whether anything on screen changed.
fn picker_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    sh.out.ui_pieces.clear();
    var spot = float4 { 0.0, 0.0, 0.0, 0.0 };
    var variant = sh.prefs.variant;
    let pick, item = declare_picker(sh, g, area, spot, variant);
    if pick == picker::SWITCHED {
        // The library's switch is settings' draughts: new games' too, saved as settings
        // saves it, and home's count over the set it shows. The next frame shows it.
        sh.prefs.variant = variant;
        load_set(sh);
        sh.changed = true;
    } else if pick == picker::BACK {
        go_up(sh, HOME, now);
    } else if pick == picker::PUZZLE {
        sh.puzzle_from = PICKER;
        play_puzzle(sh, item, now);
    } else if pick == picker::TODAY {
        sh.puzzle_from = PICKER;
        play_daily(sh, item, now);
    } else if pick == picker::PRACTICE {
        sh.practice = -1;           // from the page: near the rating, not the next in turn
        play_practice(sh, item, now);
    }
    // No board at rest: it lies off the screen. Coming from a puzzle, or going to one,
    // it is the puzzle's, in its tile.
    let going = pick == picker::PUZZLE || pick == picker::TODAY || (pick == picker::PRACTICE && sh.screen == PUZZLE);
    if sh.from == PUZZLE || going { sh.out.layout = in_tile(sh, spot, g.scale); }
    else { sh.out.layout = board::layout_at(-2.0 * area.z, 0.0, 0.5 * area.z, g.scale, sh.out.layout.n); }
    return pick != picker::NOTHING;
}

// A transition's frame, both screens declared, the one left's quads first..middle and
// its pieces over the UI in `gone`, at e of the way, eased: the first fades out and the
// second in, both drifting the way the board moves, and the board eases from the one's
// place to the other's, with the squares and turn of `own`, the end whose board shows.
fn blend(sh: Shell&, g: gui::Gui&, first: i64, middle: i64, gone: board::Overlay&, e: f32, own: board::Layout) {
    sh.mix = e;
    let a = sh.from_layout;
    let b = sh.to_layout;
    let way = float2 { b.board.x - a.board.x + 0.5 * (b.board.z - a.board.z),
                       b.board.y - a.board.y + 0.5 * (b.board.z - a.board.z) };
    let far = length(way);
    let drift = if far > 0.0 { way * (DRIFT * g.scale / far) } else { float2 { 0.0, 0.0 } };
    let out = drift * e;
    let into = drift * (e - 1.0);
    gui::fade(g, first, middle, 1.0 - e, out);
    gui::fade(g, middle, g.quads.len, e, into);
    sh.out.layout = board::layout_at(a.board.x + (b.board.x - a.board.x) * e, a.board.y + (b.board.y - a.board.y) * e,
                                 a.board.z + (b.board.z - a.board.z) * e, g.scale, own.n);
    sh.out.layout.flip = own.flip;
    // The pieces over the UI likewise, the screen left's first.
    var both: board::Overlay = [];
    for p in gone { add_moved_ui_piece(both, p, 1.0 - e, out); }
    for p in sh.out.ui_pieces { add_moved_ui_piece(both, p, e, into); }
    sh.out.ui_pieces = both;
}

// A piece over the UI at opacity a, moved by d.
fn add_moved_ui_piece(ui_pieces: board::Overlay&, p: board::Piece, a: f32, d: float2) {
    guard ui_pieces.len < board::OVER else { return; }
    var q = p;
    q.at.x += floor(d.x + 0.5);
    q.at.y += floor(d.y + 0.5);
    q.look.w *= a;
    ui_pieces.push(q);
}

// Settings for this frame. Returns whether anything on screen changed.
fn settings_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64, fresh: bool) -> bool {
    // The preview shows the settings as they are on opening and after each change; on
    // opening, its wrong move flashes once the board has arrived.
    // The preview in the draughts of the board settings opened over, which it stands in
    // for, so the board keeps its size: settings has no draughts of its own.
    let variant = board_of(sh, sh.back).variant;
    if fresh { settings::stage(sh.preview, sh.prefs, now + (1.0 - progress(sh, now)) * DURATION, variant); }
    let changed = board::update(sh.preview, now);
    var room = float4 { 0.0, 0.0, 0.0, 0.0 };
    let ask = settings::frame(sh.prefs, sh.out.ui_pieces, g, sh.out.layout, area, strings::current, room,
                              rules::VARIANTS[sh.preview.variant].size, sh.about);
    let v = raise_in(sh, room, sh.out.layout.n, g.scale, sh.out.layout);
    // The preview turns under a drag as home's board does; the choices, the language
    // list, and their glass take their presses first (g.press_on_ui). Not under About's card.
    let moved = !sh.prefs.about_open && drag_board(sh, g, v, room, now);
    sh.to_view = dragged_view(sh, v, room, now);
    if ask == settings::CHANGED {
        apply_prefs(sh);
        settings::stage(sh.preview, sh.prefs, now, variant);
        sh.changed = true;
    }
    if ask == settings::BACK { go_to(sh, sh.back, now); }
    return changed || moved || ask != settings::NOTHING;
}

// Home for this frame. Returns whether anything on screen changed.
fn home_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    // On the menu the board is the game as it stands; in a setup, the game its play
    // starts, set up afresh when the draughts chosen changes. The board switches at once,
    // as the column does. A tap that changes the setup shows on the next frame, the board
    // and the column together: this one shows what it declared.
    sh.showing_setup_board = sh.setup != home::NO_SETUP;
    var changed = false;
    let next = if sh.setup == home::MINI_PICK { mini_row(sh) } else { sh.prefs.variant as u8 };
    if sh.showing_setup_board && sh.next.variant != next {
        board::reset(sh.next, next);
        changed = true;
    }
    let b .= board_of(sh, HOME);
    if board::update(b, now) { changed = true; }
    let flip = board_flipped(sh, sh.setup);
    // Who's playing, or the quit's question, over the menu: home under it takes no pointer.
    let card = sh.player_card.state != player_card::CLOSED && sh.setup == home::NO_SETUP;
    let asking = sh.quitting && !card;
    if card || asking { gui::set_input_enabled(g, false); }
    var room = float4 { 0.0, 0.0, 0.0, 0.0 };
    let still = !sh.prefs.turns;
    let pick = home::frame(sh.out.ui_pieces, g, sh.out.layout, rules::VARIANTS[b.variant].size, area, sh.setup, sh.prefs, room,
                           resume(sh));
    sh.out.layout.flip = flip;
    let v = raise_in(sh, room, sh.out.layout.n, g.scale, sh.out.layout);
    if !card && !asking && drag_board(sh, g, v, room, now) { changed = true; }
    sh.to_view = dragged_view(sh, v, room, now);
    // A friend's board switched to turning, the setup's board turns once round to show it
    // (Shell.demo, twice the game's turn): the 3D board a full turn, the flat one showing
    // black's side for the middle half.
    if pick == home::CHANGED && still && sh.prefs.turns {
        rig::put(sh.demo, 0.0);
        rig::go(sh.demo, 360.0, now, 2.0 * rig::TURN);
    }
    if sh.setup != home::NO_SETUP && rig::moving(sh.demo, now) {
        let spin = rig::value(sh.demo, now);
        if sh.to_view.rect.z > 0.0 { sh.to_view = view3d::with_camera_turn(sh.to_view, view3d::Camera { turn: spin, .. }); }
        else { sh.out.layout.flip = spin > 90.0 && spin < 270.0; }
    }
    if card {
        // Home's pieces over its UI (the wordmark's crown, the player's picture) draw
        // after all the UI, so they would sit on the card: under it, home shows without
        // them.
        sh.out.ui_pieces.clear();
        gui::set_input_enabled(g, true);
        if who_card(sh, g, area, now) { changed = true; }
    }
    if asking {
        sh.out.ui_pieces.clear();
        gui::set_input_enabled(g, true);
        let ask = home::ask_quit(g, area, gui::extend_to_screen_edge(g, area, area));
        if ask == home::EXIT { sh.out.quit = true; }
        if ask == home::BACK { sh.quitting = false; }
        if ask != home::NOTHING { changed = true; }
    }
    if pick != home::NOTHING { changed = true; }
    match pick {
        home::SETTINGS => {
            open_settings(sh, HOME, now);
        },
        home::CONTINUE => { go_to(sh, GAME, now); },
        home::PUZZLES => { go_to(sh, PICKER, now); },
        home::NEW_GAME => { sh.setup = home::NEW_GAME; },
        home::MINI_GAMES => { go_to(sh, MINIS, now); },
        home::BACK => {
            if sh.setup == home::MINI_PICK { go_to(sh, sh.mini_from, now); }
            sh.setup = home::NO_SETUP;
        },
        home::CHANGED => {
            sh.changed = true;
            apply_prefs(sh);
        },
        home::EXIT => {
            if home::asks_quit() { sh.quitting = true; } else { sh.out.quit = true; }
        },
        home::PLAYERS => { player_card::open(sh.player_card); },
        home::RESULTS => { go_to(sh, RESULTS, now); },
        home::REPLAY => { open_last_game(sh, now); },
        home::LEARN => { go_to(sh, LEARN, now); },
        home::PLAY => { if sh.setup == home::MINI_PICK { play_mini(sh, now); } else { play(sh, now); } },
        _ => {},
    }
    return changed;
}

// Home's or settings' 3D board v (raise_in, fitted into `room`) seen as the drags on it
// left it, turned and tipped by the showcase's camera (rig::camera, Shell.cam): no larger
// than at rest, and smaller where its bounds at that angle would leave the room, in its
// middle.
fn dragged_view(sh: Shell&, v: view3d::View, room: float4, now: f64) -> view3d::View {
    let cam = rig::camera(sh.cam, view3d::PITCH, now);
    guard v.rect.z > 0.0 && (cam.yaw != 0.0 || cam.pitch != view3d::PITCH) else { return v; }
    return view3d::fit(cam, v.n, room, view3d::MIDDLE, v.k);
}

// A drag that starts on home's or settings' 3D board v, inside its outline as drawn and
// off the UI, turns and tips it as the game's showcase does (rig::drive, its range and
// rate); a press anywhere else does nothing new. Not in a transition, nor before the 3D
// board is ready. Called after the screen's UI is declared, so a press its controls took
// (g.press_on_ui) never moves the board. Returns whether it moved.
fn drag_board(sh: Shell&, g: gui::Gui&, v: view3d::View, room: float4, now: f64) -> bool {
    let r .= sh.cam;
    let input .= g.input;
    if input.pressed || v.rect.z <= 0.0 || sh.from >= 0 || waiting3d(sh) { r.held = false; }
    guard v.rect.z > 0.0 && sh.from < 0 && !waiting3d(sh) else { return false; }
    let on = input.pressed && !g.press_on_ui && view3d::on_board(dragged_view(sh, v, room, now), input.at);
    guard on || r.held else { return false; }
    return rig::drive(r, input.at, input.down, on, input.released, g.scale, view3d::PITCH, now);
}

// Who's playing over home for this frame, doing what it asks: switching to a player,
// adding one, saving one's picture and name, starting one again, removing one. Returns
// whether anything on screen changed.
//
// A switch, a new player, or a removal waits for the next frame's start (change_player):
// this frame has laid home out for the player as it was, and its board drawn with
// another player's pieces would be another size's, kept on screen while the 3D board is
// prepared for the new size.
fn who_card(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    let ask, index = player_card::frame(sh.player_card, sh.players, g, area, gui::extend_to_screen_edge(g, area, area));
    let w .= sh.player_card;
    if ask == player_card::SWITCH || ask == player_card::CREATE || ask == player_card::REMOVE {
        sh.card_ask = ask;
        sh.card_index = index;
    }
    if ask == player_card::SAVE { edit_player(sh, index, w.picture, w.name); }
    // A new player, or a fresh install's first, is being asked whether they know how to
    // play: asked, whatever they answer (home's How to play row, resume), once they play.
    if w.state == player_card::ASKING && !sh.prefs.first_start_done && sh.card_ask == player_card::NOTHING {
        sh.prefs.first_start_done = true;
        sh.changed = true;
    }
    match ask {
        player_card::AGAIN => { start_again(sh, index); },
        player_card::LEARN => { open_how_to_play(sh, HOME, now); },
        _ => {},
    }
    return ask != player_card::NOTHING;
}

// The card's switch, new player, or removal asked last frame (who_card), done before
// this frame lays anything out. Returns whether there was one.
fn change_player(sh: Shell&) -> bool {
    let ask = sh.card_ask;
    guard ask != player_card::NOTHING else { return false; }
    sh.card_ask = player_card::NOTHING;
    let w .= sh.player_card;
    if ask == player_card::SWITCH { switch_player(sh, sh.card_index); }
    if ask == player_card::CREATE { add_player(sh, w.picture, w.name); }
    if ask == player_card::REMOVE { remove_player(sh, sh.card_index); }
    // A new player is being asked whether they know how to play (who_card).
    if w.state == player_card::ASKING && !sh.prefs.first_start_done {
        sh.prefs.first_start_done = true;
        sh.changed = true;
    }
    return true;
}

// Whether home's board is turned with its column showing `setup`, for a child playing
// black against the computer: in the game as it stands on the menu, and in the setup
// when the computer and black are chosen, and in a mini-game's black or the king.
fn board_flipped(sh: Shell&, setup: i64) -> bool {
    return if setup == home::NEW_GAME { !sh.prefs.friend && sh.prefs.color == rules::BLACK }
           else if setup == home::MINI_PICK { !sh.prefs.friend && sh.prefs.mini_side == rules::BLACK }
           else { sh.game.computer == rules::WHITE || (!settings::raised(sh.prefs) && flat_board_flipped(sh)) };
}

// Whether a friend's game on the flat board shows black at the bottom, the board turned
// to the side to move (settings' `turns`; game.goose's rig::face).
fn flat_board_flipped(sh: Shell&) -> bool { sh.game.computer < 0 && sh.game.turns && rig::faces_far(sh.game.cam) }

// The flat board's turn in a friend's game is a fade, slow enough to follow: the pieces
// fade out over FLAT_FADE seconds still on the side they were, then in on the turned board. Returns their opacity while it runs, negative while
// they fade out (the board not yet turned), or 2 when no fade runs. The squares look the
// same turned, so only the pieces change.
let FLAT_FADE = 0.15;
fn flat_fade(sh: Shell&, now: f64) -> f32 {
    let t .= sh.game.cam.turn;
    guard !settings::raised(sh.prefs) && sh.game.computer < 0 && t.length > 0.0 else { return 2.0; }
    let e = now - t.start;
    guard e >= 0.0 && e < 2.0 * FLAT_FADE else { return 2.0; }
    if e < FLAT_FADE { return -(1.0 - e / FLAT_FADE) as f32; }
    return ((e - FLAT_FADE) / FLAT_FADE) as f32;
}

// The board a screen shows (KINDS): settings their preview, a puzzle its own (and the
// puzzles to pick from, which show it only in a transition with it), a replay its own,
// home's setup the game its play starts, the other screens the game's.
fn board_of(sh: Shell&, screen: i64) -> board::Board& {
    let kind = which(screen);
    return if screen == HOME && sh.showing_setup_board { sh.next } else if kind == SETTINGS { sh.preview }
           else if kind == PUZZLE { sh.puzzle.b } else if kind == REPLAY { sh.past.replay.b }
           else if kind == TUTORIAL { sh.lesson.b } else if kind == FIRST_STEPS { sh.first.b } else { sh.game.b };
}
fn which(screen: i64) -> i64 { KINDS[screen].board }

// The board on screen at rest.
fn board_on_screen(sh: Shell&) -> board::Board& { board_of(sh, sh.screen) }

// Fills the board this frame shows (sh.out.board_screen) for the frame at `now`, where
// sh.out.layout puts it, and returns it for the app to draw; the game's with its win
// (game::cheer), which fades with the game screen in a transition.
fn build_frame_pieces(sh: Shell&, now: f64) -> board::Board& {
    let b .= board_of(sh, sh.out.board_screen);
    b.on_table = settings::on_table(sh.prefs);
    board::build_frame_pieces(b, sh.out.layout, now);
    let k = if which(sh.out.board_screen) == GAME { abs(flat_fade(sh, now)) } else { 2.0 };
    if k < 1.0 { for &p in b.pieces { p.look.w *= k; } }
    let share = if sh.screen == GAME { sh.mix } else if sh.from == GAME { 1.0 - sh.mix } else { 0.0 };
    if share > 0.0 && which(sh.out.board_screen) == GAME { game::cheer(sh.game, sh.out.layout, now, share); }
    return b;
}

// Whether the 3D board is chosen but not ready to draw (sh.ready3d).
fn waiting3d(sh: Shell&) -> bool { settings::raised(sh.prefs) && !sh.ready3d }
