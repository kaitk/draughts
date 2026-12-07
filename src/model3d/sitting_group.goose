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
let SETTEE_CREST_COLS = 72;
let SETTEE_CREST_ROWS = 36;
let SETTEE_CREST_DATA = embed_file("../../design/materials/settee_crest.bin");

let ARMCHAIR_CREST_COLS = 44;
let ARMCHAIR_CREST_ROWS = 24;
let ARMCHAIR_CREST_DATA = embed_file("../../design/materials/armchair_crest.bin");

// Sitting group placement in library plan coordinates (metres, matching build/sitting-group/plan.py).
let SUITE_SETTEE_PLAN = float2 { 7.76, 0.445 };     // back 0.10 m off hall wall, D 0.69 m
let SUITE_TABLE_PLAN = float2 { 7.76, 1.50 };       // 0.37 m off settee front
let SUITE_ARM_L_PLAN = float2 { 7.26, 2.24 };       // facing -82° (8° in toward settee)
let SUITE_ARM_R_PLAN = float2 { 8.26, 2.24 };       // facing -98° (8° in toward settee)

// Builds the whole sitting group into `verts` and `indices` at `floor_y` (bare parquet),
// placed in the board's world frame from library plan coordinates via `along` and `into`
// (render3d::Gpu.room_frame) and `table_plan` (room_shell::LIBRARY.table).
fn sitting_group(verts: Vertex[>..]&, indices: u32[>..]&, floor_y: f32,
                 along: float2, into: float2, table_plan: float2) {
    // Settee facing +Y in plan (toward window wall).
    let settee_at = suite_place(SUITE_SETTEE_PLAN, float2 { 0.0, 1.0 }, along, into, table_plan);
    build_settee(verts, indices, settee_at, floor_y);

    // Two armchairs facing the settee across the table, turned 8° inward.
    let deg_l: f32 = -82.0;
    let a_l = radians(deg_l);
    let arm_l_at = suite_place(SUITE_ARM_L_PLAN, float2 { cos(a_l), sin(a_l) }, along, into, table_plan);
    build_armchair(verts, indices, arm_l_at, floor_y, 0);

    let deg_r: f32 = -98.0;
    let a_r = radians(deg_r);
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
        let steps = if i == n_prof - 2 { 2 } else { 3 };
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

// One domed antique-brass upholstery tack at `center`, axis along unit `nrm`.
fn add_tack(verts: Vertex[>..]&, indices: u32[>..]&, center: float3, nrm: float3, radius: f32, height: f32) {
    let up_hint = if abs(nrm.y) < 0.9 { float3 { 0.0, 1.0, 0.0 } } else { float3 { 1.0, 0.0, 0.0 } };
    let ex = normalize(cross(up_hint, nrm));
    let ey = cross(nrm, ex);
    let segs = 6;
    let base = verts.len as u32;

    // Base ring (flush on trim/upholstery edge), mid dome ring, and dome apex.
    for k in segs {
        let a = TAU * (k as f32) / (segs as f32);
        let d = ex * cos(a) + ey * sin(a);
        verts.push(Vertex { center + d * radius, normalize(d * 0.85 + nrm * 0.52), float2_0, 0.72, MAT_TACK });
    }
    for k in segs {
        let a = TAU * (k as f32) / (segs as f32);
        let d = ex * cos(a) + ey * sin(a);
        verts.push(Vertex {
            center + d * (radius * 0.62) + nrm * (height * 0.72),
            normalize(d * 0.45 + nrm * 0.89),
            float2_0,
            0.94,
            MAT_TACK,
        });
    }
    let apex = base + (2 * segs) as u32;
    verts.push(Vertex { center + nrm * height, nrm, float2_0, 1.0, MAT_TACK });

    for k in segs {
        let k1 = (k + 1) % segs;
        let b0 = base + k as u32;
        let b1 = base + k1 as u32;
        let m0 = base + (segs + k) as u32;
        let m1 = base + (segs + k1) as u32;
        indices.append([b0, b1, m1, b0, m1, m0]);
        indices.append([m0, m1, apex]);
    }
}

// Places evenly spaced domed antique-brass upholstery tacks around a closed outline `line`.
fn tacks_along_line(verts: Vertex[>..]&, indices: u32[>..]&, line: float4[..96]&,
                    off: f32, height: f32, spacing: f32, tilt_up: f32, radius: f32 = 4.2, dome_h: f32 = 2.8) {
    let n = line.len;
    var total: f32 = 0.0;
    for j in n {
        let a = line[j];
        let b = line[(j + 1) % n];
        total += length(float2 { b.x - a.x, b.z - a.z });
    }
    let count = max((total / spacing + 0.5) as i64, 8);
    let step = total / (count as f32);

    var accum:  f32 = 0.0;
    var next_s: f32 = 0.0;
    let cu = cos(tilt_up);
    let su = sin(tilt_up);
    for j in n {
        let a = line[j];
        let b = line[(j + 1) % n];
        let oa = outward(line, j);
        let ob = outward(line, (j + 1) % n);
        let seg_l = length(float2 { b.x - a.x, b.z - a.z });
        guard seg_l > 1e-4 else { continue; }
        while next_s < accum + seg_l && next_s < total - step * 0.25 {
            let t = (next_s - accum) / seg_l;
            let px = a.x + (b.x - a.x) * t;
            let pz = a.z + (b.z - a.z) * t;
            let o = normalize(oa * (1.0 - t) + ob * t);
            let pos = float3 { px + o.x * off, height, pz + o.y * off };
            let nrm = normalize(float3 { o.x * cu, su, o.y * cu });
            add_tack(verts, indices, pos, nrm, radius, dome_h);
            next_s += step;
        }
        accum += seg_l;
    }
}

// Places evenly spaced brass tacks along an open 3D curve (e.g. front arm scroll border).
fn tacks_along_curve(verts: Vertex[>..]&, indices: u32[>..]&, pts: const float3[:],
                     nrm_dir: float3, spacing: f32, radius: f32 = 4.0, dome_h: f32 = 2.6) {
    guard pts.len >= 2 else { return; }
    var total: f32 = 0.0;
    for k in pts.len - 1 { total += length(pts[k + 1] - pts[k]); }
    let count = max((total / spacing + 0.5) as i64, 3);
    let step = total / (count as f32);

    var accum:  f32 = 0.0;
    var next_s: f32 = step * 0.5;
    let nd = normalize(nrm_dir);
    for k in pts.len - 1 {
        let a = pts[k];
        let b = pts[k + 1];
        let seg_l = length(b - a);
        guard seg_l > 1e-4 else { continue; }
        while next_s <= accum + seg_l && next_s <= total - step * 0.25 {
            let t = (next_s - accum) / seg_l;
            let pos = a + (b - a) * t;
            add_tack(verts, indices, pos, nd, radius, dome_h);
            next_s += step;
        }
        accum += seg_l;
    }
}

// Mirrored 3D relief crest mesh built from a baked half-crest (height, sdf) grid
// (same marching-squares outline-clipping pipeline as stove_crest.goose), laid flat in
// the back's local plane (x across, y = depth forward, z = height up) before bend_suite_back.
// Front face uses MAT_CARVED with flat plane normal (atlas supplies full sculptural normal
// & cavity); side walls and back face use MAT_CHAIR.
struct SuiteCrestPt { at: float3, out: float2 }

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
    };
}

fn suite_crest_lerp(a: SuiteCrestPt, b: SuiteCrestPt, t: f32) -> SuiteCrestPt {
    return SuiteCrestPt {
        a.at + (b.at - a.at) * t,
        normalize(a.out + (b.out - a.out) * t + float2 { 1e-6, 0.0 }),
    };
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
                        float3 { sgn * p.at.x, back_d + 10.0 + p.at.z, base_v + p.at.y },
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
                    verts.push(Vertex {
                        float3 { sgn * p.at.x, back_d, base_v + p.at.y },
                        float3 { 0.0, -1.0, 0.0 },
                        float2 { sgn * p.at.x, p.at.y },
                        0.82,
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
                    let na = normalize(float3 { sgn * a.out.x, 0.0, a.out.y });
                    let nc = normalize(float3 { sgn * c.out.x, 0.0, c.out.y });
                    let w0 = verts.len as u32;
                    verts.push(Vertex { float3 { sgn * a.at.x, back_d + 10.0 + a.at.z, base_v + a.at.y }, na, float2 { a.at.x, a.at.y }, 0.86, MAT_CHAIR });
                    verts.push(Vertex { float3 { sgn * a.at.x, back_d, base_v + a.at.y }, na, float2 { a.at.x, 0.0 }, 0.65, MAT_CHAIR });
                    verts.push(Vertex { float3 { sgn * c.at.x, back_d, base_v + c.at.y }, nc, float2 { c.at.x, 0.0 }, 0.65, MAT_CHAIR });
                    verts.push(Vertex { float3 { sgn * c.at.x, back_d + 10.0 + c.at.z, base_v + c.at.y }, nc, float2 { c.at.x, c.at.y }, 0.86, MAT_CHAIR });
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
    lathe_path(ppath, 16, foot_c);
    sweep(verts, indices, pp, ppath, MAT_CHAIR);

    // 4. Decorative antique-brass tacks framing BOTH the inner and outer seams of the
    //    wood arm stump and arcing around the top of the scroll volute (matching concept).
    var inner_tacks: float3[..24] = [];
    var outer_tacks: float3[..24] = [];
    for k in 0..14 {
        let q = curve[k];
        inner_tacks.push(float3 { q.x - sx * (q.w * 0.82), q.y, q.z + 5.0 });
        outer_tacks.push(float3 { q.x + sx * (q.w * 0.82), q.y, q.z + 4.0 });
    }
    tacks_along_curve(verts, indices, inner_tacks[..], float3 { -sx * 0.45, 0.12, 0.88 }, 13.0, 3.6, 2.4);
    tacks_along_curve(verts, indices, outer_tacks[..], float3 { sx * 0.50, 0.10, 0.86 }, 13.0, 3.6, 2.4);
    // Arc of brass tacks crowning the top/outer rim of the wooden scroll volute.
    var vol_tacks: float3[..16] = [];
    for k in 2..15 {
        let q = vcurve[k];
        let dx = q.x - sx * (vx + 8.0);
        let dy = q.y - (arm_y - 22.0);
        let d2 = normalize(float2 { dx, dy } + float2 { 1e-4, 0.0 });
        vol_tacks.push(float3 { q.x + d2.x * (q.w * 0.92), q.y + d2.y * (q.w * 0.92), q.z + 3.0 });
    }
    tacks_along_curve(verts, indices, vol_tacks[..], float3 { sx * 0.18, 0.35, 0.92 }, 12.0, 3.4, 2.3);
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

// Builds an inset seat-cushion outline from the full seat-rail `line`: keeps the front and
// rear rails intact while pulling the left/right side spans cleanly inside the upholstered
// arms (`side_inset` mm) so the seat cushion never pokes through the outer arm panels.
fn inset_seat_sides(out: float4[..96]&, line: float4[..96]&,
                    side_inset: f32, x_min: f32, z_back: f32, z_front: f32) {
    for q in line {
        let ax = abs(q.x);
        let in_x = model3d::ease(x_min - 55.0, x_min, ax);
        let in_z = model3d::ease(z_back - 35.0, z_back + 25.0, q.z)
                 * (1.0 - model3d::ease(z_front - 55.0, z_front + 15.0, q.z));
        let pull = side_inset * in_x * in_z;
        let sx: f32 = if q.x >= 0.0 { 1.0 } else { -1.0 };
        out.push(float4 { sx * max(ax - pull, 0.0), q.y, q.z, q.w });
    }
}

// A plump, watertight, barrel-rolled upholstered arm whose base locks directly onto the exact
// curved seat rail `line` (so brass side nails sit snugly in the plump outer panel with zero gap),
// and whose generous barrel roll centres cleanly above and around the wooden scroll volute.
fn closed_barrel_arm(verts: Vertex[>..]&, indices: u32[>..]&, sx: f32,
                     line:   float4[..96]&, inner_off: f32, roll_out: f32,
                     seat_y: f32, arm_y: f32, back_z: f32, front_z: f32,
                     back_lean_deg: f32, rear_roll_taper: f32) {
    let roll_r: f32 = 52.0;
    let roll_cy = arm_y - roll_r;
    let lean_tan = tan(radians(back_lean_deg));

    // Build canonical 24-point closed CCW profile relative to rail_x = 0:
    // x = 0 is the exact outer seat rail centreline; negative is toward seat centre, positive outward.
    // Bottom outer edge sits at +16.5 mm right onto the brass tacks (+15.0 mm) and swells plumply
    // up into the centered barrel roll (roll_cx near +6..+10 mm so the roll crowns symmetrically
    // over the carved wooden scroll volute when viewed from the front).
    var prof: float2[..32] = [];
    prof.push(float2 { -inner_off - 20.0, seat_y - 12.0 });
    prof.push(float2 { 16.5, seat_y - 4.0 });
    let roll_cx = roll_out - roll_r;
    prof.push(float2 { 21.0, seat_y + 24.0 });
    prof.push(float2 { 23.0, seat_y + 68.0 });
    prof.push(float2 { 24.0, seat_y + 118.0 });
    prof.push(float2 { 25.0, roll_cy - 34.0 });
    // 13-point circular barrel roll from -55 deg around outer/top/inner to +215 deg.
    let roll_steps = 12;
    let deg_s: f32 = -55.0;
    let deg_e: f32 = 215.0;
    let a_start = radians(deg_s);
    let a_end = radians(deg_e);
    for k in roll_steps + 1 {
        let a = a_start + (a_end - a_start) * (k as f32) / (roll_steps as f32);
        prof.push(float2 { roll_cx + roll_r * cos(a), roll_cy + roll_r * sin(a) });
    }
    // Gently padded inner arm wall descending cleanly into the seat cushion.
    prof.push(float2 { -inner_off + 6.0, seat_y + 110.0 });
    prof.push(float2 { -inner_off + 2.0, seat_y + 56.0 });
    prof.push(float2 { -inner_off - 4.0, seat_y + 14.0 });
    // Close back to the first point for clean UV/normal seam.
    prof.push(prof[0]);

    let np = prof.len;
    // Cumulative arc length around the profile for uniform 1:1 tapestry UVs.
    var arc_s:   f32[..32] = [];
    var total_s: f32       = 0.0;
    for ip in np {
        if ip > 0 { total_s += length(prof[ip] - prof[ip - 1]); }
        arc_s.push(total_s);
    }

    // Internal centerline spine for smooth domed front bolster & closed rear cap
    // (each profile point pulls smoothly toward its own internal y-matched spine point,
    // staying strictly inside the non-convex cross-section).
    var spine_x: f32[..32] = [];
    for ip in np {
        let h_share = model3d::ease(seat_y + 60.0, roll_cy, prof[ip].y);
        let cx = (-inner_off * 0.45) * (1.0 - h_share) + roll_cx * h_share;
        spine_x.push(cx);
    }

    // Outward 2D profile normals (CCW winding => outward normal is (ty, -tx)).
    var n2_x: f32[..32] = [];
    var n2_y: f32[..32] = [];
    for ip in np {
        let p_prev = if ip == 0 { prof[np - 2] } else { prof[ip - 1] };
        let p_next = if ip == np - 1 { prof[1] } else { prof[ip + 1] };
        let t = p_next - p_prev;
        let n2 = normalize(float2 { t.y, -t.x });
        n2_x.push(n2.x);
        n2_y.push(n2.y);
    }

    // Longitudinal rings: 1 rear closure + 12 main body rings + 3 domed front bolster rings + 1 front closure.
    let body_rings = 12;
    let total_rings = 1 + (body_rings + 1) + 4;
    let base = verts.len;

    for r in total_rings {
        var tz:      f32 = 0.0;
        var z_extra: f32 = 0.0;
        var shrink:  f32 = 1.0;
        var nz_bias: f32 = 0.0;

        if r == 0 {
            tz = 0.0;
            z_extra = -4.0;
            shrink = 0.08;
            nz_bias = -1.0;
        } else if r <= body_rings + 1 {
            tz = (r - 1) as f32 / (body_rings as f32);
            z_extra = 0.0;
            shrink = 1.0;
            nz_bias = 0.0;
        } else {
            let dr = r - (body_rings + 1); // 1..4
            tz = 1.0;
            let f_t = (dr as f32) / 4.0;
            // Smooth spherical bolster dome (+14 mm forward).
            let ang = f_t * (PI * 0.5);
            z_extra = 14.0 * sin(ang);
            shrink = max(cos(ang), 0.04);
            nz_bias = sin(ang);
        }

        let z_base = back_z + (front_z - back_z) * tz + z_extra;
        // Exact outer seat-rail X at this Z so the lower arm panel hugs every brass side tack.
        let rail_x = rail_x_at_z(line, clamp(z_base, back_z, front_z));
        let flare = 3.0 * tz;
        let rise = 6.0 * sin(tz * PI * 0.85);
        // Slant the rear of the arm to match the leaning back frame, and gently taper the upper
        // barrel roll inward at the rear so it tucks cleanly against the front of the back stile
        // without ever poking past or through the show-wood frame.
        let rear_w = 1.0 - model3d::ease(0.0, 0.55, tz);
        let rear_taper = rear_roll_taper * (1.0 - model3d::ease(0.0, 0.30, tz));

        for ip in np {
            let p = prof[ip];
            let cx = spine_x[ip];
            let cy = clamp(p.y, seat_y + 10.0, roll_cy);
            let lx = cx + (p.x - cx) * shrink;
            let ly = cy + (p.y - cy) * shrink;
            let h_share = model3d::ease(seat_y, arm_y, ly);
            let roll_share = model3d::ease(seat_y + 90.0, arm_y, ly);
            let px = sx * (rail_x + lx + flare * h_share - rear_taper * roll_share);
            let py = ly + rise * h_share;
            let pz = z_base - rear_w * max(py - seat_y, 0.0) * lean_tan;

            let n_rad = float3 { sx * n2_x[ip], n2_y[ip], 0.0 };
            let nrm = normalize(n_rad * max(shrink, 0.15) + float3 { 0.0, 0.0, nz_bias });
            let ao = 0.64 + 0.36 * h_share;
            // Arc-length UV: z along arm + arc_s around cross-section (uniform 1:1 floral scale).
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
// of the seat apron and directly into the lower stile of the bent back frame.
fn joined_rear_leg(verts: Vertex[>..]&, indices: u32[>..]&, sx: f32,
                   foot_x: f32, foot_z: f32, rail_x: f32, rail_y: f32, rail_z: f32,
                   back_lo: float3, back_hi: float3, uv_off: float2) {
    let pts: float4[7] = [
        float4 { sx * foot_x, 0.0, foot_z, 11.5 },
        float4 { sx * (foot_x + 0.30 * (rail_x - foot_x)), rail_y * 0.25, foot_z + 0.34 * (rail_z - foot_z), 13.0 },
        float4 { sx * (foot_x + 0.65 * (rail_x - foot_x)), rail_y * 0.56, foot_z + 0.68 * (rail_z - foot_z), 15.0 },
        float4 { sx * rail_x, rail_y * 0.88, rail_z, 17.5 },
        float4 { sx * rail_x, rail_y + 10.0, rail_z + 2.0, 17.5 },
        float4 { back_lo.x, back_lo.y, back_lo.z, 16.5 },
        float4 { back_hi.x, back_hi.y, back_hi.z, 14.0 },
    ];
    var curve: float4[..96] = [];
    smooth_open(curve, pts[..], 3);
    var s: Spine = [];
    for k in curve.len {
        let w = curve[k].w;
        s.push(rib(curve[..], k, false, float3 { 0.0, 0.0, 1.0 }, float2 { w, w * 1.25 }, 0.62));
    }
    let from = verts.len;
    bar(verts, indices, s, MAT_CHAIR);
    under_seat(verts, from);
    shift_uv(verts, from, uv_off);
}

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
// features central cupid's-bow dip at u=0, rising to wave arches, concave shoulder,
// upturned shoulder scroll lobe, and lower stiles descending right onto the rear seat rail.
let SETTEE_BACK_HALF: float2[15] = [
    float2 { 0.0, 440.0 }, float2 { 85.0, 456.0 }, float2 { 195.0, 464.0 }, float2 { 320.0, 454.0 },
    float2 { 445.0, 430.0 }, float2 { 548.0, 436.0 }, float2 { 610.0, 418.0 }, float2 { 628.0, 355.0 },
    float2 { 618.0, 250.0 }, float2 { 604.0, 145.0 }, float2 { 596.0, 58.0 }, float2 { 576.0, 6.0 },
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
    var path: Path = [];
    line_path(path, line);
    var prof: Profile = [];
    turned(prof, APRON[..], 1.0, 0.0);
    let apron_from = verts.len;
    sweep(verts, indices, prof, path, MAT_CHAIR);
    for i in apron_from..verts.len {
        let v .= verts[i];
        let foot = settee_apron_foot(v.pos.x, v.pos.z);
        let top_y: f32 = 384.0;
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
    apron_scroll_accent(verts, indices, 0.0, 344.0, 312.0, 130.0, 22.0,
                        float3 { 0.0, 0.0, 1.0 }, float3 { 1.0, 0.0, 0.0 });

    // 2. Plump domed settee seat (sides inset inside the arms so the outer arm panels stay unbroken)
    //    + decorative antique-brass upholstery tacks along the rail.
    var seat_line: float4[..96] = [];
    inset_seat_sides(seat_line, line, 28.0, 595.0, -230.0, 262.0);
    wide_cushion(verts, indices, seat_line, SETTEE_SEAT_PAD[..], 10.0, 440.0, 1.0);
    tacks_along_line(verts, indices, line, 15.0, 386.0, 16.0, 0.25, 4.3, 2.9);

    // 3. Double-beaded show-wood back frame + plump front/rear pads + brass tacks + relief crest.
    let back_y0:   f32 = 408.0;
    let back_z0:   f32 = -255.0;
    let back_lean: f32 = 10.0;
    let back_wrap: f32 = 44.0;
    let back_span: f32 = 640.0;

    let back_from = verts.len;
    var bline: float4[..96] = [];
    closed_line(bline, SETTEE_BACK_HALF[..], 3);
    var bpath: Path = [];
    line_path(bpath, bline);
    var fp: Profile = [];
    turned(fp, FRAME[..], 1.0, 0.0);
    sweep(verts, indices, fp, bpath, MAT_CHAIR);
    grain_along_path(verts, back_from);
    shift_uv(verts, back_from, float2 { 90.0, 420.0 });

    wide_cushion(verts, indices, bline, SETTEE_BACK_FRONT[..], 215.0, 390.0, 1.0);
    wide_cushion(verts, indices, bline, SETTEE_BACK_REAR[..], 215.0, 390.0, -1.0);
    // Brass tacks around the front tapestry-to-wood border (in flat back space, y = depth forward).
    tacks_along_line(verts, indices, bline, -21.0, 7.0, 17.0, 1.25, 3.8, 2.5);
    cord(verts, indices, bline, -23.0, -13.0 - BRAID_R, PI, 2.0 * PI);

    // Sculpted breaking-wave acanthus + central floral bouquet relief crest on top of the cupid's bow.
    carved_crest_mesh(verts, indices,
                      SETTEE_CREST_DATA[..], SETTEE_CREST_COLS, SETTEE_CREST_ROWS,
                      360.0, 175.0, 34.0, -12.0, 422.0,
                      CELL_SETTEE_CREST);

    bend_suite_back(verts, back_from, back_y0, back_z0, back_lean, back_wrap, back_span);

    // 4. Plump closed barrel arms + continuous 3D scroll facings -> cabriole front legs + joined rear legs.
    for side in 2 {
        let sx: f32 = if side == 0 { 1.0 } else { -1.0 };
        closed_barrel_arm(verts, indices, sx, line, 48.0, 62.0, 384.0, 630.0, -214.0, 260.0, back_lean, 24.0);
        continuous_arm_leg(verts, indices, sx, 648.0, 636.0, 268.0, 286.0, 600.0, 360.0, false,
                           float2 { 110.0 * side, 75.0 * side });
        let back_lo = suite_back_point(sx * 594.0, 32.0, -4.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        let back_hi = suite_back_point(sx * 604.0, 118.0, -4.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        joined_rear_leg(verts, indices, sx, 598.0, -326.0, 594.0, 370.0, -248.0,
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
// narrowing into an inward waist above the arms, then sweeping cleanly down onto the rear seat rail.
let ARMCHAIR_BACK_HALF: float2[15] = [
    float2 { 0.0, 535.0 }, float2 { 88.0, 530.0 }, float2 { 168.0, 512.0 }, float2 { 236.0, 476.0 },
    float2 { 282.0, 424.0 }, float2 { 296.0, 360.0 }, float2 { 284.0, 288.0 }, float2 { 254.0, 218.0 },
    float2 { 232.0, 152.0 }, float2 { 236.0, 88.0 }, float2 { 240.0, 32.0 }, float2 { 218.0, 2.0 },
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
    var path: Path = [];
    line_path(path, line);
    var prof: Profile = [];
    turned(prof, APRON[..], 1.0, 0.0);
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

    // 2. Plump domed seat (sides inset inside the arms so the outer arm panels stay unbroken)
    //    + decorative antique-brass upholstery tacks along the rail.
    var seat_line: float4[..96] = [];
    inset_seat_sides(seat_line, line, 28.0, 232.0, -210.0, 226.0);
    wide_cushion(verts, indices, seat_line, ARMCHAIR_SEAT_PAD[..], 8.0, 100.0, 1.0);
    tacks_along_line(verts, indices, line, 15.0, 384.5, 15.0, 0.25, 4.2, 2.8);

    // 3. Deeply waisted spoon-back + plump front & rear pads + brass tacks + Rococo cartouche crest.
    let back_y0:   f32 = 394.0;
    let back_z0:   f32 = -242.0;
    let back_lean: f32 = 12.0;
    let back_wrap: f32 = 28.0;
    let back_span: f32 = 296.0;

    let back_from = verts.len;
    var bline: float4[..96] = [];
    closed_line(bline, ARMCHAIR_BACK_HALF[..], 3);
    var bpath: Path = [];
    line_path(bpath, bline);
    var fp: Profile = [];
    turned(fp, FRAME[..], 1.0, 0.0);
    sweep(verts, indices, fp, bpath, MAT_CHAIR);
    grain_along_path(verts, back_from);
    shift_uv(verts, back_from, float2 { 130.0 + 190.0 * which, 360.0 });

    wide_cushion(verts, indices, bline, SETTEE_BACK_FRONT[..], 265.0, 60.0, 1.0);
    wide_cushion(verts, indices, bline, SETTEE_BACK_REAR[..], 265.0, 60.0, -1.0);
    tacks_along_line(verts, indices, bline, -21.0, 7.0, 16.0, 1.25, 3.8, 2.5);
    cord(verts, indices, bline, -23.0, -13.0 - BRAID_R, PI, 2.0 * PI);

    // Sculpted Rococo cartouche crest on the spoon-back's crown.
    carved_crest_mesh(verts, indices,
                      ARMCHAIR_CREST_DATA[..], ARMCHAIR_CREST_COLS, ARMCHAIR_CREST_ROWS,
                      176.0, 96.0, 26.0, -12.0, 508.0,
                      CELL_ARMCHAIR_CREST);

    bend_suite_back(verts, back_from, back_y0, back_z0, back_lean, back_wrap, back_span);

    // 4. Plump barrel arms following the exact curved side rail + continuous 3D scroll facings ->
    //    cabriole front legs + continuous sabre rear legs joined directly into the back stiles.
    for side in 2 {
        let sx: f32 = if side == 0 { 1.0 } else { -1.0 };
        closed_barrel_arm(verts, indices, sx, line, 44.0, 58.0, 382.0, 630.0, -212.0, 224.0, back_lean, 40.0);
        continuous_arm_leg(verts, indices, sx, 292.0, 290.0, 232.0, 250.0, 600.0, 358.0, true,
                           float2 { 150.0 * side + 270.0 * which, 50.0 * side });
        let back_lo = suite_back_point(sx * 238.0, 36.0, -4.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        let back_hi = suite_back_point(sx * 234.0, 118.0, -4.0, back_y0, back_z0, back_lean, back_wrap, back_span);
        joined_rear_leg(verts, indices, sx, 244.0, -330.0, 236.0, 370.0, -230.0,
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
    let segs = 72;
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

    // Top surface cap (y = 690 mm) with 2 concentric rings: wood grain (v) runs lengthwise
    // along the oval's long axis (x), and across-grain (u) stays inside the central plank of
    // table_albedo (uv.x near 0.5) so no plank seam line crosses the table top.
    let top_uv_c = float2 { 315.0, 368.0 };
    let top_c = verts.len as u32;
    verts.push(Vertex { float3 { 0.0, 690.0, 0.0 }, float3 { 0.0, 1.0, 0.0 }, top_uv_c, 1.0, MAT_CHAIR });
    let ring1_base = verts.len as u32;
    for k in segs {
        let q = top_line[k];
        let px = q.x * 0.55;
        let pz = q.z * 0.55;
        verts.push(Vertex { float3 { px, 690.0, pz }, float3 { 0.0, 1.0, 0.0 }, float2 { top_uv_c.x + pz * 0.24, top_uv_c.y + px * 0.45 }, 1.0, MAT_CHAIR });
    }
    let ring2_base = verts.len as u32;
    for k in segs {
        let q = top_line[k];
        verts.push(Vertex { float3 { q.x, 690.0, q.z }, float3 { 0.0, 1.0, 0.0 }, float2 { top_uv_c.x + q.z * 0.24, top_uv_c.y + q.x * 0.45 }, 1.0, MAT_CHAIR });
    }
    for k in segs {
        let k1 = (k + 1) % segs;
        let r1a = ring1_base + k as u32;
        let r1b = ring1_base + k1 as u32;
        let r2a = ring2_base + k as u32;
        let r2b = ring2_base + k1 as u32;
        indices.append([top_c, r1b, r1a]);
        indices.append([r1a, r1b, r2b, r1a, r2b, r2a]);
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
        lathe_path(fppath, 14, pad_c);
        sweep(verts, indices, fpp, fppath, MAT_CHAIR);
    }

    // 4. Turned central finial hub on the X-stretcher.
    var fin_p: Profile = [];
    turned(fin_p, SOFA_FINIAL[..], 1.0, 0.0);
    var fin_path: Path = [];
    lathe_path(fin_path, 24);
    sweep(verts, indices, fin_p, fin_path, MAT_CHAIR);

    place_suite_piece(verts, indices, first, first_index, at, floor_y);
}
