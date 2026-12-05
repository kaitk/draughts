// The shaders' GLSL repeats the 3D board's measures from src/model3d/mesh.goose as
// `const float NAME = value;` (embed_shader takes only a literal); each must equal the
// mesh's, or the lit shader's field, frame, and pieces stop where the meshes don't; the
// room's floor its strips' count (src/model3d/surfaces.goose), and where the chairs stand
// (mesh::CHAIRS, the floor's CHAIR_A and CHAIR_B as `const vec4 NAME = vec4(...);`); LIGHT_FN's
// box_casement the box window's measures (room_shell's box_window.goose), to a millionth; the
// doors' handle's relief map where ROOM_FRAG reads it (room_shell's door_handle.goose).
import std;
import vec;
import model3d from "../../src/model3d";

// The value of `const float NAME = X;` in the text, and whether there is one.
fn constant(text: const u8[:], name: const u8[:]) -> f64, bool {
    let key = str("const float ", name, " = ");
    var rest: const u8[:] = text;
    while rest.len > 0 {
        let line, after, more = split_once(rest, "\n");
        let t = trim(line);
        if t.len > key.len && t[..key.len] == key[..] {
            let v, end, found = split_once(t[key.len..], ";");
            let x, ok = parse_flt(v);
            return x, found && ok;
        }
        rest = if more { after } else { "" };
    }
    return 0.0, false;
}

// The four values of `const vec4 NAME = vec4(a, b, c, d);` in the text, and whether there is one.
fn vec4_constant(text: const u8[:], name: const u8[:]) -> float4, bool {
    let key = str("const vec4 ", name, " = vec4(");
    var rest: const u8[:] = text;
    while rest.len > 0 {
        let line, after, more = split_once(rest, "\n");
        let t = trim(line);
        if t.len > key.len && t[..key.len] == key[..] {
            var v:  const u8[:] = t[key.len..];
            var xs: f32[4]      = [0.0; 4];
            for i in 4 {
                let part, next, found = split_once(v, if i < 3 { "," } else { ")" });
                let x, ok = parse_flt(trim(part));
                guard found && ok else { return float4_0, false; }
                xs[i] = x as f32;
                v = next;
            }
            return float4 { xs[0], xs[1], xs[2], xs[3] }, true;
        }
        rest = if more { after } else { "" };
    }
    return float4_0, false;
}

fn main() {
    // The measures' files: FRAME's board, TABLE_FRAG's table, ROOM_FRAG's floor.
    let text = str(embed_file("../../src/render3d/shaders/frame.goose"), embed_file("../../src/render3d/shaders/table.goose"),
                   embed_file("../../src/render3d/shaders/room.goose"));
    let names = ["FIELD", "INNER", "FRAME_W", "FRAME_TOP", "BOTTOM", "RADIUS", "HEIGHT", "EDGE_AT", "TABLE_MAP_R",
                 "TABLE_TOP", "TABLE_Z", "FLOOR_STRIPS", "FLOOR_NOISE_SIDE", "SCRATCH_TILE"];
    let mesh_values: f32[14] = [mesh::FIELD, mesh::INNER, mesh::FRAME_W, mesh::FRAME_TOP, mesh::BOTTOM, mesh::RADIUS,
                                mesh::HEIGHT, mesh::EDGE_AT, mesh::TABLE_MAP_R, mesh::TABLE_TOP, mesh::TABLE_Z,
                                surfaces::FLOOR_STRIPS, surfaces::FLOOR_NOISE_SIDE, surfaces::SCRATCH_TILE];
    var bad = 0;
    for name, i in names {
        let x, ok = constant(text, name);
        let same = ok && (x as f32) == mesh_values[i];
        print(name, ": mesh ", mesh_values[i], ", shaders ", if ok { str(x) } else { str("missing") }, if same { "" } else { "  DIFFERS" });
        if !same { bad++; }
    }
    let chair_names = ["CHAIR_A", "CHAIR_B"];
    for name, i in chair_names {
        let c, ok = vec4_constant(text, name);
        let m = mesh::CHAIRS[i];
        let same = ok && c.x == m.x && c.y == m.y && c.z == m.z && c.w == m.w;
        print(name, ": mesh ", m.x, " ", m.y, " ", m.z, " ", m.w, if same { "" } else { "  DIFFERS" });
        if !same { bad++; }
    }
    let light = embed_file("../../src/render3d/shaders/light.goose");
    let box_names = ["BOX_JAMB", "BOX_FRAME_FACE", "BOX_FRAME_DEEP", "BOX_REBATE", "BOX_GLASS_IN", "BOX_SASH_DEEP", "BOX_FOOT",
                     "BOX_HEAD", "BOX_TRANSOM", "BOX_MULLION", "BOX_STILE", "BOX_RAIL_TOP", "BOX_RAIL_LOW", "BOX_SURROUND",
                     "BOX_BAR_UPPER", "BOX_BAR_LOWER"];
    let box_values: f32[16] = [room_shell::box_casement(room_shell::window_at(0.0), 0.4).jamb.x, room_shell::BOX_FRAME_FACE,
                               room_shell::BOX_FRAME_DEEP, room_shell::BOX_REBATE, room_shell::BOX_GLASS_IN, room_shell::BOX_SASH_DEEP,
                               room_shell::BOX_FOOT, room_shell::BOX_HEAD, room_shell::BOX_TRANSOM, room_shell::BOX_MULLION,
                               room_shell::BOX_STILE, room_shell::BOX_RAIL_TOP, room_shell::BOX_RAIL_LOW, room_shell::BOX_SURROUND,
                               room_shell::BOX_BAR_UPPER, room_shell::BOX_BAR_LOWER];
    for name, i in box_names {
        let x, ok = constant(light, name);
        let same = ok && abs((x as f32) - box_values[i]) < 0.000001;
        print(name, ": window ", box_values[i], ", shaders ", if ok { str(x) } else { str("missing") }, if same { "" } else { "  DIFFERS" });
        if !same { bad++; }
    }
    // The relief atlas's rows and the doors' handle's map in it (room_shell's door_handle.goose).
    let handle_names = ["RELIEF_ROWS", "HANDLE_UV0", "HANDLE_HALF_X", "HANDLE_TOP", "HANDLE_SPLIT", "HANDLE_SPAN",
                        "HANDLE_BLOCK_ROWS", "HANDLE_SLOPE", "HANDLE_RUB", "HANDLE_ROW0", "HANDLE_COLS", "STOVE_SLOPE", "RELIEF_COLS"];
    let handle_values: f32[13] = [room_shell::RELIEF_ROWS, room_shell::HANDLE_UV0, room_shell::HANDLE_HALF_X, room_shell::HANDLE_TOP,
                                  room_shell::HANDLE_SPLIT, room_shell::HANDLE_SPAN, room_shell::HANDLE_ROWS, room_shell::HANDLE_SLOPE,
                                  room_shell::HANDLE_RUB, room_shell::STOVE_HANDLE_ROW, room_shell::HANDLE_COLS, room_shell::STOVE_SLOPE,
                                  room_shell::STOVE_RELIEF_SIDE];
    for name, i in handle_names {
        let x, ok = constant(text, name);
        let same = ok && (x as f32) == handle_values[i];
        print(name, ": handle ", handle_values[i], ", shaders ", if ok { str(x) } else { str("missing") }, if same { "" } else { "  DIFFERS" });
        if !same { bad++; }
    }
    // The stove's ornament cells (stove_relief.goose's, the baker's).
    let cell_names = ["CELL_FRIEZE", "CELL_SPRAY", "CELL_EGG_LARGE", "CELL_EGG_SMALL", "CELL_EGGS", "CELL_LEAF", "CELL_CREST",
                      "CELL_LIP"];
    let cell_values: float4[8] = [room_shell::CELL_FRIEZE, room_shell::CELL_SPRAY, room_shell::CELL_EGG_LARGE, room_shell::CELL_EGG_SMALL,
                                  room_shell::CELL_EGGS, room_shell::CELL_LEAF, room_shell::CELL_CREST, room_shell::CELL_LIP];
    for name, i in cell_names {
        let c, ok = vec4_constant(text, name);
        let same = ok && length(c - cell_values[i]) < 0.000001;
        print(name, if same { "" } else { "  DIFFERS" });
        if !same { bad++; }
    }
    let metal, metal_ok = vec4_constant(text, "WINDOW_BRASS");
    let wm = room_shell::WINDOW_METAL;
    let metal_same = metal_ok && length(metal - wm) < 0.000001;
    print("WINDOW_BRASS: window ", wm.x, " ", wm.y, " ", wm.z, " ", wm.w, if metal_same { "" } else { "  DIFFERS" });
    if !metal_same { bad++; }
    if bad > 0 { exit(1); }
}
