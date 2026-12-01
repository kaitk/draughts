// The antique window glass's surface tile (c. 1900 Baltic manor glass, task 137): made once
// from seeded organic film, fine dust specks, and sparse faint age micro-wisps, replacing
// modern insulated-unit cloth-wiping arcs and swirl rings. Each pane takes the tile offset
// by its own seed; it wraps seamlessly across all four edges.
//
// Half a millimetre a texel (MM), 0.512 m across (METRES).
//
// A texel, RGBA8 with its mips (MIPS, bytes()):
//   R: organic dust-film mottling (multi-scale soft cloudy patches, mean 0.5), breaking up
//      the putty-edge and corner dust film so it never reads as a uniform gradient;
//   G: fine organic dust specks & micro-particulate (soft 0.5–2.5 mm grains stamped by hash,
//      mip-filtered cleanly so there is no shimmer at room distance);
//   B: ultra-sparse, very faint antique age micro-wisps (short organic hair-thin marks,
//      greatly toned down from modern wiping scratches);
//   A: calm broad age-film unevenness across the sheet (mean 0.5, no circular swirl rings).
// Plain data.
namespace glass_tile;
import std;
import vec;
import math;

let SIDE = 1024;
let MIPS = 11;
fn bytes() -> i64 {
    var sum = 0;
    for level in MIPS { sum += 4 * (SIDE >> level) * (SIDE >> level); }
    return sum;
}
// The metres the tile spans, and its texels a millimetre.
let METRES: f32 = 0.512;
let MM:     f32 = 2.0;

// What the tile stamps: sparse short age micro-wisps (arcs, wipes) and soft cloudy film
// patches (swirls), keeping the struct layout for callers.
struct Strokes {
    arcs:   i64 = 10,
    wipes:  i64 = 4,
    swirls: i64 = 65,
}

// Smooth periodic 2D value noise on a wrapping grid of `n` cells across SIDE.
fn periodic_noise(u: f32, v: f32, n: i64, seed: u64) -> f32 {
    let x = u * n;
    let y = v * n;
    let i0 = floor(x) as i64;
    let j0 = floor(y) as i64;
    let fx = x - i0;
    let fy = y - j0;
    let sx = fx * fx * (3.0 - 2.0 * fx);
    let sy = fy * fy * (3.0 - 2.0 * fy);
    let ix0 = i0 % n;
    let ix1 = (i0 + 1) % n;
    let jy0 = j0 % n;
    let jy1 = (j0 + 1) % n;
    let h00 = hash2(ix0, jy0, seed);
    let h10 = hash2(ix1, jy0, seed);
    let h01 = hash2(ix0, jy1, seed);
    let h11 = hash2(ix1, jy1, seed);
    let a = h00 + (h10 - h00) * sx;
    let b = h01 + (h11 - h01) * sx;
    return a + (b - a) * sy;
}

fn hash2(ix: i64, jy: i64, seed: u64) -> f32 {
    let h = trees::mixed(seed ^ ((ix as u64) * 0x9E3779B97F4A7C15) ^ ((jy as u64) * 0xBF58476D1CE4E5B9));
    return ((h >> 40) as f32) / 16777216.0;
}

// The tile from seed and its mips, level by level from the top, into out (bytes()).
fn make(seed: u64, st: Strokes, out: u8[>..]&) {
    var mottle: f32[>..] = [];
    var specks: f32[>..] = [];
    var wisps:  f32[>..] = [];
    var film:   f32[>..] = [];
    mottle.resize(SIDE * SIDE, 0.5);
    specks.resize(SIDE * SIDE, 0.0);
    wisps.resize(SIDE * SIDE, 0.0);
    film.resize(SIDE * SIDE, 0.5);
    var d = trees::Dice { trees::mixed(seed + 137) };

    // 1. Multi-scale organic dust-film mottling (R) and calm broad age film (A).
    let s1 = trees::mixed(seed + 11);
    let s2 = trees::mixed(seed + 29);
    let s3 = trees::mixed(seed + 53);
    let s4 = trees::mixed(seed + 89);
    var mottle_mean: f32 = 0.0;
    var film_mean:   f32 = 0.0;
    for j in SIDE {
        let v = (j as f32) / SIDE;
        for i in SIDE {
            let u = (i as f32) / SIDE;
            let n4 = periodic_noise(u, v, 4, s1);
            let n8 = periodic_noise(u, v, 8, s2);
            let n16 = periodic_noise(u, v, 16, s3);
            let n32 = periodic_noise(u, v, 32, s4);
            let m = 0.42 * n4 + 0.30 * n8 + 0.18 * n16 + 0.10 * n32;
            let f = 0.58 * n4 + 0.28 * n8 + 0.14 * n16;
            let k = j * SIDE + i;
            mottle[k] = m;
            film[k] = f;
            mottle_mean += m;
            film_mean += f;
        }
    }
    mottle_mean = mottle_mean / (SIDE * SIDE);
    film_mean = film_mean / (SIDE * SIDE);

    // Soft cloudy organic patches layered into mottle (dust settling unevenly in damp air,
    // never sharp geometric cloth-wipe rings).
    for k in st.swirls {
        let cx = trees::roll(d) * SIDE;
        let cy = trees::roll(d) * SIDE;
        let rx = trees::roll_between(d, 12.0, 52.0) * MM;
        let ry = trees::roll_between(d, 10.0, 44.0) * MM;
        let ang = trees::roll(d) * TAU;
        let ca = cos(ang);
        let sa = sin(ang);
        let amp = trees::roll_between(d, -0.14, 0.22);
        let reach = max(rx, ry) * 1.6;
        let i0 = floor(cx - reach) as i64;
        let j0 = floor(cy - reach) as i64;
        let n = (2.0 * reach) as i64 + 2;
        for dj in n {
            for di in n {
                let dx = (i0 + di) + 0.5 - cx;
                let dy = (j0 + dj) + 0.5 - cy;
                let lx = (dx * ca + dy * sa) / rx;
                let ly = (-dx * sa + dy * ca) / ry;
                let r2 = lx * lx + ly * ly;
                guard r2 < 2.5 else { continue; }
                let g = exp(-1.8 * r2);
                let idx = wrapped(i0 + di, j0 + dj);
                mottle[idx] += amp * g;
                film[idx] += 0.35 * amp * g;
            }
        }
    }

    // 2. Fine organic dust specks & micro-particulate (G): varied soft grains 0.4–2.2 mm
    // across, concentrated lightly across the tile and revealed strongly near putty edges
    // and corners in ROOM_GLASS.
    let speck_count = 3600;
    for k in speck_count {
        let cx = trees::roll(d) * SIDE;
        let cy = trees::roll(d) * SIDE;
        // Most specks tiny (0.5–1.1 px radius), a few softer dust motes up to 2.8 px.
        let big = trees::roll(d);
        let rad = if big > 0.88 { trees::roll_between(d, 1.5, 2.8) } else { trees::roll_between(d, 0.55, 1.25) };
        let strength = trees::roll_between(d, 0.18, 0.85) * (if big > 0.88 { 0.75 } else { 1.0 });
        let reach = ceil(rad * 1.8) as i64;
        let i0 = floor(cx) as i64;
        let j0 = floor(cy) as i64;
        for dj in -reach..(reach + 1) {
            for di in -reach..(reach + 1) {
                let dx = (i0 + di) + 0.5 - cx;
                let dy = (j0 + dj) + 0.5 - cy;
                let r2 = (dx * dx + dy * dy) / (rad * rad);
                guard r2 < 3.0 else { continue; }
                let g = exp(-1.6 * r2) * strength;
                let idx = wrapped(i0 + di, j0 + dj);
                specks[idx] = clamp(specks[idx] + g, 0.0, 1.0);
            }
        }
    }

    // 3. Ultra-sparse, short, very faint organic age micro-wisps (B): never bright modern
    // wiping arcs, just the occasional hair-thin organic lint/age wisp as in ref-putty-macro.
    for k in st.arcs {
        let r = trees::roll_between(d, 18.0, 90.0) * MM;
        let c = float2 { trees::roll(d) * SIDE, trees::roll(d) * SIDE };
        let a0 = trees::roll(d) * TAU;
        let length = trees::roll_between(d, 6.0, 24.0) * MM;
        let deep = trees::roll_between(d, 0.06, 0.22);
        let steps = (length * 2.0) as i64 + 2;
        for n in steps {
            let f = (n as f32) / (steps - 1);
            let taper = sin(PI * f);
            let a = a0 + length / r * f;
            let p = c + float2 { cos(a), sin(a) } * r;
            wisp_at(wisps, p, deep * taper);
        }
    }
    for k in st.wipes {
        let p0 = float2 { trees::roll(d) * SIDE, trees::roll(d) * SIDE };
        let length = trees::roll_between(d, 8.0, 28.0) * MM;
        let ang = trees::roll(d) * TAU;
        let t = float2 { cos(ang), sin(ang) };
        let deep = trees::roll_between(d, 0.05, 0.16);
        let steps = (length * 2.0) as i64 + 2;
        for n in steps {
            let f = (n as f32) / (steps - 1);
            let taper = sin(PI * f);
            let p = p0 + t * (length * f);
            wisp_at(wisps, p, deep * taper);
        }
    }

    // Re-centre mottle and film to 0.5 mean so the tile's average is stable across seeds.
    var m_sum: f32 = 0.0;
    var f_sum: f32 = 0.0;
    for i in SIDE * SIDE {
        m_sum += mottle[i];
        f_sum += film[i];
    }
    let m_off = 0.5 - m_sum / (SIDE * SIDE);
    let f_off = 0.5 - f_sum / (SIDE * SIDE);

    var texel: float4[>..] = [];
    texel.resize(SIDE * SIDE, float4_0);
    for i in SIDE * SIDE {
        texel[i] = float4 {
            clamp(mottle[i] + m_off, 0.0, 1.0),
            clamp(specks[i], 0.0, 1.0),
            clamp(wisps[i], 0.0, 1.0),
            clamp(film[i] + f_off, 0.0, 1.0),
        };
    }
    out.clear();
    out.resize(bytes(), 0);
    var at = 0;
    for level in MIPS {
        let w = SIDE >> level;
        if level > 0 {
            let up = w * 2;
            for y in w {
                for x in w {
                    texel[y * w + x] = (texel[2 * y * up + 2 * x] + texel[2 * y * up + 2 * x + 1]
                                        + texel[(2 * y + 1) * up + 2 * x] + texel[(2 * y + 1) * up + 2 * x + 1]) * 0.25;
                }
            }
        }
        for i in w * w {
            let v = texel[i];
            out[at + 4 * i] = byte(v.x);
            out[at + 4 * i + 1] = byte(v.y);
            out[at + 4 * i + 2] = byte(v.z);
            out[at + 4 * i + 3] = byte(v.w);
        }
        at += 4 * w * w;
    }
}

fn byte(x: f32) -> u8 { (clamp(x, 0.0, 1.0) * 255.0 + 0.5) as u8 }

// The texel (i, j) wrapped onto the tile.
fn wrapped(i: i64, j: i64) -> i64 { (j % SIDE) * SIDE + i % SIDE }

fn wisp_at(wisps: f32[>..]&, p: float2, deep: f32) {
    let i0 = floor(p.x) as i64;
    let j0 = floor(p.y) as i64;
    for dj in -1..2 {
        for di in -1..2 {
            let q = float2 { (i0 + di) + 0.5, (j0 + dj) + 0.5 };
            let dist = length(q - p);
            let cover = clamp(1.0 - dist / 0.85, 0.0, 1.0) * deep;
            guard cover > 0.0 else { continue; }
            let k = wrapped(i0 + di, j0 + dj);
            if cover > wisps[k] { wisps[k] = cover; }
        }
    }
}

// Preview helper for tools/light_tune.goose --dump-glass-tile: organic film, fine dust
// specks, and sparse micro-wisps illuminated forward by the sun.
fn lit_at(tile: u8[>..]&, i: i64, j: i64, w: i64, h: i64, sun: float2, film_k: f32, glint_k: f32) -> f32 {
    let k = wrapped(i, j) * 4;
    let mottle: f32 = tile[k] / 255.0;
    let speck:  f32 = tile[k + 1] / 255.0;
    let wisp:   f32 = tile[k + 2] / 255.0;
    let thick:  f32 = tile[k + 3] / 255.0;
    let eye:    f32 = 1500.0 * MM;
    let v = normalize(float3 { i - 0.5 * w, j - 0.5 * h, -eye });
    let l = normalize(float3 { sun.x / eye, sun.y / eye, 1.0 });
    let from_sun = acos(clamp(-(v.x * l.x + v.y * l.y + v.z * l.z), -1.0, 1.0));
    let lobe = exp(-from_sun / 0.25);
    return (film_k * (0.6 * thick + 0.4 * mottle) + glint_k * (0.25 * speck + 0.15 * wisp)) * lobe;
}
