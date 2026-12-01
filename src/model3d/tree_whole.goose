// The tree grown whole at its real size (task 107's T1), for the picture as well as the
// shadow: an old Norway maple, its crown filling an envelope, its leaves on the twigs'
// nodes in opposite pairs on stalks, each twig tinted on its own, culled to the parts seen
// through the library's windows or casting through them. Part of trees, in its namespace:
// the same frame, dice, segments and map leaves as trees.goose, so trees::draw_map bakes
// its shadow as it bakes the first tree's.
namespace trees;
import std;
import vec;
import math;

let MAX_WHOLE_SEGMENTS = 80000;
let MAX_LIMBS = 30000;
let MAX_CARDS = 160000;
// The leaf atlas's leaves (leaf_atlas::LEAVES).
let LEAF_KINDS = 8;

// A branch as a chain of segments, segments[first .. first + count], for its tube (T2);
// its parent's index in limbs, -1 for the trunk, and the segment its foot sits on (the
// parent's, or the joint's before a broken leader's stub), -1 for the trunk. A broken
// leader's stub is a limb of its parent's level.
struct Limb { first: i32, count: i32, level: i32, parent: i32, attach: i32 }

// A leaf as the picture draws it: where its stalk leaves the twig, where the blade starts,
// the blade's axis from there to its middle lobe's tip and its face (the side the sun is
// on); the blade's length and width, which of the atlas's leaves it is, and its tint
// (0 green, 1 gold, 2 orange-red); the twig's segment it grows on; how its blade is bent
// (Growth.bend): which of the bent shapes (LEAF_SHAPES, 0 flat), how far toward it (0..1),
// and its twist about the midrib (radians at the blade's tip, at most 1).
struct Card {
    foot:  float3, base: float3, along: float3, face: float3, size: f32, width: f32, kind: i32, tint: f32, segment: i32,
    shape: i32 = 0, shape_amount: f32 = 0.0, twist: f32 = 0.0,
}

// How a tree grows, per level (the trunk, limbs, branches, branchlets, twigs): the
// segments a branch, its children, where along it they start, their angle off it
// (degrees), their length against its, their cross-section's share of its, how crooked
// at random and how wavy, how much its end turns up to the light and how much a slender
// branch sags under its load, and whether its children come in opposite pairs.
struct Habit {
    segments: i64[5],
    children: i64[5],
    start:    f32[5],
    angle:    f32[5],
    ratio:    f32[5],
    share:    f32[5],
    crook:    f32[5],
    wave:     f32[5],
    rise:     f32[5],
    sag:      f32[5],
    paired:   bool[5],
}

// A Norway maple grown in the open: the limbs leave the trunk in a spiral, its branches
// arc (sag, then turn up), wavy and slender toward their ends; opposite twigs; the leaves
// in a shell under the crown's outside.
let MAPLE_HABIT = Habit {
    segments: [10, 12, 9, 6, 3],
    children: [12, 12, 10, 8, 0],
    start:    [0.0, 0.12, 0.1, 0.1, 0.0],
    angle:    [45.0, 48.0, 52.0, 50.0, 0.0],
    ratio:    [1.0, 0.7, 0.5, 0.42, 0.0],
    share:    [0.22, 0.2, 0.16, 0.2, 0.0],
    crook:    [0.02, 0.06, 0.12, 0.16, 0.14],
    wave:     [0.0, 0.08, 0.14, 0.16, 0.08],
    rise:     [0.0, 0.22, 0.2, 0.14, 0.08],
    sag:      [0.0, 0.16, 0.2, 0.14, 0.04],
    paired:   [false, false, true, true, true],
};

// An open-grown oak (task 133), tuned with the existing generator parameters alone against
// the scanned oak reference (build/notes/tree/oak-splat/results.json): alternate branching,
// wide wide-angled spreading limbs and branches, strong crookedness and wave, limbs rising
// at their ends while side branches droop.
let OAK_HABIT = Habit {
    segments: [12, 12, 9, 6, 3],
    children: [22, 18, 6, 4, 0],
    start:    [0.0, 0.15, 0.15, 0.15, 0.0],
    angle:    [85.0, 82.0, 84.0, 84.0, 0.0],
    ratio:    [1.0, 0.40, 0.45, 0.5, 0.0],
    share:    [0.26, 0.24, 0.22, 0.22, 0.0],
    crook:    [0.1, 0.4, 0.4, 0.3, 0.18],
    wave:     [0.06, 0.3, 0.26, 0.2, 0.1],
    rise:     [0.0, 0.36, 0.0, 0.0, 0.0],
    sag:      [0.0, 0.04, 0.24, 0.2, 0.08],
    paired:   [false, false, false, false, false],
};

// What grow_whole does past the habit (task 117), each part off as made, for the light
// tuner and tools/tree_dump until checked: broken leaders a hero limb (elbows x the fewest,
// y the most, z and w the side shoot's turn in degrees; a branch has one at even odds when
// y > 0); the gravity layer in place of Habit.sag (gravity its strength, 1 the study's; 0
// Habit.sag); the shedding of shaded thin wood (shed x the light under which it dies, 0
// none; y the share of the shed branches left as stubs).
// The leaves (step two), each off as made: plates x 1 the leaves only on each twig's
// current shoots (add_plates: its tip's two pairs, and y short shoots of one pair each
// along it), the lower leaf of a pair larger on the longer stalk (Weisse 1895), the blades
// spread into one layer, nudged apart in plan by z (0 not, 1 the study's mosaic); 0 the
// habit's TWIG_NODES pairs along the twig (add_cards). tilt x 1 the plates' blades tilted
// by the measured Norway maple tilts (LEAF_TILTS) of the season y (0 summer, 1
// mid-September, 2 October, today's look) at their height in the crown, z degrees more
// sag inside and low in the crown; 0 level. bend x the share of bent blades against the
// study's (0 all flat, 1 its chances), y their most twist (degrees at the blade's tip).
// The skeleton, round two: elbow_plane 1 turns a broken leader's side shoot in the limb's
// upright plane, down on a rising limb and up on a level one, and back a segment or two on,
// so the limb steps as a zig-zag (0 any way round it). limb_angle x 1 the limbs leave
// the trunk at Sapling's down angle (y + -z × (1 - (1 - offset) / (1 - base))², degrees,
// Weber and Penn 1995's down angle and its variation; y 110, z 80 the quaking aspen's), in
// place of Whole.limbs; 0 Whole.limbs. hanging_twigs x 1 the branches and branchlets from
// the underside of level limbs and branches hang, with their offspring: each segment turns
// toward the ground by Weber and Penn's AttractionUp y (negative) times its declination over
// its segments, less in wood thicker than HANG_RADIUS (ez-tree's force by radius); z the most slope of the wood they leave (|dir.y|) counted level, w the
// offspring's share of y, so they spread from the hanging axis into a fan.
// The skeleton, task 133:
// pipe: decurrent trunk handover and pipe-model radii (x: pipe exponent, 0 off, ~2.1-2.5
// da Vinci / Murray; y: fork deflection in radians at full share, 0 off, turning the
// continuing parent slightly away from heavy side limbs into natural Y-forks; z: codominant
// crown-split stem count at top of trunk, 0 = single tapering leader, >=2 = trunk splits
// near fork height into z massive ascending codominant stems; w: terminal length power,
// 0 equal per tip, 1 proportional to terminal segment length).
// wander: smooth low-frequency 3D curvature along branches in place of uncorrelated
// per-step crook noise (x: curve amplitude scaling Habit.crook, 0 off; y: secondary wave
// / gnarliness share 0..1; z: vertical damping 0..0.95; w: max turn per segment, radians,
// default ~0.28 so bends stay smooth and organic rather than jagged).
// crown_profile: species height-vs-width crown envelope and soft length targeting replacing
// hard ellipsoid chopping (x: arc-length boost over straight-ray reach, 0 off = legacy
// ellipsoid; y: height fraction 0..1 where crown is widest; z: base fullness 0..1 at fork
// height; w: upper dome roundness exponent, ~0.55 broad dome .. ~1.0 oval, below 0 a cone).
// hierarchy: sibling vigor hierarchy, lateral bough fanning, and length-proportional
// children (x: skewed vigor spread 0..1, strongest on order-2 sub-limbs; y: child count
// scaled by branch length 0..1; z: lateral bough fanning & outward bias 0..1 on order-2+
// forks so branches fan into layered boughs instead of vertical spikes; w: low-limb extra
// reach boost 0..1 for wide-base open-grown species).
// clear: interior self-pruning and inter-limb space clearing before pipe radii (x: bare
// inner-limb base & outer-shell twig clearing 0..1; y: order-2 inter-limb competition
// spacing / H; z: order-3 competition spacing / H; w: trunk-corridor clearance radius / H).
// climb: height-aware phototropism along limbs (x: low-limb rise at fork height, 0 off =
// constant Habit.rise[1]; y: high-limb rise near crown top; z: fraction along limb where
// upward climb begins, default 0.25; w: level-2 upward phototropism scale in upper crown).
// droop: calibrated young-wood gravity droop (x: fine-wood gravity scale on level >= 2,
// 0 off = legacy CORRECT_YOUNG 0.85 / CORRECT_OLD 0.25; y: young-wood upward correction
// 0..0.95; z: old-wood upward correction 0..0.95; w: share of Habit.sag kept on level >= 2
// when gravity > 0).
// lobe: a waist in Growth.crown_profile's envelope, so the crown reads as lobes, the lower
// sides bulging under a narrower top (the Norway maple's clubs; x: how deep the waist cuts
// the width 0..1, 0 off; y: its height as a fraction of the tree's; z: its half-height).
struct Growth {
    elbows:        float4 = float4 { 0.0, 0.0, 30.0, 50.0 },
    gravity:       f32    = 0.0,
    shed:          float2 = float2 { 0.0, 0.5 },
    plates:        float4 = float4 { 0.0, 2.0, 0.0, 0.0 },
    tilt:          float4 = float4 { 0.0, 2.0, 8.0, 0.0 },
    bend:          float2 = float2 { 0.0, 25.0 },
    elbow_plane:   f32    = 0.0,
    limb_angle:    float4 = float4 { 0.0, 110.0, 80.0, 0.0 },
    hanging_twigs: float4 = float4 { 0.0, -1.5, 0.45, 0.3 },
    pipe:          float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    wander:        float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    crown_profile: float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    hierarchy:     float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    clear:         float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    climb:         float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    droop:         float4 = float4 { 0.0, 0.0, 0.0, 0.0 },
    lobe:          float3 = float3 { 0.0, 0.6, 0.1 },
}

// The maple's chosen presets (task 117 / 133 review, 2026-11-29): candidate 5 as the
// default (gravity 1, mild shedding 0.3, shoot-tip plates without the 28 ms nudge,
// October tilts, bent blades), candidate 3 (gravity 1 and mild shedding, baseline
// add_cards leaves), and candidate 1 (the untouched task-107 baseline).
let GROWTH_MAPLE_PLATES = Growth {
    gravity: 1.0,
    shed:    float2 { 0.3, 0.5 },
    plates:  float4 { 1.0, 3.0, 0.0, 0.0 },
    tilt:    float4 { 1.0, 2.0, 8.0, 0.0 },
    bend:    float2 { 1.0, 25.0 },
    ..
};
let GROWTH_GRAVITY_SHED = Growth {
    gravity: 1.0,
    shed:    float2 { 0.3, 0.5 },
    ..
};
let GROWTH_BASELINE = Growth { .. };

let MAPLE_PRESET_PLATES = 0;
let MAPLE_PRESET_GRAV_SHED = 1;
let MAPLE_PRESET_BASELINE = 2;
let MAPLE_PRESET_CUSTOM = 3;
let MAPLE_PRESET_NAMES = ["5: plates", "3: grav+shed", "1: baseline", "custom"];
let MAPLE_PRESET_FLAGS = ["plates", "grav-shed", "baseline"];

fn growth_preset(which: i64) -> Growth {
    if which == MAPLE_PRESET_GRAV_SHED { return GROWTH_GRAVITY_SHED; }
    if which == MAPLE_PRESET_BASELINE { return GROWTH_BASELINE; }
    return GROWTH_MAPLE_PLATES;
}

fn mix_growth(h: u64, x: f32) -> u64 {
    let q = (floor(x * 1000.0 + 0.5) as i64 + 1000000) as u64;
    return mixed(h ^ q);
}

fn mix_growth4(h: u64, v: float4) -> u64 {
    return mix_growth(mix_growth(mix_growth(mix_growth(h, v.x), v.y), v.z), v.w);
}

// Two exact 24-bit floats hashing every field of Growth, for render3d's geometry and shadow keys.
fn growth_key(g: Growth) -> float2 {
    var h: u64 = 0x517CC1B727220A95;
    h = mix_growth4(h, g.elbows);
    h = mix_growth(h, g.gravity);
    h = mix_growth(mix_growth(h, g.shed.x), g.shed.y);
    h = mix_growth4(h, g.plates);
    h = mix_growth4(h, g.tilt);
    h = mix_growth(mix_growth(h, g.bend.x), g.bend.y);
    h = mix_growth(h, g.elbow_plane);
    h = mix_growth4(h, g.limb_angle);
    h = mix_growth4(h, g.hanging_twigs);
    h = mix_growth4(h, g.pipe);
    h = mix_growth4(h, g.wander);
    h = mix_growth4(h, g.crown_profile);
    h = mix_growth4(h, g.hierarchy);
    h = mix_growth4(h, g.clear);
    h = mix_growth4(h, g.climb);
    h = mix_growth4(h, g.droop);
    h = mix_growth(mix_growth(mix_growth(h, g.lobe.x), g.lobe.y), g.lobe.z);
    return float2 { h >> 40, (h >> 16) & 0xFFFFFF };
}

fn same_growth(a: Growth, b: Growth) -> bool {
    let ka = growth_key(a);
    let kb = growth_key(b);
    return ka.x == kb.x && ka.y == kb.y;
}

fn growth_preset_of(g: Growth) -> i64 {
    if same_growth(g, GROWTH_MAPLE_PLATES) { return MAPLE_PRESET_PLATES; }
    if same_growth(g, GROWTH_GRAVITY_SHED) { return MAPLE_PRESET_GRAV_SHED; }
    if same_growth(g, GROWTH_BASELINE) { return MAPLE_PRESET_BASELINE; }
    return MAPLE_PRESET_CUSTOM;
}

// Whether the grown skeleton is reshaped after growth (clearing, pipe model, gravity,
// shedding): then the tree is grown whole, reshaped, and culled after (keep_parts), not
// as it grows.
fn reshaped(g: Growth) -> bool { g.gravity > 0.0 || g.shed.x > 0.0 || g.pipe.x > 0.0 || g.clear.x > 0.0 || g.clear.y > 0.0 || g.clear.z > 0.0 || g.clear.w > 0.0 }

// The tree whole (grow_whole), in the tree's frame and world units.
struct Whole {
    seed:   f32,
    foot:   float3,     // the trunk's foot
    height: f32,        // the crown's top over the foot
    girth:  f32,        // the trunk's radius a metre and a half up
    fork:   f32,        // where the lowest limbs leave the trunk, over the foot
    leader: f32,        // how far up the trunk goes on, a share of the height
    limbs:  float2,     // the limbs' angles off the trunk, low to high (degrees)
    // The crown's envelope, two half ellipsoids about `middle` (from the foot): x its
    // half width along the wall, y its half height, z its half depth away from the house,
    // w toward it.
    crown:  float4,
    middle: float3,
    house:  f32,        // the house's outer face, a depth; nothing grows nearer than WALL_GAP
    leaf:   f32,        // a blade's length, the middle lobe's
    leafy:  f32,        // 1 as grown, less fewer leaves (autumn's fall), 0 bare
    autumn: f32,        // the crown's tint, 0 green .. 2 orange-red
    shell:  f32,        // how deep under the crown's outside the leaves grow
    // A low limb sweeping down and out toward the house, across the windows' view (as
    // library-home-01's): its foot over the trunk's, its way out (the tree's frame) and
    // length; 0 long, none.
    hang_at:    f32,
    hang_dir:   float3,
    hang:       f32,
    hang_thick: f32,    // its radius against the trunk's
    hang_sag:   f32,    // how much it sags (a main limb's 0.16)
    habit:      Habit,
    growth:     Growth = Growth { .. },
}

// An open-grown oak standing clear of any building (task 133), scaled to `height_m` metres
// (15 m by default, matching the scanned oak reference's proportions: crown ~1.24 H wide,
// lowest scaffold limbs near 0.18 H, trunk girth ~0.030 H above the flare, Growth off).
fn oak_whole(seed: f32 = 11.0, height_m: f32 = 15.0) -> Whole {
    let metre = surfaces::METRE;
    let height = height_m * metre;
    let half_w = 0.64 * height;
    return Whole {
        seed:       seed,
        foot:       float3_0,
        height:     height,
        girth:      0.028 * height,
        fork:       0.18 * height,
        leader:     0.82,
        limbs:      float2 { 92.0, 56.0 },
        crown:      float4 { half_w, 0.44 * height, half_w, half_w },
        middle:     float3 { 0.0, 0.54 * height, 0.0 },
        house:      -1e6,
        leaf:       0.12 * metre,
        leafy:      0.65,
        autumn:     1.0,
        shell:      0.22 * height,
        hang_at:    0.0,
        hang_dir:   float3 { 0.0, 0.0, 1.0 },
        hang:       0.0,
        hang_thick: 0.0,
        hang_sag:   0.0,
        habit:      OAK_HABIT,
    };
}

// LOD open-grown oak habit for the solitary 3D midground hero oak (~46 m across the lawn,
// task 134): keeps OAK_HABIT's wide spreading crooked scaffold limbs and natural crown
// silhouette while trimming segment and child counts to ~5-8k wood tris with LOD tubes.
let OAK_LOD_HABIT = Habit {
    segments: [10, 9, 5, 2, 2],
    children: [14, 7, 5, 4, 0],
    start:    [0.0, 0.15, 0.15, 0.15, 0.0],
    angle:    [85.0, 82.0, 84.0, 84.0, 0.0],
    ratio:    [1.0, 0.42, 0.45, 0.5, 0.0],
    share:    [0.26, 0.24, 0.22, 0.22, 0.0],
    crook:    [0.1, 0.4, 0.4, 0.3, 0.18],
    wave:     [0.06, 0.3, 0.26, 0.2, 0.1],
    rise:     [0.0, 0.36, 0.0, 0.0, 0.0],
    sag:      [0.0, 0.04, 0.24, 0.2, 0.08],
    paired:   [false, false, false, false, false],
};

fn oak_lod_whole(seed: f32 = 29.0, height_m: f32 = 22.0) -> Whole {
    var w = oak_whole(seed, height_m);
    w.habit = OAK_LOD_HABIT;
    w.leaf = 0.26 * surfaces::METRE;
    w.leafy = 0.78;
    w.autumn = 1.55;
    return w;
}

// Park impostor species (task 113 / 134): the reference's (*Golden Autumn Oak Lawn*) park
// trees grown free of any wall, with slightly larger leaves so they hold coverage in their
// baked views at 55-120 m: golden limes most, maples, an oak and a birch among them, an
// open yellow ash, a tall lime, and the dark Norway spruce (a cone, Growth.crown_profile's
// w below 0).
let PARK_SPECIES = 8;
let PARK_MAPLE = 0;
let PARK_OAK = 1;
let PARK_LIME = 2;
let PARK_BIRCH = 3;
let PARK_ASH = 4;
let PARK_SPRUCE = 5;
let PARK_TALL_LIME = 6;
let PARK_LIME_WIDE = 7;

let LIME_HABIT = Habit {
    segments: [10, 10, 8, 5, 3],
    children: [14, 10, 7, 5, 0],
    start:    [0.0, 0.14, 0.12, 0.12, 0.0],
    angle:    [42.0, 46.0, 48.0, 46.0, 0.0],
    ratio:    [1.0, 0.62, 0.48, 0.44, 0.0],
    share:    [0.22, 0.2, 0.18, 0.2, 0.0],
    crook:    [0.03, 0.08, 0.12, 0.14, 0.12],
    wave:     [0.0, 0.08, 0.12, 0.14, 0.08],
    rise:     [0.0, 0.28, 0.22, 0.14, 0.06],
    sag:      [0.0, 0.12, 0.16, 0.12, 0.04],
    paired:   [false, false, false, false, false],
};

// Ash (after Maxtree's V146, task 134): a short trunk forking at about a fifth of the height
// into eight stout limbs climbing and spreading, a broad round crown about as wide as tall
// from a quarter up, its leaves in airy clumps at the branches' ends.
let ASH_HABIT = Habit {
    segments: [10, 10, 8, 5, 3],
    children: [8, 12, 9, 7, 0],
    start:    [0.0, 0.24, 0.14, 0.1, 0.0],
    angle:    [36.0, 48.0, 46.0, 48.0, 0.0],
    ratio:    [1.0, 0.55, 0.5, 0.42, 0.0],
    share:    [0.24, 0.22, 0.2, 0.2, 0.0],
    crook:    [0.03, 0.1, 0.14, 0.16, 0.12],
    wave:     [0.0, 0.08, 0.12, 0.14, 0.08],
    rise:     [0.0, 0.3, 0.22, 0.16, 0.1],
    sag:      [0.0, 0.08, 0.14, 0.14, 0.06],
    paired:   [false, true, true, true, false],
};

// Norway spruce: one leader to the top, whorls of short level boughs drooping and turning
// up at their ends, their shoots hanging in curtains.
let SPRUCE_HABIT = Habit {
    segments: [12, 6, 4, 3, 2],
    children: [52, 8, 5, 4, 0],
    start:    [0.0, 0.12, 0.15, 0.15, 0.0],
    angle:    [80.0, 60.0, 55.0, 50.0, 0.0],
    ratio:    [1.0, 0.3, 0.5, 0.5, 0.0],
    share:    [0.14, 0.32, 0.36, 0.4, 0.0],
    crook:    [0.01, 0.05, 0.08, 0.1, 0.1],
    wave:     [0.0, 0.04, 0.06, 0.08, 0.06],
    rise:     [0.0, 0.22, 0.05, 0.0, 0.0],
    sag:      [0.0, 0.34, 0.5, 0.4, 0.2],
    paired:   [false, false, false, false, false],
};

// Silver birch (after Maxtree's V146, task 134): tall and slender, the white trunk to the
// top, limbs climbing, their branchlets and twigs sagging into hanging curtains.
let BIRCH_HABIT = Habit {
    segments: [12, 9, 7, 6, 3],
    children: [15, 9, 6, 5, 0],
    start:    [0.0, 0.16, 0.12, 0.12, 0.0],
    angle:    [34.0, 44.0, 50.0, 50.0, 0.0],
    ratio:    [1.0, 0.55, 0.6, 0.55, 0.0],
    share:    [0.16, 0.18, 0.16, 0.18, 0.0],
    crook:    [0.03, 0.1, 0.12, 0.14, 0.14],
    wave:     [0.03, 0.1, 0.14, 0.16, 0.1],
    rise:     [0.0, 0.24, 0.06, 0.0, 0.0],
    sag:      [0.0, 0.2, 0.5, 0.8, 0.5],
    paired:   [false, false, false, false, false],
};

fn park_whole(kind: i64, seed: f32) -> Whole {
    let metre = surfaces::METRE;
    if kind == PARK_OAK {
        var w = oak_whole(seed, 18.0);
        w.leaf = 0.22 * metre;
        w.leafy = 0.72;
        w.autumn = 1.1;
        w.habit.children[0] = 16;
        w.habit.children[1] = 12;
        return w;
    }
    if kind == PARK_LIME {
        // After Maxtree's V100 (task 134): a dense ovoid cone, widest low, a soft point.
        let height = 20.0 * metre;
        var g = Growth { .. };
        g.crown_profile = float4 { 1.0, 0.32, 0.9, -0.55 };
        var hb = LIME_HABIT;
        hb.children[0] = 18;
        hb.children[1] = 12;
        hb.children[2] = 9;
        hb.children[3] = 7;
        return Whole {
            seed:       seed,
            foot:       float3_0,
            height:     height,
            girth:      0.44 * metre,
            fork:       3.0 * metre,
            leader:     0.74,
            limbs:      float2 { 64.0, 34.0 },
            crown:      float4 { 7.8 * metre, 9.2 * metre, 7.8 * metre, 7.8 * metre },
            middle:     float3 { 0.0, 11.0 * metre, 0.0 },
            house:      -1e6,
            leaf:       0.16 * metre,
            leafy:      0.92,
            autumn:     0.8,
            shell:      3.2 * metre,
            hang_at:    0.0,
            hang_dir:   float3 { 0.0, 0.0, 1.0 },
            hang:       0.0,
            hang_thick: 0.0,
            hang_sag:   0.0,
            habit:      hb,
            growth:     g,
        };
    }
    if kind == PARK_ASH {
        let height = 23.0 * metre;
        return Whole {
            seed:       seed,
            foot:       float3_0,
            height:     height,
            girth:      0.5 * metre,
            fork:       4.6 * metre,
            leader:     0.3,
            limbs:      float2 { 58.0, 28.0 },
            crown:      float4 { 10.0 * metre, 8.6 * metre, 10.0 * metre, 10.0 * metre },
            middle:     float3 { 0.0, 13.6 * metre, 0.0 },
            house:      -1e6,
            leaf:       0.13 * metre,
            leafy:      0.95,
            autumn:     0.68,
            shell:      3.3 * metre,
            hang_at:    0.0,
            hang_dir:   float3 { 0.0, 0.0, 1.0 },
            hang:       0.0,
            hang_thick: 0.0,
            hang_sag:   0.0,
            habit:      ASH_HABIT,
        };
    }
    if kind == PARK_SPRUCE {
        let height = 25.0 * metre;
        var g = Growth { .. };
        g.crown_profile = float4 { 1.0, 0.1, 0.9, -0.75 };
        return Whole {
            seed:       seed,
            foot:       float3_0,
            height:     height,
            girth:      0.4 * metre,
            fork:       1.4 * metre,
            leader:     0.93,
            limbs:      float2 { 104.0, 62.0 },
            crown:      float4 { 4.6 * metre, 12.0 * metre, 4.6 * metre, 4.6 * metre },
            middle:     float3 { 0.0, 12.5 * metre, 0.0 },
            house:      -1e6,
            leaf:       0.17 * metre,
            leafy:      1.0,
            autumn:     0.0,
            shell:      2.6 * metre,
            hang_at:    0.0,
            hang_dir:   float3 { 0.0, 0.0, 1.0 },
            hang:       0.0,
            hang_thick: 0.0,
            hang_sag:   0.0,
            habit:      SPRUCE_HABIT,
            growth:     g,
        };
    }
    if kind == PARK_TALL_LIME {
        // After Maxtree's V87 (task 134): a tall dense ovoid cone, widest low, from near the foot.
        let height = 28.0 * metre;
        var g = Growth { .. };
        g.crown_profile = float4 { 1.0, 0.3, 0.9, -0.7 };
        var hb = LIME_HABIT;
        hb.children[0] = 24;
        hb.children[1] = 12;
        hb.children[2] = 9;
        hb.children[3] = 7;
        return Whole {
            seed:       seed,
            foot:       float3_0,
            height:     height,
            girth:      0.5 * metre,
            fork:       3.4 * metre,
            leader:     0.8,
            limbs:      float2 { 66.0, 34.0 },
            crown:      float4 { 6.6 * metre, 12.0 * metre, 6.6 * metre, 6.6 * metre },
            middle:     float3 { 0.0, 15.0 * metre, 0.0 },
            house:      -1e6,
            leaf:       0.17 * metre,
            leafy:      0.92,
            autumn:     0.8,
            shell:      3.2 * metre,
            hang_at:    0.0,
            hang_dir:   float3 { 0.0, 0.0, 1.0 },
            hang:       0.0,
            hang_thick: 0.0,
            hang_sag:   0.0,
            habit:      hb,
            growth:     g,
        };
    }
    if kind == PARK_TALL_LIME || kind == PARK_LIME_WIDE {
        let tall = kind == PARK_TALL_LIME;
        let height = (if tall { 28.0 } else { 21.0 }) * metre;
        let half_w = (if tall { 6.2 } else { 8.6 }) * metre;
        return Whole {
            seed:       seed,
            foot:       float3_0,
            height:     height,
            girth:      0.46 * metre,
            fork:       (if tall { 4.5 } else { 2.4 }) * metre,
            leader:     if tall { 0.85 } else { 0.72 },
            limbs:      if tall { float2 { 44.0, 22.0 } } else { float2 { 60.0, 28.0 } },
            crown:      float4 { half_w, (if tall { 11.6 } else { 9.0 }) * metre, half_w, half_w },
            middle:     float3 { 0.0, (if tall { 16.0 } else { 11.6 }) * metre, 0.0 },
            house:      -1e6,
            leaf:       0.19 * metre,
            leafy:      if tall { 0.66 } else { 0.8 },
            autumn:     if tall { 0.8 } else { 0.7 },
            shell:      2.8 * metre,
            hang_at:    0.0,
            hang_dir:   float3 { 0.0, 0.0, 1.0 },
            hang:       0.0,
            hang_thick: 0.0,
            hang_sag:   0.0,
            habit:      LIME_HABIT,
        };
    }
    if kind == PARK_BIRCH {
        let height = 22.0 * metre;
        var g = Growth { .. };
        g.hanging_twigs = float4 { 1.0, -2.2, 0.6, 0.5 };
        return Whole {
            seed:       seed,
            foot:       float3_0,
            height:     height,
            girth:      0.24 * metre,
            fork:       4.0 * metre,
            leader:     0.96,
            limbs:      float2 { 44.0, 22.0 },
            crown:      float4 { 4.5 * metre, 8.8 * metre, 4.5 * metre, 4.5 * metre },
            middle:     float3 { 0.0, 13.0 * metre, 0.0 },
            house:      -1e6,
            leaf:       0.1 * metre,
            leafy:      0.62,
            autumn:     0.72,
            shell:      2.6 * metre,
            hang_at:    0.0,
            hang_dir:   float3 { 0.0, 0.0, 1.0 },
            hang:       0.0,
            hang_thick: 0.0,
            hang_sag:   0.0,
            habit:      BIRCH_HABIT,
            growth:     g,
        };
    }
    // PARK_MAPLE (after Maxtree's V87, task 134): a broad dome a third wider than tall on a
    // short trunk forking into eleven limbs, no leader, the crown reaching low at the sides
    // in a dense shell.
    let height = 17.0 * metre;
    var h = MAPLE_HABIT;
    h.children[0] = 11;
    h.children[1] = 12;
    h.children[2] = 9;
    h.children[3] = 7;
    var g = Growth { .. };
    g.crown_profile = float4 { 1.0, 0.4, 0.45, 0.45 };
    g.hierarchy = float4 { 0.0, 0.0, 0.0, 0.15 };
    g.lobe = float3 { 0.22, 0.58, 0.08 };
    return Whole {
        seed:       seed,
        foot:       float3_0,
        height:     height,
        girth:      0.5 * metre,
        fork:       3.2 * metre,
        leader:     0.25,
        limbs:      float2 { 70.0, 18.0 },
        crown:      float4 { 11.0 * metre, 7.3 * metre, 11.0 * metre, 11.0 * metre },
        middle:     float3 { 0.0, 9.8 * metre, 0.0 },
        house:      -1e6,
        leaf:       0.17 * metre,
        leafy:      0.92,
        autumn:     1.0,
        shell:      3.4 * metre,
        hang_at:    0.0,
        hang_dir:   float3 { 0.0, 0.0, 1.0 },
        hang:       0.0,
        hang_thick: 0.0,
        hang_sag:   0.0,
        habit:      h,
        growth:     g,
    };
}

// A park species in a season (looks::AUTUMN, WINTER, SPRING, SUMMER; task 134): autumn as
// grown; spring's young leaves a fresh light green and a little thinner; summer's full and
// deep green; winter bare but for the spruce's needles.
fn park_in_season(w: Whole, kind: i64, season: i64) -> Whole {
    var s = w;
    guard kind != PARK_SPRUCE else { return s; }
    if season == looks::SPRING {
        s.autumn = 0.12;
        s.leafy = w.leafy * 0.85;
    } else if season == looks::SUMMER {
        // Below 0, as the crown's outside and top still add their turn (add_cards).
        s.autumn = -0.25;
        s.leafy = min(w.leafy * 1.1, 1.0);
    } else if season == looks::WINTER {
        s.leafy = 0.0;
    }
    return s;
}

// Where the tree may be seen from: eyes in the room and the openings they look through,
// rectangles x0, x1, y0, y1 at depth `plane`, all in the tree's frame.
struct Sight {
    eyes:    float3[..48] = [],
    windows: float4[..4]  = [],
    plane:   f32          = 0.0,
}

// Whether a ball at c of radius r is seen from an eye through an opening.
fn seen(s: Sight&, c: float3, r: f32) -> bool {
    for &e in s.eyes {
        guard c.z > s.plane && e.z < s.plane else { continue; }
        let k = (s.plane - e.z) / (c.z - e.z);
        let x = e.x + (c.x - e.x) * k;
        let y = e.y + (c.y - e.y) * k;
        let m = r * k + 1.0;
        for &o in s.windows {
            if x > o.x - m && x < o.y + m && y > o.z - m && y < o.w + m { return true; }
        }
    }
    return false;
}

// Whether a ball at c of radius r casts on the map.
fn casts(v: View&, c: float3, r: f32) -> bool { on_holes(v, on_map(v, c), r * spread(v)) }

// Crown relative half-width (0..1) at normalized height `y_frac` under Growth.crown_profile.
fn profile_width(w: Whole&, y_frac: f32) -> f32 {
    let cp = w.growth.crown_profile;
    let h0 = clamp(w.fork / max(w.height, 1.0), 0.05, 0.5);
    let peak = clamp(cp.y, h0 + 0.04, 0.85);
    let base_full = clamp(cp.z, 0.15, 1.0);
    let top_exp = if cp.w > 0.0 { clamp(cp.w, 0.25, 2.0) } else { 0.65 };
    if y_frac <= 0.02 || y_frac >= 1.02 { return 0.0; }
    if y_frac < h0 {
        let u = clamp((y_frac - 0.02) / max(h0 - 0.02, 0.05), 0.0, 1.0);
        return base_full * (0.35 + 0.65 * u);
    }
    if y_frac <= peak {
        let u = clamp((y_frac - h0) / max(peak - h0, 0.04), 0.0, 1.0);
        return base_full + (1.0 - base_full) * sin(u * PI * 0.5);
    }
    let u = clamp((y_frac - peak) / max(1.0 - peak, 0.05), 0.0, 1.0);
    // w below 0: a cone, the width falling as (1 - u) to the power -w (a spruce).
    if cp.w < 0.0 { return pow(max(1.0 - u, 0.0), -cp.w); }
    let rem = max(1.0 - u * u, 0.0);
    let k = (y_frac - w.growth.lobe.y) / max(w.growth.lobe.z, 0.02);
    return pow(rem, top_exp) * (1.0 - w.growth.lobe.x * exp(-k * k));
}

// How far out inside the envelope a point is: 0 at its middle, 1 on its outside.
fn crown_radius(w: Whole&, p: float3) -> f32 {
    let c = w.foot + w.middle;
    let dz = if p.z > c.z { w.crown.z } else { w.crown.w };
    if w.growth.crown_profile.x > 0.0 {
        let y_frac = (p.y - w.foot.y) / max(w.height, 1.0);
        if y_frac >= 1.0 { return 1.0 + (y_frac - 1.0) * 4.0; }
        if y_frac <= 0.04 { return 1.0 + (0.04 - y_frac) * 4.0; }
        let pw = max(profile_width(w, y_frac), 0.06);
        let x = (p.x - c.x) / (w.crown.x * pw);
        let z = (p.z - c.z) / (dz * pw);
        return sqrt(x * x + z * z);
    }
    let x = (p.x - c.x) / w.crown.x;
    let y = (p.y - c.y) / w.crown.y;
    let z = (p.z - c.z) / dz;
    return sqrt(x * x + y * y + z * z);
}

fn inside_crown(w: Whole&, p: float3, slack: f32) -> bool {
    return crown_radius(w, p) <= slack && p.z > w.house + WALL_GAP;
}

// How far from p along dir the envelope's outside is (p inside it), to a few millimetres.
fn crown_ahead(w: Whole&, p: float3, dir: float3, most: f32) -> f32 {
    guard !inside_crown(w, p + dir * most, 1.0) else { return most; }
    var lo: f32 = 0.0;
    var hi = most;
    for i in 16 {
        let mid = (lo + hi) * 0.5;
        if inside_crown(w, p + dir * mid, 1.0) { lo = mid; } else { hi = mid; }
    }
    return lo;
}

// How deep under the crown's outside a point is, world units.
fn crown_depth(w: Whole&, p: float3) -> f32 {
    return max(1.0 - crown_radius(w, p), 0.0) * min(w.crown.x, w.crown.y);
}

// A branch to grow; `free` a hanging limb's and its offspring's, which may leave the
// crown's envelope below; `attach` the segment its foot sits on (Limb.attach); `hang_from`
// the level of a branch hanging from a level limb's underside (Growth.hanging_twigs), which
// it and its offspring carry, -1 none.
struct Part { at: float3, dir: float3, length: f32, radius: f32, level: i64, dice: u64, tint: f32, parent: i32, free: bool, attach: i32, hang_from: i64 }

// The radius (m) under which hanging wood takes Growth.hanging_twigs' whole pull; thicker
// wood less, by its radius (ez-tree's force over the section's radius).
let HANG_RADIUS: f32 = 0.01;

// How far out of the envelope a hanging limb's parts may grow.
let HANG_SLACK: f32 = 1.8;

// How much farther than its own length a branch's offspring may reach.
let WHOLE_REACH: f32 = 1.4;

// The leaf pairs on a twig.
let TWIG_NODES = 4;

// The wood a leader breaks in (Growth.elbows): its radius in metres, 5 to 35 cm across.
let ELBOW_RADII = float2 { 0.025, 0.175 };

// The tree grown whole from w, all of it, or with `cull` only the parts seen through
// `sight` or casting on v's map. Each branch has dice of its own, so culling leaves the
// kept parts as they are. Fills t.segments, t.limbs and t.cards, and t.leaves with the
// cards that cast, for draw_map.
// With the skeleton reshaped (Growth: gravity, shedding), it is grown whole, shed, bent and
// then culled (keep_parts, tree_skeleton.goose), so a branch bent into view is kept.
fn grow_whole(t: Tree&, w: Whole, v: View, sight: Sight, cull: bool) {
    t.segments.clear();
    t.leaves.clear();
    t.limbs.clear();
    t.cards.clear();
    t.left_out = 0;
    var wh = w;
    var vw = v;
    var sg = sight;
    let after = reshaped(w.growth);
    let cull_growing = cull && !after;
    var d = Dice { mixed(w.seed as u64 + 11) };
    let lean = float3 { roll_between(d, -0.04, 0.04), 1.0, roll_between(d, -0.04, 0.04) };
    var trunk_len = max(w.leader * w.height, w.fork * 1.3);
    if w.growth.pipe.z >= 2.0 { trunk_len = min(trunk_len, max(w.fork * 1.85, w.height * 0.24)); }
    let trunk = Part { w.foot, normalize(lean), trunk_len, w.girth, 0, d.state, w.autumn, -1, false, -1, -1 };
    grow_part(t, wh, vw, sg, cull_growing, trunk);
    // The hanging limb, on dice of its own, from the trunk's side.
    if w.hang > 0.0 {
        var hd = Dice { mixed(w.seed as u64 + 977) };
        let dir = normalize(w.hang_dir);
        let at = w.foot + float3 { 0.0, w.hang_at, 0.0 } + float3 { dir.x, 0.0, dir.z } * (w.girth * 0.8);
        let limb = Part { at, dir, w.hang, w.girth * w.hang_thick, 1, hd.state, w.autumn + 0.15, 0, true, trunk_segment_at(t, at.y), -1 };
        if !cull_growing || casts(vw, at, w.hang * WHOLE_REACH) || seen(sg, at, w.hang * WHOLE_REACH) {
            grow_part(t, wh, vw, sg, cull_growing, limb);
        }
    }
    guard after else { return; }
    if w.growth.clear.x > 0.0 || w.growth.clear.y > 0.0 || w.growth.clear.z > 0.0 || w.growth.clear.w > 0.0 {
        clear_crowded(t, wh);
        keep_parts(t, wh, vw, sg, false);
    }
    if w.growth.pipe.x > 0.0 { apply_pipe_model(t, wh); }
    if w.growth.shed.x > 0.0 { shed_shaded(t, wh); }
    if w.growth.gravity > 0.0 { bend_by_weight(t, w.growth.gravity, w.growth.plates.x <= 0.0, w.growth.droop); }
    keep_parts(t, wh, vw, sg, cull);
}

// A limb's angle off the trunk (degrees) at `high` up the trunk's limbs (0 the fork, 1 its
// top): Whole.limbs low to high, or with Growth.limb_angle Sapling's down angle, downAngle
// + -downAngleV × (1 - (1 - offset) / (1 - baseSize))², the share up the limbs squared.
fn limb_angle(w: Whole&, high: f32) -> f32 {
    let g = w.growth.limb_angle;
    guard g.x > 0.0 else { return w.limbs.x + (w.limbs.y - w.limbs.x) * high; }
    return g.y - g.z * high * high;
}

// A broken leader's side shoot turned by `angle` in the limb's upright plane, up or down; the
// other way if that would take it steeper than 55° up or 40° down.
fn elbow_turned(dir: float3, angle: f32, up_way: bool) -> float3 {
    let side = cross(dir, float3 { 0.0, 1.0, 0.0 });
    let sl = length(side);
    guard sl > 1e-4 else { return dir; }
    let axis = side / sl;
    let first = about(dir, axis, if up_way { angle } else { -angle });
    guard first.y > 0.82 || first.y < -0.64 else { return normalize(first); }
    return normalize(about(dir, axis, if up_way { -angle } else { angle }));
}

// Weber and Penn 1995's tropism on a segment: turned toward the sky by `attraction` times
// its declination (its angle from straight up) over the branch's segments; negative, toward
// the ground, never past straight down.
fn pulled_down(dir: float3, attraction: f32, segments: i64) -> float3 {
    let side = cross(dir, float3 { 0.0, 1.0, 0.0 });
    let sl = length(side);
    guard sl > 1e-4 else { return dir; }
    let declination = acos(clamp(dir.y, -1.0, 1.0));
    let angle = max(attraction * declination / segments, declination - PI);
    return normalize(about(dir, side / sl, angle));
}

// The trunk's segment at height y, for the hanging limb's foot.
fn trunk_segment_at(t: Tree&, y: f32) -> i32 {
    guard t.limbs.len > 0 else { return -1; }
    let l = t.limbs[0];
    for i in l.count as i64 {
        let s = l.first + i;
        if t.segments[s].b.y >= y { return s as i32; }
    }
    return l.first + l.count - 1;
}

// A broken leader's stub where the axis went on: a run on the old way, then a short end
// closing it.
let STUB_PARTS = 2;
let MOST_ELBOWS = 3;

// The trunk's flare at its foot: wider over its lowest metre or so.
fn flare(w: Whole&, p: float3) -> f32 {
    let up = max(p.y - w.foot.y, 0.0) / w.girth;
    return 1.0 + 0.3 * exp(-up * 1.1);
}

recursive fn grow_part(t: Tree&, w: Whole&, v: View&, sight: Sight&, cull: bool, b: Part) {
    var d = Dice { b.dice };
    let h = w.habit;
    let level = b.level;
    let segments = h.segments[level];
    let step = b.length / segments;
    let up = float3 { 0.0, 1.0, 0.0 };
    var points: float3[13] = [float3_0; 13];
    var dirs:   float3[13] = [float3 { 0.0, 1.0, 0.0 }; 13];
    var radii:  f32[13]    = [0.0; 13];
    var p = b.at;
    var dir = b.dir;
    points[0] = p;
    dirs[0] = dir;
    // The radius along it: tapering by the share its children take, a trunk flaring;
    // the branches slender toward their ends.
    let tip: f32 = if level == 0 { 0.6 } else if level == 4 { 0.5 } else { 0.22 };
    radii[0] = b.radius * (if level == 0 { flare(w, p) } else { 1.0 });
    // How it bends: a slender branch (long against its thickness) sags more under its
    // load, more toward its end, and its end turns up to the light; a hanging limb sags
    // far, then turns up late. A slow wave across it, its phase its own.
    let hanging = b.free && level == 1;
    let slender = clamp(b.length / (b.radius * 70.0), 0.4, 2.0);
    // With the gravity layer on (bend_by_weight), it bends the grown wood instead of sag,
    // unless Growth.droop.w keeps a share of Habit.sag on fine branches (level >= 2).
    let keep_sag: f32 = if w.growth.droop.x > 0.0 && level >= 2 { clamp(w.growth.droop.w, 0.0, 1.0) } else { 0.0 };
    let sag = if hanging { w.hang_sag }
              else if w.growth.gravity > 0.0 { h.sag[level] * slender * keep_sag }
              else { h.sag[level] * slender };
    let hangs = b.hang_from >= 0;
    let climb_on = w.growth.climb.x != 0.0 || w.growth.climb.y != 0.0;
    let h_frac = clamp((b.at.y - w.foot.y - w.fork) / max(w.height * 0.72 - w.fork, 1.0), 0.0, 1.0);
    var rise = if hanging { 0.32 } else if hangs { 0.0 } else { h.rise[level] };
    var rise_from: f32 = if hanging { 0.6 } else { 0.4 };
    if climb_on && !hanging && !hangs {
        if level == 1 {
            rise = w.growth.climb.x + (w.growth.climb.y - w.growth.climb.x) * h_frac;
            rise_from = if w.growth.climb.z > 0.0 { clamp(w.growth.climb.z, 0.05, 0.75) } else { 0.25 };
        } else if level == 2 && w.growth.climb.w != 0.0 {
            rise = h.rise[level] * (1.0 - w.growth.climb.w) + w.growth.climb.w * h_frac * 0.35;
        }
    }
    let phase = roll(d) * TAU;
    let wave_turn = roll(d) * TAU;
    let slack = if b.free { HANG_SLACK } else { 1.06 };
    let first = t.segments.len;
    // Broken leaders (Growth.elbows) on a limb or branch, at segments 2 .. segments - 2, on
    // dice of their own so the rest of the branch rolls as without them.
    var elbow_at: u64 = 0;
    var ed = Dice { mixed(b.dice ^ 0xB40CE7E1B0) };
    let elbows = w.growth.elbows;
    if elbows.y > 0.0 && (level == 1 || level == 2) && !hanging {
        let want = if level == 1 { floor(roll_between(ed, elbows.x, elbows.y + 0.999)) as i64 }
                   else if roll(ed) < 0.5 { 1 } else { 0 };
        for k in min(want, MOST_ELBOWS) * 4 {
            guard popcount(elbow_at) < min(want, MOST_ELBOWS) else { break; }
            let at = 2 + min((roll(ed) * (segments - 4)) as i64, segments - 5);
            elbow_at |= (1 as u64) << at;
        }
    }
    // With Growth.elbow_plane each turn goes down on a rising limb (more than 15° up) and up
    // on a level one, and one or two segments on the limb turns back most of the way, so it
    // keeps its way, stepped as the photos' zig-zags.
    var back_at:     i64          = -1;
    var back_angle:  f32          = 0.0;
    var back_up:     bool         = false;
    var stubs:       Segment[..6] = [];
    var stub_attach: i32[..3]     = [];
    var thinner:     f32          = 1.0;
    let wander_on = w.growth.wander.x > 0.0;
    var wd = Dice { mixed(b.dice ^ 0x7A4D3E1C9B) };
    var goal = dir;
    let wander_amp = h.crook[level] * w.growth.wander.x;
    let wander_gnarl = clamp(w.growth.wander.y, 0.0, 1.0);
    let wander_flat = clamp(w.growth.wander.z, 0.0, 0.95);
    let max_step_turn = if w.growth.wander.w > 0.0 { clamp(w.growth.wander.w, 0.06, 0.5) } else { 0.28 };
    let trunk_fork_f = if level == 0 { clamp(w.fork / max(b.length, 1.0), 0.0, 0.9) } else { 0.0 };
    // Smooth multi-harmonic transverse curve modes per branch: broad C/S sweep + medium
    // gnarly undulation, giving organic wooden bends without jagged sawtooth kinks.
    let w_freq1 = roll_between(wd, 2.6, 4.8);
    let w_freq2 = roll_between(wd, 6.0, 9.5);
    let w_freq3 = roll_between(wd, 10.5, 14.5);
    let w_ph1h = roll(wd) * TAU;
    let w_ph1v = roll(wd) * TAU;
    let w_ph2h = roll(wd) * TAU;
    let w_ph2v = roll(wd) * TAU;
    let w_ph3h = roll(wd) * TAU;
    let w_a1h = roll_between(wd, 0.65, 1.3) * (if roll(wd) < 0.5 { -1.0 } else { 1.0 });
    let w_a1v = roll_between(wd, 0.4, 0.95) * (if roll(wd) < 0.5 { -1.0 } else { 1.0 });
    let w_a2h = roll_between(wd, 0.5, 1.1) * wander_gnarl;
    let w_a2v = roll_between(wd, 0.3, 0.75) * wander_gnarl;
    let w_a3h = roll_between(wd, 0.3, 0.65) * wander_gnarl * wander_gnarl;
    var n = 0;
    for i in segments {
        let f = (i + 0.5) / segments;
        let level_out = 1.0 - abs(dir.y);
        let side = turned(dir, PI * 0.5, wave_turn);
        let tropism = up * (rise * clamp((f - rise_from) / (1.0 - rise_from), 0.0, 1.0) - sag * f * (0.3 + level_out));
        if wander_on {
            goal = normalize(goal + tropism);
            var target_dir = goal;
            if wander_amp > 0.0 {
                let here = if level == 0 && f < trunk_fork_f { 0.18 } else { 1.0 };
                let ref_up = if abs(goal.y) < 0.92 { up } else { float3 { 1.0, 0.0, 0.0 } };
                let lat_u = normalize(cross(ref_up, goal));
                let lat_v = cross(goal, lat_u);
                // Smooth envelope: gentle at the fork collar, building smoothly along the bough.
                let half_pi: f32 = PI * 0.5;
                let env = sin(min(f * PI * 1.25, half_pi));
                let h_off = (w_a1h * sin(w_ph1h + f * w_freq1) + w_a2h * sin(w_ph2h + f * w_freq2) + w_a3h * sin(w_ph3h + f * w_freq3)) * wander_amp * here * env;
                let v_scale = if level > 0 { 1.0 - wander_flat } else { 1.0 };
                let v_off = (w_a1v * sin(w_ph1v + f * w_freq1) + w_a2v * sin(w_ph2v + f * w_freq2)) * wander_amp * here * env * v_scale;
                var sway = lat_u * h_off + lat_v * v_off;
                let sm = length(sway);
                if sm > 1.45 { sway = sway * (1.45 / sm); }
                target_dir = normalize(goal + sway);
            }
            // Keep limbs from diving steeply toward the ground and keep trunk generally upright.
            if level == 0 && target_dir.y < 0.84 {
                target_dir = normalize(float3 { target_dir.x, 0.84, target_dir.z });
            } else if level == 1 && !hanging && !hangs {
                let min_y = -0.14 + 0.28 * h_frac;
                if target_dir.y < min_y {
                    target_dir = normalize(float3 { target_dir.x, min_y, target_dir.z });
                }
            }
            // Limit angular turn per segment so wood curves organically with zero sharp spikes.
            let cdot = clamp(dot(dir, target_dir), -1.0, 1.0);
            let need = acos(cdot);
            if need > max_step_turn {
                let axis = cross(dir, target_dir);
                let al = length(axis);
                if al > 1e-5 { dir = normalize(about(dir, axis / al, max_step_turn)); }
            } else {
                dir = target_dir;
            }
        } else {
            let bend = tropism + side * (h.wave[level] * sin(phase + i * 1.9)) + roll_ball(d) * h.crook[level];
            dir = normalize(dir + bend);
        }
        // ez-tree's force by the section's radius: thick wood arches, thin wood hangs.
        if hangs {
            let share = if level == b.hang_from { 1.0 } else { w.growth.hanging_twigs.w };
            let thin = min(HANG_RADIUS * surfaces::METRE / max(radii[i], 1e-4), 1.0);
            dir = pulled_down(dir, w.growth.hanging_twigs.y * share * thin, segments);
        }
        if i == back_at { dir = elbow_turned(dir, back_angle, back_up); }
        // A broken leader in wood of 5-35 cm: the axis ends here as a stub going on its way,
        // and the side shoot takes over, thinner, turned 30-50 degrees.
        let r_here = radii[i];
        if ((elbow_at >> i) & 1) == 1 && r_here > ELBOW_RADII.x * surfaces::METRE && r_here < ELBOW_RADII.y * surfaces::METRE {
            let run = p + dir * (step * roll_between(ed, 0.3, 0.7));
            let end = run + dir * (r_here * 0.6);
            stubs.push(Segment { p, run, r_here, r_here * 0.8, level as i32 });
            stubs.push(Segment { run, end, r_here * 0.8, r_here * 0.3, level as i32 });
            stub_attach.push((first + i - 1) as i32);
            if w.growth.elbow_plane > 0.0 {
                let elbow_up = dir.y < 0.26;
                let angle = radians(roll_between(ed, elbows.z, elbows.w));
                dir = elbow_turned(dir, angle, elbow_up);
                back_at = i + 1 + min((roll(ed) * 2.0) as i64, 1);
                back_angle = angle * roll_between(ed, 0.6, 1.0);
                back_up = !elbow_up;
            } else {
                dir = normalize(turned(dir, radians(roll_between(ed, elbows.z, elbows.w)), roll(ed) * TAU) + up * 0.15);
            }
            thinner *= 0.78;
        }
        let q = p + dir * step;
        // Stopped at the crown's outside and at the house. With Growth.crown_profile on,
        // steer softly along the outer crown instead of hard-chopping crooked limbs early.
        if w.growth.crown_profile.x > 0.0 && !b.free && level > 0 {
            let cr = crown_radius(w, q);
            if cr > 0.92 && level == 1 {
                let to_in = float3 { w.foot.x + w.middle.x - q.x, 0.0, w.foot.z + w.middle.z - q.z };
                let tl = length(to_in);
                if tl > 1e-4 {
                    let pull = clamp((cr - 0.92) * 0.45, 0.0, 0.35);
                    goal = normalize(goal + (to_in / tl) * pull);
                }
            }
            // Gently lift limbs that dip too close to the ground so low scaffolds sweep clear.
            let floor_y = w.foot.y + w.fork * 0.75;
            if q.y < floor_y && level == 1 {
                let lift = clamp((floor_y - q.y) / max(w.fork * 0.5, 1.0), 0.0, 0.5);
                goal = normalize(goal + up * lift);
            }
            guard cr <= 1.38 && q.y <= w.foot.y + w.height * 1.04 && q.y >= w.foot.y + w.height * 0.05 else { break; }
        } else {
            guard level == 0 || inside_crown(w, q, slack) else { break; }
        }
        guard q.z > w.house + WALL_GAP else { break; }
        var rb = b.radius * (1.0 + (tip - 1.0) * (i + 1) / segments) * thinner;
        if level == 0 { rb *= flare(w, q); }
        if t.segments.len < MAX_WHOLE_SEGMENTS {
            t.segments.push(Segment { p, q, radii[i], rb, level as i32 });
        } else {
            t.left_out++;
        }
        p = q;
        points[i + 1] = p;
        dirs[i + 1] = dir;
        radii[i + 1] = rb;
        n = i + 1;
    }
    guard n > 0 else { return; }
    let me = t.limbs.len as i32;
    if t.limbs.len < MAX_LIMBS {
        t.limbs.push(Limb { first as i32, (t.segments.len - first) as i32, level as i32, b.parent, b.attach });
    }
    // The stubs, each a limb of this one's level, where the axis reached them.
    for a, k in stub_attach {
        guard a < (first + n) as i32 && t.segments.len + STUB_PARTS <= MAX_WHOLE_SEGMENTS && t.limbs.len < MAX_LIMBS else { continue; }
        t.limbs.push(Limb { t.segments.len as i32, STUB_PARTS, level as i32, me, a });
        for j in STUB_PARTS { t.segments.push(stubs[k * STUB_PARTS + j]); }
    }
    if level == 4 {
        var leaf_dice = Dice { mixed(b.dice ^ 0x5DEECE66D) };
        if w.growth.plates.x > 0.0 { add_plates(t, w, v, sight, cull, leaf_dice, points, dirs, n, b.tint, b.free, first); }
        else { add_cards(t, w, v, sight, cull, leaf_dice, points, dirs, n, b.tint, b.free, first); }
        return;
    }
    let profile_on = w.growth.crown_profile.x > 0.0;
    let hier = w.growth.hierarchy;
    let clear_in = clamp(w.growth.clear.x, 0.0, 1.0);
    let codom = if level == 0 && w.growth.pipe.z >= 2.0 { clamp(floor(w.growth.pipe.z + 0.5) as i64, 2, 10) } else { 0 };
    var count = h.children[level];
    if codom >= 2 {
        // Codominant crown split: all main stems fan cleanly from the crown-fork zone
        // (no low horizontal wing limbs sticking out below the fork).
        count = codom;
    } else if hier.y > 0.0 && level >= 1 && level <= 3 {
        // Scale child count proportionally to actual grown branch length against a
        // level-typical length so long dominant limbs carry many branches and short ones few.
        let ref_share: f32 = if level == 1 { 0.65 } else if level == 2 { 0.24 } else { 0.09 };
        let ref_len = max(ref_share * w.height, 1.0);
        let grown_len = step * n;
        let ratio_len = clamp(grown_len / ref_len, 0.15, 2.2);
        let eff_ratio = if level == 3 { sqrt(ratio_len) } else { ratio_len };
        let scaled = h.children[level] * (1.0 + (eff_ratio - 1.0) * hier.y);
        let max_kids = if level == 1 { 38 } else if level == 2 { 16 } else { 8 };
        var k = clamp(floor(scaled + 0.5) as i64, 0, max_kids);
        if h.paired[level] && k % 2 == 1 { k = min(k + 1, max_kids); }
        count = k;
    }
    var start = h.start[level];
    // Keep the inner base of major limbs clean of twigs near the trunk fork when clearing is on.
    if clear_in > 0.0 && level == 1 { start = max(start, 0.16 + 0.16 * clear_in); }
    let paired = h.paired[level];
    let first_round = roll(d) * TAU;
    let slots = max(if paired { (count + 1) / 2 } else { count }, 1);
    // The trunk's limbs from the fork to its top, in a spiral; if it stops short of the
    // crown's top (a fork), its last limb leads on.
    let fork_share = clamp(w.fork / b.length, 0.0, 0.95);
    let forks = level == 0 && w.leader * w.height < w.fork * 1.3 + 30.0;
    let lower_cnt = if codom >= 2 { max(count - codom, 0) } else { 0 };
    for c in count {
        let is_codom = codom >= 2 && c >= lower_cnt;
        let slot = if paired { c / 2 } else { c };
        var f = start + (1.0 - start) * (slot + roll_between(d, 0.15, 0.85)) / slots;
        if level == 0 {
            if codom >= 2 {
                if is_codom {
                    let ci = c - lower_cnt;
                    // Cluster codominant stems tightly in the upper crown-fork zone (0.72..1.00).
                    f = 0.72 + 0.28 * (ci + roll_between(d, 0.2, 0.8)) / codom;
                } else {
                    f = fork_share + (0.70 - fork_share) * (c + roll_between(d, 0.25, 0.75)) / max(lower_cnt, 1);
                }
            } else {
                f = fork_share + (1.0 - fork_share) * (slot + roll_between(d, 0.3, 1.0)) / slots;
            }
        }
        let at = f * n;
        let i = min(floor(at) as i64, n - 1);
        let k = at - i;
        let foot = points[i] + (points[i + 1] - points[i]) * k;
        let along = dirs[i + 1];
        let radius_there = radii[i] + (radii[i + 1] - radii[i]) * k;
        let leader = level == 0 && codom < 2 && c == count - 1;
        // Sympodial Y-fork boughs on main limbs (when hierarchy.x > 0): 1-2 strong mid-limb
        // branches split off at acute Y-angles (32-48 deg) with matching reach so limbs
        // bifurcate organically instead of looking like straight poles with side sticks.
        let is_yfork = hier.x > 0.0 && level == 1 && !b.free && count >= 4 && (c == count / 3 || (count >= 8 && c == (count * 2) / 3));
        // The limbs wide low on the trunk, steeper up it, each its own way.
        let high = (f - fork_share) / max(1.0 - fork_share, 0.05);
        let ang_jit: f32 = if level == 0 && (hier.x > 0.0 || codom >= 2) { 8.0 } else { 10.0 };
        let spread_deg = if leader { roll_between(d, 6.0, 14.0) }
                         else if is_codom {
            // Tight ascending V-crotches: inner crown stems steep (12-24 deg)
            // and outer ring stems (30-46 deg) arching into a full rounded dome.
            let ci = c - lower_cnt;
            let inner_cnt = if codom >= 6 { 2 } else { 1 };
            if ci >= codom - inner_cnt { roll_between(d, 12.0, 24.0) }
            else { roll_between(d, 30.0, 46.0) }
        }
                         else if is_yfork { roll_between(d, 32.0, 48.0) }
                         else if level == 0 { limb_angle(w, high) + roll_between(d, -ang_jit, ang_jit) }
                         else { h.angle[level] + roll_between(d, -14.0, 14.0) };
        let tilt = radians(spread_deg);
        let turn = if is_codom {
            let ci = c - lower_cnt;
            let inner_cnt = if codom >= 6 { 2 } else { 1 };
            let outer_cnt = max(codom - inner_cnt, 1);
            if ci >= outer_cnt { (ci - outer_cnt) * PI + PI * 0.35 }
            else { ci * (TAU / outer_cnt) }
        }
                   else if paired { slot * (PI * 0.5) + (c % 2) * PI }
                   else { c * 2.39996 };
        let az_jit: f32 = if level == 0 && (hier.x > 0.0 || codom >= 2) { 0.18 } else { 0.35 };
        let round = first_round + turn + roll_between(d, -az_jit, az_jit);
        var cdir = turned(along, tilt, round);
        // Lateral bough fanning & outward bias (Growth.hierarchy.z): order-2/3 branches fan
        // predominantly to the left and right sides in a sunlit horizontal/arching layer
        // instead of shooting straight down into the ground or back toward the trunk.
        if hier.z > 0.0 && (level == 1 || level == 2) && !b.free {
            let ref_up = if abs(along.y) < 0.92 { up } else { float3 { 1.0, 0.0, 0.0 } };
            let side_h = normalize(cross(ref_up, along));
            let loc_up = cross(along, side_h);
            let side_sign: f32 = if c % 2 == 0 { 1.0 } else { -1.0 };
            let pitch = if is_yfork {
                roll_between(d, 0.08, 0.38)
            } else if paired {
                let alt: f32 = if slot % 2 == 0 { 0.22 } else { -0.10 };
                alt + roll_between(d, -0.16, 0.16)
            } else {
                roll_between(d, -0.14, 0.40)
            };
            let lateral = side_h * (side_sign * cos(pitch)) + loc_up * sin(pitch);
            let fan_dir = normalize(along * cos(tilt) + lateral * sin(tilt));
            let fan_w = clamp(hier.z, 0.0, 1.0);
            cdir = normalize(cdir * (1.0 - fan_w) + fan_dir * fan_w);
            let rad_out = float3 { foot.x - w.foot.x, 0.0, foot.z - w.foot.z };
            let rl = length(rad_out);
            if rl > 1e-4 {
                let out_h = rad_out / rl;
                let inward = -dot(cdir, out_h);
                if inward > 0.0 {
                    cdir = normalize(cdir + out_h * (inward * 1.4 * fan_w));
                }
            }
        }
        // A branch from a level limb's or branch's underside hangs, and its offspring with it.
        let hang_from = if hangs { b.hang_from }
                        else if w.growth.hanging_twigs.x > 0.0 && (level == 1 || level == 2) && !b.free && abs(along.y) < w.growth.hanging_twigs.z && cdir.y < 0.0 { level + 1 }
                        else { -1 };
        // Twigs and branchlets lean out of the crown, toward the light.
        if level >= 2 && hang_from < 0 {
            let out = normalize(foot - (w.foot + w.middle));
            cdir = normalize(cdir + out * 0.35 + up * 0.15);
        }
        // Sibling vigor hierarchy (Growth.hierarchy.x): coherent variation on main limbs
        // (so no crown sector goes bald) and stronger skewed dominance on order-2 sub-limbs.
        var vigor: f32 = 1.0;
        if hier.x > 0.0 && level <= 2 {
            let u = roll(d);
            if level == 0 {
                let spread = 0.78 + 0.54 * u * u;
                vigor = 1.0 + (spread - 1.0) * hier.x;
            } else if is_yfork {
                // Sympodial Y-fork arm reaches out comparably to the parent limb's continuation.
                vigor = 1.45 + 0.35 * u;
            } else {
                let skewed = 0.45 + 1.45 * u * u;
                let amp = if level == 2 { hier.x * 0.55 } else { hier.x };
                vigor = 1.0 + (skewed - 1.0) * amp;
            }
        }
        let shape: f32 = if level == 0 { 1.0 } else if is_yfork { max(1.0 - 0.3 * f, 0.65) } else { 1.0 - 0.45 * f };
        var want = b.length * h.ratio[level] * shape * roll_between(d, 0.8, 1.15) * vigor;
        if level == 0 { want = w.height * 1.2; }
        var length: f32 = 0.0;
        if profile_on && !b.free {
            let arc_boost = w.growth.crown_profile.x;
            let room = crown_ahead(w, foot, cdir, max(want, w.height * 1.2));
            if level == 0 {
                // Low limbs get an optional extra reach boost (Growth.hierarchy.w) for wide-base species.
                let low_boost = if is_codom { 1.0 } else { 1.0 + hier.w * max(1.0 - high * 2.2, 0.0) };
                let base_len = room * arc_boost * roll_between(d, 0.88, 1.04) * vigor * low_boost;
                length = min(base_len, w.height * 1.18);
            } else if level == 1 {
                let min_k: f32 = if is_yfork { 0.75 } else { 0.55 };
                length = min(want, max(room * arc_boost * 1.12, want * min_k));
            } else {
                length = min(want, max(room * arc_boost * 1.12, want * 0.65));
            }
        } else {
            let room = if b.free { want } else { crown_ahead(w, foot, cdir, want) };
            length = if level <= 1 && !b.free { room * roll_between(d, 0.88, 0.98) }
                     else if level == 2 { min(want, room * roll_between(d, 0.8, 0.97)) }
                     else { min(want, room * roll_between(d, 0.8, 1.0) + want * 0.15) };
        }
        let thick = if leader && forks { 1.6 } else { 1.0 };
        let radius = max(radius_there * sqrt(h.share[level] * roll_between(d, 0.75, 1.25)) * thick, if level >= 3 { 0.06 } else { 0.12 });
        let dice = mixed(b.dice ^ ((c + 1) as u64 * 0x9E3779B97F4A7C15));
        // Branches turn colour together: each its own shift from its parent's.
        var tint = b.tint;
        if level == 1 { tint += roll_between(d, -0.4, 0.4); }
        if level == 2 { tint += roll_between(d, -0.25, 0.25); }
        let foot_slack = if b.free { HANG_SLACK } else if profile_on { 1.38 } else { 1.06 };
        let held = inside_crown(w, foot, foot_slack) || level == 0;
        guard length > 1.0 && held else { continue; }
        // Keep interior structural wood open and move fine twigs to the outer crown shell
        // when interior clearing (Growth.clear.x) is on.
        if clear_in > 0.0 && !b.free {
            let cr_foot = crown_radius(w, foot);
            if level == 2 && cr_foot < 0.55 * clear_in && f < 0.55 && roll(d) < 0.85 * clear_in { continue; }
            if level == 3 && cr_foot < 0.72 * clear_in && roll(d) < 0.92 * clear_in { continue; }
        }
        // The core's twigs die back: the leaves stay in the shell.
        if level == 3 && !b.free && crown_depth(w, foot) > w.shell * 1.4 && roll(d) < 0.8 { continue; }
        let child = Part { foot, cdir, length, radius, level + 1, dice, tint, me, b.free, (first + i) as i32, hang_from };
        guard !cull || casts(v, foot, length * WHOLE_REACH + w.leaf * 3.0)
                    || seen(sight, foot, length * WHOLE_REACH + w.leaf * 3.0) else { continue; }
        grow_part(t, w, v, sight, cull, child);
    }
}

// A twig's leaves: a pair at each node, each pair a quarter turn from the last, and the
// tip's pair, sometimes three; on stalks about as long as the blade, the blades turned
// out of the crown and up, as a maple's mosaic. None deep in the crown.
fn add_cards(t: Tree&, w: Whole&, v: View&, sight: Sight&, cull: bool, d: Dice&, points: float3[13]&, dirs: float3[13]&,
             n: i64, tint: f32, free: bool, first: i64) {
    let up = float3 { 0.0, 1.0, 0.0 };
    let sun = normalize(float3 { v.shear.x, v.shear.y, 1.0 });
    let middle = w.foot + w.middle;
    let first_round = roll(d) * TAU;
    let height_share = clamp((points[n].y - w.foot.y) / w.height, 0.0, 1.0);
    // The twig's own tint: the crown's outside and top turn first.
    let outer = clamp(crown_radius(w, points[n]), 0.0, 1.1);
    let twig_tint = clamp(tint + 1.6 * (outer - 0.85) + 0.6 * (height_share - 0.5) + roll_between(d, -0.12, 0.12), 0.0, 2.0);
    // The nodes evenly along the twig's outer four fifths, the last at its tip: each a
    // short shoot's pair of leaves, as on an old tree most leaves are.
    let nodes = TWIG_NODES;
    for node in 1..nodes + 1 {
        let at = (0.2 + 0.8 * node / nodes) * n;
        let i = min(floor(at) as i64, n - 1);
        let p = points[i] + (points[i + 1] - points[i]) * (at - i);
        guard free || crown_depth(w, p) < w.shell else { continue; }
        guard w.leafy >= 1.0 || roll(d) < w.leafy else { continue; }
        let twig = normalize(dirs[i + 1]);
        let pair = if node == nodes && roll(d) < 0.3 { 3 } else { 2 };
        let round0 = first_round + node * (PI * 0.5);
        let deep = if free { 0.3 } else { clamp(crown_depth(w, p) / max(w.shell, 1.0), 0.0, 1.0) };
        let out = normalize(p - middle);
        for k in pair {
            let round = round0 + k * TAU / pair + roll_between(d, -0.25, 0.25);
            // The stalk out from the twig, rising a little, the last pair along the tip.
            let lift = roll_between(d, 0.15, 0.7);
            let side = turned(twig, PI * 0.5, round);
            let toward_tip: f32 = if node == nodes { 0.9 } else { 0.3 };
            let stalk_dir = normalize(side + twig * toward_tip + up * lift);
            // The shade's leaves larger.
            let size = w.leaf * roll_between(d, 0.75, 1.2) * (1.0 + 0.25 * deep);
            let stalk = size * roll_between(d, 0.7, 1.15);
            let base = p + stalk_dir * stalk;
            // The blade faces out and up and a little to the sun, each its own way.
            let goal = normalize(up * 0.7 + out * 0.5 + sun * 0.25);
            var face = normalize(goal + roll_ball(d) * 0.9);
            if dot(face, goal) < 0.0 { face = face * -1.0; }
            // Along the stalk's way, sagging, in the blade's plane.
            var along = stalk_dir + up * -0.45;
            along = along - face * dot(along, face);
            let al = length(along);
            along = if al > 1e-3 { along / al } else { turned(face, PI * 0.5, round) };
            let width = size * roll_between(d, 1.05, 1.25);
            let kind = min((roll(d) * LEAF_KINDS) as i64, LEAF_KINDS - 1);
            let leaf_tint = clamp(twig_tint + roll_between(d, -0.08, 0.08), 0.0, 2.0);
            let mid = base + along * (size * 0.5);
            guard base.z > w.house + WALL_GAP && mid.z - size > w.house + WALL_GAP else { continue; }
            let cast = casts(v, mid, size);
            guard !cull || cast || seen(sight, mid, size) else { continue; }
            if t.cards.len < MAX_CARDS {
                t.cards.push(Card { p, base, along, face, size, width, kind as i32, leaf_tint, (first + i) as i32 });
            } else {
                t.left_out++;
            }
            if cast && on_holes(v, on_map(v, mid), size) {
                let across = cross(face, along);
                keep_leaf(t, Leaf { mid, size, map_dir(v, along) * (size * 0.5), map_dir(v, across) * (width * 0.5), kind as i32 });
            }
        }
    }
}

// How many parts of each level a tree has, for the tests and the notes.
fn limbs_at(t: Tree&, level: i64) -> i64 {
    var n = 0;
    for &l in t.limbs { if l.level == level { n++; } }
    return n;
}
