// Home, the title menu (prototypes/home.html; rendering.md, "Home"): the board as the
// game stands beside one glass column, a sheet in portrait, holding the wordmark and the
// menu's rows, or a new game's setup (prototypes/setup.html). The way out, an X or a Quit
// row, and the player's chip, which opens who's playing (player_card.goose), sit off the
// column at the board's side.
namespace home;
import std;
import vec;

import rules from "../rules";
import board from "../board";
import gui from "../gui";
import game from "../game";
import strings from "../../strings";
import puzzles from "../puzzles";

// What home asks for: the shared asks (gui::ASK_NOTHING..), and home's own, on from
// gui::ASK_OWN. NEW_GAME is also whether the setup is open (Shell.setup), NO_SETUP when
// it isn't.
let NOTHING = gui::ASK_NOTHING;
let SETTINGS = gui::ASK_SETTINGS;
let BACK = gui::ASK_BACK;   // from a setup to the menu
let CHANGED = gui::ASK_CHANGED; // a choice in the setup
let CONTINUE = gui::ASK_OWN;
let NEW_GAME = gui::ASK_OWN + 1; // the setup
let PLAY = gui::ASK_OWN + 2; // a new game as the setup stands
let PUZZLES = gui::ASK_OWN + 3;
let EXIT = gui::ASK_OWN + 4; // close the app
let PLAYERS = gui::ASK_OWN + 5; // who's playing
let RESULTS = gui::ASK_OWN + 6; // the games played (results.goose)
let LEARN = gui::ASK_OWN + 7; // Learn's page
let REPLAY = gui::ASK_OWN + 8; // the last game's replay
let MINI_GAMES = gui::ASK_OWN + 9; // the mini-games' list (minis.goose)
let MINI_PICK = gui::ASK_OWN + 10; // the setup in the mini-games' mode: the choice before one (Settings.mini)
let NO_SETUP = NOTHING;

// Whether home shows its way out: not on iOS, where an app never closes itself (the app
// sets it at launch).
var closable = true;

// The menu's rows by name, each its own widget id (ROW_IDS + the name), and the order
// they show in (`shows`): `ORDER` while the player is learning, Learn third and the games
// last; `PAST_ORDER` once they are past the basics (Resume.past), the games third and
// Learn last. The last is the row a short screen's menu scrolls to (layout's `scroll`).
// Settings and Quit come after them.
let CONTINUE_ROW = 0;       // continue, or Replay in its place
let LEARN_ROW = 1;          // Learn, lit while the player is learning
let NEW_GAME_ROW = 2;
let PUZZLES_ROW = 3;
let MINI_GAMES_ROW = 4;
let RESULTS_ROW = 5;        // the games played, the player's rating its note
let ROWS = 6;               // how many names
let ORDER = [CONTINUE_ROW, NEW_GAME_ROW, LEARN_ROW, PUZZLES_ROW, MINI_GAMES_ROW, RESULTS_ROW];
let PAST_ORDER = [CONTINUE_ROW, NEW_GAME_ROW, RESULTS_ROW, PUZZLES_ROW, MINI_GAMES_ROW, LEARN_ROW];

// The widget ids, from gui::HOME_IDS, each on from the one before by as many as it takes,
// so no two meet; test/gui/ids keeps IDS_END inside home's range.
let GEAR_ID = gui::HOME_IDS;        // settings' gear beside the wordmark
let ROW_IDS = GEAR_ID + 1;          // the menu's named rows, ROWS of them, the games among them,
let RESULTS_ID = ROW_IDS + RESULTS_ROW;
let SETTINGS_ID = ROW_IDS + ROWS;   // settings,
let QUIT_ROW_ID = SETTINGS_ID + 1;  // and Quit as rows
let CHIP_ID = QUIT_ROW_ID + 1;      // the player's chip
let CROSS_ID = CHIP_ID + 1;         // the way out, the X
let MENU_LIST = CROSS_ID + 1;       // the rows' scrolling list (gui::scroll_begin)
let QUIT_OUTSIDE_ID = MENU_LIST + 1; // a desktop's quit question: round its card,
let QUIT_CARD_ID = QUIT_OUTSIDE_ID + 1; // the card,
let QUIT_CANCEL_ID = QUIT_CARD_ID + 1; // cancel,
let QUIT_ID = QUIT_CANCEL_ID + 1;   // and quit
let SETUP_LIST = QUIT_ID + 1;       // the setup's choices' scrolling list
let SETUP_BACK_ID = SETUP_LIST + 1;
let AGAINST_IDS = SETUP_BACK_ID + 1; // the setup's tiles: whom to play, four,
let DRAUGHTS_IDS = AGAINST_IDS + 4; // the draughts (settings::DRAUGHTS), three,
let COLOR_IDS = DRAUGHTS_IDS + 3;   // the child's color, two,
let TURNS_IDS = COLOR_IDS + 2;      // or a friend's board turning or not,
let CLOCK_IDS = TURNS_IDS + 2;      // the clocks, three,
let PLAY_ID = CLOCK_IDS + 3;        // and play;
let ROWS_IDS = PLAY_ID + 1;         // a mini-game's setup's rows of men (Fewer men), game::fewer_most at most
let IDS_END = ROWS_IDS + rules::FEWER_ROWS;

// The last row (the games while learning, Learn past the basics), before settings and Quit
// where they are rows. The menu's height is reckoned without it (menu_height); where it
// fits with it the menu grows by a row, and where it would leave the screen (a landscape
// phone) or, in portrait, leave the board's room under the chip's row less than
// BOARD_LEAST of the width tall (a phone), the menu keeps its height and its rows scroll
// under the wordmark, the lowest fading out at the foot to show there are more
// (layout's `scroll`, menu). 48%: an upright tablet less its navigation bar leaves the room 50% of the width with
// every row, the iPhone 13 mini 28% (46% without continue's row), too small a board.
let BOARD_LEAST = 0.48;
let SHEET_GAP = 16.0;       // dp the portrait menu's board keeps above the sheet
let FADE = 72.0;            // dp at the list's foot over which a row fades out
let PEEK = 60.0;            // dp of the next row a scrolling menu shows, its word in it
let ROW_GAP = 2.0;
// A small window (gui::compact): the menu's rows and the wordmark's row lower,
// the sheet's rim thinner, so the board keeps a room above it.
let ROW_COMPACT = 72.0;
let MARK_COMPACT = 64.0;
let RIM_COMPACT = 20.0;
fn row_h(small: bool) -> f32 { if small { min(ROW_COMPACT, gui::tap_size()) } else { gui::tap_size() } }
fn mark_h(small: bool) -> f32 { if small { MARK_COMPACT } else { MARK_H } }
let MARK_H = 72.0;          // the wordmark's row
let MARK_GAP = 34.0;        // under it in landscape; 14 beside settings' gear, down to 4
let DESKTOP_MARK_GAP = 56.0; // under it on a desktop's column
let GEAR_ICON = 40.0;       // settings' gear beside the wordmark, alone in a tap over its row's height
let MARGIN = 16.0;          // dp the menu keeps from the screen's top and foot at least
let EDGE = 24.0;            // the way out, a round tap in the top right, this far from both edges,
let CROSS = 34.0;           // its X, bare (clear until pressed)
let CHIP_FACE = 64.0;       // the player's chip: their badge in a tap, the name
let CHIP_GAP = 12.0;        // beside it in the row labels' face, this past the badge's tap, on a glass pill
let CHIP_PILL = 16.0;       // the pill's room either side of the name,
let CHIP_PILL_H = 49.0;     // its height (the face's 30 dp, 9 above and 10 below),
let CHIP_RADIUS = 22.0;     // its corners,
let CHIP_PAD = 40.0;        // and the tap's end, this past the name's

// The setup's parts, in dp: back and the title, and play are gui::tap_size() tall, the
// tiles with their icon over their word gui::stacked_tile_height().
let HEAD_GAP = 18.0;
let GROUP_H = 34.0;         // a choice's dim name over its tiles,
let FIRST_GROUP_H = 26.0;   // the first's, under the head's gap
let BOARD_TILE_H = 128.0;   // a draughts tile: its board at the start, name, and size
let MINI_SIZE = 64.0;       // that board
let SHORT_TILE_H = 96.0;    // a mini-game's draughts tile where the full ones leave no room (Fit.short)
let SHORT_MINI = 40.0;      // its board, and Fewer men's rows tiles' (a stacked tile tall)
let SPLIT_GAP = 24.0;       // between a mini-game's setup's two columns (Fit.split)
let SPLIT_W = 300.0;        // the second's width at most
let TILE_GAP = 10.0;
let PLAY_GAP = 18.0;
let PLAY_UP_GAP = 12.0;     // between back and play where play is in the head row
let SETUP_MARGIN = 8.0;     // the least the setup keeps from the safe area's top and foot before it scrolls
let COLUMN_W = 360.0;       // the column's content in landscape;
let GEAR_W = 440.0;         // the menu's with the gear beside the wordmark;
let SETUP_W = 400.0;        // the setup's, its first row's four tiles each a tap wide
// On a desktop (gui::desktop_scale) the column's content starts DESKTOP_TOP dp from the
// top rather than centered down it, and is DESKTOP_COLUMN_W dp wide at least, so the
// menu doesn't float in a large window's middle and the setup's choices have room.
let DESKTOP_TOP = 40.0;
let DESKTOP_COLUMN_W = 440.0;

let LEVEL_KEYS = [strings::PICK_EASY, strings::PICK_MEDIUM, strings::PICK_HARD];
// New game's note: the last opponent, the computer's level or a friend.
let LEVEL_NOTES = [strings::LEVEL_EASY, strings::LEVEL_MEDIUM, strings::LEVEL_HARD];

// Where the way out is in the safe area `area`: its top right.
fn corner(area: float4, u: f32) -> float4 {
    float4 { area.x + area.z - (EDGE + gui::tap_size()) * u, area.y + EDGE * u, gui::tap_size() * u, gui::tap_size() * u }
}

// How far in dp the gear's tap reaches over and under the wordmark's row: 8, 12 in a
// small window, none where the tap is no taller than the row (a desktop).
fn reach(small: bool) -> f32 { max(0.0, 0.5 * (gui::tap_size() - mark_h(small))) }

// The gap under the wordmark in dp: MARK_GAP with settings a row of its own,
// DESKTOP_MARK_GAP on a desktop; 14 beside the gear, less where the area's `height`
// would leave the gear's reach over the wordmark's row off the screen, but never under
// that reach, so the gear's tap keeps off the first row's (a landscape phone at 480 dp
// less its gesture bar: row_gap gives way instead).
fn mark_gap(gear: bool, rows: i64, height: f32, u: f32, small: bool = false) -> f32 {
    guard gear else { return if gui::desktop_scale > 0.0 { DESKTOP_MARK_GAP } else { MARK_GAP }; }
    guard !small else { return reach(true); }
    return clamp(height / u - reach(false) - (MARK_H + rows * gui::tap_size() + (rows - 1) * ROW_GAP), reach(false), 14.0);
}

// The gap between the menu's rows in dp: ROW_GAP, less, down to none, where the gap
// under the wordmark can't give way any further (mark_gap).
fn row_gap(gear: bool, rows: i64, height: f32, u: f32, small: bool = false) -> f32 {
    guard gear && !small else { return ROW_GAP; }
    let left = height / u - reach(false) - MARK_H - mark_gap(gear, rows, height, u) - rows * gui::tap_size();
    return clamp(left / (rows - 1), 0.0, ROW_GAP);
}

// How tall the menu is in an area `height` tall, with settings a row of its own or the
// gear beside the wordmark.
fn menu_height(gear: bool, rows: i64, height: f32, u: f32, small: bool = false, quit: bool = false) -> f32 {
    let more = if quit { 2 } else { 1 };
    let n = if gear { rows } else { rows + more };
    return (mark_h(small) + mark_gap(gear, rows, height, u, small) + n * row_h(small)
            + (n - 1) * row_gap(gear, rows, height, u, small)) * u;
}

// Whether settings is the gear beside the wordmark: in portrait, and in a landscape too
// short for the menu with it as a row (a phone).
fn gear_beside(landscape: bool, rows: i64, height: f32, u: f32) -> bool {
    return !landscape || menu_height(false, rows, height, u) > height - 2.0 * MARGIN * u;
}

// Whether the way out is Quit, a last row under settings: on a desktop (gui::desktop_scale),
// where home shows its way out, in landscape with settings a row and room for one more.
fn quit_row(landscape: bool, rows: i64, height: f32, u: f32, small: bool = false) -> bool {
    guard closable && gui::desktop_scale > 0.0 && landscape && !gear_beside(true, rows, height, u) else { return false; }
    return menu_height(false, rows, height, u, small, true) <= height - 2.0 * MARGIN * u;
}

// How tall the setup's choices are in dp: their groups, each a dim name over its tiles. In
// the mini-games' mode (`setup` MINI_PICK, the game Settings.mini): the goal's line, whom
// to play, the draughts where the game's depend on them, the side or the board's turning,
// and Fewer men's rows, each as the room has them (`f`, mini_fit).
let GOAL_H = 30.0;
fn choices_height(setup: i64 = NEW_GAME, mini: i64 = 0, f: Fit = Fit {}) -> f32 {
    guard setup == MINI_PICK else { return FIRST_GROUP_H + 3.0 * GROUP_H + 3.0 * gui::stacked_tile_height() + BOARD_TILE_H; }
    return first_choices_height(mini, f) + last_choices_height(mini);
}

// A mini-game's first choices in dp: the goal's line, whom to play, and the draughts; the
// first of a split setup's two columns under its head (Fit.split).
fn first_choices_height(mini: i64, f: Fit) -> f32 {
    let m = clamp(mini, 0, game::MINIS - 1);
    let kinds = if game::MINI[m].draughts { GROUP_H + (if f.short { SHORT_TILE_H } else { BOARD_TILE_H }) } else { 0.0 };
    return f.goal + FIRST_GROUP_H + gui::stacked_tile_height() + kinds;
}

// And its last in dp: the side or the board's turning, and Fewer men's rows, their tiles
// a stacked tile tall, each board SHORT_MINI across.
fn last_choices_height(mini: i64) -> f32 {
    let m = clamp(mini, 0, game::MINIS - 1);
    let rows = if m == game::MINI_FEWER { GROUP_H + gui::stacked_tile_height() } else { 0.0 };
    return GROUP_H + side_tile_height(m) + rows;
}

// How a mini-game's setup fits its room (mini_fit): the goal's line, in dp, one line or
// two where even the small face is too wide for one (task 113's testers, 2026-12-05); its draughts' tiles
// short where the full ones leave a portrait sheet no board or overrun a landscape
// column; and in a phone's landscape too short for one column, two (`split`), the second
// `side_w` dp wide holding the side, the rows and play, so the head keeps the game's
// name and nothing scrolls, where New game's setup moves play into the head instead
// (play_up).
struct Fit {
    goal:   f32  = GOAL_H,
    short:  bool = false,
    split:  bool = false,
    side_w: f32  = 0.0,
}

// The goal's line's height in dp in a column w pixels wide: one line, in the body face or
// the small one (goal_line), or a second where even the small face doesn't fit one.
fn goal_height(g: gui::Gui&, mini: i64, w: f32) -> f32 {
    let goal = strings::get(game::mini_goal(clamp(mini, 0, game::MINIS - 1)));
    guard gui::text_width(g, gui::SMALL, goal) > w - 4.0 * g.scale else { return GOAL_H; }
    return GOAL_H + (g.faces[gui::BODY].ascent - g.faces[gui::BODY].descent) / g.scale;
}

// How the mini-games' setup fits the safe area `area` (Fit); New game's, and the menu,
// as they are.
fn mini_fit(g: gui::Gui&, area: float4, setup: i64, mini: i64) -> Fit {
    var f = Fit {};
    guard setup == MINI_PICK else { return f; }
    let u = g.scale;
    let landscape = area.z >= area.w;
    let column: f32 = if gui::desktop_scale > 0.0 { max(SETUP_W, DESKTOP_COLUMN_W) } else { SETUP_W };
    f.goal = goal_height(g, mini, if landscape { column * u } else { area.z - 64.0 * u });
    let room = area.w - 2.0 * SETUP_MARGIN * u;
    if landscape {
        guard setup_height(u, setup, mini, f) > room else { return f; }
        f.short = true;
        guard setup_height(u, setup, mini, f) > room && gui::phone(area, u) else { return f; }
        // Two columns: the first as wide as one, the second the rest up to the way out.
        f.short = false;
        f.split = true;
        f.side_w = min(SPLIT_W, area.z / u - 40.0 - column - SPLIT_GAP - (EDGE + gui::tap_size() + 16.0));
        return f;
    }
    let clear = (EDGE + gui::tap_size() + 16.0) * u;
    let stage = area.w - setup_height(u, setup, mini, f) - 64.0 * u;
    let size, y = sheet_board(area.z, stage, u, area.w, clear);
    f.short = size < board::SMALLEST * u;
    return f;
}

// How tall a mini-game's side tiles are in dp: their piece over the side's name, and in
// King's chase the best kept under it (Settings.mini_best), which a stacked tile's 72 dp
// can't hold: SIDE_NOTED_H, the picture, the word and the note with room above and below.
// With a friend the board's turning keeps a stacked tile's height in that room.
let SIDE_NOTED_H = 100.0;
fn side_tile_height(mini: i64) -> f32 {
    return if mini == game::MINI_CHASE { max(gui::stacked_tile_height(), SIDE_NOTED_H) } else { gui::stacked_tile_height() };
}

// How tall the setup's column is unscrolled: back and the title, the choices, and play;
// a split mini-game's (Fit.split), its taller column.
fn setup_height(u: f32, setup: i64 = NEW_GAME, mini: i64 = 0, f: Fit = Fit {}) -> f32 {
    guard !f.split else {
        return max(gui::tap_size() + HEAD_GAP + first_choices_height(mini, f), last_choices_height(mini) + PLAY_GAP + gui::tap_size()) * u;
    }
    return (gui::tap_size() + HEAD_GAP + choices_height(setup, mini, f) + PLAY_GAP + gui::tap_size()) * u;
}

// Whether the setup's play moves into its head row in the title's place, the choices
// scrolling under it to the screen's foot: in a phone's landscape, too short for the
// column (prototypes/setup.html), where play pinned under the choices would leave
// them a view under 300 dp tall. Elsewhere play stays under them.
fn play_up(area: float4, u: f32, setup: i64 = NEW_GAME, mini: i64 = 0, f: Fit = Fit {}) -> bool {
    return !f.split && area.z >= area.w && gui::phone(area, u) && setup_height(u, setup, mini, f) > area.w - 2.0 * SETUP_MARGIN * u;
}

// How tall the column's content is: the menu, or the setup, no taller than the safe
// area less its margins, where the choices scroll.
fn content_height(setup: i64, rows: i64, landscape: bool, height: f32, u: f32, small: bool = false, mini: i64 = 0,
                  f: Fit = Fit {}) -> f32 {
    if setup == NO_SETUP {
        return menu_height(gear_beside(landscape, rows, height, u), rows, height, u, small, quit_row(landscape, rows, height, u, small));
    }
    return min(setup_height(u, setup, mini, f), height - 2.0 * SETUP_MARGIN * u);
}

// Where home's parts go in `area`, the screen's safe area (layout): the column or sheet's
// glass (`col`) and its content, the menu or the setup (`setup` NEW_GAME); back and the
// title where they share a row with the way out (`head`); the way out;
// where the board's side of the screen starts (`side`, for the player's chip); the board
// of n × n squares, and `room3d`, where a 3D board may go instead (wider than tall, it
// fits there as large as it can): across the stage less 40 dp each side (24 in
// portrait), as tall as the flat board below the row of the player's chip and the way
// out, or the flat board's square where that leaves under half of it; over the portrait
// menu, menu_board's. With the menu: the gear beside the wordmark or settings a row, the
// gap under the wordmark and between the rows in dp, `small`, a small window's rows,
// `quit`, the way out a last row (quit_row), and `round`, the player's chip its badge
// alone for the board in portrait (menu_board); with the setup, `up`, play in the head
// row (play_up), and in the mini-games' mode how it fits (`fit`).
struct Home {
    col:     float4        = float4 { 0.0, 0.0, 0.0, 0.0 },
    content: float4        = float4 { 0.0, 0.0, 0.0, 0.0 },
    head:    float4        = float4 { 0.0, 0.0, 0.0, 0.0 },
    way:     float4        = float4 { 0.0, 0.0, 0.0, 0.0 },
    side:    f32           = 0.0,
    board:   board::Layout = board::layout_at(0.0, 0.0, 0.0, 1.0, 8),
    room3d:  float4        = float4 { 0.0, 0.0, 0.0, 0.0 },
    gear:    bool          = false,
    below:   f32           = 0.0,
    apart:   f32           = 0.0,
    small:   bool          = false,
    quit:    bool          = false,
    up:      bool          = false,
    scroll:  bool          = false,
    round:   bool          = false,
    fit:     Fit           = Fit {},
}

// Where home's parts go (Home), declaring nothing.
fn layout(g: gui::Gui&, n: i64, area: float4, setup: i64, rows: i64, s: settings::Settings&) -> Home {
    let u = g.scale;
    let width = area.z;
    let height = area.w;
    let landscape = width >= height;
    let small = setup == NO_SETUP && gui::compact(g, area);
    let clear = (EDGE + gui::tap_size() + 16.0) * u;
    let fit = mini_fit(g, area, setup, s.mini);
    let least_h = content_height(setup, rows, landscape, height, u, small, s.mini, fit);
    // With the menu, its last row: a row more where that keeps the menu on the screen and,
    // in portrait, the board's room under the chip's row BOARD_LEAST of the width tall at
    // least (menu_board), else the menu keeps its height and scrolls.
    let more_h = if setup == NO_SETUP { (row_h(small) + row_gap(gear_beside(landscape, rows, height, u), rows, height, u, small)) * u } else { 0.0 };
    var scroll = false;
    if more_h > 0.0 {
        if landscape {
            scroll = least_h + more_h > height - 2.0 * MARGIN * u;
        } else {
            let rim = (if small { RIM_COMPACT } else { 32.0 }) * u;
            scroll = height - least_h - more_h - 2.0 * rim - SHEET_GAP * u - clear < BOARD_LEAST * width;
        }
    }
    // Scrolling in portrait, the next row shows PEEK dp under the last whole one, through
    // the sheet's rim and the inset under it, the sheet taller by what those lack.
    var content_h = if scroll { least_h } else { least_h + more_h };
    if scroll && !landscape {
        let rim = if small { RIM_COMPACT } else { 32.0 };
        content_h += max(0.0, PEEK - rim - g.insets.w / u) * u;
    }
    // A landscape too short for the named rows themselves (a phone with How to play and
    // Mini-games both showing): the menu takes the height, its rows scrolling under the
    // wordmark.
    if scroll && landscape { content_h = min(content_h, height - 2.0 * MARGIN * u); }
    let up = setup != NO_SETUP && play_up(area, u, setup, s.mini, fit);
    // The player's chip on the menu, in the way out's row at the board's side's left.
    let chip = setup == NO_SETUP;
    var side = area.x;          // where the board's side of the screen starts
    var col = float4 { 0.0, 0.0, 0.0, 0.0 };
    var content = col;
    var head = col;             // back and the title, where they share a row with the way out
    var way = corner(area, u);  // the way out
    var l = board::layout_at(0.0, 0.0, 0.0, u, n);
    var room3d = col;
    var round = false;          // the player's chip its badge alone for the board (menu_board)
    if landscape {
        // The column, its left corners off the screen, 360 dp of content (the setup's 400);
        // the board in the rest, 70% of the height at most, 40 dp from the column. Where
        // the board would reach the way out (a phone), it moves down to 8 dp under it or
        // narrows to 16 dp left of it, whichever leaves it larger.
        let narrow: f32 = if setup != NO_SETUP { SETUP_W } else if gear_beside(true, rows, height, u) { GEAR_W } else { COLUMN_W };
        let desktop = gui::desktop_scale > 0.0;
        let wide = if desktop { max(narrow, DESKTOP_COLUMN_W) } else { narrow };
        let w = (wide + (if fit.split { SPLIT_GAP + fit.side_w } else { 0.0 })) * u;
        col = float4 { area.x - 32.0 * u, area.y, w + 112.0 * u, height };
        content = gui::center(float4 { area.x + 40.0 * u, area.y, w, height }, w, content_h);
        // Play in the head row, the column from MARGIN under the top down to the safe
        // area's foot, where the choices' list runs on to the screen's.
        if up { content = float4 { content.x, area.y + MARGIN * u, w, height - MARGIN * u }; }
        // Split in two, the columns from MARGIN under the top to SETUP_MARGIN over the foot.
        if fit.split { content = float4 { content.x, area.y + MARGIN * u, w, height - (MARGIN + SETUP_MARGIN) * u }; }
        // The gear reaches 8 dp over the wordmark's row: on the screen, where the menu
        // has under 8 dp above it (a 16:9 phone less its gesture bar).
        if setup == NO_SETUP && gear_beside(true, rows, height, u) {
            content.y = min(max(content.y, area.y + 8.0 * u), area.y + height - content_h);
        }
        if desktop { content.y = max(area.y, min(area.y + DESKTOP_TOP * u, area.y + height - content_h)); }
        // A scrolling menu at the top, its spare room at the foot where the next row shows.
        if scroll { content.y = min(content.y, area.y + 8.0 * u); }
        let stage = float4 { w + 80.0 * u, 0.0, width - w - 80.0 * u, height };
        side = area.x + stage.x;
        var size = min(0.7 * height, stage.z - 80.0 * u);
        var x = stage.x + 0.5 * (stage.z - size);
        var y = 0.5 * (height - size);
        // Where the board would reach the way out's row at the X or, on the menu, at the
        // player's badge (16 dp from either), the same choice.
        let below = (EDGE + gui::tap_size() + 8.0) * u;
        let start: f32 = if chip { EDGE + gui::tap_size() + 16.0 } else { 40.0 };
        if y < below && (x + size > width - clear || x < stage.x + start * u) {
            let down = min(size, height - 24.0 * u - below);
            let left = min(size, width - clear - stage.x - start * u);
            if down >= left {
                size = down;
                x = stage.x + 0.5 * (stage.z - size);
                y = below;
            } else {
                size = left;
                x = width - clear - size;
                y = 0.5 * (height - size);
            }
        }
        if chip && y < below && x < stage.x + named_end(g, s, stage.z) && height - 24.0 * u - below >= size {
            y = below;
        }
        if size < board::SMALLEST * u { size = 0.0; }
        l = board::layout_at(area.x + x, area.y + y, size, u, n);
        room3d = float4 { area.x + x, area.y + y, size, size };
        let top = max(y, below);
        if size > 0.0 && y + size - top >= 0.5 * size {
            let half = max(0.5 * size, min(x + 0.5 * size - stage.x - 40.0 * u, stage.x + stage.z - 40.0 * u - x - 0.5 * size));
            room3d = float4 { area.x + x + 0.5 * size - half, area.y + top, 2.0 * half, y + size - top };
        }
    } else {
        // A sheet along the bottom, its lower corners off the screen; the board above it,
        // with the menu as large as fits there (menu_board). With the setup it moves down
        // to 16 dp under the way out where it would reach it, and shrinks to keep 24 dp
        // above the sheet. It keeps 40 dp above and below, less, down to 24, where a tall
        // setup's sheet near square would leave it under 40% of the width.
        // Where the setup's sheet would reach the way out (a short phone), the sheet takes
        // the height, 8 dp under its top at least, its margins above and below shrinking
        // to 8 dp to fit, and where even that is too short (a small window) the choices
        // scroll; back, the title, and the way out share its first row, and the board,
        // with no room left, isn't shown.
        var rim = (if small { RIM_COMPACT } else { 32.0 }) * u;
        var sheet_h = content_h + 2.0 * rim;
        let full = setup != NO_SETUP && height - sheet_h < clear;
        if full {
            content_h = min(content_h, height - 3.0 * SETUP_MARGIN * u);
            rim = clamp(0.5 * (height - 8.0 * u - content_h), 8.0 * u, 32.0 * u);
            sheet_h = content_h + 2.0 * rim;
        }
        col = float4 { area.x, area.y + height - sheet_h, width, sheet_h + 32.0 * u };
        content = float4 { area.x + 32.0 * u, area.y + height - sheet_h + rim, width - 64.0 * u, content_h };
        if full {
            head = float4 { content.x, content.y, content.z - (gui::tap_size() + 16.0) * u, gui::tap_size() * u };
            way = float4 { content.x + content.z - gui::tap_size() * u, content.y, gui::tap_size() * u, gui::tap_size() * u };
            gui::cut_top(content, gui::tap_size() * u);
        }
        let stage_h = height - sheet_h;
        if chip {
            let b, r, badge = menu_board(g, n, area, area.y + stage_h - SHEET_GAP * u, way, s);
            l = b;
            room3d = r;
            round = badge;
        } else {
            var size, y = sheet_board(width, stage_h, u, height, clear);
            if full || size < board::SMALLEST * u { size = 0.0; }
            l = board::layout_at(area.x + 0.5 * (width - size), area.y + y, size, u, n);
            let top = max(y, clear);
            room3d = if size > 0.0 && y + size - top >= 0.5 * size {
                float4 { area.x + 24.0 * u, area.y + top, width - 48.0 * u, y + size - top }
            } else { float4 { area.x + 0.5 * (width - size), area.y + y, size, size } };
        }
    }
    let gear = gear_beside(landscape, rows, height, u);
    return Home { col: col, content: content, head: head, way: way, side: side, board: l, room3d: room3d, gear: gear,
                  below: mark_gap(gear, rows, height, u, small), apart: row_gap(gear, rows, height, u, small), small: small,
                  quit:  setup == NO_SETUP && quit_row(landscape, rows, height, u, small), up: up, scroll: scroll, round: round,
                  fit: fit };
}

// Where a scrolling menu's list ends, in pixels: at the screen's foot, under the safe
// area's (the inset's), so the row after the last that fits shows faded over the inset.
fn foot(g: gui::Gui&, area: float4) -> f32 { area.y + area.w + g.insets.w }

// The menu's board in portrait, its foot at `bottom` (y in pixels), the room a 3D board
// fits as large as it can, and whether the player's chip is round for it: as large as
// fits across the safe area `area` less 24 dp each side and up to 16 dp under the row of
// the player's chip and the way out `way`, centered between that row and the foot; or,
// where that makes it larger, rising into the row between them, 16 dp from the chip and
// the way out, EDGE dp from the top at most, and standing on the foot. The flat board is a
// square; the 3D board (settings::raised) is wider than tall and narrower at its far edge
// (view3d::hull), so it rises as far as its outline at the row's foot keeps those 16 dp.
// The chip keeps its name (where the way out leaves it room, player_spot) unless the room
// under the row is too small (BOARD_LEAST) and the board shown is much larger beside its
// badge alone. Under board::SMALLEST dp neither shows.
fn menu_board(g: gui::Gui&, n: i64, area: float4, bottom: f32, way: float4, s: settings::Settings&) -> board::Layout, float4, bool {
    let u = g.scale;
    let mid = area.x + 0.5 * area.z;
    let across = area.z - 48.0 * u;
    let line = area.y + (EDGE + gui::tap_size() + 16.0) * u;
    let top = area.y + EDGE * u;
    let chip = player_spot(g, area, area.x, float4 { 0.0, 0.0, 0.0, 0.0 }, way, s);
    // How far either side of the middle a board in the row may reach, beside the chip as
    // it is and beside its badge alone.
    let named = min(mid - (chip.x + chip.z + 16.0 * u), way.x - 16.0 * u - mid);
    let badge = min(mid - (chip.x + chip_width(g, s, false) + 16.0 * u), way.x - 16.0 * u - mid);
    let under = min(across, bottom - line);
    // The 3D board at rest: its outline, and its bounds' width over their height.
    var v = view3d::View {};
    var outline: view3d::Hull = [];
    let raised = settings::raised(s);
    if raised {
        v = view3d::fit(view3d::Camera {}, n, float4 { 0.0, 0.0, 1000.0, 1000.0 }, view3d::TOP);
        view3d::hull(v, outline);
    }
    // Round only where the room under the row is under BOARD_LEAST of the width, as the
    // menu's last row would scroll for, and the badge alone makes the board shown an
    // eighth larger at least: a few dp more don't pay for the name.
    var with_badge = min(min(across, 2.0 * badge), bottom - top);
    var with_name = max(under, min(min(across, 2.0 * named), bottom - top));
    if raised {
        with_badge = raised_height(outline, v.rect, across, bottom, line, top, badge, u);
        with_name = raised_height(outline, v.rect, across, bottom, line, top, named, u);
    }
    let round = under < BOARD_LEAST * area.z && with_badge >= 1.125 * with_name;
    let half = if round { badge } else { named };
    let rising = min(min(across, 2.0 * half), bottom - top);
    let size = max(under, rising);
    guard size >= board::SMALLEST * u else {
        return board::layout_at(mid, bottom, 0.0, u, n), float4 { mid, bottom, 0.0, 0.0 }, false;
    }
    let y = if rising > under { top + 0.5 * (bottom - top - size) } else { line + 0.5 * (bottom - line - size) };
    let l = board::layout_at(mid - 0.5 * size, y, size, u, n);
    guard raised else { return l, float4 { mid - 0.5 * size, y, size, size }, round; }
    let aspect = v.rect.z / v.rect.w;
    let h = raised_height(outline, v.rect, across, bottom, line, top, half, u);
    let y3 = if h > min(across / aspect, bottom - line) { bottom - h } else { line + 0.5 * (bottom - line - h) };
    return l, float4 { mid - 0.5 * aspect * h, y3, aspect * h, h }, round;
}

// How tall a 3D board standing on `bottom` may be (menu_board): its outline `hull` taken
// with bounds `r`, as wide as `across` at most, under `line` or, rising above it, the
// tallest whose outline reaches at most `half` from the middle at `line`, its top not
// over `top`, found by halving.
fn raised_height(hull: view3d::Hull&, r: float4, across: f32, bottom: f32, line: f32, top: f32, half: f32, u: f32) -> f32 {
    let aspect = r.z / r.w;
    var lo = min(across / aspect, bottom - line);
    var hi = min(across / aspect, bottom - top);
    for i in 24 {
        guard hi - lo > 0.25 * u else { break; }
        let h = if i == 0 { hi } else { 0.5 * (lo + hi) };
        if reach_at(hull, r, h / r.w, bottom - h, line) <= half { lo = h; } else { hi = h; }
    }
    return lo;
}

// How far from its middle across the outline `hull` of a 3D board reaches at height `y`
// (in pixels): the board's bounds `r` as the outline was taken, drawn k times that size
// with their top at y0. 0 above the board.
fn reach_at(hull: view3d::Hull&, r: float4, k: f32, y0: f32, y: f32) -> f32 {
    let at = r.y + (y - y0) / k;
    let c = r.x + 0.5 * r.z;
    var most: f32 = 0.0;
    for p, i in hull {
        let q = hull[(i + 1) % hull.len];
        guard (p.y - at) * (q.y - at) <= 0.0 else { continue; }
        let x = if q.y == p.y { if abs(p.x - c) > abs(q.x - c) { p.x } else { q.x } }
                else { p.x + (q.x - p.x) * (at - p.y) / (q.y - p.y) };
        most = max(most, abs(x - c));
    }
    return most * k;
}

// The board's size and top above a portrait setup's sheet, `stage_h` above it in an area
// `height` tall: as large as 80% of the width and 60% of the height, keeping 40 dp above
// and below (24 where that would leave it under 40% of the width), centered, and where
// that reaches the way out's row (`clear` from the top) moved down under it and shrunk
// to keep 24 dp above the sheet.
fn sheet_board(width: f32, stage_h: f32, u: f32, height: f32, clear: f32) -> f32, f32 {
    let room = max(stage_h - 80.0 * u, min(stage_h - 48.0 * u, 0.4 * width));
    var size = min(min(0.8 * width, 0.6 * height), room);
    var y = 0.5 * (stage_h - size);
    // The board, centered, clears the player's badge at the left as it clears the X.
    if 0.5 * (width + size) > width - clear && y < clear {
        y = clear;
        size = min(size, stage_h - 24.0 * u - y);
    }
    return size, y;
}

// What continue goes back to: whether there is a game to go back to, one played or set
// up, and whose it is, a strings key for the row's note (CONTINUE_FRIEND..), or -1 for
// none. With none (a first run, a new player) the row isn't shown. For a player still
// learning (`learn`, shell::past_basics), Learn is lit, a ring in the glow round it, and
// its note is How to play's steps played (`learned` of `steps`); a player never asked
// whether they know how to play isn't learning. Once the player is past the basics
// (`past`), the games' row and Learn's change places (PAST_ORDER). Once the last game has ended (`replay`), Replay
// shows in continue's place, opening
// that game's replay, outlined over New game, lit: its note how the game ended
// (`ended_note`, LAST_WON.., or WON_WHITE.. for a friend's game won), its {} filled with
// the opponent (`ended_opponent`, LEVEL_EASY.. or LEVEL_FRIEND).
struct Resume {
    on:             bool = true,
    note:           i64  = -1,
    learn:          bool = false,
    past:           bool = false,
    learned:        i64  = 0,
    steps:          i64  = 10,
    replay:         bool = false,
    ended_note:     i64  = -1,
    ended_opponent: i64  = -1,
}

// Whether the menu's row named `row` (CONTINUE_ROW..) shows where its order has it.
fn shows(resume: Resume, row: i64) -> bool {
    return row != CONTINUE_ROW || resume.on || resume.replay;
}

// The menu's i-th row's name for `resume`, in ORDER or PAST_ORDER.
fn row_at(resume: Resume, i: i64) -> i64 { if resume.past { PAST_ORDER[i] } else { ORDER[i] } }

// How many of the menu's named rows show before the last.
fn rows_of(resume: Resume) -> i64 {
    var n = 0;
    for row in ORDER { if shows(resume, row) { n++; } }
    return n - 1;
}

// The name of draughts `variant`, a strings key.
fn draughts_key(variant: i64) -> i64 {
    for v, i in settings::DRAUGHTS { if v == variant { return settings::DRAUGHTS_KEYS[i]; } }
    return settings::DRAUGHTS_KEYS[0];
}

// The note for a game against the computer at `level`, or a friend for computer -1.
fn resume_note(computer: i64, level: i64) -> i64 {
    guard computer >= 0 else { return strings::CONTINUE_FRIEND; }
    return [strings::CONTINUE_EASY, strings::CONTINUE_MEDIUM, strings::CONTINUE_HARD][clamp(level, 0, 2)];
}

fn frame(ui_pieces: board::Overlay&, g: gui::Gui&, l: board::Layout&, n: i64, area: float4, setup: i64,
         s: settings::Settings&, room3d: float4&, resume: Resume = Resume {}) -> i64 {
    let h = layout(g, n, area, setup, rows_of(resume), s);
    l = h.board;
    room3d = h.room3d;
    // The column or sheet runs on past the safe area to the screen's edges.
    gui::glass(g, gui::extend_to_screen_edge(g, h.col, area), 32.0);
    ui_pieces.clear();
    var pick = if setup == MINI_PICK { choose_mini(ui_pieces, g, h.content, h.head, h.up, foot(g, area), s, h.fit) }
               else if setup != NO_SETUP { choose(ui_pieces, g, h.content, h.head, h.up, foot(g, area), s) }
               else { menu(ui_pieces, g, h.content, h.gear, h.below, h.apart, s, h.small, h.quit, resume, h.scroll, foot(g, area)) };
    // The player and the way out, declared last so the tiles before them keep their order.
    if setup == NO_SETUP && player_chip(g, player_spot(g, area, h.side, l.board, h.way, s, h.round), s) { pick = PLAYERS; }
    if closable && !h.quit && gui::bare_x(g, CROSS_ID, h.way, gui::CLOSE, CROSS) { pick = EXIT; }
    return pick;
}

// How wide the player's chip is: round, a tap, without a name (or `named` false); with
// one, the badge's tap, CHIP_GAP, the name, and CHIP_PAD (the pill ends 16 dp past the name).
fn chip_width(g: gui::Gui&, s: settings::Settings&, named: bool = true) -> f32 {
    let u = g.scale;
    guard named && s.name.len > 0 else { return gui::tap_size() * u; }
    return (gui::tap_size() + CHIP_GAP + CHIP_PAD) * u + gui::text_width(g, gui::LABEL, s.name[..]);
}

// Where a board in the way out's row must start, from the left of the board's side of
// the screen, `across` wide, to keep 16 dp from the player's chip with their name: 0
// with no name or one that wouldn't keep 16 dp from the way out anyway. A board there
// steps down below the row where that costs it no size, so the name shows (the tablet
// with its navigation bar in landscape); otherwise the chip is round (player_spot).
fn named_end(g: gui::Gui&, s: settings::Settings&, across: f32) -> f32 {
    let u = g.scale;
    let end = (EDGE + 16.0) * u + chip_width(g, s);
    guard s.name.len > 0 && end <= across - (EDGE + gui::tap_size()) * u else { return 0.0; }
    return end;
}

// Where the player's chip goes, a tap tall: mirroring the way out `way`, EDGE
// dp from the top and from `side`, the left of the board's side of the screen (the safe
// area's left in portrait, the column's right edge in landscape), so it is never on the
// column. With a name that would come within 16 dp of the way out or of the board `b`
// (x, y, size) in the same row, or with `round` (menu_board), it is round, the badge
// alone; frame keeps the board clear of that. The one place that places it.
fn player_spot(g: gui::Gui&, area: float4, side: f32, b: float4, way: float4, s: settings::Settings&, round: bool = false) -> float4 {
    let u = g.scale;
    var r = float4 { side + EDGE * u, area.y + EDGE * u, chip_width(g, s), gui::tap_size() * u };
    let end = r.x + r.z + 16.0 * u;
    let board = b.z > 0.0 && end > b.x && b.y < r.y + r.w + 8.0 * u;
    if end > way.x || board || round { r.z = chip_width(g, s, false); }
    return r;
}

// The player's chip in r: their badge in its first tap, bare as the way out, and their
// name beside it on a glass pill hugging it; no name, no pill. The tap covers both, and
// pressed it lights as the X's does. True when it is tapped.
fn player_chip(g: gui::Gui&, r: float4, s: settings::Settings&) -> bool {
    let u = g.scale;
    let named = r.z > gui::tap_size() * u + 0.5;
    if named {
        let w = gui::text_width(g, gui::LABEL, s.name[..]) + 2.0 * CHIP_PILL * u;
        let pill = gui::center(float4 { r.x + (gui::tap_size() + CHIP_GAP - CHIP_PILL) * u, r.y, w, r.w }, w, CHIP_PILL_H * u);
        gui::glass(g, pill, CHIP_RADIUS);
    }
    let clicked, p = gui::bare(g, CHIP_ID, r);
    let k = 1.0 - 0.04 * p;
    var c = r;
    let f = CHIP_FACE * u * k;
    gui::player_badge(g, gui::center(gui::cut_left(c, gui::tap_size() * u), f, f), s.picture, 1.0, false);
    if named {
        gui::cut_left(c, CHIP_GAP * u);
        gui::text(g, gui::LABEL, c, s.name[..], 1.0, 0.0, gui::LEFT);
    }
    return clicked;
}

// The menu in c: the wordmark, `below` dp under it, the rows `apart` dp apart, the games
// row last, and settings, a row of its own or, `gear`, a gear at the wordmark's right
// (portrait, and a short landscape). With `scroll`, c is a row short of them: the rows
// scroll under the wordmark down to `foot` (y in pixels, the screen's safe foot), the
// lowest fading out while there are more below.
fn menu(ui_pieces: board::Overlay&, g: gui::Gui&, c: float4, gear: bool, below: f32, apart: f32, s: settings::Settings&,
        small: bool = false, quit: bool = false, resume: Resume = Resume {}, scroll: bool = false, foot: f32 = 0.0) -> i64 {
    let u = g.scale;
    // The wordmark, then the rows and the last row, settings as the next where it isn't
    // the gear, and Quit last with `quit`.
    let more = if quit { 2 } else { 1 };
    let rows = rows_of(resume);
    let shown = rows + 1;       // with the last row
    let rows_n = if gear { shown } else { shown + more };
    var items: gui::Item[ROWS + 4] = [gui::Item {}; ROWS + 4];
    var at:    float4[ROWS + 4]    = [float4 { 0.0, 0.0, 0.0, 0.0 }; ROWS + 4];
    items[0].size = mark_h(small) * u;
    for i in rows_n {
        items[1 + i].size = (if i < shown { row_h(small) } else { gui::tap_size() }) * u;
        items[1 + i].gap = (if i == 0 { below } else { apart }) * u;
    }
    gui::stack(c, items[..rows_n + 1], at);

    // The wordmark: a crowned light piece and the app's name; settings at the right, a
    // gear with no tile in a tap reaching 8 dp over and under the row. The name may
    // run under the tap's clear left side, up to 12 dp from the gear.
    var mark = at[0];
    let piece = gui::cut_left(mark, 56.0 * u);
    game::add_ui_piece(ui_pieces, piece, 28.0 * u, rules::WHITE, board::CROWN,
              1.0, false);
    gui::cut_left(mark, 14.0 * u);
    var pick = NOTHING;
    if gear {
        let r = gui::center(gui::cut_right(mark, gui::tap_size() * u), gui::tap_size() * u, gui::tap_size() * u);
        if gui::icon_button(g, GEAR_ID, r, gui::GEAR, GEAR_ICON) { pick = SETTINGS; }
        mark.z += 0.5 * (gui::tap_size() - GEAR_ICON) * u;
    }
    // The name spaced out, less where the gear leaves it too little room (a phone).
    let name = strings::get(strings::APP_NAME);
    let gap = if gear { gui::PAD * u } else { 0.0 };
    let spaced = 0.06 * gui::FACE_DP[gui::TITLE] as f32 * u;
    let room = (mark.z - gap - gui::text_width(g, gui::TITLE, name)) / max(1, name.len - 1);
    gui::text(g, gui::TITLE, mark, name, 1.0, clamp(room, 0.0, spaced), gui::LEFT);

    // The rows, a list under the wordmark where the menu kept its height.
    let end = at[rows_n].y + at[rows_n].w;
    var listed = g.quads.len;
    var view = float4 { 0.0, 0.0, 0.0, 0.0 };
    var off: f32 = 0.0;
    if scroll {
        let top = at[0].y + at[0].w;
        view = float4 { c.x - 24.0 * u, top, c.z + 48.0 * u, foot - top };
        off = gui::scroll_begin(g, MENU_LIST, view, end - top);
        for k in 1..rows_n + 1 { at[k].y -= off; }
        listed = g.quads.len;
    }
    // Each named row's ask, icon and label, by its name.
    let ways = [CONTINUE, LEARN, NEW_GAME, PUZZLES, MINI_GAMES, RESULTS];
    let icons = [gui::NEXT, gui::HOW, gui::NEW_GAME, gui::PUZZLE, gui::GAMES, gui::LEVEL + 2];
    let keys = [strings::HOME_CONTINUE, strings::LEARN_TITLE, strings::HOME_NEW_GAME, strings::HOME_PUZZLES, strings::HOME_MINIGAMES,
                strings::RESULTS_TITLE];
    let set = puzzles::loaded;
    // The games' note: the player's rating in their draughts once they have one.
    var rating: u8[..16] = [];
    if s.rated[s.variant] > 0 { format(rating, s.rating[s.variant]); }
    var k = 0;                  // the rows shown so far
    for i in ROWS {
        let row = row_at(resume, i);
        guard shows(resume, row) else { continue; }
        let r = at[1 + k];
        // The first row shown is lit, the keys' first choice; after Replay, New game is.
        let lit = if resume.replay { row == NEW_GAME_ROW } else { k == 0 };
        k++;
        // Replay in continue's place (Resume.replay).
        if row == CONTINUE_ROW && resume.replay {
            var said: u8[..64] = [];
            strings::fill_in_word(said, resume.ended_note, if resume.ended_opponent >= 0 { strings::get(resume.ended_opponent) } else { "" });
            if gui::row(g, ROW_IDS + CONTINUE_ROW, r, gui::REPLAY, strings::get(strings::HOME_REPLAY), said[..], false, true, true) { pick = REPLAY; }
            continue;
        }
        // New game notes the opponent its setup keeps, the computer's icon and level or a
        // friend's; it is outlined where it isn't lit.
        let opponent = if s.friend { strings::LEVEL_FRIEND } else { LEVEL_NOTES[s.level] };
        var steps: u8[..64] = [];
        if row == LEARN_ROW && resume.learn { strings::fill_in(steps, strings::HOW_STEP_COUNT, [resume.learned, resume.steps]); }
        let note = if row == CONTINUE_ROW && resume.note >= 0 { strings::get(resume.note) }
                   else if row == LEARN_ROW { steps[..] }
                   else if row == NEW_GAME_ROW { strings::get(opponent) }
                   else if row == RESULTS_ROW { rating[..] } else { "" };
        let mark = if row != NEW_GAME_ROW { gui::NO_ICON } else if s.friend { gui::FRIEND } else { gui::COMPUTER };
        // Learn while the player is learning: a faint glow and a ring in it round the row.
        if row == LEARN_ROW && resume.learn && !lit {
            gui::glow_fill(g, r, 0.12, 20.0 * u);
            gui::add(g, gui::Quad { rect: r, look: float4 { gui::RING, 20.0 * u, 1.0, 2.0 }, extra: float4 { u, 0.0, 0.0, 0.0 } });
        }
        if gui::row(g, ROW_IDS + row, r, icons[row], strings::get(keys[row]), note, lit, true, row == NEW_GAME_ROW && !lit, mark) {
            pick = ways[row];
        }
        if row == PUZZLES_ROW { today_dots(g, r, s.today[set]); }
    }
    if !gear {
        if gui::row(g, SETTINGS_ID, at[2 + rows], gui::GEAR, strings::get(strings::HOME_SETTINGS), "", false, true) { pick = SETTINGS; }
    }
    if quit && gui::row(g, QUIT_ROW_ID, at[3 + rows], gui::CLOSE, strings::get(strings::HOME_QUIT), "", false, true) {
        pick = EXIT;
    }
    if scroll {
        // The rows fade out at the foot while there are more below (at the top they go
        // under the wordmark, cut by the view).
        gui::fade_edges(g, listed, view, 0.0, end - off - foot, FADE * u);
        gui::scroll_end(g);
    }
    return pick;
}

// Today's puzzles at the right of the Puzzles row r, as gui::row puts its note: a dot
// each, filled in the glow once solved, smaller where they would come within TOMORROW_GAP
// of the row's label (a desktop's narrow column); once all are, a check, and before it
// the note that new ones come tomorrow where it keeps that gap too.
let DONE = 26.0;
let TOMORROW_GAP = 16.0;    // dp between the row's label and the note at least
let CHECK_GAP = 4.0;        // dp between the note and the check's box (the check is inset in it)
fn today_dots(g: gui::Gui&, r: float4, t: settings::Today&) {
    let u = g.scale;
    let n = t.picked.list.len;
    guard n > 0 else { return; }
    var c = r;
    gui::cut_right(c, 18.0 * u);
    // The label's end as gui::row puts it: after its side, its icon, and their gap.
    let label = r.x + (18.0 + 34.0 + 18.0) * u + gui::text_width(g, gui::LABEL, strings::get(strings::HOME_PUZZLES));
    if picker::today_solved(t) >= n {
        let k = DONE * u;
        gui::glyph_icon(g, gui::center(gui::cut_right(c, k), k, k), gui::CHECK, gui::ON, 0.0, 1.0);
        gui::cut_right(c, CHECK_GAP * u);
        let note = strings::get(strings::DAILY_HOME_TOMORROW);
        if label + TOMORROW_GAP * u + gui::text_width(g, gui::note_face(), note) <= c.x + c.z {
            gui::text(g, gui::note_face(), c, note, gui::NOTE_A, 0.0, gui::RIGHT);
        }
        return;
    }
    let room = c.x + c.z - (label + TOMORROW_GAP * u);
    picker::dots(g, gui::cut_right(c, clamp(room, 0.0, picker::dots_w(n, u))), n, t.stars[..], -1);
}

// Whether quitting asks first (ask_quit): on a desktop, where a gamepad's B or Escape on
// the menu, or a slip onto Quit, would otherwise close the window at once. A touch
// screen's X closes at once: the game is kept, and Android's own back doesn't ask either.
fn asks_quit() -> bool { gui::desktop_scale > 0.0 }

// The quit's question (asks_quit): over the dimmed home (`screen`, the whole
// window), a glass card centered in the safe area `area`, the question over cancel and
// quit side by side, quit lit and the keys' first choice, so Enter or A answers it and
// Escape or B (the shell's back) cancels. A press outside the card cancels too. Returns
// EXIT, BACK for cancel, or NOTHING.
let ASK_PAD = 28.0;         // the card's sides, and between the question and the buttons
let ASK_GAP = 12.0;         // between the buttons
let ASK_BUTTON = 150.0;     // a button's width at least
let ASK_ICON = 28.0;
fn ask_quit(g: gui::Gui&, area: float4, screen: float4) -> i64 {
    let u = g.scale;
    gui::rounded_rect(g, screen, float4 { 0.0, 0.0, 0.0, 0.42 }, 0.0);
    let outside, unused = gui::press_widget(g, QUIT_OUTSIDE_ID, screen, false);
    let title = strings::get(strings::QUIT_ASK);
    let cancel = strings::get(strings::QUIT_CANCEL);
    let quit = strings::get(strings::HOME_QUIT);
    let button = max(ASK_BUTTON * u, max(gui::labelled_width(g, ASK_ICON, cancel, gui::BODY),
                                         gui::labelled_width(g, ASK_ICON, quit, gui::BODY)));
    let pair = 2.0 * button + ASK_GAP * u;
    let line = g.faces[gui::HEADING].ascent - g.faces[gui::HEADING].descent;
    let width = min(max(pair, gui::text_width(g, gui::HEADING, title)) + 2.0 * ASK_PAD * u, area.z);
    let height = line + (3.0 * ASK_PAD + gui::tap_size()) * u;
    let r = gui::center(area, width, height);
    gui::glass(g, r, 32.0);
    gui::press_widget(g, QUIT_CARD_ID, r, false);
    var c = gui::inset(r, ASK_PAD * u);
    gui::text(g, gui::HEADING, gui::cut_top(c, line), title, 1.0, 0.0, gui::CENTER);
    gui::cut_top(c, ASK_PAD * u);
    var row = gui::center(gui::cut_top(c, gui::tap_size() * u), pair, gui::tap_size() * u);
    var ask = NOTHING;
    if gui::labelled(g, QUIT_CANCEL_ID, gui::cut_left(row, button), gui::BACK, ASK_ICON, cancel, gui::BODY, gui::MIDDLE) {
        ask = BACK;
    }
    if gui::labelled(g, QUIT_ID, gui::cut_right(row, button), gui::CLOSE, ASK_ICON, quit, gui::BODY, gui::MIDDLE,
                     gui::PRIMARY) {
        ask = EXIT;
    }
    gui::mark_primary(g, QUIT_ID);
    if ask == NOTHING && outside { ask = BACK; }
    return ask;
}

// A choice's dim name, `name_h` dp over a row of tiles `h` dp tall, cut from c; returns
// the row.
fn group(g: gui::Gui&, c: float4&, key: i64, h: f32, name_h: f32 = GROUP_H) -> float4 {
    let u = g.scale;
    var name = gui::cut_top(c, name_h * u);
    gui::cut_top(name, (name_h - 24.0) * u);
    gui::cut_left(name, 4.0 * u);
    gui::text(g, gui::SMALL, name, strings::get(key), 0.66, 0.04 * gui::FACE_DP[gui::SMALL] as f32 * u, gui::LEFT);
    return gui::cut_top(c, h * u);
}

// Tile i of `count` across a row, 10 dp apart.
fn across(row: float4, count: i64, i: i64, u: f32) -> float4 {
    let w = (row.z - (count - 1) * TILE_GAP * u) / count;
    return float4 { row.x + i * (w + TILE_GAP * u), row.y, w, row.w };
}

// How wide draughts k's tile must be: its name or its board, whichever is wider, and
// `least` dp at least.
fn draughts_width(g: gui::Gui&, k: i64, least: f32) -> f32 {
    return max(gui::text_width(g, gui::BODY, strings::get(settings::DRAUGHTS_KEYS[k])), least * g.scale);
}

// Draughts i's tile in the row: a third of it when every name fits a third with room
// either side; else each tile its name's width and an even share of the rest, so a long
// name keeps the body face, each at least a tap wide. Thirds too where the names leave
// no room to share: a name too wide for its third then takes the small face.
fn draughts_tile(g: gui::Gui&, row: float4, i: i64) -> float4 {
    let u = g.scale;
    let count = settings::DRAUGHTS.len;
    let third = across(row, count, i, u);
    var least:  f32 = MINI_SIZE;
    var share:  f32 = 0.0;
    var widest: f32 = 0.0;
    for pass in 2 {
        var spare = row.z - (count - 1) * TILE_GAP * u;
        var narrowest: f32 = 1.0e9;
        for k in count {
            spare -= draughts_width(g, k, least);
            widest = max(widest, draughts_width(g, k, least));
            narrowest = min(narrowest, draughts_width(g, k, least));
        }
        share = spare / count;
        guard narrowest + share < gui::tap_size() * u else { break; }
        least = gui::tap_size();
    }
    guard widest + 2.0 * gui::word_padding() * u > third.z && share >= 0.0 else { return third; }
    var x = row.x;
    for k in i { x += draughts_width(g, k, least) + share + TILE_GAP * u; }
    return float4 { x, row.y, draughts_width(g, i, least) + share, row.w };
}

// Play in r, a primary row: its icon and word centered.
fn play_row(g: gui::Gui&, r: float4) -> bool {
    let u = g.scale;
    let word = strings::get(strings::SETUP_PLAY);
    let w = 34.0 * u + 18.0 * u + gui::text_width(g, gui::LABEL, word) + 36.0 * u;
    let tapped = gui::row(g, PLAY_ID, r, gui::NO_ICON, "", "", true, true);
    var mid = gui::center(r, w, r.w);
    gui::cut_left(mid, 18.0 * u);
    gui::glyph_icon(g, gui::center(gui::cut_left(mid, 34.0 * u), 34.0 * u, 34.0 * u), gui::NEXT, gui::ROW_PRIMARY, 0.0, 0.85);
    gui::cut_left(mid, 18.0 * u);
    gui::text(g, gui::LABEL, mid, word, 1.0, 0.0, gui::LEFT);
    return tapped;
}

// The setup's head and play, both modes': back, then the icon and title, at c's top or in
// `apart` where that is set, beside the way out; play pinned at the foot (`foot`, else
// the caller's to place), or with `up` in the head row in the title's place. Cuts them
// from c; returns whether back was tapped, and play's room.
fn setup_head(g: gui::Gui&, c: float4&, apart: float4, up: bool, icon: i64, title: const u8[:], foot: bool = true) -> bool, float4 {
    let u = g.scale;
    var head = apart;
    if apart.z <= 0.0 { head = gui::cut_top(c, gui::tap_size() * u); }
    let back = gui::cut_left(head, gui::tap_size() * u);
    let tapped = gui::tile(g, SETUP_BACK_ID, back, gui::BACK, gui::PLAIN, 16.0);
    var play = head;
    if up {
        gui::cut_left(play, PLAY_UP_GAP * u);
    } else {
        gui::cut_left(head, 14.0 * u);
        gui::glyph_icon(g, gui::center(gui::cut_left(head, 36.0 * u), 36.0 * u, 36.0 * u), icon, gui::PLAIN, 0.0, 0.85);
        gui::cut_left(head, 14.0 * u);
        // The title in a smaller face where it is too wide for its room.
        gui::text(g, gui::face_that_fits(g, gui::LABEL, title, head.z), head, title, 1.0, 0.0, gui::LEFT);
        if foot {
            play = gui::cut_bottom(c, gui::tap_size() * u);
            gui::cut_bottom(c, PLAY_GAP * u);
        }
    }
    return tapped, play;
}

// The choices' list in c, from under the head, its gap in it, down to play's gap, or to
// the screen's foot (`foot`) with play up: scrolling where its `inner` pixels don't fit.
// Returns the list's room, whether it scrolls, its view, and where its quads start.
fn setup_list(g: gui::Gui&, c: float4, up: bool, foot: f32, inner: f32) -> float4, bool, float4, i64 {
    let u = g.scale;
    let scroll = up || inner > c.w + 0.5;
    let bottom = if up { foot } else { c.y + c.w };
    let view = float4 { c.x - 24.0 * u, c.y, c.z + 48.0 * u, bottom - c.y };
    var off: f32 = 0.0;
    if scroll { off = gui::scroll_begin(g, SETUP_LIST, view, inner); }
    var list = float4 { c.x, c.y - off, c.z, inner };
    gui::cut_top(list, HEAD_GAP * u);
    return list, scroll, view, g.quads.len;
}

// The list's end: its foot fading out while there is more below it.
fn setup_list_end(g: gui::Gui&, list: float4, scroll: bool, view: float4, listed: i64) {
    guard scroll else { return; }
    gui::fade_edges(g, listed, view, 0.0, list.y + list.w - (view.y + view.w), FADE * g.scale);
    gui::scroll_end(g);
}

// Whom to play, cut from the list: a friend, or the computer at a level, its icon and
// one to three pips. True when a tap changed it in s.
fn against_group(g: gui::Gui&, list: float4&, s: settings::Settings&, name_h: f32) -> bool {
    let u = g.scale;
    var changed = false;
    let against = group(g, list, strings::SETUP_AGAINST, gui::stacked_tile_height(), name_h);
    for i in 4 {
        let on = if i == 0 { s.friend } else { !s.friend && s.level == i - 1 };
        let label = strings::get(if i == 0 { strings::SETUP_FRIEND } else { LEVEL_KEYS[i - 1] });
        let tapped, pic = gui::pick(g, AGAINST_IDS + i, across(against, 4, i, u), 30.0, label, "", on, true);
        let w: f32 = if i == 0 { 24.0 } else { 70.0 };
        var mark = gui::center(pic, w * u, pic.w);
        gui::glyph_icon(g, gui::center(gui::cut_left(mark, 24.0 * u), 24.0 * u, 24.0 * u),
                        if i == 0 { gui::FRIEND } else { gui::COMPUTER }, gui::PLAIN, 0.0, 0.85);
        if i > 0 { gui::pips(g, gui::cut_right(mark, 40.0 * u), i, 1.0); }
        if tapped {
            s.friend = i == 0;
            if i > 0 { s.level = i - 1; }
            changed = true;
        }
    }
    return changed;
}

// The draughts, cut from the list, each with its board at the start: New game's, or with
// `mini` a mini-game's, each board as that game's row has it, its rows of men where the
// game starts from rows, else bare (a composed start). True when
// a tap changed s.variant, which also keeps Fewer men's rows within the new draughts'.
fn draughts_group(g: gui::Gui&, list: float4&, s: settings::Settings&, mini: i64, short: bool = false) -> bool {
    let u = g.scale;
    var changed = false;
    let kinds = group(g, list, strings::SETUP_DRAUGHTS, if short { SHORT_TILE_H } else { BOARD_TILE_H });
    let size = if short { SHORT_MINI } else { MINI_SIZE };
    for v, i in settings::DRAUGHTS {
        let row .= rules::VARIANTS[if mini < 0 { v as u8 } else { game::mini_row(mini, v as u8, s.mini_rows) }];
        let tapped, pic = gui::pick(g, DRAUGHTS_IDS + i, draughts_tile(g, kinds, i), size,
                                    strings::get(settings::DRAUGHTS_KEYS[i]), strings::get(settings::DRAUGHTS_SIZES[i]),
                                    s.variant == v, true);
        let men = row.goal == rules::GAME || row.goal == rules::KING_WINS || row.goal == rules::NO_MOVE_WINS;
        gui::mini(g, pic, size * u, row.size, if men { row.rows } else { 0 }, 1.0);
        if tapped {
            s.variant = v;
            s.mini_rows = clamp(s.mini_rows, 1, game::fewer_most(v as u8));
            changed = true;
        }
    }
    return changed;
}

// The player's side, cut from the list under `name`: white (King's chase's men) and black
// (its king), each tile its piece over its word (`words`) and note (`notes`, empty for
// none), side `on` lit, each side's piece as `looks` has it (board::CROWN for a king).
// Returns the side tapped, or -1.
fn sides_group(ui_pieces: board::Overlay&, g: gui::Gui&, list: float4&, name: i64, on: i64, words: i64[2],
               notes: u8[..64][2]&, looks: i64[2], tile_h: f32 = gui::stacked_tile_height()) -> i64 {
    let u = g.scale;
    var chosen = -1;
    let sides = group(g, list, name, tile_h);
    for i in 2 {
        let tapped, pic = gui::pick(g, COLOR_IDS + i, across(sides, 2, i, u), 30.0, strings::get(words[i]), notes[i][..], on == i,
                                    true);
        game::add_ui_piece(ui_pieces, pic, 15.0 * u, i, looks[i], 1.0, false);
        if tapped { chosen = i; }
    }
    return chosen;
}

// The board in a friend's game, cut from the list: staying, the default, first, or
// turning to the side to move after each move (settings' `turns`), each with its icon
// over its word and note where the tile holds all three (a touch screen's 88 dp), without
// the note where not (a desktop's). True when a tap changed it in s.
fn turns_group(g: gui::Gui&, list: float4&, s: settings::Settings&) -> bool {
    let u = g.scale;
    var changed = false;
    let turning = group(g, list, strings::SETUP_BOARD, gui::stacked_tile_height());
    let words = g.faces[gui::BODY].ascent - g.faces[gui::BODY].descent + g.faces[gui::SMALL].ascent
                - g.faces[gui::SMALL].descent;
    let icon: f32 = if words + 42.0 * u <= turning.w { 30.0 } else { 0.0 };
    for i in 2 {
        let turns = i == 1;
        let tapped, pic = gui::pick(g, TURNS_IDS + i, across(turning, 2, i, u), icon,
                                    strings::get(if turns { strings::BOARD_TURNS } else { strings::BOARD_STAYS }),
                                    strings::get(if turns { strings::BOARD_TURNS_NOTE } else { strings::BOARD_STAYS_NOTE }),
                                    s.turns == turns, true);
        if icon > 0.0 {
            gui::glyph_icon(g, gui::center(pic, 30.0 * u, 30.0 * u), if turns { gui::TURNS } else { gui::STAYS }, gui::PLAIN,
                            0.0, 0.85);
        }
        if tapped {
            s.turns = turns;
            changed = true;
        }
    }
    return changed;
}

// The setup in `content`: back and the title at its top, or in `apart` where that is set,
// beside the way out; the choices; and play, pinned at the foot. Where the choices don't
// fit between them, they scroll in a list between the head and play, the lowest fading
// out at its foot while there are more below. With `up`, play is in the head row in the
// title's place, and the list runs on down to `foot` (y in pixels, the screen's foot).
// Every tile is declared in one order whatever the layout: back, whom to play, the
// draughts, the pieces or the board's turning, the clock, play.
fn choose(ui_pieces: board::Overlay&, g: gui::Gui&, content: float4, apart: float4, up: bool, foot: f32,
          s: settings::Settings&) -> i64 {
    let u = g.scale;
    var ask = NOTHING;
    var c = content;
    let back, play = setup_head(g, c, apart, up, gui::NEW_GAME, strings::get(strings::HOME_NEW_GAME));
    if back { ask = BACK; }
    var list, scroll, view, listed = setup_list(g, c, up, foot, (HEAD_GAP + choices_height()) * u);
    if against_group(g, list, s, FIRST_GROUP_H) { ask = CHANGED; }

    if draughts_group(g, list, s, -1) { ask = CHANGED; }

    if !s.friend {
        // The child's pieces, each tile showing one.
        var none: u8[..64][2] = [[], []];
        let side = sides_group(ui_pieces, g, list, strings::SETUP_COLOR, s.color, [strings::COLOR_WHITE, strings::COLOR_BLACK],
                               none, [0, 0]);
        if side >= 0 {
            s.color = side;
            ask = CHANGED;
        }
    } else if turns_group(g, list, s) {
        ask = CHANGED;
    }

    // The clock.
    let clocks = group(g, list, strings::SETUP_CLOCK, gui::stacked_tile_height());
    let labels = [-1, strings::CLOCK_BLITZ, strings::CLOCK_RAPID];
    let notes = [strings::CLOCK_NONE, strings::CLOCK_BLITZ_NOTE, strings::CLOCK_RAPID_NOTE];
    for i in 3 {
        let label = if labels[i] >= 0 { strings::get(labels[i]) } else { "" };
        let tapped, pic = gui::pick(g, CLOCK_IDS + i, across(clocks, 3, i, u), if i == 0 { 26.0 } else { 0.0 }, label,
                                    strings::get(notes[i]), s.clock == i, true);
        if i == 0 { gui::glyph_icon(g, gui::center(pic, 26.0 * u, 26.0 * u), gui::CLOCK, gui::PLAIN, 0.0, 0.85); }
        if tapped {
            s.clock = i;
            ask = CHANGED;
        }
    }
    setup_list_end(g, list, scroll, view, listed);
    if play_row(g, play) { ask = PLAY; }
    return ask;
}

// A mini-game's goal in r, dim, 4 dp in: one line in the body face, or a smaller one
// where too wide; or with `two` in two lines, broken at the space that leaves the longer
// shortest, in the small face where no break fits the body's.
fn goal_line(g: gui::Gui&, r: float4, goal: const u8[:], two: bool) {
    var line = r;
    gui::cut_left(line, 4.0 * g.scale);
    guard two else {
        gui::text(g, gui::face_that_fits(g, gui::BODY, goal, line.z), line, goal, 0.66, 0.0, gui::LEFT);
        return;
    }
    var face = gui::BODY;
    var at = panel::note_break(g, gui::BODY, goal, line.z);
    if at < 0 {
        face = gui::SMALL;
        at = panel::note_break(g, gui::SMALL, goal, line.z);
    }
    guard at >= 0 else {
        gui::text(g, gui::SMALL, line, goal, 0.66, 0.0, gui::LEFT);
        return;
    }
    gui::text(g, face, gui::cut_top(line, 0.5 * line.w), goal[..at], 0.66, 0.0, gui::LEFT);
    gui::text(g, face, line, goal[at + 1..], 0.66, 0.0, gui::LEFT);
}

// The setup in the mini-games' mode (prototypes/minigames.html?view=pick), laid out as
// choose's: back, the game's icon and name, its goal in a dim line (two where it is too
// wide for one), whom to play; against the computer the player's side (King's chase's men
// or king, each with its best kept), with a friend the board's turning; Fewer men's rows
// of men; and play. Split in two columns (`f`, mini_fit), the side, the rows and play go
// in the second. The game is Settings.mini, the side and rows Settings.mini_side and
// mini_rows.
fn choose_mini(ui_pieces: board::Overlay&, g: gui::Gui&, content: float4, apart: float4, up: bool, foot: f32,
               s: settings::Settings&, f: Fit) -> i64 {
    let u = g.scale;
    var ask = NOTHING;
    var c = content;
    let mini = clamp(s.mini, 0, game::MINIS - 1);
    var second = float4 { 0.0, 0.0, 0.0, 0.0 };
    if f.split {
        second = gui::cut_right(c, f.side_w * u);
        gui::cut_right(c, SPLIT_GAP * u);
    }
    let back, head_play = setup_head(g, c, apart, up, game::MINI[mini].icon, strings::get(game::mini_name(mini)), !f.split);
    if back { ask = BACK; }
    var play = head_play;
    if f.split {
        play = gui::cut_bottom(second, gui::tap_size() * u);
        gui::cut_bottom(second, PLAY_GAP * u);
    }
    let inner = if f.split { first_choices_height(mini, f) } else { choices_height(MINI_PICK, mini, f) };
    var list, scroll, view, listed = setup_list(g, c, up, foot, (HEAD_GAP + inner) * u);
    goal_line(g, gui::cut_top(list, f.goal * u), strings::get(game::mini_goal(mini)), f.goal > GOAL_H);
    if against_group(g, list, s, FIRST_GROUP_H) { ask = CHANGED; }
    if game::MINI[mini].draughts && draughts_group(g, list, s, mini, f.short) { ask = CHANGED; }
    // The second column's groups, the first's list ended.
    if f.split {
        setup_list_end(g, list, scroll, view, listed);
        list = second;
    }
    if !s.friend {
        let differ = game::sides_differ(mini);
        var notes: u8[..64][2] = [[], []];
        if mini == game::MINI_CHASE {
            let d = settings::draughts_index(s.variant);
            for i in 2 {
                let best = s.mini_best[mini][d][i];
                if best >= 0 { strings::fill_in(notes[i], strings::MINI_BEST, [best]); }
            }
        }
        let side = sides_group(ui_pieces, g, list, if differ { strings::MINI_PLAY_AS } else { strings::SETUP_COLOR }, s.mini_side,
                               game::MINI[mini].sides, notes, [game::side_look(mini, 0), game::side_look(mini, 1)],
                               side_tile_height(mini));
        if side >= 0 {
            s.mini_side = side;
            ask = CHANGED;
        }
    } else if turns_group(g, list, s) {
        ask = CHANGED;
    }
    if mini == game::MINI_FEWER {
        // A tile for each count of rows, its board at the start with that many.
        let most = game::fewer_most(s.variant as u8);
        let rows = group(g, list, strings::MINI_ROWS, gui::stacked_tile_height());
        let n = rules::VARIANTS[s.variant].size;
        for i in most {
            var word: u8[..64] = [];
            if i == 0 { word.append(strings::get(strings::MINI_ONE_ROW)); }
            else { strings::fill_in(word, strings::MINI_ROWS_COUNT, [i + 1]); }
            let tapped, pic = gui::pick(g, ROWS_IDS + i, across(rows, most, i, u), SHORT_MINI, word[..], "", s.mini_rows == i + 1,
                                        true);
            gui::mini(g, pic, SHORT_MINI * u, n, i + 1, 1.0);
            if tapped {
                s.mini_rows = i + 1;
                ask = CHANGED;
            }
        }
    }
    if !f.split { setup_list_end(g, list, scroll, view, listed); }
    if play_row(g, play) { ask = PLAY; }
    return ask;
}
