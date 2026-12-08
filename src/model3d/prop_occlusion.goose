// The light the props hide from one another and from themselves, baked once per mesh
// (task 120): for each vertex of the games table, its chairs and the sitting group, rays
// over the hemisphere round its normal, cosine-weighted, against the props' own triangles
// within a reach; what is open of the hemisphere, and the mean open direction. The room's
// probe grid (room_light) holds the walls and the floor but none of these props, so the
// shell is no part of this and the reach spans each group: a vertex's light from the room
// is the grid's toward its open direction, times how much is open. The windows' sky, which
// the grid keeps apart, it takes times how much of the windows it sees: rays toward cells
// of their glass, with no reach, each weighed as the light it would bring (task 145). What
// the hidden rays meet of the chairs' cloth brings that cloth's own light back (task 147).
// No graphics.
namespace prop_occlusion;
import std;
import vec;
import math;

// The triangles' grid: cubes of CELL_SIDE world units (about 1.6 cm) over the props'
// bounds, each listing the triangles whose bounds touch it.
let CELL_SIDE: f32 = 0.5;
let MAX_CELLS = 8000000;

// Hits nearer than this (world units, about 1.6 mm) aren't counted: a vertex touching
// another piece or just inside it (the bead's top row under the table's slab) would see
// nothing, and its dark value spread across its triangles as a dashed line.
let NEAREST_HIT: f32 = 0.05;

// One triangle as the ray test reads it: its first corner and its two edges from it.
struct Triangle { a: float3, ab: float3, ac: float3 }

// A ray's nearest hit on one triangle at a distance under `far`, or `far` (Moller and
// Trumbore's test, both faces).
fn hit(t: Triangle&, o: float3, d: float3, far: f32) -> f32 {
    let p = cross(d, t.ac);
    let det = dot(t.ab, p);
    guard abs(det) > 1e-12 else { return far; }
    let inv = 1.0 / det;
    let s = o - t.a;
    let u = dot(s, p) * inv;
    guard u >= 0.0 && u <= 1.0 else { return far; }
    let q = cross(s, t.ab);
    let v = dot(d, q) * inv;
    guard v >= 0.0 && u + v <= 1.0 else { return far; }
    let at = dot(t.ac, q) * inv;
    return if at > NEAREST_HIT && at < far { at } else { far };
}

// How much more a level ray counts toward the open part than a steep one: 1 + HORIZON times
// (1 - |up|)^4. The room's light on the props comes mostly level, from the windows, their lace
// and the walls they light, and what a chair hides is mostly level too: its wings and back
// (task 147).
let HORIZON: f32 = 1.0;

// An integer hash to a float in 0..1, for each vertex's turn of the ray set.
fn hash01(i: u32) -> f32 {
    var x = i * 0x9E3779B1;
    x = (x ^ (x >> 15)) * 0x85EBCA77;
    x = x ^ (x >> 13);
    return (x & 0xFFFFFF) / 16777216.0;
}

// What the bake gives each vertex: the mean open direction (unit, world), the open part of
// the hemisphere, 0 to 1, cosine-weighted and level rays more (HORIZON), and the open share
// of the windows it faces (0 where it faces none). And the cloth its hidden rays meet: that cloth's mean open direction,
// the share of the rays that meet it, each weighed by the open part where it lands, and by
// its windows' share (cloth_sky).
struct Open { dir: float3, open: f32, windows: f32, cloth_dir: float3, cloth: f32, cloth_sky: f32 }

// A cell of a window's glass: its middle, and half its sides across and up (world units).
struct Pane { at: float3, across: float3, up: float3 }

// The bake's counts, for the timing tool.
struct Stats { triangles: i64, cells: i64, listed: i64, rays: i64, tests: i64 }

// Bakes `out[i]` for each of `pos`/`normal`'s vertices from `rays` rays each, against the
// triangles of `indices`, hits farther than `reach` (world units) not counted; the vertices
// `cloth` marks are the chairs' cloth, whose triangles take the hidden rays' bounce (a
// triangle is cloth when its first corner is). And one ray to each of `panes`, the
// windows' glass facing the room along `facing` (unit), to a point the vertex's hash picks
// in the cell, any hit counted: the windows' open share is the seen rays' weight over all
// of theirs, each weighed by its cosine at the vertex and at the glass, times the cell's
// area, over the distance squared (the light it brings from a sky the same everywhere).
fn bake(pos: const float3[:], normal: const float3[:], cloth: const bool[:], indices: const u32[:], rays: i64, reach: f32,
        panes: const Pane[:], facing: float3, out: Open[:], cell: f32 = CELL_SIDE) -> Stats {
    var st = Stats { 0, 0, 0, 0, 0 };
    let tris = indices.len / 3;
    st.triangles = tris;
    // The bounds, a reach past the vertices' on every side, and the grid over them.
    var lo = pos[0];
    var hi = pos[0];
    for p in pos {
        lo = float3 { min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z) };
        hi = float3 { max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z) };
    }
    lo = lo - float3 { cell, cell, cell };
    hi = hi + float3 { cell, cell, cell };
    let nx = (ceil((hi.x - lo.x) / cell)) as i64;
    let ny = (ceil((hi.y - lo.y) / cell)) as i64;
    let nz = (ceil((hi.z - lo.z) / cell)) as i64;
    let cells = nx * ny * nz;
    assert(cells <= MAX_CELLS);
    st.cells = cells;
    var shape:   Triangle[..] = [..tris];
    var lo_cell: i64[..]      = [..3 * tris];
    var hi_cell: i64[..]      = [..3 * tris];
    for k in tris {
        let a = pos[indices[3 * k] as i64];
        let b = pos[indices[3 * k + 1] as i64];
        let c = pos[indices[3 * k + 2] as i64];
        shape.push(Triangle { a, b - a, c - a });
        let tl = float3 { min(a.x, min(b.x, c.x)), min(a.y, min(b.y, c.y)), min(a.z, min(b.z, c.z)) } - lo;
        let th = float3 { max(a.x, max(b.x, c.x)), max(a.y, max(b.y, c.y)), max(a.z, max(b.z, c.z)) } - lo;
        lo_cell.push(clamp((tl.x / cell) as i64, 0, nx - 1));
        lo_cell.push(clamp((tl.y / cell) as i64, 0, ny - 1));
        lo_cell.push(clamp((tl.z / cell) as i64, 0, nz - 1));
        hi_cell.push(clamp((th.x / cell) as i64, 0, nx - 1));
        hi_cell.push(clamp((th.y / cell) as i64, 0, ny - 1));
        hi_cell.push(clamp((th.z / cell) as i64, 0, nz - 1));
    }
    // Each cell's list of triangles, one after another: first counted, then filled.
    var first: u32[..] = [..cells + 1];
    for i in cells + 1 { first.push(0); }
    for k in tris {
        for z in lo_cell[3 * k + 2]..hi_cell[3 * k + 2] + 1 {
            for y in lo_cell[3 * k + 1]..hi_cell[3 * k + 1] + 1 {
                for x in lo_cell[3 * k]..hi_cell[3 * k] + 1 { first[(z * ny + y) * nx + x + 1] += 1; }
            }
        }
    }
    for i in cells { first[i + 1] += first[i]; }
    let listed = first[cells] as i64;
    st.listed = listed;
    var filled: u32[..] = [..cells];
    for i in cells { filled.push(first[i]); }
    var list: u32[..] = [..listed];
    for i in listed { list.push(0); }
    for k in tris {
        for z in lo_cell[3 * k + 2]..hi_cell[3 * k + 2] + 1 {
            for y in lo_cell[3 * k + 1]..hi_cell[3 * k + 1] + 1 {
                for x in lo_cell[3 * k]..hi_cell[3 * k] + 1 {
                    let c = (z * ny + y) * nx + x;
                    list[filled[c] as i64] = k as u32;
                    filled[c] += 1;
                }
            }
        }
    }
    // The last ray that tested each triangle, so a triangle listed in several cells is
    // tested once a ray.
    var tested: u32[..] = [..tris];
    for k in tris { tested.push(0); }
    // The cloth's triangle each hemisphere ray hit on its front (NO_HIT for anything else),
    // for the cloth's bounce once every vertex's open part is known: a ray through a seam
    // onto a cushion's back or underside sees none of its light.
    var hit_tri: u32[..] = [..pos.len * rays];
    var ray_id:  u32     = 0;
    let lift: f32 = 0.002;
    let n_rays = rays as f32;
    for p, i in pos {
        let n = normal[i];
        // A frame round the normal, turned by the vertex's hash.
        let side = if abs(n.y) < 0.9 { float3 { 0.0, 1.0, 0.0 } } else { float3 { 1.0, 0.0, 0.0 } };
        let tx = normalize(cross(side, n));
        let ty = cross(n, tx);
        let turn = hash01(i as u32);
        let o = p + n * lift;
        var open: f32 = 0.0;
        var all:  f32 = 0.0;
        var dir = float3_0;
        for r in rays {
            // Cosine-weighted: uniform over the disc, lifted to the hemisphere.
            let u1 = (r + 0.5) / n_rays;
            let u2 = fract(r * 0.618034 + turn);
            let rad = sqrt(u1);
            let phi = TAU * u2;
            let d = tx * (rad * cos(phi)) + ty * (rad * sin(phi)) + n * sqrt(max(1.0 - u1, 0.0));
            ray_id += 1;
            let t, k = march(shape, first, list, tested, ray_id, lo, cell, nx, ny, nz, o, d, reach, st);
            let flat = 1.0 - abs(d.y);
            let w = 1.0 + HORIZON * flat * flat * flat * flat;
            all += w;
            var lands = NO_HIT;
            if t < reach {
                let a = indices[3 * k] as i64;
                let b = indices[3 * k + 1] as i64;
                let c = indices[3 * k + 2] as i64;
                if cloth[a] && dot(normal[a] + normal[b] + normal[c], d) < 0.0 { lands = k as u32; }
            } else {
                open += w;
                dir = dir + d;
            }
            hit_tri.push(lands);
        }
        st.rays += rays;
        let ju = 2.0 * hash01(i as u32 + 0x68E31DA4) - 1.0;
        let jv = 2.0 * hash01(i as u32 + 0x1B56C4E9) - 1.0;
        var seen_w: f32 = 0.0;
        var all_w:  f32 = 0.0;
        for &pn in panes {
            let v = pn.at + pn.across * ju + pn.up * jv - o;
            let far = length(v);
            let d = v / far;
            let cos_here = dot(n, d);
            let cos_there = -dot(facing, d);
            guard cos_here > 0.0 && cos_there > 0.0 else { continue; }
            let w = cos_here * cos_there * length(pn.across) * length(pn.up) / (far * far);
            all_w += w;
            ray_id += 1;
            st.rays += 1;
            let t, k = march(shape, first, list, tested, ray_id, lo, cell, nx, ny, nz, o, d, far, st, true);
            if t >= far { seen_w += w; }
        }
        let len = length(dir);
        out[i] = Open { if len > 1e-4 { dir / len } else { n }, open / all, if all_w > 0.0 { seen_w / all_w } else if panes.len == 0 { open / all } else { 0.0 }, n, 0.0, 0.0 };
    }
    // The cloth's own bounce: each hidden ray that lands on cloth brings that cloth's light,
    // which the shader takes as the room's here toward the cloth's open direction, times the
    // open part and the windows' share where it lands (its triangle's corners' mean).
    for i in pos.len {
        var share: f32 = 0.0;
        var sky:   f32 = 0.0;
        var toward = float3_0;
        for r in rays {
            let k = hit_tri[i * rays + r];
            guard k != NO_HIT else { continue; }
            let a = indices[3 * (k as i64)] as i64;
            let b = indices[3 * (k as i64) + 1] as i64;
            let c = indices[3 * (k as i64) + 2] as i64;
            share += (out[a].open + out[b].open + out[c].open) / 3.0;
            sky += (out[a].windows + out[b].windows + out[c].windows) / 3.0;
            toward = toward + out[a].dir * out[a].open + out[b].dir * out[b].open + out[c].dir * out[c].open;
        }
        let len = length(toward);
        out[i].cloth_dir = if len > 1e-6 { toward / len } else { normal[i] };
        out[i].cloth = share / n_rays;
        out[i].cloth_sky = sky / n_rays;
    }
    smooth(out, normal, indices);
    return st;
}

// Each vertex's open part, direction, windows' share and cloth averaged with those of the
// vertices it shares a triangle with, once: in a tight crease nearly every ray is hidden, and the
// few open ones differ from vertex to vertex, so a row along it read as a dashed line.
fn smooth(out: Open[:], normal: const float3[:], indices: const u32[:]) {
    var sum: float4[..] = [..out.len];
    for o in out { sum.push(float4 { o.dir.x * o.open, o.dir.y * o.open, o.dir.z * o.open, o.open }); }
    var windows: f32[..] = [..out.len];
    for o in out { windows.push(o.windows); }
    var cloth: float4[..] = [..out.len];
    for o in out { cloth.push(float4 { o.cloth_dir.x * o.cloth, o.cloth_dir.y * o.cloth, o.cloth_dir.z * o.cloth, o.cloth }); }
    var cloth_sky: f32[..] = [..out.len];
    for o in out { cloth_sky.push(o.cloth_sky); }
    var weight: f32[..] = [..out.len];
    for o in out { weight.push(1.0); }
    for k in indices.len / 3 {
        for e in 3 {
            let a = indices[3 * k + e] as i64;
            let b = indices[3 * k + (e + 1) % 3] as i64;
            let oa = out[a];
            let ob = out[b];
            sum[a] = sum[a] + float4 { ob.dir.x * ob.open, ob.dir.y * ob.open, ob.dir.z * ob.open, ob.open };
            sum[b] = sum[b] + float4 { oa.dir.x * oa.open, oa.dir.y * oa.open, oa.dir.z * oa.open, oa.open };
            windows[a] += ob.windows;
            windows[b] += oa.windows;
            cloth[a] = cloth[a] + float4 { ob.cloth_dir.x * ob.cloth, ob.cloth_dir.y * ob.cloth, ob.cloth_dir.z * ob.cloth, ob.cloth };
            cloth[b] = cloth[b] + float4 { oa.cloth_dir.x * oa.cloth, oa.cloth_dir.y * oa.cloth, oa.cloth_dir.z * oa.cloth, oa.cloth };
            cloth_sky[a] += ob.cloth_sky;
            cloth_sky[b] += oa.cloth_sky;
            weight[a] += 1.0;
            weight[b] += 1.0;
        }
    }
    for i in out.len {
        let s = sum[i];
        let d = float3 { s.x, s.y, s.z };
        let len = length(d);
        let c = cloth[i];
        let cd = float3 { c.x, c.y, c.z };
        let clen = length(cd);
        out[i] = Open { if len > 1e-4 { d / len } else { normal[i] }, s.w / weight[i], windows[i] / weight[i],
                        if clen > 1e-6 { cd / clen } else { normal[i] }, c.w / weight[i], cloth_sky[i] / weight[i] };
    }
}

let NO_HIT: u32 = 0xFFFFFFFF;

// The nearest hit along o + d·t under `far` and its triangle (-1 for none), walking the grid's cells in the ray's order
// (Amanatides and Woo) and stopping in the first cell whose nearest hit lies inside it; with
// `any_hit` at the first hit found, wherever it lies.
fn march(shape: Triangle[..]&, first: u32[..]&, list: u32[..]&, tested: u32[..]&, ray_id: u32, lo: float3, cell: f32, nx: i64, ny: i64,
         nz: i64, o: float3, d: float3, far: f32, st: Stats&, any_hit: bool = false) -> f32, i64 {
    let g = (o - lo) / cell;
    var x = clamp(floor(g.x) as i64, 0, nx - 1);
    var y = clamp(floor(g.y) as i64, 0, ny - 1);
    var z = clamp(floor(g.z) as i64, 0, nz - 1);
    let big: f32 = 1e30;
    let sx:  i64 = if d.x > 0.0 { 1 } else { -1 };
    let sy:  i64 = if d.y > 0.0 { 1 } else { -1 };
    let sz:  i64 = if d.z > 0.0 { 1 } else { -1 };
    let dx = if abs(d.x) > 1e-9 { cell / abs(d.x) } else { big };
    let dy = if abs(d.y) > 1e-9 { cell / abs(d.y) } else { big };
    let dz = if abs(d.z) > 1e-9 { cell / abs(d.z) } else { big };
    // The distances to the first cell walls crossed on each axis.
    var tx = if abs(d.x) > 1e-9 { ((if d.x > 0.0 { (x + 1) as f32 } else { x as f32 }) - g.x) * cell / d.x } else { big };
    var ty = if abs(d.y) > 1e-9 { ((if d.y > 0.0 { (y + 1) as f32 } else { y as f32 }) - g.y) * cell / d.y } else { big };
    var tz = if abs(d.z) > 1e-9 { ((if d.z > 0.0 { (z + 1) as f32 } else { z as f32 }) - g.z) * cell / d.z } else { big };
    var best = far;
    var best_k: i64 = -1;
    while true {
        let c = (z * ny + y) * nx + x;
        let j0 = first[c] as i64;
        let j1 = first[c + 1] as i64;
        for j in j0..j1 {
            let k = list[j] as i64;
            guard tested[k] != ray_id else { continue; }
            tested[k] = ray_id;
            st.tests += 1;
            let t = hit(shape[k], o, d, best);
            if t < best {
                best = t;
                best_k = k;
            }
        }
        let exit = min(tx, min(ty, tz));
        guard best > exit && exit < far && !(any_hit && best < far) else { break; }
        if tx <= ty && tx <= tz {
            x += sx;
            tx += dx;
            guard x >= 0 && x < nx else { break; }
        } else if ty <= tz {
            y += sy;
            ty += dy;
            guard y >= 0 && y < ny else { break; }
        } else {
            z += sz;
            tz += dz;
            guard z >= 0 && z < nz else { break; }
        }
    }
    return best, best_k;
}
