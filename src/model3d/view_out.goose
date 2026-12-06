// The view out of the library's windows (task 109's layers, tools/materials/outside.py),
// built once in the room's frame (u along the window wall, right looking out; v into the
// room; surfaces.goose's): the sky, a sphere of directions round the eye, its colour
// worked out in the shader; the far tree line on a cylinder round the middle window; the
// oak, one quad facing it. One mesh in that order, as blending follows it
// (shaders::OUTSIDE_VERT and OUTSIDE_FRAG).
namespace view_out;
import std;
import vec;
import math;

let MAT_SKY:  f32 = 12.0;
let MAT_BAND: f32 = 13.0;
let MAT_OAK:  f32 = 14.0;
// The light tuner's park on the ground (--park): the lawn, and the trees' cards from
// MAT_CARD up, one material each so the shader finds its tint and place.
let MAT_LAWN: f32 = 15.0;
let MAT_CARD: f32 = 16.0;
// The forest behind the lake, the fields' copses and the horizon's strip (task 134 step 4),
// cards cut from the grove's atlas (PARK_FN's park_forest), past the cards' materials.
let MAT_FOREST: f32 = 40.0;
// The bushes at the woods' edges (bushes), cut from the same atlas, shaded as in the woods.
let MAT_BUSH: f32 = 41.0;

// The lawn a metre under the floor (task 109).
let LAWN_Y: f32 = surfaces::FLOOR_Y - surfaces::METRE;

// The sky's sphere: columns of 11.25° all round, rows of 15° from the nadir to the zenith.
let SKY_COLUMNS = 32;
let SKY_ROWS = 12;

// The tree line: a cylinder BAND_M round the middle window over ±BAND_AZ degrees (with the
// park, the far shore's forest, band_reach), its picture's rows linear in height from
// BAND_LOW to BAND_TOP metres over the lawn (the baker's outside.txt).
let BAND_M:  f32 = 110.0;
let BAND_AZ: f32 = 64.0;
let BAND_SEGMENTS = 64;
let BAND_LOW: f32 = -14.05;
let BAND_TOP: f32 = 26.26;
// With the park on the ground the tree line is the far shore's forest (task 134's layout,
// pushed back by PARK_DEPTH while keeping SOLITARY_OAK at 58 m): PARK_BAND_M + BAND_DEEP
// metres out straight behind the lake, scaled radially by PARK_DEPTH so azimuths stay fixed.
// PARK_FN (park_band_u) lays the picture along the curve's length, so its trees keep their
// shape (park_band_r, kept equal).
let PARK_DEPTH:  f32 = 1.32;
let PARK_BAND_M: f32 = 122.0;
let BAND_DEEP:   f32 = 170.0;

// How far the tree line stands at `az` degrees, metres.
fn band_reach(az: f32, park: bool) -> f32 {
    guard park else { return BAND_M; }
    let c = cos(radians(az));
    let c2 = c * c;
    return (PARK_BAND_M + BAND_DEEP * c2 * c2 * c2 * c2) * PARK_DEPTH;
}

// The oak: OAK_M out at OAK_AZ degrees right of straight out, OAK_W wide and OAK_H tall.
let OAK_M:  f32 = 70.0;
let OAK_AZ: f32 = 22.0;
let OAK_W:  f32 = 29.80;
let OAK_H:  f32 = 20.0;

// The pictures' sizes in texels (design/materials/outside_band.png, outside_oak.png).
let BAND_TEXELS = int2 { 2048, 336 };
let OAK_TEXELS = int2 { 584, 392 };
// How soft the oak is put on the GPU (render3d::soften): a Gaussian's sigma in its texels,
// as out of focus as the band's trees look from the room (task 107's light round).
let OAK_SOFT: f32 = 3.5;

// The direction θ degrees right of straight out, in the room's u and v.
fn toward(theta: f32) -> float2 {
    let a = radians(theta);
    return float2 { sin(a), -cos(a) };
}

// The park's ground (task 134, step 2): how far over LAWN_Y it stands at `at` (the lawn's
// uv: metres right looking out, and into the room, so -at.y is metres out), metres. Level
// near the house and at the lake, between them a swell (SWELL_M either way over
// some 80 m), rising under the woods (WOODS_RISE: the right wood's, the left's) and not
// quite level there. PARK_FN's park_rise keeps the same, for the lawn's light and the sun
// map. The mesh's rows a few metres apart at the woods, so the trees' feet (grove_foot,
// forest_card) stand on what it draws.
// SWELL_M 0 for now (2026-12-01): 0.3 and 0.6 m went unseen under the soft light; to try
// again after step 3's low sun, under about 0.6 m, as the lawn is drawn in mesh order.
let SWELL_M: f32 = 0.0;
let WOODS_RISE = float2 { 0.8, 0.4 };
// The lake's near shore (PARK_FN's SHORE, kept equal): metres out every 5 m across from
// SHORE_X0.
let SHORE_X0: f32 = -100.0;
let SHORE: f32[40] = [112.9, 110.1, 108.3, 107.9, 108.4, 108.3, 108.8, 109.2, 108.9, 108.6, 106.5, 103.8, 99.3, 95.7, 92.2, 89.5, 87.9, 90.0,
                      91.7, 93.1, 94.1, 94.5, 94.3, 93.8, 93.1, 92.5, 92.6, 95.0, 99.4, 103.6, 106.9, 110.2, 111.7, 112.7, 113.1,
                      112.7, 112.1, 112.1, 113.1, 113.9];

fn shore_at(x: f32) -> f32 {
    let f = clamp((x / PARK_DEPTH - SHORE_X0) / 5.0, 0.0, 39.0);
    let i = min(f as i64, 38);
    return (SHORE[i] + (SHORE[i + 1] - SHORE[i]) * (f - i as f32)) * PARK_DEPTH;
}

// The woods' near edges (PARK_FN's EDGE_L and EDGE_R, kept equal): metres out every 5 m
// across from their X0.
let EDGE_L_X0: f32 = -115.0;
let EDGE_L: f32[20] = [80.4, 81.8, 81.2, 80.8, 80.8, 79.6, 78.6, 77.4, 75.8, 73.6, 71.6, 71.3, 72.4, 73.6, 75.3, 78.7, 83.0, 83.8,
                       83.8, 85.0];
let EDGE_R_X0: f32     = 30.0;
let EDGE_R:    f32[18] = [87.8, 88.3, 82.6, 76.3, 75.7, 74.9, 74.2, 74.1, 74.6, 74.6, 74.9, 73.7, 72.6, 71.4, 70.6, 69.6, 68.8, 68.8];

fn table_at(t: const f32[:], x0: f32, x: f32) -> f32 {
    let n = t.len;
    let f = clamp((x - x0) / 5.0, 0.0, (n - 1) as f32);
    let i = min(f as i64, n - 2);
    return t[i] + (t[i + 1] - t[i]) * (f - i as f32);
}

fn ground_m(at: float2) -> f32 {
    let x = at.x;
    let out = -at.y;
    let open = model3d::ease(14.0, 34.0, out);
    let shore = shore_at(x);
    let dry = 1.0 - model3d::ease(shore - 14.0 * PARK_DEPTH, shore - 3.0 * PARK_DEPTH, out);
    let swell = SWELL_M * (0.6 * sin(x * 0.071 + out * 0.043 + 1.3) + 0.4 * sin(-x * 0.038 + out * 0.083 + 4.1));
    let xs = x / PARK_DEPTH;
    let os = out / PARK_DEPTH;
    let right = model3d::ease(64.0, 82.0, os) * model3d::ease(26.0, 42.0, xs);
    let left = model3d::ease(67.0, 84.0, os) * (1.0 - model3d::ease(-26.0, -14.0, xs));
    let woods = right * WOODS_RISE.x * (0.75 + 0.25 * sin(x * 0.21 + out * 0.17))
              + left * WOODS_RISE.y * (0.7 + 0.3 * sin(x * 0.19 - out * 0.23));
    return (swell + woods) * open * dry;
}

// The lawn rising round the solitary oak's roots (task 134, step 2), as round the maple's: a
// mound MOUND_M high over the ground at its foot, MOUND_R metres to its 37%, swelling a
// little more along MOUND_ROOTS roots; PARK_FN's park_rise adds the same for its light. Its
// own fine patch (oak_mound) covers the lawn there, drawn again after the oak so its front
// hides the trunk's foot (render3d's draw_mound).
let MOUND_M:     f32 = 0.3;
let MOUND_R:     f32 = 2.6;
let MOUND_ROOTS: f32 = 5.0;
let MOUND_REACH: f32 = 7.5;
let MOUND_RINGS = 14;
let MOUND_SPOKES = 40;
// The patch's indices in build's mesh: the first and how many.
var mound_first: i64 = 0;
var mound_count: i64 = 0;
// Live tuner multiplier for background park/grove trees on top of PARK_DEPTH (SOLITARY_OAK stays at 58 m).
var park_dist_scale: f32 = 1.0;

fn mound_m(at: float2) -> f32 {
    let foot = toward(SOLITARY_OAK.az) * SOLITARY_OAK.dist;
    let q = at - foot;
    let d = length(q);
    let roots = 1.0 + 0.4 * cos(MOUND_ROOTS * atan2(q.y, q.x) + 0.7) * model3d::ease(0.5, 1.6, d);
    let k = d / (MOUND_R * roots);
    return MOUND_M * exp(-k * k);
}

fn put(verts: mesh::Vertex[>..]&, p: float3, uv: float2, mat: f32, extra: f32 = 1.0) {
    verts.push(mesh::Vertex { p, float3_0, uv, extra, mat });
}

// The grid of `across` by `up` vertices from `first` as triangles.
fn grid(indices: u32[>..]&, first: i64, across: i64, up: i64) {
    for j in up - 1 {
        for i in across - 1 {
            let a = (first + j * across + i) as u32;
            let b = a + 1;
            let c = a + across as u32;
            let d = c + 1;
            indices.push(a);
            indices.push(c);
            indices.push(b);
            indices.push(b);
            indices.push(c);
            indices.push(d);
        }
    }
}

// The park on the ground, a look test of the light tuner's (--park, task 109): a lawn
// that holds perspective, from LAWN_NEAR metres out of the middle window's inner face to
// LAWN_FAR, LAWN_AZ degrees either side of straight out; its uv the place in metres from
// the middle window (x to the right looking out, y into the room), which
// shaders::PARK_FN shades. It runs on under the band to near the horizon, for any gap
// between its trunks; the band's blurred foot is replaced by its trunks drawn on down.
let LAWN_NEAR: f32 = 1.5;
let LAWN_FAR:  f32 = 1200.0;
let LAWN_AZ:   f32 = 85.0;
let LAWN_COLUMNS = 96;
let LAWN_ROWS = 96;

// The trees on the lawn: the oak's picture as cards fixed in the world, each facing the
// middle window: x degrees right of straight out, y metres out, z tall in metres, w its
// tint (PARK_FN's CARD_TINT). Drawn farthest first. The same table is PARK_FN's CARDS:
// keep the two equal.
let PARK_CARDS = 7;
let PARK_TREES: float4[PARK_CARDS] = [
    float4 { 6.0, 100.0, 16.0, 2.0 },
    float4 { -18.0, 88.0, 18.0, 1.0 },
    float4 { 22.0, 70.0, 20.0, 0.0 },
    float4 { 40.0, 48.0, 16.0, 3.0 },
    float4 { -6.0, 50.0, 12.0, 4.0 },
    float4 { 30.0, 30.0, 10.0, 5.0 },
    float4 { -40.0, 18.0, 13.0, 6.0 },
];
// The oak's picture: its trunk's foot this share of its height over the picture's foot.
let CARD_SINK: f32 = 0.03;

// The grove's baked species as the forest's cards cut them (render3d::GroveGpu's, after its
// bake): each one's local centre & bounding sphere (xyz centre, w radius), its tight ortho
// tile half-extents (rect: x half_w, y half_h, z half_d), and its height, world units; `on`
// when baked. The atlas: GROVE_VIEWS views a species across, a species a row (render3d::GROVE_*).
struct Forest {
    on:      bool                        = false,
    bounds:  float4[trees::PARK_SPECIES] = [float4_0; trees::PARK_SPECIES],
    rect:    float4[trees::PARK_SPECIES] = [float4_0; trees::PARK_SPECIES],
    heights: f32[trees::PARK_SPECIES]    = [1.0; trees::PARK_SPECIES],
}
let FOREST_VIEWS: f32 = 4.0;
// The 4 park azimuth sectors baked into columns 0..3 of the pre-lit park card atlas:
// left woods (-42°), left-centre (-14°), right-centre (+14°), right woods (+42°).
let GROVE_SECTORS: f32[4] = [-42.0, -14.0, 14.0, 42.0];
fn sector_of(az: f32) -> i64 { clamp(floor((az + 56.0) / 28.0) as i64, 0, 3) }

// The pre-lit park cards' index range in build's mesh (drawn in one pass by draw_park_cards).
var cards_first: i64 = 0;
var cards_count: i64 = 0;

// The three layers round `centre`, the middle window's middle on the wall's inner face
// (u, v); with `park` the lawn between the sky and the band, and the cards in place of
// the oak; with `forest` baked, the pre-lit park cards follow `far` for draw_park_cards.
// Returns how many indices the far layers take (the sky, the lawn, and the band if any).
fn build(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2, park: bool = false, forest: Forest = Forest {}) -> i64 {
    let metre = surfaces::METRE;
    mound_count = 0;
    cards_first = 0;
    cards_count = 0;
    // The sky: each vertex its direction, which the vertex shader puts round the eye.
    var first = verts.len;
    for j in SKY_ROWS + 1 {
        let el = radians(-90.0 + 180.0 * (j as f32) / SKY_ROWS);
        for i in SKY_COLUMNS + 1 {
            let d = toward(-180.0 + 360.0 * i / SKY_COLUMNS);
            put(verts, float3 { d.x * cos(el), sin(el), d.y * cos(el) }, float2_0, MAT_SKY);
        }
    }
    grid(indices, first, SKY_COLUMNS + 1, SKY_ROWS + 1);
    if park {
        lawn(verts, indices, centre);
        oak_mound(verts, indices, centre);
    }
    if park && forest.on {
        let far = indices.len;
        cards_first = indices.len;
        forest_cards(verts, indices, centre, forest);
        bushes(verts, indices, centre, forest);
        cards_count = indices.len - cards_first;
        return far;
    }
    // The tree line, its picture's top row first.
    first = verts.len;
    for j in 2 {
        let h = if j == 0 { BAND_TOP } else { BAND_LOW };
        for i in BAND_SEGMENTS + 1 {
            let k = i as f32 / BAND_SEGMENTS;
            let az = -BAND_AZ + 2.0 * BAND_AZ * k;
            let reach = band_reach(az, park);
            let r = reach * metre;
            let y = LAWN_Y + h * metre;
            let d = toward(az);
            put(verts, float3 { centre.x + d.x * r, y, centre.y + d.y * r }, float2 { k, j }, MAT_BAND);
        }
    }
    grid(indices, first, BAND_SEGMENTS + 1, 2);
    let far = indices.len;
    if park {
        for t, k in PARK_TREES {
            card(verts, indices, centre, t.x, t.y, t.z, MAT_CARD + k);
        }
        return far;
    }
    // The oak, facing the window: its left as seen from the room at u 0.
    first = verts.len;
    let foot = centre + toward(OAK_AZ) * (OAK_M * metre);
    let side = toward(OAK_AZ + 90.0) * (0.5 * OAK_W * metre);
    for j in 2 {
        let y = LAWN_Y + (if j == 0 { OAK_H * metre } else { 0.0 });
        put(verts, float3 { foot.x - side.x, y, foot.y - side.y }, float2 { 0.0, j }, MAT_OAK);
        put(verts, float3 { foot.x + side.x, y, foot.y + side.y }, float2 { 1.0, j }, MAT_OAK);
    }
    grid(indices, first, 2, 2);
    return far;
}

// The middle window's middle on the window wall's inner face in the room's frame.
fn centre_of(s: room_shell::Shell) -> float2 {
    var n = 0;
    var mid: f32 = s.table.x;
    for k in s.count {
        guard s.openings[k].kind == room_shell::WINDOW else { continue; }
        n++;
        if n == 2 { mid = s.openings[k].mid; }
    }
    return room_shell::room_of(s, float2 { mid, s.walls[room_shell::WINDOW_WALL].a.y });
}

// The lawn's grid: columns across LAWN_AZ either side, rows out from the wall's line to
// LAWN_FAR, spaced geometrically so the far rows are no thinner on screen than the near.
fn lawn(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2) {
    let metre = surfaces::METRE;
    let first = verts.len;
    for j in LAWN_ROWS + 1 {
        let k = j as f32 / LAWN_ROWS;
        for i in LAWN_COLUMNS + 1 {
            let theta = -LAWN_AZ + 2.0 * LAWN_AZ * i / LAWN_COLUMNS;
            let d = toward(theta);
            let near = LAWN_NEAR / -d.y;
            let r = near * pow(LAWN_FAR / near, k);
            let at = d * r;
            put(verts, float3 { centre.x + at.x * metre, LAWN_Y + ground_m(at) * metre, centre.y + at.y * metre }, at, MAT_LAWN);
        }
    }
    grid(indices, first, LAWN_COLUMNS + 1, LAWN_ROWS + 1);
}

// The understorey at the woods' edges (task 134, step 2): a few bushes just inside both
// near edges, in twos and threes, each a dense dome species' card (the maple or the wide
// lime) sunk so its crown sits on the ground and cut there, emitted after the woods' cards.
let BUSH_STEP: f32 = 4.5;
let BUSH_SINK: f32 = 0.34;

fn bushes(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2, f: Forest&) {
    let s = PARK_DEPTH * park_dist_scale;
    for side in 2 {
        let x0: f32 = (if side == 0 { -62.0 } else { 31.0 }) * s;
        let x1: f32 = (if side == 0 { -21.0 } else { 78.0 }) * s;
        var x = x0;
        var k: f32 = 0.0;
        while x < x1 {
            let r = dice(k, 101.0 + side);
            if r < 0.55 {
                let edge = (if side == 0 { table_at(EDGE_L[..], EDGE_L_X0, x / s) } else { table_at(EDGE_R[..], EDGE_R_X0, x / s) }) * s;
                let out = edge + 1.0 + 4.0 * dice(k, 103.0 + side);
                let az = degrees(atan2(x, out));
                let sp = if dice(k, 107.0 + side) < 0.5 { trees::PARK_MAPLE } else { trees::PARK_LIME_WIDE };
                bush_card(verts, indices, centre, f, az, length(float2 { x, out }), 3.6 + 2.4 * dice(k, 109.0 + side), sp, (dice(k, 113.0 + side) - 0.5) * 0.12);
            }
            x += BUSH_STEP * s * (0.6 + 0.8 * dice(k, 127.0 + side));
            k += 1.0;
        }
    }
}

// A bush: species `sp`'s pre-lit card scaled to `tall` metres, sunk BUSH_SINK of it into
// the ground at `az` degrees, `out` metres, and cut at the ground (no horizontal UV flip).
fn bush_card(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2, f: Forest&, az: f32, out: f32, tall: f32, sp: i64, tint: f32) {
    let metre = surfaces::METRE;
    let b = f.bounds[sp];
    let rh = f.rect[sp];
    let scale = tall * metre / max(f.heights[sp], 1.0);
    let at = toward(az) * out;
    let ground = LAWN_Y + ground_m(at) * metre;
    let foot = centre + at * metre;
    let side = toward(az + 90.0);
    let sec = sector_of(az);
    let sa = radians(GROVE_SECTORS[sec]);
    let c_side = b.x * cos(sa) + b.z * sin(sa);
    let mid = foot + side * (c_side * scale);
    let half_w = rh.x * scale;
    let half_h = rh.y * scale;
    let col = sec as f32;
    let u0 = col / FOREST_VIEWS;
    let u1 = (col + 1.0) / FOREST_VIEWS;
    let v0 = sp as f32 / trees::PARK_SPECIES;
    let v1 = (sp + 1) as f32 / trees::PARK_SPECIES;
    let top = ground - BUSH_SINK * tall * metre + b.y * scale + half_h;
    let low = top - 2.0 * half_h;
    let cut = max(low, ground);
    let v_cut = v0 + (v1 - v0) * (top - cut) / (top - low);
    let first = verts.len;
    for j in 2 {
        let y = if j == 0 { top } else { cut };
        let v = if j == 0 { v0 } else { v_cut };
        put(verts, float3 { mid.x - side.x * half_w, y, mid.y - side.y * half_w }, float2 { u0, v }, MAT_BUSH, tint);
        put(verts, float3 { mid.x + side.x * half_w, y, mid.y + side.y * half_w }, float2 { u1, v }, MAT_BUSH, tint);
    }
    grid(indices, first, 2, 2);
}

// The mound round the oak's foot (mound_m): rings out to MOUND_REACH, closer near the trunk,
// its outer ring a few centimetres under the lawn so it meets it unseen.
fn oak_mound(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2) {
    let metre = surfaces::METRE;
    let foot = toward(SOLITARY_OAK.az) * SOLITARY_OAK.dist;
    mound_first = indices.len;
    let first = verts.len;
    for j in MOUND_RINGS + 1 {
        let k = j as f32 / MOUND_RINGS;
        let r = 0.3 + (MOUND_REACH - 0.3) * k * k;
        for i in MOUND_SPOKES + 1 {
            let a = (TAU * i / MOUND_SPOKES) as f32;
            let at = foot + float2 { cos(a), sin(a) } * r;
            let y = ground_m(at) + mound_m(at) - 0.04 * model3d::ease(0.75, 1.0, k);
            put(verts, float3 { centre.x + at.x * metre, LAWN_Y + y * metre, centre.y + at.y * metre }, at, MAT_LAWN);
        }
    }
    grid(indices, first, MOUND_SPOKES + 1, MOUND_RINGS + 1);
    mound_count = indices.len - mound_first;
}

// One tree's card `theta` degrees right of straight out, `out` metres, `tall` metres high,
// facing the middle window, its trunk's foot on the lawn.
fn card(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2, theta: f32, out: f32, tall: f32, mat: f32) {
    let metre = surfaces::METRE;
    let first = verts.len;
    let foot = centre + toward(theta) * (out * metre);
    let side = toward(theta + 90.0) * (0.5 * tall * OAK_W / OAK_H * metre);
    for j in 2 {
        let y = LAWN_Y + ((if j == 0 { tall } else { 0.0 }) - CARD_SINK * tall) * metre;
        put(verts, float3 { foot.x - side.x, y, foot.y - side.y }, float2 { 0.0, j }, mat);
        put(verts, float3 { foot.x + side.x, y, foot.y + side.y }, float2 { 1.0, j }, mat);
    }
    grid(indices, first, 2, 2);
}

// A number 0..1 from two (the cards' dice).
fn dice(a: f32, b: f32) -> f32 { fract(sin(a * 12.9898 + b * 78.233) * 43758.5453) }

// A species for a far tree by its dice: limes and maples most, spruces in the forest's
// darker patches, an ash or a birch (trees::PARK_*).
fn far_species(r: f32, dark: bool) -> i64 {
    if dark && r < 0.55 { return trees::PARK_SPRUCE; }
    let pick: i64[10] = [2, 7, 0, 2, 6, 7, 0, 4, 2, 3];
    return pick[min((r * 10.0) as i64, 9)];
}

// One pre-lit tree card: `tall` metres high, standing `out` metres out at `az` degrees,
// facing the middle window, sampling its park azimuth sector without horizontal mirroring
// so the sunlit side never flips.
fn forest_card(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2, f: Forest&, az: f32, out: f32,
               tall: f32, sp: i64, tint: f32) {
    let metre = surfaces::METRE;
    let b = f.bounds[sp];
    let rh = f.rect[sp];
    let scale = tall * metre / max(f.heights[sp], 1.0);
    let foot = centre + toward(az) * (out * metre);
    let rise = ground_m(toward(az) * out) * metre;
    let side = toward(az + 90.0);
    let sec = sector_of(az);
    let sa = radians(GROVE_SECTORS[sec]);
    let c_side = b.x * cos(sa) + b.z * sin(sa);
    let mid = foot + side * (c_side * scale);
    let half_w = rh.x * scale;
    let half_h = rh.y * scale;
    let col = sec as f32;
    let u0 = col / FOREST_VIEWS;
    let u1 = (col + 1.0) / FOREST_VIEWS;
    let v0 = sp as f32 / trees::PARK_SPECIES;
    let v1 = (sp + 1) as f32 / trees::PARK_SPECIES;
    let first = verts.len;
    for j in 2 {
        let y = LAWN_Y + rise + b.y * scale + (if j == 0 { half_h } else { -half_h });
        let v = if j == 0 { v0 } else { v1 };
        put(verts, float3 { mid.x - side.x * half_w, y, mid.y - side.y * half_w }, float2 { u0, v }, MAT_FOREST, tint);
        put(verts, float3 { mid.x + side.x * half_w, y, mid.y + side.y * half_w }, float2 { u1, v }, MAT_FOREST, tint);
    }
    grid(indices, first, 2, 2);
}

// All pre-lit park tree cards, farthest first: the horizon's forest strip, the fields'
// copses, the far shore's forest along band_reach, and all 45 midground GROVE_TREES.
let FOREST_FAR: f32 = 900.0;
fn forest_cards(verts: mesh::Vertex[>..]&, indices: u32[>..]&, centre: float2, f: Forest&) {
    var trees: float4[>..] = [];
    forest_trees(trees);
    for t in trees { forest_card(verts, indices, centre, f, t.x, t.y * park_dist_scale, t.z, t.w as i64, (fract(t.w) - 0.5) * 0.14); }
    for t in GROVE_TREES {
        forest_card(verts, indices, centre, f, t.az, t.dist * PARK_DEPTH * park_dist_scale, t.height, t.species as i64, t.tint);
    }
}

// The far trees forest_cards draws but the woods' back rows, farthest first: x degrees,
// y metres out, z tall in metres, w the species plus its dice (0..1) as the fraction. The
// park's sun map (render3d::park_sun_trees) casts their shadows from the same list.
fn forest_trees(trees: float4[>..]&) {
    // The horizon's strip: two rows every 9 m across.
    for row in 2 {
        let reach = FOREST_FAR + 40.0 * row;
        let step = degrees(9.0 / reach);
        var az: f32 = -85.0;
        var k:  f32 = 0.0;
        while az < 85.0 {
            let r = dice(k, 3.0 + row);
            let out = reach + 30.0 * (dice(k, 5.0 + row) - 0.5);
            put_tree(trees, az, out, 18.0 + 8.0 * dice(k, 7.0 + row), far_species(r, dice(k * 0.03, 9.0) < 0.3), r);
            az += step * (0.7 + 0.6 * dice(k, 11.0 + row));
            k += 1.0;
        }
    }
    // The fields: copses and single trees past the woods on both sides, farthest first.
    let FIELD_TREES = 36;
    for i in FIELD_TREES {
        let k = (FIELD_TREES - 1 - i) as f32;
        let out = (140.0 + 520.0 * (FIELD_TREES - 1 - i) as f32 / FIELD_TREES) * PARK_DEPTH;
        for side in 2 {
            let sgn: f32 = if side == 0 { -1.0 } else { 1.0 };
            let az0 = sgn * (40.0 + 45.0 * dice(k, 13.0 + side));
            let copse = dice(k, 17.0 + side) < 0.6;
            let n = if copse { 4 + (dice(k, 19.0 + side) * 8.0) as i64 } else { 1 };
            for m in n {
                let mk = m as f32;
                let az = az0 + degrees((dice(k + mk, 23.0) - 0.5) * 24.0 / out);
                let o = out + 18.0 * (dice(k + mk, 29.0) - 0.5);
                let r = dice(k + mk, 31.0 + side);
                put_tree(trees, az, o, 16.0 + 10.0 * dice(k + mk, 37.0), far_species(r, false), r);
            }
        }
    }
    // The far shore's forest: four rows behind the curve, each tree some 6 m along it.
    for row in 4 {
        let back = 6.0 * (3 - row);
        var az: f32 = -BAND_AZ;
        var k:  f32 = 0.0;
        while az < BAND_AZ {
            let reach = band_reach(az, true) + back;
            let r = dice(k, 41.0 + row);
            let out = reach + 3.0 * (dice(k, 43.0 + row) - 0.5);
            let dark = dice(floor(k / 6.0), 47.0 + row) < 0.28;
            put_tree(trees, az, out, 20.0 + 8.0 * dice(k, 53.0 + row), far_species(r, dark), r);
            az += degrees(6.0 / reach) * (0.7 + 0.6 * dice(k, 59.0 + row));
            k += 1.0;
        }
    }
}

fn put_tree(trees: float4[>..]&, az: f32, out: f32, tall: f32, sp: i64, r: f32) {
    trees.push(float4 { az, out, tall, sp as f32 + min(r, 0.999) });
}

// The midground park grove (task 113 / 134), every tree of task 134's agreed layout
// (build/notes/park-plan/layout.json, written here by its trees.py; 2026-12-01) but the
// alleys' limes: the two woods, full near the lake and thinning toward the fields, the
// near shore's lone tree at -6°, the two Norway spruces and two tall trees on the right.
// Farthest first. PARK_FN's CARD keeps the solitary oak and the same trees in the same
// order for their shadows.
struct GroveTree { az: f32, dist: f32, height: f32, yaw: f32, species: i32, tint: f32 }

// Hero solitary oak across the open sunlit lawn (closest midground focal point, lake behind).
let SOLITARY_OAK = GroveTree { 6.0, 58.0, 22.0, 0.5, 1, 0.08 };

let GROVE_COUNT = 45;
let GROVE_TREES: GroveTree[GROVE_COUNT] = [
    GroveTree { 43.0, 127.2, 25.0, 0.97, 4, 0.04 },
    GroveTree { 38.0, 118.9, 27.5, 0.33, 2, 0.07 },
    GroveTree { 45.3, 116.9, 27.4, 0.87, 3, -0.07 },
    GroveTree { 30.9, 115.8, 26.0, 0.04, 4, -0.05 },
    GroveTree { -41.5, 114.5, 24.3, 0.03, 1, 0.06 },
    GroveTree { -36.2, 113.3, 23.8, 1.21, 4, -0.02 },
    GroveTree { 26.1, 111.3, 23.3, 1.01, 1, -0.03 },
    GroveTree { -34.1, 110.0, 23.9, 1.93, 2, -0.05 },
    GroveTree { 33.1, 109.9, 25.5, 0.91, 7, 0.08 },
    GroveTree { -36.1, 109.7, 22.9, 0.56, 0, -0.02 },
    GroveTree { 28.2, 108.3, 24.8, 2.00, 0, 0.04 },
    GroveTree { 38.3, 107.9, 24.9, 2.16, 0, 0.04 },
    GroveTree { 26.7, 107.5, 25.0, 2.19, 7, 0.06 },
    GroveTree { -32.3, 107.1, 24.6, 0.48, 2, -0.07 },
    GroveTree { 25.1, 107.0, 23.1, 1.20, 4, -0.03 },
    GroveTree { -30.7, 106.5, 22.6, 0.72, 7, 0.05 },
    GroveTree { -41.0, 105.9, 24.6, 1.24, 0, 0.03 },
    GroveTree { 23.2, 105.8, 22.7, 0.09, 4, 0.05 },
    GroveTree { 24.6, 104.8, 23.6, 2.87, 3, 0.06 },
    GroveTree { -35.4, 104.5, 24.6, 2.14, 2, 0.05 },
    GroveTree { 23.2, 102.6, 24.8, 0.39, 7, -0.00 },
    GroveTree { -31.1, 102.2, 24.7, 0.29, 4, -0.07 },
    GroveTree { 22.1, 102.0, 24.7, 2.07, 2, 0.02 },
    GroveTree { 40.7, 100.9, 31.0, 1.62, 6, 0.08 },
    GroveTree { 35.0, 100.8, 31.0, 1.40, 4, 0.03 },
    GroveTree { -27.3, 99.4, 24.6, 2.85, 1, -0.00 },
    GroveTree { 22.6, 98.6, 23.1, 2.43, 3, -0.01 },
    GroveTree { 21.2, 98.3, 23.3, 0.27, 7, -0.04 },
    GroveTree { -35.9, 97.9, 26.0, 0.32, 4, -0.01 },
    GroveTree { -24.4, 96.5, 27.4, 2.91, 4, 0.00 },
    GroveTree { -39.7, 96.2, 26.7, 0.47, 4, 0.03 },
    GroveTree { 18.3, 95.7, 22.8, 1.13, 4, 0.05 },
    GroveTree { 19.7, 95.7, 23.6, 1.10, 0, -0.01 },
    GroveTree { -29.0, 94.4, 25.7, 2.04, 0, 0.07 },
    GroveTree { 15.7, 94.3, 24.0, 2.22, 0, -0.01 },
    GroveTree { 17.6, 93.6, 23.4, 2.02, 4, 0.04 },
    GroveTree { 37.3, 93.1, 27.0, 0.37, 5, 0.07 },
    GroveTree { 26.6, 91.5, 28.8, 1.35, 0, -0.03 },
    GroveTree { 32.7, 91.2, 27.0, 1.60, 5, 0.08 },
    GroveTree { -5.2, 90.9, 18.0, 2.83, 2, -0.01 },
    GroveTree { -19.2, 90.8, 26.1, 1.40, 7, -0.00 },
    GroveTree { -33.8, 90.3, 28.7, 1.54, 7, -0.04 },
    GroveTree { -23.4, 90.1, 24.9, 2.51, 2, 0.04 },
    GroveTree { -26.6, 90.0, 26.1, 2.45, 3, -0.06 },
    GroveTree { -14.7, 89.0, 27.4, 1.45, 7, 0.02 },
];

// A grove tree's trunk foot in the room's frame (u, y, v).
fn grove_foot(centre: float2, t: GroveTree) -> float3 {
    let at = toward(t.az) * t.dist;
    let foot = centre + at * surfaces::METRE;
    return float3 { foot.x, LAWN_Y + ground_m(at) * surfaces::METRE, foot.y };
}

// 2D grounding map over the park footprint (PARK_FN's park_grounding): baked once when
// park_ground builds, storing R = sky_kept, G = trunk-foot ring, B = under-crown leaf
// density (replaces the 46-tree per-pixel loop in park_ground).
let GROUND_MAP_W = 512;
let GROUND_MAP_H = 256;
let GROUND_MAP_X0:     f32 = -180.0;
let GROUND_MAP_SPAN_X: f32 = 360.0;
let GROUND_MAP_Y0:     f32 = 0.0;
let GROUND_MAP_SPAN_Y: f32 = 200.0;

fn grounding_map(out: u8[>..]&, grove: bool) {
    let oak_aspect: f32 = 1.49;
    let crown_r:    f32 = 0.34;
    let under_k:    f32 = 0.7;
    let ring_r:     f32 = 0.08;
    let ring_k:     f32 = 0.6;
    var pos:     float2[..64] = [];
    var inv_cr2: f32[..64]    = [];
    var inv_rr2: f32[..64]    = [];
    if grove {
        let p0 = toward(SOLITARY_OAK.az) * SOLITARY_OAK.dist;
        let cr0 = crown_r * oak_aspect * SOLITARY_OAK.height;
        let rr0 = ring_r * SOLITARY_OAK.height;
        pos.push(p0);
        inv_cr2.push(1.0 / (cr0 * cr0));
        inv_rr2.push(1.0 / (rr0 * rr0));
        let gs = PARK_DEPTH * park_dist_scale;
        for t in GROVE_TREES {
            let p = toward(t.az) * (t.dist * gs);
            let cr = crown_r * oak_aspect * t.height;
            let rr = ring_r * t.height;
            pos.push(p);
            inv_cr2.push(1.0 / (cr * cr));
            inv_rr2.push(1.0 / (rr * rr));
        }
    } else {
        for t in PARK_TREES {
            let p = toward(t.x) * t.y;
            let cr = crown_r * oak_aspect * t.z;
            let rr = ring_r * t.z;
            pos.push(p);
            inv_cr2.push(1.0 / (cr * cr));
            inv_rr2.push(1.0 / (rr * rr));
        }
    }
    let n = pos.len;
    for iy in GROUND_MAP_H {
        let ay = -(GROUND_MAP_Y0 + (iy + 0.5) / GROUND_MAP_H * GROUND_MAP_SPAN_Y);
        for ix in GROUND_MAP_W {
            let ax = GROUND_MAP_X0 + (ix + 0.5) / GROUND_MAP_W * GROUND_MAP_SPAN_X;
            var sky_kept: f32 = 1.0;
            var ring:     f32 = 1.0;
            var under:    f32 = 0.0;
            for k in n {
                let dx = ax - pos[k].x;
                let dy = ay - pos[k].y;
                let d2 = dx * dx + dy * dy;
                let ec = d2 * inv_cr2[k];
                if ec < 12.0 {
                    let crown = exp(-ec);
                    if crown > under { under = crown; }
                    sky_kept *= 1.0 - under_k * crown;
                    let er = d2 * inv_rr2[k];
                    if er < 12.0 { ring *= 1.0 - ring_k * exp(-er); }
                }
            }
            out.push(clamp(sky_kept * 255.0 + 0.5, 0.0, 255.0) as u8);
            out.push(clamp(ring * 255.0 + 0.5, 0.0, 255.0) as u8);
            out.push(clamp(under * 255.0 + 0.5, 0.0, 255.0) as u8);
            out.push(255);
        }
    }
}
