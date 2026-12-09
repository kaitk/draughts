namespace shaders;

// The games table and its chairs.

// TABLE_FRAG in the room with its light baked: the room's probes round the table in place
// of the look's harmonics (render3d::table_in_room); the game's table never carries it.
let TABLE_ROOM = "#define TABLE_ROOM 1\n";
// TABLE_VERT and TABLE_FRAG in the room lit from the room's probe grid where each pixel is,
// through the props' baked occlusion (render3d::props_light, task 120), in place of the four
// samples on the table's axis; the probes' light as nine harmonics (the props' atlas). With
// TABLE_ROOM, in both stages; the desktop's tiers only (render3d_gpu::make_room_tier).
let PROPS_LIGHT = "#define PROPS_LIGHT 1\n";
let TABLE_ENV_PANO = "#define TABLE_ENV_PANO 1\n";
let TABLE_TOP_ONLY = "#define TABLE_TOP_ONLY 1\n";
let TABLE_BASE_ONLY = "#define TABLE_BASE_ONLY 1\n";
// With PROPS_LIGHT under the physical light: the polish's turned parts see the view out by
// direction (outside_map) in the windows, as the walls' coat does (props_seen_at).
let TABLE_VIEW_OUT = "#define TABLE_VIEW_OUT 1\n";
// With PROPS_LIGHT and TABLE_BASE_ONLY: the props' triangles the sun can't light, out of its
// beams through the windows or facing away (render3d::props_by_sun), drawn without
// window_open and the table's map.
let PROPS_SHADE = "#define PROPS_SHADE 1\n";
// With PROPS_LIGHT: the chairs' tapestry and braid alone (render3d::props_by_sun's seat runs),
// without the wood's, the carving's and the polish's code.
let PROPS_SEAT = "#define PROPS_SEAT 1\n";

let TABLE_SHELL = """
    #ifdef NO_SSAO
    layout(set = 2, binding = 10) uniform sampler2D lace_mask;
    #else
    layout(set = 2, binding = 11) uniform sampler2D lace_mask;
    #endif
    layout(set = 3, binding = 2) uniform Shell { vec4 axes; vec4 tile; vec4 shell; vec4 shell_mids; vec4 shell_niche;
                                                 vec4 shell_glass; vec4 shell_sun; vec4 window_view;
                                                 vec4 shell_case; };
    #ifdef PROPS_LIGHT
    // The room's baked light (model3d::room_light) for the props: its probes' light as nine
    // harmonics, in room_light::PROPS_BLOCKS blocks laid out as ROOM_FRAG's atlas's colours.
    #ifdef NO_SSAO
    layout(set = 2, binding = 11) uniform sampler2D props_probes;
    #else
    layout(set = 2, binding = 12) uniform sampler2D props_probes;
    #endif
    // render3d::PropsLightBlock: the probes' grid as ROOM_HEAD's light_box and light_grid;
    // props_look x 1 where the table keeps its own shade terms beside the bake, y how far
    // past its terminator the sun's light wraps, z 1 where the table's profile's occlusion
    // gives way to the bake's.
    // w 1 where the polish sees the room's box (render3d::props_seen); then the box, its doors,
    // heights, the view out's light and the box's surfaces (PropsLightBlock); view_out x 1 where
    // outside_map holds the view out.
    layout(set = 3, binding = 3) uniform PropsLight { vec4 light_box; vec4 light_grid; vec4 props_look; vec4 room_box;
                                                      vec4 room_doors; vec4 room_heights; vec4 lace_light; vec4 box_paper;
                                                      vec4 box_paint; vec4 box_ceiling; vec4 env_pano[3]; vec4 view_out; };
    #endif
    #ifdef TABLE_VIEW_OUT
    // The outside's radiance by direction through the glazing (render3d::outside_map).
    layout(set = 2, binding = 13) uniform sampler2D outside_map;
    #ifdef SUN_VIS
    // The sun's visibility from its own pass (render3d_gpu::sun_vis_pass), at the pixel.
    layout(set = 2, binding = 14) uniform sampler2D sun_vis;
    #endif
    #endif
    """;

// The table under the board (mesh::table), one mesh at its place, its top and its base:
// its world position, normal, where along its profile (uv.y), and its material.
let TABLE_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 1) in vec3 a_normal;
    layout(location = 2) in vec2 a_uv;
    layout(location = 3) in vec2 a_extra;          // occlusion, material
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec2 v_uv;
    layout(location = 3) out float v_ao;
    layout(location = 4) out float v_mat;
    #ifdef PROPS_LIGHT
    // The props' baked occlusion (render3d::props_open), two a vertex: its open direction and
    // open part, and the cloth its hidden rays meet (model3d::prop_occlusion).
    layout(std430, set = 0, binding = 0) readonly buffer PropsOpen { vec4 props_open[]; };
    layout(location = 5) out vec4 v_open;
    layout(location = 6) out vec4 v_cloth;
    #endif
    void main() {
        vec3 pos = a_pos;
        v_world = pos;
        v_normal = a_normal;
        v_uv = a_uv;
        v_ao = a_extra.x;
        v_mat = a_extra.y;
    #ifdef PROPS_LIGHT
        v_open = props_open[2 * gl_VertexIndex];
        v_cloth = props_open[2 * gl_VertexIndex + 1];
    #endif
        gl_Position = view_proj * vec4(pos, 1.0);
    }
    """;

// The table lit as the board is (LIT_FRAG's light, its functions repeated here till the
// two share them), its wood baked (BAKE_FRAG's mode 2) over its top seen from above. The
// board's and its pieces' shadow on it come from the key's shadow map (SHADOW_FN) and the
// board's outline, its occlusion near the board's foot from the outline (no catcher over
// it); its light falls off away from the board (Table.pool), as a lamp's or a window's
// would.
// TABLE_FRAG's inputs and textures, before LIGHT_FN, which reads the tree's map.
let TABLE_HEAD = """
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec2 v_uv;
    layout(location = 3) in float v_ao;
    layout(location = 4) in float v_mat;
    #ifdef PROPS_LIGHT
    layout(location = 5) in vec4 v_open;
    layout(location = 6) in vec4 v_cloth;
    #endif
    layout(location = 0) out vec4 result;
    layout(set = 2, binding = 0) uniform sampler2D table_albedo;
    layout(set = 2, binding = 1) uniform sampler2D table_normal;
    // The board's frame map, its last mip the frame's mean color, for its reflection.
    layout(set = 2, binding = 2) uniform sampler2D frame_albedo;
    // The wear's tile (BAKE_FRAG's wear_at): scratches, crazing, dents; the scratches'
    // normal's x and z, the dents'.
    layout(set = 2, binding = 3) uniform sampler2D wear_map;
    layout(set = 2, binding = 4) uniform sampler2D wear_normal;
    layout(set = 2, binding = 5) uniform sampler2D tree_map;
    // The key light's shadow map (SHADOW_FN): the board and the pieces on it.
    layout(set = 2, binding = 6) uniform sampler2DShadow shadow_map;
    // The table's own map in the room (TABLE_MAP_FN).
    layout(set = 2, binding = 7) uniform sampler2DShadow table_depth;
    #ifdef TABLE_ROOM
    // The chairs' tapestry (render3d::put_tapestry, tools/materials/tapestry.py): its tile's
    // albedo at a 2.2 gamma.
    layout(set = 2, binding = 8) uniform sampler2D tapestry_map;
    // The sitting group's carving relief atlas (render3d::put_carving,
    // tools/materials/suite_carving.py): tangent-space normal xy, height, cavity.
    layout(set = 2, binding = 9) uniform sampler2D carving_map;
    #ifndef NO_SSAO
    // The room's ambient occlusion at half size (SSAO_FN).
    layout(set = 2, binding = 10) uniform sampler2D ssao_map;
    #endif
    #endif
    // tables::Table's. pool: x the light's reach round the board (world units), y how dim
    // it is beyond, z how dark the edge's underside goes, w how strong the board's
    // reflection; coat: x the polish's roughness on the edge (the top's is baked), y how
    // strong it is, z how far it follows the wood's relief, w how broad the key light's
    // highlight in it (a roughness); polish: x how much its roughness varies, y its
    // strength, z the blotches' size (world units), w how much the wear shows in it;
    // worn: the rim's wear, x how much, y how wide. The pieces lying on it are FRAME's
    // discs. shape: x the top's radius (world units), y the floor's height, zw in the room
    // (TABLE_ROOM) the sine and cosine of the table's turn under the board (its mesh turned
    // with it, render3d::Gpu.table_turn), its top's figure read turned back. table_map: the
    // table's own map's rows (TABLE_MAP_FN). In the room with its light baked (TABLE_ROOM,
    // render3d::TableBlock): room_light the probes on the table's axis, four heights of
    // three colours' constant and direction; room_mix x 1 there, y the harmonics the room
    // keeps, z the room's exposure over the board's, w the shade's floor of the key kept;
    // room_shade the room's even bounce kept, w a metre; ssao the room's ambient occlusion
    // (SSAO_FN); base_wood and base_look how the base reads its wood (render3d::base_wood); wood
    // the table's and chairs' finish (render3d::Wood, the light tuner's --woods).
    layout(set = 3, binding = 1) uniform Table { vec4 pool; vec4 coat; vec4 polish; vec4 worn; vec4 shape; vec4 table_map[4];
                                                 vec4 room_light[12]; vec4 room_mix; vec4 room_shade; vec4 ssao; vec4 base_wood; vec4 base_look;
                                                 vec4 wood_finish[5]; vec4 suite_map[3]; };
    """;

// The furniture's own shadow from its 2-tile atlas (render3d::table_map), which TABLE_FRAG
// and ROOM_FRAG share, after their heads (table_depth, table_map, suite_map): top half
// (tile 0) games table + chairs via table_map[0..2], bottom half (tile 1) sitting group via
// suite_map[0..2] when table_map[3].y > 0.5; table_map[3].x > 0.5 when drawn. A 5 × 5 texel
// box in 9 taps per containing tile, clamping v 0.5 texels inside each half so PCF never
// bleeds across the seam. 1 where the map isn't drawn or doesn't reach.
let TABLE_MAP_FN = """
    float table_map_at(vec3 q) {
        if (table_map[3].x < 0.5) return 1.0;
        vec4 h = vec4(q, 1.0);
        vec2 size = vec2(textureSize(table_depth, 0));
        float tile_h = 0.5 * size.y;
        float vis = 1.0;
        int tiles = table_map[3].y > 0.5 ? 2 : 1;
        for (int t = 0; t < tiles; t++) {
            vec3 s = t == 0
                ? vec3(dot(table_map[0], h), dot(table_map[1], h), dot(table_map[2], h))
                : vec3(dot(suite_map[0], h), dot(suite_map[1], h), dot(suite_map[2], h));
            if (abs(s.x) > 0.995 || abs(s.y) > 0.995) continue;
            float y0 = float(t) * tile_h;
            vec2 uv = vec2((s.x * 0.5 + 0.5) * size.x, y0 + (0.5 - s.y * 0.5) * tile_h);
            float z = min(s.z, 0.9999);
            vec2 base = floor(uv + 0.5);
            vec2 f = uv + 0.5 - base;
            base = (base - 0.5) / size;
            vec3 w0 = vec3(4.0 - 3.0 * f.x, 7.0, 1.0 + 3.0 * f.x);
            vec3 u = vec3((3.0 - 2.0 * f.x) / w0.x - 2.0, (3.0 + f.x) / 7.0, f.x / w0.z + 2.0) / size.x;
            vec3 w1 = vec3(4.0 - 3.0 * f.y, 7.0, 1.0 + 3.0 * f.y);
            vec3 v = vec3((3.0 - 2.0 * f.y) / w1.x - 2.0, (3.0 + f.y) / 7.0, f.y / w1.z + 2.0) / size.y;
            vec3 vy = clamp(vec3(base.y) + v, vec3((y0 + 0.5) / size.y), vec3((y0 + tile_h - 0.5) / size.y));
            float sum = 0.0;
            for (int j = 0; j < 3; j++) {
                for (int i = 0; i < 3; i++) {
                    sum += w0[i] * w1[j] * texture(table_depth, vec3(base.x + u[i], vy[j], z));
                }
            }
            vis *= sum * (1.0 / 144.0);
        }
        return vis;
    }
    """;

// The room's probe grid and its box as the props see them, after LIGHT_FN (casement): TABLE_FRAG's
// with PROPS_LIGHT and LIT_FRAG's (the board's under --light physical) read the probes' light
// and the box's from TABLE_SHELL's or LIT_PROPS's PropsLight and Shell blocks.
let PROPS_GRID_FN = """
    // One probe's texel of the props' atlas: block t, the height's slice k, at g (the grid's
    // x and along v), the slices k0 and k1 mixed by kf. The atlas holds 8 blocks
    // (room_light::PROPS_BLOCKS).
    vec4 grid_probe(float t, float k0, float k1, float kf, vec2 g) {
        vec2 size = vec2(light_grid.x * light_grid.z, 8.0 * light_grid.y);
        vec2 at = vec2(g.x + 0.5, t * light_grid.y + g.y + 0.5);
        return mix(textureLod(props_probes, (at + vec2(k0 * light_grid.x, 0.0)) / size, 0.0),
                   textureLod(props_probes, (at + vec2(k1 * light_grid.x, 0.0)) / size, 0.0), kf);
    }
    // The room's bounce at a probe toward ld (the room's frame), over pi: Valve's 6-axis ambient
    // cube (exact clamped-cosine irradiance on ±x, ±y, ±z in the room's frame), the first 5 strips.
    // Strictly non-negative, zero ringing, and exact on every axis-aligned room face.
    vec3 eval_cube(vec3 px, vec3 nx, vec3 py, vec3 ny, vec3 pz, vec3 nz, vec3 ld) {
        vec3 ld2 = ld * ld;
        return ld2.x * (ld.x >= 0.0 ? px : nx)
             + ld2.y * (ld.y >= 0.0 ? py : ny)
             + ld2.z * (ld.z >= 0.0 ? pz : nz);
    }
    // The windows' sky through the glass, the last 3 strips: the cube's +x, -x, +y and -z faces
    // alone, as the windows lie toward the room's -z; what comes from under the probe is in
    // the bounce's -y face.
    vec3 eval_sky(vec3 px, vec3 nx, vec3 py, vec3 nz, vec3 ld) {
        float up = max(ld.y, 0.0);
        float toward = min(ld.z, 0.0);
        return ld.x * ld.x * (ld.x >= 0.0 ? px : nx) + up * up * py + toward * toward * nz;
    }
    // The room's baked light at q (world), its probes half a cell along d: the bounce toward d
    // but no more than toward n (room_d), the windows' sky toward n (sky_n), both toward r
    // (all_r), and the bounce and the sky toward b (room_b, sky_b). A prop's bent normal d turns
    // from n toward its open side, and the cube's broad lobe there took in light from behind
    // the surface and from the side its own hidden part faces: the creases read 1.8 times what
    // Cycles' open rays bring (task 147).
    void grid_light_split(vec3 q, vec3 d, vec3 n, vec3 r, vec3 b, out vec3 room_d, out vec3 sky_n, out vec3 all_r,
                          out vec3 room_b, out vec3 sky_b) {
        vec3 lq = vec3(dot(q.xz, axes.xy), q.y, dot(q.xz, axes.zw));
        vec3 ld = vec3(dot(d.xz, axes.xy), d.y, dot(d.xz, axes.zw));
        vec3 ln = vec3(dot(n.xz, axes.xy), n.y, dot(n.xz, axes.zw));
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        vec3 lb = vec3(dot(b.xz, axes.xy), b.y, dot(b.xz, axes.zw));
        vec3 hi = vec3(light_grid.x, light_grid.z, light_grid.y) - 1.0;
        vec3 g = clamp((lq + ld * (0.5 * light_box.w) - light_box.xyz) / light_box.w, vec3(0.0), hi);
        float k0 = floor(g.y);
        float k1 = min(k0 + 1.0, hi.y);
        float kf = g.y - k0;
        vec4 t0 = grid_probe(0.0, k0, k1, kf, g.xz);
        vec4 t1 = grid_probe(1.0, k0, k1, kf, g.xz);
        vec4 t2 = grid_probe(2.0, k0, k1, kf, g.xz);
        vec4 t3 = grid_probe(3.0, k0, k1, kf, g.xz);
        vec4 t4 = grid_probe(4.0, k0, k1, kf, g.xz);
        vec4 t5 = grid_probe(5.0, k0, k1, kf, g.xz);
        vec4 t6 = grid_probe(6.0, k0, k1, kf, g.xz);
        vec4 t7 = grid_probe(7.0, k0, k1, kf, g.xz);
        vec3 px = t0.xyz;
        vec3 nx = vec3(t0.w, t1.xy);
        vec3 py = vec3(t1.zw, t2.x);
        vec3 ny = t2.yzw;
        vec3 pz = t3.xyz;
        vec3 nz = vec3(t3.w, t4.xy);
        vec3 sky_px = t5.xyz;
        vec3 sky_nx = vec3(t5.w, t6.xy);
        vec3 sky_py = vec3(t6.zw, t7.x);
        vec3 sky_nz = t7.yzw;
        room_d = min(eval_cube(px, nx, py, ny, pz, nz, ld), eval_cube(px, nx, py, ny, pz, nz, ln));
        sky_n = eval_sky(sky_px, sky_nx, sky_py, sky_nz, ln);
        all_r = eval_cube(px, nx, py, ny, pz, nz, lr) + eval_sky(sky_px, sky_nx, sky_py, sky_nz, lr);
        room_b = eval_cube(px, nx, py, ny, pz, nz, lb);
        sky_b = eval_sky(sky_px, sky_nx, sky_py, sky_nz, lb);
    }
    // The room's whole light at q toward d1 and d2 (the board's, which sees every window).
    void grid_light_pair(vec3 q, vec3 d1, vec3 d2, out vec3 e1, out vec3 e2) {
        vec3 sky1, room_b, sky_b;
        grid_light_split(q, d1, d1, d2, d1, e1, sky1, e2, room_b, sky_b);
        e1 += sky1;
    }
    vec3 grid_light(vec3 q, vec3 d) {
        vec3 e1, e2;
        grid_light_pair(q, d, d, e1, e2);
        return e1;
    }
    // Probe block t's texel at base (the atlas's texels) for grid_light_wall.
    vec4 wall_probe(vec2 base, float t) {
        vec2 size = vec2(light_grid.x * light_grid.z, 8.0 * light_grid.y);
        return textureLod(props_probes, (base + vec2(0.0, t * light_grid.y)) / size, 0.0);
    }
    // Probe light at room-frame wall hit lq with axis-aligned normal nl (8 fetches).
    vec3 grid_light_wall(vec3 lq, vec3 nl) {
        vec3 hi = vec3(light_grid.x, light_grid.z, light_grid.y) - 1.0;
        vec3 g = clamp((lq + nl * (0.5 * light_box.w) - light_box.xyz) / light_box.w, vec3(0.0), hi);
        float k = floor(g.y + 0.5);
        vec2 base = vec2(g.x + 0.5 + k * light_grid.x, g.z + 0.5);
        vec4 t0 = wall_probe(base, 0.0);
        vec4 t1 = wall_probe(base, 1.0);
        vec4 t2 = wall_probe(base, 2.0);
        vec4 t3 = wall_probe(base, 3.0);
        vec4 t4 = wall_probe(base, 4.0);
        vec4 t5 = wall_probe(base, 5.0);
        vec4 t6 = wall_probe(base, 6.0);
        vec4 t7 = wall_probe(base, 7.0);
        return eval_cube(t0.xyz, vec3(t0.w, t1.xy), vec3(t1.zw, t2.x), t2.yzw, t3.xyz, vec3(t3.w, t4.xy), nl)
             + eval_sky(t5.xyz, vec3(t5.w, t6.xy), vec3(t6.zw, t7.x), t7.yzw, nl);
    }
    // What the polish at p sees along r: the shell's box met (ROOM_FRAG's room_seen without the
    // sun's patches and the bookcases), its face's surface lit by the probes' light there, and on
    // the window wall its windows as soft rectangles of the view's light, their bars at the
    // inner glass, softer the farther and the rougher, and by the pixel's footprint on the wall
    // (r's screen derivatives rx, ry, where the mesh's normal turns across the pixel), the
    // view's light over `exposure` (the room's). A probe's light toward r is the room's light
    // over half the room, the windows' with it; a polish sees one place. `by_direction`
    // (TABLE_VIEW_OUT): how much the view out by direction takes its mean's place, as ROOM_FRAG's
    // refl_wall sees it.
    vec3 props_seen_at(vec3 p, vec3 r, float alpha, vec3 rx, vec3 ry, float nov, float exposure, float by_direction) {
        vec3 lp = vec3(dot(p.xz, axes.xy), p.y, dot(p.xz, axes.zw));
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        float big = 1e6;
        float tx = abs(lr.x) < 1e-4 ? big : ((lr.x > 0.0 ? room_box.y : room_box.x) - lp.x) / lr.x;
        float tz = abs(lr.z) < 1e-4 ? big : ((lr.z > 0.0 ? room_box.w : room_box.z) - lp.z) / lr.z;
        float ty = abs(lr.y) < 1e-4 ? big : ((lr.y > 0.0 ? room_heights.x : shell.z) - lp.y) / lr.y;
        float t = max(min(tx, min(ty, tz)), 0.0);
        vec3 h = lp + lr * t;
        vec3 hw = p + r * t;
        vec3 nl = t == ty ? vec3(0.0, lr.y > 0.0 ? -1.0 : 1.0, 0.0)
                : (t == tx ? vec3(lr.x > 0.0 ? -1.0 : 1.0, 0.0, 0.0) : vec3(0.0, 0.0, lr.z > 0.0 ? -1.0 : 1.0));
        float up = (h.y - shell.z) / shell.w;
        vec3 wall = up < room_heights.z ? vec3(0.082, 0.046, 0.030) : box_paper.rgb;
        vec3 a = wall;
        if (nl.y != 0.0) a = nl.y < 0.0 ? box_ceiling.rgb : vec3(0.078, 0.045, 0.022);
        else if (nl.x < 0.0 && abs(h.z - room_doors.z) < room_doors.w && up < room_heights.y) a = box_paint.rgb;
        else if (nl.z < 0.0 && abs(h.x - room_doors.x) < room_doors.y && up < room_heights.y) a = box_paint.rgb;
        vec3 c = a * grid_light_wall(h, nl);
        if (t != tz || lr.z > 0.0 || shell.x < 0.5) return c;
        float metre = shell.w;
        float spread = 0.01 + 1.2 * alpha;
        // The hit's move on the wall over the pixel: t (rx - r rx's share toward the wall / r's).
        vec2 fx = t * (vec2(dot(rx.xz, axes.xy), rx.y) - vec2(lr.x, lr.y) * dot(rx.xz, axes.zw) / lr.z);
        vec2 fy = t * (vec2(dot(ry.xz, axes.xy), ry.y) - vec2(lr.x, lr.y) * dot(ry.xz, axes.zw) / lr.z);
        vec2 soft = (vec2(1.0, 1.0 + 3.0 * (1.0 - nov)) * (0.01 * metre + t * spread) + 0.5 * (abs(fx) + abs(fy))) / metre;
        float half_w = shell_niche.x;
        float rise = shell_niche.w;
        float radius = (half_w * half_w + rise * rise) / (2.0 * rise);
        float arch_mid = shell_niche.y + shell_niche.z + rise - radius;
        vec2 nwin = -axes.zw;
        float toward = max(dot(r.xz, nwin), 1e-3);
        vec3 qg = p + r * ((shell.y + shell_glass.x - dot(p.xz, nwin)) / toward);
        vec3 view = lace_light.rgb / max(exposure, 1e-3);
        vec3 bars = box_paint.rgb * 0.12;
        float along = dot(hw.xz, axes.xy);
        float mid = shell_mids[0];
        for (int i = 1; i < 3; i++) {
            if (float(i) < shell.x && abs(along - shell_mids[i]) < abs(along - mid)) mid = shell_mids[i];
        }
        vec2 w = vec2(along - mid, hw.y - shell.z) / metre;
        float head = arch_mid + sqrt(max(radius * radius - w.x * w.x, 0.0));
        float rect = smoothstep(-soft.x, soft.x, half_w - abs(w.x)) * smoothstep(-soft.y, soft.y, min(w.y - shell_niche.y, head - w.y));
        if (rect < 0.001) return c;
        vec2 wg = vec2(dot(qg.xz, axes.xy) - mid, qg.y - shell.z) / metre;
    #ifdef TABLE_VIEW_OUT
        if (by_direction > 0.0 && view_out.x > 0.5) {
            // The outside toward the glass's nearest point inside the opening (a wide footprint's
            // window lies off r), the lower sash's or the upper lights' (outside_map's halves),
            // through both panes' Fresnel over straight on.
            vec2 wc = vec2(clamp(wg.x, -half_w, half_w), clamp(wg.y, shell_niche.y, shell_niche.y + shell_niche.z));
            vec3 l = vec3(0.0, shell.z + wc.y * metre, 0.0);
            l.xz = axes.xy * (mid + wc.x * metre) + nwin * (shell.y + shell_glass.x);
            l = normalize(l - p);
            float az = (degrees(atan(-dot(l.xz, axes.xy), dot(l.xz, nwin))) + 85.0) / 170.0;
            float el = clamp((degrees(asin(clamp(l.y, -1.0, 1.0))) + 30.0) / 120.0, 0.5 / 24.0, 23.5 / 24.0);
            float upper = clamp((wg.y - (shell_niche.y + shell_niche.z * 2.0 / 3.0)) / (2.0 * soft.y) + 0.5, 0.0, 1.0);
            vec3 out_c = mix(texture(outside_map, vec2(az, el * 0.5)).rgb, texture(outside_map, vec2(az, (el + 1.0) * 0.5)).rgb, upper);
            float fresnel = 0.04 + 0.96 * pow(1.0 - toward, 5.0);
            float pane = (1.0 - fresnel) * (1.0 - fresnel) / (0.96 * 0.96);
            view = mix(view, out_c * (pane * pane), by_direction);
        }
    #endif
        return mix(c, mix(bars, view, casement(wg, max(soft.x, soft.y), vec2(0.0))), rect);
    }
    """;

let TABLE_FRAG = """
    // mesh.goose's (test/model3d/geometry checks them): TABLE_MAP_R the half side its
    // wood's map covers whatever the top's radius (the 1.05 m top's).
    const float TABLE_MAP_R = 16.0;
    const float TABLE_TOP = -0.703;
    const float TABLE_Z = -4.5;
    const float SIDE_STREAK = 0.008;   // how far the sides' figure is drawn out (map units)
    // The top's underside under the frieze, and how far in the frieze is set
    // (mesh::table_profile's, with tables::FLAME's edge); the column's mean radius.
    const float FRIEZE_FOOT = -4.043;
    const float FRIEZE_IN = 1.4;
    const float COLUMN_R = 2.3;
    const float WEAR_TILE = 2.0;       // model3d::WEAR_TILE
    // The wear's second layer: its tile turned by 0.5 radians (cos, sin) and 1 / 0.73
    // times as large, so the two never repeat together.
    const vec2 TURN = vec2(0.87758, 0.47943);
    const float GROW = 0.73;
    // The chairs' tapestry's tile, 240 mm (world units), and their braid's colour.
    const float TAPESTRY_TILE = 7.3152;
    const vec3 BRAID = vec3(0.38, 0.29, 0.15);
    const float CHAIR_WOOD = 0.6;
    const float CHAIR_CLOTH = 0.8;   // the tapestry a little darker in the room than its swatch

    float h12(vec2 p) {
        vec3 p3 = fract(vec3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.x + p3.y) * p3.z);
    }
    float vnoise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        vec2 u = f * f * (3.0 - 2.0 * f);
        return mix(mix(h12(i), h12(i + vec2(1, 0)), u.x),
                   mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), u.x), u.y);
    }
    // A vector in the second layer's tile turned back into the world's.
    vec2 turn_back(vec2 v) { return vec2(TURN.x * v.x + TURN.y * v.y, TURN.x * v.y - TURN.y * v.x); }

    #ifdef TABLE_ROOM
    // The room's baked light round the table at height y for the normal n (world), over pi:
    // its four samples on the table's axis 0.15 m and then 0.3 m apart up from the floor,
    // straight between them, each colour a constant and a direction; with the harmonics and
    // the even bounce the room keeps, at the room's exposure under the top (the base, the
    // frieze, which stand in the room) and the board's over it (the top and its board, as
    // tuned in the game: the room's lifts their shade grey and drowns the sun's dapple).
    // `in_room` takes the room's at every height: the chairs, whose backs rise past the top.
    vec3 room_light_at(float y, vec3 n, vec3 harmonics, bool in_room) {
        float k = clamp(((y - shape.y) / room_shade.w - 0.15) / 0.3, 0.0, 3.0);
        int i = int(min(floor(k), 2.0));
        float f = k - float(i);
        vec3 a = vec3(room_light[3 * i].x + dot(room_light[3 * i].yzw, n), room_light[3 * i + 1].x + dot(room_light[3 * i + 1].yzw, n),
                      room_light[3 * i + 2].x + dot(room_light[3 * i + 2].yzw, n));
        int j = i + 1;
        vec3 b = vec3(room_light[3 * j].x + dot(room_light[3 * j].yzw, n), room_light[3 * j + 1].x + dot(room_light[3 * j + 1].yzw, n),
                      room_light[3 * j + 2].x + dot(room_light[3 * j + 2].yzw, n));
        float over = in_room ? 0.0 : smoothstep(TABLE_TOP - 0.5, TABLE_TOP, y);
        return (max(mix(a, b, f), vec3(0.0)) + harmonics * room_mix.y + room_shade.rgb) * mix(room_mix.z, 1.0, over);
    }
    #ifdef PROPS_LIGHT
    // room_light_at with the grid at q (world) in place of the samples on the table's axis.
    vec3 props_light_at(vec3 q, vec3 d, vec3 harmonics, bool in_room) {
        float over = in_room ? 0.0 : smoothstep(TABLE_TOP - 0.5, TABLE_TOP, q.y);
        return (grid_light(q, d) + harmonics * room_mix.y + room_shade.rgb) * mix(room_mix.z, 1.0, over);
    }
    // The polish's light along r: the room seen (props_seen_at) while its lobe is narrow, the
    // probes' (wide) as it widens, as ROOM_FRAG's room_reflection.
    vec3 props_reflection_with(vec3 p, vec3 r, vec3 wide, float alpha, vec3 rx, vec3 ry, float nov, bool in_room, float by_direction) {
        float sharp = props_look.w < 0.5 ? 0.0 : 1.0 - smoothstep(0.08, 0.45, alpha);
        if (sharp < 0.001) return wide;
        float over = in_room ? 0.0 : smoothstep(TABLE_TOP - 0.5, TABLE_TOP, p.y);
        return mix(wide, props_seen_at(p, r, alpha, rx, ry, nov, params.x * room_mix.z, by_direction) * mix(room_mix.z, 1.0, over), sharp);
    }
    #ifdef TABLE_ENV_PANO
    vec3 props_reflection(vec3 p, vec3 r, float alpha, float nov, bool in_room) {
        vec3 wide = props_light_at(p, r, sh_eval(r) * params.z, in_room);
        return props_reflection_with(p, r, wide, alpha, vec3(0.0), vec3(0.0), nov, in_room, 0.0);
    }
    #endif
    #endif
    #endif

    vec3 tonemap(vec3 c) {
        float x = min(c.r, min(c.g, c.b));
        float offset = x < 0.04 ? x - 12.5 * x * x : 0.02;
        c -= offset;
        float peak = max(c.r, max(c.g, c.b));
        const float start = 0.76;
        if (peak < start) return c;
        const float d = 1.0 - start;
        float np = 1.0 - d * d / (peak + d - start);
        c *= np / peak;
        float g = 1.0 - 1.0 / (0.15 * (peak - np) + 1.0);
        return mix(c, vec3(np), g);
    }

    float round_box(vec2 p, vec2 b, float r) {
        vec2 q = abs(p) - b + r;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    }

    // The board's shadow on the table from the key light: its rounded outline swept
    // along the light from its foot to its top's height, the edge softer the farther up
    // it was cast from.
    float board_shadow(vec2 p) {
        vec3 l = light_dir.xyz;
        vec2 off = -l.xz / max(l.y, 0.05) * (FRAME_TOP - TABLE_TOP);
        vec2 b = vec2(INNER + FRAME_W);
        float lit = 1.0;
        for (int i = 0; i <= 4; i++) {
            float t = float(i) * 0.25;
            float d = round_box(p - off * t, b, FRAME_W);
            float w = 0.04 + 0.35 * t;
            lit = min(lit, smoothstep(-w, w, d));
        }
        return lit;
    }

    // The pieces' shadow on the table from the key light, and how much of the sky they hide
    // round their feet: each a disc swept along the light from its foot's height to its
    // top's, its shadow a capsule, softer the higher it was cast from.
    vec2 discs_shadow(vec2 p) {
        vec3 l = light_dir.xyz;
        vec2 off = -l.xz / max(l.y, 0.05);
        float r = disc_n.y;
        float lit = 1.0;
        float occ = 1.0;
        int n = int(disc_n.x);
        vec2 a_bound = off * disc_n.z;
        vec2 b_bound = off * disc_n.w;
        vec2 lo = disc_bounds.xy + min(a_bound, b_bound);
        vec2 hi = disc_bounds.zw + max(a_bound, b_bound);
        if (p.x < lo.x || p.y < lo.y || p.x > hi.x || p.y > hi.y) return vec2(1.0);
        for (int i = 0; i < 48; i++) {
            if (i >= n) break;
            vec4 c = discs[i];
            vec2 a = c.xy + off * c.z;
            vec2 ba = off * (c.w - c.z);
            vec2 pa = p - a;
            float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
            float d = length(pa - ba * h) - r;
            float w = 0.015 + 0.1 * c.w;
            lit = min(lit, smoothstep(-w, w, d));
            if (c.z < 0.01) occ = min(occ, mix(0.45, 1.0, smoothstep(-0.02, 0.35 * r, length(p - c.xy) - r)));
        }
        return vec2(lit, occ);
    }

    // The board's side seen along the ray from p (on the table) in direction d (going up):
    // rgb its color lit, a how much of it (0 the ray passes it), its edge softer the
    // farther the ray went (the polish blurs what is far). The board is its rounded outline
    // stood up from the table to its top.
    vec4 board_seen(vec3 p, vec3 d, vec3 l, float foot) {
        vec2 b = vec2(INNER + FRAME_W);
        float across = length(d.xz);
        if (across < 1e-4) return vec4(0.0);
        // The ray gains d.y * t in height and can close at most across * t
        // of the distance to the board. The blur grows by 0.06 * t.
        // Leave another 0.01 world units around both limits for rounding.
        if (d.y > 0.06 && (foot - 0.03) * (d.y - 0.06) >
            (FRAME_TOP + 0.03 - p.y) * (across + 0.06)) return vec4(0.0);
        float t = 0.0;
        float dist = 0.0;
        for (int i = 0; i < 10; i++) {
            dist = round_box(p.xz + d.xz * t, b, FRAME_W);
            if (dist < 0.002) break;
            t += dist / across;
        }
        float y = p.y + d.y * t;
        float h = FRAME_TOP - TABLE_TOP;
        float blur = 0.02 + 0.06 * t;
        float hit = (1.0 - smoothstep(0.0, blur, dist)) * (1.0 - smoothstep(FRAME_TOP - blur, FRAME_TOP + blur, y));
        if (hit <= 0.0) return vec4(0.0);
        vec2 q = p.xz + d.xz * t;
        vec2 e = vec2(0.01, 0.0);
        vec2 g = vec2(round_box(q + e.xy, b, FRAME_W) - round_box(q - e.xy, b, FRAME_W),
                      round_box(q + e.yx, b, FRAME_W) - round_box(q - e.yx, b, FRAME_W));
        vec3 ns = normalize(vec3(g.x, 0.0, g.y));
        vec3 albedo = textureLod(frame_albedo, vec2(0.5), 20.0).rgb;
        float ao = mix(0.35, 1.0, smoothstep(0.0, h, y - TABLE_TOP));
        float wrap = 0.2;
        float diff = clamp((dot(ns, l) + wrap) / (1.0 + wrap), 0.0, 1.0) / (1.0 + wrap);
        vec3 c = albedo * (diff / PI * light_color.rgb * light_dir.w + sh_eval(ns) * params.z * ao);
        return vec4(c, hit);
    }

    // The key kept off the base by the top over it, solid (the slab, and the frieze at
    // its foot), and off a leg by the column, each edge softer the farther it was cast
    // from.
    float under_top(vec3 p, vec3 l) {
        vec2 mid = vec2(0.0, TABLE_Z);
        float ly = max(l.y, 0.05);
        float t0 = (TABLE_TOP - 0.9 - p.y) / ly;
        float t1 = (FRIEZE_FOOT - p.y) / ly;
        float w0 = 0.1 + 2.0 * room.z * t0;
        float w1 = 0.1 + 2.0 * room.z * t1;
        float lit = min(smoothstep(-w0, w0, length(p.xz + l.xz * t0 - mid) - shape.x),
                        smoothstep(-w1, w1, length(p.xz + l.xz * t1 - mid) - (shape.x - FRIEZE_IN)));
        vec2 a = p.xz - mid;
        if (length(a) < COLUMN_R + 1.0) return lit;
        vec2 ba = l.xz * t1;
        float h = clamp(-dot(a, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float wc = 0.1 + 2.0 * room.z * h * t1;
        return min(lit, smoothstep(-wc, wc, length(a + ba * h) - COLUMN_R));
    }

    // A wood stained by its luminance (render3d::Wood, as ROOM_FRAG's wood_stained).
    vec3 wood_stained(vec3 a, vec4 w0, vec4 w1, vec4 w2) {
        float t = clamp((dot(a, vec3(0.2126, 0.7152, 0.0722)) - w0.w) / max(w1.w - w0.w, 1e-4), 0.0, 1.0);
        return t < 0.5 ? mix(w0.rgb, w1.rgb, 2.0 * t) : mix(w1.rgb, w2.rgb, 2.0 * t - 1.0);
    }

    void main() {
    #ifdef TABLE_ENV_PANO
        // The light tuner's panoramas (render3d::env_pano): the props' lookups.
        if (env_pano[0].w > 4.5) {
            vec2 uv = gl_FragCoord.xy / screen.xy;
            float lon = (uv.x - 0.5) * 2.0 * PI;
            float lat = (0.5 - uv.y) * PI;
            vec3 d = normalize((env_pano[1].xyz * sin(lon) + env_pano[2].xyz * cos(lon)) * cos(lat) + vec3(0.0, sin(lat), 0.0));
            vec3 q = env_pano[0].xyz;
            float m = env_pano[0].w;
            // At the room's exposure, as the chairs take them (props_light_at's in_room).
            vec3 e = m < 5.5 ? grid_light(q, d) * room_mix.z
                   : (m < 6.5 ? props_seen_at(q, d, 0.0, vec3(0.0), vec3(0.0), 1.0, params.x * room_mix.z, 0.0) * room_mix.z : props_reflection(q, d, env_pano[1].w, 1.0, true));
            result = vec4(e * params.x, 1.0);
            return;
        }
    #endif
        vec3 p = v_world;
        vec3 n = normalize(v_normal);
        // The top seen from above; the edge, the frieze and what is under them unrolled,
        // their grain running round the table (a bent rim's) as the profile goes down
        // across it, a whole number of the map's repeats round, so it meets itself. The
        // base (mesh::MAT_TABLE_BASE) cut from the same wood, its grain along the column
        // and the legs (its v).
    #if defined(PROPS_SEAT)
        bool base = true;
        bool chair = true;
        bool tack = false;
        bool carved = false;
        bool seat = true;
        bool at_top = false;
        bool top = false;
    #elif defined(TABLE_TOP_ONLY)
        bool base = false;
        bool chair = false;
        bool tack = false;
        bool carved = false;
        bool seat = false;
        bool at_top = p.y > TABLE_TOP - 0.01;
        bool top = v_normal.y > 0.999 && at_top;
    #elif defined(TABLE_BASE_ONLY)
        bool base = true;
        bool chair = v_mat > 4.5;
        bool tack = v_mat > 8.5;
        bool carved = v_mat > 7.5 && !tack;
        bool seat = v_mat > 5.5 && !carved && !tack;
        bool at_top = false;
        bool top = false;
    #else
        bool base = v_mat > 3.5;
        // The chairs (mesh::MAT_CHAIR, MAT_SEAT, MAT_TRIM, MAT_CARVED, MAT_TACK): their wood
        // as the base's, their seats and backs tapestry, a braid where it meets the wood,
        // carved wood reading the sitting group's relief atlas, and antique-brass upholstery tacks.
        bool chair = v_mat > 4.5;
        bool tack = v_mat > 8.5;
        bool carved = v_mat > 7.5 && !tack;
        bool seat = v_mat > 5.5 && !carved && !tack;
        // On the top's height: the board's foot and shadow there. Not the chairs, whose
        // backs rise past it.
        bool at_top = p.y > TABLE_TOP - 0.01 && !chair;
        bool top = v_normal.y > 0.999 && at_top && !base;
    #endif
        // The sun through the windows and past the table's own map first, while little else is
        // live (as the floor's shaders trace it first). Traced where the wood's wrapped light or
        // the polish may take the sun (a carved or the top's normal may turn toward it):
        // elsewhere both are 0 whatever it says.
        vec3 sun_vn = normalize(v_normal);
        float sun_nl = dot(sun_vn, light_dir.xyz);
    #ifdef PROPS_SHADE
        // The props' triangles the sun can't light (render3d::props_by_sun): none traced.
        bool sunward = false;
    #else
    #ifdef PROPS_LIGHT
        bool sunward = top || carved || sun_nl > -max(props_look.y, 0.0);
    #else
        bool sunward = top || carved || sun_nl > -0.2;
    #endif
    #endif
    #ifdef SUN_VIS
        // From the sun's visibility pass, open times own: with the table's map, the only way
        // they are read below.
        float open = 1.0;
        float own = texelFetch(sun_vis, ivec2(gl_FragCoord.xy), 0).r;
    #else
        float open = sunward ? window_open(p) : 0.0;
        // In the room the table's own map shades all but the top: the base and the frieze under
        // the top, the legs one another.
        float own = top || !sunward || table_map[3].x < 0.5 ? 1.0 : table_map_at(p + sun_vn * (0.03 + 0.1 * (1.0 - clamp(sun_nl, 0.0, 1.0))));
    #endif
    #ifdef SUN_VIS_PASS
        result = vec4(open * own, 0.0, 0.0, 1.0);
        return;
    #endif
        vec2 out_dir = p.xz - vec2(0.0, TABLE_Z);
        float from_mid = max(length(out_dir), 1e-3);
        vec2 uv = top ? out_dir / (2.0 * TABLE_MAP_R) + 0.5
                      : vec2(0.3 + (v_uv.y - TABLE_MAP_R) / (2.0 * TABLE_MAP_R), v_uv.x / (2.0 * PI * from_mid) * 3.0);
    #ifdef TABLE_ROOM
        if (top) uv = vec2(shape.w * out_dir.x + shape.z * out_dir.y, shape.w * out_dir.y - shape.z * out_dir.x) / (2.0 * TABLE_MAP_R) + 0.5;
    #endif
        if (base) uv = carved ? vec2(0.2, 0.15) + vec2(p.x + p.z, p.y) / (2.0 * TABLE_MAP_R)
                              : vec2(0.2, 0.15) + v_uv / (2.0 * TABLE_MAP_R);
        // The base's own wood (render3d::base_wood x 1): a turned column and bent legs are
        // cut from straight blanks, so the grain runs along the column's axis and along each
        // leg, the map's figure drawn out along it base_wood.w times, with no rings round the
        // beads. The column's u is its angle round from its side, at 80 mm out, mirrored as
        // the mesh's (the map doesn't meet itself across), with base_look.x degrees of slant
        // and base_look.y of how far out the cut is (the rings it crosses on the urn); the
        // column is what stands over the drum's top (212 mm) or inside it (72 mm), the legs
        // coming out of it below 240 mm. Each leg (mesh::table_base, toward the board's
        // corners) reads its own part of the map.
        float up_mm = (p.y - shape.y) / room_shade.w * 1000.0;
        float out_mm = from_mid / room_shade.w * 1000.0;
        bool column = base && !chair && (up_mm > 240.0 || out_mm < 72.5 || (up_mm > 212.0 && out_mm < 83.5));
        bool own_base = base && !chair && base_wood.x > 0.5;
        if (own_base) {
            vec2 q = vec2(shape.w * out_dir.x + shape.z * out_dir.y, shape.w * out_dir.y - shape.z * out_dir.x);
            float r0 = 0.08 * room_shade.w;
            float along = column ? p.y - shape.y : v_uv.y;
            float across = column ? abs(atan(q.y, q.x)) * r0 + base_look.y * (from_mid - r0)
                                    + tan(radians(base_look.x)) * along
                                  : v_uv.x + 2.3 * floor(atan(q.y, q.x) / (0.5 * PI));
            uv = vec2(base_look.z + across / (2.0 * TABLE_MAP_R), 0.15 + along / (2.0 * TABLE_MAP_R * base_wood.w));
        }
        // A picture of its own (render3d::Wood's way 2): the map's places at its size.
        if (wood_finish[2].w > 1.5) uv *= 2.0 * TABLE_MAP_R / wood_finish[4].x;
        // On the sides and the base the figure is drawn out along the grain (their v)
        // into straight streaks, as an edge's and a frieze's wood is: the filter's
        // footprint lengthened along it, the anisotropic filter blurring that way only.
        vec2 gx = dFdx(uv);
        vec2 gy = dFdy(uv);
        if (!top) {
            gx.y = sign(gx.y + 1e-9) * max(abs(gx.y), SIDE_STREAK);
            gy.y = sign(gy.y + 1e-9) * max(abs(gy.y), SIDE_STREAK);
        }
        vec4 a = textureGrad(table_albedo, uv, gx, gy);
        vec4 tn = textureGrad(table_normal, uv, gx, gy);
        vec3 albedo = a.rgb;
        float rough = a.a;
        // Its colour: the lightness the map's mean times base_wood.y, the figure round it
        // base_wood.z of the map's, the colour's strength base_look.w of the map's.
        // With the wood's own finish (render3d::Wood) one wood for the top, the base and the
        // chairs, stained as the docx says.
        bool finished = wood_finish[2].w > 0.5;
        if (finished) albedo = wood_stained(albedo, wood_finish[0], wood_finish[1], wood_finish[2]);
        if (own_base && !finished) {
            float mean = dot(textureLod(table_albedo, vec2(0.5), 20.0).rgb, vec3(0.2126, 0.7152, 0.0722));
            float l = max(dot(albedo, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
            albedo = mix(vec3(l), albedo, base_look.w) * (mean * base_wood.y + (l - mean) * base_wood.z) / l;
        }
        float ao = clamp(v_ao, 0.0, 1.0);
    #ifdef PROPS_LIGHT
        // The bake's open part (length(v_open.xyz)) takes the room's bounce and the windows'
        // share (v_open.w) their sky; ao keeps the other terms: the chairs' in place of their
        // own shade (mesh::chairs'), the table's profile's beside the bake, or none with
        // props_look.z.
        if (chair || props_look.z > 0.5) ao = 1.0;
    #endif
    #ifdef TABLE_ROOM
        // The chairs' wood is the base's, darker and less red: the top beside it, under its
        // polish, reads browner, and the same wood read lighter and redder on the chairs.
        if (chair && !seat && !finished) albedo = mix(vec3(dot(albedo, vec3(0.2126, 0.7152, 0.0722))), albedo, 0.75) * CHAIR_WOOD;
        // The cloth's tile by its uv (the pads' unrolled millimetres, mesh::cushion), its
        // derivatives taken before the branch. Matte; the braid a twisted cord, its strands
        // slanting along it every 3 mm.
        vec2 tq = v_uv / TAPESTRY_TILE;
        vec2 tgx = dFdx(tq);
        vec2 tgy = dFdy(tq);
        vec2 cgx = dFdx(v_uv);
        vec2 cgy = dFdy(v_uv);
        vec3 cdp1 = dFdx(p);
        vec3 cdp2 = dFdy(p);
        float carve_var = 0.0;
        if (carved) {
            vec4 cv = textureGrad(carving_map, v_uv, cgx, cgy);
            vec4 cv_coarse = textureGrad(carving_map, v_uv, cgx * 2.5, cgy * 2.5);
            vec2 cn = (cv.rg * 255.0 - 128.0) / 127.0;
            float cnz = sqrt(max(1.0 - dot(cn, cn), 0.04));
            vec2 cn_c = (cv_coarse.rg * 255.0 - 128.0) / 127.0;
            float cn_len = length(vec3(cn_c, sqrt(max(1.0 - dot(cn_c, cn_c), 0.04))));
            float n_diff = dot(cn - cn_c, cn - cn_c);
            carve_var = clamp(n_diff * 0.8 + max(1.0 - cn_len, 0.0), 0.0, 0.35);
            vec3 dp2perp = cross(cdp2, n);
            vec3 dp1perp = cross(n, cdp1);
            vec3 ct = dp2perp * cgx.x + dp1perp * cgy.x;
            vec3 cb = dp2perp * cgx.y + dp1perp * cgy.y;
            float invmax = inversesqrt(max(dot(ct, ct), dot(cb, cb)) + 1e-10);
            n = normalize(ct * (invmax * cn.x) - cb * (invmax * cn.y) + n * cnz);
            ao *= 1.0 - 0.55 * cv.a;
            albedo *= 1.0 - 0.22 * cv.a;
        }
        if (seat) {
            albedo = CHAIR_CLOTH * pow(textureGrad(tapestry_map, tq, tgx, tgy).rgb, vec3(2.2));
            rough = 0.9;
            if (v_mat > 6.5) {
                float twist = 0.5 + 0.5 * sin(68.7 * (v_uv.x + v_uv.y));
                albedo = BRAID * (0.7 + 0.3 * twist);
                rough = 0.8;
            }
        }
        if (tack) {
            albedo = vec3(0.14, 0.09, 0.025);
            rough = 0.34;
        }
    #endif

        // The top's wear, finer than its map: the wear's tile laid twice, the second turned
        // and larger, where the map's patches (tn.z) say. Scratches and dents where the top
        // was used, crazing where it was left alone; the dents anywhere.
        float scratch = 0.0;
        vec2 bump = vec2(0.0);
    #ifndef TABLE_BASE_ONLY
        vec2 wa_uv = p.xz / WEAR_TILE + 0.13;
        vec2 wq = p.xz * (GROW / WEAR_TILE);
        vec2 wb_uv = vec2(TURN.x * wq.x - TURN.y * wq.y, TURN.y * wq.x + TURN.x * wq.y) + vec2(0.41, 0.77);
        vec4 wa = texture(wear_map, wa_uv);
        vec4 wb = texture(wear_map, wb_uv);
        vec4 na = texture(wear_normal, wa_uv) * 2.0 - 1.0;
        vec4 nb = texture(wear_normal, wb_uv) * 2.0 - 1.0;
        nb = vec4(turn_back(nb.xy), turn_back(nb.zw)) * GROW;
        float on_top = top ? 1.0 : 0.0;
        float used = smoothstep(0.3, 0.6, tn.z) * on_top;
        float left = (1.0 - smoothstep(0.3, 0.45, tn.z)) * on_top;
        scratch = max(wa.x, wb.x) * used;
        float craze = max(wa.y, wb.y) * left;
        float dent = max(wa.z, wb.z) * on_top;
        bump = ((na.xy + nb.xy) * used + (na.zw + nb.zw)) * on_top;
        albedo *= (1.0 + 0.5 * scratch) * (1.0 - 0.35 * craze);
        rough += 0.25 * scratch + 0.15 * craze + 0.1 * dent;
        ao *= 1.0 - 0.15 * (craze + dent);
    #endif
        // The board standing on it hides the sky near its foot.
        float foot = round_box(p.xz, vec2(INNER + FRAME_W), FRAME_W);
        float on_table = at_top ? 1.0 : 0.0;
        ao *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 1.4, foot)) * on_table;
        // The crease where it meets the table, tight: the sky and the polish's reflection
        // (spec_ao, the board's side in it too) dim at the foot.
        ao *= mix(1.0, mix(0.35, 1.0, smoothstep(0.0, 0.12, foot)), on_table);
        float top_var = 0.0;
    #ifdef TABLE_ROOM
        top_var = carve_var;
    #endif
        // The top takes the baked normal; the edge and what is under keep the mesh's.
        if (top) {
            vec2 t = tn.xy * 2.0 - 1.0;
            float r = length(vec3(t, tn.w));
            top_var = max((1.0 - r) / max(r, 1e-3), 0.0);
    #ifdef TABLE_ROOM
            t = vec2(shape.w * t.x - shape.z * t.y, shape.z * t.x + shape.w * t.y);
    #endif
            n = normalize(vec3(t.x + bump.x, sqrt(max(1.0 - dot(t, t), 0.0)), t.y + bump.y));
        } else if (!base) {
            // The edge and the apron in the shade of the top, darker the lower.
    #ifdef PROPS_LIGHT
            // With the bake, only where props_look.x keeps it; the base's sky likewise.
            if (props_look.x > 0.5)
    #endif
            ao *= mix(1.0 - pool.z, 1.0, smoothstep(TABLE_TOP - 0.6, TABLE_TOP, p.y));
        } else if (!chair) {
            // The base sees the sky round the top: the share of it the top hides, the
            // cone up to its rim, more for what faces up.
            float e = (TABLE_TOP - p.y) / max(shape.x - from_mid, 0.5);
            float hidden_sky = 1.0 / (1.0 + e * e);
    #ifdef PROPS_LIGHT
            if (props_look.x > 0.5)
    #endif
            ao *= 1.0 - (1.0 - pool.z) * hidden_sky * (0.6 + 0.4 * max(n.y, 0.0));
        }

        // Two layers: the wood under the polish, lit with its grain's relief, and the
        // polish over it, smooth as the mesh is, which takes the key light's highlight and
        // the room's (or the board's) reflection.
        vec3 v = normalize(eye.xyz - p);
        vec3 l = light_dir.xyz;
        // The polish lies over the wood's figure as far as coat.z says (sanded), and over
        // the dents and scratches in it as far as polish.w: they catch the light.
        vec3 vn = normalize(v_normal);
        vec3 nc = top ? normalize(mix(vn, n, coat.z) + polish.w * vec3(bump.x, 0.0, bump.y)) : (carved ? n : vn);
        float nol = dot(n, l);
    #ifdef PROPS_LIGHT
        float wrap = props_look.y;
    #else
        float wrap = 0.2;
    #endif
        float diff = clamp((nol + wrap) / (1.0 + wrap), 0.0, 1.0) / (1.0 + wrap);
        // The light's pool round the board.
        float d = length(p.xz) / max(pool.x, 1e-3);
        float lit = chair ? 1.0 : mix(pool.y, 1.0, exp(-d * d));
        vec3 light = light_color.rgb * light_dir.w * lit;
        float vis = 1.0;
        float hidden = 1.0;
        if (at_top) {
            // The board's and its pieces' shadow from the map, crisp, where the point is on
            // it; the board's outline swept along the light past it and for the far
            // edge's softness. The table isn't in the map, so the point is lifted only
            // a little.
            vis = min(map_shadow_at(p + vec3(0.0, 0.002, 0.0)), board_shadow(p.xz));
            vec2 ds = discs_shadow(p.xz);
            vis *= ds.x;
            ao *= ds.y;
            hidden = vis;
            vis = mix(1.0, vis, room.x);
        }
        // Diffuse and the polish share the same ray through the windows and tree (open).
        float pattern = room.y <= 0.0 ? 1.0 : mix(1.0 - room.y, 1.0, open);
        float sun_in = pattern;
        if (table_map[3].x > 0.5) {
            // The highlight takes the sun only where it comes through the window
            // (window_open), as the room's does.
            pattern *= own;
            sun_in = open * own;
        #ifdef TABLE_ROOM
            // With the room's light baked, the shade's floor of the key only as far as
            // room_mix.w keeps it; the table's own shadow takes the sun alone, as the bars'.
            pattern = mix(sun_in, mix(1.0 - room.y, 1.0, sun_in), room_mix.w);
        #endif
        } else if (base) {
            pattern *= under_top(p, l);
            sun_in = pattern;
        }
        vis *= pattern;
        // A broad key's shadow is fainter (room.x) for the wood's light, but the key's own
        // image in the polish is hidden wherever the board or a piece hides the key: let
        // through, its sheen showed under the board, which then floated.
        float spec_vis = hidden * sun_in;
        vec3 irr = sh_eval(n) * params.z * mix(1.0, lit, 0.5);
        vec3 r = reflect(-v, nc);
        vec3 rx = dFdx(r);
        vec3 ry = dFdy(r);
        vec3 env = sh_eval(r) * params.z * mix(1.0, lit, 0.5);
    #ifdef TABLE_ROOM
    #ifdef PROPS_LIGHT
        // The grid where the pixel is: its bounce through the bake's open direction, turned as
        // far as the pixel's normal turns from the mesh's (the top's map), times the open part;
        // the windows' sky toward the normal times the windows' share; the wide reflection
        // along r, all in one pass over the 8 strips.
        vec3 vn0 = normalize(v_normal);
        float open_part = length(v_open.xyz);
        vec3 bent = open_part > 1e-4 ? v_open.xyz / open_part : vn0;
        vec3 open_dir = normalize(bent + n - vn0);
        float windows_seen = clamp(v_open.w, 0.0, 1.0);
        // The cloth the hidden rays land on (v_cloth): its open direction times its share of
        // the rays (each weighed by its open part), and its windows' share.
        float cloth_part = length(v_cloth.xyz);
        vec3 cloth_dir = cloth_part > 1e-5 ? v_cloth.xyz / cloth_part : vn0;
        vec3 g_room, g_sky, g_refl, c_room, c_sky;
        grid_light_split(p, open_dir, n, r, cloth_dir, g_room, g_sky, g_refl, c_room, c_sky);
        float over_s = chair ? 0.0 : smoothstep(TABLE_TOP - 0.5, TABLE_TOP, p.y);
        float room_k = mix(room_mix.z, 1.0, over_s);
        // The cloth's own bounce on the hidden rays: the tapestry's mean albedo times the
        // light on the cloth they land on, the room's here toward its open direction; and what
        // it throws on between the cloth's faces, as a series in the albedo times the part hidden.
        vec3 cloth_mean = CHAIR_CLOTH * pow(textureLod(tapestry_map, vec2(0.5), 20.0).rgb, vec3(2.2));
        vec3 cloth_bounce = cloth_mean * (c_room * cloth_part + c_sky * v_cloth.w) / (1.0 - cloth_mean * (1.0 - open_part));
        irr = ((g_room + sh_eval(open_dir) * (params.z * room_mix.y) + room_shade.rgb) * open_part + g_sky * windows_seen + cloth_bounce) * room_k;
        env = (g_refl + sh_eval(r) * (params.z * room_mix.y) + room_shade.rgb) * room_k;
        // The room's screen occlusion only past what the open part and the other terms (the
        // board's foot, the top over the base) already hold: the open part takes the creases'
        // too, and a plain min with them drew the creases near black. The polish's occlusion
        // takes the open part too.
        float screen_ao = ssao_at(p);
        float kept = ssao_kept(screen_ao);
        irr *= ao * min(1.0, kept / max(open_part * ao, 1e-4));
        ao = min(ao * open_part, kept);
    #else
        irr = room_light_at(p.y, n, sh_eval(n) * params.z, chair);
        // The room's screen occlusion where it finds more than the table's own terms (the
        // board's foot, the top over the base) know.
        float screen_ao = ssao_at(p);
        ao = min(ao, ssao_kept(screen_ao));
    #endif
    #endif
    #ifdef PROPS_LIGHT
        vec3 wood = albedo * (diff / PI * light * vis + irr);
    #else
        vec3 wood = albedo * (diff / PI * light * vis + irr * ao);
    #endif

        float nov = max(dot(nc, v), 1e-4);
        float nl = clamp(dot(nc, l), 0.0, 1.0);
        vec3 hv = normalize(v + l);
        float noh = clamp(dot(nc, hv), 0.0, 1.0);
        float voh = clamp(dot(v, hv), 0.0, 1.0);
        vec3 du = dFdx(nc);
        vec3 dv = dFdy(nc);
        float variance = 0.15 * (dot(du, du) + dot(dv, dv));
        // Old varnish is blotchy: thinner here, rougher and duller, thicker there, by a
        // noise polish.z across. The table's rim, which hands wore, duller still, down its edge.
        vec2 bq = p.xz / max(polish.z, 0.1);
        float blot = 0.65 * vnoise(bq) + 0.35 * vnoise(bq * 2.03 + 5.1) - 0.5;
        float rim = chair ? 0.0 : worn.x * (top ? smoothstep(shape.x - worn.y, shape.x - 0.05, from_mid)
                                            : smoothstep(TABLE_TOP - 0.5, TABLE_TOP, p.y));
        float cr = (top ? rough + 0.3 * polish.w * scratch : coat.x + 0.25 * polish.w * rim)
                 * (1.0 + 2.0 * polish.x * blot);
        float strength = seat ? 0.0 : coat.y * clamp(1.0 - 2.0 * polish.y * blot, 0.0, 2.0) * (1.0 - 0.6 * polish.w * rim);
        // The wood's own finish: the polish the docx's coat, at its weight and roughness, worn
        // as the polish is, the wood matt under it (scene.py's finished_wood, the base's
        // specular 0).
        finished = finished && !seat && !tack;
        float worn_rough = rough - a.a;
        if (finished) {
            cr = (top ? wood_finish[3].w + worn_rough + 0.3 * polish.w * scratch : wood_finish[3].w + 0.25 * polish.w * rim) * (1.0 + 2.0 * polish.x * blot);
            strength = wood_finish[3].z * clamp(1.0 - 2.0 * polish.y * blot, 0.0, 2.0) * (1.0 - 0.6 * polish.w * rim);
        }
        vec3 f0 = vec3(0.04);
    #ifdef TABLE_ROOM
        if (tack) {
            cr = 0.34;
            strength = 1.0;
            f0 = vec3(0.76, 0.56, 0.22);
        }
    #endif
        float ar = cr * cr;
        // The mesh's normal turning across the pixel (a bevel, the urn) leaves the polish's view
        // of the room as sharp as the coat (coat_a), the windows in it spread over the pixel's
        // footprint (rx, ry); the wood's relief (the top's, the carving's) widens it as before.
        float coat_a = max(ar, 0.0079);
        ar = sqrt(clamp(ar * ar + min(2.0 * variance + 0.3 * top_var, 0.3), 0.0, 1.0));
        ar = max(ar, 0.0079);
        if (top || carved) {
            coat_a = ar;
            rx = vec3(0.0);
            ry = vec3(0.0);
        }
    #ifdef PROPS_LIGHT
        // The sun's disc, 0.53 degrees across, widens the polish's lobe by half its angular
        // radius (Karis's widening for a disc light).
        float ak = ar + 0.0023;
    #else
        // The key light is a window, not a point: its highlight in the polish is as broad
        // as coat.w's roughness, not the sun's pinpoint.
        float ak = max(ar, coat.w * coat.w);
    #endif
        vec3 spec = d_ggx(noh, ak) * v_smith(nov, nl, ak) * f_schlick(f0, voh) * nl * light * spec_vis;
    #ifdef PROPS_LIGHT
        // The polish reflects its Fresnel share of the sun before it reaches the wood, as a
        // clear coat does: a quarter of a low sun on the top.
        wood -= albedo * (diff / PI * light * vis) * strength * f_schlick(f0, nl);
    #endif
    #ifdef TABLE_ROOM
    #ifdef PROPS_LIGHT
        // The polish sees the light arriving from r's side, as the probes hold it: the room's
        // surfaces' light and the windows', no albedo on it again.
        // The view out by direction on the turned parts, but where the games table's own top
        // hides r's windows (under_top): the box doesn't know it, and the frieze's foot showed a
        // dotted line of them.
        float by_direction = top || carved ? 0.0 : (chair || p.y > TABLE_TOP - 0.01 ? 1.0 : under_top(p, r));
        // The tapestry has no polish (strength 0): its reflection would be thrown away.
        if (!seat) env = props_reflection_with(p, r, env, coat_a, rx, ry, nov, chair, by_direction);
    #else
        // In the room the polish sees the room's surfaces: the light on them toward r by
        // their mean albedo (0.2), as ROOM_FRAG's rough reflections take it.
        env = 0.2 * room_light_at(p.y, r, sh_eval(r) * params.z, chair);
    #endif
    #endif
        // Near the board the polish shows the board's side in place of the room.
        if (top && r.y > 0.0) {
            vec4 side = board_seen(p, r, l, foot);
            env = mix(env, side.rgb * pool.w, side.a);
        }
        float spec_ao = clamp(pow(nov + ao, exp2(-16.0 * ar - 1.0)) - 1.0 + ao, 0.0, 1.0);
        vec3 fc = env_brdf(f0, sqrt(ar), nov) * strength;
        vec3 color = (wood * (1.0 - fc) + spec * strength + env * fc * spec_ao) * params.x;
    #ifdef LINEAR_OUT
        // In the floor's mirror (shaders::MIRROR_PASS): the light itself, as the room's there,
        // before the board's tonemap.
        float peak = max(color.r, max(color.g, color.b));
        result = vec4(peak > 16.0 ? color * (16.0 / peak) : color, 1.0);
    #else
    #ifdef HDR_OUT
        // Into the scenic views' HDR target: the light with tonemap's toe alone taken off,
        // none where Frame's toe.y says 2 (the camera's curve takes it).
        float least = min(color.r, min(color.g, color.b));
        if (toe.y < 1.5) color -= least < 0.04 ? least - 12.5 * least * least : 0.02;
        result = vec4(color, 1.0);
    #else
        color = tonemap(color) * vec3(1.02, 1.0, 0.97);
        result = vec4(to_srgb(color) * (1.0 - screen.z), 1.0);
    #ifdef TABLE_ROOM
    #ifndef NO_SSAO
        if (ssao.y > 0.5 && ssao.y < 2.5) result = vec4(vec3(ssao.y > 1.5 ? ao : screen_ao), 1.0);
    #endif
    #endif
    #endif
    #endif
    }
    """;

let CHEAP_TABLE = "#define CHEAP_TABLE 1\n";
