// The stove wall's glazed bookcase (room_shell::glazed_case, task 139): where it stands and
// what it keeps clear of (the window wall's wainscot cap, the salon's door and its
// architrave, the window's niche); the numbers ROOM_FRAG's sun shade repeats from it
// (glazed_shade's GLAZED_* constants, read from the shader's source) against the model's,
// so the two can't drift apart, and the sun's disc its glass copies from the view out's
// shader; each shelf's books behind the glass filled densely, none taller than its
// compartment, deeper than its shelf, or nearer the glass than 30 mm or farther than 50; and
// the triangles the case and its books add to the shell.
import std;
import vec;
import math;
import os;
import model3d from "../../src/model3d";

// The shader's source from the checkout's root (a run through TinyCC) or from
// build/test/model3d/glazed under it (a built run).
let SHADER = "src/render3d/shaders/room.goose";
let SHADER_BUILT = "../../../../src/render3d/shaders/room.goose";

// The numbers of `const vec4 NAME = vec4(...)` or `const float NAME[6] = float[6](...)` in
// the shader's text, up to `want` of them.
fn shader_numbers(text: const u8[:], name: const u8[:], want: i64) -> f32[6], bool {
    var out: f32[6]  = [0.0; 6];
    var key: u8[>..] = [];
    format(key, " ", name, " ");
    var at = -1;
    for i in text.len - key.len {
        if text[i..i + key.len] == key[..] {
            at = i;
            break;
        }
    }
    guard at >= 0 else { return out, false; }
    var i = at;
    while i < text.len && text[i] != '(' { i++; }
    var j = i;
    while j < text.len && text[j] != ')' { j++; }
    var n = 0;
    for part in split(text[i + 1..j], ",") {
        guard n < want else { break; }
        let v, ok = parse_flt(trim(part));
        guard ok else { return out, false; }
        out[n] = v as f32;
        n++;
    }
    return out, n == want;
}

// The view out's shader, whose sun's disc the case's glass copies (ROOM_FRAG's case_sun_disc).
let OUTSIDE = "src/render3d/shaders/outside.goose";
let OUTSIDE_BUILT = "../../../../src/render3d/shaders/outside.goose";

// The sun's disc in a shader's text, its lines without their indents: the colour's line
// (`const vec3 CORE`), then the disc's, from its edge to its limb.
fn disc_lines(text: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    var inside = false;
    for line in split(text, "\n") {
        let l = trim(line);
        if starts_with(l, "const vec3 CORE = ") { format(out, l, "\n"); }
        if starts_with(l, "float edge = max(max(") { inside = true; }
        if inside { format(out, l, "\n"); }
        if inside && starts_with(l, "disc *= 1.0 - sun_disc.y") { break; }
    }
    return out;
}

fn main() {
    let s = room_shell::LIBRARY;
    let half = 0.5 * room_shell::GLAZED_WIDTH;
    let lo = room_shell::GLAZED_MID - half;
    let hi = room_shell::GLAZED_MID + half;
    print("the case: ", room_shell::GLAZED_WIDTH, " m wide, ", room_shell::GLAZED_TOP, " m high, ", room_shell::GLAZED_BASE_D,
          " m deep, along the stove's end from ", lo, " to ", hi, " m");
    // The window wall's cap, 9 cm out of it, and the salon's door's architrave on the same wall.
    let window_y = s.walls[room_shell::WINDOW_WALL].a.y;
    let to_cap = window_y - 0.09 - hi;
    print("  clear of the window wall's cap by ", floor(1000.0 * to_cap + 0.5) / 1000.0, " m", if to_cap > 0.005 { "" } else { " WRONG" });
    for k in s.count {
        let o = s.openings[k];
        guard o.wall == room_shell::STOVE_WALL && o.kind == room_shell::DOOR else { continue; }
        let door_edge = o.mid + 0.5 * o.width + room_shell::ARCHITRAVE;
        print("  clear of the door's architrave by ", floor(1000.0 * (lo - door_edge) + 0.5) / 1000.0, " m",
              if lo - door_edge > 0.3 { "" } else { " WRONG" });
    }
    // The near window's niche along the window wall, and the case's depth at its widest.
    let deep = room_shell::GLAZED_GAP + room_shell::GLAZED_BASE_D;
    for k in s.count {
        let o = s.openings[k];
        guard o.wall == room_shell::WINDOW_WALL && o.kind == room_shell::WINDOW && o.mid < 2.0 else { continue; }
        let niche = o.mid - 0.5 * o.width - room_shell::BAND;
        print("  its front ", deep, " m out, the near window's band from ", floor(1000.0 * niche + 0.5) / 1000.0, " m", if deep < niche - 0.1 { "" } else { " WRONG" });
    }

    // The shader's copy of the case's numbers.
    var text: u8[>..] = [];
    let read = read_file(SHADER, text) || read_file(SHADER_BUILT, text);
    print("the shader read: ", read);
    let v, tops = room_shell::glazed_shade_numbers();
    let names = ["GLAZED_AT", "GLAZED_DEEP", "GLAZED_UP", "GLAZED_IN", "GLAZED_PANE"];
    for name, i in names {
        let got, ok = shader_numbers(text[..], name, 4);
        let want: f32[4] = [v[i].x, v[i].y, v[i].z, v[i].w];
        var same = ok;
        for c in 4 { if abs(got[c] - want[c]) > 0.0005 { same = false; } }
        if same { print("  ", name, " matches the model") }
        else { print("  ", name, " WRONG: the shader's ", got[0], ", ", got[1], ", ", got[2], ", ", got[3], ", the model's ", want[0], ", ",
                     want[1], ", ", want[2], ", ", want[3]) }
    }
    let hands = room_shell::glazed_hands_numbers();
    let got_h, ok_h = shader_numbers(text[..], "GLAZED_HANDS", 4);
    let want_h: f32[4] = [hands.x, hands.y, hands.z, hands.w];
    var same_h = ok_h;
    for c in 4 { if abs(got_h[c] - want_h[c]) > 0.0005 { same_h = false; } }
    if same_h { print("  GLAZED_HANDS matches the model") }
    else { print("  GLAZED_HANDS WRONG: the shader's ", got_h[0], ", ", got_h[1], ", ", got_h[2], ", ", got_h[3], ", the model's ", want_h[0],
                 ", ", want_h[1], ", ", want_h[2], ", ", want_h[3]) }
    let got, ok = shader_numbers(text[..], "GLAZED_TOPS[6]", 6);
    var same = ok;
    for c in 6 { if abs(got[c] - tops[c]) > 0.0005 { same = false; } }
    print("  GLAZED_TOPS", if same { " matches the model" } else { " WRONG" });
    // The shutters the case's glass sees folded in each niche (case_niche's CASE_SHUTTERS).
    let got_s, ok_s = shader_numbers(text[..], "CASE_SHUTTERS", 3);
    let want_s: f32[3] = [room_shell::SHUTTER_FROM, room_shell::SHUTTER_TO, room_shell::SHUTTER_FRONT + room_shell::SHUTTER_BACK];
    var same_s = ok_s;
    for c in 3 { if abs(got_s[c] - want_s[c]) > 0.0005 { same_s = false; } }
    print("  CASE_SHUTTERS", if same_s { " matches the model" } else { " WRONG" });
    // The outer opening past the casements (case_niche's CASE_OUTER).
    let got_o, ok_o = shader_numbers(text[..], "CASE_OUTER", 3);
    let want_o: f32[3] = [room_shell::WINDOW_GLASS.z, 0.5 * room_shell::WINDOW_GLASS.w, s.walls[0].thick];
    var same_o = ok_o;
    for c in 3 { if abs(got_o[c] - want_o[c]) > 0.0005 { same_o = false; } }
    print("  CASE_OUTER", if same_o { " matches the model" } else { " WRONG" });
    // The sun's disc in its glass, a copy of the view out's.
    var outside: u8[>..] = [];
    let read_out = read_file(OUTSIDE, outside) || read_file(OUTSIDE_BUILT, outside);
    let ours = disc_lines(text[..]);
    let theirs = disc_lines(outside[..]);
    print("  the sun's disc ", if read_out && ours.len > 200 && ours[..] == theirs[..] { "matches the view out's" } else { "WRONG" });

    // The books behind the glass.
    let b = room_shell::glazed_builder(s);
    let shs = room_shell::glazed_shelves(b);
    var uses: books::Uses = [0; books::MAX_SETS];
    var total = 0;
    for sh, i in shs {
        let row = books::fill(sh, uses, true);
        var used:  f32     = 0.0;
        var pile:  f32     = 0.0;
        var wrong: u8[>..] = [];
        var lean = 0;
        var lying = 0;
        var near: f32 = 1.0;
        var far:  f32 = 0.0;
        for p in row {
            let c = books::CELL[p.cell];
            let h = c.height / 1000.0;
            if h > sh.clear - 0.01 && !p.flat { wrong.append(" too tall"); }
            if books::depth_of(c) > sh.depth { wrong.append(" too deep"); }
            let to_glass = room_shell::GLAZED_GLASS - (sh.front - p.back);
            near = min(near, to_glass);
            far = max(far, to_glass);
            if p.flat {
                lying++;
                pile = max(pile, h);
                continue;
            }
            if p.lean != 0.0 { lean++; }
            used += c.thick / 1000.0;
        }
        if near < 0.03 || far > 0.05 { wrong.append(" off the glass's distance"); }
        var line: u8[>..] = [];
        format(line, "  shelf ", i, ": ", row.len, " books, ", floor(100.0 * (used + pile) / (sh.s1 - sh.s0) + 0.5), "% full, ",
               floor(1000.0 * near + 0.5), " to ", floor(1000.0 * far + 0.5), " mm behind the glass");
        if lean > 0 { format(line, ", ", lean, " leaning"); }
        if lying > 0 { format(line, ", ", lying, " lying flat"); }
        line.append(wrong);
        print(line);
        total += row.len;
    }
    print(total, " books behind the glass");

    // What the case adds to the shell.
    var verts:   mesh::Vertex[>..] = [];
    var indices: u32[>..]          = [];
    var glass:   mesh::Vertex[>..] = [];
    var gi:      u32[>..]          = [];
    room_shell::build(verts, indices, glass, gi, s, false);
    let with_case = indices.len / 3;
    let panes = gi.len / 3;
    room_shell::glazed_on = false;
    verts.clear();
    indices.clear();
    glass.clear();
    gi.clear();
    room_shell::build(verts, indices, glass, gi, s, false);
    print("the case's triangles without its books: ", with_case - indices.len / 3, ", its panes' ", panes - gi.len / 3);
}
