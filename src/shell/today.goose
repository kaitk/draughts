// The daily puzzles in the shell (docs/architecture/puzzles.md, "Daily puzzles"): a few
// a day from the set's library, picked by the local date and the player at their puzzle
// rating, kept in the player's file (settings::Today) and read into a small table when
// the day, the set, or the player changes, never per frame. Part of the shell's namespace.
namespace shell;
import std;
import vec;

// Today's puzzles as read from the library: the set, the day, and the player (their id)
// read, and the puzzles in the order they are played. A set of -1 has it read again.
struct Daily {
    set:    i64                                   = -1,
    day:    i64                                   = -1,
    player: i64                                   = -1,
    list:   puzzles::Puzzle[..puzzles::MAX_DAILY] = [],
}

// The playing player's id, which with the date picks their puzzles; 0 with no players
// read (a test's shell).
fn playing_id(sh: Shell&) -> i64 {
    let ps .= sh.players;
    return if ps.playing < ps.list.len { ps.list[ps.playing].id } else { 0 };
}

// The player's daily puzzles in the set shown.
fn today_of(sh: Shell&) -> settings::Today& { return sh.prefs.today[puzzles::loaded]; }

// Today's puzzles ready for home and the library to show: a new day picked where the day
// differs from the one kept, and the table read where the day, the set, or the player
// changed. Only while home or the library shows and the day is known. Today is open from
// the start (docs/decisions/puzzles.md, 2026-12-05).
fn sync_daily(sh: Shell&) {
    guard sh.screen == HOME || sh.screen == PICKER else { return; }
    let set = puzzles::loaded;
    guard sh.day >= 0 else { return; }
    if today_of(sh).day != sh.day { new_day(sh); }
    let d .= sh.daily;
    guard d.set != set || d.day != today_of(sh).day || d.player != playing_id(sh) else { return; }
    // A record the library can't read (a library changed since) is picked again.
    if !read_daily(sh) {
        new_day(sh);
        read_daily(sh);
    }
}

// The themes today's puzzles may come from: Captures, and each theme the set has with a
// puzzle solved in the course or opened by the puzzle rating (puzzles::themes_by_rating).
fn opened_themes(stars: const u8[:], rating: i64) -> u64 {
    var themes = rules::bit(puzzles::CAPTURES);
    let by_rating = puzzles::themes_by_rating(rating);
    for t in puzzles::THEMES {
        guard puzzles::theme_count(puzzles::all, t) > 0 else { continue; }
        if picker::solved(stars, t) > 0 || by_rating & rules::bit(t) != 0 { themes |= rules::bit(t); }
    }
    return themes;
}

// Picks today's puzzles for the playing player in the set shown, and saves them: the
// rating seeded first if it has none (first_rating). Where the themes opened have too
// few left not had, the day is topped up with puzzles had before, picked as if none
// were, so Today never runs dry (docs/decisions/puzzles.md, 2026-12-10).
fn new_day(sh: Shell&) {
    let set = puzzles::loaded;
    let p .= sh.prefs;
    if p.puzzle_rating[set] == 0 { p.puzzle_rating[set] = first_rating(p); }
    let t .= p.today[set];
    let themes = opened_themes(p.stars[set], p.puzzle_rating[set]);
    puzzles::pick(puzzles::library, sh.day, playing_id(sh), p.puzzle_rating[set], themes, p.seen[set], p.daily_count, t.picked);
    let count = min(p.daily_count, puzzles::MAX_DAILY);
    if t.picked.list.len < count {
        var none: u64[puzzles::SEEN_WORDS] = [0; puzzles::SEEN_WORDS];
        var again = puzzles::Day { list: [] };
        puzzles::pick(puzzles::library, sh.day, playing_id(sh), p.puzzle_rating[set], themes, none, count, again);
        for id in again.list {
            guard t.picked.list.len < count else { break; }
            var taken = false;
            for x in t.picked.list { if x == id { taken = true; } }
            if !taken { t.picked.list.push(id); }
        }
    }
    t.day = sh.day;
    t.stars = [0; puzzles::MAX_DAILY];
    for id in t.picked.list { p.seen[set][id / 64] |= rules::bit(id % 64); }
    sh.daily.set = -1;
    sh.changed = true;
}

// A draughts' first puzzle rating: the best the player has in any draughts, a rating
// there or else one from its course's stars against three a puzzle, so a player who
// learned elsewhere starts where they stand there, not at the floor of a course they
// haven't played; the rating's large first steps move it quickly if that is too high.
fn first_rating(p: settings::Settings&) -> i64 {
    var best = 0;
    for v in puzzles::SETS {
        var r = p.puzzle_rating[v];
        if r == 0 {
            let c .= puzzles::course(v as u8);
            var won = 0;
            for id in c.ids { if id >= 1 && id <= puzzles::MAX_PUZZLES { won += p.stars[v][id]; } }
            r = puzzles::first_puzzle_rating(won, 3 * c.ids.len);
        }
        best = max(best, r);
    }
    return best;
}

// Reads today's puzzles from the library into sh.daily; false if one doesn't read.
fn read_daily(sh: Shell&) -> bool {
    let t .= today_of(sh);
    let d .= sh.daily;
    d.list.clear();
    d.set = puzzles::loaded;
    d.day = t.day;
    d.player = playing_id(sh);
    let text = sh.library_text;
    for id in t.picked.list {
        let pz .= d.list.push(default<puzzles::Puzzle>());
        guard puzzles::entry_by_id(text, puzzles::library, id, pz) else {
            d.list.clear();
            d.set = -1;
            return false;
        }
    }
    return true;
}

// The puzzle screen's dots: today's count and stars, with the place of the one playing.
fn show_day(sh: Shell&) {
    let t .= today_of(sh);
    sh.puzzle.day_n = t.picked.list.len;
    sh.puzzle.day_won = t.stars;
}

// Opens today's puzzle at place k at `now`, from the library through a transition, from
// another of today's at once.
fn play_daily(sh: Shell&, k: i64, now: f64 = 0.0) {
    guard k >= 0 && k < sh.daily.list.len else { return; }
    puzzle::open_daily(sh.puzzle, sh.daily.list[k], k);
    sh.practice = -1;
    show_day(sh);
    sh.theme = -1;
    go_to(sh, PUZZLE, now);
}

// Library puzzle `id` on the puzzle screen, outside today's set, for looking the library
// over (the app's --library flag): its replies, stars, and hint as any puzzle's, no
// dots, and nothing kept: no place in today's record to keep stars in, no rating moved,
// next back to the library.
fn play_library(sh: Shell&, id: i64, now: f64 = 0.0) {
    // A run's flags open it before home or the library has read the library.
    if sh.library != puzzles::loaded || sh.library_text.len == 0 { load_library(sh); }
    var pz = default<puzzles::Puzzle>();
    guard puzzles::entry_by_id(sh.library_text, puzzles::library, id, pz) else { return; }
    puzzle::open_daily(sh.puzzle, pz, puzzles::MAX_DAILY);
    sh.puzzle.day_n = 0;
    sh.practice = -1;
    sh.theme = -1;
    go_to(sh, PUZZLE, now);
}

// The puzzle rating in the set shown, as the library's and a theme's head show it: the
// one kept, or before any puzzle has moved it, the one it will start from.
fn shown_rating(sh: Shell&) -> i64 {
    let r = sh.prefs.puzzle_rating[puzzles::loaded];
    return if r > 0 { r } else { first_rating(sh.prefs) };
}

// Opens a Practice puzzle of theme t at `now`, from its page through a transition, from
// another at once: of the theme's library puzzles not had yet, one near the player's
// rating (puzzles::pick, a day of one), marked had. Once the theme has none left, one had
// before, which moves nothing: the theme's next in the library's order after the one
// just played, so each comes again before any comes twice, or coming from the page, the
// pick near the rating. False, changing nothing, where the library has none of the theme.
//
// A puzzle not had before counts as a miss as it opens (docs/decisions/puzzles.md,
// 2026-12-05): once had it can't be had again, so leaving it unsolved, or the app closed
// on it, is its first try failed. Its first solve puts the rating back as it stood
// (Shell.practice_was) and moves it by the solve instead.
fn play_practice(sh: Shell&, t: i64, now: f64 = 0.0) -> bool {
    if sh.library != puzzles::loaded || sh.library_text.len == 0 { load_library(sh); }
    let set = puzzles::loaded;
    let p .= sh.prefs;
    if p.puzzle_rating[set] == 0 { p.puzzle_rating[set] = first_rating(p); }
    var one = puzzles::Day { list: [] };
    puzzles::pick(puzzles::library, sh.day, playing_id(sh), p.puzzle_rating[set], rules::bit(t), p.seen[set], 1, one);
    let fresh = one.list.len > 0;
    if !fresh && sh.practice == t && sh.puzzle.daily >= 0 && sh.puzzle.own.id >= 1 {
        let id = next_in_theme(puzzles::library, t, sh.puzzle.own.id - 1);
        if id >= 0 { one.list.push(id); }
    }
    if one.list.len == 0 {
        var none: u64[puzzles::SEEN_WORDS] = [0; puzzles::SEEN_WORDS];
        puzzles::pick(puzzles::library, sh.day, playing_id(sh), p.puzzle_rating[set], rules::bit(t), none, 1, one);
    }
    guard one.list.len > 0 else { return false; }
    var pz = default<puzzles::Puzzle>();
    guard puzzles::entry_by_id(sh.library_text, puzzles::library, one.list[0], pz) else { return false; }
    if fresh {
        p.seen[set][one.list[0] / 64] |= rules::bit(one.list[0] % 64);
        sh.practice_was = Standing { set: set, rating: p.puzzle_rating[set], rated: p.puzzle_rated[set], flawless: p.puzzle_flawless[set] };
        rate_first_try(sh, one.list[0], 0);
    }
    sh.changed = true;
    puzzle::open_daily(sh.puzzle, pz, puzzles::MAX_DAILY);
    sh.puzzle.day_n = 0;
    sh.practice = t;
    sh.practice_rated = fresh;
    sh.theme = t;
    sh.puzzle_from = PICKER;
    go_to(sh, PUZZLE, now);
    return true;
}

// Library puzzle `id`'s theme t's next puzzle in lib's order, by difficulty, the first
// after the last; `id` itself where it is the theme's only one, -1 where it isn't in lib.
fn next_in_theme(lib: puzzles::Library&, t: i64, id: i64) -> i64 {
    let i = puzzles::place_of(lib, id);
    guard i >= 0 else { return -1; }
    let n = lib.list.len;
    for k in 1..n + 1 {
        let e = lib.list[(i + k) % n];
        if e.theme == t { return e.id; }
    }
    return -1;
}

// The puzzle rating in a set as it stood before a Practice puzzle's miss (play_practice).
struct Standing {
    set:      i64  = -1,
    rating:   i64  = 0,
    rated:    i64  = 0,
    flawless: bool = false,
}

// A Practice puzzle solved with `won` stars: its first try, counted a miss as it opened,
// moves the puzzle rating by the solve instead, from where it stood before the miss.
fn practice_solved(sh: Shell&, won: i64) {
    guard sh.practice_rated else { return; }
    sh.practice_rated = false;
    let was = sh.practice_was;
    guard was.set == puzzles::loaded else { return; }
    let p .= sh.prefs;
    p.puzzle_rating[was.set] = was.rating;
    p.puzzle_rated[was.set] = was.rated;
    p.puzzle_flawless[was.set] = was.flawless;
    rate_first_try(sh, sh.puzzle.own.id - 1, won);
}

// Library puzzle `id`'s first try, solved with `won` stars, moves the puzzle rating by
// its difficulty, the record staying flawless while every first try has three stars.
fn rate_first_try(sh: Shell&, id: i64, won: i64) {
    let set = puzzles::loaded;
    let p .= sh.prefs;
    let i = puzzles::place_of(puzzles::library, id);
    guard i >= 0 else { return; }
    p.puzzle_rating[set] = puzzles::rated(p.puzzle_rating[set], p.puzzle_rated[set], puzzles::library.list[i].difficulty,
                                          won, p.puzzle_flawless[set]);
    p.puzzle_rated[set] += 1;
    p.puzzle_flawless[set] = p.puzzle_flawless[set] && won == 3;
    sh.changed = true;
}

// Today's puzzle at place k solved with `won` stars: the most kept, and its first solve
// moves the puzzle rating by the library's difficulty of it, the record staying flawless
// while every first solve has three stars.
fn daily_solved(sh: Shell&, k: i64, won: i64) {
    let set = puzzles::loaded;
    let p .= sh.prefs;
    let t .= p.today[set];
    guard k >= 0 && k < t.picked.list.len else { return; }
    if t.stars[k] == 0 { rate_first_try(sh, t.picked.list[k], won); }
    if won > t.stars[k] { t.stars[k] = won as u8; }
    sh.changed = true;
    show_day(sh);
}

// Next on today's puzzle at place k: the one after, or after the last the library.
fn daily_next(sh: Shell&, k: i64, now: f64) {
    if k + 1 < sh.daily.list.len { play_daily(sh, k + 1, now); }
    else {
        sh.theme = -1;
        go_to(sh, PICKER, now);
    }
}
