// Every built-in set's themes in level order: within each theme the set's order, which
// Next walks on the puzzle screen (the puzzle after in the set) and a theme's page lays
// out, never steps back a level. International's Safe move had its black-to-move puzzles
// appended after the hardest, so Next went from level 3 back to 1 (2026-12-10).
import std;
import rules from "../../src/rules";
import puzzles from "../../src/puzzles";

fn main() {
    for v in puzzles::SETS {
        puzzles::load(v as u8);
        let set .= puzzles::all;
        for t in puzzles::THEMES {
            guard puzzles::theme_count(set, t) > 0 else { continue; }
            var levels: u8[>..] = [];
            var last = 0;
            var back = 0;
            for p in set.list {
                guard p.theme == t else { continue; }
                format(levels, p.level);
                if p.level < last { back++; }
                last = p.level;
            }
            if back == 0 { format(levels, ", in order"); } else { format(levels, ", WRONG: ", back, " steps back"); }
            print(rules::VARIANT_NAMES[v], " ", puzzles::THEME_NAMES[t], ": ", levels);
        }
    }
}
