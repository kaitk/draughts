// The doors' lever furniture (task 135): after the user's concept "Antique Brass Handle on
// Manor Door" for its design and the door specification's section 06 for its sizes (both
// local, not in git). A long escutcheon (Langschild) with arched ends and shoulder scallops,
// a raised outer rim stepped down to its field, a stepped round boss, a lever whose neck
// turns from the boss to the horizontal, two collars and a pear-shaped grip ending in a bead
// and a finial, domed screws at the ends, and a bit-key keyhole through an oval surround
// into a dark cavity, all in the window hardware's metal (WINDOW_HARDWARE, its wear in the
// fraction). What only shades is a relief map (handle_relief, in the stove's atlas): the
// palmettes at both ends, the rim's inner bead, the screws' slots, the surround's bead.
//
// Millimetres in the handle's own frame: x to the right seen from the room (the way the
// lever points), y up, z out of the door's face; the escutcheon's middle at the origin.
namespace room_shell;
import std;
import vec;
import math;

// The escutcheon: half its width and length, its ends' arch (radius, and its straight sides
// below the round), the round scallops cut into the full width's corners under the arches.
let PLATE_W:   f32 = 19.0;
let PLATE_L:   f32 = 125.0;
let ARCH_R:    f32 = 14.0;
let ARCH_SIDE: f32 = 6.0;
let NOTCH_R:   f32 = 5.0;
let NOTCH_SEGS = 6;
let ARCH_SEGS = 10;
// The rim's profile from the outline inward (inset, height over the door's face): the edge
// rising into a half-round bead, its crest 0.85 over the field, a cove down to the field. The
// field runs in under the cove from FIELD_IN, so the two meet with no crack.
let PLATE_RIM: float2[9] = [float2 { 0.0, 0.0 }, float2 { 0.0, 1.3 }, float2 { 0.2, 2.15 }, float2 { 0.6, 2.65 },
                            float2 { 1.1, 2.85 }, float2 { 1.6, 2.65 }, float2 { 1.95, 2.25 }, float2 { 2.15, 2.05 },
                            float2 { 2.5, 2.0 }];
// Each rim point's wear (room_shell::WEAR_SPAN's -1 to 1): the bead's crest rubbed bright, the
// cove dark.
let RIM_WEAR: f32[9] = [0.0, 0.0, 0.2, 0.55, 0.8, 0.55, -0.2, -0.6, -0.4];
let FIELD_Z:  f32    = 2.0;
let FIELD_IN: f32    = 2.3;
// The spindle and the keyhole's middle up the escutcheon (78 mm apart, the specification's).
let SPINDLE_Y: f32 = 30.0;
let KEYHOLE_Y: f32 = -48.0;
// The keyhole's oval surround (half its width and height) and its profile (inset, height over
// the field); the keyhole: its round's radius and middle over the oval's, the slot below it
// from its top to its foot and its half widths there.
let OVAL = float2 { 11.0, 17.5 };
let OVAL_SEGS = 48;
let OVAL_RIM: float2[4] = [float2 { 0.0, 0.0 }, float2 { 0.0, 0.35 }, float2 { 0.5, 0.95 }, float2 { 1.4, 1.0 }];
let KEY_ROUND = float2 { 3.8, 5.2 };
let KEY_SLOT = float4 { 3.0, -9.0, 1.6, 2.6 };
// The screws: the end ones' places and heads (radius), the surround's.
let END_SCREW_Y:  f32 = 114.0;
let END_SCREW_R:  f32 = 3.5;
let OVAL_SCREW_X: f32 = 7.6;
let OVAL_SCREW_R: f32 = 2.0;
// The boss (radius, height over the field), 34 across in three clear steps: a wide ring
// rounded over, a riser to a second ring, another to a third, a cove up to the neck.
let BOSS: float2[17] = [float2 { 17.0, 0.0 }, float2 { 17.0, 1.2 }, float2 { 16.6, 2.0 }, float2 { 15.6, 2.4 },
                        float2 { 14.6, 2.5 }, float2 { 14.3, 2.9 }, float2 { 14.3, 4.4 }, float2 { 13.9, 5.1 },
                        float2 { 12.8, 5.4 }, float2 { 11.9, 5.5 }, float2 { 11.6, 5.9 }, float2 { 11.6, 7.0 },
                        float2 { 11.1, 7.6 }, float2 { 10.0, 7.9 }, float2 { 8.9, 8.4 }, float2 { 7.8, 9.6 },
                        float2 { 6.9, 11.0 }];
// The lever: its axis LEVER_OUT before the door's face, its neck turned to it on a bend of
// LEVER_BEND; then (x from the spindle, radius) to the finial's tip: two collars, the grip
// swelling to 22 mm, a bead, the finial. The grip's section is LEVER_OVAL as deep as high.
let LEVER_OUT:  f32 = 50.0;
let LEVER_BEND: f32 = 22.0;
let LEVER_OVAL: f32 = 0.88;
let LEVER: float2[33] = [float2 { 22.0, 6.6 }, float2 { 25.4, 6.6 }, float2 { 26.0, 7.3 }, float2 { 26.6, 7.85 },
                         float2 { 27.4, 8.0 }, float2 { 28.2, 7.85 }, float2 { 28.8, 7.3 }, float2 { 29.5, 6.5 },
                         float2 { 30.2, 6.5 }, float2 { 30.9, 7.3 }, float2 { 31.5, 7.85 }, float2 { 32.3, 8.0 },
                         float2 { 33.1, 7.85 }, float2 { 33.7, 7.3 }, float2 { 34.4, 6.5 }, float2 { 38.0, 6.3 }, float2 { 50.0, 7.0 }, float2 { 64.0, 8.5 },
                         float2 { 78.0, 10.5 }, float2 { 90.0, 11.9 }, float2 { 99.0, 11.8 }, float2 { 106.0, 10.2 },
                         float2 { 111.0, 6.4 }, float2 { 112.8, 5.2 }, float2 { 113.8, 6.1 }, float2 { 115.2, 6.3 },
                         float2 { 116.6, 6.0 }, float2 { 117.4, 4.6 }, float2 { 118.5, 4.15 }, float2 { 119.6, 3.9 },
                         float2 { 120.5, 3.0 }, float2 { 121.0, 1.8 }, float2 { 121.3, 0.0 }];
let LEVER_SIDES = 14;

// The relief map in the stove's atlas (stove_relief.goose): from its row STOVE_HANDLE_ROW, two
// blocks of HANDLE_COLS by HANDLE_ROWS side by side, the upper half's (y from HANDLE_TOP down)
// and the lower's (from HANDLE_SPLIT down), each HANDLE_SPAN high and HANDLE_HALF_X either
// side of the middle; slopes to HANDLE_SLOPE full scale, the height to HANDLE_RELIEF_H, which
// rubs the brass HANDLE_RUB in its wear's units (raised brighter, hollows darker). A
// vertex on the map carries x and y (mm) past HANDLE_UV0 in its uv, its x along the room's
// tangent (ROOM_FRAG's (-n.z, 0, n.x)), so the shader turns the normal the map's way.
let HANDLE_COLS = 128;
let HANDLE_ROWS = 512;
let HANDLE_UV0:      f32 = 1000.0;
let HANDLE_HALF_X:   f32 = 19.5;
let HANDLE_TOP:      f32 = 127.0;
let HANDLE_SPLIT:    f32 = 2.0;
let HANDLE_SPAN:     f32 = 129.0;
let HANDLE_SLOPE:    f32 = 2.0;
let HANDLE_RELIEF_H: f32 = 1.0;
let HANDLE_RUB:      f32 = 0.8;
// The export's picture of it (tools/blender_export.goose): one block over the whole length.
let HANDLE_EXPORT_ROWS = 1024;
let HANDLE_EXPORT_SPAN: f32 = 256.0;

// Where the handle is: the door's builder, the escutcheon's middle on the door's face (metres
// in b), b's s for the handle's +x, the uv's sign for its +x, and the material's fraction
// base (the window hardware's, or the curtains' brass without the box window).
struct HandleFrame { b: surfaces::Builder, c: float3, side: f32, usgn: f32 }

fn handle_mat(wear: f32) -> f32 {
    if box_window_on { WINDOW_HARDWARE + WEAR_SPAN * clamp(wear, -1.0, 1.0) } else { surfaces::MAT_BRASS }
}

fn handle_vertex(verts: mesh::Vertex[>..]&, f: HandleFrame, p: float3, n: float3, ao: f32, wear: f32, mapped: bool) {
    let k = m();
    let q = float3 { f.c.x + f.side * p.x * 0.001, f.c.y + p.y * 0.001, f.c.z + p.z * 0.001 } * k;
    let uv = if mapped { float2 { HANDLE_UV0 + f.usgn * p.x, HANDLE_UV0 + p.y } } else { float2_0 };
    verts.push(mesh::Vertex { surfaces::world(f.b, q.x, q.y, q.z), surfaces::world_normal(f.b, float3 { f.side * n.x, n.y, n.z }),
                              uv, ao, handle_mat(wear) });
}

fn quad_indices(indices: u32[>..]&, a: u32, b: u32, c: u32, d: u32) { indices.append([a, b, c, a, c, d]); }

// The field's rows along its long side (y, mm): the oval's, where the field goes round the
// keyhole's surround (oval[i] its index).
fn plate_rows(rows: f32[..48]&, oval: i32[..48]&) {
    let half = OVAL_SEGS / 2;
    for i in half + 1 {
        let a: f32 = -0.5 * PI + PI * i / half;
        rows.push(KEYHOLE_Y + OVAL.y * sin(a));
        oval.push(i as i32);
    }
}

// The outline's right side at inset d, from the foot's tip to the top's: (x, y, the outward
// normal), and for each point its oval row (-1 if none).
fn plate_side(d: f32, rows: const f32[:], oval: const i32[:], out: float4[..96]&, rows_of: i32[..96]&) {
    var end: float4[..24] = [];
    let ys = PLATE_L - ARCH_R - ARCH_SIDE;
    let c = float2 { PLATE_W, ys };
    let r = NOTCH_R + d;
    let a0 = atan2(-sqrt(r * r - d * d), -d);
    for k in NOTCH_SEGS + 1 {
        let a = a0 + (-PI - a0) * k / NOTCH_SEGS;
        let p = c + float2 { cos(a), sin(a) } * r;
        let o = normalize(c - p);
        end.push(float4 { p.x, p.y, o.x, o.y });
    }
    let ra = ARCH_R - d;
    for k in ARCH_SEGS + 1 {
        let a: f32 = 0.5 * PI * k / ARCH_SEGS;
        end.push(float4 { ra * cos(a), ys + ARCH_SIDE + ra * sin(a), cos(a), sin(a) });
    }
    for i in end.len {
        let e = end[end.len - 1 - i];
        out.push(float4 { e.x, -e.y, e.z, -e.w });
        rows_of.push(-1);
    }
    let yn = end[0].y;
    out.push(float4 { PLATE_W - d, -yn, 1.0, 0.0 });
    rows_of.push(-1);
    for y, i in rows {
        out.push(float4 { PLATE_W - d, y, 1.0, 0.0 });
        rows_of.push(oval[i]);
    }
    out.push(float4 { PLATE_W - d, yn, 1.0, 0.0 });
    rows_of.push(-1);
    for e in end {
        out.push(e);
        rows_of.push(-1);
    }
}

// A profile's normals (in its own plane: x inward, y up) at its points, smoothed as the
// mouldings' are: each segment's ends.
fn profile_normals(prof: const float2[:], na: float2[..16]&, nc: float2[..16]&) {
    var flat: float3[..16] = [float3_0];
    for i in 1..prof.len {
        let t = prof[i] - prof[i - 1];
        flat.push(if length(t) > 0.000001 { normalize(float3 { -t.y, t.x, 0.0 }) } else { float3_0 });
    }
    for i in 1..prof.len {
        let n = flat[i];
        let a = if i > 1 { surfaces::smooth_normal(n, flat[i - 1]) } else { n };
        let c = if i + 1 < prof.len { surfaces::smooth_normal(n, flat[i + 1]) } else { n };
        na.push(float2 { a.x, a.y });
        nc.push(float2 { c.x, c.y });
    }
}

// One ring of the rim: the outline's points at a profile point of normal n (inward, up), its
// height and wear, on the right side (sx 1) or mirrored to the left.
fn rim_ring(verts: mesh::Vertex[>..]&, f: HandleFrame, pts: const float4[:], n: float2, h: f32, wear: f32, sx: f32) {
    for q in pts {
        let nrm = float3 { q.z * -n.x * sx, q.w * -n.x, n.y };
        handle_vertex(verts, f, float3 { q.x * sx, q.y, h }, nrm, 1.0, wear, true);
    }
}

// The escutcheon: its rim round the outline, both halves, and its field round the oval's
// footprint.
fn plate(verts: mesh::Vertex[>..]&, indices: u32[>..]&, f: HandleFrame) {
    var rows: f32[..48] = [];
    var oval: i32[..48] = [];
    plate_rows(rows, oval);
    var na: float2[..16] = [];
    var nc: float2[..16] = [];
    profile_normals(PLATE_RIM[..], na, nc);
    var none:      f32[..48] = [];
    var none_oval: i32[..48] = [];
    for i in 1..PLATE_RIM.len {
        let a = PLATE_RIM[i - 1];
        let c = PLATE_RIM[i];
        guard length(c - a) > 0.000001 else { continue; }
        var sa: float4[..96] = [];
        var sc: float4[..96] = [];
        var ra: i32[..96]    = [];
        var rc: i32[..96]    = [];
        plate_side(a.x, none[..], none_oval[..], sa, ra);
        plate_side(c.x, none[..], none_oval[..], sc, rc);
        for sx in SIDES {
            let base = verts.len as u32;
            rim_ring(verts, f, sa[..], na[i - 1], a.y, RIM_WEAR[i - 1], sx);
            rim_ring(verts, f, sc[..], nc[i - 1], c.y, RIM_WEAR[i], sx);
            let ring = sa.len as u32;
            for j in sa.len - 1 {
                let j0 = base + j as u32;
                quad_indices(indices, j0, j0 + 1, j0 + ring + 1, j0 + ring);
            }
        }
    }
    // The field: strips across between the sides, round the oval's footprint.
    var inner:      float4[..96] = [];
    var inner_rows: i32[..96]    = [];
    plate_side(FIELD_IN, rows[..], oval[..], inner, inner_rows);
    let up = float3 { 0.0, 0.0, 1.0 };
    for j in inner.len - 1 {
        let p = inner[j];
        let q = inner[j + 1];
        let op = inner_rows[j];
        let oq = inner_rows[j + 1];
        let base = verts.len as u32;
        if op >= 0 && oq >= 0 {
            let half = OVAL_SEGS / 2;
            let ap: f32 = -0.5 * PI + PI * op / half;
            let aq: f32 = -0.5 * PI + PI * oq / half;
            let xp = OVAL.x * cos(ap);
            let xq = OVAL.x * cos(aq);
            for sx in SIDES {
                let b0 = verts.len as u32;
                handle_vertex(verts, f, float3 { sx * xp, p.y, FIELD_Z }, up, 1.0, 0.0, true);
                handle_vertex(verts, f, float3 { sx * p.x, p.y, FIELD_Z }, up, 1.0, 0.0, true);
                handle_vertex(verts, f, float3 { sx * q.x, q.y, FIELD_Z }, up, 1.0, 0.0, true);
                handle_vertex(verts, f, float3 { sx * xq, q.y, FIELD_Z }, up, 1.0, 0.0, true);
                quad_indices(indices, b0, b0 + 1, b0 + 2, b0 + 3);
            }
        } else {
            handle_vertex(verts, f, float3 { -p.x, p.y, FIELD_Z }, up, 1.0, 0.0, true);
            handle_vertex(verts, f, float3 { p.x, p.y, FIELD_Z }, up, 1.0, 0.0, true);
            handle_vertex(verts, f, float3 { q.x, q.y, FIELD_Z }, up, 1.0, 0.0, true);
            handle_vertex(verts, f, float3 { -q.x, q.y, FIELD_Z }, up, 1.0, 0.0, true);
            quad_indices(indices, base, base + 1, base + 2, base + 3);
        }
    }
}

// Whether a point (mm from the oval's middle) is in the keyhole: its round, or its slot
// widening to its foot.
fn in_keyhole(p: float2) -> bool {
    if length(p - float2 { 0.0, KEY_ROUND.y }) <= KEY_ROUND.x { return true; }
    guard p.y <= KEY_SLOT.x && p.y >= KEY_SLOT.y else { return false; }
    let t = (KEY_SLOT.x - p.y) / (KEY_SLOT.x - KEY_SLOT.y);
    return abs(p.x) <= KEY_SLOT.z + (KEY_SLOT.w - KEY_SLOT.z) * t;
}

// How far the keyhole's outline is from the oval's middle along d: the farthest inside point
// in 0.02 mm steps.
fn keyhole_reach(d: float2) -> f32 {
    var r: f32 = 0.0;
    for i in 600 {
        let t: f32 = 0.02 * i;
        if in_keyhole(d * t) { r = t; }
    }
    return r;
}

// A profile (radius or inset, height; mm) turned round the axis toward the room at c,
// `sides` round, each point's wear; on the relief map or not.
fn handle_turn(verts: mesh::Vertex[>..]&, indices: u32[>..]&, f: HandleFrame, c: float3, prof: const float2[:], sides: i64,
               wears: const f32[:], mapped: bool) {
    var flat: float3[..24] = [float3_0];
    for i in 1..prof.len {
        let t = prof[i] - prof[i - 1];
        flat.push(if length(t) > 0.000001 { normalize(float3 { t.y, -t.x, 0.0 }) } else { float3_0 });
    }
    for i in 1..prof.len {
        let n = flat[i];
        guard length_sq(n) > 0.0 else { continue; }
        let na = if i > 1 { surfaces::smooth_normal(n, flat[i - 1]) } else { n };
        let nc = if i + 1 < prof.len { surfaces::smooth_normal(n, flat[i + 1]) } else { n };
        let ends: float2[2] = [prof[i - 1], prof[i]];
        let ns:   float3[2] = [na, nc];
        let base = verts.len as u32;
        for e in 2 {
            for s in sides + 1 {
                let a: f32 = TAU * s / sides;
                let out = float3 { cos(a), sin(a), 0.0 };
                handle_vertex(verts, f, c + out * ends[e].x + float3 { 0.0, 0.0, ends[e].y }, out * ns[e].x + float3 { 0.0, 0.0, ns[e].y },
                              1.0, wears[i - 1 + e], mapped);
            }
        }
        let ring = (sides + 1) as u32;
        for s in sides {
            let s0 = base + s as u32;
            quad_indices(indices, s0, s0 + 1, s0 + ring + 1, s0 + ring);
        }
    }
}

// A domed screw's head of radius r on a face at c.
fn handle_screw(verts: mesh::Vertex[>..]&, indices: u32[>..]&, f: HandleFrame, c: float3, r: f32) {
    let prof: float2[6] = [float2 { r, -0.2 }, float2 { r, 0.1 * r }, float2 { 0.9 * r, 0.38 * r }, float2 { 0.7 * r, 0.58 * r },
                           float2 { 0.38 * r, 0.7 * r }, float2 { 0.0, 0.74 * r }];
    let wears: f32[6] = [0.0, 0.3, 0.5, 0.7, 0.8, 0.8];
    handle_turn(verts, indices, f, c, prof[..], if r > 2.5 { 14 } else { 10 }, wears[..], true);
}

// The keyhole's surround: the oval's rim up from the field, its top round the keyhole, the
// keyhole's bevelled lip and its walls down to a dark floor just before the door's face.
fn keyhole(verts: mesh::Vertex[>..]&, indices: u32[>..]&, f: HandleFrame) {
    let c = float2 { 0.0, KEYHOLE_Y };
    let n = OVAL_SEGS;
    let ring = (n + 1) as u32;
    var na: float2[..16] = [];
    var nc: float2[..16] = [];
    profile_normals(OVAL_RIM[..], na, nc);
    let wears: f32[4] = [0.0, 0.0, 0.4, 0.1];
    for i in 1..OVAL_RIM.len {
        let ps: float2[2] = [OVAL_RIM[i - 1], OVAL_RIM[i]];
        let ns: float2[2] = [na[i - 1], nc[i - 1]];
        let base = verts.len as u32;
        for e in 2 {
            for k in n + 1 {
                let a: f32 = -0.5 * PI + TAU * k / n;
                let ax = OVAL - float2 { ps[e].x, ps[e].x };
                let p = c + float2 { ax.x * cos(a), ax.y * sin(a) };
                let o = normalize(float2 { cos(a) / OVAL.x, sin(a) / OVAL.y });
                handle_vertex(verts, f, float3 { p.x, p.y, FIELD_Z + ps[e].y }, float3 { o.x * -ns[e].x, o.y * -ns[e].x, ns[e].y }, 1.0,
                              wears[i - 1 + e], true);
            }
        }
        for k in n {
            let k0 = base + k as u32;
            quad_indices(indices, k0, k0 + 1, k0 + ring + 1, k0 + ring);
        }
    }
    // The top, from the rim's last ring in to the keyhole's lip, each oval point to the
    // keyhole's outline along the same direction from the middle.
    let top = FIELD_Z + OVAL_RIM[OVAL_RIM.len - 1].y;
    let lip: f32 = 0.35;
    let inset = OVAL_RIM[OVAL_RIM.len - 1].x;
    var hole:   float2[..64] = [];
    var hole_n: float2[..64] = [];
    for k in n + 1 {
        let a: f32 = -0.5 * PI + TAU * k / n;
        let d = normalize(float2 { (OVAL.x - inset) * cos(a), (OVAL.y - inset) * sin(a) });
        hole.push(d * keyhole_reach(d));
    }
    for k in n + 1 {
        let prev = hole[if k == 0 { n - 1 } else { k - 1 }];
        let next = hole[if k == n { 1 } else { k + 1 }];
        let t = next - prev;
        hole_n.push(if length(t) > 0.000001 { normalize(float2 { t.y, -t.x }) } else { float2 { 0.0, 1.0 } });
    }
    let up = float3 { 0.0, 0.0, 1.0 };
    let base = verts.len as u32;
    for k in n + 1 {
        let a: f32 = -0.5 * PI + TAU * k / n;
        let p = c + float2 { (OVAL.x - inset) * cos(a), (OVAL.y - inset) * sin(a) };
        handle_vertex(verts, f, float3 { p.x, p.y, top }, up, 1.0, 0.0, true);
    }
    for k in n + 1 {
        let p = c + hole[k] + hole_n[k] * lip;
        handle_vertex(verts, f, float3 { p.x, p.y, top }, up, 1.0, 0.0, true);
    }
    for k in n {
        let k0 = base + k as u32;
        quad_indices(indices, k0, k0 + 1, k0 + ring + 1, k0 + ring);
    }
    // The lip, bevelled in; the walls, the brass darkening down them; the floor.
    let rings: float4[3] = [float4 { lip, top, 1.0, 0.0 }, float4 { 0.0, top - 0.35, 0.7, -0.3 }, float4 { 0.0, 0.2, 0.03, -1.0 }];
    for r in 2 {
        let base = verts.len as u32;
        for e in 2 {
            let at = rings[r + e];
            for k in n + 1 {
                let p = c + hole[k] + hole_n[k] * at.x;
                let bevel = if r == 0 { 0.7 } else { 0.0 };
                let nn = normalize(float3 { -hole_n[k].x, -hole_n[k].y, bevel });
                handle_vertex(verts, f, float3 { p.x, p.y, at.y }, nn, at.z, at.w, true);
            }
        }
        for k in n {
            let k0 = base + k as u32;
            quad_indices(indices, k0, k0 + 1, k0 + ring + 1, k0 + ring);
        }
    }
    let floor_base = verts.len as u32;
    handle_vertex(verts, f, float3 { c.x, c.y, 0.2 }, up, 0.03, -1.0, true);
    for k in n + 1 {
        let p = c + hole[k];
        handle_vertex(verts, f, float3 { p.x, p.y, 0.2 }, up, 0.03, -1.0, true);
    }
    for k in n { indices.append([floor_base, floor_base + 1 + k as u32, floor_base + 2 + k as u32]); }
    for sx in SIDES { handle_screw(verts, indices, f, float3 { sx * OVAL_SCREW_X, KEYHOLE_Y, top }, OVAL_SCREW_R); }
}

// The lever swept along its axis: up out of the boss, round the bend, along to the finial;
// each section a soft oval (round on the neck), its normals tilted by how the radius changes,
// the grip worn by the hand (its top and front most, its convex rings more, its necks less).
fn lever(verts: mesh::Vertex[>..]&, indices: u32[>..]&, f: HandleFrame) {
    var at:  float2[..48] = [];
    var dir: float2[..48] = [];
    var rad: f32[..48]    = [];
    let z0 = FIELD_Z + 6.0;
    let zb = LEVER_OUT - LEVER_BEND;
    let neck: float2[3] = [float2 { z0, 7.3 }, float2 { z0 + 4.0, 7.0 }, float2 { zb, 6.8 }];
    for q in neck {
        at.push(float2 { 0.0, q.x });
        dir.push(float2 { 0.0, 1.0 });
        rad.push(q.y);
    }
    let bend = 4;
    for i in 1..bend {
        let a: f32 = 0.5 * PI * i / bend;
        at.push(float2 { LEVER_BEND * (1.0 - cos(a)), zb + LEVER_BEND * sin(a) });
        dir.push(float2 { sin(a), cos(a) });
        rad.push(6.8 - 0.2 * i / bend);
    }
    for q in LEVER {
        at.push(float2 { q.x, LEVER_OUT });
        dir.push(float2 { 1.0, 0.0 });
        rad.push(q.y);
    }
    var along: f32[..48] = [0.0];
    for i in 1..at.len { along.push(along[i - 1] + length(at[i] - at[i - 1])); }
    let n = LEVER_SIDES;
    let ring = (n + 1) as u32;
    let base = verts.len as u32;
    for i in at.len {
        let lo = if i > 0 { i - 1 } else { i };
        let hi = if i + 1 < at.len { i + 1 } else { i };
        let slope = if along[hi] > along[lo] { (rad[hi] - rad[lo]) / (along[hi] - along[lo]) } else { 0.0 };
        let bulge = if i > 0 && i + 1 < at.len { rad[i] - 0.5 * (rad[i - 1] + rad[i + 1]) } else { 0.0 };
        let grip = clamp((at[i].x - 34.0) / 8.0, 0.0, 1.0);
        let oval = 1.0 - (1.0 - LEVER_OVAL) * grip;
        let t = float3 { dir[i].x, 0.0, dir[i].y };
        let side = float3 { dir[i].y, 0.0, -dir[i].x };
        let c = float3 { at[i].x, SPINDLE_Y, at[i].y };
        for s in n + 1 {
            let a: f32 = TAU * s / n;
            let off = float3 { 0.0, sin(a) * rad[i], 0.0 } + side * (cos(a) * rad[i] * oval);
            let ne = normalize(float3 { 0.0, sin(a), 0.0 } + side * (cos(a) / oval));
            let nrm = normalize(ne - t * slope);
            // The hand's rub: the top and the front (toward the room) most.
            let hand = 0.6 + 0.4 * max(sin(a), 0.0) + 0.3 * max(-cos(a), 0.0) * dir[i].x;
            let wear = grip * hand * (0.45 + 2.0 * bulge) + (1.0 - grip) * (0.2 + 1.5 * bulge);
            handle_vertex(verts, f, c + off, nrm, 1.0, wear, false);
        }
    }
    for i in at.len - 1 {
        let r0 = base + (i * ring) as u32;
        for s in n {
            let s0 = r0 + s as u32;
            quad_indices(indices, s0, s0 + 1, s0 + ring + 1, s0 + ring);
        }
    }
}

// The handle on the door with builder b, the spindle at (s, y) metres on the face at z, the
// lever pointing to b's -s (the right seen from the room on the right leaf).
fn door_handle(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, spindle: float3) {
    let side: f32 = -1.0;
    let nw = surfaces::world_normal(b, float3 { 0.0, 0.0, 1.0 });
    let xw = surfaces::world_normal(b, float3 { side, 0.0, 0.0 });
    let usgn: f32 = if xw.x * -nw.z + xw.z * nw.x >= 0.0 { 1.0 } else { -1.0 };
    let f = HandleFrame { b, float3 { spindle.x, spindle.y - SPINDLE_Y * 0.001, spindle.z }, side, usgn };
    plate(verts, indices, f);
    keyhole(verts, indices, f);
    for sy in SIDES { handle_screw(verts, indices, f, float3 { 0.0, sy * END_SCREW_Y, FIELD_Z }, END_SCREW_R); }
    var wears: f32[..24] = [];
    for i in BOSS.len {
        let bulge = if i > 0 && i + 1 < BOSS.len { BOSS[i].x - 0.5 * (BOSS[i - 1].x + BOSS[i + 1].x) } else { 0.0 };
        wears.push(0.15 + 1.5 * bulge);
    }
    handle_turn(verts, indices, f, float3 { 0.0, SPINDLE_Y, FIELD_Z - 0.2 }, BOSS[..], 20, wears[..], false);
    lever(verts, indices, f);
}

// The relief's height (mm over the face it is on) at (x, y) mm on the escutcheon.

fn handle_ease(a: f32, b: f32, x: f32) -> f32 { smoothstep(a, b, x) }

// A cast swelling's height (0 to 1) at q of its half width: round on top, meeting the face
// with no slope, so the relief reads cast rather than drawn round.
fn handle_swell(q: f32) -> f32 {
    let s = max(1.0 - q * q, 0.0);
    return s * s;
}

// How far p is from a leaf curving from a over c to b (a quadratic curve, mm), and where along
// it (0 to 1) the nearest point is.
fn handle_leaf_at(p: float2, a: float2, c: float2, b: float2) -> f32, f32 {
    var best: f32 = 1000.0;
    var at:   f32 = 0.0;
    var prev = a;
    for i in 1..17 {
        let t: f32 = i / 16.0;
        let q = a * ((1.0 - t) * (1.0 - t)) + c * (2.0 * t * (1.0 - t)) + b * (t * t);
        let ab = q - prev;
        let s = clamp(dot(p - prev, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
        let d = length(p - (prev + ab * s));
        if d < best {
            best = d;
            at = (i - 1 + s) / 16.0;
        }
        prev = q;
    }
    return best, at;
}

// The anthemion at an end (x across, y from its foot toward the end): a central spear; either
// side two leaves sweeping out from the foot, each ending in a scroll curled down and out; a
// collar across the foot, and under it a small drop with two curls, as a fleur-de-lis.
fn handle_palmette(x: f32, y: f32) -> f32 {
    var h: f32 = 0.0;
    let p = float2 { x, y };
    // The spear: widest a third up, drawn to a point.
    if y > 1.2 && y < 15.0 {
        let u = (y - 1.2) / 13.8;
        let half = if u < 0.33 { 2.1 * sqrt(u / 0.33) } else { 2.1 * (1.0 - (u - 0.33) / 0.67) };
        if half > 0.05 { h = max(h, (0.75 + 0.25 * (1.0 - u)) * handle_swell(x / half)); }
    }
    for side in SIDES {
        let s = float2 { side, 1.0 };
        // The leaves: from the foot (a) over c to the scroll's start (b), the scroll a ring of
        // radius r about o turning down and out from b.
        let leaves: float4[4] = [float4 { 0.9, 2.2, 3.2, 7.4 }, float4 { 6.0, 10.8, 0.0, 0.0 },
                                 float4 { 1.2, 1.6, 5.4, 3.4 }, float4 { 9.0, 6.4, 0.0, 0.0 }];
        for k in 2 {
            let a = float2 { leaves[2 * k].x, leaves[2 * k].y } * s;
            let c = float2 { leaves[2 * k].z, leaves[2 * k].w } * s;
            let b = float2 { leaves[2 * k + 1].x, leaves[2 * k + 1].y } * s;
            let d, t = handle_leaf_at(p, a, c, b);
            let half = 1.9 * sin(PI * min(0.15 + 0.85 * t, 1.0)) + 0.6;
            h = max(h, 0.7 * handle_swell(d / half));
            // The scroll: a ring curling from b outward and down, open toward the spear.
            let r: f32 = if k == 0 { 1.35 } else { 1.2 };
            let o = b + float2 { 0.55 * side, -1.1 } * r;
            let q = p - o;
            let ring = length(q);
            let inward = (q.x * -side + q.y * 0.4) / max(ring, 0.01);
            let open = handle_ease(0.55, 0.95, inward);
            h = max(h, 0.75 * handle_swell((ring - r) / 0.55) * (1.0 - open));
            h = max(h, 0.7 * handle_swell(ring / 0.6));
        }
    }
    // The collar across the foot.
    h = max(h, 0.8 * handle_swell(length(float2 { x / 3.0, (y - 0.6) / 0.85 })));
    // The drop under it, and its two curls.
    h = max(h, 0.7 * handle_swell(length(float2 { x / 1.0, (y + 2.2) / 2.0 })));
    for side in SIDES {
        let q = p - float2 { side * 1.9, -1.4 };
        h = max(h, 0.55 * handle_swell((length(q) - 0.9) / 0.4) * (1.0 - handle_ease(0.2, 0.8, q.y * 0.5 - q.x * side)));
    }
    return 0.95 * h;
}

// A slot across a screw's head at c, of radius r, turned by a (radians): its depth.
fn handle_slot(p: float2, c: float2, r: f32, a: f32) -> f32 {
    let q = p - c;
    let along = q.x * cos(a) + q.y * sin(a);
    let across = -q.x * sin(a) + q.y * cos(a);
    let w = 0.13 * r;
    guard abs(along) < 0.9 * r && abs(across) < w + 0.3 else { return 0.0; }
    let inside = clamp((w + 0.15 - abs(across)) / 0.3, 0.0, 1.0) * clamp((0.9 * r - abs(along)) / 0.3, 0.0, 1.0);
    return -0.18 * r * inside;
}

// The outline's distance inward (mm) at a point inside: to its quarter (x, y ≥ 0) as a fine
// polyline, by symmetry.
fn handle_inset(p: float2, outline: const float2[:]) -> f32 {
    let q = float2 { abs(p.x), abs(p.y) };
    var best: f32 = 1000.0;
    for i in 1..outline.len {
        let a = outline[i - 1];
        let ab = outline[i] - a;
        let t = clamp(dot(q - a, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
        best = min(best, length(q - (a + ab * t)));
    }
    return best;
}

fn handle_height(p: float2, outline: const float2[:]) -> f32 {
    var h: f32 = 0.0;
    // The rim's inner bead, the second line of the border, where the field is.
    if abs(p.x) > PLATE_W - 6.0 || abs(p.y) > PLATE_L - ARCH_R - ARCH_SIDE - NOTCH_R - 4.0 {
        let d = handle_inset(p, outline);
        h = max(h, 0.42 * handle_swell((d - 3.3) / 0.7));
    }
    let foot = PLATE_L - ARCH_R - ARCH_SIDE - NOTCH_R - 9.0;
    if abs(p.y) > foot - 6.0 { h = max(h, handle_palmette(p.x, abs(p.y) - foot)); }
    // The surround's bead, a little in from its edge.
    let o = p - float2 { 0.0, KEYHOLE_Y };
    let rho = length(float2 { o.x / OVAL.x, o.y / OVAL.y });
    if rho < 1.0 { h = max(h, 0.3 * handle_swell(((1.0 - rho) * OVAL.x - 2.4) / 0.55)); }
    h += handle_slot(p, float2 { 0.0, END_SCREW_Y }, END_SCREW_R, 0.6);
    h += handle_slot(p, float2 { 0.0, -END_SCREW_Y }, END_SCREW_R, -0.45);
    h += handle_slot(p, float2 { -OVAL_SCREW_X, KEYHOLE_Y }, OVAL_SCREW_R, 1.1);
    h += handle_slot(p, float2 { OVAL_SCREW_X, KEYHOLE_Y }, OVAL_SCREW_R, 0.25);
    return h;
}

// The outline's quarter (x, y ≥ 0) at inset 0, finely, for handle_inset.
fn handle_outline(out: float2[..256]&) {
    var rows:    f32[..48]    = [];
    var oval:    i32[..48]    = [];
    var side:    float4[..96] = [];
    var rows_of: i32[..96]    = [];
    plate_side(0.0, rows[..], oval[..], side, rows_of);
    out.push(float2 { PLATE_W, 0.0 });
    for q in side {
        guard q.y >= 0.0 else { continue; }
        out.push(float2 { q.x, q.y });
    }
}

// One block of the relief (cols by rows texels, RGBA8, `stride` texels a row, from px[at]):
// x across from -HANDLE_HALF_X, y down from y_top over `span` mm: the slopes along x and y
// (128 flat, HANDLE_SLOPE full scale) and the height (128 the face, HANDLE_RELIEF_H full).
fn handle_relief_block(px: u8[>..]&, at: i64, stride: i64, cols: i64, rows: i64, y_top: f32, span: f32) {
    var outline: float2[..256] = [];
    handle_outline(outline);
    let dx = 2.0 * HANDLE_HALF_X / cols;
    let dy = span / rows;
    var h: f32[>..] = [];
    h.resize(cols * rows, 0.0);
    for r in rows {
        for c in cols {
            let p = float2 { -HANDLE_HALF_X + (c + 0.5) * dx, y_top - (r + 0.5) * dy };
            h[r * cols + c] = handle_height(p, outline[..]);
        }
    }
    for r in rows {
        for c in cols {
            let l = h[r * cols + max(c - 1, 0)];
            let rr = h[r * cols + min(c + 1, cols - 1)];
            let u = h[max(r - 1, 0) * cols + c];
            let d = h[min(r + 1, rows - 1) * cols + c];
            let sx = (rr - l) / (2.0 * dx);
            let sy = (u - d) / (2.0 * dy);
            let i = at + 4 * (r * stride + c);
            px[i] = relief_byte(sx / HANDLE_SLOPE);
            px[i + 1] = relief_byte(sy / HANDLE_SLOPE);
            px[i + 2] = relief_byte(h[r * cols + c] / HANDLE_RELIEF_H);
            px[i + 3] = 255;
        }
    }
}
