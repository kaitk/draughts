// A player's settings, the data behind the settings screen (settings.goose), in its
// namespace: the values and their defaults, and the file they are kept in, read and
// written. They are kept across runs as a small text file per player, one `key = value`
// per line, which the app reads at start and writes after a change (players.goose): the
// player's picture and name, whether they have had the first start, the screen's
// choices but the language and the volume, which are the device's, a new game's setup (the opponent,
// and for a friend whether the board turns), the computer's
// skill at each level, which moves after each game against it, how many games ended on
// each level, how many games against it began, and the stars won in each puzzle
// (`stars.international = 1:3 4:2`, by puzzle id, the ids being a set's own, so each
// set's stars are under its variant's name; an older file's `stars` is read as
// International's).
namespace settings;
import std;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import game from "../game";
import strings from "../../strings";
import ai from "../ai";
import puzzles from "../puzzles";

// The board themes by season, as app/theme.goose numbers them, in the order the tiles
// show the seasons: winter stone, spring birch, summer sunset, autumn wood.
let SEASON_KINDS = [1, 2, 3, 0];
let SEASON_KEYS = [strings::SEASON_WINTER, strings::SEASON_SPRING, strings::SEASON_SUMMER, strings::SEASON_AUTUMN];
let SEASON_NAMES = ["winter", "spring", "summer", "autumn"];
let BY_DATE = -1;
// By the date is the background row's last tile, after the four seasons: wrapped on a
// phone in portrait the seasons keep one row and by the date goes under them, and the
// order is the same at every size, turned or not.
let BY_DATE_TILE = 4;
let FLAT = 0;                   // the 2D board
let RAISED = 1;                 // the 3D board
// A new player's board: the 3D board on a desktop, whose window has room for it, and the
// flat one on a phone or a tablet (the app sets it at launch).
var default_board = FLAT;
let SYSTEM = -1;                // the language the system's locales pick
// The volume, in percent: off on a phone or a tablet, where sound in a room is the
// exception, and at half on a desktop (the app sets it at launch). A device keeps the
// default until the volume is first changed (`volume = 50` in settings.txt), then its own.
var default_volume = 0;
let VOLUME_DEFAULT = -1;
// The raised board's material, as the file names it (`material = auto|wood|stone|carved`),
// one for every season, numbered as looks::MATERIAL_AUTO..: the season's own
// (auto), or its wood, stone, or carved board. The flat board has none.
let MATERIAL_AUTO = 0;
let MATERIAL_WOOD = 1;
let MATERIAL_STONE = 2;
let MATERIAL_CARVED = 3;
let MATERIAL_NAMES = ["auto", "wood", "stone", "carved"];
// Kings: AUTO, board::CROWN, or board::STACK, as the file names them. Auto is a crown
// on the flat board and a stack on the raised one.
let AUTO = 0;
let KING_NAMES = ["auto", "crown", "stack"];
let KING_KEYS = [strings::KINGS_AUTO, strings::KINGS_CROWN, strings::KINGS_STACK];

// The draughts a new game can be, in the order the setup shows them: the variant, its
// name, and its board; the file names it as rules::VARIANT_NAMES does. International is
// the default.
let DRAUGHTS = [rules::INTERNATIONAL, rules::BRAZILIAN, rules::RUSSIAN];
let DRAUGHTS_KEYS = [strings::VARIANT_INTERNATIONAL, strings::VARIANT_BRAZILIAN, strings::VARIANT_RUSSIAN];
let DRAUGHTS_SIZES = [strings::SIZE_10, strings::SIZE_8, strings::SIZE_8];
let DEFAULT_DRAUGHTS = rules::INTERNATIONAL;
// The computer's levels (game::EASY..) and the clocks (clock::NONE..), in the file.
let LEVEL_NAMES = ["easy", "medium", "hard"];
let SKILL_KEYS = ["skill_easy", "skill_medium", "skill_hard"];
let PLAYED_KEYS = ["played_easy", "played_medium", "played_hard"];
// The moves panel on the game screen: hidden, the moves alone, or with their marks.
let MOVES_HIDDEN = 0;
let MOVES_LIST = 1;
let MOVES_MARKS = 2;
let MOVES_NAMES = ["hidden", "list", "marks"];
// Where each level started in a file from before `played`: a skill still there has had
// no games that moved it, and starts afresh; one moved from it has had its first games.
let OLD_SKILL = [10, 40, 90];
let CLOCK_NAMES = ["none", "5+3", "10+5"];
// Puzzles a day, the parent's choice in settings.
let DAILY_COUNTS = [3, 4, 6, 8];

// The setting's count nearest n, the larger on a tie: a file from before 2026-11-16, when
// the counts were 3, 4, 5, and 10, reads 5 as 6 and 10 as 8.
fn nearest_count(n: i64) -> i64 {
    var best = DAILY_COUNTS[0];
    for c in DAILY_COUNTS { if abs(n - c) <= abs(n - best) { best = c; } }
    return best;
}

// A day's daily puzzles as a player had them: the day (days since the epoch by the local
// date, -1 for none yet), the puzzles picked, by their ids in the set's library, and the
// stars won in each, 0 while unsolved.
struct Today {
    day:    i64                    = -1,
    picked: puzzles::Day           = puzzles::Day { list: [] },
    stars:  u8[puzzles::MAX_DAILY] = [0; puzzles::MAX_DAILY],
}

struct Settings {
    // The player's picture (players::ANIMALS) and name, up to 12 characters, perhaps
    // none; and whether they have had the first start.
    picture:          i64           = 0,
    name:             players::Name = [],
    first_start_done: bool          = false,
    season:           i64           = BY_DATE, // a theme (app/theme.goose), or BY_DATE
    plain:            bool          = false,   // the plain fade in place of the photograph (`background = plain`)
    board:            i64           = FLAT,    // the Board row's: flat, or raised (the 3D board)
    material:         i64           = MATERIAL_AUTO, // and the raised board's material
    // The 3D board's own: on a table, Background's third tile, which the flat board
    // shows as photo or plain (`table = on`); and its pieces Classic, as before their
    // materials (`pieces = classic`), else the board's own material
    table:    bool = false,
    classic:  bool = false,
    turns:    bool = false,                    // the setup's: a friend's game turns the board to the side to move (`turn = on`)
    hints:    i64  = board::MISTAKES,
    lookout:  bool = false,                    // the game's lookout, its eye on whose turn's line (`lookout = on`)
    top:      bool = false,                    // the game's 3D board in the top view (`view = top`)
    zoom:     bool = false,                    // and zoomed (`zoom = on`)
    kings:    i64  = AUTO,
    language: i64  = SYSTEM, // strings::EN.., or SYSTEM; the device's, in settings.txt
    // The volume in percent, or VOLUME_DEFAULT; and muted at it (`sound = off`), the
    // speaker's tile. The device's, in settings.txt.
    volume: i64  = VOLUME_DEFAULT,
    muted:  bool = false,
    // A desktop's window filling the screen (`window = full`), as Alt+Enter or F11 last left
    // it. The device's, in settings.txt.
    full: bool = false,
    // A new game's setup, kept for the next one: against a friend or the computer
    // (`opponent = friend|computer`, the computer by default), the draughts, the level,
    // the child's pieces, the clock.
    friend:  bool = false,
    variant: i64  = DEFAULT_DRAUGHTS,
    level:   i64  = 0,          // easy
    color:   i64  = rules::WHITE, // the child's pieces against the computer
    clock:   i64  = 0,          // none
    // The computer's skill at each level (ai::adapt), the games that ended on each, and
    // the games against it so far.
    skill:  i64[3] = ai::LEVEL_SKILL,
    played: i64[3] = [0; 3],
    games:  i64    = 0,
    // The moves panel (MOVES_*), and the player's rating (ai/rating.goose) and rated games
    // against the computer by draughts (rules::RUSSIAN..).
    moves:  i64                       = MOVES_MARKS,
    rating: i64[rules::VARIANT_COUNT] = [ai::FIRST_RATING; rules::VARIANT_COUNT],
    rated:  i64[rules::VARIANT_COUNT] = [0; rules::VARIANT_COUNT],
    // The stars won in each puzzle, 1 to 3, by its set's variant (puzzles::set_of) and
    // its id; 0 for one not solved.
    stars: u8[puzzles::MAX_PUZZLES + 1][rules::VARIANT_COUNT] = [[0; puzzles::MAX_PUZZLES + 1]; rules::VARIANT_COUNT],
    // How to play: the steps played in each draughts' tutorial (`learned.russian
    // = 4`), all of them once it is done; and whether the player has won a game against
    // the computer (`won = yes`). Either takes home's How to play row away (shell::past_basics).
    learned: i64[rules::VARIANT_COUNT] = [0; rules::VARIANT_COUNT],
    won:     bool                      = false,
    // The daily puzzles, by the set's variant (puzzles::set_of): the puzzle
    // rating, 0 until it is seeded from the course's stars, and how many first solves have
    // moved it (`puzzle_rating.international = 812 14`), with `flawless` after them while
    // every one had three stars (a file without it is flawless only with none rated, as
    // before 2026-11-19); the library's puzzles had, a bit
    // each by id (`seen.international = 0:3 5:80`, the words that aren't 0 by their index,
    // in hex); and today's record (`daily.international = 20406 12:3 40:0 55:0 70:0`, the
    // day and each puzzle's library id and stars). And how many a day, DAILY_COUNTS.
    puzzle_rating:   i64[rules::VARIANT_COUNT]                      = [0; rules::VARIANT_COUNT],
    puzzle_rated:    i64[rules::VARIANT_COUNT]                      = [0; rules::VARIANT_COUNT],
    puzzle_flawless: bool[rules::VARIANT_COUNT]                     = [true; rules::VARIANT_COUNT],
    seen:            u64[puzzles::SEEN_WORDS][rules::VARIANT_COUNT] = [[0; puzzles::SEEN_WORDS]; rules::VARIANT_COUNT],
    today:           Today[rules::VARIANT_COUNT]                    = [Today {}; rules::VARIANT_COUNT],
    daily_count:     i64                                            = puzzles::DAILY_DEFAULT,
    // The mini-games' best (`mini.chase.russian = 3 2`, white's or the men's, then black's or
    // the king's), by game (game::MINI_RACE..), draughts (DRAUGHTS' order), and side: the
    // highest level beaten, 1 to 3, or King's chase's most men of four, and 0 for none won
    // yet, -1 for none played. Kept only against the computer.
    mini_best: i64[2][3][game::MINIS] = [[[-1, -1]; 3]; game::MINIS],
    // First steps' levels done in each set (`first_steps.walk = 3`), by
    // first_steps::WALK..; the same in every draughts, whose board is 8 × 8 in all.
    first_steps: i64[first_steps::SETS] = [0; first_steps::SETS],
    // The mini-game chosen on its list, and the side and Fewer men's rows its setup keeps
    // (home::choose_mini). Not in the file.
    mini:      i64 = 0,
    mini_side: i64 = 0,
    mini_rows: i64 = 1,
    // Whether settings' language list is open (settings::head). Not in the file.
    languages_open: bool = false,
    // A change of the volume to be heard: the shell plays a move at the new level. Not in
    // the file.
    play_sample: bool = false,
    // Whether settings' About card is open (about.goose), and its Copy tapped, for the app
    // to put its text on the clipboard (Frame.copy_about). Not in the file.
    about_open: bool = false,
    copy_about: bool = false,
}

// Where draughts `variant` is in DRAUGHTS, International's place for one not there.
fn draughts_index(variant: i64) -> i64 {
    for d, i in DRAUGHTS { if d == variant { return i; } }
    return 0;
}

// How the flat board draws kings: auto is a crown there.
fn king_look(s: Settings) -> i64 { if s.kings == board::STACK { board::STACK } else { board::CROWN } }

// Whether the game is played on the 3D board, chosen in the Board row.
fn raised(s: Settings) -> bool { s.board == RAISED }

// Whether the board stands on the table: the 3D board with Table as its background.
fn on_table(s: Settings) -> bool { return raised(s) && s.table; }

// Whether the season's photograph is shown, or the plain fade in its place: with plain
// the app decodes, uploads, and holds no photograph. A board on the table is never in
// front of the photograph, whose landscape behind a table grounded in a room read as odd:
// the plain fade is behind it (docs/decisions/rendering.md).
fn photo_shown(s: Settings) -> bool { !s.plain && !on_table(s) }

// How the 3D board draws kings: auto is a stack of two plain discs there.
fn raised_king_look(s: Settings) -> i64 { if s.kings == board::CROWN { board::CROWN } else { board::STACK } }

// A new player's settings: the defaults, with this device's board.
fn defaults() -> Settings {
    var s = Settings {};
    s.board = default_board;
    return s;
}

// The settings a file holds; what it lacks or doesn't know stays at the default.
fn parse(text: const u8[:]) -> Settings {
    var s = defaults();
    var skill_read = [false; 3];
    var played_read = [false; 3];
    var rest = text;
    while rest.len > 0 {
        let line, after, found = split_once(rest, '\n');
        rest = after;
        let k, v, ok = split_once(line, '=');
        guard ok else { continue; }
        let key = trim(k);
        let value = trim(v);
        if key == "picture" {
            for name, i in players::ANIMALS { if value == name { s.picture = i; } }
        }
        if key == "name" { players::set_name(s.name, value); }
        if key == "first_start" && value == "done" { s.first_start_done = true; }
        if key == "won" && value == "yes" { s.won = true; }
        if key == "season" {
            for name, i in SEASON_NAMES { if value == name { s.season = SEASON_KINDS[i]; } }
        }
        if key == "background" && value == "plain" { s.plain = true; }
        if key == "table" && value == "on" { s.table = true; }
        if key == "pieces" && value == "classic" { s.classic = true; }
        if key == "board" && value == "3d" { s.board = RAISED; }
        if key == "board" && value == "2d" { s.board = FLAT; }
        if key == "material" {
            for name, i in MATERIAL_NAMES { if value == name { s.material = i; } }
        }
        if key == "turn" && value == "on" { s.turns = true; }
        if key == "hints" && value == "moves" { s.hints = board::MOVES; }
        if key == "lookout" && value == "on" { s.lookout = true; }
        if key == "view" && value == "top" { s.top = true; }
        if key == "zoom" && value == "on" { s.zoom = true; }
        if key == "kings" {
            for name, i in KING_NAMES { if value == name { s.kings = i; } }
        }
        if key == "language" {
            for name, i in strings::LANGUAGES { if value == name { s.language = i; } }
        }
        if key == "sound" && value == "off" { s.muted = true; }
        if key == "window" && value == "full" { s.full = true; }
        if key == "opponent" && value == "friend" { s.friend = true; }
        if key == "draughts" {
            let v, known = rules::variant_named(value);
            for d in DRAUGHTS { if known && v == d { s.variant = d; } }
        }
        if key == "level" {
            for name, i in LEVEL_NAMES { if value == name { s.level = i; } }
        }
        if key == "color" && value == "black" { s.color = rules::BLACK; }
        if key == "clock" {
            for name, i in CLOCK_NAMES { if value == name { s.clock = i; } }
        }
        // A skill stays within its level's band, as adapting keeps it.
        let n, number = parse_int(value);
        for name, i in SKILL_KEYS {
            if key == name && number {
                s.skill[i] = ai::within(n, i);
                skill_read[i] = true;
            }
        }
        for name, i in PLAYED_KEYS {
            if key == name && number && n >= 0 {
                s.played[i] = n;
                played_read[i] = true;
            }
        }
        if key == "games" && number && n >= 0 { s.games = n; }
        if key == "volume" && number { s.volume = clamp(n, 0, 100); }
        if key == "moves" {
            for name, i in MOVES_NAMES { if value == name { s.moves = i; } }
        }
        let kind, of, has_of = split_once(key, '.');
        let rated_v, rated_known = rules::variant_named(of);
        if has_of && rated_known && number {
            if kind == "rating" { s.rating[rated_v] = max(n, ai::LEAST_RATING); }
            if kind == "rated" && n >= 0 { s.rated[rated_v] = n; }
            if kind == "learned" && n >= 0 { s.learned[rated_v] = n; }
        }
        if key == "daily_count" && number { s.daily_count = nearest_count(n); }
        if has_of && rated_known { parse_daily(s, kind, puzzles::set_of(rated_v), value); }
        parse_mini(s, key, value);
        let head, set_id, has_set = split_once(key, '.');
        if has_set && head == "first_steps" && number {
            for id, i in first_steps::IDS { if set_id == id { s.first_steps[i] = clamp(n, 0, first_steps::LEVELS); } }
        }
        var set = -1;
        if key == "stars" { set = rules::INTERNATIONAL; }
        let dot, rest, has_dot = split_once(key, '.');
        let named, known = rules::variant_named(rest);
        if has_dot && dot == "stars" && known { set = named; }
        if set >= 0 {
            for one in split(value, ' ') {
                let a, b, pair = split_once(one, ':');
                let id, ok_id = parse_int(a);
                let won, ok_won = parse_int(b);
                if pair && ok_id && ok_won && id >= 1 && id <= puzzles::MAX_PUZZLES && won >= 1 && won <= 3 {
                    s.stars[set][id] = won as u8;
                }
            }
        }
    }
    // No game has ended on a level, so nothing has moved its skill: it starts where the
    // level starts now.
    for i in 3 {
        if played_read[i] && s.played[i] == 0 { s.skill[i] = ai::level_skill(i); }
    }
    for i in 3 {
        guard skill_read[i] && !played_read[i] else { continue; }
        if s.skill[i] == OLD_SKILL[i] {
            s.skill[i] = ai::level_skill(i);
        } else {
            s.played[i] = ai::FIRST_GAMES;
        }
    }
    return s;
}

// A mini-game's best, `mini.<game>.<draughts> = <white's> <black's>`, into s; any other
// key is left alone.
fn parse_mini(s: Settings&, key: const u8[:], value: const u8[:]) {
    let head, rest, has = split_once(key, '.');
    guard has && head == "mini" else { return; }
    let id, name, named = split_once(rest, '.');
    let v, known = rules::variant_named(name);
    guard named && known else { return; }
    var mini = -1;
    for m, i in game::MINI { if m.id == id { mini = i; } }
    var d = -1;
    for x, i in DRAUGHTS { if x == v { d = i; } }
    guard mini >= 0 && d >= 0 else { return; }
    let most = if mini == game::MINI_CHASE { rules::CHASE_MEN } else { 3 };
    var side = 0;
    for one in split(value, ' ') {
        let n, ok = parse_int(one);
        guard ok && side < 2 else { continue; }
        s.mini_best[mini][d][side] = clamp(n, -1, most);
        side++;
    }
}

// The daily puzzles' keys of one set (Settings.puzzle_rating..): `kind` the key's part
// before the dot, `value` what follows the `=`. What doesn't read is left at the default.
fn parse_daily(s: Settings&, kind: const u8[:], set: u8, value: const u8[:]) {
    if kind == "puzzle_rating" {
        let r, rest, both = split_once(trim(value), ' ');
        let n, mark, _ = split_once(trim(rest), ' ');
        let rating, ok_r = parse_int(trim(r));
        let count, ok_n = parse_int(trim(n));
        if both && ok_r && ok_n && rating >= puzzles::LEAST_PUZZLE_RATING && count >= 0 {
            s.puzzle_rating[set] = rating;
            s.puzzle_rated[set] = count;
            s.puzzle_flawless[set] = count == 0 || trim(mark) == "flawless";
        }
    }
    if kind == "seen" {
        for one in split(value, ' ') {
            let a, b, pair = split_once(one, ':');
            let i, ok_i = parse_int(a);
            let word, ok_w = parse_uint(b, 16);
            if pair && ok_i && ok_w && i >= 0 && i < puzzles::SEEN_WORDS { s.seen[set][i] = word; }
        }
    }
    if kind == "daily" {
        var t = Today {};
        var first = true;
        for one in split(value, ' ') {
            guard one.len > 0 else { continue; }
            if first {
                let day, ok = parse_int(one);
                guard ok && day >= 0 else { return; }
                t.day = day;
                first = false;
                continue;
            }
            let a, b, pair = split_once(one, ':');
            let i, ok_i = parse_int(a);
            let won, ok_w = parse_int(b);
            guard pair && ok_i && ok_w && i >= 0 && i < puzzles::MAX_LIBRARY && won >= 0 && won <= 3 else { return; }
            guard t.picked.list.len < puzzles::MAX_DAILY else { return; }
            t.stars[t.picked.list.len] = won as u8;
            t.picked.list.push(i);
        }
        if !first { s.today[set] = t; }
    }
}

// The daily puzzles' keys of settings s (parse_daily), appended to out.
fn write_daily(s: Settings&, out: u8[>..]&) {
    format(out, "\ndaily_count = ", s.daily_count);
    for v in rules::VARIANT_COUNT {
        let name = rules::VARIANT_NAMES[v];
        if s.puzzle_rating[v] > 0 {
            format(out, "\npuzzle_rating.", name, " = ", s.puzzle_rating[v], " ", s.puzzle_rated[v]);
            if s.puzzle_flawless[v] && s.puzzle_rated[v] > 0 { out.append(" flawless"); }
        }
        var first = true;
        for word, i in s.seen[v] {
            guard word != 0 else { continue; }
            if first { format(out, "\nseen.", name, " ="); }
            format(out, " ", i, ":");
            format_uint(out, word, 16, 0, '0');
            first = false;
        }
        let t .= s.today[v];
        guard t.day >= 0 else { continue; }
        format(out, "\ndaily.", name, " = ", t.day);
        for i, k in t.picked.list { format(out, " ", i, ":", t.stars[k]); }
    }
}

// The volume, 0..1, as the slider has it: the device's, or the platform's default.
fn volume_of(s: Settings&) -> f32 { (if s.volume >= 0 { s.volume } else { default_volume }) / 100.0 }

// A player's file for settings s, appended to out: all but the language and the volume.
fn write(s: Settings, out: u8[>..]&) {
    out.append("picture = ");
    out.append(players::ANIMALS[clamp(s.picture, 0, players::ANIMALS.len - 1)]);
    if s.name.len > 0 {
        out.append("\nname = ");
        out.append(s.name[..]);
    }
    if s.first_start_done { out.append("\nfirst_start = done"); }
    if s.won { out.append("\nwon = yes"); }
    out.append("\nseason = ");
    var season = "by-date";
    for kind, i in SEASON_KINDS { if s.season == kind { season = SEASON_NAMES[i]; } }
    out.append(season);
    out.append(if s.plain { "\nbackground = plain" } else { "\nbackground = photo" });
    out.append(if s.table { "\ntable = on" } else { "\ntable = off" });
    out.append(if s.board == RAISED { "\nboard = 3d" } else { "\nboard = 2d" });
    out.append("\nmaterial = ");
    out.append(MATERIAL_NAMES[clamp(s.material, 0, MATERIAL_NAMES.len - 1)]);
    out.append(if s.classic { "\npieces = classic" } else { "\npieces = matching" });
    out.append(if s.turns { "\nturn = on" } else { "\nturn = off" });
    out.append(if s.hints == board::MOVES { "\nhints = moves" } else { "\nhints = mistakes" });
    out.append(if s.lookout { "\nlookout = on" } else { "\nlookout = off" });
    out.append(if s.top { "\nview = top" } else { "\nview = rest" });
    out.append(if s.zoom { "\nzoom = on" } else { "\nzoom = off" });
    out.append("\nkings = ");
    out.append(KING_NAMES[s.kings]);
    out.append(if s.friend { "\nopponent = friend" } else { "\nopponent = computer" });
    out.append("\ndraughts = ");
    for v in DRAUGHTS { if s.variant == v { out.append(rules::VARIANT_NAMES[v]); } }
    out.append("\nlevel = ");
    out.append(LEVEL_NAMES[s.level]);
    out.append(if s.color == rules::BLACK { "\ncolor = black" } else { "\ncolor = white" });
    out.append("\nclock = ");
    out.append(CLOCK_NAMES[s.clock]);
    for name, i in SKILL_KEYS { format(out, "\n", name, " = ", s.skill[i]); }
    for name, i in PLAYED_KEYS { format(out, "\n", name, " = ", s.played[i]); }
    format(out, "\ngames = ", s.games);
    out.append("\nmoves = ");
    out.append(MOVES_NAMES[clamp(s.moves, 0, 2)]);
    for v in rules::VARIANT_COUNT {
        guard s.rated[v] > 0 else { continue; }
        format(out, "\nrating.", rules::VARIANT_NAMES[v], " = ", s.rating[v]);
        format(out, "\nrated.", rules::VARIANT_NAMES[v], " = ", s.rated[v]);
    }
    for v in rules::VARIANT_COUNT {
        guard s.learned[v] > 0 else { continue; }
        format(out, "\nlearned.", rules::VARIANT_NAMES[v], " = ", s.learned[v]);
    }
    for m, mini in game::MINI {
        for v, d in DRAUGHTS {
            let best = s.mini_best[mini][d];
            guard best[0] >= 0 || best[1] >= 0 else { continue; }
            format(out, "\nmini.", m.id, ".", rules::VARIANT_NAMES[v], " = ", best[0], " ", best[1]);
        }
    }
    for id, i in first_steps::IDS {
        if s.first_steps[i] > 0 { format(out, "\nfirst_steps.", id, " = ", s.first_steps[i]); }
    }
    write_daily(s, out);
    for set, v in s.stars {
        var first = true;
        for won, id in set {
            guard won > 0 else { continue; }
            if first { format(out, "\nstars.", rules::VARIANT_NAMES[v], " = "); }
            else { out.append(" "); }
            format(out, id, ":", won);
            first = false;
        }
    }
    out.append("\n");
}
