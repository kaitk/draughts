// The library's corners and edges darkened (rooms::Room.corners), baked once into a map
// when the shell's mesh is made, for ROOM_FRAG's indirect light: the shade depends only on
// the shell's planes and a surface's place and normal, so it is the same every frame. The
// mesh is cut into charts, each a set of triangles sharing a plane and its vertices, laid
// flat into one R8 atlas (RG8 with the glazed case's patina, below), and the shade worked out
// once a texel at the nearest point of the chart's triangles, with their normal as the GPU
// interpolates it;
// ROOM_FRAG reads it with one bilinear tap at the vertex's place in the atlas, held inside
// the chart's texels (a pixel's middle can lie past its triangle's edge). A chart's first
// texel on each axis lies on its edge and its last past it, so a tap inside the chart needs
// no texel round it.
//
// The room's frame (ROOM_VERT's v_local, world units): x along u, y up, z along v.
namespace corner_map;
import std;
import vec;
import math;

// A vertex of the room's mesh: mesh::Vertex, its place in the atlas (0 to 1), and its
// chart's first and last texel (each x + y × WIDTH, whole numbers a float holds exactly).
struct RoomVertex { pos: float3, normal: float3, uv: float2, ao: f32, mat: f32, corner: float2, box: float2 }

fn room_vertex(v: mesh::Vertex, corner: float2, box: float2) -> RoomVertex {
    RoomVertex { v.pos, v.normal, v.uv, v.ao, v.mat, corner, box }
}

// The atlas: WIDTH texels across and as many rows as its charts take, at most MAX_ROWS. A
// texel is TEXEL metres at most, and a chart has ACROSS texels along each side down to
// FINEST a texel, so a narrow face (a door's jamb, a sill's nose) keeps its steep shade;
// larger on a chart over MAX_CHART texels. The first two texels are 1 (nothing hidden), for
// the triangles the shade isn't read on (the brass, the books).
let WIDTH = 4096;
let MAX_ROWS = 2048;
let TEXEL: f32 = 0.02;
// A chart within NEAR_SHUTTERS of a shutter pair's box (the sill under it, the reveal and
// lining it stands on; not the shutters' own, nor the wall's face 2 cm before them) takes
// texels of SHUTTER_TEXEL at most, so the leaves' turned foot and their contact shade on
// the sill don't step at TEXEL.
let SHUTTER_TEXEL: f32 = 0.005;
let NEAR_SHUTTERS: f32 = 0.012;
let FINEST:        f32 = 0.0025;
let ACROSS:        f32 = 16.0;
let MAX_CHART = 262144;
let MAX_CHARTS = 65536;
let MAX_TRIANGLES = 131072;   // the shell 98,114 with the glazed case (task 139)

// The shell's planes and the shade's strength and reach, as ROOM_FRAG's block has them
// (render3d::SurfacesBlock).
struct Planes {
    shell:        float4,
    shell_mids:   float4,
    shell_niche:  float4,
    shell_glass:  float4,
    room_box:     float4,
    room_doors:   float4,
    room_heights: float4,
    book_cases:   float4,
    corners:      float4,
}

// A chart: its plane's axes, where it starts on them (world units), a texel's size on each, and its
// place and size in the atlas (texels).
struct Chart { u: float3, v: float3, low: float2, texel: float2, at: int2, size: int2 }

// Where p falls on a chart, in its texels (the first's middle at 0).
fn texel_at(ch: Chart&, p: float3) -> float2 {
    float2 { (dot(p, ch.u) - ch.low.x) / ch.texel.x, (dot(p, ch.v) - ch.low.y) / ch.texel.y }
}

// What the bake keeps between the mesh's charts and the atlas: fixed, sized at startup,
// touched only when the shell's mesh is made.
var charts:   Chart[MAX_CHARTS];
var chart_of: i32[MAX_TRIANGLES];          // each triangle's chart, -1 none
var atlas:    u8[WIDTH * MAX_ROWS];
var best:     f32[MAX_CHART];
var nearest:  i32[MAX_CHART];
var inner:    f32[MAX_CHART];   // the glazed case's: a texel's distance in from its chart's edge (metres)
var chart_count = 0;
var rows = 0;

// Whether ROOM_FRAG reads the shade on a material: not the brass (its own reflections) nor
// the books (the cases shade them).
fn shaded(mat: f32) -> bool { mat < 13.5 && !(mat > 11.5 && mat < 12.5) }

// --- The shade (ROOM_FRAG's before 2026-11-21, worked out here once a texel) -----------

// The share of the sky (cosine-weighted) a plane square to a surface hides from a point
// d from it (world units), counting what it meets within `reach`: through the
// hemisphere's projected disc, the segment beyond d / reach; a half on the plane itself.
fn plane_hides(d: f32, reach: f32) -> f32 {
    if d >= reach { return 0.0; }
    let k = clamp(d / reach, 0.0, 1.0);
    return (acos(k) - k * sqrt(1.0 - k * k)) / PI;
}

// A ledge `depth` deep (a cap, a sill, a moulding standing out) hides less the farther
// the point is from it.
fn ledge_hides(d: f32, depth: f32, reach: f32) -> f32 { plane_hides(d, reach) * depth / (depth + max(d, 0.0)) }

fn step_up(a: f32, b: f32, x: f32) -> f32 { smoothstep(a, b, x) }

// A point on a boundary (a chart's edge texel in a corner, against a box's face, on the
// cap's top or under its foot) takes that face's shade: the comparisons give it TOUCH_M
// (metres; TOUCH of the reach, world units) for rounding. Strict, the edge row came out 1
// and the GPU's bilinear tap spread it a texel in, a light line into the corner (2026-11-24).
let TOUCH_M: f32 = 0.0001;
let TOUCH:   f32 = 0.0003;

// How square a plane with normal m stands to a surface with normal n: 1 square, 0 facing.
fn square_to(n: float3, m: float3) -> f32 { 1.0 - step_up(0.3, 0.7, abs(dot(n, m))) }

// atan(s / d) for d > 0, to about 0.005 radians, as the shader had it.
fn angle_of(s: f32, d: f32) -> f32 {
    let x = s / d;
    let u = min(abs(x), 1.0) / max(abs(x), 1.0);
    let a = u * (0.7854 + 0.273 * (1.0 - u));
    return sign(x) * (if abs(x) > 1.0 { 1.5708 - a } else { a });
}

// The share of a face's extent along one of its axes, lo to hi, that a point at q on that
// axis sees from a distance a in front of it, against an endless face: across the
// surface (c, the surface normal's part along the axis, near 0) the angle the span takes
// of the half turn; along the surface's normal only the side the surface faces counts
// (a quarter turn), so a surface at the face's edge still sees all of it. Past the span's
// end it falls off with the angle, so a box's shade wraps softly round its outside
// corners instead of running on as an endless plane's.
fn span_seen(q: f32, lo: f32, hi: f32, a: f32, c: f32) -> f32 {
    let d = max(a, 1e-3);
    let t1 = angle_of(q - lo, d);
    let t2 = angle_of(hi - q, d);
    let across = (t1 + t2) / PI;
    let facing = if c > 0.0 { t2 - angle_of(max(lo - q, 0.0), d) } else { t1 - angle_of(max(q - hi, 0.0), d) };
    let k = step_up(0.3, 0.7, abs(c));
    return across + (max(facing, 0.0) * 2.0 / PI - across) * k;
}

// What a box standing out of a wall hides from q, normal qn, both in the wall's frame
// (x along the wall, y up from the floor, z out of the wall; world units): x its front's
// share, which the caller weighs with the wall's own face (they face the same way, so the
// nearer counts, not both); y how much light its two ends and its top leave, each face a
// plane_hides at its distance by the share of it the point sees (span_seen). A point
// inside the box (a case's open shelves) takes none, and the shade fades out as the
// point's distance to the box nears reach.
fn box_hides(q: float3, qn: float3, lo: float3, hi: float3, s0: f32, reach: f32) -> float2 {
    let out_of = float3 { max(max(lo.x - q.x, q.x - hi.x), 0.0), max(max(lo.y - q.y, q.y - hi.y), 0.0),
                          max(max(lo.z - q.z, q.z - hi.z), 0.0) };
    let far = length(out_of);
    if far > reach { return float2 { 0.0, 1.0 }; }
    let fade = 1.0 - step_up(0.6 * reach, reach, far);
    let s = s0 * fade;
    // Each face only where it hides anything (plane_hides is 0 from reach on).
    var lit: f32 = 1.0;
    var a = lo.x - q.x;
    var square = square_to(qn, float3 { -1.0, 0.0, 0.0 });
    if a > -TOUCH * reach && a < reach && square > 0.0 {
        a = max(a, 0.0);
        lit *= 1.0 - s * square * plane_hides(a, reach) * span_seen(q.y, lo.y, hi.y, a, qn.y) * span_seen(q.z, lo.z, hi.z, a, qn.z);
    }
    a = q.x - hi.x;
    square = square_to(qn, float3 { 1.0, 0.0, 0.0 });
    if a > -TOUCH * reach && a < reach && square > 0.0 {
        a = max(a, 0.0);
        lit *= 1.0 - s * square * plane_hides(a, reach) * span_seen(q.y, lo.y, hi.y, a, qn.y) * span_seen(q.z, lo.z, hi.z, a, qn.z);
    }
    a = q.y - hi.y;
    square = square_to(qn, float3 { 0.0, 1.0, 0.0 });
    if a > -TOUCH * reach && a < reach && square > 0.0 {
        a = max(a, 0.0);
        lit *= 1.0 - s * square * plane_hides(a, reach) * span_seen(q.x, lo.x, hi.x, a, qn.x) * span_seen(q.z, lo.z, hi.z, a, qn.z);
    }
    a = q.z - hi.z;
    let touching = a > -TOUCH * reach && a < reach;
    a = max(a, 0.0);
    let front = if touching { fade * plane_hides(a, reach) * span_seen(q.x, lo.x, hi.x, a, qn.x) * span_seen(q.y, lo.y, hi.y, a, qn.y) } else { 0.0 };
    return float2 { front, lit };
}

// A wall's face standing `proud` out (the skirting, the panelling) with an opening in it,
// half_w either side of x 0 from `low` to `high` (world units, the wall's frame as
// box_hides'), its back `back` behind the face (a door's leaf; below 0 open, a window):
// what the face hides, less the opening's share, or the back, whichever is nearer.
fn holed_wall(q: float3, qn: float3, proud: f32, half_w: f32, low: f32, high: f32, back: f32, reach: f32) -> f32 {
    if q.z - proud >= reach && q.z + back >= reach { return 0.0; }
    let a = max(q.z - proud, 0.0);
    var face: f32 = 0.0;
    if q.z - proud > -TOUCH * reach && a < reach {
        let hole = if half_w > 0.0 { span_seen(q.x, -half_w, half_w, a, qn.x) * span_seen(q.y, low, high, a, qn.y) } else { 0.0 };
        face = plane_hides(a, reach) * (1.0 - hole);
    }
    let ab = max(q.z + back, 0.0);
    var deep: f32 = 0.0;
    if half_w > 0.0 && back >= 0.0 && q.z + back > -TOUCH * reach && ab < reach {
        deep = plane_hides(ab, reach) * span_seen(q.x, -half_w, half_w, ab, qn.x) * span_seen(q.y, low, high, ab, qn.y);
    }
    return max(face, deep);
}

// What stands out of a wall with a door, in its frame (x from the door's middle, folded
// so both sides are one, as the door's trims and the bookcases are symmetric): the
// plinth blocks (2 cm past the architrave, 6.5 cm out, 0.26 m up), the architrave's leg
// over each (5 cm out) and its head, and with `cases` the bookcases' bases and upper
// cases. x of the result the fronts' share, y the rest's light.
fn wall_boxes(c: Planes&, q: float3, qn: float3, half_w: f32, cases: bool, s: f32, reach: f32) -> float2 {
    let m = c.shell.w;
    let arch = c.room_heights.w * m;
    let open_w = half_w - arch;
    let top = c.room_heights.y * m;
    let cap = c.room_heights.z * m;
    let bc = c.book_cases;
    let fq = float3 { abs(q.x), q.y, q.z };
    let fnormal = float3 { if q.x < 0.0 { -qn.x } else { qn.x }, qn.y, qn.z };
    var r = float2 { 0.0, 1.0 };
    let n = if cases { 5 } else { 3 };
    for i in n {
        var lo = float3 { open_w - 0.01 * m, 0.0, 0.0 };
        var hi = float3 { half_w + 0.02 * m, 0.26 * m, 0.065 * m };
        if i == 1 {
            lo = float3 { open_w, 0.26 * m, 0.0 };
            hi = float3 { half_w, top, 0.05 * m };
        } else if i == 2 {
            lo = float3 { 0.0, top - arch, 0.0 };
            hi = float3 { half_w, top, 0.05 * m };
        } else if i == 3 {
            lo = float3 { bc.x - bc.y, 0.0, 0.0 };
            hi = float3 { bc.x + bc.y, cap, 0.45 * m };
        } else if i == 4 {
            lo = float3 { bc.x - bc.y, cap, 0.0 };
            hi = float3 { bc.x + bc.y, bc.z * m, 0.30 * m };
        }
        let b = box_hides(fq, fnormal, lo, hi, s, reach);
        r = float2 { max(r.x, b.x), r.y * b.y };
    }
    return r;
}

// The share of the sky (cosine-weighted) a convex quad hides from p with normal n: its
// form factor (Lambert's sum over its edges) after clipping it to the half space eps in
// front of p's plane, so a face standing across that plane counts only above it.
fn quad_hides(p: float3, n: float3, quad: float3[4], eps: f32) -> f32 {
    var c: float3[8] = [float3_0; 8];
    var cn = 0;
    for i in 4 {
        let a = quad[i];
        let b = quad[(i + 1) % 4];
        let da = dot(a - p, n) - eps;
        let db = dot(b - p, n) - eps;
        if da >= 0.0 {
            c[cn] = a;
            cn++;
        }
        if (da >= 0.0) != (db >= 0.0) {
            c[cn] = a + (b - a) * (da / (da - db));
            cn++;
        }
    }
    guard cn >= 3 else { return 0.0; }
    var sum: f32 = 0.0;
    for i in cn { sum += edge_hides(normalize(c[i] - p), normalize(c[(i + 1) % cn] - p), n); }
    return min(abs(sum) / (2.0 * PI), 1.0);
}

// An edge's share of Lambert's sum, a and b its ends' directions from p: the angle between
// them times the cosine of its plane's normal with n.
fn edge_hides(a: float3, b: float3, n: float3) -> f32 {
    let x = cross(a, b);
    let len = length(x);
    if len < 1e-9 { return 0.0; }
    let c = dot(a, b);
    let angle = if c > 0.0 { angle_of(len, c) } else { PI - angle_of(len, max(-c, 1e-9)) };
    return angle * dot(n, x) / len;
}

// A box's faces by its corners (corner i's bit 0 its s, bit 1 its y, bit 2 its z), in the
// order shutters_leave tests which side p is on: low s, high s, low y, high y, low z, high z.
let BOX_FACES: int4[6] = [int4 { 0, 2, 6, 4 }, int4 { 1, 3, 7, 5 }, int4 { 0, 1, 5, 4 }, int4 { 2, 3, 7, 6 },
                          int4 { 0, 1, 3, 2 }, int4 { 4, 5, 7, 6 }];

// The windows' shutters (room_shell::shutter_boxes), taken when the map is baked.
let MAX_SHUTTERS = 12;
var shutters: room_shell::ShutterBox[..MAX_SHUTTERS] = [];

// The shutters' boxes, from the shell's constants: once a layout, before the bake.
fn take_shutters() {
    var boxes: room_shell::ShutterBox[>..] = [];
    room_shell::shutter_boxes(room_shell::LIBRARY, boxes);
    shutters.clear();
    for b in boxes {
        if shutters.len < MAX_SHUTTERS { shutters.push(b); }
    }
}

// A shutter box's corner i (BOX_FACES' numbering), in the room's frame.
fn shutter_corner(b: room_shell::ShutterBox, i: i64) -> float3 {
    let bs = if (i & 1) != 0 { b.size.x } else { 0.0 };
    let by = if (i & 2) != 0 { b.size.z } else { b.size.y };
    let bz = if (i & 4) != 0 { b.size.w } else { 0.0 };
    let at = b.l.o + b.l.d * bs + b.l.n * bz;
    return float3 { at.x, surfaces::FLOOR_Y + by, at.y };
}

// Whether a chart's bounds (the room's frame) come within `margin` of a shutter box's.
fn near_shutters(lo: float3, hi: float3, margin: f32) -> bool {
    for b in shutters {
        var blo = float3 { 1e30, 1e30, 1e30 };
        var bhi = float3 { -1e30, -1e30, -1e30 };
        for i in 8 {
            let k = shutter_corner(b, i);
            blo = float3 { min(blo.x, k.x), min(blo.y, k.y), min(blo.z, k.z) };
            bhi = float3 { max(bhi.x, k.x), max(bhi.y, k.y), max(bhi.z, k.z) };
        }
        if lo.x < bhi.x + margin && hi.x > blo.x - margin && lo.y < bhi.y + margin && hi.y > blo.y - margin
           && lo.z < bhi.z + margin && hi.z > blo.z - margin { return true; }
    }
    return false;
}

// The light the shutters leave p (normal n, the room's frame; reach in world units): each
// pair of leaves a box, the faces p is outside of each hiding their form factor
// (quad_hides), weighed by p's distance to the box within reach as the planes are. Unlike
// the shell's planes a face may stand facing p: the reveal in the wedge behind the leaves
// standing ajar.
fn shutters_leave(p: float3, n: float3, s: f32, reach: f32) -> f32 {
    var lit: f32 = 1.0;
    for b in shutters {
        let l = b.l;
        let rel = float2 { p.x - l.o.x, p.z - l.o.y };
        let q = float3 { dot(rel, l.d), p.y - surfaces::FLOOR_Y, dot(rel, l.n) };
        let lo = float3 { 0.0, b.size.y, 0.0 };
        let hi = float3 { b.size.x, b.size.z, b.size.w };
        let out_of = float3 { max(max(lo.x - q.x, q.x - hi.x), 0.0), max(max(lo.y - q.y, q.y - hi.y), 0.0),
                              max(max(lo.z - q.z, q.z - hi.z), 0.0) };
        let far = length(out_of);
        guard far > 0.0 && far < reach else { continue; }
        // Within reach as the planes count it: an endless plane square to p, whose form
        // factor is a half, gives plane_hides at p's distance; under a level, nothing. (The
        // form factor alone, faded only near reach as box_hides fades, darkened the open sill
        // by the ajar leaf's foot to 0.92 of the sill beyond, Cycles 1.01; 2026-12-08.)
        let weight = s * 2.0 * plane_hides(far, reach);
        guard weight > 0.002 else { continue; }
        // The box's corners (BOX_FACES'), their heights over p's plane, and, once some stand
        // over it, their directions from p.
        let eps = 0.0002 * reach;
        var k:    float3[8] = [float3_0; 8];
        var over: f32[8]    = [0.0; 8];
        var any_over = false;
        for i in 8 {
            k[i] = shutter_corner(b, i);
            over[i] = dot(k[i] - p, n) - eps;
            if over[i] >= 0.0 { any_over = true; }
        }
        guard any_over else { continue; }
        var dir: float3[8] = [float3_0; 8];
        for i in 8 { dir[i] = normalize(k[i] - p); }
        let outside: bool[6] = [q.x < lo.x, q.x > hi.x, q.y < lo.y, q.y > hi.y, q.z < lo.z, q.z > hi.z];
        var hidden: f32 = 0.0;
        for f in 6 {
            guard outside[f] else { continue; }
            let c: i64[4] = [BOX_FACES[f].x as i64, BOX_FACES[f].y as i64, BOX_FACES[f].z as i64, BOX_FACES[f].w as i64];
            var above = 0;
            for j in 4 { if over[c[j]] >= 0.0 { above++; } }
            if above == 4 {
                // Wholly over p's plane: the corners' directions as they are.
                var sum: f32 = 0.0;
                for j in 4 { sum += edge_hides(dir[c[j]], dir[c[(j + 1) % 4]], n); }
                hidden += min(abs(sum) / (2.0 * PI), 1.0);
            } else if above > 0 {
                hidden += quad_hides(p, n, [k[c[0]], k[c[1]], k[c[2]], k[c[3]]], eps);
            }
        }
        lit *= 1.0 - weight * min(hidden, 1.0);
    }
    return lit;
}

// The sitting group's boxes (mesh::suite_boxes) for the bake when it stands (suite_on, set
// before bake), and their bounds in the plan grown by the reach (metres), made at each bake.
var suite_on = false;
var suite: mesh::SuiteBox[mesh::SUITE_BOXES];
var suite_low = float3_0;
var suite_high = float3_0;

fn make_suite(reach: f32) {
    suite = mesh::suite_boxes();
    suite_low = float3 { 1e9, 1e9, 0.0 };
    suite_high = float3 { -1e9, -1e9, 0.0 };
    for b in suite {
        let right = float2 { b.fwd.y, -b.fwd.x };
        for c in 4 {
            let u = if c % 2 == 0 { b.lo.x } else { b.hi.x };
            let v = if c / 2 == 0 { b.lo.y } else { b.hi.y };
            let q = b.at + right * u + b.fwd * v;
            suite_low = float3 { min(suite_low.x, q.x - reach), min(suite_low.y, q.y - reach), -1.0 };
            suite_high = float3 { max(suite_high.x, q.x + reach), max(suite_high.y, q.y + reach), max(suite_high.z, b.hi.z + reach) };
        }
    }
}

// What one face of a box hides from a point a in front of it (metres; within TOUCH_M behind it
// counts as on it), `toward` the point's normal along the face's outward one: square to the
// face, as plane_hides; facing it, the share of the cosine-weighted sky whose lines meet the
// face within reach (1 - (a / reach)^2, the facing plane's); either by the share of the face
// the point sees along its two axes (span_seen; q, the face's extent, the normal's part).
fn face_hides(a: f32, toward: f32, q1: f32, lo1: f32, hi1: f32, c1: f32, q2: f32, lo2: f32, hi2: f32, c2: f32, reach: f32) -> f32 {
    if a <= -TOUCH_M || a >= reach { return 0.0; }
    let facing = step_up(0.3, 0.7, -toward);
    let square = 1.0 - step_up(0.3, 0.7, abs(toward));
    if facing + square <= 0.0 { return 0.0; }
    let d = max(a, 0.0);
    let k = d / reach;
    let hides = square * plane_hides(d, reach) + facing * (1.0 - k * k);
    return hides * span_seen(q1, lo1, hi1, d, c1) * span_seen(q2, lo2, hi2, d, c2);
}

// How much light the sitting group's boxes leave a point p, normal n, in the plan (metres from
// the stove's end and the hall wall, and up): each box's six faces in its own frame, each
// weighed by how solid the box is, fading out as the point's distance to the box nears reach,
// as box_hides'. Strength s, reach in metres.
fn suite_lit(p: float3, n: float3, s: f32, reach: f32) -> f32 {
    var lit: f32 = 1.0;
    for b in suite {
        let right = float2 { b.fwd.y, -b.fwd.x };
        let rel = float2 { p.x, p.y } - b.at;
        let q = float3 { dot(right, rel), dot(b.fwd, rel), p.z };
        let qn = float3 { dot(right, float2 { n.x, n.y }), dot(b.fwd, float2 { n.x, n.y }), n.z };
        let lo = b.lo;
        let hi = b.hi;
        let out_of = float3 { max(max(lo.x - q.x, q.x - hi.x), 0.0), max(max(lo.y - q.y, q.y - hi.y), 0.0),
                              max(max(lo.z - q.z, q.z - hi.z), 0.0) };
        let far = length(out_of);
        guard far < reach else { continue; }
        let k = s * b.solid * (1.0 - step_up(0.6 * reach, reach, far));
        lit *= 1.0 - k * face_hides(lo.x - q.x, -qn.x, q.y, lo.y, hi.y, qn.y, q.z, lo.z, hi.z, qn.z, reach);
        lit *= 1.0 - k * face_hides(q.x - hi.x, qn.x, q.y, lo.y, hi.y, qn.y, q.z, lo.z, hi.z, qn.z, reach);
        lit *= 1.0 - k * face_hides(lo.y - q.y, -qn.y, q.x, lo.x, hi.x, qn.x, q.z, lo.z, hi.z, qn.z, reach);
        lit *= 1.0 - k * face_hides(q.y - hi.y, qn.y, q.x, lo.x, hi.x, qn.x, q.z, lo.z, hi.z, qn.z, reach);
        lit *= 1.0 - k * face_hides(lo.z - q.z, -qn.z, q.x, lo.x, hi.x, qn.x, q.y, lo.y, hi.y, qn.y, reach);
        lit *= 1.0 - k * face_hides(q.z - hi.z, qn.z, q.x, lo.x, hi.x, qn.x, q.y, lo.y, hi.y, qn.y, reach);
    }
    return lit;
}

// The shell's corners and edges, for its indirect light only: the room is a box of known
// planes, so a point's distance to each plane square to its surface says how much of the
// room's light that plane hides (plane_hides): the floor along the walls, the walls into
// the inside corners, along the floor and under the cornice, the ceiling along the
// cornice; the wall over the wainscot's cap and under it and under the sills; in the
// windows' niches the reveals, the sill, the casements' frames and the head; at the doors
// the jambs, the leaf and the architrave. What stands out of a wall and ends (the
// bookcases, the doors' architraves and plinth blocks, the sills' noses, the piers either
// side of a niche) is a finite box, its faces' shade falling off past their edges
// (box_hides), and an opening is a hole in its wall's face (holed_wall), so no shade runs
// on past an outside corner. lp and ln in the room's frame; what stands out of a wall by
// its height (the plinth 4.5 cm, the panelling 2.5 cm, the cornice 0.46 m on the ceiling,
// a cove, so half as dark). 1 nothing hidden.
fn shade(c: Planes&, lp: float3, ln: float3) -> f32 {
    if c.corners.x <= 0.0 || c.shell.x < 0.5 { return 1.0; }
    let m = c.shell.w;
    let reach = c.corners.y;
    let s = c.corners.x;
    let heights = c.room_heights;
    let doors = c.room_doors;
    let box = c.room_box;
    let niche_at = c.shell_niche;
    let bc = c.book_cases;
    let up = (lp.y - c.shell.z) / m;
    let cornice = (heights.x - c.shell.z) / m - 0.26;
    let proud = (if up < 0.19 { 0.045 } else if up < heights.z { 0.025 } else if up < cornice { 0.0 } else { 0.46 }) * m;
    var cove: f32 = if up < cornice { 1.0 } else { 0.5 };
    // The four walls' faces from p, into the room.
    let d_far = lp.x - box.x;
    let d_stove = box.y - lp.x;
    let d_window = lp.z - box.z;
    let d_hall = box.w - lp.z;
    var lit: f32 = 1.0;
    // The hall door, the salon's, their openings' half widths and height (metres).
    let arch = heights.w * m;
    let door_top = heights.y - heights.w;
    let hx = lp.x - doors.x;
    let sz = lp.z - doors.z;
    let hall_door = doors.y > 0.0 && abs(hx) < doors.y - arch && up < door_top;
    let salon_door = doors.w > 0.0 && abs(sz) < doors.w - arch && up < door_top;
    // A door with its architrave, which stops the wainscot.
    let hall_trim = doors.y > 0.0 && abs(hx) < doors.y + 0.01 * m && up < heights.y;
    let salon_trim = doors.w > 0.0 && abs(sz) < doors.w + 0.01 * m && up < heights.y;
    // The bookcases either side of the hall door: p's place across the nearer.
    let cx = abs(hx) - bc.x;
    let cases = bc.y > 0.0 && up < bc.z;
    let before_case = cases && abs(cx) < bc.y;
    // The window's niche p is in or before.
    var wx: f32 = 1e6;
    let mids: f32[3] = [c.shell_mids.x, c.shell_mids.y, c.shell_mids.z];
    for i in 3 {
        if (i as f32) >= c.shell.x { break; }
        let x = lp.x - mids[i];
        if abs(x) < abs(wx) { wx = x; }
    }
    let half_w = niche_at.x * m;
    let spring = niche_at.y + niche_at.z;
    let niche = abs(wx) < half_w && up > niche_at.y - 0.01 && up < spring + niche_at.w;
    let in_niche = niche && d_window < 0.01 * m;
    let floor_up = lp.y - c.shell.z;
    // The hall wall and the stove's end in their own frames (x along from the door's
    // middle, y up, z out): the face with the door's opening as a hole to its leaf; the
    // architrave, its plinth blocks and the bookcases as boxes, their fronts against the
    // face by the nearer, their ends and tops into lit.
    let hq = float3 { hx, floor_up, d_hall };
    let hn = float3 { ln.x, ln.y, -ln.z };
    var hall_hides = holed_wall(hq, hn, proud, doors.y - arch, 0.0, door_top * m, 0.015 * m, reach);
    let cases_near = bc.y > 0.0 && d_hall < 0.45 * m + reach;
    if doors.y > 0.0 && (cases_near || (abs(hx) < doors.y + reach && d_hall < reach + 0.07 * m)) {
        let b = wall_boxes(c, hq, hn, doors.y, cases_near, s, reach);
        hall_hides = max(hall_hides, b.x);
        lit *= b.y;
    }
    let sq = float3 { sz, floor_up, d_stove };
    let sn = float3 { ln.z, ln.y, -ln.x };
    var stove_hides = holed_wall(sq, sn, proud, doors.w - arch, 0.0, door_top * m, 0.015 * m, reach);
    if doors.w > 0.0 && abs(sz) < doors.w + reach && d_stove < reach + 0.07 * m {
        let b = wall_boxes(c, sq, sn, doors.w, false, s, reach);
        stove_hides = max(stove_hides, b.x);
        lit *= b.y;
    }
    // The glazed bookcase standing on the stove's end (room_shell's glazed_case): its base to
    // the ledge's lip, and its upper case to its doors' face and its top,
    // as boxes off the wall, in the same frame (x along from the salon door), placed from the
    // hall wall's face.
    if room_shell::glazed_on && d_stove < (room_shell::GLAZED_GAP + room_shell::GLAZED_BASE_D) * m + reach {
        let x0 = box.w - doors.z - (room_shell::GLAZED_MID + 0.5 * room_shell::GLAZED_WIDTH) * m;
        let x1 = box.w - doors.z - (room_shell::GLAZED_MID - 0.5 * room_shell::GLAZED_WIDTH) * m;
        let inset = room_shell::GLAZED_UPPER_IN * m;
        let z0 = room_shell::GLAZED_GAP * m;
        let low = box_hides(sq, sn, float3 { x0, 0.0, z0 }, float3 { x1, room_shell::BASE_TOP * m, z0 + room_shell::GLAZED_BASE_D * m },
                            s, reach);
        let high = box_hides(sq, sn, float3 { x0 + inset, room_shell::BASE_TOP * m, z0 },
                             float3 { x1 - inset, room_shell::GLAZED_TOP * m, z0 + room_shell::GLAZED_UPPER_D * m }, s, reach);
        stove_hides = max(stove_hides, max(low.x, high.x));
        lit *= low.y * high.y;
    }
    // The sitting group, where it stands (suite_on): the wall behind the settee and beside the
    // armchairs, the floor under and round them.
    if suite_on {
        let plan = float3 { d_stove, d_hall, floor_up } * (1.0 / m);
        if plan.x > suite_low.x && plan.y > suite_low.y && plan.z > suite_low.z && plan.x < suite_high.x && plan.y < suite_high.y
           && plan.z < suite_high.z {
            lit *= suite_lit(plan, float3 { -ln.x, -ln.z, ln.y }, s, reach / m);
        }
    }
    // The window wall: the nearest niche a hole in its face, open to the sky.
    let window_hides = holed_wall(float3 { wx, floor_up, d_window }, ln, proud, half_w, niche_at.y * m,
                                  (spring + niche_at.w) * m, -1.0, reach);
    // The cornice keeps its own shade (its profile's, per vertex): its cove stands out of
    // the wall by its height, which no plane here follows. The ceiling past it takes the
    // walls' shade from nothing at the cornice's edge, so no line shows there.
    if up > cornice {
        let past = min(min(d_far, d_stove), min(d_window, d_hall)) - 0.46 * m;
        cove = if ln.y < -0.7 { 0.5 * step_up(0.0, 0.12 * m, past) } else { 0.0 };
    }
    if !in_niche && cove > 0.0 {
        lit *= 1.0 - s * cove * square_to(ln, float3 { 0.0, 0.0, 1.0 }) * window_hides;
        lit *= 1.0 - s * cove * square_to(ln, float3 { 0.0, 0.0, -1.0 }) * hall_hides;
        lit *= 1.0 - s * cove * square_to(ln, float3 { 1.0, 0.0, 0.0 }) * plane_hides(d_far - proud, reach);
        lit *= 1.0 - s * cove * square_to(ln, float3 { -1.0, 0.0, 0.0 }) * stove_hides;
    }
    // The floor, and the cornice's foot over a wall, a cove.
    let upright = square_to(ln, float3 { 0.0, 1.0, 0.0 });
    lit *= 1.0 - s * upright * plane_hides(up * m, reach);
    if up < cornice { lit *= 1.0 - 0.5 * s * upright * plane_hides((cornice - up) * m, reach); }
    // On a wall: over the wainscot's cap and under it (its underside at 1.105 m, 6.5 cm
    // out of the panelling), under a window's sill (its nose 8 cm out of the wall and
    // 5 cm past the niche each side, its underside at the sill less 5 cm, a box).
    let on_wall = min(min(d_far, d_stove), min(d_window, d_hall));
    if on_wall < 0.12 * m && !in_niche {
        let cap = heights.z;
        let under_sill = d_window < 0.12 * m && abs(wx) < half_w + 0.05 * m;
        if d_window < 0.12 * m && up < niche_at.y - 0.05 {
            let a = (niche_at.y - 0.05 - up) * m;
            lit *= 1.0 - s * upright * plane_hides(a, reach) * span_seen(wx, -half_w - 0.05 * m, half_w + 0.05 * m, a, ln.x)
                       * span_seen(d_window, 0.0, 0.08 * m, a, ln.z);
        }
        if !under_sill && !(hall_trim && d_hall < 0.12 * m) && !(salon_trim && d_stove < 0.12 * m)
           && !(before_case && d_hall < 0.12 * m) {
            if up > cap - TOUCH_M { lit *= 1.0 - s * upright * ledge_hides((up - cap) * m, 0.09 * m, reach); }
            else if up < cap - 0.095 + TOUCH_M { lit *= 1.0 - s * upright * ledge_hides((cap - 0.095 - up) * m, 0.065 * m, reach); }
        }
    }
    // In a window's niche: its reveals (the piers' sides, from the wall's face to the
    // glass, so their shade ends at the niche's mouth), the sill, the inner casement's
    // frame (6 cm), the head.
    if in_niche {
        let into = -d_window;
        let rev = half_w - abs(wx);
        lit *= 1.0 - s * square_to(ln, float3 { 1.0, 0.0, 0.0 }) * plane_hides(rev, reach)
                   * span_seen(into, 0.0, c.shell_glass.x, rev, -ln.z)
                   * span_seen(up * m, niche_at.y * m, (spring + niche_at.w) * m, rev, ln.y);
        lit *= 1.0 - s * upright * plane_hides((up - niche_at.y) * m, reach);
        lit *= 1.0 - s * square_to(ln, float3 { 0.0, 0.0, 1.0 }) * ledge_hides(c.shell_glass.x - into, 0.06 * m, reach);
        lit *= 1.0 - s * upright * plane_hides((spring - up) * m, reach) * (if spring < up { 0.0 } else { 1.0 });
    }
    // At a door: in its opening, the jambs and head round the leaf (its face 1.5 cm
    // deep), the leaf behind a jamb.
    if hall_door && d_hall < 0.01 * m {
        lit *= 1.0 - s * square_to(ln, float3 { 1.0, 0.0, 0.0 }) * ledge_hides(doors.y - arch - abs(hx), 0.015 * m, reach);
        lit *= 1.0 - s * upright * ledge_hides((door_top - up) * m, 0.015 * m, reach);
        lit *= 1.0 - s * square_to(ln, float3 { 0.0, 0.0, 1.0 }) * plane_hides(0.015 * m + d_hall, reach);
    }
    if salon_door && d_stove < 0.01 * m {
        lit *= 1.0 - s * square_to(ln, float3 { 0.0, 0.0, 1.0 }) * ledge_hides(doors.w - arch - abs(sz), 0.015 * m, reach);
        lit *= 1.0 - s * upright * ledge_hides((door_top - up) * m, 0.015 * m, reach);
        lit *= 1.0 - s * square_to(ln, float3 { 1.0, 0.0, 0.0 }) * plane_hides(0.015 * m + d_stove, reach);
    }
    // The shutters in the niches, on the sill at their feet, the reveals and linings by them
    // and in the wedge behind the pair ajar.
    if abs(wx) < half_w + reach && d_window < reach && up > niche_at.y - reach / m { lit *= shutters_leave(lp, ln, s, reach); }
    return lit;
}

// --- The charts and the atlas ----------------------------------------------------------

fn find(parent: i32[>..]&, i: i32) -> i32 {
    var r = i;
    while parent[r as i64] != r { r = parent[r as i64]; }
    var k = i;
    while parent[k as i64] != r {
        let next = parent[k as i64];
        parent[k as i64] = r;
        k = next;
    }
    return r;
}

// A plane's two axes, square to each other and to n.
fn plane_axes(n: float3) -> float3, float3 {
    let ax = abs(n.x);
    let ay = abs(n.y);
    let az = abs(n.z);
    let a = if ax <= ay && ax <= az { float3 { 1.0, 0.0, 0.0 } } else if ay <= az { float3 { 0.0, 1.0, 0.0 } } else { float3 { 0.0, 0.0, 1.0 } };
    let u = normalize(cross(n, a));
    return u, cross(n, u);
}

struct Shelf { h: i32, w: i32, chart: i32 }

// The room's mesh with each vertex's place in the atlas, its vertices copied where charts
// meet; the charts laid out in the atlas (charts, chart_count, rows). `metre` world units a
// metre. Triangles keep their order. Once, when the shell's mesh is made.
fn lay_out(verts: mesh::Vertex[>..]&, indices: u32[>..]&, metre: f32, out: RoomVertex[>..]&, out_indices: u32[>..]&) {
    let nt = indices.len / 3;
    assert(nt <= MAX_TRIANGLES);
    // Each triangle's plane, and the triangles that meet at a vertex and share it, joined.
    var normal: float3[>..] = [];
    var offset: f32[>..]    = [];
    var parent: i32[>..]    = [];
    for t in nt {
        let a = verts[indices[3 * t] as i64].pos;
        let b = verts[indices[3 * t + 1] as i64].pos;
        let c = verts[indices[3 * t + 2] as i64].pos;
        let n = cross(b - a, c - a);
        let len = length(n);
        let ok = len > 1e-9 && shaded(verts[indices[3 * t] as i64].mat);
        let nn = if len > 1e-9 { n / len } else { float3 { 0.0, 1.0, 0.0 } };
        normal.push(nn);
        offset.push(dot(nn, a));
        parent.push(if ok { t as i32 } else { -1 });
    }
    // The triangles at each vertex, by a count and a fill.
    let nv = verts.len;
    var first: i32[>..] = [];
    for i in nv + 1 { first.push(0); }
    for k in indices.len { first[indices[k] as i64 + 1] += 1; }
    for i in nv { first[i + 1] += first[i]; }
    var fill: i32[>..] = [];
    for i in nv { fill.push(first[i]); }
    var at_vertex: i32[>..] = [];
    for k in indices.len { at_vertex.push(0); }
    for k in indices.len {
        let v = indices[k] as i64;
        at_vertex[fill[v] as i64] = (k / 3) as i32;
        fill[v] += 1;
    }
    let same_plane = 0.001 * metre;
    for v in nv {
        for i in (first[v] as i64)..(first[v + 1] as i64) {
            let a = at_vertex[i];
            guard parent[a as i64] >= 0 else { continue; }
            for j in i + 1..(first[v + 1] as i64) {
                let b = at_vertex[j];
                guard parent[b as i64] >= 0 && a != b else { continue; }
                guard dot(normal[a as i64], normal[b as i64]) > 0.99999 && abs(offset[a as i64] - offset[b as i64]) < same_plane else { continue; }
                let ra = find(parent, a);
                let rb = find(parent, b);
                if ra != rb { parent[rb as i64] = ra; }
            }
        }
    }
    // A chart a root: its axes and its extent on them.
    chart_count = 0;
    var root_chart: i32[>..] = [];
    for t in nt { root_chart.push(-1); }
    var high:     float2[>..] = [];
    var world_lo: float3[>..] = [];
    var world_hi: float3[>..] = [];
    var own:      bool[>..]   = []; // a chart of the shutters' own triangles
    take_shutters();
    var of_shutters: bool[>..] = [];
    for t in nt { of_shutters.push(false); }
    for r in room_shell::shutter_triangles {
        for t in (r.x as i64)..(r.y as i64) { of_shutters[t] = true; }
    }
    for t in nt {
        chart_of[t] = -1;
        guard parent[t] >= 0 else { continue; }
        let r = find(parent, t as i32) as i64;
        if root_chart[r] < 0 {
            assert(chart_count < MAX_CHARTS);
            root_chart[r] = chart_count as i32;
            let u, w = plane_axes(normal[r]);
            charts[chart_count] = Chart { u, w, float2 { 1e30, 1e30 }, float2_0, int2 { 0, 0 }, int2 { 0, 0 } };
            high.push(float2 { -1e30, -1e30 });
            world_lo.push(float3 { 1e30, 1e30, 1e30 });
            world_hi.push(float3 { -1e30, -1e30, -1e30 });
            own.push(of_shutters[t]);
            chart_count++;
        }
        let k = root_chart[r] as i64;
        chart_of[t] = k as i32;
        let ch .= charts[k];
        for j in 3 {
            let p = verts[indices[3 * t + j] as i64].pos;
            world_lo[k] = float3 { min(world_lo[k].x, p.x), min(world_lo[k].y, p.y), min(world_lo[k].z, p.z) };
            world_hi[k] = float3 { max(world_hi[k].x, p.x), max(world_hi[k].y, p.y), max(world_hi[k].z, p.z) };
            let q = float2 { dot(p, ch.u), dot(p, ch.v) };
            ch.low = float2 { min(ch.low.x, q.x), min(ch.low.y, q.y) };
            high[k] = float2 { max(high[k].x, q.x), max(high[k].y, q.y) };
        }
    }
    // Each chart's size: a texel on its low edge and one past its high one.
    var shelves: Shelf[>..] = [];
    for k in chart_count {
        let ch .= charts[k];
        let span = high[k] - ch.low;
        let most = if !own[k] && near_shutters(world_lo[k], world_hi[k], NEAR_SHUTTERS * metre) { SHUTTER_TEXEL } else { TEXEL };
        ch.texel = float2 { clamp(span.x / ACROSS, FINEST * metre, most * metre), clamp(span.y / ACROSS, FINEST * metre, most * metre) };
        var nx = ceil(span.x / ch.texel.x) as i64 + 1;
        var ny = ceil(span.y / ch.texel.y) as i64 + 1;
        while nx * ny > MAX_CHART {
            ch.texel = ch.texel * 1.25;
            nx = ceil(span.x / ch.texel.x) as i64 + 1;
            ny = ceil(span.y / ch.texel.y) as i64 + 1;
        }
        ch.size = int2 { nx as i32, ny as i32 };
        shelves.push(Shelf { ch.size.y, ch.size.x, k as i32 });
    }
    // Laid in rows, the tallest first; the two 1s first in the first row.
    sort(shelves) { a, b => a.h > b.h || (a.h == b.h && a.w > b.w) };
    var x = 2;
    var y = 0;
    var row_h = 1;
    for s in shelves {
        if x + s.w > WIDTH {
            y += row_h;
            x = 0;
            row_h = 0;
        }
        charts[s.chart as i64].at = int2 { x as i32, y as i32 };
        x += s.w as i64;
        row_h = max(row_h, s.h as i64);
    }
    rows = y + row_h;
    assert(rows <= MAX_ROWS);
    // The vertices, copied once for each chart they are in.
    var head:      i32[>..] = [];
    var node_next: i32[>..] = [];
    var node_key:  i32[>..] = [];
    var node_at:   i32[>..] = [];
    for v in nv { head.push(-1); }
    let white = float2 { 1.0 / (WIDTH as f32), 0.5 / (rows as f32) };
    for t in nt {
        let k = chart_of[t];
        for j in 3 {
            let v = indices[3 * t + j] as i64;
            var n = head[v];
            while n >= 0 && node_key[n as i64] != k { n = node_next[n as i64]; }
            if n < 0 {
                n = node_key.len as i32;
                node_key.push(k);
                node_at.push(out.len as i32);
                node_next.push(head[v]);
                head[v] = n;
                var place = white;
                var box = float2 { 0.0, 1.0 };
                if k >= 0 {
                    let ch = charts[k as i64];
                    let f = texel_at(ch, verts[v].pos);
                    place = float2 { ((ch.at.x as f32) + f.x + 0.5) / (WIDTH as f32), ((ch.at.y as f32) + f.y + 0.5) / (rows as f32) };
                    let last = ch.at + ch.size - int2 { 1, 1 };
                    box = float2 { (ch.at.x as f32) + (ch.at.y as f32) * (WIDTH as f32), (last.x as f32) + (last.y as f32) * (WIDTH as f32) };
                }
                out.push(room_vertex(verts[v], place, box));
            }
            out_indices.push(node_at[n as i64] as u32);
        }
    }
}

// The nearest point of the triangle a, b, c to p (all on the plane), as its weights.
fn nearest_weights(p: float2, a: float2, b: float2, c: float2) -> float3 {
    let ab = b - a;
    let ac = c - a;
    let ap = p - a;
    let d1 = dot(ab, ap);
    let d2 = dot(ac, ap);
    if d1 <= 0.0 && d2 <= 0.0 { return float3 { 1.0, 0.0, 0.0 }; }
    let bp = p - b;
    let d3 = dot(ab, bp);
    let d4 = dot(ac, bp);
    if d3 >= 0.0 && d4 <= d3 { return float3 { 0.0, 1.0, 0.0 }; }
    let vc = d1 * d4 - d3 * d2;
    if vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0 {
        let w = d1 / (d1 - d3);
        return float3 { 1.0 - w, w, 0.0 };
    }
    let cp = p - c;
    let d5 = dot(ab, cp);
    let d6 = dot(ac, cp);
    if d6 >= 0.0 && d5 <= d6 { return float3 { 0.0, 0.0, 1.0 }; }
    let vb = d5 * d2 - d1 * d6;
    if vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0 {
        let w = d2 / (d2 - d6);
        return float3 { 1.0 - w, 0.0, w };
    }
    let va = d3 * d6 - d5 * d4;
    if va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0 {
        let w = (d4 - d3) / ((d4 - d3) + (d5 - d6));
        return float3 { 0.0, 1.0 - w, w };
    }
    let den = 1.0 / (va + vb + vc);
    let v = vb * den;
    let w = vc * den;
    return float3 { 1.0 - v - w, v, w };
}

// The shade baked into the atlas (atlas, WIDTH × rows) for the charts lay_out made of the
// same mesh: each texel the shade at the nearest point of its chart's triangles, the
// texels no tap reaches 1. With the glazed case's patina on (patina_wanted) `pair` is filled
// with the atlas as RG8, the patina in g; else it is left empty.
fn bake(c: Planes&, verts: mesh::Vertex[>..]&, indices: u32[>..]&, patina: float4[5], pair: u8[>..]&) {
    for i in WIDTH * rows { atlas[i] = 255; }
    if suite_on { make_suite(c.corners.y / c.shell.w); }
    let nt = indices.len / 3;
    // The triangles of each chart, by a count and a fill.
    var first: i32[>..] = [];
    for k in chart_count + 1 { first.push(0); }
    for t in nt { if chart_of[t] >= 0 { first[chart_of[t] as i64 + 1] += 1; } }
    for k in chart_count { first[k + 1] += first[k]; }
    var fill: i32[>..] = [];
    for k in chart_count { fill.push(first[k]); }
    var tris: i32[>..] = [];
    for t in nt { tris.push(0); }
    for t in nt {
        let k = chart_of[t];
        guard k >= 0 else { continue; }
        tris[fill[k as i64] as i64] = t as i32;
        fill[k as i64] += 1;
    }
    var grid = CaseGrid { .. };
    let patina_on = patina_wanted(patina);
    if patina_on {
        for i in WIDTH * rows { pair.append([255, 0]); }
        make_case_grid(grid, verts, indices, max(patina[0].y, patina[4].y) * c.shell.w);
    }
    for k in chart_count {
        let ch = charts[k];
        let w = ch.size.x as i64;
        let h = ch.size.y as i64;
        let of_case = patina_on && first[k] < first[k + 1] && is_case_wood(verts[indices[3 * tris[first[k] as i64] as i64] as i64].mat);
        for i in w * h {
            best[i] = 1e30;
            nearest[i] = -1;
        }
        // Each texel's nearest triangle among those within a texel of it.
        for i in (first[k] as i64)..(first[k + 1] as i64) {
            let t = tris[i] as i64;
            var q: float2[3] = [float2_0; 3];
            for j in 3 {
                let p = verts[indices[3 * t + j] as i64].pos;
                q[j] = texel_at(ch, p);
            }
            let x0 = max(ceil(min(q[0].x, min(q[1].x, q[2].x)) - 1.0) as i64, 0);
            let x1 = min(floor(max(q[0].x, max(q[1].x, q[2].x)) + 1.0) as i64, w - 1);
            let y0 = max(ceil(min(q[0].y, min(q[1].y, q[2].y)) - 1.0) as i64, 0);
            let y1 = min(floor(max(q[0].y, max(q[1].y, q[2].y)) + 1.0) as i64, h - 1);
            for y in y0..y1 + 1 {
                for x in x0..x1 + 1 {
                    let p = float2 { x as f32, y as f32 };
                    let b = nearest_weights(p, q[0], q[1], q[2]);
                    let d = p - (q[0] * b.x + q[1] * b.y + q[2] * b.z);
                    let dd = dot(d, d);
                    let at = y * w + x;
                    if dd < best[at] {
                        best[at] = dd;
                        nearest[at] = t as i32;
                    }
                }
            }
        }
        if of_case { edge_distance(ch, w, h, c.shell.w); }
        // The shade at that point, with the normal the GPU interpolates there.
        for y in h {
            for x in w {
                let t = nearest[y * w + x] as i64;
                guard t >= 0 else { continue; }
                let va = verts[indices[3 * t] as i64];
                let vb = verts[indices[3 * t + 1] as i64];
                let vc = verts[indices[3 * t + 2] as i64];
                let qa = texel_at(ch, va.pos);
                let qb = texel_at(ch, vb.pos);
                let qc = texel_at(ch, vc.pos);
                let b = nearest_weights(float2 { x as f32, y as f32 }, qa, qb, qc);
                let p = va.pos * b.x + vb.pos * b.y + vc.pos * b.z;
                let n = normalize(va.normal * b.x + vb.normal * b.y + vc.normal * b.z);
                let v = shade(c, p, n);
                let at = (ch.at.y as i64 + y) * WIDTH + ch.at.x as i64 + x;
                atlas[at] = (clamp(v, 0.0, 1.0) * 255.0 + 0.5) as u8;
                if of_case {
                    let place = CasePlace { p, n, va.uv * b.x + vb.uv * b.y + vc.uv * b.z, va.ao * b.x + vb.ao * b.y + vc.ao * b.z,
                                            va.mat, inner[y * w + x] };
                    pair[2 * at + 1] = patina_at(grid, patina, c.shell.w, place);
                }
            }
        }
        fill_gaps(ch, w, h, pair);
    }
    if patina_on { for i in WIDTH * rows { pair[2 * i] = atlas[i]; } }
}

// A chart's texels no triangle lies within a texel of (where its outline leaves its box
// short), each its neighbour's, so a pixel's middle past a triangle's edge, held inside the
// box, reads the nearest edge's shade.
fn fill_gaps(ch: Chart&, w: i64, h: i64, pair: u8[>..]&) {
    let x0 = ch.at.x as i64;
    let y0 = ch.at.y as i64;
    var open = false;
    for i in w * h { if nearest[i] < 0 { open = true; } }
    while open {
        open = false;
        for y in h {
            for x in w {
                guard nearest[y * w + x] < 0 else { continue; }
                var from = -1;
                if x > 0 && nearest[y * w + x - 1] >= 0 { from = y * w + x - 1; }
                else if y > 0 && nearest[(y - 1) * w + x] >= 0 { from = (y - 1) * w + x; }
                if from < 0 {
                    open = true;
                    continue;
                }
                nearest[y * w + x] = nearest[from];
                copy_texel((y0 + y) * WIDTH + x0 + x, (y0 + from / w) * WIDTH + x0 + from % w, pair);
            }
        }
        for k in w * h {
            let y = h - 1 - k / w;
            let x = w - 1 - k % w;
            guard nearest[y * w + x] < 0 else { continue; }
            var from = -1;
            if x < w - 1 && nearest[y * w + x + 1] >= 0 { from = y * w + x + 1; }
            else if y < h - 1 && nearest[(y + 1) * w + x] >= 0 { from = (y + 1) * w + x; }
            guard from >= 0 else { continue; }
            nearest[y * w + x] = nearest[from];
            copy_texel((y0 + y) * WIDTH + x0 + x, (y0 + from / w) * WIDTH + x0 + from % w, pair);
        }
    }
}

// A texel copied from another, its patina too when there is one.
fn copy_texel(to: i64, from: i64, pair: u8[>..]&) {
    atlas[to] = atlas[from];
    if pair.len > 0 { pair[2 * to + 1] = pair[2 * from + 1]; }
}

// --- The glazed case's patina (task 159) ---------------------------------------------------
//
// The second byte of the case's texels: what ROOM_FRAG's mahogany multiplies its albedo by, as
// 128 + 64 log2 of it; 0 (everywhere else, and everywhere with the patina off) leaves it as it
// is. Old wax and grime in its recesses, by how deep each point lies in one: the share of its
// sky (cosine-weighted) the case's own wood hides within the reach; each piece's stain a shade
// of its own; soft blotches 10 to 30 cm across. render3d::case_patina's knobs; the second
// pass's (render3d::case_frame, case_stain, case_grime) after patina_at's first.

// Whether a vertex's material is the glazed case's wood (room_shell::GLAZED_OWN's bands).
fn is_case_wood(mat: f32) -> bool {
    let own = mat - surfaces::MAT_OAK;
    return own > 0.9005 && own < 0.925;
}

// The case's triangles in a grid of cells a reach wide, for what lies near a point.
root struct CaseGrid {
    corners: float3[>..] = [],   // three a triangle
    normals: float3[>..] = [],   // its plane's, the way its vertices' normals face
    lows:    float3[>..] = [],
    highs:   float3[>..] = [],
    first:   i32[>..]    = [],   // each cell's first entry in tris, the next cell's its end
    tris:    i32[>..]    = [],
    seen:    i32[>..]    = [],   // the point a triangle was last counted for
    origin:  float3      = float3_0,
    cell:    f32         = 1.0,
    size:    int3        = int3 { 0, 0, 0 },
    point:   i32         = 0,
    // The case's own frame: out of its front and along the wall (world axes), its back's
    // and its middle's place on them, its foot's height (world units).
    out:    float3 = float3_0,
    along:  float3 = float3_0,
    back:   f32    = 0.0,
    middle: f32    = 0.0,
    foot:   f32    = 0.0,
}

// A texel of the case's wood as patina_at takes it: its place, normal, map place (world
// units), the vertices' occlusion, material, and how far in from its face's edge (metres).
struct CasePlace { p: float3, n: float3, uv: float2, ao: f32, mat: f32, edge: f32 }

// Whether any of the patina's knobs (patina_at's) is on, and the atlas takes its second byte.
fn patina_wanted(k: float4[5]) -> bool {
    return k[0].x > 0.0 || k[0].z > 0.0 || k[0].w > 0.0 || k[1].y > 0.0 || k[2].x != 0.0 || k[2].y != 0.0 || k[2].z > 0.0
           || k[3].x > 0.0 || k[3].y != 0.0 || k[3].z > 0.0 || k[4].x > 0.0 || k[4].z > 0.0;
}

fn cell_of(g: CaseGrid&, p: float3) -> int3 {
    let q = (p - g.origin) / g.cell;
    return int3 { clamp(floor(q.x) as i32, 0, g.size.x - 1), clamp(floor(q.y) as i32, 0, g.size.y - 1),
                  clamp(floor(q.z) as i32, 0, g.size.z - 1) };
}
fn cell_index(g: CaseGrid&, c: int3) -> i64 {
    let z: i64 = c.z;
    return (z * g.size.y + c.y) * g.size.x + c.x;
}

fn make_case_grid(g: CaseGrid&, verts: mesh::Vertex[>..]&, indices: u32[>..]&, reach: f32) {
    var lo = float3 { 1e30, 1e30, 1e30 };
    var hi = float3 { -1e30, -1e30, -1e30 };
    for t in indices.len / 3 {
        let a = verts[indices[3 * t] as i64];
        guard is_case_wood(a.mat) else { continue; }
        let b = verts[indices[3 * t + 1] as i64];
        let c = verts[indices[3 * t + 2] as i64];
        var n = cross(b.pos - a.pos, c.pos - a.pos);
        guard length(n) > 1e-12 else { continue; }
        n = normalize(n);
        if dot(n, a.normal + b.normal + c.normal) < 0.0 { n = -n; }
        g.corners.append([a.pos, b.pos, c.pos]);
        g.normals.push(n);
        let tl = float3 { min(a.pos.x, min(b.pos.x, c.pos.x)), min(a.pos.y, min(b.pos.y, c.pos.y)), min(a.pos.z, min(b.pos.z, c.pos.z)) };
        let th = float3 { max(a.pos.x, max(b.pos.x, c.pos.x)), max(a.pos.y, max(b.pos.y, c.pos.y)), max(a.pos.z, max(b.pos.z, c.pos.z)) };
        g.lows.push(tl);
        g.highs.push(th);
        lo = float3 { min(lo.x, tl.x), min(lo.y, tl.y), min(lo.z, tl.z) };
        hi = float3 { max(hi.x, th.x), max(hi.y, th.y), max(hi.z, th.z) };
        g.seen.push(-1);
    }
    guard g.normals.len > 0 else { return; }
    // Its front the way most of its faces look; its back the wall's side of it.
    var facing = float3_0;
    for t in g.normals.len {
        let a = g.corners[3 * t];
        facing += g.normals[t] * length(cross(g.corners[3 * t + 1] - a, g.corners[3 * t + 2] - a));
    }
    g.out = if abs(facing.x) > abs(facing.z) { float3 { sign(facing.x), 0.0, 0.0 } } else { float3 { 0.0, 0.0, sign(facing.z) } };
    g.along = float3 { abs(g.out.z), 0.0, abs(g.out.x) };
    g.back = min(dot(lo, g.out), dot(hi, g.out));
    g.middle = 0.5 * (dot(lo, g.along) + dot(hi, g.along));
    g.foot = lo.y;
    g.cell = reach;
    g.origin = lo;
    g.size = int3 { (floor((hi.x - lo.x) / reach) as i32) + 1, (floor((hi.y - lo.y) / reach) as i32) + 1,
                    (floor((hi.z - lo.z) / reach) as i32) + 1 };
    let sx: i64 = g.size.x;
    let cells = sx * g.size.y * g.size.z;
    for i in cells + 1 { g.first.push(0); }
    for pass in 2 {
        for t in g.normals.len {
            let c0 = cell_of(g, g.lows[t]);
            let c1 = cell_of(g, g.highs[t]);
            for z in c0.z..c1.z + 1 {
                for y in c0.y..c1.y + 1 {
                    for x in c0.x..c1.x + 1 {
                        let i = cell_index(g, int3 { x, y, z });
                        if pass == 0 { g.first[i + 1] += 1; }
                        else {
                            g.tris[g.first[i] as i64] = t as i32;
                            g.first[i] += 1;
                        }
                    }
                }
            }
        }
        if pass == 0 {
            for i in cells { g.first[i + 1] += g.first[i]; }
            for i in g.first[cells] as i64 { g.tris.push(0); }
        }
    }
    // The fill moved each cell's start to the next's: back one cell.
    var i = cells;
    while i > 0 {
        g.first[i] = g.first[i - 1];
        i--;
    }
    g.first[0] = 0;
}

// The polygon in p (n of it) clipped to the half space where dot(x, m) >= d.
fn clip_to(p: float3[12]&, n: i64, m: float3, d: f32) -> i64 {
    var out: float3[12] = [float3_0; 12];
    var k = 0;
    for i in n {
        let a = p[i];
        let b = p[(i + 1) % n];
        let da = dot(a, m) - d;
        let db = dot(b, m) - d;
        if da >= 0.0 && k < 12 {
            out[k] = a;
            k++;
        }
        if (da >= 0.0) != (db >= 0.0) && k < 12 {
            out[k] = a + (b - a) * (da / (da - db));
            k++;
        }
    }
    for i in k { p[i] = out[i]; }
    return k;
}

// The share of the sky (cosine-weighted) the case's wood within r (at most the grid's cell)
// of p hides from it (normal n): each triangle p stands before, cut to the box the reach
// spans round p and to what stands over p's plane, its form factor; summed, at most 1.
fn case_hides(g: CaseGrid&, p: float3, n: float3, r: f32) -> f32 {
    let eps = 0.02 * r;
    g.point++;
    let c0 = cell_of(g, p - float3 { r, r, r });
    let c1 = cell_of(g, p + float3 { r, r, r });
    var sum: f32 = 0.0;
    for z in c0.z..c1.z + 1 {
        for y in c0.y..c1.y + 1 {
            for x in c0.x..c1.x + 1 {
                let i = cell_index(g, int3 { x, y, z });
                for e in (g.first[i] as i64)..(g.first[i + 1] as i64) {
                    let t = g.tris[e] as i64;
                    guard g.seen[t] != g.point else { continue; }
                    g.seen[t] = g.point;
                    let lo = g.lows[t];
                    let hi = g.highs[t];
                    guard lo.x < p.x + r && hi.x > p.x - r && lo.y < p.y + r && hi.y > p.y - r && lo.z < p.z + r && hi.z > p.z - r
                    else { continue; }
                    let a = g.corners[3 * t];
                    guard dot(g.normals[t], p - a) > eps else { continue; }
                    var poly: float3[12] = [float3_0; 12];
                    poly[0] = a - p;
                    poly[1] = g.corners[3 * t + 1] - p;
                    poly[2] = g.corners[3 * t + 2] - p;
                    var k = clip_to(poly, 3, n, eps);
                    k = clip_to(poly, k, float3 { 1.0, 0.0, 0.0 }, -r);
                    k = clip_to(poly, k, float3 { -1.0, 0.0, 0.0 }, -r);
                    k = clip_to(poly, k, float3 { 0.0, 1.0, 0.0 }, -r);
                    k = clip_to(poly, k, float3 { 0.0, -1.0, 0.0 }, -r);
                    k = clip_to(poly, k, float3 { 0.0, 0.0, 1.0 }, -r);
                    k = clip_to(poly, k, float3 { 0.0, 0.0, -1.0 }, -r);
                    guard k >= 3 else { continue; }
                    var s: f32 = 0.0;
                    for j in k { s += edge_hides(normalize(poly[j]), normalize(poly[(j + 1) % k]), n); }
                    sum += abs(s) / (2.0 * PI);
                }
            }
        }
    }
    return min(sum, 1.0);
}

// How far in from its edge (metres, m a metre) each texel of chart ch (w × h) lies on its face:
// 0 on the texels no triangle covers and past the chart's box, a chamfer's two passes in.
fn edge_distance(ch: Chart&, w: i64, h: i64, m: f32) {
    let tx = ch.texel.x / m;
    let ty = ch.texel.y / m;
    let td = sqrt(tx * tx + ty * ty);
    for i in w * h { inner[i] = if best[i] <= 0.25 { 1e9 } else { 0.0 }; }
    for y in h {
        for x in w {
            let i = y * w + x;
            var d = inner[i];
            d = min(d, (if x > 0 { inner[i - 1] } else { 0.0 }) + tx);
            d = min(d, (if y > 0 { inner[i - w] } else { 0.0 }) + ty);
            d = min(d, (if x > 0 && y > 0 { inner[i - w - 1] } else { 0.0 }) + td);
            d = min(d, (if x < w - 1 && y > 0 { inner[i - w + 1] } else { 0.0 }) + td);
            inner[i] = d;
        }
    }
    var k = w * h;
    while k > 0 {
        k--;
        let x = k % w;
        let y = k / w;
        var d = inner[k];
        d = min(d, (if x < w - 1 { inner[k + 1] } else { 0.0 }) + tx);
        d = min(d, (if y < h - 1 { inner[k + w] } else { 0.0 }) + ty);
        d = min(d, (if x < w - 1 && y < h - 1 { inner[k + w + 1] } else { 0.0 }) + td);
        d = min(d, (if x > 0 && y < h - 1 { inner[k + w - 1] } else { 0.0 }) + td);
        inner[k] = d;
    }
}

// Smooth value noise over q (one cell a unit), 0 to 1.
fn value_noise(q: float3, seed: i64) -> f32 {
    let f = float3 { floor(q.x), floor(q.y), floor(q.z) };
    let u = q - f;
    let s = u * u * (float3 { 3.0, 3.0, 3.0 } - u * 2.0);
    let x = f.x as i64;
    let y = f.y as i64;
    let z = f.z as i64;
    var v: f32[8] = [0.0; 8];
    for i in 8 {
        let cx = x + (i & 1);
        let cy = y + ((i >> 1) & 1);
        let cz = z + ((i >> 2) & 1);
        v[i] = surfaces::hash(cx + 1009 * cy + 1018081 * cz, seed);
    }
    let x00 = v[0] + (v[1] - v[0]) * s.x;
    let x10 = v[2] + (v[3] - v[2]) * s.x;
    let x01 = v[4] + (v[5] - v[4]) * s.x;
    let x11 = v[6] + (v[7] - v[6]) * s.x;
    let y0 = x00 + (x10 - x00) * s.y;
    let y1 = x01 + (x11 - x01) * s.y;
    return y0 + (y1 - y0) * s.z;
}

// Smooth value noise in the plane, 0 to 1.
fn value_noise2(q: float2, seed: i64) -> f32 { value_noise(float3 { q.x, q.y, 0.5 }, seed) }

// The case's patina at a texel (world units, m a metre), as its second byte. patinas[0]: x how
// far the deepest recess darkens it (0 to 1), y the reach the recesses are measured in (metres),
// z the blotches' and w each piece's stain (stops either way); patinas[1]: x the share of the
// sky hidden that darkens it fully, y how much lighter (stops) a broad face's middle is, rubbed,
// z how far in from its edge (metres) it is that light, from 3 cm. The second pass's: [2] the
// frame's tone (render3d::case_frame), [3] the stain by board (case_stain), [4] the grime
// (case_grime).
fn patina_at(g: CaseGrid&, patinas: float4[5], m: f32, at: CasePlace) -> u8 {
    let patina = patinas[0];
    let shape = patinas[1];
    let p = at.p;
    let n = at.n;
    var stops: f32 = 0.0;
    if patina.x > 0.0 {
        let hidden = case_hides(g, p, n, patina.y * m);
        stops += log2(max(1.0 - patina.x * step_up(0.0, shape.x, hidden), 0.05));
    }
    if shape.y > 0.0 { stops += shape.y * step_up(0.03, shape.z, at.edge); }
    if patina.z > 0.0 {
        // Two octaves, about 30 and 12 cm.
        let q = p / m;
        let b = 0.65 * value_noise(q / 0.3, 11) + 0.35 * value_noise(q / 0.12, 12);
        stops += patina.z * 2.0 * (step_up(0.25, 0.75, b) - 0.5);
    }
    // The piece's own random in its band (room_shell::GLAZED_TONE).
    let figured = at.mat - surfaces::MAT_OAK > 0.9115;
    let own = at.mat - surfaces::MAT_OAK;
    let tone = clamp((own - (if figured { 0.912 } else { 0.901 })) / 0.010, 0.0, 1.0);
    if patina.w > 0.0 { stops += patina.w * 2.0 * (tone - 0.5); }
    stops += second_pass(g, patinas, m, at, figured, tone);
    return (clamp(128.0 + 64.0 * stops, 1.0, 255.0) + 0.5) as u8;
}

// The second pass's stops at a texel (task 159): the frame and the drawers lifted toward the
// doors' fields, the lower doors' dark ring round their fields eased, each board's own stain
// and blotches in its own map (so they change at the joins), the frieze lighter, and grime in
// bands along the inside corners of the cornice, the waist and the pilasters' sunk panels.
fn second_pass(g: CaseGrid&, patinas: float4[5], m: f32, at: CasePlace, figured: bool, tone: f32) -> f32 {
    let frame = patinas[2];
    let stain = patinas[3];
    let grime = patinas[4];
    // Metres: out from its back, up from its foot, along the wall from its middle.
    let out = (dot(at.p, g.out) - g.back) / m;
    let up = (at.p.y - g.foot) / m;
    let side = abs(dot(at.p, g.along) - g.middle) / m;
    let facing = dot(at.n, g.out);
    let inside = out < room_shell::GLAZED_SHELF + 0.005 && up > room_shell::DOORS_LOW && up < room_shell::FRIEZE_LOW
                 && side < 0.5 * room_shell::GLAZED_WIDTH - room_shell::GLAZED_UPPER_IN - room_shell::GLAZED_SIDE + 0.002;
    let drawers = figured && up > room_shell::BASE_DRAWERS.x && up < room_shell::BASE_DRAWERS.y;
    var stops: f32 = 0.0;
    // (The frieze and the cornice sit at image 4's level already.)
    if !figured && !inside && up < room_shell::FRIEZE_LOW - 0.001 { stops += frame.x; }
    if drawers { stops += frame.y; }
    // The lower doors' ring round their fields: ROOM_FRAG's mahogany_age darkens a cove by its
    // occlusion (mix(1, 0.5, 0.8 cove)); frame.z of that taken back.
    let ring = !figured && up > room_shell::BASE_DOORS.x + 0.05 && up < room_shell::BASE_DOORS.y - 0.05 && out > 0.389
               && out < room_shell::BASE_FRONT - 0.0004 && facing > 0.3;
    if ring && frame.z > 0.0 {
        let cove = 1.0 - step_up(0.6, 1.0, at.ao);
        stops -= frame.z * log2(1.0 - 0.4 * cove);
    }
    if !inside {
        // Each board's stain: its own random, and a slow drift along it read in its own map.
        let q = at.uv / m;
        if stain.x > 0.0 {
            let drift = value_noise2(q / 0.7, 21);
            stops += stain.x * 2.0 * (0.65 * tone + 0.35 * step_up(0.2, 0.8, drift) - 0.5);
        }
        // Blotches, warped and drawn out along the grain (the frame's map's y, the turned
        // leaves' x), in two sizes: lighter and darker.
        if stain.z > 0.0 {
            let g2 = if figured { float2 { q.y, q.x } } else { q };
            let warp = float2 { value_noise2(g2 / 0.25, 23), value_noise2(g2 / 0.25 + float2 { 5.2, 1.3 }, 24) } - float2 { 0.5, 0.5 };
            let r = g2 + warp * 0.12;
            let b = 0.6 * value_noise2(float2 { r.x / 0.14, r.y / 0.34 }, 25) + 0.4 * value_noise2(float2 { r.x / 0.06, r.y / 0.13 }, 26);
            stops += stain.z * (step_up(0.5, 0.72, b) - 0.6 * (1.0 - step_up(0.22, 0.42, b)));
        }
        let frieze = up > room_shell::FRIEZE_LOW && up < room_shell::CORNICE_LOW && facing > 0.7;
        if frieze { stops += stain.y; }
    }
    // Grime in bands along the inside corners: where the wood within the band's width hides
    // a share of its sky; the cornice and frieze, the waist round the drawers, the pilasters'.
    if grime.x > 0.0 || grime.z > 0.0 {
        let top = up > room_shell::FRIEZE_LOW - 0.03;
        let waist = up > room_shell::BASE_DOORS.y - 0.01 && up < room_shell::BASE_TOP + 0.01;
        let shaft = side > 0.62 && ((out > room_shell::BASE_FRONT + 0.0003 && up > 0.17 && up < 0.8)
                    || (out > room_shell::GLAZED_UPPER_D + 0.0003 && out < room_shell::GLAZED_UPPER_D + 0.02
                        && up > room_shell::BASE_TOP + 0.06 && up < room_shell::FRIEZE_LOW - 0.03));
        let k = if top || waist { grime.x } else if shaft { grime.z } else { 0.0 };
        if k > 0.0 && !inside {
            let hidden = case_hides(g, at.p, at.n, grime.y * m);
            var dirt = step_up(0.04, 0.3, hidden);
            // The pilasters' sunk panels' floors, 4.8 mm under their faces, half as dark all over.
            let face = if up < room_shell::BASE_TOP { room_shell::BASE_FRONT } else { room_shell::GLAZED_UPPER_D };
            if shaft && facing > 0.9 && out < face + room_shell::PILASTER_PROUD - 0.004 && out > face + 0.004 { dirt = max(dirt, 0.5); }
            stops += log2(max(1.0 - 0.8 * k * dirt, 0.05));
        }
    }
    return stops;
}
