namespace shaders;

// The view out of the library's windows: the sky, the park's band, and the oak.

// The view out of the library's windows (model3d::view_out), turned with the room as
// ROOM_VERT turns it: the sky's vertices are directions, put round the eye so it shows no
// parallax; the band and the oak drawn eight times nearer the eye, inside the far plane,
// which leaves the picture as it is. Depth is neither tested nor written.
let OUTSIDE_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 1) in vec3 a_normal;
    layout(location = 2) in vec2 a_uv;
    layout(location = 3) in vec2 a_extra;          // occlusion, material
    layout(location = 0) out vec3 v_dir;
    layout(location = 1) out vec2 v_uv;
    layout(location = 2) out float v_mat;
    vec3 turned(vec3 a) {
        vec2 xz = room_axes.xy * a.x + room_axes.zw * a.z;
        return vec3(xz.x, a.y, xz.y);
    }
    void main() {
        bool sky = a_extra.y < 12.5;
        // The normal is zero: read so the attributes keep mesh::Vertex's layout.
        vec3 w = turned(a_pos + a_normal);
        vec3 pos = sky ? eye.xyz + w * 200.0 : eye.xyz + (w - eye.xyz) * 0.125;
        v_dir = sky ? w : w - eye.xyz;
        v_uv = a_uv;
        v_mat = a_extra.y;
        gl_Position = view_proj * vec4(pos, 1.0);
        // Pin sky, lawn, band, and far cards to far depth behind the room so early-Z rejects
        // pixels covered by opaque room geometry while keeping mesh painter order among layers.
        gl_Position.z = gl_Position.w * 0.99995;
    #ifdef OUTSIDE_BUSH
        // The bushes after the woods' impostors, at their depth, behind the room.
        gl_Position.z = gl_Position.w * 0.9999;
    #endif
    #ifdef OUTSIDE_MOUND
        // The oak's mound again after the oak, at the depth the oak's own squeeze gives its
        // true place (TREE_FN's tree_depth), so its front hides the trunk's foot.
        vec4 real = view_proj * vec4(w, 1.0);
        float z = real.z / real.w;
        gl_Position.z = min(z, mound_depth.x + (z - mound_depth.x) * mound_depth.y) * gl_Position.w;
    #endif
    }
    """;
// OUTSIDE_VERT for the bushes at the woods' edges (render3d_gpu's draw_bushes).
let OUTSIDE_BUSH = "#define OUTSIDE_BUSH 1\n";
// OUTSIDE_VERT for the oak's mound (render3d_gpu's draw_mound): its depth the oak's.
let OUTSIDE_MOUND = """
    #define OUTSIDE_MOUND 1
    layout(set = FRAME_SET, binding = 1) uniform MoundDepth { vec4 mound_depth; };
    """;

// The view out's textures, before LIGHT_FN, which reads the tree's map (OUTSIDE_FRAG's
// tree_seen): the band, the oak, the tree as the sun sees it.
let OUTSIDE_HEAD = """
    layout(set = 2, binding = 0) uniform sampler2D band;
    layout(set = 2, binding = 1) uniform sampler2D oak;
    layout(set = 2, binding = 2) uniform sampler2D tree_map;
    #ifdef PARK
    layout(set = 2, binding = 3) uniform sampler2D park_grass;
    layout(set = 2, binding = 4) uniform sampler2D park_leaf;
    layout(set = 2, binding = 5) uniform sampler2D park_nrm;
    layout(set = 2, binding = 6) uniform sampler2D sun_tiles;
    layout(set = 2, binding = 7) uniform sampler2D sun_map;
    layout(set = 2, binding = 8) uniform sampler2D park_grounding;
    layout(set = 2, binding = 9) uniform sampler2D park_refl;
    #endif
    """;

// The view out, unlit, its own exposure (Outside.exposure.x, rooms::Room.outside) through
// the room's tonemap and grade, dimmed with the board (screen.z). The sky is
// design/manor/outside/park.py's, worked out here round the sun (light_dir): a zenith blue
// paling to the horizon, warmer toward the sun, its glow, then the sun's disc and the
// haze's halo round it; below the horizon a plain lawn, darker toward the house, which the
// band's own lawn covers but under its foot. The band and the oak are premultiplied in
// linear light and sampled as sRGB, so their crowns blend with no dark fringe. A level of
// noise breaks the sky's bands.
let OUTSIDE_FRAG = """
    layout(location = 0) in vec3 v_dir;
    layout(location = 1) in vec2 v_uv;
    layout(location = 2) in float v_mat;
    layout(location = 0) out vec4 result;
    // exposure: x the exposure; y the sun disc's brightness over the sky's, linear; z in the
    // floor's mirror, its exposure; w the sun's veil's strength (render3d::sun_veil, 1 as
    // made). The sun's look (render3d::SunLook): sun_disc x the disc's radius (degrees), y
    // its limb's darkening (the linear law's u), z its edge's softness (degrees, over a
    // pixel); sun_glare the haze's halo, x and y its tight core's strength and width
    // (degrees), z and w its wider glow's; sun_tree x the tree outside against the sky, the
    // power its light through is taken to (0 none, 1 as the map, more denser), y how far
    // from the sun (degrees), z its leaves' back light, w
    // how sharp: the distance along the view it is looked up from (world units).
    // sky_gain: x the sky's gain over the pictures' (render3d::outside_sky: the season's air's
    // sky over the painted one, 1 as made).
    // aureole_a, aureole_b: the sky by the sun the painted sky lacks, two Gaussians in the angle
    // from it (rgb, w the width in degrees; render3d::outside_aureole, the season's air's; 0 none).
    // sun_x, sun_y, sun_k: the park's sun map's frame (render3d::ParkSunGpu): the sun's view's
    // right and up in the park's frame, w the map's u0 and v0; k xy 1/du and 1/dv, z 1 where the
    // map is made. sun_maple: the maple's tile's centre in the park's frame and half size, 0 none.
    layout(set = 3, binding = 1) uniform Outside { vec4 exposure; vec4 sun_disc; vec4 sun_glare; vec4 sun_tree; vec4 sky_gain;
                                               vec4 aureole_a; vec4 aureole_b; vec4 sun_x; vec4 sun_y; vec4 sun_k;
                                               vec4 sun_maple; };
    // The haze's broad veil round the sun, some 10° (the forward scattering a low autumn
    // sun shows through the air), over the halo's two narrower terms.
    const float SUN_VEIL = 0.5;
    const vec3 ZENITH = vec3(0.28, 0.44, 0.72);
    const vec3 HOR_COOL = vec3(0.62, 0.70, 0.82);
    const vec3 HOR_WARM = vec3(0.98, 0.82, 0.56);
    const vec3 CORE = vec3(1.0, 0.9529, 0.8392);
    const vec3 LAWN = vec3(0.37, 0.305, 0.09);
    vec3 decode(vec3 c) {
        return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
    }
    vec3 encode(vec3 c) {
        c = clamp(c, 0.0, 1.0);
        return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
    }
    // The sky's air toward d, linear: its colours without the sun's disc, halo and aureole
    // (the light the sky sheds and the haze's colour; task 134 step 3: with those, the haze
    // toward a low sun washed the woods there pale).
    vec3 sky_air(vec3 d) {
        vec3 s = normalize(light_dir.xyz);
        float el = degrees(asin(clamp(d.y, -1.0, 1.0)));
        float ang = degrees(acos(clamp(dot(d, s), -1.0, 1.0)));
        float warm = exp(-(ang / 45.0) * (ang / 45.0));
        vec3 c = mix(mix(HOR_COOL, HOR_WARM, warm), ZENITH, clamp(el / 40.0, 0.0, 1.0));
        c += (CORE - c) * exp(-(ang / 7.0) * (ang / 7.0));
        vec3 ground = LAWN * (1.0 - 0.35 * clamp(-el / 30.0, 0.0, 1.0));
        c = mix(c, ground, clamp(-el, 0.0, 1.0));
        return decode(c);
    }
    // The sky toward d, linear.
    vec3 sky(vec3 d) {
        vec3 s = normalize(light_dir.xyz);
        float el = degrees(asin(clamp(d.y, -1.0, 1.0)));
        float ang = degrees(acos(clamp(dot(d, s), -1.0, 1.0)));
        vec3 c = sky_air(d);
        // The sun's disc, darker toward its limb, its edge over a pixel or softer, and the
        // haze's halo round it: a tight core, a wider glow, the broad veil.
        float px = max(fwidth(ang), 1e-3);
        float edge = max(px, sun_disc.z);
        float r = sun_disc.x;
        float disc = 1.0 - smoothstep(r - 0.5 * edge, r + 0.5 * edge, ang);
        float mu = sqrt(max(1.0 - (ang / r) * (ang / r), 0.0));
        disc *= 1.0 - sun_disc.y * (1.0 - mu);
        float core = sun_glare.x * exp(-(ang / sun_glare.y) * (ang / sun_glare.y));
        float glow = sun_glare.z * exp(-(ang / sun_glare.w) * (ang / sun_glare.w));
        float halo = core + glow + exposure.w * SUN_VEIL * exp(-(ang / 10.0) * (ang / 10.0));
        vec3 aureole = aureole_a.rgb * exp(-(ang / max(aureole_a.w, 1e-3)) * (ang / max(aureole_a.w, 1e-3)))
                     + aureole_b.rgb * exp(-(ang / max(aureole_b.w, 1e-3)) * (ang / max(aureole_b.w, 1e-3)));
        return c + ((disc * exposure.y + halo) * decode(CORE) + aureole) * step(0.0, el);
    }
    // The tree outside (trees.goose's, its map as the sun sees it) seen against the sky from
    // the eye along d, near the sun only (sun_tree.y degrees, fading over the last third), where
    // the map's view is the sun's: how much of the sky shows through (1 all), and the leaves'
    // light where they cover it, backlit toward the sun.
    vec4 tree_seen(vec3 d) {
        vec3 s = normalize(light_dir.xyz);
        float ang = degrees(acos(clamp(dot(d, s), -1.0, 1.0)));
        float near = 1.0 - smoothstep(0.67 * sun_tree.y, sun_tree.y, ang);
        vec2 nw = -room_axes.zw;
        float toward = dot(d.xz, nw);
        if (sun_tree.x <= 0.0 || near <= 0.0 || tree.x <= 0.0 || toward < 0.05) return vec4(0.0, 0.0, 0.0, 1.0);
        // Taken from sun_tree.w along the view (world units), which leaves where it lands in
        // the map as it is and blurs it less, as the map blurs with the distance from the tree.
        vec2 tr = tree_light(eye.xyz + d * sun_tree.w, d, nw, room_axes.xy, toward);
        float open = mix(1.0, pow(max(tr.x * tr.y, 1e-4), sun_tree.x), near);
        // Lit through from behind: the leaves' share of the sun forward, warm; the limbs dark.
        float leafy = (1.0 - tr.y) / max(2.0 - tr.x - tr.y, 1e-3);
        vec3 back = decode(vec3(0.62, 0.42, 0.12)) * (0.12 + sun_tree.z * exp(-(ang / 5.0) * (ang / 5.0)));
        vec3 wood = decode(vec3(0.16, 0.12, 0.09)) * 0.4;
        return vec4(mix(wood, back, leafy) * (1.0 - open), open);
    }
    """;

// OUTSIDE_FRAG's main, apart so the light tuner's park (PARK_FN) goes between.
let OUTSIDE_MAIN = """
    void main() {
    #ifdef PARK
        vec2 park_fw = fwidth(v_uv);
    #endif
        vec4 t;
        if (v_mat < 12.5) t = vec4(sky(normalize(v_dir)) * sky_gain.x, 1.0);
        else if (v_mat < 13.5) {
    #ifdef PARK
            t = park_band(v_uv);
    #else
            // The band's ends faded over 2°, for the views along the wall.
            t = texture(band, v_uv) * smoothstep(0.0, 0.0156, min(v_uv.x, 1.0 - v_uv.x));
    #endif
        }
    #ifdef PARK
        else if (v_mat > 14.5) t = park_ground(v_uv, normalize(v_dir), length(v_dir), max(park_fw.x, park_fw.y), v_mat);
    #endif
        else t = texture(oak, v_uv);
        vec3 c = t.rgb / max(t.a, 1e-4) * exposure.x;
        if (sun_tree.x > 0.0 && exposure.z <= 0.0) {
            vec4 leaves_seen = tree_seen(normalize(v_dir));
            c = c * leaves_seen.a + leaves_seen.rgb * exposure.x;
        }
        if (exposure.z > 0.0) {
            // In the floor's mirror: the light itself (TONE_FN's mirror_light), z times
            // the look's, whose exposure is set through the tonemap's shoulder, where the
            // sky reads white whatever it is: a clear sky by a low sun is some 13 times a
            // sunlit dark oak floor, the look's about 3.
            result = vec4(mirror_light(c * exposure.z) * t.a, t.a);
            return;
        }
    #ifdef HDR_OUT
        result = vec4(room_toe(c) * t.a, t.a);
    #else
        c = tonemap(c) * vec3(1.02, 1.0, 0.97);
        float n = fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
        result = vec4((encode(c) + n / 255.0) * t.a * (1.0 - screen.z), t.a);
    #endif
    }
    """;

// The park's sun map (render3d::ParkSunGpu) at the ground point p (the park's frame,
// metres) for the sun s: the woods, the oak and the far trees as the sun sees them, each
// ray's light the product of the crowns it crossed, softened MAP_BLUR metres; then the
// maple's own tile, finer, its penumbra growing with the distance along the ray from p to
// the nearest leaf or limb (the tile's g, 0 at the sphere's sunward side, 1 at its back).
// Its textures and sun_x, sun_y, sun_k, sun_maple are the including shader's: PARK_FN's
// Outside block, or the near ground's ParkSun (NEAR_SUN_HEAD).
let PARK_SUN_FN = """
    const float MAP_BLUR = 0.6;
    const float SUN_DENSITY = 0.9;
    const float SUN_PENUMBRA = 0.012;
    const vec2 SUN_MAPLE_TILE = vec2(0.0, 2.0);
    float park_sun_map(vec3 p, vec3 s) {
        if (sun_k.z <= 0.0) return 1.0;
        float lit = 1.0;
        vec2 m = vec2((dot(p, sun_x.xyz) - sun_x.w) * sun_k.x, (dot(p, sun_y.xyz) - sun_y.w) * sun_k.y);
        if (m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0) {
            float texel = 1.0 / (sun_k.x * 4096.0);
            lit = textureLod(sun_map, m, max(log2(MAP_BLUR / texel), 0.0)).r;
        }
        if (sun_maple.w > 0.0) {
            vec3 q = p - sun_maple.xyz;
            vec2 t = vec2(dot(q, sun_x.xyz), dot(q, sun_y.xyz)) / sun_maple.w;
            if (abs(t.x) < 1.0 && abs(t.y) < 1.0) {
                vec2 uv = (SUN_MAPLE_TILE + vec2(0.5 + 0.5 * t.x, 0.5 - 0.5 * t.y)) / vec2(4.0, 3.0);
                float texel = 2.0 * sun_maple.w / 512.0;
                float near = textureLod(sun_tiles, uv, 1.0).g;
                float along = max(sun_maple.w * (1.0 - 2.0 * near) - dot(q, s), 0.0);
                float a = textureLod(sun_tiles, uv, max(log2(max(along * SUN_PENUMBRA, 1e-3) / texel), 0.0)).r;
                lit *= 1.0 - SUN_DENSITY * a;
            }
        }
        return lit;
    }
    """;

// The light tuner's park on the ground (render3d::park_ground; task 109's look test),
// between OUTSIDE_FRAG and OUTSIDE_MAIN, which calls it under PARK. The lawn
// (model3d::view_out's, its uv the place in metres from the middle window, y into the
// room) shaded with no blades, which are under a pixel from the room: one plain colour, its
// glow looking toward the low sun, its paler tips at a grazing angle; autumn's
// fallen leaves over it, thicker under the crowns; lit by the key's sun and the sky in the
// band's own units, so the view out's exposure and tonemap take it as they take the band.
// The trees' cards (view_out::PARK_TREES) are the oak's picture tinted, each darkening the
// lawn under its crown and round its trunk's foot and casting its own picture's shadow
// along the sun; the band casts its trees' shadow too. With the grove (PARK_GROVE) every
// tree's shadow comes from the park's sun map instead (PARK_SUN_FN). The park's frame: x to the right
// looking out, y up from the lawn, z into the room, metres. Its parts switched off one at a
// time by PARK_NO_SHADING, PARK_NO_LEAVES, PARK_NO_GROUNDING, PARK_NO_SHADOWS.
let PARK_FN = """
    // view_out's measures: a metre in world units; the band's cylinder (metres round the
    // middle window, degrees either side), its rows' heights over the lawn, and the rows
    // its foot (BAND_FOOT: x the trunks' row 1.6 m up, above the blur that smeared the
    // foot into the lawn, y the lawn's level) and how dark its woods are at their foot; the
    // oak's picture's width over its
    // height and its trunk's foot over the picture's foot as a share of its height.
    const float PARK_METRE = 30.48;
    const float BAND_R = 122.0;
    const float BAND_DEEP = 170.0;
    const float BAND_HALF = 64.0;
    // The band's picture laid along the far shore's curve: its middle at BAND_MID degrees
    // (the water's middle), as many metres of curve a picture's width as on the cylinder it
    // was made for (BAND_SPAN), mirrored past its ends, where the side woods hide the seam.
    const float BAND_MID = -5.0;
    const float BAND_SPAN = 245.74;
    const float BAND_LOW = -14.05;
    const float BAND_TOP = 26.26;
    const vec2 BAND_FOOT = vec2(0.611, 0.650);
    const float WOODS_FOOT = 0.8;
    const float OAK_ASPECT = 1.49;
    const float OAK_SINK = 0.03;
    // The trees' cards (view_out::PARK_TREES, kept equal) for the non-grove park mode; under
    // PARK_GROVE grounding is read from park_grounding and lake reflections from park_refl.
    #ifndef PARK_GROVE
    const int CARDS = 7;
    const vec4 CARD[7] = vec4[7](vec4(6.0, 100.0, 16.0, 2.0), vec4(-18.0, 88.0, 18.0, 1.0), vec4(22.0, 70.0, 20.0, 0.0),
                                 vec4(40.0, 48.0, 16.0, 3.0), vec4(-6.0, 50.0, 12.0, 4.0), vec4(30.0, 30.0, 10.0, 5.0),
                                 vec4(-40.0, 18.0, 13.0, 6.0));
    #endif
    // 2D grounding map bounds (view_out::GROUND_MAP_*).
    const float GROUND_MAP_X0 = -140.0;
    const float GROUND_MAP_SPAN_X = 280.0;
    const float GROUND_MAP_Y0 = 0.0;
    const float GROUND_MAP_SPAN_Y = 152.0;
    const vec3 CARD_TINT[7] = vec3[7](vec3(1.0, 1.0, 1.0), vec3(0.78, 0.86, 0.66), vec3(0.95, 0.78, 0.60),
                                      vec3(1.04, 0.96, 0.72), vec3(0.86, 0.90, 0.70), vec3(0.98, 0.84, 0.62),
                                      vec3(0.90, 0.88, 0.76));
    // The light on the lawn in the band's units (its painted lawn's linear colour as lit):
    // the low sun's colour and strength, the sky's from straight up; the sun wrapped round
    // the blades; the glow through them looking toward the sun (its strength, how tight,
    // its tint); the tips' share seen at a grazing angle.
    const vec3 SUN_LIGHT = vec3(1.0, 0.78, 0.48);
    const float SUN_K = 1.9;
    const float SKY_K = 0.5;
    const float WRAP = 0.6;
    const float GLOW_K = 0.45;
    const float GLOW_POW = 4.0;
    const vec3 GLOW_TINT = vec3(1.3, 1.25, 0.45);
    const float GRAZE_K = 0.45;
    // The haze toward the horizon's sky with distance: metres to its 63%, its most, and
    // the sky's share as its colour (the band's own haze is darker than the sky).
    const float HAZE_M = 400.0;
    const float HAZE_MAX = 0.4;
    const float HAZE_SKY = 0.6;
    // The grass (sRGB): the band's lit lawn, a greener hue of about its brightness it
    // drifts toward (at most HUE_DRIFT, over HUE_M metres), the tips.
    const vec3 LAWN_PLAIN = vec3(0.45, 0.43, 0.16);
    const vec3 LAWN_GREENER = vec3(0.42, 0.43, 0.16);
    const float HUE_DRIFT = 0.25;
    const float HUE_M = 60.0;
    const vec3 GRASS_TIPS = vec3(0.66, 0.62, 0.36);
    // Grounding: the sky light kept under a crown (its radius a share of the card's width),
    // and the darker ring round a trunk's foot (its radius a share of the tree's height).
    const float CROWN_R = 0.34;
    const float UNDER = 0.7;
    const float RING_R = 0.08;
    const float RING_K = 0.6;
    // The shadows: how dense a crown is, and the penumbra's spread a metre along the ray
    // (the sun's disc and the leaves' scatter, radians).
    const float CROWN_DENSITY = 0.88;
    const float PENUMBRA = 0.012;
    // The band's shadow: how many shafts of light come through the tree line across the
    // band, and how dense it is in a shaft.
    const float BAND_SHAFTS = 140.0;
    const float BAND_OPEN = 0.35;
    // Seamless baked ground tile size in metres (view_out::GROUND_TILE).
    const float GROUND_TILE = 2.4;
    // The leaves: their cover in the open, more under the crowns, near the house and
    // hero maple (at (-1.5, -7.6) on the left pier side), and toward the band's foot.
    const float LEAF_BASE = 0.08;
    const float LEAF_UNDER = 0.88;
    const float LEAF_HOUSE = 0.82;
    const float LEAF_NEAR = 7.0;
    const float LEAF_FAR = 38.0;
    const float LEAF_WARP = 0.40;
    const float LEAF_DRIFT = 0.55;
    const vec2 LEAF_DRIFT_M = vec2(15.0, 6.5);
    const vec2 HERO_MAPLE_AT = vec2(-2.2, -7.6);
    const float LEAF_RIM = 1.1;
    // The layout's ground (task 134, build/notes/park-plan/tables.py from layout.json), in
    // metres every 5 m across from its X0: the lake's near shore, metres out, and the two
    // woods' near edges.
    const float SHORE_X0 = -100.0;
    const int SHORE_N = 40;
    const float SHORE[40] = float[40](112.9, 110.1, 108.3, 107.9, 108.4, 108.3, 108.8, 109.2, 108.9, 108.6, 106.5, 103.8, 99.3, 95.7, 92.2, 89.5, 87.9, 90.0, 91.7, 93.1, 94.1, 94.5, 94.3, 93.8, 93.1, 92.5, 92.6, 95.0, 99.4, 103.6, 106.9, 110.2, 111.7, 112.7, 113.1, 112.7, 112.1, 112.1, 113.1, 113.9);
    const float EDGE_L_X0 = -115.0;
    const int EDGE_L_N = 20;
    const float EDGE_L[20] = float[20](80.4, 81.8, 81.2, 80.8, 80.8, 79.6, 78.6, 77.4, 75.8, 73.6, 71.6, 71.3, 72.4, 73.6, 75.3, 78.7, 83.0, 83.8, 83.8, 85.0);
    const float EDGE_R_X0 = 30.0;
    const int EDGE_R_N = 18;
    const float EDGE_R[18] = float[18](87.8, 88.3, 82.6, 76.3, 75.7, 74.9, 74.2, 74.1, 74.6, 74.6, 74.9, 73.7, 72.6, 71.4, 70.6, 69.6, 68.8, 68.8);
    // The road's half width (7 m wide), and the leaves swept from its middle.
    const vec2 ROAD_HALF = vec2(3.1, 4.0);
    const vec2 ROAD_SWEPT = vec2(2.5, 3.6);
    // Under the woods: the sky kept under their canopy, the sun's share through it, the
    // litter's colour (sRGB) and share over the grass, the leaves added.
    const float WOODS_SKY = 0.74;
    const float WOODS_SUN = 0.1;
    // The bushes at the woods' edges, in their shade: their light against an open tree's.
    const vec3 BUSH_SHADE = vec3(0.26, 0.31, 0.22);
    const vec3 LITTER = vec3(0.36, 0.26, 0.14);
    const float LITTER_K = 0.7;
    const float WOODS_LEAVES = 0.75;

    vec3 to_park(vec3 w) { return vec3(dot(w.xz, room_axes.xy), w.y, dot(w.xz, room_axes.zw)); }
    vec2 park_toward(float deg) {
        float a = radians(deg);
        return vec2(sin(a), -cos(a));
    }
    float park_hash(vec2 p) {
        vec3 p3 = fract(vec3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.x + p3.y) * p3.z);
    }
    float park_noise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        vec2 u = f * f * (3.0 - 2.0 * f);
        return mix(mix(park_hash(i), park_hash(i + vec2(1.0, 0.0)), u.x),
                   mix(park_hash(i + vec2(0.0, 1.0)), park_hash(i + vec2(1.0, 1.0)), u.x), u.y);
    }
    // Noise of `freq` cycles a metre, faded to its mean where a pixel's footprint `fw`
    // (metres) covers a cycle.
    float park_octave(vec2 at, float freq, float fw, float seed) {
        float n = park_noise(at * freq + seed);
        return mix(n, 0.5, smoothstep(0.3, 0.9, fw * freq));
    }

    // The far shore's forest: how far out it stands at az degrees (view_out::band_reach,
    // kept equal), and the length of its curve from straight out, metres (cos^8 integrated).
    float park_band_r(float az) {
        float c = cos(radians(az));
        c *= c;
        c *= c;
        return BAND_R + BAND_DEEP * c * c;
    }
    float park_band_arc(float az) {
        float x = radians(az);
        return BAND_R * x + BAND_DEEP / 128.0 * (35.0 * x + 28.0 * sin(2.0 * x) + 7.0 * sin(4.0 * x)
                                                 + 4.0 / 3.0 * sin(6.0 * x) + sin(8.0 * x) / 8.0);
    }
    // The band's picture's column at az degrees.
    float park_band_u(float az) {
        float u = 0.5 + (park_band_arc(az) - park_band_arc(BAND_MID)) / BAND_SPAN;
        return 1.0 - abs(1.0 - abs(u));
    }

    // The band, its mesh's uv linear in angle: its picture along the curve, the ends faded
    // over 2° for the views along the wall. Below the trunks' row the picture's blurred foot
    // and painted lawn are replaced by that row drawn on down (the trunks, sharp in height),
    // a little darker toward the ground, ending sharp on our lawn.
    vec4 park_band(vec2 uv) {
        float u = park_band_u(-BAND_HALF + 2.0 * BAND_HALF * uv.x);
        float ends = smoothstep(0.0, 0.0156, min(uv.x, 1.0 - uv.x));
        vec2 du = vec2(dFdx(u), dFdy(u));
        vec4 t;
        if (uv.y > BAND_FOOT.x) {
            t = textureLod(band, vec2(u, BAND_FOOT.x), 0.0);
            t.rgb *= mix(1.0, WOODS_FOOT, smoothstep(BAND_FOOT.x, BAND_FOOT.y, uv.y));
        } else t = textureGrad(band, vec2(u, uv.y), vec2(du.x, dFdx(uv.y)), vec2(du.y, dFdy(uv.y)));
        return t * ends * (1.0 - smoothstep(BAND_FOOT.y, BAND_FOOT.y + 0.002, uv.y));
    }

    // The ground tables' value at x metres across (clamped at their ends).
    float park_shore(float x) {
        float f = clamp((x - SHORE_X0) / 5.0, 0.0, float(SHORE_N - 1));
        int i = min(int(f), SHORE_N - 2);
        return mix(SHORE[i], SHORE[i + 1], f - float(i));
    }
    float park_edge_l(float x) {
        float f = clamp((x - EDGE_L_X0) / 5.0, 0.0, float(EDGE_L_N - 1));
        int i = min(int(f), EDGE_L_N - 2);
        return mix(EDGE_L[i], EDGE_L[i + 1], f - float(i));
    }
    float park_edge_r(float x) {
        float f = clamp((x - EDGE_R_X0) / 5.0, 0.0, float(EDGE_R_N - 1));
        int i = min(int(f), EDGE_R_N - 2);
        return mix(EDGE_R[i], EDGE_R[i + 1], f - float(i));
    }
    // How much of the ground at `at` lies under the woods: behind either wood's near edge,
    // softened and wobbled a few metres, the left wood ending at its lake side (-20 m
    // across), the right beginning at its (33 m).
    float park_woods(vec2 at, float fw) {
        float out_m = -at.y;
        float wob = 3.0 * (park_noise(at * 0.09 + 31.0) - 0.5) + 1.4 * (park_octave(at, 0.35, fw, 17.0) - 0.5);
        float l = smoothstep(-1.5, 3.0, out_m + wob - park_edge_l(at.x)) * (1.0 - smoothstep(-22.0, -18.0, at.x));
        float r = smoothstep(-1.5, 3.0, out_m + wob - park_edge_r(at.x)) * smoothstep(29.0, 34.0, at.x);
        // Behind the far shore's forest and past the band's ends, fields.
        float far = 1.0 - smoothstep(0.0, 12.0, length(at) - park_band_r(degrees(atan(at.x, out_m))));
        return max(l, r) * far;
    }

    // How far the park's ground rises over the lawn's level at `at`, metres (view_out::ground_m and mound_m,
    // kept equal): level near the house and at the lake, a very gentle swell between, rising
    // under the woods, and the mound round the solitary oak's roots.
    const float SWELL_M = 0.0;
    const vec2 WOODS_RISE = vec2(0.8, 0.4);
    const vec2 OAK_FOOT = vec2(6.0627, -57.6823);
    const float MOUND_M = 0.3;
    const float MOUND_R = 2.6;
    const float MOUND_ROOTS = 5.0;
    float park_rise(vec2 at) {
        float x = at.x;
        float out_m = -at.y;
        float open_k = smoothstep(14.0, 34.0, out_m);
        float shore = park_shore(x);
        float dry = 1.0 - smoothstep(shore - 14.0, shore - 3.0, out_m);
        float swell = SWELL_M * (0.6 * sin(x * 0.071 + out_m * 0.043 + 1.3) + 0.4 * sin(-x * 0.038 + out_m * 0.083 + 4.1));
        float right = smoothstep(64.0, 82.0, out_m) * smoothstep(26.0, 42.0, x);
        float left = smoothstep(67.0, 84.0, out_m) * (1.0 - smoothstep(-26.0, -14.0, x));
        float woods = right * WOODS_RISE.x * (0.75 + 0.25 * sin(x * 0.21 + out_m * 0.17))
                    + left * WOODS_RISE.y * (0.7 + 0.3 * sin(x * 0.19 - out_m * 0.23));
        vec2 q = at - OAK_FOOT;
        float d = length(q);
        float roots = 1.0 + 0.4 * cos(MOUND_ROOTS * atan(q.y, q.x) + 0.7) * smoothstep(0.5, 1.6, d);
        float k = d / (MOUND_R * roots);
        return (swell + woods) * open_k * dry + MOUND_M * exp(-k * k);
    }
    // Its normal (the park's frame), from its slope over half a metre.
    vec3 park_rise_n(vec2 at, float h) {
        float hx = park_rise(at + vec2(0.5, 0.0));
        float hz = park_rise(at + vec2(0.0, 0.5));
        return normalize(vec3(-(hx - h) * 2.0, 1.0, -(hz - h) * 2.0));
    }

    // How much of the sun s reaches the lawn at p: with the grove the park's sun map; else the
    // cards' pictures cast along the ray, each read over its penumbra, and the band's trees
    // where the ray meets its cylinder.
    float park_sun(vec3 p, vec3 s) {
        if (s.y <= 0.0) return 0.0;
        float lit = 1.0;
    #ifndef PARK_NO_SHADOWS
    #ifdef PARK_GROVE
        lit = park_sun_map(p, s);
    #else
        for (int k = 0; k < CARDS; k++) {
            vec4 c = CARD[k];
            vec2 n = park_toward(c.x);
            vec2 side = park_toward(c.x + 90.0);
            float sn = dot(s.xz, n);
            if (abs(sn) < 1e-3) continue;
            float along = dot(n * c.y - p.xz, n) / sn;
            if (along <= 0.0) continue;
            vec3 q = p + s * along;
            float w = c.z * OAK_ASPECT;
            vec2 uv = vec2(dot(q.xz - n * c.y, side) / w + 0.5, 1.0 - q.y / c.z - OAK_SINK);
            if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) continue;
            vec2 r = along * PENUMBRA / vec2(w, c.z);
            float a = 0.25 * (textureLod(oak, uv + r * vec2(0.7, 0.3), 0.0).a + textureLod(oak, uv - r * vec2(0.7, 0.3), 0.0).a
                            + textureLod(oak, uv + r * vec2(-0.3, 0.7), 0.0).a + textureLod(oak, uv - r * vec2(-0.3, 0.7), 0.0).a);
            lit *= 1.0 - CROWN_DENSITY * a;
        }
        // The band: where the ray meets its curve, found as a circle's three times over.
        float hh = max(dot(s.xz, s.xz), 1e-6);
        float b = dot(p.xz, s.xz);
        float reach = park_band_r(degrees(atan(p.x, -p.z)));
        float here = reach;
        float along = 0.0;
        vec3 q = p;
        for (int i = 0; i < 3; i++) {
            float cc = dot(p.xz, p.xz) - reach * reach;
            along = (-b + sqrt(max(b * b - hh * cc, 0.0))) / hh;
            q = p + s * along;
            reach = park_band_r(degrees(atan(q.x, -q.z)));
        }
        float qaz = degrees(atan(q.x, -q.z));
        vec2 uv = vec2(park_band_u(qaz), (BAND_TOP - q.y) / (BAND_TOP - BAND_LOW));
        float qk = (qaz + BAND_HALF) / (2.0 * BAND_HALF);
        if (along > 0.0 && qk > 0.0 && qk < 1.0 && uv.y > 0.0) {
            vec2 r = vec2(along * PENUMBRA / BAND_SPAN, 0.0);
            float a = 0.5 * (textureLod(band, uv + r, 0.0).a + textureLod(band, uv - r, 0.0).a);
            // The tree line is no wall: light comes through between its trunks in shafts.
            float gaps = smoothstep(0.35, 0.75, park_noise(vec2(qk * BAND_SHAFTS, 3.7)));
            lit *= 1.0 - mix(CROWN_DENSITY, BAND_OPEN, gaps) * a;
        }
        // Behind the band the lawn runs on under its trees, in their shade with the same
        // shafts.
        float paz = degrees(atan(p.x, -p.z));
        float u = (paz + BAND_HALF) / (2.0 * BAND_HALF);
        float gaps = smoothstep(0.35, 0.75, park_noise(vec2(u * BAND_SHAFTS, 3.7)));
        float behind = smoothstep(here - 1.5, here, length(p.xz)) * (1.0 - smoothstep(BAND_HALF - 4.0, BAND_HALF, abs(paz)));
        lit *= 1.0 - mix(CROWN_DENSITY, BAND_OPEN, gaps) * behind;
    #endif
    #endif
        return lit;
    }

    // A far tree's card (view_out::forest_cards): the grove's baked albedo, premultiplied by
    // its coverage, lit flat by the sky and the sun, the sun through its leaves looking
    // toward it, hazed with distance as the lawn is.
    const float FOREST_SKY = 0.45;
    const float FOREST_SUN = 0.12;
    const float FOREST_THROUGH = 0.35;
    vec4 park_forest(vec2 uv, vec3 dw, float haze, vec3 haze_c) {
        vec4 t = texture(oak, uv);
        if (t.a < 0.004) return vec4(0.0);
        vec3 alb = t.rgb / t.a;
        vec3 s = normalize(to_park(normalize(light_dir.xyz)));
        vec3 d = to_park(normalize(dw));
        vec3 l = normalize(light_dir.xyz);
        vec3 sky_light = 0.5 * (sky_air(vec3(0.0, 1.0, 0.0)) + sky_air(normalize(vec3(l.x, 0.0, l.z)))) * SKY_K;
        float through = pow(max(dot(d, s), 0.0), 3.0);
        vec3 back = pow(max(alb, vec3(1e-4)), vec3(1.3));
        vec3 c = alb * (sky_light * FOREST_SKY + SUN_LIGHT * SUN_K * FOREST_SUN) + back * SUN_LIGHT * SUN_K * FOREST_THROUGH * through;
        return vec4(mix(c, haze_c, haze) * t.a, t.a);
    }

    // What the lake mirrors along r from the water at p (the park's frame), over the sky:
    // sampled from park_refl (baked once per season/sun change by PARK_REFL_BAKE_FRAG with
    // the far shore and all 45 woods trees composited in linear light).
    vec3 park_reflect(vec3 p, vec3 r, vec3 sky_c, vec3 sky_light, vec3 haze_c, float fw) {
        if (sun_k.z <= 0.0) return sky_c;
        float az = degrees(atan(r.x, -r.z));
        float el = degrees(atan(r.y, max(length(r.xz), 1e-4)));
        vec2 uv = vec2(az / 180.0 + 0.5, el / 32.0);
        if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) return sky_c;
        vec4 t = textureLod(park_refl, uv, 0.0);
        return t.rgb + sky_c * (1.0 - t.a);
    }

    vec4 park_ground(vec2 uv, vec3 dw, float dist_w, float fw, float mat) {
        // Compute tile derivatives before any branch for clean 8x anisotropic filtering.
        vec2 guv = uv / GROUND_TILE;
        vec2 gddx = dFdx(guv);
        vec2 gddy = dFdy(guv);
        mat2 rot2 = mat2(0.8, 0.6, -0.6, 0.8);
        vec2 guv2 = rot2 * guv * 0.57 + vec2(0.37, 0.61);
        vec2 gddx2 = rot2 * gddx * 0.57;
        vec2 gddy2 = rot2 * gddy * 0.57;
        float dist = dist_w / PARK_METRE;
        float haze = HAZE_MAX * (1.0 - exp(-dist / HAZE_M));
        vec3 haze_c = HAZE_SKY * sky_air(normalize(vec3(dw.x, 0.0, dw.z)));
    #ifdef PARK_GROVE
        if (mat > 39.5) {
            vec4 f = park_forest(uv, dw, haze, haze_c);
            // A bush at the woods' edge (view_out::MAT_BUSH), in their canopy's shade.
            if (mat > 40.5) f.rgb *= mix(BUSH_SHADE, vec3(1.0), haze);
            return f;
        }
    #endif
    #ifndef PARK_GROVE
        if (mat > 15.5) {
            int k = int(CARD[int(mat - 15.5)].w + 0.5);
            vec4 t = texture(oak, uv);
            t.rgb *= CARD_TINT[k];
            t.rgb = mix(t.rgb, haze_c * t.a, haze);
            return t;
        }
    #endif
        vec2 at = uv;
    #ifdef PARK_GROVE
        float ground_h = park_rise(at);
        vec3 ground_n = park_rise_n(at, ground_h);
    #else
        float ground_h = 0.0;
        vec3 ground_n = vec3(0.0, 1.0, 0.0);
    #endif
        vec3 p = vec3(at.x, ground_h, at.y);
        vec3 s = normalize(to_park(normalize(light_dir.xyz)));
        // The sun on the ground's slope (s.y on the level).
        float sn = dot(ground_n, s);
        vec3 d = to_park(dw);
        // Under the crowns and round the trunks' feet, read from the baked 2D grounding map.
        vec2 gmap_uv = vec2((at.x - GROUND_MAP_X0) / GROUND_MAP_SPAN_X, (-at.y - GROUND_MAP_Y0) / GROUND_MAP_SPAN_Y);
        vec3 gm = (gmap_uv.x >= 0.0 && gmap_uv.x <= 1.0 && gmap_uv.y >= 0.0 && gmap_uv.y <= 1.0)
                ? textureLod(park_grounding, gmap_uv, 0.0).rgb
                : vec3(1.0, 1.0, 0.0);
        float under = gm.b;
    #ifndef PARK_NO_GROUNDING
        float sky_kept = gm.r;
        float ring = gm.g;
    #else
        float sky_kept = 1.0;
        float ring = 1.0;
    #endif
        // Ground the foreground 3D hero maple's roots and crown shade on the near lawn.
        float hero_d = distance(at, HERO_MAPLE_AT);
    #ifndef PARK_NO_GROUNDING
        sky_kept *= 1.0 - 0.55 * exp(-pow(hero_d / 7.5, 2.0));
        ring *= 1.0 - 0.65 * exp(-pow(hero_d / 1.8, 2.0));
    #endif
        float sun = park_sun(p, s);
    #ifdef PARK_GROVE
        // Under the woods: their canopy's shade, the sun through it in patches.
        float woods = park_woods(at, fw);
        sky_kept *= 1.0 - WOODS_SKY * woods;
        float flecks = smoothstep(0.62, 0.85, park_noise(at * 0.28 + 7.0)) * smoothstep(0.4, 0.7, park_octave(at, 1.1, fw, 23.0));
        sun *= mix(1.0, WOODS_SUN + 0.6 * flecks, woods);
    #endif
        // Sample baked seamless grass, maple-leaf carpet, and normal/roughness/AO tiles.
        vec4 grass_a = textureGrad(park_grass, guv, gddx, gddy);
        vec4 grass_b = textureGrad(park_grass, guv2, gddx2, gddy2);
        vec3 grass_tex = mix(grass_a.rgb * grass_a.rgb, grass_b.rgb * grass_b.rgb, 0.32);
        float blade_tip = mix(grass_a.a, grass_b.a, 0.32);
        vec4 leaf_s = textureGrad(park_leaf, guv, gddx, gddy);
        vec4 nrm_s = textureGrad(park_nrm, guv, gddx, gddy);
        // The grass.
    #ifdef PARK_NO_SHADING
        vec3 grass = grass_tex;
        float glow = 0.0;
        float wrap = max(sn, 0.0);
    #else
        vec3 hue_shift = mix(vec3(1.0), vec3(0.92, 1.03, 0.96), HUE_DRIFT * park_noise(at / HUE_M));
        vec3 grass = grass_tex * hue_shift;
    #ifdef PARK_GROVE
        grass = mix(grass, decode(LITTER) * (0.75 + 0.5 * grass_a.a), LITTER_K * woods);
    #endif
        float graze = pow(1.0 - abs(d.y), 3.0);
        grass = mix(grass, decode(GRASS_TIPS), GRAZE_K * graze * (0.45 + 0.55 * blade_tip));
        float glow = GLOW_K * pow(max(dot(d, s), 0.0), GLOW_POW);
        float wrap = (max(sn, 0.0) + WRAP) / (1.0 + WRAP);
    #endif
        // The sky's light: half from straight up, half from the horizon under the sun.
        vec3 l = normalize(light_dir.xyz);
        vec3 sky_light = 0.5 * (sky_air(vec3(0.0, 1.0, 0.0)) + sky_air(normalize(vec3(l.x, 0.0, l.z)))) * SKY_K * sky_kept;
        vec3 sun_light = SUN_LIGHT * SUN_K * sun;
        vec3 c = grass * (sun_light * wrap + sky_light) + grass * sun_light * glow * GLOW_TINT;

    #ifdef PARK_GROVE
        // The gravel road across the lawn, bent softly away from the house to its furthest
        // point just behind the solitary oak (69 m out there, 61 m at the window's sides,
        // about 4 m wide), as the reference's road is.
        float path_bend = length(vec2(at.x - 6.0, 15.0)) - 15.0;
        float path_z = -69.0 + 0.16 * path_bend - 0.8 * sin(at.x * 0.03 - 0.45);
        float path_wob = 0.42 * (park_noise(at * 0.30 + 13.0) - 0.5);
        float path_d = abs(at.y - path_z) + path_wob;
        float path_mask = (1.0 - smoothstep(ROAD_HALF.x, ROAD_HALF.y, path_d)) * (1.0 - woods);
        float path_grit = 0.88 + 0.24 * park_octave(at, 2.0, fw, 77.0);
        vec3 gravel_alb = decode(vec3(0.60, 0.54, 0.44)) * path_grit;
        vec3 gravel_c = gravel_alb * (sun_light * (0.35 + 0.65 * max(sn, 0.0)) + sky_light * 1.05);
        c = mix(c, gravel_c, path_mask);
    #endif

        // Autumn's maple-leaf carpet blended smoothly via anisotropic mipmapped tiles
        // (no procedural ovals, no flat-mean soup cutoff).
    #ifndef PARK_NO_LEAVES
        float r = length(at);
        float hero_under = 0.92 * exp(-pow(hero_d / 9.5, 2.0));
        float house_drift = LEAF_HOUSE * (1.0 - smoothstep(LEAF_NEAR, LEAF_FAR, r * (1.0 + LEAF_WARP * (2.0 * park_noise(at / 24.0 + 5.0) - 1.0))));
        float far_r = park_band_r(degrees(atan(at.x, -at.y)));
        float band_edge = 0.35 * smoothstep(far_r - 30.0, far_r - 2.0, r) * (1.0 - smoothstep(far_r + 2.0, far_r + 20.0, r));
        float macro_drift = LEAF_DRIFT * (park_noise(at / LEAF_DRIFT_M + 61.0) - 0.5)
                          + 0.42 * (park_octave(at, 0.22, fw, 41.0) - 0.5)
                          + 0.26 * (park_octave(at, 0.85, fw, 53.0) - 0.5);
        float field = clamp(LEAF_BASE + max(LEAF_UNDER * under, hero_under) + house_drift + band_edge + macro_drift, 0.0, 1.0);
    #ifdef PARK_GROVE
        // Under the woods thick; the road's middle mostly swept clear, leaves along its verges.
        field = clamp(field + WOODS_LEAVES * woods, 0.0, 1.0);
        field *= 1.0 - 0.72 * (1.0 - smoothstep(ROAD_SWEPT.x, ROAD_SWEPT.y, path_d));
    #endif
        float cover = clamp(leaf_s.a * smoothstep(0.06, 0.82, field), 0.0, 1.0);
        vec2 n_xz = nrm_s.rg * 2.0 - 1.0;
        vec3 leaf_n = normalize(vec3(n_xz.x, sqrt(max(1.0 - dot(n_xz, n_xz), 0.08)), n_xz.y));
        float leaf_rough = nrm_s.b;
        float leaf_ao = nrm_s.a;
        vec3 leaf_alb = leaf_s.rgb * leaf_s.rgb;
        float nl_leaf = clamp(dot(leaf_n, s) / max(s.y, 0.08), 0.25, 1.9);
        vec3 hv = normalize(s - d);
        float spec_exp = mix(42.0, 6.0, leaf_rough * leaf_rough);
        float leaf_spec = pow(max(dot(leaf_n, hv), 0.0), spec_exp) * (1.0 - leaf_rough) * 0.28;
        float leaf_rim = glow * LEAF_RIM * (1.0 - leaf_rough * 0.5);
        vec3 lc = leaf_alb * (sun_light * (0.35 + 0.65 * max(sn, 0.0)) * nl_leaf * (0.85 + leaf_rim) + sky_light * leaf_ao)
                + sun_light * leaf_spec;
        c *= mix(1.0, 0.82 + 0.18 * leaf_ao, smoothstep(0.0, 0.35, field));
        c = mix(c, lc, cover);
    #endif

        c *= ring;

    #ifdef PARK_GROVE
        // The lake behind the solitary oak, from the layout's shore (78 m out behind the oak,
        // under the woods at the sides) back to the far shore's forest, with muted
        // autumn-sky and far-shore treeline reflection and a subtle low-sun glint.
        float out_m = -at.y;
        float az_deg = degrees(atan(at.x, max(out_m, 1.0)));
        float shore_m = park_shore(at.x);
        float far_shore = park_band_r(az_deg);
        float lake_edge = smoothstep(shore_m, shore_m + 3.0, out_m) * (1.0 - smoothstep(far_shore + 3.0, far_shore + 8.0, length(at)));
        float bank_dark = smoothstep(shore_m - 2.8, shore_m + 0.5, out_m) * (1.0 - smoothstep(shore_m + 0.5, shore_m + 2.5, out_m));
        c *= 1.0 - 0.36 * bank_dark;
        if (lake_edge > 0.001) {
            float rip_fade = 1.0 / (1.0 + fw * 1.5);
            float w1 = park_noise(at * vec2(0.45, 2.2) + vec2(3.1, 7.4)) - 0.5;
            float w2 = park_noise(at * vec2(1.2, 4.8) + vec2(19.2, 11.8)) - 0.5;
            // Calm water, as the reference's: ripples enough to break the mirror at its edges.
            vec3 wn_p = normalize(vec3((w1 * 0.036 + w2 * 0.024) * rip_fade, 1.0, (w1 * 0.078 + w2 * 0.048) * rip_fade));
            vec3 wn_w = normalize(vec3(room_axes.x * wn_p.x + room_axes.z * wn_p.z, wn_p.y, room_axes.y * wn_p.x + room_axes.w * wn_p.z));
            vec3 refl_w = reflect(dw, wn_w);
            vec3 trace_w = vec3(refl_w.x, abs(refl_w.y), refl_w.z);
            refl_w.y = abs(refl_w.y) + 0.04;
            // Calm autumn sky reflection in the lawn's own luminance scale (no blown-out bar),
            // with the woods and the far shore's forest mirrored over it (park_reflect).
            vec3 sky_refl = sky(normalize(refl_w)) * vec3(0.42, 0.47, 0.52);
            vec3 env_refl = park_reflect(p, normalize(to_park(trace_w)), sky_refl, sky_light, haze_c, fw);
            float ndv = max(dot(wn_p, -d), 0.0);
            float fres = 0.06 + 0.68 * pow(1.0 - ndv, 4.0);
            vec3 water_deep = vec3(0.018, 0.026, 0.030) * (0.4 + 0.6 * sky_kept);
            vec3 hw = normalize(s - d);
            float glint = pow(max(dot(wn_p, hw), 0.0), 110.0) * 1.35 * sun;
            vec3 water_c = mix(water_deep, env_refl, fres) + SUN_LIGHT * glint;
            c = mix(c, water_c, lake_edge);
        }
    #endif

        return vec4(mix(c, haze_c, haze), 1.0);
    }
    """;

// The light tuner's park on the ground (PARK_FN) and its parts off one at a time.
let PARK = "#define PARK 1\n";
let PARK_NO_SHADING = "#define PARK 1\n#define PARK_NO_SHADING 1\n";
let PARK_NO_LEAVES = "#define PARK 1\n#define PARK_NO_LEAVES 1\n";
let PARK_NO_GROUNDING = "#define PARK 1\n#define PARK_NO_GROUNDING 1\n";
let PARK_NO_SHADOWS = "#define PARK 1\n#define PARK_NO_SHADOWS 1\n";
let PARK_GROVE = "#define PARK 1\n#define PARK_GROVE 1\n";

// Midground grove multi-view impostors (task 113 / 134): each tree drawn as the back faces
// of its bounding cube in true world space (pinned at clip z = 0.9999*w behind the room and
// foreground maple for Early-Z culling), ray-marching the 4 nearest views of its 4x3 baked
// sector (yaw ±25°, pitch -30°..+5°) and lighting live with sun, sky, leaf backlighting,
// and distance haze.
let GROVE_HEAD = """
    layout(set = FRAME_SET, binding = 1) uniform GroveDraw {
        vec4 grove_center_r; // xyz world centre, w world sphere radius R
        vec4 grove_right_s;  // xyz local +x axis in world (signed by mirror), w unused
        vec4 grove_fwd_sp;   // xyz local +z axis in world (toward middle window), w species (0..7)
        vec4 grove_light;    // x sun, y sky, z leaf transmittance, w HG forward-lobe share
        vec4 grove_look;     // x exposure, y tint shift (-0.25..0.25), z mirror exposure, w distance (m)
        vec4 grove_haze;     // rgb horizon haze colour (linear), w haze strength
        vec4 grove_half;     // xyz world tight ortho half-extents (half_u, half_v, half_d), w unused
    };
    """;

let GROVE_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 0) out vec3 v_world;
    void main() {
        vec3 w = grove_center_r.xyz
               + grove_right_s.xyz * (a_pos.x * grove_half.x)
               + vec3(0.0, 1.0, 0.0) * (a_pos.y * grove_half.y)
               + grove_fwd_sp.xyz * (a_pos.z * grove_half.z);
        v_world = w;
        vec4 clip = view_proj * vec4(eye.xyz + (w - eye.xyz) * 0.125, 1.0);
        clip.z = clip.w * 0.9999;
        gl_Position = clip;
    }
    """;

let GROVE_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D grove_alb;
    layout(set = 2, binding = 1) uniform sampler2D grove_nd;
    layout(location = 0) in vec3 v_world;
    layout(location = 0) out vec4 result;
    const vec3 GROVE_SKY = vec3(0.526, 0.601, 0.716);
    const vec3 GROVE_GROUND = vec3(0.17, 0.12, 0.02);
    // render3d's GROVE_VIEWS views a species across ±GROVE_YAW at GROVE_PITCH, its
    // PARK_SPECIES species a row each.
    const float GROVE_VIEWS = 4.0;
    const vec2 GROVE_ATLAS = vec2(4.0, 8.0);
    const float GROVE_YAW = 6.0;
    const float GROVE_PITCH = -7.0;
    // The march's steps through a tree's sphere: few, as the views lie within a few degrees
    // of the eye's way (task 134: 24 cost three times as much over 45 trees); the coarsest
    // mip, read first to skip the empty sky round a crown.
    const int GROVE_STEPS = 10;
    // How fast a crown's own shade deepens away from the sun (per sphere radius).
    const float GROVE_SELF = 1.6;
    const float GROVE_COARSE = 4.0;
    const float GROVE_THICK = 0.16;
    vec3 oct_dec(vec2 e) {
        vec2 p = e * 2.0 - 1.0;
        vec3 n = vec3(p.x, 1.0 - abs(p.x) - abs(p.y), p.y);
        if (n.y < 0.0) {
            vec2 q = (1.0 - abs(n.zx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.z >= 0.0 ? 1.0 : -1.0);
            n.x = q.x;
            n.z = q.y;
        }
        return normalize(n);
    }
    vec3 grove_encode(vec3 c) {
        c = clamp(c, 0.0, 1.0);
        return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
    }
    // Depth-aware 2x2 bilinear sample of grove_nd around `tuv`: interpolates depth smoothly
    // among valid texels within 0.06 of the closest valid texel so NEAREST depth-step
    // stair-stepping is eliminated without averaging across sky or depth cliffs.
    bool grove_nd_smooth(vec2 tuv, vec2 inv_sz, out float h_surf, out vec4 nd_ref) {
        vec2 tc = tuv / inv_sz - 0.5;
        vec2 f = fract(tc);
        vec2 base = (floor(tc) + 0.5) * inv_sz;
        vec4 s00 = textureLod(grove_nd, base, 0.0);
        vec4 s10 = textureLod(grove_nd, base + vec2(inv_sz.x, 0.0), 0.0);
        vec4 s01 = textureLod(grove_nd, base + vec2(0.0, inv_sz.y), 0.0);
        vec4 s11 = textureLod(grove_nd, base + inv_sz, 0.0);
        float dmin = 2.0;
        nd_ref = vec4(0.0);
        if (s00.a >= 0.005 && s00.a < dmin) { dmin = s00.a; nd_ref = s00; }
        if (s10.a >= 0.005 && s10.a < dmin) { dmin = s10.a; nd_ref = s10; }
        if (s01.a >= 0.005 && s01.a < dmin) { dmin = s01.a; nd_ref = s01; }
        if (s11.a >= 0.005 && s11.a < dmin) { dmin = s11.a; nd_ref = s11; }
        if (dmin > 1.5) return false;
        float w00 = (s00.a >= 0.005 && s00.a - dmin < 0.06) ? (1.0 - f.x) * (1.0 - f.y) : 0.0;
        float w10 = (s10.a >= 0.005 && s10.a - dmin < 0.06) ? f.x * (1.0 - f.y) : 0.0;
        float w01 = (s01.a >= 0.005 && s01.a - dmin < 0.06) ? (1.0 - f.x) * f.y : 0.0;
        float w11 = (s11.a >= 0.005 && s11.a - dmin < 0.06) ? f.x * f.y : 0.0;
        float wsum = w00 + w10 + w01 + w11;
        float d_avg = (w00 * s00.a + w10 * s10.a + w01 * s01.a + w11 * s11.a) / max(wsum, 1e-4);
        h_surf = 1.0 - d_avg * 2.0;
        return true;
    }
    // Thin-shell ray-march through a single 512x512 baked view tile: marches along the
    // tight bounding-box chord, catches grazing trunk-foot exits, refines the hit with
    // depth-aware bilinear depth (no NEAREST stair-stepping), and samples smooth
    // textureGrad(grove_alb, tuv, ddx, ddy) with plane derivatives.
    float grove_gap(vec2 sp_ofs, vec2 idx, vec3 d, vec3 x, vec3 y, vec3 C, vec3 rd, float den, vec2 inv_sz, float h, out vec2 tuv, out vec4 nd) {
        vec3 Q = C + rd * ((h * grove_half.z - dot(C, d)) / den);
        vec2 uv = vec2(dot(Q, x) / (2.0 * grove_half.x) + 0.5, 0.5 - dot(Q, y) / (2.0 * grove_half.y));
        if (uv.x <= 0.004 || uv.y <= 0.004 || uv.x >= 0.996 || uv.y >= 0.996) return 1e3;
        tuv = (sp_ofs + idx + uv) / GROVE_ATLAS;
        nd = textureLod(grove_nd, tuv, 0.0);
        if (nd.a < 0.005) {
            if (textureLod(grove_alb, tuv, 0.0).a < 0.02) return 1e3;
            float h_s;
            if (!grove_nd_smooth(tuv, inv_sz, h_s, nd)) return 1e3;
            return h - h_s;
        }
        return h - (1.0 - nd.a * 2.0);
    }
    bool grove_refine(vec2 sp_ofs, vec2 idx, vec3 d, vec3 x, vec3 y, vec3 C, vec3 rd, float den, vec2 inv_sz,
                      float h_hit, vec2 tuv, vec2 ddx, vec2 ddy, out vec4 alb, out vec4 nd) {
        float h_surf;
        if (!grove_nd_smooth(tuv, inv_sz, h_surf, nd)) return false;
        if (abs(h_hit - h_surf) > GROVE_THICK) return false;
        vec3 Q = C + rd * ((h_surf * grove_half.z - dot(C, d)) / den);
        vec2 uv = vec2(dot(Q, x) / (2.0 * grove_half.x) + 0.5, 0.5 - dot(Q, y) / (2.0 * grove_half.y));
        if (uv.x <= 0.004 || uv.y <= 0.004 || uv.x >= 0.996 || uv.y >= 0.996) return false;
        vec2 tuv_r = (sp_ofs + idx + uv) / GROVE_ATLAS;
        float h_surf2;
        vec4 nd2;
        if (grove_nd_smooth(tuv_r, inv_sz, h_surf2, nd2) && abs(h_surf - h_surf2) < GROVE_THICK) {
            tuv = tuv_r;
            nd = nd2;
        }
        alb = textureGrad(grove_alb, tuv, ddx, ddy);
        return alb.a > 0.02;
    }
    // The view's coverage along the ray's chord, at the atlas's coarsest mip: 0 where the ray
    // passes only empty texels (the sky round a crown), so the march is skipped.
    float grove_any(vec2 sp_ofs, vec2 idx, vec3 x, vec3 y, vec3 C, vec3 rd, float t0, float t1) {
        float a = 0.0;
        for (int i = 0; i < 3; i++) {
            vec3 Q = C + rd * mix(t0, t1, float(i) * 0.5);
            vec2 uv = clamp(vec2(dot(Q, x) / (2.0 * grove_half.x) + 0.5, 0.5 - dot(Q, y) / (2.0 * grove_half.y)), 0.0, 1.0);
            a += textureLod(grove_alb, (sp_ofs + idx + uv) / GROVE_ATLAS, GROVE_COARSE).a;
        }
        return a;
    }
    bool grove_trace(vec2 sp_ofs, vec2 idx, vec3 d, vec3 C, vec3 rd, vec2 ddx, vec2 ddy, vec2 inv_sz, out vec4 alb, out vec4 nd) {
        float den = dot(rd, d);
        if (abs(den) < 1e-4) return false;
        vec3 H = grove_half.xyz;
        vec3 safe_rd = vec3(abs(rd.x) < 1e-6 ? 1e-6 : rd.x, abs(rd.y) < 1e-6 ? 1e-6 : rd.y, abs(rd.z) < 1e-6 ? 1e-6 : rd.z);
        vec3 t_a = (-H - C) / safe_rd;
        vec3 t_b = (H - C) / safe_rd;
        vec3 t_min = min(t_a, t_b);
        vec3 t_max = max(t_a, t_b);
        float t0 = max(max(t_min.x, max(t_min.y, t_min.z)), 0.0);
        float t1 = min(t_max.x, min(t_max.y, t_max.z));
        if (t1 <= t0) return false;
        float h0 = dot(C + rd * t0, d) / H.z;
        float h1 = dot(C + rd * t1, d) / H.z;
        vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), d));
        vec3 y = cross(d, x);
        if (grove_any(sp_ofs, idx, x, y, C, rd, t0, t1) < 0.004) return false;
        float dh = (h0 - h1) / float(GROVE_STEPS);
        float hPrev = h0;
        vec2 tuvPrev = vec2(0.0);
        float gPrev = grove_gap(sp_ofs, idx, d, x, y, C, rd, den, inv_sz, h0, tuvPrev, nd);
        vec2 tuv = tuvPrev;
        for (int s = 1; s <= GROVE_STEPS; s++) {
            float h = h0 - float(s) * dh;
            float g = grove_gap(sp_ofs, idx, d, x, y, C, rd, den, inv_sz, h, tuv, nd);
            if (gPrev > 0.0 && g <= 0.0) {
                float hi = hPrev;
                float lo = h;
                vec2 t2 = tuv;
                vec4 n2 = nd;
                float gm = g;
                for (int b = 0; b < 4; b++) {
                    float m = 0.5 * (hi + lo);
                    float gmid = grove_gap(sp_ofs, idx, d, x, y, C, rd, den, inv_sz, m, t2, n2);
                    if (gmid > 0.0) hi = m;
                    else { lo = m; tuv = t2; nd = n2; gm = gmid; }
                }
                if (abs(gm) < GROVE_THICK && grove_refine(sp_ofs, idx, d, x, y, C, rd, den, inv_sz, lo, tuv, ddx, ddy, alb, nd)) {
                    return true;
                }
            } else if (gPrev > 0.0 && gPrev < dh * 1.2 && g > 100.0) {
                // Grazing exit (e.g. trunk foot): ray was just in front of the surface at hPrev
                // and stepped off its bottom/side edge at h — project directly to the surface plane.
                float h_try = hPrev - gPrev;
                vec2 t_try;
                vec4 n_try;
                float g_try = grove_gap(sp_ofs, idx, d, x, y, C, rd, den, inv_sz, h_try, t_try, n_try);
                if (g_try < 100.0 && abs(g_try) < GROVE_THICK && grove_refine(sp_ofs, idx, d, x, y, C, rd, den, inv_sz, h_try, t_try, ddx, ddy, alb, nd)) {
                    return true;
                }
            }
            hPrev = h;
            gPrev = g;
            tuvPrev = tuv;
        }
        return false;
    }
    void main() {
        vec3 rx = grove_right_s.xyz;
        vec3 ry = vec3(0.0, 1.0, 0.0);
        vec3 rz = grove_fwd_sp.xyz;
        vec3 H = grove_half.xyz;
        vec3 rel = eye.xyz - grove_center_r.xyz;
        vec3 C = vec3(dot(rel, rx), dot(rel, ry), dot(rel, rz));
        vec3 rd_w = normalize(v_world - eye.xyz);
        vec3 rd = normalize(vec3(dot(rd_w, rx), dot(rd_w, ry), dot(rd_w, rz)));
        vec3 vc = normalize(C);
        // Smooth plane UV derivatives computed ONCE outside the loop so textureGrad
        // selects the exact right mip without exploding at depth discontinuities.
        vec3 px_ax = normalize(cross(vec3(0.0, 1.0, 0.0), vc));
        vec3 py_ax = cross(vc, px_ax);
        vec3 Qp = C + rd * (-dot(C, vc) / min(dot(rd, vc), -1e-4));
        vec2 uv_p = vec2(dot(Qp, px_ax) / (2.0 * H.x), -dot(Qp, py_ax) / (2.0 * H.y)) / GROVE_ATLAS;
        vec2 ddx = dFdx(uv_p);
        vec2 ddy = dFdy(uv_p);
        // The two views either side of the way to the eye, blended by angle.
        float yaw = degrees(atan(vc.x, vc.z));
        float g = clamp((yaw + GROVE_YAW) / (2.0 * GROVE_YAW), 0.0, 1.0) * (GROVE_VIEWS - 1.0);
        float i0 = min(floor(g), GROVE_VIEWS - 2.0);
        float f = g - i0;
        int sp = int(grove_fwd_sp.w + 0.5);
        vec2 sp_ofs = vec2(0.0, float(sp));
        vec2 inv_sz = 1.0 / vec2(textureSize(grove_nd, 0));
        vec3 accC = vec3(0.0);
        vec3 accN = vec3(0.0);
        float accLeaf = 0.0;
        float accAO = 0.0;
        float accD = 0.0;
        float accA = 0.0;
        for (int k = 0; k < 2; k++) {
            float w = k == 1 ? f : 1.0 - f;
            if (w < 0.02) continue;
            vec2 idx = vec2(i0 + float(k), 0.0);
            vec2 ang = radians(vec2(mix(-GROVE_YAW, GROVE_YAW, idx.x / (GROVE_VIEWS - 1.0)), GROVE_PITCH));
            vec3 d = vec3(sin(ang.x) * cos(ang.y), sin(ang.y), cos(ang.x) * cos(ang.y));
            vec4 a;
            vec4 nd;
            if (grove_trace(sp_ofs, idx, d, C, rd, ddx, ddy, inv_sz, a, nd)) {
                float wa = w * a.a;
                accC += w * a.rgb;
                accN += wa * oct_dec(nd.rg);
                bool is_leaf = nd.b >= 0.5;
                float ao = is_leaf ? (nd.b - 0.5) * 2.0 : nd.b * 2.0;
                accLeaf += wa * (is_leaf ? 1.0 : 0.0);
                accAO += wa * ao;
                accD += wa * nd.a;
                accA += wa;
            }
        }
        float alpha = smoothstep(0.05, 0.35, accA);
        if (alpha < 0.005) discard;
        vec3 alb = accC / max(accA, 1e-4);
        float is_leaf = accLeaf / max(accA, 1e-4);
        float ao = clamp(accAO / max(accA, 1e-4), 0.05, 1.0);
        vec3 warm_shift = vec3(1.0 + grove_look.y * 0.45, 1.0 - grove_look.y * 0.25, 1.0 - grove_look.y * 0.4);
        alb = mix(alb, alb * warm_shift, is_leaf);
        vec3 nl_local = normalize(accN + vec3(0.0, 1e-4, 0.0));
        vec3 n = normalize(rx * nl_local.x + ry * nl_local.y + rz * nl_local.z);
        vec3 l = normalize(light_dir.xyz);
        vec3 v = -rd_w;
        vec3 nf = dot(n, v) < 0.0 ? -n : n;
        float nl_leaf = dot(nf, l);
        float nl_wood = dot(n, l);
        float nl = mix(nl_wood, nl_leaf, is_leaf);
        // Unify bark lighting with TREE_WOOD_FRAG: cylindrical normal, neutral sky fill,
        // white sun, and real crown AO (no warm sky shift or 0.5x sky crush on trunks).
        vec3 wood_sky = mix(GROVE_GROUND, GROVE_SKY, 0.5 + 0.5 * n.y);
        vec3 leaf_sky = mix(GROVE_GROUND, GROVE_SKY, 0.5 + 0.5 * nf.y) * vec3(1.2, 1.0, 0.75);
        vec3 sky_c = mix(wood_sky, leaf_sky, is_leaf);
        // The crown's shadow on itself: the hit point in normalized ellipsoid coordinates
        // and how far toward the sun it is to the crown's outside.
        vec3 q = (Qp + vc * (H.z * (1.0 - 2.0 * accD / max(accA, 1e-4)))) / H;
        vec3 l_loc = vec3(dot(l, rx), dot(l, ry), dot(l, rz));
        float qb = dot(q, l_loc);
        float to_sun = -qb + sqrt(max(qb * qb - (dot(q, q) - 1.0), 0.0));
        float self_lit = exp(-GROVE_SELF * to_sun);
        float sun_ao = mix(mix(0.08, 1.0, ao) * mix(0.25, 1.0, self_lit),
                           mix(0.15, 1.0, ao) * mix(0.12, 1.0, self_lit), is_leaf);
        float sky_ao = mix(mix(0.25, 1.0, ao), mix(0.2, 1.0, ao * ao) * 0.5, is_leaf);
        vec3 sun_col = mix(vec3(1.0), mix(vec3(1.0), vec3(1.0, 0.72, 0.42), (1.0 - sun_ao) * 0.65), is_leaf) * grove_light.x;
        vec3 c = alb * sky_c * (sky_ao * grove_light.y);
        if (nl >= 0.0) {
            c += alb * sun_col * (nl * sun_ao);
        } else if (is_leaf > 0.25) {
            float g_hg = 0.3;
            float hg = (1.0 - g_hg * g_hg) / pow(1.0 + g_hg * g_hg - 2.0 * g_hg * dot(-l, v), 1.5);
            vec3 back = pow(max(alb, vec3(1e-4)), vec3(1.3)) * 2.4;
            c += back * sun_col * (-nl * sun_ao / mix(0.12, 1.0, self_lit) * mix(0.15, 1.0, self_lit) * grove_light.z * mix(1.0, hg, grove_light.w) * is_leaf);
        }
        if (is_leaf > 0.25) {
            float fwd = pow(max(dot(-l, v), 0.0), 3.0);
            vec3 back = pow(max(alb, vec3(1e-4)), vec3(1.3)) * 1.4;
            c += back * sun_col * (fwd * sun_ao / mix(0.12, 1.0, self_lit) * mix(0.15, 1.0, self_lit) * grove_light.z * 0.35 * is_leaf);
        }
        float haze = grove_haze.w * (1.0 - exp(-grove_look.w / 400.0));
        c = mix(c * grove_look.x, grove_haze.rgb * grove_look.x, haze);
        if (grove_look.z > 0.0) {
            result = vec4(mirror_light(c * grove_look.z) * alpha, alpha);
            return;
        }
    #ifdef HDR_OUT
        result = vec4(room_toe(c) * alpha, alpha);
    #else
        c = tonemap(c) * vec3(1.02, 1.0, 0.97);
        float d = fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
        result = vec4((grove_encode(c) + d / 255.0) * alpha * (1.0 - screen.z), alpha);
    #endif
    }
    """;

// Bakes the lake's reflection strip (render3d::ParkSunGpu.refl, 512 x 128 RGBA16F) once on
// season/sun change: far shore + 45 woods trees from p = (0, 0, -82) over az in [-90, +90]
// and el in [0, 32], stored as premultiplied linear (rgb, a) for a 1-fetch park_reflect.
let PARK_REFL_BAKE_FRAG = """
    layout(location = 0) in vec2 v_uv;
    layout(location = 0) out vec4 result;
    layout(set = 2, binding = 0) uniform sampler2D refl_band;
    layout(set = 2, binding = 1) uniform sampler2D refl_grove;
    const vec3 R_ZENITH = vec3(0.28, 0.44, 0.72);
    const vec3 R_HOR_COOL = vec3(0.62, 0.70, 0.82);
    const vec3 R_HOR_WARM = vec3(0.98, 0.82, 0.56);
    const vec3 R_CORE = vec3(1.0, 0.9529, 0.8392);
    const vec3 R_LAWN = vec3(0.37, 0.305, 0.09);
    const float R_BAND_R = 122.0;
    const float R_BAND_DEEP = 170.0;
    const float R_BAND_HALF = 64.0;
    const float R_BAND_MID = -5.0;
    const float R_BAND_SPAN = 245.74;
    const float R_BAND_LOW = -14.05;
    const float R_BAND_TOP = 26.26;
    const float R_BAND_FOOT_X = 0.611;
    const vec3 R_SUN_LIGHT = vec3(1.0, 0.78, 0.48);
    const float R_SUN_K = 1.9;
    const float R_SKY_K = 0.5;
    const float R_HAZE_M = 400.0;
    const float R_HAZE_MAX = 0.4;
    const float R_HAZE_SKY = 0.6;
    const float R_FOREST_SKY = 0.45;
    const float R_FOREST_SUN = 0.12;
    const float R_SOFT = 2.0;
    const int REFL_CARDS = 45;
    const vec4 REFL_CARD[45] = vec4[45](
        vec4(43.0, 127.2, 25.0, 4.0), vec4(38.0, 118.9, 27.5, 2.0), vec4(45.3, 116.9, 27.4, 3.0),
        vec4(30.9, 115.8, 26.0, 4.0), vec4(-41.5, 114.5, 24.3, 1.0), vec4(-36.2, 113.3, 23.8, 4.0), vec4(26.1, 111.3, 23.3, 1.0),
        vec4(-34.1, 110.0, 23.9, 2.0), vec4(33.1, 109.9, 25.5, 7.0), vec4(-36.1, 109.7, 22.9, 0.0), vec4(28.2, 108.3, 24.8, 0.0),
        vec4(38.3, 107.9, 24.9, 0.0), vec4(26.7, 107.5, 25.0, 7.0), vec4(-32.3, 107.1, 24.6, 2.0), vec4(25.1, 107.0, 23.1, 4.0),
        vec4(-30.7, 106.5, 22.6, 7.0), vec4(-41.0, 105.9, 24.6, 0.0), vec4(23.2, 105.8, 22.7, 4.0), vec4(24.6, 104.8, 23.6, 3.0),
        vec4(-35.4, 104.5, 24.6, 2.0), vec4(23.2, 102.6, 24.8, 7.0), vec4(-31.1, 102.2, 24.7, 4.0), vec4(22.1, 102.0, 24.7, 2.0),
        vec4(40.7, 100.9, 31.0, 6.0), vec4(35.0, 100.8, 31.0, 4.0), vec4(-27.3, 99.4, 24.6, 1.0), vec4(22.6, 98.6, 23.1, 3.0),
        vec4(21.2, 98.3, 23.3, 7.0), vec4(-35.9, 97.9, 26.0, 4.0), vec4(-24.4, 96.5, 27.4, 4.0), vec4(-39.7, 96.2, 26.7, 4.0),
        vec4(18.3, 95.7, 22.8, 4.0), vec4(19.7, 95.7, 23.6, 0.0), vec4(-29.0, 94.4, 25.7, 0.0), vec4(15.7, 94.3, 24.0, 0.0),
        vec4(17.6, 93.6, 23.4, 4.0), vec4(37.3, 93.1, 27.0, 5.0), vec4(26.6, 91.5, 28.8, 0.0), vec4(32.7, 91.2, 27.0, 5.0),
        vec4(-5.2, 90.9, 18.0, 2.0), vec4(-19.2, 90.8, 26.1, 7.0), vec4(-33.8, 90.3, 28.7, 7.0), vec4(-23.4, 90.1, 24.9, 2.0),
        vec4(-26.6, 90.0, 26.1, 3.0), vec4(-14.7, 89.0, 27.4, 7.0));
    vec3 r_decode(vec3 c) {
        return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
    }
    vec3 r_sky_air(vec3 d) {
        vec3 s = normalize(light_dir.xyz);
        float el = degrees(asin(clamp(d.y, -1.0, 1.0)));
        float ang = degrees(acos(clamp(dot(d, s), -1.0, 1.0)));
        float warm = exp(-(ang / 45.0) * (ang / 45.0));
        vec3 c = mix(mix(R_HOR_COOL, R_HOR_WARM, warm), R_ZENITH, clamp(el / 40.0, 0.0, 1.0));
        c += (R_CORE - c) * exp(-(ang / 7.0) * (ang / 7.0));
        vec3 ground = R_LAWN * (1.0 - 0.35 * clamp(-el / 30.0, 0.0, 1.0));
        c = mix(c, ground, clamp(-el, 0.0, 1.0));
        return r_decode(c);
    }
    vec2 r_toward(float deg) {
        float a = radians(deg);
        return vec2(sin(a), -cos(a));
    }
    float r_band_r(float az) {
        float c = cos(radians(az));
        c *= c;
        c *= c;
        return R_BAND_R + R_BAND_DEEP * c * c;
    }
    float r_band_arc(float az) {
        float x = radians(az);
        return R_BAND_R * x + R_BAND_DEEP / 128.0 * (35.0 * x + 28.0 * sin(2.0 * x) + 7.0 * sin(4.0 * x)
                                                     + 4.0 / 3.0 * sin(6.0 * x) + sin(8.0 * x) / 8.0);
    }
    float r_band_u(float az) {
        float u = 0.5 + (r_band_arc(az) - r_band_arc(R_BAND_MID)) / R_BAND_SPAN;
        return 1.0 - abs(1.0 - abs(u));
    }
    void main() {
        vec2 uv = gl_FragCoord.xy / vec2(512.0, 128.0);
        float az = (uv.x - 0.5) * 180.0;
        float el = uv.y * 32.0;
        float a_rad = radians(az);
        float e_rad = radians(el);
        vec3 r = vec3(sin(a_rad) * cos(e_rad), sin(e_rad), -cos(a_rad) * cos(e_rad));
        vec3 p = vec3(0.0, 0.0, -94.0);
        vec3 l = normalize(light_dir.xyz);
        vec3 sky_light = 0.5 * (r_sky_air(vec3(0.0, 1.0, 0.0)) + r_sky_air(normalize(vec3(l.x, 0.0, l.z)))) * R_SKY_K;
        vec3 dw_hor = normalize(vec3(room_axes.x * r.x + room_axes.z * r.z, 0.0, room_axes.y * r.x + room_axes.w * r.z));
        vec3 haze_c = R_HAZE_SKY * r_sky_air(dw_hor);
        vec4 acc = vec4(0.0);
        float hh = max(dot(r.xz, r.xz), 1e-6);
        float b = dot(p.xz, r.xz);
        float reach = r_band_r(degrees(atan(p.x, -p.z)));
        float along = 0.0;
        vec3 q = p;
        for (int i = 0; i < 3; i++) {
            float cc = dot(p.xz, p.xz) - reach * reach;
            along = (-b + sqrt(max(b * b - hh * cc, 0.0))) / hh;
            q = p + r * along;
            reach = r_band_r(degrees(atan(q.x, -q.z)));
        }
        float qaz = degrees(atan(q.x, -q.z));
        if (along > 0.0 && abs(qaz) < R_BAND_HALF && q.y < R_BAND_TOP) {
            float v = min((R_BAND_TOP - q.y) / (R_BAND_TOP - R_BAND_LOW), R_BAND_FOOT_X);
            vec4 t = textureLod(refl_band, vec2(r_band_u(qaz), v), R_SOFT + 1.0);
            float haze = R_HAZE_MAX * (1.0 - exp(-length(q.xz) / R_HAZE_M));
            vec3 fc = mix(t.rgb / max(t.a, 1e-3), haze_c, haze);
            acc = vec4(fc * t.a, t.a);
        }
        float near = 1e9;
        vec4 hit = vec4(0.0);
        for (int k = 0; k < REFL_CARDS; k++) {
            vec4 cd = REFL_CARD[k];
            vec2 n = r_toward(cd.x);
            float rn = dot(r.xz, n);
            if (abs(rn) < 1e-4) continue;
            float d_hit = dot(n * cd.y - p.xz, n) / rn;
            if (d_hit <= 0.0 || d_hit > near) continue;
            vec3 qq = p + r * d_hit;
            int sp = int(cd.w + 0.5);
            float w = cd.z * (sp == 5 ? 0.48 : 0.95);
            vec2 cuv = vec2(dot(qq.xz - n * cd.y, r_toward(cd.x + 90.0)) / w + 0.5, 1.0 - qq.y / (cd.z * 1.04));
            if (cuv.x < 0.0 || cuv.x > 1.0 || cuv.y < 0.0 || cuv.y > 1.0) continue;
            vec4 t = textureLod(refl_grove, (vec2(1.0, float(sp)) + clamp(cuv, 0.02, 0.98)) / vec2(4.0, 8.0), R_SOFT);
            if (t.a < 0.25) continue;
            near = d_hit;
            hit = t;
        }
        if (hit.a > 0.0) {
            vec3 alb = hit.rgb / hit.a;
            vec3 lit = alb * (sky_light * R_FOREST_SKY + R_SUN_LIGHT * R_SUN_K * R_FOREST_SUN);
            float wa = min(hit.a * 1.2, 1.0);
            acc.rgb = lit * wa + acc.rgb * (1.0 - wa);
            acc.a = wa + acc.a * (1.0 - wa);
        }
        result = acc;
    }
    """;
