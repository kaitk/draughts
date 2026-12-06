// Seamless baked ground tiles for the manor park outside the library (task 134, step 4):
// 2.4 m x 2.4 m at 512 x 512 with a full 10-level linear-light mip chain, sampled with
// 8x anisotropy in shaders::PARK_FN. Keeping grass and autumn maple leaves in separate
// tiles lets non-autumn seasons render pure grass while autumn blends natural wind-blown
// leaf drifts smoothly from 6 m to 110 m with no procedural-oval soup cutoff.
//
// Three RGBA8 textures (GROUND_SIDE square, GROUND_MIPS levels):
//   grass_alb: RGB sqrt(linear) grass/thatch albedo, A blade-tip height (0 thatch, 1 tip).
//   leaf_alb:  RGB sqrt(linear) Norway maple leaf carpet albedo (reusing leaf_atlas::leaf_of
//              and leaf_atlas::inside), A leaf coverage (0..1, premultiplied in mip averaging).
//   ground_nrm: RG tilted/curled leaf normal (nx, nz in 0..1), B roughness (Toksvig-widened
//               across mips), A contact AO between leaves.
namespace view_out;
import std;
import vec;
import math;

let GROUND_SIDE = 512;
let GROUND_MIPS = 10;
let GROUND_TILE: f32 = 2.4;

fn ground_bytes() -> i64 {
    var sum = 0;
    for level in GROUND_MIPS { sum += 4 * (GROUND_SIDE >> level) * (GROUND_SIDE >> level); }
    return sum;
}

fn pg_mix(x: u64) -> u64 {
    var z = x + 0x9E3779B97F4A7C15;
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EB;
    return z ^ (z >> 31);
}

fn pg_hash(x: i64, y: i64, seed: u64) -> f32 {
    let h = pg_mix((x as u64) * 374761393 + (y as u64) * 668265263 + seed * 1442695041);
    return ((h >> 40) as f32) / 16777216.0;
}

// Periodic smooth value noise over an `n`-texel tile with `cells` periods across it.
fn pg_noise(fx: f32, fy: f32, cells: i64, seed: u64, n: i64) -> f32 {
    let sx = fx * (cells as f32) / (n as f32);
    let sy = fy * (cells as f32) / (n as f32);
    let ix = floor(sx) as i64;
    let iy = floor(sy) as i64;
    let tx = sx - ix;
    let ty = sy - iy;
    let ux = tx * tx * (3.0 - 2.0 * tx);
    let uy = ty * ty * (3.0 - 2.0 * ty);
    let x0 = ((ix % cells) + cells) % cells;
    let y0 = ((iy % cells) + cells) % cells;
    let x1 = (x0 + 1) % cells;
    let y1 = (y0 + 1) % cells;
    let a = pg_hash(x0, y0, seed);
    let b = pg_hash(x1, y0, seed);
    let c = pg_hash(x0, y1, seed);
    let d = pg_hash(x1, y1, seed);
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy;
}

fn pg_byte(v: f32) -> u8 { (clamp(v, 0.0, 1.0) * 255.0 + 0.5) as u8 }

fn pg_srgb(r: f32, g: f32, b: f32) -> float3 {
    float3 { model3d::linear(r), model3d::linear(g), model3d::linear(b) }
}

// Pack a linear-light RGBA float4 buffer into RGBA8 (RGB encoded as sqrt(linear) for dark
// precision; A linear) and downsample all GROUND_MIPS levels in linear light.
fn pack_albedo_mips(src: float4[>..]&, premul: bool, out: u8[>..]&) {
    out.resize(ground_bytes(), 0);
    var cur: float4[>..] = [];
    cur.resize(src.len, float4_0);
    for i in src.len {
        let v = src[i];
        if premul {
            cur[i] = float4 { v.x * v.w, v.y * v.w, v.z * v.w, v.w };
        } else {
            cur[i] = v;
        }
    }
    var w = GROUND_SIDE;
    var at = 0;
    for level in GROUND_MIPS {
        for i in w * w {
            let v = cur[i];
            var r = v.x;
            var g = v.y;
            var b = v.z;
            if premul && v.w > 1.0e-4 {
                r /= v.w;
                g /= v.w;
                b /= v.w;
            }
            out[at + 4 * i] = pg_byte(sqrt(max(r, 0.0)));
            out[at + 4 * i + 1] = pg_byte(sqrt(max(g, 0.0)));
            out[at + 4 * i + 2] = pg_byte(sqrt(max(b, 0.0)));
            out[at + 4 * i + 3] = pg_byte(v.w);
        }
        at += 4 * w * w;
        if level + 1 < GROUND_MIPS {
            let nw = w / 2;
            var next: float4[>..] = [];
            next.resize(nw * nw, float4_0);
            for y in nw {
                for x in nw {
                    let i0 = (2 * y) * w + 2 * x;
                    let i1 = i0 + 1;
                    let i2 = i0 + w;
                    let i3 = i2 + 1;
                    next[y * nw + x] = (cur[i0] + cur[i1] + cur[i2] + cur[i3]) * 0.25;
                }
            }
            cur = copy(next);
            w = nw;
        }
    }
}

// Pack tangent-space normal (nx, nz in -1..1), roughness, and AO into RGBA8 and downsample
// all GROUND_MIPS levels with Toksvig variance-to-roughness widening so distant leaves
// never shimmer.
fn pack_normal_mips(src_n: float3[>..]&, src_ra: float2[>..]&, out: u8[>..]&) {
    out.resize(ground_bytes(), 0);
    var cur_n:  float3[>..] = copy(src_n);
    var cur_ra: float2[>..] = copy(src_ra);
    var w = GROUND_SIDE;
    var at = 0;
    for level in GROUND_MIPS {
        for i in w * w {
            let nv = cur_n[i];
            let l = length(nv);
            let n = if l > 1.0e-4 { nv / l } else { float3 { 0.0, 1.0, 0.0 } };
            // Toksvig: shortened mean normal widens roughness in coarser mips.
            let r0 = cur_ra[i].x;
            let tok = if l < 0.999 { (1.0 - l) / max(l, 0.25) } else { 0.0 };
            let r = clamp(sqrt(r0 * r0 + tok * 0.35), 0.15, 0.98);
            out[at + 4 * i] = pg_byte(0.5 + 0.5 * n.x);
            out[at + 4 * i + 1] = pg_byte(0.5 + 0.5 * n.z);
            out[at + 4 * i + 2] = pg_byte(r);
            out[at + 4 * i + 3] = pg_byte(cur_ra[i].y);
        }
        at += 4 * w * w;
        if level + 1 < GROUND_MIPS {
            let nw = w / 2;
            var next_n:  float3[>..] = [];
            var next_ra: float2[>..] = [];
            next_n.resize(nw * nw, float3_0);
            next_ra.resize(nw * nw, float2_0);
            for y in nw {
                for x in nw {
                    let i0 = (2 * y) * w + 2 * x;
                    let i1 = i0 + 1;
                    let i2 = i0 + w;
                    let i3 = i2 + 1;
                    next_n[y * nw + x] = (cur_n[i0] + cur_n[i1] + cur_n[i2] + cur_n[i3]) * 0.25;
                    next_ra[y * nw + x] = (cur_ra[i0] + cur_ra[i1] + cur_ra[i2] + cur_ra[i3]) * 0.25;
                }
            }
            cur_n = copy(next_n);
            cur_ra = copy(next_ra);
            w = nw;
        }
    }
}

// Bake the seamless grass tile, autumn Norway maple leaf carpet tile, and normal/roughness/AO
// tile into the three output buffers (each sized to ground_bytes()).
fn ground_tiles(grass_out: u8[>..]&, leaf_out: u8[>..]&, nrm_out: u8[>..]&) {
    let n = GROUND_SIDE;
    let total = n * n;

    // 1. Grass & thatch tile: gentle autumn manor-park meadow variation + fine blade strokes.
    var grass: float4[>..] = [];
    grass.resize(total, float4_0);
    let turf_olive = pg_srgb(0.28, 0.36, 0.13);
    let turf_warm = pg_srgb(0.39, 0.41, 0.15);
    let turf_thatch = pg_srgb(0.24, 0.23, 0.10);
    let turf_tip = pg_srgb(0.52, 0.52, 0.22);
    for y in n {
        for x in n {
            let fx: f32 = x;
            let fy: f32 = y;
            let macro = pg_noise(fx, fy, 6, 11, n);
            let tuft = pg_noise(fx, fy, 24, 17, n);
            let fine = pg_noise(fx, fy, 96, 23, n);
            let micro = pg_noise(fx, fy, 192, 29, n);
            // Keep value variation calm so grazing angles never read as shadow blotches.
            let h = clamp(0.25 + 0.35 * tuft + 0.25 * fine + 0.15 * micro, 0.0, 1.0);
            var col = lerp(turf_olive, turf_warm, 0.35 + 0.5 * macro);
            col = lerp(turf_thatch, col, 0.35 + 0.65 * h);
            col = lerp(col, turf_tip, 0.22 * model3d::ease(0.65, 1.0, h));
            grass[y * n + x] = float4 { col.x, col.y, col.z, h };
        }
    }
    // Stamp fine grass blades across the tile so close views show crisp directional texture.
    var gseed: u64 = 104729;
    let blade_count = 3200;
    for i in blade_count {
        gseed = pg_mix(gseed);
        let cx = (((gseed >> 40) as f32) / 16777216.0) * (n as f32);
        gseed = pg_mix(gseed);
        let cy = (((gseed >> 40) as f32) / 16777216.0) * (n as f32);
        gseed = pg_mix(gseed);
        let ang = (((gseed >> 40) as f32) / 16777216.0) * TAU;
        gseed = pg_mix(gseed);
        let len_px = 4.0 + 7.0 * (((gseed >> 40) as f32) / 16777216.0);
        gseed = pg_mix(gseed);
        let tone = ((gseed >> 40) as f32) / 16777216.0;
        let dx = cos(ang);
        let dy = sin(ang);
        let bcol = if tone < 0.35 { turf_tip } else if tone < 0.72 { turf_warm } else { turf_olive };
        let steps = (len_px * 1.5) as i64 + 1;
        for s in steps {
            let t = (s as f32) / (steps as f32);
            let px = (((floor(cx + dx * len_px * t) as i64) % n) + n) % n;
            let py = (((floor(cy + dy * len_px * t) as i64) % n) + n) % n;
            let idx = py * n + px;
            let g0 = grass[idx];
            let w = 0.28 * (1.0 - 0.5 * t);
            let c = lerp(float3 { g0.x, g0.y, g0.z }, bcol * (0.85 + 0.3 * t), w);
            grass[idx] = float4 { c.x, c.y, c.z, max(g0.w, 0.5 + 0.5 * t) };
        }
    }

    // 2. Autumn Norway maple leaf carpet tile: stamp 3 layers of real 5-lobed maple leaves
    //    (from leaf_atlas::leaf_of / inside) wrapped seamlessly across all 4 edges.
    var shapes: leaf_atlas::Leaf[leaf_atlas::LEAVES] = [default<leaf_atlas::Leaf>(); leaf_atlas::LEAVES];
    for k in leaf_atlas::LEAVES { shapes[k] = leaf_atlas::leaf_of(k); }

    var leaf: float4[>..] = [];
    var nrm:  float3[>..] = [];
    var ra:   float2[>..] = [];
    leaf.resize(total, float4_0);
    nrm.resize(total, float3 { 0.0, 1.0, 0.0 });
    ra.resize(total, float2 { 0.88, 1.0 });

    // Natural autumn Norway maple fallen-leaf palette (linear): golden yellow, amber-orange,
    // warm copper, russet-red, and weathered brown.
    let pal: float3[6] = [
        pg_srgb(0.76, 0.58, 0.19), // golden yellow
        pg_srgb(0.72, 0.43, 0.14), // warm amber-orange
        pg_srgb(0.64, 0.34, 0.12), // copper-orange
        pg_srgb(0.54, 0.26, 0.11), // russet
        pg_srgb(0.46, 0.33, 0.15), // weathered ochre-brown
        pg_srgb(0.68, 0.50, 0.18), // sunlit honey
    ];

    var lseed: u64 = 8191;
    let leaf_count = 300;
    let px_per_m = (n as f32) / GROUND_TILE;
    for i in leaf_count {
        let layer = (i * 3) / leaf_count; // 0 bottom weathered, 1 mid, 2 top crisp sunlit
        lseed = pg_mix(lseed);
        let cx = (((lseed >> 40) as f32) / 16777216.0) * (n as f32);
        lseed = pg_mix(lseed);
        let cy = (((lseed >> 40) as f32) / 16777216.0) * (n as f32);
        lseed = pg_mix(lseed);
        let rot = (((lseed >> 40) as f32) / 16777216.0) * TAU;
        lseed = pg_mix(lseed);
        let size_m = 0.085 + 0.055 * (((lseed >> 40) as f32) / 16777216.0);
        lseed = pg_mix(lseed);
        let sp_idx = ((lseed >> 40) as i64) % leaf_atlas::LEAVES;
        lseed = pg_mix(lseed);
        let col_r = ((lseed >> 40) as f32) / 16777216.0;
        lseed = pg_mix(lseed);
        let bright = 0.84 + 0.30 * (((lseed >> 40) as f32) / 16777216.0);
        lseed = pg_mix(lseed);
        let tilt_a = (((lseed >> 40) as f32) / 16777216.0) * TAU;
        lseed = pg_mix(lseed);
        let tilt_m = (0.14 + 0.12 * (layer as f32)) * (0.5 + 0.5 * (((lseed >> 40) as f32) / 16777216.0));

        // Bottom layer leans browner/darker; upper layers carry brighter golds and oranges.
        let base_c = if layer == 0 {
            lerp(pal[4], pal[2], col_r * 0.6) * (0.76 * bright)
        } else if layer == 1 {
            let pi = min((col_r * 5.0) as i64, 4);
            pal[pi] * (0.92 * bright)
        } else {
            let pi = if col_r < 0.35 { 0 } else if col_r < 0.68 { 1 } else if col_r < 0.88 { 5 } else { 3 };
            pal[pi] * (1.02 * bright)
        };
        let rough:   f32 = if layer == 0 { 0.72 } else if layer == 1 { 0.56 } else { 0.46 };
        let leaf_ao: f32 = if layer == 0 { 0.68 } else if layer == 1 { 0.85 } else { 0.98 };
        let lf .= shapes[sp_idx];

        let scale_px = size_m * px_per_m;
        let reach = (scale_px * 1.18) as i64 + 3;
        let x0 = floor(cx) as i64;
        let y0 = floor(cy) as i64;
        let cr = cos(rot);
        let sr = sin(rot);
        let tnx = cos(tilt_a) * tilt_m;
        let tnz = sin(tilt_a) * tilt_m;
        let inv_s = 1.0 / scale_px;
        let aa = 1.6 * inv_s;

        for dy in -reach..reach + 1 {
            let wy = (((y0 + dy) % n) + n) % n;
            let ly = (y0 + dy) as f32 + 0.5 - cy;
            for dx in -reach..reach + 1 {
                let lx = (x0 + dx) as f32 + 0.5 - cx;
                // Rotate into leaf frame (foot near (0, -0.15), middle lobe up to +1.0).
                let px = (cr * lx + sr * ly) * inv_s;
                let py = (-sr * lx + cr * ly) * inv_s + 0.28;
                if px < -1.05 || px > 1.05 || py < -0.45 || py > 1.15 { continue; }
                let d = leaf_atlas::inside(lf, float2 { px, py });
                if d < -0.14 { continue; }
                let wx = (((x0 + dx) % n) + n) % n;
                let idx = wy * n + wx;
                // Soft contact shadow rim on whatever lies just beneath this leaf.
                if d < aa {
                    let sh = (1.0 - model3d::ease(-0.12, 0.0, d)) * (if layer == 2 { 0.26 } else { 0.16 });
                    let cur_l = leaf[idx];
                    if cur_l.w > 0.01 {
                        leaf[idx] = float4 { cur_l.x * (1.0 - sh), cur_l.y * (1.0 - sh), cur_l.z * (1.0 - sh), cur_l.w };
                    }
                    ra[idx].y = min(ra[idx].y, 1.0 - sh * 1.2);
                }
                if d <= -aa { continue; }
                let cov = model3d::ease(-aa, aa, d);
                // Subtle midrib/lobe curl and edge browning so leaves have organic depth.
                let edge_t = 1.0 - model3d::ease(0.0, 0.12, d);
                let vein = exp(-abs(px) * 14.0) * model3d::ease(0.0, 0.8, py) * 0.12;
                let curl_x = px * 0.22;
                let curl_z = (py - 0.35) * 0.18;
                let lnx = tnx + cr * curl_x - sr * curl_z;
                let lnz = tnz + sr * curl_x + cr * curl_z;
                let ln = normalize(float3 { lnx, 1.0, lnz });
                var lc = base_c * (1.0 - 0.14 * edge_t + vein);
                // Occasional subtle dark autumn speckle near leaf base.
                if sp_idx >= 6 && length(float2 { px - 0.15, py - 0.42 }) < 0.09 {
                    lc = lc * 0.35;
                }
                let prev = leaf[idx];
                let out_a = cov + prev.w * (1.0 - cov);
                let w_new = if out_a > 1.0e-4 { cov / out_a } else { 1.0 };
                let out_c = lerp(float3 { prev.x, prev.y, prev.z }, lc, w_new);
                leaf[idx] = float4 { out_c.x, out_c.y, out_c.z, out_a };
                nrm[idx] = normalize(lerp(nrm[idx], ln, cov));
                ra[idx] = float2 { lerp(ra[idx].x, rough, cov), lerp(ra[idx].y, leaf_ao, cov) };
            }
        }
    }

    pack_albedo_mips(grass, false, grass_out);
    pack_albedo_mips(leaf, true, leaf_out);
    pack_normal_mips(nrm, ra, nrm_out);
}

// Near-ground 3D instanced grass tufts and curled Norway maple leaves (task 134, step 3):
// built once at room setup into flat float4 arrays (zero per-frame allocation) for 2..12 m
// outside the library windows, clustered around the hero maple's roots (-2.2, -7.6) and
// along the house foundation so the close-by ground has real 3D silhouette and relief.
let NEAR_HERO_X: f32 = -2.2;
let NEAR_HERO_Z: f32 = -7.6;

fn near_roll(seed: u64&) -> f32 {
    seed = pg_mix(seed);
    return ((seed >> 40) as f32) / 16777216.0;
}

// Smooth root-collar mound height (metres) around the hero maple trunk flare so 3D grass
// tufts and fallen leaves wrap naturally over the trunk's base.
fn near_mound_y(ax: f32, az: f32, hero: float2) -> f32 {
    let dx = ax - hero.x;
    let dz = az - hero.y;
    let d = sqrt(dx * dx + dz * dz);
    return 0.12 * exp(-(d / 1.55) * (d / 1.55));
}

// The sun on the near lawn (0..1) less close against the house wall; the trees' shadows
// come from the park's sun map in the vertex stages (shaders::NEAR_SUN_FN, task 134).
fn near_sun_vis(ax: f32, az: f32) -> f32 {
    return 0.55 + 0.45 * model3d::ease(1.5, 4.8, -az);
}

// Build instanced 3D grass tufts (2 float4s each: pos+height_world, yaw+dryness+sun+phase).
// Distributed densely across the entire near lawn (1.5..6.8 m dense continuous turf,
// 6.8..12.5 m smooth density/height transition into the anisotropic grass tile, plus
// root-collar tufts around the hero maple at `hero`). Returns tuft count.
fn near_grass_instances(centre: float2, out: float4[>..]&, phone: bool = false,
                        hero: float2 = float2 { NEAR_HERO_X, NEAR_HERO_Z }) -> i64 {
    out.resize(0, float4_0);
    let metre = surfaces::METRE;
    var seed: u64 = 31337;
    var placed = 0;
    // 1. Dense continuous close-up meadow across all three windows and around the moved maple
    //    (x: -10.0..+7.5 m, out: 1.5..6.8 m).
    let near_cols = if phone { 60 } else { 154 };
    let near_rows = if phone { 22 } else { 54 };
    let x0: f32 = -10.0;
    let x1: f32 = 7.5;
    let z0: f32 = 1.5;
    let z1: f32 = 6.8;
    let ndx = (x1 - x0) / (near_cols as f32);
    let ndz = (z1 - z0) / (near_rows as f32);
    for r in near_rows {
        let rt = (r as f32 + 0.5) / (near_rows as f32);
        for c in near_cols {
            let ax = x0 + ((c as f32) + 0.08 + 0.84 * near_roll(seed)) * ndx;
            let out_m = z0 + ((r as f32) + 0.08 + 0.84 * near_roll(seed)) * ndz;
            let az = -out_m;
            let hd = hypot(ax - hero.x, az - hero.y);
            if hd < 0.34 { continue; }
            let near_root = exp(-(hd / 2.4) * (hd / 2.4));
            let patch = 0.85 + 0.30 * sin(ax * 0.9 + out_m * 0.7) * cos(ax * 0.5 - out_m * 1.1);
            let h_m = (0.105 + 0.055 * near_roll(seed) + 0.055 * near_root) * patch * (1.0 - 0.12 * rt);
            let lift = near_mound_y(ax, az, hero);
            out.push(float4 { centre.x + ax * metre, LAWN_Y + lift * metre, centre.y + az * metre, h_m * metre });
            out.push(float4 { near_roll(seed) * TAU, near_roll(seed), near_sun_vis(ax, az), near_roll(seed) });
            placed++;
        }
    }
    // 2. Mid-transition lawn (x: -10.5..+7.8 m, out: 6.8..12.5 m), tapering smoothly into the tile.
    let mid_cols = if phone { 38 } else { 98 };
    let mid_rows = if phone { 14 } else { 36 };
    let mx0: f32 = -10.5;
    let mx1: f32 = 7.8;
    let mz0: f32 = 6.8;
    let mz1: f32 = 12.5;
    let mdx = (mx1 - mx0) / (mid_cols as f32);
    let mdz = (mz1 - mz0) / (mid_rows as f32);
    for r in mid_rows {
        let rt = (r as f32 + 0.5) / (mid_rows as f32);
        for c in mid_cols {
            let ax = mx0 + ((c as f32) + 0.08 + 0.84 * near_roll(seed)) * mdx;
            let out_m = mz0 + ((r as f32) + 0.08 + 0.84 * near_roll(seed)) * mdz;
            let az = -out_m;
            let hd = hypot(ax - hero.x, az - hero.y);
            if hd < 0.34 { continue; }
            let near_root = exp(-(hd / 2.6) * (hd / 2.6));
            let dist_fade = 0.88 - 0.36 * rt;
            let h_m = (0.095 + 0.050 * near_roll(seed) + 0.055 * near_root) * dist_fade;
            let lift = near_mound_y(ax, az, hero);
            out.push(float4 { centre.x + ax * metre, LAWN_Y + lift * metre, centre.y + az * metre, h_m * metre });
            out.push(float4 { near_roll(seed) * TAU, near_roll(seed), near_sun_vis(ax, az), near_roll(seed) });
            placed++;
        }
    }
    // 3. Extra root-collar tufts tightly wrapping the hero maple trunk flare (0.34..2.0 m)
    //    so grass blades soften and ground its buttress roots into the lawn.
    let collar = if phone { 160 } else { 540 };
    for i in collar {
        let ang = near_roll(seed) * TAU;
        let u = near_roll(seed);
        let r = 0.34 + 1.66 * u * u;
        let ax = hero.x + cos(ang) * r;
        let az = hero.y + sin(ang) * r;
        if az > -1.55 { continue; }
        let h_m = 0.13 + 0.11 * (1.0 - u) + 0.045 * near_roll(seed);
        let lift = near_mound_y(ax, az, hero);
        out.push(float4 { centre.x + ax * metre, LAWN_Y + lift * metre, centre.y + az * metre, h_m * metre });
        out.push(float4 { near_roll(seed) * TAU, near_roll(seed), near_sun_vis(ax, az), near_roll(seed) });
        placed++;
    }
    return placed;
}

// Build instanced 3D curled autumn Norway maple leaves (3 float4s each:
// pos+size_world, yaw+pitch+roll+curl, tint+sun+sky+kind_seed). Returns leaf count.
fn near_leaf_instances(centre: float2, out: float4[>..]&, phone: bool = false,
                       hero: float2 = float2 { NEAR_HERO_X, NEAR_HERO_Z }) -> i64 {
    out.resize(0, float4_0);
    let metre = surfaces::METRE;
    let count = if phone { 800 } else { 3600 };
    var seed: u64 = 65537;
    var placed = 0;
    for i in count {
        let bucket = near_roll(seed);
        var ax:   f32 = 0.0;
        var az:   f32 = 0.0;
        var pile: f32 = 0.018;
        if bucket < 0.54 {
            // Thick natural drift under the hero maple and nestled into its root grass.
            let ang = near_roll(seed) * TAU;
            let u = near_roll(seed);
            let r = 0.34 + 5.2 * u * u;
            ax = hero.x + cos(ang) * r;
            az = hero.y + sin(ang) * r;
            let perched = near_roll(seed) < 0.36;
            pile = if perched {
                0.08 + 0.095 * (1.0 - u) * near_roll(seed)
            } else {
                0.024 + 0.060 * (1.0 - u) * near_roll(seed)
            };
        } else if bucket < 0.78 {
            // Wind-blown drift against the manor wall (1.6..5.5 m out), some perched on grass.
            ax = -10.0 + 17.0 * near_roll(seed);
            let u = near_roll(seed);
            az = -(1.6 + 3.9 * u * u);
            let perched = near_roll(seed) < 0.30;
            pile = if perched {
                0.06 + 0.06 * (1.0 - u) * near_roll(seed)
            } else {
                0.018 + 0.038 * (1.0 - u) * near_roll(seed)
            };
        } else {
            // Scattered near-lawn drifts (3.2..11.5 m out), some resting on top of grass tufts.
            ax = -10.2 + 17.6 * near_roll(seed);
            let u = near_roll(seed);
            az = -(3.2 + 8.3 * u);
            let perched = near_roll(seed) < 0.25;
            pile = if perched { 0.05 + 0.04 * near_roll(seed) } else { 0.015 + 0.026 * near_roll(seed) };
        }
        let hd = hypot(ax - hero.x, az - hero.y);
        if hd < 0.34 || az > -1.55 { continue; }
        let lift = near_mound_y(ax, az, hero) + pile;
        let px = centre.x + ax * metre;
        let py = LAWN_Y + lift * metre;
        let pz = centre.y + az * metre;
        let size_m = 0.11 + 0.065 * near_roll(seed);
        let yaw = near_roll(seed) * TAU;
        // Natural resting angles: some leaves propped/tilted sideways on grass, some flatter,
        // and signed curl (cupped up or arched dome with sides curled down into the grass).
        let steep = near_roll(seed) < 0.38;
        let tilt_range: f32 = if steep { 1.45 } else { 0.72 };
        let pitch = (near_roll(seed) - 0.5) * tilt_range;
        let roll = (near_roll(seed) - 0.5) * tilt_range;
        let curl_sign: f32 = if near_roll(seed) < 0.45 { -1.0 } else { 1.0 };
        let curl = curl_sign * (0.30 + 0.48 * near_roll(seed));
        // Autumn Norway maple tint matching TREE_LEAF_FRAG's leaf_tint_color (gold -> orange -> red).
        let tc = near_roll(seed);
        let tint = if tc < 0.42 {
            0.88 + 0.34 * near_roll(seed)
        } else if tc < 0.80 {
            1.22 + 0.38 * near_roll(seed)
        } else {
            1.58 + 0.35 * near_roll(seed)
        };
        let sun = near_sun_vis(ax, az);
        let sky = clamp(0.65 + 0.35 * model3d::ease(0.5, 4.0, hd), 0.55, 1.0);
        let kind = min((near_roll(seed) * (leaf_atlas::LEAVES as f32)) as i64, leaf_atlas::LEAVES - 1);
        let lseed = 0.05 + 0.90 * near_roll(seed);
        out.push(float4 { px, py, pz, size_m * metre });
        out.push(float4 { yaw, pitch, roll, curl });
        out.push(float4 { tint, sun, sky, (kind as f32) + lseed });
        placed++;
    }
    return placed;
}
