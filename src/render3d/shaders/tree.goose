namespace shaders;

// The maple outside: its wood, leaves, ribbons and cards, and their light.

// The tree outside drawn as geometry (task 107's T2, model3d's tree_mesh.goose), after the
// room's opaque groups and before its glass, with the depth test, so only what shows through
// the windows pays. Its own pipelines by these defines, nothing in the room's shaders:
// TREE_RIBBON the branchlets' and twigs' ribbons in place of the tubes, HDR_OUT the HDR
// target's.
let TREE_RIBBON = "#define TREE_RIBBON 1\n";
// The leaves cut by alpha-to-coverage where the pass has samples (TREE_LEAF_FRAG), gfx's alone.
let TREE_COVERAGE = "#define TREE_COVERAGE 1\n";
// English oak (Quercus robur) tint ramp and paler underside response (TREE_LEAF_FRAG).
let TREE_OAK = "#define TREE_OAK 1\n";
// Leaves a few pixels across in a pass of one sample (the panorama's oak, task 162): each cut
// at its outline's mean cover where the mip has blurred the outline below a half, and
// dithered by its own seed, so the leaves a pixel holds add up as they would in samples.
// Without it the crown at the panorama's 512 a view showed little but its branches.
let TREE_FAR_LEAVES = "#define TREE_FAR_LEAVES 1\n";
// The wind on the tree (TREE_FN's tree_moved, WIND_FN): the shadow's field on the
// geometry, in the standard tier and the high; TREE_FLUTTER each leaf turning about its
// stalk too, the high tier's alone (render3d::tree_wind).
let TREE_WIND = "#define TREE_WIND 1\n";
let TREE_FLUTTER = "#define TREE_WIND 1\n#define TREE_FLUTTER 1\n";

// The tree's block (render3d::TreeBlock), in both stages after FRAME: tree_origin xyz the
// tree's frame's origin in the room's (rooms::tree_origin), w the pass's samples; tree_light
// x the sun's light on a white surface facing it against the sky's, y the sky's, z how much
// of the sun a leaf lets through against its back colour, w the forward lobe's share;
// tree_look x the view out's exposure, y the power the crown's shade is taken to (1 as
// baked), z each leaf's own tint's spread, w the twigs' least width in pixels; tree_depth
// x the depth (0..1) past which the far crown is squeezed in, y how much (the far plane
// stays past it), z how far a leaf turns about its stalk in the room's mild wind (radians,
// TREE_FLUTTER), w how fast (radians a second of the wind); tree_tint x the leaves' tint
// added, y their colour's strength, z the bark's, w how much deeper the sun turns behind
// other leaves; tree_layers xy the key's slant onto the shadow's map (trees::View.shear),
// zw the depths between its near and middle and its middle and far layers (trees::depths);
// tree_bark y the relief's strength (1 its true slopes), z and w the age from the radius
// (1 over the log of the oldest radius over the youngest, the log of the youngest);
// tree_matte x the light's wrap past the terminator scattered under the bark's surface on
// the youngest wood (none on the old trunk; 0 off), y Oren-Nayar's roughness, z lower-trunk
// moss cover; tree_skin x the detail's fine relief and secondary cracks, y albedo drift and
// macro variation, z sparse crustose lichen cover, w optional dry GGX specular (0 matte).
let TREE_HEAD = """
    layout(set = FRAME_SET, binding = 1) uniform Tree {
        vec4 tree_origin;
        vec4 tree_light;
        vec4 tree_look;
        vec4 tree_depth;
        vec4 tree_tint;
        vec4 tree_layers;
        vec4 tree_bark;
        vec4 tree_matte;
        vec4 tree_skin;
    };
    """;

// The tree's vertex stages' helpers: its frame into the world (the room's frame mirrored in
// depth, then turned as ROOM_VERT turns the room), and its clip position with the crown past
// the far plane squeezed in front of it, which leaves its order and the room's depths as
// they are.
let TREE_FN = """
    vec3 tree_turned(vec3 a) {
        vec2 xz = room_axes.xy * a.x + room_axes.zw * a.z;
        return vec3(xz.x, a.y, xz.y);
    }
    vec3 tree_world(vec3 p) { return tree_turned(vec3(p.x - tree_origin.x, p.y - tree_origin.y, tree_origin.z - p.z)); }
    vec3 tree_way(vec3 d) { return tree_turned(vec3(d.x, d.y, -d.z)); }
    #ifdef TREE_WIND
    // How far the shadow's lookup at m (a point of the map, LIGHT_FN's tree_light) moves
    // `layer` of the map (0 the limbs, 1 the near leaves, 2 the middle, 3 the far), in the
    // map's units: its whole shift and, with the branches, its region's sway.
    vec2 tree_lookup_shift(vec2 m, int layer) {
        if (tree.x <= 0.0) return vec2(0.0);
        float gust = wind_at(m).y;
        vec2 s = tree_shift[layer].xy + gust * tree_shift[layer].zw;
        if (wind_now.w > 1.5 && layer > 0) s += branch_sway(m, float(layer - 1), gust);
        return s * tree.xy;
    }
    // How far the wind moves a part of `layer` whose map point is m, in the map's plane: the
    // shadow at a point m' shows the map from m' plus the lookup's shift there, so the part
    // moves to where m' plus that shift is m. One step from m's own shift finds it to well
    // under a millimetre, as the field changes by less than 0.13 a unit.
    vec2 tree_layer_move(vec2 m, int layer) {
        vec2 d = -tree_lookup_shift(m, layer);
        return -tree_lookup_shift(m + d, layer);
    }
    // A point of the tree's frame on the map (trees::on_map).
    vec2 tree_on_map(vec3 p) { return p.xy - tree_layers.xy * p.z; }
    // The map's leaf layer of a point at depth z (trees::layer_of_depth).
    int tree_layer_of(float z) { return z < tree_layers.z ? 1 : (z > tree_layers.w ? 3 : 2); }
    #endif
    // Where the wind moves a point of the tree's frame that bends `flex` (0 the trunk's foot,
    // 1 a twig's tip), as its shadow moves (TREE_WIND; else it stands still): the limbs' shift
    // toward the leaf layers' at its depth by its flex, the layers blended over a band round
    // their bounds so no limb tears where the map's layers part.
    vec3 tree_moved(vec3 p, float flex) {
    #ifdef TREE_WIND
        vec2 m = tree_on_map(p);
        vec2 wood = tree_layer_move(m, 0);
        float band = max(tree_layers.w - tree_layers.z, 1.0) * 0.15;
        vec2 near = tree_layer_move(m, 1);
        vec2 middle = tree_layer_move(m, 2);
        vec2 far = tree_layer_move(m, 3);
        vec2 leafy = mix(mix(near, middle, smoothstep(tree_layers.z - band, tree_layers.z + band, p.z)), far,
                         smoothstep(tree_layers.w - band, tree_layers.w + band, p.z));
        vec2 d = mix(wood, leafy, smoothstep(0.2, 0.8, flex));
        return vec3(p.xy + d, p.z);
    #else
        return p;
    #endif
    }
    // Where the wind moves a leaf whose blade's middle is at `mid`: the whole card by its
    // layer's move at its middle's map point, exactly as its shadow on the map moves.
    vec3 tree_leaf_move(vec3 mid) {
    #ifdef TREE_WIND
        return vec3(tree_layer_move(tree_on_map(mid), tree_layer_of(mid.z)), 0.0);
    #else
        return vec3(0.0);
    #endif
    }
    vec4 tree_clip(vec3 pos) {
        vec4 c = view_proj * vec4(pos, 1.0);
        float z = c.z / c.w;
        c.z = min(z, tree_depth.x + (z - tree_depth.x) * tree_depth.y) * c.w;
        return c;
    }
    """;

// The tree's fragment stages' helpers, after TONE_FN: the sky's light on a surface facing n
// (its mean over the upper half of OUTSIDE_FRAG's sky, the lawn's below, linear), and the
// light out as the view out's (exposed, the toe taken off into the HDR target, or
// tonemapped and dithered).
let TREE_LIGHT_FN = """
    const vec3 TREE_SKY = vec3(0.526, 0.601, 0.716);
    const vec3 TREE_GROUND = vec3(0.17, 0.12, 0.02);
    vec3 tree_sky(vec3 n) { return mix(TREE_GROUND, TREE_SKY, 0.5 + 0.5 * n.y); }
    float tree_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
    vec3 tree_encode(vec3 c) {
        c = clamp(c, 0.0, 1.0);
        return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
    }
    vec4 tree_out(vec3 c) {
        c *= tree_look.x;
    #ifdef TREE_CARD
        return vec4(c, 1.0);
    #else
    #ifdef HDR_OUT
        return vec4(room_toe(c), 1.0);
    #else
        c = tonemap(c) * vec3(1.02, 1.0, 0.97);
        float n = tree_hash(floor(gl_FragCoord.xy)) - 0.5;
        return vec4((tree_encode(c) + n / 255.0) * (1.0 - screen.z), 1.0);
    #endif
    #endif
    }
    """;

// The tree's card (task 107's T5, render3d::tree_card): the geometry drawn once, still, into
// an RGBA16F picture from one eye (render3d::TREE_CARD_EYE), its light exposed with no toe
// and premultiplied by its coverage (TREE_CARD in tree_out), multisampled and resolved; then
// one quad at the crown's middle depth drawn in the view out's place in the pass, for the
// floor's mirror and a phone's view. CARD_VERT puts the quad's corners (render3d's
// TreeCardBlock, the room's frame turned as now) an eighth of the way from the eye, as the
// view out's band and oak, so it lands where it is and the room hides it. CARD_FRAG gives
// its light out as OUTSIDE_MAIN gives the view out's: in the mirror the light itself, in HDR
// with the toe taken off, else tonemapped and dithered.
let TREE_CARD = "#define TREE_CARD 1\n";
let CARD_VERT = """
    layout(set = 1, binding = 1) uniform TreeCard { vec4 card_corners[4]; };
    layout(location = 0) out vec2 v_uv;
    const int CARD_CORNER[6] = int[6](0, 1, 2, 0, 2, 3);
    const vec2 CARD_UV[4] = vec2[4](vec2(0.0, 0.0), vec2(1.0, 0.0), vec2(1.0, 1.0), vec2(0.0, 1.0));
    void main() {
        int k = CARD_CORNER[gl_VertexIndex];
        vec3 w = card_corners[k].xyz;
        v_uv = CARD_UV[k];
        vec3 pos = eye.xyz + (w - eye.xyz) * 0.125;
        gl_Position = view_proj * vec4(pos, 1.0);
        gl_Position.z = gl_Position.w * 0.99994;
    }
    """;
let CARD_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D tree_card;
    layout(set = 3, binding = 1) uniform Outside { vec4 exposure; vec4 sun_disc; vec4 sun_glare; vec4 sun_tree; vec4 sky_gain;
                                               vec4 aureole_a; vec4 aureole_b; };
    layout(location = 0) in vec2 v_uv;
    layout(location = 0) out vec4 result;
    vec3 card_encode(vec3 c) {
        c = clamp(c, 0.0, 1.0);
        return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
    }
    void main() {
        vec4 t = texture(tree_card, v_uv);
        vec3 c = t.rgb / max(t.a, 1e-4);
        if (exposure.z > 0.0) {
            result = vec4(mirror_light(c * exposure.z) * t.a, t.a);
            return;
        }
    #ifdef HDR_OUT
        result = vec4(room_toe(c) * t.a, t.a);
    #else
        c = tonemap(c) * vec3(1.02, 1.0, 0.97);
        float n = fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
        result = vec4((card_encode(c) + n / 255.0) * t.a * (1.0 - screen.z), t.a);
    #endif
    }
    """;

// The wood: a tube's vertex as made, a ribbon's turned to face the eye and kept at least
// tree_look.w pixels wide, its coverage the share of that its true width is (Persson's
// phone-wire antialiasing), so a twig thinner than a pixel fades rather than breaks up. The
// ribbons blend by that coverage, drawn last with the depth test and writing none.
let TREE_WOOD_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 1) in vec3 a_normal;
    layout(location = 2) in vec3 a_along;
    layout(location = 3) in vec2 a_uv;
    layout(location = 4) in vec4 a_light;
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec3 v_along;
    layout(location = 3) out vec2 v_uv;
    layout(location = 4) out vec3 v_light;
    void main() {
        vec3 pos = tree_world(tree_moved(a_pos, a_light.w));
        vec3 along = tree_way(a_along);
        float cover = 1.0;
    #ifdef TREE_RIBBON
        vec3 side = normalize(cross(along, eye.xyz - pos));
        vec4 clip = view_proj * vec4(pos, 1.0);
        vec3 d = side * a_light.z;
        vec4 c2 = view_proj * vec4(pos + d, 1.0);
        float half_px = length((c2.xy / c2.w - clip.xy / clip.w) * 0.5 * screen.xy);
        float wide = max(half_px, 0.5 * tree_look.w);
        cover = half_px / wide;
        pos += side * (a_uv.x * a_light.z * wide / max(half_px, 1e-4));
        v_normal = side;
    #else
        v_normal = tree_way(a_normal);
        cover = a_light.z;
    #endif
        v_world = pos;
        v_along = along;
        v_uv = a_uv;
        v_light = vec3(a_light.x, a_light.y, cover);
        gl_Position = tree_clip(pos);
    }
    """;

// The wood lit by the sky and the sun, each through the crown's shade at the vertex (the
// grid's, model3d's crown_light): dark against the light with a rim where the sun grazes it.
// A ribbon round across its width, plain young-bark colour. A tube's bark comes from the
// Norway maple age layers (trees::bark_maple, task 132: slot 0 height, slot 1 cavity, slot 2
// detail), blended by the age its radius gives (v_light.z) and sampled across two world-space
// anti-tiled layers (layer B horizontally mirrored and 0.74x vertically stretched via
// textureGrad). Per tier: high central slopes, TREE_BARK_STANDARD forward slopes,
// TREE_BARK_PHONE screen derivatives. tree_matte carries shoot scatter (x), Oren-Nayar
// roughness (y), and grain-coupled moss (z); tree_skin carries fine detail (x), albedo
// drift/macro variation (y), crustose lichen (z), and optional horizon-masked GGX specular
// (w, F0 0.034 / IOR 1.45, roughness 0.58 shoots to 0.94 trunk, zero on moss).
let TREE_BARK_STANDARD = "#define TREE_BARK_STANDARD 1\n";
let TREE_BARK_PHONE = "#define TREE_BARK_PHONE 1\n";
let TREE_WOOD_FRAG = """
    #ifndef TREE_RIBBON
    layout(set = 2, binding = 0) uniform sampler2D bark;
    layout(set = 2, binding = 1) uniform sampler2D bark_cavity;
    layout(set = 2, binding = 2) uniform sampler2D bark_detail;
    #endif
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec3 v_along;
    layout(location = 3) in vec2 v_uv;
    layout(location = 4) in vec3 v_light;
    layout(location = 0) out vec4 result;
    const vec3 BARK_SCATTER = vec3(1.0, 0.72, 0.5);
    // Norway maple bark palette (task 132, linear reflectance in the lower dark-bark half of
    // Juola et al. 2022's 0.05-0.15 range for mature Acer platanoides).
    const vec3 MAPLE_CREST = vec3(0.067, 0.059, 0.051);
    const vec3 MAPLE_WARM = vec3(0.075, 0.059, 0.045);
    const vec3 MAPLE_COOL = vec3(0.061, 0.060, 0.055);
    const vec3 MAPLE_FLANK = vec3(0.039, 0.035, 0.029);
    const vec3 MAPLE_FURROW = vec3(0.018, 0.015, 0.013);
    const vec3 MAPLE_YOUNG = vec3(0.063, 0.060, 0.052);
    const vec3 MAPLE_LICHEN = vec3(0.106, 0.117, 0.090);
    const vec3 MAPLE_MOSS = vec3(0.017, 0.032, 0.008);
    const vec3 MAPLE_MOSS_TIP = vec3(0.037, 0.060, 0.013);
    // The detail's relief at its full strength: the cork's fine relief and the secondary
    // cracks' depth, millimetres a unit of the texel.
    const float MAPLE_FINE_MM = 0.9;
    const float MAPLE_CRACK_MM = 1.5;
    // The age layers' weights (trees::BARK_AGES: 0.45, 0.65, 0.82, 1), each a tent.
    vec4 bark_weights(float a) {
        return vec4(clamp((0.65 - a) / 0.2, 0.0, 1.0),
                    clamp(min((a - 0.45) / 0.2, (0.82 - a) / 0.17), 0.0, 1.0),
                    clamp(min((a - 0.65) / 0.17, (1.0 - a) / 0.18), 0.0, 1.0),
                    clamp((a - 0.82) / 0.18, 0.0, 1.0));
    }
    #ifndef TREE_RIBBON
    // Smooth 3D value noise in world metres for seamless non-repeating vertical slip and
    // broad tonal/moss variation on the trunk (zero tile repetition, zero wrap seam).
    float bark_hash3(vec3 p) {
        vec3 q = fract(p * 0.1031);
        q += dot(q, q.yzx + 33.33);
        return fract((q.x + q.y) * q.z);
    }
    float bark_noise3(vec3 p) {
        vec3 i = floor(p);
        vec3 f = p - i;
        vec3 u = f * f * (3.0 - 2.0 * f);
        float n00 = mix(bark_hash3(i), bark_hash3(i + vec3(1.0, 0.0, 0.0)), u.x);
        float n10 = mix(bark_hash3(i + vec3(0.0, 1.0, 0.0)), bark_hash3(i + vec3(1.0, 1.0, 0.0)), u.x);
        float n01 = mix(bark_hash3(i + vec3(0.0, 0.0, 1.0)), bark_hash3(i + vec3(1.0, 0.0, 1.0)), u.x);
        float n11 = mix(bark_hash3(i + vec3(0.0, 1.0, 1.0)), bark_hash3(i + vec3(1.0, 1.0, 1.0)), u.x);
        return mix(mix(n00, n10, u.y), mix(n01, n11, u.y), u.z);
    }
    // Dual-layer anti-tiled maple height at physical offset ofs from (uv1, uv2): layer B is
    // mirrored horizontally (-v_uv.x, preserving exact integer wrap seams) and stretched by an
    // irrational vertical ratio (0.74x), blended by world-space mix_b; ~70% of pixels sample
    // only one layer using precomputed gradients (zero mip seams, zero repeating rings).
    vec2 maple_heights(vec2 uv1, vec2 uv2, vec2 g1x, vec2 g1y, vec2 g2x, vec2 g2y, vec4 wt, vec2 dw, float mix_b, vec2 ofs) {
        vec2 h1 = vec2(0.0);
        vec2 h2 = vec2(0.0);
        if (mix_b < 0.999) {
            vec2 p1 = uv1 + ofs;
            h1.x = dot(textureGrad(bark, p1, g1x, g1y), wt);
            if (dw.x + dw.y > 0.0) h1.y = dot(textureGrad(bark_detail, p1, g1x, g1y).rg, dw);
        }
        if (mix_b > 0.001) {
            vec2 p2 = uv2 + vec2(-ofs.x, ofs.y * 0.74);
            h2.x = dot(textureGrad(bark, p2, g2x, g2y), wt);
            if (dw.x + dw.y > 0.0) h2.y = dot(textureGrad(bark_detail, p2, g2x, g2y).rg, dw);
        }
        return mix(h1, h2, mix_b);
    }
    #endif
    void main() {
        vec3 l = normalize(light_dir.xyz);
        vec3 v = normalize(eye.xyz - v_world);
        float sun = pow(max(v_light.x, 1e-4), tree_look.y);
        float sky = pow(max(v_light.y, 1e-4), tree_look.y);
    #ifdef TREE_RIBBON
        float u = clamp(v_uv.x, -1.0, 1.0);
        vec3 n = normalize(normalize(v_normal) * u + v * sqrt(max(1.0 - u * u, 0.0)));
        vec3 albedo = MAPLE_YOUNG * tree_tint.z;
        float ndl = dot(n, l);
        vec3 c = albedo * (tree_sky(n) * (sky * tree_light.y) + vec3(max(ndl, 0.0) * sun * tree_light.x));
    #else
        vec3 n0 = normalize(v_normal);
        vec3 t = normalize(v_along);
        vec3 round_way = cross(n0, t);
        vec2 uv_dx = dFdx(v_uv);
        vec2 uv_dy = dFdy(v_uv);
        vec2 footprint = abs(uv_dx) + abs(uv_dy);
        float age = clamp((log(max(v_light.z, 1e-4)) - tree_bark.w) * tree_bark.z, 0.0, 1.0);
        vec4 wt = bark_weights(age);
        float grown = smoothstep(0.15, 0.45, age);
        float cracked = smoothstep(0.28, 0.72, age);
        vec3 wm = v_world * (1.0 / 30.48);
    #ifdef TREE_BARK_PHONE
        float slip = 0.5;
        float slip2 = 0.5;
        float mix_b = 0.0;
        float mac = 0.5;
        float moss_n = 0.5;
    #else
        float slip = bark_noise3(wm * vec3(2.2, 0.9, 2.2) + vec3(3.1, 1.7, 5.3));
        float slip2 = bark_noise3(wm * vec3(1.7, 1.1, 1.7) + vec3(9.7, 4.3, 1.9));
        float mix_b = smoothstep(0.38, 0.62, bark_noise3(wm * vec3(1.85, 1.15, 1.85) + vec3(5.3, 2.7, 8.1)));
        float mac = 0.65 * bark_noise3(wm * vec3(1.4, 0.8, 1.4) + vec3(11.3, 4.7, 2.9))
                  + 0.35 * bark_noise3(wm * vec3(4.2, 2.0, 4.2) + vec3(7.1, 9.3, 1.1));
        float moss_n = 0.60 * bark_noise3(wm * vec3(3.2, 0.65, 3.2) + vec3(19.1, 8.3, 13.7))
                     + 0.40 * bark_noise3(wm * vec3(9.5, 5.5, 9.5) + vec3(3.7, 15.1, 6.3));
    #endif
        vec2 uv1 = vec2(v_uv.x, v_uv.y * 0.5 + (slip - 0.5) * 0.40);
        vec2 uv2 = vec2(-v_uv.x + 0.37, v_uv.y * 0.37 + 0.61 + (slip2 - 0.5) * 0.40);
        vec2 g1x = vec2(uv_dx.x, uv_dx.y * 0.5);
        vec2 g1y = vec2(uv_dy.x, uv_dy.y * 0.5);
        vec2 g2x = vec2(-uv_dx.x, uv_dx.y * 0.37);
        vec2 g2y = vec2(-uv_dy.x, uv_dy.y * 0.37);
        vec2 e = max(vec2(footprint.x, footprint.y * 0.5), vec2(1.0 / 256.0, 1.0 / 512.0));
        vec4 dt = vec4(0.5, 1.0, 0.5, 0.0);
        if (tree_skin.x + tree_skin.y + tree_skin.z + tree_matte.z > 0.0) {
            vec4 dt1 = mix_b < 0.999 ? textureGrad(bark_detail, uv1, g1x, g1y) : vec4(0.0);
            vec4 dt2 = mix_b > 0.001 ? textureGrad(bark_detail, uv2, g2x, g2y) : vec4(0.0);
            dt = mix(dt1, dt2, mix_b);
        }
        vec2 dw = tree_skin.x * vec2(MAPLE_FINE_MM * mix(0.35, 1.0, age), MAPLE_CRACK_MM * cracked);
        float h1 = mix_b < 0.999 ? dot(textureGrad(bark, uv1, g1x, g1y), wt) : 0.0;
        float h2 = mix_b > 0.001 ? dot(textureGrad(bark, uv2, g2x, g2y), wt) : 0.0;
        float h = mix(h1, h2, mix_b);
        float hd = dot(dt.rg, dw);
        float k = 25.5 * grown;
    #ifdef TREE_BARK_PHONE
        float hm = h * k + hd;
        vec2 dh = vec2(dFdx(hm), dFdy(hm));
        vec2 du = dFdx(uv1);
        vec2 dv = dFdy(uv1);
        float det = du.x * dv.y - du.y * dv.x;
        float sx = (dh.x * dv.y - dh.y * du.y) / (abs(det) > 1e-12 ? det : 1e-12);
        float sy = (dh.y * du.x - dh.x * dv.x) / (abs(det) > 1e-12 ? det : 1e-12);
    #else
    #ifdef TREE_BARK_STANDARD
        dw.x *= 0.65;
        hd = dot(dt.rg, dw);
        vec2 ha = maple_heights(uv1, uv2, g1x, g1y, g2x, g2y, wt, dw, mix_b, vec2(e.x, 0.0));
        vec2 hb = maple_heights(uv1, uv2, g1x, g1y, g2x, g2y, wt, dw, mix_b, vec2(0.0, e.y));
        float sx = ((ha.x - h) * k + ha.y - hd) / e.x;
        float sy = ((hb.x - h) * k + hb.y - hd) / e.y;
    #else
        vec2 hr = maple_heights(uv1, uv2, g1x, g1y, g2x, g2y, wt, dw, mix_b, vec2(e.x, 0.0));
        vec2 hl = maple_heights(uv1, uv2, g1x, g1y, g2x, g2y, wt, dw, mix_b, vec2(-e.x, 0.0));
        vec2 hu = maple_heights(uv1, uv2, g1x, g1y, g2x, g2y, wt, dw, mix_b, vec2(0.0, e.y));
        vec2 hdn = maple_heights(uv1, uv2, g1x, g1y, g2x, g2y, wt, dw, mix_b, vec2(0.0, -e.y));
        float sx = ((hr.x - hl.x) * k + hr.y - hl.y) / (2.0 * e.x);
        float sy = ((hu.x - hdn.x) * k + hu.y - hdn.y) / (2.0 * e.y);
    #endif
    #endif
        // 250 mm round by 1000 mm along (dual mirrored/stretched layers kill repeating rings).
        vec3 n = normalize(n0 - round_way * (sx * tree_bark.y / 250.0) - t * (sy * tree_bark.y / 1000.0));
        float c1 = mix_b < 0.999 ? dot(textureGrad(bark_cavity, uv1, g1x, g1y), wt) : 0.0;
        float c2 = mix_b > 0.001 ? dot(textureGrad(bark_cavity, uv2, g2x, g2y), wt) : 0.0;
        float cavity = mix(1.0, mix(c1, c2, mix_b), grown);
        cavity *= 1.0 - 0.28 * tree_skin.x * cracked * (1.0 - dt.g);
        float mm = (h * 255.0 - 128.0) * 0.1;
        vec3 ridge = MAPLE_CREST;
        if (tree_skin.y > 0.0) {
            float drift = clamp((0.55 * dt.b + 0.45 * mac - 0.5) * 2.2, -1.0, 1.0);
            vec3 drifted = mix(MAPLE_CREST, drift > 0.0 ? MAPLE_COOL : MAPLE_WARM, abs(drift));
            ridge = mix(MAPLE_CREST, drifted, clamp(tree_skin.y, 0.0, 1.0));
        }
        // Smooth three-tier tonal gradation (furrow floor -> rough flank -> ridge crest),
        // blended from smoother olive-grey young bark on shoots and thin branches.
        float t_flank = smoothstep(-6.5, -1.8, mm);
        float t_crest = smoothstep(-2.2, 2.0, mm) * smoothstep(0.28, 0.85, cavity);
        vec3 old_albedo = mix(mix(MAPLE_FURROW, MAPLE_FLANK, t_flank), ridge, t_crest);
        vec3 albedo = mix(MAPLE_YOUNG, old_albedo, grown);
        if (tree_skin.y > 0.0) {
            float macro_val = mix(1.0, 0.78 + 0.44 * mac, clamp(tree_skin.y, 0.0, 1.0));
            float micro_val = mix(1.0, 0.88 + 0.24 * dt.r, clamp(tree_skin.y, 0.0, 1.0));
            albedo *= macro_val * micro_val;
        }
        albedo *= 1.0 - 0.30 * tree_skin.x * cracked * (1.0 - dt.g);
        float moss_amt = 0.0;
        if (tree_matte.z > 0.0) {
            // Velvety Estonian park-maple moss: vertical runoff colonies broken up by the
            // bark's own ridges and cork tufts (height-coupled threshold so edges hug grain
            // instead of painting soft blobs), darker damp bark around the edge, matte.
            float low_trunk = 1.0 - smoothstep(-0.3, 5.2, wm.y);
            float shade_side = 0.60 + 0.40 * clamp(-n0.z, 0.0, 1.0);
            float moss_field = moss_n * 0.68 + dt.r * 0.34 + (1.0 - t_crest) * 0.16 + (0.28 + 0.72 * low_trunk) * 0.28 * shade_side;
            float moss_edge = mix(1.08, 0.62, clamp(tree_matte.z, 0.0, 1.0));
            float damp = smoothstep(moss_edge - 0.12, moss_edge + 0.04, moss_field) * clamp(tree_matte.z, 0.0, 1.0) * grown;
            albedo *= 1.0 - 0.18 * damp;
            moss_amt = smoothstep(moss_edge, moss_edge + 0.20, moss_field) * clamp(tree_matte.z * 1.4, 0.0, 0.90) * grown;
            vec3 moss_rgb = mix(MAPLE_MOSS, MAPLE_MOSS_TIP, smoothstep(0.42, 0.82, dt.r));
            albedo = mix(albedo, moss_rgb, moss_amt);
        }
        float lichen = clamp(dt.a * smoothstep(0.40, 0.68, moss_n) * tree_skin.z, 0.0, 1.0) * grown * (1.0 - moss_amt);
        albedo = mix(albedo, MAPLE_LICHEN * (0.85 + 0.30 * dt.r), lichen) * tree_tint.z;
        float grazing = clamp(abs(dot(n, l)) + 2.0 * cavity * cavity - 1.0, 0.0, 1.0);
        float hemi = smoothstep(-0.08, 0.18, dot(n0, l));
        float v_hemi = smoothstep(0.0, 0.25, dot(n0, v));
        float ndl = dot(n, l);
        float diffuse = max(ndl, 0.0);
        if (tree_matte.y > 0.0) {
            float sig = tree_matte.y * mix(0.55, 1.0, age);
            float s2 = sig * sig;
            float nv = clamp(dot(n, v), 0.02, 1.0);
            vec3 lp = l - n * ndl;
            vec3 vp = v - n * nv;
            float facing = max(dot(lp, vp) / max(length(lp) * length(vp), 1e-4), 0.0);
            float ti = acos(clamp(ndl, 0.0, 1.0));
            float tr = acos(nv);
            diffuse *= 1.0 - 0.5 * s2 / (s2 + 0.33) + 0.45 * s2 / (s2 + 0.09) * facing * sin(max(ti, tr)) * tan(min(ti, tr));
        }
        vec3 sunlit = vec3(diffuse * grazing * hemi);
        float w = tree_matte.x * (1.0 - smoothstep(0.05, 0.65, age));
        if (w > 0.0) {
            sunlit += BARK_SCATTER * (max(max(ndl + w, 0.0) / (1.0 + w) - max(ndl, 0.0), 0.0) * cavity);
        }
        vec3 c = albedo * (tree_sky(n) * (sky * tree_light.y * cavity) + sunlit * (sun * tree_light.x));
        if (tree_skin.w > 0.0 && ndl > 0.0) {
            float r = mix(0.58, 0.94, age) + 0.06 * lichen;
            float a2 = r * r * r * r;
            float nv = clamp(dot(n, v), 0.08, 1.0);
            vec3 hv = normalize(l + v);
            float nh = max(dot(n, hv), 0.0);
            float dd = nh * nh * (a2 - 1.0) + 1.0;
            float vis = 0.5 / (ndl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(ndl * ndl * (1.0 - a2) + a2));
            float f = 0.034 + 0.966 * pow(1.0 - max(dot(l, hv), 0.0), 5.0);
            float spec_mask = hemi * v_hemi * cavity * (1.0 - moss_amt);
            c += vec3(a2 / (dd * dd) * vis * f * ndl * grazing * spec_mask * sun * tree_light.x * tree_skin.w);
        }
    #endif
        result = tree_out(c);
    #ifdef TREE_RIBBON
        result *= v_light.z;
    #endif
    }
    """;

// The leaves: each a card (trees::leaf_cards, LEAF_VEC4S vec4s an instance after the bent
// shapes' TREE_SHAPE_VEC4S), two triangles over leaf_atlas::QUAD in the leaf's frame, its
// blade's base at the foot, y along its axis a blade length a unit, x across it the card's
// half width a unit; the atlas's texel from the cell's foot and SCALE (leaf_atlas). The
// card's face.w packs which of the atlas's leaves (3 bits), its bent shape (3), how far
// toward it (6) and its twist (6, about the midrib, a radian at most at its tip). With
// TREE_LEAF_BENT the blade is a mesh of trees::leaf_shapes, drawn as a triangle list from
// the buffer's start: TREE_LEAF_ROWS the card in four rows bent along its midrib (the
// standard tier's, 24 vertices), TREE_LEAF_FAN a fan hugging the leaf's outline (the high
// tier's, 78); each vertex the flat one moved toward the shape's by the amount, then
// twisted. The wind moves the whole card as its shadow moves (tree_leaf_move); with
// TREE_FLUTTER it also turns about its stalk's axis, a few degrees, fast, each leaf on its
// own phase and rate, which the shadow doesn't follow (its middle stays where it was).
// Still air (the wind's seconds held at 0) turns nothing.
let TREE_LEAF_ROWS = "#define TREE_LEAF_BENT 1\n#define TREE_LEAF_ROWS 1\n";
let TREE_LEAF_BLADE = "#define TREE_LEAF_BENT 1\n#define TREE_LEAF_BLADE 1\n";
let TREE_LEAF_FAN = "#define TREE_LEAF_BENT 1\n#define TREE_LEAF_FAN 1\n";
let TREE_LEAF_VERT = """
    layout(std430, set = 0, binding = 0) readonly buffer TreeCards { vec4 tree_cards[]; };
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec2 v_uv;
    layout(location = 3) out vec4 v_leaf;
    const int TREE_SHAPE_VEC4S = 9504;
    const int TREE_ROW_VEC4S = 288;
    const int TREE_BLADE_OFFSET = 7776;
    const int TREE_ROW_VERTICES = 24;
    const int TREE_FAN_VERTICES = 78;
    const int TREE_BLADE_VERTICES = 18;
    const int TREE_SHAPES = 6;
    const vec2 LEAF_CORNERS[6] = vec2[6](vec2(-1.0, 0.0), vec2(1.0, 0.0), vec2(1.0, 1.0),
                                         vec2(-1.0, 0.0), vec2(1.0, 1.0), vec2(-1.0, 1.0));
    void main() {
        int at = TREE_SHAPE_VEC4S + gl_InstanceIndex * 4;
        vec4 base = tree_cards[at];
        vec4 along = tree_cards[at + 1];
        vec4 face = tree_cards[at + 2];
        int code = int(face.w + 0.5);
        int kind = code & 7;
    #ifdef TREE_LEAF_BENT
        int shape = (code >> 3) & 7;
        float amount = float((code >> 6) & 63) / 63.0;
        float twist = shape == 0 ? 0.0 : float((code >> 12) - 32) / 31.0;
    #ifdef TREE_LEAF_FAN
        int flat_at = TREE_ROW_VEC4S + (kind * TREE_SHAPES * TREE_FAN_VERTICES + gl_VertexIndex) * 2;
        int bent_at = flat_at + shape * TREE_FAN_VERTICES * 2;
    #else
    #ifdef TREE_LEAF_BLADE
        int flat_at = TREE_BLADE_OFFSET + (kind * TREE_SHAPES * TREE_BLADE_VERTICES + gl_VertexIndex) * 2;
        int bent_at = flat_at + shape * TREE_BLADE_VERTICES * 2;
    #else
        int flat_at = gl_VertexIndex * 2;
        int bent_at = flat_at + shape * TREE_ROW_VERTICES * 2;
    #endif
    #endif
        vec4 flat0 = tree_cards[flat_at];
        vec4 flat1 = tree_cards[flat_at + 1];
        vec4 bent0 = tree_cards[bent_at];
        vec4 bent1 = tree_cards[bent_at + 1];
        float lx = flat0.w;
        float ly = flat1.w;
        vec3 q = mix(flat0.xyz, bent0.xyz, amount);
        vec3 qn = normalize(mix(flat1.xyz, bent1.xyz, amount));
        float tw = twist * max(q.y, 0.0);
        float tc = cos(tw);
        float ts = sin(tw);
        q = vec3(q.x * tc - q.z * ts, q.y, q.x * ts + q.z * tc);
        qn = vec3(qn.x * tc - qn.z * ts, qn.y, qn.x * ts + qn.z * tc);
    #else
        vec2 k = LEAF_CORNERS[gl_VertexIndex];
        float lx = k.x * 0.853;
        float ly = mix(-0.573, 1.133, k.y);
    #endif
        vec3 n = face.xyz;
        vec3 across = cross(n, along.xyz);
        vec4 light = tree_cards[at + 3];
        vec3 mid = base.xyz + along.xyz * (0.5 * base.w);
    #ifdef TREE_WIND
        vec2 map_m = tree_on_map(mid);
        vec3 leaf_shift = vec3(tree_layer_move(map_m, tree_layer_of(mid.z)), 0.0);
    #else
        vec3 leaf_shift = vec3(0.0);
    #endif
    #ifdef TREE_FLUTTER
        float gust_f = tree.x > 0.0 ? wind_at(map_m).y : 0.0;
        float seed = light.w;
        float rate = tree_depth.w * (0.8 + 0.4 * fract(seed * 7.13));
        float phase = seed * 6.2832;
        float t = wind.z * wind.y;
        // Mostly stable in calm air; smoothly rocks and flutters when a gust passes through.
        float rock = 0.08 * sin(t * (0.35 * rate) + phase)
                   + gust_f * (0.65 * sin(t * (0.55 * rate) + phase) + 0.35 * sin(t * rate + phase * 1.7));
        float turn = tree_depth.z * clamp(wind.x / 0.06, 0.0, 2.0) * (rock - 0.08 * sin(phase));
        float c = cos(turn);
        float s = sin(turn);
        vec3 turned_across = across * c + n * s;
        n = n * c - across * s;
        across = turned_across;
    #endif
    #ifdef TREE_LEAF_BENT
        vec3 p = base.xyz + across * (q.x * along.w) + along.xyz * (q.y * base.w) + n * (q.z * base.w) + leaf_shift;
        n = normalize(across * qn.x + along.xyz * qn.y + n * qn.z);
    #else
        vec3 p = base.xyz + across * (lx * along.w) + along.xyz * (ly * base.w) + leaf_shift;
    #endif
        vec3 pos = tree_world(p);
        vec2 cell = vec2(float(kind % 4), float(kind / 4)) * 256.0;
        v_uv = (cell + vec2(128.0 + lx * 150.0, 170.0 - ly * 150.0)) / vec2(1024.0, 512.0);
        v_world = pos;
        v_normal = tree_way(n);
        v_leaf = light;
        gl_Position = tree_clip(pos);
    }
    """;

// A leaf's texel (leaf_atlas's two layers): its outline cut where it crosses a half, the
// edge sharpened to a pixel; with TREE_COVERAGE in a multisampled pass (gfx's, whose
// pipeline turns alpha-to-coverage on) that edge is the alpha the hardware turns into the
// samples covered, else the cut is dithered across it (ngfx, which has no
// alpha-to-coverage: docs/goose-findings.md, and a pass of one sample); its colour as
// leaf_atlas::texel_color makes it, from the front and through it. Lit from the front by
// the sky and the sun, or seen against the sun by the light through it: the back colour
// times the sun on its face, more toward the sun's own way (a Henyey-Greenstein lobe, g
// 0.3, its share tree_light.w), and the sun deeper and redder in the crown's shade.
let TREE_LEAF_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D leaf_shape;
    layout(set = 2, binding = 1) uniform sampler2D leaf_marks;
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec2 v_uv;
    layout(location = 3) in vec4 v_leaf;
    layout(location = 0) out vec4 result;
    const vec3 STALK = vec3(0.2, 0.035, 0.015);
    const vec3 OAK_STALK = vec3(0.085, 0.068, 0.048);
    const vec3 TAR = vec3(0.012, 0.01, 0.008);
    #ifdef TREE_OAK
    vec3 leaf_tint_color(float t) {
        vec3 green = vec3(0.032, 0.082, 0.016);
        vec3 olive = vec3(0.19, 0.18, 0.036);
        vec3 ochre = vec3(0.34, 0.20, 0.042);
        vec3 russet = vec3(0.26, 0.13, 0.038);
        vec3 copper = vec3(0.15, 0.085, 0.036);
        if (t < 0.65) { return mix(green, olive, t / 0.65); }
        if (t < 1.15) { return mix(olive, ochre, (t - 0.65) / 0.50); }
        if (t < 1.60) { return mix(ochre, russet, (t - 1.15) / 0.45); }
        return mix(russet, copper, clamp((t - 1.60) / 0.40, 0.0, 1.0));
    }
    #else
    vec3 leaf_tint_color(float t) {
        vec3 green = vec3(0.045, 0.11, 0.012);
        vec3 lime = vec3(0.3, 0.33, 0.02);
        vec3 gold = vec3(0.62, 0.34, 0.01);
        vec3 orange = vec3(0.6, 0.14, 0.008);
        vec3 red = vec3(0.42, 0.045, 0.006);
        if (t < 0.7) { return mix(green, lime, t / 0.7); }
        if (t < 1.0) { return mix(lime, gold, (t - 0.7) / 0.3); }
        if (t < 1.5) { return mix(gold, orange, (t - 1.0) / 0.5); }
        return mix(orange, red, clamp((t - 1.5) / 0.5, 0.0, 1.0));
    }
    #endif
    void main() {
        vec4 s = texture(leaf_shape, v_uv);
        float a = (s.a - 0.5) / max(fwidth(s.a), 1e-4) + 0.5;
    #ifdef TREE_COVERAGE
        bool cover = tree_origin.w > 1.5;
        if (cover ? a <= 0.0 : a < tree_hash(floor(gl_FragCoord.xy)) * 0.98 + 0.01) { discard; }
    #else
    #ifdef TREE_FAR_LEAVES
        if (max(a, s.a) < tree_hash(floor(gl_FragCoord.xy) + v_leaf.w * vec2(613.0, 291.0)) * 0.98 + 0.01) { discard; }
    #else
        if (a < tree_hash(floor(gl_FragCoord.xy)) * 0.98 + 0.01) { discard; }
    #endif
    #endif
        vec4 m = texture(leaf_marks, v_uv);
        float tint = clamp(v_leaf.x + tree_tint.x + (v_leaf.w - 0.5) * tree_look.z, 0.0, 2.0);
        float t = clamp(tint + (s.g - 0.5) * 0.7 - m.a * 0.6, 0.0, 2.0);
        vec3 c0 = leaf_tint_color(t) * s.r;
        float grey = dot(c0, vec3(0.2126, 0.7152, 0.0722));
        c0 = mix(vec3(grey), c0, tree_tint.y);
    #ifdef TREE_OAK
        vec3 stalk_c = OAK_STALK;
    #else
        vec3 stalk_c = STALK;
    #endif
        vec3 front = mix(c0, c0 * 1.25 + vec3(0.03, 0.03, 0.01), s.b * 0.6);
        front = mix(mix(front, stalk_c, m.b), TAR, m.g);
        vec3 back = pow(max(c0, vec3(1e-4)), vec3(1.35)) * 2.4 * (1.0 - 0.55 * m.r);
        back = mix(mix(back, stalk_c * 0.25, m.b), TAR, m.g);
        vec3 l = normalize(light_dir.xyz);
        vec3 v = normalize(eye.xyz - v_world);
        vec3 n = normalize(v_normal);
        float nv = dot(n, v);
        vec3 nf = nv < 0.0 ? -n : n;
    #ifdef TREE_OAK
        // English oak leaves have a paler, slightly greyer matte underside.
        if (nv < 0.0) {
            float lum = dot(front, vec3(0.2126, 0.7152, 0.0722));
            front = mix(front, vec3(lum) * 1.22 + vec3(0.014, 0.017, 0.011), 0.34);
        }
    #endif
        float nl = dot(nf, l);
        float sun = pow(max(v_leaf.y, 1e-4), tree_look.y);
        float sky = pow(max(v_leaf.z, 1e-4), tree_look.y);
        vec3 sun_color = mix(vec3(1.0), vec3(1.0, 0.72, 0.42), (1.0 - sun) * tree_tint.w) * tree_light.x;
        vec3 c = front * tree_sky(nf) * (sky * tree_light.y);
        if (nl >= 0.0) {
            c += front * sun_color * (nl * sun);
        } else {
            float g = 0.3;
            float hg = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * dot(-l, v), 1.5);
            c += back * sun_color * (-nl * sun * tree_light.z * mix(1.0, hg, tree_light.w));
        }
        result = tree_out(c);
    #ifdef TREE_COVERAGE
        if (cover) { result.a = clamp(a, 0.0, 1.0); }
    #endif
    }
    """;

// Pre-lit multi-azimuth park card bake (task 137 step 3): renders each park species from
// 4 park azimuth sectors (-42°, -14°, +14°, +42°) with real 3D tree lighting (sun diffuse +
// crown_grid Beer-Lambert sun transmission, sky fill + crown_grid sky AO, cylindrical shaded
// trunks with bark relief and canopy shadows, two-sided leaf backlighting + HG lobe) at 2x
// supersampling into a single linear HDR RGBA16F atlas with mipmaps. When bake_half.w > 0.5
// (sun_tile), writes depth along the sun into r and coverage into a for the park sun map.
// The grove's bake of the twigs (GROVE_WOOD_BAKE_VERT and FRAG): ribbons turned to face the
// view, at least GROVE_TWIG texels wide.
let GROVE_RIBBON = "#define GROVE_RIBBON 1\n";

let GROVE_BAKE_HEAD = """
    layout(set = FRAME_SET, binding = 0) uniform GroveBake {
        vec4 bake_center_r; // xyz local centre, w sphere radius R (for sun tiles)
        vec4 bake_d;        // xyz view direction (toward camera in park frame), w species index
        vec4 bake_x;        // xyz right axis, w fine tile width (px)
        vec4 bake_y;        // xyz up axis, w shade power (tree_shade)
        vec4 bake_half;     // xyz tight ortho half-extents (half_u, half_v, half_d), w > 0.5 for sun tile
        vec4 bake_sun;      // xyz sun direction in park frame, w sun-reddening in crown shade
        vec4 bake_light;    // x sun, y sky, z leaf transmittance, w HG forward-lobe share
    };
    """;

let GROVE_WOOD_BAKE_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 1) in vec3 a_normal;
    layout(location = 2) in vec3 a_along;
    layout(location = 3) in vec2 a_uv;
    layout(location = 4) in vec4 a_light;
    layout(location = 0) out vec3 v_normal;
    layout(location = 1) out float v_depth;
    layout(location = 2) out vec2 v_ao;
    layout(location = 3) out vec2 v_uv;
    layout(location = 4) out vec2 v_hr;
    layout(location = 5) out vec3 v_along;
    void main() {
        vec3 H = bake_half.xyz;
    #ifdef GROVE_RIBBON
        // A twig: its axis widened to its radius, at least GROVE_TWIG of a texel, across the view.
        const float GROVE_TWIG = 0.7;
        vec3 side = normalize(cross(a_along, bake_d.xyz));
        float wide = max(a_light.z, GROVE_TWIG * max(H.x, H.y) * 2.0 / bake_x.w);
        vec3 p = a_pos + side * (a_uv.x * wide);
        v_normal = normalize(bake_d.xyz + side * (0.6 * a_uv.x));
    #else
        vec3 p = a_pos;
        v_normal = normalize(a_normal);
    #endif
        v_along = normalize(a_along);
        // Real crown sun transmission (a_light.x) and crown sky AO (a_light.y); a_light.z is branch radius.
        v_ao = clamp(a_light.xy, 0.0, 1.0);
        vec3 q = p - bake_center_r.xyz;
        float u = dot(q, bake_x.xyz) / H.x;
        float v = dot(q, bake_y.xyz) / H.y;
        float h = dot(q, bake_d.xyz);
        float d01 = clamp((H.z - h) / (2.0 * H.z), 0.0, 1.0);
        v_depth = d01;
        v_uv = a_uv;
        // Height over the foot and the branch's radius, metres (the birch's bark).
        v_hr = vec2(a_pos.y, a_light.z) / 30.48;
        gl_Position = vec4(u, v, d01, 1.0);
    }
    """;

let GROVE_WOOD_BAKE_FRAG = """
    layout(location = 0) in vec3 v_normal;
    layout(location = 1) in float v_depth;
    layout(location = 2) in vec2 v_ao;
    layout(location = 3) in vec2 v_uv;
    layout(location = 4) in vec2 v_hr;
    layout(location = 5) in vec3 v_along;
    layout(location = 0) out vec4 out_lit;
    const vec3 GROVE_SKY = vec3(0.526, 0.601, 0.716);
    const vec3 GROVE_GROUND = vec3(0.17, 0.12, 0.02);
    float bark_hash(vec2 p) {
        vec3 p3 = fract(vec3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.x + p3.y) * p3.z);
    }
    float bark_noise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        vec2 u = f * f * (3.0 - 2.0 * f);
        return mix(mix(bark_hash(i), bark_hash(i + vec2(1.0, 0.0)), u.x),
                   mix(bark_hash(i + vec2(0.0, 1.0)), bark_hash(i + vec2(1.0, 1.0)), u.x), u.y);
    }
    void main() {
        if (bake_half.w > 0.5) {
            out_lit = vec4(clamp(v_depth, 0.01, 1.0), 0.0, 0.0, 1.0);
            return;
        }
        // Unified linear reflectance bark palette matching TREE_WOOD_FRAG (maple crest 0.067,
        // furrow 0.018) and oak_block (OAK_BARK = 1.15), keeping species character.
        int sp = int(bake_d.w + 0.5);
        vec3 ridge = vec3(0.067, 0.059, 0.051);
        vec3 furrow = vec3(0.018, 0.015, 0.013);
        float n0_b = bark_noise(vec2(v_uv.x * 7.0, v_uv.y * 1.6)) * 0.65 + bark_noise(vec2(v_uv.x * 19.0, v_uv.y * 4.0)) * 0.35;
        float n1_b = bark_noise(vec2((v_uv.x + 0.015) * 7.0, v_uv.y * 1.6)) * 0.65 + bark_noise(vec2((v_uv.x + 0.015) * 19.0, v_uv.y * 4.0)) * 0.35;
        float ridges = smoothstep(0.35, 0.65, n0_b);
        if (sp == 1) { ridge = vec3(0.077, 0.068, 0.059); furrow = vec3(0.020, 0.017, 0.014); ridges *= 0.88; } // oak: deeply fissured grey-brown
        if (sp == 2 || sp == 6 || sp == 7) { ridge = vec3(0.064, 0.060, 0.054); furrow = vec3(0.022, 0.020, 0.018); } // lime: cooler smooth-fissured dark grey-brown
        if (sp == 4) { ridge = vec3(0.092, 0.088, 0.078); furrow = vec3(0.028, 0.026, 0.023); }                 // ash: paler net-bark
        if (sp == 5) { ridge = vec3(0.074, 0.050, 0.036); furrow = vec3(0.026, 0.017, 0.012); }                 // spruce: red-brown scales
        vec3 alb = mix(furrow, ridge, ridges);
        float cavity = mix(0.55, 1.0, ridges);
        if (sp == 3) {
            // Silver birch: pale papery bark, warm and cool by turns; sparse dark lenticels,
            // short dashes across the stem in no order (cells of 25 x 12 cm, one in four with
            // a dash of its own length and place); a few dark patches; toward the foot black
            // cracked bark taking over with pale islands left; thin wood grey-brown.
            vec2 m = vec2(v_uv.x * 0.25, v_uv.y * 0.5);                // metres round and along
            float paper = bark_noise(m * vec2(3.0, 1.2)) * 0.6 + bark_noise(m * vec2(9.0, 3.0)) * 0.4;
            alb = vec3(0.38, 0.36, 0.32) * (0.88 + 0.24 * paper);
            vec2 g = m / vec2(0.25, 0.12);
            vec2 c = floor(g);
            vec2 f = fract(g);
            float h1 = bark_hash(c + 17.0);
            float h2 = bark_hash(c + 41.0);
            float h3 = bark_hash(c + 73.0);
            float len = 0.2 + 0.5 * h2;
            float dash = step(h1, 0.25) * (1.0 - smoothstep(len * 0.4, len * 0.5, abs(f.x - 0.25 - 0.5 * h3)))
                       * (1.0 - smoothstep(0.12, 0.3, abs(f.y - 0.5)));
            float patch = smoothstep(0.62, 0.74, bark_noise(m * vec2(2.2, 1.1) + 5.0) * 0.7 + bark_noise(m * vec2(6.0, 4.0)) * 0.3);
            float foot = 1.0 - smoothstep(0.3, 3.0, v_hr.x + 0.8 * (bark_noise(m * vec2(4.0, 1.0) + 9.0) - 0.5));
            float cracks = smoothstep(0.42, 0.55, bark_noise(m * vec2(5.0, 1.4) + 3.0) * 0.6 + bark_noise(m * vec2(14.0, 3.0)) * 0.4);
            float dark = max(max(dash * 0.8, patch * 0.65), foot * mix(0.55, 1.0, cracks));
            alb = mix(alb, vec3(0.020, 0.018, 0.015), dark);
            alb = mix(alb, vec3(0.065, 0.057, 0.049), 1.0 - smoothstep(0.03, 0.07, v_hr.y));
            cavity = mix(0.65, 1.0, 1.0 - foot * cracks);
        }
        vec3 n0 = normalize(v_normal);
    #ifdef GROVE_RIBBON
        alb = vec3(0.063, 0.060, 0.052);
        cavity = 1.0;
        vec3 n = n0;
    #else
        vec3 t = normalize(v_along);
        vec3 round_way = cross(n0, t);
        float relief = (sp == 3) ? 0.12 : 0.35;
        vec3 n = normalize(n0 - round_way * ((n1_b - n0_b) * relief * 12.0));
    #endif
        // Real 3D wood lighting matching TREE_WOOD_FRAG: cylindrical normal + bark relief,
        // neutral sky fill * crown sky AO, white sun * crown Beer-Lambert sun transmission.
        vec3 l = normalize(bake_sun.xyz);
        float sun_t = pow(max(v_ao.x, 1e-4), bake_y.w);
        float sky_t = pow(max(v_ao.y, 1e-4), bake_y.w);
        float ndl = max(dot(n, l), 0.0);
        float hemi = smoothstep(-0.08, 0.18, dot(n0, l));
        float grazing = clamp(abs(dot(n, l)) + 2.0 * cavity * cavity - 1.0, 0.0, 1.0);
        vec3 sky_c = mix(GROVE_GROUND, GROVE_SKY, 0.5 + 0.5 * n.y);
        vec3 c = alb * (sky_c * (sky_t * bake_light.y * cavity) + vec3(ndl * hemi * grazing * sun_t * bake_light.x));
        out_lit = vec4(c, 1.0);
    }
    """;

let GROVE_LEAF_BAKE_VERT = """
    layout(std430, set = 0, binding = 0) readonly buffer TreeCards { vec4 tree_cards[]; };
    layout(location = 0) out vec3 v_normal;
    layout(location = 1) out vec2 v_uv;
    layout(location = 2) out vec4 v_leaf;
    layout(location = 3) out float v_depth;
    const int TREE_SHAPE_VEC4S = 9504;
    const vec2 LEAF_CORNERS[6] = vec2[6](vec2(-1.0, 0.0), vec2(1.0, 0.0), vec2(1.0, 1.0),
                                         vec2(-1.0, 0.0), vec2(1.0, 1.0), vec2(-1.0, 1.0));
    void main() {
        int at = TREE_SHAPE_VEC4S + gl_InstanceIndex * 4;
        vec4 base = tree_cards[at];
        vec4 along = tree_cards[at + 1];
        vec4 face = tree_cards[at + 2];
        vec4 light = tree_cards[at + 3];
        int code = int(face.w + 0.5);
        int kind = code & 7;
        vec2 k = LEAF_CORNERS[gl_VertexIndex];
        float lx = k.x * 0.853;
        float ly = mix(-0.573, 1.133, k.y);
        vec3 n = face.xyz;
        vec3 across = cross(n, along.xyz);
        vec3 p = base.xyz + across * (lx * along.w) + along.xyz * (ly * base.w);
        vec3 q = p - bake_center_r.xyz;
        vec3 H = bake_half.xyz;
        float u = dot(q, bake_x.xyz) / H.x;
        float v = dot(q, bake_y.xyz) / H.y;
        float h = dot(q, bake_d.xyz);
        float d01 = clamp((H.z - h) / (2.0 * H.z), 0.0, 1.0);
        vec2 cell = vec2(float(kind % 4), float(kind / 4)) * 256.0;
        v_uv = (cell + vec2(128.0 + lx * 150.0, 170.0 - ly * 150.0)) / vec2(1024.0, 512.0);
        v_normal = normalize(n);
        v_leaf = light;
        v_depth = d01;
        gl_Position = vec4(u, v, d01, 1.0);
    }
    """;

let GROVE_LEAF_BAKE_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D leaf_shape;
    layout(set = 2, binding = 1) uniform sampler2D leaf_marks;
    layout(location = 0) in vec3 v_normal;
    layout(location = 1) in vec2 v_uv;
    layout(location = 2) in vec4 v_leaf;
    layout(location = 3) in float v_depth;
    layout(location = 0) out vec4 out_lit;
    const vec3 STALK = vec3(0.2, 0.035, 0.015);
    const vec3 OAK_STALK = vec3(0.085, 0.068, 0.048);
    const vec3 TAR = vec3(0.012, 0.01, 0.008);
    const vec3 GROVE_SKY = vec3(0.526, 0.601, 0.716);
    const vec3 GROVE_GROUND = vec3(0.17, 0.12, 0.02);
    vec3 leaf_tint_color(float t) {
        vec3 green = vec3(0.045, 0.11, 0.012);
        vec3 lime = vec3(0.3, 0.33, 0.02);
        vec3 gold = vec3(0.62, 0.34, 0.01);
        vec3 orange = vec3(0.6, 0.14, 0.008);
        vec3 red = vec3(0.42, 0.045, 0.006);
        if (t < 0.7) { return mix(green, lime, t / 0.7); }
        if (t < 1.0) { return mix(lime, gold, (t - 0.7) / 0.3); }
        if (t < 1.5) { return mix(gold, orange, (t - 1.0) / 0.5); }
        return mix(orange, red, clamp((t - 1.5) / 0.5, 0.0, 1.0));
    }
    vec3 oak_tint_color(float t) {
        vec3 green = vec3(0.032, 0.082, 0.016);
        vec3 olive = vec3(0.19, 0.18, 0.036);
        vec3 ochre = vec3(0.34, 0.20, 0.042);
        vec3 russet = vec3(0.26, 0.13, 0.038);
        vec3 copper = vec3(0.15, 0.085, 0.036);
        if (t < 0.65) { return mix(green, olive, t / 0.65); }
        if (t < 1.15) { return mix(olive, ochre, (t - 0.65) / 0.50); }
        if (t < 1.60) { return mix(ochre, russet, (t - 1.15) / 0.45); }
        return mix(russet, copper, clamp((t - 1.60) / 0.40, 0.0, 1.0));
    }
    // A Norway spruce's needle spray (trees::grow_spruce's cards): the card's own frame
    // from the atlas uv its quad was given (leaf kind 7's cell), the shoot along its middle
    // from the foot (y 0) to the tip (1), the needles combed forward either side, narrowing
    // to the tip; the outer needles and the tips paler, a blue-grey green.
    const vec3 NEEDLES = vec3(0.022, 0.042, 0.034);
    const vec3 NEEDLE_TIPS = vec3(0.055, 0.082, 0.07);
    vec4 spray(vec2 uv, float seed) {
        vec2 q = vec2((uv.x * 1024.0 - 896.0) / 150.0, (426.0 - uv.y * 512.0) / 150.0);
        float y = (q.y + 0.573) / 1.706;
        float half_w = 0.9 * smoothstep(0.0, 0.12, y) * (1.0 - 0.85 * smoothstep(0.55, 1.0, y));
        float ax = abs(q.x);
        float needle = step(0.22, fract(y * 9.0 - ax * 3.0 + seed * 7.0));
        float cover = step(ax, half_w) * max(step(ax, 0.06), needle);
        float pale = smoothstep(0.45, 1.0, y) * 0.6 + smoothstep(0.3, 1.0, ax / max(half_w, 1e-3)) * 0.4;
        return vec4(mix(NEEDLES, NEEDLE_TIPS, pale) * (0.85 + 0.3 * seed), cover);
    }
    void main() {
        int sp_id = int(bake_d.w + 0.5);
        vec3 front;
        vec3 back;
        if (sp_id == 5) {
            vec4 sp = spray(v_uv, v_leaf.w);
            if (sp.a < 0.5) { discard; }
            if (bake_half.w > 0.5) {
                out_lit = vec4(clamp(v_depth, 0.01, 1.0), 0.0, 0.0, 1.0);
                return;
            }
            front = sp.rgb;
            back = pow(max(front, vec3(1e-4)), vec3(1.35)) * 1.4;
        } else {
            vec4 s = texture(leaf_shape, v_uv);
            if (s.a < 0.42) { discard; }
            if (bake_half.w > 0.5) {
                out_lit = vec4(clamp(v_depth, 0.01, 1.0), 0.0, 0.0, 1.0);
                return;
            }
            vec4 m = texture(leaf_marks, v_uv);
            float tint = clamp(v_leaf.x + (v_leaf.w - 0.5) * 0.35, 0.0, 2.0);
            float t = clamp(tint + (s.g - 0.5) * 0.6 - m.a * 0.5, 0.0, 2.0);
            bool is_oak = sp_id == 1;
            vec3 c0 = (is_oak ? oak_tint_color(t) : leaf_tint_color(t)) * s.r;
            vec3 stalk_c = is_oak ? OAK_STALK : STALK;
            front = mix(c0, c0 * 1.25 + vec3(0.03, 0.03, 0.01), s.b * 0.6);
            front = mix(mix(front, stalk_c, m.b), TAR, m.g);
            back = pow(max(c0, vec3(1e-4)), vec3(1.35)) * 2.4 * (1.0 - 0.55 * m.r);
            back = mix(mix(back, stalk_c * 0.25, m.b), TAR, m.g);
        }
        // Real 3D leaf lighting matching TREE_LEAF_FRAG: two-sided diffuse, Beer-Lambert sun
        // transmission (v_leaf.y), 7-direction sky AO (v_leaf.z), and HG backlit lobe.
        vec3 l = normalize(bake_sun.xyz);
        vec3 v = normalize(bake_d.xyz);
        vec3 n = normalize(v_normal);
        float nv = dot(n, v);
        vec3 nf = nv < 0.0 ? -n : n;
        if (sp_id == 1 && nv < 0.0) {
            float lum = dot(front, vec3(0.2126, 0.7152, 0.0722));
            front = mix(front, vec3(lum) * 1.22 + vec3(0.014, 0.017, 0.011), 0.34);
        }
        float nl = dot(nf, l);
        float sun_t = pow(max(v_leaf.y, 1e-4), bake_y.w);
        float sky_t = pow(max(v_leaf.z, 1e-4), bake_y.w);
        vec3 sun_color = mix(vec3(1.0), vec3(1.0, 0.72, 0.42), (1.0 - sun_t) * bake_sun.w) * bake_light.x;
        vec3 c = front * mix(GROVE_GROUND, GROVE_SKY, 0.5 + 0.5 * nf.y) * (sky_t * bake_light.y);
        if (nl >= 0.0) {
            c += front * sun_color * (nl * sun_t);
        } else {
            float g = 0.3;
            float hg = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * dot(-l, v), 1.5);
            c += back * sun_color * (-nl * sun_t * bake_light.z * mix(1.0, hg, bake_light.w));
        }
        out_lit = vec4(c, 1.0);
    }
    """;

// The grove's fine pre-lit view box-filtered into its RGBA16F atlas tile (render3d::GROVE_SS
// a side): premultiplied linear HDR radiance averaged across the k x k supersampled texels.
// bake_center_r xy the tile's corner, z GROVE_SS.
let GROVE_DOWN_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D fine_lit;
    layout(location = 0) in vec2 v_uv;
    layout(location = 0) out vec4 out_lit;
    void main() {
        int k = int(bake_center_r.z + 0.5);
        ivec2 at = ivec2(gl_FragCoord.xy - bake_center_r.xy) * k;
        vec4 a = vec4(0.0);
        for (int j = 0; j < 4; j++) {
            if (j >= k) break;
            for (int i = 0; i < 4; i++) {
                if (i >= k) break;
                a += texelFetch(fine_lit, at + ivec2(i, j), 0);
            }
        }
        out_lit = a / float(k * k);
    }
    """;

// A tree's view along the sun box-filtered into its tile of the park's sun map's tiles
// (render3d::ParkSunGpu): r its coverage, g the nearest covered texel's depth along the sun
// (the bake's, 0 at the sunward side). bake_center_r xy the tile's corner, z GROVE_SS.
let SUN_DOWN_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D fine_lit;
    layout(location = 0) in vec2 v_uv;
    layout(location = 0) out vec4 out_cover;
    void main() {
        int k = int(bake_center_r.z + 0.5);
        ivec2 at = ivec2(gl_FragCoord.xy - bake_center_r.xy) * k;
        float a = 0.0;
        float near = 1.0;
        for (int j = 0; j < 4; j++) {
            if (j >= k) break;
            for (int i = 0; i < 4; i++) {
                if (i >= k) break;
                vec4 s = texelFetch(fine_lit, at + ivec2(i, j), 0);
                a += s.a;
                if (s.a > 0.5) near = min(near, s.r);
            }
        }
        out_cover = vec4(a / float(k * k), near, 0.0, 1.0);
    }
    """;

// The park's sun map (render3d::ParkSunGpu): each tree a quad facing the sun, its tile's
// coverage, multiplied into the map cleared to full light. Two vec4s a tree: its tile's
// centre in the park's frame (metres) and half size, then the tile's column and row and how
// dense the crown is. bake_center_r: the map's u0, v0, 1/du, 1/dv; bake_x, bake_y the sun's
// view's right and up.
let PARK_SUN_VERT = """
    layout(std430, set = 0, binding = 0) readonly buffer SunTrees { vec4 sun_trees[]; };
    layout(location = 0) out vec2 v_uv;
    layout(location = 1) out float v_dense;
    const vec2 CORNERS[6] = vec2[6](vec2(-1.0, -1.0), vec2(1.0, -1.0), vec2(1.0, 1.0),
                                    vec2(-1.0, -1.0), vec2(1.0, 1.0), vec2(-1.0, 1.0));
    void main() {
        vec4 c = sun_trees[gl_InstanceIndex * 2];
        vec4 t = sun_trees[gl_InstanceIndex * 2 + 1];
        vec2 k = CORNERS[gl_VertexIndex];
        float u = dot(c.xyz, bake_x.xyz) + c.w * k.x;
        float v = dot(c.xyz, bake_y.xyz) + c.w * k.y;
        vec2 m = vec2((u - bake_center_r.x) * bake_center_r.z, (v - bake_center_r.y) * bake_center_r.w);
        v_uv = (t.xy + vec2(0.5 + 0.5 * k.x, 0.5 - 0.5 * k.y)) / vec2(4.0, 3.0);
        v_dense = t.z;
        gl_Position = vec4(2.0 * m.x - 1.0, 1.0 - 2.0 * m.y, 0.0, 1.0);
    }
    """;

let PARK_SUN_FRAG = """
    layout(set = 2, binding = 0) uniform sampler2D sun_tiles;
    layout(location = 0) in vec2 v_uv;
    layout(location = 1) in float v_dense;
    layout(location = 0) out vec4 result;
    void main() {
        result = vec4(1.0 - texture(sun_tiles, v_uv).r * v_dense);
    }
    """;

// The near ground's vertex stages' share of the park's sun map (PARK_SUN_FN): its textures,
// its frame (render3d::ParkSunBlock: OutsideBlock's sun_x, sun_y, sun_k, sun_maple, and park_at
// the lawn's frame, xyz the middle window's foot in world units, w a metre's), and the sun's
// light at a world point of the room's frame (unturned).
let NEAR_SUN_HEAD = """
    layout(set = 0, binding = 0) uniform sampler2D sun_tiles;
    layout(set = 0, binding = 1) uniform sampler2D sun_map;
    layout(set = FRAME_SET, binding = 2) uniform ParkSun { vec4 sun_x; vec4 sun_y; vec4 sun_k; vec4 sun_maple; vec4 park_at; };
    """;
let NEAR_SUN_FN = """
    float near_sun(vec3 room_p) {
        vec3 l = normalize(light_dir.xyz);
        vec3 s = vec3(dot(l.xz, room_axes.xy), l.y, dot(l.xz, room_axes.zw));
        return park_sun_map((room_p - park_at.xyz) / park_at.w, s);
    }
    """;

// Near-ground 3D instanced grass tufts (task 134, step 3): 6 arching tapered blades per
// tuft (54 vertices/instance) read from a fixed storage buffer built once at room setup,
// swaying gently in the wind and clipped with tree_clip for exact depth against the hero maple.
let NEAR_GRASS_VERT = """
    layout(std430, set = 0, binding = 2) readonly buffer GroundGrass { vec4 ground_grass[]; };
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec4 v_grass;
    layout(location = 3) out vec2 v_aa;
    const vec2 GRASS_V[9] = vec2[9](
        vec2(-1.0, 0.0), vec2(1.0, 0.0), vec2(1.0, 0.55),
        vec2(-1.0, 0.0), vec2(1.0, 0.55), vec2(-1.0, 0.55),
        vec2(-1.0, 0.55), vec2(1.0, 0.55), vec2(0.0, 1.0));
    vec3 near_room_world(vec3 a) {
        vec2 xz = room_axes.xy * a.x + room_axes.zw * a.z;
        return vec3(xz.x, a.y, xz.y);
    }
    void main() {
        int at = gl_InstanceIndex * 2;
        vec4 ps = ground_grass[at];
        vec4 rt = ground_grass[at + 1];
        int blade = gl_VertexIndex / 9;
        vec2 kv = GRASS_V[gl_VertexIndex % 9];
        float s = kv.x;
        float t = kv.y;
        float fb = float(blade);
        float ba = rt.x + fb * 1.0472 + 0.35 * sin(rt.w * 17.0 + fb * 2.3);
        float bh = ps.w * (0.72 + 0.44 * fract(rt.w * 11.3 + fb * 0.37));
        float bw = bh * 0.125 * (1.0 - t * 0.80);
        float lean = bh * (0.38 + 0.30 * fract(rt.w * 7.1 + fb * 0.61));
        vec2 dir = vec2(cos(ba), sin(ba));
        vec2 side = vec2(-dir.y, dir.x);
        float sway = sin(wind.z * 1.7 + rt.w * 6.2832 + ps.x * 0.08) * bh * 0.11 * t * t;
        vec3 base_r = ps.xyz + vec3(dir.x * (bh * 0.22), 0.0, dir.y * (bh * 0.22));
        vec3 center_r = base_r + vec3(dir.x * (lean * t * t) + sway,
                                      bh * (t - 0.16 * t * t),
                                      dir.y * (lean * t * t));
        // Sub-pixel blade anti-aliasing (same principle as tree ribbons): clamp rendered
        // half-width to >= 0.72 px in world space and attenuate coverage proportionally so
        // blade tips never break into floating 1-pixel dots against dark bark.
        vec3 center_w = near_room_world(center_r);
        vec4 clip_c = tree_clip(center_w);
        float px_w = 2.0 * clip_c.w / max(screen.y * abs(view_proj[1].y), 1.0);
        float bw_draw = max(bw, 0.72 * px_w);
        float cov = clamp(bw / bw_draw, 0.0, 1.0);
        vec3 p_r = center_r + vec3(side.x * (s * bw_draw), 0.0, side.y * (s * bw_draw));
        vec3 n_r = normalize(vec3(dir.x * (0.35 + 0.45 * t) + side.x * (s * 0.42),
                                  0.9,
                                  dir.y * (0.35 + 0.45 * t) + side.y * (s * 0.42)));
        vec3 pos = near_room_world(p_r);
        vec2 nxz = room_axes.xy * n_r.x + room_axes.zw * n_r.z;
        v_world = pos;
        v_normal = normalize(vec3(nxz.x, n_r.y, nxz.y));
        v_grass = vec4(t, rt.y, rt.z * near_sun(ps.xyz), rt.w);
        v_aa = vec2(s, cov);
        gl_Position = tree_clip(pos);
    }
    """;

let NEAR_GRASS_FRAG = """
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec4 v_grass;
    layout(location = 3) in vec2 v_aa;
    layout(location = 0) out vec4 result;
    void main() {
        float h = v_grass.x;
        float dry = v_grass.y;
        float sun_vis = v_grass.z;
        float fw = max(fwidth(v_aa.x), 0.08);
        float edge = 1.0 - smoothstep(1.0 - fw, 1.0, abs(v_aa.x));
        float tip = 1.0 - smoothstep(0.72, 1.0, h);
        float alpha = clamp(edge * v_aa.y * (0.18 + 0.82 * tip), 0.0, 1.0);
        if (alpha < 0.01) discard;
        vec3 base_c = mix(vec3(0.115, 0.155, 0.028), vec3(0.205, 0.190, 0.042), dry);
        vec3 tip_c = mix(vec3(0.24, 0.255, 0.048), vec3(0.36, 0.315, 0.072), dry);
        vec3 alb = mix(base_c, tip_c, h * h) * mix(0.68, 1.12, h);
        vec3 l = normalize(light_dir.xyz);
        vec3 v = normalize(eye.xyz - v_world);
        vec3 n = normalize(v_normal);
        vec3 nf = dot(n, v) < 0.0 ? -n : n;
        float wrap = (max(dot(nf, l), 0.0) + 0.65) / 1.65;
        float sun = pow(max(sun_vis, 1e-4), tree_look.y);
        float sky = mix(0.68, 1.0, h);
        vec3 sun_col = mix(vec3(1.0), vec3(1.0, 0.72, 0.42), (1.0 - sun) * tree_tint.w) * tree_light.x;
        float back_l = pow(max(dot(-v, l), 0.0), 4.0) * h;
        vec3 c = alb * tree_sky(nf) * (sky * tree_light.y)
               + alb * sun_col * (wrap * sun * 1.1)
               + tip_c * sun_col * (back_l * sun * 0.55);
        vec4 out_c = tree_out(c);
        result = vec4(out_c.rgb * alpha, alpha);
    }
    """;

// Near-ground 3D curled autumn Norway maple leaves (task 134, step 3; 4-tri center-fan in
// task 137 step 4b): 12 vertices/instance read from a fixed storage buffer and paired directly
// with TREE_LEAF_FRAG to reuse leaf_shape / leaf_marks, alpha-to-coverage, and physical lighting.
let NEAR_LEAF_VERT = """
    layout(std430, set = 0, binding = 2) readonly buffer GroundLeaves { vec4 ground_leaves[]; };
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec2 v_uv;
    layout(location = 3) out vec4 v_leaf;
    const vec2 LEAF_GRID[12] = vec2[12](
        vec2(0.0, 0.5), vec2(-1.0, 0.0), vec2(1.0, 0.0),
        vec2(0.0, 0.5), vec2(1.0, 0.0), vec2(1.0, 1.0),
        vec2(0.0, 0.5), vec2(1.0, 1.0), vec2(-1.0, 1.0),
        vec2(0.0, 0.5), vec2(-1.0, 1.0), vec2(-1.0, 0.0));
    vec3 near_leaf_world(vec3 a) {
        vec2 xz = room_axes.xy * a.x + room_axes.zw * a.z;
        return vec3(xz.x, a.y, xz.y);
    }
    void main() {
        int at = gl_InstanceIndex * 3;
        vec4 ps = ground_leaves[at];
        vec4 rc = ground_leaves[at + 1];
        vec4 lk = ground_leaves[at + 2];
        vec2 k = LEAF_GRID[gl_VertexIndex];
        float lx = k.x * 0.853;
        float ly = mix(-0.573, 1.133, k.y);
        float curl = rc.w;
        float u = k.x;
        float v = k.y - 0.35;
        // Local leaf in XZ plane with signed curl (upward cupped or downward arched dome)
        // plus subtle asymmetric saddle twist so fallen leaves never look like flat cards.
        float arch = curl * (0.52 * u * u + 0.40 * v * v + 0.22 * u * v);
        // Lift arched-down leaves slightly so their centre sits over the grass while edges dip down.
        float lift_c = max(-curl, 0.0) * 0.34;
        vec3 q = vec3(lx, arch + lift_c, ly - 0.28);
        vec3 qn = normalize(vec3(-curl * (1.04 * u + 0.22 * v), 1.0, -curl * (0.80 * v + 0.22 * u)));
        // Apply roll (Z), pitch (X), yaw (Y).
        float cr = cos(rc.z); float sr = sin(rc.z);
        q = vec3(q.x * cr - q.y * sr, q.x * sr + q.y * cr, q.z);
        qn = vec3(qn.x * cr - qn.y * sr, qn.x * sr + qn.y * cr, qn.z);
        float cp = cos(rc.y); float sp = sin(rc.y);
        q = vec3(q.x, q.y * cp - q.z * sp, q.y * sp + q.z * cp);
        qn = vec3(qn.x, qn.y * cp - qn.z * sp, qn.y * sp + qn.z * cp);
        float cy = cos(rc.x); float sy = sin(rc.x);
        q = vec3(q.x * cy + q.z * sy, q.y, -q.x * sy + q.z * cy);
        qn = vec3(qn.x * cy + qn.z * sy, qn.y, -qn.x * sy + qn.z * cy);
        vec3 pos = near_leaf_world(ps.xyz + q * ps.w);
        vec2 nxz = room_axes.xy * qn.x + room_axes.zw * qn.z;
        int kind = int(floor(lk.w));
        vec2 cell = vec2(float(kind % 4), float(kind / 4)) * 256.0;
        v_uv = (cell + vec2(128.0 + lx * 150.0, 170.0 - ly * 150.0)) / vec2(1024.0, 512.0);
        v_world = pos;
        v_normal = normalize(vec3(nxz.x, qn.y, nxz.y));
        v_leaf = vec4(lk.x, lk.y * near_sun(ps.xyz), lk.z, fract(lk.w));
        gl_Position = tree_clip(pos);
    }
    """;
