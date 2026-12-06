// A tree grown from a measured QSM cylinder skeleton (e.g. the Espoo Norway maple from
// BayesForest / Potapov et al. 2017) instead of a procedural habit. tools/qsm_maple.py
// writes build/notes/tree/espoo-maple/maple.txt; render3d reads it at setup when asked
// (--maple qsm), falling back to grow_whole when the file is absent.
// Part of trees, in its namespace: populates the same Tree.segments, Tree.limbs,
// Tree.cards, Tree.leaves and Tree.buttress as tree_whole.goose so wood_mesh,
// tree_junctions, leaf_cards, crown_grid, wind, and draw_map all work unchanged.
namespace trees;
import std;
import vec;
import math;
import os;

let QSM_MAPLE_PATH = "build/notes/tree/espoo-maple/maple.txt";

// A node of a normalized QSM tree: foot at origin, y up, height normalized to 1.0.
struct QsmNode { at: float3, radius: f32, parent: i32, order: i32, branch: i32 }

root struct QsmTree {
    height_m: f32          = 11.253,
    nodes:    QsmNode[>..] = [],
}

// Reads a QSM skeleton file written by tools/qsm_maple.py into `q`; false if missing or invalid.
fn load_qsm_tree(q: QsmTree&, path: const u8[:] = QSM_MAPLE_PATH) -> bool {
    q.nodes.clear();
    q.height_m = 11.253;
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
    guard next_word(text, at) == "qsm" else { return false; }
    let ver = next_i32(text, at);
    guard ver == 1 else { return false; }
    var word = next_word(text, at);
    if word == "height_m" {
        q.height_m = next_f32(text, at);
        word = next_word(text, at);
    }
    guard word == "nodes" else { return false; }
    let n = next_i32(text, at) as i64;
    guard n > 1 else { return false; }
    for i in n {
        let x = next_f32(text, at);
        let y = next_f32(text, at);
        let z = next_f32(text, at);
        let r = next_f32(text, at);
        let p = next_i32(text, at);
        let o = next_i32(text, at);
        let b = next_i32(text, at);
        q.nodes.push(QsmNode { float3 { x, y, z }, r, p, o, b });
    }
    return q.nodes.len > 1;
}

struct QsmWork { place: float3, first_kid: i32, next_kid: i32, limb_of: i32, seg_of: i32 }

// Populates `t` from the measured QSM skeleton `q` in the tree's frame (at `w.foot`,
// scaled uniformly to `height_m` metres — or `q.height_m` if <= 0 — and rotated by `yaw`
// radians about Y). Branches follow the original QSM branch IDs into continuous chains for
// tapered tubes (orders 0-2) and ribbons (orders 3+). Opposite-paired Norway maple foliage
// (add_plates) is placed on the measured distal branch tips and short terminal shoots,
// adapted by `season` (looks::AUTUMN patchy shedding, SUMMER full lush canopy, SPRING
// lighter fresh green, WINTER bare wood).
fn grow_qsm_maple(t: Tree&, q: QsmTree&, w: Whole&, v: View&, sight: Sight&, cull: bool,
                  height_m: f32 = 0.0, yaw: f32 = 0.0, season: i64 = looks::AUTUMN, seed: u64 = 37) {
    t.segments.clear();
    t.leaves.clear();
    t.limbs.clear();
    t.cards.clear();
    t.limb_shed.clear();
    t.left_out = 0;
    t.buttress.clear();
    let n = q.nodes.len;
    guard n > 1 else { return; }

    let h_m = if height_m > 0.0 { height_m } else { q.height_m };
    let scale = h_m * surfaces::METRE;
    let cy = cos(yaw);
    let sy = sin(yaw);

    // Subtle organic root buttressing at ground level (5 flares, 6% of height).
    var d = Dice { mixed(seed) };
    let b0 = roll(d) * TAU;
    for k in 5 {
        let ang = b0 + k * (TAU / 5.0) + roll_between(d, -0.25, 0.25);
        t.buttress.push(float2 { ang, roll_between(d, 0.16, 0.28) });
    }
    t.buttress_h = 0.06 * scale;

    var wk: QsmWork[>..] = [];
    for &nd in q.nodes {
        let p = nd.at * scale;
        let rot = float3 { p.x * cy - p.z * sy, p.y, p.x * sy + p.z * cy };
        wk.push(QsmWork { w.foot + rot, -1, -1, -1, -1 });
    }
    var root: i64 = 0;
    for i in n {
        let p = q.nodes[i].parent;
        if p < 0 { root = i; continue; }
        wk[i].next_kid = wk[p as i64].first_kid;
        wk[p as i64].first_kid = i as i32;
    }

    // Build continuous branch chains in BFS order (parent limb always precedes child limb).
    var starts: i32[>..] = [];
    starts.push(root as i32);
    var si: i64 = 0;
    while si < starts.len {
        let head = starts[si] as i64;
        si++;
        let bid = q.nodes[head].branch;
        let order = q.nodes[head].order;
        let level = min(order as i64, LEVELS - 1);
        let first = t.segments.len;
        let pnode = q.nodes[head].parent;
        var k = head;
        var prev = if pnode >= 0 { pnode as i64 } else { -1 };
        while true {
            if prev >= 0 {
                let pa = wk[prev].place;
                let pb = wk[k].place;
                if length(pb - pa) > 1e-4 {
                    let rk = q.nodes[k].radius * scale;
                    // At a fork (parent belongs to another branch), cap base radius near child's
                    // so thin side twigs don't start with the trunk's radius.
                    let rp = q.nodes[prev].radius * scale;
                    let ra = if q.nodes[prev].branch == bid { rp } else { min(rp, rk * 1.35) };
                    if t.segments.len < MAX_WHOLE_SEGMENTS {
                        t.segments.push(Segment { pa, pb, ra, rk, level as i32 });
                        wk[k].seg_of = (t.segments.len - 1) as i32;
                    } else {
                        t.left_out++;
                    }
                }
            }
            wk[k].limb_of = t.limbs.len as i32;
            // Continue along the child with the same QSM branch ID; queue all other children.
            var on: i64 = -1;
            var c = wk[k].first_kid;
            while c >= 0 {
                if q.nodes[c as i64].branch == bid && on < 0 { on = c; }
                else { starts.push(c); }
                c = wk[c as i64].next_kid;
            }
            guard on >= 0 else { break; }
            prev = k;
            k = on;
        }
        let count = t.segments.len - first;
        let parent_limb = if pnode >= 0 { wk[pnode as i64].limb_of } else { -1 };
        var attach = if pnode >= 0 { wk[pnode as i64].seg_of } else { -1 };
        if pnode >= 0 && attach < 0 && wk[pnode as i64].first_kid >= 0 { attach = 0; }
        if count > 0 && t.limbs.len < MAX_LIMBS {
            t.limbs.push(Limb { first as i32, count as i32, level as i32, parent_limb, attach });
        } else if count == 0 {
            wk[head].limb_of = parent_limb;
            wk[head].seg_of = attach;
        }
    }

    // Prepare Whole parameters scaled to this QSM specimen for add_plates.
    var qw = w;
    qw.height = scale;
    qw.middle = float3 { 0.0, scale * 0.52, 0.0 };
    qw.crown = float4 { scale * 0.44, scale * 0.48, scale * 0.44, w.crown.w };
    // Ensure plates and bent blades are active for QSM foliage.
    if qw.growth.plates.x <= 0.0 { qw.growth = GROWTH_MAPLE_PLATES; }
    let is_winter = season == looks::WINTER;
    let is_summer = season == looks::SUMMER;
    let is_spring = season == looks::SPRING;
    if is_summer {
        qw.leafy = 1.0;
        qw.leaf = w.leaf * 1.15;
        qw.growth.plates.y = 4.0;
        qw.growth.tilt.y = 0.0;
    } else if is_spring {
        qw.leafy = 0.90;
        qw.growth.plates.y = 2.0;
        qw.growth.tilt.y = 0.0;
    } else if !is_winter {
        // Mid-to-late October autumn: partial per-spur drop and drooping October leaf tilts.
        qw.leafy = clamp(w.leafy * 0.85, 0.0, 1.0);
        qw.growth.plates.y = 2.0;
        qw.growth.tilt.y = 2.0;
    }
    let crown_r_m = max(scale * 0.42, 1.0);

    // Place opposite-paired Norway maple foliage on distal terminal nodes.
    let up = float3 { 0.0, 1.0, 0.0 };
    let metre = surfaces::METRE;
    for i in n {
        guard wk[i].first_kid < 0 else { continue; }
        let p = q.nodes[i].parent;
        guard p >= 0 else { continue; }
        let seg_idx = wk[i].seg_of as i64;
        guard seg_idx >= 0 && seg_idx < t.segments.len else { continue; }
        let tip = wk[i].place;
        let base = wk[p as i64].place;
        let rel_h = (tip.y - w.foot.y) / max(scale, 1.0);
        guard rel_h > 0.06 else { continue; }
        let raw_dir = tip - base;
        let dl = length(raw_dir);
        guard dl > 1e-4 else { continue; }
        let axis = raw_dir / dl;

        // Extend one short terminal current-year shoot along the measured distal axis.
        let shoot_len = roll_between(d, 0.14, 0.28) * metre;
        let shoot_dir = normalize(axis * 0.85 + up * 0.15 + roll_ball(d) * 0.12);
        let tip_end = tip + shoot_dir * shoot_len;
        let r_twig = min(q.nodes[i].radius * scale, 0.0025 * metre);
        let s_main = t.segments.len;
        if s_main < MAX_WHOLE_SEGMENTS && t.limbs.len < MAX_LIMBS {
            t.segments.push(Segment { tip, tip_end, r_twig, r_twig * 0.5, LEVELS - 1 });
            t.limbs.push(Limb { s_main as i32, 1, LEVELS - 1, wk[i].limb_of, wk[i].seg_of });
        }
        guard !is_winter && qw.leafy > 0.0 else { continue; }

        // Per-branch correlated seasonal palette and autumn shedding.
        var bd = Dice { mixed(q.nodes[i].branch as u64 * 0x9E3779B97F4A7C15 ^ seed) };
        let branch_tint = if is_summer {
            -0.35 + roll_between(bd, -0.10, 0.10)
        } else if is_spring {
            0.05 + roll_between(bd, -0.08, 0.12)
        } else {
            clamp(qw.autumn * 0.85 + roll_between(bd, -0.35, 0.35), 0.25, 1.85)
        };
        if !is_summer && !is_spring {
            // Patchy autumn shedding by branch: higher on wind-exposed upper crown, deep
            // shaded interior, and branches already turned deepest amber/orange.
            let outer = hypot(tip.x - w.foot.x, tip.z - w.foot.z) / crown_r_m;
            let top_shed = 0.22 * model3d::ease(0.72, 1.0, rel_h);
            let inner_shed = 0.15 * (1.0 - model3d::ease(0.15, 0.40, outer));
            let turn_shed = 0.12 * model3d::ease(1.1, 1.7, branch_tint);
            let shed_prob = clamp(0.24 + top_shed + inner_shed + turn_shed, 0.12, 0.72);
            guard roll(bd) >= shed_prob else { continue; }
        }

        var pts:  float3[13] = [float3_0; 13];
        var dirs: float3[13] = [up; 13];
        pts[0] = tip;
        pts[1] = tip_end;
        dirs[0] = shoot_dir;
        dirs[1] = shoot_dir;
        let use_seg = if s_main < t.segments.len { s_main } else { seg_idx };
        add_plates(t, qw, v, sight, cull, d, pts, dirs, 1, branch_tint, true, use_seg);

        // Add opposite pairs of short lateral current-year shoots on outer/higher-order tips
        // to build volumetric 3D sprays (two tiers in summer for a full canopy, one in autumn).
        let lat_ord = if is_summer { 1 } else { 2 };
        let lat_prob: f32 = if is_summer { 0.94 } else if is_spring { 0.78 } else { 0.62 };
        guard q.nodes[i].order >= lat_ord && roll(d) < lat_prob else { continue; }
        let lat_tiers = if is_summer { 2 } else { 1 };
        let roll_ang = roll(d) * TAU;
        for tier in lat_tiers {
            let tier_roll = roll_ang + tier * (PI * 0.5);
            for side_i in 2 {
                let side_dir = turned(axis, radians(roll_between(d, 38.0, 58.0)), tier_roll + side_i * PI);
                let lat_dir = normalize(side_dir * 0.85 + up * 0.15);
                let lat_len = roll_between(d, 0.10, 0.22) * metre;
                let lat_foot = base + raw_dir * roll_between(d, 0.30 + tier * 0.25, 0.60 + tier * 0.28);
                let lat_end = lat_foot + lat_dir * lat_len;
                let s_lat = t.segments.len;
                if s_lat < MAX_WHOLE_SEGMENTS && t.limbs.len < MAX_LIMBS {
                    t.segments.push(Segment { lat_foot, lat_end, r_twig * 0.85, r_twig * 0.4, LEVELS - 1 });
                    t.limbs.push(Limb { s_lat as i32, 1, LEVELS - 1, wk[i].limb_of, wk[i].seg_of });
                }
                pts[0] = lat_foot;
                pts[1] = lat_end;
                dirs[0] = lat_dir;
                dirs[1] = lat_dir;
                let lat_seg = if s_lat < t.segments.len { s_lat } else { seg_idx };
                add_plates(t, qw, v, sight, cull, d, pts, dirs, 1, branch_tint, true, lat_seg);
            }
        }
    }
}
