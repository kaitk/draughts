// The mini-games' side of the shell (minis.goose's list, home's setup in their mode,
// game/mini.goose's game): the list, a mini-game started as a trial game (past.goose),
// and what its end keeps, the best. Against the computer it plays at the level's skill,
// at most ai::MINI_TOP, but never moves it. Part of the shell's namespace.
namespace shell;
import std;

// The mini-games' list for this frame. Returns whether anything on screen changed.
fn minis_screen(sh: Shell&, g: gui::Gui&, area: float4, now: f64) -> bool {
    let ask, mini = minis::frame(sh.out.ui_pieces, g, area, sh.prefs.mini_best);
    // No board: it lies off the screen, as the results'.
    sh.out.layout = board::layout_at(-2.0 * area.z, 0.0, 0.5 * area.z, g.scale, sh.out.layout.n);
    if ask == minis::BACK { go_up(sh, HOME, now); }
    if ask == minis::GAME {
        // Its choices: home's setup in the mini-games' mode, beside its board.
        sh.prefs.mini = mini;
        sh.prefs.mini_rows = clamp(sh.prefs.mini_rows, 1, game::fewer_most(sh.prefs.variant as u8));
        go_to(sh, HOME, now);
        sh.setup = home::MINI_PICK;
        sh.mini_from = MINIS;
    }
    return ask != minis::NOTHING;
}

// The row of rules::VARIANTS the mini-game chosen plays in the player's draughts.
fn mini_row(sh: Shell&) -> u8 {
    let p .= sh.prefs;
    return game::mini_row(clamp(p.mini, 0, game::MINIS - 1), p.variant as u8, p.mini_rows);
}

// Starts the mini-game chosen, as its setup stands (Settings.mini..), as a trial game:
// the game in progress set aside (park) until it is left (leave_trial). Against the
// computer it is counted, for the computer's seeds, as home's play counts a game.
fn play_mini(sh: Shell&, now: f64) {
    let p .= sh.prefs;
    if !sh.past.trial { park(sh); }
    sh.past.trial = true;
    let mini = clamp(p.mini, 0, game::MINIS - 1);
    let computer = if p.friend { -1 } else { 1 - clamp(p.mini_side, 0, 1) };
    game::start_mini(sh.game, mini, mini_row(sh), computer, p.level, ai::mini_skill(p.skill[p.level], mini_row(sh)), p.games);
    sh.game.mini_back = if sh.mini_from == LEARN { strings::LEARN_TITLE } else { strings::HOME_MINIGAMES };
    if computer >= 0 {
        p.games += 1;
        sh.changed = true;
    }
    apply_prefs(sh);
    go_to(sh, GAME, now);
    sh.setup = home::NO_SETUP;
    sh.showing_setup_board = false;
}

// A mini-game's events this frame: its end keeps the best and fills the end card's line
// (mini_ended), and moves no skill; against the computer start over or play again counts
// a game at the level's skill; the other side starts the game again from it. Returns
// whether it switched game.
fn mini_events(sh: Shell&, ev: game::Event, now: f64) -> bool {
    let gm .= sh.game;
    let p .= sh.prefs;
    if ev.ended_for_history { mini_ended(sh, game::mini_winner(gm, ev.winner)); }
    if ev.restarted && gm.computer >= 0 {
        gm.skill = ai::mini_skill(p.skill[clamp(gm.level, game::EASY, game::HARD)], gm.b.variant);
        gm.number = p.games;
        p.games += 1;
        sh.changed = true;
    }
    if ev.restarted { apply_prefs(sh); }
    guard ev.other_side else { return false; }
    p.mini_side = 1 - clamp(p.mini_side, 0, 1);
    play_mini(sh, now);
    return true;
}

// A mini-game ended, `winner` the side that won or -1: against the computer the player's
// best in its game, draughts, and side kept where it is better (the level beaten, or King's
// chase's men of four from their side), and the end card's line saying it, new or as it
// stood; with a friend nothing kept, King's chase's line its score.
fn mini_ended(sh: Shell&, winner: i64) {
    let gm .= sh.game;
    let p .= sh.prefs;
    let line .= gm.mini_line;
    line.clear();
    let mini = gm.mini;
    if gm.computer < 0 {
        if mini == game::MINI_CHASE {
            let men, king = game::chase_now(gm);
            strings::fill_in(line, strings::MINI_SCORE, [men, king]);
        }
        return;
    }
    let side = 1 - gm.computer;
    let d = settings::draughts_index(rules::VARIANTS[gm.b.variant].base);
    let was = p.mini_best[mini][d][side];
    if mini == game::MINI_CHASE {
        let men, king = game::chase_now(gm);
        let got = if side == rules::WHITE { men } else { king };
        p.mini_best[mini][d][side] = max(was, got);
        // A new best only above 0: none taken or home isn't one to cheer.
        strings::fill_in(line, if got > max(was, 0) { strings::MINI_NEW_SCORE } else { strings::MINI_BEST_SCORE }, [max(was, got)]);
    } else {
        let level = clamp(gm.level, game::EASY, game::HARD);
        let got = if winner == side { level + 1 } else { 0 };
        p.mini_best[mini][d][side] = max(was, got);
        let best = max(max(was, got), 0);
        if got > max(was, 0) { strings::fill_in_word(line, strings::MINI_FIRST_BEAT, strings::get(home::LEVEL_KEYS[level])); }
        else if best > 0 { strings::fill_in_word(line, strings::MINI_BEATEN, strings::get(home::LEVEL_KEYS[best - 1])); }
        else { line.append(strings::get(strings::MINI_NOT_WON)); }
    }
    sh.changed = true;
}
