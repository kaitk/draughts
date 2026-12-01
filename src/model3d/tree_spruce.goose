// The Norway spruce of the park (task 134, step 1), built whole rather than grown from a
// habit: one leader to a sharp top; whorls of boughs every SPRUCE_WHORL of the height, their
// length a narrow cone's (SPRUCE_WIDE of the height across at the crown's foot, the trunk
// bare below SPRUCE_FOOT), each bough leaving the trunk level or a little up, sagging along
// its length and turning up at its tip; under it the hanging branchlets of the northern comb
// habit, beside it short level shoots; needle sprays along both and the bough's outer part,
// as cards (Card.kind SPRUCE_SPRAY) the grove's bake draws as sprays, not leaves
// (shaders::GROVE_LEAF_BAKE_FRAG). The look after 3D Shaker's Picea renders (local, in
// build/notes/spruce-ref/, never data). Part of trees, in its namespace.
namespace trees;
import std;
import vec;
import math;

let SPRUCE_WIDE: f32 = 0.35;
let SPRUCE_FOOT: f32 = 0.11;
let SPRUCE_WHORL: f32 = 0.03;
// The card kind that marks a needle spray.
let SPRUCE_SPRAY = 7;

fn spruce_ease(a: f32, b: f32, x: f32) -> f32 {
    let k = clamp((x - a) / (b - a), 0.0, 1.0);
    return k * k * (3.0 - 2.0 * k);
}
fn spruce_mix(a: f32, b: f32, k: f32) -> f32 { a + (b - a) * k }

// A chain of `n` segments from p along a bough's way: level, its length, its radius at the
// foot and at the tip, and its pitch (radians up from level) at the foot, how far it sags by
// its middle and how far its last third turns back up; `round` its bearing in the xz plane.
// Its segments go into t as one limb (hanging from `parent` at its segment `attach`); the
// joints' places into `at`.
fn spruce_chain(t: Tree&, p: float3, round: f32, pitch: f32, sag: f32, lift: f32, length: f32, r0: f32, r1: f32,
                level: i64, n: i64, parent: i32, attach: i32, at: float3[>..]&) -> i32 {
    at.clear();
    at.push(p);
    let first = t.segments.len;
    var q = p;
    let out = float3 { cos(round), 0.0, sin(round) };
    for k in n {
        let u = (k as f32 + 0.5) / n;
        // Pitch: down by the sag toward the middle and on, back up over the last third.
        let down = sag * min(u * 1.6, 1.0);
        let up = lift * spruce_ease(0.62, 1.0, u);
        let a = pitch - down + up;
        let dir = out * cos(a) + float3 { 0.0, sin(a), 0.0 };
        let b = q + dir * (length / n);
        let ra = r0 + (r1 - r0) * (k as f32 / n);
        let rb = r0 + (r1 - r0) * ((k + 1) as f32 / n);
        if t.segments.len < MAX_WHOLE_SEGMENTS { t.segments.push(Segment { q, b, ra, rb, level as i32 }); }
        q = b;
        at.push(q);
    }
    let count = t.segments.len - first;
    guard count > 0 && t.limbs.len < MAX_LIMBS else { return -1; }
    t.limbs.push(Limb { first as i32, count as i32, level as i32, parent, attach });
    return (t.limbs.len - 1) as i32;
}

// A point `s` (0..1) along the joints in `at` and the segment it falls in (from `first`).
fn along_chain(at: float3[>..]&, s: f32) -> float3, i64 {
    let n = at.len - 1;
    let f = clamp(s, 0.0, 0.9999) * n;
    let k = f as i64;
    let a = at[k];
    let b = at[k + 1];
    return a + (b - a) * (f - k as f32), k;
}

// Needle sprays along a shoot from s0 to its tip (`at` its joints, `seg0` its first segment):
// every `step` world units a card `size` long running out along the shoot, facing `face`
// turned a little at random, its width `wide` of its length.
fn spruce_sprays(t: Tree&, d: Dice&, at: float3[>..]&, seg0: i64, s0: f32, step: f32, size: f32, wide: f32, face: float3, tint: f32) {
    var len: f32 = 0.0;
    for k in at.len - 1 { len += length(at[k + 1] - at[k]); }
    guard len > 1e-3 else { return; }
    let count = max((len * (1.0 - s0) / step) as i64, 1);
    for i in count {
        let s = s0 + (1.0 - s0) * ((i as f32 + roll(d) * 0.6) / count);
        let p, k = along_chain(at, s);
        let way = normalize(at[k + 1] - at[k]);
        var f = normalize(face + roll_ball(d) * 0.35);
        var along = way - f * dot(way, f);
        let al = length(along);
        guard al > 1e-3 else { continue; }
        along = along / al;
        let sz = size * roll_between(d, 0.8, 1.2);
        guard t.cards.len < MAX_CARDS else { t.left_out++; return; }
        t.cards.push(Card { p, p + along * (sz * 0.3), along, f, sz, sz * wide, SPRUCE_SPRAY as i32, tint + roll_between(d, -0.08, 0.08),
                            (seg0 + k) as i32 });
    }
}

// The spruce `height` world units tall, from `seed`.
fn grow_spruce(t: Tree&, height: f32, seed: f32) {
    t.segments.clear();
    t.leaves.clear();
    t.limbs.clear();
    t.cards.clear();
    t.left_out = 0;
    t.buttress.clear();
    t.buttress_h = 0.0;
    var d = Dice { mixed((seed * 1000.0) as u64 + 77) };
    let h = height;
    // The trunk to a sharp leader: its radius falling from 0.012 of the height to a point.
    var trunk_at: float3[>..] = [];
    let trunk_n = 28;
    let first = t.segments.len;
    trunk_at.push(float3_0);
    let lean = roll_ball(d) * (0.004 * h);
    for k in trunk_n {
        let u0 = k as f32 / trunk_n;
        let u1 = (k + 1) as f32 / trunk_n;
        let a = trunk_at[k];
        let b = float3 { lean.x * u1 * u1, h * u1, lean.z * u1 * u1 };
        let ra = 0.012 * h * (1.0 - 0.94 * u0);
        let rb = 0.012 * h * (1.0 - 0.94 * u1);
        t.segments.push(Segment { a, b, ra, rb, 0 });
        trunk_at.push(b);
    }
    t.limbs.push(Limb { first as i32, trunk_n as i32, 0, -1, -1 });
    // The whorls.
    var bough: float3[>..] = [];
    var shoot: float3[>..] = [];
    let base = SPRUCE_FOOT * h;
    var y = base;
    let up = float3 { 0.0, 1.0, 0.0 };
    while y < 0.985 * h {
        let u = (y - base) / (h - base);
        // The cone: SPRUCE_WIDE of the height across at its foot with the shoots beside the boughs, narrowing a little faster
        // near the top; the lowest whorls a little shorter.
        let reach = 0.44 * SPRUCE_WIDE * h * pow(1.0 - u, 0.8 as f32) * (0.82 + 0.18 * spruce_ease(0.0, 0.12, u));
        let tk = min((y / h * trunk_n) as i64, trunk_n - 1);
        let n = 5 + (roll(d) * 3.0) as i64;
        let round0 = roll(d) * TAU;
        for b in n {
            let round = round0 + TAU * (b as f32 + roll_between(d, -0.2, 0.2)) / n;
            let length = reach * roll_between(d, 0.82, 1.1);
            guard length > 0.04 * h * 0.1 else { continue; }
            // Level near the top's few, level to a little up in the middle, out and down below;
            // the sag and the turn up strongest low in the crown.
            let pitch = spruce_mix(-0.02, 0.55, spruce_ease(0.35, 0.95, u)) + roll_between(d, -0.06, 0.06);
            let sag = spruce_mix(0.45, 0.15, u) * roll_between(d, 0.8, 1.2);
            let lift = spruce_mix(0.55, 0.3, u);
            let r0 = max(0.04 * length, 0.0012 * h);
            let foot = trunk_at[tk] + float3 { cos(round), 0.0, sin(round) } * (0.01 * h * (1.0 - u));
            let limb = spruce_chain(t, foot, round, pitch, sag, lift, length, r0, r0 * 0.2, 1, 6, 0, (first + tk) as i32, bough);
            guard limb >= 0 else { continue; }
            let seg0 = t.limbs[limb as i64].first as i64;
            let out = float3 { cos(round), 0.0, sin(round) };
            let side = float3 { -out.z, 0.0, out.x };
            // The comb: branchlets hanging under the bough from a fifth of the way out, longest
            // at its middle and low in the crown; and short level shoots beside it.
            let hang = (0.14 + 0.26 * (1.0 - u)) * length;
            let step = 0.016 * h;
            let combs = (length * 0.8 / step) as i64;
            for c in combs {
                let s = 0.2 + 0.78 * (c as f32 + roll(d) * 0.5) / max(combs, 1);
                let p, k = along_chain(bough, s);
                let mid = 1.0 - abs(2.0 * s - 1.1);
                let sgn: f32 = if c % 2 == 0 { 1.0 } else { -1.0 };
                // Hanging: down, a little out and to its side.
                let hl = hang * (0.45 + 0.55 * mid) * roll_between(d, 0.7, 1.15);
                let hround = atan2(out.z + side.z * sgn * 0.6, out.x + side.x * sgn * 0.6);
                let hl_limb = spruce_chain(t, p, hround, -1.15 + roll_between(d, -0.2, 0.25), 0.15, -0.1, hl, r0 * 0.12, r0 * 0.04, 3, 2,
                                           limb, (seg0 + k) as i32, shoot);
                if hl_limb >= 0 {
                    let face = normalize(side * sgn + out * 0.3 + roll_ball(d) * 0.2);
                    spruce_sprays(t, d, shoot, t.limbs[hl_limb as i64].first as i64, 0.05, 0.007 * h, 0.012 * h, 0.55, face, 0.0);
                }
                // Level: out to the side and forward, flat sprays facing up.
                let ll = (0.12 + 0.18 * mid) * length * roll_between(d, 0.7, 1.2);
                let lround = atan2(out.z * 0.6 + side.z * sgn, out.x * 0.6 + side.x * sgn);
                let lv_limb = spruce_chain(t, p, lround, 0.05, 0.12, 0.2, ll, r0 * 0.12, r0 * 0.04, 3, 2, limb, (seg0 + k) as i32, shoot);
                if lv_limb >= 0 {
                    spruce_sprays(t, d, shoot, t.limbs[lv_limb as i64].first as i64, 0.0, 0.007 * h, 0.011 * h, 0.7, up, 0.0);
                }
            }
            // Sprays on the bough's outer part, facing up, thicker at its upturned tip.
            spruce_sprays(t, d, bough, seg0, 0.35, 0.006 * h, 0.013 * h, 0.7, up, 0.0);
        }
        y += SPRUCE_WHORL * h * roll_between(d, 0.8, 1.2) * (1.0 - 0.35 * u);
    }
    // The leader's last metres: sprays round its tip, so it ends in a point.
    var top_at: float3[>..] = [];
    for k in 5 { top_at.push(trunk_at[trunk_n - 4 + k]); }
    for k in 3 {
        let round = roll(d) * TAU;
        let face = float3 { cos(round), 0.0, sin(round) };
        spruce_sprays(t, d, top_at, (first + trunk_n - 4) as i64, 0.0, 0.006 * h, 0.01 * h, 0.5, face, 0.0);
    }
}
