// The widget ids' ranges (gui::IDS, gui::IDS_SPAN): each screen numbers its widgets from
// its base, and a transition declares two screens in one frame, so two ranges that run
// into each other would let one screen's widget take another's press. Each range is
// listed with where it ends, and a range that runs into the next fails. Inside a range a
// screen names its ids each on from the one before by as many as it takes, so none meet;
// its last, IDS_END, must not pass the range's end (the puzzles to pick from end with a
// tile for every puzzle a set may hold).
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

fn main() {
    let names = ["panel", "card", "home", "settings", "who", "picker", "games", "replay", "tutorial", "minis", "learn", "first_steps", "scroll"];
    assert(names.len == gui::IDS.len && gui::IDS_SPAN.len == gui::IDS.len);
    var wrong = 0;
    for base, i in gui::IDS {
        let end = base + gui::IDS_SPAN[i];
        print(names[i], ": ", base, " to ", end - 1);
        if i + 1 < gui::IDS.len && end > gui::IDS[i + 1] {
            print("  runs into ", names[i + 1], "'s");
            wrong++;
        }
    }
    // Each screen's named ids against its range, by its place in gui::IDS.
    let ends = [home::IDS_END, settings::IDS_END, player_card::IDS_END, picker::IDS_END, results::IDS_END, replay::IDS_END,
                tutorial::IDS_END, minis::IDS_END, learning::IDS_END, first_steps::IDS_END];
    let ranges = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
    for e, k in ends {
        let i = ranges[k];
        let end = gui::IDS[i] + gui::IDS_SPAN[i];
        print(names[i], ": its named ids take ", e - gui::IDS[i], " of ", gui::IDS_SPAN[i]);
        if e > end {
            print("  past its range");
            wrong++;
        }
    }
    // The panels' named ids, the game's and a puzzle's, which name their ids apart rather
    // than each on from the one before: the way out's three (back, settings, start over),
    // undo, the eye, the hint, the moves' line and its sheet, the camera's buttons, the
    // draw tile, the board, the moves panel's list, and a puzzle's try again. No two
    // share one (the draw tile once took the zoom button's), and all are in the range.
    let panel_names = ["back", "settings", "start over", "undo", "eye", "hint", "line", "sheet's head", "sheet's dim",
                       "sheet's list", "view", "zoom", "showcase", "draw", "board", "moves list", "try again"];
    let panel_ids = [gui::PANEL_IDS, gui::PANEL_IDS + 1, gui::PANEL_IDS + 2, gui::PANEL_IDS + 3, panel::EYE_ID, panel::HINT_ID,
                     game::LINE_ID, game::SHEET_HEAD, game::SHEET_DIM, game::SHEET_LIST, panel::CAMERA_IDS + panel::VIEW,
                     panel::CAMERA_IDS + panel::ZOOM, panel::CAMERA_IDS + panel::SHOWCASE, panel::DRAW_ID, panel::BOARD_ID,
                     game::MOVES_LIST, puzzle::AGAIN_ID];
    assert(panel_names.len == panel_ids.len);
    var shared = 0;
    for id, i in panel_ids {
        for j in i {
            if panel_ids[j] == id {
                print("  the panel's ", panel_names[j], " and ", panel_names[i], " share ", id);
                shared++;
            }
        }
        if id < gui::PANEL_IDS || id >= gui::PANEL_IDS + gui::IDS_SPAN[0] {
            print("  the panel's ", panel_names[i], " is out of its range");
            shared++;
        }
    }
    print("panel: ", panel_ids.len, " named ids, ", if shared == 0 { "none shared" } else { "some shared" });
    wrong += shared;
    print(if wrong == 0 { "no range runs into another" } else { "ranges run into each other" });
    if wrong > 0 { exit(1); }
}
