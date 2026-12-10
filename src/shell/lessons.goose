// Learn: the shell's side of its page (learning.goose), How to play (tutorial.goose),
// Rules in action (the puzzles' Learn theme, played on the puzzle screen), and First
// steps (first_steps.goose): opening each, keeping what is played in the player's file,
// and going where their ends ask. Part of the shell's namespace.
namespace shell;
import std;

// How many steps of the player's draughts' tutorial they have played.
fn learned(sh: Shell&) -> i64 { sh.prefs.learned[clamp(sh.prefs.variant, 0, rules::VARIANT_COUNT - 1)] }

// Opens how to play in the player's draughts, from `from` (LEARN, HOME, or PICKER),
// where its back goes: at the step after those played, or the first once all are.
fn open_how_to_play(sh: Shell&, from: i64, now: f64) {
    let v = sh.prefs.variant as u8;
    let done = learned(sh);
    tutorial::open(sh.lesson, v, if done < tutorial::count(v) { done } else { 0 });
    sh.lesson_from = from;
    apply_prefs(sh);
    go_to(sh, TUTORIAL, now);
}

// Opens Rules in action, the puzzles' Learn theme in the player's draughts, at its first
// puzzle without stars, or its first once all have them; its back goes to Learn.
fn open_rules(sh: Shell&, now: f64) {
    load_set(sh);
    var i = picker::first_open(sh.prefs.stars[puzzles::loaded], puzzles::LEARN);
    if i < 0 { i = picker::level_nth(puzzles::LEARN, 1, 0); } // levels count from 1
    guard i >= 0 else { return; }
    sh.puzzle_from = LEARN;
    play_puzzle(sh, i, now);
}

// Leaves Rules in action for Learn, the library left on its own page.
fn leave_rules(sh: Shell&, now: f64) {
    sh.theme = -1;
    sh.puzzle_from = PICKER;
    go_up(sh, LEARN, now);
}

// What Learn's page shows in the player's draughts.
fn learn_progress(sh: Shell&) -> learning::Progress {
    let p .= sh.prefs;
    var won = 0;
    var all = 0;
    for q in puzzles::all.list {
        guard q.theme == puzzles::LEARN else { continue; }
        won += p.stars[puzzles::loaded][q.id];
        all += 3;
    }
    return learning::Progress { how: learned(sh), how_steps: tutorial::count(p.variant as u8), won: won, stars: all,
                                sets: p.first_steps };
}

// Learn's page for this frame. Returns whether anything on screen changed.
fn learn_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    sh.out.ui_pieces.clear();
    load_set(sh);
    var variant = sh.prefs.variant;
    var got = learn_progress(sh);
    let ask, set = learning::frame(g, area, got, variant);
    // No board: it lies off the screen, as the mini-games' list's.
    sh.out.layout = board::layout_at(-2.0 * area.z, 0.0, 0.5 * area.z, g.scale, sh.out.layout.n);
    if ask == learning::SWITCHED {
        // The switch is settings' draughts, as the puzzles' library's.
        sh.prefs.variant = variant;
        load_set(sh);
        sh.changed = true;
    }
    if ask == learning::BACK { go_up(sh, HOME, now); }
    if ask == learning::HOW { open_how_to_play(sh, LEARN, now); }
    if ask == learning::RULES { open_rules(sh, now); }
    if ask == learning::SET { open_first_steps(sh, set, now); }
    return ask != learning::NOTHING;
}

// Opens First steps' set `set` at the level after those done, or the first once all are.
fn open_first_steps(sh: Shell&, set: i64, now: f64) {
    let done = sh.prefs.first_steps[clamp(set, 0, first_steps::SETS - 1)];
    first_steps::open(sh.first, set, if done < first_steps::LEVELS { done } else { 0 }, sh.prefs.variant);
    apply_prefs(sh);
    go_to(sh, FIRST_STEPS, now);
}

// Where a First steps level puts the board and its panels: How to play's layout.
fn first_steps_layout(sh: Shell&, area: float4, u: f32, now: f64) -> panel::Layout {
    return side_layout(sh, area, u, sh.first.b.variant, false, sh.first.cam, now, first_steps::taller());
}

// A First steps level for this frame: the levels done kept in the player's file, and the
// last level's ways on, Learn or its mini-game's setup. Returns whether anything on
// screen changed.
fn first_steps_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    let r .= sh.first;
    var l = first_steps_layout(sh, area, g.scale, now);
    sh.out.layout = l.board;
    let ev, changed = first_steps::frame(r, g, l, now, sh.out.ui_pieces);
    aimed(sh, l, r.cam, now);
    if ev.done > sh.prefs.first_steps[r.set] {
        sh.prefs.first_steps[r.set] = ev.done;
        sh.changed = true;
    }
    match ev.go {
        first_steps::BACK => { go_up(sh, LEARN, now); },
        first_steps::FINISHED => { go_up(sh, LEARN, now); },
        first_steps::SETTINGS => { open_settings(sh, FIRST_STEPS, now); },
        first_steps::OFFER => { open_mini_setup(sh, first_steps::OFFERS[r.set], now); },
        _ => {},
    }
    return changed || ev.go != first_steps::STAY;
}

// Opens home's setup in the mini-games' mode for mini-game `mini`, as its row on their
// list does, from First steps' or How to play's end: its back, and the game's, go to
// Learn.
fn open_mini_setup(sh: Shell&, mini: i64, now: f64) {
    sh.prefs.mini = clamp(mini, 0, game::MINIS - 1);
    sh.prefs.mini_rows = clamp(sh.prefs.mini_rows, 1, game::fewer_most(sh.prefs.variant as u8));
    go_to(sh, HOME, now);
    sh.setup = home::MINI_PICK;
    sh.mini_from = LEARN;
}

// Back from home's setup at `now`: it closes, and one opened from elsewhere goes back
// there, a mini-game's where its setup was opened (Shell.mini_from), New game's to Learn
// when How to play's end opened it (Shell.setup_from).
fn setup_back(sh: Shell&, now: f64) {
    if sh.setup == home::MINI_PICK { go_to(sh, sh.mini_from, now); }
    if sh.setup == home::NEW_GAME && sh.setup_from != HOME { go_to(sh, sh.setup_from, now); }
    sh.setup = home::NO_SETUP;
}

// Where how to play puts the board and its panels: a puzzle's layout, its play in
// portrait tall enough for back over next (tutorial::taller).
fn tutorial_layout(sh: Shell&, area: float4, u: f32, now: f64) -> panel::Layout {
    return side_layout(sh, area, u, sh.lesson.b.variant, false, sh.lesson.cam, now, tutorial::taller());
}

// How to play for this frame: the steps played kept in the player's file, and the end's
// ways on, Rules in action, home's setup, Fewer men's setup, or Learn. Returns whether
// anything on screen changed.
fn tutorial_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    let ls .= sh.lesson;
    var l = tutorial_layout(sh, area, g.scale, now);
    sh.out.layout = l.board;
    // New game's line on the end's card: the opponent its setup keeps, as Continue says one.
    let opponent = home::resume_note(if sh.prefs.friend { -1 } else { 1 }, sh.prefs.level);
    let ev, changed = tutorial::frame(ls, g, l, area, gui::extend_to_screen_edge(g, area, area), now, sh.out.ui_pieces,
                                      opponent);
    aimed(sh, l, ls.cam, now);
    let v = clamp(ls.variant as i64, 0, rules::VARIANT_COUNT - 1);
    if ev.learned > sh.prefs.learned[v] {
        sh.prefs.learned[v] = ev.learned;
        sh.changed = true;
    }
    match ev.go {
        tutorial::BACK => {
            go_up(sh, sh.lesson_from, now);
        },
        tutorial::SETTINGS => {
            open_settings(sh, TUTORIAL, now);
        },
        tutorial::RULES => {
            open_rules(sh, now);
            if sh.screen != PUZZLE { go_up(sh, LEARN, now); }
        },
        tutorial::NEW_GAME => {
            go_to(sh, HOME, now);
            sh.setup = home::NEW_GAME;
            sh.setup_from = LEARN;
        },
        tutorial::FEWER => {
            open_mini_setup(sh, game::MINI_FEWER, now);
        },
        tutorial::LEARN => {
            go_up(sh, LEARN, now);
        },
        _ => {},
    }
    return changed || ev.go != tutorial::STAY;
}
