// The stove's ornament atlas (task 107, round 2 of build/notes/stove-2/): the relief of its
// egg bands, frieze and waist, and the crest's whole normal (stove_crest.goose),
// baked by tools/materials/stove_ornament.py into design/materials/stove_ornament.png and
// built into the program (src/native/materials.c);
// and in its first STOVE_HANDLE_COLS columns from row STOVE_HANDLE_ROW, the doors' handle's
// relief made at startup (door_handle.goose's handle_relief_block). RGBA8: R and G the
// height's slopes along the band and up it (metres a metre, STOVE_SLOPE full scale, 128
// flat), B the height, A the cavity where the glaze pools. ROOM_FRAG's glaze reads a band's
// cell (the CELL_s) by its uv: repeats along, 0 to 1 up; the crest's from its middle out.
namespace room_shell;
import std;
import vec;
import math;

let STOVE_RELIEF_SIDE = 1024;
let STOVE_RELIEF_MIPS = 6;
let RELIEF_ROWS = 1280;
let STOVE_HANDLE_ROW = 512;
let STOVE_SLOPE: f32 = 2.5;

// The atlas's cells, texels (x, y, w, h, its top row first), as the baker places them.
let CELL_FRIEZE = float4 { 0.0, 0.0, 1024.0, 448.0 };
let CELL_SPRAY = float4 { 256.0, 448.0, 512.0, 448.0 };
let CELL_EGG_LARGE = float4 { 768.0, 448.0, 256.0, 256.0 };
let CELL_EGG_SMALL = float4 { 768.0, 704.0, 128.0, 128.0 };
let CELL_EGGS = float4 { 896.0, 704.0, 128.0, 128.0 };
let CELL_LEAF = float4 { 256.0, 896.0, 512.0, 128.0 };
let CELL_CREST = float4 { 0.0, 1024.0, 512.0, 256.0 };
let CELL_LIP = float4 { 512.0, 1024.0, 512.0, 256.0 };

// A slope or height in -1..1 as a byte, 128 at 0.
fn relief_byte(v: f32) -> u8 { clamp(v * 127.0 + 128.0, 0.0, 255.0) as u8 }

extern fn draughts_stove_ornament(out: u8[:], w: i64, h: i64) -> bool;

// The atlas's top level into px, sized for its mips (render3d::put_rgba makes them): the
// ornaments as built in (flat where they aren't), then the handle's two blocks.
fn stove_relief(px: u8[>..]&) {
    let n = STOVE_RELIEF_SIDE;
    px.resize(stove_relief_bytes(), 0);
    if !draughts_stove_ornament(px[0..4 * n * RELIEF_ROWS], n, RELIEF_ROWS) {
        for i in n * RELIEF_ROWS { px[4 * i] = 128; px[4 * i + 1] = 128; }
    }
    let handle = 4 * STOVE_HANDLE_ROW * n;
    handle_relief_block(px, handle, n, HANDLE_COLS, HANDLE_ROWS, HANDLE_TOP, HANDLE_SPAN);
    handle_relief_block(px, handle + 4 * HANDLE_COLS, n, HANDLE_COLS, HANDLE_ROWS, HANDLE_SPLIT, HANDLE_SPAN);
}

fn stove_relief_bytes() -> i64 {
    var total = 0;
    for level in STOVE_RELIEF_MIPS { total += 4 * (STOVE_RELIEF_SIDE >> level) * (RELIEF_ROWS >> level); }
    return total;
}
