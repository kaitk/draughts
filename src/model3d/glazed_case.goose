// The glazed bookcase on the stove's end wall (task 138; option C of build/notes/bookcases/,
// as library-autumn-02 and style-01 have it): a freestanding Biedermeier case in polished
// mahogany, standing in front of the wainscot with its back on the cap's line, centred
// between the salon's door and the window wall. A cupboard base with two panelled doors
// under a drawer band, a moulded top; an upper case behind two glazed doors, one upright
// bar a door, five shelves of books in two bays on a middle upright, a frieze and a
// cavetto cornice. Built with the shell (the hall's cases' helpers, bookcases.goose), its
// oak then made mahogany by its pieces' own band (GLAZED_OWN), its glass into the shell's
// glass list as MAT_CASE_GLASS, drawn by its own shader (ROOM_FRAG's CASE_GLASS).
namespace room_shell;
import std;
import vec;
import math;

// Where it stands: its middle along the stove's end wall (the plan's y), its width, and
// how far its back stands off the wall (the wainscot's cap is 9 cm out).
let GLAZED_MID:   f32 = 4.5;
let GLAZED_WIDTH: f32 = 1.6;
let GLAZED_GAP:   f32 = 0.095;
// Heights (metres over the floor): the plinth's top, the base's frame, its drawer band, the
// top board's foot and top; the upper case's foot moulding, its doors' opening, the frieze
// and the cornice's foot and top.
let GLAZED_PLINTH:  f32 = 0.12;
let BASE_RAIL_LOW:  f32 = 0.155;
let DRAWER_LOW:     f32 = 0.75;
let DRAWER_HIGH:    f32 = 0.905;
let BASE_TOP_LOW:   f32 = 0.94;
let BASE_TOP:       f32 = 0.985;
let UPPER_FOOT:     f32 = 1.015;
let DOORS_LOW:      f32 = 1.06;
let DOORS_HIGH:     f32 = 2.38;
let GLAZED_CORNICE: f32 = 2.50;
let GLAZED_TOP:     f32 = 2.64;
// Depths: the base's, the upper case's; the base's front stiles' width, the upper case's
// sides' (their front edges the frame's stiles there).
let GLAZED_BASE_D:  f32 = 0.50;
let GLAZED_UPPER_D: f32 = 0.36;
let GLAZED_STILE:   f32 = 0.05;
let GLAZED_SIDE:    f32 = 0.035;
// The glazed doors (metres): stiles, top and bottom rails, the bar between the two panes,
// their thickness; the glass's rebate behind the door's face; the gap round each door.
let GDOOR_STILE: f32 = 0.048;
let GDOOR_TOP:   f32 = 0.055;
let GDOOR_LOW:   f32 = 0.075;
let GDOOR_BAR:   f32 = 0.02;
let GDOOR_THICK: f32 = 0.022;
let GDOOR_GLASS: f32 = 0.012;
let GDOOR_GAP:   f32 = 0.0025;
// The upper case's shelves' clear heights, bottom up (a quarto shelf, three octavo, the
// duodecimos), filling the doors' opening with four boards between, and how far their
// fronts stand behind the doors' backs. ROOM_FRAG's GLAZED_TOPS has the compartments' tops.
let GLAZED_CLEAR: f32[5] = [0.29, 0.26, 0.245, 0.24, 0.197];
let GSHELF_BACK:  f32    = 0.01;
// The mahogany's band of an oak piece's own random (ROOM_FRAG's ROOM_WALLS: own 0.901 to
// 0.923; the panelling takes 0 to 0.9, the thresholds 0.95), each piece's tone within it.
let GLAZED_OWN:  f32 = 0.901;
let GLAZED_TONE: f32 = 0.022;
// The glass's kind: drawn after the room by its own shader, not the windows'.
let MAT_CASE_GLASS: f32 = 16.0;
var glazed_on = true;

// The profiles in centimetres (out from the face, up, the light's occlusion), bottom to top.
// The plinth, 12 cm, 1.8 cm proud: a plain face under a torus and a fillet.
let GLAZED_PLINTH_P: float3[11] = [
    float3 { 1.8, 0.0, 0.7 }, float3 { 1.8, 7.0, 0.9 }, float3 { 2.3, 7.4, 0.95 }, float3 { 2.6, 8.2, 1.0 },
    float3 { 2.7, 8.9, 1.0 }, float3 { 2.5, 9.6, 1.0 }, float3 { 2.0, 10.0, 0.95 }, float3 { 1.2, 10.0, 0.9 },
    float3 { 1.2, 11.0, 0.9 }, float3 { 0.6, 11.6, 0.85 }, float3 { 0.0, 12.0, 0.8 },
];
// The base's top board, 4.5 cm on a cavetto bed, 2.6 cm proud, its edge a thumbnail ovolo.
let GLAZED_LEDGE_P: float3[10] = [
    float3 { 0.0, 0.0, 0.7 }, float3 { 0.3, 0.8, 0.75 }, float3 { 0.9, 1.3, 0.8 }, float3 { 1.6, 1.5, 0.85 },
    float3 { 2.6, 1.5, 0.9 }, float3 { 2.6, 3.4, 1.0 }, float3 { 2.45, 3.95, 1.0 }, float3 { 2.05, 4.35, 1.0 },
    float3 { 1.5, 4.5, 1.0 }, float3 { 0.0, 4.5, 1.0 },
];
// The upper case's foot, 3 cm, 1 cm proud: a small ovolo.
let GLAZED_FOOT_P: float3[5] = [
    float3 { 1.0, 0.0, 0.8 }, float3 { 1.0, 1.2, 0.9 }, float3 { 0.75, 2.0, 0.92 }, float3 { 0.35, 2.6, 0.88 },
    float3 { 0.0, 3.0, 0.8 },
];
// The cornice, 14 cm, 6.6 cm proud: a bead, a deep cavetto, a fillet, the corona's flat
// face, a small ovolo cap and a step back to the top.
let GLAZED_CORNICE_P: float3[20] = [
    float3 { 0.0, 0.0, 0.85 }, float3 { 0.4, 0.2, 0.9 }, float3 { 0.6, 0.7, 0.95 }, float3 { 0.4, 1.2, 0.9 },
    float3 { 0.0, 1.4, 0.85 }, float3 { 0.3, 1.4, 0.85 }, float3 { 0.37, 2.7, 0.86 }, float3 { 0.97, 3.9, 0.88 },
    float3 { 1.8, 4.9, 0.9 }, float3 { 2.9, 5.7, 0.93 }, float3 { 4.0, 6.2, 0.96 }, float3 { 5.3, 6.4, 1.0 },
    float3 { 5.3, 7.0, 1.0 }, float3 { 5.8, 7.0, 1.0 }, float3 { 5.8, 11.0, 1.0 }, float3 { 6.4, 11.3, 1.0 },
    float3 { 6.6, 11.9, 1.0 }, float3 { 6.3, 12.5, 1.0 }, float3 { 5.6, 12.7, 1.0 }, float3 { 0.0, 14.0, 1.0 },
];
// A drawer's knob, turned (radius, height out of the face; millimetres): a rose on the
// face, a neck, a mushroom head.
let GLAZED_KNOB: float2[8] = [
    float2 { 0.0, 0.0 }, float2 { 7.5, 0.0 }, float2 { 6.0, 2.5 }, float2 { 4.0, 6.0 }, float2 { 4.0, 12.0 },
    float2 { 9.0, 17.0 }, float2 { 11.0, 21.5 }, float2 { 0.0, 26.0 },
];

// The case on the stove's end wall of shell s, its glass into `glass`, its books unless
// `books_on` is false. Its seeds from a copy of its own, so the curtains' and the books'
// after it keep theirs.
fn glazed_case(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&, s: Shell,
               books_on: bool, uses: books::Uses&) {
    guard glazed_on else { return; }
    var seed: i64 = 7919 * 3 + 138;
    let first = verts.len;
    let w = GLAZED_WIDTH;
    let wb = wall_builder(s, s.walls[STOVE_WALL]);
    let b = moved(wb, (GLAZED_MID - 0.5 * w) * m(), GLAZED_GAP * m());
    glazed_base(verts, indices, b, seed);
    glazed_upper(verts, indices, glass, glass_indices, b, books_on, uses, seed);
    // Its oak made mahogany: each piece's own random into the band, the books and brass kept.
    for i in first..verts.len {
        let v .= verts[i];
        guard floor(v.mat + 0.001) == surfaces::MAT_OAK else { continue; }
        v.mat = surfaces::MAT_OAK + GLAZED_OWN + GLAZED_TONE * (v.mat - surfaces::MAT_OAK) / 0.9;
    }
}

// A panel over s0..s1, y0..y1 with its face at z: a frame `rim` wide round a field sunk
// `sink`, the field's four reveals (a door's or a drawer's front).
fn sunk_panel(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32,
              z: f32, rim: f32, sink: f32, deep: f32, seed: i64&) {
    let a = s0 + rim;
    let c = s1 - rim;
    let lo = y0 + rim;
    let hi = y1 - rim;
    // The frame's four pieces, their outer edges the door's, which the gap round it shows.
    oak_box(verts, indices, b, float3 { s0, y0, z - deep }, float3 { s1, lo, z }, FACE_FRONT | FACE_BOTTOM | FACE_LEFT | FACE_RIGHT,
            1.0, 0.5, seed);
    oak_box(verts, indices, b, float3 { s0, hi, z - deep }, float3 { s1, y1, z }, FACE_FRONT | FACE_TOP | FACE_LEFT | FACE_RIGHT,
            1.0, 0.5, seed);
    oak_box(verts, indices, b, float3 { s0, lo, z - deep }, float3 { a, hi, z }, FACE_FRONT | FACE_LEFT, 1.0, 0.5, seed);
    oak_box(verts, indices, b, float3 { c, lo, z - deep }, float3 { s1, hi, z }, FACE_FRONT | FACE_RIGHT, 1.0, 0.5, seed);
    // The field and its reveals.
    oak_box(verts, indices, b, float3 { a, lo, z - deep }, float3 { c, hi, z - sink }, FACE_FRONT, 0.92, 0.92, seed);
    oak_box(verts, indices, b, float3 { a, hi, z - sink }, float3 { c, hi + 0.001, z }, FACE_BOTTOM, 1.0, 0.7, seed);
    oak_box(verts, indices, b, float3 { a, lo - 0.001, z - sink }, float3 { c, lo, z }, FACE_TOP, 1.0, 0.85, seed);
    oak_box(verts, indices, b, float3 { a - 0.001, lo, z - sink }, float3 { a, hi, z }, FACE_RIGHT, 1.0, 0.8, seed);
    oak_box(verts, indices, b, float3 { c, lo, z - sink }, float3 { c + 0.001, hi, z }, FACE_LEFT, 1.0, 0.8, seed);
}

// The dark behind a door's or a drawer's gap: a back over the opening, deep in the case.
fn gap_back(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32,
            seed: i64&) {
    oak_box(verts, indices, b, float3 { s0, y0, z - 0.001 }, float3 { s1, y1, z }, FACE_FRONT, 0.12, 0.12, seed);
}

// A brass escutcheon (a keyhole's plate) at s, y on a face at z: a thin shield.
fn escutcheon(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s: f32, y: f32, z: f32) {
    box_m(verts, indices, b, s - 0.007, s + 0.007, y - 0.014, y + 0.014, z, z + 0.0012, surfaces::MAT_BRASS + 0.1);
}

// The cupboard base: its plinth, sides, front frame, two panelled doors under two drawers,
// and its moulded top.
fn glazed_base(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, seed: i64&) {
    let w = GLAZED_WIDTH;
    let d = GLAZED_BASE_D;
    let mid = 0.5 * w;
    profiled(verts, indices, b, w, d, GLAZED_PLINTH_P[..], 0.0, seed);
    profiled(verts, indices, b, w, d, GLAZED_LEDGE_P[..], BASE_TOP_LOW * 100.0, seed);
    flat(verts, indices, b, 0.0, w, BASE_TOP, GLAZED_UPPER_D, d, 1.0, 1.0, seed);
    // The sides, their outer faces and the frame's stiles in front.
    oak_box(verts, indices, b, float3 { 0.0, GLAZED_PLINTH, 0.0 }, float3 { GLAZED_STILE, BASE_TOP_LOW, d },
            FACE_LEFT | FACE_FRONT, 0.95, 0.9, seed);
    oak_box(verts, indices, b, float3 { w - GLAZED_STILE, GLAZED_PLINTH, 0.0 }, float3 { w, BASE_TOP_LOW, d },
            FACE_RIGHT | FACE_FRONT, 0.95, 0.9, seed);
    // The rails: under the doors, between the doors and the drawers, over the drawers; the
    // middle stile.
    let s0 = GLAZED_STILE;
    let s1 = w - GLAZED_STILE;
    oak_box(verts, indices, b, float3 { s0, GLAZED_PLINTH, d - 0.02 }, float3 { s1, BASE_RAIL_LOW, d }, FACE_FRONT, 0.95, 0.9, seed);
    oak_box(verts, indices, b, float3 { s0, DRAWER_LOW - 0.025, d - 0.02 }, float3 { s1, DRAWER_LOW, d }, FACE_FRONT, 1.0, 0.9, seed);
    oak_box(verts, indices, b, float3 { s0, DRAWER_HIGH, d - 0.02 }, float3 { s1, BASE_TOP_LOW, d }, FACE_FRONT, 1.0, 0.9, seed);
    oak_box(verts, indices, b, float3 { mid - 0.025, BASE_RAIL_LOW, d - 0.02 }, float3 { mid + 0.025, DRAWER_HIGH, d }, FACE_FRONT,
            1.0, 0.9, seed);
    // The two doors and the two drawers, each in its opening with a gap round it.
    let g = GDOOR_GAP;
    let bays: float2[2] = [float2 { s0, mid - 0.025 }, float2 { mid + 0.025, s1 }];
    for bay, j in bays {
        gap_back(verts, indices, b, bay.x, bay.y, BASE_RAIL_LOW, DRAWER_LOW - 0.025, d - 0.03, seed);
        sunk_panel(verts, indices, b, bay.x + g, bay.y - g, BASE_RAIL_LOW + g, DRAWER_LOW - 0.025 - g, d, 0.07, 0.006, 0.022, seed);
        gap_back(verts, indices, b, bay.x, bay.y, DRAWER_LOW, DRAWER_HIGH, d - 0.03, seed);
        sunk_panel(verts, indices, b, bay.x + g, bay.y - g, DRAWER_LOW + g, DRAWER_HIGH - g, d, 0.025, 0.003, 0.022, seed);
        // Its knob in the drawer's middle, a keyhole's plate on the door by the middle stile.
        let ds = 0.5 * (bay.x + bay.y);
        let dy = 0.5 * (DRAWER_LOW + DRAWER_HIGH);
        lathe_along(verts, indices, b, float3 { ds, dy, d }, float3 { 0.0, 0.0, 1.0 }, GLAZED_KNOB[..], 16, surfaces::MAT_BRASS + 0.1);
        let ks = if j == 0 { bay.y - 0.045 } else { bay.x + 0.045 };
        escutcheon(verts, indices, b, ks, 0.5 * (BASE_RAIL_LOW + DRAWER_LOW) + 0.03, d);
    }
}

// The upper case: its foot, sides, back, bottom, top and frieze, the middle upright, the
// shelves with their books, the two glazed doors, the cornice.
fn glazed_upper(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&,
                b: surfaces::Builder, books_on: bool, uses: books::Uses&, seed: i64&) {
    let w = GLAZED_WIDTH;
    let d = GLAZED_UPPER_D;
    let mid = 0.5 * w;
    profiled(verts, indices, b, w, d, GLAZED_FOOT_P[..], BASE_TOP * 100.0, seed);
    profiled(verts, indices, b, w, d, GLAZED_CORNICE_P[..], GLAZED_CORNICE * 100.0, seed);
    flat(verts, indices, b, 0.0, w, GLAZED_TOP, 0.0, d, 1.0, 1.0, seed);
    // The sides: out, in, and their front edges (the frame's stiles, the doors' gap beside).
    let st = GLAZED_SIDE;
    oak_box(verts, indices, b, float3 { 0.0, UPPER_FOOT, 0.0 }, float3 { st, GLAZED_CORNICE, d }, FACE_LEFT | FACE_FRONT, 0.95, 0.9,
            seed);
    oak_box(verts, indices, b, float3 { w - st, UPPER_FOOT, 0.0 }, float3 { w, GLAZED_CORNICE, d }, FACE_RIGHT | FACE_FRONT, 0.95,
            0.9, seed);
    let in0 = st;
    let in1 = w - st;
    let back_z = CASE_BACK;
    let shelf_front = d - GDOOR_THICK - GSHELF_BACK;
    oak_box(verts, indices, b, float3 { in0 - 0.001, DOORS_LOW, back_z }, float3 { in0, DOORS_HIGH, shelf_front }, FACE_RIGHT,
            AO_SIDE, AO_SIDE, seed);
    oak_box(verts, indices, b, float3 { in1, DOORS_LOW, back_z }, float3 { in1 + 0.001, DOORS_HIGH, shelf_front }, FACE_LEFT,
            AO_SIDE, AO_SIDE, seed);
    // The front's rails: the bottom one over the foot, the frieze under the cornice; inside,
    // the bottom board's top and the top board's underside; the back.
    oak_box(verts, indices, b, float3 { st, UPPER_FOOT, d - 0.02 }, float3 { w - st, DOORS_LOW, d }, FACE_FRONT, 0.95, 0.9, seed);
    oak_box(verts, indices, b, float3 { st, DOORS_HIGH, d - 0.02 }, float3 { w - st, GLAZED_CORNICE, d }, FACE_FRONT, 1.0, 0.9,
            seed);
    flat(verts, indices, b, in0, in1, DOORS_LOW, back_z, d - 0.02, 1.0, AO_SHELF, seed);
    flat(verts, indices, b, in0, in1, DOORS_HIGH, back_z, d - 0.02, -1.0, AO_UNDER, seed);
    back(verts, indices, b, in0, in1, DOORS_LOW, DOORS_HIGH, seed);
    // The middle upright behind the doors' meeting.
    let up = 0.5 * CASE_UPRIGHT;
    oak_box(verts, indices, b, float3 { mid - up, DOORS_LOW, back_z }, float3 { mid + up, DOORS_HIGH, shelf_front },
            FACE_LEFT | FACE_RIGHT | FACE_FRONT, 0.8, AO_SIDE, seed);
    // The shelves and their books, two bays, bottom up.
    let bays: float2[2] = [float2 { in0, mid - up }, float2 { mid + up, in1 }];
    let book_seed = (GLAZED_MID * 1000.0) as i64 + 31;
    var y = DOORS_LOW;
    for k in GLAZED_CLEAR.len {
        let clear = GLAZED_CLEAR[k];
        if k > 0 {
            for bay in bays {
                oak_box(verts, indices, b, float3 { bay.x, y - CASE_BOARD, back_z }, float3 { bay.y, y, shelf_front },
                        FACE_TOP | FACE_BOTTOM | FACE_FRONT, 1.0, AO_SHELF, seed);
            }
        }
        if books_on {
            let first = if k == 0 { 1 << books::Q } else if k < 4 { 1 << books::O } else { 1 << books::D };
            let also = if k == 0 { 1 << books::O } else if k < 4 { 1 << books::D } else { 1 << books::S };
            for bay, j in bays {
                // Behind glass, so faded little: a touch more toward the window wall (+s) and up.
                let fade = float2 { 0.03 + 0.01 * k + 0.04 * j, 0.03 + 0.01 * k + 0.04 * j + 0.03 };
                var sh = books::Shelf { bay.x + 0.003, bay.y - 0.003, y, clear, shelf_front, shelf_front - back_z, first, also,
                                        book_seed + 17 * k + 5 * j, fade, false };
                sh.reversed = books::reads_reversed(b);
                var row = books::fill(sh, uses);
                books::put(verts, indices, b, sh, row);
            }
        }
        y += clear + CASE_BOARD;
    }
    // The glazed doors in the opening between the sides' stiles.
    let g = GDOOR_GAP;
    let doors: float2[2] = [float2 { st + g, mid - 0.5 * g }, float2 { mid + 0.5 * g, w - st - g }];
    for dr, j in doors {
        glazed_door(verts, indices, glass, glass_indices, b, dr.x, dr.y, DOORS_LOW + g, DOORS_HIGH - g, d, j, seed);
    }
    // The right door's meeting bead over the joint, and its keyhole's plate.
    oak_box(verts, indices, b, float3 { mid - 0.012, DOORS_LOW + g, d }, float3 { mid + 0.012, DOORS_HIGH - g, d + 0.006 },
            FACE_FRONT | FACE_LEFT | FACE_RIGHT | FACE_TOP | FACE_BOTTOM, 1.0, 0.85, seed);
    escutcheon(verts, indices, b, mid + 0.03, 0.5 * (DOORS_LOW + DOORS_HIGH) - 0.05, d);
}

// A glazed door over s0..s1, y0..y1, its face at z: stiles, rails and the upright bar, each
// edge toward the glass showing the rebate's depth; the two panes behind as MAT_CASE_GLASS,
// each its own random (its fraction) for its waviness.
fn glazed_door(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&,
               b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32, which: i64, seed: i64&) {
    let t = GDOOR_THICK;
    let a = s0 + GDOOR_STILE;
    let c = s1 - GDOOR_STILE;
    let lo = y0 + GDOOR_LOW;
    let hi = y1 - GDOOR_TOP;
    let bm = 0.5 * (a + c);
    let zb = z - t;
    oak_box(verts, indices, b, float3 { s0, y0, zb }, float3 { s1, lo, z }, FACE_FRONT | FACE_TOP | FACE_BOTTOM | FACE_LEFT | FACE_RIGHT,
            1.0, 0.6, seed);
    oak_box(verts, indices, b, float3 { s0, hi, zb }, float3 { s1, y1, z }, FACE_FRONT | FACE_TOP | FACE_BOTTOM | FACE_LEFT | FACE_RIGHT,
            1.0, 0.6, seed);
    oak_box(verts, indices, b, float3 { s0, lo, zb }, float3 { a, hi, z }, FACE_FRONT | FACE_LEFT | FACE_RIGHT, 1.0, 0.6, seed);
    oak_box(verts, indices, b, float3 { c, lo, zb }, float3 { s1, hi, z }, FACE_FRONT | FACE_LEFT | FACE_RIGHT, 1.0, 0.6, seed);
    oak_box(verts, indices, b, float3 { bm - 0.5 * GDOOR_BAR, lo, zb + 0.004 }, float3 { bm + 0.5 * GDOOR_BAR, hi, z - 0.002 },
            FACE_FRONT | FACE_LEFT | FACE_RIGHT, 1.0, 0.75, seed);
    // The two panes in the rebate.
    let gz = z - GDOOR_GLASS;
    let panes: float2[2] = [float2 { a, bm - 0.5 * GDOOR_BAR }, float2 { bm + 0.5 * GDOOR_BAR, c }];
    for pn, i in panes {
        let own = 0.02 + 0.96 * surfaces::hash(2 * which + i, 41);
        quad_m(glass, glass_indices, b, [float3 { pn.x, lo, gz }, float3 { pn.y, lo, gz }, float3 { pn.y, hi, gz },
                                         float3 { pn.x, hi, gz }], MAT_CASE_GLASS + own);
    }
}
