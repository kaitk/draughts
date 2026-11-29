// The Norway maple's bark grown once at startup by the fracture of a stretched outer layer
// (tasks 117 and 132, after Lefebvre and Neyret 2002, "Synthesizing Bark"): as the stem
// thickens, the cork can hold only narrower plates, so where a plate across a row is too
// wide the weakest cork opens, and the crack runs up and down the stem, leaning, pulled into
// cracks near it, until it meets one or the cork round it is no longer overstretched. Each
// crack texel keeps the time it opened, so one run gives every age: BARK_LAYERS snapshots
// (BARK_AGES) from branch bark with its first thin cracks to the old trunk's narrow
// interlaced ridges between deep furrows. A furrow is wider and deeper the longer it has
// been open, and narrows toward a crack's free ends (Kratt et al. 2015). Part of trees, in
// its namespace; the tile wraps both ways, BARK_W × BARK_H texels for 250 mm × 1000 mm.
//
// Two RGBA8 textures, each channel one age: the height (BARK_HEIGHT_MM a step from 128) and
// the cavity, how open each texel is to the sky (1 open, its neighbourhood's height over
// it). The shader blends the channels by the wood's age and takes the normal from the
// height's slope (shaders::TREE_WOOD_FRAG). A third, the detail, holds what every age shares
// at the small scale: R the cork's fibrous/gritty micro-relief, G the secondary cracks in
// the plates (1 none, 0 the deepest), B the colour's drift (0.5 the mean; lower warmer,
// higher cooler), A sparse crustose lichen cover.
namespace trees;
import std;
import vec;
import math;

let BARK_LAYERS = 4;
let BARK_AGES: f32[4] = [0.45, 0.65, 0.82, 1.0];
// A texel's height step in the height texture, millimetres (128 the mean).
let BARK_HEIGHT_MM:  f32 = 0.1;
let BARK_CRACK_NONE: f32 = 1e9;
let BARK_LENTICELS = 220;

// The height texel's byte of h millimetres: 128 at 0, BARK_HEIGHT_MM a step.
fn bark_height_byte(h: f32) -> u8 { (clamp(128.0 + h / BARK_HEIGHT_MM, 0.0, 255.0) + 0.5) as u8 }

fn bark_step(a: f32, b: f32, x: f32) -> f32 {
    let s = clamp((x - a) / (b - a), 0.0, 1.0);
    return s * s * (3.0 - 2.0 * s);
}

// Value-noise lattice of `seed`, across × along values, wrapping both ways.
fn bark_lattice(lattice: f32[>..]&, seed: u64, across: i64, along: i64) {
    lattice.clear();
    for j in along { for i in across { lattice.push(lattice_value(seed, i, j)); } }
}

// wrapped_noise from its lattice (bark_lattice), the same values without the hashing.
fn lattice_noise(lattice: f32[>..]&, across: i64, along: i64, u: f32, v: f32) -> f32 {
    let x = u * across;
    let y = v * along;
    let fi = floor(x);
    let fj = floor(y);
    let fx = x - fi;
    let fy = y - fj;
    let i = fi as i64 % across;
    let j = fj as i64 % along;
    let i1 = (i + 1) % across;
    let j1 = (j + 1) % along;
    let sx = fx * fx * (3.0 - 2.0 * fx);
    let sy = fy * fy * (3.0 - 2.0 * fy);
    let a = lattice[j * across + i];
    let b = lattice[j * across + i1];
    let c = lattice[j1 * across + i];
    let d = lattice[j1 * across + i1];
    let low = a + (b - a) * sx;
    return low + ((c + (d - c) * sx) - low) * sy;
}

// weight × wrapped_noise of `seed` added to every texel of x.
fn bark_add_noise(x: f32[>..]&, lattice: f32[>..]&, seed: u64, across: i64, along: i64, weight: f32) {
    bark_lattice(lattice, seed, across, along);
    for j in BARK_H {
        let v = (j + 0.5) / BARK_H;
        for i in BARK_W { x[j * BARK_W + i] += weight * lattice_noise(lattice, across, along, (i + 0.5) / BARK_W, v); }
    }
}

fn bark_cracked(crack: f32[>..]&, x: i64, y: i64) -> bool { crack[(y % BARK_H) * BARK_W + x % BARK_W] < BARK_CRACK_NONE }

// The plate across row y round x: the texels to the crack on its left and on its right.
fn bark_plate(crack: f32[>..]&, x: i64, y: i64) -> i64, i64 {
    var l = 0;
    while l < BARK_W && !bark_cracked(crack, x - l - 1 + BARK_W, y) { l++; }
    var r = 0;
    while r < BARK_W && !bark_cracked(crack, x + r + 1, y) { r++; }
    return l, r;
}

// A spread-1 normal number, near enough: three rolls.
fn bark_normal(d: Dice&) -> f32 { (roll(d) + roll(d) + roll(d) - 1.5) * 2.0 }

// Each texel's nearest crack open by time t (its index, -1 none) and the distance to it
// (texels), by a chamfer distance's two passes, twice for the wrap.
fn bark_distance(crack: f32[>..]&, t: f32, near: i32[>..]&, dist: f32[>..]&) {
    let n = BARK_W * BARK_H;
    for k in n {
        if crack[k] <= t {
            near[k] = k as i32;
            dist[k] = 0.0;
        } else {
            near[k] = -1;
            dist[k] = 1e9;
        }
    }
    let diagonal: f32 = 1.41421;
    for round in 2 {
        for j in BARK_H {
            let up = (j + BARK_H - 1) % BARK_H;
            for i in BARK_W {
                let k = j * BARK_W + i;
                let left = (i + BARK_W - 1) % BARK_W;
                let right = (i + 1) % BARK_W;
                bark_take(near, dist, k, j * BARK_W + left, 1.0);
                bark_take(near, dist, k, up * BARK_W + left, diagonal);
                bark_take(near, dist, k, up * BARK_W + i, 1.0);
                bark_take(near, dist, k, up * BARK_W + right, diagonal);
            }
        }
        for jj in BARK_H {
            let j = BARK_H - 1 - jj;
            let down = (j + 1) % BARK_H;
            for ii in BARK_W {
                let i = BARK_W - 1 - ii;
                let k = j * BARK_W + i;
                let left = (i + BARK_W - 1) % BARK_W;
                let right = (i + 1) % BARK_W;
                bark_take(near, dist, k, j * BARK_W + right, 1.0);
                bark_take(near, dist, k, down * BARK_W + right, diagonal);
                bark_take(near, dist, k, down * BARK_W + i, 1.0);
                bark_take(near, dist, k, down * BARK_W + left, diagonal);
            }
        }
    }
}

fn bark_take(near: i32[>..]&, dist: f32[>..]&, k: i64, from: i64, step: f32) {
    let d = dist[from] + step;
    if d < dist[k] {
        dist[k] = d;
        near[k] = near[from];
    }
}

// A box blur of `reach` texels each way, across then along, wrapping (spare the size of the
// tile, scratch).
fn bark_blur(x: f32[>..]&, spare: f32[>..]&, reach: i64) {
    let span = (2 * reach + 1) as f32;
    for j in BARK_H {
        var s: f32 = 0.0;
        for i in -reach..reach + 1 { s += x[j * BARK_W + (i + BARK_W) % BARK_W]; }
        for i in BARK_W {
            spare[j * BARK_W + i] = s / span;
            s += x[j * BARK_W + (i + reach + 1) % BARK_W] - x[j * BARK_W + (i - reach + BARK_W) % BARK_W];
        }
    }
    for i in BARK_W {
        var s: f32 = 0.0;
        for j in -reach..reach + 1 { s += spare[((j + BARK_H) % BARK_H) * BARK_W + i]; }
        for j in BARK_H {
            x[j * BARK_W + i] = s / span;
            s += spare[((j + reach + 1) % BARK_H) * BARK_W + i] - spare[((j - reach + BARK_H) % BARK_H) * BARK_W + i];
        }
    }
}

// Old Norway maple bark (task 132): narrow interlaced ridges (~23 mm spacing) over broad
// rough flanks with a three-level furrow hierarchy (deep wide master fissures, medium
// interlacing furrows, fine secondary cracks), flat-ish chipped cork crests (no rounded clay
// domes), fibrous/flaky micro-relief (no Voronoi bubbles), and sparse crisp crustose lichen.
// Covers 250 mm across by 1000 mm along (sampled with dual-layer world-space anti-tiling in
// TREE_WOOD_FRAG).
let MAPLE_T_CRACK: f32 = 0.38;
let MAPLE_STEPS = 38;
let MAPLE_PLATE_END:       f32 = 23.0;
let MAPLE_PLATE_EXP:       f32 = 1.58;
let MAPLE_STRENGTH_SPREAD: f32 = 0.42;
let MAPLE_RUN_LEAST = 36;
let MAPLE_RUN_MOST = 175;
let MAPLE_LEAN:       f32 = 0.26;
let MAPLE_LEAN_DRIFT: f32 = 0.06;
let MAPLE_PULL_REACH = 10;
let MAPLE_PULL_ODDS:   f32 = 0.72;
let MAPLE_TAPER:       f32 = 28.0;
let MAPLE_RELIEF_MM:   f32 = 8.8;
let MAPLE_WIDTH_YOUNG: f32 = 1.8;
let MAPLE_WIDTH_OLD:   f32 = 6.8;
let MAPLE_CROWN:       f32 = 0.12;
let MAPLE_EDGE_JAG:    f32 = 0.34;
let MAPLE_FINE_CRACKS = 1100;
let MAPLE_CROSS_CRACKS = 950;

fn bark_maple(heights: u8[>..]&, cavities: u8[>..]&, details: u8[>..]&) {
    let n = BARK_W * BARK_H;
    var crack:    f32[>..] = [];
    var taper:    f32[>..] = [];
    var tough:    f32[>..] = [];
    var strength: f32[>..] = [];
    crack.resize(n, BARK_CRACK_NONE);
    taper.resize(n, 0.0);
    tough.resize(n, 0.0);
    strength.resize(n, 1.0);
    var lattice: f32[>..] = [];
    maple_cork(tough, strength, lattice);
    maple_grow(crack, taper, tough, strength);

    // Layered cork relief shared across ages: broad vertical flutes, warped anisotropic
    // ridged sub-ribs, chipped cork platelets, fine longitudinal fibres, dry grit, and young
    // bark's streaks and lenticels.
    var macro:      f32[>..] = [];
    var sub_ribs:   f32[>..] = [];
    var flake_step: f32[>..] = [];
    var fibre:      f32[>..] = [];
    var grit:       f32[>..] = [];
    var streak:     f32[>..] = [];
    var jag:        f32[>..] = [];
    var warp_s:     f32[>..] = [];
    macro.resize(n, 0.0);
    sub_ribs.resize(n, 0.0);
    flake_step.resize(n, 0.0);
    fibre.resize(n, 0.0);
    grit.resize(n, 0.0);
    streak.resize(n, 0.0);
    jag.resize(n, 0.0);
    warp_s.resize(n, 0.0);

    bark_add_noise(macro, lattice, 211, 3, 3, 0.55 * 3.4);
    bark_add_noise(macro, lattice, 213, 9, 8, 0.45 * 3.4);
    bark_add_noise(warp_s, lattice, 217, 4, 5, 0.055);
    bark_add_noise(flake_step, lattice, 223, 24, 48, 0.55);
    bark_add_noise(flake_step, lattice, 227, 56, 96, 0.45);
    bark_add_noise(fibre, lattice, 229, 80, 24, 0.50);
    bark_add_noise(fibre, lattice, 233, 160, 48, 0.30);
    bark_add_noise(fibre, lattice, 239, 128, 128, 0.20);
    bark_add_noise(grit, lattice, 241, 96, 128, 0.55);
    bark_add_noise(grit, lattice, 251, 200, 256, 0.45);
    bark_add_noise(streak, lattice, 257, 48, 10, 0.45);
    bark_add_noise(jag, lattice, 263, 32, 44, 0.60 * 2.0 * MAPLE_EDGE_JAG);
    bark_add_noise(jag, lattice, 269, 96, 112, 0.40 * 2.0 * MAPLE_EDGE_JAG);

    // Warped anisotropic ridged sub-ribs (two octaves, giving organic bark flow).
    var rib_coarse: f32[>..] = [];
    var rib_fine:   f32[>..] = [];
    bark_lattice(rib_coarse, 219, 18, 12);
    bark_lattice(rib_fine, 221, 44, 24);
    for j in BARK_H {
        let v = (j + 0.5) / BARK_H;
        for i in BARK_W {
            let k = j * BARK_W + i;
            let u = (i + 0.5) / BARK_W;
            let sw = warp_s[k] - 0.0275;
            let rc = ridged(lattice_noise(rib_coarse, 18, 12, u + sw, v));
            let rf = ridged(lattice_noise(rib_fine, 44, 24, u + sw * 1.4, v));
            sub_ribs[k] = (0.62 * rc + 0.38 * rf - 0.42) * 2.5;
            let f4 = flake_step[k] * 4.0;
            let fl = floor(f4);
            flake_step[k] = (fl + bark_step(0.20, 0.80, f4 - fl)) * 0.25;
            macro[k] -= 0.5 * 3.4;
            streak[k] -= 0.5 * 0.45;
            jag[k] -= MAPLE_EDGE_JAG;
        }
    }

    var dice = Dice { mixed(0xBA4C132) };
    for k in BARK_LENTICELS {
        let x = (roll(dice) * BARK_W) as i64;
        let y = (roll(dice) * BARK_H) as i64;
        let half = 2 + (roll(dice) * 3.0) as i64;
        for dx in -half..half + 1 {
            streak[y * BARK_W + (x + dx) % BARK_W] += 0.40;
            streak[((y + 1) % BARK_H) * BARK_W + (x + dx) % BARK_W] += 0.20;
        }
    }

    heights.clear();
    cavities.clear();
    heights.resize(bark_bytes(), 0);
    cavities.resize(bark_bytes(), 0);

    var height:       f32[>..] = [];
    var spare:        f32[>..] = [];
    var near:         i32[>..] = [];
    var dist:         f32[>..] = [];
    var furrow_width: f32[>..] = [];
    var furrow_depth: f32[>..] = [];
    var cavity:       f32[>..] = [];
    var blurred:      f32[>..] = [];
    height.resize(n, 0.0);
    spare.resize(n, 0.0);
    near.resize(n, -1);
    dist.resize(n, 0.0);
    furrow_width.resize(n, 1.0);
    furrow_depth.resize(n, 0.0);
    cavity.resize(n, 0.0);
    blurred.resize(n, 0.0);

    let reaches: i64[3] = [2, 6, 14];
    let weights: f32[3] = [0.30, 0.40, 0.30];

    for layer in BARK_LAYERS {
        let t = BARK_AGES[layer];
        bark_distance(crack, t, near, dist);
        let cork = bark_step(MAPLE_T_CRACK - 0.06, 1.0, t);
        let young = 1.0 - bark_step(MAPLE_T_CRACK - 0.10, MAPLE_T_CRACK + 0.18, t);
        for k in n {
            guard crack[k] <= t else { continue; }
            let old = clamp((t - crack[k]) / (1.0 - MAPLE_T_CRACK), 0.0, 1.0);
            let tp = taper[k];
            // Three-level hierarchy: oldest master cracks widen and deepen most (old^1.35),
            // younger inter-ridge splits stay narrow and shallow.
            furrow_width[k] = (MAPLE_WIDTH_YOUNG + MAPLE_WIDTH_OLD * pow(old, 1.35 as f32)) * (0.48 + 0.52 * tp);
            furrow_depth[k] = MAPLE_RELIEF_MM * cork * (0.22 + 0.78 * pow(old, 1.30 as f32)) * (0.52 + 0.48 * tp);
        }
        for k in n {
            let s = near[k];
            if s >= 0 {
                let half_width = furrow_width[s as i64];
                let depth = furrow_depth[s as i64];
                let d_eff = max(dist[k] + jag[k] * half_width, 0.0);
                let u_flank = clamp(d_eff / max(half_width, 0.5), 0.0, 1.0);
                // Sloping rough flank breaking crisply onto a slightly-flat craggy crest.
                // Crown uses constant MAPLE_RELIEF_MM so adjacent cracks of different depth
                // meet smoothly at zero across the Voronoi bisector (no step artifacts).
                let flank = pow(u_flank, 0.80 as f32);
                let crown = clamp((d_eff - half_width) / 10.0, 0.0, 1.0);
                height[k] = -depth * (1.0 - flank) + MAPLE_RELIEF_MM * MAPLE_CROWN * cork * crown;
                spare[k] = flank;
            } else {
                height[k] = 0.0;
                spare[k] = 0.5;
            }
        }
        // Light 1-texel cross smooth on the base furrow field alone to remove any remaining
        // chamfer/bisector kink while keeping the cork fibres and platelets razor-sharp.
        for j in BARK_H {
            let up = ((j + BARK_H - 1) % BARK_H) * BARK_W;
            let mid = j * BARK_W;
            let dn = ((j + 1) % BARK_H) * BARK_W;
            for i in BARK_W {
                let left = (i + BARK_W - 1) % BARK_W;
                let right = (i + 1) % BARK_W;
                let k = mid + i;
                let base_h = 0.5 * height[k] + 0.125 * (height[mid + left] + height[mid + right] + height[up + i] + height[dn + i]);
                let fl = spare[k];
                blurred[k] = base_h + macro[k] * cork + (fibre[k] - 0.5) * (0.4 + 1.0 * cork)
                           + (grit[k] - 0.5) * (0.2 + 0.4 * cork) + streak[k] * young
                           + sub_ribs[k] * cork * (0.35 + 0.65 * fl) + (flake_step[k] - 0.5) * 1.9 * cork * fl;
            }
        }
        for k in n {
            height[k] = blurred[k];
            heights[k * 4 + layer] = bark_height_byte(height[k]);
            cavity[k] = 0.0;
        }
        for reach, ri in reaches {
            for k in n { blurred[k] = height[k]; }
            bark_blur(blurred, spare, reach);
            for k in n { cavity[k] += weights[ri] * max(blurred[k] - height[k], 0.0); }
        }
        for k in n { cavities[k * 4 + layer] = bark_byte(clamp(1.0 - cavity[k] / 3.0, 0.20, 1.0)); }
    }

    // Distance inside the oldest age's ridges for the detail texture's secondary cracks.
    for k in n {
        let s = near[k];
        spare[k] = if s >= 0 { max(dist[k] + jag[k] * furrow_width[s as i64], 0.0) - furrow_width[s as i64] * 0.40 } else { 1e9 };
    }
    maple_detail(details, spare, height, fibre, grit, flake_step, lattice);

    var from = 0;
    var w = BARK_W;
    var h = BARK_H;
    for level in 1..mips_of(BARK_W, BARK_H) {
        let to = from + w * h * 4;
        halve(heights, from, to, w, h);
        halve(cavities, from, to, w, h);
        halve(details, from, to, w, h);
        w /= 2;
        h /= 2;
        from = to;
    }
}

fn maple_cork(tough: f32[>..]&, strength: f32[>..]&, lattice: f32[>..]&) {
    let n = BARK_W * BARK_H;
    var warp_u: f32[>..] = [];
    var warp_v: f32[>..] = [];
    warp_u.resize(n, 0.0);
    warp_v.resize(n, 0.0);
    bark_add_noise(warp_u, lattice, 307, 4, 6, 0.09);
    bark_add_noise(warp_v, lattice, 311, 4, 6, 0.05);
    bark_add_noise(tough, lattice, 313, 64, 24, 0.4);
    bark_add_noise(strength, lattice, 317, 8, 6, 2.0 * MAPLE_STRENGTH_SPREAD);
    bark_lattice(lattice, 331, 24, 10);
    var lo: f32 = 1e9;
    var hi: f32 = -1e9;
    for j in BARK_H {
        for i in BARK_W {
            let k = j * BARK_W + i;
            let u = (i + 0.5) / BARK_W + warp_u[k] - 0.045;
            let v = (j + 0.5) / BARK_H + warp_v[k] - 0.025;
            let x = tough[k] + 0.6 * lattice_noise(lattice, 24, 10, u, v);
            tough[k] = x;
            lo = min(lo, x);
            hi = max(hi, x);
            strength[k] -= MAPLE_STRENGTH_SPREAD;
        }
    }
    for k in n { tough[k] = (tough[k] - lo) / max(hi - lo, 1e-6); }
}

fn maple_grow(crack: f32[>..]&, taper: f32[>..]&, tough: f32[>..]&, strength: f32[>..]&) {
    var d = Dice { mixed(0x5EED132) };
    var path: i32[>..] = [];
    for step in MAPLE_STEPS {
        let t = MAPLE_T_CRACK + (1.0 - MAPLE_T_CRACK) * (step + 1) / MAPLE_STEPS;
        let widest = MAPLE_PLATE_END * pow(t, -MAPLE_PLATE_EXP);
        var misses = 0;
        while misses < 8 {
            var best = -1;
            var best_tough: f32 = 2.0;
            for k in 56 {
                let x = (roll(d) * BARK_W) as i64 % BARK_W;
                let y = (roll(d) * BARK_H) as i64 % BARK_H;
                guard !bark_cracked(crack, x, y) else { continue; }
                let l, r = bark_plate(crack, x, y);
                let width = (l + r) as f32;
                guard width > widest * strength[y * BARK_W + x] && min(l, r) as f32 > 0.26 * width else { continue; }
                if tough[y * BARK_W + x] < best_tough {
                    best_tough = tough[y * BARK_W + x];
                    best = y * BARK_W + x;
                }
            }
            if best < 0 {
                misses++;
                continue;
            }
            let run = MAPLE_RUN_LEAST + (roll(d) * (MAPLE_RUN_MOST - MAPLE_RUN_LEAST)) as i64;
            maple_crack(crack, taper, tough, strength, d, path, best % BARK_W, best / BARK_W, t, run, widest);
        }
    }
}

fn maple_crack(crack: f32[>..]&, taper: f32[>..]&, tough: f32[>..]&, strength: f32[>..]&, d: Dice&, path: i32[>..]&,
               x0: i64, y0: i64, t: f32, run: i64, widest: f32) {
    path.clear();
    crack[y0 * BARK_W + x0] = min(crack[y0 * BARK_W + x0], t);
    var free: bool[2] = [true, true];
    for way in 2 {
        let dy = if way == 0 { -1 } else { 1 };
        if way == 1 { path.push((y0 * BARK_W + x0) as i32); }
        var x = x0;
        var y = y0;
        var fx = x0 as f32;
        var slope = bark_normal(d) * MAPLE_LEAN;
        for k in BARK_H {
            let y2 = (y + dy + BARK_H) % BARK_H;
            var pull = 0;
            for r in 1..MAPLE_PULL_REACH + 1 {
                if bark_cracked(crack, x + r, y2) { pull = r; break; }
                if bark_cracked(crack, x - r + BARK_W, y2) { pull = -r; break; }
            }
            slope = clamp(slope * 0.975 + bark_normal(d) * MAPLE_LEAN_DRIFT, -0.95, 0.95);
            var want = fx + slope;
            if pull != 0 && roll(d) < MAPLE_PULL_ODDS { want += if pull > 0 { 0.42 } else { -0.42 }; }
            let c0 = floor(want) as i64 - 1;
            var nx = c0;
            var least: f32 = 1e9;
            for c in c0..c0 + 3 {
                let cost = tough[y2 * BARK_W + (c + 4 * BARK_W) % BARK_W] + abs(c as f32 - want) * 0.35 + roll(d) * 0.05;
                if cost < least {
                    least = cost;
                    nx = c;
                }
            }
            fx = 0.6 * want + 0.4 * nx;
            let lo = min(x, nx);
            let hi = max(x, nx);
            var met = false;
            for xx in lo..hi + 1 { if xx != x && bark_cracked(crack, xx + 4 * BARK_W, y2) { met = true; } }
            for xx in lo..hi + 1 {
                let at = y2 * BARK_W + (xx + 4 * BARK_W) % BARK_W;
                crack[at] = min(crack[at], t);
            }
            x = (nx + 4 * BARK_W) % BARK_W;
            fx += (x - nx) as f32;
            y = y2;
            path.push((y * BARK_W + x) as i32);
            if met {
                free[way] = false;
                break;
            }
            if k > run {
                let l, r = bark_plate(crack, x, y);
                if ((l + r) as f32) < widest * strength[y * BARK_W + x] * 0.88 { break; }
            }
        }
        if way == 0 {
            let m = path.len;
            for i in m / 2 {
                let a = path[i];
                path[i] = path[m - 1 - i];
                path[m - 1 - i] = a;
            }
        }
    }
    let total = path.len;
    for p, i in path {
        let from_low = if free[0] { i as f32 } else { 1e9 };
        let from_high = if free[1] { (total - 1 - i) as f32 } else { 1e9 };
        let tp = clamp(min(from_low, from_high) / MAPLE_TAPER, 0.20, 1.0);
        let at = p as i64;
        taper[at] = max(taper[at], tp);
        for dx in -1..2 {
            let side = (at / BARK_W) * BARK_W + (at % BARK_W + dx + BARK_W) % BARK_W;
            if crack[side] == t { taper[side] = max(taper[side], tp); }
        }
    }
}

fn maple_detail(details: u8[>..]&, inside: f32[>..]&, height: f32[>..]&, fibre: f32[>..]&, grit: f32[>..]&,
                flake_step: f32[>..]&, lattice: f32[>..]&) {
    let n = BARK_W * BARK_H;
    details.clear();
    details.resize(bark_bytes(), 0);
    var drift:  f32[>..] = [];
    var lichen: f32[>..] = [];
    var patch:  f32[>..] = [];
    var cracks: f32[>..] = [];
    drift.resize(n, 0.0);
    lichen.resize(n, 0.0);
    patch.resize(n, 0.0);
    cracks.resize(n, 0.0);
    bark_add_noise(drift, lattice, 337, 3, 5, 0.60);
    bark_add_noise(drift, lattice, 347, 14, 18, 0.40);
    bark_add_noise(lichen, lattice, 349, 5, 9, 0.55);
    bark_add_noise(lichen, lattice, 353, 20, 32, 0.45);
    bark_add_noise(patch, lattice, 359, 96, 160, 1.0);
    var d = Dice { mixed(0x5EC0132) };
    for c in MAPLE_FINE_CRACKS { maple_fine_crack(cracks, inside, d, false); }
    for c in MAPLE_CROSS_CRACKS { maple_fine_crack(cracks, inside, d, true); }
    for k in n {
        // Dry cork micro-relief: fibrous + gritty + stepped platelets (no Voronoi bubbles).
        let fine = clamp(0.50 * fibre[k] + 0.28 * grit[k] + 0.22 * flake_step[k], 0.0, 1.0);
        // Crisp, sparse crustose lichen flecks on raised old ridge crowns only.
        let crest = bark_step(-0.8, 1.5, height[k]);
        let cover = bark_step(0.62, 0.68, lichen[k]) * bark_step(0.46, 0.58, patch[k]) * crest;
        let o = k * 4;
        details[o] = bark_byte(fine);
        details[o + 1] = bark_byte(1.0 - clamp(cracks[k], 0.0, 1.0));
        details[o + 2] = bark_byte(drift[k]);
        details[o + 3] = bark_byte(cover);
    }
}

fn maple_fine_crack(cracks: f32[>..]&, inside: f32[>..]&, d: Dice&, across: bool) {
    let x0 = (roll(d) * BARK_W) as i64 % BARK_W;
    let y0 = (roll(d) * BARK_H) as i64 % BARK_H;
    let least: f32 = if across { 1.5 } else { 1.0 };
    guard inside[y0 * BARK_W + x0] > least else { return; }
    let run = if across { 3 + (roll(d) * 8.0) as i64 } else { 4 + (roll(d) * 14.0) as i64 };
    let depth = 0.35 + 0.65 * roll(d);
    let half = run / 2 + 1;
    for way in 2 {
        let step: f32 = if way == 0 { -1.0 } else { 1.0 };
        var x = x0 as f32 + 0.5;
        var y = y0 as f32 + 0.5;
        var slope = bark_normal(d) * 0.28;
        for s in half {
            let i = floor(x) as i64 % BARK_W;
            let j = floor(y) as i64 % BARK_H;
            let k = j * BARK_W + i;
            guard inside[k] > -0.5 else { break; }
            let h = depth * sqrt(1.0 - (s as f32) / (half as f32));
            cracks[k] = max(cracks[k], h);
            if across {
                let up = ((j + 1) % BARK_H) * BARK_W + i;
                cracks[up] = max(cracks[up], 0.35 * h);
                x += step;
                y += slope * 0.5;
            } else {
                let right = j * BARK_W + (i + 1) % BARK_W;
                cracks[right] = max(cracks[right], 0.35 * h);
                y += step;
                x += slope * step;
            }
            slope = clamp(slope + bark_normal(d) * 0.08, -0.65, 0.65);
        }
    }
}
