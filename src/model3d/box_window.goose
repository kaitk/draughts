// The box window of task 127 (build/notes/window-reference/'s specification, fitted to the
// library's opening; the look kept as plain as a restored manor's new windows): at each of
// the two glass planes a casement of a frame (jambs, head, foot, transom, the upper lights'
// mullion), two fixed upper lights of 3 × 3 panes, two lower leaves of one bar each meeting
// under the left one's lip, all in one description that the mesh, the light's members
// (casement_members) and the shaders' casement read. In the window's own metres, as
// shell_mesh's builders take them: x along the wall from the window's middle (+x on the
// left seen from the room), y up from the floor, z out of the wall (into it negative).
// box_window_on picks it over window B's casement (the light tuner's --box-window).
namespace room_shell;
import std;
import vec;
import math;

// The box window is the room's window (the user, 2026-11-27); off, window B's casements
// (casement_quiet, joinery's members, light.goose's B measures), kept only until they are
// dropped (task 127).
var box_window_on = true;

// The measures (metres). Variant C (Baltic manor inward-opening kastaken): the outer frame
// (leng) sits recessed at 35 mm before the glass plane (z = -0.365 m inner); the inward-opening
// lower sashes protrude 15 mm roomward proud of the frame (z = -0.350 m, clearing the folded
// shutters at -0.345 m) with a 12 mm stepped overlap (valts) onto the jambs, foot and transom;
// the fixed upper lights sit recessed 8 mm behind the frame face; the glass lies 22 mm behind
// each light's face.
let BOX_FRAME_FACE:   f32 = 0.035;
let BOX_FRAME_DEEP:   f32 = 0.08;
let BOX_REBATE:       f32 = 0.015;
let BOX_OVERLAP:      f32 = 0.012;
let BOX_UPPER_RECESS: f32 = 0.008;
let BOX_GLASS_IN:     f32 = 0.028;
let BOX_SASH_DEEP:    f32 = 0.045;
let BOX_BAR_DEEP:     f32 = 0.04;
let BOX_WEB:          f32 = 0.008;
// The frame's foot over the sill (28 mm total, leaving 16 mm visible recessed below the
// 12 mm overhanging bottom sash rail), its head, the transom two thirds up, the upper mullion.
let BOX_FOOT_UNDER: f32 = 0.03;
let BOX_FOOT:       f32 = 0.028;
let BOX_LEDGE_H:    f32 = 0.014;
let BOX_LEDGE_OUT:  f32 = 0.024;
let BOX_HEAD:       f32 = 0.07;
let BOX_TRANSOM:    f32 = 0.09;
let BOX_MULLION:    f32 = 0.06;
// The leaves' stiles and rails (clear-opening widths; adding the 12 mm overlap gives 62 mm
// outer stiles, 62 mm top rails, and 85 mm bottom rails), the upper lights' surround, the bars.
let BOX_STILE:     f32 = 0.05;
let BOX_RAIL_TOP:  f32 = 0.05;
let BOX_RAIL_LOW:  f32 = 0.073;
let BOX_SURROUND:  f32 = 0.04;
let BOX_BAR_UPPER: f32 = 0.024;
let BOX_BAR_LOWER: f32 = 0.032;
// The rounded step from a member's face down to the glass round every pane (its radius).
let BOX_STEP: f32 = 0.006;
// The active (left) leaf's cover astragal (lip) over the meeting: overlap, width on own leaf,
// and thickness (flush at 0 so the meeting seam is screen-space filtered instead of a sub-pixel step).
let BOX_LIP_OVER: f32 = 0.012;
let BOX_LIP_ON:   f32 = 0.044;
let BOX_LIP_DEEP: f32 = 0.0;

// What a member is, for the mesh: the frame's, a light's edge, a bar, the lip, the
// lunette over the casements (the wall's, for the light only).
let PART_FRAME = 0;
let PART_EDGE = 1;
let PART_BAR = 2;
let PART_LIP = 3;
let PART_WALL = 4;

// How far past its glass plane (o.glass.x, .y) a casement's glass lies, metres into the
// wall: the inner box casement's before it (its leaves protrude roomward by BOX_REBATE),
// the outer's behind it (recessed outward by BOX_REBATE); window B's 18 mm behind it.
fn pane_in() -> f32 { if box_window_on { -(BOX_FRAME_FACE + BOX_REBATE - BOX_GLASS_IN) } else { 0.018 } }
fn pane_out() -> f32 { if box_window_on { -(BOX_FRAME_FACE - BOX_REBATE - BOX_GLASS_IN) } else { 0.018 } }

// A light: where it meets the frame, the mullion or the other leaf (x0, y0, x1, y1), its
// members' widths round it (x0's side, x1's, the foot, the head), its panes across and up
// between bars `bar` wide, and its leaf (-1 fixed; the leaves hinge on their outer edge).
struct BoxLight {
    box:    float4,
    edges:  float4,
    across: i64,
    up:     i64,
    bar:    f32,
    leaf:   i64,
}

// One casement at the glass plane `g` metres into the wall: the jambs' inner edge (x) and
// the niche's half width, the foot's, head's and transom's heights (y0, y1), the mullion's
// half width, the faces' depths (z: the frame's face and back, the leaves' face and back,
// the glass), its four lights (the left leaf, the right, the upper left, the upper right).
struct BoxCasement {
    g:       f32,
    sill_y:  f32,
    inner:   bool,
    jamb:    float2,
    foot:    float2,
    head:    float2,
    transom: float2,
    mullion: f32,
    frame_z: float2,
    sash_z:  float2,
    upper_z: float2,
    glass_z: f32,
    lights:  BoxLight[4],
}

fn box_casement(o: Opening, g: f32, inner: bool = true) -> BoxCasement {
    let gx = 0.5 * o.glass.w - CASE_FRAME;
    let s = o.sill;
    let h = o.sill + o.height;
    let zt = s + (h - s) * 2.0 / 3.0;
    let foot = float2 { s - BOX_FOOT_UNDER, s + BOX_FOOT };
    let head = float2 { h - BOX_HEAD, h };
    let transom = float2 { zt - 0.5 * BOX_TRANSOM, zt + 0.5 * BOX_TRANSOM };
    let mh = 0.5 * BOX_MULLION;
    let face = -(g - BOX_FRAME_FACE);
    // Inner lower sashes open inward: they sit proud (+BOX_REBATE) of the outer frame with a
    // stepped overlap (valts). Outer lower sashes open outward: recessed from the cavity side.
    let sash = if inner { face + BOX_REBATE } else { face - BOX_REBATE };
    let upper_face = face - BOX_UPPER_RECESS;
    let ov = if inner { BOX_OVERLAP } else { 0.0 };
    let low_l = float4 { BOX_STILE, BOX_STILE + ov, BOX_RAIL_LOW + ov, BOX_RAIL_TOP + ov };
    let low_r = float4 { BOX_STILE + ov, BOX_STILE, BOX_RAIL_LOW + ov, BOX_RAIL_TOP + ov };
    let up = float4 { BOX_SURROUND, BOX_SURROUND, BOX_SURROUND, BOX_SURROUND };
    return BoxCasement {
        g, s, inner, float2 { gx, 0.5 * o.width }, foot, head, transom, mh,
        float2 { face, face - BOX_FRAME_DEEP },
        float2 { sash, sash - BOX_SASH_DEEP },
        float2 { upper_face, upper_face - BOX_SASH_DEEP },
        sash - BOX_GLASS_IN,
        [BoxLight { float4 { 0.0, foot.y - ov, gx + ov, transom.x + ov }, low_l, 1, 2, BOX_BAR_LOWER, 0 },
         BoxLight { float4 { -gx - ov, foot.y - ov, 0.0, transom.x + ov }, low_r, 1, 2, BOX_BAR_LOWER, 1 },
         BoxLight { float4 { mh, transom.y, gx, head.x }, up, 3, 3, BOX_BAR_UPPER, -1 },
         BoxLight { float4 { -gx, transom.y, -mh, head.x }, up, 3, 3, BOX_BAR_UPPER, -1 }],
    };
}

// A light's glazed area inside its members (x0, y0, x1, y1), and a pane's size.
fn glazed_of(l: BoxLight) -> float4 {
    return float4 { l.box.x + l.edges.x, l.box.y + l.edges.z, l.box.z - l.edges.y, l.box.w - l.edges.w };
}
fn pane_size(l: BoxLight) -> float2 {
    let a = glazed_of(l);
    return float2 { (a.z - a.x - (l.across - 1) * l.bar) / l.across, (a.w - a.y - (l.up - 1) * l.bar) / l.up };
}
// Pane (i, j)'s glass (x0, y0, x1, y1), and its cell: out to the light's edge or a bar's middle.
fn pane_of(l: BoxLight, i: i64, j: i64) -> float4 {
    let a = glazed_of(l);
    let p = pane_size(l);
    let x0 = a.x + i * (p.x + l.bar);
    let y0 = a.y + j * (p.y + l.bar);
    return float4 { x0, y0, x0 + p.x, y0 + p.y };
}
fn cell_of(l: BoxLight, i: i64, j: i64) -> float4 {
    let p = pane_of(l, i, j);
    let hb = 0.5 * l.bar;
    return float4 { if i == 0 { l.box.x } else { p.x - hb }, if j == 0 { l.box.y } else { p.y - hb },
                    if i == l.across - 1 { l.box.z } else { p.z + hb }, if j == l.up - 1 { l.box.w } else { p.w + hb } };
}

// A box of a window's casements, in the window's own metres: x along the wall from its
// middle, y up from the floor, z out of the wall (into it negative), as box_m takes them;
// its part and its light (-1 the frame's).
struct Member { lo: float3, hi: float3, part: i64 = PART_FRAME, light: i64 = -1 }
let MEMBERS = 96;

fn member(lo: float3, hi: float3, part: i64, light: i64) -> Member { Member { lo, hi, part, light } }

// The boxes of casement c that stop the sun: the frame's, each light's edges and bars (the
// bars as their face to the glass and their web behind it), the lip.
fn box_members(c: BoxCasement, out: Member[..MEMBERS]&) {
    let f = c.frame_z;
    let w = c.jamb.y;
    out.push(member(float3 { -w, c.foot.x, f.y }, float3 { -c.jamb.x, c.head.y, f.x }, PART_FRAME, -1));
    out.push(member(float3 { c.jamb.x, c.foot.x, f.y }, float3 { w, c.head.y, f.x }, PART_FRAME, -1));
    out.push(member(float3 { -c.jamb.x, c.head.x, f.y }, float3 { c.jamb.x, c.head.y, f.x }, PART_FRAME, -1));
    out.push(member(float3 { -c.jamb.x, c.foot.x, f.y }, float3 { c.jamb.x, c.foot.y, f.x }, PART_FRAME, -1));
    out.push(member(float3 { -c.jamb.x, c.transom.x, f.y }, float3 { c.jamb.x, c.transom.y, f.x }, PART_FRAME, -1));
    out.push(member(float3 { -c.mullion, c.transom.y, f.y }, float3 { c.mullion, c.head.x, f.x }, PART_FRAME, -1));
    for l, k in c.lights {
        let sz = if l.leaf >= 0 { c.sash_z } else { c.upper_z };
        let z0 = sz.y;
        let z1 = sz.x;
        let zb = z1 - BOX_BAR_DEEP;
        let gz = z1 - BOX_GLASS_IN;
        let a = glazed_of(l);
        out.push(member(float3 { l.box.x, l.box.y, z0 }, float3 { a.x, l.box.w, z1 }, PART_EDGE, k));
        out.push(member(float3 { a.z, l.box.y, z0 }, float3 { l.box.z, l.box.w, z1 }, PART_EDGE, k));
        out.push(member(float3 { a.x, l.box.y, z0 }, float3 { a.z, a.y, z1 }, PART_EDGE, k));
        out.push(member(float3 { a.x, a.w, z0 }, float3 { a.z, l.box.w, z1 }, PART_EDGE, k));
        let p = pane_size(l);
        let hw = 0.5 * BOX_WEB;
        for i in 1..l.across {
            let x = a.x + i * (p.x + l.bar) - 0.5 * l.bar;
            out.push(member(float3 { x - 0.5 * l.bar, a.y, gz }, float3 { x + 0.5 * l.bar, a.w, z1 }, PART_BAR, k));
            out.push(member(float3 { x - hw, a.y, zb }, float3 { x + hw, a.w, gz }, PART_BAR, k));
        }
        for j in 1..l.up {
            let y = a.y + j * (p.y + l.bar) - 0.5 * l.bar;
            out.push(member(float3 { a.x, y - 0.5 * l.bar, gz }, float3 { a.z, y + 0.5 * l.bar, z1 }, PART_BAR, k));
            out.push(member(float3 { a.x, y - hw, zb }, float3 { a.z, y + hw, gz }, PART_BAR, k));
        }
    }
    if BOX_LIP_DEEP > 0.0 {
        let lo = c.lights[0];
        let z1 = c.sash_z.x;
        out.push(member(float3 { -BOX_LIP_OVER, lo.box.y, z1 }, float3 { BOX_LIP_ON, lo.box.w, z1 + BOX_LIP_DEEP }, PART_LIP, 0));
    }
}

// A leaf's hinges' axis (x, z) and their middles' heights: Variant C cranked 3-screw
// antique brass architectural hinge — surface plate on the recessed outer frame jamb,
// cranked knuckle placing the 3-knuckle finial barrel flush with the proud sash front arris.
let BOX_HINGE_R:  f32 = 0.0055;
let BOX_HINGE_IN: f32 = 0.14;
fn hinge_axis(c: BoxCasement, l: BoxLight) -> float2 {
    let outward: f32 = if l.leaf == 0 { 1.0 } else { -1.0 };
    let seam_x = if l.leaf == 0 { l.box.z } else { l.box.x };
    return float2 { seam_x + outward * 0.0015, c.sash_z.x - 0.0015 };
}
fn hinge_heights(l: BoxLight) -> float2 { float2 { l.box.y + BOX_HINGE_IN, l.box.w - BOX_HINGE_IN } }

// The crémone on the active leaf's lip: its rod's middle along x, the housing's middle's
// height (at the leaf's bar, as the restored windows have it).
fn cremone_x() -> f32 { 0.5 * (BOX_LIP_ON - BOX_LIP_OVER) }
fn cremone_y(c: BoxCasement) -> f32 {
    let l = c.lights[0];
    let a = glazed_of(l);
    return 0.5 * (a.y + a.w);
}

// The ring of pane `pane` in its cell (x0, y0, x1, y1, metres in b's frame), each of its
// four sides (left, right, foot, head) a band from the cell's edge to the glass and on
// past it: the member's flat face at z `face` (with tight contact AO at the outer
// sash-to-frame seam and mortise-and-tenon hairline seams where rails meet stiles), a
// stepped glazing bead (quirk groove, rounded ovolo crest with 45° corner mitre seams,
// stepped rebate), a narrow bevelled putty fillet meeting the glass, and behind the glass
// the member's back to `backs` (a bar's web on a bar side).
let RING_POINTS = 11;
fn pane_ring(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, cell: float4, pane: float4, bar_sides: bool[4],
             face: f32, back: float2, tone: f32) {
    let past = BOX_GLASS_IN + 0.0005;
    let margins: f32[4]    = [pane.x - cell.x, cell.z - pane.z, pane.y - cell.y, cell.w - pane.w];
    let outs:    float2[4] = [float2 { -1.0, 0.0 }, float2 { 1.0, 0.0 }, float2 { 0.0, -1.0 }, float2 { 0.0, 1.0 }];
    // Each point's inset out from the pane's edge, depth behind the face, normal turn (0
    // facing the room, PI/2 facing the pane), vertex contact AO, and crevice-dirt distance.
    var inset: f32[RING_POINTS][4] = [[0.0; RING_POINTS]; 4];
    var depth: f32[RING_POINTS][4] = [[0.0; RING_POINTS]; 4];
    let turn:      f32[RING_POINTS] = [0.0, 0.0, 0.14, 0.0, 0.58, 1.08, 0.5 * PI, 0.5 * PI, 0.72, 0.5 * PI, 0.5 * PI];
    let ring_ao:   f32[RING_POINTS] = [1.0, 0.98, 0.80, 1.0, 0.92, 0.80, 0.78, 0.64, 0.58, 0.86, 0.86];
    let ring_dirt: f32[RING_POINTS] = [0.0, 0.0022, 0.0, 0.0024, 0.0055, 0.0035, 0.002, 0.001, 0.0, NO_LINE, NO_LINE];
    for s in 4 {
        let m = margins[s];
        // Scale the glazing bead slightly tighter on narrow upper glazing bars (12 mm half-width).
        let sc = min(1.0, m / 0.0115);
        let web = if bar_sides[s] { m - 0.5 * BOX_WEB } else { 0.0 };
        // Point 7..8 is a narrow 2.2 mm bevelled linseed-putty fillet meeting the glass plane.
        let putty = 0.0022 * sc;
        inset[s] = [m, 0.0108 * sc, 0.0092 * sc, 0.0068 * sc, 0.0040 * sc, 0.0018 * sc, 0.0, 0.0, -putty, web, web];
        depth[s] = [0.0, 0.0, 0.0011 * sc, 0.0003 * sc, 0.0024 * sc, 0.0050 * sc, 0.0062 * sc, past - putty, past, past,
                    if bar_sides[s] { back.y } else { back.x }];
    }
    // The bands: flat face, quirk in, bead crest, ovolo descent, rebate step, rebate corner,
    // side to putty, putty fillet to glass; behind it the back.
    let bands: int2[9] = [int2 { 0, 1 }, int2 { 1, 2 }, int2 { 2, 3 }, int2 { 3, 4 }, int2 { 4, 5 }, int2 { 5, 6 },
                          int2 { 6, 7 }, int2 { 7, 8 }, int2 { 9, 10 }];
    for s in 4 {
        let o = outs[s];
        let along = s >= 2;
        let mat = paint_mat(tone, along, true, true);
        // Tight contact AO and crevice dust at outer sash-to-frame / meeting edges (not bar middles).
        // On a proud inward-opening sash, the front outer arris is bright and clean; contact AO
        // lives on the exposed perimeter side where the sash meets the recessed frame.
        let outer_ao = if bar_sides[s] { 1.0 } else { 0.88 };
        let outer_dirt = if bar_sides[s] { NO_LINE } else { 0.004 };
        for band in bands {
            let k0 = band.x as i64;
            let k1 = band.y as i64;
            guard !(k0 == 9 && depth[s][10] <= past) else { continue; }
            var p:  float3[4] = [float3_0; 4];
            var n:  float3[4] = [float3_0; 4];
            var uv: float2[4] = [float2_0; 4];
            var qa: f32[4]    = [1.0; 4];
            let ks: i64[4] = [k0, k0, k1, k1];
            // True stile-through mortise-and-tenon on the flat face (k0 == 0, k1 == 1):
            // vertical stiles run full height; horizontal rails butt squarely into stiles,
            // while the glazing bead (k >= 1) keeps its 45° mitred corners.
            let stile_face = k0 == 0 && k1 == 1 && !along && !bar_sides[s];
            let rail_face = k0 == 0 && k1 == 1 && along && !bar_sides[s];
            for c in 4 {
                let k = ks[c];
                var x0 = pane.x - inset[0][k];
                var x1 = pane.z + inset[1][k];
                var y0 = pane.y - inset[2][k];
                var y1 = pane.w + inset[3][k];
                if stile_face {
                    if !bar_sides[2] { y0 = cell.y; }
                    if !bar_sides[3] { y1 = cell.w; }
                } else if rail_face {
                    if !bar_sides[0] { x0 = pane.x - inset[0][1]; }
                    if !bar_sides[1] { x1 = pane.z + inset[1][1]; }
                }
                // Going round the pane anticlockwise seen from the room: the side's start
                // and end corners, outer then inner.
                let start = c == 0 || c == 3;
                var q = float2_0;
                if s == 2 { q = if start { float2 { x0, y0 } } else { float2 { x1, y0 } }; }
                if s == 1 { q = if start { float2 { x1, y0 } } else { float2 { x1, y1 } }; }
                if s == 3 { q = if start { float2 { x1, y1 } } else { float2 { x0, y1 } }; }
                if s == 0 { q = if start { float2 { x0, y1 } } else { float2 { x0, y0 } }; }
                p[c] = float3 { q.x, q.y, face - depth[s][k] };
                let a = turn[k];
                n[c] = normalize(float3 { -o.x * sin(a), -o.y * sin(a), cos(a) });
                let dd = if k == 0 { outer_dirt } else { ring_dirt[k] };
                let meeting = stile_face && ((s == 0 && abs(cell.x) < 0.0001) || (s == 1 && abs(cell.z) < 0.0001));
                uv[c] = float2 { if meeting { -1.0 - abs(q.x) } else { NO_LINE }, dd };
                qa[c] = if k == 0 { outer_ao } else { ring_ao[k] };
            }
            // On a top or bottom rail's flat face (not a glazing bar), split in two halves
            // so uv.x hits 0 at each vertical stile's inner edge (crisp mortise-and-tenon butt seam).
            if rail_face {
                let m01 = lerp(p[0], p[1], 0.5);
                let m32 = lerp(p[3], p[2], 0.5);
                let n01 = normalize(lerp(n[0], n[1], 0.5));
                let n32 = normalize(lerp(n[3], n[2], 0.5));
                let a01 = 0.5 * (qa[0] + qa[1]);
                let a32 = 0.5 * (qa[3] + qa[2]);
                let d01 = 0.5 * (uv[0].y + uv[1].y);
                let d32 = 0.5 * (uv[3].y + uv[2].y);
                let seam_l = pane.x - inset[0][1];
                let seam_r = pane.z + inset[1][1];
                let sx0 = if s == 2 { seam_l } else { seam_r };
                let sx1 = if s == 2 { seam_r } else { seam_l };
                paint_quad_ao(verts, indices, b, [p[0], m01, m32, p[3]], [n[0], n01, n32, n[3]],
                              [float2 { p[0].x - sx0, uv[0].y }, float2 { m01.x - sx0, d01 }, float2 { m32.x - sx0, d32 },
                               float2 { p[3].x - sx0, uv[3].y }], [qa[0], a01, a32, qa[3]], mat);
                paint_quad_ao(verts, indices, b, [m01, p[1], p[2], m32], [n01, n[1], n[2], n32],
                              [float2 { m01.x - sx1, d01 }, float2 { p[1].x - sx1, uv[1].y }, float2 { p[2].x - sx1, uv[2].y },
                               float2 { m32.x - sx1, d32 }], [a01, qa[1], qa[2], a32], mat);
            } else if k0 == 2 || k0 == 3 {
                // Split the glazing bead crest & ovolo in two halves so uv.x hits 0 at the 45°
                // corner mitres (crisp painted mitre hairlines where horizontal & vertical beads meet).
                let m01 = lerp(p[0], p[1], 0.5);
                let m32 = lerp(p[3], p[2], 0.5);
                let n01 = normalize(lerp(n[0], n[1], 0.5));
                let n32 = normalize(lerp(n[3], n[2], 0.5));
                let a01 = 0.5 * (qa[0] + qa[1]);
                let a32 = 0.5 * (qa[3] + qa[2]);
                let d01 = 0.5 * (uv[0].y + uv[1].y);
                let d32 = 0.5 * (uv[3].y + uv[2].y);
                let h0 = 0.5 * length(p[1] - p[0]);
                let h1 = 0.5 * length(p[2] - p[3]);
                paint_quad_ao(verts, indices, b, [p[0], m01, m32, p[3]], [n[0], n01, n32, n[3]],
                              [float2 { 0.0, uv[0].y }, float2 { h0, d01 }, float2 { h1, d32 }, float2 { 0.0, uv[3].y }],
                              [qa[0], a01, a32, qa[3]], mat);
                paint_quad_ao(verts, indices, b, [m01, p[1], p[2], m32], [n01, n[1], n[2], n32],
                              [float2 { h0, d01 }, float2 { 0.0, uv[1].y }, float2 { 0.0, uv[2].y }, float2 { h1, d32 }],
                              [a01, qa[1], qa[2], a32], mat);
            } else {
                paint_quad_ao(verts, indices, b, p, n, uv, qa, mat);
            }
        }
    }
}

// Exposed 15 mm perimeter sides of a proud inward-opening lower sash (from z_back at the
// recessed outer frame face forward to z_front with a 2 mm eased chamfer arris, and tight
// contact AO where the sash overlaps the frame).
fn sash_perimeter_sides(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, l: BoxLight,
                        z_back: f32, z_front: f32, tone: f32) {
    let ch: f32 = 0.002;
    let x0 = l.box.x;
    let x1 = l.box.z;
    let y0 = l.box.y;
    let y1 = l.box.w;
    let zc = z_front - ch;
    let vmat = paint_mat(tone, false, true, true);
    let hmat = paint_mat(tone, true, true, true);
    let ao_back:  f32 = 0.36;
    let ao_mid:   f32 = 0.78;
    let ao_front: f32 = 0.94;
    // Bottom overhanging soffit (facing down toward the recessed lower frame rail & sill).
    let dn = float3 { 0.0, -1.0, 0.0 };
    let dn_ch = normalize(float3 { 0.0, -1.0, 1.0 });
    paint_quad_ao(verts, indices, b,
                  [float3 { x0, y0, z_back }, float3 { x1, y0, z_back }, float3 { x1, y0, zc }, float3 { x0, y0, zc }],
                  [dn, dn, dn, dn],
                  [float2 { NO_LINE, 0.0 }, float2 { NO_LINE, 0.0 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.006 }],
                  [ao_back, ao_back, ao_mid, ao_mid], hmat);
    paint_quad_ao(verts, indices, b,
                  [float3 { x0, y0, zc }, float3 { x1, y0, zc }, float3 { x1, y0 + ch, z_front }, float3 { x0, y0 + ch, z_front }],
                  [dn_ch, dn_ch, TOWARD_ROOM, TOWARD_ROOM],
                  [float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.008 }, float2 { NO_LINE, 0.008 }],
                  [ao_mid, ao_mid, ao_front, ao_front], hmat);
    // Top transom-overlap edge (facing up).
    let up = float3 { 0.0, 1.0, 0.0 };
    let up_ch = normalize(float3 { 0.0, 1.0, 1.0 });
    paint_quad_ao(verts, indices, b,
                  [float3 { x0, y1, zc }, float3 { x1, y1, zc }, float3 { x1, y1, z_back }, float3 { x0, y1, z_back }],
                  [up, up, up, up],
                  [float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.0 }, float2 { NO_LINE, 0.0 }],
                  [ao_mid, ao_mid, ao_back, ao_back], hmat);
    paint_quad_ao(verts, indices, b,
                  [float3 { x0, y1 - ch, z_front }, float3 { x1, y1 - ch, z_front }, float3 { x1, y1, zc }, float3 { x0, y1, zc }],
                  [TOWARD_ROOM, TOWARD_ROOM, up_ch, up_ch],
                  [float2 { NO_LINE, 0.008 }, float2 { NO_LINE, 0.008 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.006 }],
                  [ao_front, ao_front, ao_mid, ao_mid], hmat);
    // Left (-x) and Right (+x) outer stile edges (skip the center meeting edge at x = 0 so
    // the two lower leaves meet flush with a screen-space-filtered seam instead of a bevel).
    if l.leaf != 0 {
        let ln = float3 { -1.0, 0.0, 0.0 };
        let ln_ch = normalize(float3 { -1.0, 0.0, 1.0 });
        paint_quad_ao(verts, indices, b,
                      [float3 { x0, y0, z_back }, float3 { x0, y0, zc }, float3 { x0, y1, zc }, float3 { x0, y1, z_back }],
                      [ln, ln, ln, ln],
                      [float2 { NO_LINE, 0.0 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.0 }],
                      [ao_back, ao_mid, ao_mid, ao_back], vmat);
        paint_quad_ao(verts, indices, b,
                      [float3 { x0, y0, zc }, float3 { x0 + ch, y0, z_front }, float3 { x0 + ch, y1, z_front }, float3 { x0, y1, zc }],
                      [ln_ch, TOWARD_ROOM, TOWARD_ROOM, ln_ch],
                      [float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.008 }, float2 { NO_LINE, 0.008 }, float2 { NO_LINE, 0.006 }],
                      [ao_mid, ao_front, ao_front, ao_mid], vmat);
    }
    if l.leaf != 1 {
        let rn = float3 { 1.0, 0.0, 0.0 };
        let rn_ch = normalize(float3 { 1.0, 0.0, 1.0 });
        paint_quad_ao(verts, indices, b,
                      [float3 { x1, y0, zc }, float3 { x1, y0, z_back }, float3 { x1, y1, z_back }, float3 { x1, y1, zc }],
                      [rn, rn, rn, rn],
                      [float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.0 }, float2 { NO_LINE, 0.0 }, float2 { NO_LINE, 0.006 }],
                      [ao_mid, ao_back, ao_back, ao_mid], vmat);
        paint_quad_ao(verts, indices, b,
                      [float3 { x1 - ch, y0, z_front }, float3 { x1, y0, zc }, float3 { x1, y1, zc }, float3 { x1 - ch, y1, z_front }],
                      [TOWARD_ROOM, rn_ch, rn_ch, TOWARD_ROOM],
                      [float2 { NO_LINE, 0.008 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.006 }, float2 { NO_LINE, 0.008 }],
                      [ao_front, ao_mid, ao_mid, ao_front], vmat);
    }
}

// Casement c's mesh into verts and indices, its glass into its own: the frame, each light's
// panes in their rings, proud sash perimeter sides, the lip, the hardware (the inner
// casement's hinges; the crémone on both, the outer's on its face toward the room).
fn box_casement_mesh(verts: mesh::Vertex[>..]&, indices: u32[>..]&, glass: mesh::Vertex[>..]&, glass_indices: u32[>..]&,
                     b: surfaces::Builder, c: BoxCasement, inner: bool, seed: i64&) {
    let f = c.frame_z;
    let w = c.jamb.y;
    let gx = c.jamb.x;
    let at_up = c.upper_z.x - f.y;
    seed++;
    paint_box(verts, indices, b, -w, -gx, c.foot.x, c.head.y, f.y, f.x,
              Piece { round: RIGHT, sides: RIGHT, recess: RIGHT, foot: at_up, window: true, ao: 0.7, seed: seed, .. });
    seed++;
    paint_box(verts, indices, b, gx, w, c.foot.x, c.head.y, f.y, f.x,
              Piece { round: LEFT, sides: LEFT, recess: LEFT, foot: at_up, window: true, ao: 0.7, seed: seed, .. });
    // The head and the transom in three: square where the mullion meets them, else their
    // rounded edge runs on under its foot and shows as a bright crack along the joint.
    let m = c.mullion;
    let spans: float3[3] = [float3 { -gx, -m, LEFT as f32 }, float3 { -m, m, 0.0 }, float3 { m, gx, RIGHT as f32 }];
    seed++;
    for s in spans {
        let under = if s.z == 0.0 { 0 } else { BOTTOM };
        paint_box(verts, indices, b, s.x, s.y, c.head.x, c.head.y, f.y, f.x,
                  Piece { round: under, sides: under, joints: s.z as i64, recess: under, foot: at_up, along: true, window: true,
                          ao: 0.7, seed: seed, .. });
    }
    seed++;
    paint_box(verts, indices, b, -gx, gx, c.foot.x, c.foot.y, f.y, f.x,
              Piece { round: TOP, sides: TOP, joints: LEFT | RIGHT, recess: TOP, foot: at_up, along: true, window: true, ao: 0.62,
                      seed: seed, .. });
    // Projecting painted wooden lower frame sill-bead / condensation ledge (as on Kirna Manor's
    // kastaken): sits on top of the sill across the window width, 14 mm tall (leaving a crisp
    // 2 mm shadow groove under the overhanging bottom sash rail), projecting out past the sash
    // face with a softly rounded 3 mm front arris to carry the lower cremone keeper cleanly.
    if inner {
        seed++;
        let lmat = paint_mat(surfaces::hash(seed, 25), true, true, true);
        let ly0 = c.sill_y;
        let ly1 = c.sill_y + BOX_LEDGE_H;
        let lz0 = f.x;
        let lz1 = c.sash_z.x + BOX_LEDGE_OUT;
        let lr: f32 = 0.003;
        let up = float3 { 0.0, 1.0, 0.0 };
        let fr = float3 { 0.0, 0.0, 1.0 };
        let r_n = normalize(float3 { 0.0, 1.0, 1.0 });
        let py: f32[5]    = [ly1, ly1, ly1 - lr * 0.293, ly1 - lr, ly0];
        let pz: f32[5]    = [lz0, lz1 - lr, lz1 - lr * 0.293, lz1, lz1];
        let pn: float3[5] = [up, up, r_n, fr, fr];
        let pa: f32[5]    = [0.46, 0.86, 0.94, 0.90, 0.62];
        let pd: f32[5]    = [0.0, 0.004, NO_LINE, NO_LINE, 0.0];
        for i in 4 {
            paint_quad_ao(verts, indices, b,
                          [float3 { -w, py[i], pz[i] }, float3 { w, py[i], pz[i] },
                           float3 { w, py[i + 1], pz[i + 1] }, float3 { -w, py[i + 1], pz[i + 1] }],
                          [pn[i], pn[i], pn[i + 1], pn[i + 1]],
                          [float2 { NO_LINE, pd[i] }, float2 { NO_LINE, pd[i] },
                           float2 { NO_LINE, pd[i + 1] }, float2 { NO_LINE, pd[i + 1] }],
                          [pa[i], pa[i], pa[i + 1], pa[i + 1]], lmat);
        }
    }
    seed++;
    for s in spans {
        let over = if s.z == 0.0 { BOTTOM } else { TOP | BOTTOM };
        paint_box(verts, indices, b, s.x, s.y, c.transom.x, c.transom.y, f.y, f.x,
                  Piece { round: over, sides: over, joints: s.z as i64, recess: over, foot: at_up, along: true, window: true,
                          ao: 0.7, seed: seed, .. });
    }
    seed++;
    paint_box(verts, indices, b, -m, m, c.transom.y, c.head.x, f.y, f.x,
              Piece { round: LEFT | RIGHT, sides: LEFT | RIGHT, joints: BOTTOM | TOP, recess: LEFT | RIGHT, foot: at_up, window: true,
                      ao: 0.7, seed: seed, .. });
    // The lights' panes, each in its ring; lower sashes proud on inner casement, upper fixed
    // lights recessed behind the frame face.
    for l in c.lights {
        seed++;
        let tone = surfaces::hash(seed, 25);
        let lface = if l.leaf >= 0 { c.sash_z.x } else { c.upper_z.x };
        for j in l.up {
            for i in l.across {
                let bars: bool[4] = [i > 0, i < l.across - 1, j > 0, j < l.up - 1];
                pane_ring(verts, indices, b, cell_of(l, i, j), pane_of(l, i, j), bars, lface,
                          float2 { BOX_SASH_DEEP, BOX_BAR_DEEP }, tone);
            }
        }
        if inner && l.leaf >= 0 {
            sash_perimeter_sides(verts, indices, b, l, f.x, c.sash_z.x, tone);
        }
    }
    // Keep seed parity with the removed proud cover astragal (now flush at x = 0 via pane_ring).
    seed++;
    if BOX_LIP_DEEP > 0.0 {
        let lo = c.lights[0];
        let lip = c.sash_z.x + BOX_LIP_DEEP;
        paint_box(verts, indices, b, -BOX_LIP_OVER, BOX_LIP_ON, lo.box.y, lo.box.w, c.sash_z.x - 0.002, lip,
                  Piece { round: EDGES, sides: EDGES, recess: LEFT | RIGHT, foot: 0.002, window: true, ao: 0.55, seed: seed, .. });
    }
    // Per-pane antique glass quads at each zone's glazing plane: tucked 3 mm behind the
    // putty rebate so there are no cracks, with uv mapped (0..1, 0..1) across the visible
    // putty-fillet opening and the pane's width and height (metres) packed into ao so
    // ROOM_GLASS can drive per-pane hand-blown waviness and putty-edge dust/film.
    let k = room_shell::m();
    let tuck: f32 = 0.003;
    for l in c.lights {
        let lface = if l.leaf >= 0 { c.sash_z.x } else { c.upper_z.x };
        let gz = lface - BOX_GLASS_IN;
        for j in l.up {
            for i in l.across {
                let cell = cell_of(l, i, j);
                let pane = pane_of(l, i, j);
                let p0 = 0.0022 * min(1.0, (pane.x - cell.x) / 0.0115);
                let p1 = 0.0022 * min(1.0, (cell.z - pane.z) / 0.0115);
                let p2 = 0.0022 * min(1.0, (pane.y - cell.y) / 0.0115);
                let p3 = 0.0022 * min(1.0, (cell.w - pane.w) / 0.0115);
                let vx0 = pane.x + p0;
                let vx1 = pane.z - p1;
                let vy0 = pane.y + p2;
                let vy1 = pane.w - p3;
                let pw = max(vx1 - vx0, 0.01);
                let ph = max(vy1 - vy0, 0.01);
                let qx0 = pane.x - tuck;
                let qx1 = pane.z + tuck;
                let qy0 = pane.y - tuck;
                let qy1 = pane.w + tuck;
                let u0 = (qx0 - vx0) / pw;
                let u1 = (qx1 - vx0) / pw;
                let v0 = (qy0 - vy0) / ph;
                let v1 = (qy1 - vy0) / ph;
                let pane_info = floor(pw * 200.0 + 0.5) + clamp(ph * 0.25, 0.001, 0.999);
                let glass_mat = if inner { surfaces::MAT_GLASS + 0.25 } else { surfaces::MAT_GLASS };
                surfaces::quad(glass, glass_indices, b,
                               [float3 { qx0, qy0, gz } * k, float3 { qx1, qy0, gz } * k,
                                float3 { qx1, qy1, gz } * k, float3 { qx0, qy1, gz } * k],
                               [float2 { u0, v0 }, float2 { u1, v0 }, float2 { u1, v1 }, float2 { u0, v1 }],
                               [pane_info, pane_info, pane_info, pane_info], glass_mat);
            }
        }
    }
    box_hardware(verts, indices, b, c, inner);
}

// The hardware's material: the brass with a half's fraction, which ROOM_FRAG shades as the
// window's bronze (WINDOW_BRASS).
let WINDOW_HARDWARE: f32 = surfaces::MAT_BRASS + 0.5;

// The room's hinges (the shutters' and the doors') take the window's metal with the box window.
fn hinge_metal() -> f32 { if box_window_on { WINDOW_HARDWARE } else { surfaces::MAT_BRASS } }
// Its colour at normal incidence (sRGB) and roughness: ROOM_FRAG's WINDOW_BRASS (checked equal
// by test/model3d/geometry.goose), the Cycles export's window_metal.
let WINDOW_METAL = float4 { 0.34, 0.25, 0.17, 0.5 };
// Task 129's antique brass in its place (ROOM_FRAG's window metal, the Surfaces block's
// window_metal, the light tuner's --window-metal): x its tone's level, 1 to 5, continuous (under
// 1 the flat WINDOW_METAL); y how much of the colour's mottling shows (0.5); z added to its
// roughness; w how much of the window's panes beside it its reflection sees (ROOM_FRAG's
// niche_seen; 0 the room's wide light alone, as task 127 left it).
let WINDOW_METAL_OFF = float4 { 0.0, 0.5, 0.0, 0.0 };
// Under the light tuner's --light physical, and in the Cycles export: the antique brass at level
// 1.5 with the panes in its reflection (task 129, the user's pick of a level about 2 or between 1
// and 2; 1.5 reads nearest Cycles' level 2 in the room, whose room-facing faces read darker).
let WINDOW_METAL_PHYSICAL = float4 { 1.5, 0.5, 0.0, 1.0 };
var window_metal = WINDOW_METAL_OFF;
// The wear a hardware vertex carries in its material's fraction: 0.5 plus WEAR_SPAN times it,
// -1 (sheltered) to 1 (rubbed).
let WEAR_SPAN: f32 = 0.2;

// The crémone (build/notes/box-window/hardware.html, round 2; the brief
// cremone-modelling-brief.md), in metres out of the leaf's face: the lip's face, the rod's
// axis (in front of the frame's face, so it runs past the leaf's rails into its keepers),
// the housing's front, the grip's axis; the rod's radius, the housing's half width and half
// height, the spindle's radius, the travel the rod reaches into a socket.
let CREMONE_LIP:     f32    = BOX_LIP_DEEP;
let CREMONE_ROD:     f32    = 0.017;
let CREMONE_HOUSING: f32    = 0.022;
let CREMONE_GRIP:    f32    = 0.052;
let CREMONE_ROD_R:   f32    = 0.004;
let CREMONE_HALF:    float2 = float2 { 0.014, 0.07 };
let CREMONE_SPINDLE: f32    = 0.006;
let CREMONE_IN:      f32    = 0.012;
// The grip's half profile from its middle to an end (along, radius; mm): the brief's, its
// boss and ends drawn round; mirrored about the spindle.
let GRIP_HALF: float2[24] = [float2 { 0.0, 12.0 }, float2 { 3.5, 11.6 }, float2 { 6.5, 10.3 }, float2 { 8.8, 8.4 },
                             float2 { 10.5, 6.5 }, float2 { 12.0, 5.6 }, float2 { 16.0, 4.9 }, float2 { 23.0, 4.6 },
                             float2 { 30.0, 5.1 }, float2 { 35.0, 6.2 }, float2 { 38.5, 7.6 }, float2 { 40.0, 9.4 },
                             float2 { 43.5, 9.4 }, float2 { 44.5, 7.8 }, float2 { 45.5, 8.4 }, float2 { 47.5, 8.4 },
                             float2 { 48.5, 6.2 }, float2 { 50.5, 4.0 }, float2 { 52.0, 4.6 }, float2 { 53.5, 5.4 },
                             float2 { 55.5, 5.4 }, float2 { 57.5, 4.3 }, float2 { 59.2, 2.4 }, float2 { 60.0, 0.0 }];
// A guide's sleeve (radius, along; mm): three collars; a keeper's socket; a screw's head; a
// hinge's barrel, tapered at both ends with a seam at its middle.
let GUIDE_SLEEVE: float2[12] = [float2 { 8.0, 0.0 }, float2 { 9.5, 1.5 }, float2 { 9.5, 4.0 }, float2 { 8.0, 5.5 },
                                float2 { 8.0, 11.0 }, float2 { 9.5, 12.5 }, float2 { 9.5, 15.5 }, float2 { 8.0, 17.0 },
                                float2 { 8.0, 22.5 }, float2 { 9.5, 24.0 }, float2 { 9.5, 26.5 }, float2 { 8.0, 28.0 }];
let KEEPER_SOCKET: float2[4] = [float2 { 7.0, 0.0 }, float2 { 8.0, 1.0 }, float2 { 8.0, 13.0 }, float2 { 7.0, 14.0 }];
let SCREW_HEAD:    float2[4] = [float2 { 3.0, 0.0 }, float2 { 3.0, 0.6 }, float2 { 2.0, 1.3 }, float2 { 0.0, 1.5 }];
// 3-knuckle architectural hinge barrel (94 mm tall) with turned ball finials and dark
// knuckle seams, paired with a surface-mounted 3-screw plate on the frame jamb.
let HINGE_BARREL: float2[17] = [
    float2 { 0.0, 0.0 }, float2 { 3.2, 1.5 }, float2 { 4.2, 4.0 }, float2 { 2.8, 6.5 },
    float2 { 5.4, 8.0 }, float2 { 5.4, 24.0 }, float2 { 4.3, 25.0 }, float2 { 5.4, 26.0 },
    float2 { 5.4, 68.0 }, float2 { 4.3, 69.0 }, float2 { 5.4, 70.0 },
    float2 { 5.4, 86.0 }, float2 { 2.8, 87.5 }, float2 { 4.2, 90.0 }, float2 { 3.2, 92.5 },
    float2 { 1.5, 93.6 }, float2 { 0.0, 94.0 },
];

// A profile of (radius, along) points (mm) turned `sides` round the axis from c (metres in
// b's frame) along the unit `axis`, as lathe turns about the upright: a point's normal its
// two segments' mean where they turn less than surfaces::CREASE, a segment's own at a sharper
// turn. `round_only` takes every point's normal off the axis (the rod: round by its normals
// on a few sides). `wear` (window hardware only, the hand's: 1 on the grip) rubs the whole a
// little, the profile's convex points more and darkens its hollows, by how much a point stands
// out of its neighbours' line (half a millimetre in full).
fn lathe_along(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, c: float3, axis: float3, prof: const float2[:],
        sides: i64, mat: f32, wear: f32 = 0.0) {
    let k = room_shell::m();
    var mats: f32[..64] = [];
    for i in prof.len {
        let bulge = if i > 0 && i + 1 < prof.len { prof[i].x - 0.5 * (prof[i - 1].x + prof[i + 1].x) } else { 0.0 };
        mats.push(mat + WEAR_SPAN * clamp(wear * (0.3 + 2.0 * bulge), -1.0, 1.0));
    }
    let mm: f32 = 0.001;
    let ref = if abs(axis.z) > 0.9 { float3 { 0.0, 1.0, 0.0 } } else { float3 { 0.0, 0.0, -1.0 } };
    let u = normalize(cross(ref, axis));
    let v = cross(u, axis);
    var flat: float3[..64] = [float3_0];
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
        let ms:   f32[2]    = [mats[i - 1], mats[i]];
        let base = verts.len as u32;
        for e in 2 {
            for sd in sides + 1 {
                let ang: f32 = TAU * sd / sides;
                let out = u * cos(ang) + v * sin(ang);
                let p = (c + axis * (ends[e].y * mm) + out * (ends[e].x * mm)) * k;
                let q = out * ns[e].x + axis * ns[e].y;
                verts.push(mesh::Vertex { surfaces::world(b, p.x, p.y, p.z), surfaces::world_normal(b, q), float2_0, 1.0, ms[e] });
            }
        }
        let ring = (sides + 1) as u32;
        for sd in sides {
            let s0 = base + sd as u32;
            indices.append([s0, s0 + 1, s0 + ring + 1, s0, s0 + ring + 1, s0 + ring]);
        }
    }
}

// A round rod of radius r from y0 to y1 at (x, z): `sides` flat sides shading round, its
// normals off its axis.
fn round_rod(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, x: f32, z: f32, y0: f32, y1: f32, r: f32, sides: i64,
       mat: f32) {
    let k = room_shell::m();
    let base = verts.len as u32;
    for e in 2 {
        for sd in sides + 1 {
            let ang: f32 = TAU * sd / sides;
            let out = float3 { cos(ang), 0.0, sin(ang) };
            let p = float3 { x + out.x * r, if e == 0 { y0 } else { y1 }, z + out.z * r } * k;
            verts.push(mesh::Vertex { surfaces::world(b, p.x, p.y, p.z), surfaces::world_normal(b, out), float2_0, 1.0, mat });
        }
    }
    let ring = (sides + 1) as u32;
    for sd in sides {
        let s0 = base + sd as u32;
        indices.append([s0, s0 + 1, s0 + ring + 1, s0, s0 + ring + 1, s0 + ring]);
    }
}

let TOWARD_ROOM = float3 { 0.0, 0.0, 1.0 };
let UPWARD = float3 { 0.0, 1.0, 0.0 };

// A slotted screw's head on a face at z (its axis toward the room).
fn screw_head(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, x: f32, y: f32, z: f32) {
    lathe_along(verts, indices, b, float3 { x, y, z }, TOWARD_ROOM, SCREW_HEAD[..], 6, WINDOW_HARDWARE);
}

// The upper keeper's plate: three round lobes (left, right, above) about a round middle,
// one outline (metres, about (cx, cy) on a face at z0, 3 mm deep); its rim rounded by its
// normals. KEEPER_LOBES: each lobe's middle (mm from the plate's) and radius; the middle's
// radius last.
let KEEPER_LOBES: float3[4] = [float3 { -11.0, -2.0, 7.0 }, float3 { 11.0, -2.0, 7.0 }, float3 { 0.0, 10.0, 7.0 },
                               float3 { 0.0, 0.0, 9.5 }];
fn keeper_plate(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, cx: f32, cy: f32, z0: f32, mat: f32) {
    let k = room_shell::m();
    let n = 48;
    let deep: f32 = 0.003;
    let rim:  f32 = 0.001;
    let base = verts.len as u32;
    let front = float3 { cx, cy, z0 + deep } * k;
    verts.push(mesh::Vertex { surfaces::world(b, front.x, front.y, front.z), surfaces::world_normal(b, TOWARD_ROOM), float2_0, 1.0, mat });
    for i in n {
        let ang: f32 = TAU * i / n;
        let d = float2 { cos(ang), sin(ang) };
        // How far the outline reaches along d: the farthest lobe's edge.
        var t: f32 = 0.0;
        for l in KEEPER_LOBES {
            let c = float2 { l.x, l.y } * 0.001;
            let r = l.z * 0.001;
            let a = dot(d, c);
            let q = r * r - (dot(c, c) - a * a);
            if q >= 0.0 { t = max(t, a + sqrt(q)); }
        }
        let out = float3 { d.x, d.y, 0.0 };
        let tilt = normalize(float3 { d.x, d.y, 1.0 });
        let edge = float2 { cx, cy } + d * t;
        let inner = float2 { cx, cy } + d * (t - rim);
        // Four rings: the face's edge, the rim's top and its side, the back.
        let rings: float3[4] = [float3 { inner.x, inner.y, z0 + deep }, float3 { edge.x, edge.y, z0 + deep - rim },
                                float3 { edge.x, edge.y, z0 + deep - rim }, float3 { edge.x, edge.y, z0 }];
        let normals: float3[4] = [TOWARD_ROOM, tilt, out, out];
        for e in 4 {
            let p = rings[e] * k;
            verts.push(mesh::Vertex { surfaces::world(b, p.x, p.y, p.z), surfaces::world_normal(b, normals[e]), float2_0, 1.0, mat });
        }
    }
    for i in n {
        let a = base + 1 + (i * 4) as u32;
        let c = base + 1 + (((i + 1) % n) * 4) as u32;
        indices.append([base, a, c]);
        indices.append([a, a + 1, c + 1, a, c + 1, c]);
        indices.append([a + 2, a + 3, c + 3, a + 2, c + 3, c + 2]);
    }
}

// Casement c's crémone on its active leaf (light 0's lip): the rod from the foot's keeper to
// the transom's, a guide at each run's middle, the housing at the leaf's bar with its ends,
// screws and bearing, the spindle and the turned grip, hanging locked; each keeper a plate on
// the frame's face with its socket on the rod's axis.
fn cremone(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, c: BoxCasement) {
    let mat = WINDOW_HARDWARE;
    let f = c.sash_z.x;
    let lo = c.lights[0];
    let x = cremone_x();
    let y = cremone_y(c);
    let zr = f + CREMONE_ROD;
    let lip = f + CREMONE_LIP;
    let face = c.frame_z.x;
    let hh = CREMONE_HALF;
    // The rod: on the inner casement it drops straight into the brass keeper mounted on top of
    // the projecting wooden lower frame ledge (c.sill_y + BOX_LEDGE_H); at the top it engages
    // the transom keeper.
    let ledge_top = c.sill_y + BOX_LEDGE_H;
    let rod_y0 = if c.inner { ledge_top - 0.003 } else { lo.box.y - CREMONE_IN };
    round_rod(verts, indices, b, x, zr, rod_y0, lo.box.w + CREMONE_IN, CREMONE_ROD_R, 6, mat);
    // The housing, its stepped ends, screws, the spindle's bearing.
    box_m(verts, indices, b, x - hh.x, x + hh.x, y - hh.y, y + hh.y, lip, f + CREMONE_HOUSING, mat);
    for e in SIDES {
        let y0 = if e < 0.0 { y - hh.y - 0.006 } else { y + hh.y };
        box_m(verts, indices, b, x - hh.x - 0.002, x + hh.x + 0.002, y0, y0 + 0.006, lip, f + CREMONE_HOUSING + 0.002, mat);
        screw_head(verts, indices, b, x, y + e * (hh.y - 0.004), f + CREMONE_HOUSING);
    }
    let bearing: float2[4] = [float2 { 9.0, 0.0 }, float2 { 9.0, 2.0 }, float2 { 7.5, 3.0 }, float2 { 0.0, 3.0 }];
    lathe_along(verts, indices, b, float3 { x, y, f + CREMONE_HOUSING }, TOWARD_ROOM, bearing[..], 10, mat);
    let reach = (CREMONE_GRIP - CREMONE_HOUSING) * 1000.0;
    let spindle: float2[4] = [float2 { 6.0, 0.0 }, float2 { 6.0, reach - 8.0 }, float2 { 7.5, reach - 4.0 }, float2 { 7.5, reach }];
    lathe_along(verts, indices, b, float3 { x, y, f + CREMONE_HOUSING }, TOWARD_ROOM, spindle[..], 8, mat);
    var grip: float2[..48] = [];
    for i in GRIP_HALF.len { grip.push(float2 { GRIP_HALF[GRIP_HALF.len - 1 - i].y, 60.0 - GRIP_HALF[GRIP_HALF.len - 1 - i].x }); }
    for i in 1..GRIP_HALF.len { grip.push(float2 { GRIP_HALF[i].y, 60.0 + GRIP_HALF[i].x }); }
    lathe_along(verts, indices, b, float3 { x, y - 0.06, f + CREMONE_GRIP }, UPWARD, grip[..], 8, mat, 1.0);
    // Mid-run rod guides: backplate on the lip with two screws and 3-collar sleeve.
    let runs: float2[2] = [float2 { lo.box.y, y - hh.y - 0.006 }, float2 { y + hh.y + 0.006, lo.box.w }];
    for r in runs {
        let gy = 0.5 * (r.x + r.y);
        box_m(verts, indices, b, x - 0.008, x + 0.008, gy - 0.021, gy + 0.021, lip, lip + 0.005, mat);
        screw_head(verts, indices, b, x, gy - 0.017, lip + 0.005);
        screw_head(verts, indices, b, x, gy + 0.017, lip + 0.005);
        lathe_along(verts, indices, b, float3 { x, gy - 0.014, zr }, UPWARD, GUIDE_SLEEVE[..], 8, mat);
    }
    // Matching ornamental end-guides at the very foot and head of the active sash (as on Kirna
    // Manor's cremone): 3-lobed cast-brass backplate on the cover astragal + 3-collar sleeve.
    let end_ys: f32[2] = [lo.box.y + 0.020, lo.box.w - 0.020];
    for ey in end_ys {
        keeper_plate(verts, indices, b, x, ey, lip, mat);
        for sx in SIDES { screw_head(verts, indices, b, x + sx * 0.011, ey - 0.002, lip + 0.003); }
        lathe_along(verts, indices, b, float3 { x, ey - 0.014, zr }, UPWARD, GUIDE_SLEEVE[..], 8, mat);
    }
    // Top keeper on the recessed transom: matching 3-lobed brass plate (3 mm thick) + slender
    // bridge neck reaching forward to the staple socket catching the rod tip.
    let ky = lo.box.w + 0.017;
    keeper_plate(verts, indices, b, x, ky, face, mat);
    for l in 3 {
        let at = KEEPER_LOBES[l];
        screw_head(verts, indices, b, x + 0.001 * at.x, ky + 0.001 * at.y, face + 0.003);
    }
    if zr > face + 0.006 {
        box_m(verts, indices, b, x - 0.005, x + 0.005, lo.box.w + 0.002, lo.box.w + 0.012, face + 0.002, zr - 0.004, mat);
    }
    lathe_along(verts, indices, b, float3 { x, lo.box.w, zr }, UPWARD, KEEPER_SOCKET[..], 8, mat);
    // Bottom keeper: on the inner casement, an L-shaped cast-brass strike plate mounted cleanly
    // onto the projecting painted wooden lower frame ledge (wrapping its top and front face,
    // never protruding out onto the open sill), with 2 top screws and a socket collar.
    if c.inner {
        let lz_front = f + BOX_LEDGE_OUT;
        // Top strike plate on the wooden ledge.
        box_m(verts, indices, b, x - 0.016, x + 0.016, ledge_top, ledge_top + 0.0024, zr - 0.009, lz_front + 0.0022, mat);
        // Front return lip hugging the front face of the wooden ledge.
        box_m(verts, indices, b, x - 0.016, x + 0.016, c.sill_y + 0.002, ledge_top + 0.0024, lz_front - 0.0005, lz_front + 0.0022, mat);
        for sx in SIDES {
            lathe_along(verts, indices, b, float3 { x + sx * 0.011, ledge_top + 0.0024, zr }, UPWARD, SCREW_HEAD[..], 6, mat);
            screw_head(verts, indices, b, x + sx * 0.010, c.sill_y + 0.008, lz_front + 0.0022);
        }
        lathe_along(verts, indices, b, float3 { x, ledge_top + 0.0024, zr }, UPWARD,
                    [float2 { 6.8, 0.0 }, float2 { 6.8, 2.2 }, float2 { 5.4, 3.0 }, float2 { 4.2, 3.0 }][..], 8, mat);
    } else {
        box_m(verts, indices, b, x - 0.014, x + 0.014, c.foot.y - BOX_FOOT + 0.004, c.foot.y - 0.002, face, face + 0.003, mat);
        for sx in SIDES { screw_head(verts, indices, b, x + sx * 0.008, c.foot.y - BOX_FOOT + 0.012, face + 0.003); }
        lathe_along(verts, indices, b, float3 { x, lo.box.y - 0.012, zr }, UPWARD, KEEPER_SOCKET[..], 8, mat);
    }
}

// The hardware: the crémone on both casements (the outer's on its face toward the room, as
// the specification has it); on the inner casement each leaf's two hinges. The passive leaf's
// bolts sit in its edge, unseen with the window shut, as in the restored manor's photo.
fn box_hardware(verts: mesh::Vertex[>..]&, indices: u32[>..]&, b: surfaces::Builder, c: BoxCasement, inner: bool) {
    cremone(verts, indices, b, c);
    guard inner else { return; }
    let mat = WINDOW_HARDWARE;
    for l in c.lights {
        guard l.leaf >= 0 else { continue; }
        let ax = hinge_axis(c, l);
        let hy = hinge_heights(l);
        // Variant C cranked 3-screw antique brass architectural hinge: 22 × 88 mm jamb plate
        // on the recessed outer frame jamb, cranked knuckle reaching forward to place the
        // 3-knuckle finial barrel flush with the proud sash front arris, plus mortised sash leaf.
        let inward:  f32 = if l.leaf == 0 { -1.0 } else { 1.0 };
        let outward: f32 = -inward;
        let seam_x = if l.leaf == 0 { l.box.z } else { l.box.x };
        let plate_w: f32 = 0.022;
        let plate_h: f32 = 0.044;
        let plate_t: f32 = 0.0024;
        let px0 = min(seam_x, seam_x + outward * plate_w);
        let px1 = max(seam_x, seam_x + outward * plate_w);
        let screw_x = seam_x + outward * (0.54 * plate_w);
        // Cranked knuckle bridging from jamb plate (frame_z.x) forward to barrel (ax.y).
        let kx0 = min(ax.x - 0.0018, ax.x + 0.0018);
        let kx1 = max(ax.x - 0.0018, ax.x + 0.0018);
        // Mortised sash leaf engaging the proud sash's outer stile edge.
        let sx0 = min(seam_x, seam_x + inward * 0.003);
        let sx1 = max(seam_x, seam_x + inward * 0.003);
        for hh in [hy.x, hy.y] {
            // Barrel with turned finials and 3 knuckle segments, flush with proud sash face.
            lathe_along(verts, indices, b, float3 { ax.x, hh - 0.047, ax.y }, UPWARD, HINGE_BARREL[..], 12, mat, 0.7);
            // Frame-jamb mounting plate + 3 domed slotted screws on recessed jamb.
            box_m(verts, indices, b, px0, px1, hh - plate_h, hh + plate_h, c.frame_z.x - 0.0005, c.frame_z.x + plate_t, mat);
            let screw_ys: f32[3] = [-0.031, 0.0, 0.031];
            for sy in screw_ys { screw_head(verts, indices, b, screw_x, hh + sy, c.frame_z.x + plate_t); }
            // Cranked knuckle arm connecting recessed jamb plate forward to barrel.
            box_m(verts, indices, b, kx0, kx1, hh - 0.038, hh + 0.038, c.frame_z.x + 0.001, ax.y - 0.002, mat);
            // Mortised sash strap into the protruding sash's outer edge.
            box_m(verts, indices, b, sx0, sx1, hh - 0.036, hh + 0.036, c.frame_z.x + 0.002, c.sash_z.x - 0.002, mat);
        }
    }
}

// The panes of window o's sashes above the transom (upper) or below it, at its glass plane:
// their columns over both lights, left to right in x, into xs; their rows, upward, into ys;
// how many of each (render3d's haze takes them so).
fn box_panes(o: Opening, upper: bool, xs: float2[12]&, ys: float2[12]&) -> int2 {
    let c = box_casement(o, o.glass.x);
    let right = c.lights[if upper { 3 } else { 1 }];
    let left = c.lights[if upper { 2 } else { 0 }];
    var n = 0;
    for l in [right, left] {
        for i in l.across {
            let p = pane_of(l, i, 0);
            xs[n] = float2 { p.x, p.z };
            n++;
        }
    }
    for j in left.up {
        let p = pane_of(left, 0, j);
        ys[j] = float2 { p.y, p.w };
    }
    return int2 { n as i32, left.up as i32 };
}

// At (x, y) of casement c's plane (the window's metres), how far inside the frame's and the
// lights' edges the point is, and inside the bars too (both negative on wood), as
// LIGHT_FN's box_casement has it with no depth.
fn box_open_at(c: BoxCasement, x: f32, y: f32) -> f32, f32 {
    var frame = min(c.jamb.x - abs(x), min(y - c.foot.y, c.head.x - y));
    frame = min(frame, max(c.transom.x - y, y - c.transom.y));
    if y > c.transom.y { frame = min(frame, abs(x) - c.mullion); }
    var open = frame;
    for l in c.lights {
        guard x >= l.box.x && x <= l.box.z && y >= l.box.y && y <= l.box.w else { continue; }
        let a = glazed_of(l);
        open = min(open, min(min(x - a.x, a.z - x), min(y - a.y, a.w - y)));
        frame = open;
        // On the glazed area: inside the nearest pane, or on a bar (negative).
        var best: f32 = -1.0;
        for j in l.up {
            for i in l.across {
                let p = pane_of(l, i, j);
                best = max(best, min(min(x - p.x, p.z - x), min(y - p.y, p.w - y)));
            }
        }
        open = min(open, best);
    }
    return frame, open;
}
