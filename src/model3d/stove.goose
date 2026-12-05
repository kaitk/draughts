// The library's tiled stove (task 107, round 2 of build/notes/stove-2/): a pale celadon stove
// across the corner of the hall wall and the stove's end wall, fired from the hall. In plan
// its front, four tiles wide, faces the room's middle at 45°; from each end of the front a
// side, one tile with a reeded pilaster, runs back square to it, then a return turns 45°
// and runs square into its wall, STOVE_GAP short of it. From the floor up: a tiled plinth
// and a base moulding; a lower body 4 cm proud, three rows, with the warming niche's brass
// door in the front's middle; the waist at 1.21 m as style-01 has it, a torus, a plain band
// and an ovolo; the upper body, six rows;
// the frieze and the cornice as library-stove-03's corner shows them, the ledge 13 cm out;
// and the crest's bar set back on the ledge. The tiles are not geometry: each face carries
// uv in metres along it and up, scaled to its whole tiles, and ROOM_FRAG's glaze (MAT_TILE)
// draws the joints, the front's running bond, and each tile's tilt and roll. Built once
// with the shell.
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
// plaster from the floor to the cornice's foot, not paper (shell_mesh::strip_paint).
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
// (the sides and returns), bare glaze.
let GLAZE_MOULDING = 0;
let GLAZE_BOND = 1;
let GLAZE_STACK = 2;
let GLAZE_BARE = 3;
fn glaze(code: i64) -> f32 { surfaces::MAT_TILE + (code + 0.5) / 16.0 }

// stove_on false leaves the stove out (the tuner's --stove off); the wainscot stops and the
// strips stay either way. stove_door_on false, the default, leaves the door out: the stove fired and
// its niche reached from the hall, the room's front all tiles.
var stove_on = true;
var stove_door_on = false;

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
fn stove_band(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, da: f32, ha: f32, na: float2, ao_a: f32, va: f32,
              dc: f32, hc: f32, nc: float2, ao_c: f32, vc: f32, mat: f32, front: f32, end: f32, tiles: bool) {
    let pa = stove_outline(da, end, tiles);
    let pc = stove_outline(dc, end, tiles);
    for f in 5 {
        let fm = if f == STOVE_FRONT_FACE { front } else { mat };
        for i in pa.starts[f]..pa.starts[f + 1] - 1 {
            let base = verts.len as u32;
            let ends: i64[2] = [i, i + 1];
            for e in ends {
                verts.push(mesh::Vertex { stove_world(s, pa.pts[e].at, ha), stove_normal(pa.pts[e].normal, na), float2 { pa.pts[e].u, va },
                                          ao_a, fm });
            }
            for k in 2 {
                let e = ends[1 - k];
                verts.push(mesh::Vertex { stove_world(s, pc.pts[e].at, hc), stove_normal(pc.pts[e].normal, nc), float2 { pc.pts[e].u, vc },
                                          ao_c, fm });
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
fn stove_moulding(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, prof: const float3[:]) {
    var flat: float2[..96] = [float2_0];
    for k in 1..prof.len { flat.push(profile_normal(float2 { prof[k - 1].x, prof[k - 1].y }, float2 { prof[k].x, prof[k].y })); }
    for k in 1..prof.len {
        let n = flat[k];
        guard length_sq(n) > 0.0 else { continue; }
        let na = if k > 1 { smooth2(n, flat[k - 1]) } else { n };
        let nc = if k + 1 < prof.len { smooth2(n, flat[k + 1]) } else { n };
        let a = prof[k - 1];
        let c = prof[k];
        let mat = glaze(c.z as i64);
        stove_band(verts, indices, s, a.x, a.y, na, stove_ao(na, a.y), a.y, c.x, c.y, nc, stove_ao(nc, c.y), c.y, mat, mat,
                   STOVE_END, false);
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
fn swell(p: StoveProfile&, d0: f32, h0: f32, d1: f32, h1: f32, bulge: f32, steps: i64) {
    for i in 1..steps + 1 {
        let a: f32 = PI * ((i as f32) / steps - 0.5);
        let f = 0.5 + 0.5 * sin(a);
        put(p, d0 + (d1 - d0) * f + bulge * cos(a), h0 + (h1 - h0) * f);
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
    put(p, 0.050, WAIST_LOW + 0.096);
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
    swell(p, 0.014, 3.020, 0.016, 3.050, 0.008, 8);
    put(p, 0.020, 3.050);
    put(p, 0.020, 3.060);
    put(p, 0.015, 3.060);
    put(p, 0.015, 3.200);
    put(p, 0.020, 3.200);
    swell(p, 0.020, 3.200, 0.020, 3.212, 0.010, 6);
    put(p, 0.034, 3.212);
    put(p, 0.034, 3.222);
    put(p, 0.042, 3.222);
    swell(p, 0.042, 3.222, 0.060, 3.272, 0.016, 10);
    put(p, 0.072, 3.272);
    put(p, 0.072, 3.282);
    put(p, 0.082, 3.282);
    put(p, 0.084, 3.284);
    put(p, 0.084, 3.322);
    put(p, 0.094, 3.322);
    put(p, 0.094, 3.330);
    put(p, 0.096, 3.330);
    swell(p, 0.096, 3.330, 0.108, 3.362, 0.010, 10);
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
// the gap. Each stage's own, so no back stands out past a narrower stage or across a
// moulding's end; the mouldings run on to the walls.
fn stove_backs(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, d: f32, h0: f32, h1: f32) {
    let mat = glaze(GLAZE_BARE);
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
        indices.append([base, base + 1, base + 3, base, base + 3, base + 2]);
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
        stove_pilaster(verts, indices, s, 0.5 * (a + c), normalize(c - a), out);
    }
    // The crest's bar, two pieces set back 4 cm on the ledge, 0.86 m over the front; the
    // crest itself is still to come.
    let mid = float2 { STOVE_FRONT_AT * 0.707107, STOVE_FRONT_AT * 0.707107 };
    let along = float2 { -0.707107, 0.707107 };
    let out = float2 { 0.707107, 0.707107 };
    stove_block(verts, indices, s, mid, along, out, -0.43, 0.43, 0.02, 0.09, STOVE_TOP, STOVE_TOP + 0.014);
    stove_block(verts, indices, s, mid, along, out, -0.42, 0.42, 0.025, 0.084, STOVE_TOP + 0.014, STOVE_TOP + 0.025);
    if stove_door_on { stove_door(verts, indices, s); }
}

// The stove's reach along wall `wall` from its corner (metres): STOVE_STOP on the hall wall
// and the end wall, 0 on the others.
fn stove_reach(wall: i64) -> f32 { if wall == HALL_WALL || wall == STOVE_WALL { STOVE_STOP } else { 0.0 } }
