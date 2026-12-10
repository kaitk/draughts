namespace shaders;

// The room's shell and floor: its materials' pipelines, the window's light map, and the box
// map.

// The room round the table (model3d::surfaces): the floor, the panelling, the wallpaper,
// one mesh, its world position, normal, uv (the floor's u and v in the room, or a piece's
// place in the wall's field), occlusion and material. The room's mesh is built in its own
// frame (u, height, v; surfaces.goose) and turned into the world here.
// The box's map's bake (BOX_MAP_BAKE): a triangle over the map, the room's varyings
// written so ROOM_HEAD's inputs are met (ROOM_FRAG's bake reads gl_FragCoord alone).
let BOX_MAP_VERT = """
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec2 v_uv;
    layout(location = 3) out vec2 v_extra;
    layout(location = 4) out vec3 v_local;
    layout(location = 5) out vec2 v_corner;
    layout(location = 6) flat out vec2 v_box;
    void main() {
        vec2 p = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
        v_world = vec3(0.0); v_normal = vec3(0.0, 1.0, 0.0); v_uv = p; v_extra = vec2(0.0);
        v_local = vec3(0.0); v_corner = vec2(0.0); v_box = vec2(0.0);
        gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
    }
    """;

let ROOM_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 1) in vec3 a_normal;
    layout(location = 2) in vec2 a_uv;
    layout(location = 3) in vec2 a_extra;          // occlusion, material
    layout(location = 4) in vec2 a_corner;         // its place in the corners' map
    layout(location = 5) in vec2 a_box;            // its chart's first and last texel there
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec2 v_uv;
    layout(location = 3) out vec2 v_extra;
    layout(location = 4) out vec3 v_local;
    layout(location = 5) out vec2 v_corner;
    layout(location = 6) flat out vec2 v_box;
    vec3 turned(vec3 a) {
        vec2 xz = room_axes.xy * a.x + room_axes.zw * a.z;
        return vec3(xz.x, a.y, xz.y);
    }
    void main() {
        vec3 pos = turned(a_pos);
        v_world = pos;
        v_normal = turned(a_normal);
        v_uv = a_uv;
        v_extra = a_extra;
        v_local = a_pos;
        v_corner = a_corner;
        v_box = a_box;
        gl_Position = view_proj * vec4(pos, 1.0);
    }
    """;

// ROOM_FRAG's inputs, textures and block, before LIGHT_FN, which reads the tree's map and,
// with SHELL_WINDOWS, the shell's windows and the lace's shadow.
let SHELL_WINDOWS = "#define SHELL_WINDOWS 1\n";
// The window's light map in place of shell_open's work a pixel (render3d::window_map_on,
// LIGHT_FN's shell_open with WINDOW_MAP): the phone's tier's shaders, which light no leaves
// of their own (the map holds them, or none); WINDOW_MAP_LEAVES the others', which light the
// tree's leaves a pixel while they move. Not the lace's group, which reads the lace's mask.
let WINDOW_MAP = "#define WINDOW_MAP 1\n#define WINDOW_MAP_PLACE 1\n";
let WINDOW_MAP_LEAVES = "#define WINDOW_MAP 1\n#define WINDOW_MAP_PLACE 1\n#define WINDOW_MAP_LEAVES 1\n";
// The map's bake (render3d_gpu::window_map_pass): WINDOW_MAP_HEAD, LIGHT_FN with
// SHELL_WINDOWS (the pixel's shell_open's parts), WINDOW_MAP_FRAG.
let WINDOW_MAP_BAKE = "#define WINDOW_MAP_PLACE 1\n";
let WINDOW_MAP_HEAD = """
    layout(location = 0) out vec4 result;
    layout(set = 2, binding = 0) uniform sampler2D tree_map;
    layout(set = 2, binding = 1) uniform sampler2D lace_mask;
    layout(set = 3, binding = 1) uniform Shell { vec4 axes; vec4 tile; vec4 shell; vec4 shell_mids; vec4 shell_niche;
                                                 vec4 shell_glass; vec4 shell_sun; vec4 window_view;
                                                 vec4 shell_case; };
    // x: 1 the tree's light baked in (render3d::window_map_tree).
    layout(set = 3, binding = 2) uniform WindowMapBake { vec4 map_tree; };
    """;
let WINDOW_MAP_FRAG = """
    // The shell's windows' light at q0, a point of the inner face, for a point t0 past it
    // along the key (world units), as shell_open has it but for the niche's outline: x the
    // casements', y that through the lace, z the share the lace stops round its outline, for
    // what it scatters on (lace_shadow's y); summed over the windows.
    vec3 window_map_parts(vec3 q0, float t0, vec3 l, vec2 along, float toward, float metre, float widen) {
        vec3 sum = vec3(0.0);
        float tl = t0 - shell_glass.z / toward;
        float cone = window_view.y > 0.0 && tl > 0.5 ? LACE_CONE * tl / metre : 0.0;
        vec2 slope = vec2(dot(l.xz, along), l.y) * (panes.w / toward);
        for (int i = 0; i < 3; i++) {
            if (float(i) >= shell.x) break;
            float mid = shell_mids[i];
            float through = 1.0;
            for (int k = 0; k < 2; k++) {
                float depth = (k == 0 ? shell_glass.x : shell_glass.y) / toward;
                float tg = t0 + depth;
                if (tg <= 0.0) continue;
                vec3 g = q0 + l * depth;
                vec2 wg = vec2(dot(g.xz, along) - mid, g.y - shell.z) / metre;
                float soft_g = (0.03 + widen * tg) / metre;
                through *= casement(wg, soft_g, slope);
            }
            sum.x += through;
            if (tl > 0.5) {
                vec3 c = q0 - l * (shell_glass.z / toward);
                vec2 wl = vec2(dot(c.xz, along) - mid, c.y - shell.z) / metre;
                float soft_l = (0.03 + widen * tl) / metre + LACE_SOFT * tl / metre;
                vec2 lace = lace_shadow(wl, soft_l, cone > 0.0 ? soft_l + cone : 0.0);
                sum.y += through * lace.x;
                sum.z += lace.y;
            }
        }
        return sum;
    }

    // A texel of the map (shell_open with WINDOW_MAP reads it): r the light past the lace
    // as baked window_map_lace_t past the face, g the casements' at the face, b the tree's
    // at the face (1 none), a the share of the sun the lace stops round its outline (what it
    // scatters on, without the glazing's share), at r's distance.
    void main() {
        vec4 place = window_map_place();
        vec2 uv = gl_FragCoord.xy / WINDOW_MAP_SIZE;
        vec3 l = light_dir.xyz;
        vec2 nw = -axes.zw;
        vec2 along = axes.xy;
        float toward = dot(l.xz, nw);
        if (toward < 0.05) {
            result = vec4(0.0);
            return;
        }
        float metre = shell.w;
        float widen = shell_sun.x > 0.0 ? shell_sun.x : room.z;
        float u = place.x + uv.x * place.z;
        vec3 q0 = vec3(along.x * u + nw.x * shell.y, place.y + uv.y * place.w, along.y * u + nw.y * shell.y);
        float tr = window_map_lace_t(toward);
        float near = min(window_map_parts(q0, 0.0, l, along, toward, metre, widen).x, 1.0);
        vec3 far = window_map_parts(q0, tr, l, along, toward, metre, widen);
        float lit = min(far.y, 1.0);
        float scatter = min(far.z, 1.0);
        float leaves_lit = 1.0;
        if (map_tree.x > 0.5 && tree.x > 0.0) {
            vec2 at_face = tree_light(q0, l, nw, along, toward);
            leaves_lit = at_face.x * at_face.y;
        }
        result = vec4(lit, near, leaves_lit, scatter);
    }
    """;

let ROOM_HEAD = """
    #ifdef MIRROR_CHEAP
    // The floor's cheap mirror world (MIRROR_CHEAP_MAIN): the room's mesh, or with
    // CHEAP_TABLE the table's (TABLE_VERT), and the few textures it reads: the tree's and
    // the lace's maps, the baked light, the corners' shade, and the surfaces' own maps
    // whose last mip gives their mean colour (the panelling's oak, or the table's wood;
    // the paper's mask, the plaster's tone, the sills' stone).
    #ifdef CHEAP_TABLE
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec2 v_uv;
    layout(location = 3) in float v_ao;
    layout(location = 4) in float v_mat;
    #else
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec2 v_uv;
    layout(location = 3) in vec2 v_extra;
    layout(location = 4) in vec3 v_local;
    layout(location = 5) in vec2 v_corner;
    layout(location = 6) flat in vec2 v_box;
    #endif
    layout(location = 0) out vec4 result;
    layout(set = 2, binding = 0) uniform sampler2D tree_map;
    layout(set = 2, binding = 1) uniform sampler2D lace_mask;
    layout(set = 2, binding = 2) uniform sampler2D light_volume;
    layout(set = 2, binding = 3) uniform sampler2D corner_map;
    layout(set = 2, binding = 4) uniform sampler2D own_albedo;
    layout(set = 2, binding = 5) uniform sampler2D paper_mask;
    layout(set = 2, binding = 6) uniform sampler2D plaster_tone;
    layout(set = 2, binding = 7) uniform sampler2D stone_tile;
    #ifdef CHEAP_TABLE
    // TABLE_HEAD's block (render3d::TableBlock) after the room's, its names with t_, as
    // the room's block has some of them (embed_shader takes no array in a named block).
    layout(set = 3, binding = 2) uniform Table { vec4 t_pool; vec4 t_coat; vec4 t_polish; vec4 t_worn; vec4 t_shape; vec4 t_map[4];
                                                 vec4 t_light[12]; vec4 t_mix; vec4 t_shade; vec4 t_ssao; };
    #endif
    #else
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec2 v_uv;
    layout(location = 3) in vec2 v_extra;
    layout(location = 4) in vec3 v_local;
    layout(location = 5) in vec2 v_corner;
    layout(location = 6) flat in vec2 v_box;
    layout(location = 0) out vec4 result;
    // Each group's shader (ROOM_FRAG's ROOM_FLOOR, ROOM_WALLS, ROOM_PAINT, ROOM_SILL,
    // ROOM_METALS, ROOM_GLASS, ROOM_LACE) declares the textures in the order
    // render3d::room_textures binds them: the tree and lace maps for window light, the
    // light maps for opaque surfaces, and any material textures. The screen maps follow
    // unless NO_SSAO leaves them out. The floor's mirror comes last (PLANAR_FLOOR).
    layout(set = 2, binding = 0) uniform sampler2D tree_map;
    #ifdef WINDOW_MAP
    // The window's light map (render3d::window_map_pass) in the lace's place: these groups
    // read the lace only through shell_open, which the map holds.
    layout(set = 2, binding = 1) uniform sampler2D window_map;
    #else
    // The lace's coverage (design/materials/), R8 with its mips.
    layout(set = 2, binding = 1) uniform sampler2D lace_mask;
    #endif
    #ifndef ROOM_WINDOW
    // The room's baked light (model3d::room_light): its probes' atlas, RGBA16F.
    layout(set = 2, binding = 2) uniform sampler2D light_volume;
    // The table's own map (TABLE_MAP_FN).
    layout(set = 2, binding = 3) uniform sampler2DShadow table_depth;
    // The shell's corners' shade (model3d::corner_map), RG8 (g the glazed case's patina), at
    // v_corner, held inside its chart's texels (v_box, each x + y × 4096), as a pixel's middle
    // past a triangle's edge would read another chart.
    layout(set = 2, binding = 4) uniform sampler2D corner_map;
    #endif
    #ifdef ROOM_FLOOR
    // The floor's oak (BAKE_FRAG's mode 4), albedo and roughness, and the normal.
    layout(set = 2, binding = 5) uniform sampler2D floor_albedo;
    layout(set = 2, binding = 6) uniform sampler2D floor_normal;
    // Its slow noises (surfaces::floor_noise): the wear's patchiness, the wax's patches.
    layout(set = 2, binding = 7) uniform sampler2D floor_noise;
    // Its scratches' repeating tile (surfaces::scratch_tile), R8 with its mips.
    layout(set = 2, binding = 8) uniform sampler2D scratch_tile;
    // The rug under the games table (render3d::put_rug): albedo at a 2.2 gamma, a 1.
    layout(set = 2, binding = 9) uniform sampler2D rug_map;
    #if defined(BOX_MAP) && defined(NO_SSAO)
    // The box's map (render3d::box_map), what the sharp reflection meets (room_seen).
    layout(set = 2, binding = 10) uniform sampler2D box_map;
    #endif
    #ifndef NO_SSAO
    layout(set = 2, binding = 10) uniform sampler2D ssao_map;
    #ifdef SUN_VIS
    layout(set = 2, binding = 11) uniform sampler2D sun_vis;
    #else
    layout(set = 2, binding = 11) uniform sampler2DShadow shell_depth;
    #endif
    #endif
    #if defined(PHYSICAL_COAT) && defined(SHARP_BOX) && !defined(NO_SSAO) && !defined(PLANAR_FLOOR)
    // The room's reflection (render3d::refl_pass, task 131): the room from its probe in an
    // octahedral map, a level a roughness, in the room's units.
    #define REFL_MAP 1
    layout(set = 2, binding = 12) uniform sampler2D refl_map;
    #if defined(ROOM_FLOOR) && defined(FLOOR_REFL) && !defined(FLOOR_VIEW_PASS)
    // The view out in the coated floor's wax at a quarter of the picture's size
    // (render3d::floor_view_pass), read bilinear where each pixel is.
    layout(set = 2, binding = 13) uniform sampler2D floor_view_map;
    #elif defined(ROOM_FLOOR)
    // The outside's radiance by direction through the glazing (render3d::outside_map), by
    // azimuth and elevation in model3d::outside_light's grid, in the room's units.
    layout(set = 2, binding = 13) uniform sampler2D outside_map;
    #endif
    #endif
    #ifdef PLANAR_FLOOR
    // The room mirrored in the floor (render3d::planar_pass): its light in the room's units,
    // a the distance from the floor to what it shows along the reflection, with its mips.
    layout(set = 2, binding = 12) uniform sampler2D planar_map;
    #endif
    #endif
    #ifdef ROOM_WALLS
    // The panelling's oak (BAKE_FRAG's mode 5) as the floor's; the wallpaper's mask, the
    // plaster's tone (design/materials/).
    layout(set = 2, binding = 5) uniform sampler2D wall_albedo;
    layout(set = 2, binding = 6) uniform sampler2D wall_normal;
    layout(set = 2, binding = 7) uniform sampler2D paper_mask;
    layout(set = 2, binding = 8) uniform sampler2D plaster_tone;
    #ifndef NO_SSAO
    layout(set = 2, binding = 9) uniform sampler2D ssao_map;
    #ifdef SUN_VIS
    layout(set = 2, binding = 10) uniform sampler2D sun_vis;
    #else
    layout(set = 2, binding = 10) uniform sampler2DShadow shell_depth;
    #endif
    #ifdef PHYSICAL_COAT
    // The room's reflection (render3d::refl_pass), as the floor's: what the wallpaper's print
    // and the panelling's coat see, the lit lace and the sunlit floor in it.
    #define REFL_MAP 1
    layout(set = 2, binding = 11) uniform sampler2D refl_map;
    // The outside's radiance by direction through the glazing (render3d::outside_map), as the
    // floor's: the view out the print and the coat see past the glass (refl_wall).
    #define OUTSIDE_MAP 1
    layout(set = 2, binding = 12) uniform sampler2D outside_map;
    #endif
    #endif
    // The glazed case's mahogany (render3d::bake_case) after the others: its albedo and
    // roughness, and its normal's slopes, the fibres' lean and the cavity.
    #if !defined(NO_SSAO) && defined(PHYSICAL_COAT)
    layout(set = 2, binding = 13) uniform sampler2D case_albedo;
    layout(set = 2, binding = 14) uniform sampler2D case_normal;
    #elif !defined(NO_SSAO)
    layout(set = 2, binding = 11) uniform sampler2D case_albedo;
    layout(set = 2, binding = 12) uniform sampler2D case_normal;
    #else
    layout(set = 2, binding = 9) uniform sampler2D case_albedo;
    layout(set = 2, binding = 10) uniform sampler2D case_normal;
    #endif
    #ifdef NICHE_MAP
    // The niches' linings' light (render3d::niche_map), which refl_wall reads (with PHYSICAL_COAT).
    layout(set = 2, binding = 15) uniform sampler2D niche_map;
    #endif
    #endif
    #ifdef ROOM_PAINT
    // The quiet paint's relief (room_shell::relief_tile): its slopes, the sheen's
    // unevenness, the slopes' spread under a texel.
    layout(set = 2, binding = 5) uniform sampler2D paint_tile;
    #ifndef NO_SSAO
    layout(set = 2, binding = 6) uniform sampler2D ssao_map;
    #ifdef SUN_VIS
    layout(set = 2, binding = 7) uniform sampler2D sun_vis;
    #else
    layout(set = 2, binding = 7) uniform sampler2DShadow shell_depth;
    #endif
    #ifdef PAINT_PHYSICAL
    // The room's reflection and the view out past the glass, as the walls' (refl_wall).
    #define REFL_MAP 1
    layout(set = 2, binding = 8) uniform sampler2D refl_map;
    #define OUTSIDE_MAP 1
    layout(set = 2, binding = 9) uniform sampler2D outside_map;
    #ifdef NICHE_MAP
    // The niches' linings' light from the probe volumes (render3d::niche_map), as the walls'.
    layout(set = 2, binding = 10) uniform sampler2D niche_map;
    #endif
    #endif
    #endif
    #endif
    #ifdef ROOM_SILL
    // The sills' limestone (room_shell::stone_tile): its albedo over the stone's, pores,
    // the polished band's patches, the honed roughness's unevenness.
    layout(set = 2, binding = 5) uniform sampler2D stone_tile;
    #ifndef NO_SSAO
    layout(set = 2, binding = 6) uniform sampler2D ssao_map;
    #ifdef SUN_VIS
    layout(set = 2, binding = 7) uniform sampler2D sun_vis;
    #else
    layout(set = 2, binding = 7) uniform sampler2DShadow shell_depth;
    #endif
    #endif
    #endif
    #ifdef ROOM_METALS
    // The books' spines (model3d::books): tone, gilt or ink, label, wear.
    layout(set = 2, binding = 5) uniform sampler2D book_atlas;
    // The stove's relief (room_shell::stove_relief): its slopes across and up, its height.
    layout(set = 2, binding = 6) uniform sampler2D stove_relief;
    #if defined(BOX_MAP) && defined(NO_SSAO)
    layout(set = 2, binding = 7) uniform sampler2D box_map;
    #endif
    #ifndef NO_SSAO
    layout(set = 2, binding = 7) uniform sampler2D ssao_map;
    #ifdef SUN_VIS
    layout(set = 2, binding = 8) uniform sampler2D sun_vis;
    #else
    layout(set = 2, binding = 8) uniform sampler2DShadow shell_depth;
    #endif
    // The window hardware's antique brass (room_shell::brass_tile): the rank, the pits; not on
    // the phone's tier, which takes its mean.
    layout(set = 2, binding = 9) uniform sampler2D brass_tile;
    #ifdef METAL_PHYSICAL
    // The room's reflection (render3d::refl_pass), the brass's under the physical light.
    #define REFL_MAP 1
    layout(set = 2, binding = 10) uniform sampler2D refl_map;
    #endif
    #endif
    #endif
    #ifdef ROOM_STOVE
    // The stove's relief (room_shell::stove_relief): its slopes across and up, its height.
    layout(set = 2, binding = 5) uniform sampler2D stove_relief;
    #if defined(BOX_MAP) && defined(NO_SSAO)
    layout(set = 2, binding = 6) uniform sampler2D box_map;
    #endif
    #ifndef NO_SSAO
    layout(set = 2, binding = 6) uniform sampler2D ssao_map;
    #ifdef SUN_VIS
    layout(set = 2, binding = 7) uniform sampler2D sun_vis;
    #else
    layout(set = 2, binding = 7) uniform sampler2DShadow shell_depth;
    #endif
    #ifdef BOX_MAP
    layout(set = 2, binding = 8) uniform sampler2D box_map;
    #endif
    #ifdef STOVE_PROBE
    // The room's reflection (render3d::refl_pass), the c. 1890 glaze's under the physical light.
    #define REFL_MAP 1
    layout(set = 2, binding = 8) uniform sampler2D refl_map;
    #endif
    #endif
    #endif
    #ifdef ROOM_GLASS
    // The antique glass's surface tile (model3d's glass_tile): organic film mottle (R),
    // fine dust specks (G), sparse faint age micro-wisps (B), broad age film (A).
    layout(set = 2, binding = 2) uniform sampler2D glass_tile;
    #ifndef NO_SSAO
    layout(set = 2, binding = 3) uniform sampler2D ssao_map;
    #ifdef GLASS_PHYSICAL
    // The room's reflection (render3d::refl_pass), warped by the antique glass's waviness.
    layout(set = 2, binding = 4) uniform sampler2D refl_map;
    #ifdef CASE_GLASS
    // The outside's radiance by direction through the glazing (render3d::outside_map), as the
    // walls': the view out the glazed case's glass sees past the windows' (case_glass_seen).
    layout(set = 2, binding = 5) uniform sampler2D outside_map;
    // The view out by direction as the windows show it, the park's own pictures and sky from the
    // probe in the room's units (render3d::outside_pano), and the glass's look
    // (render3d::case_look_block): case_look x the windows' cylinder rolls' share, y their seating
    // tilt's and bow's, z the inner panes' dust's share of the outer panes', w 1 the view out from
    // outside_pano, 0 from outside_map; case_refl x the two faces' reflection's share of their
    // Fresnel, y its most, z the faint film's share, w the room's reflection's level (lod); the
    // maple's picture from the glass before it (render3d::case_maple), premultiplied:
    // maple_u and maple_v a world point's place on it, maple_at x its plane as the room's v, y
    // its texels a world unit, z 1 where it is drawn; sun_disc the sun's disc the panorama leaves
    // out, as the outside's (x its radius, y its limb's darkening, z its edge's softness), w its
    // light at its middle over its colour in the room's units.
    layout(set = 2, binding = 6) uniform sampler2D outside_pano;
    layout(set = 2, binding = 7) uniform sampler2D case_maple;
    layout(set = 3, binding = 2) uniform CaseLook { vec4 case_look; vec4 case_refl; vec4 maple_u; vec4 maple_v; vec4 maple_at; vec4 sun_disc; };
    #endif
    #endif
    #endif
    #endif
    #ifdef ROOM_LACE
    #ifndef NO_SSAO
    layout(set = 2, binding = 2) uniform sampler2D ssao_map;
    #endif
    #endif
    #endif
    // ssao_map: the room's ambient occlusion at half size (SSAO_FN); pre_place: where each
    // half-size pixel is from the eye (SSAO's PRE_FRAG), for the sun's contact shadows.
    // surfaces::Look and the room's frame. plank: x a plank's width, y its length in
    // widths, z the joint's half width, w the cup (its slope at the edges); planks: x each
    // one's own tone, y the share patched, z its tilt, w the scratches; worn: x the paths'
    // wear, y the walls' darker wax, z the path's reach round the table, w the path's
    // along the room; paper and gold: the wallpaper's ground and gold print (sRGB) and
    // their roughness; axes: u's direction in x and z, then v's; place: x the window's
    // wall's v, y the hall wall's, z the floor's field's size, w the wall's (world
    // units); shade: the light thrown back into the room's shade (rooms::Room.bounce),
    // linear, and w the room's exposure over the board's (rooms::Room.room_exposure);
    // tile: the wall a tile of the wallpaper's mask covers, x, of the plaster's tone, y, of
    // the lace, z (world units); the shell's limewash at its tone's 0 and 1, the ceiling's
    // (its cornice's too) likewise, its paint and
    // the lace's thread (sRGB, and roughness). The shell's windows (room_shell, the room's
    // view; shell.x 0 the game's window, Room.window): shell x how many, y the window wall's
    // inner face's distance from the board along the wall's normal toward the sun, z the
    // floor's y, w a metre (world units); mids: their middles along u; niche: half the
    // niche's width, the sill's height, the springing's, the arch's rise (metres); glass:
    // the glass planes' depths into the wall, the lace's distance out of it (world units), w
    // how much of the sun the lace lets through; stone: the sills' (sRGB, and roughness);
    // ends: the end walls' u, x the stove's, y the far one's, z 1 where the window's light map holds the tree's light, w 1 with the rug (ROOM_FRAG's rug); brass: the curtains' (sRGB at
    // normal incidence, and roughness); lace_light: the window's light behind the lace
    // (linear, exposed as the view out, lifted with the room), w how strongly its thin parts scatter the sun
    // forward; table: x the table's top's radius, y the floor's height (world units), z and
    // w the panelling oak's lightness and saturation (factors, 0 untouched; a tuner's);
    // shell_sun: x how fast the sun's penumbra widens through the shell's windows (0 the
    // pattern's, room.z), y the sun on the room's surfaces over the board's
    // (rooms::Room.shell_sun), z and w the ceiling's lightness and saturation as the oak's;
    // room_baked: x 1 the baked light on, z how much of the harmonics and w of the shade the
    // room keeps beside it (rooms::Room.baked); light_box:
    // the probes' first corner in the room's frame and, w, the step between them (world
    // units); light_grid: how many across, along v, and up (model3d::room_light); room_box:
    // the shell's walls in the room's frame, x the far end's u, y the stove's end's, z the
    // window wall's v, w the hall wall's; room_doors: the hall door's middle along u and half
    // width, the salon door's along v and half width (with their architraves); room_heights:
    // the ceiling's y, the doors' tops and the wainscot's over the floor and the
    // architrave's width (metres). books: x how much of the books' fade shows (a tuner's, 1 as
    // made), y a step of fade, z the steps of a book's code (books::CODES); book_cases: the
    // bookcases' middles' distance from the hall door's along u, their half width (world
    // units), their top (metres); corners: the corners' and edges' darkening (rooms::Room's,
    // y its reach in world units), baked into corner_map, not read here; ssao: the room's ambient occlusion (SSAO_FN); planar: the
    // floor's mirror (render3d::planar_block): x how strong (0 none, the room's box seen
    // instead), y the tuner's views, z the map's texels a world unit spans at w 1, w its
    // last mip; planar_look: x the boards' own wax, y the blur over the wax's lobe, z and w the matt floor's
    // reflection (render3d::floor_box); contact:
    // the sun's contact shadows (render3d::contact_look); sheen: the sun's broad sheen
    // (render3d::sheen_look); room_sun: the sun's saturation on the room, the panelling oak's
    // share of it, its saturation and share of the sheen (render3d::room_sun); paint_quiet:
    // the quiet paint (surfaces::Look's); paper_detail: the wallpaper close up under
    // PHYSICAL_COAT (render3d::paper_detail, paper_close's); sill: the sills' limestone
    // (surfaces::Look's); lace_back: with lace_shade.w, the light on the lace's window side, its
    // mean over the cloth (render3d::lace_on_vertices), w the sun's share through the cloth to
    // its room side (render3d::lace_self); physical: under the light tuner's
    // --light physical, xyz the probes' light on the lace's room side (render3d::probes_on_lace,
    // with its window side's added; with lace_shade.w its mean over the cloth alone), taken in
    // place of its old fill with lace_shade.z 1, w the stove's glaze's albedo over STOVE_GLAZE's
    // (0 as made; render3d::stove_glaze); window_view: the window view's steps' strengths, 1 as made
    // (render3d::window_view: the lace's sun, its scattered light below, the glass's film,
    // its scratches); shell_case: the casements' layout (render3d::shell_case_of); lace_shade: the lace's room-side fill, x what is left of it where
    // neither the sun nor the sky behind the niche reaches the cloth (1 as made), y how much
    // the folds beside it hide (render3d::lace_shade), w over 0 the lace as model3d's
    // room_light describes it, the share of its thread's light scattered on through
    // (render3d::room_block's described); table_map:
    // the table's own map's rows (TABLE_MAP_FN);
    // book_cover and book_label: books::COVER and books::LABEL (sRGB), the label's table
    // ending in gilt, ink, the page edges plain and sprinkled. wood_oak and wood_floor: the
    // panelling's and the floor's finish under PHYSICAL_COAT (render3d::Wood, the tuner's
    // --woods).
    layout(set = 3, binding = 1) uniform Surfaces {
        vec4 plank;
        vec4 planks;
        vec4 worn;
        vec4 paper;
        vec4 gold;
        vec4 axes;
        vec4 place;
        vec4 shade;
        vec4 tile;
        vec4 plaster_shade;
        vec4 plaster_light;
        vec4 ceiling_shade;
        vec4 ceiling_light;
        vec4 paint;
        vec4 lace_thread;
        vec4 shell;
        vec4 shell_mids;
        vec4 shell_niche;
        vec4 shell_glass;
        vec4 stone;
        vec4 shell_ends;
        vec4 brass;
        vec4 lace_light;
        vec4 table;
        vec4 shell_sun;
        vec4 room_baked;
        vec4 light_box;
        vec4 light_grid;
        vec4 room_box;
        vec4 room_doors;
        vec4 room_heights;
        vec4 books;
        vec4 book_cases;
        vec4 corners;
        vec4 ssao;
        vec4 planar;
        vec4 planar_look;
        vec4 contact;
        vec4 sheen;
        vec4 room_sun;
        vec4 paint_quiet;
        vec4 paper_detail;
        vec4 sill;
        vec4 lace_back;
        vec4 physical;
        vec4 window_view;
        vec4 shell_case;
        vec4 lace_shade;
        vec4 table_map[4];
        vec4 book_cover[32];
        vec4 book_label[8];
        vec4 wood_oak[5];
        vec4 wood_floor[5];
        vec4 window_metal;
        vec4 env_pano[3];
        vec4 refl;
        vec4 stove;
        vec4 suite_map[3];
        vec4 shell_map[4];
    };
    """;

// The room lit as the table is (TABLE_FRAG's light, its functions repeated here): the
// window's key with its pattern and the trees' dapple, the table's shadow, the room's
// harmonics, a GGX highlight in the wax. The floor is laid here: a herringbone of
// planks, each its own place in the floor's field (a strip, a place along it, mirrored
// either way), its own tone, a few patched, each a little tilted and cupped so the
// window's highlight breaks plank by plank, the joints dark with wax and fading to
// their share of the floor far off, worn lighter and duller on the paths round the
// table and along the room, darker and waxier along the walls, finely scratched.
let ROOM_FRAG = """
    // The light out (exposed, linear), a its coverage: tonemapped and graded into sRGB and
    // dimmed with the board, for today's 8-bit targets; with LINEAR_OUT the light itself, its
    // peak held to MIRROR_PEAK (TONE_FN's mirror_light), as the floor's mirror keeps it; with
    // HDR_OUT the light with the toe alone taken off (room_toe).
    vec4 room_out(vec3 c, float a) {
    #ifdef LINEAR_OUT
        return vec4(mirror_light(c) * a, a);
    #else
    #ifdef HDR_OUT
        return vec4(room_toe(c) * a, a);
    #else
        return vec4(to_srgb(tonemap(c) * vec3(1.02, 1.0, 0.97)) * a * (1.0 - screen.z), a);
    #endif
    #endif
    }

    // mesh.goose's and surfaces.goose's (test/model3d/geometry checks them).
    const float TABLE_TOP = -0.703;
    const float TABLE_Z = -4.5;
    const float FLOOR_STRIPS = 20.0;
    const float FLOOR_NOISE_SIDE = 1024.0;
    const float SCRATCH_TILE = 48.0;
    // The rug (tools/materials/rug.py's HALF and its picture's size, metres): its pile's half
    // length along the window wall and half width, the picture's size (the pile alone), its
    // middle this far into the room from the table's, and its thickness.
    const vec2 RUG_HALF = vec2(1.5, 1.0);
    const vec2 RUG_TEX = vec2(3.0, 2.0);
    const float RUG_IN = 0.1;
    const float RUG_THICK = 0.008;
    // The glazed bookcase's walnut (room_shell's GLAZED_OWN and GLAZED_VENEER bands, task
    // 139): its mean linear albedo, chocolate with a restrained red, as the close-up's case.
    const vec3 WALNUT = vec3(0.071, 0.025, 0.0098);
    // The new walnut's colour before its lines and pores (walnut_new), so its mean is WALNUT's.
    const vec3 WALNUT_NEW = vec3(0.0815, 0.0287, 0.01124);
    // The mahogany's (render3d::glazed_wood 2): its atlas's mean, for the cheap passes.
    const vec3 MAHOGANY = vec3(0.075, 0.024, 0.012);
    // The stove's glaze (room_shell's stove.goose): the body's colour under its clear coat
    // and the lime grout's (sRGB), a tile (metres; the mesh scales each face's uv to its
    // whole tiles), a tile's tilt at most (its tangent, 1.2°), its cushion's turn at its
    // edges (0.6°), how far in from a joint it rolls over, the coat's roughness on the
    // tiles and on the relief, the least spread of its sharp reflection (room_seen_parts);
    // with stove.x 1 the glaze before 2026-12-05 (room_shell::stove_glaze_old): option A's
    // colour, no cushion, a 10 mm roll, roughness 0.08, the least spread 0.01, no crazing.
    const vec3 STOVE_GLAZE = vec3(0.739, 0.835, 0.756);
    const vec3 STOVE_GLAZE_OLD = vec3(0.804, 0.835, 0.745);
    // With stove.x 2 a c. 1890 hand-dipped tin glaze (room_shell::stove_glaze_cream): warm
    // cream-white, its coat as rough as such a glaze on the tiles and the relief, the old 10 mm
    // roll, and a broad undulation of its thickness, slopes up to STOVE_WAVE_TILT over
    // STOVE_WAVE metres, so the windows' images soften across a tile.
    const vec3 STOVE_GLAZE_CREAM = vec3(0.855, 0.835, 0.770);
    const float STOVE_CREAM_ROUGH = 0.12;
    const float STOVE_CREAM_RELIEF_ROUGH = 0.16;
    const float STOVE_WAVE = 0.07;
    const float STOVE_WAVE_TILT = 0.02;
    const vec3 STOVE_GROUT = vec3(0.659, 0.651, 0.596);
    const vec2 STOVE_TILE = vec2(0.24, 0.245);
    const float STOVE_TILT = 0.021;
    const float STOVE_CUSHION = 0.0105;
    const float STOVE_ROLL = 0.008;
    const float STOVE_ROUGH = 0.035;
    const float STOVE_RELIEF_ROUGH = 0.06;
    const float STOVE_LEAST = 0.003;
    // The stove's ornament atlas (room_shell's stove_relief.goose), RELIEF_COLS by
    // RELIEF_ROWS: its cells (texels: x, y, w, h, the top row first; the crest's two layers'
    // a half each, from the middle out) and their slopes' full scale; the bands'
    // width in metres between their tiles' joints (frieze, spray, leaves). In its first
    // HANDLE_COLS * 2 columns from row HANDLE_ROW0 the doors' handle's relief (room_shell's
    // door_handle.goose): its two blocks side by side, the upper half's from HANDLE_TOP down
    // and the lower's from HANDLE_SPLIT, HANDLE_BLOCK_ROWS rows over HANDLE_SPAN mm,
    // HANDLE_HALF_X either side; its vertices' uv x and y (mm) past HANDLE_UV0; its slopes'
    // full scale and its height's (mm), and how much its height rubs the brass.
    const float RELIEF_COLS = 1024.0;
    const float RELIEF_ROWS = 1280.0;
    const vec4 CELL_FRIEZE = vec4(0.0, 0.0, 1024.0, 448.0);
    const vec4 CELL_SPRAY = vec4(256.0, 448.0, 512.0, 448.0);
    const vec4 CELL_EGG_LARGE = vec4(768.0, 448.0, 256.0, 256.0);
    const vec4 CELL_EGG_SMALL = vec4(768.0, 704.0, 128.0, 128.0);
    const vec4 CELL_EGGS = vec4(896.0, 704.0, 128.0, 128.0);
    const vec4 CELL_LEAF = vec4(256.0, 896.0, 512.0, 128.0);
    const vec4 CELL_CREST = vec4(0.0, 1024.0, 512.0, 256.0);
    const vec4 CELL_LIP = vec4(512.0, 1024.0, 512.0, 256.0);
    // The glaze's crazing (tools/materials/stove_ornament.py's crazing_cell): its periodic
    // core in the atlas (wrapped 8 texels round), metres a texel, and the distance at 1
    // (its distances signed about 128, a byte's half).
    const vec4 CELL_CRAZE = vec4(776.0, 840.0, 240.0, 176.0);
    const float CRAZE_TEXEL = 0.0008;
    const float CRAZE_FAR = 0.002;
    const float STOVE_SLOPE = 2.5;
    const float HANDLE_ROW0 = 512.0;
    const float HANDLE_COLS = 128.0;
    const float HANDLE_UV0 = 1000.0;
    const float HANDLE_HALF_X = 19.5;
    const float HANDLE_TOP = 127.0;
    const float HANDLE_SPLIT = 2.0;
    const float HANDLE_SPAN = 129.0;
    const float HANDLE_BLOCK_ROWS = 512.0;
    const float HANDLE_SLOPE = 2.0;
    const float HANDLE_RUB = 0.8;
    // How much of the map's light a hardware ray keeps that meets its own wall close by
    // (hardware_seen): the rest the hardware's own parts and their shade, as Cycles has them.
    const float HARDWARE_WALL_SHADE = 0.5;
    // The table's base (mesh::table_base): its column's mean radius, and a leg's curve
    // from its root over the knee to the scroll's foot, out from the axis and up from the
    // floor (world units, mesh::LEG's and SCROLL_MID's), its half thickness.
    const float COLUMN_R = 2.6;
    const vec2 LEG0 = vec2(2.44, 5.36);
    const vec2 LEG1 = vec2(5.18, 4.45);
    const vec2 LEG2 = vec2(7.86, 2.13);
    const vec2 LEG3 = vec2(10.0, 0.7);
    const float LEG_HALF = 0.8;
    // The chairs at the table (mesh::CHAIRS): each seat's middle (x, z) and its turn's sine
    // and cosine; a foot's place from it across and forward (world units, chairs.goose's
    // legs' and back's feet), front and back, and the sphere at its foot that hides the sky.
    // The windows' hardware (room_shell's box window): a dark bronze, its colour at normal
    // incidence (sRGB) and roughness (the second of build/notes/box-window/hardware.html's three).
    const vec4 WINDOW_BRASS = vec4(0.34, 0.25, 0.17, 0.5);
    // How much of the panes beside it the hardware's reflection sees (niche_seen): window_metal.w.
    // Task 129's antique brass (window_metal.x 1 to 5, room_shell::window_metal): one aged yellow
    // brass in three states, bare (C260's f0), a light tarnish and dark deposits, their
    // metalness and roughness; which covers a point is a threshold on the brass tile's rank
    // (room_shell::brass_tile), soft over BRASS_EDGE. A level sets the share bare and the share
    // deposit, a gain on the tarnish and deposits (on the bare metal to BRASS_BARE_POWER), the
    // tarnish's tint, and the mean colour the colour's mottling is pulled toward
    // (tools/blender/brass_tile.py --levels; level 5 has bronze B's mean). The rank is sunk by
    // BRASS_SINK on all the hardware, as Cycles rendered every level the user judged (about
    // half of it deposit, the bare metal only where rubbed, BRASS_RUB times the wear squared);
    // BRASS_FAR and BRASS_FAR_SURFACE are the sunk material's mean colour, roughness and
    // metalness, which the mottling fades to at a distance.
    const vec3 BRASS_BARE = vec3(0.91, 0.778, 0.423);
    const vec3 BRASS_TARNISH = vec3(0.55, 0.34, 0.13);
    const vec3 BRASS_DEPOSIT = vec3(0.10, 0.055, 0.025);
    const vec3 BRASS_ROUGH = vec3(0.28, 0.42, 0.58);
    const vec3 BRASS_METAL = vec3(1.0, 0.9, 0.1);
    const float BRASS_EDGE = 0.25;
    const float BRASS_BARE_POWER = 0.75;
    const vec4 BRASS_COVER[5] = vec4[5](vec4(0.35, 0.15, 1.000, 0.0), vec4(0.28, 0.20, 0.617, 0.0), vec4(0.22, 0.26, 0.389, 0.0), vec4(0.16, 0.32, 0.252, 0.0), vec4(0.10, 0.38, 0.168, 0.0));
    const vec3 BRASS_TINT[5] = vec3[5](vec3(1.000, 1.000, 1.000), vec3(1.085, 0.950, 0.973), vec3(1.169, 0.912, 0.951), vec3(1.238, 0.888, 0.953), vec3(1.292, 0.880, 0.975));
    const vec4 BRASS_MEAN[5] = vec4[5](vec4(0.6022, 0.4460, 0.2147, 0.0), vec4(0.3792, 0.2599, 0.1251, 0.0), vec4(0.2388, 0.1512, 0.0728, 0.0), vec4(0.1503, 0.0878, 0.0423, 0.0), vec4(0.0946, 0.0509, 0.0245, 0.0));
    const float BRASS_SINK = 0.35;
    const float BRASS_RUB = 0.26;
    const vec4 BRASS_FAR[5] = vec4[5](vec4(0.3539, 0.2256, 0.0939, 0.0), vec4(0.2088, 0.1146, 0.0477, 0.0), vec4(0.1256, 0.0601, 0.0252, 0.0), vec4(0.0771, 0.0333, 0.0143, 0.0), vec4(0.0476, 0.0193, 0.0086, 0.0));
    const vec2 BRASS_FAR_SURFACE[5] = vec2[5](vec2(0.491, 0.531), vec2(0.507, 0.469), vec2(0.520, 0.413), vec2(0.530, 0.364), vec2(0.540, 0.316));
    // A level's entries, between the two levels either side of a continuous one: its cover,
    // tint, the mottling's mean colour, the far colour (with the mottling at its slider's
    // `mottle`), and the far roughness and metalness.
    void brass_level(float level, float mottle, out vec4 cover, out vec3 tint, out vec3 mean, out vec3 far, out vec2 surface) {
        float t = clamp(level, 1.0, 5.0) - 1.0;
        int i = int(min(floor(t), 3.0));
        float f = t - float(i);
        cover = mix(BRASS_COVER[i], BRASS_COVER[i + 1], f);
        tint = mix(BRASS_TINT[i], BRASS_TINT[i + 1], f);
        mean = mix(BRASS_MEAN[i].rgb, BRASS_MEAN[i + 1].rgb, f);
        far = mean + mottle * (mix(BRASS_FAR[i].rgb, BRASS_FAR[i + 1].rgb, f) - mean);
        surface = mix(BRASS_FAR_SURFACE[i], BRASS_FAR_SURFACE[i + 1], f);
    }
    const vec4 CHAIR_A = vec4(0.0, -27.884, 0.104528, 0.994522);
    const vec4 CHAIR_B = vec4(1.829, 24.64, -0.241922, -0.970296);
    const vec2 CHAIR_FRONT_FOOT = vec2(6.767, 5.852);
    const vec2 CHAIR_BACK_FOOT = vec2(5.608, -7.010);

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

    // The glazed bookcase's walnut at field place f (world units: x across the grain, y along
    // it, each piece of the case a place of its own, room_shell's piece_map), `own` its
    // band and tone, fp a pixel's span in the field; its substrate's roughness out. Growth
    // rings round a pith axis per board: the frame's boards cut far from the pith, so their
    // rings run as fine lines near straight, drifting and wavering a little along the board;
    // the veneer's leaves (the doors' fields, the drawers' fronts) near it, their middle on a
    // multiple of room_shell::LEAF_PERIOD (its veneer_map), so their rings rise in quiet
    // cathedrals. Over them long soft streaks, dark pores along the grain, and each board's
    // tone and redness; all low in contrast (the close-up's fine, barely there grain), the
    // rings and pores fading to their mean where a pixel spans them.
    vec3 walnut(vec2 f, float own, float fp, out float rough) {
        float m = shell.w;
        vec2 q = f / m;
        bool figured = own > 0.9115;
        float tone = clamp((own - (figured ? 0.912 : 0.901)) / 0.010, 0.0, 1.0);
        float board = floor(f.x / 8.0);
        float h1 = h12(vec2(board, 3.7));
        float h2 = h12(vec2(board, 9.1));
        float h3 = h12(vec2(board, 17.3));
        float x;
        float depth;
        if (figured) {
            float leaf = floor((f.x + 16.0) / 32.0);
            x = (mod(f.x + 16.0, 32.0) - 16.0) / m;
            // Rising and falling over about half a metre, so each field holds an arch or two.
            float ph = 6.28 * h12(vec2(leaf, 2.3));
            depth = 0.012 + 0.008 * h12(vec2(leaf, 5.1)) + 0.03 * (0.5 + 0.5 * sin(q.y * 11.0 + ph)) + 0.008 * sin(q.y * 23.0 + 2.0 * ph);
        } else {
            x = (fract(f.x / 8.0) - 0.5) * 8.0 / m + (0.12 + 0.25 * h1) * (h2 < 0.5 ? -1.0 : 1.0);
            depth = 0.2 + 0.3 * h3 + 0.02 * q.y;
        }
        float r = sqrt(x * x + depth * depth) + 0.003 * (vnoise(vec2(q.x * 18.0, q.y * 3.0) + board) - 0.5)
                + 0.0012 * (vnoise(vec2(q.x * 60.0, q.y * 6.0) + 7.0 * h1) - 0.5)
                + 0.0006 * sin(q.y * 9.0 + 13.0 * h2);
        float w = (0.0028 + 0.0016 * h2) * (0.8 + 0.4 * vnoise(vec2(r * 220.0, board)));
        float t = fract(r / w);
        float late = smoothstep(0.6, 0.9, t) * (1.0 - smoothstep(0.92, 1.0, t));
        float across = fp / m;
        late = mix(0.24, late, 1.0 - smoothstep(0.25, 0.6, across / w));
        float pore = smoothstep(0.74, 0.92, vnoise(vec2(q.x * 900.0, q.y * 40.0) + 31.0 * h3));
        pore = mix(0.06, pore, 1.0 - smoothstep(0.3, 0.8, across * 900.0));
        float streak = vnoise(vec2(q.x * 32.0 + 7.0 * board, q.y * 1.2));
        float mottle = vnoise(q * 7.0 + 3.0 * h1);
        float v = 1.0 + 0.5 * (streak - 0.5) + 0.22 * (mottle - 0.5) + 0.34 * (h3 - 0.5) + 0.2 * (tone - 0.5);
        float lines = 1.0 - (figured ? 0.32 : 0.3) * late - 0.35 * pore;
        vec3 a = WALNUT * v * lines;
        a.r *= 1.0 + 0.12 * (h1 - 0.5);
        rough = 0.42 + 0.06 * pore;
        return a;
    }

    // The glazed case's normal at a point of its face ng: where its mouldings turn faster than
    // about a quarter radian a pixel (the flutes, the beads, the stiles' arrises, a cove from
    // across the room), faded toward the face they stand on, the case's front where they face
    // it at all, else its side or top. A pixel holds several of their facets then, but its
    // middle meets one, and each lit or caught the windows on its own: bright dashes along
    // them, crawling as the eye moved.
    vec3 walnut_normal(vec3 ng) {
        vec3 gx = dFdx(ng);
        vec3 gy = dFdy(ng);
        float turn = sqrt(dot(gx, gx) + dot(gy, gy));
        vec3 front = vec3(-axes.x, 0.0, -axes.y);
        vec3 side = vec3(-axes.z, 0.0, -axes.w);
        float b = dot(ng, side);
        vec3 face = dot(ng, front) > 0.3 ? front : (abs(b) > abs(ng.y) ? side * sign(b) : vec3(0.0, sign(ng.y), 0.0));
        return normalize(mix(ng, face, 0.7 * smoothstep(0.25, 1.0, turn)));
    }

    // A periodic band from a to a + d of each unit of t, box-filtered over hw either side:
    // exact, so it fades to its share d as the pixel spans more of t.
    float band_cover(float t, float a, float d, float hw) {
        vec2 x = vec2(t - hw, t + hw);
        vec2 c = floor(x) * d + clamp(fract(x) - a, 0.0, d);
        return (c.y - c.x) / (2.0 * hw);
    }

    // The new walnut (render3d::glazed_wood 1, the tuner's --glazed-wood new): a European walnut
    // of about 1900 under French polish, after the close-up and the room's oak. As `walnut`, at
    // field place f with its band and tone in `own`, its substrate's roughness out; filtered by
    // the pixel's span of each term (fwidth, the piece's own branch, so its quads agree), not
    // by the field's span, so what a pixel can still hold stays: the frame's fine straight
    // rings, nearer quarter-sawn; on the fields and the drawers' fronts crown-cut leaves
    // book-matched about their middle, their rings in nested arches, every few rings a darker
    // or paler run of years that still shows across the room. Over them pores in fine dashes
    // along the grain, long streaks of the heartwood's colour (warmer in the light ones,
    // greyer in the dark), a few dark mineral streaks, each board's tone.
    vec3 walnut_new(vec2 f, float own, out float rough) {
        float m = shell.w;
        vec2 q = f / m;
        bool figured = own > 0.9115;
        float tone = clamp((own - (figured ? 0.912 : 0.901)) / 0.010, 0.0, 1.0);
        float board = floor(f.x / 8.0);
        float x;
        float depth;
        // The noise's place across: a leaf's mirrored about its middle, so the figure
        // book-matches.
        float across = q.x;
        if (figured) {
            float leaf = floor((f.x + 16.0) / 32.0);
            board = 2.0 * leaf;
            x = (mod(f.x + 16.0, 32.0) - 16.0) / m;
            across = sqrt(x * x + 1e-4) + 0.37 * leaf;
            float ph = h12(vec2(leaf, 2.3));
            // The cut's depth under the pith: the log lay a little tilted to the knife, so it
            // grows up the leaf (turning back every metre and a half), and the rings it meets
            // rise in arches.
            depth = 0.04 + 0.06 * h12(vec2(leaf, 5.1)) + 0.09 * (1.0 + sin(q.y * 2.1 + 6.28 * ph)) + 0.004 * sin(q.y * 9.0 + 2.0 * ph);
        }
        float h1 = h12(vec2(board, 3.7));
        float h2 = h12(vec2(board, 9.1));
        float h3 = h12(vec2(board, 17.3));
        if (!figured) {
            x = (fract(f.x / 8.0) - 0.5) * 8.0 / m + (0.2 + 0.2 * h1) * (h2 < 0.5 ? -1.0 : 1.0);
            depth = 0.06 + 0.12 * h3 + 0.012 * q.y;
        }
        vec2 nq = vec2(across, q.y);
        // The rings: a ring's width 2.2 to 3.4 mm, wider and narrower runs of years, the
        // lines wandering a little along the board.
        float r = sqrt(x * x + depth * depth) + 0.005 * (vnoise(vec2(nq.x * 14.0, nq.y * 2.5) + 5.0 * h1) - 0.5)
                + 0.0007 * (vnoise(vec2(nq.x * 50.0, nq.y * 7.0) + 11.0 * h2) - 0.5);
        float w = 0.0022 + 0.0012 * h2;
        float t = r / w + 2.6 * vnoise(vec2(r / (4.0 * w), 13.0 * h3));
        float fw = max(fwidth(t), 1e-4);
        // The late wood a band of each ring, its strength the ring's own.
        float late = band_cover(t, 0.55, 0.3, max(0.5 * fw, 0.12));
        float amp = mix(0.55 + 0.9 * h12(vec2(floor(t), board + 0.5)), 1.0, smoothstep(0.3, 1.0, fw));
        // A run of years every five or so rings, darker or paler.
        float years = mix(smoothstep(0.2, 0.8, vnoise(vec2(t / 5.0, 7.3 * h1 + board))), 0.5, smoothstep(0.4, 1.5, fw / 5.0));
        // The pores: dashes 0.2 mm across and a few long, more just after a late band.
        vec2 pc = vec2(nq.x / 0.0007, nq.y / 0.005);
        float pore = smoothstep(0.68, 0.88, vnoise(pc + 31.0 * h3)) * (0.6 + 0.8 * (1.0 - smoothstep(0.2, 0.5, fract(t + 0.15))));
        pore = mix(0.12, pore, 1.0 - smoothstep(0.35, 0.9, fwidth(pc.x)));
        // The heartwood's streaks: broad and fine, and the dark mineral ones.
        float sx = nq.x * 40.0 + 7.0 * h1;
        float streak = vnoise(vec2(sx, nq.y * 1.4));
        float fine = mix(vnoise(vec2(nq.x * 130.0 + 3.0 * h2, nq.y * 3.0)), 0.5, smoothstep(0.3, 0.8, fwidth(nq.x * 130.0)));
        float dark = smoothstep(0.6, 0.85, vnoise(vec2(nq.x * 60.0 + 19.0 * h3, nq.y * 0.7)));
        dark = mix(dark, 0.1, smoothstep(0.3, 0.8, fwidth(nq.x * 60.0)));
        float mottle = vnoise(q * 6.0 + 3.0 * h1);
        float v = 1.0 + 0.36 * (streak - 0.5) + 0.24 * (fine - 0.5) + 0.2 * (mottle - 0.5) + 0.22 * (h3 - 0.5) + 0.16 * (tone - 0.5)
                + 0.36 * (years - 0.5) - 0.35 * dark;
        float lines = 1.0 - (figured ? 0.28 : 0.2) * amp * late - 0.36 * pore;
        float warm = 0.6 * (streak - 0.5) + 0.4 * (h1 - 0.5) - 0.5 * dark;
        vec3 a = WALNUT_NEW * v * lines * vec3(1.0 + 0.14 * warm, 1.0, 1.0 - 0.18 * warm);
        rough = 0.4 + 0.08 * pore;
        return a;
    }

    // How much of a line `half_w` either side of 0 a pixel `fp` wide at distance d covers
    // (a box filter): far off a joint or a scratch fades to its share of the floor.
    float line_cover(float d, float half_w, float fp) {
        return clamp((min(d + 0.5 * fp, half_w) - max(d - 0.5 * fp, -half_w)) / max(fp, 1e-5), 0.0, 1.0);
    }

    // How far p is from the segment a to b (2D).
    float to_segment(vec2 p, vec2 a, vec2 b) {
        vec2 ab = b - a;
        float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
        return length(p - a - ab * h);
    }

    // The table keeping the key off p: its top a disc at TABLE_TOP (table.x across), its
    // column under it, and its four legs each three pieces cast along the light, each
    // edge softer the farther it was cast from.
    float table_shade(vec3 p, vec3 l) {
        if (p.y > TABLE_TOP - 0.5) return 1.0;
        vec2 mid = vec2(0.0, TABLE_Z);
        float ly = max(l.y, 0.05);
        float t = (TABLE_TOP - 0.5 - p.y) / ly;
        vec2 q = p.xz + l.xz * t;
        float w = 0.1 + 2.0 * room.z * t;
        float lit = smoothstep(-w, w, length(q - mid) - table.x);
        vec2 a = p.xz - mid;
        vec2 ba = q - p.xz;
        float h = clamp(-dot(a, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float wc = 0.2 + 2.0 * room.z * h * t;
        lit = min(lit, smoothstep(-wc, wc, length(a + ba * h) - COLUMN_R));
        // The legs, low: only on what is lower than their knees, near enough.
        float above = p.y - table.y;
        if (above > LEG0.y || length(a) > 12.0 + (LEG0.y - above) / ly) return lit;
        vec2 run = l.xz / ly;
        for (int k = 0; k < 4; k++) {
            float ang = 3.14159265 * (0.25 + 0.5 * float(k));
            vec2 dir = vec2(cos(ang), sin(ang));
            vec2 p0 = dir * LEG0.x - run * max(LEG0.y - above, 0.0);
            vec2 p1 = dir * LEG1.x - run * max(LEG1.y - above, 0.0);
            vec2 p2 = dir * LEG2.x - run * max(LEG2.y - above, 0.0);
            vec2 p3 = dir * LEG3.x - run * max(LEG3.y - above, 0.0);
            float d = min(min(to_segment(a, p0, p1), to_segment(a, p1, p2)), to_segment(a, p2, p3));
            float wl = 0.08 + room.z * (LEG0.y - above) / ly;
            lit = min(lit, smoothstep(-wl, wl, d - LEG_HALF));
        }
        return lit;
    }

    // A plank's edge rounded down into a joint: its height h(y) = -sw k (1 - |y| / sw)² / 2 within
    // sw of the joint (y from the joint, world units), so its slope is k at the joint and 0 at sw.
    // x: the slope toward +y the normal tilts by, averaged over the pixel's footprint [y - e,
    // y + e] (the height's difference over 2e); y: the slope's variance left unresolved there.
    float joint_height(float y, float sw, float k) {
        float r = max(1.0 - abs(y) / sw, 0.0);
        return -0.5 * sw * k * r * r;
    }
    vec2 joint_slope(float y, float sw, float k, float e) {
        e = max(e, 1e-5);
        float mean = -(joint_height(y + e, sw, k) - joint_height(y - e, sw, k)) / (2.0 * e);
        float near = 1.0 - smoothstep(sw, sw + 2.0 * e, abs(y));
        float sq = k * k * min(sw / (3.0 * e), 1.0 / 3.0) * near;
        return vec2(mean, max(sq - mean * mean, 0.0));
    }

    // The herringbone's plank at f (the floor's u and v in plank widths), its rows along
    // u. In a frame turned 45°, planks n widths long lie across, [k, k + n] × [k, k + 1],
    // and up, [k, k + 1] × [k + 1, k + 1 + n], repeated by (n, -n): b is the repeat. id:
    // k and b; up 1 for the planks up; along and across in plank widths.
    struct Plank { vec2 id; float up; float along; float across; };
    Plank plank_at(vec2 f) {
        float n = plank.y;
        vec2 a = vec2(f.x - f.y, f.x + f.y) * 0.70710678;
        float b0 = floor((a.x - a.y) / (2.0 * n));
        Plank pk;
        pk.id = vec2(0.0);
        pk.up = 0.0;
        pk.along = 0.0;
        pk.across = 0.5;
        for (int j = 0; j < 2; j++) {
            float b = b0 + float(j);
            vec2 q = a - b * vec2(n, -n);
            float k = floor(q.y);
            if (q.x >= k && q.x < k + n) {
                pk.id = vec2(k, b);
                pk.along = q.x - k;
                pk.across = q.y - k;
                return pk;
            }
            k = floor(q.x);
            if (q.y >= k + 1.0 && q.y < k + 1.0 + n) {
                pk.id = vec2(k, b);
                pk.up = 1.0;
                pk.along = q.y - k - 1.0;
                pk.across = q.x - k;
                return pk;
            }
        }
        return pk;
    }

    #ifndef ROOM_WINDOW
    // One probe's texel of the baked light: colour c's block, the height's slice k, at g
    // (the grid's x and along v).
    vec4 probe_at(float c, float k, vec2 g) {
        vec2 size = vec2(textureSize(light_volume, 0));    // the probe volumes' rows after the grid's, if any
        return textureLod(light_volume, vec2(k * light_grid.x + g.x + 0.5, c * light_grid.y + g.y + 0.5) / size, 0.0);
    }

    // The room's baked light (model3d::room_light) at lp, in the room's frame, for the
    // normal n (the world's), over pi: the probes round lp, half a step out along n so a
    // wall reads the room's side of itself, the layers above and below mixed by hand, each
    // colour a constant and a direction.
    // A face square to an axis (ng, the geometric normal, the world's; 0 none) reads its own
    // probe layer: along that axis a lookup within a quarter step of a layer takes the layer,
    // the rest of the step spread over the half beyond, so a panel standing a few centimetres
    // out of its wall doesn't take the next layer in, about twice as bright (task 122). Not in
    // the windows' niches, behind the window wall's face 1.5 steps in from the grid's first
    // row, whose faces read the niche's probes beside the walled ones.
    vec3 on_layer(vec3 g, vec3 ng) {
        if (g.z < 1.5) return g;
        vec3 a = abs(vec3(dot(ng.xz, axes.xy), ng.y, dot(ng.xz, axes.zw)));
        vec3 k = floor(g + 0.5);
        vec3 d = g - k;
        vec3 s = k + sign(d) * max(abs(d) - 0.25, 0.0) * 2.0;
        return mix(g, s, step(vec3(0.9), a));
    }
    // Non-linear L1 SH irradiance (Geomerics, Hazel GDC 2015): guaranteed non-negative so a
    // strong warm bounce on one side can't ring red below zero and turn shaded faces cyan.
    // room_light stores L0 = 0.25·w and L1 = 0.5·w·d, so |L1| / (2·L0) lies in [0, 1].
    float sh_l1(vec4 c, vec3 n) {
        float r0 = c.x;
        if (r0 <= 1e-6) return 0.0;
        float l1 = length(c.yzw);
        if (l1 <= 1e-6) return r0;
        float r = min(l1 / (2.0 * r0), 1.0);
        float q = 0.5 * (1.0 + dot(c.yzw, n) / l1);
        float p = 1.0 + 2.0 * r;
        float a = (1.0 - r) / (1.0 + r);
        float qp = q > 0.0 ? pow(q, p) : 0.0;
        return r0 * (a + (1.0 - a) * (p + 1.0) * qp);
    }
    #ifndef PROBE_VOLUMES
    vec3 baked_light(vec3 lp, vec3 n, vec3 ng) {
        vec3 ln = vec3(dot(n.xz, axes.xy), n.y, dot(n.xz, axes.zw));
        vec3 hi = vec3(light_grid.x, light_grid.z, light_grid.y) - 1.0;
        vec3 g = clamp(on_layer((lp + ln * (0.5 * light_box.w) - light_box.xyz) / light_box.w, ng), vec3(0.0), hi);
        float k0 = floor(g.y);
        float k1 = min(k0 + 1.0, hi.y);
        float kf = g.y - k0;
        vec4 r = mix(probe_at(0.0, k0, g.xz), probe_at(0.0, k1, g.xz), kf);
        vec4 gr = mix(probe_at(1.0, k0, g.xz), probe_at(1.0, k1, g.xz), kf);
        vec4 b = mix(probe_at(2.0, k0, g.xz), probe_at(2.0, k1, g.xz), kf);
        return vec3(sh_l1(r, ln), sh_l1(gr, ln), sh_l1(b, ln));
    }
    #else
    // With the probe volumes (model3d::room_light's Volume, render3d::volume_table): the atlas
    // has their rows after the grid's, so its size is its own. A block's probes at g (a block
    // at `at`: its first column and row, its probes across and along z), mixed between the
    // slices k0 and k1 by kf; the three colours' constant and direction, as baked_light's.
    vec3 block_light(vec4 at, vec3 g, float k0, float k1, float kf, vec3 ln) {
        vec2 size = vec2(textureSize(light_volume, 0));
        vec2 a = vec2(at.x + g.x + 0.5, at.y + g.z + 0.5);
        vec2 s0 = vec2(k0 * at.z, 0.0);
        vec2 s1 = vec2(k1 * at.z, 0.0);
        vec2 c1 = vec2(0.0, at.w);
        vec2 c2 = vec2(0.0, 2.0 * at.w);
        vec4 r = mix(textureLod(light_volume, (a + s0) / size, 0.0), textureLod(light_volume, (a + s1) / size, 0.0), kf);
        vec4 gr = mix(textureLod(light_volume, (a + s0 + c1) / size, 0.0), textureLod(light_volume, (a + s1 + c1) / size, 0.0), kf);
        vec4 b = mix(textureLod(light_volume, (a + s0 + c2) / size, 0.0), textureLod(light_volume, (a + s1 + c2) / size, 0.0), kf);
        return vec3(sh_l1(r, ln), sh_l1(gr, ln), sh_l1(b, ln));
    }
    vec3 baked_light(vec3 lp, vec3 n, vec3 ng) {
        vec3 ln = vec3(dot(n.xz, axes.xy), n.y, dot(n.xz, axes.zw));
        vec3 hi = vec3(light_grid.x, light_grid.z, light_grid.y) - 1.0;
        vec3 g = clamp(on_layer((lp + ln * (0.5 * light_box.w) - light_box.xyz) / light_box.w, ng), vec3(0.0), hi);
        float k0 = floor(g.y);
        vec3 baked = block_light(vec4(0.0, 0.0, light_grid.x, light_grid.y), g, k0, min(k0 + 1.0, hi.y), g.y - k0, ln);
        // Each volume whose box holds lp takes over from what is before it in the table by
        // how far in lp lies (its fade; 2 mm slack for the table's half floats, tight enough
        // to stay behind the recessed upper window's room face 5 mm in front of the glass).
        int row = int(3.0 * light_grid.y);
        for (int v = 0; v < int(light_grid.w); v++) {
            vec4 low = texelFetch(light_volume, ivec2(3 * v, row), 0);
            vec4 extent = texelFetch(light_volume, ivec2(3 * v + 1, row), 0);
            vec3 q = lp - low.xyz;
            vec3 inside = min(q, extent.xyz - q);
            float d = min(inside.x, min(inside.y, inside.z));
            if (d < -0.06) continue;
            vec4 probes = texelFetch(light_volume, ivec2(3 * v + 2, row), 0);
            vec3 spacing = extent.xyz / probes.xyz;
            vec3 gv = clamp((q + ln * (0.5 * spacing)) / spacing - 0.5, vec3(0.0), probes.xyz - 1.0);
            float v0 = floor(gv.y);
            vec3 own = block_light(vec4(extent.w, probes.w, probes.x, probes.z), gv, v0, min(v0 + 1.0, probes.y - 1.0), gv.y - v0, ln);
            baked = mix(baked, own, low.w > 0.0 ? clamp(d / low.w, 0.0, 1.0) : 1.0);
        }
        return baked;
    }
    #endif

    // The light in the room's shade for the normal n at lp (the room's frame), over pi:
    // the harmonics and the shade's even light, or with the light baked, that beside what
    // the harmonics and the shade keep.
    vec3 room_irradiance(vec3 lp, vec3 n, vec3 ng) {
        vec3 ambient = sh_eval(n) * params.z;
        if (room_baked.x < 0.5) return ambient + shade.rgb;
        return baked_light(lp, n, ng) + ambient * room_baked.z + shade.rgb * room_baked.w;
    }
    vec3 room_irradiance(vec3 lp, vec3 n) { return room_irradiance(lp, n, vec3(0.0)); }
    #endif

    // The sun's colour on the room's surfaces: the key's, its saturation about its luminance
    // scaled by `sat` (1 as it is; render3d::room_sun).
    vec3 room_sun_color(float sat) {
        float y = dot(light_color.rgb, vec3(0.2126, 0.7152, 0.0722));
        return max(mix(vec3(y), light_color.rgb, sat), vec3(0.0));
    }

    #ifndef ROOM_WINDOW
    // The room's light the way r looks by its mean albedo there: the floor's below, the
    // walls' across, the plaster's above: what a rough surface sees through its GGX lobe.
    // With PHYSICAL_COAT the light arriving at lp from r's side as it is: the probes' light
    // there is already what the room's surfaces send, so no albedo goes on it again.
    vec3 room_wide(vec3 lp, vec3 r) {
    #if defined(PHYSICAL_COAT) || defined(METAL_PHYSICAL) || defined(STOVE_PHYSICAL)
        return room_irradiance(lp, r);
    #else
        float albedo = r.y > 0.0 ? mix(0.12, 0.41, r.y * r.y) : mix(0.12, 0.06, -r.y);
        return room_irradiance(lp, r) * albedo;
    #endif
    }
    #endif

    #if defined(SHARP_BOX) || defined(BOX_MAP_BAKE)
    // The shell's box at h (the room's frame), a face whose inward normal in the room's frame
    // is nl: the surface there by where it is (the wainscot, the paper, the two doors' paint,
    // the bookcases, the plaster, the herringbone's mean). What room_seen meets, lit by
    // box_irradiance and box_sun. Its edges `s` soft (smoothstep's half width, world units;
    // x along the face, y up it), as wide as the lobe seeing them.
    vec3 box_albedo(vec3 h, vec3 nl, vec2 s) {
        float m = shell.w;
        float up = h.y - shell.z;
        float above = smoothstep(-s.y, s.y, up - room_heights.z * m);
        vec3 wall = mix(vec3(0.082, 0.046, 0.030), mix(srgb(paper.rgb), srgb(gold.rgb), 0.3), above);
        if (nl.y != 0.0) return nl.y < 0.0 ? srgb(ceiling_light.rgb) : vec3(0.078, 0.045, 0.022);
        float door_up = 1.0 - smoothstep(-s.y, s.y, up - room_heights.y * m);
        if (nl.x != 0.0) {
            if (nl.x > 0.0) return wall;
            return mix(wall, srgb(paint.rgb), smoothstep(-s.x, s.x, room_doors.w - abs(h.z - room_doors.z)) * door_up);
        }
        if (nl.z > 0.0) return wall;
        float door = smoothstep(-s.x, s.x, room_doors.y - abs(h.x - room_doors.x)) * door_up;
        float cases = smoothstep(-s.x, s.x, book_cases.y - abs(abs(h.x - room_doors.x) - book_cases.x))
                    * (1.0 - smoothstep(-s.y, s.y, up - book_cases.z * m));
        return mix(mix(wall, vec3(0.046, 0.029, 0.019), cases), srgb(paint.rgb), door);
    }
    // The world's normal of the box's face nl (the room's frame).
    vec3 box_normal(vec3 nl) { return vec3(axes.x * nl.x + axes.z * nl.z, nl.y, axes.y * nl.x + axes.w * nl.z); }
    // The room's baked light on the box at h for its face nl: smooth over the probes' spacing,
    // so the box's map holds it (BOX_MAP_BAKE).
    vec3 box_irradiance(vec3 h, vec3 nl) { return room_irradiance(h, box_normal(nl)); }
    // The sun through the windows on the box at hw (the world's) for its face nl: its patches'
    // edges as sharp as the window's light map's, so worked out where it is seen, and `blur`
    // softer again (world units) for the lobe seeing them.
    vec3 box_sun(vec3 hw, vec3 nl, float blur) {
        vec3 n = box_normal(nl);
        vec3 l = light_dir.xyz;
        float nol = dot(n, l);
        if (nol <= 0.0) return vec3(0.0);
        float open;
    #ifdef SHELL_WINDOWS
        // The shade's floor only where the room keeps one (render3d::shade_fill): under the
        // physical light none, so the box is as dark as the room draws it there.
        float lift = room_baked.x > 0.5 && room_baked.y <= 0.0 ? 0.0 : 1.0 - room.y;
        if (room.y > 0.0 && shell.x > 0.5) open = mix(lift, 1.0, shell_open_soft(hw, blur));
        else open = window_light(hw);
    #else
        open = window_light(hw);
    #endif
        return room_sun_color(room_sun.x) * light_dir.w * shell_sun.y * nol / PI * open;
    }

    // The box's map (render3d::box_map, task 115): box_irradiance a texel each BOX_MAP_TEXEL
    // world units square, the floor and the ceiling in its first row of cells, the walls
    // across x (near, far), then across z (near, far) in the second, each cell on whole
    // texels. box_cell gives a face's cell: its first texel, its size in texels, and the
    // face's extent in world units; the bake and the reads share it.
    const float BOX_MAP_TEXEL = 1.2192;    // 4 cm
    void box_cell(vec3 nl, out vec2 at, out vec2 size, out vec2 extent) {
        vec3 e = vec3(room_box.y - room_box.x, room_heights.x - shell.z, room_box.w - room_box.z);
        // Half a texel more, so a face a whole number of texels long (the room is 9 by 7 by 4 m)
        // gives the same cells where its extent is folded as a constant and where it is not.
        vec3 c = ceil(e / BOX_MAP_TEXEL + 0.5);
        if (nl.y != 0.0) {
            at = vec2(nl.y < 0.0 ? c.x : 0.0, 0.0); size = c.xz; extent = e.xz;
        } else if (nl.x != 0.0) {
            at = vec2(nl.x < 0.0 ? c.z : 0.0, c.z); size = c.zy; extent = e.zy;
        } else {
            at = vec2(2.0 * c.z + (nl.z < 0.0 ? c.x : 0.0), c.z); size = c.xy; extent = e.xy;
        }
    }
    // h's place on its face, world units from the cell's corner.
    vec2 box_face_place(vec3 h, vec3 nl) {
        vec3 d = vec3(h.x - room_box.x, h.y - shell.z, h.z - room_box.z);
        return nl.y != 0.0 ? d.xz : (nl.x != 0.0 ? d.zy : d.xy);
    }
    #endif

    // The glazed bookcase off the stove's end (room_shell's glazed_case), in plan metres from
    // the room's box (x out from the stove's end, y along it from the hall wall, z up), as the
    // sun's shade (glazed_shade) and the reflections (glazed_between) take it. The numbers are
    // room_shell's, checked by test/model3d/glazed.goose. GLAZED_AT: its back off the wall, its
    // middle along it, its half width, the upper case's inset each side; GLAZED_DEEP: the
    // base's doors' face, the ledge's lip, the upper doors' face, the cornice's front;
    // GLAZED_UP: the ledge's foot, the base's top, the cornice's foot, the top; GLAZED_PANE: its
    // upper doors' panes' window, from the middle in and out, low and high (the sun's shade on
    // the phone's tier, the glass's dust).
    const vec4 GLAZED_AT = vec4(0.095, 5.83, 0.75, 0.05);
    const vec4 GLAZED_DEEP = vec4(0.4, 0.42, 0.32, 0.3679);
    const vec4 GLAZED_UP = vec4(0.845, 0.9, 2.434, 2.5);
    const vec4 GLAZED_PANE = vec4(0.0534, 0.5673, 0.9897, 2.2958);
    // How far the line from q (t 0 on, up to far; inv 1 over its direction, per axis) runs
    // inside the box lo to hi, and t where it enters: the sun's shade and the reflections'
    // test on the cases' boxes.
    vec2 box_chord(vec3 q, vec3 inv, vec3 lo, vec3 hi, float far) {
        vec3 t0 = (lo - q) * inv;
        vec3 t1 = (hi - q) * inv;
        vec3 tn = min(t0, t1);
        vec3 tf = max(t0, t1);
        float enter = max(max(tn.x, tn.y), max(tn.z, 0.0));
        return vec2(max(min(min(tf.x, tf.y), min(tf.z, far)) - enter, 0.0), enter);
    }

    #ifdef REFL_MAP
    // A direction's place in the reflection's octahedral map (passes.goose's OCTA_FN).
    vec2 octa_uv(vec3 d) {
        d /= abs(d.x) + abs(d.y) + abs(d.z);
        vec2 e = d.y >= 0.0 ? d.xz : (1.0 - abs(d.zx)) * vec2(d.x >= 0.0 ? 1.0 : -1.0, d.z >= 0.0 ? 1.0 : -1.0);
        return e * 0.5 + 0.5;
    }
    // The map at the box's point h seen from p through a lobe alpha wide: from the probe the
    // same patch spans p's distance to it over the probe's of that, so the level takes that
    // much less.
    vec3 refl_at(vec3 p, vec3 h, float alpha) {
        vec3 d = h - refl.xyz;
        float lod = sqrt(clamp(alpha * length(h - p) / max(length(d), 1e-3), 0.0, 1.0)) * (refl.w - 1.0);
        return textureLod(refl_map, octa_uv(d), lod).rgb;
    }
    #endif
    #if defined(SHELL_WINDOWS) && (defined(REFL_MAP) || defined(NICHE_MAP_BAKE))
    // The reveals' and the sill's limewash, linear (room_light's PLASTER_ALBEDO), and the sun's
    // share past the panes and the casements' members on them, as the bake's glazing takes it
    // (room_light's PHYSICAL_GLAZING).
    const vec3 NICHE_ALBEDO = vec3(0.55, 0.5, 0.43);
    const float NICHE_SUN_LETS = 0.75;
    // The light leaving the niche's lining at q (a reveal, the sill or the head; n its normal,
    // into the niche, or a mix of a reveal's and the sill's or head's by their shares): the window's light through the glass, the room's through the niche's
    // mouth and the lining across, each by the share of q's view it fills (two planes square
    // to the lining, the glass a from q and the mouth b, the lining across W away:
    // ½(1 - a/√(a² + W²)) each, the rest the lining across, lit as q), and the sun as the bake
    // takes it. The probes at q itself read the window from beside the glass face on, as if
    // the lining looked out of it: 40 to 60 times the room's light by the glass against
    // Cycles' 3 to 4.
    // The share of [x - s, x + s] inside [a, b].
    float overlap(float x, float s, float a, float b) { return clamp((min(b, x + s) - max(a, x - s)) / (2.0 * s), 0.0, 1.0); }
    // The sun's share reaching q, before the window's inner glass, through the window: the
    // line toward the sun through both casements (their members and the opening's outline
    // at each glass, as niche_seen's panes), past both panes' Fresnel at its incidence. `soft`
    // (metres): how wide a lobe's footprint is about q, over which the members average to
    // LACE_GLAZED and the opening's outline blurs, so a sunlit patch seen in a rough
    // reflection spreads as the lobe does (no step on the ceiling where the sill's middle
    // passes the sun's patch's edge).
    float niche_sun(vec3 q, float soft) {
        vec2 nw = -axes.zw;
        float toward = dot(light_dir.xz, nw);
        if (toward < 1e-3 || shell.x < 0.5) return 0.0;
        float metre = shell.w;
        vec2 slope = vec2(dot(light_dir.xz, axes.xy), light_dir.y) / toward;
        float lets = 1.0;
        for (int k = 0; k < 2; k++) {
            float t = (shell.y + (k == 0 ? shell_glass.x : shell_glass.y) - dot(q.xz, nw)) / toward;
            if (t < 0.0) continue;
            vec3 e = q + light_dir.xyz * t;
            float along = dot(e.xz, axes.xy);
            float mid = shell_mids[0];
            for (int i = 1; i < 3; i++) {
                if (float(i) < shell.x && abs(along - shell_mids[i]) < abs(along - mid)) mid = shell_mids[i];
            }
            vec2 w = vec2(along - mid, e.y - shell.z) / metre;
            float sharp = casement(w, (0.003 * metre + 0.0046 * t) / metre, slope);
            if (soft > 0.03) {
                bool box = shell_case.x > 0.5;
                float wide = overlap(w.x, soft, -BOX_JAMB, BOX_JAMB)
                           * overlap(w.y, soft, shell_niche.y + (box ? BOX_FOOT : 0.03), shell_niche.y + shell_niche.z - (box ? BOX_HEAD : 0.06));
                sharp = mix(sharp, wide * LACE_GLAZED, smoothstep(0.03, 0.15, soft));
            }
            lets *= sharp;
        }
        float fresnel = 0.04 + 0.96 * pow(1.0 - toward, 5.0);
        float pane = (1.0 - fresnel) * (1.0 - fresnel);
        return lets * pane * pane;
    }
    // niche_lining's light but the sun's (rgb), and fo, the share of q's view the lining across
    // fills (a): what the niches' map holds (NICHE_MAP_BAKE).
    vec4 niche_lit(vec3 q, vec3 n) {
        float metre = shell.w;
        vec2 nw = -axes.zw;
        vec3 out_w = vec3(nw.x, 0.0, nw.y);
        float d = dot(q.xz, nw);
        float a = max(shell.y + shell_glass.x - d, 0.0);
        float b = max(d - shell.y, 0.0);
        float across = mix(2.0 * shell_niche.x, shell_niche.z, abs(n.y)) * metre;
        float fr = 0.5 - 0.5 * b / sqrt(b * b + across * across);
        // The glass seen from q spans the angles from the lining's normal φ0 = atan(a / W) to a
        // right angle, each ½ cos φ dφ of q's view; past the inner pane, the box window's
        // cavity (D between the panes) hides the outer opening below φ1 = atan((a + D) / W),
        // where q sees the cavity's lining, lit by half the window's light. Above it the
        // window's light comes through the two panes at the glass's angle of incidence
        // 90° − φ, each pane's two faces taking Schlick's Fresnel (glass's f0 0.04).
        float cavity = max(shell_glass.y - shell_glass.x, 0.0);
        float s0 = a / sqrt(a * a + across * across);
        float s1 = (a + cavity) / sqrt((a + cavity) * (a + cavity) + across * across);
        float fg = 0.5 - 0.5 * s0;
        float fo = max(1.0 - fg - fr, 0.0);
        float phi1 = asin(s1);
        float step_ = (0.5 * PI - phi1) * 0.25;
        float through = 0.0;
        for (int i = 0; i < 4; i++) {
            float phi = phi1 + (float(i) + 0.5) * step_;
            float t = 1.0 - (0.04 + 0.96 * pow(1.0 - sin(phi), 5.0));
            through += 0.5 * cos(phi) * step_ * t * t * t * t;
        }
        float by_cavity = 0.5 * (s1 - s0) * 0.5 * NICHE_ALBEDO.g;
        vec3 face = q + out_w * (shell.y - d);
        vec3 pane = q + out_w * a;
        vec3 window = room_irradiance(vec3(dot(pane.xz, axes.xy), pane.y, dot(pane.xz, axes.zw)), out_w);
        vec3 room = room_irradiance(vec3(dot(face.xz, axes.xy), face.y, dot(face.xz, axes.zw)), -out_w);
        return vec4(NICHE_ALBEDO * ((through + by_cavity) * window + fr * room) / (1.0 - NICHE_ALBEDO * fo), fo);
    }
    // The sun's part of niche_lining at q, fo as niche_lit gives it.
    vec3 niche_sun_lit(vec3 q, vec3 n, float soft, float fo) {
        float nol = max(dot(n, light_dir.xyz), 0.0);
        vec3 sun = nol > 0.0 ? room_sun_color(room_sun.x) * (light_dir.w * shell_sun.y * nol / PI * niche_sun(q + n * 0.01 * shell.w, soft)) : vec3(0.0);
        return NICHE_ALBEDO * sun / (1.0 - NICHE_ALBEDO * fo);
    }
    vec3 niche_lining(vec3 q, vec3 n, float soft) {
        vec4 lit = niche_lit(q, n);
        return lit.rgb + niche_sun_lit(q, n, soft, lit.a);
    }
    // The niches' map (render3d::niche_map, NICHE_MAP_BAKE): niche_lit a texel each NICHE_TEXEL
    // metres on each window's four faces, a chart each, side by side: the reveal at its -x side,
    // at its +x side, the sill, the head (`face` 0 to 3), each niche_cells.x texels across its
    // depth from the wall's face to the inner glass and .y (the reveals, up from the sill) or .z
    // (the sill and the head, across from -x) along it, NICHE_PAST more at each end: refl_wall's
    // points on a face's plane can lie past its edges, where the lobe's soft share still sees it.
    const float NICHE_TEXEL = 0.01;
    const float NICHE_PAST = 0.3;
    vec3 niche_cells() {
        return ceil(vec3(shell_glass.x / shell.w, shell_niche.z + 2.0 * NICHE_PAST, 2.0 * (shell_niche.x + NICHE_PAST)) / NICHE_TEXEL + 0.5);
    }
    #endif
    #ifdef NICHE_MAP
    // The map's light at q on window win's face, held inside the face's chart.
    vec4 niche_map_at(float win, float face, vec3 q) {
        vec3 c = niche_cells();
        float metre = shell.w;
        float d = (dot(q.xz, -axes.zw) - shell.y) / metre;
        float s = NICHE_PAST + (face < 1.5 ? (q.y - shell.z) / metre - shell_niche.y : (dot(q.xz, axes.xy) - shell_mids[int(win)]) / metre + shell_niche.x);
        vec2 t = clamp(vec2(d, s) / NICHE_TEXEL, vec2(0.0), vec2(c.x, face < 1.5 ? c.y : c.z) - 1.0);
        return textureLod(niche_map, (vec2((4.0 * win + face) * c.x, 0.0) + t + 0.5) / vec2(textureSize(niche_map, 0)), 0.0);
    }
    #endif
    #if defined(REFL_MAP) && defined(SHELL_WINDOWS)
    // How wide a lobe alpha wide is where r meets the window wall's planes t along it: its half
    // widths in metres along the wall and up it, the lobe's cone stretched as slant as r meets
    // the wall (a grazing look at the wall spreads it far along it).
    vec2 lobe_spread(vec3 r, float t, float alpha) {
        float s = 0.005 + alpha * t / shell.w;
        float stretch = 1.0 / max(dot(r.xz, -axes.zw), 0.1);
        vec2 u = vec2(dot(r.xz, axes.xy), r.y);
        u /= max(length(u), 1e-4);
        return s * sqrt(vec2(stretch * stretch * u.x * u.x + u.y * u.y, stretch * stretch * u.y * u.y + u.x * u.x));
    }
    // The share of a footprint s wide about x that falls in a to b. On the paint, GGX's: its
    // slopes' marginal (a Student t of 2 degrees) at twice the half width, as the reflected
    // ray turns twice the normal's tilt. The box held the window's share 2 to 2.5 times GGX's
    // where the middle ray met the glass and none below the sill, so the hall door ran from
    // 2 to 5 times Cycles at its top to 0.06 at its foot.
    float lobe_share(float x, float s, float a, float b) {
    #ifdef ROOM_PAINT
        float k = 2.0 * s;
        return clamp(0.5 * ((b - x) * inversesqrt(k * k + (b - x) * (b - x)) - (a - x) * inversesqrt(k * k + (a - x) * (a - x))), 0.0, 1.0);
    #else
        return overlap(x, s, a, b);
    #endif
    }
    // How much of a footprint at `along` (world units) and y (metres up from the floor), s its
    // half widths, falls in each window's niche outline (its arch's head where the footprint's
    // middle is): one share a window, so the windows' light stays as large as the footprint
    // takes in, however wide the lobe. At the glass, `shift` (metres) is how far r has moved
    // along the wall and up since the face: the outline there is the opening's own and the
    // face's moved by it, as the niche's sides hide the rest.
    vec3 niche_cover(float along, float y, vec2 s, vec2 shift) {
        float half_w = shell_niche.x;
        float rise = shell_niche.w;
        float radius = (half_w * half_w + rise * rise) / (2.0 * rise);
        float arch_mid = shell_niche.y + shell_niche.z + rise - radius;
        vec3 c = vec3(0.0);
        for (int i = 0; i < 3; i++) {
            if (float(i) < shell.x) {
                float x = (along - shell_mids[i]) / shell.w;
                float xc = clamp(x, -half_w, half_w);
                float xf = clamp(x - shift.x, -half_w, half_w);
                float top = min(sqrt(max(radius * radius - xc * xc, 0.0)), sqrt(max(radius * radius - xf * xf, 0.0)) + shift.y);
                c[i] = lobe_share(x, s.x, max(-half_w, shift.x - half_w), min(half_w, shift.x + half_w))
                     * lobe_share(y, s.y, shell_niche.y + max(shift.y, 0.0), arch_mid + top);
            }
        }
        return c;
    }
    // A box of the glazed case that holds p itself (the line runs in it from its start): the
    // case's own wood or books, or its doors' face. Where the line leaves through the box's front
    // (the doors, the upper case's glass) it looks out, and the box doesn't hide the room; through
    // a side, the back, or a top or bottom board it meets the case's own wood, which stays. Soft
    // over the lobe's width where it leaves (a, d: the line in plan metres).
    vec2 own_box(vec2 c, vec3 a, vec3 d, vec3 inv, vec3 lo, vec3 hi, float alpha) {
        if (c.x <= 0.0 || c.y > 1e-4 || d.x <= 0.0) return c;
        float t = (hi.x - a.x) * inv.x;
        vec3 q = a + d * t;
        float edge = min(min(q.y - lo.y, hi.y - q.y), min(q.z - lo.z, hi.z - q.z));
        float w = 0.005 + alpha * t * length(d);
        return vec2(c.x * (1.0 - smoothstep(-w, w, edge)), c.y);
    }
    // How much of a reflection's lobe alpha wide along p to e (world units) the glazed case
    // keeps from e, and where along it (0 to 1) the case begins (task 143): the length the line
    // runs inside its base to the ledge's lip, its upper case and its cornice (room_light's
    // make_blockers), soft over the lobe's width there. The wallpaper's print and the
    // panelling's coat beside the case otherwise showed the window past it.
    vec2 glazed_between(vec3 p, vec3 e, float alpha) {
        if (book_cases.w < 0.5) return vec2(0.0);
        float m = shell.w;
        vec3 a = vec3(room_box.y - dot(p.xz, axes.xy), room_box.w - dot(p.xz, axes.zw), p.y - shell.z) / m;
        vec3 b = vec3(room_box.y - dot(e.xz, axes.xy), room_box.w - dot(e.xz, axes.zw), e.y - shell.z) / m;
        float y0 = GLAZED_AT.y - GLAZED_AT.z;
        float y1 = GLAZED_AT.y + GLAZED_AT.z;
        if (min(a.x, b.x) > GLAZED_AT.x + GLAZED_DEEP.y || min(a.y, b.y) > y1 || max(a.y, b.y) < y0 || min(a.z, b.z) > GLAZED_UP.w) return vec2(0.0);
        vec3 d = b - a;
        vec3 inv = vec3(abs(d.x) < 1e-5 ? 1e5 : 1.0 / d.x, abs(d.y) < 1e-5 ? 1e5 : 1.0 / d.y, abs(d.z) < 1e-5 ? 1e5 : 1.0 / d.z);
        float gap = GLAZED_AT.x;
        vec3 lo0 = vec3(gap, y0, 0.0);
        vec3 hi0 = vec3(gap + GLAZED_DEEP.y, y1, GLAZED_UP.y);
        vec3 lo1 = vec3(gap, y0 + GLAZED_AT.w, GLAZED_UP.y);
        vec3 hi1 = vec3(gap + GLAZED_DEEP.z, y1 - GLAZED_AT.w, GLAZED_UP.z);
        vec3 lo2 = vec3(gap, y0, GLAZED_UP.z);
        vec3 hi2 = vec3(gap + GLAZED_DEEP.w, y1, GLAZED_UP.w);
        vec2 c0 = own_box(box_chord(a, inv, lo0, hi0, 1.0), a, d, inv, lo0, hi0, alpha);
        vec2 c1 = own_box(box_chord(a, inv, lo1, hi1, 1.0), a, d, inv, lo1, hi1, alpha);
        vec2 c2 = own_box(box_chord(a, inv, lo2, hi2, 1.0), a, d, inv, lo2, hi2, alpha);
        float inside = c0.x + c1.x + c2.x;
        if (inside <= 0.0) return vec2(0.0);
        float enter = min(min(c0.x > 0.0 ? c0.y : 1.0, c1.x > 0.0 ? c1.y : 1.0), c2.x > 0.0 ? c2.y : 1.0);
        float len = length(d);
        return vec2(smoothstep(0.0, 0.01 + alpha * enter * len, inside * len), enter);
    }
    // The sitting group (mesh::suite_boxes, checked by test/model3d/suite.goose), in plan metres
    // as GLAZED_*: SUITE_LO to SUITE_HI the bounds round it; SETTEE_SEAT and SETTEE_BACK the
    // settee's seat with its arms and its backrest in the plan (x0, y0, x1, y1), SETTEE_UP their
    // feet and tops (seat, back); SUITE_ARMS the armchairs' places (left xy, right zw),
    // SUITE_TURNS their facings (cos, sin), SUITE_SEAT and SUITE_BACK an armchair's seat and
    // backrest in its own frame (across and along its facing: lo, hi), SUITE_UP as SETTEE_UP.
    const vec3 SUITE_LO = vec3(6.49, 0.09, 0.22);
    const vec3 SUITE_HI = vec3(8.8, 2.7, 1.03);
    const vec4 SETTEE_SEAT = vec4(7.05, 0.165, 8.47, 0.785);
    const vec4 SETTEE_BACK = vec4(7.08, 0.1, 8.44, 0.285);
    const vec4 SETTEE_UP = vec4(0.22, 0.63, 0.37, 1.01);
    const vec4 SUITE_ARMS = vec4(6.96, 2.04, 8.38, 2.26);
    const vec4 SUITE_TURNS = vec4(0.615661, -0.788011, -0.292372, -0.956305);
    const vec4 SUITE_SEAT = vec4(-0.335, -0.3, 0.335, 0.32);
    const vec4 SUITE_BACK = vec4(-0.3, -0.36, 0.3, -0.18);
    const vec4 SUITE_UP = vec4(0.22, 0.63, 0.37, 1.03);
    // As glazed_between, for the sitting group where it stands: the settee's and the armchairs'
    // seats and backrests (task 148). The panelling and the paper behind the settee and beside
    // the armchairs otherwise showed the window through them at a slant.
    vec2 suite_between(vec3 p, vec3 e, float alpha) {
        if (shell_ends.w < 1.5) return vec2(0.0);
        float m = shell.w;
        vec3 a = vec3(room_box.y - dot(p.xz, axes.xy), room_box.w - dot(p.xz, axes.zw), p.y - shell.z) / m;
        vec3 b = vec3(room_box.y - dot(e.xz, axes.xy), room_box.w - dot(e.xz, axes.zw), e.y - shell.z) / m;
        vec3 d = b - a;
        vec3 inv = vec3(abs(d.x) < 1e-5 ? 1e5 : 1.0 / d.x, abs(d.y) < 1e-5 ? 1e5 : 1.0 / d.y, abs(d.z) < 1e-5 ? 1e5 : 1.0 / d.z);
        if (box_chord(a, inv, SUITE_LO, SUITE_HI, 1.0).x <= 0.0) return vec2(0.0);
        vec2 c0 = box_chord(a, inv, vec3(SETTEE_SEAT.xy, SETTEE_UP.x), vec3(SETTEE_SEAT.zw, SETTEE_UP.y), 1.0);
        vec2 c1 = box_chord(a, inv, vec3(SETTEE_BACK.xy, SETTEE_UP.z), vec3(SETTEE_BACK.zw, SETTEE_UP.w), 1.0);
        float inside = c0.x + c1.x;
        float enter = min(c0.x > 0.0 ? c0.y : 1.0, c1.x > 0.0 ? c1.y : 1.0);
        for (int i = 0; i < 2; i++) {
            vec2 f = i == 0 ? SUITE_TURNS.xy : SUITE_TURNS.zw;
            vec2 across = vec2(f.y, -f.x);
            vec2 rel = a.xy - (i == 0 ? SUITE_ARMS.xy : SUITE_ARMS.zw);
            vec3 q = vec3(dot(across, rel), dot(f, rel), a.z);
            vec2 dl = vec2(dot(across, d.xy), dot(f, d.xy));
            vec3 il = vec3(abs(dl.x) < 1e-5 ? 1e5 : 1.0 / dl.x, abs(dl.y) < 1e-5 ? 1e5 : 1.0 / dl.y, inv.z);
            vec2 s0 = box_chord(q, il, vec3(SUITE_SEAT.xy, SUITE_UP.x), vec3(SUITE_SEAT.zw, SUITE_UP.y), 1.0);
            vec2 s1 = box_chord(q, il, vec3(SUITE_BACK.xy, SUITE_UP.z), vec3(SUITE_BACK.zw, SUITE_UP.w), 1.0);
            inside += s0.x + s1.x;
            enter = min(enter, min(s0.x > 0.0 ? s0.y : 1.0, s1.x > 0.0 ? s1.y : 1.0));
        }
        if (inside <= 0.0) return vec2(0.0);
        float len = length(d);
        return vec2(smoothstep(0.0, 0.01 + alpha * enter * len, inside * len), enter);
    }
    // What r from p sees where its lobe meets the window wall, `base` the map where r meets the
    // room's box: the niche goes on behind the face, so the share of the lobe's footprint inside
    // a niche's outline reaches the glass (the map there and the view out) or first meets a
    // reveal, the sill or the head (their limewash in the room's light and the sun). The map from
    // the room's middle sees the glass and the view out there, which a point near the wall,
    // looking along it, sees only at the niche's side. Each window's share is the footprint's
    // overlap with its outline, so a wide lobe takes in a window's light by its size, not as a
    // soft-edged copy of it.
    vec3 refl_wall(vec3 p, vec3 r, vec3 base, float alpha) {
        float metre = shell.w;
        vec2 nw = -axes.zw;
        float toward = dot(r.xz, nw);
        if (toward < 1e-3) return base;
        float t_face = (shell.y - dot(p.xz, nw)) / toward;
        float t_glass = (shell.y + shell_glass.x - dot(p.xz, nw)) / toward;
        // p past the face stands in a niche itself (a reveal, the sill, the head, a casement): the
        // line runs in that niche from its start, and the glass's outline alone bounds the view out.
        // Past the inner glass (the box window's cavity) it meets the glass at once.
        bool own = t_face < 0.0;
        t_face = max(t_face, 0.0);
        t_glass = max(t_glass, 0.0);
        vec3 hw = p + r * t_face;
        vec3 g = p + r * t_glass;
        vec3 inside = niche_cover(dot(hw.xz, axes.xy), (hw.y - shell.z) / metre, lobe_spread(r, t_face, alpha), vec2(0.0));
        if (own) {
            float along_p = dot(p.xz, axes.xy);
            for (int i = 0; i < 3; i++) inside[i] = float(i) < shell.x && abs(along_p - shell_mids[i]) < (shell_niche.x + 0.05) * metre ? 1.0 : 0.0;
        }
        float in_all = min(inside.x + inside.y + inside.z, 1.0);
        if (in_all < 0.001) return base;
        vec2 sg = lobe_spread(r, t_glass, alpha);
        float along_g = dot(g.xz, axes.xy);
        float yg = (g.y - shell.z) / metre;
        vec3 glass = min(niche_cover(along_g, yg, sg, own ? vec2(0.0) : vec2(along_g - dot(hw.xz, axes.xy), g.y - hw.y) / metre), inside);
        float half_w = shell_niche.x;
        float rise = shell_niche.w;
        float radius = (half_w * half_w + rise * rise) / (2.0 * rise);
        float arch_mid = shell_niche.y + shell_niche.z + rise - radius;
        // The view out each glass shows of the footprint: the outside that way through the
        // glazing (outside_map, the lower sash or the upper lights over the transom), else the
        // view's one light through the casements' glazed share, toward its mean (LACE_GLAZED)
        // once the footprint is wider than the bars' pitch.
        float to_mean = smoothstep(0.03, 0.15, min(sg.x, sg.y));
        vec3 view = vec3(0.0);
        // The niche's sides seen, by their shares: one lookup of the lining's light, in the
        // niche that takes most of the footprint, at its sides' point and facing by their shares
        // (the light volume's cells change sharply between the niches, in the wall).
        vec3 lining_at = vec3(0.0);
        vec3 lining_n = vec3(0.0);
        float lining_w = 0.0;
        float lining_most = 0.0;
    #ifdef NICHE_MAP
        // The map's points on the sill or the head and on the reveal, mixed by_reveal, and the niche.
        vec3 lining_flat = vec3(0.0);
        vec3 lining_side = vec3(0.0);
        float lining_by = 0.0;
        float lining_win = 0.0;
    #endif
        float soft = max(sg.x, sg.y) * metre;
        float ra = dot(r.xz, axes.xy);
        for (int i = 0; i < 3; i++) {
            if (glass[i] > 0.001) {
                vec2 wg = vec2(clamp((along_g - shell_mids[i]) / metre, -half_w, half_w), clamp(yg, shell_niche.y, shell_niche.y + shell_niche.z));
    #ifdef OUTSIDE_MAP
                vec3 l = vec3(0.0, shell.z + wg.y * metre, 0.0);
                l.xz = axes.xy * (shell_mids[i] + wg.x * metre) + nw * (shell.y + shell_glass.x);
                l = t_glass > 1e-3 ? normalize(l - p) : r;
                float az = (degrees(atan(-dot(l.xz, axes.xy), dot(l.xz, nw))) + 85.0) / 170.0;
                float el = clamp((degrees(asin(clamp(l.y, -1.0, 1.0))) + 30.0) / 120.0, 0.5 / 24.0, 23.5 / 24.0);
                float upper = clamp((yg - (shell_niche.y + shell_niche.z * 2.0 / 3.0)) / (2.0 * sg.y) + 0.5, 0.0, 1.0);
                view += glass[i] * mix(texture(outside_map, vec2(az, el * 0.5)).rgb, texture(outside_map, vec2(az, (el + 1.0) * 0.5)).rgb, upper);
    #else
                view += glass[i] * mix(casement(wg, 0.01 + min(sg.x, sg.y), vec2(0.0)), LACE_GLAZED, to_mean) * lace_light.rgb / max(params.x * shade.w, 1e-3);
    #endif
            }
            if (inside[i] - glass[i] > 0.001) {
                // The niche's sides past the face: the reveal r heads for, and the sill or the head
                // taken flat at its height where the line entered, each by the share of the lobe's
                // lines that meet it first (as soft as the footprint is wide); where the line
                // reaches the glass first, the side at the glass's foot.
                float mid = shell_mids[i];
                float x = clamp((dot(hw.xz, axes.xy) - mid) / metre, -half_w, half_w);
                float head = arch_mid + sqrt(max(radius * radius - x * x, 0.0));
                float sx = 1e6;
                vec3 nx = vec3(0.0);
                if (abs(ra) > 1e-5) {
                    sx = ((mid + sign(ra) * half_w * metre) - dot(p.xz, axes.xy)) / ra;
                    nx = -sign(ra) * vec3(axes.x, 0.0, axes.y);
                }
                float sy = 1e6;
                vec3 ny = vec3(0.0);
                if (abs(r.y) > 1e-5) {
                    sy = (shell.z + (r.y < 0.0 ? shell_niche.y : head) * metre - p.y) / r.y;
                    ny = vec3(0.0, r.y < 0.0 ? 1.0 : -1.0, 0.0);
                }
                float by_reveal = smoothstep(-soft, soft, sy - sx);
                // The lining's light changes fast over it (the glass's share of its view, the
                // probes by the glass): a footprint as wide as the niche takes each side at its
                // middle.
                float to_middle = smoothstep(0.0, half_w, soft / metre);
                vec2 depth = axes.zw * -(shell.y + 0.5 * shell_glass.x);
                vec3 reveal_mid = vec3(0.0, shell.z + (shell_niche.y + 0.5 * shell_niche.z) * metre, 0.0);
                reveal_mid.xz = axes.xy * (mid + sign(ra) * half_w * metre) + depth;
                vec3 flat_mid = vec3(0.0, shell.z + (r.y < 0.0 ? shell_niche.y : arch_mid + radius) * metre, 0.0);
                flat_mid.xz = axes.xy * mid + depth;
                float w = inside[i] - glass[i];
                if (w > lining_most) {
                    lining_most = w;
                    vec3 flat_at = mix(p + r * clamp(sy, t_face, t_glass), flat_mid, to_middle);
                    vec3 side_at = mix(p + r * clamp(sx, t_face, t_glass), reveal_mid, to_middle);
                    lining_at = mix(flat_at, side_at, by_reveal);
                    lining_n = mix(ny, nx, by_reveal);
    #ifdef NICHE_MAP
                    lining_flat = flat_at;
                    lining_side = side_at;
                    lining_by = by_reveal;
                    lining_win = float(i);
    #endif
                }
                lining_w += w;
            }
        }
        float glass_all = min(glass.x + glass.y + glass.z, in_all);
        // At the glass the map holds the casements' members over black (refl_pass draws no
        // view out), and the view out shows through both panes, each pane's two faces taking
        // Schlick's Fresnel at r's incidence (niche_sun's) over straight on: at a slant the glass
        // lets little through.
        float fresnel = 0.04 + 0.96 * pow(1.0 - toward, 5.0);
        float pane = (1.0 - fresnel) * (1.0 - fresnel) / (0.96 * 0.96);
        vec3 seen = glass_all > 0.001 ? refl_at(p, g, alpha) * glass_all + view * (pane * pane) : vec3(0.0);
    #ifdef REFL_WALL_CHEAP
        // The light tuner's cheaper lining (render3d::refl_wall_cheap): the map where the lobe
        // meets the niche's side, as the room's middle sees it, in place of its light worked out.
        vec3 lining = lining_w > 0.001 ? refl_at(p, lining_at, alpha) * lining_w : vec3(0.0);
    #elif defined(NICHE_MAP)
        // Its light but the sun's from the niches' map, the two faces' by their shares; the sun
        // worked out as niche_lining does.
        vec3 lining = vec3(0.0);
        if (lining_w > 0.001) {
            vec4 lit = mix(niche_map_at(lining_win, r.y < 0.0 ? 2.0 : 3.0, lining_flat), niche_map_at(lining_win, ra > 0.0 ? 1.0 : 0.0, lining_side), lining_by);
            lining = (lit.rgb + niche_sun_lit(lining_at, lining_n / max(length(lining_n), 1e-4), soft / metre, lit.a)) * lining_w;
        }
    #else
        vec3 lining = lining_w > 0.001 ? niche_lining(lining_at, lining_n / max(length(lining_n), 1e-4), soft / metre) * lining_w : vec3(0.0);
    #endif
        return base * (1.0 - in_all) + seen + lining;
    }
    // The share of the lace open square on (room_light's 1 - LACE_COVER).
    const float LACE_OPEN = 0.59;
    // What r from p sees past the lace's plane (shell_glass.z out of the wall): the share of the
    // lobe's footprint there on a panel (lace_edges, each window's two), the cloth's own light
    // (the map at it: the probe sees the cloth there too, over no view out) and what it lets
    // through of `behind` (refl_wall's).
    vec3 refl_lace(vec3 p, vec3 r, float alpha, vec3 behind) {
        float metre = shell.w;
        vec2 nw = -axes.zw;
        float toward = dot(r.xz, nw);
        if (toward < 1e-3) return behind;
        float t = (shell.y - shell_glass.z - dot(p.xz, nw)) / toward;
        if (t <= 0.0) return behind;
        vec3 c = p + r * t;
        float along = dot(c.xz, axes.xy);
        float y = (c.y - shell.z) / metre;
        vec2 e = lace_edges(y);
        vec2 s = lobe_spread(r, t, alpha);
        float on = 0.0;
        for (int i = 0; i < 3; i++) {
            if (float(i) < shell.x) {
                float x = (along - shell_mids[i]) / metre;
                on += overlap(x, s.x, e.x, e.y) + overlap(x, s.x, -e.y, -e.x);
            }
        }
        on = min(on, 1.0) * overlap(y, s.y, 0.05, 3.7);
        return on > 0.001 ? mix(behind, refl_at(p, c, alpha) + behind * LACE_OPEN, on) : behind;
    }
    #endif
    #ifdef REFL_MAP
    // What a surface at p sees along r through a GGX lobe alpha wide: the room's reflection
    // where r meets the room's box, looked up from the probe (box-projected), at the level of
    // its roughness.
    // window_wall false: the box alone, the window wall's niches and lace left out (the
    // floor's taps, which take them once for their middle ray).
    vec3 refl_look(vec3 p, vec3 r, float alpha, bool window_wall) {
        vec3 lp = vec3(dot(p.xz, axes.xy), p.y, dot(p.xz, axes.zw));
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        float big = 1e6;
        float tx = abs(lr.x) < 1e-4 ? big : ((lr.x > 0.0 ? room_box.y : room_box.x) - lp.x) / lr.x;
        float tz = abs(lr.z) < 1e-4 ? big : ((lr.z > 0.0 ? room_box.w : room_box.z) - lp.z) / lr.z;
        float ty = abs(lr.y) < 1e-4 ? big : ((lr.y > 0.0 ? room_heights.x : shell.z) - lp.y) / lr.y;
        float t = max(min(tx, min(ty, tz)), 0.0);
    #ifdef SHELL_WINDOWS
        // Toward the window wall its niches and lace take their share of the lobe wherever r meets
        // the box, so the windows' light doesn't end where r turns from the wall to the floor or
        // the ceiling.
        if (window_wall && lr.z < 0.0 && shell.x > 0.5) {
            vec3 seen = refl_lace(p, r, alpha, refl_wall(p, r, refl_at(p, p + r * t, alpha), alpha));
            // Where the glazed case or the sitting group stands before the wall, the lobe meets it
            // there, as the map shows it, and not the window or the lace past it. The map's probe
            // sees the furniture from elsewhere, so it only ever darkens what r sees.
            vec2 kept = glazed_between(p, p + r * t, alpha);
            vec2 by_suite = suite_between(p, p + r * t, alpha);
            if (by_suite.x > kept.x) kept = by_suite;
            return kept.x > 0.0 ? mix(seen, min(seen, refl_at(p, p + r * (t * kept.y), alpha)), kept.x) : seen;
        }
    #endif
        return refl_at(p, p + r * t, alpha);
    }
    vec3 refl_seen(vec3 p, vec3 r, float alpha) { return refl_look(p, r, alpha, true); }
    #if defined(METAL_PHYSICAL) && defined(SHELL_WINDOWS)
    // What the windows' hardware sees along its rough GGX lobe from p: anchored to the
    // room-facing irradiance at p (never looking out into the sky probe, so side faces don't
    // blow up 8x), with the sunlit-vs-shaded reveal and lace bounce from light_dir, sculpted
    // room reflections on smooth rubbed metal, warm niche surround in rough metal's wide GGX
    // skirt, and gleaming window-pane highlights on curved rubbed brass. mat_rough (before
    // curvature AA widens eff_rough) drives the room/niche skirt so thin rods viewed from
    // across the room keep their darker room reflections instead of glowing uniformly.
    vec3 hardware_seen(vec3 p, vec3 lp, vec3 n, vec3 r, float mat_rough, float eff_rough, float alpha, vec3 irr, out vec3 niche_ref) {
        float dom_k = clamp(1.0 - 0.45 * mat_rough * mat_rough, 0.62, 1.0);
        vec3 dom = normalize(mix(n, r, dom_k));
        float metre = shell.w;
        vec2 nw = -axes.zw;
        vec3 in_room = vec3(-nw.x, 0.0, -nw.y);
        float along = dot(p.xz, axes.xy);
        float mid = shell_mids[0];
        for (int i = 1; i < 3; i++) {
            if (float(i) < shell.x && abs(along - shell_mids[i]) < abs(along - mid)) mid = shell_mids[i];
        }
        float half_w = shell_niche.x;
        float deep = dot(p.xz, nw) - shell.y;
        // Hardware inside the sunlit window cavity (outer casement, deep > 0.38 m) sits in the
        // bright cavity probe volume, but its room-facing side still reflects the dim room
        // through the inner glass (as in Cycles). Anchor niche_ref on the room side of the inner
        // glass so outer brass keeps readable antique gold/bronze contrast against white paint.
        vec3 lp_room = vec3(lp.x, lp.y, max(lp.z, room_box.z - 0.35 * metre));
        niche_ref = max(room_irradiance(lp_room, in_room), lace_back.rgb * 0.25);
        if (shell.x < 0.5 || deep <= 0.0 || abs(along - mid) >= half_w * metre) {
            niche_ref = irr;
            vec3 room_c = refl_seen(p, dom, max(alpha, 0.10));
            // A ray back to the wall the hardware stands on meets it within a hand's breadth,
            // where Cycles' rays meet the hardware's own neck, boss and plate and the wall in
            // their shade; the map holds the lit wall there (the doors' lever's rim read 1.24
            // times its middle against Cycles' 0.68, task 135). Dimmed by how near it meets.
            vec3 lr = vec3(dot(dom.xz, axes.xy), dom.y, dot(dom.xz, axes.zw));
            float tx = abs(lr.x) < 1e-4 ? 1e6 : ((lr.x > 0.0 ? room_box.y : room_box.x) - lp.x) / lr.x;
            float tz = abs(lr.z) < 1e-4 ? 1e6 : ((lr.z > 0.0 ? room_box.w : room_box.z) - lp.z) / lr.z;
            float near_wall = 1.0 - smoothstep(0.03, 0.3, min(tx, tz) / metre);
            room_c *= 1.0 - HARDWARE_WALL_SHADE * near_wall;
            return mix(room_c, irr, clamp(mat_rough * mat_rough * 0.65, 0.0, 0.55));
        }
        float d_out = dot(dom.xz, nw);
        float d_along = dot(dom.xz, axes.xy);
        float d_up = dom.y;
        float scale = max(params.x * shade.w, 1e-3);

        // Which reveal and lace panel are sunlit vs shaded: sun from +along lights the -along
        // reveal and lace. A ray heading toward -sign(sun_along) reflects that warm sunlit bounce.
        float sun_along = dot(light_dir.xz, axes.xy);
        float sun_on = smoothstep(0.02, 0.25, dot(light_dir.xz, nw)) * smoothstep(0.0, 0.15, max(light_dir.y, 0.0));
        float sunlit_dir = -sign(sun_along) * d_along * clamp(abs(sun_along) * 3.5, 0.0, 1.0) * sun_on;
        float side_lit = mix(0.72, 1.32, 0.5 + 0.5 * sunlit_dir);
        vec3 sun_warm = room_sun_color(room_sun.x) * (light_dir.w * shell_sun.y * 0.007 * sun_on);
        vec3 base_niche = niche_ref * side_lit + sun_warm * smoothstep(-0.10, 0.70, sunlit_dir);

        // 1) Into the room (d_out < 0): real room reflection map gives sculpted dark-bronze
        // reflections on curved rubbed brass, while rougher brass's wide GGX skirt integrates
        // the warm niche surround and sunlit lace framing the niche mouth.
        vec3 dom_room = dom;
        if (d_out > 0.0) dom_room.xz -= 2.0 * d_out * nw;
        vec3 room_c = max(refl_look(p, dom_room, max(alpha, 0.08), false), niche_ref * 0.20);
        float skirt = smoothstep(0.18, 0.46, mat_rough);
        vec3 back_c = mix(room_c, base_niche * 1.12, mix(0.20, 0.76, skirt));

        // 2) Sideways (reveals, sill, soffit, shutters): smooth warm bounce, brighter toward
        // the sunlit reveal and lit sill below.
        float side_w = clamp(1.0 - abs(d_out), 0.0, 1.0);
        side_w = side_w * side_w;
        vec3 lining_c = base_niche * mix(0.88, 1.16, smoothstep(-0.3, 0.5, -d_up));

        // 3) Toward the window (d_out > 0): warm painted meeting stile straight behind, opening
        // into bright window panes either side. Crisp golden glints belong to smooth rubbed
        // brass (eff_rough < 0.35), keeping flat housing sides calm and distant rods glint-free.
        float sharp = 1.0 - smoothstep(0.19, 0.35, eff_rough);
        float horizon = smoothstep(-0.20 - 0.35 * eff_rough, 0.20 + 0.35 * eff_rough, d_up);
        vec3 pane_c = min(lace_light.rgb / scale, niche_ref * 6.0)
                    * mix(vec3(0.46, 0.42, 0.30), vec3(1.06, 0.96, 0.82), horizon);
        float in_pane = smoothstep(0.16, 0.36 + 0.28 * eff_rough, abs(d_along) + 0.35 * max(d_up, 0.0))
                      * smoothstep(-0.08, 0.30 + 0.22 * eff_rough, d_out + 0.28 * max(d_up, 0.0))
                      * window_metal.w;
        vec3 front_c = mix(base_niche * 0.88, pane_c, in_pane * mix(0.05, 0.85, sharp));

        float to_win = smoothstep(-0.22 - 0.18 * mat_rough, 0.30 + 0.18 * mat_rough, d_out);
        vec3 env = mix(back_c, front_c, to_win);
        env = mix(env, lining_c, side_w * 0.34);
        // Tight upper-sky / pane rim glint on smooth rubbed bevels and finials.
        float bevel_glint = smoothstep(0.42, 0.85, max(abs(d_along), d_up))
                          * smoothstep(-0.35, 0.15, d_out) * sharp * window_metal.w;
        env += pane_c * (bevel_glint * 0.22 * (1.0 - to_win));
        return env;
    }
    #endif
    #endif

    #ifdef SHARP_BOX
    #ifdef BOX_MAP
    // box_irradiance at h from the box's map: one tap, held half a texel inside the face's cell.
    vec3 box_map_at(vec3 h, vec3 nl) {
        vec2 at, size, extent;
        box_cell(nl, at, size, extent);
        vec2 q = at + clamp(box_face_place(h, nl) / BOX_MAP_TEXEL, vec2(0.5), size - 0.5);
        return textureLod(box_map, q / vec2(textureSize(box_map, 0)), 0.0).rgb;
    }
    #endif

    // The room's radiance seen along r from p (the world's; lp and lr the room's frame): the
    // shell's box met (its four walls, the ceiling, the floor), its surface (box_albedo) lit
    // by the baked light (box_irradiance, with BOX_MAP from its map) and the sun through the
    // windows (box_sun); on the window wall, its three windows as soft rectangles
    // under their arches, their bars at the inner glass, the view out's light (lace_light,
    // back in the room's units) between them, softer the farther and longer up the wall than
    // across it at a grazing look, as a waxed floor's streaks are. After the gilt and brass
    // study's proposal: no cube map.
    // The box's face nl at h (hw the world's), its edges soft_w soft and its sun blur softer.
    vec3 box_face_seen(vec3 h, vec3 hw, vec3 nl, vec2 soft_w, float blur) {
        #ifdef BOX_MAP
        return box_albedo(h, nl, soft_w) * (box_map_at(h, nl) + box_sun(hw, nl, blur));
        #else
        return box_albedo(h, nl, soft_w) * (box_irradiance(h, nl) + box_sun(hw, nl, blur));
        #endif
    }
    // Every edge in it, the windows' and the box's, blurred alike: as wide as the lobe is where
    // it meets the box. win and rect: the window over the box alone and how much it covers.
    vec3 room_seen_parts(vec3 p, vec3 lp, vec3 r, vec3 lr, float alpha, float nov, float px, float least, out vec3 win, out float rect) {
        rect = 0.0;
        float big = 1e6;
        float tx = abs(lr.x) < 1e-4 ? big : ((lr.x > 0.0 ? room_box.y : room_box.x) - lp.x) / lr.x;
        float tz = abs(lr.z) < 1e-4 ? big : ((lr.z > 0.0 ? room_box.w : room_box.z) - lp.z) / lr.z;
        float ty = abs(lr.y) < 1e-4 ? big : ((lr.y > 0.0 ? room_heights.x : shell.z) - lp.y) / lr.y;
        float t = max(min(tx, min(ty, tz)), 0.0);
        vec3 h = lp + lr * t;
        vec3 hw = p + r * t;
        vec3 nl = t == ty ? vec3(0.0, lr.y > 0.0 ? -1.0 : 1.0, 0.0)
                : (t == tx ? vec3(lr.x > 0.0 ? -1.0 : 1.0, 0.0, 0.0) : vec3(0.0, 0.0, lr.z > 0.0 ? -1.0 : 1.0));
        float metre = shell.w;
        // The lobe's widening with distance, at least `least` (0.01, the stove's glaze less),
        // and the pixel's own spread of directions (a grooved panel's normals turn fast), so
        // the edges never alias; longer up the wall than across it at a grazing look.
        float spread = least + 1.2 * alpha + 2.0 * px;
        vec2 soft_w = vec2(1.0, 1.0 + 3.0 * (1.0 - nov)) * (0.01 * metre + t * spread);
        // The windows, on the window wall. Checked before box_face_seen so pixels wholly
        // inside a window (rect > 0.999) skip the wall and corner-edge shading.
        if (t == tz && lr.z < 0.0 && shell.x > 0.5) {
            vec2 soft = soft_w / metre;
            float half_w = shell_niche.x;
            float rise = shell_niche.w;
            float radius = (half_w * half_w + rise * rise) / (2.0 * rise);
            float arch_mid = shell_niche.y + shell_niche.z + rise - radius;
            float along = dot(hw.xz, axes.xy);
            float mid = shell_mids[0];
            for (int i = 1; i < 3; i++) {
                if (float(i) < shell.x && abs(along - shell_mids[i]) < abs(along - mid)) mid = shell_mids[i];
            }
            vec2 w = vec2(along - mid, hw.y - shell.z) / metre;
            float head = arch_mid + sqrt(max(radius * radius - w.x * w.x, 0.0));
            rect = smoothstep(-soft.x, soft.x, half_w - abs(w.x))
                 * smoothstep(-soft.y, soft.y, min(w.y - shell_niche.y, head - w.y));
            if (rect >= 0.001) {
                vec2 nw = -axes.zw;
                float toward = max(dot(r.xz, nw), 1e-3);
                vec3 qg = p + r * ((shell.y + shell_glass.x - dot(p.xz, nw)) / toward);
                vec3 view = lace_light.rgb / max(params.x * shade.w, 1e-3);
                vec3 bars = srgb(paint.rgb) * 0.12;
                vec2 wg = vec2(dot(qg.xz, axes.xy) - mid, qg.y - shell.z) / metre;
                win = mix(bars, view, casement(wg, max(soft.x, soft.y), vec2(0.0)));
                if (rect > 0.999) return win;
            } else {
                rect = 0.0;
            }
        }
        // The face met, then the edge to the next face the ray would meet (a corner, the
        // ceiling's or floor's edge), as soft as the rest: within soft of it, half of each
        // face's light at the edge. A loop, so box_face_seen is compiled once: twice, it
        // spilled the gilt's registers (task 158).
        vec3 c = vec3(0.0);
        vec3 face_h = h;
        vec3 face_hw = hw;
        vec3 face_nl = nl;
        float face_t = t;
        float share = 1.0;
        for (int face = 0; face < 2; face++) {
            c = mix(c, box_face_seen(face_h, face_hw, face_nl, soft_w, face_t * spread), share);
            if (face == 1) break;
            float t2 = max(min(max(tx, ty), min(max(ty, tz), max(tx, tz))), 0.0);
            if (!(t2 < big)) break;
            vec3 nl2 = t2 == ty && t != ty ? vec3(0.0, lr.y > 0.0 ? -1.0 : 1.0, 0.0)
                     : (t2 == tx && t != tx ? vec3(lr.x > 0.0 ? -1.0 : 1.0, 0.0, 0.0) : vec3(0.0, 0.0, lr.z > 0.0 ? -1.0 : 1.0));
            vec3 h2 = lp + lr * t2;
            float d = abs(dot(h2 - h, abs(nl2)));
            float s = nl.y != 0.0 || nl2.y != 0.0 ? soft_w.y : soft_w.x;
            if (!(d < s)) break;
            face_h = h2;
            face_hw = p + r * t2;
            face_nl = nl2;
            face_t = t2;
            share = 0.5 - 0.5 * smoothstep(0.0, s, d);
        }
        if (rect == 0.0) win = c;
        return c;
    }
    vec3 room_seen(vec3 p, vec3 lp, vec3 r, vec3 lr, float alpha, float nov, float px, float least) {
        vec3 win;
        float rect;
        vec3 c = room_seen_parts(p, lp, r, lr, alpha, nov, px, least, win, rect);
        return mix(c, win, rect);
    }

    // What a glossy surface sees along r through a GGX lobe alpha wide: the room seen
    // (room_seen) while the lobe is narrow, toward the room's light that way (room_wide) as
    // the lobe widens. Only the metals, the stove and, without the mirror, the floor
    // (SHARP_BOX): a surface not glossy has px 1, so the rest take room_wide.
    vec3 room_reflection(vec3 p, vec3 lp, vec3 r, float alpha, float nov, float px, float least) {
        float sharp = (1.0 - smoothstep(0.08, 0.45, alpha)) * (1.0 - smoothstep(0.05, 0.2, px));
        if (sharp < 0.001) return room_wide(lp, r);
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        vec3 seen = room_seen(p, lp, r, lr, alpha, nov, px, least);
        if (sharp > 0.999) return seen;
        return mix(room_wide(lp, r), seen, sharp);
    }

    #if defined(REFL_MAP) && defined(ROOM_FLOOR) && defined(SHELL_WINDOWS) && (!defined(FLOOR_REFL) || defined(FLOOR_VIEW_PASS))
    // The coat's GGX lobe (alpha 0.25, the floor's wax) as a linearly transformed cosine (Heitz
    // et al. 2016): M's inverse, its m00, m02, m11 and m20, as quartics in the view's cosine
    // (fitted offline, task 131: within a tenth of the lobe's integral over a window where it
    // counts, its far tails low).
    const vec4 LTC_4 = vec4(-2.82694, -7.63729, 13.60445, 4.30430);
    const vec4 LTC_3 = vec4(2.58863, 8.36570, -37.83626, -5.67428);
    const vec4 LTC_2 = vec4(1.92363, -2.90751, 35.26585, 1.63205);
    const vec4 LTC_1 = vec4(-0.05003, 1.82155, -13.98024, -0.22333);
    const vec4 LTC_0 = vec4(0.43529, 0.50716, 5.02785, -0.08934);
    // The share of the lobe (in its frame: x toward the view, z up) a window's corners a, b, c,
    // d (from p) take in, as Heitz's edge integral.
    // (The angle over its sine, over 2 pi, as the LTC code's rational fit, so no acos.)
    float ltc_edge(vec3 a, vec3 b) {
        float x = dot(a, b);
        float y = abs(x);
        float v = (0.8543985 + (0.4965155 + 0.0145206 * y) * y) / (3.4175940 + (4.1616724 + y) * y);
        float k = x > 0.0 ? v : 0.5 * inversesqrt(max(1.0 - x * x, 1e-7)) - v;
        return (a.x * b.y - a.y * b.x) * k;
    }
    float ltc_quad(vec4 m, vec3 a, vec3 b, vec3 c, vec3 d) {
        mat3 inv = mat3(m.x, 0.0, m.w, 0.0, m.z, 0.0, m.y, 0.0, 1.0);
        a = normalize(inv * a);
        b = normalize(inv * b);
        c = normalize(inv * c);
        d = normalize(inv * d);
        return abs(ltc_edge(a, b) + ltc_edge(b, c) + ltc_edge(c, d) + ltc_edge(d, a));
    }
    // The share of the seen glass's height (vlo.y to vhi.y, metres up from the floor) that a disc
    // on the way hides from p: its middle c (the world's xz), radius rad and height h (metres up).
    // Along p's line to the glass at g (the world's xz), the rays crossing the disc reach the
    // glass in a band of heights; its share is continuous as p moves (a cut of the glass at the
    // band, keeping the larger part, stepped where the part kept changed).
    float disc_hides(vec3 p, vec2 at, vec2 g, vec2 c, float rad, float h, vec2 vlo, vec2 vhi) {
        vec2 dir = g - p.xz;
        vec2 o = p.xz - c;
        float A = dot(dir, dir);
        float B = dot(o, dir);
        float disc = B * B - A * (dot(o, o) - rad * rad);
        if (disc <= 0.0 || h <= at.y) return 0.0;
        float root = sqrt(disc);
        float s1 = max((-B - root) / A, 1e-3);
        float s2 = min((-B + root) / A, 1.0);
        if (s2 <= s1) return 0.0;
        float y0 = at.y + (h - at.y) / s2;
        float y1 = at.y + (h - at.y) / s1;
        return clamp((min(y1, vhi.y) - max(y0, vlo.y)) / (vhi.y - vlo.y), 0.0, 1.0);
    }
    // The view out in the floor's wax: the lobe's mean of the light it takes from the windows'
    // glass, about the reflection r from p. Each window: the glass p sees through the niche's
    // opening, the lobe's share of it, at the outside's radiance at its point nearest r
    // (outside_map), less what the lace and the table's top keep out. The sky by a low sun
    // reaches the floor through the lobe's long reach up and down: the sheen under the windows.
    vec3 floor_view(vec3 p, vec3 r) {
        vec2 nw = -axes.zw;
        float metre = shell.w;
        vec3 v = vec3(-r.x, r.y, -r.z);
        vec4 m = (((LTC_4 * v.y + LTC_3) * v.y + LTC_2) * v.y + LTC_1) * v.y + LTC_0;
        vec3 t1 = normalize(vec3(v.x, 0.0, v.z) + vec3(1e-5, 0.0, 0.0));
        vec3 t2 = vec3(-t1.z, 0.0, t1.x);
        // The glazing's rectangle (room_light::GLAZED_*), metres from each window's middle and
        // the floor, on the outer glass.
        vec2 lo = vec2(-0.49, shell_niche.y + 0.03);
        vec2 hi = vec2(0.49, shell_niche.y + shell_niche.z - 0.06);
        float glass = shell.y + shell_glass.y;
        // What of the glass p sees through the niche's opening at the wall's inner face: its
        // sill, reveals and head carried out to the glass from p (k: the glass's distance over
        // the face's; kl over the lace's plane's).
        float out_p = dot(p.xz, nw);
        float k = (glass - out_p) / max(shell.y - out_p, 0.02 * metre);
        float kl = (glass - out_p) / max(shell.y - shell_glass.z - out_p, 0.02 * metre);
        float py = (p.y - shell.z) / metre;
        vec2 seen_lo = vec2(-shell_niche.x, shell_niche.y);
        vec2 seen_hi = vec2(shell_niche.x, shell_niche.y + shell_niche.z);
        float toward = dot(r.xz, nw);
        vec3 q = p + r * ((glass - out_p) / max(toward, 1e-3));
        vec3 ax = vec3(axes.x, 0.0, axes.y) * metre;
        vec3 sum = vec3(0.0);
        for (int i = 0; i < 3; i++) {
            if (float(i) >= shell.x) break;
            float mid = shell_mids[i];
            vec2 at = vec2((dot(p.xz, axes.xy) - mid) / metre, py);
            vec2 vlo = max(lo, at + (seen_lo - at) * k);
            vec2 vhi = min(hi, at + (seen_hi - at) * k);
            if (vhi.x <= vlo.x || vhi.y <= vlo.y) continue;
            vec3 base = vec3(0.0, shell.z - p.y, 0.0);
            base.xz = axes.xy * mid + nw * glass - p.xz;
            // What the table's top and the chairs' seats hide (discs as the bake's: room_light's
            // under_table, CHAIR_SEAT_UP, render3d's CHAIR_SEAT_RADIUS), along the line to the
            // seen glass's middle.
            vec2 gm = p.xz + base.xz + axes.xy * (0.5 * (vlo.x + vhi.x) * metre);
            float kept = 1.0 - disc_hides(p, at, gm, vec2(0.0, TABLE_Z), table.x, (TABLE_TOP - shell.z) / metre, vlo, vhi);
            if (shell_ends.w > 1.5) {
                kept *= 1.0 - disc_hides(p, at, gm, CHAIR_A.xy, 0.21 * metre, 0.44, vlo, vhi);
                kept *= 1.0 - disc_hides(p, at, gm, CHAIR_B.xy, 0.21 * metre, 0.44, vlo, vhi);
            }
            if (kept < 1e-3) continue;
            // The lace either side, carried out to the glass from its plane: clear between its
            // inner edges at the seen glass's middle height, its open share (LACE_OPEN) past them.
            float edge = lace_edges(at.y + (0.5 * (vlo.y + vhi.y) - at.y) / kl).x;
            float clear = clamp((min(vhi.x, at.x + (edge - at.x) * kl) - max(vlo.x, at.x + (-edge - at.x) * kl)) / (vhi.x - vlo.x), 0.0, 1.0);
            float lets = mix(LACE_OPEN, 1.0, clear) * kept;
            // Its corners from p, in the lobe's frame.
            vec3 c0 = base + ax * vlo.x + vec3(0.0, vlo.y * metre, 0.0);
            vec3 c1 = base + ax * vhi.x + vec3(0.0, vlo.y * metre, 0.0);
            vec3 c2 = base + ax * vhi.x + vec3(0.0, vhi.y * metre, 0.0);
            vec3 c3 = base + ax * vlo.x + vec3(0.0, vhi.y * metre, 0.0);
            float share = ltc_quad(m, vec3(dot(c0, t1), dot(c0, t2), c0.y), vec3(dot(c1, t1), dot(c1, t2), c1.y),
                                      vec3(dot(c2, t1), dot(c2, t2), c2.y), vec3(dot(c3, t1), dot(c3, t2), c3.y));
            if (share < 1e-5) continue;
            // The seen glass's point nearest the reflection, the way the outside is read: the
            // lower sash's and the upper lights' over the transom (outside_map's two halves), by
            // how much of the seen glass is over it.
            vec2 w = clamp(vec2(dot(q.xz, axes.xy) - mid, q.y - shell.z) / metre, vlo, vhi);
            if (toward <= 0.0) w = clamp(vec2(0.0, q.y - shell.z), vlo, vhi);
            vec3 d = base + ax * w.x + vec3(0.0, w.y * metre, 0.0);
            // A window behind the lobe (toward the eye) takes next to nothing of it, where the
            // fit, made for the lobe, takes up to fifteen times too much at a grazing look.
            float behind = smoothstep(-0.7, -0.2, dot(normalize(d.xz), normalize(r.xz + vec2(1e-5, 0.0))));
            // The outside that way, in the table's frame (the plan's: x = -along, y out, up).
            vec3 l = normalize(d);
            float az = (degrees(atan(-dot(l.xz, axes.xy), dot(l.xz, nw))) + 85.0) / 170.0;
            float el = clamp((degrees(asin(clamp(l.y, -1.0, 1.0))) + 30.0) / 120.0, 0.5 / 24.0, 23.5 / 24.0);
            float transom = shell_niche.y + shell_niche.z * 2.0 / 3.0;
            float upper = clamp((vhi.y - max(vlo.y, transom)) / (vhi.y - vlo.y), 0.0, 1.0);
            vec3 seen = mix(texture(outside_map, vec2(az, el * 0.5)).rgb, texture(outside_map, vec2(az, (el + 1.0) * 0.5)).rgb, upper);
            sum += seen * (share * lets * behind);
        }
        return sum;
    }
    #endif

    // The matt-waxed floor's (PHYSICAL_COAT without the mirror), by render3d::floor_box in
    // planar_look: z 0 as room_reflection; 1 the walls, doors and ceiling only by their light
    // that way (room_wide) and the windows' soft shapes over it; w the windows' light in it.
    vec3 floor_reflection(vec3 p, vec3 lp, vec3 r, float alpha, float nov, float px) {
    #ifdef REFL_MAP
        // At a grazing look the wax's lobe is narrow across (about alpha times the look's
        // sine) and long up and down, so one lookup of the map's round lobe spread each window
        // sideways over the whole floor. Four taps up the reflection's own vertical plane, at
        // the GGX slope's quartiles, each as wide as the lobe across and weighted by its
        // Fresnel and masking; none under the floor. Against the GGX integral of the same map
        // (task 131) the floor's error fell from 0.65 to 0.13.
    #ifndef FLOOR_REFL
        if (refl.w > 0.5 && planar_look.z < 0.5)
    #endif
        {
            float a = clamp(alpha, 0.0, 1.0);
            float a2 = a * a;
            vec3 across = normalize(vec3(r.x, 0.0, r.z) + vec3(1e-5, 0.0, 0.0));
            float up = asin(clamp(r.y, -1.0, 1.0));
            vec3 v = vec3(-r.x, r.y, -r.z);
            float narrow = a * 0.7 * clamp(r.y, 0.0, 1.0);
            const float QUARTILES[4] = float[4](-1.1339, -0.2582, 0.2582, 1.1339);
            vec3 sum = vec3(0.0);
            float weight = 0.0;
            for (int i = 0; i < 4; i++) {
                float e = up + 2.0 * atan(a * QUARTILES[i]);
                if (e <= 0.005) continue;
                vec3 l = across * cos(e) + vec3(0.0, sin(e), 0.0);
                float vh = sqrt(max(0.5 + 0.5 * dot(v, l), 0.0));
                float c = sin(e);
                float w = (0.04 + 0.96 * pow(1.0 - vh, 5.0)) * 2.0 * c / (c + sqrt(a2 + (1.0 - a2) * c * c));
                sum += w * refl_look(p, l, narrow, false);
                weight += w;
            }
            vec3 seen = weight > 0.0 ? sum / weight : refl_look(p, r, alpha, false);
        #if defined(ROOM_FLOOR) && defined(SHELL_WINDOWS) && defined(FLOOR_REFL) && !defined(FLOOR_VIEW_PASS)
            seen += texture(floor_view_map, gl_FragCoord.xy / screen.xy).rgb;
        #elif defined(ROOM_FLOOR) && defined(SHELL_WINDOWS)
            seen += floor_view(p, r);
        #endif
            return seen;
        }
    #endif
    #ifndef FLOOR_REFL
        if (planar_look.z < 0.5) return room_reflection(p, lp, r, alpha, nov, px, 0.01);
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        vec3 win;
        float rect;
        room_seen_parts(p, lp, r, lr, alpha, nov, px, 0.01, win, rect);
        return mix(room_wide(lp, r), win * planar_look.w, rect);
    #endif
    }

    // The light tuner's panoramas (render3d::env_pano): the lookup env_pano[0].w along the
    // direction this pixel stands for, from env_pano[0].xyz.
    vec3 env_pano_seen() {
        vec2 uv = gl_FragCoord.xy / screen.xy;
        float lon = (uv.x - 0.5) * 2.0 * PI;
        float lat = (0.5 - uv.y) * PI;
        vec3 d = normalize((env_pano[1].xyz * sin(lon) + env_pano[2].xyz * cos(lon)) * cos(lat) + vec3(0.0, sin(lat), 0.0));
        vec3 q = env_pano[0].xyz;
        vec3 lq = vec3(dot(q.xz, axes.xy), q.y, dot(q.xz, axes.zw));
        vec3 ld = vec3(dot(d.xz, axes.xy), d.y, dot(d.xz, axes.zw));
        float m = env_pano[0].w;
        if (m < 1.5) return sh_eval(d) * params.z;
        if (m < 2.5) return room_wide(lq, d);
        if (m < 3.5) return room_seen(q, lq, d, ld, 0.0, 1.0, 0.0, 0.01);
    #ifdef REFL_MAP
        if (m > 7.5) return refl.w > 0.5 ? refl_seen(q, d, env_pano[1].w) : vec3(1.0, 0.0, 1.0);
    #endif
        return floor_reflection(q, lq, d, env_pano[1].w, 1.0, 0.0);
    }
    #endif

    #if defined(SHELL_WINDOWS) && ((defined(ROOM_METALS) && defined(SHARP_BOX)) || defined(ROOM_PAINT))
    // What the windows' hardware (and the horizontal painted timber sill top) sees along r
    // from p, in the niche outside the room's box: the window's glass where r meets it (the
    // view out's light, the casement's members as the light map has them, blurred as the lobe
    // widens and by the pixel's spread of reflected directions `spread` (radians; over the
    // distance to the glass, not over the slant, which drew a bright ring where the rays turn
    // parallel to it), so a pane's thin rim doesn't go under about a pixel and crawl as the
    // eye moves), the room's wide light elsewhere.
    // Cycles' highlights on the metal and sill are the bright panes beside them.
    vec3 niche_seen(vec3 p, vec3 lp, vec3 r, float alpha, float spread) {
        vec2 nw = -axes.zw;
        float toward = dot(r.xz, nw);
        vec3 wide = room_wide(lp, r);
        if (shell.x < 0.5 || toward < 1e-3) return wide;
        float metre = shell.w;
        float along = dot(p.xz, axes.xy);
        float mid = shell_mids[0];
        for (int i = 1; i < 3; i++) {
            if (float(i) < shell.x && abs(along - shell_mids[i]) < abs(along - mid)) mid = shell_mids[i];
        }
        // Through both casements, each member as deep as it is at this slant (the box between
        // the panes, its lining, takes the grazing rays).
        vec2 slope = vec2(dot(r.xz, axes.xy), r.y) / toward;
        float through = 1.0;
        for (int k = 0; k < 2; k++) {
            float t = (shell.y + (k == 0 ? shell_glass.x : shell_glass.y) - dot(p.xz, nw)) / toward;
            if (t < 0.0) continue;
            vec3 q = p + r * t;
            vec2 w = vec2(dot(q.xz, axes.xy) - mid, q.y - shell.z) / metre;
            through *= casement(w, (0.003 * metre + t * (0.01 + 1.2 * alpha + spread)) / metre, slope);
        }
        vec3 view = lace_light.rgb / max(params.x * shade.w, 1e-3);
    #ifdef ROOM_PAINT
        // On a horizontal satin-painted sill, the window's shaded sash/stiles reflect dark
        // against the bright exterior panes/sky (3–4x the lace's diffuse average), so
        // horizontal brush/grain grooves and hand-planed waviness visibly break up the sheen.
        float sky_lift = mix(0.85, 1.35, smoothstep(0.05, 0.55, r.y));
        vec3 sash_c = wide * 0.30;
        vec3 pane_c = view * (3.6 * sky_lift);
        return mix(wide, mix(sash_c, pane_c, through), window_metal.w * smoothstep(0.02, 0.22, toward));
    #else
        return mix(wide, view, window_metal.w * through);
    #endif
    }
    #endif

    #ifdef PLANAR_FLOOR
    // The floor's mirror (planar_map) along r from p on the floor, a GGX lobe alpha wide, at
    // nov: what the flat floor shows here says how far along the reflection it stands; that
    // point seen along r (each board's own tilt) is mirrored under the floor and found in the
    // map, blurred as wide as the lobe is there (contact sharp, a door's head smeared) and
    // drawn out down the screen by 1 / nov, as a grazing look stretches a waxed floor's
    // reflections into streaks. The blur is five taps down the screen of one mip, the mip
    // chosen from the widths alone, so it grows smoothly with the distance and never jumps
    // as the eye moves (no screen derivatives, no anisotropic filter picking its own taps).
    // a: how much of it lies in the map (the mirror shows only what the screen frames; its
    // edge held a little way past).
    const float PLANAR_LEAST_ACROSS = 3.0;
    const float PLANAR_LEAST_DOWN = 6.0;
    vec4 planar_seen(vec3 p, vec3 r, float alpha, float nov) {
        vec2 uv0 = gl_FragCoord.xy / screen.xy;
        // The distance from a mip over the pixel's neighbours, so the point found doesn't jump
        // where the map's distances do (a door's foot over the wall behind it).
        float t = textureLod(planar_map, uv0, 2.0).a;
        vec3 q = p + r * t;
        vec3 under = vec3(q.x, 2.0 * table.y - q.y, q.z);
        vec4 c = view_proj * vec4(under, 1.0);
        vec2 uv = vec2(0.5, -0.5) * c.xy / max(c.w, 1e-3) + 0.5;
        // The lobe's width where it meets what it shows, in the map's texels.
        float across = 4.0 * alpha * t * planar.z / max(c.w, 1e-3);
        // At least PLANAR_LEAST_ACROSS of the map's texels across and PLANAR_LEAST_DOWN down
        // the screen: it is drawn without antialiasing, so a window's bars a texel or two
        // wide step and flicker as the eye moves under a sharper read. Its texels may be
        // narrower than tall (render3d::planar_size_of): the width down is taken in its own.
        vec2 texel = 1.0 / vec2(textureSize(planar_map, 0));
        float wide = max(across * max(nov, 0.06), PLANAR_LEAST_ACROSS);
        float down = max(across * screen.x * texel.x / (screen.y * texel.y), PLANAR_LEAST_DOWN);
        // A mip whose texel is half the width across and a quarter of the streak's step.
        float lod = clamp(log2(max(wide * 0.5, down * 0.25)), 0.0, planar.w);
        vec3 seen = vec3(0.0);
        for (int k = 0; k < 5; k++) {
            float w = k == 2 ? 3.0 : (k == 1 || k == 3 ? 2.0 : 1.0);
            vec2 at = uv + vec2(0.0, (float(k) - 2.0) * 0.25 * down * texel.y);
            seen += w * textureLod(planar_map, clamp(at, 0.0, 1.0), lod).rgb;
        }
        seen /= 9.0;
        vec2 out_of = max(max(-uv, uv - 1.0), vec2(0.0));
        float a = 1.0 - smoothstep(0.0, 0.1, max(out_of.x, out_of.y));
        // A map read gone wrong never shows as black: the room's box takes its place.
        float y = dot(seen, vec3(0.2126, 0.7152, 0.0722));
        return y >= 0.0 && y <= 1e4 ? vec4(seen, a) : vec4(0.0);
    }
    #endif

    // An albedo made lighter or darker by t.x and greyer or more coloured by t.y about its
    // luminance (a tuner's tint).
    vec3 tinted(vec3 a, vec2 t) {
        float l = dot(a, vec3(0.2126, 0.7152, 0.0722));
        return max(mix(vec3(l), a, t.y), vec3(0.0)) * t.x;
    }

    #ifdef PHYSICAL_COAT
    // A wood stained by its luminance (render3d::Wood, as tools/blender/scene.py's
    // finished_wood): the map's luminance from w[0].w to w[1].w onto the three colours w[0],
    // w[1], w[2], evenly spaced.
    vec3 wood_stained(vec3 a, vec4 w0, vec4 w1, vec4 w2) {
        float t = clamp((dot(a, vec3(0.2126, 0.7152, 0.0722)) - w0.w) / max(w1.w - w0.w, 1e-4), 0.0, 1.0);
        return t < 0.5 ? mix(w0.rgb, w1.rgb, 2.0 * t) : mix(w1.rgb, w2.rgb, 2.0 * t - 1.0);
    }
    #endif

    #ifdef NO_SSAO
    // The bookcases' own shade on the sun (model3d's bookcases.goose): a point inside a
    // case (lp, the room's frame) sees the sun only where the ray to it leaves by the open
    // front, between the case's ends and either side of its middle upright, under the
    // shelf over it, and over the books: a block from the shelf's front back over 55% of
    // its depth, up to 6 cm under the shelf over it (the books' own tops and spines are in
    // it and see the sun as before). The compartments' tops (metres over the
    // floor) and the base's and upper case's depths are bookcases.goose's; a centimetre's
    // penumbra, two over the books' ragged tops.
    const float CASE_TOPS[7] = float[7](0.669, 1.165, 1.562, 1.859, 2.151, 2.438, 2.668);
    float open_case_shade(vec3 lp, vec3 l) {
    #ifdef ROOM_SILL
        return 1.0;
    #else
        if (book_cases.y <= 0.0) return 1.0;
        float m = shell.w;
        float up = (lp.y - shell.z) / m;
        if (up > book_cases.z + 0.01) return 1.0;
        float out_of = (room_box.w - lp.z) / m;
        vec2 lh = vec2(dot(l.xz, axes.xy), dot(l.xz, axes.zw));
        if (-lh.y > 0.0 && out_of > 0.46) return 1.0;
        float d = lp.x - room_doors.x;
        float side = d >= 0.0 ? 1.0 : -1.0;
        float off = (d - side * book_cases.x) / m;
        float half_w = book_cases.y / m;
        float depth = up < 1.165 ? 0.45 : 0.30;
        if (abs(off) <= half_w && out_of <= depth) {
            if (lh.y > -1e-3) return 0.0;
            float s = (depth - out_of) / -lh.y;
            float x = off + lh.x * s;
            float y = up + l.y * s;
            int k = 6;
            for (int i = 5; i >= 0; i--) if (up < CASE_TOPS[i]) k = i;
            float top = CASE_TOPS[k];
            float lit = smoothstep(0.0, 0.01, top - y) * smoothstep(0.0, 0.01, half_w - 0.06 - abs(x));
            float books_back = 0.45 * depth;
            if (out_of < books_back) lit *= smoothstep(-0.02, 0.0, up + l.y * (books_back - out_of) / -lh.y - (top - 0.06));
            if (abs(off) > 0.011) lit *= smoothstep(-0.01, 0.0, x * sign(off) - 0.011);
            return lit;
        }
        // Exterior shadow of the stepped folio base (0.45 m to 1.20 m) and upper case
        // (0.30 m to 2.84 m) onto the hall wall wainscot and floor.
        float qx = d / m;
        float cx = book_cases.x / m;
        vec3 rd = vec3(lh.x, -lh.y, l.y);
        if ((rd.x >= 0.0 && qx > cx + half_w + 0.01) || (rd.x <= 0.0 && qx < -cx - half_w - 0.01)) return 1.0;
        float cx_hit = qx > 0.0 ? (rd.x < 0.0 && qx < cx - half_w ? -cx : cx)
                                : (rd.x > 0.0 && qx > -cx + half_w ? cx : -cx);
        vec3 q = vec3(qx - cx_hit, out_of, up);
        vec3 inv = vec3(abs(rd.x) < 1e-5 ? 1e5 : 1.0 / rd.x, abs(rd.y) < 1e-5 ? 1e5 : 1.0 / rd.y, abs(rd.z) < 1e-5 ? 1e5 : 1.0 / rd.z);
        float c = box_chord(q, inv, vec3(-half_w, 0.0, 0.0), vec3(half_w, 0.45, 1.20), 1e9).x
                + box_chord(q, inv, vec3(-half_w, 0.0, 1.20), vec3(half_w, 0.30, book_cases.z), 1e9).x;
        return 1.0 - smoothstep(0.0, 0.01, c);
    #endif
    }

    // The glazed bookcase's shade on the sun (room_shell's glazed_case, with book_cases.w),
    // in plan metres placed from the room's box (x out from the stove's end, y along it from
    // the hall wall, z up): its base to its doors' face, its ledge to the lip, its upper case
    // to its doors' face and its cornice as boxes; a point outside them lit where the ray to
    // the sun misses all four, a centimetre's penumbra over the length it would run inside; a
    // point inside the upper case (its shelves, books, sides and back) lit only where the ray
    // leaves by a pane (the glass's window either side of the meeting stiles), under the
    // shelf over it at the shelves' front. The numbers are room_shell's (glazed_case.goose),
    // checked by test/model3d/glazed.goose; GLAZED_AT, GLAZED_DEEP, GLAZED_UP and GLAZED_PANE
    // above. GLAZED_IN: the glass, the shelves' front, the back, the inside's half width;
    // GLAZED_TOPS: the inside's floor and the five compartments' tops.
    const vec4 GLAZED_IN = vec4(0.308, 0.292, 0.012, 0.678);
    const float GLAZED_TOPS[6] = float[6](0.968, 1.2415, 1.527, 1.8075, 2.083, 2.3475);
    float glazed_shade(vec3 lp, vec3 l) {
        if (book_cases.w < 0.5) return 1.0;
        float m = shell.w;
        vec3 q = vec3((room_box.y - lp.x) / m, (room_box.w - lp.z) / m, (lp.y - shell.z) / m);
        vec3 d = vec3(-dot(l.xz, axes.xy), -dot(l.xz, axes.zw), l.y);
        float gap = GLAZED_AT.x;
        if ((d.x > 0.0 && q.x > gap + GLAZED_DEEP.y + 0.01) || q.z > GLAZED_UP.w + 0.01) return 1.0;
        float off = q.y - GLAZED_AT.y;
        float half_w = GLAZED_AT.z;
        if (q.x > gap + GLAZED_IN.z && q.x < gap + GLAZED_IN.x && abs(off) < GLAZED_IN.w && q.z > GLAZED_TOPS[0] && q.z < GLAZED_TOPS[5]) {
            if (d.x < 1e-3) return 0.0;
            float to_glass = (gap + GLAZED_IN.x - q.x) / d.x;
            float to_shelf = max(gap + GLAZED_IN.y - q.x, 0.0) / d.x;
            int k = 5;
            for (int i = 4; i >= 1; i--) if (q.z < GLAZED_TOPS[i]) k = i;
            float o = abs(off + d.y * to_glass);
            float zg = q.z + d.z * to_glass;
            return smoothstep(0.0, 0.01, GLAZED_TOPS[k] - (q.z + d.z * to_shelf))
                 * smoothstep(0.0, 0.01, GLAZED_PANE.y - o) * smoothstep(0.0, 0.01, o - GLAZED_PANE.x)
                 * smoothstep(0.0, 0.01, GLAZED_PANE.w - zg) * smoothstep(0.0, 0.01, zg - GLAZED_PANE.z);
        }
        vec3 inv = vec3(abs(d.x) < 1e-5 ? 1e5 : 1.0 / d.x, abs(d.y) < 1e-5 ? 1e5 : 1.0 / d.y, abs(d.z) < 1e-5 ? 1e5 : 1.0 / d.z);
        float y0 = GLAZED_AT.y - half_w;
        float y1 = GLAZED_AT.y + half_w;
        float u0 = y0 + GLAZED_AT.w;
        float u1 = y1 - GLAZED_AT.w;
        float c = box_chord(q, inv, vec3(gap, y0, 0.0), vec3(gap + GLAZED_DEEP.x, y1, GLAZED_UP.x), 1e9).x
                + box_chord(q, inv, vec3(gap, y0, GLAZED_UP.x), vec3(gap + GLAZED_DEEP.y, y1, GLAZED_UP.y), 1e9).x
                + box_chord(q, inv, vec3(gap, u0, GLAZED_UP.y), vec3(gap + GLAZED_DEEP.z, u1, GLAZED_UP.z), 1e9).x
                + box_chord(q, inv, vec3(gap, y0, GLAZED_UP.z), vec3(gap + GLAZED_DEEP.w, y1, GLAZED_UP.w), 1e9).x;
        return 1.0 - smoothstep(0.0, 0.01, c);
    }
    // The tiled stove's direct-sun shadow (room_light::meets_stove, stove.goose): in plan
    // metres from the (0, 0) stove/hall corner, the union of two convex pieces up to
    // STOVE_TOP (3.40 m) cut by the front diagonal (x + y) / sqrt(2) <= 1.209117 + proud:
    // the square behind the returns (x, y <= 1.038823 + proud) and the diagonal band between
    // the sides (|x - y| / sqrt(2) <= 0.48 + proud), with proud = 0.045 below WAIST_HIGH
    // (1.37 m, matching the 4 cm lower body / 5 cm plinth) and 0 above. On ROOM_STOVE, q is
    // offset 8 mm along the geometric normal so exterior faces never self-shadow while the
    // concave return faces are shadowed by the stove's own front/side corner.
    float stove_shade(vec3 lp, vec3 ng, vec3 l) {
    #ifdef ROOM_SILL
        return 1.0;
    #else
        if (stove.y < 0.5) return 1.0;
        float m = shell.w;
        vec3 q = vec3((room_box.y - lp.x) / m, (room_box.w - lp.z) / m, (lp.y - shell.z) / m);
    #ifdef ROOM_STOVE
        q += vec3(-dot(ng.xz, axes.xy), -dot(ng.xz, axes.zw), ng.y) * 0.008;
    #endif
        vec3 d = vec3(-dot(l.xz, axes.xy), -dot(l.xz, axes.zw), l.y);
        if (q.z > 3.41 || (d.y > 0.0 && q.y > 1.28) || (d.x > 0.0 && q.x > 1.28)) return 1.0;
        vec3 inv = vec3(abs(d.x) < 1e-5 ? 1e5 : 1.0 / d.x, abs(d.y) < 1e-5 ? 1e5 : 1.0 / d.y, abs(d.z) < 1e-5 ? 1e5 : 1.0 / d.z);
        float qu = (q.x + q.y) * 0.70710678;
        float du = (d.x + d.y) * 0.70710678;
        float t_est = du < -1e-5 ? max((1.254 - qu) / du, 0.0) : 0.0;
        float proud = (q.z + d.z * t_est) < 1.37 ? 0.045 : 0.0;
        float t_in = 0.0;
        float t_out = 1e5;
        float front = 1.209117 + proud;
        if (abs(du) < 1e-5) {
            if (qu >= front) return 1.0;
        } else {
            float tu = (front - qu) / du;
            if (du < 0.0) t_in = max(t_in, tu); else t_out = min(t_out, tu);
        }
        float back = 1.038823 + proud;
        vec3 t0 = -q * inv;
        vec3 t1 = (vec3(back, back, 3.40) - q) * inv;
        vec3 tn = min(t0, t1), tf = max(t0, t1);
        float c1 = max(min(min(tf.x, tf.y), min(tf.z, t_out)) - max(max(tn.x, tn.y), max(tn.z, t_in)), 0.0);
        float qv = (q.x - q.y) * 0.70710678;
        float dv = (d.x - d.y) * 0.70710678;
        float iv = abs(dv) < 1e-5 ? 1e5 : 1.0 / dv;
        float hw = 0.48 + proud;
        float tv0 = (-hw - qv) * iv, tv1 = (hw - qv) * iv;
        float c2 = max(min(min(tf.z, t_out), max(tv0, tv1)) - max(max(tn.z, t_in), min(tv0, tv1)), 0.0);
        return 1.0 - smoothstep(0.0, 0.01, c1 + c2);
    #endif
    }
    float case_shade(vec3 lp, vec3 ng, vec3 l) { return open_case_shade(lp, l) * glazed_shade(lp, l) * stove_shade(lp, ng, l); }
    #endif

    #ifdef ROOM_WALLS
    // The glazed case's French-polished mahogany (render3d::glazed_wood 2, task 139), as a
    // cabinetmaker of about 1890 laid it: flame veneer book-matched on the doors' fields and
    // the drawers' fronts, quartered ribbon-striped mahogany on the frame, each moulding's
    // grain along it and turning at the mitres (room_shell's glazed_case), the pores filled
    // and the whole under a deep polish. Its wood from its atlas (render3d::bake_case,
    // BAKE_FRAG's case_at, whose constants these are): read with the field's own gradients,
    // its mips filter what a pixel spans.
    const vec2 CASE_ATLAS = vec2(0.512, 0.64);
    const float CASE_GUTTER = 0.008;
    const float CASE_LEAF_TOP = 0.40;
    const float CASE_RIBBON = 0.224;
    // A leaf's period across and up the field's place (room_shell::LEAF_PERIOD): each leaf's
    // book-match seam on a multiple of it, its foot a little over one.
    const float LEAF_PERIOD = 32.0;
    // How much steeper the atlas keeps the polish's slopes with case_veneer (BAKE_FRAG's).
    const float CASE_SLOPE = 8.0;
    // Each field's crop of the continuous flame leaf in the atlas (render3d::case_veneer), by
    // its multiple of LEAF_PERIOD (room_shell::veneer_map: the doors 1 and 3, the drawers 2
    // and 4): signed scale across and up (no horizontal mirroring across the pair), and
    // origin (metres) in the usable leaf area. Each door and drawer reads an independent
    // un-mirrored region of the continuous upright mahogany sheet.
    const vec4 CASE_LEAVES[4] = vec4[4](vec4(0.74, 0.72, 0.200, 0.015), vec4(0.68, 0.80, 0.235, 0.030),
                                        vec4(0.76, -0.74, 0.295, 0.370), vec4(0.66, 0.80, 0.265, 0.220));

    float fbm4(vec2 q) {
        float s = 0.0;
        float a = 0.5;
        for (int i = 0; i < 4; i++) { s += a * vnoise(q); q = q * 2.03 + 17.1; a *= 0.5; }
        return s / 0.9375;
    }
    // The case's own frame at room-local lp: x out from its back, y along the wall from its
    // middle (toward the window wall negative), z up from the floor (metres).
    vec3 case_frame(vec3 lp) {
        float m = shell.w;
        return vec3((room_box.y - lp.x) / m - GLAZED_AT.x, (room_box.w - lp.z) / m - GLAZED_AT.y, (lp.y - shell.z) / m);
    }

    // A century on the case, restrained: the polish rubbed thin on the arrises and where
    // hands go (the drawers' bails, the keyholes, round the upper doors' lock, mostly on the
    // right door's stile, the one that opens), paler and duller there; old wax dark in the mouldings' coves and the corners;
    // the side toward the windows faded a little paler and yellower; dust on the cornice's
    // top. a, rough and coat (its weight and roughness) changed; c the case's frame, fm the
    // field's place (metres).
    // Where hands go on the case (room_shell::glazed_hands_numbers, checked by
    // test/model3d/glazed.goose; metres): the upper lock's keyhole from the middle and its
    // height, the drawers' bails from the middle, the right base door's keyhole from it.
    const vec4 GLAZED_HANDS = vec4(0.02863, 1.32, 0.337, 0.0465);
    void mahogany_age(inout vec3 a, inout float rough, inout vec2 coat, vec3 c, vec3 ng, vec3 p, vec2 fm, float ao) {
        vec3 gx = dFdx(ng);
        vec3 gy = dFdy(ng);
        vec3 px = dFdx(p);
        vec3 py = dFdy(p);
        float span = max(length(px) + length(py), 1e-6) / shell.w;
        float curv = (length(gx) + length(gy)) / span;
        float convex = dot(gx, px) + dot(gy, py);
        float edge = smoothstep(40.0, 200.0, curv);
        float patchy = fbm4(fm * 35.0 + 3.1);
        // (Its paler wood mild: on the pilasters' 6 mm chamfers, a pixel or two wide, a
        // stronger one showed as gold flecks.)
        float worn = edge * step(0.0, convex) * smoothstep(0.45, 0.8, patchy);
        float cove = max(edge * step(convex, 0.0), 1.0 - smoothstep(0.6, 1.0, ao));
        // The hardware's places (GLAZED_HANDS; c.y < 0 the right door).
        float u = abs(c.y);
        vec2 bail = vec2(u - GLAZED_HANDS.z, c.z - 0.766) / vec2(0.075, 0.028);
        float hands = exp(-dot(bail, bail)) * (c.z < 0.84 ? 1.0 : 0.0);
        vec2 key = vec2(c.y + GLAZED_HANDS.w, c.z - 0.43) / 0.025;
        hands = max(hands, 0.8 * exp(-dot(key, key)));
        vec2 dkey = vec2(u - GLAZED_HANDS.z, c.z - 0.798) / 0.018;
        hands = max(hands, 0.7 * exp(-dot(dkey, dkey)));
        // Round the upper doors' lock, on the right door's meeting stile, and a little on the
        // left one's beside it, which a hand steadies.
        vec2 lock = vec2(u - GLAZED_HANDS.x, c.z - GLAZED_HANDS.y) / vec2(0.035, 0.14);
        hands = max(hands, exp(-dot(lock, lock)) * (c.y < 0.0 ? 0.7 : 0.0));
        hands = max(hands, 0.25 * exp(-pow((c.z - GLAZED_HANDS.y) / 0.14, 2.0)) * (1.0 - smoothstep(0.03, 0.05, c.y)) * step(0.0, c.y));
        hands *= 0.6 + 0.4 * patchy;
        // Mahogany in the light goes paler and more golden over the years.
        float fade = 0.35 * smoothstep(-0.8, 0.7, -c.y) * (0.6 + 0.4 * smoothstep(0.5, 2.2, c.z))
                   + 0.35 * max(dot(ng, vec3(axes.z, 0.0, axes.w)), 0.0);
        float dust = smoothstep(0.75, 0.95, ng.y) * (c.z > 2.0 ? 0.35 : 0.08) * (0.7 + 0.6 * patchy);
        a = mix(a, a * vec3(1.45, 1.35, 1.15), fade);
        a = mix(a, a * vec3(1.3, 1.25, 1.15), 0.5 * worn);
        a = mix(a, a * vec3(1.25, 1.2, 1.1), 0.35 * hands);
        a *= mix(1.0, 0.5, 0.8 * cove);
        a = mix(a, vec3(0.16, 0.145, 0.125), dust);
        rough += 0.1 * cove + 0.08 * worn + 0.15 * dust;
        coat.x *= (1.0 - 0.6 * worn) * (1.0 - 0.9 * dust) * (1.0 - 0.3 * hands);
        coat.y += 0.08 * hands + 0.1 * cove + 0.06 * worn;
    }

    // Its patina, baked into the corners' map's second byte (corner_map::patina_at): 128 + 64
    // log2 of what its albedo is multiplied by, its lighter stops a little redder and its darker
    // browner; 0 (the patina off, or the map R8 without it) leaves it.
    vec3 case_patina() {
        vec2 size = vec2(textureSize(corner_map, 0));
        vec2 lo = vec2(mod(v_box.x, 4096.0), floor(v_box.x / 4096.0)) + 0.5;
        vec2 hi = vec2(mod(v_box.y, 4096.0), floor(v_box.y / 4096.0)) + 0.5;
        float b = texture(corner_map, clamp(v_corner * size, lo, hi) / size).g * 255.0;
        float s = (b - 128.0) / 64.0;
        return b < 0.5 ? vec3(1.0) : exp2(s + vec3(0.15, 0.0, -0.15) * s);
    }

    // The case's mahogany at field place f (world units: x across the grain, y along it,
    // room_shell's maps), its band and tone in own: its albedo, the substrate's roughness,
    // the coat's weight and roughness (render3d::case_coat), and the normal's slopes along
    // the field's u and v (the polish's undulations) out. The figured leaves mirrored about
    // their seam, the frame's tile repeating; the gradients those of the place unwrapped.
    // The fibres' lean turns the stripes and the flames lighter and darker as the half way
    // between the eye and the windows tips along the grain: chatoyance, from the map's mips
    // as it fades.
    vec3 mahogany(vec2 f, float own, vec3 ng, vec3 p, float ao, out float rough, out vec2 coat, out vec2 slope) {
        float m = shell.w;
        bool figured = own > 0.9115;
        float tone = clamp((own - (figured ? 0.912 : 0.901)) / 0.010, 0.0, 1.0);
        vec2 fm = f / m;
        vec2 gx = dFdx(fm) / CASE_ATLAS;
        vec2 gy = dFdy(fm) / CASE_ATLAS;
        vec2 uv;
        vec2 flip = vec2(1.0);
        float panel_var = 0.0;
        bool leaves = figured && wood_oak[4].y < 2.25;
        if (figured) {
            float d = mod(f.x + 0.5 * LEAF_PERIOD, LEAF_PERIOD) - 0.5 * LEAF_PERIOD;
            if (leaves) {
                // One continuous un-seamed sheet per panel: distinct crop and whole-panel flip.
                int id = int(clamp(floor((f.x + 0.5 * LEAF_PERIOD) / LEAF_PERIOD) - 1.0, 0.0, 3.0));
                vec4 leaf = CASE_LEAVES[id];
                vec2 q = leaf.zw + vec2(d, mod(f.y, LEAF_PERIOD)) / m * leaf.xy;
                vec2 span = vec2(CASE_ATLAS.x - 2.0 * CASE_GUTTER, CASE_LEAF_TOP - 2.0 * CASE_GUTTER);
                q = clamp(q, vec2(0.0), span);
                flip = vec2(leaf.x < 0.0 ? -1.0 : 1.0, leaf.y < 0.0 ? -1.0 : 1.0);
                panel_var = (id == 0 || id == 3) ? 0.22 : -0.22;
                gx *= abs(leaf.xy);
                gy *= abs(leaf.xy);
                uv = (CASE_GUTTER + q) / CASE_ATLAS;
            } else {
                flip.x = d < 0.0 ? -1.0 : 1.0;
                // Metres out from the seam and up from the leaf's foot.
                vec2 q = vec2(abs(d), mod(f.y, LEAF_PERIOD)) / m;
                uv = (CASE_GUTTER + q) / CASE_ATLAS;
            }
        } else {
            uv = vec2(fm.x, CASE_LEAF_TOP + CASE_GUTTER + mod(fm.y, CASE_RIBBON)) / CASE_ATLAS;
        }
        gx *= flip;
        gy *= flip;
        vec4 a4 = textureGrad(case_albedo, uv, gx, gy);
        vec4 n4 = textureGrad(case_normal, uv, gx, gy);
        // With case_veneer the slopes are kept CASE_SLOPE times steeper: at 8 bits the
        // polish's undulations (a few thousandths) were rounded to one step either way, which
        // broke the room's reflection into blocks.
        slope = (n4.xy * 2.0 - 1.0) * flip / (wood_oak[4].y < 2.25 ? CASE_SLOPE : 1.0);
        float tilt = (n4.z * 2.0 - 1.0) * flip.y;
        // The grain's direction in the world, and the half way between the eye and the
        // windows' side (with the sky's height in it).
        vec3 dpx = dFdx(p);
        vec3 dpy = dFdy(p);
        vec2 dux = dFdx(f);
        vec2 duy = dFdy(f);
        // The turned leaf's grain (case_veneer 2) runs along the field's x, along the wall.
        bool turned = leaves && wood_oak[4].y < 1.9;
        vec3 along = turned ? cross(dpy, ng) * dux.x + cross(ng, dpx) * duy.x : cross(dpy, ng) * dux.y + cross(ng, dpx) * duy.y;
        along /= max(length(along), 1e-6);
        vec3 h = normalize(normalize(eye.xyz - p) + normalize(vec3(axes.z, 0.5, axes.w)));
        float lean = clamp(3.0 * dot(h, along), -1.0, 1.0);
        vec3 a = a4.rgb * (1.0 + 0.3 * tilt * lean);
        if (leaves) {
            a *= 1.0 + panel_var * (n4.w - 0.5);
        }
        // Each piece a shade of its own, a little redder or browner.
        a *= (1.0 + 0.16 * (tone - 0.5)) * vec3(1.0 + 0.08 * (tone - 0.5), 1.0, 1.0 - 0.08 * (tone - 0.5));
        rough = a4.a;
        coat = wood_oak[4].zw;
        mahogany_age(a, rough, coat, case_frame(v_local), ng, p, fm, ao);
        return a * case_patina();
    }
    #endif

    #ifndef NO_SSAO
    #ifndef ROOM_WINDOW
    #ifndef SUN_VIS
    // Prebaked static interior shadow map (render3d::shell_map): doors, architraves,
    // wainscot panelling, brass handles, open/glazed bookcases, and tiled stove. A 5 × 5
    // texel box in 9 hardware PCF taps, clamped 0.5 texels inside the map edges.
    float shell_map_at(vec3 q) {
        if (shell_map[3].x < 0.5) return 1.0;
        vec4 h = vec4(q, 1.0);
        vec3 s = vec3(dot(shell_map[0], h), dot(shell_map[1], h), dot(shell_map[2], h));
        if (abs(s.x) > 0.995 || abs(s.y) > 0.995 || s.z <= 0.0 || s.z >= 1.0) return 1.0;
        vec2 size = vec2(textureSize(shell_depth, 0));
        vec2 uv = vec2(s.x * 0.5 + 0.5, 0.5 - s.y * 0.5) * size;
        float z = min(s.z, 0.9999);
        vec2 base = floor(uv + 0.5);
        vec2 f = uv + 0.5 - base;
        base = (base - 0.5) / size;
        vec3 w0 = vec3(4.0 - 3.0 * f.x, 7.0, 1.0 + 3.0 * f.x);
        vec3 u = vec3((3.0 - 2.0 * f.x) / w0.x - 2.0, (3.0 + f.x) / 7.0, f.x / w0.z + 2.0) / size.x;
        vec3 w1 = vec3(4.0 - 3.0 * f.y, 7.0, 1.0 + 3.0 * f.y);
        vec3 v = vec3((3.0 - 2.0 * f.y) / w1.x - 2.0, (3.0 + f.y) / 7.0, f.y / w1.z + 2.0) / size.y;
        vec3 ux = clamp(vec3(base.x) + u, vec3(0.5 / size.x), vec3((size.x - 0.5) / size.x));
        vec3 vy = clamp(vec3(base.y) + v, vec3(0.5 / size.y), vec3((size.y - 0.5) / size.y));
        float sum = 0.0;
        for (int j = 0; j < 3; j++) {
            for (int i = 0; i < 3; i++) {
                sum += w0[i] * w1[j] * texture(shell_depth, vec3(ux[i], vy[j], z));
            }
        }
        return sum * (1.0 / 144.0);
    }
    #endif
    #endif
    #endif

    // How much of the sky the table's base hides from p on the floor: its drum and each leg
    // as spheres along it (Quilez's sphere occlusion: a sphere of radius r at distance d,
    // as high over p as h, hides r² h / d³ of it), the nearest point of each leg's three
    // pieces taken, so the scroll standing on the floor darkens it most, tight round its toe.
    float base_hides(vec3 p) {
        vec3 a = vec3(p.x, p.y - table.y, p.z - TABLE_Z);
        if (dot(a.xz, a.xz) > 196.0 || a.y > 6.0) return 0.0;
        vec3 drum = vec3(0.0, 4.9, 0.0) - a;
        float hidden = 4.8 * max(drum.y, 0.0) / pow(max(dot(drum, drum), 0.25), 1.5);
        for (int k = 0; k < 4; k++) {
            float ang = 3.14159265 * (0.25 + 0.5 * float(k));
            vec2 dir = vec2(cos(ang), sin(ang));
            vec3 p0 = vec3(dir.x * LEG1.x, LEG1.y, dir.y * LEG1.x);
            vec3 p1 = vec3(dir.x * LEG2.x, LEG2.y, dir.y * LEG2.x);
            vec3 p2 = vec3(dir.x * LEG3.x, LEG3.y, dir.y * LEG3.x);
            float t0 = clamp(dot(a - p0, p1 - p0) / dot(p1 - p0, p1 - p0), 0.0, 1.0);
            float t1 = clamp(dot(a - p1, p2 - p1) / dot(p2 - p1, p2 - p1), 0.0, 1.0);
            vec3 c0 = p0 + (p1 - p0) * t0 - a;
            vec3 c1 = p1 + (p2 - p1) * t1 - a;
            vec3 c = dot(c0, c0) < dot(c1, c1) ? c0 : c1;
            hidden += LEG_HALF * LEG_HALF * max(c.y, 0.0) / pow(max(dot(c, c), 0.36), 1.5);
        }
        return clamp(hidden, 0.0, 0.8);
    }

    // How much of the sky the chair at c hides from p on the floor round its four feet, each
    // a sphere of 22 mm 40 mm up (as base_hides's).
    float chair_hides(vec3 p, vec4 c) {
        vec2 d = p.xz - c.xy;
        if (dot(d, d) > 400.0) return 0.0;
        vec2 q = vec2(abs(c.w * d.x - c.z * d.y), c.z * d.x + c.w * d.y);
        vec2 f = q - CHAIR_FRONT_FOOT;
        vec2 b = q - CHAIR_BACK_FOOT;
        float h = 1.22;
        float r2 = 0.45;
        return r2 * h / pow(dot(f, f) + h * h, 1.5) + r2 * h / pow(dot(b, b) + h * h, 1.5);
    }

    #ifdef ROOM_LACE
    // How much more of the sun the lit lace lets through where it falls on it (window_view.x).
    const float LACE_GLOW = 0.6;
    // The most of the sky the lace sees behind it (room_shell::LACE_SKY_VIEW, its ao).
    const float LACE_SKY_VIEW = 0.6;
    #ifdef LACE_DESCRIBED
    // render3d::LACE_BACK_SCALE: the most of the mean light a vertex's window side takes.
    const float LACE_BACK_SCALE = 8.0;
    #endif
    #endif
    #ifdef ROOM_GLASS
    // c. 1900 hand-blown Baltic manor glass (cylinder/crown glass, task 137):
    // 1. Gentle per-pane low-frequency surface waviness (analytic height gradient, so zero
    //    high-frequency shimmer or banding in motion or at room distance) modulating grazing
    //    reflections and Fresnel.
    // 2. Restrained organic dust & linseed-putty-edge film concentrated near the bevelled
    //    putty fillet edges and pane corners, replacing modern insulated-unit wiping arcs.
    const float GLASS_FILM = 0.0011;
    const float GLASS_SPECK_SUN = 0.0045;
    const float GLASS_WISP_SUN = 0.0022;
    const float GLASS_SUN_FAR = 0.72;
    const float GLASS_TILE_M = 0.512;

    #ifdef GLASS_PHYSICAL
    vec2 glass_octa_uv(vec3 d) {
        d /= abs(d.x) + abs(d.y) + abs(d.z);
        vec2 e = d.y >= 0.0 ? d.xz : (1.0 - abs(d.zx)) * vec2(d.x >= 0.0 ? 1.0 : -1.0, d.z >= 0.0 ? 1.0 : -1.0);
        return e * 0.5 + 0.5;
    }
    vec3 glass_room_refl(vec3 p, vec3 r, float mid) {
        vec3 lp = vec3(dot(p.xz, axes.xy), p.y, dot(p.xz, axes.zw));
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        float big = 1e6;
        float tx = abs(lr.x) < 1e-4 ? big : ((lr.x > 0.0 ? room_box.y : room_box.x) - lp.x) / lr.x;
        float tz = abs(lr.z) < 1e-4 ? big : ((lr.z > 0.0 ? room_box.w : room_box.z) - lp.z) / lr.z;
        float ty = abs(lr.y) < 1e-4 ? big : ((lr.y > 0.0 ? room_heights.x : shell.z) - lp.y) / lr.y;
        float t = max(min(tx, min(ty, tz)), 0.0);
        vec3 d = (p + r * t) - refl.xyz;
        float lod = clamp(0.35, 0.0, max(refl.w - 1.0, 0.0));
        vec3 room_c = textureLod(refl_map, glass_octa_uv(d), lod).rgb;
        // Grazing reflections off the recessed window panes meet the bright white painted
        // niche reveal and folded shutters right beside the glass before entering the room:
        // blending that sunlit reveal reflection here lets the hand-blown cylinder-glass
        // waviness softly ripple the reflected reveal across each pane (as in Kirna Manor).
        if (lr.z > 0.01 && lp.z < room_box.z && shell.x > 0.5) {
            float t_exit = (room_box.z - lp.z) / lr.z;
            float x_exit = abs((lp.x + lr.x * t_exit) - mid) / max(shell.w, 1e-4);
            float hit_rev = smoothstep(shell_niche.x - 0.05, shell_niche.x + 0.06, x_exit);
            if (hit_rev > 0.001) {
                float side_sign = (lp.x + lr.x * t_exit) >= mid ? 1.0 : -1.0;
                vec3 rev_n = vec3(-axes.x * side_sign, 0.0, -axes.y * side_sign);
                float rev_sun = max(dot(rev_n, light_dir.xyz), 0.0);
                // Warm painted reveal/shutter albedo lit by sky bounce and raking sun.
                vec3 rev_col = vec3(0.68, 0.64, 0.57) * (sh_eval(rev_n) * params.z + 0.35 * lace_light.rgb
                               + room_sun_color(room_sun.x) * light_dir.w * rev_sun * 0.45 / PI);
                room_c = mix(room_c, rev_col, hit_rev * 0.82);
            }
        }
        return room_c;
    }
    #endif

    #ifdef CASE_GLASS
    // What the glazed bookcase's glass (room_shell's glazed_case) reflects along r from p: the
    // room where the line meets its box, from the room's reflection (GLASS_PHYSICAL) or its
    // harmonics, and the windows' view out where the line passes a niche's opening at the
    // wall's face and meets the glazing at the glass, the casement's bars and frame left as
    // the room. The windows are the bright streaks such glass shows across a dim library.
    // Under the physical light (but CASE_FLAT_WINDOWS, as before task 146) the glazing shows
    // the view out that way and the lace hangs before it, as refl_wall and refl_lace take them.
    #if defined(GLASS_PHYSICAL) && !defined(CASE_FLAT_WINDOWS)
    #define CASE_VIEW_OUT 1
    #endif
    // The casements' members' share open square on, which outside_map averages in: room_light's
    // PHYSICAL_GLAZING over its two panes' 0.92.
    const float CASE_BARS = 0.815;
    #ifdef CASE_SHARP
    // The room's reflection at uv as textureLod takes it at lod (0 to 1), its first level by a
    // cubic B-spline over 4 x 4 texels in four bilinear taps (Sigg and Hadwiger) in place of the
    // bilinear tap, which steps where the map is magnified (render3d::case_sharp). A
    // Catmull-Rom kept the steps and rang dark beside the lace. The map's outer edge clamps:
    // only a view from high above crosses it, the floor's reflection there (task 146).
    vec3 case_refl_sharp(vec2 uv, float lod) {
        vec2 size = vec2(textureSize(refl_map, 0));
        vec2 st = uv * size - 0.5;
        vec2 i = floor(st);
        vec2 f = st - i;
        vec2 f2 = f * f;
        vec2 f3 = f2 * f;
        vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
        vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
        vec2 w3 = f3 / 6.0;
        vec2 w2 = 1.0 - w0 - w1 - w3;
        vec2 g0 = w0 + w1;
        vec2 g1 = w2 + w3;
        vec2 t0 = (i - 0.5 + w1 / g0) / size;
        vec2 t1 = (i + 1.5 + w3 / g1) / size;
        vec3 sharp = g0.y * (g0.x * textureLod(refl_map, vec2(t0.x, t0.y), 0.0).rgb + g1.x * textureLod(refl_map, vec2(t1.x, t0.y), 0.0).rgb)
                   + g1.y * (g0.x * textureLod(refl_map, vec2(t0.x, t1.y), 0.0).rgb + g1.x * textureLod(refl_map, vec2(t1.x, t1.y), 0.0).rgb);
        return mix(sharp, textureLod(refl_map, uv, 1.0).rgb, lod);
    }
    #endif
    #ifdef CASE_VIEW_OUT
    // The sun's disc as the outside draws it, its lines and colour OUTSIDE_FRAG's (sky_px, CORE;
    // test/model3d/glazed keeps the copies equal): ang the angle from the sun, px a pixel's
    // (degrees).
    const vec3 CORE = vec3(1.0, 0.9529, 0.8392);
    float case_sun_disc(float ang, float px) {
        float edge = max(max(px, 1e-3), sun_disc.z);
        float r = sun_disc.x;
        float disc = 1.0 - smoothstep(r - 0.5 * edge, r + 0.5 * edge, ang);
        float mu = sqrt(max(1.0 - (ang / r) * (ang / r), 0.0));
        disc *= 1.0 - sun_disc.y * (1.0 - mu);
        return disc;
    }
    // The map holds the lace as the room's middle sees it, before the window wall: where the
    // line from there to the box's point h on the wall crosses a panel (lace_edges, each
    // window's two), h is mirrored along the wall about the panel's outer edge, CASE_LACE_CLEAR
    // past it, so the map shows the wall beside the cloth. The lace term draws the cloth where r
    // itself crosses it; a point in a window's opening is the niche's (case_niche).
    const float CASE_LACE_CLEAR = 0.03;
    vec3 case_past_lace(vec3 h) {
        vec2 nw = -axes.zw;
        float start = dot(refl.xz, nw);
        float s = (shell.y - shell_glass.z - start) / (dot(h.xz, nw) - start);
        if (!(s > 0.0 && s < 1.0) || shell.x < 0.5) return h;
        float metre = shell.w;
        vec3 q = refl.xyz + (h - refl.xyz) * s;
        float yl = (q.y - shell.z) / metre;
        if (yl < 0.05 || yl > 3.7) return h;
        vec2 e = lace_edges(yl) + vec2(-CASE_LACE_CLEAR, CASE_LACE_CLEAR);
        float along = dot(q.xz, axes.xy);
        float yh = (h.y - shell.z) / metre;
        for (int i = 0; i < 3; i++) {
            if (float(i) >= shell.x) break;
            float x = (along - shell_mids[i]) / metre;
            float ax = abs(x);
            if (ax <= e.x || ax >= e.y) continue;
            if (abs(dot(h.xz, axes.xy) - shell_mids[i]) / metre < shell_niche.x && yh > shell_niche.y) return h;
            return h + vec3(axes.x, 0.0, axes.y) * (sign(x) * (2.0 * (e.y - ax)) * metre / s);
        }
        return h;
    }
    // The lace's panels as room_shell's curtains hang them: LACE_FOLDS (6) folds holding
    // LACE_FLAT (1.2 m) of cloth across lace_edges, about CASE_LACE_MIDDLE off the wall
    // (LACE_MIDDLE's), each fold its own depth and its phase wandering over the drop
    // (fold_at). Not the gather at the tie.
    const float CASE_LACE_MIDDLE = 0.135;
    // How much more of the room's light a crest takes on its room side than the mean, and a
    // valley less (the lace's fold_hidden), its window side the other way.
    const float CASE_LACE_CREST = 0.3;
    // The reflected lace's light: the sunlit cloth is 6 times the reflected window's sunlit
    // niche and 17 the view out beside it, so it read as a sheet over the books; at this
    // level it is no brighter than the niche, and under the view out where the sun is behind
    // it (2026-12-10).
    const float CASE_LACE_LEVEL = 0.15;
    // The fold's offset into the room at s across a panel (0 its inner edge) and y metres up,
    // -1.3 to 1.3 of the row's depth, panel `seed`'s folds.
    float case_fold(float seed, float s, float y) {
        float k = min(floor(s * 6.0), 5.0);
        float f = s * 6.0 - k;
        float depth = 0.6 + 0.7 * mix(h12(vec2(seed, k)), h12(vec2(seed, k + 1.0)), f);
        float row = floor(y / 0.8);
        float e = smoothstep(0.0, 1.0, y / 0.8 - row);
        vec2 a = vec2(h12(vec2(seed + 10.0, 37.0 * k + row)), h12(vec2(seed + 10.0, 37.0 * k + 37.0 + row)));
        vec2 c = vec2(h12(vec2(seed + 10.0, 37.0 * k + row + 1.0)), h12(vec2(seed + 10.0, 37.0 * k + 38.0 + row)));
        vec2 phase = 0.6 * (mix(a, c, e) - 0.5);
        float v = sin(6.2831853 * (s * 6.0 + mix(phase.x, phase.y, f)));
        float shaped = sign(v) * pow(abs(v), 0.75 + 0.25 * clamp((0.7 - y) / 0.6, 0.0, 1.0));
        return depth * shaped * min(1.0, min(s * 12.0, (1.0 - s) * 12.0));
    }
    // The lace where r from p first meets a panel's folds (fp metres a pixel of the glass):
    // rgb the light its thread sends back along r, as the lace's own shader lights it (the
    // sun through the casements and the trees, window_open, on the fold's facing; the
    // cloth's means on its two sides, more on a fold's crest than in its valley), a its cover
    // there from the lace's mask, denser on the folds' flanks. The line is stepped through the
    // folds' depth a quarter fold at a time, the first crossing taken between two steps on a
    // panel, from either side.
    vec4 case_lace(vec3 p, vec3 r, float toward, float fp) {
        float metre = shell.w;
        vec2 nw = -axes.zw;
        float out_p = dot(p.xz, nw);
        float t_mid = (shell.y - CASE_LACE_MIDDLE * metre - out_p) / toward;
        if (t_mid <= 0.0) return vec4(0.0);
        vec3 hm = p + r * t_mid;
        float ym = (hm.y - shell.z) / metre;
        if (ym < 0.05 || ym > 3.7) return vec4(0.0);
        vec2 e = lace_edges(ym);
        float w = e.y - e.x;
        float gather = 1.2 / max(w, 0.05);
        float rod = smoothstep(0.0, 1.0, clamp((3.66 - ym) / 0.28, 0.0, 1.0));
        float amp = 0.016 + (0.25 * w / 6.0 * sqrt(max(gather * gather - 1.0, 0.0)) - 0.016) * rod;
        float am = dot(hm.xz, axes.xy);
        float mid = shell_mids[0];
        float wi = 0.0;
        for (int i = 1; i < 3; i++) {
            if (float(i) < shell.x && abs(am - shell_mids[i]) < abs(am - mid)) {
                mid = shell_mids[i];
                wi = float(i);
            }
        }
        float reach = 1.3 * amp * metre / toward;
        float t0 = max(t_mid - reach, 0.0);
        float t1 = t_mid + reach;
        float ka = dot(r.xz, axes.xy) / metre;
        int n = int(clamp(ceil(abs(ka) * (t1 - t0) * 24.0 / w), 4.0, 16.0));
        float tp = t0;
        float gp = 0.0;
        bool in_p = false;
        float th = -1.0;
        for (int j = 0; j <= 16; j++) {
            if (j > n) break;
            float t = mix(t0, t1, float(j) / float(n));
            vec3 q = p + r * t;
            float x = (dot(q.xz, axes.xy) - mid) / metre;
            float s = (abs(x) - e.x) / w;
            bool in_now = s >= 0.0 && s <= 1.0;
            float g = in_now ? CASE_LACE_MIDDLE + amp * case_fold(wi * 2.0 + step(0.0, x), s, (q.y - shell.z) / metre)
                               - (shell.y - dot(q.xz, nw)) / metre : -1.0;
            if (in_now && in_p && step(0.0, g) != step(0.0, gp)) {
                th = tp + (t - tp) * gp / (gp - g);
                break;
            }
            tp = t;
            gp = g;
            in_p = in_now;
        }
        if (th < 0.0) return vec4(0.0);
        vec3 q = p + r * th;
        float y = (q.y - shell.z) / metre;
        float x = (dot(q.xz, axes.xy) - mid) / metre;
        float s = clamp((abs(x) - e.x) / w, 0.0, 1.0);
        float seed = wi * 2.0 + step(0.0, x);
        float f = case_fold(seed, s, y);
        float slope = amp * (case_fold(seed, s + 0.01, y) - case_fold(seed, s - 0.01, y)) / (0.02 * w) * sign(x);
        vec3 nr = normalize(vec3(axes.z, 0.0, axes.w) - vec3(axes.x, 0.0, axes.y) * slope);
        float facing = dot(nr, -r);
        float de = max(distance(eye.xyz, p), 1e-3);
        // A pixel's footprint on the cloth, in the mask's tiles: across it the folds gather it
        // and turn it away.
        float foot = fp * (de + th) / de * metre / tile.z;
        vec2 gx = vec2(foot * gather / max(abs(facing), 0.2), 0.0);
        vec2 gy = vec2(0.0, foot * 1024.0 / 1408.0);
        float cover = textureGrad(lace_mask, lace_place(vec2((1.0 - s) * 1.2, y - 0.07) * metre), gx, gy).r;
        float a = 1.0 - pow(1.0 - 0.8 * cover, 1.0 / max(abs(facing), 0.5));
        // The sun from the lace's own plane on, past the casements and the trees: the lace's
        // shadow on itself is the lace shader's thread, not window_open's sheet.
        vec3 l = light_dir.xyz;
        float tl = max((shell.y - shell_glass.z - dot(q.xz, nw)) / max(dot(l.xz, nw), 0.05) - 0.4, 0.0);
        float open = window_open(q + l * tl);
        float sun = mix(mix(1.0 - room.y, 1.0, open), open, window_view.x);
        vec3 light = room_sun_color(room_sun.x) * light_dir.w * sun / PI;
        float crest = clamp(f / 1.3, -1.0, 1.0) * CASE_LACE_CREST;
        vec3 back = max(-dot(nr, l), 0.0) * light + lace_back.rgb * (1.0 - crest);
        vec3 room_lit = max(dot(nr, l), 0.0) * lace_back.w * light + physical.rgb * (1.0 + crest);
        vec3 lit = facing >= 0.0 ? mix(room_lit, back, lace_shade.w) : mix(back, room_lit, lace_shade.w);
        float on = smoothstep(-0.01, 0.01, abs(x) - e.x) * (1.0 - smoothstep(-0.01, 0.01, abs(x) - e.y))
                 * step(0.05, y) * step(y, 3.7);
        return vec4(srgb(lace_thread.rgb) * lit, a * on);
    }
    // The niches' paint (LIGHT's NICHE_ALBEDO), and the shutters folded on each reveal
    // (room_shell's SHUTTER_FROM to SHUTTER_TO metres into the wall, SHUTTER_FRONT +
    // SHUTTER_BACK thick off it; test/model3d/glazed checks them). The middle window's ajar
    // pair is taken as folded.
    const vec3 CASE_NICHE_PAINT = vec3(0.55, 0.5, 0.43);
    const vec4 CASE_SHUTTERS = vec4(0.02, 0.345, 0.058, 0.0);
    // The outer opening (room_shell's WINDOW_GLASS z and w): its depth into the wall and its
    // half width, and the wall's thickness, metres.
    const vec3 CASE_OUTER = vec3(0.65, 0.55, 0.8);
    // The share of the room's light, through the niche's mouth, in what the casements' room
    // faces see (from the middle of the inner glass, 0.4 m in, the mouth 1.3 by 2.5 m: 0.83).
    const float CASE_MEMBERS_ROOM = 0.8;
    // The opening's head at x metres from the window's middle: its segmental arch.
    float case_head(float x) {
        float rise = max(shell_niche.w, 1e-3);
        float radius = (shell_niche.x * shell_niche.x + rise * rise) / (2.0 * rise);
        return shell_niche.y + shell_niche.z + rise - radius + sqrt(max(radius * radius - x * x, 0.0));
    }
    // The sun's share reaching q in a niche, through both casements' glass and members
    // (niche_sun's, without its lobe's spread).
    float case_niche_sun(vec3 q) {
        vec2 nw = -axes.zw;
        float toward = dot(light_dir.xz, nw);
        if (toward < 1e-3) return 0.0;
        float metre = shell.w;
        vec2 slope = vec2(dot(light_dir.xz, axes.xy), light_dir.y) / toward;
        float lets = 1.0;
        for (int k = 0; k < 2; k++) {
            float t = (shell.y + (k == 0 ? shell_glass.x : shell_glass.y) - dot(q.xz, nw)) / toward;
            vec3 e = q + light_dir.xyz * max(t, 0.0);
            float along = dot(e.xz, axes.xy);
            float mid = shell_mids[0];
            for (int i = 1; i < 3; i++) {
                if (float(i) < shell.x && abs(along - shell_mids[i]) < abs(along - mid)) mid = shell_mids[i];
            }
            lets *= casement(vec2(along - mid, e.y - shell.z) / metre, (0.003 * metre + 0.0046 * t) / metre, slope);
        }
        float fresnel = 0.04 + 0.96 * pow(1.0 - toward, 5.0);
        float pane = (1.0 - fresnel) * (1.0 - fresnel);
        return lets * pane * pane;
    }
    // The light leaving the niche's paint at q, facing n, d metres into the wall, as niche_lit
    // and niche_sun_lit take it: the window's light through the glass and the room's through the
    // mouth, each by the share of q's view it fills, the lining across lit as q, and the sun.
    // The glass has no probes: the window's light is the outside's grid straight out
    // (outside_lit), the room's the map's roughest level looking into the room (room_lit).
    vec3 case_niche_lit(vec3 q, vec3 n, float d, vec3 outside_lit, vec3 room_lit) {
        float a = max(shell_glass.x / shell.w - d, 0.0);
        float b = max(d, 0.0);
        float across = mix(2.0 * shell_niche.x, shell_niche.z, abs(n.y));
        float fr = 0.5 - 0.5 * b / sqrt(b * b + across * across);
        float cavity = max(shell_glass.y - shell_glass.x, 0.0) / shell.w;
        float s0 = a / sqrt(a * a + across * across);
        float s1 = (a + cavity) / sqrt((a + cavity) * (a + cavity) + across * across);
        float fo = max(0.5 + 0.5 * s0 - fr, 0.0);
        float phi1 = asin(s1);
        float step_ = (0.5 * PI - phi1) * 0.25;
        float through = 0.0;
        for (int i = 0; i < 4; i++) {
            float phi = phi1 + (float(i) + 0.5) * step_;
            float t = 1.0 - (0.04 + 0.96 * pow(1.0 - sin(phi), 5.0));
            through += 0.5 * cos(phi) * step_ * t * t * t * t;
        }
        float by_cavity = 0.25 * (s1 - s0) * CASE_NICHE_PAINT.g;
        vec3 lit = (through + by_cavity) * outside_lit + fr * room_lit;
        float nol = max(dot(n, light_dir.xyz), 0.0);
        if (nol > 0.0) lit += room_sun_color(room_sun.x) * (light_dir.w * shell_sun.y * nol / PI * case_niche_sun(q + n * 0.01 * shell.w));
        return CASE_NICHE_PAINT * lit / (1.0 - CASE_NICHE_PAINT * fo);
    }
    // What r sees in window `mid`'s niche, entering it at hf on the wall's face (x0, y0 metres
    // from the window's middle and up from the floor; toward r's share out of the wall): the
    // first of the shutters' face on the reveal it heads for (the reveal past them), the sill
    // or the head, lit as case_niche_lit; else the inner casement at the glass, wg on it, the
    // view out between its members, which face the room through the niche's mouth.
    vec3 case_niche(vec3 hf, vec3 r, float toward, float x0, float y0, vec3 view, vec2 wg) {
        float metre = shell.w;
        float ka = dot(r.xz, axes.xy) / toward;
        float ky = r.y / toward;
        float to_side = ka >= 0.0 ? 1.0 : -1.0;
        float d = 1e6;
        vec3 n = -to_side * vec3(axes.x, 0.0, axes.y);
        if (abs(ka) > 1e-5) {
            float ds = (to_side * (shell_niche.x - CASE_SHUTTERS.z) - x0) / ka;
            bool on_shutter = ds <= CASE_SHUTTERS.y && y0 + ky * ds < shell_niche.y + shell_niche.z;
            d = on_shutter ? max(ds, CASE_SHUTTERS.x) : (to_side * shell_niche.x - x0) / ka;
        }
        if (abs(ky) > 1e-5) {
            float dy = ((ky < 0.0 ? shell_niche.y : case_head(x0)) - y0) / ky;
            if (dy < d) {
                d = dy;
                n = vec3(0.0, ky < 0.0 ? 1.0 : -1.0, 0.0);
            }
        }
        vec3 room_lit = textureLod(refl_map, glass_octa_uv(vec3(axes.z, 0.0, axes.w)), refl.w - 1.0).rgb;
        vec3 outside_lit = 0.2 * texture(outside_map, vec2(0.5, 0.5 / 48.0)).rgb + 0.6 * texture(outside_map, vec2(0.5, 0.125)).rgb
                         + 0.2 * texture(outside_map, vec2(0.5, 0.3125)).rgb;
        if (d < shell_glass.x / metre) return case_niche_lit(hf + r * (d * metre / toward), n, d, outside_lit, room_lit);
        // Past the casements the outer opening, narrower, its reveal hiding what is beyond its
        // edge: the step's face at its depth, else the reveal on to the wall's outer face.
        float xo = x0 + ka * CASE_OUTER.x;
        float past = max(abs(xo), abs(x0 + ka * CASE_OUTER.z)) - CASE_OUTER.y;
        float hidden = smoothstep(-0.004, 0.004, past);
        if (hidden > 0.001) {
            bool on_step = abs(xo) > CASE_OUTER.y;
            float dr = on_step ? CASE_OUTER.x : (to_side * CASE_OUTER.y - x0) / ka;
            vec3 nr = on_step ? vec3(axes.z, 0.0, axes.w) : -to_side * vec3(axes.x, 0.0, axes.y);
            view = mix(view, case_niche_lit(hf + r * (dr * metre / toward), nr, dr, outside_lit, room_lit), hidden);
        }
        float glass = casement(wg, 0.012, vec2(0.0));
        vec3 members = CASE_NICHE_PAINT * CASE_MEMBERS_ROOM * room_lit / (1.0 - CASE_NICHE_PAINT * (1.0 - CASE_MEMBERS_ROOM));
        return view * glass + members * (1.0 - glass);
    }
    #endif
    vec3 case_glass_seen(vec3 p, vec3 r, float fp) {
    #ifdef CASE_VIEW_OUT
        // The sun's angle and a pixel's, before any branch.
        float sun_ang = degrees(acos(clamp(dot(r, normalize(light_dir.xyz)), -1.0, 1.0)));
        float sun_px = fwidth(sun_ang);
    #endif
        vec3 lp = vec3(dot(p.xz, axes.xy), p.y, dot(p.xz, axes.zw));
        vec3 lr = vec3(dot(r.xz, axes.xy), r.y, dot(r.xz, axes.zw));
        float big = 1e6;
        float tx = abs(lr.x) < 1e-4 ? big : ((lr.x > 0.0 ? room_box.y : room_box.x) - lp.x) / lr.x;
        float tz = abs(lr.z) < 1e-4 ? big : ((lr.z > 0.0 ? room_box.w : room_box.z) - lp.z) / lr.z;
        float ty = abs(lr.y) < 1e-4 ? big : ((lr.y > 0.0 ? room_heights.x : shell.z) - lp.y) / lr.y;
        float t = max(min(tx, min(ty, tz)), 0.0);
    #ifdef CASE_VIEW_OUT
        vec3 h = case_past_lace(p + r * t);
    #else
        vec3 h = p + r * t;
    #endif
    #if defined(CASE_SHARP)
        vec3 c = case_refl_sharp(glass_octa_uv(h - refl.xyz), case_refl.w);
    #elif defined(GLASS_PHYSICAL)
        vec3 c = textureLod(refl_map, glass_octa_uv(h - refl.xyz), case_refl.w).rgb;
    #else
        // No map: the surface the ray meets, lit by the room's light on it (facing back along
        // the ray) times its albedo: the ceiling's paint, the floor's oak, or the walls'
        // panelling under the wainscot's top and their paper over it.
        float up = (p.y + r.y * t - shell.z) / shell.w;
        vec3 albedo = ty <= min(tx, tz) ? (r.y > 0.0 ? vec3(0.72, 0.69, 0.63) : vec3(0.21, 0.12, 0.065))
                    : (up < room_heights.z ? vec3(0.19, 0.11, 0.06) : vec3(0.15, 0.115, 0.08));
        vec3 c = albedo * sh_eval(-r) * params.z;
    #endif
        vec2 nw = -axes.zw;
        float toward = dot(r.xz, nw);
        if (toward < 1e-3 || shell.x < 0.5) return c;
        float metre = shell.w;
        float out_p = dot(p.xz, nw);
        vec3 hf = p + r * ((shell.y - out_p) / toward);
        vec3 hg = p + r * ((shell.y + shell_glass.x - out_p) / toward);
        float af = dot(hf.xz, axes.xy);
        float ag = dot(hg.xz, axes.xy);
        float yf = (hf.y - shell.z) / metre;
        float yg = (hg.y - shell.z) / metre;
    #ifdef CASE_VIEW_OUT
        // The view out through the glass, added between the members, which the map holds over
        // black: the park's own pictures and sky that way, as the windows show them
        // (outside_pano), past both casements' glass, each keeping back its reflection at r's
        // incidence as the windows' glass does (refl_a); or (case_look.w 0, round 1) the
        // outside's grid (outside_map, the lower sash's or the upper lights' over the transom)
        // past both panes, each pane's two faces taking Schlick's Fresnel over straight on.
        // outside_map holds the bake's light from outside, which the view's pictures show at
        // the light tuner's PHYSICAL_OUTSIDE_SCALE (0.105): through the case's glass it read 5
        // to 14 times the window seen straight that way (task 146's second round).
        float fresnel = 0.04 + 0.96 * pow(1.0 - toward, 5.0);
        vec3 view;
        if (case_look.w > 0.5) {
            float lets = 1.0 - min(0.65 * fresnel, 0.54);
            // The sun's disc where the panorama's sky is open (its alpha), uncapped, as bright as
            // the outside's, the panes and the glass's Fresnel all that dim it.
            vec4 far = textureLod(outside_pano, glass_octa_uv(r), 0.0);
            vec3 sun = case_sun_disc(sun_ang, sun_px) * sun_disc.w * pow((CORE + 0.055) / 1.055, vec3(2.4)) * step(0.0, r.y);
            view = far.rgb + sun * far.a;
            // The maple over it where the line meets its card's plane, at the level a pixel of
            // the glass (fp metres) spans there.
            if (maple_at.z > 0.5) {
                float t_m = (dot(p.xz, axes.zw) - maple_at.x) / toward;
                vec4 hm = vec4(p + r * t_m, 1.0);
                vec2 uv = vec2(dot(hm, maple_u), dot(hm, maple_v));
                if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
                    float de = max(distance(eye.xyz, p), 1e-3);
                    float lod = log2(max(fp * metre * (de + t_m) / de * maple_at.y, 1.0));
                    vec4 m = textureLod(case_maple, uv, lod);
                    view = m.rgb + view * (1.0 - m.a);
                }
            }
            view *= lets * lets;
        } else {
            float az = (degrees(atan(-dot(r.xz, axes.xy), toward)) + 85.0) / 170.0;
            float el = clamp((degrees(asin(clamp(r.y, -1.0, 1.0))) + 30.0) / 120.0, 0.5 / 24.0, 23.5 / 24.0);
            float upper = step(shell_niche.y + shell_niche.z * 2.0 / 3.0, yg);
            float pane = (1.0 - fresnel) * (1.0 - fresnel) / (0.96 * 0.96);
            view = mix(texture(outside_map, vec2(az, el * 0.5)).rgb, texture(outside_map, vec2(az, (el + 1.0) * 0.5)).rgb, upper)
                 * (pane * pane / CASE_BARS);
        }
    #else
        vec3 view = lace_light.rgb / max(params.x * shade.w, 1e-3);
    #endif
    #ifdef CASE_VIEW_OUT
        // A window's niche where r enters it at the wall's face, its outline as soft as a pixel
        // of the glass (fp metres) is wide there.
        float de = max(distance(eye.xyz, p), 1e-3);
        float soft = max(fp * (de + (shell.y - out_p) / toward) / de, 1e-3);
        for (int i = 0; i < 3; i++) {
            if (float(i) >= shell.x) break;
            float x0 = (af - shell_mids[i]) / metre;
            float in_face = smoothstep(-soft, soft, shell_niche.x - abs(x0)) * smoothstep(-soft, soft, yf - shell_niche.y)
                          * smoothstep(-soft, soft, case_head(x0) - yf);
            if (in_face < 0.001) continue;
            c = mix(c, case_niche(hf, r, toward, x0, yf, view, vec2((ag - shell_mids[i]) / metre, yg)), in_face);
        }
    #else
        for (int i = 0; i < 3; i++) {
            if (float(i) >= shell.x) break;
            float mid = shell_mids[i];
            float in_face = step(abs(af - mid) / metre, shell_niche.x) * step(shell_niche.y, yf)
                          * step(yf, shell_niche.y + shell_niche.z + shell_niche.w);
            if (in_face < 0.5) continue;
            c = mix(c, view, casement(vec2((ag - mid) / metre, yg), 0.012, vec2(0.0)));
        }
    #endif
    #ifdef CASE_VIEW_OUT
        // The lace before the windows, its folds met as case_lace takes them, over what is
        // behind.
        vec4 lace = case_lace(p, r, toward, fp);
        c = lace.rgb * (CASE_LACE_LEVEL * lace.a) + c * (1.0 - lace.a);
    #endif
        return c;
    }
    #endif

    // Smooth per-pane hand-blown cylinder-glass normal perturbation in pane-local metres `pm`
    // (pane dimensions `psize`, pixel footprint in metres `fp_m`). Analytic gradient of three
    // low-frequency swells (dominated by the primary cylinder roll, ~0.2–0.9° surface slope)
    // plus a gentle per-pane seating tilt and broad bow, attenuated when wavelengths approach
    // the pixel footprint so motion and room-distance views stay calm.
    // k: x the seating tilt's and the bow's share, y the rolls' (1 each the windows').
    vec3 glass_wave_normal(vec2 pm, vec2 psize, vec3 nf, vec3 u_axis, vec3 seeds, float fp_m, vec2 k) {
        // Gentle per-pane seating tilt (±0.34°), so neighboring panes catch slightly different
        // grazing reflections as in hand-glazed antique windows.
        vec2 tilt = (seeds.xy - 0.5) * 0.012;
        // Very slight kiln-flattening bow across the pane.
        vec2 centered = pm / max(psize, vec2(0.05)) - 0.5;
        vec2 bow = centered * 0.008;
        // Primary near-vertical cylinder roll (wavelength ~0.22–0.32 m).
        float a1 = (seeds.x - 0.5) * 0.40;
        vec2 d1 = vec2(cos(a1), sin(a1));
        float k1 = 2.0 * PI / (0.22 + 0.10 * seeds.y);
        float p1 = dot(pm, d1) * k1 + seeds.z * 2.0 * PI;
        float w1 = smoothstep(0.06, 0.015, fp_m);
        vec2 g1 = d1 * (0.015 * cos(p1) * w1);
        // Secondary gentle oblique swell (wavelength ~0.17–0.26 m).
        float a2 = a1 + 0.85 + 0.55 * seeds.z;
        vec2 d2 = vec2(cos(a2), sin(a2));
        float k2 = 2.0 * PI / (0.17 + 0.09 * seeds.x);
        float p2 = dot(pm, d2) * k2 + seeds.y * 2.0 * PI;
        float w2 = smoothstep(0.045, 0.012, fp_m);
        vec2 g2 = d2 * (0.006 * cos(p2) * w2);
        // Broad gentle diagonal undulation (wavelength ~0.13–0.19 m), faded at room distance.
        float a3 = a1 - 0.70 - 0.45 * seeds.y;
        vec2 d3 = vec2(cos(a3), sin(a3));
        float k3 = 2.0 * PI / (0.13 + 0.06 * seeds.z);
        float p3 = dot(pm, d3) * k3 + seeds.x * 2.0 * PI;
        float w3 = smoothstep(0.032, 0.008, fp_m);
        vec2 g3 = d3 * (0.003 * cos(p3) * w3);
        vec2 slope = (tilt + bow) * k.x + (g1 + g2 + g3) * k.y;
        return normalize(nf + u_axis * slope.x + vec3(0.0, 1.0, 0.0) * slope.y);
    }

    // Restrained organic dust & linseed-putty-edge film: x diffuse edge/corner film coverage,
    // y fine sunlit dust-speck density, z broad calm age-film thickness.
    vec3 glass_dust_factors(vec2 pm, vec2 psize, bool has_pane, vec4 tl) {
        if (!has_pane) return vec3(0.0, tl.g * 0.08, tl.a);
        float dx = min(pm.x, psize.x - pm.x);
        float dy = min(pm.y, psize.y - pm.y);
        float edge_d = min(dx, dy);
        // Soft dusty band along the bevelled putty fillet (0..28 mm) and pooling in corners (0..50 mm).
        float edge_band = 1.0 - smoothstep(0.0, 0.028, edge_d);
        float cx = 1.0 - smoothstep(0.0, 0.052, dx);
        float cy = 1.0 - smoothstep(0.0, 0.052, dy);
        float corner_band = cx * cy;
        // Tight 4 mm putty-lip meniscus right where the painted linseed putty meets the glass.
        float lip = 1.0 - smoothstep(0.0, 0.0045, edge_d);
        // Organic cloudy breakup from glass_tile.r so the edge film reads natural, not geometric.
        float organic = clamp(0.45 + 1.15 * (tl.r - 0.28), 0.15, 1.35);
        float film_edge = (edge_band * edge_band * 0.48 + corner_band * 0.95 + lip * 0.55) * organic;
        float speck_density = tl.g * (0.05 + 0.55 * edge_band + 0.95 * corner_band);
        return vec3(film_edge, speck_density, mix(tl.a, tl.r, 0.35));
    }

    vec3 glass_sun(float ahead, float near_sun, float glass_open, vec4 tl, vec3 dust, float pane_film) {
        float sun = glass_open * near_sun;
        if (sun < 0.001) return vec3(0.0);
        float hg = 0.4375 / pow(1.5625 - 1.5 * ahead, 1.5);
        // Calm broad age film + stronger warm forward-scatter in the dusty putty-edge band.
        float film = window_view.z * pane_film * GLASS_FILM * (1.35 * dust.z + 2.6 * dust.x) * hg / (4.0 * PI);
        // Fine sunlit dust specks and ultra-faint sparse age micro-wisps (replacing modern wiping arcs).
        float specks = window_view.z * pane_film * GLASS_SPECK_SUN * dust.y * hg / (4.0 * PI);
        float wisps = window_view.w * mix(0.35, 1.0, pane_film) * GLASS_WISP_SUN * tl.b * hg / (4.0 * PI);
        return room_sun_color(room_sun.x) * light_dir.w * sun * (film + specks + wisps);
    }
    // Light added over what the glass shows, in the picture's units: linear in the mirror and
    // the HDR target, else the sRGB curve's slope over a bright sky, about a half.
    vec3 added_light(vec3 c) {
    #ifdef LINEAR_OUT
        return c;
    #else
    #ifdef HDR_OUT
        return c;
    #else
        return 0.5 * c * (1.0 - screen.z);
    #endif
    #endif
    }
    #endif

    #if defined(PHYSICAL_COAT) && defined(ROOM_WALLS) && !defined(MIRROR_CHEAP) && !defined(BOX_MAP_BAKE)
    // The wallpaper close up (paper_detail, each 0 off: x the print's engraved lines and edge,
    // y the powder's tone, tarnish and flecks, z the paper's grain, w its relief): the print a
    // bronze powder on a grained paper. uv is the mask's (a tile 1), m its value there. The grain is the mask's G (render3d::paper_grain), read at the mask's scale for
    // the paper's mottle and PAPER_FINE times finer for its fibre. All of it fades out as a
    // texel of the mask falls under a pixel, so from the room's distance the print is as flat
    // as before.
    const float PAPER_FINE = 6.0;
    // The tarnished powder, a share of the print's colour (linear).
    const vec3 PAPER_TARNISH = vec3(0.8, 0.68, 0.5);
    // The print's relief and the paper's at relief 1 (metres).
    const float PRINT_RELIEF = 40e-6;
    const float GRAIN_RELIEF = 20e-6;
    void paper_close(vec3 p, vec3 ng, vec2 uv, float m, float pm, inout vec3 albedo, inout float rough, inout float metal,
                     inout float gloss, inout vec3 n) {
        vec2 tx = dFdx(uv) * 1024.0;
        vec2 ty = dFdy(uv) * 1024.0;
        float near = clamp(1.0 - 0.5 * log2(max(max(dot(tx, tx), dot(ty, ty)), 1e-8)), 0.0, 1.0);
        if (near <= 0.0) return;
        vec4 d = paper_detail * near;
        float coarse = texture(paper_mask, uv).g - 0.5;
        float fine = texture(paper_mask, uv * PAPER_FINE + 0.37).g - 0.5;
        // The print's outline drawn sharp, the mask's soft edge cut at 0.4 over a pixel, as a
        // block's print is; inside it the engraving, the mask's own lines deepened about the
        // print's mean (0.85), so it stays as bright, away from the outline only (by the mask
        // two mips up), whose soft ramp would read as a dark blurred band. Below the cut the
        // mask's faint mottle of the ground is kept, and near the print, where the mask's values
        // are its soft edge, their mean on the ground, 0.03, instead.
        float cut = max(0.75 * fwidth(m), 0.02);
        float wide = textureLod(paper_mask, uv, 1.5).r;
        float tone = mix(0.8, clamp(0.85 + 2.2 * (m - 0.85), 0.15, 1.0), smoothstep(0.45, 0.75, wide));
        float mottle = mix(min(m, 0.08), 0.03, smoothstep(0.1, 0.3, wide));
        float ink = mix(m, max(smoothstep(0.4 - cut, 0.4 + cut, m) * tone, mottle), d.x);
        // The powder: its tone a little uneven where it lies thicker or thinner, a little
        // tarnished browner in the mottle's low patches, burnished to small pale flecks on the
        // paper's highest tops.
        float tarnish = clamp(-2.0 * coarse, 0.0, 1.0) * 0.2 * d.y;
        float burnish = smoothstep(0.33, 0.45, fine) * d.y;
        vec3 print = srgb(gold.rgb) * (1.0 + d.y * (0.1 * coarse + 0.2 * fine)) * mix(vec3(1.0), PAPER_TARNISH, tarnish);
        print = mix(print, min(srgb(gold.rgb) * 1.6, vec3(1.0)), burnish);
        // The ground's mottle and grain, and a few pale flecks in it.
        float fleck = smoothstep(0.4, 0.48, fine) * d.z;
        vec3 ground = srgb(paper.rgb) * (1.0 + d.z * (0.35 * fine + 0.45 * coarse) + 0.5 * fleck);
        albedo = mix(ground, print, ink);
        rough = mix(paper.a, gold.a + d.y * (0.15 * tarnish - 0.08 * burnish + clamp(-0.3 * fine, -0.05, 0.15)), ink);
        metal = ink * pm;
        gloss = metal;
        // The relief: the print stands on the paper (by the mask as it is, whose soft edge
        // turns the normal smoothly), the paper's grain under both.
        float h = (d.w * PRINT_RELIEF * m + d.z * GRAIN_RELIEF * 2.0 * fine) * shell.w;
        vec3 dpx = dFdx(p);
        vec3 dpy = dFdy(p);
        vec3 r1 = cross(dpy, ng);
        vec3 r2 = cross(ng, dpx);
        float det = dot(dpx, r1);
        vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
        n = normalize(abs(det) * ng - grad);
    }
    #endif

    #if !defined(MIRROR_CHEAP) && !defined(BOX_MAP_BAKE) && !defined(NICHE_MAP_BAKE)
    void main() {
    #ifdef FLOOR_VIEW_PASS
        {
            // The view out in the wax along the flat floor's reflection (floor_view_pass).
            vec3 v = normalize(eye.xyz - v_world);
            result = vec4(floor_view(v_world, reflect(-v, vec3(0.0, 1.0, 0.0))), 1.0);
            return;
        }
    #endif
    #if defined(ROOM_FLOOR) && defined(SHARP_BOX) && !defined(FLOOR_REFL)
        if (env_pano[0].w > 0.5 && (env_pano[0].w < 4.5 || env_pano[0].w > 7.5)) {
            result = room_out(env_pano_seen() * params.x * shade.w, 1.0);
            return;
        }
    #endif
        vec3 p = v_world;
        vec3 ng = normalize(v_normal);
    #ifdef SUN_VIS_PASS
        {
            // The sun's visibility pass (render3d_gpu::sun_vis_pass): the sun block below,
            // open times kept, nothing else; the floor's pieces as their own shaders have it.
    #ifdef FLOOR_SHADE
            result = vec4(0.0, 0.0, 0.0, 1.0);
            return;
    #endif
            vec3 l = light_dir.xyz;
    #ifdef FLOOR_NO_TABLE
            float table_kept = 1.0;
    #else
            float table_kept = table_map[3].x > 0.5 ? table_map_at(p + ng * 0.06) : table_shade(p, l);
    #endif
            float kept = dot(ng, l) > 0.0 ? table_kept : 0.0;
            float open = kept > 0.0 ? window_open(p) : 0.0;
            if (open * kept > 0.0) kept *= shell_map_at(p + ng * (0.06 + 0.08 * (1.0 - clamp(dot(ng, l), 0.0, 1.0))));
            result = vec4(open * kept, 0.0, 0.0, 1.0);
            return;
        }
    #endif
        float kind = floor(v_extra.y + 0.001);
        float own = v_extra.y - kind;
        // The windows' hardware: brass with its fraction about a half (room_shell::WINDOW_HARDWARE).
    #ifdef ROOM_BOOKS
        const bool window_hw = false;
    #else
        bool window_hw = kind > 11.5 && kind < 12.5 && own > 0.25;
    #endif
        // ao: what the mesh and the analytic terms know of the indirect light hidden; fine:
        // the surface's own narrow lines (the floor's joints, the plinth's lip), which the
        // half-size occlusion can't see; screen_ao: the screen's occlusion (SSAO_FN).
        float ao = clamp(v_extra.x, 0.0, 1.0);
        float fine = 1.0;
    #ifndef ROOM_FLOOR
        float screen_ao = ssao_at(p);
    #endif
    #ifdef PLANAR_FLOOR
        // The floor's mirror on this board: its own wax, none in the joints.
        float wax = 1.0;
        // The wax's film over the boards: it follows each board's tilt and cup, and only a
        // little of the grain's relief, which it fills.
        vec3 n_film = ng;
        float dull = 0.0;
    #elif defined(ROOM_FLOOR) && defined(PHYSICAL_COAT)
        // Without the mirror the room's box is seen through the same film.
        vec3 n_film = ng;
    #endif
    #ifdef ROOM_WINDOW
        // Blend over the scene using premultiplied colour.
        vec3 v = normalize(eye.xyz - p);
        vec3 nf = dot(ng, v) >= 0.0 ? ng : -ng;
        vec3 c;
        float a;
    #ifdef ROOM_GLASS
        // Light the glass adds over what is behind it, its coverage unchanged.
        vec3 added = vec3(0.0);
    #ifdef CASE_GLASS
        {
            // The glazed bookcase's glass (room_shell's glazed_case): plain old crown glass
            // indoors, wiped, no sun's film. Its two faces reflect the room (case_glass_seen)
            // by Fresnel, and pass the rest less a little the glass keeps: the books behind
            // dimmed by about a tenth, more at a slant. Each pane a little wavy and tilted by
            // its own random (own), so the windows' streaks waver from pane to pane; the waves
            // fade where a pixel spans them.
            float metre = shell.w;
            float fp = length(fwidth(v_local)) / metre;
    #if !defined(GLASS_PHYSICAL) || defined(CASE_PLAIN_GLASS)
            vec2 q = v_uv / metre;
            vec3 t_dir = normalize(cross(vec3(0.0, 1.0, 0.0), nf));
            float ang = 6.2832 * own;
            vec2 d1 = vec2(cos(0.3 * ang), sin(0.3 * ang));
            vec2 d2 = vec2(-d1.y, d1.x);
            float w1 = 1.0 - smoothstep(0.015, 0.05, fp);
            vec2 slope = (vec2(fract(own * 7.31), fract(own * 3.17)) - 0.5) * 0.006
                       + w1 * (d1 * (0.004 * cos(dot(q, d1) * 23.0 + 9.0 * own))
                             + d2 * (0.0025 * cos(dot(q, d2) * 37.0 + 5.0 * own)));
            vec3 n = normalize(nf + t_dir * slope.x + vec3(0.0, slope.y, 0.0));
            vec3 r = reflect(-v, n);
            float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
            float refl_r = 2.0 * f / (1.0 + f);
            float through = (1.0 - refl_r) * 0.965;
            a = 1.0 - through;
            // A faint film the room's light catches, so the glass reads where it reflects
            // little.
            vec3 film = 0.004 * sh_eval(nf) * params.z;
            c = (case_glass_seen(p, r, fp) * refl_r + film) / a;
    #else
            // Under the physical light (task 146): drawn plate glass, near flat: the windows'
            // cylinder glass (glass_wave_normal) with its seating tilt and bow at case_look.y and
            // its rolls at case_look.x, in the pane's own metres from its corner by the meeting
            // stile (GLAZED_PANE's window); the dust the windows' wiped inner panes keep along the
            // putty and in the corners (glass_dust_factors, case_look.z of the outer panes'), in
            // the room's light; the two faces' reflection at case_refl.x of their Fresnel, no
            // more than case_refl.y.
            float along = (room_box.w - dot(p.xz, axes.zw)) / metre - GLAZED_AT.y;
            float up = (p.y - shell.z) / metre;
            vec2 psize = GLAZED_PANE.yw - GLAZED_PANE.xz;
            vec2 pm = vec2(abs(along) - GLAZED_PANE.x, up - GLAZED_PANE.z);
            vec3 seeds = vec3(own, fract(own * 7.31), fract(own * 3.17));
            vec4 tl = texture(glass_tile, vec2(along, up) / GLASS_TILE_M + seeds.xy);
            vec3 n = glass_wave_normal(pm, psize, nf, vec3(axes.z, 0.0, axes.w), seeds, fp, case_look.yx);
            vec3 r = reflect(-v, n);
            float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
            float refl_r = min(case_refl.x * 2.0 * f / (1.0 + f), case_refl.y);
            vec3 dust = glass_dust_factors(pm, psize, true, tl);
            float dust_a = clamp((0.055 * dust.x + 0.050 * dust.y) * window_view.z * case_look.z, 0.0, 0.11);
            vec3 dust_col = vec3(0.86, 0.80, 0.70) * sh_eval(nf) * params.z;
            float through = (1.0 - refl_r) * (1.0 - dust_a) * 0.965;
            a = 1.0 - through;
            vec3 film = 0.004 * case_refl.z * sh_eval(nf) * params.z;
            c = (case_glass_seen(p, r, fp) * refl_r + dust_col * dust_a * (1.0 - refl_r) + film) / a;
    #endif
        }
    #else
        float metre = shell.w;
        float along = dot(p.xz, axes.xy);
        float into = dot(p.xz, axes.zw);
        bool has_pane = v_extra.x >= 2.0;
        vec2 psize = has_pane ? vec2(floor(v_extra.x) / 200.0, fract(v_extra.x) * 4.0) : vec2(0.5, 0.6);
        vec2 pm = clamp(v_uv, 0.0, 1.0) * psize;
        // Stable per-pane seed from the pane's room-space centre and casement depth.
        vec2 pane_key = has_pane
            ? vec2(floor((v_local.x + (v_uv.x - 0.5) * psize.x * metre) / (0.04 * metre) + 0.5),
                   floor((v_local.y - (v_uv.y - 0.5) * psize.y * metre) / (0.04 * metre) + 0.5))
            : vec2(0.0);
        float sheet_id = floor(into * 8.0 / metre);
        vec3 pane_seeds = vec3(window_hash(pane_key + vec2(sheet_id * 13.0, 1.7)),
                               window_hash(pane_key.yx + vec2(3.1, sheet_id * 17.0)),
                               window_hash(pane_key + vec2(7.3, sheet_id * 23.0)));
        // Sample the antique glass surface tile once (uniform derivatives before any branch).
        vec2 tile_at = vec2(along, p.y - shell.z) / (metre * GLASS_TILE_M) + pane_seeds.xy;
        vec4 tl = texture(glass_tile, tile_at);
        float fp_m = length(fwidth(v_local)) / max(metre, 1e-4);
        // Gentle per-pane hand-blown waviness perturbing the reflection normal and Fresnel.
        vec3 u_axis = vec3(axes.x, 0.0, axes.y);
        vec3 n_wave = glass_wave_normal(pm, psize, nf, u_axis, pane_seeds, fp_m, vec2(1.0));
        float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(n_wave, v), 0.0, 1.0), 5.0);
        vec3 refl_dir = reflect(-v, n_wave);
    #ifdef GLASS_PHYSICAL
        float win_mid = shell_mids[0];
        for (int i = 1; i < 3; i++) if (abs(along - shell_mids[i]) < abs(along - win_mid)) win_mid = shell_mids[i];
        vec3 refl_c = glass_room_refl(p, refl_dir, win_mid);
    #else
        vec3 refl_c = sh_eval(refl_dir) * params.z;
    #endif
        float refl_a = clamp(0.65 * fres, 0.0, 0.54);
        // Outer casement faces weather/pollen and carries most of the dust film; the sheltered
        // inner casement (MAT_GLASS + 0.25) is regularly wiped and keeps only a faint trace.
        float pane_film = own > 0.125 ? 0.30 : 1.0;
        // Restrained organic dust & putty-edge film near the bevelled putty fillet and corners.
        vec3 dust = glass_dust_factors(pm, psize, has_pane, tl);
        float dust_a = clamp((0.055 * dust.x + 0.050 * dust.y) * window_view.z * pane_film, 0.0, 0.11);
        float ahead = clamp(dot(v, -light_dir.xyz), -1.0, 1.0);
        float near_sun = smoothstep(GLASS_SUN_FAR, GLASS_SUN_FAR + 0.12, ahead);
        bool need_dust_sun = window_view.z > 0.0 && (dust.x + dust.y) > 0.02;
        bool need_glass_sun = (window_view.z + window_view.w) > 0.0 && near_sun > 0.0;
        float glass_open = (need_dust_sun || need_glass_sun) ? window_open(p) : 0.0;
        // Warm ambient light on the dusty putty-edge film (subtle milky-warm scatter in the
        // niche's light, catching warm sun and tree shadows when directly lit).
        vec3 dust_col = vec3(0.86, 0.80, 0.70) * (sh_eval(nf) * params.z + 0.16 * lace_light.rgb);
        dust_col += vec3(0.95, 0.86, 0.72) * room_sun_color(room_sun.x) * light_dir.w * glass_open * (0.075 * dust.x + 0.12 * dust.y) / PI;
        a = clamp(refl_a + dust_a * (1.0 - refl_a), 0.0, 0.56);
        c = a > 1e-4 ? (refl_c * refl_a + dust_col * dust_a * (1.0 - refl_a)) / a : refl_c;
        if (need_glass_sun) added = glass_sun(ahead, near_sun, glass_open, tl, dust, pane_film);
    #endif
    #else
        // The lace: its coverage, denser where the eye looks through it at a slant (the
        // folds' flanks); lit from the room's side, and through from the window's: the
        // sun on its back with the bars' and leaves' shadows, scattered forward where
        // its thin parts stand between the eye and the sun (Henyey-Greenstein, g 0.5,
        // over even scattering), and the sky and park behind the niche, as much of
        // them as it sees (v_extra.x).
        vec2 lg = vec2(1.0, -1024.0 / 1408.0) / tile.z;
        vec2 lp = lace_place(v_uv);
        vec2 gx = dFdx(v_uv) * lg;
        vec2 gy = dFdy(v_uv) * lg;
        // The hem's tips reach the mask's bottom edge, which the repeating sampler joins to
        // the pattern's dense top row: a footprint (mip or anisotropic taps) over that edge
        // drew a thin light line under the hem, and the cloth past the last row, held to it,
        // drew the tips on down. So the footprint is held inside the edge, and nothing past
        // the last row is drawn (2026-11-23).
        float edge = (1.0 - lp.y) * 1408.0;
        float reach = max(length(gx * vec2(1024.0, 1408.0)), length(gy * vec2(1024.0, 1408.0)));
        float hold = lp.y > 1024.0 / 1408.0 ? clamp(edge / max(reach, 1e-6), 0.0, 1.0) : 1.0;
        float cover = textureGrad(lace_mask, lp, gx * hold, gy * hold).r;
        if (cover < 0.02 || (0.375 * tile.z - v_uv.y) / tile.z > 0.3745) discard;
        a = 1.0 - pow(1.0 - 0.8 * cover, 1.0 / max(abs(dot(nf, v)), 0.5));
        vec3 l = light_dir.xyz;
        vec3 light = room_sun_color(room_sun.x) * light_dir.w;
        // The sun on its back, the bars' and leaves' shadows on it: as the room's shade
        // lifts them, or with window_view.x their own, full, and the lit cloth glowing
        // (LACE_GLOW more of the sun through where it falls).
        float open = room.y > 0.0 ? window_open(p) : 1.0;
        float sun = mix(mix(1.0 - room.y, 1.0, open), open, window_view.x);
        float glow = 1.0 + window_view.x * LACE_GLOW * open;
        float ahead = clamp(dot(v, -l), -1.0, 1.0);
        float hg = 0.75 / pow(1.25 - ahead, 1.5);
        vec3 through = shell_glass.w * (max(-dot(nf, l), 0.0) * sun * glow * light / PI * (1.0 + lace_light.w * (1.0 - cover) * hg)
                                        + lace_light.rgb * ao);
        // The room's fill, less in the shade, where neither the sun nor the sky behind
        // the niche (ao over its most, LACE_SKY_VIEW) reaches it, and less in the folds'
        // valleys (v_corner.x: what the folds beside it hide, room_shell::fold_hidden).
        float reached = max(open, clamp(ao / LACE_SKY_VIEW, 0.0, 1.0));
        float fill = mix(lace_shade.x, 1.0, reached) * (1.0 - lace_shade.y * clamp(v_corner.x, 0.0, 1.0));
        vec3 room_side = (sh_eval(nf) * params.z + shade.rgb) * fill;
        // With lace_shade.z the room's light as the probes have it before the lace, less
        // what the folds beside it hide.
        if (lace_shade.z > 0.5) room_side = physical.rgb * (1.0 - clamp(v_corner.x, 0.0, 1.0));
        vec3 front = max(dot(nf, l), 0.0) * sun * light / PI + room_side * ssao_kept(screen_ao);
        c = srgb(lace_thread.rgb) * (front + through);
    #ifdef LACE_DESCRIBED
        // With lace_shade.w the lace as model3d's room_light describes it (task 124): its thread
        // scatters its albedo, lace_shade.w of it on through the cloth and the rest back. The
        // light on its two sides is each vertex's share of the cloth's mean (physical, lace_back;
        // render3d::lace_on_vertices): on its room side in v_corner.y, on its window side in
        // the fraction of v_extra.y, over LACE_BACK_SCALE; and the sun, on its room side through
        // the cloth (lace_back.w).
        if (lace_shade.w > 0.0) {
            float back_share = LACE_BACK_SCALE * (v_extra.y - floor(v_extra.y + 0.001));
            // Its room side faces into the room, whichever side the eye sees: a fold's flank
            // seen at a slant can show its window side, lit by the sun straight.
            vec3 nr = dot(ng, vec3(axes.z, 0.0, axes.w)) >= 0.0 ? ng : -ng;
            vec3 back = max(-dot(nr, l), 0.0) * sun * light / PI + lace_back.rgb * back_share;
            vec3 room_lit = max(dot(nr, l), 0.0) * sun * lace_back.w * light / PI + physical.rgb * v_corner.y;
            c = srgb(lace_thread.rgb) * (dot(nr, v) >= 0.0 ? mix(room_lit, back, lace_shade.w) : mix(back, room_lit, lace_shade.w));
        }
    #endif
    #endif
        result = room_out(c * params.x * shade.w, a);
    #ifdef ROOM_GLASS
        result.rgb += added_light(added * params.x * shade.w);
    #endif
    #ifdef ROOM_VIEWS
        if (ssao.y > 0.5 && ssao.y < 2.5) result = vec4(vec3(ssao.y > 1.5 ? ssao_kept(screen_ao) : screen_ao) * a, a);
    #endif
    #else
        vec3 albedo;
        float rough;
        float metal = 0.0;
        // How much of the surface's dielectric reflection is kept: 0 on a matt one, whose
        // light is all diffuse (the wallpaper's ground under PHYSICAL_COAT).
        float gloss = 1.0;
        bool paper_matt = false;
        // The stove's relief's normals' spread within a texel or two (its mips' difference).
        float relief_var = 0.0;
    #ifdef PHYSICAL_COAT
        // The wood's own clear coat over its base's lobe (render3d::Wood's finish): its weight,
        // 0 none, and roughness.
        float coat_w = 0.0;
        float coat_r = 0.0;
        // How much the coat's lobe widens by the pixel's spread of normals (the glazed case's
        // walnut: 1, its flutes and arrises turn under a pixel).
        float coat_aa = 0.0;
        // The normal the coat reflects along there (walnut_normal).
        vec3 n_coat = ng;
    #endif
        vec3 n = ng;
        vec3 u_dir = vec3(axes.x, 0.0, axes.y);
        vec3 v_dir = vec3(axes.z, 0.0, axes.w);
    #ifdef ROOM_FLOOR
        {
            // The floor.
            vec2 uv = v_uv;
            float w = plank.x;
            Plank pk = plank_at(uv / w);
            vec2 id = pk.id + vec2(0.0, 977.0 * pk.up);
            float flip_a = h12(id * 1.7 + 1.2) < 0.5 ? 1.0 : -1.0;
            float flip_l = h12(id * 2.3 + 7.7) < 0.5 ? 1.0 : -1.0;
            // Its place in the floor's field: a strip, a place along it, mirrored.
            float len = plank.y * w;
            float strip = floor(h12(id + 3.1) * FLOOR_STRIPS);
            float fa = flip_a > 0.0 ? pk.across : 1.0 - pk.across;
            float fl = flip_l > 0.0 ? pk.along : plank.y - pk.along;
            vec2 fp = vec2((strip + fa) * w, 0.1 + h12(id + 9.4) * (place.z - len - 0.2) + fl * w);
            // The field's gradients from the floor's, turned into the plank's frame, so the
            // filter has no seam where one plank meets the next.
            vec2 dx = dFdx(uv);
            vec2 dy = dFdy(uv);
            vec2 ax = vec2(dx.x - dx.y, dx.x + dx.y) * 0.70710678;
            vec2 ay = vec2(dy.x - dy.y, dy.x + dy.y) * 0.70710678;
            vec2 sgn = vec2(flip_a, flip_l);
            vec2 gx = (pk.up > 0.5 ? ax : ax.yx) * sgn / place.z;
            vec2 gy = (pk.up > 0.5 ? ay : ay.yx) * sgn / place.z;
            vec4 a4 = textureGrad(floor_albedo, fp / place.z, gx, gy);
            vec4 n4 = textureGrad(floor_normal, fp / place.z, gx, gy);
        #ifdef PHYSICAL_COAT
            // A picture of its own, its planks in it (render3d::Wood's way 2): its tile laid on
            // the floor's uv, as Cycles lays it, stained, its roughness in the finish's range.
            bool picture = wood_floor[2].w > 1.5;
            if (picture) {
                float tile_w = wood_floor[4].x;
                a4 = textureGrad(floor_albedo, uv / tile_w, dx / tile_w, dy / tile_w);
                n4 = textureGrad(floor_normal, uv / tile_w, dx / tile_w, dy / tile_w);
                a4.rgb = wood_stained(a4.rgb, wood_floor[0], wood_floor[1], wood_floor[2]);
                a4.a = mix(wood_floor[3].x, wood_floor[3].y, a4.a);
            }
        #else
            bool picture = false;
        #endif
            albedo = a4.rgb;
            rough = a4.a;
            if (!picture) {
                // Each plank from its own tree: lighter or darker, warmer or greyer; a few
                // patched with newer oak, paler, less ambered.
                float tone = (h12(id + 5.5) - 0.5) * 2.0 * planks.x;
                float warm = (h12(id + 8.8) - 0.5);
                albedo *= exp(tone) * vec3(1.0 + 0.1 * warm, 1.0, 1.0 - 0.14 * warm);
                float patched = step(h12(id + 12.3), planks.y);
                albedo *= mix(vec3(1.0), vec3(1.3, 1.2, 1.02), patched);
                rough += 0.06 * patched;
            }
            // The plank's directions in the room: along and across, in u and v.
            vec2 dir_l = pk.up > 0.5 ? vec2(0.70710678, 0.70710678) : vec2(0.70710678, -0.70710678);
            vec2 dir_a = pk.up > 0.5 ? vec2(0.70710678, -0.70710678) : vec2(0.70710678, 0.70710678);
            // The normal: the field's relief (x across, z along, mirrored as the plank is),
            // the plank's tilt, and its cup, the edges higher than the middle.
            vec2 t = (n4.xy * 2.0 - 1.0) * sgn;
            float cup = -plank.w * (2.0 * pk.across - 1.0);
            vec2 tilt = planks.z * (vec2(h12(id + 14.1), h12(id + 15.7)) * 2.0 - 1.0);
            // The joints' distances (world units) and the pixel's footprint.
            float fpw = max(length(dx), length(dy));
            float d_a = min(pk.across, 1.0 - pk.across) * w;
            float d_l = min(pk.along, plank.y - pk.along) * w;
            // With the wood's own finish, each plank's edges rounded down into the joint
            // (render3d::Wood's tile row: x the grain's share in the wax film, y the rounding's width, z its slope at the joint, w how
            // dark the joint is, 1 as before), so the edge facing the light catches it. The
            // slope is averaged over the pixel (joint_slope), so where a pixel spans the joint
            // its two sides cancel, and what it can't resolve roughens the wax (shoulder_var).
            vec2 shoulder = vec2(0.0);
            float shoulder_var = 0.0;
            float joint_dark = 1.0;
            float film_grain = 0.25;    // the grain's share in the wax film's normal
        #ifdef PHYSICAL_COAT
            if (wood_floor[2].w > 0.5 && !picture) {
                float sw = wood_floor[4].y;
                if (sw > 0.0) {
                    float k = wood_floor[4].z;
                    vec2 ja = joint_slope(pk.across < 0.5 ? d_a : -d_a, sw, k, fpw);
                    vec2 jl = joint_slope(pk.along < 0.5 * plank.y ? d_l : -d_l, sw, k, fpw);
                    shoulder = vec2(ja.x, jl.x);
                    shoulder_var = ja.y + jl.y;
                }
                joint_dark = wood_floor[4].w;
                film_grain = wood_floor[4].x;
            }
        #endif
            vec2 s = vec2(t.x + cup + tilt.x + shoulder.x, t.y + tilt.y + shoulder.y);
            vec2 suv = dir_a * s.x + dir_l * s.y;
            n = normalize(vec3(0.0, 1.0, 0.0) + u_dir * suv.x + v_dir * suv.y);
        #if defined(PLANAR_FLOOR) || defined(PHYSICAL_COAT)
            vec2 sf = vec2(film_grain * t.x + 0.25 * shoulder.x + cup + tilt.x, film_grain * t.y + 0.25 * shoulder.y + tilt.y);
            vec2 sfuv = dir_a * sf.x + dir_l * sf.y;
            n_film = normalize(vec3(0.0, 1.0, 0.0) + u_dir * sfuv.x + v_dir * sfuv.y);
        #endif
            if (picture) {
                // The picture's slopes along u and v, its planks' own; no tilt or cup of ours.
                t = n4.xy * 2.0 - 1.0;
                n = normalize(vec3(0.0, 1.0, 0.0) + u_dir * t.x + v_dir * t.y);
            #if defined(PLANAR_FLOOR) || defined(PHYSICAL_COAT)
                n_film = normalize(vec3(0.0, 1.0, 0.0) + 0.25 * (u_dir * t.x + v_dir * t.y));
            #endif
            }
            // The joints, open a little and dark with old wax.
            float joint = max(line_cover(d_a, plank.z, fpw), line_cover(d_l, plank.z, fpw));
            if (picture) joint = 0.0;
            // Worn: the paths round the table and along the room lighter and duller, the
            // floor along the walls darker under more wax.
            float r = length(p.xz - vec2(0.0, TABLE_Z));
            float around = smoothstep(table.x + 1.0, table.x + 6.0, r)
                         * (1.0 - smoothstep(table.x + 0.4 * worn.z, table.x + worn.z, r));
            float lane = worn.w * (1.0 - smoothstep(6.0, 22.0, abs(uv.y - 0.55 * place.y)));
            float wall = max(1.0 - smoothstep(4.0, 20.0, place.y - uv.y), 1.0 - smoothstep(4.0, 16.0, uv.y + place.x));
            // The shell's floor: darker along the nearest of its four walls, doorways too.
            float to_wall = min(min(place.y - uv.y, uv.x - shell_ends.y), min(uv.y + place.x, shell_ends.x - uv.x));
            if (shell.x > 0.5) wall = 1.0 - smoothstep(4.0, 20.0, to_wall);
            // The slow noises, a world unit a texel round the board's middle.
            vec2 slow = textureLod(floor_noise, uv / FLOOR_NOISE_SIDE + 0.5, 0.0).rg;
            float patchy = slow.r;
            float wear = clamp(max(around, lane) * (0.3 + 1.2 * patchy), 0.0, 1.0) * worn.x * (1.0 - wall);
            albedo *= mix(vec3(1.0), vec3(1.6, 1.45, 1.25), wear);
            rough += 0.25 * wear;
            albedo *= 1.0 - 0.22 * wall * worn.y;
            rough -= 0.08 * wall * worn.y;
            // The scratches: short straight hairlines, most along the room (the way people
            // walk), from their repeating tile (surfaces::scratch_tile).
            float sc = textureGrad(scratch_tile, uv / SCRATCH_TILE, dx / SCRATCH_TILE, dy / SCRATCH_TILE).r * planks.w * (0.35 + wear);
            albedo *= 1.0 + 0.4 * sc;
            rough += 0.3 * sc;
            albedo = mix(albedo, albedo * vec3(0.22, 0.18, 0.16), joint * joint_dark);
            rough = mix(rough, 0.6, joint);
            fine *= 1.0 - 0.5 * joint;
        #ifdef PHYSICAL_COAT
            // Our floor stained and finished as the docx says (render3d::Wood), over all that is
            // laid, as Cycles takes floor_albedo.png; the picture was stained as it was read.
            if (wood_floor[2].w > 0.5) {
                if (!picture) {
                    albedo = wood_stained(albedo, wood_floor[0], wood_floor[1], wood_floor[2]);
                    rough = mix(wood_floor[3].x, wood_floor[3].y, clamp(rough, 0.0, 1.0));
                }
                coat_w = wood_floor[3].z;
                // The joints' unresolved rounding widens the wax's lobe (alpha² + 2 variance).
                coat_r = sqrt(sqrt(pow(wood_floor[3].w, 4.0) + 2.0 * shoulder_var));
            }
        #endif
        #ifdef PLANAR_FLOOR
            // Each board waxed and worn a little its own way: its mirror stronger or weaker,
            // and sharper or softer, so the reflection steps from board to board.
            float own_wax = picture ? 0.0 : (h12(id + 21.7) * 2.0 - 1.0) * planar_look.x;
            // The film worn thin where feet go (the paths, the scratches), in slow patches
            // waxed less, and over the grain's open pores: there the oak's own rough sheen
            // shows through it (planar_floor's blur), a little weaker, so the window's
            // bright sheen shows the floor's surface.
            float pores = clamp(length(t) * 3.0, 0.0, 1.0);
            float patches = smoothstep(0.35, 0.75, slow.g);
            dull = clamp(0.6 * wear + 0.4 * sc + 0.35 * pores + 0.4 * patches, 0.0, 1.0);
            wax = (1.0 + own_wax) * (1.0 - joint) * (1.0 - 0.3 * dull);
            rough *= 1.0 - 0.4 * own_wax;
        #endif
            // The rug under the games table (render3d::put_rug), lying along the window wall: where
            // the eye's ray meets its top (q lifted toward the eye by the thickness), its pile;
            // where the ray meets the floor under it, its side, darker; round it, its contact
            // on the floor.
            // The floor's light (the sun, the table's shadow, the probes, the corners) is the
            // rug's too, at the floor's height.
            vec2 q = uv / shell.w - vec2(0.0, RUG_IN);
            if (fract(0.5 * shell_ends.w) > 0.25 && max(abs(q.x) - RUG_HALF.x, abs(q.y) - RUG_HALF.y) < 0.05) {
                vec3 to_eye = eye.xyz - p;
                vec2 lift = vec2(dot(to_eye.xz, axes.xy), dot(to_eye.xz, axes.zw)) * (RUG_THICK / max(to_eye.y, 1e-3));
                vec2 out_top = abs(q + lift) - RUG_HALF;
                vec2 out_q = abs(q) - RUG_HALF;
                bool on_top = max(out_top.x, out_top.y) < 0.0;
                bool on_side = !on_top && max(out_q.x, out_q.y) < 0.0;
                vec2 at = on_top ? q + lift : q;
                vec4 r4 = textureGrad(rug_map, at / RUG_TEX + 0.5, dx / (shell.w * RUG_TEX), dy / (shell.w * RUG_TEX));
                float cover = on_top || on_side ? 1.0 : 0.0;
                // The pile matt, with no reflection at all, as Cycles' rug (Specular IOR Level 0,
                // no sheen) and its sharp box; the side, lit here as the top, in its own shade.
                vec3 pile = srgb(r4.rgb) * (on_top ? 1.0 : 0.3);
                albedo = mix(albedo, pile, cover);
                rough = mix(rough, 1.0, cover);
                gloss *= 1.0 - cover;
                n = normalize(mix(n, ng, cover));
                fine = mix(fine, 1.0, cover);
            #ifdef PLANAR_FLOOR
                wax *= 1.0 - cover;
                n_film = normalize(mix(n_film, ng, cover));
            #endif
            #ifdef PHYSICAL_COAT
                coat_w *= 1.0 - cover;
            #endif
                if (!on_top && !on_side) {
                    float off = length(max(out_q, 0.0));
                    ao *= mix(0.4, 1.0, sqrt(smoothstep(0.0, 0.035, off)));
                }
            }
            // The table hides the sky under it, its scroll toes the floor they stand on,
            // and the walls along their feet. In the room the top's broad shade is the
            // probes' and the screen's: only the base's contact stays here.
            if (table_map[3].x < 0.5) ao *= mix(0.55, 1.0, smoothstep(0.5625 * table.x, 1.375 * table.x, r));
            ao *= 1.0 - base_hides(p);
            if (shell_ends.w > 1.5) ao *= 1.0 - clamp(chair_hides(p, CHAIR_A) + chair_hides(p, CHAIR_B), 0.0, 0.7);
            if (shell.x > 0.5) {
                // A dark contact line at the plinth's lip (5 cm out); the walls' broader shade
                // is the corners' map's.
                fine *= mix(0.4, 1.0, smoothstep(0.0, 0.015 * shell.w, to_wall - 0.05 * shell.w));
            } else {
                ao *= mix(0.6, 1.0, smoothstep(0.0, 8.0, place.y - uv.y)) * mix(0.7, 1.0, smoothstep(0.0, 8.0, uv.y + place.x));
            }
        }
    #ifdef SURFACE_OUT
        // The floor unlit, laid out in its uv, for Blender (tools/blender_export.goose): its
        // albedo and roughness, or with SURFACE_NORMAL its normal's and its wax film's slopes
        // along u and v.
    #ifdef SURFACE_NORMAL
    #if defined(PLANAR_FLOOR) || defined(PHYSICAL_COAT)
        vec3 nf = n_film;
    #else
        vec3 nf = n;
    #endif
        result = vec4(dot(n, u_dir), dot(n, v_dir), dot(nf, u_dir), dot(nf, v_dir)) * 0.5 + 0.5;
    #else
        result = vec4(albedo, clamp(rough, 0.0, 1.0));
    #endif
        return;
    #endif
    #endif
    #ifdef ROOM_WALLS
    #ifndef WALLS_OAK
        if (kind < 5.5)
    #endif
        {
            // The panelling: the wall's field at the piece's place,
            // the normal by the field's frame worked out from the derivatives.
            vec2 fuv = v_uv / place.w;
            // A pixel's span in the field (world units), for the walnut's fine grain.
            float uv_fp = max(length(dFdx(v_uv)), length(dFdy(v_uv)));
        #ifdef PHYSICAL_COAT
            // A picture of its own (render3d::Wood's way 2): its tile on the piece's uv, as
            // Cycles lays it.
            if (wood_oak[2].w > 1.5) fuv = vec2(v_uv.x, -v_uv.y) / wood_oak[4].x;
        #endif
            vec4 a4 = texture(wall_albedo, fuv);
            vec4 n4 = texture(wall_normal, fuv);
        #ifdef PHYSICAL_COAT
            // Stained and finished as the docx says (render3d::Wood).
            if (wood_oak[2].w > 0.5) {
                a4.rgb = wood_stained(a4.rgb, wood_oak[0], wood_oak[1], wood_oak[2]);
                a4.a = mix(wood_oak[3].x, wood_oak[3].y, a4.a);
                coat_w = wood_oak[3].z;
                coat_r = wood_oak[3].w;
                // The picture's v runs down the piece.
                if (wood_oak[2].w > 1.5) n4.y = 1.0 - n4.y;
            }
        #endif
            albedo = a4.rgb * (1.0 + 0.16 * (own - 0.5));
            if (table.z > 0.0) albedo = tinted(albedo, table.zw);
            rough = a4.a;
            // A door's threshold (shell_mesh's THRESHOLD_OWN): oak worn paler than the
            // stained panelling, and polished smoother by feet.
            if (own > 0.925) {
                albedo *= vec3(1.45, 1.38, 1.25);
                rough *= 0.8;
            }
        #ifndef WALLS_OAK
            else if (own > 0.9005) {
                // The glazed bookcase (room_shell's glazed_case): its own wood, not the
                // panelling's, under French polish (render3d::glazed_wood): the mahogany from
                // its atlas, its normal the polish's; the walnuts' faces flat under the coat.
                vec2 case_coat = vec2(0.85, 0.17);
                if (wood_oak[4].y > 1.5) {
                    vec2 slope;
                    albedo = mahogany(v_uv, own, ng, p, ao, rough, case_coat, slope);
                    n4.xy = slope * 0.5 + 0.5;
                } else {
                    albedo = wood_oak[4].y > 0.5 ? walnut_new(v_uv, own, rough) : walnut(v_uv, own, uv_fp, rough);
                    n4.xy = vec2(0.5);
                }
            #ifndef PHYSICAL_COAT
                // No coat in this light: the polish as a smoother substrate.
                rough *= 0.6;
            #endif
            #ifdef PHYSICAL_COAT
                coat_w = clamp(case_coat.x, 0.0, 1.0);
                coat_r = clamp(case_coat.y, 0.05, 0.6);
                coat_aa = 1.0;
            #endif
            }
        #endif
            vec3 dpx = dFdx(p);
            vec3 dpy = dFdy(p);
            vec2 dux = dFdx(v_uv);
            vec2 duy = dFdy(v_uv);
            vec3 c2 = cross(dpy, ng);
            vec3 c1 = cross(ng, dpx);
            vec3 tx = c2 * dux.x + c1 * duy.x;
            vec3 ty = c2 * dux.y + c1 * duy.y;
            float k = inversesqrt(max(max(dot(tx, tx), dot(ty, ty)), 1e-12));
            vec2 t = n4.xy * 2.0 - 1.0;
            n = normalize(ng * sqrt(max(1.0 - dot(t, t), 0.0)) + (tx * t.x + ty * t.y) * k);
        #if defined(PHYSICAL_COAT) && !defined(WALLS_OAK)
            // The case's coat on its face softened where its mouldings turn fast (walnut_normal),
            // tilted by the polish's own undulations from the mahogany's map.
            if (coat_aa > 0.0) n_coat = normalize(walnut_normal(ng) + (n - ng * dot(n, ng)));
        #endif
            // Grime where the pieces meet, in the corners and grooves.
            albedo *= mix(0.55, 1.0, smoothstep(0.5, 1.0, ao));
            rough += 0.15 * (1.0 - ao);
        }
    #ifndef WALLS_OAK
        else if (kind < 6.5) {
            // The wallpaper: its mask, tiled along the wall and up it (the image's top up),
            // from the ground to the gold print.
            float m = texture(paper_mask, vec2(v_uv.x, -v_uv.y) / tile.x).r;
            albedo = mix(srgb(paper.rgb), srgb(gold.rgb), m);
            rough = mix(paper.a, gold.a, m);
        #ifdef PHYSICAL_COAT
            // Physical wallpaper (tile.w > 0.5): matte distemper ground (gloss 0), print a mix
            // of matte ochre binder and rough bronze dust (metallic share tile.w - 1.0).
            if (tile.w > 0.5) {
                float pm = clamp(tile.w - 1.0, 0.0, 1.0);
                metal = m * pm;
                gloss = metal;
                paper_matt = true;
                if (dot(abs(paper_detail), vec4(1.0)) > 0.0) paper_close(p, ng, vec2(v_uv.x, -v_uv.y) / tile.x, m, pm, albedo, rough, metal, gloss, n);
            }
        #endif
        } else if (kind < 8.5) {
            // The shell's lime plaster: its tone laid on the face's plane in the room's frame,
            // a slow noise over it so the 4 m tile's patches don't repeat; the cornice (own
            // 0.5) a little whiter and smoother; the strip beside the stove (own 0.6 to 0.99)
            // painted, the paper's ground mixed with this limewash by (own - 0.6) / 0.39.
            vec3 ln = abs(vec3(dot(ng.xz, axes.xy), ng.y, dot(ng.xz, axes.zw)));
            vec2 pl = ln.y > max(ln.x, ln.z) ? v_local.xz : (ln.x > ln.z ? v_local.zy : v_local.xy);
            float slow = 0.6 * vnoise(pl / 52.0 + 1.7) + 0.4 * vnoise(pl / 23.0 + 8.3);
            float tone = clamp(texture(plaster_tone, pl / tile.y).r + 0.25 * (slow - 0.5), 0.0, 1.0);
            float strip = step(0.595, own);
            float cornice = step(0.25, own) - strip;
            tone = mix(tone, 1.0, 0.35 * cornice);
            // The ceiling and its cornice, from the cornice's foot up (shell::CORNICE_DROP),
            // their own limewash.
            bool above = p.y > room_heights.x - 0.27 * shell.w;
            vec4 lime_shade = above ? ceiling_shade : plaster_shade;
            vec4 lime_light = above ? ceiling_light : plaster_light;
            albedo = mix(srgb(lime_shade.rgb), srgb(lime_light.rgb), tone);
            rough = mix(lime_shade.a, lime_light.a, tone) - 0.05 * cornice;
            if (strip > 0.5 && !above) albedo = mix(srgb(paper.rgb) * (0.94 + 0.12 * tone), albedo, clamp((own - 0.6) / 0.39, 0.0, 1.0));
            if (shell_sun.z > 0.0 && above) albedo = tinted(albedo, shell_sun.zw);
        } else {
            // The curtains' cotton cord.
            // Its three strands twisted round it (v_uv: round it, metres along
            // it), the tassels' threads straight down (own 0.5); faded out where a
            // strand is under a pixel or two, to the strands' mean (0.91). Its colour the
            // lace's thread a shade deeper, half its linear albedo: opaque, at three
            // quarters it read white beside the lace, which shows only as much of its
            // thread as it covers.
            float twist = own > 0.25 ? 16.0 * v_uv.x : 3.0 * v_uv.x + v_uv.y / 0.03;
            float f = fract(twist);
            float strand = smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(0.7, 1.0, f));
            float seen = 1.0 - smoothstep(0.25, 0.6, fwidth(twist));
            albedo = srgb(lace_thread.rgb) * 0.40 * mix(0.91, 0.7 + 0.3 * strand, seen);
            rough = 0.9;
        }
    #endif
    #endif
    #ifdef ROOM_PAINT
        // Old white oil paint on pine (room_shell's joinery, quiet): flat in colour, each
        // piece's own tone a percent either way (its fraction: a tenth the tone, a tenth
        // more with the grain along the wall, a fifth more on a window), eggshell on the
        // doors and a little duller on the windows; grey-brown dirt in a band along the
        // recesses (v_uv.y, the distance to the nearest, metres) and a hairline where two
        // pieces meet (v_uv.x), both filtered over the pixel.
        // A fillet's normal turns through 90° over a millimetre, so read at a pixel's middle
        // past the strip's edge it runs on far beyond: held within 46° of the strip's own
        // plane, or the arrises shade in dashes.
        vec3 nx = dFdx(v_normal);
        vec3 ny = dFdy(v_normal);
        // The shutters' fronts (own's half, joinery::paint_mat) keep the screen's occlusion off.
        float no_screen = step(0.495, own);
        float on_window = step(0.195, own - 0.5 * no_screen);
        float piece = own - 0.5 * no_screen - 0.2 * on_window;
        float along = step(0.095, piece);
        float tone = (piece - 0.1 * along) / 0.099;
        float fw_u = fwidth(v_uv.x);
        float fw_v = fwidth(v_uv.y);
        bool wide_seam = v_uv.x < -0.5;
        float j_dist = wide_seam ? (-v_uv.x - 1.0) : v_uv.x;
        float joint = line_cover(j_dist, wide_seam ? 0.0014 : 0.00018, fw_u);
        // The doors' panels and architraves step by a few mm, under the screen's occlusion's
        // half-size texel, so its lines crawl along them as the eye moves: off within 2 cm of
        // a recess (all of a panel's ring), back by 4.5; the ring's own occlusion and the dirt
        // shade them. Kept on the windows, whose casements' inner corners it shades, but not on
        // the shutters' fronts, where it crawled the same way against the window.
        screen_ao = mix(1.0, screen_ao, (1.0 - no_screen) * max(on_window, smoothstep(0.02, 0.045, v_uv.y)));
        // The relief tile, laid on the face's plane in the room's frame with its grain the
        // piece's (up, or along the wall), a place of its own a piece: its slopes tilt the
        // normal, its spread widens the sheen, its B channel plus a slower second tap drive
        // broad tone/roughness mottling and organic crevice dust breakup.
        vec3 ln = abs(vec3(dot(ng.xz, axes.xy), ng.y, dot(ng.xz, axes.zw)));
        bool level_face = ln.y > max(ln.x, ln.z);
        bool on_x = ln.x > ln.z;
        vec2 pl = level_face ? v_local.xz : (on_x ? v_local.zy : v_local.xy);
        vec3 t_h = level_face ? u_dir : (on_x ? v_dir : u_dir);
        vec3 t_v = level_face ? v_dir : vec3(0.0, 1.0, 0.0);
        // room_shell::RELIEF_TILE and RELIEF_SLOPE.
        const float RELIEF_TILE = 0.256;
        const float RELIEF_SLOPE = 0.16;
        vec2 tile_uv = (along > 0.5 ? pl.yx : pl) / (RELIEF_TILE * shell.w) + tone * vec2(0.37, 0.61);
        vec3 t_across = along > 0.5 ? t_v : t_h;
        vec3 t_along = along > 0.5 ? t_h : t_v;
        vec4 relief = texture(paint_tile, tile_uv);
        vec4 broad = texture(paint_tile, tile_uv * 0.29 + vec2(0.17, 0.43));
        float sill_top = (1.0 - on_window) * smoothstep(0.70, 0.95, ng.y);
        float sill_arris = (1.0 - on_window) * smoothstep(0.20, 0.70, ng.y) * smoothstep(0.20, 0.70, abs(dot(ng.xz, axes.zw)));
        float strength = abs(paint_quiet.w) * (1.0 - 0.15 * on_window) * (1.0 + 0.35 * no_screen + 0.55 * sill_top);
        vec2 slope = (relief.xy * 255.0 - 128.0) / 127.0 * RELIEF_SLOPE * strength;
        // Subtle hand-planed board waviness on the horizontal timber sill top so satin window
        // reflections undulate gently across the painted board as well as the brush grooves.
        slope += (broad.xy * 255.0 - 128.0) / 127.0 * (RELIEF_SLOPE * 0.42 * sill_top * strength);
        // Subtle normal step along rail/stile joints and flush meeting seams so seams catch
        // light up close without sparkling at grazing angles or dashing from afar.
        vec3 j_dx = dFdx(p);
        vec3 j_dy = dFdy(p);
        float j_gx = dFdx(v_uv.x);
        float j_gy = dFdy(v_uv.x);
        vec3 j_grad = (cross(j_dy, ng) * j_gx + cross(ng, j_dx) * j_gy) * sign(dot(ng, cross(j_dx, j_dy)))
                    * (wide_seam ? -1.0 : 1.0);
        float j_len = length(j_grad);
        float j_tilt_k = wide_seam ? 0.18 * (1.0 - smoothstep(0.0008, 0.0035, fw_u)) : 0.35;
        vec3 j_tilt = (j_len > 1e-7 && joint > 0.01) ? (j_grad / j_len) * (j_tilt_k * joint) : vec3(0.0);
        // Very sparse, sharp-edged micro-wear/chips on the window sill's front rounded arris
        // only (kept off doors, shutters and window frames), with a slight paint-edge tilt.
        float near_edge = sill_arris;
        float wear_noise = relief.z * relief.z * (0.35 + 0.65 * broad.z);
        float wear_vis = 1.0 - smoothstep(0.0022, 0.008, max(fw_u, fw_v));
        float micro_wear = smoothstep(0.52, 0.58, wear_noise) * near_edge * wear_vis * 0.72;
        vec2 chip_tilt = (relief.xy - 0.5) * (0.55 * micro_wear);
        n = normalize(n - t_across * (slope.x + chip_tilt.x) - t_along * (slope.y + chip_tilt.y) + j_tilt);
        float spread = relief.w * RELIEF_SLOPE * strength;
        // Organic dust and grime in quirks, corners and upward-facing ledges, broken up
        // by multi-scale noise rather than a uniform mathematical band.
        float dust_patch = 0.40 + 1.05 * (0.65 * broad.z + 0.35 * relief.z);
        float ledge = 1.0 + 0.85 * max(ng.y, 0.0);
        float dirt_reach = paint_quiet.z * dust_patch * ledge;
        float dirt = (1.0 - smoothstep(0.15 * dirt_reach - 0.5 * fw_v, dirt_reach + 0.5 * fw_v, v_uv.y))
                   * (0.45 + 0.55 * broad.z);
        // Subtle close-up brush/grain micro-shading (fades cleanly via Toksvig mip spread
        // at room distance) plus broad spatial tone mottling (2–4% linear reflectance).
        float fine_vis = (1.0 - smoothstep(0.18, 0.68, relief.w)) * strength;
        float brush_tone = ((relief.x - 0.5) * 0.078 - 0.048 * length(slope) / RELIEF_SLOPE) * fine_vis;
        float tone_mottle = (broad.z - 0.5) * 0.115 + (relief.z - 0.5) * 0.052 + brush_tone;
        albedo = srgb(paint.rgb) * (1.0 + 0.025 * (tone - 0.5) + tone_mottle);
        albedo = mix(albedo, albedo * vec3(0.68, 0.56, 0.42), micro_wear);
        albedo *= 1.0 - 0.68 * dirt * (vec3(1.0) - vec3(0.68, 0.62, 0.52));
        albedo *= 1.0 - (wide_seam ? 0.72 : 0.48) * joint;
        // Satin timber sill top (level_face, !on_window) reflects the bright window softly
        // (rough ~0.23 ± 0.12 across brush bands and local polish), matching the sill spec.
        rough = mix(paint_quiet.x, paint_quiet.y, on_window) - 0.13 * sill_top - 0.03 * sill_arris
              + 0.18 * dirt + 0.12 * joint + 0.24 * micro_wear;
        // The slow tap at half on the doors (and the other pieces neither a window's, a shutter's
        // front nor a sill's top): at full it broke the windows' reflection into patches.
        float broad_rough = 0.45 * (1.0 - 0.5 * (1.0 - on_window) * (1.0 - no_screen) * (1.0 - sill_top));
        rough += (0.08 + 0.055 * sill_top) * strength * ((relief.z * 2.0 - 1.0) * 0.55 + (broad.z * 2.0 - 1.0) * broad_rough);
        rough = sqrt(rough * rough + 2.0 * spread * spread);
    #endif
    #ifdef ROOM_SILL
        {
            // A Vasalemma-type limestone, honed: its speckle (stone_tile) over the stone's
            // colour, worn as a sill wears: polished by hands in a patchy band behind the nose,
            // the nose's top arris eased round (sill.x) with a few small pale chips, the nose
            // darker toward its foot, a line of dust before the inner casement. v_uv: x metres
            // along the wall, y the distance from the arris (metres, back over the top, down
            // the nose and under it below 0; the ends room_shell::SILL_END). The tile lies on
            // the top and the nose unfolded, on the ends on their plane.
            // room_shell's SILL_BOARD and STONE_TILE, and the inner casement's face back from
            // the arris (SILL_NOSE and WINDOW_GLASS.x less the frame's 5 cm).
            const float SILL_BOARD = 0.05;
            const float STONE_TILE = 0.256;
            const float SILL_FRAME = 0.43;
            float t = v_uv.y;
            float on_slab = step(t, 5.0);
            vec3 ln = abs(vec3(dot(ng.xz, axes.xy), ng.y, dot(ng.xz, axes.zw)));
            vec2 at = on_slab > 0.5 ? vec2(v_uv.x, t) : (ln.x > ln.z ? v_local.zy : v_local.xy) / shell.w;
            vec4 tile4 = texture(stone_tile, at / STONE_TILE);
            albedo = srgb(stone.rgb) * (0.4 + tile4.r);
            rough = stone.a + 0.06 * (tile4.a - 0.5) + 0.15 * tile4.g;
            // The band, 0.36 to 1 of sill.y back, its edge and strength in patches.
            float r = sill.x;
            float ft = max(fwidth(t), 1e-5);
            float back = max(t, 0.0) + 0.012 * (2.0 * tile4.b - 1.0);
            float polish = (1.0 - smoothstep(0.36 * sill.y, sill.y, back)) * smoothstep(-1.5 * r, -0.5 * r, t) * (0.7 + 0.3 * tile4.b);
            rough -= 0.22 * polish;
            // The arris: the normal turned toward it by up to 45° within r of it; under a
            // pixel, spread over the pixel and turned less. A chip in about one 5 cm of it in
            // seven: a flake broken off across it, paler and rougher, its face at an angle of
            // its own; faded as it falls under a pixel.
            float wide = max(r, ft);
            float ease = clamp(1.0 - abs(t) / wide, 0.0, 1.0) * r / wide * on_slab;
            float cell = floor(v_uv.x / 0.05);
            float fp = max(ft, fwidth(v_uv.x));
            float rad = mix(0.0008, 0.0025, h12(vec2(cell, 7.3)));
            vec2 off = vec2((v_uv.x - (cell + 0.15 + 0.7 * h12(vec2(cell, 5.1))) * 0.05) / 0.6, (t + (0.6 - h12(vec2(cell, 9.9))) * r) * 0.6);
            float chip = (1.0 - smoothstep(rad - 0.5 * fp, rad + 0.5 * fp, length(off))) * step(h12(vec2(cell, 3.7)), 0.15)
                       * min(1.0, rad * rad / (fp * fp)) * on_slab;
            albedo *= 1.0 + 0.18 * chip;
            rough += 0.2 * chip;
            vec3 dpx = dFdx(p);
            vec3 dpy = dFdy(p);
            vec3 grad = (cross(dpy, ng) * dFdx(t) + cross(ng, dpx) * dFdy(t)) * sign(dot(ng, cross(dpx, dpy)));
            float glen = length(grad);
            if (ease + chip > 0.0 && glen > 1e-8) {
                // Back over the top t grows away from the arris, down the nose toward it (by the
                // face, not t's sign: a pixel's middle past the face's edge reads t past 0).
                vec3 toward = grad * ((ng.y > 0.7 ? -1.0 : 1.0) / glen);
                float angle = mix(0.785 * ease, 0.35 + 0.8 * h12(vec2(cell, 11.3)), chip);
                n = normalize(ng * cos(angle) + toward * sin(angle));
            }
            // The nose darker toward its foot, and under it.
            albedo *= 1.0 - sill.z * smoothstep(0.0, 1.0, clamp(-t / SILL_BOARD, 0.0, 1.0)) * on_slab;
            // The dust, thickest against the casement's frame, in patches.
            float before = SILL_FRAME - t;
            float dust = exp(-max(before, 0.0) / sill.w) * step(0.0, before) * (0.55 + 0.45 * tile4.b);
            albedo = mix(albedo, srgb(vec3(0.45, 0.43, 0.4)), 0.6 * dust);
            rough = mix(rough, 0.85, dust);
        }
    #endif
    #ifdef ROOM_STOVE
            // The stove's glaze (room_shell::stove): its part in its fraction (stove.goose's
            // GLAZE_*), its uv metres along the face and up. Each tile is its own cell, the
            // front's rows in running bond: tilted a little, rolled over toward its joints
            // within STOVE_ROLL, its glaze pooled darker and greener in a band inside the
            // roll and paler on its crest, its value and hue a little its own, under a slow
            // cloud; the joints lime grout, recessed, faded to their share where they are
            // under a pixel. A moulding has its vertical joints only, bare glaze none. A
            // clear coat over the body: it sees the room sharp (SHARP_BOX's px), so the
            // windows break tile by tile.
            vec2 gx = dFdx(v_uv);
            vec2 gy = dFdy(v_uv);
            float code = floor(own * 16.0);
            float pw = max(max(abs(gx.x), abs(gy.x)), max(abs(gx.y), abs(gy.y))) + 1e-6;
            vec2 size = STOVE_TILE;
            vec2 q = v_uv / size;
            if (code > 0.5 && code < 1.5) q.x += 0.5 * mod(floor(q.y), 2.0);
            vec2 cell = floor(q);
            vec2 f = q - cell;
            vec2 e = min(f, 1.0 - f) * size;
            if (code < 0.5) e.y = 1.0;
            if (code > 2.5) e = vec2(1.0);
            float edge = min(e.x, e.y);
            vec3 tg = vec3(-ng.z, 0.0, ng.x);
            float tl = length(tg);
            tg = tl > 0.2 ? tg / tl : vec3(0.0);
            vec3 bt = tl > 0.2 ? normalize(vec3(0.0, 1.0, 0.0) - ng * ng.y) : vec3(0.0);
            vec2 id = cell + vec2(0.0, 61.0 * code);
            vec4 rnd = vec4(h12(id), h12(id + 17.31), h12(id + 41.7), h12(id + 73.1));
            float sharp = 1.0 - smoothstep(0.003, 0.012, pw);
            vec2 lean = vec2(0.0);
            bool glaze_old = stove.x > 0.5 && stove.x < 1.5;
            bool cream = stove.x > 1.5;
            vec3 body = srgb(glaze_old ? STOVE_GLAZE_OLD : cream ? STOVE_GLAZE_CREAM : STOVE_GLAZE) * (0.96 + 0.08 * rnd.z) * (0.97 + 0.06 * vnoise(v_uv * vec2(3.0, 2.5)));
            // The pooled glaze's tint in a tile's roll and the relief's hollows: greener in the
            // celadon, a warm grey in the cream.
            vec3 pool = cream ? vec3(0.88, 0.85, 0.79) : vec3(0.8, 0.87, 0.78);
            if (physical.w > 0.0) body *= physical.w;
            body *= mix(vec3(1.0), rnd.w > 0.5 ? vec3(0.98, 1.0, 1.035) : vec3(1.025, 1.0, 0.955), abs(rnd.w - 0.5) * 2.0);
            if (code < 2.5) {
                lean = (rnd.xy - 0.5) * (2.0 * STOVE_TILT);
                float roll = 1.0 - smoothstep(0.0, glaze_old || cream ? 0.010 : STOVE_ROLL, edge);
                vec2 toward = vec2(f.x > 0.5 ? 1.0 : -1.0, f.y > 0.5 ? 1.0 : -1.0);
                lean += (e.x < e.y ? vec2(toward.x, 0.0) : vec2(0.0, toward.y)) * (0.9 * roll * roll * sharp);
                lean += (f - 0.5) * vec2(1.0, code > 0.5 ? 1.0 : 0.0) * (2.0 * STOVE_CUSHION * sharp * (glaze_old ? 0.0 : 1.0));
                float pooled = smoothstep(0.004, 0.009, edge) * (1.0 - smoothstep(0.014, 0.026, edge));
                float crest = smoothstep(0.0015, 0.003, edge) * (1.0 - smoothstep(0.003, 0.007, edge));
                body = mix(body, body * pool, 0.5 * pooled) * (1.0 + 0.07 * crest * sharp);
            }
            float gw = 0.0015;
            float grout = clamp((gw - edge) / pw + 0.5, 0.0, 1.0) * min(1.0, 2.0 * gw / pw);
            // A band in relief (codes 4 to 9) or the crest's front (10, 11): its cell in the
            // atlas, u in repeats (the crest's 0 to 1 out from its middle), v 0 to 1 up it; the
            // normal turned by its slopes along the band and up it (the crest's cells hold
            // its whole normal, its fronts the crest's plane), found from the
            // uv's change over the pixel; the glaze pooled darker and greener in its hollows
            // and paler on its highs; the frieze's, spray's and leaves' tiles jointed at
            // their repeats.
            if (code > 3.5) {
                vec4 cell = code < 4.5 ? CELL_EGG_LARGE : code < 5.5 ? CELL_EGG_SMALL : code < 6.5 ? CELL_EGGS
                          : code < 7.5 ? CELL_FRIEZE : code < 8.5 ? CELL_SPRAY : code < 9.5 ? CELL_LEAF
                          : code < 10.5 ? CELL_CREST : CELL_LIP;
                vec2 cu = vec2(fract(v_uv.x), clamp(v_uv.y, 0.0, 1.0));
                vec2 span = cell.zw / vec2(RELIEF_COLS, RELIEF_ROWS);
                vec2 at = cell.xy / vec2(RELIEF_COLS, RELIEF_ROWS) + vec2(cu.x, 1.0 - cu.y) * span;
                vec4 r = textureGrad(stove_relief, at, gx * span * vec2(1.0, -1.0), gy * span * vec2(1.0, -1.0));
                // The relief's turns tighter than a texel or two (a groove, a crease, a
                // steep side) can't be told apart in the atlas, and a sharp reflection
                // strings them with dots: what the normal loses a mip and a half coarser is
                // its spread there (Toksvig's, from the mips), which widens the glaze's lobe.
                vec2 rel = vec2(RELIEF_COLS, RELIEF_ROWS) * span;
                float lod = max(log2(max(max(length(gx * rel), length(gy * rel)), 1e-6)), 0.0);
                vec2 lost = (r.rg - textureLod(stove_relief, at, lod + 1.5).rg) * (code > 9.5 ? 2.0 : 2.0 * STOVE_SLOPE);
                relief_var = dot(lost, lost);
                vec2 slope = (r.rg * 2.0 - 1.0) * STOVE_SLOPE;
                vec3 dpx = dFdx(p);
                vec3 dpy = dFdy(p);
                vec3 c1 = cross(dpy, ng);
                vec3 c2 = cross(ng, dpx);
                vec3 tu = c1 * gx.x + c2 * gy.x;
                vec3 tv = c1 * gx.y + c2 * gy.y;
                tu *= inversesqrt(max(dot(tu, tu), 1e-20));
                tv *= inversesqrt(max(dot(tv, tv), 1e-20));
                float width = code > 8.5 ? 0.14 : code > 7.5 ? 0.24 : 0.32;
                float joint = code > 6.5 && code < 9.5 ? min(cu.x, 1.0 - cu.x) * width : 1.0;
                float pwu = max(abs(gx.x), abs(gy.x)) * width + 1e-6;
                grout = clamp((gw - joint) / pwu + 0.5, 0.0, 1.0) * min(1.0, 2.0 * gw / pwu);
                n = normalize(ng - (slope.x * tu + slope.y * tv) * (1.0 - grout));
                if (code > 9.5) {
                    vec2 w = r.rg * 2.0 - 1.0;
                    n = normalize(tu * w.x + tv * w.y + ng * sqrt(max(1.0 - dot(w, w), 0.0)));
                }
                body = mix(body, body * (cream ? vec3(0.8, 0.77, 0.69) : vec3(0.74, 0.83, 0.72)), 0.75 * r.a) * (0.97 + 0.08 * r.b);
            } else {
                n = normalize(ng + (tg * lean.x + bt * lean.y) * (1.0 - grout));
            }
            if (cream && tl > 0.2) {
                // The glaze's thickness swelling and thinning by hand, each tile its own: two
                // value noises as its slopes, gone where a swell is under a few pixels, its
                // spread then in the lobe.
                vec2 wq = v_uv / STOVE_WAVE + 7.0 * rnd.xy;
                vec2 wave = vec2(vnoise(wq), vnoise(wq + vec2(19.3, 7.1))) - 0.5;
                float held = 1.0 - smoothstep(0.003, 0.012, pw);
                n = normalize(n + (tg * wave.x + bt * wave.y) * (2.0 * STOVE_WAVE_TILT * held * (1.0 - grout)));
                relief_var += (1.0 - held) * STOVE_WAVE_TILT * STOVE_WAVE_TILT;
            }
            // The glaze crazed, each tile its own net: the atlas's crazing cell turned,
            // scaled (its cells 12 to 28 mm across) and moved by the tile's own. Its cracks
            // and a finer net's are fine lines stained a little darker, their share of the
            // pixel where they are under it, found from the cell's distances to them; each
            // piece of glaze between the cracks is turned its own way by a tenth of a degree
            // or so, so a sharp reflection's edges jog at the cracks. Gone from 1 to 1.5 m
            // off, or past 1.6 mm a pixel, where the net is its mean.
            float fpm = length(fwidth(p)) / shell.w;
            float far_m = length(p - eye.xyz) / shell.w;
            float craze = (1.0 - smoothstep(0.0008, 0.0016, fpm)) * (1.0 - smoothstep(1.0, 1.5, far_m));
            vec3 cdx = dFdx(p);
            vec3 cdy = dFdy(p);
            if (craze > 0.0 && tl > 0.2 && !glaze_old) {
                float sc = 0.6 + 0.8 * rnd.y;
                float a = 6.2832 * rnd.x;
                float inv = 1.0 / (sc * CRAZE_TEXEL * shell.w);
                float ca = cos(a) * inv;
                float sa = sin(a) * inv;
                vec2 tp = vec2(dot(p, tg), p.y);
                vec2 t = vec2(ca * tp.x - sa * tp.y, sa * tp.x + ca * tp.y) + CELL_CRAZE.zw * rnd.zw;
                vec2 tx = vec2(dot(cdx, tg), cdx.y);
                vec2 ty = vec2(dot(cdy, tg), cdy.y);
                vec2 atlas = vec2(RELIEF_COLS, RELIEF_ROWS);
                vec4 c = textureGrad(stove_relief, (CELL_CRAZE.xy + mod(t, CELL_CRAZE.zw)) / atlas,
                                     vec2(ca * tx.x - sa * tx.y, sa * tx.x + ca * tx.y) / atlas,
                                     vec2(ca * ty.x - sa * ty.y, sa * ty.x + ca * ty.y) / atlas);
                vec2 d = abs(c.rg * (255.0 / 127.0) - 128.0 / 127.0) * (CRAZE_FAR * sc);
                float pc = 0.5 * fpm + 1e-6;
                vec2 hw = vec2(0.00008 + 0.00008 * c.a, 0.0001) * sc;
                vec2 cover = clamp((min(d + pc, hw) - max(d - pc, -hw)) / (2.0 * pc), 0.0, 1.0);
                float line = max(cover.x * (0.3 + 0.7 * c.a), 0.35 * cover.y);
                body = mix(body, body * vec3(0.72, 0.7, 0.64), line * craze);
                float way = 6.2832 * c.b;
                n = normalize(n + (tg * cos(way) + bt * sin(way)) * (0.0025 * craze * (1.0 - grout)));
            }
            albedo = mix(body, srgb(STOVE_GROUT) * 0.7, grout);
            rough = mix(glaze_old ? 0.08 : cream ? (code > 3.5 ? STOVE_CREAM_RELIEF_ROUGH : STOVE_CREAM_ROUGH)
                                                 : (code > 3.5 ? STOVE_RELIEF_ROUGH : STOVE_ROUGH), 0.9, grout);
    #endif
    #ifdef ROOM_METALS
    #ifndef ROOM_BOOKS
        if (kind > 13.5)
    #endif
        {
            // A book (model3d::books): its code in its fraction, the cover (32), the label
            // (4), ink rather than gilt, its fade. The spine's mask colours it as
            // tools/materials/books.py's colour() does, in sRGB: the label over the cover,
            // the tone, the wear rubbed lighter, the gilt or ink over all; the boards' sides
            // the cover; the page edges plain or sprinkled. The sun fades leather and cloth
            // toward a dull brown, the gilt less.
            float code = floor(own * books.z);
            vec3 cover = book_cover[int(mod(code, 32.0))].rgb;
            float ink = mod(floor(code / 128.0), 2.0);
            float fade = floor(code / 256.0) * books.y * books.x;
            vec3 c;
            float g = 0.0;
            if (v_uv.x >= 0.0) {
                vec4 m = texture(book_atlas, v_uv);
                c = mix(cover, book_label[int(mod(floor(code / 32.0), 4.0))].rgb, m.b);
                c *= 0.4 + 1.0 * m.r;
                c = mix(c, c * 0.75 + vec3(0.105, 0.0825, 0.06), 0.6 * m.a);
                g = m.g;
                c = mix(c, book_label[4 + int(ink)].rgb * (0.85 + 0.3 * m.r), g);
                rough = mix(0.62, ink > 0.5 ? 0.75 : 0.38, g) + 0.12 * m.a;
                metal = ink > 0.5 ? 0.0 : 0.8 * g;
            } else if (v_uv.y > -1.5) {
                c = cover * 0.8;
                rough = 0.65;
            } else {
                c = book_label[v_uv.y < -2.5 ? 7 : 6].rgb;
                rough = 0.85;
            }
            float lum = dot(c, vec3(0.3, 0.59, 0.11));
            c = mix(c, lum * vec3(1.08, 0.98, 0.82) + 0.06, fade * (1.0 - 0.6 * g));
            albedo = srgb(clamp(c, 0.0, 1.0));
        }
    #ifndef ROOM_BOOKS
        else {
            // The curtains' brass, a metal; the windows' hardware (its material's fraction a
            // half) the darker, rougher brass of the box window's specification.
            bool dark = own > 0.25;
            albedo = srgb(dark ? WINDOW_BRASS.rgb : brass.rgb);
            rough = dark ? WINDOW_BRASS.a : brass.a;
            metal = 1.0;
            // The doors' handle (room_shell's door_handle.goose): its relief from the atlas by
            // its uv (mm on the escutcheon), turning the normal as the stove's does, its raised
            // parts rubbed brighter and its hollows (the screws' slots) darker.
            float relief_wear = 0.0;
            if (dark && v_uv.x > 0.5 * HANDLE_UV0) {
                vec2 pm = v_uv - HANDLE_UV0;
                bool upper = pm.y >= 0.0;
                float wide = 2.0 * HANDLE_COLS / RELIEF_COLS;
                vec2 k = vec2(0.25 * wide / HANDLE_HALF_X, -HANDLE_BLOCK_ROWS / HANDLE_SPAN / RELIEF_ROWS);
                vec2 at = vec2((pm.x + HANDLE_HALF_X) * k.x + (upper ? 0.0 : 0.5 * wide),
                               (HANDLE_ROW0 + ((upper ? HANDLE_TOP : HANDLE_SPLIT) - pm.y) * HANDLE_BLOCK_ROWS / HANDLE_SPAN) / RELIEF_ROWS);
                vec4 r = textureGrad(stove_relief, at, dFdx(pm) * k, dFdy(pm) * k);
                vec2 slope = (r.rg * 2.0 - 1.0) * HANDLE_SLOPE;
                vec3 tg = vec3(-ng.z, 0.0, ng.x);
                float tl = length(tg);
                if (tl > 0.2) {
                    tg /= tl;
                    vec3 bt = normalize(vec3(0.0, 1.0, 0.0) - ng * ng.y);
                    n = normalize(ng - tg * slope.x - bt * slope.y);
                }
                relief_wear = HANDLE_RUB * (r.b * 2.0 - 1.0);
            }
            if (dark && window_metal.x >= 1.0) {
                vec4 cover;
                vec3 tint;
                vec3 mean;
                vec3 far;
                vec2 surface;
                brass_level(window_metal.x, window_metal.y, cover, tint, mean, far, surface);
    #ifdef METAL_PHYSICAL
                // Antique brass under the physical light: one cohesive aged yellow-olive brass
                // metal whose patina modulates albedo, roughness and a tight metallic range
                // softly. Darker levels darken honestly toward muted bronze without orange
                // drift, and distant hardware fades to the quieter patina mean so thin rods sit
                // naturally inside the window frame from across the room.
                float gain_body = pow(cover.z, 0.85);
                float gain_bare = pow(cover.z, 0.60);
                float mute = clamp((window_metal.x - 1.0) * 0.10, 0.0, 0.35);
                vec3 col_patina = vec3(0.36, 0.24, 0.095) * gain_body;
                vec3 col_body = vec3(0.68, 0.50, 0.215) * gain_body;
                vec3 col_bare = vec3(0.90, 0.77, 0.42) * gain_bare;
                // Slightly desaturate darker levels toward muted antique bronze.
                float lp_lum = dot(col_patina, vec3(0.2126, 0.7152, 0.0722));
                float lb_lum = dot(col_body, vec3(0.2126, 0.7152, 0.0722));
                col_patina = mix(col_patina, vec3(lp_lum), mute);
                col_body = mix(col_body, vec3(lb_lum), mute);
                vec3 col_far = mix(col_patina, col_body, 0.62);
                albedo = col_far;
                rough = 0.41;
                metal = 0.78;
    #ifndef NO_SSAO
                float wear = clamp((own - 0.5) / 0.2 + relief_wear, -1.0, 1.0);
                vec3 q = p / (0.064 * shell.w);
                vec3 w3 = ng * ng;
                w3 *= w3;
                w3 /= w3.x + w3.y + w3.z;
                float fp = length(fwidth(p)) / shell.w;
                float tile_lod = max(log2(max(fp * 16000.0, 1.0)) + 0.55, 0.55);
                vec2 t = textureLod(brass_tile, q.yz, tile_lod).rg * w3.x
                       + textureLod(brass_tile, q.xz, tile_lod).rg * w3.y
                       + textureLod(brass_tile, q.xy, tile_lod).rg * w3.z;
                float rub = max(wear, 0.0);
                float dev = (t.x - 0.5) * (1.35 * window_metal.y);
                float p_val = clamp(0.46 + 0.38 * rub * rub + 0.14 * min(wear, 0.0)
                                    + dev * (1.0 - 0.22 * rub) - 0.14 * t.y, 0.05, 0.98);
                vec3 c = p_val < 0.5 ? mix(col_patina, col_body, 2.0 * p_val)
                                     : mix(col_body, col_bare, 2.0 * p_val - 1.0);
                float near = 1.0 - smoothstep(0.001, 0.004, fp);
                albedo = mix(col_far, c, near);
                float r_local = (p_val < 0.5 ? mix(0.50, 0.40, 2.0 * p_val) : mix(0.40, 0.17, 2.0 * p_val - 1.0)) + 0.09 * t.y;
                rough = mix(0.41, r_local, near);
                float m_local = p_val < 0.5 ? mix(0.64, 0.78, 2.0 * p_val) : mix(0.78, 0.95, 2.0 * p_val - 1.0);
                metal = mix(0.78, m_local, near);
    #endif
                rough = clamp(rough + window_metal.z, 0.08, 0.95);
    #else
                // Task 127's hardware in task 129's antique brass (BRASS_*): the tile laid by the
                // world position from three sides, blended by the normal; the rank sunk, and
                // lifted by the vertex's wear (its fraction about a half, room_shell::WEAR_SPAN)
                // on the grip's rubbed parts. Under a millimetre to four a pixel the mottling
                // fades to the level's far mean, which the phone's tier takes alone.
                albedo = far;
                rough = surface.x;
                metal = surface.y;
    #ifndef NO_SSAO
                float wear = clamp((own - 0.5) / 0.2 + relief_wear, -1.0, 1.0);
                vec3 q = p / (0.064 * shell.w);
                vec3 w3 = ng * ng;
                w3 *= w3;
                w3 /= w3.x + w3.y + w3.z;
                vec2 t = texture(brass_tile, q.yz).rg * w3.x + texture(brass_tile, q.xz).rg * w3.y + texture(brass_tile, q.xy).rg * w3.z;
                float rub = max(wear, 0.0);
                float rank = clamp(t.x - BRASS_SINK + BRASS_RUB * rub * rub, 0.0, 1.0);
                float deposit = 1.0 - smoothstep(cover.y - BRASS_EDGE, cover.y + BRASS_EDGE, rank);
                float bare = smoothstep(1.0 - cover.x - BRASS_EDGE, 1.0 - cover.x + BRASS_EDGE, rank);
                float tarnish = clamp(1.0 - deposit - bare, 0.0, 1.0);
                vec3 c = (bare * BRASS_BARE * pow(cover.z, BRASS_BARE_POWER)
                          + (tarnish * BRASS_TARNISH + deposit * BRASS_DEPOSIT) * cover.z * tint) * (1.0 - 0.4 * t.y);
                float fp = length(fwidth(p)) / shell.w;
                float near = 1.0 - smoothstep(0.001, 0.004, fp);
                albedo = mix(far, mean + window_metal.y * (c - mean), near);
                vec3 states = vec3(bare, tarnish, deposit);
                rough = mix(rough, dot(states, BRASS_ROUGH) + 0.15 * t.y - 0.05 * rub, near);
                metal = mix(metal, dot(states, BRASS_METAL), near);
    #endif
                rough = clamp(rough + window_metal.z, 0.05, 1.0);
    #endif
            }
        }
    #endif
    #endif

        vec3 l = light_dir.xyz;
    #ifndef ROOM_FLOOR
        vec3 v = normalize(eye.xyz - p);
        float nol = dot(n, l);
        float diff = clamp(nol, 0.0, 1.0);
        // The panelling oak takes its own share of the sun, at its own saturation
        // (render3d::room_sun).
    #if defined(WALLS_OAK)
        const bool oak = true;
    #elif defined(ROOM_WALLS)
        bool oak = kind < 5.5;
    #else
        bool oak = false;
    #endif
        vec3 light = oak ? room_sun_color(room_sun.z) * (light_dir.w * shell_sun.y * room_sun.y)
                         : room_sun_color(room_sun.x) * (light_dir.w * shell_sun.y);
        // The room's corners and edges, its indirect light only (not the books, which the
        // cases shade themselves), baked into its map (model3d::corner_map). The screen's
        // occlusion only where it finds more than these know, so the box's planes and the
        // cases' shelves aren't darkened twice.
        float corner = 1.0;
    #if !defined(ROOM_STOVE) && !defined(ROOM_BOOKS)
        if (kind < 13.5 && shell.x > 0.5) {
            vec2 size = vec2(textureSize(corner_map, 0));
            vec2 lo = vec2(mod(v_box.x, 4096.0), floor(v_box.x / 4096.0)) + 0.5;
            vec2 hi = vec2(mod(v_box.y, 4096.0), floor(v_box.y / 4096.0)) + 0.5;
            corner = texture(corner_map, clamp(v_corner * size, lo, hi) / size).r;
        }
    #endif
    #ifdef METAL_PHYSICAL
        // The window's hardware as the brass, whatever its state: its mesh's occlusion alone.
        // The screen's kept 0.65 of the housing's open face, where Cycles' light is the paint's
        // beside it, and only on its tarnish and deposits, which lit them against its bare metal.
        ao = metal > 0.9 || window_hw ? ao : fine * min(ao * corner, ssao_kept(screen_ao));
    #else
        ao = metal > 0.9 && !paper_matt ? ao : fine * min(ao * corner, ssao_kept(screen_ao));
    #endif
    #endif
        // The table's top is solid: its shadow keeps all the key out, unlike the board's
        // softened ones (room.x). The sun reaches p only through a window (open), and only
        // that takes the highlight; the shade's floor (window_light's, 1 - room.y where the
        // sun doesn't reach) stands for light the room throws back, so it takes the
        // occlusion as the room's other indirect light does.
    #ifdef FLOOR_SHADE
        float kept = 0.0;
        float open = 0.0;
    #else
    #ifdef SUN_VIS
        // The sun's visibility from its own pass (render3d_gpu::sun_vis_pass), open times kept:
        // with the table's map, the only way they are read below.
        float kept = texelFetch(sun_vis, ivec2(gl_FragCoord.xy), 0).r;
        float open = 1.0;
    #else
    #ifdef FLOOR_NO_TABLE
        float table_kept = 1.0;
    #else
        float table_kept = table_map[3].x > 0.5 ? table_map_at(p + ng * 0.06) : table_shade(p, l);
    #endif
        float kept = dot(ng, l) > 0.0 ? table_kept : 0.0;
    #ifdef NO_SSAO
        if (kept > 0.0) kept *= case_shade(v_local, ng, l);
    #endif
        float open = kept > 0.0 ? window_open(p) : 0.0;
    #ifndef NO_SSAO
        // The sills too, for the shutters' shadows (the map's only casters in a niche).
        if (open * kept > 0.0) {
            float shell_bias = 0.06 + 0.08 * (1.0 - clamp(dot(ng, l), 0.0, 1.0));
            kept *= shell_map_at(p + ng * shell_bias);
        }
    #endif
    #endif
    #endif
    #ifdef ROOM_FLOOR
        // Trace the sun above before computing the view, light colour and occlusion.
        vec3 v = normalize(eye.xyz - p);
        float nol = dot(n, l);
        float diff = clamp(nol, 0.0, 1.0);
        // The panelling oak takes its own share of the sun, at its own saturation
        // (render3d::room_sun).
    #if defined(WALLS_OAK)
        const bool oak = true;
    #elif defined(ROOM_WALLS)
        bool oak = kind < 5.5;
    #else
        bool oak = false;
    #endif
        vec3 light = oak ? room_sun_color(room_sun.z) * (light_dir.w * shell_sun.y * room_sun.y)
                         : room_sun_color(room_sun.x) * (light_dir.w * shell_sun.y);
        // The room's corners and edges, its indirect light only (not the books, which the
        // cases shade themselves), baked into its map (model3d::corner_map). The screen's
        // occlusion only where it finds more than these know, so the box's planes and the
        // cases' shelves aren't darkened twice.
        float screen_ao = ssao_at(p);
        float corner = 1.0;
    #ifndef ROOM_STOVE
        if (kind < 13.5 && shell.x > 0.5) {
            vec2 size = vec2(textureSize(corner_map, 0));
            vec2 lo = vec2(mod(v_box.x, 4096.0), floor(v_box.x / 4096.0)) + 0.5;
            vec2 hi = vec2(mod(v_box.y, 4096.0), floor(v_box.y / 4096.0)) + 0.5;
            corner = texture(corner_map, clamp(v_corner * size, lo, hi) / size).r;
        }
    #endif
        ao = metal > 0.9 && !paper_matt ? ao : fine * min(ao * corner, ssao_kept(screen_ao));
    #endif
        float fill = room_baked.x > 0.5 ? room_baked.y : 1.0;
        float vis = (room.y > 0.0 ? open + fill * (1.0 - room.y) * (1.0 - open) * ao : 1.0) * kept;
        // In the room a shadow inside the sun's patch takes the sun alone, the table's as
        // the bars': the light thrown back there is the same either side of its edge.
        if (table_map[3].x > 0.5 && room.y > 0.0 && dot(ng, l) > 0.0) {
            float sun_in = open * kept;
            vis = sun_in + fill * (1.0 - room.y) * (1.0 - sun_in) * ao;
        }
    #ifdef ROOM_PAINT
        // Narrow window trim sides/rebates seen at a grazing angle (< ~27°) are 1–2 px
        // wide yet catch unshadowed direct sun and the niche probe's 8x sky spike,
        // causing bright dashed lines in motion; ease both toward the room-facing view.
        float win_graze = (1.0 - smoothstep(0.05, 0.45, max(dot(ng, v), 0.0))) * on_window;
        vec3 n_irr = win_graze > 0.0 ? normalize(mix(n, v, 0.95 * win_graze)) : n;
        diff *= 1.0 - 0.92 * win_graze;
    #ifdef PHYSICAL_COAT
        vec3 irr = room_irradiance(v_local, n_irr, n_irr) * ao;
    #else
        vec3 irr = room_irradiance(v_local, n_irr) * ao;
    #endif
    #else
    #ifdef PHYSICAL_COAT
    #ifndef ROOM_FLOOR
        vec3 irr = room_irradiance(v_local, n, ng) * ao;
    #else
        vec3 irr = room_irradiance(v_local, n) * ao;
    #endif
    #else
        vec3 irr = room_irradiance(v_local, n) * ao;
    #endif
    #endif
        vec3 base = albedo * (1.0 - metal) * (diff / PI * light * vis + irr);

    #ifdef PHYSICAL_COAT
        // The panelling's varnish lies smooth over the oak's grain, following a quarter of
        // its relief (as the table's polish, tables::Table.coat.z): its highlights and
        // reflections turn with the panel, not with each pore.
        vec3 ns = coat_aa > 0.0 ? n_coat : (oak ? normalize(mix(ng, n, 0.25)) : n);
        float nov = max(dot(ns, v), 1e-4);
        float nl = clamp(dot(ns, l), 0.0, 1.0);
    #else
        vec3 ns = n;
        float nov = max(dot(n, v), 1e-4);
        float nl = clamp(nol, 0.0, 1.0);
    #endif
        vec3 hv = normalize(v + l);
        float noh = clamp(dot(ns, hv), 0.0, 1.0);
        float voh = clamp(dot(v, hv), 0.0, 1.0);
        vec3 du = dFdx(ns);
        vec3 dv = dFdy(ns);
        float variance = 0.15 * (dot(du, du) + dot(dv, dv));
        float ar = clamp(rough, 0.05, 1.0);
        ar = ar * ar;
    #ifdef ROOM_STOVE
        variance += 0.5 * relief_var;
        // With the c. 1890 glaze or the panel pilasters the mesh's own normals' spread over the
        // pixel too (the pilasters' arrises and steps, the mouldings' curves), as the paint's.
        vec3 gx_n = dFdx(v_normal);
        vec3 gy_n = dFdy(v_normal);
        float bends = stove.x > 1.5 || stove.z > 0.5 ? 0.6 * (dot(gx_n, gx_n) + dot(gy_n, gy_n)) : 0.0;
        ar = sqrt(clamp(ar * ar + min(2.0 * variance, 0.3) + min(bends, 0.3), 0.0, 1.0));
    #elif defined(ROOM_METALS)
        // The brass's hinges and levers turn their normals within a few pixels: the lobe
        // widened by the normals' spread over the pixel (Tokuyoshi and Kaplanyan's kernel,
        // its variance half a pixel, at most 0.5), or the highlights break into dashes as the
        // eye moves; the books' gilt as the rest. The window's hardware takes it all over, its
        // antique brass's tarnish and deposits too.
        ar = sqrt(clamp(ar * ar + (metal > 0.9 || window_hw ? min(dot(du, du) + dot(dv, dv), 0.5) : min(2.0 * variance, 0.3)), 0.0, 1.0));
    #else
    #ifdef ROOM_PAINT
        // Painted fillets, mouldings and pane bevels turn sharply across 1–2 px strips:
        // use geometric-normal variance (dFdx/dFdy of v_normal) so curved fillets stay
        // shimmer-free without double-counting paint_tile's Toksvig relief on flat sills/shutters.
        ar = sqrt(clamp(ar * ar + min(0.6 * (dot(nx, nx) + dot(ny, ny)), 0.45), 0.0, 1.0));
    #else
        ar = sqrt(clamp(ar * ar + min(2.0 * variance, 0.3), 0.0, 1.0));
    #endif
    #endif
        vec3 f0 = paper_matt ? albedo : mix(vec3(0.04), albedo, metal);
    #ifdef PHYSICAL_COAT
        // The sun's disc, 0.53 degrees across, widens the lobe by half its angular radius
        // (Karis's widening for a disc light).
        float ak = ar + 0.0023;
    #else
        // The key is a window, not a point: its highlight no sharper than 0.25's.
        float ak = max(ar, 0.06);
    #endif
        float lobes = d_ggx(noh, ak) * v_smith(nov, nl, ak);
    #ifdef ROOM_WALLS
        // The sun's broad sheen (sheen): a second, rougher lobe on the painted wood, the
        // paper (sheen.z of it) and the panelling's oak (room_sun.w of it), one Fresnel and
        // one light for both lobes.
    #ifdef WALLS_OAK
        float on = room_sun.w;
    #else
        float on = kind > 5.5 && kind < 6.5 ? sheen.z : (oak ? room_sun.w : 0.0);
    #endif
        float as = max(sheen.y * sheen.y, 0.06);
        lobes += on * sheen.x * d_ggx(noh, as) * v_smith(nov, nl, as);
    #endif
    #ifdef ROOM_PAINT
        float as = max(sheen.y * sheen.y, 0.06);
        lobes += sheen.x * d_ggx(noh, as) * v_smith(nov, nl, as);
    #endif
        vec3 spec = lobes * f_schlick(f0, voh) * nl * light * open * kept;
        // The room's reflection, with the room baked; the harmonics alone before. Only the
        // floor and the metals see the room sharply (SHARP_BOX): the panelling's grain turns
        // its normals too fast for a window's edge to hold.
        vec3 rv = reflect(-v, ns);
        float ar_env = ar;
        bool matt_floor = false;
    #if defined(ROOM_FLOOR) && defined(PHYSICAL_COAT) && !defined(PLANAR_FLOOR)
        // The wood's finish: the box seen in the wax, along its film's normal (little of the
        // grain and the joints' rounding, or their slopes swing a window's edges pixel by pixel)
        // and as rough as the coat.
        if (coat_w > 0.0) {
            rv = reflect(-v, n_film);
            ar_env = clamp(coat_r * coat_r, 0.05, 1.0);
            matt_floor = true;
        }
    #endif
    #if defined(ROOM_WALLS) && defined(PHYSICAL_COAT)
        // The glazed case's French polish (render3d::glazed_wood 2): the room seen as sharp as
        // the coat is, not as the wood under it, its undulations breaking the windows' and the
        // lit walls' images (mahogany's slopes in n_coat); widened by the spread over the pixel
        // of the mouldings' own normals, not of the coat's (walnut_normal calms those), or the
        // flutes' facets each show the room sharp.
        if (coat_aa > 0.0 && wood_oak[4].y > 1.5) {
            vec3 gx = dFdx(ng);
            vec3 gy = dFdy(ng);
            float ca = coat_r * coat_r;
            float spread = max(variance, 0.15 * (dot(gx, gx) + dot(gy, gy)));
            ar_env = clamp(sqrt(ca * ca + coat_aa * min(2.0 * spread, 0.3)), 0.004, 1.0);
        }
    #endif
        float spec_ao = clamp(pow(nov + ao, exp2(-16.0 * ar - 1.0)) - 1.0 + ao, 0.0, 1.0);
    #if defined(STOVE_PROBE) || defined(GILT_MAP)
        // The probe sees the room from its middle, not from the stove's corner: where the
        // glaze's (or the gilt's) turned normal sends the reflection under its own face, or
        // grazing along it, what it would show is the stove or the wall beside it, not the room.
        float horizon = clamp(1.0 + 1.5 * dot(rv, ng), 0.0, 1.0);
        spec_ao *= horizon * horizon;
    #endif
    #ifdef ROOM_PAINT
        // Narrow window trim rebates and lip sides seen at a grazing angle would otherwise
        // reflect unoccluded sky through Fresnel and alias into 1 px bright lines.
        spec_ao *= mix(1.0, smoothstep(0.06, 0.38, nov), on_window);
    #endif
    #ifdef PLANAR_FLOOR
        // The floor sees the mirror, through the wax's film over the oak, smoother than the
        // oak's own sheen (planar_look.y of its roughness), blurred by the film's lobe, not by
        // the pixel's spread of normals: a board's tilt moves its image whole. The mirror shows
        // what stands there and hides itself, so no occlusion of its own goes on top; past the
        // screen's edge it fades to the room's light that way.
        float film = clamp(mix(rough * planar_look.y, rough, dull), 0.03, 1.0);
    #ifdef PHYSICAL_COAT
        // With the wood's own finish the mirror is its coat's, at the coat's roughness.
        if (coat_w > 0.0) film = clamp(mix(coat_r, rough, dull), 0.03, 1.0);
    #endif
        vec4 seen = planar_seen(p, reflect(-v, n_film), film * film, nov);
        // The room's box only where the mirror doesn't hold all of it (near the screen's edge),
        // so its probes' taps are left out where the mirror covers.
        vec3 env = (seen.a < 1.0 ? mix(room_wide(v_local, rv) * spec_ao, seen.rgb, seen.a) : seen.rgb) * planar.x * wax;
        spec_ao = 1.0;
    #ifdef ROOM_VIEWS
        // The tuner's view of the floor's reflection alone.
        if (planar.y > 0.5) {
            result = vec4(to_srgb(tonemap(env * params.x * shade.w)), 1.0);
            return;
        }
    #endif
        vec3 fc = env_brdf(f0, film, nov);
    #else
    #ifdef SHARP_BOX
    #ifdef ROOM_FLOOR
        // The pixel's spread of reflected directions from the flat floor's: the planks' tilt
        // jumps at the joints, and its derivatives there, taken over pixels in pairs, dot
        // the joints with alternate blurs.
        float px = length(fwidth(reflect(-v, ng)));
    #else
        // The brass sees the room sharp over half its pixel's spread of directions (a
        // quarter sparkled on the hinges: the sun's leaves on the walls it shows), the gilt
        // over a quarter.
    #ifdef ROOM_STOVE
        float px = max(0.5 * length(fwidth(rv)), 2.0 * sqrt(relief_var));
    #elif defined(ROOM_BOOKS)
        float px = metal > 0.5 ? 0.25 * length(fwidth(rv)) : 1.0;
    #else
        float px = metal > 0.5 ? (metal > 0.9 ? 0.5 : 0.25) * length(fwidth(rv)) : 1.0;
    #endif
    #endif
        // The windows' hardware stands in a niche, outside the room's box, where the box's sharp
        // lookup reads far too bright (1.4 times Cycles' on the grip): the room's wide light
        // there, the window's from the niche below.
        // The pixel's spread of reflected directions, for the panes' rims in niche_seen; at most
        // 0.08, or the silhouettes' turning normals average the panes into a bright outline.
        float spread = min(length(fwidth(rv)), 0.08);
    #ifdef FLOOR_REFL
        // The wax reads the baked map alone; elsewhere the room's light that way (the rug, its
        // gloss 0, takes none of it).
        vec3 env = room_baked.x > 0.5 ? (matt_floor ? floor_reflection(p, v_local, rv, ar_env, nov, px) : room_wide(v_local, rv))
                                      : sh_eval(rv) * params.z;
    #else
        vec3 env;
    #ifdef ROOM_STOVE
        env = room_baked.x > 0.5 ? room_reflection(p, v_local, rv, ar_env, nov, px, stove.x < 0.5 ? STOVE_LEAST : 0.01)
                                 : sh_eval(rv) * params.z;
    #else
    #if defined(METAL_PHYSICAL) && !defined(ROOM_BOOKS)
        // The brass under the physical light (the curtains' and the windows' hardware): the
        // room as baked along its reflection, the radiance Cycles' metal reflects.
        if (kind > 11.5 && kind < 12.5 && room_baked.x > 0.5 && refl.w > 0.5) {
            if (window_hw) {
                vec3 niche_ref;
                env = hardware_seen(p, v_local, ns, rv, clamp(rough, 0.08, 0.95), sqrt(ar), ar, irr, niche_ref);
                // Keep the hardware's diffuse bounce bounded by the room-facing niche anchor
                // so side faces don't take the niche probe's 8x sky-direction spike.
                base = albedo * (1.0 - metal) * (diff / PI * light * vis + min(irr, niche_ref * 1.45));
            } else {
                env = refl_seen(p, rv, ar);
            }
        } else
    #endif
    #if defined(ROOM_BOOKS)
        env = room_baked.x > 0.5 ? room_reflection(p, v_local, rv, ar_env, nov, px, 0.01) : sh_eval(rv) * params.z;
    #elif defined(ROOM_METALS) && defined(SHELL_WINDOWS)
        env = room_baked.x > 0.5 ? (window_hw ? niche_seen(p, v_local, rv, ar, spread) : room_reflection(p, v_local, rv, ar_env, nov, px, 0.01))
                                 : sh_eval(rv) * params.z;
    #else
        env = room_baked.x > 0.5 ? (matt_floor ? floor_reflection(p, v_local, rv, ar_env, nov, px) : room_reflection(p, v_local, rv, ar_env, nov, px, 0.01))
                                 : sh_eval(rv) * params.z;
    #endif
    #endif
    #endif
    #elif defined(GILT_MAP)
        // The gilt the room's baked reflection, the rest the room's light that way.
        vec3 env = room_baked.x > 0.5 ? (metal > 0.5 && refl.w > 0.5 ? refl_seen(p, rv, ar_env) : room_wide(v_local, rv)) : sh_eval(rv) * params.z;
    #elif defined(REFL_MAP) && !defined(ROOM_BOOKS)
        vec3 env = room_baked.x > 0.5 ? (refl.w > 0.5 ? refl_seen(p, rv, ar_env) : room_wide(v_local, rv)) : sh_eval(rv) * params.z;
    #else
        vec3 env = room_baked.x > 0.5 ? room_wide(v_local, rv) : sh_eval(rv) * params.z;
    #endif
    #if defined(ROOM_PAINT) && defined(SHELL_WINDOWS)
        // On the horizontal painted timber sill top, grazing reflections toward the window
        // catch the actual bright window panes and dark sash rails, broken up across the
        // horizontal brush/grain grooves and subtle hand-planed board waviness.
        if (sill_top > 0.01 && room_baked.x > 0.5) {
            float sill_spread = min(length(fwidth(rv)), 0.08);
            env = mix(env, niche_seen(p, v_local, rv, ar_env, sill_spread), sill_top);
        }
    #endif
        vec3 fc = env_brdf(f0, sqrt(ar), nov);
    #endif
    #if defined(METAL_PHYSICAL) && !defined(ROOM_BOOKS)
        // Energy-conserving coloured multiscatter GGX for brass (Fdez-Agüera): multiple
        // microfacet bounces multiply by f_avg (enriching gold chroma instead of boosting white
        // grazing Fresnel). On window hardware, conductor grazing tint keeps edges warm gold.
        if (kind > 11.5 && kind < 12.5) {
            if (window_hw) {
                float r_eff = sqrt(ar);
                vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
                vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
                vec4 rr = r_eff * c0 + c1;
                float a004 = min(rr.x * rr.x, exp2(-9.28 * nov)) * rr.x + rr.y;
                vec2 ab = vec2(-1.04, 1.04) * a004 + rr.zw;
                vec3 edge_tint = mix(vec3(1.0), mix(f0, sqrt(max(f0, vec3(1e-4))), 0.5), metal);
                vec3 f_ss = f0 * ab.x + edge_tint * ab.y;
                float e_ss = clamp(ab.x + ab.y, 0.1, 1.0);
                float e_ms = 1.0 - e_ss;
                vec3 f_avg = f0 + (edge_tint - f0) / 21.0;
                vec3 f_ms = f_ss * f_avg * e_ms / max(vec3(1.0) - f_avg * e_ms, vec3(0.05));
                fc = f_ss + f_ms;
                spec *= 1.0 + f_avg * (1.0 / e_ss - 1.0);
            } else {
                float kept = max(env_brdf(vec3(1.0), sqrt(ar), nov).x, 0.1);
                fc /= kept;
                spec *= 1.0 + f0 * (1.0 / kept - 1.0);
            }
        }
    #endif
    #if defined(ROOM_METALS) && !defined(ROOM_BOOKS)
        // Brass in a window's niche (the shutters' hinges) sees the window and the lit reveals
        // the way it faces out, not the room's box behind the glass; the windows' own hardware
        // (its fraction a half) sees the panes beside it (niche_seen).
        if (metal > 0.9 && !window_hw && v_local.z < room_box.z && !(kind > 11.5 && kind < 12.5 && refl.w > 0.5))
            env = mix(env, lace_light.rgb / max(params.x * shade.w, 1e-3), clamp(0.6 - dot(rv.xz, axes.zw), 0.15, 1.0));
    #endif
        spec *= gloss;
        fc *= gloss;
        vec3 color = (base * (paper_matt ? vec3(1.0) : 1.0 - fc) + spec + env * fc * spec_ao) * params.x * shade.w;
    #ifdef PHYSICAL_COAT
        if (coat_w > 0.0) {
            // The wood's own finish (render3d::Wood), as Cycles' Principled takes it with the
            // base's specular 0 (scene.py's finished_wood): the wood matt under its coat, the
            // film and the wood of nearly one index, and the coat's lobe at its own weight and
            // roughness reflecting the room (on the floor the mirror), the wood lit by what it
            // leaves. The base's own rough lobe was a milky veil (task 122, Cycles' s1).
            // On the glazed case's walnut the coat's lobe widens by the normals' spread over the
            // pixel as the base's does (Tokuyoshi and Kaplanyan's kernel): its flutes and the
            // stiles' arrises turn through 50-90° under a pixel or two, and at the coat's 0.17 the
            // sun and the windows broke into bright dashes along them.
            float coat_a = coat_r * coat_r;
            if (coat_aa > 0.0) coat_a = sqrt(coat_a * coat_a + coat_aa * min(2.0 * variance, 0.3));
            float ca = coat_a + 0.0023;
            vec3 coat_spec = coat_w * d_ggx(noh, ca) * v_smith(nov, nl, ca) * f_schlick(f0, voh) * nl * light * open * kept;
            vec3 coat_fc = coat_w * env_brdf(f0, sqrt(coat_a), nov);
            vec3 coat_env = env * spec_ao;
        #ifdef PLANAR_FLOOR
            coat_fc = coat_w * env_brdf(f0, film, nov);
            coat_env = env / max(planar.x, 1e-3);
        #endif
            color = (base * (1.0 - coat_fc) + coat_spec + coat_env * coat_fc) * params.x * shade.w;
        }
    #endif
    #ifdef ROOM_VIEWS
        // The tuner's view of the sun's highlights alone, ×4.
        if (sheen.w > 0.5) color = spec * 4.0 * params.x * shade.w;
    #endif
        result = room_out(color, 1.0);
    #ifdef ROOM_VIEWS
        // The tuner's views: the screen's occlusion alone, or all the indirect light keeps.
        if (ssao.y > 0.5) result = vec4(vec3(ssao.y > 1.5 ? ao : screen_ao), 1.0);
        // The tuner's view of the indirect light alone, on a grey of 0.45.
        if (ssao.y > 2.5 && ssao.y < 3.5) result = vec4(to_srgb(tonemap(irr * 0.45 * params.x * shade.w)), 1.0);
        // The tuner's view of broken values: red where a term isn't finite (by its bits, which
        // fast math keeps), yellow where the light is absurd (over 64 exposed), the picture a
        // quarter as bright elsewhere.
        if (ssao.y > 3.5 && ssao.y < 4.5) {
            uvec4 e = (floatBitsToUint(vec4(color, length(n))) >> 23) & 255u;
            uvec4 f = (floatBitsToUint(vec4(env, spec.r + irr.r + base.r)) >> 23) & 255u;
            bool broken = any(equal(e, uvec4(255u))) || any(equal(f, uvec4(255u)));
            bool absurd = max(max(color.r, color.g), color.b) > 64.0;
            result = broken ? vec4(1.0, 0.0, 0.0, 1.0) : (absurd ? vec4(1.0, 1.0, 0.0, 1.0) : vec4(result.rgb * 0.25, 1.0));
        }
        // The tuner's views of the material as Cycles' passes have it (sRGB of the linear
        // values): its diffuse colour (Diffuse Color) or its reflectance (Glossy Color).
        if (ssao.y > 4.5) result = vec4(to_srgb(ssao.y < 5.5 ? albedo * (1.0 - metal) : fc), 1.0);
    #endif
    #endif
    }
    #elif defined(MIRROR_CHEAP)
    // The floor's cheap mirror world (render3d::mirror_cheap, the light tuner's
    // --mirror-cheap): what the wax blurs and fades needs no detail of its own. Each surface
    // at its mean colour (its map's last mip, or its look's colours mixed by their mask's
    // mean), the brass one tint, lit by the baked light and the corners' shade and by the sun
    // through the windows' outlines at the casements' and the lace's mean share
    // (cheap_open); no highlights, no reflections, nothing small (the cord) drawn.
    // How much of a sash its stiles, rails and bars let through (casement's mean over it,
    // two planes' share each): the lower sash's, the upper's, which has more bars.
    const float CHEAP_LOWER_SASH = 0.84;
    const float CHEAP_UPPER_SASH = 0.6;
    // A casement as its blind frame's opening less the transom and the meeting stiles (as
    // casement has them), each sash at its mean.
    float cheap_casement(vec2 w, float soft, float transom) {
        float x = abs(w.x);
        float open = min(0.49 - x, min(w.y - (shell_niche.y + 0.03), (shell_niche.y + shell_niche.z - 0.06) - w.y));
        open = min(open, min(abs(w.y - transom) - 0.045, x - 0.0675));
        return smoothstep(-soft, soft, open) * mix(CHEAP_LOWER_SASH, CHEAP_UPPER_SASH, step(transom, w.y));
    }
    float cheap_open(vec3 p) {
        if (room.y <= 0.0) return 1.0;
        vec3 l = light_dir.xyz;
        vec2 nw = -axes.zw;
        vec2 along = axes.xy;
        float toward = dot(l.xz, nw);
        if (toward < 0.05) return 0.0;
        float metre = shell.w;
        float widen = shell_sun.x > 0.0 ? shell_sun.x : room.z;
        float d = dot(p.xz, nw);
        float half_w = shell_niche.x;
        float rise = shell_niche.w;
        float radius = (half_w * half_w + rise * rise) / (2.0 * rise);
        float arch_mid = shell_niche.y + shell_niche.z + rise - radius;
        float t = max((shell.y - d) / toward, 0.0);
        float tl = (shell.y - shell_glass.z - d) / toward;
        // The transom between the sashes (casement's zt).
        float transom = shell_niche.y + shell_niche.z * 2.0 / 3.0;
        // The lace's mean cover (its mask's last mip), as lace_shadow takes it.
        float cover = mix(0.5, textureLod(lace_mask, vec2(0.5), 20.0).r, LACE_PATTERN_SHOWN);
        float flat_lets = 1.0 - clamp(mix(LACE_NET_STOPS, 1.0 - shell_glass.w, cover), 0.0, 0.9);
        float lit = 0.0;
        for (int i = 0; i < 3; i++) {
            if (float(i) >= shell.x) break;
            float mid = shell_mids[i];
            vec3 q = p + l * t;
            vec2 w = vec2(dot(q.xz, along) - mid, q.y - shell.z) / metre;
            float soft = (0.03 + widen * t) / metre;
            float head = arch_mid + sqrt(max(radius * radius - w.x * w.x, 0.0));
            float through = smoothstep(-soft, soft, min(half_w - abs(w.x), min(w.y - shell_niche.y, head - w.y)));
            if (through < 0.001) continue;
            // The two casements, each its glazed opening at its sash's mean.
            float glazed = 1.0;
            for (int k = 0; k < 2; k++) {
                float tk = (shell.y + (k == 0 ? shell_glass.x : shell_glass.y) - d) / toward;
                if (tk <= 0.0) continue;
                vec3 g = p + l * tk;
                vec2 wg = vec2(dot(g.xz, along) - mid, g.y - shell.z) / metre;
                float soft_g = (0.03 + widen * tk) / metre;
                glazed *= glazing(wg, soft_g);
                through *= cheap_casement(wg, soft_g, transom);
            }
            if (tl > 0.5) {
                vec3 c = p + l * tl;
                vec2 wl = vec2(dot(c.xz, along) - mid, c.y - shell.z) / metre;
                vec2 e = lace_edges(wl.y);
                float x = abs(wl.x);
                float soft_l = (0.03 + widen * tl) / metre + LACE_SOFT * tl / metre;
                float edge = min(min(x - e.x, e.y - x), min(wl.y - 0.07, 3.7 - wl.y));
                float lets = pow(flat_lets, max(0.55 / max(e.y - e.x, 0.05), 1.0));
                float inside = smoothstep(-soft_l, soft_l, edge);
                through = through * mix(1.0, lets, inside)
                        + window_view.y * LACE_FORWARD * LACE_GLAZED * glazed * inside * (1.0 - lets);
            }
            lit += through;
        }
        lit = min(lit, 1.0);
        if (tree.x > 0.0 && lit > 0.001) {
            // The tree's limbs and leaves as one blurred tap of its map.
            float back = d / toward;
            vec2 m = vec2(dot(p.xz, along) - dot(l.xz, along) * back, p.y - l.y * back);
            vec4 tm = textureLod(tree_map, (m - tree.zw) / tree.xy + 0.5, 3.0 + tree_blur.z);
            lit *= tm.a * tm.r * tm.g * tm.b;
        }
        return lit;
    }

    void main() {
        vec3 p = v_world;
        vec3 ng = normalize(v_normal);
    #ifdef CHEAP_TABLE
        // The table: its wood's mean, lit by its own probes on its axis (TABLE_FRAG's
        // room_light_at), the top's shade on the edge and the base, the top's and the
        // column's and legs' on the sun (table_shade).
        vec3 l = light_dir.xyz;
        float ao = clamp(v_ao, 0.0, 1.0);
        // The chairs' tapestry and braid by their means (tools/materials/tapestry.py's).
        vec3 albedo = v_mat > 6.5 ? vec3(0.38, 0.29, 0.15) : v_mat > 5.5 ? vec3(0.413, 0.272, 0.169) : textureLod(own_albedo, vec2(0.5), 20.0).rgb;
        if (v_mat > 3.5 && v_mat < 4.5) {
            float from_mid = length(p.xz - vec2(0.0, TABLE_Z));
            float e = (TABLE_TOP - p.y) / max(t_shape.x - from_mid, 0.5);
            ao *= 1.0 - (1.0 - t_pool.z) / (1.0 + e * e) * (0.6 + 0.4 * max(ng.y, 0.0));
        } else if (v_mat < 3.5) {
            ao *= mix(1.0 - t_pool.z, 1.0, smoothstep(TABLE_TOP - 0.6, TABLE_TOP, p.y));
        }
        float k = clamp(((p.y - t_shape.y) / t_shade.w - 0.15) / 0.3, 0.0, 3.0);
        int i = int(min(floor(k), 2.0));
        float f = k - float(i);
        vec3 a = vec3(t_light[3 * i].x + dot(t_light[3 * i].yzw, ng), t_light[3 * i + 1].x + dot(t_light[3 * i + 1].yzw, ng),
                      t_light[3 * i + 2].x + dot(t_light[3 * i + 2].yzw, ng));
        int j = i + 1;
        vec3 b = vec3(t_light[3 * j].x + dot(t_light[3 * j].yzw, ng), t_light[3 * j + 1].x + dot(t_light[3 * j + 1].yzw, ng),
                      t_light[3 * j + 2].x + dot(t_light[3 * j + 2].yzw, ng));
        float over = smoothstep(TABLE_TOP - 0.5, TABLE_TOP, p.y);
        vec3 irr = (max(mix(a, b, f), vec3(0.0)) + sh_eval(ng) * params.z * t_mix.y + t_shade.rgb) * mix(t_mix.z, 1.0, over);
        float nol = dot(ng, l);
        float sun_in = nol > 0.0 ? cheap_open(p) * table_shade(p, l) : 0.0;
        float pattern = mix(sun_in, mix(1.0 - room.y, 1.0, sun_in), t_mix.w);
        vec3 c = albedo * (clamp(nol, 0.0, 1.0) / PI * light_color.rgb * light_dir.w * pattern + irr * ao);
        result = room_out(c * params.x, 1.0);
    #else
        vec3 lp = v_local;
        float kind = floor(v_extra.y + 0.001);
        float own = v_extra.y - kind;
        float ao = clamp(v_extra.x, 0.0, 1.0);
        vec3 albedo;
        bool oak = kind < 5.5;
        if (oak) {
            // The panelling's oak, each piece its own tone, the thresholds paler; its grime.
            albedo = textureLod(own_albedo, vec2(0.5), 20.0).rgb * (1.0 + 0.16 * (own - 0.5));
            if (table.z > 0.0) albedo = tinted(albedo, table.zw);
            if (own > 0.925) albedo *= vec3(1.45, 1.38, 1.25);
            else if (own > 0.9005) albedo = wood_oak[4].y > 1.5 ? MAHOGANY : WALNUT;
            albedo *= mix(0.55, 1.0, smoothstep(0.5, 1.0, ao));
        } else if (kind < 6.5) {
            albedo = mix(srgb(paper.rgb), srgb(gold.rgb), textureLod(paper_mask, vec2(0.5), 20.0).r);
        } else if (kind < 7.5) {
            albedo = srgb(stone.rgb) * (0.4 + textureLod(stone_tile, vec2(0.5), 20.0).r);
        } else if (kind < 8.5) {
            float tone = textureLod(plaster_tone, vec2(0.5), 20.0).r;
            tone = mix(tone, 1.0, 0.35 * (step(0.25, own) - step(0.595, own)));
            bool above = p.y > room_heights.x - 0.27 * shell.w;
            albedo = above ? mix(srgb(ceiling_shade.rgb), srgb(ceiling_light.rgb), tone)
                           : mix(srgb(plaster_shade.rgb), srgb(plaster_light.rgb), tone);
            if (own > 0.595 && !above) albedo = mix(srgb(paper.rgb), albedo, clamp((own - 0.6) / 0.39, 0.0, 1.0));
            if (shell_sun.z > 0.0 && above) albedo = tinted(albedo, shell_sun.zw);
        } else if (kind < 9.5) {
            albedo = srgb(paint.rgb);
        } else if (kind < 13.5) {
            albedo = srgb(kind > 11.5 && own > 0.25 ? WINDOW_BRASS.rgb : brass.rgb);
            if (kind > 11.5 && own > 0.25 && window_metal.x >= 1.0) {
                vec4 cover;
                vec3 tint;
                vec3 mean;
                vec2 surface;
                brass_level(window_metal.x, window_metal.y, cover, tint, mean, albedo, surface);
            }
        } else if (kind > 14.5) {
            // The stove's glaze, its body's colour.
            albedo = srgb(vec3(0.804, 0.835, 0.745)) * 0.95;
        } else {
            // A book: its cover, faded as the room's shader fades it.
            float code = floor(own * books.z);
            vec3 c = book_cover[int(mod(code, 32.0))].rgb * 0.8;
            float fade = floor(code / 256.0) * books.y * books.x;
            float lum = dot(c, vec3(0.3, 0.59, 0.11));
            albedo = srgb(clamp(mix(c, lum * vec3(1.08, 0.98, 0.82) + 0.06, fade), 0.0, 1.0));
        }
        if (kind < 13.5 && shell.x > 0.5) {
            vec2 size = vec2(textureSize(corner_map, 0));
            vec2 lo = vec2(mod(v_box.x, 4096.0), floor(v_box.x / 4096.0)) + 0.5;
            vec2 hi = vec2(mod(v_box.y, 4096.0), floor(v_box.y / 4096.0)) + 0.5;
            ao *= texture(corner_map, clamp(v_corner * size, lo, hi) / size).r;
        }
        vec3 l = light_dir.xyz;
        vec3 light = oak ? room_sun_color(room_sun.z) * (light_dir.w * shell_sun.y * room_sun.y)
                         : room_sun_color(room_sun.x) * (light_dir.w * shell_sun.y);
        float nol = dot(ng, l);
        float open = nol > 0.0 ? cheap_open(p) : 0.0;
        float fill = room_baked.x > 0.5 ? room_baked.y : 1.0;
        float vis = room.y > 0.0 ? open + fill * (1.0 - room.y) * (1.0 - open) * ao : 1.0;
        vec3 c = albedo * (max(nol, 0.0) / PI * light * vis + room_irradiance(lp, ng) * ao);
        result = room_out(c * params.x * shade.w, 1.0);
    #endif
    }
    #elif defined(NICHE_MAP_BAKE)
    // The niches' map (render3d::niche_map_pass, NICHE_MAP_BAKE): niche_lit at each texel's
    // point, by niche_cells's layout; the head at its arch's height. A triangle over the map
    // (BOX_MAP_VERT), gl_FragCoord its texel.
    void main() {
        vec3 c = niche_cells();
        vec2 q = floor(gl_FragCoord.xy);
        float chart = floor(q.x / c.x);
        float win = floor(chart / 4.0);
        float face = chart - 4.0 * win;
        float d = (q.x - chart * c.x) * NICHE_TEXEL;
        float s = q.y * NICHE_TEXEL - NICHE_PAST;
        float half_w = shell_niche.x;
        float rise = shell_niche.w;
        float radius = (half_w * half_w + rise * rise) / (2.0 * rise);
        float x = face < 0.5 ? -half_w : (face < 1.5 ? half_w : s - half_w);
        float y = face < 1.5 ? shell_niche.y + s
                : (face < 2.5 ? shell_niche.y : shell_niche.y + shell_niche.z + rise - radius + sqrt(max(radius * radius - x * x, 0.0)));
        float metre = shell.w;
        vec3 p = vec3(0.0, shell.z + y * metre, 0.0);
        p.xz = axes.xy * (shell_mids[int(min(win, 2.0))] + x * metre) - axes.zw * (shell.y + d * metre);
        vec3 along = vec3(axes.x, 0.0, axes.y);
        vec3 n = face < 0.5 ? along : (face < 1.5 ? -along : vec3(0.0, face < 2.5 ? 1.0 : -1.0, 0.0));
        result = win < shell.x ? niche_lit(p, n) : vec4(0.0);
    }
    #else
    // The box's map (render3d::box_map_pass, BOX_MAP_BAKE): box_irradiance at each texel's
    // middle, by box_cell's layout; nothing past the cells. A triangle over the map
    // (BOX_MAP_VERT), gl_FragCoord its texel.
    void main() {
        vec2 q = gl_FragCoord.xy;
        vec3 faces[6] = vec3[6](vec3(0.0, 1.0, 0.0), vec3(0.0, -1.0, 0.0), vec3(1.0, 0.0, 0.0), vec3(-1.0, 0.0, 0.0),
                                vec3(0.0, 0.0, 1.0), vec3(0.0, 0.0, -1.0));
        result = vec4(0.0);
        for (int k = 0; k < 6; k++) {
            vec2 at, size, extent;
            box_cell(faces[k], at, size, extent);
            vec2 f = q - at;
            if (any(lessThan(f, vec2(0.0))) || any(greaterThanEqual(f, size))) continue;
            vec2 w = min(f * BOX_MAP_TEXEL, extent);
            vec3 nl = faces[k];
            vec3 h = nl.y != 0.0 ? vec3(room_box.x + w.x, nl.y > 0.0 ? shell.z : room_heights.x, room_box.z + w.y)
                   : (nl.x != 0.0 ? vec3(nl.x > 0.0 ? room_box.x : room_box.y, shell.z + w.y, room_box.z + w.x)
                                  : vec3(room_box.x + w.x, shell.z + w.y, nl.z > 0.0 ? room_box.z : room_box.w));
            result = vec4(box_irradiance(h, nl), 1.0);
        }
    }
    #endif
    """;

// ROOM_FRAG's groups, one pipeline each (render3d::room_group), each holding only its
// materials' code: the floor; the walls' surfaces (the panelling oak, the paper, the plaster
// and the ceiling, the cord); the painted wood (the doors and the windows' joinery); the
// sills' stone; the metals (the brass, the books with their gilt); the glass and the lace, a
// mesh of their own, blended.
let ROOM_FLOOR = "#define ROOM_FLOOR 1\n";
let ROOM_WALLS = "#define ROOM_WALLS 1\n";
let ROOM_PAINT = "#define ROOM_PAINT 1\n";
let ROOM_SILL = "#define ROOM_SILL 1\n";
let ROOM_METALS = "#define ROOM_METALS 1\n";
// With ROOM_METALS, the books alone (render3d::GROUP_BOOKS): the brass's and the windows'
// hardware's code left out, which the books' registers spilled for, unused.
let ROOM_BOOKS = "#define ROOM_BOOKS 1\n";
// With ROOM_WALLS, the panelling's oak alone (render3d::GROUP_OAK: the hall's bookcases, the
// wainscot, the thresholds): the paper's, the plaster's, the cord's and the glazed case's code
// left out.
let WALLS_OAK = "#define WALLS_OAK 1\n";
// The window wall's niches' sides in the walls', the oak's and the paint's reflection from the
// room's reflection map, not worked out (render3d::refl_wall_cheap, the light tuner's option).
let REFL_WALL_CHEAP = "#define REFL_WALL_CHEAP 1\n";
let ROOM_STOVE = "#define ROOM_STOVE 1\n";
let STOVE_PHYSICAL = "#define STOVE_PHYSICAL 1\n";
let STOVE_PROBE = "#define STOVE_PROBE 1\n";
// With ROOM_BOOKS under the physical light, the gilt sees the room's baked reflection
// (refl_seen) in place of the sharp box (render3d::books_gilt_map, on; task 161).
let GILT_MAP = "#define GILT_MAP 1\n";
let ROOM_GLASS = "#define ROOM_WINDOW 1\n#define ROOM_GLASS 1\n";
// The glazed bookcase's glass in ROOM_GLASS's place (room_shell's glazed_case, task 138).
let CASE_GLASS = "#define CASE_GLASS 1\n";
// Its glass as before task 146 (render3d::case_glass 0): the windows in its reflection a flat
// light over the casements' glass; its own plain waves and both faces' Fresnel in full.
let CASE_FLAT_WINDOWS = "#define CASE_FLAT_WINDOWS 1\n";
let CASE_PLAIN_GLASS = "#define CASE_PLAIN_GLASS 1\n";
// Its glass's sharp lookups in the room's reflection by a cubic B-spline (render3d::case_sharp).
let CASE_SHARP = "#define CASE_SHARP 1\n";
let ROOM_LACE = "#define ROOM_WINDOW 1\n#define ROOM_LACE 1\n";
// The lace as model3d's room_light describes it, its HDR pipeline's under the light tuner's
// --light physical (room_light::lace_described, task 124).
let LACE_DESCRIBED = "#define LACE_DESCRIBED 1\n";
// The floor that sees the mirror (render3d::planar_shown), the standard and high tiers';
// without it the floor sees the room's box.
let PLANAR_FLOOR = "#define PLANAR_FLOOR 1\n";
// The floor's pieces where the table's map doesn't reach, and of those the ones the sun
// can't reach through the shell's windows (render3d::SunDerived, the latter with both
// defines): without the table's taps and the sun's trace, which the bake proved give nothing
// there.
let FLOOR_SHADE = "#define FLOOR_SHADE 1\n";
let FLOOR_NO_TABLE = "#define FLOOR_NO_TABLE 1\n";
// The sun's visibility in a pass of its own (render3d_gpu::sun_vis_pass, task 155):
// SUN_VIS_PASS writes ROOM_FRAG's or TABLE_FRAG's open times kept and returns; SUN_VIS reads it
// back at the pixel in place of the trace (sun_vis in the shell map's slot, or the table's after
// its view out).
let SUN_VIS_PASS = "#define SUN_VIS_PASS 1\n";
let SUN_VIS = "#define SUN_VIS 1\n";
// The room's box seen sharply (room_reflection): the metals outside the mirror, and the
// floor without the mirror. The rest takes room_wide, which room_reflection is for them (a
// surface not a metal has px 1, so sharp 0).
let SHARP_BOX = "#define SHARP_BOX 1\n";
// The coated floor's wax on the room's baked reflection alone (render3d::floor_refl_only),
// with PHYSICAL_COAT and SHARP_BOX: the box's sharp lookups and the tuner's panoramas left
// out, which the floor's registers spilled for, unused, at twice the floor's time (task 131).
let FLOOR_REFL = "#define FLOOR_REFL 1\n";
// With FLOOR_REFL, the floor drawn into render3d::floor_view_pass's map: the view out in its wax
// alone, which FLOOR_REFL's floor reads.
let FLOOR_VIEW_PASS = "#define FLOOR_VIEW_PASS 1\n";
// The metals under the physical light (render3d::physical_coat): the brass's reflectance as
// Cycles' multiscatter GGX has it, the windows' hardware occluded as the brass (task 131).
let METAL_PHYSICAL = "#define METAL_PHYSICAL 1\n";
// The painted wood under the physical light: the room's reflection map and the windows past
// the glass, as the walls see them, in place of the probes' wide light.
let PAINT_PHYSICAL = "#define PAINT_PHYSICAL 1\n";
// The antique window glass under the physical light (render3d::physical_coat): reads the
// room's reflection map (refl_map) warped by the per-pane hand-blown waviness.
let GLASS_PHYSICAL = "#define GLASS_PHYSICAL 1\n";
// The probe volumes in the baked light (render3d::volumes_light: the light tuner's --light
// physical), on the desktop's HDR tier: the paint's, the sills' and the metals' groups, which
// the windows' spaces between the panes hold.
let PROBE_VOLUMES = "#define PROBE_VOLUMES 1\n";
// The varnish and the wax as clear coats (render3d::physical_coat: the light tuner's --light
// physical), on the desktop's HDR tier: the walls' group (the panelling oak's coat over its
// grain) and the floor's; the highlights as sharp as the sun's disc allows, the reflections
// the light arriving there.
let PHYSICAL_COAT = "#define PHYSICAL_COAT 1\n";
// The sharp box's light from the box's map (render3d::box_map), on the phone's tier: the
// floor's and metals' pipelines with SHARP_BOX and NO_SSAO; the map's bake (BOX_MAP_BAKE,
// with no group's define, so ROOM_HEAD declares the opaque groups' shared textures alone).
let BOX_MAP = "#define BOX_MAP 1\n";
let BOX_MAP_BAKE = "#define BOX_MAP_BAKE 1\n";
// The niches' sides in the walls', the oak's and the paint's reflection from the niches' map
// (render3d::niche_map) under the physical light, their sun worked out; the map's bake
// (NICHE_MAP_BAKE, as BOX_MAP_BAKE with no group's define, and PROBE_VOLUMES for the paint's).
let NICHE_MAP = "#define NICHE_MAP 1\n";
let NICHE_MAP_BAKE = "#define NICHE_MAP_BAKE 1\n";
// The light tuner's views of the room (render3d::room_views_on: the screen's occlusion, the
// indirect light, the sun's highlights, the floor's reflection alone), in pipelines of
// their own made while one is on: their code cost the room 0.55 ms at 3024 × 1890 where
// none was shown. With the screen's maps only, never in the mirror.
let ROOM_VIEWS = "#define ROOM_VIEWS 1\n";
// The depth of field's depth (render3d::depth_pass) through the glass and lace's mesh: the
// glass leaves the view out behind it as far as it is (nothing written), the lace writes its
// depth where its thread covers half the pixel or more, its coverage as ROOM_FRAG's lace
// takes it (lace_place is LIGHT_FN's); tile the room block's (render3d::LaceDepth).
let LACE_DEPTH_FRAG = """
    layout(location = 0) in vec3 v_world;
    layout(location = 1) in vec3 v_normal;
    layout(location = 2) in vec2 v_uv;
    layout(location = 3) in vec2 v_extra;
    layout(set = 2, binding = 0) uniform sampler2D lace_mask;
    layout(set = 3, binding = 1) uniform LaceDepth { vec4 tile; };
    vec2 lace_place(vec2 uv) {
        float k = (0.375 * tile.z - uv.y) / tile.z;
        float row = k > 0.0 ? 1.0 + min(k, 0.3745) : fract(k);
        return vec2(uv.x / tile.z, row * (1024.0 / 1408.0));
    }
    void main() {
        vec2 lg = vec2(1.0, -1024.0 / 1408.0) / tile.z;
        vec2 ux = dFdx(v_uv) * lg;
        vec2 uy = dFdy(v_uv) * lg;
        if (floor(v_extra.y + 0.001) < 10.5) discard;
        float cover = textureGrad(lace_mask, lace_place(v_uv), ux, uy).r;
        vec3 v = normalize(eye.xyz - v_world);
        float a = 1.0 - pow(1.0 - 0.8 * cover, 1.0 / max(abs(dot(normalize(v_normal), v)), 0.5));
        if (a < 0.5) discard;
    }
    """;
