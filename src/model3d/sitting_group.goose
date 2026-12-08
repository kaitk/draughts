// The library's sitting group on the far part of the hall wall (task 109 / build/notes/sitting-group/):
// one Rococo Revival suite matching the games table's two oval medallion chairs — settee A
// (1420 × 690 × 1010 mm), two armchairs A (670 × 720 × 1030 mm) facing the settee across the
// sofa table A (8-lobed serpentine oval, 980 × 680 × 690 mm). Built into the table's mesh
// only in the room (render3d::Gpu.chairs), standing on the bare parquet floor (FLOOR_Y).
// Sculpted back crests use MAT_CARVED reading the shared 1024² carving atlas
// (design/materials/suite_carving.png) baked by tools/materials/suite_carving.py; decorative
// antique-brass upholstery tacks use MAT_TACK.
namespace mesh;
import std;
import vec;
import math;

let MAT_CARVED: f32 = 8.0;
let MAT_TACK:   f32 = 9.0;

// Atlas cell rects in normalized 1024² UV (u0, v0, u1, v1), top-left origin matching PNG rows.
let CELL_SETTEE_CREST = float4 { 0.0, 0.0, 0.5, 0.25 };
let CELL_ARMCHAIR_CREST = float4 { 0.5, 0.0, 1.0, 0.25 };

// Baked half-crest relief grids (height_u8, sdf_u8): right half from centreline out, bottom up.
let SETTEE_CREST_COLS = 52;
let SETTEE_CREST_ROWS = 26;
let SETTEE_CREST_DATA = embed_file("../../design/materials/settee_crest.bin");

let ARMCHAIR_CREST_COLS = 38;
let ARMCHAIR_CREST_ROWS = 22;
let ARMCHAIR_CREST_DATA = embed_file("../../design/materials/armchair_crest.bin");

// Sitting group placement in library plan coordinates (metres).
let SUITE_SETTEE_PLAN = float2 { 7.76, 0.445 };     // back 0.10 m off hall wall, D 0.69 m
let SUITE_TABLE_PLAN = float2 { 7.76, 1.43 };       // 0.30 m off settee front (balanced spacing)
let SUITE_ARM_L_PLAN = float2 { 6.96, 2.04 };       // left of table, facing -52° toward table/settee
let SUITE_ARM_R_PLAN = float2 { 8.38, 2.26 };       // right front, facing -107° (17° in toward settee)
// The armchairs' facing in the plan (degrees from its x).
let SUITE_ARM_L_TURN: f32 = -52.0;
let SUITE_ARM_R_TURN: f32 = -107.0;

// The sitting group as boxes, each in its piece's own frame (across, along its front, up;
// metres; its right is (fwd.y, -fwd.x)) for the piece standing at `at` in the plan facing
// `fwd`: each armchair's and the settee's seat with its arms and its backrest, and the sofa
// table's top, which the light's bake meets (room_light::add_suite), and the table's
// X-stretcher, `solid` 0.3 as it is mostly open, which only the corners' shade takes
// (corner_map), with the rest.
struct SuiteBox { at: float2, fwd: float2, lo: float3, hi: float3, solid: f32 }
let SUITE_BOXES = 8;
fn suite_boxes() -> SuiteBox[SUITE_BOXES] {
    let a_l = radians(SUITE_ARM_L_TURN);
    let a_r = radians(SUITE_ARM_R_TURN);
    let l = float2 { cos(a_l), sin(a_l) };
    let r = float2 { cos(a_r), sin(a_r) };
    let ahead = float2 { 0.0, 1.0 };
    let seat_lo = float3 { -0.335, -0.30, 0.22 };
    let seat_hi = float3 { 0.335, 0.32, 0.63 };
    let back_lo = float3 { -0.30, -0.36, 0.37 };
    let back_hi = float3 { 0.30, -0.18, 1.03 };
    return [
        SuiteBox { SUITE_ARM_L_PLAN, l, seat_lo, seat_hi, 1.0 },
        SuiteBox { SUITE_ARM_L_PLAN, l, back_lo, back_hi, 1.0 },
        SuiteBox { SUITE_ARM_R_PLAN, r, seat_lo, seat_hi, 1.0 },
        SuiteBox { SUITE_ARM_R_PLAN, r, back_lo, back_hi, 1.0 },
        SuiteBox { SUITE_SETTEE_PLAN, ahead, float3 { -0.71, -0.28, 0.22 }, float3 { 0.71, 0.34, 0.63 }, 1.0 },
        SuiteBox { SUITE_SETTEE_PLAN, ahead, float3 { -0.68, -0.345, 0.37 }, float3 { 0.68, -0.16, 1.01 }, 1.0 },
        SuiteBox { SUITE_TABLE_PLAN, ahead, float3 { -0.49, -0.34, 0.60 }, float3 { 0.49, 0.34, 0.69 }, 1.0 },
        SuiteBox { SUITE_TABLE_PLAN, ahead, float3 { -0.38, -0.24, 0.12 }, float3 { 0.38, 0.24, 0.22 }, 0.3 },
    ];
}

// Builds the whole sitting group into `verts` and `indices` at `floor_y` (bare parquet),
// placed in the board's world frame from library plan coordinates via `along` and `into`
// (render3d::Gpu.room_frame) and `table_plan` (room_shell::LIBRARY.table).
fn sitting_group(verts: Vertex[>..]&, indices: u32[>..]&, floor_y: f32,
                 along: float2, into: float2, table_plan: float2) {
    // Settee facing +Y in plan (toward window wall).
    let settee_at = suite_place(SUITE_SETTEE_PLAN, float2 { 0.0, 1.0 }, along, into, table_plan);
    build_settee(verts, indices, settee_at, floor_y);

    // Two armchairs facing the table and settee: left chair swung out to the left, right chair angled in.
    let a_l = radians(SUITE_ARM_L_TURN);
    let arm_l_at = suite_place(SUITE_ARM_L_PLAN, float2 { cos(a_l), sin(a_l) }, along, into, table_plan);
    build_armchair(verts, indices, arm_l_at, floor_y, 0);

    let a_r = radians(SUITE_ARM_R_TURN);
    let arm_r_at = suite_place(SUITE_ARM_R_PLAN, float2 { cos(a_r), sin(a_r) }, along, into, table_plan);
    build_armchair(verts, indices, arm_r_at, floor_y, 1);

    // Sofa table centred between settee and armchairs, long axis along X (facing +Y).
    let table_at = suite_place(SUITE_TABLE_PLAN, float2 { 0.0, 1.0 }, along, into, table_plan);
    build_sofa_table(verts, indices, table_at, floor_y);
}

// Converts a plan position (metres) and plan forward unit vector into a chair placement
// float4 { world_x, world_z, sin_turn, cos_turn } as mesh::CHAIRS uses.
fn suite_place(plan_p: float2, plan_fwd: float2, along: float2, into: float2, table_plan: float2) -> float4 {
    let metre: f32 = CHAIR_MM * 1000.0;
    let rx = (table_plan.x - plan_p.x) * metre;
    let rz = (table_plan.y - plan_p.y) * metre;
    let wx = along.x * rx + into.x * rz;
    let wz = along.y * rx + into.y * rz;
    let fx = along.x * (-plan_fwd.x) + into.x * (-plan_fwd.y);
    let fz = along.y * (-plan_fwd.x) + into.y * (-plan_fwd.y);
    let fl = max(sqrt(fx * fx + fz * fz), 1e-6);
    return float4 { wx, wz, fx / fl, fz / fl };
}

// Transforms local millimetre vertices from `first` into world units at `at` and `floor_y`.
// MAT_CARVED vertices keep their normalized [0..1] atlas UVs; other materials scale by CHAIR_MM.
fn place_suite_piece(verts: Vertex[>..]&, indices: u32[>..]&, first: i64, first_index: i64, at: float4, floor_y: f32) {
    face_out(verts, indices, first_index);
    let s = at.z;
    let c = at.w;
    for i in first..verts.len {
        let v .= verts[i];
        let p = v.pos * CHAIR_MM;
        v.pos = float3 { at.x + c * p.x + s * p.z, floor_y + p.y, at.y - s * p.x + c * p.z };
        v.normal = float3 { c * v.normal.x + s * v.normal.z, v.normal.y, -s * v.normal.x + c * v.normal.z };
        if v.mat < 7.5 { v.uv = v.uv * CHAIR_MM; }
    }
}

// ---------------------------------------------------------------------------
// Shared sculptural helpers: wide cushions, brass tacks, crests, arms & legs
// ---------------------------------------------------------------------------

// A plump domed upholstery cushion over a closed outline `line`, collapsing toward a horizontal
// centre segment `[-seg_half..+seg_half]` at `mid_z` so wide settees dome without a peak.
// Uses summed face normals with ONE consistent orientation check near the crown (never flipping
// undercut rim normals) and surface arc-length UVs so the tapestry keeps its exact scale down
// every rolled edge. `facing` is +1 for upward/front, -1 for downward/rear.
fn wide_cushion(verts: Vertex[>..]&, indices: u32[>..]&, line: float4[..96]&,
                profile: const float3[:], mid_z: f32, seg_half: f32, facing: f32) {
    var rings: float3[..48] = [];
    let n_prof = profile.len;
    for i in n_prof - 1 {
        let a = profile[max(i - 1, 0)];
        let b = profile[i];
        let c = profile[i + 1];
        let d = profile[min(i + 2, n_prof - 1)];
        // Keep finer stepping on the rolled rim (i < 3) and lean stepping across the nearly-flat crown.
        let steps = if i < 3 { 2 } else { 1 };
        for s in steps {
            let t = s as f32 / steps;
            let q = catmull(float4 { a.x, a.y, a.z, 0.0 }, float4 { b.x, b.y, b.z, 0.0 },
                            float4 { c.x, c.y, c.z, 0.0 }, float4 { d.x, d.y, d.z, 0.0 }, t);
            rings.push(float3 { clamp(q.x, 0.0, 1.0), q.y, q.z });
        }
    }
    rings.push(profile[n_prof - 1]);

    let n = line.len + 1;
    let m = rings.len;
    let base = verts.len;

    for r in m {
        let rg = rings[r];
        for j in n {
            let idx = j % line.len;
            let q = line[idx];
            let o = outward(line, idx);
            let ax = clamp(q.x, -seg_half, seg_half);
            let px = ax + (q.x - ax) * rg.x + o.x * rg.y * rg.x;
            let pz = mid_z + (q.z - mid_z) * rg.x + o.y * rg.y * rg.x;
            verts.push(Vertex { float3 { px, rg.z, pz }, float3_0, float2_0, 1.0, MAT_SEAT });
        }
    }

    // Arc-length UVs unrolled from the centre segment outward, plus arc-length edge AO.
    for j in n {
        let idx = j % line.len;
        let q = line[idx];
        let o = outward(line, idx);
        let ax = clamp(q.x, -seg_half, seg_half);
        let dv = float2 { q.x - ax, q.z - mid_z };
        let dl = length(dv);
        let dir = if dl > 1e-4 { dv * (1.0 / dl) } else { o };

        var dist: f32 = 0.0;
        var k = m - 1;
        while k >= 0 {
            let v .= verts[base + k * n + j];
            if k < m - 1 { dist += length(v.pos - verts[base + (k + 1) * n + j].pos); }
            v.uv = float2 { ax, mid_z } + dir * dist;
            k -= 1;
        }

        k = 0;
        var from_edge: f32 = 0.0;
        while k < m {
            let v .= verts[base + k * n + j];
            if k > 0 { from_edge += length(v.pos - verts[base + (k - 1) * n + j].pos); }
            v.ao = CUSHION_EDGE_AO + (1.0 - CUSHION_EDGE_AO) * model3d::ease(0.0, CUSHION_EDGE_REACH, from_edge);
            k += 1;
        }
    }

    let first_index = indices.len;
    for r in m - 1 {
        for j in n - 1 {
            let a = (base + r * n + j) as u32;
            let b = a + n as u32;
            indices.append([a, a + 1, b + 1, a, b + 1, b]);
        }
    }

    // Summed face normals across all triangles, sharing the seam at j = 0 / n - 1.
    var i = first_index;
    while i < indices.len {
        let a = indices[i] as i64;
        let b = indices[i + 1] as i64;
        let c = indices[i + 2] as i64;
        let f = cross(verts[b].pos - verts[a].pos, verts[c].pos - verts[a].pos);
        verts[a].normal = verts[a].normal + f;
        verts[b].normal = verts[b].normal + f;
        verts[c].normal = verts[c].normal + f;
        i += 3;
    }
    for r in m {
        let s = base + r * n;
        let sum = verts[s].normal + verts[s + n - 1].normal;
        verts[s].normal = sum;
        verts[s + n - 1].normal = sum;
    }

    // One consistent orientation sign from the ring beside the crown, never flipping undercut edges.
    let side_sign: f32 = if verts[base + (m - 2) * n].normal.y * facing < 0.0 { -1.0 } else { 1.0 };
    for vi in base..verts.len {
        let v .= verts[vi];
        v.normal = if length(v.normal) > 1e-6 { normalize(v.normal) * side_sign } else { float3 { 0.0, facing, 0.0 } };
    }
    let m0 = base + (m - 1) * n;
    for j in n { verts[m0 + j].normal = float3 { 0.0, facing, 0.0 }; }
}

// Rotates a closed loop so its seam (index 0) sits at the bottom centre instead of the top
// crown, keeping wood-grain UVs seamless across the arched top rail beneath the crest.
fn rotate_closed_line(line: float4[..96]&) {
    let n = line.len;
    guard n >= 4 else { return; }
    let shift = n / 2;
    var tmp: float4[..96] = [];
    for k in n { tmp.push(line[(k + shift) % n]); }
    for k in n { line[k] = tmp[k]; }
}

// Mirrored 3D relief crest mesh built from a baked half-crest (height, sdf) grid
// (same marching-squares outline-clipping pipeline as stove_crest.goose), laid flat in
// the back's local plane (x across, y = depth forward, z = height up) before bend_suite_back.
// Front face uses MAT_CARVED with flat plane normal (atlas supplies full sculptural normal
// & cavity); side walls and back face use MAT_CHAIR.
struct SuiteCrestPt { at: float3, out: float2, sdf: f32 }

fn suite_crest_byte(data: const u8[:], cols: i64, rows: i64, i: i64, j: i64, k: i64) -> f32 {
    let ic = clamp(abs(i), 0, cols - 1);
    let jc = clamp(j, 0, rows - 1);
    return data[(jc * cols + ic) * 2 + k];
}

fn suite_crest_h(data: const u8[:], cols: i64, rows: i64, i: i64, j: i64, depth: f32) -> f32 {
    return suite_crest_byte(data, cols, rows, i, j, 0) / 255.0 * depth;
}

fn suite_crest_sdf(data: const u8[:], cols: i64, rows: i64, i: i64, j: i64) -> f32 {
    return (suite_crest_byte(data, cols, rows, i, j, 1) - 128.0) / 127.0;
}

fn suite_crest_pt(data: const u8[:], cols: i64, rows: i64, i: i64, j: i64,
                  step_x: f32, step_y: f32, depth: f32) -> SuiteCrestPt {
    let gx = suite_crest_sdf(data, cols, rows, i + 1, j) - suite_crest_sdf(data, cols, rows, i - 1, j);
    let gy = suite_crest_sdf(data, cols, rows, i, j + 1) - suite_crest_sdf(data, cols, rows, i, j - 1);
    let gl = max(sqrt(gx * gx + gy * gy), 1e-6);
    return SuiteCrestPt {
        float3 { i as f32 * step_x, j as f32 * step_y, suite_crest_h(data, cols, rows, i, j, depth) },
        float2 { -gx / gl, -gy / gl },
        suite_crest_sdf(data, cols, rows, i, j),
    };
}

fn suite_crest_lerp(a: SuiteCrestPt, b: SuiteCrestPt, t: f32) -> SuiteCrestPt {
    return SuiteCrestPt {
        a.at + (b.at - a.at) * t,
        normalize(a.out + (b.out - a.out) * t + float2 { 1e-6, 0.0 }),
        a.sdf + (b.sdf - a.sdf) * t,
    };
}

fn suite_crest_back_y(back_d: f32, sdf: f32) -> f32 {
    // Gently bevel the rear silhouette edge forward by up to 5.5 mm so the back reads as
    // hand-carved rounded wood instead of a flat 90-degree cutout.
    let edge = 1.0 - model3d::ease(0.0, 0.28, max(sdf, 0.0));
    return back_d + 5.5 * edge;
}

fn carved_crest_mesh(verts: Vertex[>..]&, indices: u32[>..]&,
                     data:   const u8[:], cols: i64, rows: i64,
                     half_w: f32, height: f32, depth: f32, back_d: f32, base_v: f32,
                     cell: float4) {
    guard data.len == cols * rows * 2 else { return; }
    let step_x = half_w / (cols - 1) as f32;
    let step_y = height / (rows - 1) as f32;
    let inset: f32 = 0.002;
    let u0 = cell.x + inset;
    let v0 = cell.y + inset;
    let u1 = cell.z - inset;
    let v1 = cell.w - inset;
    let sides: f32[2] = [1.0, -1.0];

    for sgn in sides {
        let flip = sgn < 0.0;
        for j in rows - 1 {
            for i in cols - 1 {
                let ci: i64[4] = [i, i + 1, i + 1, i];
                let cj: i64[4] = [j, j, j + 1, j + 1];
                var f: f32[4] = [0.0; 4];
                var any = false;
                for k in 4 {
                    f[k] = suite_crest_sdf(data, cols, rows, ci[k], cj[k]);
                    if f[k] > 0.0 { any = true; }
                }
                guard any else { continue; }
                var poly: SuiteCrestPt[..8] = [];
                var cut:  bool[..8]         = [];
                for k in 4 {
                    let k1 = (k + 1) % 4;
                    let a = suite_crest_pt(data, cols, rows, ci[k], cj[k], step_x, step_y, depth);
                    if f[k] > 0.0 { poly.push(a); cut.push(false); }
                    if (f[k] > 0.0) != (f[k1] > 0.0) {
                        let b = suite_crest_pt(data, cols, rows, ci[k1], cj[k1], step_x, step_y, depth);
                        poly.push(suite_crest_lerp(a, b, f[k] / (f[k] - f[k1])));
                        cut.push(true);
                    }
                }
                let base_f = verts.len as u32;
                for p in poly {
                    let tu = clamp(p.at.x / half_w, 0.0, 1.0);
                    let tv = clamp(p.at.y / height, 0.0, 1.0);
                    let u = u0 + (u1 - u0) * tu;
                    let v = v1 - (v1 - v0) * tv;
                    verts.push(Vertex {
                        float3 { sgn * p.at.x, back_d + 9.0 + p.at.z, base_v + p.at.y },
                        float3 { 0.0, 1.0, 0.0 },
                        float2 { u, v },
                        0.95,
                        MAT_CARVED,
                    });
                }
                for k in 1..poly.len - 1 {
                    let b = base_f + k as u32;
                    if flip { indices.append([base_f, b + 1, b]); } else { indices.append([base_f, b, b + 1]); }
                }
                let base_b = verts.len as u32;
                for p in poly {
                    let edge = 1.0 - model3d::ease(0.0, 0.28, max(p.sdf, 0.0));
                    let nb = normalize(float3 { sgn * p.out.x * 0.42 * edge, -1.0, p.out.y * 0.42 * edge });
                    verts.push(Vertex {
                        float3 { sgn * p.at.x, suite_crest_back_y(back_d, p.sdf), base_v + p.at.y },
                        nb,
                        float2 { sgn * p.at.x, p.at.y },
                        0.84,
                        MAT_CHAIR,
                    });
                }
                for k in 1..poly.len - 1 {
                    let b = base_b + k as u32;
                    if flip { indices.append([base_b, b, b + 1]); } else { indices.append([base_b, b + 1, b]); }
                }
                for k in poly.len {
                    let k1 = (k + 1) % poly.len;
                    guard cut[k] && cut[k1] else { continue; }
                    let a = poly[k];
                    let c = poly[k1];
                    let na = normalize(float3 { sgn * a.out.x, -0.18, a.out.y });
                    let nc = normalize(float3 { sgn * c.out.x, -0.18, c.out.y });
                    let by_a = suite_crest_back_y(back_d, a.sdf);
                    let by_c = suite_crest_back_y(back_d, c.sdf);
                    let w0 = verts.len as u32;
                    verts.push(Vertex { float3 { sgn * a.at.x, back_d + 9.0 + a.at.z, base_v + a.at.y }, na, float2 { a.at.x, a.at.y }, 0.86, MAT_CHAIR });
                    verts.push(Vertex { float3 { sgn * a.at.x, by_a, base_v + a.at.y }, na, float2 { a.at.x, 0.0 }, 0.72, MAT_CHAIR });
                    verts.push(Vertex { float3 { sgn * c.at.x, by_c, base_v + c.at.y }, nc, float2 { c.at.x, 0.0 }, 0.72, MAT_CHAIR });
                    verts.push(Vertex { float3 { sgn * c.at.x, back_d + 9.0 + c.at.z, base_v + c.at.y }, nc, float2 { c.at.x, c.at.y }, 0.86, MAT_CHAIR });
                    if flip { indices.append([w0, w0 + 2, w0 + 1, w0, w0 + 3, w0 + 2]); }
                    else { indices.append([w0, w0 + 1, w0 + 2, w0, w0 + 2, w0 + 3]); }
                }
            }
        }
    }
}

// Evaluates a point of a bent back mesh (u across, v up from waist, d forward) in local chair space.
fn suite_back_point(u: f32, v: f32, d: f32, y0: f32, z0: f32, lean_deg: f32, wrap_scale: f32, half_span: f32) -> float3 {
    let a = radians(lean_deg);
    let ca = cos(a);
    let sa = sin(a);
    let u_frac = u / max(half_span, 1.0);
    let wrap = wrap_scale * u_frac * u_frac;
    return float3 { u, y0 + v * ca + d * sa, z0 - v * sa + d * ca + wrap };
}

// Bends a flat back mesh (u = x, depth = y, v = z) by a smooth lean angle (deg) starting
// at (y0, z0) with gentle concave wrap forward at the ends.
fn bend_suite_back(verts: Vertex[>..]&, from: i64, y0: f32, z0: f32, lean_deg: f32, wrap_scale: f32, half_span: f32) {
    let a = radians(lean_deg);
    let ca = cos(a);
    let sa = sin(a);
    for i in from..verts.len {
        let v .= verts[i];
        let u = v.pos.x;
        let d = v.pos.y;
        let h = v.pos.z;
        let u_frac = u / max(half_span, 1.0);
        let dw_du = 2.0 * wrap_scale * u_frac / max(half_span, 1.0);
        v.pos = suite_back_point(u, h, d, y0, z0, lean_deg, wrap_scale, half_span);

        let nu = v.normal.x;
        let nd = v.normal.y;
        let nh = v.normal.z;
        let ny = nh * ca + nd * sa;
        let nz = -nh * sa + nd * ca;
        v.normal = normalize(float3 { nu - nz * dw_du, ny, nz });
    }
}

// A continuous swept S-curve show-wood arm facing with a sculpted 3D spiral scroll volute
// at the front of the rolled arm, sweeping smoothly down the front edge of the upholstered
// arm panel into the cabriole knee, front leg, and French scroll foot on a turned shoe pad.
// Also places decorative brass upholstery tacks along the inner arm-facing seam.
fn continuous_arm_leg(verts: Vertex[>..]&, indices: u32[>..]&, sx: f32,
                      arm_x: f32, knee_x: f32, arm_z: f32, knee_z: f32,
                      arm_y: f32, knee_y: f32, strong_s: bool, uv_off: float2) {
    // 1. Continuous S-curve show-wood arm stump -> cabriole knee -> slender ankle -> scroll foot.
    let mid_z = if strong_s { knee_z - 36.0 } else { knee_z - 22.0 };
    let stump_pts: float4[11] = [
        float4 { sx * (arm_x - 2.0), arm_y - 34.0, arm_z + 10.0, 15.0 },
        float4 { sx * (arm_x + 2.0), arm_y - 74.0, arm_z + 2.0, 17.5 },
        float4 { sx * (arm_x + 4.0), arm_y - 122.0, mid_z + 6.0, 19.5 },
        float4 { sx * (knee_x + 2.0), knee_y + 42.0, knee_z - 6.0, 23.0 },
        float4 { sx * (knee_x + 8.0), knee_y + 4.0, knee_z + 10.0, 26.5 },
        float4 { sx * (knee_x + 10.0), knee_y - 30.0, knee_z + 14.0, 25.0 },
        float4 { sx * (knee_x + 2.0), knee_y - 102.0, knee_z - 2.0, 18.5 },
        float4 { sx * (knee_x - 10.0), 148.0, knee_z - 28.0, 14.0 },
        float4 { sx * (knee_x - 12.0), 78.0, knee_z - 32.0, 12.5 },
        float4 { sx * (knee_x - 3.0), 30.0, knee_z - 12.0, 14.0 },
        float4 { sx * (knee_x + 7.0), 14.0, knee_z + 6.0, 13.0 },
    ];
    var curve: float4[..96] = [];
    smooth_open(curve, stump_pts[..], 3);
    var s: Spine = [];
    for k in curve.len {
        let w = curve[k].w;
        s.push(rib(curve[..], k, false, float3 { sx * 0.42, 0.0, 0.91 }, float2 { w * 0.90, w * 1.15 }, 0.72));
    }
    let from = verts.len;
    bar(verts, indices, s, MAT_CHAIR);
    under_seat(verts, from);
    shift_uv(verts, from, uv_off);

    // 2. Sculpted 3D spiral scroll volute centered on the front of the plump rolled arm bolster.
    // Sweeps continuously out of the top of the arm stump, arcs over the front scroll,
    // and curls neatly inward into a tight carved spiral eye with the plump upholstery
    // crowning symmetrically above and around both sides of the wood scroll.
    let vx = arm_x + 4.0;
    let vz = arm_z + 11.0;
    let vol_pts: float4[9] = [
        float4 { sx * (arm_x - 2.0), arm_y - 44.0, arm_z + 8.0, 14.5 },
        float4 { sx * (arm_x - 4.0), arm_y - 18.0, vz + 2.0, 14.0 },
        float4 { sx * (vx - 6.0), arm_y - 2.0, vz + 3.0, 13.5 },
        float4 { sx * (vx + 10.0), arm_y - 3.0, vz + 3.0, 13.0 },
        float4 { sx * (vx + 22.0), arm_y - 16.0, vz + 2.0, 12.0 },
        float4 { sx * (vx + 21.0), arm_y - 31.0, vz + 2.0, 11.0 },
        float4 { sx * (vx + 11.0), arm_y - 38.0, vz + 3.0, 10.0 },
        float4 { sx * (vx + 4.0), arm_y - 30.0, vz + 4.0, 9.5 },
        float4 { sx * (vx + 10.0), arm_y - 22.0, vz + 4.5, 9.0 },
    ];
    var vcurve: float4[..96] = [];
    smooth_open(vcurve, vol_pts[..], 3);
    var vs: Spine = [];
    for k in vcurve.len {
        let w = vcurve[k].w;
        vs.push(rib(vcurve[..], k, false, float3 { 0.0, 0.0, 1.0 }, float2 { w, w * 0.92 }, 0.84));
    }
    let vfrom = verts.len;
    bar(verts, indices, vs, MAT_CHAIR);
    shift_uv(verts, vfrom, uv_off + float2 { 45.0, 110.0 });

    // Small turned spiral boss filling the eye of the volute.
    rosette(verts, indices,
            float3 { sx * (vx + 10.0), arm_y - 22.0, vz + 9.5 },
            float3 { 0.0, 0.0, 1.0 },
            float3 { sx, 0.0, 0.0 });

    // 3. Stepped turned shoe pad under the French scroll foot (y = 0..16 mm).
    let foot_c = float2 { sx * (knee_x + 7.0), knee_z + 6.0 };
    let pad_prof: float2[5] = [
        float2 { 15.0, 16.0 }, float2 { 17.0, 12.0 }, float2 { 17.5, 6.0 },
        float2 { 16.0, 2.0 }, float2 { 14.0, 0.0 },
    ];
    var pp: Profile = [];
    turned(pp, pad_prof[..], 1.0, 0.0);
    var ppath: Path = [];
    lathe_path(ppath, 14, foot_c);
    sweep(verts, indices, pp, ppath, MAT_CHAIR);
}

// Samples the exact positive-X outer seat-rail coordinate from `line` at longitudinal coordinate `z`,
// so the outer arm panel always lands flush onto the wooden side rail and brass tacks with zero gap.
fn rail_x_at_z(line: float4[..96]&, z: f32) -> f32 {
    let n = line.len;
    var best_x: f32 = 0.0;
    var found = false;
    for j in n {
        let a = line[j];
        let b = line[(j + 1) % n];
        guard a.x >= 0.0 || b.x >= 0.0 else { continue; }
        let z0 = min(a.z, b.z);
        let z1 = max(a.z, b.z);
        if z >= z0 && z <= z1 && abs(b.z - a.z) > 1e-4 {
            let t = (z - a.z) / (b.z - a.z);
            let x = a.x + (b.x - a.x) * t;
            if !found || x > best_x {
                best_x = x;
                found = true;
            }
        }
    }
    if found { return best_x; }
    var near_d: f32 = 1e9;
    for j in n {
        let q = line[j];
        guard q.x > 0.0 else { continue; }
        let d = abs(q.z - z);
        if d < near_d {
            near_d = d;
            best_x = q.x;
        }
    }
    return best_x;
}

// Builds an inset seat-cushion outline from the full seat-rail `line`: keeps the front rail
// intact while smoothly pulling the left/right side spans inside the upholstered arms
// (`side_inset` mm) and smoothly scaling the rear half forward (`rear_scale`) inside the
// backrest so the outline stays strictly smooth and convex (zero rear-corner kinks or folds).
fn inset_seat_sides(out: float4[..96]&, line: float4[..96]&,
                    side_inset: f32, x_min: f32, z_back: f32, z_front: f32,
                    rear_scale: f32 = 0.85) {
    for q in line {
        let ax = abs(q.x);
        let in_x = model3d::ease(x_min - 75.0, x_min, ax);
        let in_z = model3d::ease(z_back - 30.0, z_back + 45.0, q.z)
                 * (1.0 - model3d::ease(z_front - 60.0, z_front + 15.0, q.z));
        let pull_x = side_inset * in_x * in_z;
        let sx: f32 = if q.x >= 0.0 { 1.0 } else { -1.0 };
        let pz = if q.z < 0.0 { q.z * rear_scale } else { q.z };
        out.push(float4 { sx * max(ax - pull_x, 0.0), q.y, pz, q.w });
    }
}

// A plump, watertight, barrel-rolled upholstered arm whose base locks directly onto the exact
// curved seat rail `line`, whose front bolster domes cleanly behind the wooden scroll volute,
// and whose rear edge conforms directly to the leaning, wrapped backrest surface so it merges
// smoothly into the backrest upholstery and wood frame with zero gap and zero rear protrusion.
fn closed_barrel_arm(verts: Vertex[>..]&, indices: u32[>..]&, sx: f32,
                     line:    float4[..96]&, inner_off: f32, roll_out: f32,
                     seat_y:  f32, arm_y: f32, front_z: f32,
                     back_y0: f32, back_z0: f32, back_lean_deg: f32, back_wrap: f32, back_span: f32,
                     rear_roll_taper: f32) {
    let roll_r: f32 = 52.0;
    let roll_cy = arm_y - roll_r;
    let lean_tan = tan(radians(back_lean_deg));

    // Build canonical closed CCW profile relative to rail_x = 0:
    // x = 0 is the exact outer seat rail centreline; negative is toward seat centre, positive outward.
    var prof: float2[..32] = [];
    prof.push(float2 { -inner_off - 20.0, seat_y - 12.0 });
    prof.push(float2 { 15.5, seat_y - 4.0 });
    let roll_cx = roll_out - roll_r;
    prof.push(float2 { 20.0, seat_y + 24.0 });
    prof.push(float2 { 22.0, seat_y + 68.0 });
    prof.push(float2 { 23.0, seat_y + 118.0 });
    prof.push(float2 { 24.0, roll_cy - 34.0 });
    // 11-point circular barrel roll from -55 deg around outer/top/inner to +215 deg.
    let roll_steps = 10;
    let deg_s: f32 = -55.0;
    let deg_e: f32 = 215.0;
    let a_start = radians(deg_s);
    let a_end = radians(deg_e);
    for k in roll_steps + 1 {
        let a = a_start + (a_end - a_start) * (k as f32) / (roll_steps as f32);
        prof.push(float2 { roll_cx + roll_r * cos(a), roll_cy + roll_r * sin(a) });
    }
    // Gently padded inner arm wall descending cleanly into the seat cushion (bottom edge
    // stays open inside the seat cushion so we don't emit an invisible interior underside sheet).
    prof.push(float2 { -inner_off + 6.0, seat_y + 110.0 });
    prof.push(float2 { -inner_off + 2.0, seat_y + 56.0 });
    prof.push(float2 { -inner_off - 4.0, seat_y + 14.0 });

    let np = prof.len;
    var arc_s:   f32[..32] = [];
    var total_s: f32       = 0.0;
    for ip in np {
        if ip > 0 { total_s += length(prof[ip] - prof[ip - 1]); }
        arc_s.push(total_s);
    }

    var spine_x: f32[..32] = [];
    for ip in np {
        let h_share = model3d::ease(seat_y + 60.0, roll_cy, prof[ip].y);
        let cx = (-inner_off * 0.45) * (1.0 - h_share) + roll_cx * h_share;
        spine_x.push(cx);
    }

    var n2_x: f32[..32] = [];
    var n2_y: f32[..32] = [];
    for ip in np {
        let p_prev = prof[max(ip - 1, 0)];
        let p_next = prof[min(ip + 1, np - 1)];
        let t = p_next - p_prev;
        let n2 = normalize(float2 { t.y, -t.x });
        n2_x.push(n2.x);
        n2_y.push(n2.y);
    }

    // Longitudinal rings: 8 main body spans (tz 0..1) + 4 domed front bolster rings.
    // The rear edge (tz = 0) embeds cleanly inside the backrest upholstery/frame, so no
    // hidden rear cap is needed.
    let body_rings = 8;
    let total_rings = (body_rings + 1) + 4;
    let base = verts.len;

    for r in total_rings {
        var tz:      f32 = 0.0;
        var z_extra: f32 = 0.0;
        var shrink:  f32 = 1.0;
        var nz_bias: f32 = 0.0;

        if r <= body_rings {
            tz = r as f32 / (body_rings as f32);
            z_extra = 0.0;
            shrink = 1.0;
            nz_bias = 0.0;
        } else {
            let dr = r - body_rings; // 1..4
            tz = 1.0;
            let f_t = (dr as f32) / 4.0;
            let ang = f_t * (PI * 0.5);
            z_extra = 14.0 * sin(ang);
            shrink = max(cos(ang), 0.04);
            nz_bias = sin(ang);
        }

        // Approximate longitudinal position for sampling the curved outer seat rail X.
        let z_approx = back_z0 + (front_z - back_z0) * tz;
        let rail_x = rail_x_at_z(line, clamp(z_approx, back_z0 + 10.0, front_z));
        let flare = 3.0 * tz;
        let rise = 5.0 * sin(tz * PI * 0.85);
        // Very gentle rear taper on the outer roll bulge so the arm tucks smoothly into the
        // front face of the wood back stile without pinching away from it.
        let rear_w = 1.0 - model3d::ease(0.0, 0.35, tz);
        let rear_taper = rear_roll_taper * rear_w;

        for ip in np {
            let p = prof[ip];
            let cx = spine_x[ip];
            let cy = clamp(p.y, seat_y + 10.0, roll_cy);
            let lx = cx + (p.x - cx) * shrink;
            let ly = cy + (p.y - cy) * shrink;
            let h_share = model3d::ease(seat_y, arm_y, ly);
            let outer_roll = model3d::ease(seat_y + 90.0, arm_y, ly) * model3d::ease(-10.0, 20.0, lx);
            let ax = rail_x + lx + flare * h_share - rear_taper * outer_roll;
            let px = sx * ax;
            let py = ly + rise * h_share;

            // Exact backrest frame Z at (ax, py), plus a small forward offset so the rear of the
            // arm seats 6..12 mm inside the front of the backrest (never poking out the back).
            let u_frac = clamp(ax / max(back_span, 1.0), 0.0, 1.05);
            let z_back_at = back_z0 - max(py - back_y0, 0.0) * lean_tan + back_wrap * u_frac * u_frac + 6.0;
            let pz = z_back_at + (front_z - z_back_at) * tz + z_extra;

            let n_rad = float3 { sx * n2_x[ip], n2_y[ip], 0.0 };
            let nrm = normalize(n_rad * max(shrink, 0.15) + float3 { 0.0, 0.0, nz_bias });
            // Soft crease AO right where the arm meets the backrest upholstery.
            let rear_ao = 0.78 + 0.22 * model3d::ease(0.0, 0.25, tz);
            let ao = (0.64 + 0.36 * h_share) * rear_ao;
            let u = pz + (1.0 - shrink) * 14.0;
            let v = arc_s[ip];
            verts.push(Vertex { float3 { px, py, pz }, nrm, float2 { u, v }, ao, MAT_SEAT });
        }
    }

    for r in total_rings - 1 {
        for ip in np - 1 {
            let a = (base + r * np + ip) as u32;
            let b = a + 1;
            let c = a + np as u32 + 1;
            let d = a + np as u32;
            indices.append([a, b, c, a, c, d]);
        }
    }
}

// Continuous rear leg (raked or sabre) sweeping from the floor up through the rear corner
// of the seat apron and tapering smoothly into the centre of the bent back frame stile
// so the apron rails seat cleanly into the corner post and no step protrudes behind the frame.
fn joined_rear_leg(verts: Vertex[>..]&, indices: u32[>..]&, sx: f32,
                   foot_x: f32, foot_z: f32, rail_x: f32, rail_y: f32, rail_z: f32,
                   back_lo: float3, back_hi: float3, uv_off: float2) {
    let pts: float4[7] = [
        float4 { sx * foot_x, 0.0, foot_z, 11.5 },
        float4 { sx * (foot_x + 0.30 * (rail_x - foot_x)), rail_y * 0.25, foot_z + 0.34 * (rail_z - foot_z), 13.0 },
        float4 { sx * (foot_x + 0.65 * (rail_x - foot_x)), rail_y * 0.56, foot_z + 0.68 * (rail_z - foot_z), 15.5 },
        float4 { sx * rail_x, rail_y * 0.88, rail_z, 17.5 },
        float4 { sx * rail_x, rail_y + 12.0, rail_z + 2.0, 16.5 },
        float4 { back_lo.x, back_lo.y, back_lo.z, 13.0 },
        float4 { back_hi.x, back_hi.y, back_hi.z, 9.0 },
    ];
    var curve: float4[..96] = [];
    smooth_open(curve, pts[..], 3);
    var s: Spine = [];
    let last_k = max(curve.len - 1, 1) as f32;
    for k in curve.len {
        let t = k as f32 / last_k;
        let w = curve[k].w;
        // Taper front-to-back thickness down to 0.90 at the top so the leg nests completely
        // inside FRAME's [-13..+14 mm] depth with zero protruding step.
        let depth_ratio = 1.24 - 0.34 * model3d::ease(0.55, 1.0, t);
        s.push(rib(curve[..], k, false, float3 { 0.0, 0.0, 1.0 }, float2 { w, w * depth_ratio }, 0.68));
    }
    let from = verts.len;
    bar(verts, indices, s, MAT_CHAIR);
    under_seat(verts, from);
    shift_uv(verts, from, uv_off);
}

// Lean apron section for sitting-group pieces: same visible 3-band moulded face and bottom
// edge as chairs::APRON, omitting the buried inner-top return hidden inside the seat cushion.
let SUITE_APRON: float2[9] = [
    float2 { 14.0, 26.0 }, float2 { 16.0, 22.9 }, float2 { 14.0, 19.8 }, float2 { 16.0, 16.1 },
    float2 { 14.0, 12.5 }, float2 { 17.0, 8.3 }, float2 { 15.0, 3.6 }, float2 { 12.0, 0.0 },
    float2 { -8.0, 0.0 },
];

// Carved 3D serpentine scroll drop accent mounted seamlessly on the front centre of an apron.
fn apron_scroll_accent(verts: Vertex[>..]&, indices: u32[>..]&, cx: f32, cy: f32, cz: f32,
                       half_w: f32, drop_h: f32, fwd: float3, right: float3) {
    // Central turned floral rosette boss.
    rosette(verts, indices, float3 { cx, cy, cz } + fwd * 14.0, fwd, right);
    // Flanking symmetric carved C-scroll tendrils hugging the apron's wave.
    for side in 2 {
        let sgn: f32 = if side == 0 { 1.0 } else { -1.0 };
        let pts: float4[6] = [
            float4 { 10.0, 2.0, 14.0, 7.5 },
            float4 { half_w * 0.30, -drop_h * 0.35, 13.0, 7.0 },
            float4 { half_w * 0.58, -drop_h * 0.10, 12.0, 6.2 },
            float4 { half_w * 0.80, drop_h * 0.42, 10.5, 5.2 },
            float4 { half_w * 0.96, drop_h * 0.55, 9.0, 4.0 },
            float4 { half_w, drop_h * 0.35, 8.0, 3.0 },
        ];
        var world_pts: float4[..16] = [];
        for p in pts {
            let q = float3 { cx, cy, cz } + right * (sgn * p.x) + float3 { 0.0, p.y, 0.0 } + fwd * p.z;
            world_pts.push(float4 { q.x, q.y, q.z, p.w });
        }
        var curve: float4[..96] = [];
        smooth_open(curve, world_pts[..], 3);
        var sp: Spine = [];
        for k in curve.len {
            let w = curve[k].w;
            sp.push(rib(curve[..], k, false, fwd, float2 { w, w * 0.62 }, 0.78));
        }
        bar(verts, indices, sp, MAT_CHAIR);
    }
}

// ---------------------------------------------------------------------------
// 1. Settee A (1420 × 690 × 1010 mm)
// ---------------------------------------------------------------------------

// Settee seat outline (right half, mm): triple-arched serpentine front, flared sides, curved back.
let SETTEE_SEAT_HALF: float2[14] = [
    float2 { 0.0, 312.0 }, float2 { 140.0, 304.0 }, float2 { 290.0, 286.0 }, float2 { 450.0, 290.0 },
    float2 { 580.0, 302.0 }, float2 { 640.0, 278.0 }, float2 { 656.0, 190.0 }, float2 { 650.0, 60.0 },
    float2 { 636.0, -85.0 }, float2 { 616.0, -205.0 }, float2 { 572.0, -264.0 }, float2 { 420.0, -280.0 },
    float2 { 210.0, -286.0 }, float2 { 0.0, -288.0 },
];

// Plump 19th-century spring-upholstered domed settee seat sitting snugly on the apron (380 mm)
// with a smooth quarter-circle front bullnose and soft convex crown (487 mm).
let SETTEE_SEAT_PAD: float3[9] = [
    float3 { 1.0, 14.0, 382.0 }, float3 { 1.0, 18.0, 400.0 }, float3 { 1.0, 18.5, 422.0 },
    float3 { 0.98, 13.0, 444.0 }, float3 { 0.91, 4.0, 462.0 }, float3 { 0.78, 0.0, 474.0 },
    float3 { 0.56, 0.0, 482.0 }, float3 { 0.28, 0.0, 486.0 }, float3 { 0.0, 0.0, 487.0 },
];

// Settee back frame outline in flat back coordinates (u across, v up from waist):
// graceful arched central crown matching the floral crest, sweeping into concave shoulders,
// upturned corner lobes, and lower stiles descending flush onto the rear seat rail.
let SETTEE_BACK_HALF: float2[15] = [
    float2 { 0.0, 480.0 }, float2 { 110.0, 474.0 }, float2 { 230.0, 456.0 }, float2 { 350.0, 434.0 },
    float2 { 455.0, 424.0 }, float2 { 550.0, 434.0 }, float2 { 610.0, 416.0 }, float2 { 628.0, 352.0 },
    float2 { 618.0, 248.0 }, float2 { 604.0, 145.0 }, float2 { 596.0, 58.0 }, float2 { 576.0, 4.0 },
    float2 { 430.0, -4.0 }, float2 { 215.0, -8.0 }, float2 { 0.0, -10.0 },
];

let SETTEE_BACK_FRONT: float3[7] = [
    float3 { 1.0, -20.0, 4.0 }, float3 { 1.0, -24.0, 20.0 }, float3 { 0.96, -24.0, 38.0 },
    float3 { 0.86, -24.0, 50.0 }, float3 { 0.68, -24.0, 58.0 }, float3 { 0.35, -24.0, 62.0 },
    float3 { 0.0, 0.0, 63.0 },
];

let SETTEE_BACK_REAR: float3[5] = [
    float3 { 1.0, -20.0, -13.0 }, float3 { 1.0, -24.0, -21.0 }, float3 { 0.85, -24.0, -27.0 },
    float3 { 0.45, -24.0, -30.0 }, float3 { 0.0, 0.0, -31.0 },
];

// Gentle serpentine wave along the top of the settee's front rail so the lower upholstery
// edge and gimp braid curve naturally over the central shell instead of running ruler-straight.
fn settee_seat_front_wave(x: f32, z: f32) -> f32 {
    let front = model3d::ease(165.0, 275.0, z);
    let ax = abs(x);
    let centre_lift = 7.5 * exp(-(ax / 155.0) * (ax / 155.0));
    let valley_dip = 5.0 * exp(-((ax - 355.0) / 125.0) * ((ax - 355.0) / 125.0));
    return front * (centre_lift - valley_dip);
}

// Triple-arched serpentine apron foot height along the settee front.
fn settee_apron_foot(x: f32, z: f32) -> f32 {
    let front = model3d::ease(120.0, 250.0, z);
    let ax = abs(x);
    let centre_drop = 30.0 * exp(-(ax / 145.0) * (ax / 145.0));
    let valley_lift = 16.0 * exp(-((ax - 340.0) / 115.0) * ((ax - 340.0) / 115.0));
    let knee_drop = 18.0 * exp(-((ax - 620.0) / 95.0) * ((ax - 620.0) / 95.0));
    let side_drop = 12.0 * exp(-(z / 170.0) * (z / 170.0)) * model3d::ease(520.0, 630.0, ax);
    return 350.0 - front * (centre_drop - valley_lift + knee_drop) - side_drop;
}

fn build_settee(verts: Vertex[>..]&, indices: u32[>..]&, at: float4, floor_y: f32) {
    let first = verts.len;
    let first_index = indices.len;

    // 1. Triple-arched serpentine apron + 3D carved centre scroll & rosette.
    var line: float4[..96] = [];
    closed_line(line, SETTEE_SEAT_HALF[..], 3);
    rotate_closed_line(line);
    var path: Path = [];
    line_path(path, line);
    var prof: Profile = [];
    turned(prof, SUITE_APRON[..], 1.0, 0.0);
    let apron_from = verts.len;
    sweep(verts, indices, prof, path, MAT_CHAIR);
    for i in apron_from..verts.len {
        let v .= verts[i];
        let foot = settee_apron_foot(v.pos.x, v.pos.z);
        let top_y: f32 = 384.0 + settee_seat_front_wave(v.pos.x, v.pos.z);
        let k = (top_y - foot) / APRON_H;
        let under = if v.normal.y < -0.5 { 1.0 } else { 0.0 };
        let lit_ao = HIDDEN_AO + (1.0 - HIDDEN_AO) * model3d::ease(0.0, 18.0, v.pos.y);
        v.ao = lit_ao + (HIDDEN_AO - lit_ao) * under;
        v.pos.y = foot + v.pos.y * k;
        v.normal = normalize(float3 { v.normal.x, v.normal.y / max(k, 0.2), v.normal.z });
    }
    grain_along_path(verts, apron_from);
    shift_uv(verts, apron_from, float2 { 140.0, 20.0 });

    // Sculpted 3D centre rosette + flanking C-scroll tendrils on the front apron wave.
    apron_scroll_accent(verts, indices, 0.0, 346.0, 312.0, 130.0, 22.0,
                        float3 { 0.0, 0.0, 1.0 }, float3 { 1.0, 0.0, 0.0 });

    // 2. Plump domed settee seat (sides inset inside arms, rear scaled smoothly inside backrest)
    //    + soft gimp braid along the seat rail, both following the gentle front serpentine wave.
    var seat_line: float4[..96] = [];
    inset_seat_sides(seat_line, line, 28.0, 595.0, -230.0, 262.0, 0.85);
    let seat_from = verts.len;
    wide_cushion(verts, indices, seat_line, SETTEE_SEAT_PAD[..], 10.0, 440.0, 1.0);
    for i in seat_from..verts.len {
        let v .= verts[i];
        let fade = 1.0 - model3d::ease(390.0, 458.0, v.pos.y);
        v.pos.y += settee_seat_front_wave(v.pos.x, v.pos.z) * fade;
    }
    let trim_from = verts.len;
    cord(verts, indices, line, 14.0, 386.5, -PI / 3.0, PI * 2.0 / 3.0);
    for i in trim_from..verts.len {
        let v .= verts[i];
        v.pos.y += settee_seat_front_wave(v.pos.x, v.pos.z);
        // Tuck the rear span of the seat rail braid slightly forward inside the backrest
        // so the rear of the settee shows only the backrest's own single clean braid.
        let in_rear = 1.0 - model3d::ease(-265.0, -210.0, v.pos.z);
        v.pos.z += 22.0 * in_rear;
    }

    // 3. Double-beaded show-wood back frame + plump front/rear pads + gimp braid + floral crest.
    let back_y0:   f32 = 372.0;
    let back_z0:   f32 = -274.0;
    let back_lean: f32 = 10.0;
    let back_wrap: f32 = 44.0;
    let back_span: f32 = 640.0;

    let back_from = verts.len;
    var bline: float4[..96] = [];
    closed_line(bline, SETTEE_BACK_HALF[..], 3);
    rotate_closed_line(bline);
    var bpath: Path = [];
    line_path(bpath, bline);
    var fp: Profile = [];
    turned(fp, FRAME[..], 1.0, 0.0);
    sweep(verts, indices, fp, bpath, MAT_CHAIR);
    grain_along_path(verts, back_from);
    shift_uv(verts, back_from, float2 { 90.0, 420.0 });

    wide_cushion(verts, indices, bline, SETTEE_BACK_FRONT[..], 225.0, 390.0, 1.0);
    wide_cushion(verts, indices, bline, SETTEE_BACK_REAR[..], 225.0, 390.0, -1.0);
    // Soft gimp braid around both front and rear tapestry-to-wood borders (matching games chairs & concept).
    cord(verts, indices, bline, -23.0, 4.0 + BRAID_R, 0.0, PI);
    cord(verts, indices, bline, -23.0, -13.0 - BRAID_R, PI, 2.0 * PI);

    // Sculpted floral flower-and-acanthus crest seated flush on the arched central crown.
    carved_crest_mesh(verts, indices,
                      SETTEE_CREST_DATA[..], SETTEE_CREST_COLS, SETTEE_CREST_ROWS,
                      270.0, 132.0, 28.0, -12.0, 434.0,
                      CELL_SETTEE_CREST);

    bend_suite_back(verts, back_from, back_y0, back_z0, back_lean, back_wrap, back_span);

    // 4. Plump closed barrel arms conforming cleanly to the leaning back + continuous 3D scroll
    //    facings -> cabriole front legs + tapered rear legs merging smoothly into the back stiles.
    for side in 2 {
        let sx: f32 = if side == 0 { 1.0 } else { -1.0 };
        closed_barrel_arm(verts, indices, sx, line, 48.0, 62.0, 384.0, 630.0, 260.0,
                          back_y0, back_z0, back_lean, back_wrap, back_span, 10.0);
        continuous_arm_leg(verts, indices, sx, 648.0, 636.0, 268.0, 286.0, 600.0, 360.0, false,
                           float2 { 110.0 * side, 75.0 * side });
        let back_lo = suite_back_point(sx * 594.0, 38.0, -2.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        let back_hi = suite_back_point(sx * 604.0, 128.0, 0.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        joined_rear_leg(verts, indices, sx, 598.0, -326.0, 594.0, 370.0, -254.0,
                        back_lo, back_hi, float2 { 240.0 + 70.0 * side, 0.0 });
    }

    place_suite_piece(verts, indices, first, first_index, at, floor_y);
}

// ---------------------------------------------------------------------------
// 2. Armchair A × 2 (670 × 720 × 1030 mm)
// ---------------------------------------------------------------------------

let ARMCHAIR_SEAT_HALF: float2[12] = [
    float2 { 0.0, 286.0 }, float2 { 135.0, 280.0 }, float2 { 242.0, 266.0 }, float2 { 292.0, 234.0 },
    float2 { 300.0, 138.0 }, float2 { 284.0, 12.0 }, float2 { 264.0, -104.0 }, float2 { 244.0, -190.0 },
    float2 { 220.0, -238.0 }, float2 { 164.0, -258.0 }, float2 { 82.0, -264.0 }, float2 { 0.0, -266.0 },
];

let ARMCHAIR_SEAT_PAD: float3[9] = [
    float3 { 1.0, 14.0, 382.0 }, float3 { 1.0, 18.0, 400.0 }, float3 { 1.0, 18.5, 422.0 },
    float3 { 0.98, 12.5, 444.0 }, float3 { 0.90, 4.0, 462.0 }, float3 { 0.76, 0.0, 474.0 },
    float3 { 0.54, 0.0, 482.0 }, float3 { 0.27, 0.0, 486.0 }, float3 { 0.0, 0.0, 488.0 },
];

// Deeply waisted spoon-back frame (right half, flat back space): broad rounded shoulders
// narrowing into an inward waist above the arms, then sweeping cleanly down onto the rear
// seat rail and rear leg post with a generous lower corner radius so FRAME never pinches.
let ARMCHAIR_BACK_HALF: float2[15] = [
    float2 { 0.0, 535.0 }, float2 { 88.0, 530.0 }, float2 { 168.0, 512.0 }, float2 { 236.0, 476.0 },
    float2 { 282.0, 424.0 }, float2 { 296.0, 360.0 }, float2 { 284.0, 288.0 }, float2 { 254.0, 218.0 },
    float2 { 232.0, 152.0 }, float2 { 230.0, 90.0 }, float2 { 226.0, 38.0 }, float2 { 206.0, 4.0 },
    float2 { 145.0, -6.0 }, float2 { 72.0, -8.0 }, float2 { 0.0, -8.0 },
];

fn armchair_apron_foot(x: f32, z: f32) -> f32 {
    let front = exp(-(x / 150.0) * (x / 150.0)) * model3d::ease(140.0, 240.0, z);
    let side = 0.6 * exp(-((z - 20.0) / 140.0) * ((z - 20.0) / 140.0)) * model3d::ease(210.0, 275.0, abs(x));
    return 350.0 - 24.0 * max(front, side);
}

fn build_armchair(verts: Vertex[>..]&, indices: u32[>..]&, at: float4, floor_y: f32, which: i64) {
    let first = verts.len;
    let first_index = indices.len;

    // 1. Serpentine apron + 3D carved front rosette & C-scrolls.
    var line: float4[..96] = [];
    closed_line(line, ARMCHAIR_SEAT_HALF[..], 3);
    rotate_closed_line(line);
    var path: Path = [];
    line_path(path, line);
    var prof: Profile = [];
    turned(prof, SUITE_APRON[..], 1.0, 0.0);
    let apron_from = verts.len;
    sweep(verts, indices, prof, path, MAT_CHAIR);
    for i in apron_from..verts.len {
        let v .= verts[i];
        let foot = armchair_apron_foot(v.pos.x, v.pos.z);
        let top_y: f32 = 382.0;
        let k = (top_y - foot) / APRON_H;
        let under = if v.normal.y < -0.5 { 1.0 } else { 0.0 };
        let lit_ao = HIDDEN_AO + (1.0 - HIDDEN_AO) * model3d::ease(0.0, 18.0, v.pos.y);
        v.ao = lit_ao + (HIDDEN_AO - lit_ao) * under;
        v.pos.y = foot + v.pos.y * k;
        v.normal = normalize(float3 { v.normal.x, v.normal.y / max(k, 0.2), v.normal.z });
    }
    grain_along_path(verts, apron_from);
    shift_uv(verts, apron_from, float2 { 80.0 + 210.0 * which, 30.0 });

    apron_scroll_accent(verts, indices, 0.0, 348.0, 286.0, 88.0, 18.0,
                        float3 { 0.0, 0.0, 1.0 }, float3 { 1.0, 0.0, 0.0 });

    // 2. Plump domed seat (sides inset inside arms, rear scaled smoothly inside backrest)
    //    + soft gimp braid along the seat rail.
    var seat_line: float4[..96] = [];
    inset_seat_sides(seat_line, line, 28.0, 232.0, -210.0, 226.0, 0.85);
    wide_cushion(verts, indices, seat_line, ARMCHAIR_SEAT_PAD[..], 8.0, 100.0, 1.0);
    let trim_from = verts.len;
    cord(verts, indices, line, 14.0, 384.5, -PI / 3.0, PI * 2.0 / 3.0);
    for i in trim_from..verts.len {
        let v .= verts[i];
        // Tuck the rear span of the seat rail braid slightly forward inside the backrest
        // so the rear of the chair shows only the backrest's own single clean braid.
        let in_rear = 1.0 - model3d::ease(-245.0, -195.0, v.pos.z);
        v.pos.z += 22.0 * in_rear;
    }

    // 3. Deeply waisted spoon-back + plump front & rear pads + gimp braid + floral crest.
    let back_y0:   f32 = 370.0;
    let back_z0:   f32 = -252.0;
    let back_lean: f32 = 12.0;
    let back_wrap: f32 = 28.0;
    let back_span: f32 = 296.0;

    let back_from = verts.len;
    var bline: float4[..96] = [];
    closed_line(bline, ARMCHAIR_BACK_HALF[..], 3);
    rotate_closed_line(bline);
    var bpath: Path = [];
    line_path(bpath, bline);
    var fp: Profile = [];
    turned(fp, FRAME[..], 1.0, 0.0);
    sweep(verts, indices, fp, bpath, MAT_CHAIR);
    grain_along_path(verts, back_from);
    shift_uv(verts, back_from, float2 { 130.0 + 190.0 * which, 360.0 });

    wide_cushion(verts, indices, bline, SETTEE_BACK_FRONT[..], 265.0, 60.0, 1.0);
    wide_cushion(verts, indices, bline, SETTEE_BACK_REAR[..], 265.0, 60.0, -1.0);
    cord(verts, indices, bline, -23.0, 4.0 + BRAID_R, 0.0, PI);
    cord(verts, indices, bline, -23.0, -13.0 - BRAID_R, PI, 2.0 * PI);

    // Sculpted floral crest on the spoon-back's crown.
    carved_crest_mesh(verts, indices,
                      ARMCHAIR_CREST_DATA[..], ARMCHAIR_CREST_COLS, ARMCHAIR_CREST_ROWS,
                      176.0, 96.0, 26.0, -12.0, 508.0,
                      CELL_ARMCHAIR_CREST);

    bend_suite_back(verts, back_from, back_y0, back_z0, back_lean, back_wrap, back_span);

    // 4. Plump barrel arms conforming cleanly to the leaning back + continuous 3D scroll facings ->
    //    cabriole front legs + tapered sabre rear legs merging smoothly into the back stiles.
    for side in 2 {
        let sx: f32 = if side == 0 { 1.0 } else { -1.0 };
        closed_barrel_arm(verts, indices, sx, line, 44.0, 58.0, 382.0, 630.0, 224.0,
                          back_y0, back_z0, back_lean, back_wrap, back_span, 12.0);
        continuous_arm_leg(verts, indices, sx, 292.0, 290.0, 232.0, 250.0, 600.0, 358.0, true,
                           float2 { 150.0 * side + 270.0 * which, 50.0 * side });
        let back_lo = suite_back_point(sx * 228.0, 56.0, -1.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        let back_hi = suite_back_point(sx * 231.0, 134.0, 0.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        joined_rear_leg(verts, indices, sx, 236.0, -330.0, 228.0, 370.0, -248.0,
                        back_lo, back_hi, float2 { 310.0 + 90.0 * side + 170.0 * which, 0.0 });
    }

    place_suite_piece(verts, indices, first, first_index, at, floor_y);
}

// ---------------------------------------------------------------------------
// 3. Sofa Table A (980 × 680 × 690 mm): 8-lobed serpentine oval, 4-step edge,
//    scalloped serpentine apron with carved rosettes & scroll drops, 4 baluster-fluted
//    legs flush at the apron corners, arched moulded X-stretcher with finial hub & scroll feet.
// ---------------------------------------------------------------------------

// 4-step moulded table top edge profile (out from nominal perimeter, height up from apron top 654 mm).
// Ordered TOP DOWN as mesh::turned() requires so all outward edge normals face cleanly outward!
let SOFA_TOP_EDGE: float2[13] = [
    float2 { 0.0, 36.0 }, float2 { 3.0, 36.0 }, float2 { 8.0, 35.0 }, float2 { 10.0, 32.0 },
    float2 { 8.0, 28.0 }, float2 { 4.0, 24.0 }, float2 { -3.0, 19.0 }, float2 { -2.0, 14.0 },
    float2 { 3.0, 9.0 }, float2 { 3.0, 4.0 }, float2 { -2.0, 0.0 }, float2 { -2.0, 0.0 },
    float2 { -38.0, 0.0 },
];

// Baluster-fluted leg lathe (radius, height from stretcher collar 136 mm up into corner block 572 mm).
let SOFA_LEG_LATHE: float2[24] = [
    float2 { 20.0, 572.0 }, float2 { 22.0, 560.0 }, float2 { 22.0, 550.0 }, float2 { 17.0, 544.0 },
    float2 { 23.0, 532.0 }, float2 { 26.0, 514.0 }, float2 { 25.0, 494.0 }, float2 { 19.0, 482.0 },
    float2 { 22.0, 474.0 }, float2 { 25.0, 448.0 }, float2 { 27.0, 405.0 }, float2 { 26.0, 355.0 },
    float2 { 23.0, 300.0 }, float2 { 19.0, 245.0 }, float2 { 16.0, 200.0 }, float2 { 18.0, 192.0 },
    float2 { 21.0, 186.0 }, float2 { 21.0, 178.0 }, float2 { 16.0, 172.0 }, float2 { 22.0, 162.0 },
    float2 { 24.0, 152.0 }, float2 { 22.0, 144.0 }, float2 { 18.0, 140.0 }, float2 { 16.0, 134.0 },
];

// Turned finial hub at the centre of the arched X-stretcher (radius, height 200..312 mm).
let SOFA_FINIAL: float2[15] = [
    float2 { 0.5, 312.0 }, float2 { 9.0, 304.0 }, float2 { 15.0, 290.0 }, float2 { 12.0, 276.0 },
    float2 { 22.0, 266.0 }, float2 { 26.0, 256.0 }, float2 { 18.0, 248.0 }, float2 { 48.0, 244.0 },
    float2 { 64.0, 240.0 }, float2 { 66.0, 232.0 }, float2 { 60.0, 224.0 }, float2 { 48.0, 218.0 },
    float2 { 24.0, 214.0 }, float2 { 10.0, 206.0 }, float2 { 0.5, 200.0 },
];

// Evaluates the 8-lobed serpentine oval perimeter at angle `th` (semi-axes a, b).
fn lobed_oval(th: f32, a: f32, b: f32) -> float2 {
    let m = 1.0 + 0.032 * cos(4.0 * th) - 0.014 * cos(8.0 * th);
    return float2 { a * m * cos(th), b * m * sin(th) };
}

// Gentle scalloped apron foot drop at the four cardinal centres (long and short faces).
fn sofa_apron_foot(x: f32, z: f32) -> f32 {
    let long_drop = 18.0 * exp(-(x / 130.0) * (x / 130.0)) * model3d::ease(220.0, 295.0, abs(z));
    let short_drop = 14.0 * exp(-(z / 95.0) * (z / 95.0)) * model3d::ease(360.0, 445.0, abs(x));
    return 572.0 - max(long_drop, short_drop);
}

fn build_sofa_table(verts: Vertex[>..]&, indices: u32[>..]&, at: float4, floor_y: f32) {
    let first = verts.len;
    let first_index = indices.len;

    // 1. 8-lobed serpentine oval top (980 × 680 mm, y = 654..690 mm) with 4-step moulded edge.
    let segs = 56;
    var top_line: float4[..96] = [];
    for k in segs {
        let th = TAU * (k as f32) / (segs as f32);
        let p = lobed_oval(th, 490.0, 340.0);
        top_line.push(float4 { p.x, 0.0, p.y, 0.0 });
    }
    var tpath: Path = [];
    line_path(tpath, top_line);
    var eprof: Profile = [];
    turned(eprof, SOFA_TOP_EDGE[..], 1.0, 654.0);
    let edge_from = verts.len;
    sweep(verts, indices, eprof, tpath, MAT_CHAIR);
    grain_along_path(verts, edge_from);
    shift_uv(verts, edge_from, float2 { 120.0, 240.0 });

    // Top surface cap (y = 690 mm): single planar fan (identical normals & linear UVs to a
    // multi-ring cap, 1/3 the triangles); wood grain (v) runs lengthwise along the oval's long
    // axis (x), and across-grain (u) stays inside the central plank of table_albedo.
    let top_uv_c = float2 { 315.0, 368.0 };
    let top_c = verts.len as u32;
    verts.push(Vertex { float3 { 0.0, 690.0, 0.0 }, float3 { 0.0, 1.0, 0.0 }, top_uv_c, 1.0, MAT_CHAIR });
    let ring_base = verts.len as u32;
    for k in segs {
        let q = top_line[k];
        verts.push(Vertex { float3 { q.x, 690.0, q.z }, float3 { 0.0, 1.0, 0.0 }, float2 { top_uv_c.x + q.z * 0.24, top_uv_c.y + q.x * 0.45 }, 1.0, MAT_CHAIR });
    }
    for k in segs {
        let k1 = (k + 1) % segs;
        indices.append([top_c, ring_base + k1 as u32, ring_base + k as u32]);
    }

    // 2. Shaped serpentine apron inset 34 mm under the top (y = 554..654 mm) + watertight underside cap.
    var ap_line: float4[..96] = [];
    for k in segs {
        let th = TAU * (k as f32) / (segs as f32);
        let p = lobed_oval(th, 456.0, 306.0);
        ap_line.push(float4 { p.x, 0.0, p.y, 0.0 });
    }

    // Watertight underside cap at y = 654 mm reaching all the way to the apron perimeter.
    let bot_c = verts.len as u32;
    verts.push(Vertex { float3 { 0.0, 654.0, 0.0 }, float3 { 0.0, -1.0, 0.0 }, top_uv_c, HIDDEN_AO, MAT_CHAIR });
    for k in segs {
        let q = ap_line[k];
        verts.push(Vertex { float3 { q.x, 654.0, q.z }, float3 { 0.0, -1.0, 0.0 }, float2 { top_uv_c.x + q.x * 0.6, top_uv_c.y + q.z * 0.6 }, HIDDEN_AO, MAT_CHAIR });
    }
    for k in segs {
        let k1 = (k + 1) % segs;
        indices.append([bot_c, bot_c + 1 + k as u32, bot_c + 1 + k1 as u32]);
    }

    var ap_path: Path = [];
    line_path(ap_path, ap_line);
    let ap_prof_pts: float2[8] = [
        float2 { -18.0, 654.0 }, float2 { 0.0, 654.0 }, float2 { 3.0, 646.0 }, float2 { 0.0, 636.0 },
        float2 { 0.0, 586.0 }, float2 { 4.5, 578.0 }, float2 { 0.0, 572.0 }, float2 { -18.0, 572.0 },
    ];
    var ap_prof: Profile = [];
    turned(ap_prof, ap_prof_pts[..], 1.0, 0.0);
    let ap_from = verts.len;
    sweep(verts, indices, ap_prof, ap_path, MAT_CHAIR);
    for i in ap_from..verts.len {
        let v .= verts[i];
        let foot = sofa_apron_foot(v.pos.x, v.pos.z);
        let k = (654.0 - foot) / (654.0 - 572.0);
        v.pos.y = 654.0 - (654.0 - v.pos.y) * k;
        v.ao = HIDDEN_AO + (1.0 - HIDDEN_AO) * model3d::ease(554.0, 635.0, v.pos.y);
    }
    grain_along_path(verts, ap_from);
    shift_uv(verts, ap_from, float2 { 180.0, 90.0 });

    // 3D carved centre rosettes + flanking C-scroll tendrils seamlessly integrated into the apron waves.
    let ap_z = lobed_oval(PI * 0.5, 456.0, 306.0).y;
    let ap_x = lobed_oval(0.0, 456.0, 306.0).x;
    apron_scroll_accent(verts, indices, 0.0, 594.0, ap_z - 8.0, 108.0, 16.0,
                        float3 { 0.0, 0.0, 1.0 }, float3 { 1.0, 0.0, 0.0 });
    apron_scroll_accent(verts, indices, 0.0, 594.0, -ap_z + 8.0, 108.0, 16.0,
                        float3 { 0.0, 0.0, -1.0 }, float3 { -1.0, 0.0, 0.0 });
    apron_scroll_accent(verts, indices, ap_x - 8.0, 596.0, 0.0, 74.0, 14.0,
                        float3 { 1.0, 0.0, 0.0 }, float3 { 0.0, 0.0, -1.0 });
    apron_scroll_accent(verts, indices, -ap_x + 8.0, 596.0, 0.0, 74.0, 14.0,
                        float3 { -1.0, 0.0, 0.0 }, float3 { 0.0, 0.0, 1.0 });

    // 3. Four baluster-fluted tapered legs seated flush on the serpentine apron perimeter,
    //    corner blocks with 3D turned floral rosettes, arched X-stretcher, and scroll feet.
    let corner_th: f32 = PI * 0.25;
    let corner_pt = lobed_oval(corner_th, 456.0, 306.0);
    let leg_x = corner_pt.x - 10.0;
    let leg_z = corner_pt.y - 8.0;
    for k in 4 {
        let sx: f32 = if (k & 1) == 0 { 1.0 } else { -1.0 };
        let sz: f32 = if (k & 2) == 0 { 1.0 } else { -1.0 };
        let c = float2 { sx * leg_x, sz * leg_z };

        // Baluster-fluted leg lathe (24 sides).
        let lfrom = verts.len;
        var lp: Profile = [];
        turned(lp, SOFA_LEG_LATHE[..], 1.0, 0.0);
        var lpath: Path = [];
        lathe_path(lpath, 24, c);
        sweep(verts, indices, lp, lpath, MAT_CHAIR);
        let seg = lpath.len - 1;
        for i in lfrom..verts.len {
            let v .= verts[i];
            guard v.pos.y > 225.0 && v.pos.y < 465.0 else { continue; }
            let fade = model3d::ease(225.0, 245.0, v.pos.y) * (1.0 - model3d::ease(445.0, 465.0, v.pos.y));
            let j = (i - lfrom) % lpath.len;
            let a = TAU * ((j % seg) as f32) / (seg as f32);
            let w = 0.5 + 0.5 * cos(8.0 * a);
            let h = 1.8 * fade * w * w;
            let dir = float2 { cos(a), sin(a) };
            let r = length(float2 { v.pos.x - c.x, v.pos.z - c.y });
            v.pos.x = c.x + dir.x * (r - h);
            v.pos.z = c.y + dir.y * (r - h);
        }
        shift_uv(verts, lfrom, float2 { 95.0 * k, 40.0 * k });

        // Corner block flush with the serpentine apron, with a 3D turned floral rosette on its outer face.
        let diag = normalize(float3 { sx * 0.58, 0.0, sz * 0.81 });
        let diag_ex = normalize(cross(float3 { 0.0, 1.0, 0.0 }, diag));
        var blk: Spine = [];
        blk.push(Rib { float3 { c.x, 654.0, c.y }, diag_ex, diag, float2 { 27.0, 27.0 }, 0.22, 0.85 });
        blk.push(Rib { float3 { c.x, 566.0, c.y }, diag_ex, diag, float2 { 27.0, 27.0 }, 0.22, 0.72 });
        bar(verts, indices, blk, MAT_CHAIR);

        rosette(verts, indices,
                float3 { c.x, 610.0, c.y } + diag * 26.0,
                diag, diag_ex);

        // Arched moulded X-stretcher arm rising from leg lower collar (y = 148) into central finial hub (y = 228).
        let arm_pts: float4[5] = [
            float4 { c.x, 148.0, c.y, 15.0 },
            float4 { c.x * 0.72, 168.0, c.y * 0.72, 14.0 },
            float4 { c.x * 0.45, 202.0, c.y * 0.45, 14.0 },
            float4 { c.x * 0.20, 224.0, c.y * 0.20, 15.0 },
            float4 { c.x * 0.04, 228.0, c.y * 0.04, 16.0 },
        ];
        var acurve: float4[..96] = [];
        smooth_open(acurve, arm_pts[..], 3);
        var aspine: Spine = [];
        for m in acurve.len {
            let w = acurve[m].w;
            aspine.push(rib(acurve[..], m, false, float3 { 0.0, 1.0, 0.0 }, float2 { w * 0.85, w * 1.15 }, 0.65));
        }
        bar(verts, indices, aspine, MAT_CHAIR);

        // Outward-sweeping carved scroll foot below the collar down to a turned floor pad.
        let fx = c.x + sx * 42.0;
        let fz = c.y + sz * 32.0;
        let foot_pts: float4[5] = [
            float4 { c.x, 144.0, c.y, 16.0 },
            float4 { c.x + sx * 12.0, 104.0, c.y + sz * 9.0, 15.0 },
            float4 { c.x + sx * 26.0, 62.0, c.y + sz * 20.0, 14.0 },
            float4 { fx, 26.0, fz, 14.5 },
            float4 { fx + sx * 4.0, 14.0, fz + sz * 3.0, 13.0 },
        ];
        var fcurve: float4[..96] = [];
        smooth_open(fcurve, foot_pts[..], 3);
        var fspine: Spine = [];
        for m in fcurve.len {
            let w = fcurve[m].w;
            fspine.push(rib(fcurve[..], m, false, float3 { 0.0, 1.0, 0.0 }, float2 { w, w * 1.1 }, 0.72));
        }
        bar(verts, indices, fspine, MAT_CHAIR);

        // Turned floor pad under each scroll foot (y = 0..16 mm).
        let pad_c = float2 { fx + sx * 4.0, fz + sz * 3.0 };
        let fpad: float2[4] = [float2 { 14.0, 16.0 }, float2 { 16.0, 10.0 }, float2 { 15.5, 3.0 }, float2 { 13.0, 0.0 }];
        var fpp: Profile = [];
        turned(fpp, fpad[..], 1.0, 0.0);
        var fppath: Path = [];
        lathe_path(fppath, 12, pad_c);
        sweep(verts, indices, fpp, fppath, MAT_CHAIR);
    }

    // 4. Turned central finial hub on the X-stretcher.
    var fin_p: Profile = [];
    turned(fin_p, SOFA_FINIAL[..], 1.0, 0.0);
    var fin_path: Path = [];
    lathe_path(fin_path, 18);
    sweep(verts, indices, fin_p, fin_path, MAT_CHAIR);

    place_suite_piece(verts, indices, first, first_index, at, floor_y);
}
