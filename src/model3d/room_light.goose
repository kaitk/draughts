// The library's light baked once when the room turns on and again when the sun moves
// (task 107's light round): what reaches each point of the room besides the sun itself,
// on a grid of probes 0.3 m apart over the shell (room_shell::LIBRARY). Its sources: the
// sky seen through the three windows, only through each niche's outline and past the
// lace, the table's top shading what is under it; the sun's patches thrown back off the
// floor, the walls, the sills and the reveals, each patch's light from the sun's rays
// traced through the glass; and the light the room throws on after that, bounced
// BOUNCES times between the cells of a coarse grid over its surfaces (the sky's light
// landing on the floor, the sills and reveals, the lit ceiling, the backlit lace), which
// the probes gather on a grid of half their density. Each probe keeps, per colour, the
// light as a constant and a direction (the first two bands of spherical harmonics, the
// clamped cosine folded in), so ROOM_FRAG reads a surface's light for its normal from two
// texels a colour; the probes a wall, the floor or the ceiling reads give that surface's
// normal its light exactly (settle). tools/path_trace.goose traces the room to judge the
// bake against. No graphics: render3d puts the result on the GPU.
//
// The plan's metres (room_shell): x along the window wall, y from the hall wall, h up.
// The probes and their directions are in the room's frame (world units: x along u, y up,
// z along v, the table at 0), as ROOM_VERT's v_local is.
namespace room_light;
import std;
import vec;
import math;

// The probes' grid, half a step in from every wall, the floor and the ceiling, so none
// lies in a surface and a surface's lookup half a step out along its normal lands on the
// row in front of it: x from the far end (plan x 9) to the stove's end in NX steps, z
// from the window wall's niches (plan y 7.45) to the hall wall in NZ, up from the floor
// in NH.
let NX = 30;
let NZ = 26;
let NH = 13;
let CELL:    f32 = 0.3;       // metres between probes
let INSET:   f32 = 0.15;      // the first probe's distance in from the far end and the floor
let PLAN_Y0: f32 = 7.45;      // the probes' first row, in the niches (the wall's face at 7)
let PROBES = 10140;           // NX × NZ × NH

// The atlas the probes go into: the height's slices side by side (NX × NH across), the
// three colours' blocks one over the other (3 × NZ up), four floats a texel: the constant
// and the direction's x, y, z in the room's frame.
let ATLAS_W = 390;            // NX × NH
let ATLAS_H = 78;             // 3 × NZ
let ATLAS_FLOATS = 121680;    // ATLAS_W × ATLAS_H × 4
// Each probe's light toward the room that is the lace's own on the wall (Gathered.lace, where
// the probe settles to the window wall's face), one block laid out as the atlas's, rgb and 0.
let LACE_WALL_FLOATS = 40560; // ATLAS_W × NZ × 4
// The props' atlas (TABLE_FRAG's PROPS_LIGHT, the desktop's tiers): each probe's light as
// Valve's 6-axis ambient cube (exact clamped-cosine irradiance on +x, -x, +y, -y, +z, -z in
// the room's frame, before settle), their rgb one after another in PROPS_BLOCKS texels: the
// room's bounce and the sun's patches in the first 5 (18 floats in 20), the windows' sky
// straight through the glass in the last 3 (task 145), apart, as the props see the windows
// through their own share (prop_occlusion). The windows all lie toward the room's -z, so the
// sky lights only its +x, -x, +y and -z faces (12 floats); what of it comes from under a
// probe (the glass's foot seen from the rows over 0.83 m: 2% of the -y face in the rows the
// props read) stays in the bounce's -y. Non-negative everywhere, with no SH ringing. Made
// only with nine_harmonics.
let PROPS_BLOCKS = 8;
let PROPS_H = 208;            // PROPS_BLOCKS × NZ
let PROPS_FLOATS = 324480;    // ATLAS_W × PROPS_H × 4
var nine_harmonics = false;

// The sun's rays traced through each window's glazing: RAYS_X across, RAYS_Y up.
let RAYS_X = 12;
let RAYS_Y = 30;
let RAYS = 1080;              // 3 windows × RAYS_X × RAYS_Y

// The sky's samples on each window's glass: SKY_X across, SKY_Y up.
let SKY_X = 4;
let SKY_Y = 10;

// The glazing at the inner glass: its half width and its edges over the sill and under
// the head (shaders::casement's blind frame), and what its bars and two panes let through
// on the whole.
let GLAZED_HALF: f32 = 0.49;
let GLAZED_LOW:  f32 = 0.03;
let GLAZED_HIGH: f32 = 0.06;
let GLAZING:     f32 = 0.78;
// What the bake takes for it (the tuner's --light physical: PHYSICAL_GLAZING, the two panes
// of 0.92 the path tracer takes in place of the 0.88 GLAZING was made with, the bars kept).
var glazing: f32 = GLAZING;
let PHYSICAL_GLAZING: f32 = 0.75;
// The sun's rays and the sky's samples (sky_through) traced through the casements' own
// members (room_shell::casement_members: the frames, sashes and bars with their depth, which
// at a low sun hide much of what is open square on) in place of the glazing's share; then
// only the two panes, PANES, stand for the glass (the tuner's --light physical). Each sun
// ray's cell is sampled MEMBER_SAMPLES² times.
var members_traced = false;
let PANES: f32 = 0.8464;
let MEMBER_SAMPLES = 8;
// What the lace lets through where it hangs before the niche (its thread lets 0.45 of the
// sun through where it covers, and it covers about half).
let LACE_LETS: f32 = 0.72;
// Where the panel hangs at 2× fullness (1.2 m of cloth on 0.55 m, its width at the rod)
// the lace lets LACE_LETS through; gathered narrower toward the tie, more layers of it lie
// in a ray's way, so less: LACE_LETS to the power of how many times narrower it is (about
// a third at the tie, 0.72 at the rod, 0.6 at the hem).
let LACE_FLAT_WIDTH: f32 = 0.55;
fn lace_lets(h: f32) -> f32 {
    let w = along_keys(room_shell::LACE_OUTER, h) - along_keys(room_shell::LACE_INNER, h);
    return pow(LACE_LETS, max(LACE_FLAT_WIDTH / max(w, 0.05), 1.0));
}

// The lace, one description for the bake, the shaders, the CPU tracer and Cycles (task 124;
// the tuner's --light physical). Its thread covers LACE_DENSITY of the cloth where its mask
// (design/materials/lace_f3.png) is 1, LACE_COVER on the whole, seen square on; seen at a
// slant more, as the threads overlap: a place of mask m lets 1 - LACE_DENSITY m to the power
// of 1 / max(|cos|, 0.5) straight through. Over the pattern that is lace_open_share, from
// the field's mask in eight bins (each bin's mean value and share of the field; their mean
// 0.514). The thread scatters its albedo (surfaces::LOOK's lace_thread, linear) diffusely,
// LACE_THROUGH of it on through the cloth and the rest back: twisted cream cotton lace yarn
// scatters more back diffusely (0.55) than a thin synthetic sheer (Kotey, Wright and Collins
// 2009's 0.65 solar voile), while its brighter cotton albedo (surfaces::LOOK.lace_thread,
// linear lum 0.81) keeps forward-scattered light and backlit glow near the same level.
let LACE_DENSITY:     f32    = 0.8;
let LACE_COVER:       f32    = 0.411;
let LACE_THROUGH:     f32    = 0.45;
let LACE_MASK_VALUES: f32[8] = [0.021, 0.1839, 0.3081, 0.441, 0.5619, 0.6876, 0.8214, 0.9317];
let LACE_MASK_SHARES: f32[8] = [0.2085, 0.0527, 0.0632, 0.0919, 0.1478, 0.1269, 0.1688, 0.1402];
var lace_described = false;
// lace_open_share at the powers 1 to 2 in LACE_POWERS steps, made once (lace_open_table).
let LACE_POWERS = 17;
var lace_open_by_power: f32[LACE_POWERS] = [0.0; LACE_POWERS];
var lace_open_made = false;
fn lace_open_table() {
    guard !lace_open_made else { return; }
    lace_open_made = true;
    for k in LACE_POWERS {
        let e: f32 = 1.0 + k / (LACE_POWERS - 1.0);
        var open: f32 = 0.0;
        for i in 8 { open += LACE_MASK_SHARES[i] * pow(1.0 - LACE_DENSITY * LACE_MASK_VALUES[i], e); }
        lace_open_by_power[k] = open;
    }
}
fn lace_open_share(cosine: f32) -> f32 {
    lace_open_table();
    let f = (1.0 / max(abs(cosine), 0.5) - 1.0) * (LACE_POWERS - 1);
    let i = min(f as i64, LACE_POWERS - 2);
    return lace_open_by_power[i] + (lace_open_by_power[i + 1] - lace_open_by_power[i]) * (f - i);
}
fn lace_albedo() -> float3 {
    let t = surfaces::LOOK.lace_thread;
    return float3 { model3d::linear(t.x), model3d::linear(t.y), model3d::linear(t.z) };
}

// The bake's lace is a plane before the niche; the cloth folds in and out of it so deep that
// it holds LACE_FLAT on the width it hangs at (curtains.goose). Its folds taken as a sine of
// that fullness, LACE_SLOPES heights from the hem to the rod each its slope's amplitude
// (made with the hang, make_lace_slopes), and what it lets straight through along d (the
// plan's) the mean over the folds of each crossing's open share (lace_open).
let LACE_SLOPES = 33;
let FOLD_SAMPLES = 8;
var lace_slope:       f32[LACE_SLOPES] = [0.0; LACE_SLOPES];
var lace_slopes_hang: f32              = -1.0;
fn make_lace_slopes() {
    guard lace_slopes_hang != room_shell::lace_hang else { return; }
    lace_slopes_hang = room_shell::lace_hang;
    for i in LACE_SLOPES {
        let h = room_shell::LACE_HEM + (room_shell::LACE_TOP - room_shell::LACE_HEM) * i / (LACE_SLOPES - 1);
        let w = along_keys(room_shell::LACE_OUTER, h) - along_keys(room_shell::LACE_INNER, h);
        let full = room_shell::LACE_FLAT / max(w, 0.05);
        // The amplitude whose sine's mean length over its width is `full`.
        var lo: f32 = 0.0;
        var hi: f32 = 20.0;
        for step in 24 {
            let m = 0.5 * (lo + hi);
            var len: f32 = 0.0;
            for k in 16 {
                let t: f32 = (k + 0.5) / 16.0 * PI;
                let c = m * cos(t);
                len += sqrt(1.0 + c * c);
            }
            if len / 16.0 < full { lo = m; } else { hi = m; }
        }
        lace_slope[i] = 0.5 * (lo + hi);
    }
}
fn lace_open(h: f32, d: float3) -> f32 {
    let f = clamp((h - room_shell::LACE_HEM) / (room_shell::LACE_TOP - room_shell::LACE_HEM), 0.0, 1.0) * (LACE_SLOPES - 1);
    let i = min(f as i64, LACE_SLOPES - 2);
    let m = lace_slope[i] + (lace_slope[i + 1] - lace_slope[i]) * (f - i);
    let r = 1.0 / length(d);
    var sum: f32 = 0.0;
    for k in FOLD_SAMPLES {
        let t: f32 = (k + 0.5) / FOLD_SAMPLES * PI;
        let s = -m * cos(t);
        let c = abs(d.x * s + d.y) * r / sqrt(1.0 + s * s);
        sum += lace_open_share(c);
    }
    return sum / FOLD_SAMPLES;
}
// The lace for a ray along d as one flat sheet, for the shaders' shadow of it (LIGHT_FN's
// lace_shadow): x its folds' mean slant (the power on 1 - y m at a place of mask m), y the
// density that with it lets lace_open's mean through over the heights and the pattern.
fn lace_flat(d: float3) -> float2 {
    var e:    f32 = 0.0;
    var open: f32 = 0.0;
    for j in 8 {
        let h: f32 = 0.4 + 0.4 * j;
        let f = clamp((h - room_shell::LACE_HEM) / (room_shell::LACE_TOP - room_shell::LACE_HEM), 0.0, 1.0) * (LACE_SLOPES - 1);
        let i = min(f as i64, LACE_SLOPES - 2);
        let m = lace_slope[i] + (lace_slope[i + 1] - lace_slope[i]) * (f - i);
        for k in FOLD_SAMPLES {
            let t: f32 = (k + 0.5) / FOLD_SAMPLES * PI;
            let s = -m * cos(t);
            e += 1.0 / max(abs(d.x * s + d.y) / (length(d) * sqrt(1.0 + s * s)), 0.5);
        }
        open += lace_open(h, d);
    }
    e = e / (8 * FOLD_SAMPLES);
    open = open / 8.0;
    return float2 { e, (1.0 - pow(open, 1.0 / e)) / 0.5137 };
}

// What the lace lets straight through at h along d: as described, or lace_lets as before. As
// described a line at a slant along the wall crosses more than one fold: the folds' depth (the
// sine's of make_lace_slopes, LACE_FOLDS a panel) over half their period, times the slant's
// tangent, at least one and at most the panel's folds' two sides.
fn lace_passes(h: f32, d: float3) -> f32 {
    guard lace_described else { return lace_lets(h); }
    let f = clamp((h - room_shell::LACE_HEM) / (room_shell::LACE_TOP - room_shell::LACE_HEM), 0.0, 1.0) * (LACE_SLOPES - 1);
    let i = min(f as i64, LACE_SLOPES - 2);
    let slope = lace_slope[i] + (lace_slope[i + 1] - lace_slope[i]) * (f - i);
    let crossings = clamp(4.0 * slope / TAU * abs(d.x) / max(abs(d.y), 1e-3), 1.0, 2.0 * room_shell::LACE_FOLDS);
    return pow(lace_open(h, d), crossings);
}
// Of the light the lace stops along d, what its thread scatters: as described its albedo, of
// which LACE_THROUGH leaves its room side and the rest its window side (lace_side_cosine); or
// LACE_SCATTER as before, all into the room.
fn lace_throws(h: f32, d: float3) -> float3 {
    if lace_described { return lace_albedo() * (1.0 - lace_open(h, d)); }
    let s = (1.0 - lace_lets(h)) * LACE_SCATTER;
    return float3 { s, s, s };
}
// The share of a lace cell's light (lace_throws') that leaves its room side.
fn lace_forward() -> f32 { if lace_described { LACE_THROUGH } else { 1.0 } }

// A lace cell's light (what its thread scatters, first_light's) toward a point on either side
// of it, off the cosine's numerator (-dot(normal, v) of the room side, v from the point to the
// cell): its room side the forward share (lace_forward); its window side, under niche_faces,
// the rest as described, the same as before.
fn lace_side_cosine(off: f32) -> f32 {
    guard off < 0.0 else { return off * lace_forward(); }
    guard niche_faces else { return 0.0; }
    return if lace_described { -off * (1.0 - LACE_THROUGH) } else { -off };
}

// The surfaces' mean albedo, linear: the herringbone's oak, the wallpaper, the wainscot,
// the white paint of the doors and joinery, the limewash of the reveals, the sills' stone,
// the table's mahogany (measured off the room's shots and surfaces::LOOK).
let FLOOR_ALBEDO = float3 { 0.078, 0.045, 0.022 };
let PAPER_ALBEDO = float3 { 0.064, 0.048, 0.034 };
let OAK_ALBEDO = float3 { 0.082, 0.046, 0.030 };
let PAINT_ALBEDO = float3 { 0.565, 0.515, 0.423 };
let PLASTER_ALBEDO = float3 { 0.55, 0.5, 0.43 };
// The strip beside the stove: the paper's ground (surfaces::LOOK.paper, linear) mixed with
// the limewash as room_shell::strip_paint mixes them.
let PAPER_GROUND = float3 { 0.055, 0.040, 0.031 };
fn strip_albedo() -> float3 {
    let k = clamp(room_shell::strip_tone, 0.0, 1.0);
    return PAPER_GROUND * (1.0 - k) + PLASTER_ALBEDO * k;
}
let STONE_ALBEDO = float3 { 0.468, 0.445, 0.392 };
let TABLE_ALBEDO = float3 { 0.12, 0.06, 0.035 };
// The bookcases' fronts, their oak and the books' spines together (books::COVER's mean,
// darkened by the shelves' shadows), the oak about a third of it. The wainscot's and the
// cases' oak follow surfaces::WALL_OAK's tint: (0.034, 0.014, 0.005) and (0.05, 0.028,
// 0.014) before it (2026-11-21).
let CASE_ALBEDO = float3 { 0.066, 0.039, 0.022 };
// The stove's glaze in its corner (room_shell's stove): ROOM_FRAG's STOVE_GLAZE, linear,
// less its coat's reflection and its joints' and mouldings' shade; taken on the two walls'
// planes behind it, as the bookcases' fronts aren't (2026-11-24), its crest's too.
let STOVE_ALBEDO = float3 { 0.44, 0.58, 0.46 };
let STOVE_ALBEDO_OLD = float3 { 0.53, 0.58, 0.45 };
let STOVE_ALBEDO_CREAM = float3 { 0.61, 0.58, 0.48 };
fn stove_albedo() -> float3 {
    if room_shell::stove_glaze_cream { return STOVE_ALBEDO_CREAM; }
    return if room_shell::stove_glaze_old { STOVE_ALBEDO_OLD } else { STOVE_ALBEDO };
}
// The ceiling's and the cornice's limewash, surfaces::LOOK's two ends' mean, linear.
let CEILING_ALBEDO = float3 { 0.446, 0.383, 0.279 };
// The ceiling's tint under the light tuner's --light physical (lightness, saturation), which
// takes LOOK's darker amber limewash back to a neutral one.
let PHYSICAL_CEILING_TINT = float2 { 1.4, 0.35 };
// The rug under the games table (ROOM_FRAG's rug): its half size along the window wall and
// across it, its middle RUG_IN from the table's toward the hall (metres), and its pile's
// albedo, design/materials/rug.png's mean in linear light. The bake takes it in the floor's
// cells and patches with rug_in_bake (the tuner's --light physical).
let RUG_HALF = float2 { 1.5, 1.0 };
let RUG_IN: f32 = 0.1;
let RUG_ALBEDO = float3 { 0.157, 0.075, 0.049 };
var rug_in_bake = false;
// The floor's and the wallpaper's albedos the bake takes: as above, or as the light tuner's
// --light physical draws them, our waxed floor and the engraved paper with its bronze, their
// diffuse colour in Cycles' reference scenes (task 147; the floor's map's mean is 0.154,
// 0.069, 0.027 under its wax).
let DRAWN_FLOOR_ALBEDO = float3 { 0.150, 0.067, 0.026 };
let DRAWN_PAPER_ALBEDO = float3 { 0.114, 0.085, 0.068 };
var floor_base = FLOOR_ALBEDO;
var paper_base = PAPER_ALBEDO;
var ceiling_base = CEILING_ALBEDO;

// The ceiling's albedo under a tint (lightness, saturation), as ROOM_FRAG's tinted.
fn ceiling_tinted(t: float2) -> float3 {
    let a = CEILING_ALBEDO;
    let l = 0.2126 * a.x + 0.7152 * a.y + 0.0722 * a.z;
    return float3 { l + (a.x - l) * t.y, l + (a.y - l) * t.y, l + (a.z - l) * t.y } * t.x;
}

// The share of the floor's rectangle round `at`, `half` each way (the plan's metres), the
// rug covers, the table's middle at t (the plan's).
fn rug_cover(t: float2, at: float3, half: float2) -> f32 {
    let mid = float2 { t.x, t.y - RUG_IN };
    let x = max(min(at.x + half.x, mid.x + RUG_HALF.x) - max(at.x - half.x, mid.x - RUG_HALF.x), 0.0);
    let y = max(min(at.y + half.y, mid.y + RUG_HALF.y) - max(at.y - half.y, mid.y - RUG_HALF.y), 0.0);
    return x * y / (4.0 * half.x * half.y);
}

// The floor's albedo over that rectangle, the rug's share in with rug_in_bake.
fn floor_albedo(t: float2, at: float3, half: float2) -> float3 {
    guard rug_in_bake else { return floor_base; }
    return floor_base + (RUG_ALBEDO - floor_base) * rug_cover(t, at, half);
}

// How far the sun's patches' thrown-back light is taken to grey (0 its own colour; the
// tuner's --bounce-grey): a quarter, as the light thrown off oak, paper and wax is warm.
var bounce_grey: f32 = 0.25;
// How much the backlit lace throws on in the first light (1 as made; the tuner's
// --lace-source), and the least squared distance the half grid's probes take to a cell
// (metres², 0.09 as made; the tuner's --gather-near): larger spreads a cell's light wider.
var lace_source: f32 = 1.0;
var gather_near: f32 = 0.09;
// The probes' gather exact near what they gather (the tuner's --light physical): a cell
// nearer than two of its sides taken as SPLIT × SPLIT small ones, so a probe 0.15 m over
// the floor gets the floor's light as a plane gives it, not as the nearest cells' middles
// happen to lie; and the table's own sun patch, which lies in its top's plane, not hidden
// by the top from the probes over it.
var gather_exact = false;
let SPLIT = 8;
// The niches' probes (the tuner's --light physical): they gather the cells' light themselves,
// as the half grid has no row in the niches (they took the room's light 0.3 m before the
// wall), and keep their light toward the room exactly (settle, as before a wall), so the
// casements' faces, which read them, don't take the sky's negative lobe; and the lace throws
// its light to both its sides, into its niche as into the room, as the path tracer's thread
// does.
var niche_faces = false;
// The stove stops the sun's rays (the tuner's --light physical; make_blockers); without it they
// pass through its body and light the floor and the end wall inside it, which the probes there
// and before its faces read from behind.
var stove_stops_sun = false;

// What the bake takes: the sun toward it in the plan's frame, its light on a plane facing
// it (linear, the room's sun gain in it), the sky's radiance through the windows (linear),
// the table's top (its middle in the plan, its radius and height, metres), and the two
// sources' strengths.
struct Sun {
    toward:      float3,
    light:       float3,
    sky:         float3,
    table:       float4,
    sky_gain:    f32,
    bounce_gain: f32,
}

// The light from outside (the tuner's --light physical with a season's air): with outside_on
// the bake takes the outside's radiance by direction from outside_light's table (the sky, the
// tree line and the lawn as Cycles has them under that air), at the sun's luminance, in place of
// the sky's one colour; the probes' sky gain scales it over OUTSIDE_GAIN, the gain it is made at.
var outside_on = false;
var outside_table = outside_light::AUTUMN_OUTSIDE;
let OUTSIDE_GAIN: f32 = 7.0;

// The outside's radiance along v (the plan's, from the room out through the glass).
fn sky_along(sun: Sun, v: float3) -> float3 {
    guard outside_on else { return sun.sky * sun.sky_gain; }
    let flat = sqrt(v.x * v.x + v.y * v.y);
    let az = degrees(atan2(v.x, v.y));
    let el = degrees(atan2(v.z, flat));
    let fx = clamp((az - outside_light::OUTSIDE_AZ0) / outside_light::OUTSIDE_STEP - 0.5, 0.0, (outside_light::OUTSIDE_COLS - 1) as f32);
    let fy = clamp((el - outside_light::OUTSIDE_EL0) / outside_light::OUTSIDE_STEP - 0.5, 0.0, (outside_light::OUTSIDE_ROWS - 1) as f32);
    let i = min(fx as i64, outside_light::OUTSIDE_COLS - 2);
    let j = min(fy as i64, outside_light::OUTSIDE_ROWS - 2);
    let tx = fx - i as f32;
    let ty = fy - j as f32;
    let at = j * outside_light::OUTSIDE_COLS + i;
    let low = outside_table[at] + (outside_table[at + 1] - outside_table[at]) * tx;
    let high = outside_table[at + outside_light::OUTSIDE_COLS] + (outside_table[at + outside_light::OUTSIDE_COLS + 1] - outside_table[at + outside_light::OUTSIDE_COLS]) * tx;
    let sun_y = 0.2126 * sun.light.x + 0.7152 * sun.light.y + 0.0722 * sun.light.z;
    return (low + (high - low) * ty) * (sun_y * sun.sky_gain / OUTSIDE_GAIN);
}

// The maple outside, which hides part of the sky the windows show (render3d grows it and makes
// the table, render3d::maple_cover): with maple_on the share of the sky it leaves open along v
// from each window's sky sample (window k, i, j), by the slopes of v (-v.x / v.y and -v.z / v.y,
// MAPLE_SLOPES of each from -SLOPE_MOST to SLOPE_MOST, closer near 0 as maple_slope spaces them).
// Where it hides the sky, its leaves and bark show MAPLE_SEEN of the sky's radiance behind
// them, backlit by the sun: in Cycles' panoramas from the seats, each pixel's light against
// its share of the maple, 0.06 where leaves and bark mix and 0.02-0.03 on the trunk (task 147).
var maple_on = false;
let MAPLE_SLOPES = 49;
let MAPLE_LETS = 96040;         // SKY_X × SKY_Y × MAPLE_SLOPES², a window's
var maple_lets: f32[288120];    // 3 × MAPLE_LETS
let MAPLE_SEEN: f32 = 0.05;

// Slope i of the maple's table, and a slope's place in it (fractional).
fn maple_slope(i: i64) -> f32 {
    let t: f32 = (2.0 * i) / (MAPLE_SLOPES - 1) - 1.0;
    return SLOPE_MOST * t * abs(t);
}
fn maple_step(s: f32) -> f32 {
    let t = sqrt(min(abs(s) / SLOPE_MOST, 1.0));
    return ((if s < 0.0 { -t } else { t }) + 1.0) * 0.5 * (MAPLE_SLOPES - 1);
}

// The outside's radiance along v through window k's sky sample (i, j): sky_along, less what
// the maple hides.
fn window_sky(sun: Sun, k: i64, i: i64, j: i64, v: float3) -> float3 {
    guard maple_on else { return sky_along(sun, v); }
    let g = float2 { maple_step(-v.x / v.y), maple_step(-v.z / v.y) };
    let a0 = min(floor(g.x) as i64, MAPLE_SLOPES - 2);
    let b0 = min(floor(g.y) as i64, MAPLE_SLOPES - 2);
    let fa = g.x - a0;
    let fb = g.y - b0;
    let at = k * MAPLE_LETS + ((j * SKY_X + i) * MAPLE_SLOPES + b0) * MAPLE_SLOPES + a0;
    let l0 = maple_lets[at] * (1.0 - fa) + maple_lets[at + 1] * fa;
    let l1 = maple_lets[at + MAPLE_SLOPES] * (1.0 - fa) + maple_lets[at + MAPLE_SLOPES + 1] * fa;
    let open = l0 * (1.0 - fb) + l1 * fb;
    return sky_along(sun, v) * (open + (1.0 - open) * MAPLE_SEEN);
}

// A patch the sun lights, thrown back: where, its normal (the plan's), its albedo, and the
// sun's light on it (watts, so to say: irradiance times area).
struct Patch { at: float3, normal: float3, albedo: float3, power: float3 }

// The bins the sun's rays fall into, a patch each: the floor's 0.25 m cells, the hall
// wall's and the end walls', each window's sill and two reveals, with table_sides the
// table's sides by the way they face, before the table's top last. The sun on the
// casements' members (niche_light) goes to their cells instead (member_sun).
let BIN = 0.25;
let FLOOR_BINS_X = 36;
let FLOOR_BINS_Y = 28;
let WALL_BINS_H = 16;
let TABLE_SIDE_BIN0 = 2489; // 36×28 + 36×16 + 2 × 28×16 + 3 × 3
let TABLE_TOP_BIN = 2498;   // + TABLE_WAYS
let STOVE_BIN0 = 2499;      // + 1: the stove's faces, STOVE_WAYS by the way they face × WALL_BINS_H
let STOVE_WAYS = 9;         // 8 in the plan, 45° apart, and up
let BINS = 2643;            // + STOVE_WAYS × WALL_BINS_H

// The table's sides (the tuner's --light physical): its base, legs and the top's edge as a
// turned stand-in, a cylinder each TABLE_BAND of height with the side area the mesh has there
// (table_radii, from mesh::table with the default edge), so the sun's rays they meet light them
// and not the floor behind. Their light is a patch for each eighth of the way they face, and
// one facing up for the ledges a wider band shows above it (TABLE_WAYS). Each sun ray is split
// TABLE_SPLIT × TABLE_SPLIT over its glass cell, as the column is narrower than the rays'
// spacing.
var table_sides = false;
let TABLE_BAND: f32 = 0.05;
let TABLE_BANDS = 15;
let TABLE_WAYS = 9;
let TABLE_SPLIT = 4;
var table_radii: f32[TABLE_BANDS] = [0.0; TABLE_BANDS];
var table_radii_made = false;

// table_radii from the table's mesh: each band's side area over 2 pi times its height.
fn make_table_radii() {
    var verts:   mesh::Vertex[>..] = [];
    var indices: u32[>..]          = [];
    mesh::table(verts, indices, float4 { 3.0, 0.9, 0.38, 1.4 }, mesh::TABLE_R, surfaces::FLOOR_Y);
    let m2 = surfaces::METRE * surfaces::METRE;
    for i in TABLE_BANDS { table_radii[i] = 0.0; }
    for k in indices.len / 3 {
        let a = verts[indices[3 * k] as i64].pos;
        let b = verts[indices[3 * k + 1] as i64].pos;
        let c = verts[indices[3 * k + 2] as i64].pos;
        let n = cross(b - a, c - a);
        let h = ((a.y + b.y + c.y) / 3.0 - surfaces::FLOOR_Y) / surfaces::METRE;
        let band = clamp((h / TABLE_BAND) as i64, 0, TABLE_BANDS - 1);
        table_radii[band] += 0.5 * sqrt(n.x * n.x + n.z * n.z) / m2;
    }
    for i in TABLE_BANDS { table_radii[i] = table_radii[i] / (TAU * TABLE_BAND); }
    table_radii_made = true;
}

// The share of a sun ray along d, through the wall's face at b and spread over its glass cell
// (cw across, ch up), that the table's sides meet before t_limit, by way (TABLE_WAYS), and the
// mean point each way is met at (the shares' weights in it).
fn table_sides_met(sun: Sun, b: float3, d: float3, t_limit: f32, cw: f32, ch: f32, share: f32[TABLE_WAYS]&,
                   at: float3[TABLE_WAYS]&) {
    let cx = sun.table.x + table_off.x;
    let cy = sun.table.y + table_off.y;
    let each: f32 = 1.0 / (TABLE_SPLIT * TABLE_SPLIT);
    let flat = d.x * d.x + d.y * d.y;
    guard flat > 1e-8 else { return; }
    for sj in TABLE_SPLIT {
        for si in TABLE_SPLIT {
            let o = b + float3 { cw * ((si + 0.5) / TABLE_SPLIT - 0.5), 0.0, ch * ((sj + 0.5) / TABLE_SPLIT - 0.5) };
            // Past the top's edge only: the rays the top meets are its own.
            let tt = (o.z - sun.table.w) / -d.z;
            let e = o + d * tt;
            guard (e.x - cx) * (e.x - cx) + (e.y - cy) * (e.y - cy) >= sun.table.z * sun.table.z else { continue; }
            var band = TABLE_BANDS - 1;
            while band >= 0 {
                let r = table_radii[band];
                let t0 = (o.z - (band + 1) * TABLE_BAND) / -d.z;
                let t1 = (o.z - band * TABLE_BAND) / -d.z;
                guard t0 < t_limit else { break; }
                let q = o + d * t0;
                let ex = q.x - cx;
                let ey = q.y - cy;
                let c = ex * ex + ey * ey - r * r;
                if c <= 0.0 {
                    // Within the band's outline as it enters it: on the ledge above it.
                    share[TABLE_WAYS - 1] += each;
                    at[TABLE_WAYS - 1] = at[TABLE_WAYS - 1] + q * each;
                    break;
                }
                let half_b = ex * d.x + ey * d.y;
                let disc = half_b * half_b - flat * c;
                if disc >= 0.0 && half_b < 0.0 {
                    let t = (-half_b - sqrt(disc)) / flat;
                    if t <= t1 - t0 && t0 + t < t_limit {
                        let h = q + d * t;
                        let a = atan2(h.y - cy, h.x - cx);
                        let way = clamp(floor((a + PI) / TAU * 8.0 + 0.5) as i64 % 8, 0, 7);
                        share[way] += each;
                        at[way] = at[way] + h * each;
                        break;
                    }
                }
                band -= 1;
            }
        }
    }
}

// The niche's light (the tuner's --niche-light, task 128): both casements' members as cells
// of the bounces by the way their faces look (member_cells), lit by the sky through the
// panes, the sun they catch (member_sun) and each other; the sills' noses in the room as
// cells; the lace's light on the
// window wall behind it in what the probes before the wall give that wall (lace_on_wall);
// and the walled probes under a niche's sill and over its head taking the niche's light
// (niche_above_below).
var niche_light = false;

// The windows' middles along the plan's x, and the niche and its glass.
fn window_mids() -> float3 {
    let s = room_shell::LIBRARY;
    var m: f32[3] = [0.0; 3];
    var n = 0;
    for k in s.count {
        guard s.openings[k].kind == room_shell::WINDOW && n < 3 else { continue; }
        m[n] = s.openings[k].mid;
        n++;
    }
    return float3 { m[0], m[1], m[2] };
}
fn windows() -> room_shell::Opening[3] {
    let m = window_mids();
    return [room_shell::window_at(m.x), room_shell::window_at(m.y), room_shell::window_at(m.z)];
}

// The face of the window wall and the inner glass, in the plan's y.
fn wall_face() -> f32 { room_shell::LIBRARY.walls[room_shell::WINDOW_WALL].a.y }
fn glass_y() -> f32 { wall_face() + room_shell::WINDOW_GLASS.x }

// Ray (window k, column i, row j)'s point on the inner glass, the plan's metres.
fn ray_point(k: i64, i: i64, j: i64) -> float3 {
    let o = windows()[k];
    let low = o.sill + GLAZED_LOW;
    let high = o.sill + o.height + o.rise - GLAZED_HIGH;
    let x = o.mid - GLAZED_HALF + (i + 0.5) * (2.0 * GLAZED_HALF / RAYS_X);
    let h = low + (j + 0.5) * ((high - low) / RAYS_Y);
    return float3 { x, glass_y(), h };
}

// Whether q (the plan's metres) at the window wall's face is inside niche o's outline.
fn in_niche(o: room_shell::Opening, q: float3) -> bool {
    let x = q.x - o.mid;
    abs(x) < 0.5 * o.width && q.z > o.sill && q.z < room_shell::head_at(o, x)
}

// The half width of niche o's opening past its shutters, folded against the reveals from
// SHUTTER_FROM to SHUTTER_TO into the wall (room_shell's; the one leaf ajar taken as
// folded), or the niche's own without them.
fn open_half(o: room_shell::Opening) -> f32 {
    let w = 0.5 * o.width;
    return if room_shell::shutters_on { w - room_shell::SHUTTER_FRONT - room_shell::SHUTTER_BACK } else { w };
}

// Whether the segment from a (in the room, before the wall's face) toward b (into the
// niche) passes the shutters' front edges at SHUTTER_FROM within niche o's opening.
fn past_shutters(o: room_shell::Opening, a: float3, v: float3) -> bool {
    guard room_shell::shutters_on && v.y > 1e-4 else { return true; }
    let y = wall_face() + room_shell::SHUTTER_FROM;
    guard a.y < y else { return true; }
    let q = a + v * ((y - a.y) / v.y);
    return abs(q.x - o.mid) < open_half(o);
}

// Whether the lace hangs at q (the plan's metres at the lace's plane) before niche o.
fn in_lace(o: room_shell::Opening, q: float3) -> bool {
    let x = abs(q.x - o.mid);
    let h = q.z;
    guard h > room_shell::LACE_HEM && h < room_shell::LACE_TOP else { return false; }
    let inner = along_keys(room_shell::LACE_INNER, h);
    let outer = along_keys(room_shell::LACE_OUTER, h);
    x > inner && x < outer
}

// A line through keys (height, value) at height h, straight between them.
fn along_keys(keys: float2[6], h: f32) -> f32 {
    var v = keys[0].y;
    for i in 5 {
        if h > keys[i].x {
            let t = clamp((h - keys[i].x) / (keys[i + 1].x - keys[i].x), 0.0, 1.0);
            v = keys[i].y + (keys[i + 1].y - keys[i].y) * t;
        }
    }
    return v;
}

// The table's top's middle from the board's (the plan's metres): Sun.table's middle is the
// board's, the room's frame's origin, and the top lies mesh::TABLE_Z from it. 0 as made;
// render3d sets it with --light physical.
var table_off = float2_0;

// The two chairs' seats round the games table (mesh::CHAIRS) as discs in the plan, their
// middles and radius (metres), set at each bake with the table's place (render3d's
// bake_room_light) while chairs_in_bake (the tuner's --light physical) and the chairs stand;
// a radius of 0 none. Their seats' top is CHAIR_SEAT_UP over the floor, and the light under
// them (the rug's by their feet) is what they hide from it.
var chairs_in_bake = false;
var chair_seats: float3[7] = [float3_0; 7];
let CHAIR_SEAT_UP: f32 = 0.44;
// Whether p lies within SUITE_NEAR of one of the sitting group's seats (chair_seats from 2)
// and under SUITE_UP, where the seats' discs may stand between it and what it gathers.
let SUITE_NEAR: f32 = 1.5;
let SUITE_UP:   f32 = 1.4;
fn near_suite(p: float3) -> bool {
    guard p.z < SUITE_UP else { return false; }
    for k in 2..7 {
        let c = chair_seats[k];
        guard c.z > 0.0 else { continue; }
        if (p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y) < SUITE_NEAR * SUITE_NEAR { return true; }
    }
    return false;
}
// The sitting group's discs taken out of chair_seats, and put back.
fn suite_discs_off() -> float3[5] {
    var kept: float3[5] = [float3_0; 5];
    for k in 5 {
        kept[k] = chair_seats[2 + k];
        chair_seats[2 + k] = float3_0;
    }
    return kept;
}
fn suite_discs_on(kept: float3[5]) { for k in 5 { chair_seats[2 + k] = kept[k]; } }
fn under_chairs(a: float3, b: float3) -> bool {
    guard (a.z - CHAIR_SEAT_UP) * (b.z - CHAIR_SEAT_UP) < 0.0 else { return false; }
    let f = (CHAIR_SEAT_UP - a.z) / (b.z - a.z);
    for c in chair_seats {
        guard c.z > 0.0 else { continue; }
        let x = a.x + (b.x - a.x) * f - c.x;
        let y = a.y + (b.y - a.y) * f - c.y;
        if x * x + y * y < c.z * c.z { return true; }
    }
    return false;
}

// What the legs under the chairs' seats and the table's top let through (chairs_in_bake): each
// chair's legs a ring of the seat's radius to its height, the table's four legs a ring of
// TABLE_LEGS to TABLE_KNEE, each crossing letting LEGS_LET through; the table's column and urn
// a post of TABLE_POST to the top.
let TABLE_POST: f32 = 0.1;
let TABLE_LEGS: f32 = 0.3;
let TABLE_KNEE: f32 = 0.3;
let LEGS_LET:   f32 = 0.5;
fn legs_let(t: float4, a: float3, b: float3) -> f32 {
    guard chairs_in_bake else { return 1.0; }
    let tc = float2 { t.x + table_off.x, t.y + table_off.y };
    guard a.z < t.w || b.z < t.w else { return 1.0; }
    guard ring_crossings(a, b, tc, TABLE_POST, t.w) == 0 && !inside_post(a, tc, TABLE_POST, t.w) && !inside_post(b, tc, TABLE_POST, t.w) else { return 0.0; }
    var n = ring_crossings(a, b, tc, TABLE_LEGS, TABLE_KNEE);
    for c in chair_seats {
        if c.z > 0.0 { n += ring_crossings(a, b, float2 { c.x, c.y }, c.z, CHAIR_SEAT_UP); }
    }
    var lets: f32 = 1.0;
    for i in n { lets *= LEGS_LET; }
    return lets;
}
fn inside_post(p: float3, c: float2, r: f32, top: f32) -> bool {
    p.z < top && (p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y) < r * r
}
// How many times the segment a to b crosses the circle of radius r round c (the plan's) below
// height top.
fn ring_crossings(a: float3, b: float3, c: float2, r: f32, top: f32) -> i64 {
    guard a.z < top || b.z < top else { return 0; }
    var t0: f32 = 0.0;
    var t1: f32 = 1.0;
    if a.z >= top { t0 = (top - a.z) / (b.z - a.z); }
    if b.z >= top { t1 = (top - a.z) / (b.z - a.z); }
    let d = float2 { b.x - a.x, b.y - a.y };
    let f = float2 { a.x - c.x, a.y - c.y };
    let qa = max(dot(d, d), 1e-9);
    let qb = dot(f, d);
    let disc = qb * qb - qa * (dot(f, f) - r * r);
    guard disc > 0.0 else { return 0; }
    let root = sqrt(disc);
    var n = 0;
    let ta = (-qb - root) / qa;
    let tb = (-qb + root) / qa;
    if ta >= t0 && ta <= t1 { n++; }
    if tb >= t0 && tb <= t1 { n++; }
    return n;
}
// Whether the segment a to b crosses the table's top (a disc at its height; t its middle,
// radius and height) or a chair's seat (under_chairs).
fn under_table(t: float4, a: float3, b: float3) -> bool {
    guard !under_chairs(a, b) else { return true; }
    guard (a.z - t.w) * (b.z - t.w) < (if gather_exact { -1e-6 } else { 0.0 }) else { return false; }
    let f = (t.w - a.z) / (b.z - a.z);
    let x = a.x + (b.x - a.x) * f - t.x - table_off.x;
    let y = a.y + (b.y - a.y) * f - t.y - table_off.y;
    return x * x + y * y < t.z * t.z;
}

// How far the bookcase on the hall wall at the plan's x stands out at height h (0 none).
fn case_depth(x: f32, h: f32) -> f32 {
    let s = room_shell::LIBRARY;
    for k in s.count {
        let o = s.openings[k];
        guard o.kind == room_shell::BOOKCASE && h < o.height else { continue; }
        let w = s.walls[o.wall];
        let mid = w.a.x + normalize(w.b - w.a).x * o.mid;
        if abs(x - mid) < 0.5 * o.width { return if h < room_shell::WAINSCOT_TOP { o.glass.x } else { o.glass.y }; }
    }
    return 0.0;
}

// A wall's albedo at a point of it: the doors painted, the bookcases, the stove and the
// painted strip behind it to its top, the wainscot to 1.2 m, the paper over it. along: the
// plan's x on the hall wall, its y on the end walls.
fn wall_albedo(wall: i64, along: f32, h: f32) -> float3 {
    let s = room_shell::LIBRARY;
    if wall == room_shell::HALL_WALL && case_depth(along, h) > 0.0 { return CASE_ALBEDO; }
    if room_shell::stove_on && room_shell::stove_reach(wall) > along && h < room_shell::STOVE_TOP { return stove_albedo(); }
    if room_shell::stove_reach(wall) > along && h < room_shell::STOVE_TOP { return strip_albedo(); }
    // The crest before the walls over the stove, its middle at the corner and its ends at
    // the stove's reach, to its outline's top there.
    let reach = room_shell::stove_reach(wall);
    if room_shell::stove_on && room_shell::stove_crest_on && reach > along
       && h < room_shell::CREST_FOOT + room_shell::crest_top(along / reach * room_shell::CREST_U) {
        return stove_albedo();
    }
    for k in s.count {
        let o = s.openings[k];
        guard o.kind == room_shell::DOOR && o.wall == wall else { continue; }
        let w = s.walls[wall];
        let d = normalize(w.b - w.a);
        let mid = if wall == room_shell::HALL_WALL { w.a.x + d.x * o.mid } else { w.a.y + d.y * o.mid };
        if abs(along - mid) < 0.5 * o.width + room_shell::ARCHITRAVE && h < o.height + room_shell::ARCHITRAVE {
            return PAINT_ALBEDO;
        }
    }
    if h < room_shell::WAINSCOT_TOP { OAK_ALBEDO } else { paper_base }
}

// The share of ray (window o, column i, row j)'s cell on the inner glass whose line along d
// (the plan's, into the room) passes every box of `boxes` (room_shell::casement_members).
fn members_let(boxes: room_shell::Member[..room_shell::MEMBERS]&, o: room_shell::Opening, i: i64, j: i64, d: float3) -> f32 {
    let low = o.sill + GLAZED_LOW;
    let high = o.sill + o.height + o.rise - GLAZED_HIGH;
    let dx = 2.0 * GLAZED_HALF / RAYS_X;
    let dh = (high - low) / RAYS_Y;
    return members_let_rect(boxes, -GLAZED_HALF + i * dx, low + j * dh, dx, dh, d, MEMBER_SAMPLES, -room_shell::WINDOW_GLASS.x);
}
// The same for the rectangle (x0, y0) to (x0 + dx, y0 + dh) on the plane at z (the window's
// own metres: the inner glass at -WINDOW_GLASS.x), sampled samples² times. Only the boxes
// whose shadow along d on the plane overlaps the rectangle are tested.
fn members_let_rect(boxes: room_shell::Member[..room_shell::MEMBERS]&, x0: f32, y0: f32, dx: f32, dh: f32, d: float3,
                    samples: i64, z: f32) -> f32 {
    // The line in the window's own metres: x along the wall, y up, z out of the wall.
    let v = float3 { d.x, d.z, -d.y };
    let inv = float3 { 1.0 / v.x, 1.0 / v.y, 1.0 / v.z };
    // A point at depth zb meets the line through the plane's (x, y) at x + kx (zb - z).
    let kx = v.x / v.z;
    let ky = v.y / v.z;
    var near: i64[..room_shell::MEMBERS] = [];
    for b, n in boxes {
        let ax = kx * (b.lo.z - z);
        let bx = kx * (b.hi.z - z);
        let ay = ky * (b.lo.z - z);
        let by = ky * (b.hi.z - z);
        guard b.lo.x - max(ax, bx) < x0 + dx && b.hi.x - min(ax, bx) > x0 else { continue; }
        guard b.lo.y - max(ay, by) < y0 + dh && b.hi.y - min(ay, by) > y0 else { continue; }
        near.push(n);
    }
    var open = 0;
    for sj in samples {
        for si in samples {
            let p = float3 { x0 + (si + 0.5) * (dx / samples), y0 + (sj + 0.5) * (dh / samples), z };
            var hit = false;
            for n in near {
                let b = boxes[n];
                let t0 = (b.lo - p) * inv;
                let t1 = (b.hi - p) * inv;
                let enter = max(min(t0.x, t1.x), max(min(t0.y, t1.y), min(t0.z, t1.z)));
                let leave = min(max(t0.x, t1.x), min(max(t0.y, t1.y), max(t0.z, t1.z)));
                if enter <= leave { hit = true; break; }
            }
            if !hit { open++; }
        }
    }
    return open / (samples * samples * 1.0);
}

// The sky's samples through the casements' members (members_traced): each sample's share
// past them, by the slopes of its line into the room (along the wall and up, a metre into
// the room), SLOPES of each from -SLOPE_MOST to SLOPE_MOST, bilinear between. The three
// windows' members are alike; the table is made once.
let SLOPES = 17;
let SLOPE_MOST: f32 = 4.0;
var sky_lets: f32[11560];     // SKY_X × SKY_Y × SLOPES × SLOPES
var sky_lets_made = false;
fn make_sky_lets() {
    var boxes = room_shell::casement_members(windows()[0]);
    make_lets(sky_lets[..], boxes, -room_shell::WINDOW_GLASS.x);
    sky_lets_made = true;
}
// A table as sky_lets' for `boxes`, the samples on the plane at z (the window's metres).
fn make_lets(table: f32[:], boxes: room_shell::Member[..room_shell::MEMBERS]&, z: f32) {
    let o = windows()[0];
    let low = o.sill + GLAZED_LOW;
    let high = o.sill + o.height + o.rise - GLAZED_HIGH;
    let dx = 2.0 * GLAZED_HALF / SKY_X;
    let dh = (high - low) / SKY_Y;
    let step = 2.0 * SLOPE_MOST / (SLOPES - 1);
    for j in SKY_Y {
        for i in SKY_X {
            for b in SLOPES {
                for a in SLOPES {
                    let d = float3 { -SLOPE_MOST + a * step, -1.0, -SLOPE_MOST + b * step };
                    table[((j * SKY_X + i) * SLOPES + b) * SLOPES + a] =
                        members_let_rect(boxes, -GLAZED_HALF + i * dx, low + j * dh, dx, dh, d, 4, z);
                }
            }
        }
    }
}
// The furniture that stands in the room's light (task 143), as one flat list the bake's rays
// meet: the tiled stove, the glazed bookcase, the open bookcases in the hall wall and, with
// the chairs, the sitting group. Each piece is convex, inside up to six planes (dot(n, p)
// under w, the plan's metres), with its bounds for a quick miss; a few make one piece of
// furniture. Made at each bake from the shell's and the furniture's own numbers
// (make_blockers); the mouldings' few centimetres out are left out.
//
// passes_inside: a line from a point inside the piece passes its furniture. The walls' and the floor's
// cells hold the stove and the hall's bookcases as faces of the wall (wall_albedo,
// case_depth), their middles in them, and the sitting group's own light comes from the probes
// inside it (props_light). The glazed case stands free: a point inside it is shut in, and a
// probe inside takes its light at its nearest face (out_of_furniture), so the wall behind its
// 9.5 cm gap reads the light there and its doors the light before them.
struct Blocker { planes: float4[6], count: i64, lo: float3, hi: float3, passes_inside: bool }
let BLOCKERS = 32;
var blockers: Blocker[..BLOCKERS] = [];
// The pieces of furniture: their bounds over their blockers', first .. first + count of them,
// so a line misses a whole piece at one test.
struct Piece { lo: float3, hi: float3, first: i64, count: i64 }
let PIECES = 8;
var pieces: Piece[..PIECES] = [];
// The pieces (bit k piece k) that shade the light the probes gather: all but the sitting
// group, which the props' probes light (props_light) through its own baked occlusion
// (prop_occlusion), as the games table's chairs; it shades the cells and the sun's patches.
var probe_pieces: u64 = 0;
// The furniture shades the sky's and the room's light in the bake (the tuner's --light
// physical, --furniture-shade off without); the stove stops the sun with stove_stops_sun
// alone, as before.
var furniture_in_bake = false;
// A point within this of a piece's faces counts as inside it: a cell on a bookcase's front.
let INSIDE_MARGIN: f32 = 1e-3;

// The list for this bake; suite: the sitting group stands (the chairs in the bake).
fn make_blockers(suite: bool) {
    blockers.clear();
    pieces.clear();
    probe_pieces = 0;
    stove_piece = -1;
    if room_shell::stove_on && (stove_stops_sun || furniture_in_bake) {
        stove_piece = pieces.len;
        begin_piece();
        add_stove();
    }
    guard furniture_in_bake else { return; }
    if room_shell::glazed_on { begin_piece(); add_glazed(); }
    let s = room_shell::LIBRARY;
    for k in s.count {
        let o = s.openings[k];
        guard o.kind == room_shell::BOOKCASE else { continue; }
        // Its middle along the hall wall from the far end; the base to the wainscot's cap, the
        // upper case over it, as case_depth has them.
        let w = s.walls[o.wall];
        let mid = w.a.x + normalize(w.b - w.a).x * o.mid;
        let x = float2 { mid - 0.5 * o.width, mid + 0.5 * o.width };
        begin_piece();
        add_box(float3 { x.x, 0.0, 0.0 }, float3 { x.y, o.glass.x, room_shell::WAINSCOT_TOP }, true);
        add_box(float3 { x.x, 0.0, room_shell::WAINSCOT_TOP }, float3 { x.y, o.glass.y, o.height }, true);
    }
    probe_pieces = ((1 as u64) << pieces.len) - 1;
    if suite {
        begin_piece();
        add_suite();
    }
}

// The stove in the corner of the stove wall (x 0) and the hall wall (y 0), to its top: the
// union of two convex pieces, each cut by the front, the square behind the returns and the
// band between the sides; and the crest on its bar, a slab its depth thick and its width
// wide, from the stove's top to the crest's highest.
fn add_stove() {
    let back = room_shell::STOVE_BACK;
    let half = room_shell::STOVE_HALF;
    let front = room_shell::STOVE_FRONT_AT;
    let top = room_shell::STOVE_TOP;
    let r2: f32 = 0.70710678;
    let diag = float4 { r2, r2, 0.0, front };
    let up = float4 { 0.0, 0.0, 1.0, top };
    let square: float4[4] = [float4 { 1.0, 0.0, 0.0, back }, float4 { 0.0, 1.0, 0.0, back }, diag, up];
    add_planes(square[..], float3_0, float3 { back, back, top }, true);
    let reach = (front + half) * r2;
    let band: float4[4] = [float4 { r2, -r2, 0.0, half }, float4 { -r2, r2, 0.0, half }, diag, up];
    add_planes(band[..], float3_0, float3 { reach, reach, top }, true);
    guard room_shell::stove_crest_on else { return; }
    let back_at = front + room_shell::CREST_BACK;
    let high = room_shell::CREST_FOOT + room_shell::CREST_V;
    let crest: float4[6] = [float4 { r2, r2, 0.0, back_at + room_shell::CREST_DEPTH }, float4 { -r2, -r2, 0.0, -back_at },
                            float4 { r2, -r2, 0.0, room_shell::CREST_U }, float4 { -r2, r2, 0.0, room_shell::CREST_U },
                            float4 { 0.0, 0.0, 1.0, high }, float4 { 0.0, 0.0, -1.0, -top }];
    let far = (back_at + room_shell::CREST_DEPTH + room_shell::CREST_U) * r2;
    add_planes(crest[..], float3 { 0.0, 0.0, top }, float3 { far, far, high }, true);
}

// The glazed case off the stove wall (glazed_case.goose): its base to the ledge's lip, its
// upper case to its doors' face, and its cornice as far out as its profile.
fn add_glazed() {
    let x0 = room_shell::GLAZED_GAP;
    let y = float2 { room_shell::GLAZED_MID - 0.5 * room_shell::GLAZED_WIDTH, room_shell::GLAZED_MID + 0.5 * room_shell::GLAZED_WIDTH };
    let inset = room_shell::GLAZED_UPPER_IN;
    var proud: f32 = 0.0;
    for c in room_shell::GLAZED_CORNICE_P { proud = max(proud, c.x); }
    let cornice = room_shell::GLAZED_UPPER_D + proud * 0.01 * room_shell::GLAZED_SIZE;
    add_box(float3 { x0, y.x, 0.0 }, float3 { x0 + room_shell::GLAZED_BASE_D, y.y, room_shell::BASE_TOP }, false);
    if glazed_hollow {
        add_glazed_upper(x0);
    } else {
        add_box(float3 { x0, y.x + inset, room_shell::BASE_TOP }, float3 { x0 + room_shell::GLAZED_UPPER_D, y.y - inset, room_shell::CORNICE_LOW }, false);
    }
    add_box(float3 { x0, y.x, room_shell::CORNICE_LOW }, float3 { x0 + cornice, y.y, room_shell::GLAZED_TOP }, false);
}
// The glazed case's upper storey hollow (glazed_hollow): its back, sides, bottom and top boards
// and shelves, and its doors' frame round the panes, so a probe among its books stays there
// and takes the room's light through the panes of its own compartment.
var glazed_hollow = false;
fn add_glazed_upper(x0: f32) {
    let v, tops = room_shell::glazed_shade_numbers();
    let mid = room_shell::GLAZED_MID;
    let side = v[0].z - v[0].w;
    let inner = v[3].w;
    let deep = x0 + room_shell::GLAZED_UPPER_D;
    let low = room_shell::BASE_TOP;
    let high = room_shell::CORNICE_LOW;
    add_box(float3 { x0, mid - side, low }, float3 { x0 + room_shell::CASE_BACK, mid + side, high }, false);
    add_box(float3 { x0, mid - side, low }, float3 { deep, mid - inner, high }, false);
    add_box(float3 { x0, mid + inner, low }, float3 { deep, mid + side, high }, false);
    add_box(float3 { x0, mid - inner, low }, float3 { deep, mid + inner, tops[0] }, false);
    add_box(float3 { x0, mid - inner, tops[5] }, float3 { deep, mid + inner, high }, false);
    for k in 1..5 {
        add_box(float3 { x0, mid - inner, tops[k] }, float3 { x0 + room_shell::GLAZED_SHELF, mid + inner, tops[k] + room_shell::CASE_BOARD }, false);
    }
    // The doors' frame in front of the glass: the outer stiles, the meeting stiles, the rails.
    let glass = x0 + room_shell::GLAZED_GLASS;
    let pane = v[4];
    add_box(float3 { glass, mid - inner, low }, float3 { deep, mid - pane.y, high }, false);
    add_box(float3 { glass, mid + pane.y, low }, float3 { deep, mid + inner, high }, false);
    add_box(float3 { glass, mid - pane.x, low }, float3 { deep, mid + pane.x, high }, false);
    add_box(float3 { glass, mid - inner, low }, float3 { deep, mid + inner, pane.z }, false);
    add_box(float3 { glass, mid - inner, pane.w }, float3 { deep, mid + inner, high }, false);
}

// The sitting group (sitting_group.goose): the settee's and each armchair's seat with its arms
// and its backrest, and the sofa table's top, its solid boxes (mesh::suite_boxes); its legs are
// chair_seats' rings.
fn add_suite() {
    for b in mesh::suite_boxes() {
        guard b.solid >= 1.0 else { continue; }
        add_turned(b.at, b.fwd, b.lo, b.hi);
    }
}

// An upright box from lo to hi in the plan; one standing on the floor needs no bottom.
fn add_box(lo: float3, hi: float3, passes_inside: bool) {
    var p: float4[6] = [float4 { 1.0, 0.0, 0.0, hi.x }, float4 { -1.0, 0.0, 0.0, -lo.x }, float4 { 0.0, 1.0, 0.0, hi.y },
                        float4 { 0.0, -1.0, 0.0, -lo.y }, float4 { 0.0, 0.0, 1.0, hi.z }, float4 { 0.0, 0.0, -1.0, -lo.z }];
    let n = if lo.z > 0.0 { 6 } else { 5 };
    add_planes(p[..n], lo, hi, passes_inside);
}
// A box in the frame of a piece standing at `at` facing `fwd` (a unit vector of the plan; its
// right (fwd.y, -fwd.x)): lo and hi across, along fwd and up.
fn add_turned(at: float2, fwd: float2, lo: float3, hi: float3) {
    let right = float2 { fwd.y, -fwd.x };
    let r = dot(right, at);
    let f = dot(fwd, at);
    let p: float4[6] = [float4 { right.x, right.y, 0.0, r + hi.x }, float4 { -right.x, -right.y, 0.0, -(r + lo.x) },
                        float4 { fwd.x, fwd.y, 0.0, f + hi.y }, float4 { -fwd.x, -fwd.y, 0.0, -(f + lo.y) },
                        float4 { 0.0, 0.0, 1.0, hi.z }, float4 { 0.0, 0.0, -1.0, -lo.z }];
    var bl = float3 { 1e9, 1e9, lo.z };
    var bh = float3 { -1e9, -1e9, hi.z };
    for c in 4 {
        let u = if c % 2 == 0 { lo.x } else { hi.x };
        let v = if c / 2 == 0 { lo.y } else { hi.y };
        let q = at + right * u + fwd * v;
        bl = float3 { min(bl.x, q.x), min(bl.y, q.y), bl.z };
        bh = float3 { max(bh.x, q.x), max(bh.y, q.y), bh.z };
    }
    add_planes(p[..], bl, bh, true);
}
fn begin_piece() { pieces.push(Piece { float3 { 1e9, 1e9, 1e9 }, float3 { -1e9, -1e9, -1e9 }, blockers.len, 0 }); }
fn add_planes(planes: const float4[:], lo: float3, hi: float3, passes_inside: bool) {
    var b = Blocker { [float4_0; 6], planes.len, lo, hi, passes_inside };
    for q, i in planes { b.planes[i] = q; }
    blockers.push(b);
    let pc .= pieces[pieces.len - 1];
    pc.lo = float3 { min(pc.lo.x, lo.x), min(pc.lo.y, lo.y), min(pc.lo.z, lo.z) };
    pc.hi = float3 { max(pc.hi.x, hi.x), max(pc.hi.y, hi.y), max(pc.hi.z, hi.z) };
    pc.count++;
}
// Whether the box lo to hi meets piece pc's bounds.
fn near_piece(pc: Piece&, lo: float3, hi: float3) -> bool {
    lo.x < pc.hi.x && hi.x > pc.lo.x && lo.y < pc.hi.y && hi.y > pc.lo.y && lo.z < pc.hi.z && hi.z > pc.lo.z
}
// Whether the line from a by t × d, t 0 to 1, crosses the box lo to hi; inv: 1 / d, each
// axis's (inverse's).
fn crosses_box(a: float3, inv: float3, lo: float3, hi: float3) -> bool {
    let t0 = (lo - a) * inv;
    let t1 = (hi - a) * inv;
    let enter = max(max(min(t0.x, t1.x), min(t0.y, t1.y)), max(min(t0.z, t1.z), 0.0));
    let leave = min(min(max(t0.x, t1.x), max(t0.y, t1.y)), min(max(t0.z, t1.z), 1.0));
    return enter < leave;
}
// 1 / d along each axis, a large number of d's sign where d is about 0.
fn inverse(d: float3) -> float3 {
    let big: f32 = 1e9;
    float3 { if abs(d.x) > 1e-9 { 1.0 / d.x } else if d.x < 0.0 { -big } else { big },
             if abs(d.y) > 1e-9 { 1.0 / d.y } else if d.y < 0.0 { -big } else { big },
             if abs(d.z) > 1e-9 { 1.0 / d.z } else if d.z < 0.0 { -big } else { big } }
}
// Which sides of each piece's bounds p lies on, seven bits a piece from bit 7k: over its
// lowest x, under its highest x, the same for y and z, and whether p lies in it where lines
// pass it (passes_piece). A line between two points can meet a piece only where, along each
// axis, one of them is over its lowest and one under its highest: where their bits together
// fill the piece's first six, and neither passes it (furniture_may). The cells' are made with
// the light (Bounce.sides), so most lines between a probe and a cell skip the furniture at once.
let SIDES:  u64 = 63;
let PASSES: u64 = 64;
fn sides_of(p: float3) -> u64 {
    var bits: u64 = 0;
    for &pc, k in pieces {
        var b: u64 = 0;
        if p.x > pc.lo.x { b |= 1; }
        if p.x < pc.hi.x { b |= 2; }
        if p.y > pc.lo.y { b |= 4; }
        if p.y < pc.hi.y { b |= 8; }
        if p.z > pc.lo.z { b |= 16; }
        if p.z < pc.hi.z { b |= 32; }
        if b == SIDES && passes_piece(pc, p) { b |= PASSES; }
        bits |= b << (7 * k);
    }
    return bits;
}
// The pieces (bit k piece k) a line between points of sides a and b may meet.
fn furniture_may(a: u64, b: u64) -> u64 {
    guard furniture_in_bake else { return 0; }
    let m = a | b;
    var may: u64 = 0;
    for k in pieces.len {
        if (m >> (7 * k)) & (SIDES | PASSES) == SIDES { may |= (1 as u64) << k; }
    }
    return may;
}
let ALL_PIECES: u64 = 255;     // PIECES bits
// Whether p lies in one of piece pc's blockers that lines from inside pass.
fn passes_piece(pc: Piece&, p: float3) -> bool {
    for i in pc.first..pc.first + pc.count {
        let k .= blockers[i];
        if k.passes_inside && inside_blocker(k, p) { return true; }
    }
    return false;
}
// The pieces of furniture (bit k piece k) in the box lo to hi (furniture_in_bake).
fn pieces_near(lo: float3, hi: float3) -> u64 {
    guard furniture_in_bake else { return 0; }
    var near: u64 = 0;
    for &pc, k in pieces { if near_piece(pc, lo, hi) { near |= (1 as u64) << k; } }
    return near;
}

// Whether the ray from b along d meets blocker k between 0 and t.
fn meets_blocker(k: Blocker&, b: float3, d: float3, t: f32) -> bool {
    var t_in: f32 = 0.0;
    var t_out = t;
    for m in k.count {
        let q = k.planes[m];
        let n = float3 { q.x, q.y, q.z };
        let nd = dot(n, d);
        let gap = q.w - dot(n, b);
        if abs(nd) < 1e-6 {
            if gap <= 0.0 { return false; }
            continue;
        }
        let tm = gap / nd;
        if nd < 0.0 { t_in = max(t_in, tm); } else { t_out = min(t_out, tm); }
        if t_in >= t_out { return false; }
    }
    return true;
}
fn inside_blocker(k: Blocker&, p: float3) -> bool {
    for m in k.count {
        let q = k.planes[m];
        if q.x * p.x + q.y * p.y + q.z * p.z > q.w + INSIDE_MARGIN { return false; }
    }
    return true;
}
// Whether the sun's ray from b along d meets the furniture before t, a millimetre short of
// what it lands on (a bookcase's front).
fn meets_furniture(b: float3, d: float3, t: f32) -> bool {
    let e = b + d * (t - 1e-3);
    let lo = float3 { min(b.x, e.x), min(b.y, e.y), min(b.z, e.z) };
    let hi = float3 { max(b.x, e.x), max(b.y, e.y), max(b.z, e.z) };
    for &pc in pieces {
        guard near_piece(pc, lo, hi) else { continue; }
        for i in pc.first..pc.first + pc.count {
            let k .= blockers[i];
            guard lo.x < k.hi.x && hi.x > k.lo.x && lo.y < k.hi.y && hi.y > k.lo.y && lo.z < k.hi.z && hi.z > k.lo.z else { continue; }
            if meets_blocker(k, b, d, t - 1e-3) { return true; }
        }
    }
    return false;
}
// Where the sun's ray from b along d meets the stove before t (stove_piece's blockers): how far,
// and the plan normal of the face it enters by; -1 where it doesn't. sun_patches makes the
// stove's sunlit tiles patches of their own.
var stove_piece = -1;
let STOVE_OUT: f32 = 0.01;    // a patch on the stove stands this far off its face
fn stove_met(b: float3, d: float3, t: f32) -> f32, float3 {
    guard stove_piece >= 0 else { return -1.0, float3_0; }
    let pc .= pieces[stove_piece];
    var best: f32 = -1.0;
    var best_n = float3_0;
    for i in pc.first..pc.first + pc.count {
        let k .= blockers[i];
        var t_in: f32 = 0.0;
        var t_out = t;
        var n_in = float3_0;
        var met = true;
        for m in k.count {
            let q = k.planes[m];
            let n = float3 { q.x, q.y, q.z };
            let nd = dot(n, d);
            let gap = q.w - dot(n, b);
            if abs(nd) < 1e-6 {
                if gap <= 0.0 { met = false; break; }
                continue;
            }
            let tm = gap / nd;
            if nd < 0.0 {
                if tm > t_in { t_in = tm; n_in = n; }
            } else { t_out = min(t_out, tm); }
            if t_in >= t_out { met = false; break; }
        }
        guard met && t_in > 0.0 else { continue; }
        if best < 0.0 || t_in < best { best = t_in; best_n = n_in; }
    }
    return best, best_n;
}

// Whether the furniture stands between a and b (furniture_in_bake): the pieces of `may` (bit k
// piece k), each tested only where the line crosses its bounds.
fn furniture_between(a: float3, b: float3, may: u64 = ALL_PIECES) -> bool {
    guard furniture_in_bake else { return false; }
    let d = b - a;
    let inv = inverse(d);
    var left = may & (((1 as u64) << pieces.len) - 1);
    while left != 0 {
        let pc .= pieces[ctz(left)];
        left &= left - 1;
        guard crosses_box(a, inv, pc.lo, pc.hi) else { continue; }
        var met = false;
        for i in pc.first..pc.first + pc.count {
            let k .= blockers[i];
            if crosses_box(a, inv, k.lo, k.hi) && meets_blocker(k, a, d, 1.0) { met = true; break; }
        }
        if met && !passes_piece(pc, a) && !passes_piece(pc, b) { return true; }
    }
    return false;
}
// Whether the furniture hides p from the room's middle, 1.5 m up: a cell behind the settee's
// back or the glazed case, or under it, which the camera's meter leaves out (render3d's
// meter_of), as no view of the room shows it.
fn furniture_hides(p: float3) -> bool {
    let s = room_shell::LIBRARY;
    let middle = float3 { 0.5 * s.walls[room_shell::FAR_WALL].a.x, 0.5 * wall_face(), 1.5 };
    return furniture_between(p, middle);
}
// Probe point p moved out of a piece that stands free, a centimetre past its nearest face.
fn out_of_furniture(p: float3) -> float3 {
    guard furniture_in_bake else { return p; }
    var q = p;
    // Twice: a probe moved out of one of a piece's boxes may land in the next.
    for pass in 2 { for &k in blockers {
        guard !k.passes_inside && q.x > k.lo.x && q.x < k.hi.x && q.y > k.lo.y && q.y < k.hi.y && q.z > k.lo.z && q.z < k.hi.z else { continue; }
        guard inside_blocker(k, q) else { continue; }
        var near: f32 = 1e9;
        var n = float3_0;
        for m in k.count {
            let pl = k.planes[m];
            let at = float3 { pl.x, pl.y, pl.z };
            let gap = pl.w - dot(at, q);
            if gap < near { near = gap; n = at; }
        }
        q = q + n * (near + 0.01);
    } }
    return q;
}

// What sky sample (i, j) lets through along v (the plan's, from the room to the sample) in
// place of the glazing: its share past the members times the panes. 1 when the members
// aren't traced.
fn sky_through(i: i64, j: i64, v: float3) -> f32 {
    guard members_traced else { return 1.0; }
    return lets_at(sky_lets[..], i, j, v) * (PANES / glazing);
}
// Sample (i, j)'s share in `table` (as sky_lets) along v, bilinear between the slopes.
fn lets_at(table: const f32[:], i: i64, j: i64, v: float3) -> f32 {
    let g = float2 { (clamp(-v.x / v.y, -SLOPE_MOST, SLOPE_MOST) + SLOPE_MOST) / (2.0 * SLOPE_MOST) * (SLOPES - 1),
                     (clamp(-v.z / v.y, -SLOPE_MOST, SLOPE_MOST) + SLOPE_MOST) / (2.0 * SLOPE_MOST) * (SLOPES - 1) };
    let a0 = min(floor(g.x) as i64, SLOPES - 2);
    let b0 = min(floor(g.y) as i64, SLOPES - 2);
    let fa = g.x - a0;
    let fb = g.y - b0;
    let at = (j * SKY_X + i) * SLOPES * SLOPES;
    let l0 = table[at + b0 * SLOPES + a0] * (1.0 - fa) + table[at + b0 * SLOPES + a0 + 1] * fa;
    let l1 = table[at + (b0 + 1) * SLOPES + a0] * (1.0 - fa) + table[at + (b0 + 1) * SLOPES + a0 + 1] * fa;
    return l0 * (1.0 - fb) + l1 * fb;
}

// The sun's rays through the three windows into the patches they light, binned; how much
// of the sun each ray's glass point lets through the tree outside is `tree` (RAYS, from
// render3d, 1 where no tree). Returns how many patches are lit. Each ray's light also goes
// into the bounces' cells (bounce.sun: the cell it lands on, what the lace before the
// niche stops and throws on into the room).
fn sun_patches(sun: Sun, tree: const f32[:], out: Patch[BINS]&, bounce: Bounce&) -> i64 {
    if lace_described { make_lace_slopes(); }
    var power:  float3[BINS] = [float3_0; BINS];
    var where:  float3[BINS] = [float3_0; BINS];
    var normal: float3[BINS] = [float3_0; BINS];
    var albedo: float3[BINS] = [float3_0; BINS];
    var lit:    f32[BINS]    = [0.0; BINS];
    for c in CELLS { bounce.sun[c] = float3_0; }
    // The stove's sunlit faces, a cell a way: where the sun meets it, by power, and the area it lights.
    var stove_at:   float3[STOVE_WAYS] = [float3_0; STOVE_WAYS];
    var stove_lit:  f32[STOVE_WAYS]    = [0.0; STOVE_WAYS];
    var stove_area: f32[STOVE_WAYS]    = [0.0; STOVE_WAYS];
    var stove_n:    float3[STOVE_WAYS] = [float3_0; STOVE_WAYS];
    let s = room_shell::LIBRARY;
    let wins = windows();
    let d = float3_0 - sun.toward;
    guard d.y < -0.02 && d.z < -0.02 else { return 0; }
    let face = wall_face();
    let gy = glass_y();
    let room_x = s.walls[room_shell::FAR_WALL].a.x;
    let lace_y = face - room_shell::LACE_OFF;
    var boxes = room_shell::casement_members(wins[0]);
    for k in 3 {
        let o = wins[k];
        let cell = (2.0 * GLAZED_HALF / RAYS_X) * ((o.height + o.rise - GLAZED_LOW - GLAZED_HIGH) / RAYS_Y);
        let each = sun.light * (cell * -d.y * (if members_traced { PANES } else { glazing }));
        let across = cell * -d.y;   // a ray's beam across
        for j in RAYS_Y {
            for i in RAYS_X {
                let q = ray_point(k, i, j);
                var p = each * tree[(k * RAYS_Y + j) * RAYS_X + i];
                if members_traced {
                    if niche_light { member_sun(boxes, k, o, i, j, d, p, bounce, sun.bounce_gain); }
                    p = p * members_let(boxes, o, i, j, d);
                    guard p.x + p.y + p.z > 0.0 else { continue; }
                }
                // Through the niche to the wall's face: the sill, a reveal, or on.
                let t_face = (gy - face) / -d.y;
                let t_sill = (q.z - o.sill) / -d.z;
                // The reveal: the lining behind the shutters, or the shutters' face in front of
                // the lining, or their back edges between.
                let side = if d.x > 0.0 { 0.5 * o.width } else { -0.5 * o.width };
                var t_reveal = if abs(d.x) > 1e-4 { (o.mid + side - q.x) / d.x } else { 1e9 };
                var reveal_albedo = PLASTER_ALBEDO;
                if room_shell::shutters_on && abs(d.x) > 1e-4 && q.y + d.y * t_reveal - face < room_shell::SHUTTER_TO {
                    let inner = if d.x > 0.0 { open_half(o) } else { -open_half(o) };
                    let t_back = (face + room_shell::SHUTTER_TO - q.y) / d.y;
                    t_reveal = max((o.mid + inner - q.x) / d.x, t_back);
                    reveal_albedo = PAINT_ALBEDO;
                }
                var bin = -1;
                var cell = -1;
                var at = float3_0;
                var n = float3_0;
                var a = float3_0;
                if t_sill < t_face && t_sill < t_reveal {
                    bin = 1008 + 576 + 896 + 3 * k;
                    at = q + d * t_sill;
                    n = float3 { 0.0, 0.0, 1.0 };
                    a = STONE_ALBEDO;
                    cell = sill_cell(k, o, at);
                } else if t_reveal < t_face {
                    bin = 1008 + 576 + 896 + 3 * k + (if d.x > 0.0 { 1 } else { 2 });
                    at = q + d * t_reveal;
                    n = float3 { if d.x > 0.0 { -1.0 } else { 1.0 }, 0.0, 0.0 };
                    a = reveal_albedo;
                    cell = reveal_cell(k, o, at, if d.x > 0.0 { 1 } else { 0 });
                } else {
                    // Into the room, past the lace, to the floor, a wall, or the table.
                    let b = q + d * t_face;
                    guard in_niche(o, b) else { continue; }
                    let c = q + d * ((gy - lace_y) / -d.y);
                    if in_lace(o, c) {
                        let lc = lace_cell(k, o, c);
                        bounce.sun[lc] = bounce.sun[lc] + p * lace_throws(c.z, d);
                        p = p * lace_passes(c.z, d);
                    }
                    var t = b.z / -d.z;
                    var hit = 0;
                    var t_hall = b.y / -d.y;
                    // A bookcase's front stands out of the hall wall: met there instead.
                    let on_wall = b + d * t_hall;
                    let out = case_depth(on_wall.x, on_wall.z);
                    if out > 0.0 {
                        let t_case = (b.y - out) / -d.y;
                        let e = b + d * t_case;
                        if case_depth(e.x, e.z) >= out - 1e-3 { t_hall = t_case; }
                    }
                    if t_hall < t { t = t_hall; hit = 1; }
                    if d.x < 0.0 && b.x / -d.x < t { t = b.x / -d.x; hit = 2; }
                    if d.x > 0.0 && (room_x - b.x) / d.x < t { t = (room_x - b.x) / d.x; hit = 3; }
                    let tt = (b.z - sun.table.w) / -d.z;
                    if tt > 0.0 && tt < t {
                        let e = b + d * tt;
                        let dx = e.x - sun.table.x - table_off.x;
                        let dy = e.y - sun.table.y - table_off.y;
                        if dx * dx + dy * dy < sun.table.z * sun.table.z { t = tt; hit = 4; }
                    }
                    if meets_furniture(b, d, t) {
                        // The stove throws back what it stops, off the face the ray meets first.
                        let t_in, face_n = stove_met(b, d, t);
                        guard t_in >= 0.0 && !meets_furniture(b, d, t_in) else { continue; }
                        let way = if face_n.z > 0.5 { STOVE_WAYS - 1 } else { ((atan2(face_n.y, face_n.x) / (0.25 * PI) + 8.5) as i64) % 8 };
                        let met = b + d * t_in;
                        let band = clamp((met.z / BIN) as i64, 0, WALL_BINS_H - 1);
                        let sb = STOVE_BIN0 + way * WALL_BINS_H + band;
                        let ta = thrown_albedo(stove_albedo(), sun.bounce_gain);
                        let weight = p.x + p.y + p.z;
                        power[sb] = power[sb] + p * ta;
                        where[sb] = where[sb] + (met + face_n * STOVE_OUT) * weight;
                        lit[sb] += weight;
                        normal[sb] = face_n;
                        albedo[sb] = ta;
                        bounce.sun[STOVE_FACE_C0 + way] = bounce.sun[STOVE_FACE_C0 + way] + p * ta;
                        stove_at[way] = stove_at[way] + met * weight;
                        stove_lit[way] += weight;
                        stove_area[way] += across / max(-dot(d, face_n), 0.05);
                        stove_n[way] = face_n;
                        continue;
                    }
                    if table_sides && hit != 4 {
                        if !table_radii_made { make_table_radii(); }
                        var share: f32[TABLE_WAYS]    = [0.0; TABLE_WAYS];
                        var met:   float3[TABLE_WAYS] = [float3_0; TABLE_WAYS];
                        table_sides_met(sun, b, d, t, 2.0 * GLAZED_HALF / RAYS_X, (o.height + o.rise - GLAZED_LOW - GLAZED_HIGH) / RAYS_Y,
                                        share, met);
                        let ta = thrown_albedo(TABLE_ALBEDO, sun.bounce_gain);
                        var met_all: f32 = 0.0;
                        for w in TABLE_WAYS {
                            guard share[w] > 0.0 else { continue; }
                            let pw = p * share[w];
                            let tb = TABLE_SIDE_BIN0 + w;
                            let weight = pw.x + pw.y + pw.z;
                            power[tb] = power[tb] + pw * ta;
                            where[tb] = where[tb] + met[w] * (weight / share[w]);
                            lit[tb] += weight;
                            let way = (w as f32 / 8.0) * TAU - PI;
                            normal[tb] = if w == TABLE_WAYS - 1 { float3 { 0.0, 0.0, 1.0 } } else { float3 { cos(way), sin(way), 0.0 } };
                            albedo[tb] = ta;
                            met_all += share[w];
                        }
                        p = p * (1.0 - met_all);
                    }
                    at = b + d * t;
                    if hit == 0 {
                        let bx = clamp((at.x / BIN) as i64, 0, FLOOR_BINS_X - 1);
                        let by = clamp((at.y / BIN) as i64, 0, FLOOR_BINS_Y - 1);
                        bin = by * FLOOR_BINS_X + bx;
                        n = float3 { 0.0, 0.0, 1.0 };
                        a = floor_albedo(float2 { sun.table.x, sun.table.y }, at, float2 { 1e-4, 1e-4 });
                        cell = FLOOR_C0 + plane_cell(at.y, face, FLOOR_NY) * FLOOR_NX + plane_cell(at.x, room_x, FLOOR_NX);
                    } else if hit == 1 {
                        let bx = clamp((at.x / BIN) as i64, 0, FLOOR_BINS_X - 1);
                        let bh = clamp((at.z / BIN) as i64, 0, WALL_BINS_H - 1);
                        bin = 1008 + bh * FLOOR_BINS_X + bx;
                        n = float3 { 0.0, 1.0, 0.0 };
                        a = wall_albedo(room_shell::HALL_WALL, at.x, at.z);
                        cell = HALL_C0 + plane_cell(at.z, s.ceiling, WALL_NH) * FLOOR_NX + plane_cell(at.x, room_x, FLOOR_NX);
                    } else if hit < 4 {
                        let by = clamp((at.y / BIN) as i64, 0, FLOOR_BINS_Y - 1);
                        let bh = clamp((at.z / BIN) as i64, 0, WALL_BINS_H - 1);
                        bin = 1008 + 576 + (hit - 2) * 448 + bh * FLOOR_BINS_Y + by;
                        n = float3 { if hit == 2 { 1.0 } else { -1.0 }, 0.0, 0.0 };
                        a = wall_albedo(if hit == 2 { room_shell::STOVE_WALL } else { room_shell::FAR_WALL }, at.y, at.z);
                        cell = (if hit == 2 { STOVE_C0 } else { FAR_C0 }) + plane_cell(at.z, s.ceiling, WALL_NH) * FLOOR_NY
                               + plane_cell(at.y, face, FLOOR_NY);
                    } else {
                        bin = TABLE_TOP_BIN;
                        n = float3 { 0.0, 0.0, 1.0 };
                        a = TABLE_ALBEDO;
                        cell = TABLE_C;
                    }
                }
                a = thrown_albedo(a, sun.bounce_gain);
                bounce.sun[cell] = bounce.sun[cell] + p * a;
                let weight = p.x + p.y + p.z;
                power[bin] = power[bin] + p * a;
                where[bin] = where[bin] + at * weight;
                lit[bin] += weight;
                normal[bin] = n;
                albedo[bin] = a;
            }
        }
    }
    for w in STOVE_WAYS {
        let at = if stove_lit[w] > 0.0 { stove_at[w] / stove_lit[w] + stove_n[w] * STOVE_OUT } else { float3_0 };
        bounce.cells[STOVE_FACE_C0 + w] = Cell { at, stove_n[w], stove_albedo(), stove_area[w], -1 };
    }
    var count = 0;
    for b in BINS {
        guard lit[b] > 0.0 else { continue; }
        // Its colour taken part of the way to grey, as an eye or a photograph balances a
        // room's light: the amber sun off orange oak alone turns the ceiling peach.
        let c = power[b];
        let grey = 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z;
        let balanced = c + (float3 { grey, grey, grey } - c) * bounce_grey;
        out[count] = Patch { where[b] / lit[b], normal[b], albedo[b], balanced };
        count++;
    }
    return count;
}

// The sun on the board, for the camera's board meter (render3d::board_light): points
// over a disc of radius r round the board's middle on the table's top (the plan's metres),
// BOARD_POINTS across, each traced toward the sun to the inner glass, where the bake's ray
// nearest its crossing says what the casements' members (or the glazing) and the tree outside
// let through, and the lace before the niche what it lets; their mean times the sun's light
// on the level top and the table's thrown albedo: what bounce.sun[TABLE_C] holds a square
// metre, as sun_patches fills it, were the whole top lit so.
let BOARD_POINTS = 9;
fn board_sun(sun: Sun, tree: const f32[:], r: f32) -> float3 {
    if lace_described { make_lace_slopes(); }
    let d = float3_0 - sun.toward;
    guard d.y < -0.02 && d.z < -0.02 else { return float3_0; }
    let wins = windows();
    let face = wall_face();
    let gy = glass_y();
    let lace_y = face - room_shell::LACE_OFF;
    var boxes = room_shell::casement_members(wins[0]);
    var sum: f32 = 0.0;
    var count = 0;
    for b in BOARD_POINTS {
        for a in BOARD_POINTS {
            let u = (a + 0.5) / BOARD_POINTS * 2.0 - 1.0;
            let v = (b + 0.5) / BOARD_POINTS * 2.0 - 1.0;
            guard u * u + v * v <= 1.0 else { continue; }
            count++;
            let p = float3 { sun.table.x + r * u, sun.table.y + r * v, sun.table.w };
            let at_face = p - d * ((face - p.y) / -d.y);
            let q = p - d * ((gy - p.y) / -d.y);
            for k in 3 {
                let o = wins[k];
                guard in_niche(o, at_face) else { continue; }
                let low = o.sill + GLAZED_LOW;
                let high = o.sill + o.height + o.rise - GLAZED_HIGH;
                let fi = (q.x - (o.mid - GLAZED_HALF)) / (2.0 * GLAZED_HALF / RAYS_X);
                let fj = (q.z - low) / ((high - low) / RAYS_Y);
                guard fi >= 0.0 && fi < RAYS_X && fj >= 0.0 && fj < RAYS_Y else { break; }
                let i = fi as i64;
                let j = fj as i64;
                var lets = tree[(k * RAYS_Y + j) * RAYS_X + i];
                lets *= if members_traced { PANES * members_let(boxes, o, i, j, d) } else { glazing };
                let c = q + d * ((gy - lace_y) / -d.y);
                if in_lace(o, c) { lets *= lace_passes(c.z, d); }
                sum += lets;
                break;
            }
        }
    }
    guard count > 0 else { return float3_0; }
    return sun.light * (-d.z * sum / count) * thrown_albedo(TABLE_ALBEDO, sun.bounce_gain);
}

// The sun of ray (window k, column i, row j), p of it through both panes, that the
// casements' members catch: of its MEMBER_SAMPLES² lines, each met first by a member's face
// gives that face's cell (member_cells) its share, the panes it didn't cross taken back out.
fn member_sun(boxes: room_shell::Member[..room_shell::MEMBERS]&, k: i64, o: room_shell::Opening, i: i64, j: i64, d: float3, p: float3,
              bounce: Bounce&, gain: f32) {
    let low = o.sill + GLAZED_LOW;
    let high = o.sill + o.height + o.rise - GLAZED_HIGH;
    let dx = 2.0 * GLAZED_HALF / RAYS_X;
    let dh = (high - low) / RAYS_Y;
    let x0 = -GLAZED_HALF + i * dx;
    let y0 = low + j * dh;
    let z = -room_shell::WINDOW_GLASS.x;
    let v = float3 { d.x, d.z, -d.y };
    let inv = float3 { 1.0 / v.x, 1.0 / v.y, 1.0 / v.z };
    let kx = v.x / v.z;
    let ky = v.y / v.z;
    var near: i64[..room_shell::MEMBERS] = [];
    for b, n in boxes {
        guard member_casement(o, b) >= 0 else { continue; }
        let ax = kx * (b.lo.z - z);
        let bx = kx * (b.hi.z - z);
        let ay = ky * (b.lo.z - z);
        let by = ky * (b.hi.z - z);
        guard b.lo.x - max(ax, bx) < x0 + dx && b.hi.x - min(ax, bx) > x0 else { continue; }
        guard b.lo.y - max(ay, by) < y0 + dh && b.hi.y - min(ay, by) > y0 else { continue; }
        near.push(n);
    }
    guard near.len > 0 else { return; }
    let samples = MEMBER_SAMPLES;
    let share = p * (1.0 / (samples * samples));
    let a = thrown_albedo(PAINT_ALBEDO, gain);
    let panes = pane_depths(o);
    for sj in samples {
        for si in samples {
            let q = float3 { x0 + (si + 0.5) * (dx / samples), y0 + (sj + 0.5) * (dh / samples), z };
            // The first box along the line from outside: the least entry over all boxes.
            var first: f32 = 1e9;
            var hit = -1;
            var normal = float3_0;
            for n in near {
                let b = boxes[n];
                let t0 = (b.lo - q) * inv;
                let t1 = (b.hi - q) * inv;
                let tx = min(t0.x, t1.x);
                let ty = min(t0.y, t1.y);
                let tz = min(t0.z, t1.z);
                let enter = max(tx, max(ty, tz));
                let leave = min(max(t0.x, t1.x), min(max(t0.y, t1.y), max(t0.z, t1.z)));
                guard enter <= leave && enter < first else { continue; }
                first = enter;
                hit = n;
                normal = if enter == tz { float3 { 0.0, 0.0, -1.0 } } else if enter == ty { float3 { 0.0, 1.0, 0.0 } }
                         else if v.x < 0.0 { float3 { 1.0, 0.0, 0.0 } } else { float3 { -1.0, 0.0, 0.0 } };
            }
            guard hit >= 0 else { continue; }
            let way = member_way(member_casement(o, boxes[hit]), normal);
            guard way >= 0 else { continue; }
            let e = q + v * first;
            let through: f32 = if e.z > panes.x { 1.0 } else if e.z > panes.y { 1.0 / PANE } else { 1.0 / PANES };
            let cell = CASE_C0 + k * MEMBER_CELLS + member_rel(o, way, e);
            bounce.sun[cell] = bounce.sun[cell] + share * (a * through);
        }
    }
}

// The most of the light falling on a surface that the bake throws back off it.
let MOST_THROWN: f32 = 0.85;
// A surface's albedo for the sun's light thrown back off it, so that the sun's patches'
// gain (Sun.bounce_gain, which lifts the dark oak and paper) never has a surface throw back
// more than MOST_THROWN of the light on it: the limewashed reveals, the stone sills and the
// white paint would otherwise throw back three times what falls on them.
fn thrown_albedo(a: float3, gain: f32) -> float3 {
    let most = MOST_THROWN / max(gain, 1e-3);
    return float3 { min(a.x, most), min(a.y, most), min(a.z, most) };
}

// Where probe point p (the plan's metres) lies: -1 in the room, k in niche k's air (over
// its sill, under its head and before its inner glass), -2 inside a wall, past the inner
// glass or behind the hall wall, where no surface reads it and it takes the light of the
// row before it (fill_walled).
fn probe_place(wins: room_shell::Opening[3]&, p: float3) -> i64 {
    guard p.y >= 0.0 else { return -2; }
    guard p.y > wall_face() else { return -1; }
    guard p.y < glass_y() else { return -2; }
    for k in 3 {
        let o = wins[k];
        let x = p.x - o.mid;
        if abs(x) < 0.5 * o.width && p.z > o.sill && p.z < room_shell::head_at(o, x) { return k; }
    }
    return -2;
}

// What a probe gathers: per colour the light as a constant and a direction (the clamped
// cosine's first two bands, a light's 0.25 and 0.5 of it), and, for the walls, floor or
// ceiling a probe stands before (near_faces), their own light: the exact clamped cosine
// sum for their normals, to which settle turns the direction. The two bands alone give a
// wall a quarter of each light along it or behind it, and a floor a quarter of each low
// light across the room: the floor read up to twice the light it gets, a wall's own sun
// patch rang dark round itself, and the corners took what lay behind them.
//
// With nine_harmonics also the second band (q*, rgb each): the sum of each light times its
// direction's xx, yy (less a third), xy, xz, yz; zz is -(xx + yy) (props_band).
//
// lace: the share of ey that is the lace's own light on the window wall behind it
// (lace_on_wall), which the wall reads and the lace's room side must not (lace_wall).
//
// sky_*: the windows' sky straight through the glass (direct_into's), kept out of the cube's
// faces px .. nz for the props' atlas, which the props see through their windows' share
// (prop_occlusion). The windows all lie on the window wall, toward the room's -z, so the sky
// reaches no +z face.
struct Gathered { c: float3, dr: float3, dg: float3, db: float3, ex: float3, ey: float3, ez: float3,
                  px:     float3, nx: float3, py: float3, ny: float3, pz: float3, nz: float3, lace: float3,
                  sky_px: float3 = float3_0, sky_nx: float3 = float3_0, sky_py: float3 = float3_0, sky_ny: float3 = float3_0,
                  sky_nz: float3 = float3_0 }
let GATHERED = 42;            // its floats in the half grid: c, dr, dg, db as the atlas's, ex, ey, ez, the 6 cube faces, lace

// How far before a plane the probes that its surface reads stand (0.15 m, and 0.25 m under
// the ceiling and before the hall wall), and no others.
let NEAR_PLANE: f32 = 0.35;
// With sill_settle (the tuner's --light physical) the window wall's reaches WALL_NEAR: the
// sills' fronts stand 8 cm out of the wall, so they read the row 0.45 m before it too, which
// held the sky's lobe from behind them (its blue below zero: a yellow band). WALL_NEAR takes
// in the half grid's row 0.75 m before the wall, which that row's light is made from.
var sill_settle = false;
let WALL_NEAR: f32 = 0.8;

// The normals (the plan's, each axis -1, 1 or 0 for none) of the room's planes that probe
// point p stands before: the end walls, the window wall's face, the hall wall, the floor
// and the ceiling. A niche's probes take none.
fn near_faces(p: float3) -> float3 {
    let s = room_shell::LIBRARY;
    let face = wall_face();
    guard p.y <= face else { return if niche_faces { float3 { 0.0, -1.0, 0.0 } } else { float3_0 }; }
    let x_end = s.walls[room_shell::FAR_WALL].a.x;
    let x: f32 = if p.x < NEAR_PLANE { 1.0 } else if p.x > x_end - NEAR_PLANE { -1.0 } else { 0.0 };
    let y: f32 = if p.y > face - (if sill_settle { WALL_NEAR } else { NEAR_PLANE }) { -1.0 } else if p.y < NEAR_PLANE { 1.0 } else { 0.0 };
    let z: f32 = if p.z < NEAR_PLANE { 1.0 } else if p.z > s.ceiling - NEAR_PLANE { -1.0 } else { 0.0 };
    return float3 { x, y, z };
}

// A light w (per colour) from direction d (the plan's, from the probe toward it, as long as
// the direction it is taken in) into g; f: near_faces.
fn take(g: Gathered&, f: float3, w: float3, d: float3, sky: bool = false) {
    let dir = to_room(d);
    g.c = g.c + w * 0.25;
    g.dr = g.dr + dir * (0.5 * w.x);
    g.dg = g.dg + dir * (0.5 * w.y);
    g.db = g.db + dir * (0.5 * w.z);
    if f.x != 0.0 { g.ex = g.ex + w * max(d.x * f.x, 0.0); }
    if f.y != 0.0 { g.ey = g.ey + w * max(d.y * f.y, 0.0); }
    if f.z != 0.0 { g.ez = g.ez + w * max(d.z * f.z, 0.0); }
    if nine_harmonics && sky {
        if dir.x > 0.0 { g.sky_px = g.sky_px + w * dir.x; } else { g.sky_nx = g.sky_nx + w * (-dir.x); }
        if dir.y > 0.0 { g.sky_py = g.sky_py + w * dir.y; } else { g.sky_ny = g.sky_ny + w * (-dir.y); }
        g.sky_nz = g.sky_nz + w * max(-dir.z, 0.0);
    } else if nine_harmonics {
        if dir.x > 0.0 { g.px = g.px + w * dir.x; } else { g.nx = g.nx + w * (-dir.x); }
        if dir.y > 0.0 { g.py = g.py + w * dir.y; } else { g.ny = g.ny + w * (-dir.y); }
        if dir.z > 0.0 { g.pz = g.pz + w * dir.z; } else { g.nz = g.nz + w * (-dir.z); }
    }
}

// Probe (iz, x: the atlas's column) of the props' atlas from g: the 6 axis-aligned
// irradiance faces (+x, -x, +y, -y, +z, -z in the room's frame; Valve's ambient cube) of the
// bounce, then from the 21st float the sky's +x, -x, +y and -z.
fn put_props(props: f32[:], iz: i64, x: i64, g: Gathered&) {
    let all: float3[10] = [g.px, g.nx, g.py, g.ny + g.sky_ny, g.pz, g.nz, g.sky_px, g.sky_nx, g.sky_py, g.sky_nz];
    for k in 10 {
        for ch in 3 {
            let f = if k < 6 { 3 * k + ch } else { 20 + 3 * (k - 6) + ch };
            props[4 * ((f / 4 * NZ + iz) * ATLAS_W + x) + f % 4] = if ch == 0 { all[k].x } else if ch == 1 { all[k].y } else { all[k].z };
        }
    }
}

// The direction turned along each near face's normal so that the constant and the
// direction give that face exactly its own light; the faces are square to each other, so
// each turn leaves the others' light as it is, and every other normal as the bands give it.
fn settle(g: Gathered&, f: float3) {
    for a in 3 {
        let s = if a == 0 { f.x } else if a == 1 { f.y } else { f.z };
        guard s != 0.0 else { continue; }
        let e = if a == 0 { g.ex } else if a == 1 { g.ey } else { g.ez };
        let n = to_room(if a == 0 { float3 { s, 0.0, 0.0 } } else if a == 1 { float3 { 0.0, s, 0.0 } } else { float3 { 0.0, 0.0, s } });
        g.dr = g.dr + n * (e.x - g.c.x - dot(g.dr, n));
        g.dg = g.dg + n * (e.y - g.c.y - dot(g.dg, n));
        g.db = g.db + n * (e.z - g.c.z - dot(g.db, n));
    }
}

// A direction of the plan in the room's frame: x along u is the plan's -x, z along v its -y.
fn to_room(d: float3) -> float3 { float3 { -d.x, d.z, -d.y } }

// The light straight from the windows' sky and the sun's patches at p (probe place kp, near
// faces f) into g: the sky seen through the niche's outline at the wall's face and past the
// lace, each patch a small lambertian light facing its normal (bake's).
fn direct_into(sun: Sun, patches: Patch[BINS]&, count: i64, patch_niche: i64[BINS]&, patch_sides: u64[BINS]&, sky_at: float3[120]&, sky_area: f32[120]&,
               sky_window: i64[120]&, sky_ij: i64[120]&, sky_n: i64, wins: room_shell::Opening[3]&, p: float3, kp: i64, f: float3,
               g: Gathered&, sky: bool = true) {
    let face = wall_face();
    let lace_y = face - room_shell::LACE_OFF;
    let sky_scale = glazing / PI;
    let inv_pi2 = sun.bounce_gain / (PI * PI);
    let near2: f32 = gather_near;
    // The pieces that may hide each window's glazing from p: those in the box round p and it.
    var shaded: u64[3] = [0; 3];
    let p_sides = sides_of(p);
    for k in 3 {
        let o = wins[k];
        let gy = glass_y();
        shaded[k] = probe_pieces & pieces_near(float3 { min(p.x, o.mid - GLAZED_HALF), min(p.y, gy), min(p.z, o.sill) },
                                               float3 { max(p.x, o.mid + GLAZED_HALF), max(p.y, gy), max(p.z, o.sill + o.height + o.rise) });
    }
    for si in (if sky { sky_n } else { 0 }) {
        let s = sky_at[si];
        let v = s - p;
        guard v.y > 1e-3 else { continue; }
        let o = wins[sky_window[si]];
        guard kp < 0 || sky_window[si] == kp else { continue; }
        var lets: f32 = 1.0;
        if p.y <= face + 1e-4 {
            let t = max(face - p.y, 0.0) / v.y;
            guard in_niche(o, p + v * t) && past_shutters(o, p, v) else { continue; }
            let c = p + v * ((lace_y - p.y) / v.y);
            if p.y < lace_y && in_lace(o, c) { lets = lace_passes(c.z, v); }
        }
        guard !under_table(sun.table, p, s) && !(shaded[sky_window[si]] != 0 && furniture_between(p, s, shaded[sky_window[si]])) else { continue; }
        lets = lets * legs_let(sun.table, p, s) * sky_through(sky_ij[si] % SKY_X, sky_ij[si] / SKY_X, v);
        let r2 = max(dot(v, v), near2);
        let r = sqrt(r2);
        take(g, f, window_sky(sun, sky_window[si], sky_ij[si] % SKY_X, sky_ij[si] / SKY_X, v) * (sky_scale * lets * sky_area[si] * (v.y / r) / r2), v / r, true);
    }
    for pi in count {
        let pt .= patches[pi];
        let v = pt.at - p;
        let r2 = max(dot(v, v), near2);
        let r = sqrt(r2);
        let off = -dot(pt.normal, v);
        guard off > 0.0 else { continue; }
        let facing = off / r;
        let lets = seen_through(sun.table, wins, p, kp, pt.at, patch_niche[pi], probe_pieces & furniture_may(p_sides, patch_sides[pi]));
        guard lets > 0.0 else { continue; }
        take(g, f, pt.power * (lets * facing * inv_pi2 / r2), v / r);
    }
}

// With faces_at_wall (the tuner's --light physical) a probe before a wall, the floor or the
// ceiling (near_faces) holds that face's own light (ex, ey, ez, which settle turns its
// direction to) as it falls on the face, not 0.15 m before it, where more of the room shows:
// the light at the panelling's face was 0.87 of the light at its probe (task 122).
var faces_at_wall = false;
// f with only its axis a kept.
fn axis_only(f: float3, a: i64) -> float3 {
    if a == 0 { float3 { f.x, 0.0, 0.0 } } else if a == 1 { float3 { 0.0, f.y, 0.0 } } else { float3 { 0.0, 0.0, f.z } }
}
// Whether a face point (face_point's) lies on a face, not in a niche's opening on the window
// wall, where a probe's own place serves its neighbours better.
fn on_face(wins: room_shell::Opening[3]&, q: float3) -> bool {
    guard abs(q.y - wall_face()) < 0.05 else { return true; }
    for k in 3 { if in_niche(wins[k], float3 { q.x, wall_face(), q.z }) { return false; } }
    return true;
}
// The point of the face p stands before along the one axis of fa (near_faces' sign: the
// face's normal), a centimetre out of it: the end walls, the window wall's face, the hall
// wall or its bookcases' fronts, the floor, the ceiling.
fn face_point(p: float3, fa: float3) -> float3 {
    let s = room_shell::LIBRARY;
    let out: f32 = 0.01;
    if fa.x > 0.0 { return float3 { out, p.y, p.z }; }
    if fa.x < 0.0 { return float3 { s.walls[room_shell::FAR_WALL].a.x - out, p.y, p.z }; }
    if fa.y < 0.0 { return float3 { p.x, wall_face() - out, p.z }; }
    if fa.y > 0.0 { return float3 { p.x, case_depth(p.x, p.z) + out, p.z }; }
    if fa.z > 0.0 { return float3 { p.x, p.y, out }; }
    return float3 { p.x, p.y, s.ceiling - out };
}

// The bake: every probe's light into `atlas` (ATLAS_FLOATS, the layout above), light over
// pi as the shaders' harmonics are. `patches` and `count` from sun_patches; the bounced
// light from bounce.half (gather_half), spread over the whole grid. A probe in a niche sees
// only its own window and the room through the niche's outline; one inside a wall takes
// its neighbour's light (fill_walled). lace_wall: LACE_WALL_FLOATS, the lace's part of each
// probe's light toward the room.
fn bake(sun: Sun, patches: Patch[BINS]&, count: i64, bounce: Bounce&, atlas: f32[:], props: f32[:], lace_wall: f32[:]) {
    assert(atlas.len == ATLAS_FLOATS);
    assert(props.len == PROPS_FLOATS);
    assert(lace_wall.len == LACE_WALL_FLOATS);
    for i in LACE_WALL_FLOATS { lace_wall[i] = 0.0; }
    let face = wall_face();
    let gy = glass_y();
    let lace_y = face - room_shell::LACE_OFF;
    let x0 = room_shell::LIBRARY.walls[room_shell::FAR_WALL].a.x;
    var wins = windows();
    // The sky's samples: on each window's glazing, each its share of the glass's area.
    var sky_at:     float3[120] = [float3_0; 120];
    var sky_area:   f32[120]    = [0.0; 120];
    var sky_window: i64[120]    = [0; 120];
    var sky_ij:     i64[120]    = [0; 120];
    var sky_n = 0;
    for k in 3 {
        let o = wins[k];
        let low = o.sill + GLAZED_LOW;
        let high = o.sill + o.height + o.rise - GLAZED_HIGH;
        for j in SKY_Y {
            for i in SKY_X {
                let x = o.mid - GLAZED_HALF + (i + 0.5) * (2.0 * GLAZED_HALF / SKY_X);
                let h = low + (j + 0.5) * ((high - low) / SKY_Y);
                guard h < room_shell::head_at(o, x - o.mid) else { continue; }
                sky_at[sky_n] = float3 { x, gy, h };
                sky_area[sky_n] = (2.0 * GLAZED_HALF / SKY_X) * ((high - low) / SKY_Y);
                sky_window[sky_n] = k;
                sky_ij[sky_n] = j * SKY_X + i;
                sky_n++;
            }
        }
    }
    let sky_scale = glazing / PI;
    if members_traced && !sky_lets_made { make_sky_lets(); }
    let inv_pi2 = sun.bounce_gain / (PI * PI);
    // The probes' near limit, so a patch's light doesn't spike at the probes beside it:
    // about a bin's size.
    let near2: f32 = gather_near;
    // The niche each patch lies in (-1 the room): a sill's or a reveal's light leaves its
    // niche only through the niche's outline.
    var patch_niche: i64[BINS] = [-1; BINS];
    var patch_sides: u64[BINS] = [0; BINS];
    for pi in count {
        patch_niche[pi] = niche_of(patches[pi].at + patches[pi].normal * 0.01);
        patch_sides[pi] = sides_of(patches[pi].at);
    }
    for ih in NH {
        for iz in NZ {
            for ix in NX {
                let grid = float3 { x0 - INSET - ix * CELL, PLAN_Y0 - iz * CELL, INSET + ih * CELL };
                let kp = probe_place(wins, grid);
                guard kp > -2 else { continue; }
                let f = near_faces(grid);
                // Its light where it stands, or at the face of a piece of furniture it lies in.
                let p = out_of_furniture(grid);
                // The bounced light, gathered on the half grid; a niche's own probes (the half
                // grid has none in the niches) gather it themselves with niche_faces.
                let hp = half_probe(bounce.half, ix, iz, ih);
                var got = if niche_faces && kp >= 0 { gather_cells(sun, bounce, wins, p, kp, f) } else { Gathered {
                    float3 { hp[0], hp[4], hp[8] }, float3 { hp[1], hp[2], hp[3] }, float3 { hp[5], hp[6], hp[7] },
                    float3 { hp[9], hp[10], hp[11] }, float3 { hp[12], hp[13], hp[14] }, float3 { hp[15], hp[16], hp[17] },
                    float3 { hp[18], hp[19], hp[20] }, float3 { hp[21], hp[22], hp[23] }, float3 { hp[24], hp[25], hp[26] },
                    float3 { hp[27], hp[28], hp[29] }, float3 { hp[30], hp[31], hp[32] }, float3 { hp[33], hp[34], hp[35] },
                    float3 { hp[36], hp[37], hp[38] }, float3 { hp[39], hp[40], hp[41] } } };
                // The light straight from the windows' sky and the sun's patches; with
                // faces_at_wall each near face's own term from its face (face_point), the
                // bounced light's already so from the half grid.
                let cells_e:    float3[3] = [got.ex, got.ey, got.ez];
                let half_faces: float3[6] = [got.px, got.nx, got.py, got.ny, got.pz, got.nz];
                direct_into(sun, patches, count, patch_niche, patch_sides, sky_at, sky_area, sky_window, sky_ij, sky_n, wins, p, kp, f, got);
                // By the sitting group the props' faces take the sun's patches and the windows' sky
                // past its seats' discs and legs, as the half grid's cells (gather_half): the props
                // hide them themselves (prop_occlusion). The room's terms keep them.
                if nine_harmonics && near_suite(p) {
                    var open = Gathered { float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0,
                                          float3_0, float3_0, float3_0, float3_0, float3_0 };
                    let kept = suite_discs_off();
                    direct_into(sun, patches, count, patch_niche, patch_sides, sky_at, sky_area, sky_window, sky_ij, sky_n, wins, p, kp, f, open);
                    suite_discs_on(kept);
                    got.px = half_faces[0] + open.px;
                    got.nx = half_faces[1] + open.nx;
                    got.py = half_faces[2] + open.py;
                    got.ny = half_faces[3] + open.ny;
                    got.pz = half_faces[4] + open.pz;
                    got.nz = half_faces[5] + open.nz;
                    got.sky_px = open.sky_px;
                    got.sky_nx = open.sky_nx;
                    got.sky_py = open.sky_py;
                    got.sky_ny = open.sky_ny;
                    got.sky_nz = open.sky_nz;
                }
                if faces_at_wall && kp == -1 {
                    for a in 3 {
                        let fa = axis_only(f, a);
                        guard fa.x + fa.y + fa.z != 0.0 && on_face(wins, face_point(p, fa)) else { continue; }
                        var at_face = Gathered { float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0,
                                                 float3_0, float3_0, float3_0, float3_0, float3_0 };
                        direct_into(sun, patches, count, patch_niche, patch_sides, sky_at, sky_area, sky_window, sky_ij, sky_n, wins, face_point(p, fa), kp, fa,
                                    at_face);
                        if a == 0 { got.ex = cells_e[0] + at_face.ex; }
                        if a == 1 { got.ey = cells_e[1] + at_face.ey; }
                        if a == 2 { got.ez = cells_e[2] + at_face.ez; }
                    }
                }
                let x = ih * NX + ix;
                if nine_harmonics { put_props(props, iz, x, got); }
                settle(got, f);
                if f.y < 0.0 {
                    let w = 4 * (iz * ATLAS_W + ih * NX + ix);
                    lace_wall[w] = got.lace.x;
                    lace_wall[w + 1] = got.lace.y;
                    lace_wall[w + 2] = got.lace.z;
                }
                let c = got.c;
                let dr = got.dr;
                let dg = got.dg;
                let db = got.db;
                let a = 4 * (iz * ATLAS_W + x);
                let g = 4 * ((NZ + iz) * ATLAS_W + x);
                let b = 4 * ((2 * NZ + iz) * ATLAS_W + x);
                atlas[a] = c.x;
                atlas[a + 1] = dr.x;
                atlas[a + 2] = dr.y;
                atlas[a + 3] = dr.z;
                atlas[g] = c.y;
                atlas[g + 1] = dg.x;
                atlas[g + 2] = dg.y;
                atlas[g + 3] = dg.z;
                atlas[b] = c.z;
                atlas[b + 1] = db.x;
                atlas[b + 2] = db.y;
                atlas[b + 3] = db.z;
            }
        }
    }
    fill_walled(wins, atlas, 3);
    fill_walled(wins, lace_wall, 1);
    if nine_harmonics { fill_walled(wins, props, PROPS_BLOCKS); }
}

// The probes inside a wall, past the glass or behind the hall wall (probe_place) take the
// light of the nearest probe toward the room along z, so the surfaces beside them (the
// window wall's corners, the floor and the ceiling along it, the hall wall) don't read
// light seen through the wall. `blocks`: the atlas's blocks of NZ rows (3, or PROPS_BLOCKS).
fn fill_walled(wins: room_shell::Opening[3]&, atlas: f32[:], blocks: i64) {
    let x0 = room_shell::LIBRARY.walls[room_shell::FAR_WALL].a.x;
    for ih in NH {
        for iz in NZ {
            for ix in NX {
                let p = float3 { x0 - INSET - ix * CELL, PLAN_Y0 - iz * CELL, INSET + ih * CELL };
                guard probe_place(wins, p) == -2 else { continue; }
                let step = if iz < NZ / 2 { 1 } else { -1 };
                var from = iz + step;
                while from > 0 && from < NZ - 1 &&
                      probe_place(wins, float3 { p.x, PLAN_Y0 - from * CELL, p.z }) == -2 { from += step; }
                var from_h = ih;
                if niche_light {
                    let up = niche_above_below(wins, p, ix, ih);
                    if up.x >= 0 {
                        from = up.x as i64;
                        from_h = up.y as i64;
                    }
                }
                let x = ih * NX + ix;
                for c in blocks {
                    let to = 4 * ((c * NZ + iz) * ATLAS_W + x);
                    let at = 4 * ((c * NZ + from) * ATLAS_W + from_h * NX + ix);
                    for f in 4 { atlas[to + f] = atlas[at + f]; }
                }
            }
        }
    }
}

// For a walled probe p (whole grid column ix, height ih) in a niche's column, just under its
// sill or over its head, or past its inner glass: the niche's probe beside it in height (its row
// iz and its height ih), which the sill, the bottom rail and the head read beside it; -1
// elsewhere.
fn niche_above_below(wins: room_shell::Opening[3]&, p: float3, ix: i64, ih: i64) -> int2 {
    guard p.y > wall_face() else { return int2 { -1, -1 }; }
    let x0 = room_shell::LIBRARY.walls[room_shell::FAR_WALL].a.x;
    var row = -1;
    for iz in NZ {
        let y = PLAN_Y0 - iz * CELL;
        if y > wall_face() && y < glass_y() { row = iz; }
    }
    guard row >= 0 else { return int2 { -1, -1 }; }
    // The niche's probe at the same height (past the glass) or the next one up or down alone:
    // those further below a sill read on to the floor and the wainscot beside the wall, which
    // the niche's light doesn't reach (a halo on the floor, task 122, 2026-11-27).
    for dist in 2 {
        for sign in [-1, 1] {
            let h = ih + sign * dist;
            guard h >= 0 && h < NH else { continue; }
            if probe_place(wins, float3 { x0 - INSET - ix * CELL, PLAN_Y0 - row * CELL, INSET + h * CELL }) >= 0 { return int2 { row as i32, h as i32 }; }
        }
    }
    return int2 { -1, -1 };
}

// The bounces. The room's surfaces as cells, about half a metre a side on the floor, the
// ceiling and the four walls (a door's leaf, a bookcase's front, the paper, the wainscot
// and the cornice each by its share of the cell), a fifth of a metre in the niches (their
// sills, reveals and heads), with niche_light the casements' members (member_cells) and the
// sills' noses, the table's top one more, and the lace before each niche in four bands a
// panel, a source only. The probes read the bounced light at 0.3 m and half
// a step out, so finer cells would change nothing they show and cost the square.
let FLOOR_NX = 18;
let FLOOR_NY = 14;
let WALL_NH = 8;
let NICHE_ACROSS = 6;
let NICHE_DEEP = 2;
let REVEAL_UP = 10;
let NICHE_CELLS = 64;      // the sill 6 × 2, the two reveals 10 × 2 each, the head 6 × 2
let LACE_BANDS = 4;
let FLOOR_C0 = 0;
let CEIL_C0 = 252;         // FLOOR_NX × FLOOR_NY
let WIN_C0 = 504;
let HALL_C0 = 648;         // + FLOOR_NX × WALL_NH
let STOVE_C0 = 792;
let FAR_C0 = 904;          // + FLOOR_NY × WALL_NH
let NICHE_C0 = 1016;
let CASE_ACROSS = 2;
let CASE_UP = 5;
let MEMBER_WAYS = 9;
let MEMBER_CELLS = 90;     // CASE_UP × CASE_ACROSS × MEMBER_WAYS
let CASE_C0 = 1208;        // + 3 × NICHE_CELLS: the casements' members (niche_light), MEMBER_CELLS a window
let NOSE_C0 = 1478;        // + 3 × MEMBER_CELLS: the sills' noses (niche_light)
let TABLE_C = 1481;        // + 3
let STOVE_FACE_C0 = 1482;  // + 1: the stove's faces the sun lights, a cell a way (sun_patches)
let LACE_C0 = 1491;        // + STOVE_WAYS
let CELLS = 1515;          // + 3 windows × 2 panels × LACE_BANDS
// How many times the room throws its light on after the first: one, as two and three
// change no patch by more than a level (build/notes/panels-shade/) and cost the bake's time.
let BOUNCES = 1;
// Of the light the lace stops, the share it throws on into the room, diffusely: its thread
// is near white (0.8), and about half of what it scatters goes forward.
let LACE_SCATTER: f32 = 0.4;
// The probes' grid at half its density (every other probe each way), where the bounced
// light is gathered before it is spread over the whole grid.
let HALF_X = 16;           // every other probe and the last, the stove's end's own row
let HALF_Z = 13;
let HALF_H = 7;
let HALF_FLOATS = 61152;   // HALF_X × HALF_Z × HALF_H × GATHERED

// The whole grid's x index of the half grid's column ix.
fn half_column(ix: i64) -> i64 { if ix == HALF_X - 1 { NX - 1 } else { 2 * ix } }

// A cell: its middle (the plan's metres), its normal, its albedo, its area (0 a hole, the
// windows' openings), and the niche it lies in (-1 the room).
struct Cell { at: float3, normal: float3, albedo: float3, area: f32, niche: i64 }

// The bounces' buffers, fixed: the cells (made once, and again when the shutters are
// switched), the sun's light thrown back off each
// (from sun_patches: what each cell's rays bring, its albedo in), the light leaving each in
// this bounce and what it gathers for the next (over pi), the share of the room each cell
// sees (its form factors' sum, capped at 1), what the probes gather (the light leaving
// each cell but the sun's first, which the patches carry), and the half grid's probes.
struct Bounce {
    cells:         Cell[CELLS],
    made:          bool,
    made_shutters: bool,
    made_hang:     f32,
    made_niche:    bool,
    sun:           float3[CELLS],
    leaves:        float3[CELLS],
    gather:        float3[CELLS],
    seen:          float3[CELLS],
    norm:          f32[CELLS],
    sides:         u64[CELLS],
    half:          f32[HALF_FLOATS],
}

// Cell k of n along a plane `size` long that point x lies in.
fn plane_cell(x: f32, size: f32, n: i64) -> i64 { clamp((x / size * n) as i64, 0, n - 1) }

// The cells in niche k (window o) at a point of its sill, a reveal (side 0 its left, 1 its
// right), and the lace panel before it at its plane.
fn sill_cell(k: i64, o: room_shell::Opening, at: float3) -> i64 {
    let i = plane_cell(at.x - (o.mid - 0.5 * o.width), o.width, NICHE_ACROSS);
    let j = plane_cell(at.y - wall_face(), glass_y() - wall_face(), NICHE_DEEP);
    NICHE_C0 + k * NICHE_CELLS + i * NICHE_DEEP + j
}
fn reveal_cell(k: i64, o: room_shell::Opening, at: float3, side: i64) -> i64 {
    let up = plane_cell(at.z - o.sill, reveal_top(o) - o.sill, REVEAL_UP);
    let j = plane_cell(at.y - wall_face(), glass_y() - wall_face(), NICHE_DEEP);
    NICHE_C0 + k * NICHE_CELLS + 12 + side * 20 + up * NICHE_DEEP + j
}
fn lace_cell(k: i64, o: room_shell::Opening, at: float3) -> i64 {
    let side = if at.x > o.mid { 1 } else { 0 };
    let band = plane_cell(at.z - room_shell::LACE_HEM, room_shell::LACE_TOP - room_shell::LACE_HEM, LACE_BANDS);
    LACE_C0 + (k * 2 + side) * LACE_BANDS + band
}
fn reveal_top(o: room_shell::Opening) -> f32 { room_shell::head_at(o, 0.5 * o.width) }

// A wall's cell, along from a0 for `wide` and up from h0 for `high`, from 5 × 5 points of
// it: its middle, albedo and area those that aren't a window's opening make.
fn wall_cell(wall: i64, a0: f32, h0: f32, wide: f32, high: f32) -> Cell {
    let s = room_shell::LIBRARY;
    let wins = windows();
    let face = wall_face();
    let x_end = s.walls[room_shell::FAR_WALL].a.x;
    let cornice = s.ceiling - room_shell::CORNICE_DROP;
    var at = float3_0;
    var albedo = float3_0;
    var count = 0;
    for j in 5 {
        for i in 5 {
            let a = a0 + (i + 0.5) * wide / 5.0;
            let h = h0 + (j + 0.5) * high / 5.0;
            var q = float3_0;
            var c = float3_0;
            if wall == room_shell::WINDOW_WALL {
                q = float3 { a, face, h };
                var hole = false;
                for k in 3 { if in_niche(wins[k], q) { hole = true; } }
                guard !hole else { continue; }
                c = if h < room_shell::WAINSCOT_TOP { OAK_ALBEDO } else { paper_base };
            } else if wall == room_shell::HALL_WALL {
                q = float3 { a, case_depth(a, h), h };
                c = wall_albedo(wall, a, h);
            } else {
                q = float3 { if wall == room_shell::STOVE_WALL { 0.0 } else { x_end }, a, h };
                c = wall_albedo(wall, a, h);
            }
            if h > cornice { c = ceiling_base; }
            at = at + q;
            albedo = albedo + c;
            count++;
        }
    }
    let normal = if wall == room_shell::WINDOW_WALL { float3 { 0.0, -1.0, 0.0 } }
                 else if wall == room_shell::HALL_WALL { float3 { 0.0, 1.0, 0.0 } }
                 else if wall == room_shell::STOVE_WALL { float3 { 1.0, 0.0, 0.0 } }
                 else { float3 { -1.0, 0.0, 0.0 } };
    guard count > 0 else { return Cell { float3 { a0, face, h0 }, normal, float3_0, 0.0, -1 }; }
    return Cell { at / count, normal, albedo / count, wide * high * count / 25.0, -1 };
}

// The cells, made once.
fn make_cells(bounce: Bounce&) {
    let s = room_shell::LIBRARY;
    let wins = windows();
    let face = wall_face();
    let depth = glass_y() - face;
    let x_end = s.walls[room_shell::FAR_WALL].a.x;
    let fw = x_end / FLOOR_NX;
    let fd = face / FLOOR_NY;
    let wh = s.ceiling / WALL_NH;
    let up = float3 { 0.0, 0.0, 1.0 };
    let down = float3 { 0.0, 0.0, -1.0 };
    for j in FLOOR_NY {
        for i in FLOOR_NX {
            let at = float3 { (i + 0.5) * fw, (j + 0.5) * fd, 0.0 };
            bounce.cells[FLOOR_C0 + j * FLOOR_NX + i] = Cell { at, up, floor_base, fw * fd, -1 };
            bounce.cells[CEIL_C0 + j * FLOOR_NX + i] = Cell { float3 { at.x, at.y, s.ceiling }, down, ceiling_base, fw * fd, -1 };
        }
    }
    for k in WALL_NH {
        for i in FLOOR_NX {
            bounce.cells[WIN_C0 + k * FLOOR_NX + i] = wall_cell(room_shell::WINDOW_WALL, i * fw, k * wh, fw, wh);
            bounce.cells[HALL_C0 + k * FLOOR_NX + i] = wall_cell(room_shell::HALL_WALL, i * fw, k * wh, fw, wh);
        }
        for i in FLOOR_NY {
            bounce.cells[STOVE_C0 + k * FLOOR_NY + i] = wall_cell(room_shell::STOVE_WALL, i * fd, k * wh, fd, wh);
            bounce.cells[FAR_C0 + k * FLOOR_NY + i] = wall_cell(room_shell::FAR_WALL, i * fd, k * wh, fd, wh);
        }
    }
    for k in 3 {
        let o = wins[k];
        let base = NICHE_C0 + k * NICHE_CELLS;
        let x0 = o.mid - 0.5 * o.width;
        let across = o.width / NICHE_ACROSS;
        let deep = depth / NICHE_DEEP;
        let rise = (reveal_top(o) - o.sill) / REVEAL_UP;
        for i in NICHE_ACROSS {
            for j in NICHE_DEEP {
                let x = x0 + (i + 0.5) * across;
                let y = face + (j + 0.5) * deep;
                bounce.cells[base + i * NICHE_DEEP + j] = Cell { float3 { x, y, o.sill }, up, STONE_ALBEDO, across * deep, k };
                bounce.cells[base + 52 + i * NICHE_DEEP + j] =
                    Cell { float3 { x, y, room_shell::head_at(o, x - o.mid) }, down, PLASTER_ALBEDO, across * deep, k };
            }
        }
        // The reveals, or the shutters' faces folded before them.
        for side in 2 {
            let n = float3 { if side == 0 { 1.0 } else { -1.0 }, 0.0, 0.0 };
            for u in REVEAL_UP {
                for j in NICHE_DEEP {
                    let y = face + (j + 0.5) * deep;
                    let shut = room_shell::shutters_on && y - face < room_shell::SHUTTER_TO;
                    let half = if shut { open_half(o) } else { 0.5 * o.width };
                    let x = if side == 0 { o.mid - half } else { o.mid + half };
                    let at = float3 { x, y, o.sill + (u + 0.5) * rise };
                    bounce.cells[base + 12 + side * 20 + u * NICHE_DEEP + j] =
                        Cell { at, n, if shut { PAINT_ALBEDO } else { PLASTER_ALBEDO }, rise * deep, k };
                }
            }
        }
        // The casements' members by the way their faces look (niche_light; none without), and
        // the sill's nose in the room, its top.
        if niche_light && !member_cells_made { make_member_cells(); }
        for r in MEMBER_CELLS {
            let m = member_at[r];
            let n = way_normal(r % MEMBER_WAYS);
            bounce.cells[CASE_C0 + k * MEMBER_CELLS + r] =
                Cell { float3 { o.mid + m.x, face - m.z, m.y }, float3 { n.x, -n.z, n.y }, PAINT_ALBEDO, if niche_light { member_area[r] } else { 0.0 }, k };
        }
        bounce.cells[NOSE_C0 + k] = Cell { float3 { o.mid, face - 0.5 * room_shell::SILL_NOSE, o.sill }, up, STONE_ALBEDO,
                                           if niche_light { (o.width + 0.1) * room_shell::SILL_NOSE } else { 0.0 }, -1 };
        // The lace before it: each panel's bands, between its inner and outer edge at the
        // band's middle, facing the room.
        let band = (room_shell::LACE_TOP - room_shell::LACE_HEM) / LACE_BANDS;
        for side in 2 {
            for b in LACE_BANDS {
                let h = room_shell::LACE_HEM + (b + 0.5) * band;
                let inner = along_keys(room_shell::LACE_INNER, h);
                let outer = along_keys(room_shell::LACE_OUTER, h);
                let x = o.mid + (if side == 0 { -1.0 } else { 1.0 }) * 0.5 * (inner + outer);
                bounce.cells[LACE_C0 + (k * 2 + side) * LACE_BANDS + b] =
                    Cell { float3 { x, face - room_shell::LACE_OFF, h }, float3 { 0.0, -1.0, 0.0 }, float3_0, (outer - inner) * band, -1 };
            }
        }
    }
    bounce.cells[TABLE_C] = Cell { float3_0, up, TABLE_ALBEDO, 0.0, -1 };
    bounce.made = true;
    bounce.made_shutters = room_shell::shutters_on;
    bounce.made_hang = room_shell::lace_hang;
    bounce.made_niche = niche_light;
}

// The casements' members as cells (niche_light): each window's members' faces
// (room_shell::casement_members, the inner casement's and the outer's) by the way they look
// (MEMBER_WAYS: the inner's front, sides, tops and back toward the outer; the outer's front,
// sides and tops; their undersides and the outer's back left out), by band up (CASE_UP) and
// half (CASE_ACROSS). The three windows' members are alike: made once, in the window's
// metres, from points MEMBER_STEP apart on the faces (those inside another member or the
// wall left out), MEMBER_POINTS of a cell's kept for its rays:
// - member_view: the share of the cell's points a line toward the room passes from, by its
//   slopes (VIEW_SLOPES of each, closer near square on, where the outer casement's members
//   come out from behind the inner's), the inner pane taken for those behind it;
// - member_sky: along MEMBER_DIRS directions of its hemisphere (cosine-weighted), the share
//   that leaves through the outer opening, by the panes crossed;
// - member_ff: the share of its view each other member cell of the window fills.
let MEMBER_STEP: f32 = 0.02;
let MEMBER_POINTS = 16;
let VIEW_SLOPES = 17;
let VIEW_MOST: f32 = 4.0;
let MEMBER_DIRS = 64;      // 8 × 8
var member_cells_made = false;
var member_at:     float3[MEMBER_CELLS] = [float3_0; MEMBER_CELLS];
var member_area:   f32[MEMBER_CELLS]    = [0.0; MEMBER_CELLS];
var member_view:   f32[26010]           = [0.0; 26010];  // MEMBER_CELLS × VIEW_SLOPES²
var member_sky:    f32[5760]            = [0.0; 5760];   // MEMBER_CELLS × MEMBER_DIRS
var member_ff:     f32[8100]            = [0.0; 8100];   // MEMBER_CELLS²
var member_points: float3[1440]         = [float3_0; 1440]; // MEMBER_CELLS × MEMBER_POINTS, the window's metres
var member_kept:   i64[MEMBER_CELLS]    = [0; MEMBER_CELLS];

// A way's normal in the window's metres (x along the wall, y up, z out of the wall).
fn way_normal(w: i64) -> float3 {
    let ws = w % 5;
    if ws == 0 { return float3 { 0.0, 0.0, 1.0 }; }
    if ws == 1 { return float3 { 1.0, 0.0, 0.0 }; }
    if ws == 2 { return float3 { -1.0, 0.0, 0.0 }; }
    if ws == 3 { return float3 { 0.0, 1.0, 0.0 }; }
    return float3 { 0.0, 0.0, -1.0 };
}
// The way of a face of casement c (0 the inner, 1 the outer) facing n; -1 a face left out.
fn member_way(c: i64, n: float3) -> i64 {
    guard c >= 0 else { return -1; }
    let w = if n.z > 0.5 { 0 } else if n.x > 0.5 { 1 } else if n.x < -0.5 { 2 } else if n.y > 0.5 { 3 } else if n.z < -0.5 { 4 } else { -1 };
    guard w >= 0 && (c == 0 || w < 4) else { return -1; }
    return c * 5 + w;
}
// Which casement member b is of: 0 the inner, 1 the outer, -1 the wall over them.
fn member_casement(o: room_shell::Opening, b: room_shell::Member) -> i64 {
    let z = 0.5 * (b.lo.z + b.hi.z);
    guard z > -(o.glass.y + 0.04) else { return -1; }
    return if z > -0.5 * (o.glass.x + o.glass.y) { 0 } else { 1 };
}
// A member cell's index in its window's (way w at point e, the window's metres).
fn member_rel(o: room_shell::Opening, w: i64, e: float3) -> i64 {
    let u = clamp(((e.y - o.sill) / o.height * CASE_UP) as i64, 0, CASE_UP - 1);
    let half = if e.x > 0.0 { 1 } else { 0 };
    return (u * CASE_ACROSS + half) * MEMBER_WAYS + w;
}
// The inner pane's depth and the outer's (the window's z).
fn pane_depths(o: room_shell::Opening) -> float2 {
    float2 { -(o.glass.x + room_shell::pane_in()), -(o.glass.y + room_shell::pane_out()) }
}
// The nearest member along w from p (t > 0): its distance (1e9 none), its index, the face's normal.
fn member_hit(boxes: room_shell::Member[..room_shell::MEMBERS]&, p: float3, w: float3) -> f32, i64, float3 {
    let inv = float3 { 1.0 / w.x, 1.0 / w.y, 1.0 / w.z };
    var first: f32 = 1e9;
    var hit = -1;
    var n = float3_0;
    for b, i in boxes {
        let t0 = (b.lo - p) * inv;
        let t1 = (b.hi - p) * inv;
        let tx = min(t0.x, t1.x);
        let ty = min(t0.y, t1.y);
        let tz = min(t0.z, t1.z);
        let enter = max(tx, max(ty, tz));
        let leave = min(max(t0.x, t1.x), min(max(t0.y, t1.y), max(t0.z, t1.z)));
        guard enter <= leave && enter > 1e-5 && enter < first else { continue; }
        first = enter;
        hit = i;
        n = if enter == tx { float3 { if w.x > 0.0 { -1.0 } else { 1.0 }, 0.0, 0.0 } }
            else if enter == ty { float3 { 0.0, if w.y > 0.0 { -1.0 } else { 1.0 }, 0.0 } }
            else { float3 { 0.0, 0.0, if w.z > 0.0 { -1.0 } else { 1.0 } } };
    }
    return first, hit, n;
}
// Direction (i, j) of the 8 × 8 cosine-weighted ones round n.
fn member_dir(n: float3, i: i64, j: i64) -> float3 {
    let u1:  f32 = (i + 0.5) / 8.0;
    let phi: f32 = TAU * (j + 0.5) / 8.0;
    let r = sqrt(u1);
    let side = if abs(n.y) < 0.9 { float3 { 0.0, 1.0, 0.0 } } else { float3 { 1.0, 0.0, 0.0 } };
    let tx = normalize(cross(side, n));
    let ty = cross(n, tx);
    return tx * (r * cos(phi)) + ty * (r * sin(phi)) + n * sqrt(max(1.0 - u1, 0.0));
}

fn make_member_cells() {
    let o = windows()[0];
    var boxes = room_shell::casement_members(o);
    let panes = pane_depths(o);
    var count: i64[MEMBER_CELLS] = [0; MEMBER_CELLS];
    var seen:  i64[MEMBER_CELLS] = [0; MEMBER_CELLS];
    for r in MEMBER_CELLS {
        member_at[r] = float3_0;
        member_area[r] = 0.0;
    }
    // Twice over the faces' points: first their count, area and middle by cell, then every
    // count / MEMBER_POINTS-th kept.
    for pass in 2 {
        for b in boxes {
            let c = member_casement(o, b);
            guard c >= 0 else { continue; }
            for f in 6 {
                let axis = f / 2;
                let n = if axis == 0 { float3 { 1.0, 0.0, 0.0 } } else if axis == 1 { float3 { 0.0, 1.0, 0.0 } } else { float3 { 0.0, 0.0, 1.0 } };
                let nf = if f % 2 == 0 { float3_0 - n } else { n };
                let w = member_way(c, nf);
                guard w >= 0 else { continue; }
                let size = b.hi - b.lo;
                let ua = if axis == 0 { 1 } else { 0 };
                let va = if axis == 2 { 1 } else { 2 };
                let ul = if ua == 0 { size.x } else { size.y };
                let vl = if va == 1 { size.y } else { size.z };
                let nu = max((ul / MEMBER_STEP + 0.5) as i64, 1);
                let nv = max((vl / MEMBER_STEP + 0.5) as i64, 1);
                let da = ul * vl / (nu * nv);
                for iv in nv {
                    for iu in nu {
                        var q = if f % 2 == 0 { b.lo } else { b.hi };
                        let fu = b.lo + size * ((iu + 0.5) / nu);
                        let fv = b.lo + size * ((iv + 0.5) / nv);
                        if ua == 0 { q.x = fu.x; } else { q.y = fu.y; }
                        if va == 1 { q.y = fv.y; } else { q.z = fv.z; }
                        q = q + nf * 0.001;
                        guard abs(q.x) < 0.5 * o.width && q.y > o.sill && q.y < room_shell::head_at(o, q.x) else { continue; }
                        var inside = false;
                        for e in boxes {
                            if q.x > e.lo.x && q.x < e.hi.x && q.y > e.lo.y && q.y < e.hi.y && q.z > e.lo.z && q.z < e.hi.z { inside = true; break; }
                        }
                        guard !inside else { continue; }
                        let r = member_rel(o, w, q);
                        if pass == 0 {
                            count[r]++;
                            member_area[r] += da;
                            member_at[r] = member_at[r] + q * da;
                        } else {
                            let stride = max(count[r] / MEMBER_POINTS, 1);
                            if seen[r] % stride == 0 && member_kept[r] < MEMBER_POINTS {
                                member_points[r * MEMBER_POINTS + member_kept[r]] = q;
                                member_kept[r]++;
                            }
                            seen[r]++;
                        }
                    }
                }
            }
        }
    }
    for r in MEMBER_CELLS {
        if member_area[r] > 0.0 { member_at[r] = member_at[r] * (1.0 / member_area[r]); }
        let n = way_normal(r % MEMBER_WAYS);
        let each = 1.0 / max(member_kept[r], 1);
        // Toward the room, by the slopes.
        for sb in VIEW_SLOPES {
            for sa in VIEW_SLOPES {
                let w = normalize(float3 { view_slope(sa), view_slope(sb), 1.0 });
                var open: f32 = 0.0;
                if dot(n, w) > 0.0 {
                    for m in member_kept[r] {
                        let q = member_points[r * MEMBER_POINTS + m];
                        let t, hit, hn = member_hit(boxes, q, w);
                        if hit < 0 { open += if q.z < panes.x { PANE } else { 1.0 }; }
                    }
                }
                member_view[(r * VIEW_SLOPES + sb) * VIEW_SLOPES + sa] = open * each;
            }
        }
        // Over its hemisphere: the sky through the outer opening, or another member's face.
        for d in MEMBER_DIRS {
            let w = member_dir(n, d / 8, d % 8);
            var sky: f32 = 0.0;
            for m in member_kept[r] {
                let q = member_points[r * MEMBER_POINTS + m];
                let t, hit, hn = member_hit(boxes, q, w);
                if hit >= 0 {
                    let wh = member_way(member_casement(o, boxes[hit]), hn);
                    if wh >= 0 { member_ff[r * MEMBER_CELLS + member_rel(o, wh, q + w * t)] += each / MEMBER_DIRS; }
                } else if w.z < -1e-4 {
                    let e = q + w * ((-o.glass.z - q.z) / w.z);
                    if abs(e.x) < 0.5 * o.glass.w && e.y > o.sill {
                        sky += (if q.z > panes.x { PANE } else { 1.0 }) * (if q.z > panes.y { PANE } else { 1.0 });
                    }
                }
            }
            member_sky[r * MEMBER_DIRS + d] = sky * each;
        }
    }
    member_cells_made = true;
}

// The share of member cell r (its window's) that a line toward the room along v (the plan's,
// from the cell) passes from, bilinear between the slopes.
fn member_lets(r: i64, v: float3) -> f32 {
    let w = float3 { v.x, v.z, -v.y };
    let z = max(w.z, 1e-3);
    let g = float2 { view_step(w.x / z), view_step(w.y / z) };
    let a0 = min(floor(g.x) as i64, VIEW_SLOPES - 2);
    let b0 = min(floor(g.y) as i64, VIEW_SLOPES - 2);
    let fa = g.x - a0;
    let fb = g.y - b0;
    let at = r * VIEW_SLOPES * VIEW_SLOPES;
    let l0 = member_view[at + b0 * VIEW_SLOPES + a0] * (1.0 - fa) + member_view[at + b0 * VIEW_SLOPES + a0 + 1] * fa;
    let l1 = member_view[at + (b0 + 1) * VIEW_SLOPES + a0] * (1.0 - fa) + member_view[at + (b0 + 1) * VIEW_SLOPES + a0 + 1] * fa;
    return l0 * (1.0 - fb) + l1 * fb;
}
// Slope step i of member_view (VIEW_MOST times its place from the middle squared), and a
// slope's step, fractional.
fn view_slope(i: i64) -> f32 {
    let t: f32 = (2.0 * i) / (VIEW_SLOPES - 1) - 1.0;
    return VIEW_MOST * t * abs(t);
}
fn view_step(s: f32) -> f32 {
    let t = sqrt(min(abs(s) / VIEW_MOST, 1.0));
    return ((if s < 0.0 { -t } else { t }) + 1.0) * 0.5 * (VIEW_SLOPES - 1);
}
// Whether cell c is a member cell; its index in its window's.
fn is_member(c: i64) -> bool { c >= CASE_C0 && c < NOSE_C0 }
fn member_of(c: i64) -> i64 { (c - CASE_C0) % MEMBER_CELLS }

// The sky on member cell r of window k over pi: its directions' radiance by the share that
// reaches it, through the sky sample nearest it.
fn member_sky_on(sun: Sun, k: i64, r: i64) -> float3 {
    let n = way_normal(r % MEMBER_WAYS);
    let o = windows()[k];
    let low = o.sill + GLAZED_LOW;
    let high = o.sill + o.height + o.rise - GLAZED_HIGH;
    let i = clamp(floor((member_at[r].x + GLAZED_HALF) / (2.0 * GLAZED_HALF) * SKY_X) as i64, 0, SKY_X - 1);
    let j = clamp(floor((member_at[r].y - low) / (high - low) * SKY_Y) as i64, 0, SKY_Y - 1);
    var e = float3_0;
    for d in MEMBER_DIRS {
        let s = member_sky[r * MEMBER_DIRS + d];
        guard s > 0.0 else { continue; }
        let w = member_dir(n, d / 8, d % 8);
        e = e + window_sky(sun, k, i, j, float3 { w.x, -w.z, w.y }) * s;
    }
    return e * (1.0 / MEMBER_DIRS);
}

// The niche a point behind the window wall's face lies in: -1 before the face, -2 inside the
// wall (a pier).
fn niche_of(p: float3) -> i64 {
    guard p.y > wall_face() else { return -1; }
    let wins = windows();
    for k in 3 { if abs(p.x - wins[k].mid) < 0.5 * wins[k].width { return k; } }
    return -2;
}

// How much of the light from b reaches a (each in niche ka, kb, as niche_of): none between
// two niches or through a wall, between the room and a niche only through the niche's
// outline at the wall's face and past the lace hanging before it, none through the
// table's top.
// furniture: the pieces that may stand between them (furniture_may).
fn seen_through(t: float4, wins: room_shell::Opening[3]&, a: float3, ka: i64, b: float3, kb: i64, furniture: u64 = ALL_PIECES) -> f32 {
    guard ka > -2 && kb > -2 else { return 0.0; }
    var lets: f32 = 1.0;
    if ka != kb {
        guard ka < 0 || kb < 0 else { return 0.0; }
        let room = if ka < 0 { a } else { b };
        let deep = if ka < 0 { b } else { a };
        let o = wins[if ka < 0 { kb } else { ka }];
        let v = deep - room;
        guard v.y > 1e-4 else { return 0.0; }
        let face = wall_face();
        guard in_niche(o, room + v * ((face - room.y) / v.y)) && past_shutters(o, room, v) else { return 0.0; }
        let lace_y = face - room_shell::LACE_OFF;
        let c = room + v * ((lace_y - room.y) / v.y);
        if room.y < lace_y && in_lace(o, c) { lets = lace_passes(c.z, v); }
    }
    guard !under_table(t, a, b) && !(furniture != 0 && furniture_between(a, b, furniture)) else { return 0.0; }
    return lets * legs_let(t, a, b);
}

// A colour taken part of the way to grey, as the sun's patches are (bounce_grey).
fn balanced(c: float3) -> float3 {
    let grey = 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z;
    return c + (float3 { grey, grey, grey } - c) * bounce_grey;
}

// The sky on a cell (the lace's facing the window) from each window's glass in SKY_X × SKY_Y
// samples, over pi: from its own window alone where it is in a niche or the lace.
fn sky_on(sun: Sun, wins: room_shell::Opening[3]&, cell: Cell, lace: bool, own: i64) -> float3 {
    let gy = glass_y();
    let sky_scale = glazing / PI;
    var e = float3_0;
    for k in 3 {
        guard own < 0 || own == k else { continue; }
        let o = wins[k];
        let low = o.sill + GLAZED_LOW;
        let high = o.sill + o.height + o.rise - GLAZED_HIGH;
        let area = (2.0 * GLAZED_HALF / SKY_X) * ((high - low) / SKY_Y);
        for j in SKY_Y {
            for i in SKY_X {
                let x = o.mid - GLAZED_HALF + (i + 0.5) * (2.0 * GLAZED_HALF / SKY_X);
                let h = low + (j + 0.5) * ((high - low) / SKY_Y);
                guard h < room_shell::head_at(o, x - o.mid) else { continue; }
                let v = float3 { x, gy, h } - cell.at;
                guard v.y > 1e-3 else { continue; }
                let r2 = max(dot(v, v), 0.01);
                let r = sqrt(r2);
                let facing = if lace { v.y / r } else { dot(cell.normal, v) / r };
                guard facing > 0.0 else { continue; }
                let lets = if lace && lace_described { if lace_sees(o, cell.at, v) { 1.0 } else { 0.0 } }
                           else if lace || own >= 0 { 1.0 } else { seen_through(sun.table, wins, cell.at, -1, float3 { x, gy, h }, k) };
                guard lets > 0.0 else { continue; }
                e = e + window_sky(sun, k, i, j, v) * (sky_scale * lets * sky_through(i, j, v) * area * (v.y / r) * facing / r2);
            }
        }
    }
    return e;
}

// Whether the lace's window side at p sees along v through niche o's outline at the wall's
// face and past its shutters.
fn lace_sees(o: room_shell::Opening, p: float3, v: float3) -> bool {
    in_niche(o, p + v * ((wall_face() - p.y) / v.y)) && past_shutters(o, p, v)
}

// The sky on lace cell c's window side as described: the mean of sky_on over LACE_SPOTS
// across its panel at its band's middle and LACE_SPOTS up its band, each seeing the glazing
// through the niche's outline (lace_sees), so the cloth before the wall and below the sill
// takes the little it sees.
let LACE_SPOTS = 3;
fn lace_cell_sky(sun: Sun, wins: room_shell::Opening[3]&, c: i64) -> float3 {
    let k = (c - LACE_C0) / (2 * LACE_BANDS);
    let side: f32 = if ((c - LACE_C0) / LACE_BANDS) % 2 == 0 { -1.0 } else { 1.0 };
    let o = wins[k];
    let band = (room_shell::LACE_TOP - room_shell::LACE_HEM) / LACE_BANDS;
    let low = room_shell::LACE_HEM + band * ((c - LACE_C0) % LACE_BANDS);
    let y = wall_face() - room_shell::LACE_OFF;
    var e = float3_0;
    for j in LACE_SPOTS {
        let h = low + (j + 0.5) * band / LACE_SPOTS;
        let inner = along_keys(room_shell::LACE_INNER, h);
        let outer = along_keys(room_shell::LACE_OUTER, h);
        for i in LACE_SPOTS {
            let x = o.mid + side * (inner + (i + 0.5) * (outer - inner) / LACE_SPOTS);
            e = e + sky_on(sun, wins, Cell { float3 { x, y, h }, float3 { 0.0, -1.0, 0.0 }, float3_0, 1.0, -1 }, true, k);
        }
    }
    return e * (1.0 / (LACE_SPOTS * LACE_SPOTS));
}

// What the lace's window side sees at p (the plan's) facing n (either way): its form factors
// of its own window's glazed opening through the niche's outline (the sky) and of the niche's
// outline at the wall's face (the sky and the niche's faces); the rest of its view is the
// window wall's. A sight line along the wall crosses the cloth's folds on its way (their
// depth the sine's of make_lace_slopes, LACE_FOLDS a panel) until it passes the panel's edge,
// each crossing at a slant letting lace_open_share's least through. In 8 × 16
// samples of each, at the mesh's making.
fn lace_views(p: float3, n: float3) -> float2 {
    make_lace_slopes();
    let o = windows()[window_near(p)];
    let back = if n.y > 0.0 { n } else { float3_0 - n };
    let face = wall_face();
    let hf = clamp((p.z - room_shell::LACE_HEM) / (room_shell::LACE_TOP - room_shell::LACE_HEM), 0.0, 1.0) * (LACE_SLOPES - 1);
    let hi = min(hf as i64, LACE_SLOPES - 2);
    let slope = lace_slope[hi] + (lace_slope[hi + 1] - lace_slope[hi]) * (hf - hi);
    let inner = along_keys(room_shell::LACE_INNER, p.z);
    let period = max(along_keys(room_shell::LACE_OUTER, p.z) - inner, 0.05) / room_shell::LACE_FOLDS;
    let depth = slope * period / TAU;
    let to_inner = max(abs(p.x - o.mid) - inner, 0.0);
    let to_outer = max(along_keys(room_shell::LACE_OUTER, p.z) - abs(p.x - o.mid), 0.0);
    let slant_open = lace_open_share(0.0);
    var sky:  f32 = 0.0;
    var open: f32 = 0.0;
    for way in 2 {
        let glazed = way == 0;
        let y = if glazed { glass_y() } else { face };
        let half = if glazed { GLAZED_HALF } else { 0.5 * o.width };
        let low = if glazed { o.sill + GLAZED_LOW } else { o.sill };
        let high = if glazed { o.sill + o.height + o.rise - GLAZED_HIGH } else { o.sill + o.height + o.rise };
        let area = (2.0 * half / 8.0) * ((high - low) / 16.0);
        for j in 16 {
            for i in 8 {
                let x = o.mid - half + (i + 0.5) * (2.0 * half / 8.0);
                let h = low + (j + 0.5) * ((high - low) / 16.0);
                guard h < room_shell::head_at(o, x - o.mid) - (if glazed { GLAZED_HIGH } else { 0.0 }) else { continue; }
                let v = float3 { x, y, h } - p;
                guard v.y > 1e-3 else { continue; }
                let r2 = dot(v, v);
                let r = sqrt(r2);
                let seen = dot(back, v) / r;
                guard seen > 0.0 && in_niche(o, p + v * ((face - p.y) / v.y)) && past_shutters(o, p, v) else { continue; }
                let edge = if v.x * (o.mid - p.x) > 0.0 { to_inner } else { to_outer };
                let crossings = min(depth * abs(v.x) / v.y, edge) / (0.5 * period);
                let f = seen * (v.y / r) * area / (PI * r2) * pow(slant_open, crossings);
                if glazed { sky += f; } else { open += f; }
            }
        }
    }
    return float2 { sky, open };
}

// The sky's light through the glazing for the lace (ROOM_FRAG's lace under lace_described):
// the sky on its window side at its inner edge before the glazing (sky_on, the panes and the
// casements' members in it) over that place's form factor of the glazed opening (lace_views),
// over the three windows' panels at ten heights.
fn lace_sky(sun: Sun) -> float3 {
    var wins = windows();
    let y = wall_face() - room_shell::LACE_OFF;
    var e = float3_0;
    var f: f32 = 0.0;
    for k in 3 {
        let o = wins[k];
        for side in 2 {
            let x = o.mid + (if side == 0 { -0.44 } else { 0.44 });
            for j in 10 {
                let h = o.sill + 0.15 + (j + 0.5) * ((o.height - 0.3) / 10.0);
                let at = Cell { float3 { x, y, h }, float3 { 0.0, -1.0, 0.0 }, float3_0, 1.0, -1 };
                e = e + sky_on(sun, wins, at, true, k);
                f += lace_views(at.at, float3 { 0.0, 1.0, 0.0 }).x;
            }
        }
    }
    return e * (1.0 / max(f, 1e-6));
}

// The light leaving window k's niche's faces (its sill, reveals and head, and with niche_light
// its inner casement's fronts) on the whole, over pi: the bounces' and the sun's thrown back,
// by area, for what the lace's window side sees of them (ROOM_FRAG's lace under
// lace_described).
fn lace_niche(sun: Sun, bounce: Bounce&, k: i64) -> float3 {
    let gain = sun.bounce_gain / PI;
    var sum = float3_0;
    var area: f32 = 0.0;
    for c in NICHE_C0..NOSE_C0 {
        let cell .= bounce.cells[c];
        guard cell.area > 0.0 && cell.niche == k && (!is_member(c) || member_of(c) % MEMBER_WAYS == 0) else { continue; }
        sum = sum + bounce.seen[c] * cell.area + bounce.sun[c] * gain;
        area += cell.area;
    }
    return sum * (1.0 / max(area, 1e-6));
}

// The light leaving the window wall's face by p (the plan's x and height), over pi: its cells'
// (the bounces' and the sun's thrown back), bilinear between their middles, the niches'
// holes left out; what the lace's window side sees of the wall (render3d::lace_on_vertices).
fn window_wall_light(sun: Sun, bounce: Bounce&, p: float3) -> float3 {
    let fw = room_shell::LIBRARY.walls[room_shell::FAR_WALL].a.x / FLOOR_NX;
    let wh = room_shell::LIBRARY.ceiling / WALL_NH;
    let gain = sun.bounce_gain / PI;
    let gx = clamp(p.x / fw - 0.5, 0.0, FLOOR_NX - 1.0);
    let gh = clamp(p.z / wh - 0.5, 0.0, WALL_NH - 1.0);
    let i0 = min(floor(gx) as i64, FLOOR_NX - 2);
    let k0 = min(floor(gh) as i64, WALL_NH - 2);
    var sum = float3_0;
    var weight: f32 = 0.0;
    for q in 4 {
        let i = i0 + (q & 1);
        let k = k0 + (q >> 1);
        let c = WIN_C0 + k * FLOOR_NX + i;
        let cell .= bounce.cells[c];
        guard cell.area > 0.0 else { continue; }
        let w = (1.0 - abs(gx - i)) * (1.0 - abs(gh - k)) * cell.area;
        sum = sum + (bounce.seen[c] + bounce.sun[c] * (gain / cell.area)) * w;
        weight += w;
    }
    return sum * (1.0 / max(weight, 1e-6));
}

// The window whose lace or niche is nearest p (the plan's).
fn window_near(p: float3) -> i64 {
    let wins = windows();
    var k = 0;
    for i in 3 { if abs(p.x - wins[i].mid) < abs(p.x - wins[k].mid) { k = i; } }
    return k;
}

// The light the lace's thread throws on into the room at p (the plan's), over the thread's
// share there. Above its window's sill its cell's in the first light (first_light's lace cells,
// over pi), the band the sill cuts holding all its sun above the sill. Below the sill, where the
// band's sky (seen from its middle) doesn't reach the cloth, `back`, the light on its window side
// there, scattered on.
fn lace_glow(bounce: Bounce&, p: float3, back: float3) -> float3 {
    let k = window_near(p);
    let o = windows()[k];
    guard p.z > o.sill else { return balanced(back * lace_albedo() * LACE_THROUGH) * lace_source; }
    let c = lace_cell(k, o, p);
    let band = (room_shell::LACE_TOP - room_shell::LACE_HEM) / LACE_BANDS;
    let low = room_shell::LACE_HEM + band * ((c - LACE_C0) % LACE_BANDS);
    let more = if o.sill > low { band / (low + band - o.sill) - 1.0 } else { 0.0 };
    let sun = balanced(bounce.sun[c] * (1.0 / (PI * bounce.cells[c].area))) * (lace_source * more);
    return (bounce.seen[c] + sun) * (lace_forward() / max(1.0 - lace_open(p.z, float3 { 0.0, 1.0, 0.0 }), 0.05));
}

// The light the room first throws on, besides the sun's patches: each cell's sky (seen
// through the niches' outlines and past the lace, as the probes see it; a niche's own cells
// see their own window's glass straight, the members' cells by member_sky) by its albedo,
// and the sun's light thrown back off it (from sun_patches), both taken toward grey; the lace's bands, lit on their backs by
// the sun (sun_patches) and the sky through their window, throw on what they stop. Into
// bounce.leaves; bounce.seen starts with all of it but the sun's, which the patches carry.
fn first_light(sun: Sun, bounce: Bounce&) {
    if !bounce.made || bounce.made_shutters != room_shell::shutters_on || bounce.made_hang != room_shell::lace_hang || bounce.made_niche != niche_light {
        make_cells(bounce);
    }
    bounce.cells[TABLE_C] = Cell { float3 { sun.table.x + table_off.x, sun.table.y + table_off.y, sun.table.w }, float3 { 0.0, 0.0, 1.0 }, TABLE_ALBEDO,
                                   PI * sun.table.z * sun.table.z, -1 };
    // The floor's cells under the rug.
    let fw = room_shell::LIBRARY.walls[room_shell::FAR_WALL].a.x / FLOOR_NX;
    let fd = wall_face() / FLOOR_NY;
    for c in FLOOR_NX * FLOOR_NY {
        let at = bounce.cells[FLOOR_C0 + c].at;
        bounce.cells[FLOOR_C0 + c].albedo = floor_albedo(float2 { sun.table.x, sun.table.y }, at, float2 { 0.5 * fw, 0.5 * fd });
    }
    var wins = windows();
    if members_traced && !sky_lets_made { make_sky_lets(); }
    let gain = sun.bounce_gain / PI;
    for c in CELLS { bounce.sides[c] = sides_of(bounce.cells[c].at); }
    for c in CELLS {
        let cell = bounce.cells[c];
        bounce.leaves[c] = float3_0;
        bounce.seen[c] = float3_0;
        guard cell.area > 0.0 else { continue; }
        let lace = c >= LACE_C0;
        let own = if lace { (c - LACE_C0) / (2 * LACE_BANDS) } else { cell.niche };
        let e = if is_member(c) { member_sky_on(sun, (c - CASE_C0) / MEMBER_CELLS, member_of(c)) }
                else if lace && lace_described { lace_cell_sky(sun, wins, c) } else { sky_on(sun, wins, cell, lace, own) };
        let thrown = bounce.sun[c] * (gain / cell.area);
        if lace {
            // The lace's share of the sun it stops is its own (LACE_SCATTER), not lifted by
            // the patches' gain: lifted, it threw on more than the sun brings it.
            let from_sky = balanced(e * lace_throws(cell.at.z, float3 { 0.0, 1.0, 0.0 }));
            let from_sun = bounce.sun[c] * (1.0 / (PI * cell.area));
            bounce.leaves[c] = (from_sky + balanced(from_sun)) * lace_source;
            bounce.seen[c] = bounce.leaves[c];
        } else {
            let from_sky = balanced(e * cell.albedo);
            bounce.leaves[c] = from_sky + balanced(thrown);
            // The members' sun has no patches: the probes see it in their cells.
            bounce.seen[c] = if is_member(c) { bounce.leaves[c] } else { from_sky };
        }
    }
}

// One bounce: every cell gathers what the others' light (bounce.leaves) brings it, as a
// small lambertian light each, its distance kept to about the cells' size so neighbours
// across a corner don't flare; the first bounce also sums each cell's form factors, so no
// cell takes more than the whole room's light. Then what it throws on by its albedo,
// toward grey, into leaves (the lace's none after the first) and added to seen.
fn bounce_once(sun: Sun, bounce: Bounce&, first: bool) {
    var wins = windows();
    for c in CELLS { bounce.gather[c] = float3_0; }
    if first { for c in CELLS { bounce.norm[c] = 0.0; } }
    for i in LACE_C0 {
        let a .= bounce.cells[i];
        guard a.area > 0.0 else { continue; }
        for j in i + 1..CELLS {
            let b .= bounce.cells[j];
            guard b.area > 0.0 else { continue; }
            let v = b.at - a.at;
            let ca = dot(a.normal, v);
            guard ca > 0.0 else { continue; }
            let cb = if j >= LACE_C0 { lace_side_cosine(-dot(b.normal, v)) } else { -dot(b.normal, v) };
            guard cb > 0.0 else { continue; }
            let r2 = max(dot(v, v), 0.5 * (a.area + b.area));
            // Two members' cells of a window see each other by member_ff, below.
            guard !(is_member(i) && is_member(j)) else { continue; }
            var lets = seen_through(sun.table, wins, a.at, a.niche, b.at, b.niche, furniture_may(bounce.sides[i], bounce.sides[j]));
            if is_member(i) { lets *= member_lets(member_of(i), v); }
            if is_member(j) { lets *= member_lets(member_of(j), float3_0 - v); }
            guard lets > 0.0 else { continue; }
            let g = lets * ca * cb / (PI * r2 * r2);
            bounce.gather[i] = bounce.gather[i] + bounce.leaves[j] * (b.area * g);
            if j < LACE_C0 { bounce.gather[j] = bounce.gather[j] + bounce.leaves[i] * (a.area * g); }
            if first {
                bounce.norm[i] += b.area * g;
                if j < LACE_C0 { bounce.norm[j] += a.area * g; }
            }
        }
    }
    for c in CASE_C0..NOSE_C0 {
        let at = c - member_of(c);
        let ff = member_of(c) * MEMBER_CELLS;
        for r in MEMBER_CELLS {
            let f = member_ff[ff + r];
            guard f > 0.0 else { continue; }
            bounce.gather[c] = bounce.gather[c] + bounce.leaves[at + r] * f;
            if first { bounce.norm[c] += f; }
        }
    }
    if first { for c in CELLS { bounce.norm[c] = 1.0 / max(bounce.norm[c], 1.0); } }
    for c in CELLS {
        guard c < LACE_C0 else { bounce.leaves[c] = float3_0; continue; }
        let cell .= bounce.cells[c];
        let out = balanced(bounce.gather[c] * cell.albedo * bounce.norm[c]);
        bounce.leaves[c] = out;
        bounce.seen[c] = bounce.seen[c] + out;
    }
}

// The probes at half density gather bounce.seen: each cell as a small lambertian light, as
// the sun's patches are (near2), through the niches' outlines, the lace, and past the
// table's top; into bounce.half, a probe's Gathered.
fn gather_half(sun: Sun, bounce: Bounce&) {
    var wins = windows();
    let x0 = room_shell::LIBRARY.walls[room_shell::FAR_WALL].a.x;
    for ih in HALF_H {
        for iz in HALF_Z {
            for ix in HALF_X {
                let grid = float3 { x0 - INSET - half_column(ix) * CELL, PLAN_Y0 - 2 * iz * CELL, INSET + 2 * ih * CELL };
                let kp = probe_place(wins, grid);
                guard kp > -2 else { continue; }
                let f = near_faces(grid);
                let p = out_of_furniture(grid);
                var g = gather_cells(sun, bounce, wins, p, kp, f);
                if faces_at_wall && kp == -1 {
                    for a in 3 {
                        let fa = axis_only(f, a);
                        guard fa.x + fa.y + fa.z != 0.0 && on_face(wins, face_point(p, fa)) else { continue; }
                        let at_face = gather_cells(sun, bounce, wins, face_point(p, fa), kp, fa);
                        if a == 0 { g.ex = at_face.ex; }
                        if a == 1 { g.ey = at_face.ey; }
                        if a == 2 { g.ez = at_face.ez; }
                    }
                }
                // By the sitting group, the props' faces as without its seats' discs, as without its
                // boxes (probe_pieces): its pieces shade themselves (prop_occlusion); the room's
                // terms keep the seats' shade.
                if nine_harmonics && near_suite(p) {
                    let kept = suite_discs_off();
                    let open = gather_cells(sun, bounce, wins, p, kp, f);
                    suite_discs_on(kept);
                    g.px = open.px;
                    g.nx = open.nx;
                    g.py = open.py;
                    g.ny = open.ny;
                    g.pz = open.pz;
                    g.nz = open.nz;
                }
                let at = GATHERED * ((ih * HALF_Z + iz) * HALF_X + ix);
                let q: f32[GATHERED] = [g.c.x, g.dr.x, g.dr.y, g.dr.z, g.c.y, g.dg.x, g.dg.y, g.dg.z, g.c.z, g.db.x, g.db.y, g.db.z,
                                        g.ex.x, g.ex.y, g.ex.z, g.ey.x, g.ey.y, g.ey.z, g.ez.x, g.ez.y, g.ez.z, g.px.x, g.px.y,
                                        g.px.z, g.nx.x, g.nx.y, g.nx.z, g.py.x, g.py.y, g.py.z, g.ny.x, g.ny.y, g.ny.z,
                                        g.pz.x, g.pz.y, g.pz.z, g.nz.x, g.nz.y, g.nz.z, g.lace.x, g.lace.y, g.lace.z];
                for i in GATHERED { bounce.half[at + i] = q[i]; }
            }
        }
    }
    // The walled ones take the light of the nearest toward the room, as fill_walled.
    for ih in HALF_H {
        for iz in HALF_Z {
            for ix in HALF_X {
                let p = float3 { x0 - INSET - half_column(ix) * CELL, PLAN_Y0 - 2 * iz * CELL, INSET + 2 * ih * CELL };
                guard probe_place(wins, p) == -2 else { continue; }
                let step = if iz < HALF_Z / 2 { 1 } else { -1 };
                var from = iz + step;
                while from > 0 && from < HALF_Z - 1 &&
                      probe_place(wins, float3 { p.x, PLAN_Y0 - 2 * from * CELL, p.z }) == -2 { from += step; }
                let to = GATHERED * ((ih * HALF_Z + iz) * HALF_X + ix);
                let at = GATHERED * ((ih * HALF_Z + from) * HALF_X + ix);
                for i in GATHERED { bounce.half[to + i] = bounce.half[at + i]; }
            }
        }
    }
}

// What probe p (in niche kp, -1 the room) gathers of the cells' light (bounce.seen): each cell
// as a small lambertian light, as the sun's patches are (near2), through the niches' outlines,
// the lace, and past the table's top; a near cell split (gather_exact). f: the faces it
// stands before (near_faces).
fn gather_cells(sun: Sun, bounce: Bounce&, wins: room_shell::Opening[3]&, p: float3, kp: i64, f: float3) -> Gathered {
    let near2: f32 = gather_near;
    var g = Gathered { float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0, float3_0,
                       float3_0, float3_0 };
    let face = wall_face();
    let behind_lace = niche_light && f.y < 0.0 && p.y < face - room_shell::LACE_OFF && p.y > face - NEAR_PLANE;
    let p_sides = sides_of(p);
    for j in CELLS {
        let b .= bounce.cells[j];
        let l = bounce.seen[j];
        guard b.area > 0.0 && l.x + l.y + l.z > 0.0 else { continue; }
        if behind_lace && j >= LACE_C0 {
            let e = lace_on_wall(b, l, float3 { p.x, face, p.z });
            g.ey = g.ey + e;
            g.lace = g.lace + e;
        }
        let v = b.at - p;
        let off = if j >= LACE_C0 { lace_side_cosine(-dot(b.normal, v)) } else { -dot(b.normal, v) };
        guard off > 0.0 else { continue; }
        var lets = seen_through(sun.table, wins, p, kp, b.at, b.niche, probe_pieces & furniture_may(p_sides, bounce.sides[j]));
        if is_member(j) { lets *= member_lets(member_of(j), float3_0 - v); }
        guard lets > 0.0 else { continue; }
        let side = sqrt(b.area);
        let wide = cell_sides(b, j);
        if gather_exact && dot(v, v) < 4.0 * side * side && !is_member(j) {
            // Split in its plane, along the plan's axes it lies across (a lace band across
            // the wall and up, as cell_sides gives its sides).
            let ta = if abs(b.normal.z) > 0.5 || j >= LACE_C0 { float3 { 1.0, 0.0, 0.0 } } else { float3 { 0.0, 0.0, 1.0 } };
            let tb = cross(b.normal, ta);
            let each = b.area / (SPLIT * SPLIT);
            for sj in SPLIT {
                for si in SPLIT {
                    let q = b.at + ta * (wide.x * ((si + 0.5) / SPLIT - 0.5)) + tb * (wide.y * ((sj + 0.5) / SPLIT - 0.5));
                    let vq = q - p;
                    let off_q = if j >= LACE_C0 { lace_side_cosine(-dot(b.normal, vq)) } else { -dot(b.normal, vq) };
                    guard off_q > 0.0 else { continue; }
                    let r2 = max(dot(vq, vq), 1e-4);
                    let r = sqrt(r2);
                    take(g, f, l * (lets * each * off_q / (PI * r * r2)), vq / r);
                }
            }
            continue;
        }
        let r2 = max(dot(v, v), near2);
        let r = sqrt(r2);
        take(g, f, l * (lets * b.area * off / (PI * r * r2)), v / r);
    }
    return g;
}

// The sides of cell b (index j) as its split takes them, across and up its plane: a square
// of its area, but a lace band as described its panel's width by the band's height, so its
// edge stands where the cloth's does.
fn cell_sides(b: Cell&, j: i64) -> float2 {
    guard j >= LACE_C0 && lace_described else { let side = sqrt(b.area); return float2 { side, side }; }
    let band = (room_shell::LACE_TOP - room_shell::LACE_HEM) / LACE_BANDS;
    return float2 { b.area / band, band };
}

// The light lace cell b (leaving it, l) throws back on the window wall's face at q, behind
// it (niche_light): a probe before the wall stands in front of the lace, which the wall, the
// shutters' fronts and the frames in the niche's mouth see from behind.
fn lace_on_wall(b: Cell&, l: float3, q: float3) -> float3 {
    let wide = cell_sides(b, LACE_C0);
    let ta = float3 { 1.0, 0.0, 0.0 };
    let tb = cross(b.normal, ta);
    let each = b.area / (SPLIT * SPLIT);
    var e = float3_0;
    for sj in SPLIT {
        for si in SPLIT {
            let c = b.at + ta * (wide.x * ((si + 0.5) / SPLIT - 0.5)) + tb * (wide.y * ((sj + 0.5) / SPLIT - 0.5));
            let v = c - q;
            let r2 = max(dot(v, v), 1e-4);
            let r = sqrt(r2);
            e = e + l * (each * lace_side_cosine(-dot(b.normal, v)) * max(-v.y / r, 0.0) / (PI * r * r2));
        }
    }
    return e;
}

// The half grid's values (Gathered's) at the whole grid's probe (ix, iz, ih), trilinear.
fn half_probe(half: f32[HALF_FLOATS]&, ix: i64, iz: i64, ih: i64) -> f32[GATHERED] {
    let gx: f32 = if ix == NX - 1 { HALF_X - 1.0 } else { min(ix * 0.5, HALF_X - 2.0) };
    let gz: f32 = min(iz * 0.5, HALF_Z - 1.0);
    let gh: f32 = min(ih * 0.5, HALF_H - 1.0);
    let x0 = floor(gx) as i64;
    let z0 = floor(gz) as i64;
    let h0 = floor(gh) as i64;
    let x1 = min(x0 + 1, HALF_X - 1);
    let z1 = min(z0 + 1, HALF_Z - 1);
    let h1 = min(h0 + 1, HALF_H - 1);
    let fx = gx - x0;
    let fz = gz - z0;
    let fh = gh - h0;
    var v: f32[GATHERED] = [0.0; GATHERED];
    for k in 8 {
        let x = if (k & 1) != 0 { x1 } else { x0 };
        let z = if (k & 2) != 0 { z1 } else { z0 };
        let h = if (k & 4) != 0 { h1 } else { h0 };
        let w = (if (k & 1) != 0 { fx } else { 1.0 - fx }) * (if (k & 2) != 0 { fz } else { 1.0 - fz })
                * (if (k & 4) != 0 { fh } else { 1.0 - fh });
        guard w > 0.0 else { continue; }
        let at = GATHERED * ((h * HALF_Z + z) * HALF_X + x);
        for f in GATHERED { v[f] += w * half[at + f]; }
    }
    return v;
}
