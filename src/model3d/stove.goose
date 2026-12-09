// The library's tiled stove (task 107, round 2 of build/notes/stove-2/): a pale celadon stove
// across the corner of the hall wall and the stove's end wall, fired from the hall. In plan
// its front, four tiles wide, faces the room's middle at 45°; from each end of the front a
// side, one tile with a reeded pilaster, runs back square to it, then a return turns 45°
// and runs square into its wall, STOVE_GAP short of it. From the floor up: a tiled plinth
// and a base moulding; a lower body 4 cm proud, three rows, with the warming niche's brass
// door in the front's middle; the waist at 1.21 m as style-01 has it, a torus, a plain band
// and an ovolo; the upper body, six rows;
// the frieze and the cornice as library-stove-03's corner shows them, the ledge 13 cm out;
// and the crest on its bar, set back on the ledge (stove_crest.goose). The tiles are not geometry: each face carries
// uv in metres along it and up, scaled to its whole tiles, and ROOM_FRAG's glaze (MAT_TILE)
// draws the joints, the front's running bond, and each tile's tilt and roll; the bands in
// relief (the egg bands, the frieze, the waist's leaves) read their cells in
// stove_relief.goose's atlas by their uv, whole repeats a face. Built once with the shell.
//
// Plan metres as shell.goose: x along the window wall from the stove's end, y from the hall
// wall. The outline at an offset d out of the upper body's faces runs from the hall wall up
// the first return, round the side, the front and the other side, and down the other
// return to the end wall.
namespace room_shell;
import std;
import vec;
import math;

let STOVE_GAP:      f32 = 0.06;     // the body off both walls
let STOVE_END:      f32 = 0.01;     // where the mouldings die into the walls
let STOVE_HALF:     f32 = 0.48;     // half the front, two tiles
let STOVE_BACK:     f32 = 1.038823; // the returns' faces off the other wall: STOVE_GAP + 0.30 + STOVE_HALF √2
let STOVE_FRONT_AT: f32 = 1.209117; // the front's face from the corner along the diagonal: the sides 0.22
let STOVE_ROUND:    f32 = 0.015;    // the body's outer corners, a tile's roll
let STOVE_TILE_W:   f32 = 0.24;
let STOVE_TILE_H:   f32 = 0.245;
// How far apart the faces' u start, twelve tiles, so each face's tiles hash apart.
let STOVE_FACE_U: f32 = 2.88;
// The stove's reach on both walls, 2 cm past the plinth's return: the wainscot stops there,
// and the wall from the corner to it, the strip beside and behind the stove, is painted
// plaster from the floor to the stove's top, the paper over it (shell_mesh::strip_paint).
let STOVE_STOP: f32 = 1.11;
// The ledge's top; the crest stands over it.
let STOVE_TOP: f32 = 3.40;
// The waist, 16 cm, its foot where style-01 has it (1.18 to 1.36 m there): three rows of
// 0.30 m under it, six of 0.27 m over it to the frieze.
let WAIST_LOW:  f32 = 1.21;
let WAIST_HIGH: f32 = 1.37;

// The faces in the outline's order, each a plan normal and its distance from the corner
// along it (x, y, distance): the return on the hall wall's side, its side, the front, the
// other side, the return on the end wall's side; and their tiles across (0 for a return:
// its u is metres from its inner corner, a whole tile there and the cut piece at the wall).
let STOVE_LINES: float3[5] = [
    float3 { 1.0, 0.0, 1.038823 }, float3 { 0.707107, -0.707107, 0.48 }, float3 { 0.707107, 0.707107, 1.209117 },
    float3 { -0.707107, 0.707107, 0.48 }, float3 { 0.0, 1.0, 1.038823 },
];
let STOVE_ACROSS: f32[5] = [0.0, 1.0, 4.0, 1.0, 0.0];
let STOVE_FRONT_FACE = 2;

// The glaze's parts (ROOM_FRAG's MAT_TILE, the code in its material's fraction, sixteenths):
// a moulding (its vertical joints only), tiles in running bond (the front), tiles stacked
// (the sides and returns), bare glaze; and the bands in relief (stove_relief.goose's
// atlas), each its cell: the large egg-and-dart, the small one under the ledge, the small
// eggs under the frieze, the frieze, the sides' acanthus spray in it, the waist's leaves;
// and the crest's two layers' fronts (stove_crest.goose).
let GLAZE_MOULDING = 0;
let GLAZE_BOND = 1;
let GLAZE_STACK = 2;
let GLAZE_BARE = 3;
let GLAZE_EGG_LARGE = 4;
let GLAZE_EGG_SMALL = 5;
let GLAZE_EGGS = 6;
let GLAZE_FRIEZE = 7;
let GLAZE_SPRAY = 8;
let GLAZE_LEAF = 9;
let GLAZE_CREST = 10;
let GLAZE_LIP = 11;
// The relief bands' repeats along the band (metres), each face holding whole ones: the
// front's 24 large eggs, 3 frieze repeats; the sides' spray one to a side.
fn glaze_pitch(code: i64) -> f32 {
    if code == GLAZE_EGG_LARGE { return 0.04; }
    if code == GLAZE_EGG_SMALL { return 0.025; }
    if code == GLAZE_EGGS { return 0.02; }
    if code == GLAZE_FRIEZE { return 0.32; }
    if code == GLAZE_LEAF { return 0.14; }
    return 0.0;
}
fn glaze(code: i64) -> f32 { surfaces::MAT_TILE + (code + 0.5) / 16.0 }

// stove_on false leaves the stove out (the tuner's --stove off); the wainscot stops and the
// strips stay either way. stove_door_on false, the default, leaves the door out: the stove fired and
// its niche reached from the hall, the room's front all tiles.
var stove_on = true;
var stove_door_on = false;
// stove_glaze_cream true, the default (task 156, 2026-12-09), gives a c. 1890 tin glaze:
// warm cream-white, rougher and gently undulating, crazed, seeing the room's baked reflection
// under the physical light. With it false, stove_glaze_old true gives the glaze as it was
// before 2026-12-05 (the tuner's --stove-glaze old): option A's white colour and its bake
// albedo, roughness 0.08, no cushion, a 10 mm roll, the sharp reflection's least spread 0.01,
// no crazing (render3d's SurfacesBlock.stove); both false gives the crazed celadon (the
// tuner's --stove-glaze new or K), which fit the room less well (2026-12-07).
// stove_pilaster_new true, the default, gives the framed panel pilasters
// (stove_panel_pilaster); false the reeded ones (--stove-pilaster old).
var stove_glaze_old = false;
var stove_glaze_cream = true;
var stove_pilaster_new = true;

// A point of the outline: where it is in the plan, its normal there, and its u.
struct StovePoint { at: float2, normal: float2, u: f32 }
// The outline: its points face by face, face f's from starts[f] to starts[f + 1] - 1,
// each consecutive two a segment; at a corner both faces have a point, each its own normal.
struct StoveOutline { pts: StovePoint[16], starts: i64[6] }

// Where lines a and c, each moved out by d, meet.
fn lines_meet(a: float3, c: float3, d: f32) -> float2 {
    let ca = a.z + d;
    let cc = c.z + d;
    let det = a.x * c.y - a.y * c.x;
    return float2 { (ca * c.y - cc * a.y) / det, (a.x * cc - c.x * ca) / det };
}

// The outline at offset d, its returns ending `end` off the walls: for `tiles` the front's
// two outer corners rounded STOVE_ROUND and each face's u scaled to its whole tiles; for a
// moulding sharp mitres, and the front in four pieces whose inner joints stand square to it
// at the tiles' (a point at each), its two end pieces running out to the mitres whatever
// its offset.
fn stove_outline(d: f32, end: f32, tiles: bool) -> StoveOutline {
    let round: f32 = if tiles { STOVE_ROUND } else { 0.0 };
    var v: float2[6] = [float2_0; 6];
    v[0] = float2 { STOVE_BACK + d, end };
    for k in 1..5 { v[k] = lines_meet(STOVE_LINES[k - 1], STOVE_LINES[k], d); }
    v[5] = float2 { end, STOVE_BACK + d };
    var o = StoveOutline { [StovePoint { float2_0, float2_0, 0.0 }; 16], [0; 6] };
    var n = 0;
    for f in 5 {
        o.starts[f] = n;
        let a = v[f];
        let c = v[f + 1];
        let len = length(c - a);
        let t = (c - a) / len;
        let nf = float2 { STOVE_LINES[f].x, STOVE_LINES[f].y };
        let base = STOVE_FACE_U * f;
        let scale = if STOVE_ACROSS[f] > 0.0 { STOVE_ACROSS[f] * STOVE_TILE_W / len } else { 1.0 };
        // u along the face: scaled to whole tiles, or a return's from its inner corner.
        let first = if f == 0 { len } else { 0.0 };
        let sign: f32 = if f == 0 { -1.0 } else { 1.0 };
        // The rounded corners: the end of face 1 and both of face 2's ends, the start of face 3.
        let round_a = round > 0.0 && (f == 2 || f == 3);
        let round_c = round > 0.0 && (f == 1 || f == 2);
        if round_a {
            let m = normalize(nf + float2 { STOVE_LINES[f - 1].x, STOVE_LINES[f - 1].y });
            o.pts[n] = StovePoint { a + t * round - nf * round + m * round, m, base };
            o.pts[n + 1] = StovePoint { a + t * round, nf, base + round * scale };
            n += 2;
        } else {
            o.pts[n] = StovePoint { a, nf, base + first * scale };
            n += 1;
        }
        if !tiles && f == STOVE_FRONT_FACE {
            let mid = 0.5 * (a + c);
            o.pts[n] = StovePoint { mid - t * STOVE_TILE_W, nf, base + STOVE_TILE_W };
            o.pts[n + 1] = StovePoint { mid + t * STOVE_TILE_W, nf, base + 3.0 * STOVE_TILE_W };
            n += 2;
        }
        if round_c {
            let m = normalize(nf + float2 { STOVE_LINES[f + 1].x, STOVE_LINES[f + 1].y });
            o.pts[n] = StovePoint { c - t * round, nf, base + (len - round) * scale };
            o.pts[n + 1] = StovePoint { c - t * round - nf * round + m * round, m, base + len * scale };
            n += 2;
        } else {
            o.pts[n] = StovePoint { c, nf, base + (first + sign * len) * scale };
            n += 1;
        }
    }
    o.starts[5] = n;
    return o;
}

// A plan point at height h (metres) in the room's frame, and a plan normal turned up by
// `out_up` (its out and up parts).
fn stove_world(s: Shell, p: float2, h: f32) -> float3 {
    let r = room_of(s, p);
    return float3 { r.x, surfaces::FLOOR_Y + h * m(), r.y };
}
fn stove_normal(n: float2, out_up: float2) -> float3 { normalize(float3 { -n.x * out_up.x, out_up.y, -n.y * out_up.x }) }

// A band round the outline from offset da at height ha to dc at hc, each row's normal (out,
// up), occlusion and v (metres), the front's material `front` and the other faces' `mat`.
// A band in relief gives its repeat `pitch`: each face's u is then counted in repeats, the
// face holding whole ones from its corner, and the sides take `side` whole if it is given.
fn stove_band(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, da: f32, ha: f32, na: float2, ao_a: f32, va: f32,
              dc: f32, hc: f32, nc: float2, ao_c: f32, vc: f32, mat: f32, front: f32, end: f32, tiles: bool,
              pitch: f32 = 0.0, side: f32 = -1.0) {
    let pa = stove_outline(da, end, tiles);
    let pc = stove_outline(dc, end, tiles);
    for f in 5 {
        let on_side = side >= 0.0 && (f == 1 || f == 3);
        let fm = if f == STOVE_FRONT_FACE { front } else if on_side { side } else { mat };
        // u in repeats: the face's span (whole tiles, or a return's length here) over its whole count.
        var u0:  f32 = 0.0;
        var per: f32 = 1.0;
        if pitch > 0.0 {
            let span = if STOVE_ACROSS[f] > 0.0 { STOVE_ACROSS[f] * STOVE_TILE_W }
                       else { length(pa.pts[pa.starts[f + 1] - 1].at - pa.pts[pa.starts[f]].at) };
            let count = if on_side { 1.0 } else { max(1.0, floor(span / pitch + 0.5)) };
            u0 = STOVE_FACE_U * f;
            per = span / count;
        }
        for i in pa.starts[f]..pa.starts[f + 1] - 1 {
            let base = verts.len as u32;
            let ends: i64[2] = [i, i + 1];
            for e in ends {
                verts.push(mesh::Vertex { stove_world(s, pa.pts[e].at, ha), stove_normal(pa.pts[e].normal, na),
                                          float2 { (pa.pts[e].u - u0) / per, va }, ao_a, fm });
            }
            for k in 2 {
                let e = ends[1 - k];
                verts.push(mesh::Vertex { stove_world(s, pc.pts[e].at, hc), stove_normal(pc.pts[e].normal, nc),
                                          float2 { (pc.pts[e].u - u0) / per, vc }, ao_c, fm });
            }
            indices.append([base, base + 1, base + 2, base, base + 2, base + 3]);
        }
    }
}

// A tiled stage: the outline at d from h0 to h1 in `rows` whole rows, the front in running
// bond and the other faces stacked.
fn stove_tiles(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, d: f32, h0: f32, h1: f32, rows: i64) {
    let out = float2 { 1.0, 0.0 };
    stove_band(verts, indices, s, d, h0, out, 0.95, 0.0, d, h1, out, 0.95, rows * STOVE_TILE_H, glaze(GLAZE_STACK),
               glaze(GLAZE_BOND), STOVE_GAP, true);
    stove_backs(verts, indices, s, d, h0, h1);
}

// A profile's normal (out, up) on the segment from a to c.
fn profile_normal(a: float2, c: float2) -> float2 {
    let t = c - a;
    guard length(t) > 0.000001 else { return float2_0; }
    return normalize(float2 { t.y, -t.x });
}

// What a profile point's surface hides of the indirect light: under a soffit, near the floor.
fn stove_ao(n: float2, h: f32) -> f32 { (1.0 - 0.25 * max(-n.y, 0.0)) * (if h < 0.05 { 0.7 + 6.0 * h } else { 1.0 }) }

// A moulding: the profile (out, up, the glaze's part of the segment ending there) swept
// round the outline with sharp mitres, dying into the walls; a point's normal its two
// segments' mean where they turn less than surfaces::CREASE (a torus, an ovolo shade as
// curves).
// A band in relief (its segments' code past GLAZE_BARE) has v from 0 to 1 up its run of
// segments by their length, and its u in repeats (stove_band); the frieze's sides take the
// spray.
fn stove_moulding(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, prof: const float3[:]) {
    var flat: float2[..96] = [float2_0];
    for k in 1..prof.len { flat.push(profile_normal(float2 { prof[k - 1].x, prof[k - 1].y }, float2 { prof[k].x, prof[k].y })); }
    // Each point's way up its relief run, 0 to 1 (0 off one).
    var along: f32[..96] = [];
    for _ in prof.len { along.push(0.0); }
    var k = 1;
    while k < prof.len {
        let code = prof[k].z as i64;
        var j = k;
        var run: f32 = 0.0;
        while j < prof.len && (prof[j].z as i64) == code {
            run += length(float2 { prof[j].x - prof[j - 1].x, prof[j].y - prof[j - 1].y });
            j += 1;
        }
        if code > GLAZE_BARE {
            var at: f32 = 0.0;
            for i in k..j {
                at += length(float2 { prof[i].x - prof[i - 1].x, prof[i].y - prof[i - 1].y });
                along[i] = at / run;
            }
        }
        k = j;
    }
    for k in 1..prof.len {
        let n = flat[k];
        guard length_sq(n) > 0.0 else { continue; }
        let na = if k > 1 { smooth2(n, flat[k - 1]) } else { n };
        let nc = if k + 1 < prof.len { smooth2(n, flat[k + 1]) } else { n };
        let a = prof[k - 1];
        let c = prof[k];
        let code = c.z as i64;
        let mat = glaze(code);
        if code > GLAZE_BARE {
            let side = if code == GLAZE_FRIEZE { glaze(GLAZE_SPRAY) } else { -1.0 };
            stove_band(verts, indices, s, a.x, a.y, na, stove_ao(na, a.y), along[k - 1], c.x, c.y, nc, stove_ao(nc, c.y), along[k], mat,
                       mat, STOVE_END, false, glaze_pitch(code), side);
        } else {
            stove_band(verts, indices, s, a.x, a.y, na, stove_ao(na, a.y), a.y, c.x, c.y, nc, stove_ao(nc, c.y), c.y, mat, mat,
                       STOVE_END, false);
        }
    }
}
fn smooth2(a: float2, c: float2) -> float2 {
    guard length_sq(c) > 0.0 && dot(a, c) > surfaces::CREASE else { return a; }
    return normalize(a + c);
}

// A profile's point: metres out of the upper body's face, up from the floor, and the
// glaze's part of the segment ending at it.
type StoveProfile = float3[..96];
fn put(p: StoveProfile&, out: f32, up: f32, code: i64 = GLAZE_MOULDING) { p.push(float3 { out, up, code }); }

// A rounded member from (d0, h0), the profile's last point, up to (d1, h1): the line between
// them swelled out by half an ellipse `bulge` deep, in `steps`. Leaning out toward the top,
// its fullest is high, as an ovolo's; upright, it is a torus or a bead.
fn swell(p: StoveProfile&, d0: f32, h0: f32, d1: f32, h1: f32, bulge: f32, steps: i64, code: i64 = GLAZE_MOULDING) {
    for i in 1..steps + 1 {
        let a: f32 = PI * ((i as f32) / steps - 0.5);
        let f = 0.5 + 0.5 * sin(a);
        put(p, d0 + (d1 - d0) * f + bulge * cos(a), h0 + (h1 - h0) * f, code);
    }
}

// The base moulding on the plinth (library-stove-01's foot): a fillet, a full torus, a
// fillet and a bead, back to the lower body 4 cm out.
fn base_profile() -> StoveProfile {
    var p: StoveProfile = [float3 { 0.05, 0.2, 0.0 }];
    put(p, 0.058, 0.200);
    put(p, 0.058, 0.210);
    put(p, 0.060, 0.210);
    swell(p, 0.060, 0.210, 0.056, 0.262, 0.014, 8);
    put(p, 0.052, 0.262);
    put(p, 0.052, 0.272);
    put(p, 0.046, 0.272);
    swell(p, 0.046, 0.272, 0.042, 0.292, 0.006, 6);
    put(p, 0.042, 0.300);
    put(p, 0.040, 0.300);
    return p;
}

// The waist over the lower body (library-stove-01's): a torus, a fillet, the plain band the
// leaf band will take, a fillet, an ovolo to 7 cm, a fillet, and the wash back to the upper
// body.
fn waist_profile() -> StoveProfile {
    var p: StoveProfile = [float3 { 0.04, WAIST_LOW, 0.0 }];
    put(p, 0.050, WAIST_LOW);
    swell(p, 0.050, WAIST_LOW, 0.050, WAIST_LOW + 0.032, 0.016, 8);
    put(p, 0.054, WAIST_LOW + 0.032);
    put(p, 0.054, WAIST_LOW + 0.038);
    put(p, 0.050, WAIST_LOW + 0.038);
    put(p, 0.050, WAIST_LOW + 0.096, GLAZE_LEAF);
    put(p, 0.054, WAIST_LOW + 0.096);
    put(p, 0.054, WAIST_LOW + 0.102);
    put(p, 0.056, WAIST_LOW + 0.102);
    swell(p, 0.056, WAIST_LOW + 0.102, 0.062, WAIST_LOW + 0.148, 0.008, 8);
    put(p, 0.070, WAIST_LOW + 0.148);
    put(p, 0.070, WAIST_HIGH);
    put(p, 0.000, WAIST_HIGH);
    return p;
}

// The frieze and the cornice over the upper body, read from library-stove-03's corner: full
// members between fillets and no deep recess. A fillet; the small eggs' ovolo; a fillet; the
// frieze's face; an astragal and a fillet; the large egg-and-dart's ovolo, its fullest high,
// under a fillet; the corona, a flat fascia; a fillet; the small egg-and-dart's ovolo
// running out under the ledge's fillet; and the ledge, its arrises rounded, 13 cm out.
fn cornice_profile() -> StoveProfile {
    var p: StoveProfile = [float3 { 0.0, 3.01, 0.0 }];
    put(p, 0.010, 3.010);
    put(p, 0.010, 3.020);
    put(p, 0.014, 3.020);
    swell(p, 0.014, 3.020, 0.016, 3.050, 0.008, 8, GLAZE_EGGS);
    put(p, 0.020, 3.050);
    put(p, 0.020, 3.060);
    put(p, 0.015, 3.060);
    put(p, 0.015, 3.200, GLAZE_FRIEZE);
    put(p, 0.020, 3.200);
    swell(p, 0.020, 3.200, 0.020, 3.212, 0.010, 6);
    put(p, 0.034, 3.212);
    put(p, 0.034, 3.222);
    put(p, 0.042, 3.222);
    swell(p, 0.042, 3.222, 0.060, 3.272, 0.016, 10, GLAZE_EGG_LARGE);
    put(p, 0.072, 3.272);
    put(p, 0.072, 3.282);
    put(p, 0.082, 3.282);
    put(p, 0.084, 3.284);
    put(p, 0.084, 3.322);
    put(p, 0.094, 3.322);
    put(p, 0.094, 3.330);
    put(p, 0.096, 3.330);
    swell(p, 0.096, 3.330, 0.108, 3.362, 0.010, 10, GLAZE_EGG_SMALL);
    put(p, 0.116, 3.362);
    put(p, 0.116, 3.370);
    put(p, 0.127, 3.370);
    put(p, 0.130, 3.373);
    put(p, 0.130, 3.396);
    put(p, 0.126, 3.400);
    return p;
}

// A level cap over the outline at offset d at height h, to the walls' corner behind it.
fn stove_cap(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, d: f32, h: f32) {
    let o = stove_outline(d, STOVE_END, false);
    let base = verts.len as u32;
    let up = float3 { 0.0, 1.0, 0.0 };
    let mat = glaze(GLAZE_BARE);
    verts.push(mesh::Vertex { stove_world(s, float2 { STOVE_END, STOVE_END }, h), up, float2_0, 1.0, mat });
    for i in o.starts[5] { verts.push(mesh::Vertex { stove_world(s, o.pts[i].at, h), up, float2 { o.pts[i].u, 0.0 }, 1.0, mat }); }
    for i in o.starts[5] - 1 { indices.append([base, base + 1 + (i as u32), base + 2 + (i as u32)]); }
}

// A tiled stage's backs, where its returns end STOVE_GAP short of the walls: on each wall
// from the corner out to the return's face at d, h0 to h1, facing the wall, only seen down
// the gap. Matte plaster (unglazed back, no glaze reflections or crazing). Each stage's own,
// so no back stands out past a narrower stage or across a moulding's end; the mouldings run
// on to the walls.
fn stove_backs(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, d: f32, h0: f32, h1: f32) {
    let mat = surfaces::MAT_PLASTER;
    let far = STOVE_BACK + d;
    let ends:    float2[2] = [float2 { far, STOVE_GAP }, float2 { STOVE_GAP, far }];
    let normals: float2[2] = [float2 { 0.0, -1.0 }, float2 { -1.0, 0.0 }];
    let hs:      f32[2]    = [h0, h1];
    for k in 2 {
        let wn = stove_normal(normals[k], float2 { 1.0, 0.0 });
        let base = verts.len as u32;
        for h in hs {
            verts.push(mesh::Vertex { stove_world(s, float2 { STOVE_GAP, STOVE_GAP }, h), wn, float2_0, 0.5, mat });
            verts.push(mesh::Vertex { stove_world(s, ends[k], h), wn, float2_0, 0.5, mat });
        }
        if k == 0 {
            indices.append([base, base + 1, base + 3, base, base + 3, base + 2]);
        } else {
            indices.append([base, base + 3, base + 1, base, base + 2, base + 3]);
        }
    }
}

// A quad of plan points p at heights h (corners in order), its world normal and uv.
fn stove_quad(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2[4], h: f32[4], n: float3, uv: float2[4],
              mat: f32) {
    let base = verts.len as u32;
    for i in 4 { verts.push(mesh::Vertex { stove_world(s, p[i], h[i]), n, uv[i], 1.0, mat }); }
    indices.append([base, base + 1, base + 2, base, base + 2, base + 3]);
}

// A block standing on a face at p (the plan point on it), `along` it and `out` of it:
// across s0..s1, out z0..z1, up h0..h1, its front, ends, top and bottom in bare glaze.
fn stove_block(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2, s0: f32, s1: f32,
               z0: f32, z1: f32, h0: f32, h1: f32) {
    let mat = glaze(GLAZE_BARE);
    let a0 = p + along * s0;
    let a1 = p + along * s1;
    let f0 = a0 + out * z1;
    let f1 = a1 + out * z1;
    let b0 = a0 + out * z0;
    let b1 = a1 + out * z0;
    let uvs: float2[4] = [float2 { s0, h0 }, float2 { s1, h0 }, float2 { s1, h1 }, float2 { s0, h1 }];
    let flat = float2 { 1.0, 0.0 };
    stove_quad(verts, indices, s, [f0, f1, f1, f0], [h0, h0, h1, h1], stove_normal(out, flat), uvs, mat);
    stove_quad(verts, indices, s, [b0, f0, f0, b0], [h0, h0, h1, h1], stove_normal(along * -1.0, flat), uvs, mat);
    stove_quad(verts, indices, s, [f1, b1, b1, f1], [h0, h0, h1, h1], stove_normal(along, flat), uvs, mat);
    let lid:  f32[4] = [h1, h1, h1, h1];
    let foot: f32[4] = [h0, h0, h0, h0];
    stove_quad(verts, indices, s, [b0, b1, f1, f0], lid, float3 { 0.0, 1.0, 0.0 }, uvs, mat);
    stove_quad(verts, indices, s, [b0, b1, f1, f0], foot, float3 { 0.0, -1.0, 0.0 }, uvs, mat);
}

// A reeded pilaster on a side, its middle at p: a strip 16 cm wide and 12 mm proud, three
// half-round reeds sunk in it, from the base block on the waist to the capital under the
// cornice (library-stove-01's and style-01's).
fn stove_pilaster(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2) {
    var sec: float2[..40] = [float2 { -0.08, 0.0 }, float2 { -0.08, 0.012 }, float2 { -0.065, 0.012 }, float2 { -0.065, 0.005 }];
    let reeds: f32[3] = [-0.0433, 0.0, 0.0433];
    for c in reeds {
        for i in 1..9 {
            let a: f32 = PI * (1.0 - i / 8.0);
            sec.push(float2 { c + 0.0217 * cos(a), 0.005 + 0.008 * sin(a) });
        }
    }
    sec.append([float2 { 0.065, 0.012 }, float2 { 0.08, 0.012 }, float2 { 0.08, 0.0 }]);
    let h0 = WAIST_HIGH + 0.07;
    let h1: f32 = 2.95;
    let mat = glaze(GLAZE_BARE);
    var flat: float2[..40] = [float2_0];
    for k in 1..sec.len {
        let t = sec[k] - sec[k - 1];
        flat.push(normalize(float2 { -t.y, t.x }));
    }
    for k in 1..sec.len {
        let na = if k > 1 { smooth2(flat[k], flat[k - 1]) } else { flat[k] };
        let nc = if k + 1 < sec.len { smooth2(flat[k], flat[k + 1]) } else { flat[k] };
        let a = p + along * sec[k - 1].x + out * sec[k - 1].y;
        let c = p + along * sec[k].x + out * sec[k].y;
        let wa = stove_normal(along * na.x + out * na.y, float2 { 1.0, 0.0 });
        let wc = stove_normal(along * nc.x + out * nc.y, float2 { 1.0, 0.0 });
        let base = verts.len as u32;
        verts.push(mesh::Vertex { stove_world(s, a, h0), wa, float2 { sec[k - 1].x, h0 }, 1.0, mat });
        verts.push(mesh::Vertex { stove_world(s, c, h0), wc, float2 { sec[k].x, h0 }, 1.0, mat });
        verts.push(mesh::Vertex { stove_world(s, c, h1), wc, float2 { sec[k].x, h1 }, 1.0, mat });
        verts.push(mesh::Vertex { stove_world(s, a, h1), wa, float2 { sec[k - 1].x, h1 }, 1.0, mat });
        indices.append([base, base + 1, base + 2, base, base + 2, base + 3]);
    }
    // The capital under the cornice and the base on the waist, each stepped once.
    stove_block(verts, indices, s, p, along, out, -0.088, 0.088, 0.0, 0.018, 2.95, 2.96);
    stove_block(verts, indices, s, p, along, out, -0.095, 0.095, 0.0, 0.026, 2.96, 3.01);
    stove_block(verts, indices, s, p, along, out, -0.095, 0.095, 0.0, 0.026, WAIST_HIGH, h0 - 0.01);
    stove_block(verts, indices, s, p, along, out, -0.088, 0.088, 0.0, 0.018, h0 - 0.01, h0);
}

// The framed panel pilaster (task 156, --stove-pilaster new): a shaft 17 cm wide and 16 mm
// proud, its arrises rounded 6 mm, a frame 18 mm wide round a panel sunk 8 mm by an ovolo
// and a chamfer; on an attic base (a plinth, a torus, a fillet and a cavetto) standing on
// the waist, under a capital (a bead, an ovolo and an abacus) up to the cornice. Its few
// broad faces and rounded steps replace the reeds, whose turns under a pixel shimmered.
let PIL_HALF:  f32 = 0.085;  // the shaft's half width
let PIL_PROUD: f32 = 0.016;
let PIL_ROUND: f32 = 0.006;  // the arrises' radius
let PIL_FRAME: f32 = 0.061;  // the panel's edge from the middle, inside the frame
let PIL_RAIL:  f32 = 0.03;   // the frame's rails over and under the panel
let PIL_SUNK:  f32 = 0.008;  // the panel's face out of the side
let PIL_LOW:   f32 = 1.446;  // the shaft's foot, on the base
let PIL_HIGH:  f32 = 2.92;   // its head, under the capital

// A pilaster's point: s along the side from its middle, z out of it, h up (metres); and a
// normal in the same terms.
fn pil_at(s: Shell, p: float2, along: float2, out: float2, q: float3) -> float3 { stove_world(s, p + along * q.x + out * q.y, q.z) }
fn pil_normal(along: float2, out: float2, n: float3) -> float3 { stove_normal(along * n.x + out * n.y, float2 { 1.0, n.z }) }

// A quad of pilaster points q (s, z, h), each with its normal and occlusion, in bare glaze.
fn pil_quad(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2, q: float3[4],
            n: float3[4], ao: f32[4]) {
    let mat = glaze(GLAZE_BARE);
    let base = verts.len as u32;
    for i in 4 { verts.push(mesh::Vertex { pil_at(s, p, along, out, q[i]), pil_normal(along, out, n[i]), float2 { q[i].x + q[i].y, q[i].z }, ao[i], mat }); }
    if dot(cross(q[1] - q[0], q[2] - q[0]), n[0] + n[1] + n[2] + n[3]) < 0.0 { indices.append([base, base + 1, base + 2, base, base + 2, base + 3]); }
    else { indices.append([base, base + 3, base + 2, base, base + 2, base + 1]); }
}

// A profile's points (x, y, occlusion) and each segment's normals at its ends: its own,
// turned to its neighbour's mean where they meet at less than surfaces::CREASE.
type PilProfile = float3[..32];
fn pput(p: PilProfile&, x: f32, y: f32, ao: f32) { p.push(float3 { x, y, ao }); }
fn pswell(p: PilProfile&, x0: f32, y0: f32, x1: f32, y1: f32, bulge: f32, steps: i64, ao: f32) {
    for i in 1..steps + 1 {
        let a: f32 = PI * ((i as f32) / steps - 0.5);
        let f = 0.5 + 0.5 * sin(a);
        pput(p, x0 + (x1 - x0) * f + bulge * cos(a), y0 + (y1 - y0) * f, ao);
    }
}
fn seg_normal(prof: const float3[:], k: i64) -> float2 {
    guard k >= 1 && k < prof.len else { return float2_0; }
    return profile_normal(float2 { prof[k - 1].x, prof[k - 1].y }, float2 { prof[k].x, prof[k].y });
}
fn seg_ends(prof: const float3[:], k: i64) -> float2, float2 {
    let n = seg_normal(prof, k);
    return smooth2(n, seg_normal(prof, k - 1)), smooth2(n, seg_normal(prof, k + 1));
}

// A profile (s, z) across the shaft swept up from h0 to h1.
fn pil_extrude(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2, prof: const float3[:],
               h0: f32, h1: f32) {
    for k in 1..prof.len {
        let na, nc = seg_ends(prof, k);
        let a = prof[k - 1];
        let c = prof[k];
        pil_quad(verts, indices, s, p, along, out, [float3 { a.x, a.y, h0 }, float3 { c.x, c.y, h0 }, float3 { c.x, c.y, h1 }, float3 { a.x, a.y, h1 }],
                 [float3 { na.x, na.y, 0.0 }, float3 { nc.x, nc.y, 0.0 }, float3 { nc.x, nc.y, 0.0 }, float3 { na.x, na.y, 0.0 }],
                 [a.z, c.z, c.z, a.z]);
    }
}

// A profile (inset, z) swept round the panel's edge, the rectangle s within ±half, h within
// mid ± high, inward from it, the corners mitred.
fn pil_frame(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2, prof: const float3[:],
             half: f32, mid: f32, high: f32) {
    // Each side: where its run starts and ends at inset 0, the way in, and along it.
    let starts: float2[4] = [float2 { -half, mid - high }, float2 { half, mid + high }, float2 { half, mid - high }, float2 { -half, mid + high }];
    let ins:    float2[4] = [float2 { 1.0, 0.0 }, float2 { -1.0, 0.0 }, float2 { 0.0, 1.0 }, float2 { 0.0, -1.0 }];
    let runs:   float2[4] = [float2 { 0.0, 1.0 }, float2 { 0.0, -1.0 }, float2 { -1.0, 0.0 }, float2 { 1.0, 0.0 }];
    let lens:   f32[4]    = [2.0 * high, 2.0 * high, 2.0 * half, 2.0 * half];
    for side in 4 {
        let w = ins[side];
        for k in 1..prof.len {
            let na, nc = seg_ends(prof, k);
            let a = prof[k - 1];
            let c = prof[k];
            let a0 = starts[side] + w * a.x + runs[side] * a.x;
            let a1 = starts[side] + w * a.x + runs[side] * (lens[side] - a.x);
            let c0 = starts[side] + w * c.x + runs[side] * c.x;
            let c1 = starts[side] + w * c.x + runs[side] * (lens[side] - c.x);
            let wa = float3 { w.x * na.x, na.y, w.y * na.x };
            let wc = float3 { w.x * nc.x, nc.y, w.y * nc.x };
            pil_quad(verts, indices, s, p, along, out, [float3 { a0.x, a.y, a0.y }, float3 { a1.x, a.y, a1.y }, float3 { c1.x, c.y, c1.y }, float3 { c0.x, c.y, c0.y }],
                     [wa, wa, wc, wc], [a.z, a.z, c.z, c.z]);
        }
    }
}

// A profile (offset, h) swept round the shaft's foot or head: its two ends and its front,
// the front's corners mitred, each end dying into the side.
fn pil_ring(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2, prof: const float3[:]) {
    for k in 1..prof.len {
        let na, nc = seg_ends(prof, k);
        let a = prof[k - 1];
        let c = prof[k];
        let wa = PIL_HALF + a.x;
        let wc = PIL_HALF + c.x;
        let za = PIL_PROUD + a.x;
        let zc = PIL_PROUD + c.x;
        // The left end, the front and the right end, each from its start to its end at both rows.
        let faces: float3[3] = [float3 { -1.0, 0.0, 0.0 }, float3 { 0.0, 1.0, 0.0 }, float3 { 1.0, 0.0, 0.0 }];
        let qa: float2[4] = [float2 { -wa, 0.0 }, float2 { -wa, za }, float2 { wa, za }, float2 { wa, 0.0 }];
        let qc: float2[4] = [float2 { -wc, 0.0 }, float2 { -wc, zc }, float2 { wc, zc }, float2 { wc, 0.0 }];
        for f in 3 {
            let o = faces[f];
            let ma = float3 { o.x * na.x, o.y * na.x, na.y };
            let mc = float3 { o.x * nc.x, o.y * nc.x, nc.y };
            pil_quad(verts, indices, s, p, along, out,
                     [float3 { qa[f].x, qa[f].y, a.y }, float3 { qa[f + 1].x, qa[f + 1].y, a.y }, float3 { qc[f + 1].x, qc[f + 1].y, c.y }, float3 { qc[f].x, qc[f].y, c.y }],
                     [ma, ma, mc, mc], [a.z, a.z, c.z, c.z]);
        }
    }
}

fn stove_panel_pilaster(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, p: float2, along: float2, out: float2) {
    let w = PIL_HALF;
    let r = PIL_ROUND;
    let top = PIL_PROUD;
    let h0 = PIL_LOW - 0.004;
    let h1 = PIL_HIGH + 0.004;
    // The shaft's sides and rounded arrises, the left one from the frame down to the side.
    var left: PilProfile = [float3 { -w + r, top, 1.0 }];
    for i in 1..5 {
        let a: f32 = 0.5 * PI * (1.0 + i / 4.0);
        pput(left, -w + r + r * cos(a), top - r + r * sin(a), 1.0);
    }
    pput(left, -w, 0.0, 0.7);
    pil_extrude(verts, indices, s, p, along, out, left[..], h0, h1);
    var right: PilProfile = [];
    for i in left.len { let q = left[left.len - 1 - i]; pput(right, -q.x, q.y, q.z); }
    pil_extrude(verts, indices, s, p, along, out, right[..], h0, h1);
    // The frame's flat: its stiles full height, its rails over and under the panel.
    let f = PIL_FRAME;
    let flat = float3 { 0.0, 1.0, 0.0 };
    let ups: float3[4] = [flat, flat, flat, flat];
    let lit: f32[4] = [1.0, 1.0, 1.0, 1.0];
    let lo = PIL_LOW + PIL_RAIL;
    let hi = PIL_HIGH - PIL_RAIL;
    pil_quad(verts, indices, s, p, along, out, [float3 { -w + r, top, h0 }, float3 { -f, top, h0 }, float3 { -f, top, h1 }, float3 { -w + r, top, h1 }], ups, lit);
    pil_quad(verts, indices, s, p, along, out, [float3 { f, top, h0 }, float3 { w - r, top, h0 }, float3 { w - r, top, h1 }, float3 { f, top, h1 }], ups, lit);
    pil_quad(verts, indices, s, p, along, out, [float3 { -f, top, h0 }, float3 { f, top, h0 }, float3 { f, top, lo }, float3 { -f, top, lo }], ups, lit);
    pil_quad(verts, indices, s, p, along, out, [float3 { -f, top, hi }, float3 { f, top, hi }, float3 { f, top, h1 }, float3 { -f, top, h1 }], ups, lit);
    // The panel sunk: from its flat band (its occlusion rising out of the step) up a
    // chamfer and the ovolo to the frame, swept round it; and the panel's middle.
    let band: f32 = 0.02;
    var step: PilProfile = [float3 { band, PIL_SUNK, 1.0 }];
    pput(step, 0.0075, PIL_SUNK, 0.8);
    pput(step, 0.006, top - 0.006, 0.88);
    for i in 1..7 {
        let a: f32 = 0.5 * PI * (i / 6.0);
        pput(step, 0.006 * cos(a), top - 0.006 + 0.006 * sin(a), 1.0);
    }
    let mid = 0.5 * (lo + hi);
    let high = 0.5 * (hi - lo);
    pil_frame(verts, indices, s, p, along, out, step[..], f, mid, high);
    pil_quad(verts, indices, s, p, along, out, [float3 { -f + band, PIL_SUNK, lo + band }, float3 { f - band, PIL_SUNK, lo + band },
             float3 { f - band, PIL_SUNK, hi - band }, float3 { -f + band, PIL_SUNK, hi - band }], ups, lit);
    // The base on the waist: a plinth, a torus, a fillet and a cavetto into the shaft.
    var foot: PilProfile = [float3 { 0.018, WAIST_HIGH, 0.72 }];
    pput(foot, 0.018, WAIST_HIGH + 0.026, 0.95);
    pput(foot, 0.0165, WAIST_HIGH + 0.028, 1.0);
    pput(foot, 0.014, WAIST_HIGH + 0.028, 0.85);
    pswell(foot, 0.014, WAIST_HIGH + 0.028, 0.010, WAIST_HIGH + 0.054, 0.004, 8, 1.0);
    pput(foot, 0.006, WAIST_HIGH + 0.054, 0.8);
    pput(foot, 0.006, WAIST_HIGH + 0.058, 0.85);
    pswell(foot, 0.006, WAIST_HIGH + 0.058, -0.0025, PIL_LOW, -0.004, 6, 0.9);
    pil_ring(verts, indices, s, p, along, out, foot[..]);
    // The capital up to the cornice: a fillet, a bead, a neck, an ovolo and the abacus, its
    // arris rounded, its top back to the side.
    // Both start 2.5 mm inside the shaft's outline, so its rounded arrises leave no gap.
    var head: PilProfile = [float3 { -0.0025, PIL_HIGH, 0.9 }];
    pput(head, 0.003, PIL_HIGH, 0.85);
    pswell(head, 0.003, PIL_HIGH, 0.003, PIL_HIGH + 0.012, 0.004, 6, 1.0);
    pput(head, 0.004, PIL_HIGH + 0.012, 0.85);
    pput(head, 0.004, PIL_HIGH + 0.016, 0.85);
    pswell(head, 0.004, PIL_HIGH + 0.016, 0.016, PIL_HIGH + 0.046, 0.004, 8, 1.0);
    pput(head, 0.018, PIL_HIGH + 0.046, 0.9);
    pput(head, 0.018, 3.002, 0.95);
    pput(head, 0.016, 3.006, 0.95);
    pput(head, 0.012, 3.01, 0.8);
    pput(head, -PIL_PROUD, 3.01, 0.8);
    pil_ring(verts, indices, s, p, along, out, head[..]);
}

// A builder on the plan's point p, s along `along` and z out along `out` (plan directions).
fn plan_builder(s: Shell, p: float2, along: float2, out: float2) -> surfaces::Builder {
    return surfaces::Builder { room_of(s, p), float2 { -along.x, -along.y }, float2 { -out.x, -out.y } };
}

// The warming niche's door in the middle of the lower body's front, 0.44 × 0.48 m from
// 0.36 m (library-stove-01 draws 0.50 × 0.52, style-01 0.40 × 0.48 from 0.33): a brass frame
// 1 cm proud round a plate, two hinge knuckles on its left seen from the room, a knob on its
// right.
fn stove_door(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell) {
    let d: f32 = 0.04;
    let start = lines_meet(STOVE_LINES[1], STOVE_LINES[2], d);
    let b = plan_builder(s, start, float2 { -0.707107, 0.707107 }, float2 { 0.707107, 0.707107 });
    let mid = STOVE_HALF + d;
    let x0 = mid - 0.22;
    let x1 = mid + 0.22;
    let y0:  f32 = 0.36;
    let y1:  f32 = 0.84;
    let rim: f32 = 0.028;
    let brass = surfaces::MAT_BRASS;
    box_m(verts, indices, b, x0, x1, y0, y0 + rim, 0.0, 0.01, brass);
    box_m(verts, indices, b, x0, x1, y1 - rim, y1, 0.0, 0.01, brass);
    box_m(verts, indices, b, x0, x0 + rim, y0 + rim, y1 - rim, 0.0, 0.01, brass);
    box_m(verts, indices, b, x1 - rim, x1, y0 + rim, y1 - rim, 0.0, 0.01, brass);
    box_m(verts, indices, b, x0 + rim, x1 - rim, y0 + rim, y1 - rim, 0.0, 0.006, brass);
    knuckle(verts, indices, b, float3 { x1 + 0.005, y0 + 0.08, 0.008 }, 0.0065, 0.03, 8, true);
    knuckle(verts, indices, b, float3 { x1 + 0.005, y1 - 0.08, 0.008 }, 0.0065, 0.03, 8, true);
    let ky = 0.5 * (y0 + y1);
    box_m(verts, indices, b, x0 + 0.052, x0 + 0.06, ky - 0.004, ky + 0.004, 0.006, 0.02, brass);
    let knob: float2[5] = [float2 { 0.0, -0.013 }, float2 { 0.009, -0.009 }, float2 { 0.013, 0.0 }, float2 { 0.009, 0.009 },
                           float2 { 0.0, 0.013 }];
    lathe(verts, indices, b, float3 { x0 + 0.056, ky, 0.028 }, knob[..], 10, brass);
}

// The whole stove into the shell's mesh.
fn stove(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell) {
    guard stove_on else { return; }
    stove_tiles(verts, indices, s, 0.05, 0.0, 0.2, 1);
    let base = base_profile();
    stove_moulding(verts, indices, s, base[..]);
    stove_tiles(verts, indices, s, 0.04, 0.3, WAIST_LOW, 3);
    let waist = waist_profile();
    stove_moulding(verts, indices, s, waist[..]);
    stove_tiles(verts, indices, s, 0.0, WAIST_HIGH, 3.01, 6);
    let cornice = cornice_profile();
    stove_moulding(verts, indices, s, cornice[..]);
    stove_cap(verts, indices, s, 0.126, STOVE_TOP);
    // The pilasters on the sides' middles.
    let sides: i64[2] = [1, 3];
    for f in sides {
        let a = lines_meet(STOVE_LINES[f - 1], STOVE_LINES[f], 0.0);
        let c = lines_meet(STOVE_LINES[f], STOVE_LINES[f + 1], 0.0);
        let out = float2 { STOVE_LINES[f].x, STOVE_LINES[f].y };
        if stove_pilaster_new { stove_panel_pilaster(verts, indices, s, 0.5 * (a + c), normalize(c - a), out); }
        else { stove_pilaster(verts, indices, s, 0.5 * (a + c), normalize(c - a), out); }
    }
    // The crest's bar, two pieces set back 4 cm on the ledge, 0.86 m over the front, and the
    // crest on it.
    let mid = float2 { STOVE_FRONT_AT * 0.707107, STOVE_FRONT_AT * 0.707107 };
    let along = float2 { -0.707107, 0.707107 };
    let out = float2 { 0.707107, 0.707107 };
    stove_block(verts, indices, s, mid, along, out, -0.43, 0.43, 0.02, 0.09, STOVE_TOP, STOVE_TOP + 0.014);
    stove_block(verts, indices, s, mid, along, out, -0.42, 0.42, 0.025, 0.084, STOVE_TOP + 0.014, STOVE_TOP + 0.025);
    stove_crest(verts, indices, s, mid, along, out);
    if stove_door_on { stove_door(verts, indices, s); }
}

// The stove's reach along wall `wall` from its corner (metres): STOVE_STOP on the hall wall
// and the end wall, 0 on the others.
fn stove_reach(wall: i64) -> f32 { if wall == HALL_WALL || wall == STOVE_WALL { STOVE_STOP } else { 0.0 } }
