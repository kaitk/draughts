// The splat oak (task 134): the solitary park oak grown from the measured oak splat's
// skeleton (task 113's reference) instead of a habit, its leaves separate oak leaves in
// rosettes at the shoots' tips where the splat has leaves. The splat has no license, so
// its data stays local: tools/oak_splat.py writes build/notes/tree/oak-splat/oak.txt and
// the light tuner reads it at setup (--oak splat); with no file the habit's oak stays.
// Part of trees, in its namespace: the same segments, limbs and cards as tree_whole.
namespace trees;
import std;
import vec;
import math;
import os;

// A real oak carries a few hundred thousand leaves; the cards' cap for it.
let MAX_SPLAT_CARDS = 400000;

let SPLAT_OAK_PATH = "build/notes/tree/oak-splat/oak.txt";

// A skeleton node: its place (the foot at 0, y up, a unit the tree's height), its radius
// by the pipe model, its parent (-1 the root) and its branch order (0 the trunk).
struct SplatNode { at: float3, radius: f32, parent: i32, order: i32 }

// A cluster of leaves at a shoot's tip: its middle, the node it hangs from, its colour
// (sRGB 0..1) and its leaf mass (0..1).
struct Rosette { at: float3, node: i32, colour: float3, mass: f32 }

root struct SplatOak {
    nodes:      SplatNode[>..] = [],
    rosettes:   Rosette[>..]   = [],
    buttress:   float2[>..]    = [],   // bearing, swell (Tree's)
    buttress_h: f32            = 0.0,  // a share of the height
}

// How the splat oak is grown: its height, its turn about the trunk (radians), the leaves
// in all, a leaf's length (the blade's, world units), its width against its length, and
// the leaves' tint added to the colour's (0 green .. 2 orange-red).
struct SplatGrowth { height: f32, yaw: f32, leaves: i64, leaf: f32, width: f32, tint: f32, seed: u64 = 29 }

// The next word of `text` from `at`, moving `at` past it.
fn next_word(text: const u8[:], at: i64&) -> const u8[:] {
    while at < text.len && (text[at] == ' ' || text[at] == '\n' || text[at] == '\r' || text[at] == '\t') { at++; }
    let from = at;
    while at < text.len && !(text[at] == ' ' || text[at] == '\n' || text[at] == '\r' || text[at] == '\t') { at++; }
    return text[from..at];
}

fn next_f32(text: const u8[:], at: i64&) -> f32 {
    let v, ok = parse_flt(next_word(text, at));
    return if ok { v as f32 } else { 0.0 };
}

fn next_i32(text: const u8[:], at: i64&) -> i32 {
    let v, ok = parse_int(next_word(text, at));
    return if ok { v as i32 } else { -1 };
}

// Reads oak.txt into `oak`; false when it isn't there or doesn't parse.
fn load_splat_oak(oak: SplatOak&, path: const u8[:] = SPLAT_OAK_PATH) -> bool {
    oak.nodes.clear();
    oak.rosettes.clear();
    oak.buttress.clear();
    oak.buttress_h = 0.0;
    var text: u8[>..] = [];
    var loaded = read_file(path, text);
    if !loaded {
        for p in ["../", "../../"] {
            if read_file(str(p, path)[..], text) {
                loaded = true;
                break;
            }
        }
    }
    guard loaded else { return false; }
    var at: i64 = 0;
    guard next_word(text, at) == "nodes" else { return false; }
    let n = next_i32(text, at) as i64;
    for i in n {
        let x = next_f32(text, at);
        let y = next_f32(text, at);
        let z = next_f32(text, at);
        let r = next_f32(text, at);
        let p = next_i32(text, at);
        let o = next_i32(text, at);
        oak.nodes.push(SplatNode { float3 { x, y, z }, r, p, o });
    }
    var word = next_word(text, at);
    if word == "buttress" {
        let k = next_i32(text, at) as i64;
        oak.buttress_h = next_f32(text, at);
        for i in k {
            let b = next_f32(text, at);
            let s = next_f32(text, at);
            oak.buttress.push(float2 { b, s });
        }
        word = next_word(text, at);
    }
    guard word == "rosettes" else { return false; }
    let m = next_i32(text, at) as i64;
    for i in m {
        let x = next_f32(text, at);
        let y = next_f32(text, at);
        let z = next_f32(text, at);
        let node = next_i32(text, at);
        let r = next_f32(text, at);
        let g = next_f32(text, at);
        let b = next_f32(text, at);
        let w = next_f32(text, at);
        guard node >= 0 && (node as i64) < n else { continue; }
        oak.rosettes.push(Rosette { float3 { x, y, z }, node, float3 { r, g, b }, w });
    }
    return oak.nodes.len > 0;
}

struct NodeWork { place: float3, first_kid: i32, next_kid: i32, limb_of: i32, seg_of: i32 }

// A leaf's tint (TREE_LEAF_FRAG's ramp, 0 green .. 2 red) from the splat's colour by its hue.
fn hue_tint(c: float3) -> f32 {
    let hi = max(c.x, max(c.y, c.z));
    let lo = min(c.x, min(c.y, c.z));
    guard hi - lo > 1e-3 else { return 1.0; }
    var h: f32 = 0.0;
    if hi == c.x { h = 60.0 * (c.y - c.z) / (hi - lo); }
    else if hi == c.y { h = 60.0 * (2.0 + (c.z - c.x) / (hi - lo)); }
    else { h = 60.0 * (4.0 + (c.x - c.y) / (hi - lo)); }
    if h < 0.0 { h += 360.0; }
    // The splat's leaves run from 55° (olive-gold) to 27° (russet): olive-gold to russet-ochre
    // on the oak autumn ramp (leaf_atlas::oak_tint_color).
    return clamp(0.55 + (55.0 - h) / 28.0 * 0.60, 0.0, 2.0);
}

// The splat oak in the tree's frame: the skeleton's chains of one order as limbs (tubes
// for orders 0-2, ribbons past them), a twig from a node out to each rosette, and the
// rosette's leaves, each a card: crowded at the shoot's tip, turned out round it by the
// golden angle, as an oak's are. `t` cleared first.
fn grow_splat_oak(t: Tree&, oak: SplatOak&, sg: SplatGrowth) {
    t.segments.clear();
    t.leaves.clear();
    t.limbs.clear();
    t.cards.clear();
    t.left_out = 0;
    t.buttress.clear();
    // The buttresses turned with the tree: a point's bearing grows by the yaw.
    for &b in oak.buttress { t.buttress.push(float2 { b.x + sg.yaw, b.y }); }
    t.buttress_h = oak.buttress_h * sg.height;
    let n = oak.nodes.len;
    guard n > 0 else { return; }
    let cy = cos(sg.yaw);
    let sy = sin(sg.yaw);
    // Each node's place in the tree's frame, its children, its limb and the segment ending
    // at it.
    var w: NodeWork[>..] = [];
    for &nd in oak.nodes {
        let p = nd.at * sg.height;
        w.push(NodeWork { float3 { p.x * cy - p.z * sy, p.y, p.x * sy + p.z * cy }, -1, -1, -1, -1 });
    }
    var root: i64 = 0;
    for i in n {
        let p = oak.nodes[i].parent;
        if p < 0 { root = i; continue; }
        w[i].next_kid = w[p as i64].first_kid;
        w[p as i64].first_kid = i as i32;
    }
    // Chains: each starts at the root or at a node leaving its parent's chain, and runs on
    // through a child of its own order. Breadth first, so a limb's parent comes before it.
    var starts: i32[>..] = [];
    starts.push(root as i32);
    var s: i64 = 0;
    while s < starts.len {
        let head = starts[s] as i64;
        s++;
        let order = oak.nodes[head].order;
        let level = min(order as i64, LEVELS - 1);
        let first = t.segments.len;
        let pnode = oak.nodes[head].parent;
        // From the parent's place, the root's chain from its own.
        var k = head;
        var prev = if pnode >= 0 { pnode as i64 } else { -1 };
        while true {
            if prev >= 0 {
                let ra = min(oak.nodes[prev].radius, oak.nodes[k].radius * 1.6) * sg.height;
                t.segments.push(Segment { w[prev].place, w[k].place, ra, oak.nodes[k].radius * sg.height, level as i32 });
                w[k].seg_of = (t.segments.len - 1) as i32;
            }
            w[k].limb_of = t.limbs.len as i32;
            // The child that carries the chain on: its own order's, the most tips' (the first).
            var on: i64 = -1;
            var c = w[k].first_kid;
            while c >= 0 {
                if oak.nodes[c as i64].order == order && on < 0 { on = c as i64; }
                else { starts.push(c); }
                c = w[c as i64].next_kid;
            }
            guard on >= 0 else { break; }
            prev = k;
            k = on;
        }
        let count = t.segments.len - first;
        let parent_limb = if pnode >= 0 { w[pnode as i64].limb_of } else { -1 };
        var attach = if pnode >= 0 { w[pnode as i64].seg_of } else { -1 };
        if pnode >= 0 && attach < 0 && w[pnode as i64].first_kid >= 0 { attach = 0; }
        if count > 0 {
            t.limbs.push(Limb { first as i32, count as i32, level as i32, parent_limb, attach });
        } else {
            // A lone node: no segment, it hangs from its parent's limb.
            w[head].limb_of = parent_limb;
            w[head].seg_of = attach;
        }
    }
    // The rosettes: the leaves shared out by mass.
    var mass: f32 = 0.0;
    for &r in oak.rosettes { mass += r.mass; }
    let per = sg.leaves / max(mass, 1e-3);
    var d = Dice { mixed(sg.seed) };
    let up = float3 { 0.0, 1.0, 0.0 };
    let golden: f32 = 2.39996;
    for &r in oak.rosettes {
        let want = r.mass * per;
        // Emit crossed 3D spray pairs (2 cards at orthogonal tilt) on active rosettes so
        // sprays have real 3D volume instead of flat planes facing the camera.
        let pairs = clamp(floor(want * 0.5 + roll(d)) as i64, 0, 2);
        guard pairs > 0 else { continue; }
        let p0 = r.at * sg.height;
        let tip = float3 { p0.x * cy - p0.z * sy, p0.y, p0.x * sy + p0.z * cy };
        let nd = r.node as i64;
        let from = w[nd].place;
        var shoot = tip - from;
        let reach = length(shoot);
        let out = normalize(float3 { tip.x, 0.0, tip.z } + up * 0.3);
        shoot = if reach > 1e-3 { normalize(shoot / reach + out * 0.35 + up * 0.25) } else { out };
        // The twig to it, a ribbon, where the rosette stands off its node.
        var seg = w[nd].seg_of;
        if reach > 0.6 * sg.leaf {
            let s0 = t.segments.len;
            let r0 = oak.nodes[nd].radius * sg.height * 0.5;
            t.segments.push(Segment { from, tip, r0, r0 * 0.4, (LEVELS - 1) as i32 });
            t.limbs.push(Limb { s0 as i32, 1, (LEVELS - 1) as i32, w[nd].limb_of, w[nd].seg_of });
            seg = s0 as i32;
        }
        // Higher crown rosettes turn drier/browner as in the reference splat.
        let h_frac = clamp(r.at.y, 0.0, 1.0);
        let tint = hue_tint(r.colour) + sg.tint + max(h_frac - 0.50, 0.0) * 0.9;
        let round0 = roll(d) * TAU;
        for p_idx in pairs {
            let foot = tip + shoot * (sg.leaf * 0.10 * p_idx) + roll_ball(d) * (sg.leaf * 0.18);
            let tilt = roll_between(d, 0.55, 1.35);
            let dir = turned(shoot, tilt, round0 + p_idx * golden);
            let size = sg.leaf * roll_between(d, 0.80, 1.16);
            // Natural tiered/horizontal oak spray orientation (no camera-facing `out` bias):
            // first card mostly horizontal catching sky light, second crossed at ~65–80 deg.
            var face0 = normalize(up * 0.90 + roll_ball(d) * 0.65);
            if dot(face0, up) < 0.15 { face0 = normalize(up * 0.7 + roll_ball(d) * 0.5); }
            var along0 = dir + up * -0.15;
            along0 = along0 - face0 * dot(along0, face0);
            let al0 = length(along0);
            along0 = if al0 > 1e-3 { along0 / al0 } else { turned(face0, PI * 0.5, round0) };
            let side0 = cross(face0, along0);
            let cross_ang = radians(roll_between(d, 62.0, 82.0)) * (if roll(d) < 0.5 { 1.0 } else { -1.0 });
            let face1 = normalize(face0 * cos(cross_ang) + side0 * sin(cross_ang));
            let along1 = normalize(along0 + roll_ball(d) * 0.25 - face1 * dot(along0 + roll_ball(d) * 0.25, face1));
            for c_idx in 2 {
                let face = if c_idx == 0 { face0 } else { face1 };
                let along = if c_idx == 0 { along0 } else { along1 };
                let base = foot - along * (0.18 * size);
                let kind = 4 + min((roll(d) * 4.0) as i64, 3);
                let leaf_tint = clamp(tint + roll_between(d, -0.12, 0.12), 0.0, 2.0);
                if t.cards.len < MAX_SPLAT_CARDS {
                    t.cards.push(Card { foot, base, along, face, size, size * sg.width * roll_between(d, 0.9, 1.1), kind as i32, leaf_tint, seg });
                } else {
                    t.left_out++;
                }
            }
        }
    }
}
