// The glazed bookcase on the stove's end wall (tasks 138 and 139): a freestanding mahogany
// library case of about 1900 near the corner by the window wall, as library-autumn-02 and
// style-01 place it, its form and detail after the close-up (build/notes/glazed-case/ref/),
// 2.50 × 1.50 × 0.42 m (the user's choice, build/notes/glazed-case-3/, 2026-12-04). A base of two
// beaded drawers with bail pulls over two raised-panel doors, on a plinth cut to two
// bracket feet, under a ledge with a rounded lip; an upper case of two glazed doors, one
// pane each behind beads with an astragal at their meeting, five compartments of books with
// no middle upright, under a frieze and a cornice; pilasters with chamfered edges, a sunk
// panel, a moulded foot and capital at both storeys' front corners (task 146); brass
// escutcheons, one lock with its key on the right upper door, hinges. Built with the shell (the hall's cases'
// helpers, bookcases.goose), its wood the oak group's with two bands of its own random that
// ROOM_FRAG draws as its wood (render3d::glazed_wood): the frame and its mouldings, each
// member's grain along it (GLAZED_OWN), figured leaves on the doors' fields and the drawers'
// fronts (GLAZED_VENEER); its glass into the shell's glass list as
// MAT_CASE_GLASS, drawn by its own shader (ROOM_FRAG's CASE_GLASS).
namespace room_shell;
import std;
import vec;
import math;

// Where it stands: its middle along the stove's end wall (the plan's y), its width over the
// cornice and the ledge, and how far its back stands off the wall (the wainscot's cap is
// 9 cm out). Its side toward the window wall stands 0.33 m clear of that wall's cap.
let GLAZED_MID:   f32 = 5.83;
let GLAZED_WIDTH: f32 = 1.5;
let GLAZED_GAP:   f32 = 0.095;
// Its height to the cornice's top; the cornice and the frieze grow with it from the
// spec's 2.35 m, the base stays, the rest goes to the glazed doors and the shelves.
let GLAZED_TOP:  f32 = 2.5;
let GLAZED_SIZE: f32 = GLAZED_TOP / 2.35;
// The base (metres, z out from the case's back): its carcass's inset from the width each
// side, its front's depth (the doors' and the frame's faces), the ledge's lip, the plinth's
// face; heights over the floor: the plinth's board and its moulding's top, the doors'
// opening, the drawers' opening, the ledge's foot and top (the upper case's foot).
let BASE_IN:          f32    = 0.02;
let BASE_FRONT:       f32    = 0.40;
let GLAZED_BASE_D:    f32    = 0.42;
let PLINTH_FRONT:     f32    = 0.41;
let PLINTH_BOARD:     f32    = 0.085;
let PLINTH_TOP:       f32    = 0.115;
let BASE_DOORS:       float2 = float2 { 0.13, 0.69 };
let BASE_DRAWERS:     float2 = float2 { 0.71, 0.83 };
let GLAZED_LEDGE_LOW: f32    = 0.845;
let BASE_TOP:         f32    = 0.90;
// The bracket feet: a foot's length along the front and the side, the back feet's, the
// cutout's height between them.
let FOOT_LONG: f32 = 0.13;
let FOOT_BACK: f32 = 0.06;
let FOOT_CUT:  f32 = 0.05;
// The base's frame's middle muntin's width.
let MUNTIN: f32 = 0.024;
// The pilasters at both storeys' front corners: the shaft's width, how far in from the case's
// side it stands and its face proud of the case's front; the frame and the doors start
// PILASTER_SPAN in from the side. The sunk panel stops PANEL_STOP short of the shaft's ends.
let PILASTER:       f32 = 0.06;
let PILASTER_IN:    f32 = 0.008;
let PILASTER_PROUD: f32 = 0.012;
let PILASTER_SPAN:  f32 = PILASTER_IN + PILASTER;
// Its sides and its foot's and capital's backs run this far into the case, so none of their
// corners lies on the edges of the case's own pieces there (mesh_close's welds and splits).
let PILASTER_BURY: f32 = 0.004;
let PANEL_STOP:    f32 = 0.05;
// The upper case: its carcass's inset from the width each side, its doors' face, the glass
// behind it, the shelves' fronts; its sides' thickness; heights: the doors, the frieze, the
// cornice's foot and the top; inside, the bottom board's top.
let GLAZED_UPPER_IN: f32 = 0.05;
let GLAZED_UPPER_D:  f32 = 0.32;
let GLAZED_GLASS:    f32 = 0.308;
let GLAZED_SHELF:    f32 = 0.292;
let GLAZED_SIDE:     f32 = 0.022;
let DOORS_LOW:       f32 = 0.905;
let CORNICE_LOW:     f32 = GLAZED_TOP - 0.062 * GLAZED_SIZE;
let FRIEZE_LOW:      f32 = CORNICE_LOW - 0.056 * GLAZED_SIZE;
let DOORS_HIGH:      f32 = FRIEZE_LOW - 0.004;
let INNER_LOW:       f32 = 0.968;
// The glazed doors (metres): the outer stiles, the meeting stiles, the top and bottom rails,
// their thickness, the gap round each door; the astragal's width.
let GDOOR_STILE: f32 = 0.055;
let GDOOR_MEET:  f32 = 0.045;
let GDOOR_TOP:   f32 = 0.065;
let GDOOR_LOW:   f32 = 0.075;
let GDOOR_THICK: f32 = 0.022;
let GDOOR_GAP:   f32 = 0.0025;
let ASTRAGAL:    f32 = 0.016;
// The compartments' clear heights, bottom up, filling INNER_LOW to the top board's
// underside (23 mm under the doors' top) with four shelves between, each a fifth of the
// height over the spec's. ROOM_FRAG's GLAZED_TOPS has their tops.
let SHELF_MORE:   f32    = 0.2 * (DOORS_HIGH - 2.228);
let GLAZED_CLEAR: f32[5] = [0.245 + SHELF_MORE, 0.235 + SHELF_MORE, 0.23 + SHELF_MORE, 0.225 + SHELF_MORE, 0.214 + SHELF_MORE];
// The books' spines stand this far behind the glass at most (the shelf's front for books).
let BOOKS_BACK: f32 = 0.036;
// The case wood's bands of an oak piece's own random (ROOM_FRAG's ROOM_WALLS: the frame from
// 0.901, the figured leaves from 0.912, each GLAZED_TONE wide; the panelling takes 0 to 0.9,
// the thresholds 0.925 and over), each piece's tone within its band.
let GLAZED_OWN:    f32 = 0.901;
let GLAZED_VENEER: f32 = 0.912;
let GLAZED_TONE:   f32 = 0.010;
// The glass's kind: drawn after the room by its own shader, not the windows'.
let MAT_CASE_GLASS: f32 = 16.0;
var glazed_on = true;

// The profiles in centimetres (out from the base line, up, the light's occlusion), bottom
// to top. The plinth's moulding, 3 cm, from its board's face (1 cm out of the base's) in to
// the base's: a torus between fillets and a small cavetto.
let PLINTH_P: float3[11] = [
    float3 { 1.0, 0.0, 0.8 }, float3 { 1.0, 0.3, 0.85 }, float3 { 1.2, 0.6, 0.95 }, float3 { 1.3, 1.0, 1.0 },
    float3 { 1.2, 1.4, 1.0 }, float3 { 0.95, 1.7, 0.9 }, float3 { 0.6, 1.8, 0.8 }, float3 { 0.6, 2.3, 0.85 },
    float3 { 0.3, 2.45, 0.8 }, float3 { 0.08, 2.75, 0.75 }, float3 { 0.0, 3.0, 0.7 },
];
// The ledge, 5.5 cm, 2 cm proud of the base: two stacked fillets under a rounded lip, its
// top flat back to the base line. The lip is half an ellipse (1.1 cm out, 2 cm down and
// 2.2 up from its front at 3.3), a point every 15°, so a reflection rolls over it evenly.
let GLAZED_LEDGE_P: float3[18] = [
    float3 { 0.0, 0.0, 0.6 }, float3 { 0.4, 0.0, 0.7 }, float3 { 0.4, 0.7, 0.8 }, float3 { 0.9, 0.7, 0.8 },
    float3 { 0.9, 1.3, 0.9 }, float3 { 1.18, 1.37, 0.91 }, float3 { 1.45, 1.57, 0.92 }, float3 { 1.68, 1.89, 0.94 },
    float3 { 1.85, 2.3, 0.96 }, float3 { 1.96, 2.78, 0.98 }, float3 { 2.0, 3.3, 1.0 }, float3 { 1.96, 3.87, 1.0 },
    float3 { 1.85, 4.4, 1.0 }, float3 { 1.68, 4.86, 1.0 }, float3 { 1.45, 5.21, 1.0 }, float3 { 1.18, 5.43, 1.0 },
    float3 { 0.9, 5.5, 1.0 }, float3 { 0.0, 5.5, 1.0 },
];
// The cornice, 6.2 cm over the frieze, 4.5 cm proud of the upper case, top down as the spec
// lists it: a rounded upper ledge, a shallow S band, an outward cavetto, a narrow bead.
let GLAZED_CORNICE_P: float3[22] = [
    float3 { 0.0, 0.0, 0.7 }, float3 { 0.35, 0.15, 0.8 }, float3 { 0.55, 0.55, 0.9 }, float3 { 0.4, 0.95, 0.85 },
    float3 { 0.15, 1.1, 0.75 }, float3 { 0.5, 1.15, 0.75 }, float3 { 0.55, 1.9, 0.78 }, float3 { 0.8, 2.6, 0.82 },
    float3 { 1.3, 3.15, 0.86 }, float3 { 2.0, 3.55, 0.9 }, float3 { 2.8, 3.75, 0.94 }, float3 { 2.9, 3.75, 0.95 },
    float3 { 2.9, 4.05, 0.95 }, float3 { 3.25, 4.2, 0.97 }, float3 { 3.5, 4.45, 1.0 }, float3 { 3.65, 4.75, 1.0 },
    float3 { 4.15, 4.85, 1.0 }, float3 { 4.45, 5.15, 1.0 }, float3 { 4.5, 5.6, 1.0 }, float3 { 4.35, 6.0, 1.0 },
    float3 { 3.95, 6.2, 1.0 }, float3 { 0.0, 6.2, 1.0 },
];
// The rings round the openings (metres: in from the opening's edge, out of the face, the
// light's occlusion). A lower door's frame's ovolo stepping down to the panel's margin, the
// bevel rising to its raised field 3.5 mm behind the frame's face.
let RAISED_P: float3[10] = [
    float3 { 0.0, 0.0, 1.0 }, float3 { 0.002, -0.0007, 0.95 }, float3 { 0.0045, -0.003, 0.85 }, float3 { 0.0055, -0.006, 0.72 },
    float3 { 0.0062, -0.0085, 0.58 }, float3 { 0.0095, -0.0088, 0.5 }, float3 { 0.012, -0.0088, 0.6 },
    float3 { 0.040, -0.0042, 0.92 }, float3 { 0.042, -0.0035, 1.0 }, float3 { 0.0425, -0.0035, 1.0 },
];
// A drawer's cock bead round its front's edge, 4 mm proud, and the front.
let COCK_P: float3[7] = [
    float3 { 0.0, 0.0, 0.7 }, float3 { 0.0, 0.0022, 0.85 }, float3 { 0.0008, 0.0034, 0.95 }, float3 { 0.002, 0.004, 1.0 },
    float3 { 0.0032, 0.0034, 0.95 }, float3 { 0.004, 0.0022, 0.8 }, float3 { 0.0046, 0.0, 0.65 },
];
// A glazed door's sticking down to its pane: a fillet, a small bead, a shallow bevel to the
// glass, 12 mm behind the door's face.
let GLAZE_P: float3[7] = [
    float3 { 0.0, 0.0, 1.0 }, float3 { 0.0015, -0.0006, 0.95 }, float3 { 0.003, -0.0022, 0.9 }, float3 { 0.0038, -0.0042, 0.8 },
    float3 { 0.0044, -0.0055, 0.7 }, float3 { 0.0085, -0.0105, 0.5 }, float3 { 0.0092, -0.012, 0.4 },
];
// A pilaster's shaft's edge across (metres along the front from its side, out of its face):
// the side returned into the case's front, a 6 mm chamfer, the fillet to the sunk panel's edge;
// the other edge is its mirror.
let PILASTER_EDGE: float2[4] = [float2 { 0.0, -PILASTER_PROUD - PILASTER_BURY }, float2 { 0.0, -0.006 }, float2 { 0.006, 0.0 }, float2 { 0.015, 0.0 }];
// The sunk panel between them (metres: in from its edge, out of the shaft's face, the light's
// occlusion): a cove 5.5 mm across down to its floor 4.8 mm deep.
let PANEL_P: float3[6] = [
    float3 { 0.0, 0.0, 1.0 }, float3 { 0.0012, -0.0004, 0.96 }, float3 { 0.0028, -0.0018, 0.9 }, float3 { 0.0042, -0.0036, 0.85 },
    float3 { 0.0051, -0.0046, 0.82 }, float3 { 0.0055, -0.0048, 0.82 },
];
// The pilaster's foot (centimetres: out from the shaft's face, up, the light's occlusion),
// 5.3 cm: closed underneath, a plain block 4 mm proud, a torus 6 mm proud, a fillet and a
// cavetto into the shaft, its top closed back over the chamfers.
let PILASTER_FOOT_P: float3[14] = [
    float3 { -1.6, 0.0, 0.6 }, float3 { 0.4, 0.0, 0.7 }, float3 { 0.4, 3.2, 0.85 }, float3 { 0.55, 3.42, 0.9 },
    float3 { 0.6, 3.7, 0.95 }, float3 { 0.55, 3.98, 0.95 }, float3 { 0.4, 4.2, 0.9 }, float3 { 0.3, 4.28, 0.85 },
    float3 { 0.3, 4.45, 0.85 }, float3 { 0.14, 4.56, 0.82 }, float3 { 0.05, 4.78, 0.85 }, float3 { 0.0, 5.05, 0.9 },
    float3 { 0.0, 5.3, 0.92 }, float3 { -0.6, 5.3, 0.92 },
];
// Its capital, 4.5 cm: closed under the chamfers, a bead, the neck, an ovolo under a square
// abacus 8 mm proud, its top back into the case's front.
let PILASTER_CAP_P: float3[14] = [
    float3 { -0.6, 0.0, 0.8 }, float3 { 0.0, 0.0, 0.85 }, float3 { 0.12, 0.06, 0.9 }, float3 { 0.25, 0.3, 0.95 },
    float3 { 0.12, 0.54, 0.9 }, float3 { 0.0, 0.6, 0.85 }, float3 { 0.0, 2.2, 0.9 }, float3 { 0.14, 2.26, 0.9 },
    float3 { 0.34, 2.42, 0.93 }, float3 { 0.52, 2.68, 0.96 }, float3 { 0.6, 3.0, 1.0 }, float3 { 0.8, 3.0, 1.0 },
    float3 { 0.8, 4.5, 1.0 }, float3 { -1.6, 4.5, 0.8 },
];
// The astragal over the glazed doors' meeting: a half round 4 mm proud.
let ASTRAGAL_P: float2[7] = [
    float2 { 0.0, 0.0 }, float2 { 0.001, 0.0024 }, float2 { 0.0035, 0.0037 }, float2 { 0.008, 0.004 },
    float2 { 0.0125, 0.0037 }, float2 { 0.015, 0.0024 }, float2 { 0.016, 0.0 },
];
// The bracket foot's ogee from the foot's inner edge up to the cutout's line (metres along,
// up).
let OGEE: float2[7] = [
    float2 { 0.0, 0.0 }, float2 { 0.0, 0.012 }, float2 { 0.005, 0.021 }, float2 { 0.014, 0.027 },
    float2 { 0.022, 0.033 }, float2 { 0.027, 0.041 }, float2 { 0.03, 0.05 },
];
// Brass (millimetres: radius, along its axis). A hinge's knuckle, 55 mm, with its two tips;
// a bail's rosette and post; a key's shank.
let KNUCKLE: float2[6] = [
    float2 { 0.0, -3.5 }, float2 { 2.0, -2.5 }, float2 { 3.0, 0.0 }, float2 { 3.0, 55.0 }, float2 { 2.0, 57.5 }, float2 { 0.0, 58.5 },
];
let BAIL_ROSETTE: float2[7] = [
    float2 { 0.0, 0.0 }, float2 { 7.0, 0.0 }, float2 { 7.0, 1.0 }, float2 { 5.0, 2.4 }, float2 { 2.5, 3.4 }, float2 { 2.2, 7.5 },
    float2 { 0.0, 8.0 },
];
// The upper doors' key (millimetres): its shank (radius, out of the plate) with a turned
// collar; its bow's half depth along the shank, half height, and the bow's own radius
// (metres). The keyhole's height (a hand's, 1.32 m) and its place from the doors' meeting: the
// middle of the meeting stile's wood the astragal leaves, from the astragal's edge to where the
// sticking's round turns down (its fillet and shoulder read as the stile's face).
let KEY_SHANK: float2[10] = [
    float2 { 0.0, 0.0 }, float2 { 2.0, 0.0 }, float2 { 2.0, 7.5 }, float2 { 2.8, 8.2 }, float2 { 3.5, 9.4 }, float2 { 3.5, 10.8 },
    float2 { 2.8, 11.8 }, float2 { 2.1, 12.6 }, float2 { 2.1, 16.0 }, float2 { 0.0, 16.0 },
];
let KEY_BOW:    float3 = float3 { 0.009, 0.012, 0.0018 };
let KEY_HEIGHT: f32    = 1.32;
let KEY_ALONG:  f32    = 0.5 * (0.5 * ASTRAGAL + 0.5 * GDOOR_GAP + GDOOR_MEET + GLAZE_P[2].x);
// The escutcheons' outlines: up the plate (-1 its foot, 1 its top) the half width (1 the
// plate's): a tapered finial each end over a waisted neck, the body between. The lower
// door's and the drawers' are shorter and plainer.
let LONG_PLATE: float2[14] = [
    float2 { -1.0, 0.06 }, float2 { -0.92, 0.28 }, float2 { -0.84, 0.16 }, float2 { -0.74, 0.48 }, float2 { -0.62, 0.32 },
    float2 { -0.5, 0.78 }, float2 { -0.36, 1.0 }, float2 { 0.36, 1.0 }, float2 { 0.5, 0.78 }, float2 { 0.62, 0.32 },
    float2 { 0.74, 0.48 }, float2 { 0.84, 0.16 }, float2 { 0.92, 0.28 }, float2 { 1.0, 0.06 },
];
let SHORT_PLATE: float2[8] = [
    float2 { -1.0, 0.1 }, float2 { -0.8, 0.45 }, float2 { -0.55, 0.75 }, float2 { -0.3, 1.0 }, float2 { 0.3, 1.0 },
    float2 { 0.55, 0.75 }, float2 { 0.8, 0.45 }, float2 { 1.0, 0.1 },
];

// The case on the stove's end wall of shell s, its glass into `glass`, its books unless
// `books_on` is false. Its seeds from a copy of its own, so the curtains' and the books'
// after it keep theirs.
fn glazed_case(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&, s: Shell,
               books_on: bool, uses: books::Uses&) {
    guard glazed_on else { return; }
    var seed: i64 = 7919 * 3 + 139;
    let first = verts.len;
    let b = glazed_builder(s);
    // The right door as someone facing the case sees it: at low s where s runs to their left.
    let right_low = books::reads_reversed(b);
    var veneer: int2[..16] = [];
    glazed_base(verts, indices, b, right_low, veneer, seed);
    glazed_upper(verts, indices, glass, glass_indices, b, right_low, books_on, uses, seed);
    // Its oak made the case's wood: each piece's own random into its band, the books and brass kept.
    for i in first..verts.len {
        let v .= verts[i];
        guard floor(v.mat + 0.001) == surfaces::MAT_OAK else { continue; }
        var figured = false;
        let ii = i as i32;
        for r in veneer { if ii >= r.x && ii < r.y { figured = true; } }
        let band = if figured { GLAZED_VENEER } else { GLAZED_OWN };
        v.mat = surfaces::MAT_OAK + band + GLAZED_TONE * (v.mat - surfaces::MAT_OAK) / 0.9;
    }
}

// The case's builder in shell s: s along the stove's end wall from the case's side toward
// the hall wall, z out of the wall from its back.
fn glazed_builder(s: Shell) -> surfaces::Builder {
    return moved(wall_builder(s, s.walls[STOVE_WALL]), (GLAZED_MID - 0.5 * GLAZED_WIDTH) * m(), GLAZED_GAP * m());
}

// The five shelves behind the glass for its books, bottom up: octavos with duodecimos, the
// top one duodecimos and smaller; their spines BOOKS_BACK behind the glass at most; faded a
// little, a touch more toward the window.
fn glazed_shelves(b: surfaces::Builder) -> books::Shelf[5] {
    let in0 = GLAZED_UPPER_IN + GLAZED_SIDE;
    let in1 = GLAZED_WIDTH - GLAZED_UPPER_IN - GLAZED_SIDE;
    let front = GLAZED_GLASS - BOOKS_BACK;
    let toward: f32 = if books::reads_reversed(b) { 0.0 } else { 1.0 };
    let book_seed = (GLAZED_MID * 1000.0) as i64 + 37;
    var out: books::Shelf[5] = [books::Shelf { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, 0, 0, float2_0, false, -1.0 }; 5];
    var y = INNER_LOW;
    for clear, k in GLAZED_CLEAR {
        let first = if k < 4 { 1 << books::O } else { 1 << books::D };
        let also = if k < 4 { 1 << books::D } else { 1 << books::S };
        let fade = float2 { 0.03 + 0.008 * k + 0.03 * toward, 0.03 + 0.008 * k + 0.03 * (1.0 - toward) };
        out[k] = books::Shelf { in0 + 0.003, in1 - 0.003, y, clear, front, front - CASE_BACK, first, also, book_seed + 17 * k, fade,
                                books::reads_reversed(b), GLAZED_SHELF - front };
        y += clear + CASE_BOARD;
    }
    return out;
}

// The map of the figured leaf n (0 up, in the order they are made) over s0..s1 from y0
// (metres), a door's field or a drawer's front: its grain up, book-matched about its middle,
// which lies on LEAF_PERIOD times n + 1 across (ROOM_FRAG's mahogany mirrors its case atlas
// there and reads each field's leaves by it), its foot a multiple of LEAF_PERIOD up and a
// little more by the seed: a different place in the leaf for each.
let LEAF_PERIOD: f32 = 32.0;
fn veneer_map(seed: i64&, n: i64, s0: f32, s1: f32, y0: f32) -> surfaces::Map {
    let k = m();
    seed++;
    let leaf = LEAF_PERIOD * (1 + n) as f32;
    let up = LEAF_PERIOD * (1.0 + floor(surfaces::hash(seed, 3) * 3.0)) + 0.04 * k * surfaces::hash(seed, 2);
    return surfaces::Map { float2 { leaf - 0.5 * (s0 + s1) * k, up - y0 * k }, float4 { 1.0, 0.0, 0.0, 1.0 } };
}

// A ring of a profile mitred round the rectangle s0..s1, y0..y1 (metres, its face at z),
// each point in from the rectangle's edge, out of the face, and its occlusion: a frame's
// moulding stepping down to a panel, a bead round a drawer, the sticking round a pane. Each
// side takes its member's grain (maps: bottom, right, top, left), the corners mitred; with
// `field` the last point's rectangle closed by a face on map fm. Normals as sweep's: smooth
// where the profile turns less than surfaces::CREASE. The field's first vertex out (the
// ring's end without one).
fn mitred_ring(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32,
        prof: float3[], maps: surfaces::Map[4], field: bool, fm: surfaces::Map, own: f32) -> i32 {
    let k = m();
    let outs: float3[4] = [float3 { 0.0, -1.0, 0.0 }, float3 { 1.0, 0.0, 0.0 }, float3 { 0.0, 1.0, 0.0 }, float3 { -1.0, 0.0, 0.0 }];
    let last = prof.len - 1;
    // Each segment's normal in the profile's plane: x out toward the edge, y out of the face.
    var flat: float2[..16] = [];
    for j in last {
        let d = float2 { prof[j + 1].x - prof[j].x, prof[j + 1].y - prof[j].y };
        flat.push(if length(d) > 1e-7 { normalize(float2 { d.y, d.x }) } else { float2_0 });
    }
    for j in last {
        let a = prof[j];
        let c = prof[j + 1];
        let n = flat[j];
        guard length_sq(n) > 0.0 else { continue; }
        let pa = if j > 0 && length_sq(flat[j - 1]) > 0.0 { flat[j - 1] } else { n };
        let pc = if j + 1 < last && length_sq(flat[j + 1]) > 0.0 { flat[j + 1] } else { n };
        let za = z + a.y;
        let zc = z + c.y;
        // bottom, right, top, left
        let sides: float3[4][4] = [
            [float3 { s0 + a.x, y0 + a.x, za }, float3 { s1 - a.x, y0 + a.x, za }, float3 { s1 - c.x, y0 + c.x, zc }, float3 { s0 + c.x, y0 + c.x, zc }],
            [float3 { s1 - a.x, y0 + a.x, za }, float3 { s1 - a.x, y1 - a.x, za }, float3 { s1 - c.x, y1 - c.x, zc }, float3 { s1 - c.x, y0 + c.x, zc }],
            [float3 { s1 - a.x, y1 - a.x, za }, float3 { s0 + a.x, y1 - a.x, za }, float3 { s0 + c.x, y1 - c.x, zc }, float3 { s1 - c.x, y1 - c.x, zc }],
            [float3 { s0 + a.x, y1 - a.x, za }, float3 { s0 + a.x, y0 + a.x, za }, float3 { s0 + c.x, y0 + c.x, zc }, float3 { s0 + c.x, y1 - c.x, zc }],
        ];
        for q, i in sides {
            let o = outs[i];
            let n3 = float3 { o.x * n.x, o.y * n.x, n.y };
            let na = surfaces::smooth_normal(n3, float3 { o.x * pa.x, o.y * pa.x, pa.y });
            let nc = surfaces::smooth_normal(n3, float3 { o.x * pc.x, o.y * pc.x, pc.y });
            let wa = surfaces::world_normal(b, na);
            let wc = surfaces::world_normal(b, nc);
            let base = verts.len as u32;
            let ns: float3[4] = [wa, wa, wc, wc];
            let ao: f32[4]    = [a.z, a.z, c.z, c.z];
            for e in 4 {
                let p = q[e] * k;
                verts.push(mesh::Vertex { surfaces::world(b, p.x, p.y, p.z), ns[e], surfaces::place(maps[i], p.x, p.y), ao[e], own });
            }
            indices.append([base, base + 1, base + 2, base, base + 2, base + 3]);
        }
    }
    let first = verts.len as i32;
    guard field else { return first; }
    let f = prof[last];
    let zf = (z + f.y) * k;
    let p: float3[4] = [float3 { (s0 + f.x) * k, (y0 + f.x) * k, zf }, float3 { (s1 - f.x) * k, (y0 + f.x) * k, zf },
                        float3 { (s1 - f.x) * k, (y1 - f.x) * k, zf }, float3 { (s0 + f.x) * k, (y1 - f.x) * k, zf }];
    var uv: float2[4] = [float2_0; 4];
    for e in 4 { uv[e] = surfaces::place(fm, p[e].x, p[e].y); }
    surfaces::quad(verts, indices, b, p, uv, [f.z, f.z, f.z, f.z], own);
    return first;
}

// The four members' maps of a frame round s0..s1, y0..y1 (metres), the rails' grain along
// them and the stiles' up, as ring takes them; and the oak's own random of one piece.
fn frame_maps(seed: i64&, s0: f32, s1: f32, y0: f32, y1: f32) -> surfaces::Map[4] {
    let k = m();
    var out: surfaces::Map[4] = [surfaces::Map { float2_0, float4_0 }; 4];
    for i in 4 {
        seed++;
        let rail = i % 2 == 0;
        out[i] = if rail { surfaces::piece_map(seed, false, s0 * k, y0 * k, 0.1 * k, (s1 - s0) * k, true) }
                 else { surfaces::piece_map(seed, true, s0 * k, y0 * k, 0.1 * k, (y1 - y0) * k, true) };
    }
    return out;
}
fn own_of(seed: i64&) -> f32 {
    seed++;
    return surfaces::MAT_OAK + 0.9 * surfaces::hash(seed, 9);
}

// A section (along s, out of the face; metres from (s0, z)) run straight up from y0 to y1:
// the astragal. Its grain up, its normals smoothed as sweep's.
fn upright_section(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, z: f32, sec: float2[], y0: f32, y1: f32,
           ao: f32, seed: i64&) {
    let k = m();
    var total: f32 = 0.0;
    for j in sec.len - 1 { total += length(sec[j + 1] - sec[j]); }
    seed++;
    let pm = surfaces::piece_map(seed, true, 0.0, y0 * k, total * k, (y1 - y0) * k, true);
    let ys: f32[2] = [y0, y1];
    section_up(verts, indices, b, s0, z, sec[..], ys[..], ao, pm, 0.0, own_of(seed));
}

// A section (along s, out of the face; metres from (s0, z)) run straight up through the
// heights ys, a row of vertices at each so the pieces meeting it there share its corners.
// Its places on map pm (its grain up) from t0 across the section's unwrapped width, its own
// random `own`, its normals smoothed as sweep's.
fn section_up(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, z: f32, sec: float2[], ys: f32[], ao: f32,
              pm: surfaces::Map, t0: f32, own: f32) {
    let k = m();
    var flat: float2[..32] = [];
    for j in sec.len - 1 {
        let d = sec[j + 1] - sec[j];
        flat.push(if length(d) > 1e-7 { normalize(float2 { -d.y, d.x }) } else { float2_0 });
    }
    let rows = ys.len as u32;
    var t = t0;
    for j in sec.len - 1 {
        let n = flat[j];
        let t1 = t + length(sec[j + 1] - sec[j]);
        guard length_sq(n) > 0.0 else {
            t = t1;
            continue;
        }
        let pa = if j > 0 && length_sq(flat[j - 1]) > 0.0 { flat[j - 1] } else { n };
        let pc = if j + 2 < sec.len && length_sq(flat[j + 1]) > 0.0 { flat[j + 1] } else { n };
        let n3 = float3 { n.x, 0.0, n.y };
        let wa = surfaces::world_normal(b, surfaces::smooth_normal(n3, float3 { pa.x, 0.0, pa.y }));
        let wc = surfaces::world_normal(b, surfaces::smooth_normal(n3, float3 { pc.x, 0.0, pc.y }));
        let base = verts.len as u32;
        let ends: float2[2] = [sec[j], sec[j + 1]];
        let ns:   float3[2] = [wa, wc];
        let ts:   f32[2]    = [t, t1];
        for e in 2 {
            for y in ys {
                let p = float3 { s0 + ends[e].x, y, z + ends[e].y } * k;
                verts.push(mesh::Vertex { surfaces::world(b, p.x, p.y, p.z), ns[e], surfaces::place(pm, ts[e] * k, p.y), ao, own });
            }
        }
        for h in rows - 1 {
            let lo = base + h;
            let hi = base + rows + h;
            indices.append([lo, hi, hi + 1, lo, hi + 1, lo + 1]);
        }
        t = t1;
    }
}

// A pilaster on the case's front at z from y0 to y1, its shaft over s0..s0 + PILASTER and
// PILASTER_PROUD proud: the moulded foot, the shaft (one board, its grain up) with its
// chamfered edges and the sunk panel between, the capital.
fn pilaster(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, z: f32, y0: f32, y1: f32, seed: i64&) {
    let k = m();
    let at = moved(b, s0 * k, (z - PILASTER_BURY) * k);
    let lo = y0 + 0.01 * PILASTER_FOOT_P[PILASTER_FOOT_P.len - 1].y;
    let hi = y1 - 0.01 * PILASTER_CAP_P[PILASTER_CAP_P.len - 1].y;
    profiled(verts, indices, at, PILASTER, PILASTER_PROUD + PILASTER_BURY, PILASTER_FOOT_P[..], y0 * 100.0, seed);
    profiled(verts, indices, at, PILASTER, PILASTER_PROUD + PILASTER_BURY, PILASTER_CAP_P[..], hi * 100.0, seed);
    seed++;
    let pm = surfaces::piece_map(seed, true, s0 * k, lo * k, PILASTER * k, (hi - lo) * k, true);
    let own = own_of(seed);
    let zf = z + PILASTER_PROUD;
    let last = PILASTER_EDGE.len - 1;
    let a = s0 + PILASTER_EDGE[last].x;
    let c = s0 + PILASTER - PILASTER_EDGE[last].x;
    let p0 = lo + PANEL_STOP;
    let p1 = hi - PANEL_STOP;
    let ys: f32[4] = [lo, p0, p1, hi];
    // Its edges, their places across the shaft's face as its s.
    let left_t0 = s0 + PILASTER_EDGE[2].x - length(PILASTER_EDGE[1] - PILASTER_EDGE[0]) - length(PILASTER_EDGE[2] - PILASTER_EDGE[1]);
    section_up(verts, indices, b, s0, zf, PILASTER_EDGE[..], ys[..], 1.0, pm, left_t0, own);
    var right: float2[4] = [float2_0; 4];
    for j in 4 { right[j] = float2 { PILASTER - PILASTER_EDGE[last - j].x, PILASTER_EDGE[last - j].y }; }
    section_up(verts, indices, b, s0, zf, right[..], ys[..], 1.0, pm, c, own);
    // The face over and under the panel, and the panel.
    for h in 2 {
        let ya = if h == 0 { lo } else { p1 };
        let yb = if h == 0 { p0 } else { hi };
        let p: float3[4] = [float3 { a, ya, zf } * k, float3 { c, ya, zf } * k, float3 { c, yb, zf } * k, float3 { a, yb, zf } * k];
        var uv: float2[4] = [float2_0; 4];
        for e in 4 { uv[e] = surfaces::place(pm, p[e].x, p[e].y); }
        surfaces::quad(verts, indices, b, p, uv, [1.0, 1.0, 1.0, 1.0], own);
    }
    let maps: surfaces::Map[4] = [pm, pm, pm, pm];
    let _ = mitred_ring(verts, indices, b, a, c, p0, p1, zf, PANEL_P[..], maps, true, pm, own);
}

// The pilasters at the front corners of a storey over s0..s1 with its front at z, from y0 to
// y1, and the case's front in the strips between them and its sides.
fn pilasters(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, z: f32, y0: f32, y1: f32,
             seed: i64&) {
    pilaster(verts, indices, b, s0 + PILASTER_IN, z, y0, y1, seed);
    pilaster(verts, indices, b, s1 - PILASTER_SPAN, z, y0, y1, seed);
    oak_box(verts, indices, b, float3 { s0, y0, z - 0.01 }, float3 { s0 + PILASTER_IN, y1, z }, FACE_FRONT, 0.85, 0.85, seed);
    oak_box(verts, indices, b, float3 { s1 - PILASTER_IN, y0, z - 0.01 }, float3 { s1, y1, z }, FACE_FRONT, 0.85, 0.85, seed);
}

// The dark behind a door's or a drawer's gap: a back over the opening, deep in the case.
fn gap_back(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32,
            seed: i64&) {
    oak_box(verts, indices, b, float3 { s0, y0, z - 0.001 }, float3 { s1, y1, z }, FACE_FRONT, 0.12, 0.12, seed);
}

// A plinth's board along builder pb (s along it from 0 to len, its face at z 0), its top at
// `top`: a foot `foot0` long at its start and `foot1` at its end, cut out between to
// FOOT_CUT with an ogee from each foot; the cutout's edge back through the board's
// thickness, and the dark under the case behind it.
fn bracket_board(verts: mesh::Vertex[>..]&, indices: u32[>..]&, pb: surfaces::Builder, len: f32, top: f32, foot0: f32, foot1: f32,
                 seed: i64&) {
    let k = m();
    // The foot of the board along it: (s, the bottom's height), left to right.
    var line: float2[..20] = [float2 { 0.0, 0.0 }];
    for q in OGEE { line.push(float2 { foot0 + q.x, q.y }); }
    for j in OGEE.len {
        let q = OGEE[OGEE.len - 1 - j];
        line.push(float2 { len - foot1 - q.x, q.y });
    }
    line.push(float2 { len, 0.0 });
    seed++;
    let pm = surfaces::piece_map(seed, false, 0.0, 0.0, top * k, len * k, true);
    let own = own_of(seed);
    // The face: one band from the cutout's line to the top, and under it a column between
    // each two points of the foot that differ along the board and in height, so its top
    // edge holds only its two corners.
    let band: float3[4] = [float3 { 0.0, FOOT_CUT, 0.0 } * k, float3 { len, FOOT_CUT, 0.0 } * k, float3 { len, top, 0.0 } * k,
                           float3 { 0.0, top, 0.0 } * k];
    var buv: float2[4] = [float2_0; 4];
    for e in 4 { buv[e] = surfaces::place(pm, band[e].x, band[e].y); }
    surfaces::quad(verts, indices, pb, band, buv, [0.8, 0.8, 0.85, 0.85], own);
    for j in line.len - 1 {
        let a = line[j];
        let c = line[j + 1];
        guard c.x - a.x > 1e-5 && (a.y < FOOT_CUT - 1e-5 || c.y < FOOT_CUT - 1e-5) else { continue; }
        let p: float3[4] = [float3 { a.x, a.y, 0.0 } * k, float3 { c.x, c.y, 0.0 } * k, float3 { c.x, FOOT_CUT, 0.0 } * k,
                            float3 { a.x, FOOT_CUT, 0.0 } * k];
        var uv: float2[4] = [float2_0; 4];
        for e in 4 { uv[e] = surfaces::place(pm, p[e].x, p[e].y); }
        surfaces::quad(verts, indices, pb, p, uv, [0.75, 0.75, 0.8, 0.8], own);
    }
    // The cutout's edge through the board (1.8 cm), from one foot's inner corner to the other's.
    let thick: f32 = 0.018;
    for j in 1..line.len - 2 {
        let a = line[j];
        let c = line[j + 1];
        let d = c - a;
        guard length(d) > 1e-6 else { continue; }
        let side = float3 { d.y, -d.x, 0.0 } / length(d);
        let p: float3[4] = [float3 { a.x, a.y, 0.0 } * k, float3 { c.x, c.y, 0.0 } * k, float3 { c.x, c.y, -thick } * k,
                            float3 { a.x, a.y, -thick } * k];
        var uv: float2[4] = [float2_0; 4];
        for e in 4 { uv[e] = surfaces::place(pm, p[e].x, p[e].y - p[e].z); }
        surfaces::quad(verts, indices, pb, p, uv, [0.55, 0.55, 0.35, 0.35], own, side);
    }
    // Under the case behind the cutout: dark.
    oak_box(verts, indices, pb, float3 { foot0, 0.0, -0.12 }, float3 { len - foot1, FOOT_CUT + 0.03, -0.119 }, FACE_FRONT, 0.1, 0.1, seed);
}

// A builder of the case's side at s (metres), its s running out from the wall, its face
// toward -s of b (side -1) or +s (1).
fn side_builder(b: surfaces::Builder, s: f32, side: f32) -> surfaces::Builder {
    return surfaces::Builder { b.o + b.d * (s * m()), b.n, b.d * side };
}

// The base: its plinth and bracket feet, sides, front frame and pilasters, two raised-panel
// doors under two beaded drawers, the ledge.
fn glazed_base(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, right_low: bool, veneer: int2[..16]&, seed: i64&) {
    let k = m();
    let w = GLAZED_WIDTH;
    let s0 = BASE_IN;
    let s1 = w - BASE_IN;
    let d = BASE_FRONT;
    let bb = moved(b, s0 * k, 0.0);
    // The plinth: its moulding along the front and both sides, the boards under it.
    profiled(verts, indices, bb, s1 - s0, d, PLINTH_P[..], PLINTH_BOARD * 100.0, seed);
    let pd = PLINTH_FRONT;
    bracket_board(verts, indices, moved(b, (s0 - 0.01) * k, pd * k), s1 - s0 + 0.02, PLINTH_BOARD, FOOT_LONG, FOOT_LONG, seed);
    for side in SIDES {
        let at = if side < 0.0 { s0 - 0.01 } else { s1 + 0.01 };
        // Seen from the side its s runs from the wall to the front: the back foot first.
        bracket_board(verts, indices, side_builder(b, at, side), pd, PLINTH_BOARD, FOOT_BACK, FOOT_LONG, seed);
    }
    // The ledge, and its top back to the wall.
    profiled(verts, indices, bb, s1 - s0, d, GLAZED_LEDGE_P[..], GLAZED_LEDGE_LOW * 100.0, seed);
    flat(verts, indices, b, s0, s1, BASE_TOP, 0.0, d, 1.0, 0.8, seed);
    // The sides, plain veneered boards.
    oak_box(verts, indices, b, float3 { s0, PLINTH_TOP, 0.0 }, float3 { s0 + 0.022, GLAZED_LEDGE_LOW, d }, FACE_LEFT, 0.95, 0.92, seed);
    oak_box(verts, indices, b, float3 { s1 - 0.022, PLINTH_TOP, 0.0 }, float3 { s1, GLAZED_LEDGE_LOW, d }, FACE_RIGHT, 0.95, 0.92, seed);
    pilasters(verts, indices, b, s0, s1, d, PLINTH_TOP, GLAZED_LEDGE_LOW, seed);
    // The frame between them: three rails and the middle muntin.
    let f0 = s0 + PILASTER_SPAN;
    let f1 = s1 - PILASTER_SPAN;
    let mid = 0.5 * w;
    let mu0 = mid - 0.5 * MUNTIN;
    let mu1 = mid + 0.5 * MUNTIN;
    // The rails and the muntin back to the openings' dark backs, their edges into the gaps
    // closed so no crack shows down a gap.
    let rail = FACE_FRONT | FACE_TOP | FACE_BOTTOM;
    let stile = FACE_FRONT | FACE_LEFT | FACE_RIGHT;
    oak_box(verts, indices, b, float3 { f0, PLINTH_TOP, d - 0.03 }, float3 { f1, BASE_DOORS.x, d }, rail, 0.9, 0.9, seed);
    oak_box(verts, indices, b, float3 { f0, BASE_DOORS.y, d - 0.03 }, float3 { f1, BASE_DRAWERS.x, d }, rail, 0.95, 0.9, seed);
    oak_box(verts, indices, b, float3 { f0, BASE_DRAWERS.y, d - 0.03 }, float3 { f1, GLAZED_LEDGE_LOW, d }, rail, 0.85, 0.9, seed);
    oak_box(verts, indices, b, float3 { mu0, BASE_DOORS.x, d - 0.03 }, float3 { mu1, BASE_DOORS.y, d }, stile, 0.95, 0.9, seed);
    oak_box(verts, indices, b, float3 { mu0, BASE_DRAWERS.x, d - 0.03 }, float3 { mu1, BASE_DRAWERS.y, d }, stile, 0.95, 0.9, seed);
    // The two doors and the two drawers, each in its opening with a gap round it.
    let g = GDOOR_GAP;
    let bays: float2[2] = [float2 { f0, mu0 }, float2 { mu1, f1 }];
    for bay, j in bays {
        let outer_low = j == 0;
        gap_back(verts, indices, b, bay.x, bay.y, BASE_DOORS.x, BASE_DOORS.y, d - 0.03, seed);
        raised_door(verts, indices, b, bay.x + g, bay.y - g, BASE_DOORS.x + g, BASE_DOORS.y - g, d, veneer, seed);
        gap_back(verts, indices, b, bay.x, bay.y, BASE_DRAWERS.x, BASE_DRAWERS.y, d - 0.03, seed);
        drawer(verts, indices, b, bay.x + g, bay.y - g, BASE_DRAWERS.x + g, BASE_DRAWERS.y - g, d, veneer, seed);
        // Two hinges on the door's outer edge; the keyhole on the right door by the muntin.
        let hs = if outer_low { bay.x + g - 0.001 } else { bay.y - g + 0.001 };
        hinge(verts, indices, b, hs, d, BASE_DOORS.x + 0.06);
        hinge(verts, indices, b, hs, d, BASE_DOORS.y - 0.12);
        let is_right = (j == 0) == right_low;
        if is_right {
            let ks = if outer_low { bay.y - g - 0.032 } else { bay.x + g + 0.032 };
            escutcheon_plate(verts, indices, b, ks, 0.5 * (BASE_DOORS.x + BASE_DOORS.y) + 0.02, d, 0.026, 0.009, SHORT_PLATE[..], true);
        }
    }
}

// A raised-panel door over s0..s1, y0..y1, its face at z: stiles and rails, their edges
// through its thickness, the ovolo and the bevelled field (a figured leaf) inside.
fn raised_door(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32,
               veneer: int2[..16]&, seed: i64&) {
    let st: f32 = 0.058;
    let rl: f32 = 0.064;
    let zb = z - 0.022;
    let all = FACE_FRONT | FACE_LEFT | FACE_RIGHT | FACE_TOP | FACE_BOTTOM;
    oak_box(verts, indices, b, float3 { s0, y0, zb }, float3 { s1, y0 + rl, z }, all, 1.0, 0.55, seed);
    oak_box(verts, indices, b, float3 { s0, y1 - rl, zb }, float3 { s1, y1, z }, all, 1.0, 0.55, seed);
    oak_box(verts, indices, b, float3 { s0, y0 + rl, zb }, float3 { s0 + st, y1 - rl, z }, FACE_FRONT | FACE_LEFT, 1.0, 0.55, seed);
    oak_box(verts, indices, b, float3 { s1 - st, y0 + rl, zb }, float3 { s1, y1 - rl, z }, FACE_FRONT | FACE_RIGHT, 1.0, 0.55, seed);
    let a = s0 + st;
    let c = s1 - st;
    let lo = y0 + rl;
    let hi = y1 - rl;
    let maps = frame_maps(seed, a, c, lo, hi);
    let fm = veneer_map(seed, veneer.len, a, c, lo);
    let v0 = mitred_ring(verts, indices, b, a, c, lo, hi, z, RAISED_P[..], maps, true, fm, own_of(seed));
    veneer.push(int2 { v0, verts.len as i32 });
}

// A drawer over s0..s1, y0..y1, its front's face at z: its edges, the cock bead round its
// front, the front (a figured leaf), the bail pull and the keyhole over it.
fn drawer(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32,
          veneer: int2[..16]&, seed: i64&) {
    oak_box(verts, indices, b, float3 { s0, y0, z - 0.02 }, float3 { s1, y1, z }, FACE_LEFT | FACE_RIGHT | FACE_TOP | FACE_BOTTOM, 1.0, 0.5,
            seed);
    let maps = frame_maps(seed, s0, s1, y0, y1);
    let fm = veneer_map(seed, veneer.len, s0, s1, y0);
    let v0 = mitred_ring(verts, indices, b, s0, s1, y0, y1, z, COCK_P[..], maps, true, fm, own_of(seed));
    veneer.push(int2 { v0, verts.len as i32 });
    let sc = 0.5 * (s0 + s1);
    let yc = 0.5 * (y0 + y1);
    bail(verts, indices, b, sc, yc - 0.004, z);
    escutcheon_plate(verts, indices, b, sc, yc + 0.028, z, 0.011, 0.0075, SHORT_PLATE[..], true);
}

// A brass bail pull at s, y on a face at z: two rosettes with their posts 76 mm apart, the
// loop hanging between them.
fn bail(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s: f32, y: f32, z: f32) {
    let half: f32 = 0.038;
    for side in SIDES {
        lathe_along(verts, indices, b, float3 { s + side * half, y, z }, TOWARD_ROOM, BAIL_ROSETTE[..], 10, WINDOW_HARDWARE, 0.6);
    }
    // The loop: from post to post through 28 mm of drop, standing 8 mm off the face as it
    // hangs from the posts' heads.
    var pts: float3[..12] = [];
    let n = 11;
    for i in n {
        let t: f32 = -1.0 + 2.0 * i / (n - 1);
        let e: f32 = 3.2;
        let drop = 0.028 * (1.0 - pow(abs(t), e));
        pts.push(float3 { s + half * t * (0.92 + 0.08 * abs(t)), y - drop, z + 0.0075 - 0.002 * (1.0 - abs(t)) });
    }
    brass_tube(verts, indices, b, pts[..], 0.0022, 6, WINDOW_HARDWARE + WEAR_SPAN * 0.5);
}

// A brass tube of radius r along the points pts (metres in b's frame), `sides` round,
// its normals off its axis; `across` (where given) the one direction square to it all along,
// as a ring in a plane has.
fn brass_tube(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, pts: float3[], r: f32, sides: i64, mat: f32,
              across: float3 = float3_0) {
    let k = m();
    let base = verts.len as u32;
    for p, i in pts {
        let a = if i > 0 { pts[i - 1] } else { p };
        let c = if i + 1 < pts.len { pts[i + 1] } else { p };
        let t = normalize(c - a);
        let ref = if abs(t.z) < 0.9 { float3 { 0.0, 0.0, 1.0 } } else { float3 { 0.0, 1.0, 0.0 } };
        let u = if length_sq(across) > 0.0 { across } else { normalize(cross(t, ref)) };
        let v = cross(t, u);
        for sd in sides + 1 {
            let ang: f32 = TAU * sd / sides;
            let out = u * cos(ang) + v * sin(ang);
            let q = (p + out * r) * k;
            verts.push(mesh::Vertex { surfaces::world(b, q.x, q.y, q.z), surfaces::world_normal(b, out), float2_0, 1.0, mat });
        }
    }
    let ring_n = (sides + 1) as u32;
    for i in pts.len - 1 {
        for sd in sides {
            let s0 = base + (i as u32) * ring_n + sd as u32;
            indices.append([s0, s0 + ring_n, s0 + ring_n + 1, s0, s0 + ring_n + 1, s0 + 1]);
        }
    }
}

// A brass escutcheon at s, y on a face at z: `half_h` and `half_w` its half height and half
// width, its outline up it (outline's points: up from -1 to 1, the half width's share),
// 1.5 mm thick with its face's edge eased; a keyhole in it where `keyhole`.
fn escutcheon_plate(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s: f32, y: f32, z: f32, half_h: f32, half_w: f32,
         outline: float2[], keyhole: bool) {
    let t: f32 = 0.0015;
    let mat = WINDOW_HARDWARE;
    for j in outline.len - 1 {
        let a = outline[j];
        let c = outline[j + 1];
        let ya = y + a.x * half_h;
        let yc = y + c.x * half_h;
        let wa = a.y * half_w;
        let wc = c.y * half_w;
        // The face, a little narrower than the edge's foot: the eased edge between.
        quad_m(verts, indices, b, [float3 { s - 0.8 * wa, ya, z + t }, float3 { s + 0.8 * wa, ya, z + t },
                                   float3 { s + 0.8 * wc, yc, z + t }, float3 { s - 0.8 * wc, yc, z + t }], mat);
        for side in SIDES {
            let sa = s + side * wa;
            let sc = s + side * wc;
            let fa = s + side * 0.8 * wa;
            let fc = s + side * 0.8 * wc;
            let out = float3 { side, 0.0, 0.0 };
            quad_m(verts, indices, b, [float3 { sa, ya, z }, float3 { sc, yc, z }, float3 { fc, yc, z + t }, float3 { fa, ya, z + t }],
                   mat + WEAR_SPAN * 0.4, out);
        }
    }
    guard keyhole else { return; }
    // The keyhole: a dark slot under a round head, just over the face.
    let hz = z + t + 0.0002;
    let kw: f32 = 0.0013;
    let kh: f32 = 0.004;
    var seed: i64 = 1;
    oak_box(verts, indices, b, float3 { s - kw, y - kh, hz - 0.0002 }, float3 { s + kw, y + 0.0005, hz }, FACE_FRONT, 0.02, 0.02, seed);
    oak_box(verts, indices, b, float3 { s - 0.0024, y, hz - 0.0002 }, float3 { s + 0.0024, y + 0.0042, hz }, FACE_FRONT, 0.02, 0.02, seed);
}

// A hinge's knuckle at s on a face at z, from y up: in the gap at the door's outer edge, a
// little ahead of the face.
fn hinge(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s: f32, z: f32, y: f32) {
    lathe_along(verts, indices, b, float3 { s, y, z + 0.0015 }, UPWARD, KNUCKLE[..], 6, WINDOW_HARDWARE, 0.3);
}

// A turned brass key in the keyhole at s, y on a plate's face at z, as a key rests in its
// lock with the bit down: the shank straight out of the plate with a collar, the oval bow
// standing upright on its end, in the plane of the shank and the bit.
fn door_key(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, s: f32, y: f32, z: f32) {
    lathe_along(verts, indices, b, float3 { s, y, z }, TOWARD_ROOM, KEY_SHANK[..], 8, WINDOW_HARDWARE, 0.8);
    let r = KEY_BOW.z;
    let near = z + 0.001 * KEY_SHANK[KEY_SHANK.len - 1].y - 0.4 * r;
    var pts: float3[..18] = [];
    let n = 17;
    for i in n {
        let a: f32 = TAU * i / (n - 1);
        pts.push(float3 { s, y + KEY_BOW.y * sin(a), near + KEY_BOW.x * (1.0 - cos(a)) });
    }
    brass_tube(verts, indices, b, pts[..], r, 6, WINDOW_HARDWARE + WEAR_SPAN * 0.8, float3 { 1.0, 0.0, 0.0 });
}

// The upper case: its sides, inside (back, bottom, shelves, top) with their books, the
// pilasters, the two glazed doors and their astragal, the frieze, the cornice, the brass.
fn glazed_upper(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&,
                b: surfaces::Builder, right_low: bool, books_on: bool, uses: books::Uses&, seed: i64&) {
    let k = m();
    let w = GLAZED_WIDTH;
    let d = GLAZED_UPPER_D;
    let s0 = GLAZED_UPPER_IN;
    let s1 = w - GLAZED_UPPER_IN;
    let mid = 0.5 * w;
    // The cornice along the front and both sides, its top back to the wall.
    var cornice = GLAZED_CORNICE_P;
    for i in cornice.len { cornice[i] = float3 { cornice[i].x * GLAZED_SIZE, cornice[i].y * GLAZED_SIZE, cornice[i].z }; }
    profiled(verts, indices, moved(b, s0 * k, 0.0), s1 - s0, d, cornice[..], CORNICE_LOW * 100.0, seed);
    flat(verts, indices, b, s0, s1, GLAZED_TOP, 0.0, d, 1.0, 1.0, seed);
    // The sides, out.
    oak_box(verts, indices, b, float3 { s0, BASE_TOP, 0.0 }, float3 { s0 + GLAZED_SIDE, CORNICE_LOW, d }, FACE_LEFT, 0.95, 0.92, seed);
    oak_box(verts, indices, b, float3 { s1 - GLAZED_SIDE, BASE_TOP, 0.0 }, float3 { s1, CORNICE_LOW, d }, FACE_RIGHT, 0.95, 0.92, seed);
    // The frieze over the doors, a fillet under it, a rail under the doors.
    let f0 = s0 + PILASTER_SPAN;
    let f1 = s1 - PILASTER_SPAN;
    oak_box(verts, indices, b, float3 { s0, FRIEZE_LOW, d - 0.02 }, float3 { s1, CORNICE_LOW, d }, FACE_FRONT, 1.0, 0.9, seed);
    oak_box(verts, indices, b, float3 { f0, DOORS_HIGH, d - 0.02 }, float3 { f1, FRIEZE_LOW, d + 0.002 }, FACE_FRONT | FACE_BOTTOM, 0.8,
            0.6, seed);
    oak_box(verts, indices, b, float3 { f0, BASE_TOP, d - 0.02 }, float3 { f1, DOORS_LOW, d }, FACE_FRONT, 0.8, 0.6, seed);
    pilasters(verts, indices, b, s0, s1, d, BASE_TOP, FRIEZE_LOW, seed);
    // Inside: the sides' inner faces, the back, the bottom board, the top board's underside.
    let in0 = s0 + GLAZED_SIDE;
    let in1 = s1 - GLAZED_SIDE;
    let back_z = CASE_BACK;
    let top_in = INNER_LOW + 4.0 * CASE_BOARD + GLAZED_CLEAR[0] + GLAZED_CLEAR[1] + GLAZED_CLEAR[2] + GLAZED_CLEAR[3] + GLAZED_CLEAR[4];
    oak_box(verts, indices, b, float3 { in0 - 0.001, INNER_LOW, back_z }, float3 { in0, top_in, GLAZED_SHELF }, FACE_RIGHT, AO_SIDE, AO_SIDE,
            seed);
    oak_box(verts, indices, b, float3 { in1, INNER_LOW, back_z }, float3 { in1 + 0.001, top_in, GLAZED_SHELF }, FACE_LEFT, AO_SIDE, AO_SIDE,
            seed);
    flat(verts, indices, b, in0, in1, INNER_LOW, back_z, GLAZED_SHELF, 1.0, AO_SHELF, seed);
    flat(verts, indices, b, in0, in1, top_in, back_z, GLAZED_SHELF, -1.0, AO_UNDER, seed);
    back(verts, indices, b, in0, in1, INNER_LOW, top_in, seed);
    // The shelves the whole width, and their books: tall leather sets, densely stocked.
    var y = INNER_LOW;
    for clear, kk in GLAZED_CLEAR {
        if kk > 0 {
            oak_box(verts, indices, b, float3 { in0, y - CASE_BOARD, back_z }, float3 { in1, y, GLAZED_SHELF },
                    FACE_TOP | FACE_BOTTOM | FACE_FRONT, 0.9, AO_SHELF, seed);
        }
        y += clear + CASE_BOARD;
    }
    if books_on {
        let shs = glazed_shelves(b);
        for sh in shs {
            var row = books::fill(sh, uses, true);
            books::put(verts, indices, b, sh, row);
        }
    }
    // The glazed doors between the pilasters, meeting in the middle under the astragal.
    let g = GDOOR_GAP;
    let doors: float2[2] = [float2 { f0 + g, mid - 0.5 * g }, float2 { mid + 0.5 * g, f1 - g }];
    for dr, j in doors {
        glazed_door(verts, indices, glass, glass_indices, b, dr.x, dr.y, DOORS_LOW + g, DOORS_HIGH - g, d, j == 1, j, seed);
        let hs = if j == 0 { dr.x - 0.001 } else { dr.y + 0.001 };
        hinge(verts, indices, b, hs, d, DOORS_LOW + 0.13);
        hinge(verts, indices, b, hs, d, DOORS_HIGH - 0.19);
    }
    upright_section(verts, indices, b, mid - 0.5 * ASTRAGAL, d, ASTRAGAL_P[..], DOORS_LOW + g, DOORS_HIGH - g, 0.95, seed);
    // The lock on the right door's meeting stile, the active door's (the left one is bolted
    // inside): its escutcheon and the key in its keyhole's round head, at KEY_HEIGHT.
    let ks = if right_low { mid - KEY_ALONG } else { mid + KEY_ALONG };
    escutcheon_plate(verts, indices, b, ks, KEY_HEIGHT, d, 0.05, 0.011, LONG_PLATE[..], true);
    door_key(verts, indices, b, ks, KEY_HEIGHT + 0.0021, d + 0.0015);
}

// A glazed door over s0..s1, y0..y1, its face at z, its meeting stile at s0 (`meet_low`) or
// s1: stiles and rails with their edges, the sticking round the opening down to the one
// pane in its rebate, MAT_CASE_GLASS with its own random (its fraction) for its waviness.
fn glazed_door(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&,
               b: surfaces::Builder, s0: f32, s1: f32, y0: f32, y1: f32, z: f32, meet_low: bool, which: i64, seed: i64&) {
    let zb = z - GDOOR_THICK;
    let a = s0 + (if meet_low { GDOOR_MEET } else { GDOOR_STILE });
    let c = s1 - (if meet_low { GDOOR_STILE } else { GDOOR_MEET });
    let lo = y0 + GDOOR_LOW;
    let hi = y1 - GDOOR_TOP;
    let all = FACE_FRONT | FACE_TOP | FACE_BOTTOM | FACE_LEFT | FACE_RIGHT;
    oak_box(verts, indices, b, float3 { s0, y0, zb }, float3 { s1, lo, z }, all, 1.0, 0.55, seed);
    oak_box(verts, indices, b, float3 { s0, hi, zb }, float3 { s1, y1, z }, all, 1.0, 0.55, seed);
    oak_box(verts, indices, b, float3 { s0, lo, zb }, float3 { a, hi, z }, FACE_FRONT | FACE_LEFT, 1.0, 0.55, seed);
    oak_box(verts, indices, b, float3 { c, lo, zb }, float3 { s1, hi, z }, FACE_FRONT | FACE_RIGHT, 1.0, 0.55, seed);
    let maps = frame_maps(seed, a, c, lo, hi);
    let none = surfaces::Map { float2_0, float4_0 };
    let _ = mitred_ring(verts, indices, b, a, c, lo, hi, z, GLAZE_P[..], maps, false, none, own_of(seed));
    // The pane, its edges under the sticking's foot.
    let e = GLAZE_P[GLAZE_P.len - 1].x - 0.002;
    let gz = GLAZED_GLASS;
    let own = 0.02 + 0.96 * surfaces::hash(which, 41);
    quad_m(glass, glass_indices, b, [float3 { a + e, lo + e, gz }, float3 { c - e, lo + e, gz }, float3 { c - e, hi - e, gz },
                                     float3 { a + e, hi - e, gz }], MAT_CASE_GLASS + own);
}

// Where hands go on the case, as this file places the hardware (metres; ROOM_FRAG's
// GLAZED_HANDS repeats it for mahogany_age's wear, test/model3d/glazed.goose checks): the upper
// lock's keyhole from the middle and its height, the drawers' bails from the middle (each in
// its bay between the pilasters and the muntin), the right base door's keyhole from it.
fn glazed_hands_numbers() -> float4 {
    let half = 0.5 * GLAZED_WIDTH;
    let bail = half - 0.5 * (BASE_IN + PILASTER_SPAN + half - 0.5 * MUNTIN);
    return float4 { KEY_ALONG, KEY_HEIGHT, bail, 0.5 * MUNTIN + GDOOR_GAP + 0.032 };
}

// The numbers ROOM_FRAG's glazed_shade repeats (its GLAZED_AT, GLAZED_DEEP, GLAZED_UP,
// GLAZED_IN, GLAZED_PANE and GLAZED_TOPS), as this file builds the case:
// test/model3d/glazed.goose checks the shader against them.
fn glazed_shade_numbers() -> float4[5], f32[6] {
    let half = 0.5 * GLAZED_WIDTH;
    let pane_edge = GLAZE_P[GLAZE_P.len - 1].x - 0.002;
    let v: float4[5] = [
        float4 { GLAZED_GAP, GLAZED_MID, half, GLAZED_UPPER_IN },
        float4 { BASE_FRONT, GLAZED_BASE_D, GLAZED_UPPER_D, GLAZED_UPPER_D + 0.01 * GLAZED_SIZE * GLAZED_CORNICE_P[18].x },
        float4 { GLAZED_LEDGE_LOW, BASE_TOP, CORNICE_LOW, GLAZED_TOP },
        float4 { GLAZED_GLASS, GLAZED_SHELF, CASE_BACK, half - GLAZED_UPPER_IN - GLAZED_SIDE },
        float4 { 0.5 * GDOOR_GAP + GDOOR_MEET + pane_edge, half - GLAZED_UPPER_IN - PILASTER_SPAN - GDOOR_GAP - GDOOR_STILE - pane_edge,
                 DOORS_LOW + GDOOR_GAP + GDOOR_LOW + pane_edge, DOORS_HIGH - GDOOR_GAP - GDOOR_TOP - pane_edge },
    ];
    var tops: f32[6] = [INNER_LOW, 0.0, 0.0, 0.0, 0.0, 0.0];
    var y = INNER_LOW;
    for clear, k in GLAZED_CLEAR {
        y += clear;
        tops[k + 1] = y;
        y += CASE_BOARD;
    }
    return v, tops;
}
