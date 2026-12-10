// The development flags, for trying the app and for screenshots (docs/development.md,
// "Run on the Mac"): each `--name value`, but --reset-skill and --no-vsync. A field at its
// default means not given. Flags that set settings hold for the run without writing them.
namespace flags;
import std;
import vec;

// --go play: a new game from home's setup, as its play starts one; --go here: the
// replay's play from here, a game from the move it shows.
let GO_PLAY = 99;
let STEP_END = 0;           // --step end
let GO_HERE = 98;

// The most --tap flags kept: room for Russian's 60 moves each played to the end, two taps a move.
let MAX_TAPS = 256;
let MAX_KEYS = 16;
let KEY_ENTER = 9;          // in keys: Enter, after gui's STEP_UP..STEP_RIGHT
let KEY_TAB = 10;           // Tab, and Shift and Tab
let KEY_BACKTAB = 11;

struct Flags {
    width:      i64  = 1280, // --size WxH: the window, in points on the Mac
    height:     i64  = 800,
    full:       bool = false, // --size full: the desktop's window fills the screen
    theme:      i64  = -1,  // --theme wood|stone|birch|sunset: the board, else the season's
    background: i64  = -1,  // --background photo|plain|table: 0 the photograph, 1 the plain fade, 2 the 3D board's table
    pieces:     i64  = -1,  // --pieces matching|classic: 0 the board's own material, 1 classic
    board:      i64  = -1,  // --board 3d|flat: settings::RAISED or settings::FLAT
    lookout:    i64  = -1,  // --lookout on|off: the player's lookout, 1 on, 0 off
    moves:      i64  = -1,  // --moves off|list|marks: the player's move list (settings::MOVES_*)
    sheet:      bool = false, // --sheet on: the game's moves' sheet open once the taps have played
    languages:  bool = false, // --languages open: settings' language list open
    about:      bool = false, // --about open: settings' About open
    tip:        i64  = -1,  // --tip N: the tip of the game's move N (from 1) shown once the taps have played
    // --hints moves: the selected piece's targets (board::MOVES); mistakes only by default
    hints: i64 = -1,
    // --lang CODE: a language with a file in strings/, else the system's
    lang: i64 = -1,
    // --dp N: the layout N dp across its shorter side, not 800 (and the density floor
    // off unless --density-floor is given too)
    dp: i64 = -1,
    // --inset L,T,R,B: a phone's safe area in dp of the layout; x < 0 the window's own
    inset: float4 = float4 { -1.0, 0.0, 0.0, 0.0 },
    // --touch on|off: a desktop's window laid out as a touch screen, its controls as large
    // as a hand needs (gui::desktop_scale), or as a desktop's; on with --size WxH, --dp,
    // or --inset, which stand for a device, unless off is given. 1 on, 0 off, -1 not given
    touch: i64 = -1,
    // --window on: the window's pattern on the 3D board's key light (task 104), for looks
    window: bool = false,
    // --mouse X,Y: the pointer held at pixel X,Y of the window, to shoot the tile it
    // lights on a desktop (gui::hover); x < 0 the mouse's own
    mouse: float2 = float2 { -1.0, -1.0 },
    // --keys up,down,left,right,enter,tab,backtab (up to MAX_KEYS): one a frame from the
    // third drawn frame, to shoot the keys' focus
    keys: i64[..MAX_KEYS] = [],
    // --density-floor F with --display-scale S: the scale's floor (gui::scale_of), S
    // standing for the display's (the Mac's is left out: its windows are in points)
    density_floor: f32 = -1.0,
    display_scale: f32 = -1.0,
    fen:           u8[..256], // --fen POSITION: a game from there
    // --tap SQUARE (c3, d10), up to MAX_TAPS: played in order on the first frames, on the
    // game's board or the puzzle's
    taps:   u8[..3][..MAX_TAPS],
    frames: i64 = -1,       // --frames N: stop after N frames and save draughts.png
    // --screen home|game|settings|puzzles|results|replay|minis: where the run opens (home unless
    // a position, taps, a clock, or the computer are given); replay the newest game's
    screen: i64 = -1,
    // --screen friend|computer|setup: home with the setup open (home::NEW_GAME), against
    // a friend or the computer, or as the player's file has it
    setup:  i64 = home::NO_SETUP,
    friend: i64 = -1,       // 1 for --screen friend, 0 for computer
    // --mini race|chase|giveaway|fewer|hare|small|catch|two_ahead (game::MINI's ids): home's
    // setup in the mini-games' mode for that game (home::MINI_PICK), its side the one
    // --computer leaves, and --rows N Fewer men's rows;
    // --go play starts it, from --fen's position where that is given
    mini:    i64 = -1,
    rows:    i64 = -1,
    puzzle:  i64 = -1,      // --puzzle ID: that puzzle, its taps on its board
    library: i64 = -1,      // --library N: the draughts' daily library puzzle of id N - 1 (tools/puzzles.goose tempt's N), as a puzzle
    // --page THEME: the puzzles' page of that theme (puzzles::THEME_NAMES); --practice
    // THEME: a Practice puzzle of it, marked had in the player's file
    page:     i64 = -1,
    practice: i64 = -1,
    // --step N: how to play's step N (from 1), its taps on its board; --step end its end's
    // card (STEP_END). --screen tutorial opens it, --screen ask a new player's question.
    step: i64  = -1,
    ask:  bool = false,
    // --screen players: who's playing over home; --screen sheet: the playing player's sheet,
    // --screen new-player: a new player's (0, 1, 2; -1 none)
    who: i64 = -1,
    // --screen learn: Learn's page; --screen steps --set walk|king|take: First steps' set at
    // --step's level (from 1), its taps on its board
    set: i64 = -1,
    // --history FILE: the games the results screen and a replay read, in place of the
    // playing player's history (a history file's lines, shell/history.goose)
    history: u8[..512],
    ply:     i64  = -1,     // --ply N: a replay at its Nth move (0 the start), else where it opens
    best:    bool = false,  // --best on: the replay's best move shown on its board (the bulb)
    // --variant international|brazilian|russian: a new game of that draughts, and the
    // puzzles' set; with a setup open, its choice
    variant: i64 = -1,
    clock:   i64 = -1,      // --clock none|5+3|10+5: a new game with that clock
    // --computer white|black: a new game against the computer playing that side; with a
    // setup open, the child playing the other
    computer: i64 = -1,
    level:    i64 = -1,     // --level easy|medium|hard: the computer's, else the setup's last
    // --go home|settings|game|play|here|puzzles|puzzle: switches there on the second
    // frame, through its transition, once any taps have played out: game as continue
    // does, play as the setup's play (GO_PLAY), here as the replay's play from here
    // (GO_HERE, with --screen replay), puzzle from the puzzles to pick from to --puzzle ID
    // or the first
    go:   i64 = -1,
    hold: f64 = -1.0,       // --hold T: keeps a transition at T of the way, 0..1
    win:  f64 = -1.0,       // --win T: keeps a win at T seconds into its celebration
    // --card refused|offer|give-up|gave-up|agreed: the game's card in the middle (game::*_CARD),
    // or its end given up or agreed (game::BY_*, as 10 + it), from the second frame
    card: i64 = -1,
    // --wood N, --marble N, --summer N, --spring N, --autumn N, --winter N: a season's 3D
    // look by its index (looks::SUMMERS, AUTUMNS, WINTERS; wood 0..3, marble 0..8,
    // spring 0..3) over the player's material, for tuning; -1 not given
    wood:   i64 = -1,
    marble: i64 = -1,
    summer: i64 = -1,
    autumn: i64 = -1,
    winter: i64 = -1,
    spring: i64 = -1,
    // --table board|flame|on (tables::NAMES; on: the game's take, tables::for_look): the 3D
    // board on that take of the table whatever settings' Table says; -1 none
    table: i64 = -1,
    // --material auto|wood|stone|carved: the raised board's material for the run
    // (settings::MATERIAL_AUTO..), as settings' Board row sets it
    material: i64 = -1,
    // --bench N: times N of the board's frames, then quits (bench.goose)
    bench: i64 = 0,
    // --keep off: the UI and the 3D backdrop drawn as they come each frame, never kept as
    // layers (widgets::prepare, render3d::keep_backdrop), to measure their work alone
    keep: bool = true,
    // --rest S: the CPU time and memory footprint over S seconds at rest, printed once
    rest: i64 = 0,
    // --reset-skill: the playing player back to easy, the computer's skill at every level
    // at its start with the first steps to come, kept in their file; stars and games stay
    reset_skill: bool,
    // --puzzler NAME:RATING: that player playing, made if there is none, their Learn solved
    // and a puzzle of each other theme, their puzzle rating RATING, and today's record
    // cleared, in --variant's draughts if given; kept in their file (dev::puzzler)
    puzzler_name:   u8[..32] = [],
    puzzler_rating: i64      = -1,
    // --aa off|msaa|smaa (ngfx also ssaa): the 3D pass's antialiasing (render3d::aa_named);
    // render3d::AA without it or with a name the renderer hasn't
    aa: u8[..8] = [],
    // --no-vsync: presents without waiting for the display, to measure frames uncapped
    no_vsync: bool,
}

// The flags in a program's arguments; one it doesn't know, or a value it can't read, is
// left out.
fn parse(argv: u8[:][>..]) -> Flags {
    var f = Flags { .. };
    var sized = false;      // --size WxH given, standing for a device's screen
    var i = 1;
    while i < argv.len {
        let a = argv[i];
        if a == "--reset-skill" {
            f.reset_skill = true;
            i += 1;
            continue;
        }
        if a == "--no-vsync" {
            f.no_vsync = true;
            i += 1;
            continue;
        }
        guard i + 1 < argv.len else { break; }
        let v = argv[i + 1];
        i += 2;
        if a == "--size" {
            let w, h, found = split_once(v, "x");
            let x, ok_x = parse_int(w);
            let y, ok_y = parse_int(h);
            if found && ok_x && ok_y { f.width = x; f.height = y; sized = true; }
            if v == "full" { f.full = true; }
        }
        if a == "--theme" && theme::by_name(v) >= 0 { f.theme = theme::by_name(v); }
        if a == "--background" && v == "photo" { f.background = 0; }
        if a == "--background" && v == "plain" { f.background = 1; }
        if a == "--background" && v == "table" { f.background = 2; }
        if a == "--pieces" && v == "matching" { f.pieces = 0; }
        if a == "--pieces" && v == "classic" { f.pieces = 1; }
        if a == "--board" && v == "3d" { f.board = settings::RAISED; }
        if a == "--board" && v == "flat" { f.board = settings::FLAT; }
        if a == "--material" { for name, k in settings::MATERIAL_NAMES { if v == name { f.material = k; } } }
        if a == "--lookout" && v == "on" { f.lookout = 1; }
        if a == "--lookout" && v == "off" { f.lookout = 0; }
        if a == "--moves" && v == "off" { f.moves = settings::MOVES_HIDDEN; }
        if a == "--sheet" && v == "on" { f.sheet = true; }
        if a == "--languages" && v == "open" { f.languages = true; }
        if a == "--about" && v == "open" { f.about = true; }
        if a == "--best" && v == "on" { f.best = true; }
        if a == "--tip" {
            let n, ok = parse_int(v);
            if ok && n >= 1 { f.tip = n - 1; }
        }
        if a == "--moves" && v == "list" { f.moves = settings::MOVES_LIST; }
        if a == "--moves" && v == "marks" { f.moves = settings::MOVES_MARKS; }
        if a == "--keep" && v == "off" { f.keep = false; }
        if a == "--hints" && v == "moves" { f.hints = board::MOVES; }
        if a == "--lang" { f.lang = strings::pick(v); }
        if a == "--dp" {
            let n, ok = parse_int(v);
            if ok && n >= 200 { f.dp = n; }
        }
        if a == "--inset" {
            var rest: const u8[:] = v;
            var d:    f32[4]      = [0.0; 4];
            var good = true;
            for k in 4 {
                let part, after, more = split_once(rest, ',');
                let x, ok = parse_flt(part);
                good = good && ok && more == (k < 3);
                d[k] = x as f32;
                rest = after;
            }
            if good { f.inset = float4 { max(d[0], 0.0), max(d[1], 0.0), max(d[2], 0.0), max(d[3], 0.0) }; }
        }
        if a == "--touch" && v == "on" { f.touch = 1; }
        if a == "--touch" && v == "off" { f.touch = 0; }
        if a == "--window" && v == "on" { f.window = true; }
        if a == "--mouse" {
            let xs, ys, found = split_once(v, ",");
            let x, ok_x = parse_flt(xs);
            let y, ok_y = parse_flt(ys);
            if found && ok_x && ok_y && x >= 0.0 && y >= 0.0 { f.mouse = float2 { x as f32, y as f32 }; }
        }
        if a == "--keys" {
            var rest: const u8[:] = v;
            while rest.len > 0 && f.keys.len < MAX_KEYS {
                let part, after, more = split_once(rest, ",");
                let k = if part == "up" { gui::STEP_UP } else if part == "down" { gui::STEP_DOWN } else if part == "left" { gui::STEP_LEFT }
                        else if part == "right" { gui::STEP_RIGHT } else if part == "enter" { KEY_ENTER }
                        else if part == "tab" { KEY_TAB } else if part == "backtab" { KEY_BACKTAB } else { gui::STEP_NONE };
                if k != gui::STEP_NONE { f.keys.push(k); }
                rest = if more { after } else { "" };
            }
        }
        if a == "--density-floor" {
            let x, ok = parse_flt(v);
            if ok { f.density_floor = x as f32; }
        }
        if a == "--display-scale" {
            let x, ok = parse_flt(v);
            if ok { f.display_scale = x as f32; }
        }
        if a == "--fen" && v.len <= 256 {
            f.fen.clear();
            f.fen.append(v);
        }
        if a == "--tap" && v.len >= 2 && v.len <= 3 && f.taps.len < MAX_TAPS {
            let t .= f.taps.push([]);
            t.append(v);
        }
        if a == "--frames" {
            let n, ok = parse_int(v);
            if ok { f.frames = n; }
        }
        if a == "--screen" {
            f.screen = if v == "game" { shell::GAME } else if v == "settings" { shell::SETTINGS }
                       else if v == "puzzles" { shell::PICKER } else if v == "results" { shell::RESULTS }
                       else if v == "replay" { shell::REPLAY } else if v == "tutorial" { shell::TUTORIAL }
                       else if v == "minis" { shell::MINIS } else if v == "learn" { shell::LEARN }
                       else if v == "steps" { shell::FIRST_STEPS }
                       else { shell::HOME };
            if v == "ask" { f.ask = true; }
            if v == "players" { f.who = 0; }
            if v == "sheet" { f.who = 1; }
            if v == "new-player" { f.who = 2; }
            if v == "friend" || v == "computer" || v == "setup" { f.setup = home::NEW_GAME; }
            if v == "friend" { f.friend = 1; }
            if v == "computer" { f.friend = 0; }
        }
        if a == "--mini" { for m, i in game::MINI { if v == m.id { f.mini = i; } } }
        if a == "--rows" {
            let n, ok = parse_int(v);
            if ok { f.rows = n; }
        }
        if a == "--history" && v.len < 512 {
            f.history.clear();
            f.history.append(v);
        }
        if a == "--ply" {
            let n, ok = parse_int(v);
            if ok { f.ply = n; }
        }
        if a == "--puzzle" {
            let n, ok = parse_int(v);
            if ok { f.puzzle = n; }
        }
        if a == "--puzzler" {
            let name, rating_text, has = split_once(v, ':');
            let n, ok = parse_int(rating_text);
            if has && ok && n > 0 && name.len > 0 && name.len <= 32 {
                f.puzzler_name.clear();
                f.puzzler_name.append(name);
                f.puzzler_rating = n;
            }
        }
        if a == "--library" {
            let n, ok = parse_int(v);
            if ok && n >= 1 { f.library = n; }
        }
        if a == "--set" { for id, i in first_steps::IDS { if v == id { f.set = i; } } }
        if a == "--page" { for name, i in puzzles::THEME_NAMES { if v == name { f.page = i; } } }
        if a == "--practice" { for name, i in puzzles::THEME_NAMES { if v == name { f.practice = i; } } }
        if a == "--step" {
            let n, ok = parse_int(v);
            if ok && n >= 1 { f.step = n; }
            if v == "end" { f.step = STEP_END; }
        }
        if a == "--variant" {
            let named, known = rules::variant_named(v);
            for d in settings::DRAUGHTS { if known && named == d { f.variant = d; } }
        }
        if a == "--clock" { for name, k in settings::CLOCK_NAMES { if v == name { f.clock = k; } } }
        if a == "--computer" { f.computer = if v == "white" { rules::WHITE } else { rules::BLACK }; }
        if a == "--level" { for name, k in settings::LEVEL_NAMES { if v == name { f.level = k; } } }
        if a == "--go" {
            f.go = if v == "settings" { shell::SETTINGS } else if v == "game" { shell::GAME }
                   else if v == "play" { GO_PLAY } else if v == "here" { GO_HERE } else if v == "puzzles" { shell::PICKER }
                   else if v == "puzzle" { shell::PUZZLE } else { shell::HOME };
        }
        if a == "--hold" {
            let n, ok = parse_flt(v);
            if ok { f.hold = clamp(n, 0.0, 1.0); }
        }
        if a == "--card" {
            f.card = if v == "refused" { game::REFUSED_CARD } else if v == "offer" { game::OFFER_CARD }
                     else if v == "give-up" { game::GIVE_UP_CARD } else if v == "gave-up" { 10 + game::BY_GIVING_UP }
                     else if v == "agreed" { 10 + game::BY_AGREEMENT } else { -1 };
        }
        if a == "--win" {
            let n, ok = parse_flt(v);
            if ok { f.win = max(n, 0.0); }
        }
        if a == "--wood" || a == "--marble" || a == "--summer" || a == "--spring" || a == "--autumn"
           || a == "--winter" {
            let n, ok = parse_int(v);
            if ok && a == "--wood" { f.wood = n; }
            if ok && a == "--marble" { f.marble = n; }
            if ok && a == "--summer" { f.summer = clamp(n, 0, looks::SUMMERS - 1); }
            if ok && a == "--spring" { f.spring = n; }
            if ok && a == "--autumn" { f.autumn = clamp(n, 0, looks::AUTUMNS - 1); }
            if ok && a == "--winter" { f.winter = clamp(n, 0, looks::WINTERS - 1); }
        }
        // --taken stacks|row|heap|towers: how what each side has taken lies on the table
        // (taken3d::TABLE_LAYOUTS; towers the game's own).
        if a == "--taken" {
            for name, i in taken3d::NAMES { if v == name { taken3d::table_layout = taken3d::TABLE_LAYOUTS[i]; } }
        }
        if a == "--table" {
            f.table = if v == "on" { tables::FLAME } else { -1 };
            for name, i in tables::NAMES { if v == name { f.table = i; } }
        }
        if a == "--rest" {
            let n, ok = parse_int(v);
            if ok { f.rest = clamp(n, 1, 600); }
        }
        if a == "--aa" && v.len <= 8 { f.aa.resize(0); f.aa.append(v); }
        if a == "--bench" {
            let n, ok = parse_int(v);
            if ok { f.bench = clamp(n, 1, 1000); }
        }
    }
    if f.touch < 0 && (sized || f.dp > 0 || f.inset.x >= 0.0) { f.touch = 1; }
    return f;
}
