// The stove's crest over the ledge (task 107, stage 3): library-stove-03's, measured and
// redrawn by tools/materials/stove_ornament.py as a half from the middle out, in two layers
// put on a CREST_STEP grid (design/materials/stove_crest.bin). Each layer is a mesh here,
// mirrored for the other half: its front displaced by the grid's heights, cut on its
// outline between the grid's points, and walls down the outline to its back. The base's
// back is the crest's, flat on the bar; the lip, the big scroll's edge rolled back over its
// crest, stands CREST_LIP_T thick off the base with a gap behind. Neither back is drawn:
// they face the corner. The fronts' normals are the crest's plane: ROOM_FRAG shades them by
// the drawing's whole normal from the atlas's crest cells (GLAZE_CREST, GLAZE_LIP), as
// normals from the grid, with the atlas's finer relief added, showed its cells.
namespace room_shell;
import std;
import vec;
import math;

// The grid: points from the middle out and up from the bar, CREST_STEP apart; each four
// bytes, the base's front (CREST_DEPTH at 255) and its outline's signed distance (128 on
// it, inside up, CREST_SDF at 255), then the lip's two.
let CREST_COLS = 89;
let CREST_ROWS = 35;
let CREST_STEP:  f32 = 0.005;
let CREST_DEPTH: f32 = 0.05;
let CREST_SDF:   f32 = 0.0127;
let CREST_LIP_T: f32 = 0.005;
// The atlas's crest cells span CREST_U out from the middle and CREST_V up (the uv's 1).
let CREST_U: f32 = 0.44;
let CREST_V: f32 = 0.17;
// The crest's back out from the front's face, and its foot, the bar's top.
let CREST_BACK: f32 = 0.034;
let CREST_FOOT: f32 = STOVE_TOP + 0.025;
let CREST_DATA = embed_file("../../design/materials/stove_crest.bin");

// stove_crest_on false leaves the crest off its bar (the tuner's --stove-crest off).
var stove_crest_on = true;

// A point of a layer: where it is (x out from the middle, y up from the bar, z out from the
// crest's back) and its outline's outward direction.
struct CrestPoint { at: float3, out: float2 }

fn crest_byte(i: i64, j: i64, k: i64) -> f32 {
    let ic = clamp(abs(i), 0, CREST_COLS - 1);
    let jc = clamp(j, 0, CREST_ROWS - 1);
    return CREST_DATA[(jc * CREST_COLS + ic) * 4 + k];
}
fn crest_front(layer: i64, i: i64, j: i64) -> f32 { crest_byte(i, j, 2 * layer) / 255.0 * CREST_DEPTH }
fn crest_inside(layer: i64, i: i64, j: i64) -> f32 { (crest_byte(i, j, 2 * layer + 1) - 128.0) / 127.0 * CREST_SDF }

// The crest's top over its bar at x out from its middle (metres): the highest grid row
// inside the base's outline there (the light's bake, room_light::wall_albedo).
fn crest_top(x: f32) -> f32 {
    let i = clamp((abs(x) / CREST_STEP + 0.5) as i64, 0, CREST_COLS - 1);
    var top: f32 = 0.0;
    for j in CREST_ROWS {
        if crest_inside(0, i, j) > 0.0 { top = j * CREST_STEP; }
    }
    return top;
}

// A grid point of a layer as a CrestPoint, the outline's direction from its neighbours'
// distances.
fn crest_point(layer: i64, i: i64, j: i64) -> CrestPoint {
    let gx = crest_inside(layer, i + 1, j) - crest_inside(layer, i - 1, j);
    let gy = crest_inside(layer, i, j + 1) - crest_inside(layer, i, j - 1);
    let gl = max(sqrt(gx * gx + gy * gy), 1e-6);
    return CrestPoint { float3 { i * CREST_STEP, j * CREST_STEP, crest_front(layer, i, j) }, float2 { -gx / gl, -gy / gl } };
}

fn crest_between(a: CrestPoint, c: CrestPoint, t: f32) -> CrestPoint {
    return CrestPoint { a.at + (c.at - a.at) * t, normalize(a.out + (c.out - a.out) * t + float2 { 1e-6, 0.0 }) };
}

// The crest's two layers into the shell's mesh, both halves, on the front's face: its
// middle at `mid` (plan), `along` the face and `out` of it.
fn stove_crest(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, mid: float2, along: float2, out: float2) {
    guard stove_crest_on && CREST_DATA.len == CREST_COLS * CREST_ROWS * 4 else { return; }
    let layers: i64[2] = [0, 1];
    let sides:  f32[2] = [1.0, -1.0];
    for layer in layers {
        let front = if layer == 0 { glaze(GLAZE_CREST) } else { glaze(GLAZE_LIP) };
        for sgn in sides {
            for j in CREST_ROWS - 1 {
                for i in CREST_COLS - 1 {
                    crest_cell(verts, indices, s, mid, along * sgn, out, layer, i, j, front, sgn < 0.0);
                }
            }
        }
    }
}

// One grid cell of a layer: its square clipped to the layer's outline (inside where the
// distance is positive), fanned into triangles, and a wall down each piece of outline that
// crosses it, to the crest's back (the base) or CREST_LIP_T behind the front (the lip).
fn crest_cell(verts: mesh::Vertex[>..]&, indices: u32[>..]&, s: Shell, mid: float2, along: float2, out: float2,
              layer: i64, i: i64, j: i64, front: f32, flip: bool) {
    let ci: i64[4] = [i, i + 1, i + 1, i];
    let cj: i64[4] = [j, j, j + 1, j + 1];
    var f: f32[4] = [0.0; 4];
    var any = false;
    for k in 4 {
        f[k] = crest_inside(layer, ci[k], cj[k]);
        if f[k] > 0.0 { any = true; }
    }
    guard any else { return; }
    var poly: CrestPoint[..8] = [];
    var cut:  bool[..8]       = [];
    for k in 4 {
        let k1 = (k + 1) % 4;
        let a = crest_point(layer, ci[k], cj[k]);
        if f[k] > 0.0 { poly.push(a); cut.push(false); }
        if (f[k] > 0.0) != (f[k1] > 0.0) {
            poly.push(crest_between(a, crest_point(layer, ci[k1], cj[k1]), f[k] / (f[k] - f[k1])));
            cut.push(true);
        }
    }
    let base = verts.len as u32;
    let plane = float3 { 0.0, 0.0, 1.0 };
    for p in poly { verts.push(crest_vertex(s, mid, along, out, p, p.at.z, plane, front, 1.0)); }
    for k in 1..poly.len - 1 {
        let b = base + (k as u32);
        if flip { indices.append([base, b + 1, b]); } else { indices.append([base, b, b + 1]); }
    }
    // The walls: from each cut point to the next, where the outline crosses the cell.
    let wall = glaze(GLAZE_BARE);
    for k in poly.len {
        let k1 = (k + 1) % poly.len;
        guard cut[k] && cut[k1] else { continue; }
        let a = poly[k];
        let c = poly[k1];
        let a_back = if layer == 0 { 0.0 } else { a.at.z - CREST_LIP_T };
        let c_back = if layer == 0 { 0.0 } else { c.at.z - CREST_LIP_T };
        let na = float3 { a.out.x, a.out.y, 0.0 };
        let nc = float3 { c.out.x, c.out.y, 0.0 };
        let w = verts.len as u32;
        verts.push(crest_vertex(s, mid, along, out, a, a.at.z, na, wall, 0.85));
        verts.push(crest_vertex(s, mid, along, out, a, a_back, na, wall, 0.55));
        verts.push(crest_vertex(s, mid, along, out, c, c_back, nc, wall, 0.55));
        verts.push(crest_vertex(s, mid, along, out, c, c.at.z, nc, wall, 0.85));
        if flip { indices.append([w, w + 2, w + 1, w, w + 3, w + 2]); } else { indices.append([w, w + 1, w + 2, w, w + 2, w + 3]); }
    }
}

// A crest point at depth z (out from the crest's back) with normal n (the crest's frame) as
// a vertex of the shell's mesh; its uv the atlas's crest cell, from the middle out and up.
fn crest_vertex(s: Shell, mid: float2, along: float2, out: float2, p: CrestPoint, z: f32, n: float3, mat: f32,
                ao: f32) -> mesh::Vertex {
    let plan = mid + along * p.at.x + out * (CREST_BACK + z);
    let pn = along * n.x + out * n.z;
    return mesh::Vertex { stove_world(s, plan, CREST_FOOT + p.at.y), stove_normal(pn, float2 { 1.0, n.y }),
                          float2 { p.at.x / CREST_U, p.at.y / CREST_V }, ao, mat };
}
