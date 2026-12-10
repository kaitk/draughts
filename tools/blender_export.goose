// The library room as the light tuner shows it, for Blender (tools/blender/README.md):
// the shell with its joinery, bookcases, books, stove and curtains, the window's glass and
// lace, the rug, the games table and its two chairs, as an OBJ with an object a part and
// material, its uvs kept; and scene.json beside it with the sun, the sky, the albedos and
// the tuner's named views. All in one frame: metres, z up, the table's middle on the floor
// at the origin, x = the table's plan x less the plan's x, y = the plan's y less the
// table's (a turn of the room's frame, not a mirror; the plan's frame is mirrored).
//
//   goose build -o build/blender/export tools/blender_export.goose
//   build/blender/export [--out build/blender] [--table-at 4.4,5.8] [--sun AZ,HEIGHT (0,15)]
//       [--window-turn DEG (12)] [--table-turn DEG (25)] [--lace-hang M (0.15)] [--books on|off]
//       [--chairs on|off] [--rug on|off] [--backs on|off (the casements' backs, which the room's mesh leaves
//       out: room_scene::casement_backs; on)] [--sun-color height|key (the sun's colour by its height, or the
//       key's at 0.6 of its saturation: room_scene::light_of; height)] [--sun-take K,H (the sun's strength over
//       the clear sky's and the height its colour is taken as, -1 its own: --light physical's autumn, 0.25,8)]
//       [--box-window on|off (task 127's window; on; off window B, to be dropped)]
//       [--window-metal LEVEL,MOTTLE,ROUGH,PANES (the tuner's: task 129's antique brass on the hardware;
//       its --light physical default, 1.5,0.5,0,1)]
//       [--tree on|off (the maple outside as the tuner's --tree-draw all draws it, tree_wood and
//       tree_leaves, and leaf_atlas.png: add_tree; on)]
//       [--maple qsm[,HEIGHT_M[,YAW_DEG[,DX_M[,DZ_M]]]]|habit (the tuner's: the Espoo scan by default,
//       render3d::set_maple; habit the procedural maple)]
//
// --maps on (the default; off the fast export, about 20 s less, its surfaces flat in Cycles) also
// writes, from the app's own code on the GPU, the table's wood maps
// (table_albedo.png, table_normal.png), the panelling oak's field (wall_albedo.png,
// wall_normal.png), the floor laid out in its uv as --light physical --woods ours draws it
// (floor_albedo.png, floor_normal.png, --floor-mm a texel, 2) and the glazed case's mahogany
// atlas (case_albedo.png, case_normal.png), so open no window: GOOSE_GFX_HEADLESS=1.
//
// The defaults are the tuner's at its default placement (less-turned), and the room has
// everything the tuner's --light physical draws by default; a part left out is an opt-out.
import std;
import os;
import vec;
import math;
import binary;
import gfx;
import model3d from "../src/model3d";
import render3d from "../src/render3d";
import badges from "../src/badges";
import .room_scene;
import .room_woods;

let M: f32 = 30.48;   // surfaces::METRE

var table_at = float2 { 4.4, 5.8 };
var axes = float4_0;  // the room's frame: along.x, along.y, into.x, into.y

// A plan point (metres) into the export's frame.
fn from_plan(p: float3) -> float3 { float3 { table_at.x - p.x, p.y - table_at.y, p.z } }
// A room-frame point (world units, ROOM_VERT's v_local) and direction into the export's frame.
fn from_room(p: float3) -> float3 { float3 { p.x / M, -p.z / M, (p.y - surfaces::FLOOR_Y) / M } }
fn dir_from_room(n: float3) -> float3 { float3 { n.x, -n.z, n.y } }
// The board's world into the room's frame (the inverse of ROOM_VERT's turn).
fn room_from_world(p: float3) -> float3 {
    float3 { axes.x * p.x + axes.y * p.z, p.y, axes.z * p.x + axes.w * p.z }
}

fn flag_value(argv: u8[:][>..]&, name: const u8[:]) -> i64 {
    for a, i in argv { if a == name && i + 1 < argv.len { return i + 1; } }
    return -1;
}
fn number(argv: u8[:][>..]&, name: const u8[:], otherwise: f32) -> f32 {
    let at = flag_value(argv, name);
    guard at > 0 else { return otherwise; }
    let v, ok = parse_flt(argv[at]);
    guard ok else { abort(str(name, ": a number")); }
    return v as f32;
}
fn two(argv: u8[:][>..]&, name: const u8[:], otherwise: float2) -> float2 {
    let at = flag_value(argv, name);
    guard at > 0 else { return otherwise; }
    let a, b, more = split_once(argv[at], ",");
    let x, ok_x = parse_flt(a);
    let y, ok_y = parse_flt(b);
    guard more && ok_x && ok_y else { abort(str(name, ": two numbers, a,b")); }
    return float2 { x as f32, y as f32 };
}
// Up to four numbers x,y,z,w; those not given `otherwise`'s.
fn four(argv: u8[:][>..]&, name: const u8[:], otherwise: float4) -> float4 {
    let at = flag_value(argv, name);
    guard at > 0 else { return otherwise; }
    var v:    f32[4]      = [otherwise.x, otherwise.y, otherwise.z, otherwise.w];
    var rest: const u8[:] = argv[at];
    for i in 4 {
        let part, after, more = split_once(rest, ",");
        let x, ok = parse_flt(part);
        guard ok else { abort(str(name, ": up to four numbers, x,y,z,w")); }
        v[i] = x as f32;
        guard more else { break; }
        rest = after;
    }
    return float4 { v[0], v[1], v[2], v[3] };
}
fn switch(argv: u8[:][>..]&, name: const u8[:], otherwise: bool) -> bool {
    let at = flag_value(argv, name);
    guard at > 0 else { return otherwise; }
    return argv[at] == "on";
}

// One mesh in the export's frame: positions, normals, uvs as made, and each triangle's part.
struct Part { name: u8[..32], kind: f32 }
var pos:   float3[>..] = [];
var nrm:   float3[>..] = [];
var uvs:   float2[>..] = [];
var extra: float3[>..] = [];  // a vertex's occlusion and its piece's own tone (mat's fraction); b a leaf's colour's
var tris:  u32[>..]    = [];
var part:  i64[>..]    = [];  // a triangle's
var parts: Part[>..]   = [];

fn part_of(name: const u8[:], kind: f32) -> i64 {
    for p, i in parts { if p.name[..] == name { return i; } }
    var n: u8[..32] = [];
    n.append(name);
    parts.push(Part { n, kind });
    return parts.len - 1;
}

// The shell's material kinds (surfaces::MAT_*) by name; the plaster facing down is the ceiling,
// the brass with a half's fraction (own) the windows' metal (room_shell::WINDOW_HARDWARE), the oak
// in the glazed case's bands (room_shell's GLAZED_OWN, GLAZED_VENEER) its mahogany, `case_wood`.
fn shell_part(kind: i64, own: f32, n: float3) -> i64 {
    if kind == 12 && own > 0.25 { return part_of("window_metal", 12.5); }
    if kind == 5 && own > 0.9005 && own < 0.925 { return part_of("case_wood", 5.9); }
    return match kind {
        4 => part_of("floor", 4.0),
        5 => part_of("oak", 5.0),
        6 => part_of("paper", 6.0),
        7 => part_of("stone", 7.0),
        8 => if n.z < -0.7 { part_of("ceiling", 8.0) } else { part_of("plaster", 8.0) },
        9 => part_of("paint", 9.0),
        10 => part_of("glass", 10.0),
        11 => part_of("lace", 11.0),
        12 => part_of("brass", 12.0),
        13 => part_of("cord", 13.0),
        14 => part_of("books", 14.0),
        15 => part_of("stove_tile", 15.0),
        16 => part_of("case_glass", room_shell::MAT_CASE_GLASS),
        _ => part_of(str("shell_kind_", kind)[..], kind),
    };
}
fn prop_part(kind: i64) -> i64 {
    return match kind {
        3 => part_of("table_top", 3.0),
        4 => part_of("table_base", 4.0),
        5 => part_of("chair_wood", 5.0),
        6 => part_of("chair_seat", 6.0),
        7 => part_of("chair_trim", 7.0),
        8 => part_of("chair_wood", 5.0),
        9 => part_of("brass", 12.0),
        _ => part_of(str("prop_kind_", kind)[..], kind),
    };
}

// Adds a mesh: room: the shell's frame (else the board's world).
fn add(verts: mesh::Vertex[>..]&, indices: u32[>..]&, room: bool, props: bool) {
    let first = pos.len;
    for v in verts {
        let p = if room { v.pos } else { room_from_world(v.pos) };
        let n = if room { v.normal } else { room_from_world(v.normal) };
        pos.push(from_room(p));
        nrm.push(normalize(dir_from_room(n)));
        uvs.push(v.uv);
        extra.push(float3 { v.ao, v.mat - floor(v.mat + 0.001), 0.0 });
    }
    for t in indices.len / 3 {
        let a = indices[3 * t];
        let v = verts[a as i64];
        let kind = floor(v.mat + 0.001) as i64;
        part.push(if props { prop_part(kind) } else { shell_part(kind, v.mat - floor(v.mat + 0.001), nrm[first + a]) });
        // Wound to face its normals: the app draws both sides and its winding varies, but a
        // path tracer flips the normal on a back face, which turns a lit surface black.
        let i0 = first + indices[3 * t];
        var i1 = first + indices[3 * t + 1];
        var i2 = first + indices[3 * t + 2];
        let face = cross(pos[i1] - pos[i0], pos[i2] - pos[i0]);
        if dot(face, nrm[i0] + nrm[i1] + nrm[i2]) < 0.0 {
            let k = i1;
            i1 = i2;
            i2 = k;
        }
        tris.append([i0 as u32, i1 as u32, i2 as u32]);
    }
}

// A box on the floor, its top's uv 0..1 (the rug, x along the window wall).
fn add_rug(mid: float3, half: float2, thick: f32) {
    let k = part_of("rug", 20.0);
    let x0 = mid.x - half.x;
    let x1 = mid.x + half.x;
    let y0 = mid.y - half.y;
    let y1 = mid.y + half.y;
    let faces: float3[6] = [float3 { 0.0, 0.0, 1.0 }, float3 { 0.0, 0.0, -1.0 }, float3 { 1.0, 0.0, 0.0 },
                            float3 { -1.0, 0.0, 0.0 }, float3 { 0.0, 1.0, 0.0 }, float3 { 0.0, -1.0, 0.0 }];
    for n in faces {
        // Four corners of the face, counter-clockwise seen from outside.
        var c: float3[4] = [float3_0; 4];
        let lo = float3 { x0, y0, 0.0 };
        let hi = float3 { x1, y1, thick };
        if n.z != 0.0 {
            let z = if n.z > 0.0 { thick } else { 0.0 };
            c = [float3 { x0, y0, z }, float3 { x1, y0, z }, float3 { x1, y1, z }, float3 { x0, y1, z }];
        } else if n.x != 0.0 {
            let x = if n.x > 0.0 { hi.x } else { lo.x };
            c = [float3 { x, y0, 0.0 }, float3 { x, y1, 0.0 }, float3 { x, y1, thick }, float3 { x, y0, thick }];
        } else {
            let y = if n.y > 0.0 { hi.y } else { lo.y };
            c = [float3 { x0, y, 0.0 }, float3 { x1, y, 0.0 }, float3 { x1, y, thick }, float3 { x0, y, thick }];
        }
        // Wind them to face n.
        let wound = dot(cross(c[1] - c[0], c[2] - c[0]), n) > 0.0;
        let first = pos.len;
        for q in c {
            pos.push(q);
            nrm.push(n);
            uvs.push(float2 { (q.x - x0) / (x1 - x0), (q.y - y0) / (y1 - y0) });
            extra.push(float3 { 1.0, 0.0, 0.0 });
        }
        let order: i64[6] = if wound { [0, 1, 2, 0, 2, 3] } else { [0, 2, 1, 0, 3, 2] };
        for e in 6 { tris.push((first + order[e]) as u32); }
        part.push(k);
        part.push(k);
    }
}

// The uv TABLE_FRAG reads the table's maps at, a vertex (unturned, the board's world), with
// v flipped for Blender (its pictures' rows bottom up): the top seen from above; the edge and
// the frieze unrolled round the table; the base its own way (render3d::base_wood x 1): the
// column's grain up its axis, each leg's along it; the chairs the plain base's.
fn table_uv(v: mesh::Vertex) -> float2 {
    let R = mesh::TABLE_MAP_R;
    let p = v.pos;
    let out_dir = float2 { p.x, p.z - mesh::TABLE_Z };
    let from_mid = max(length(out_dir), 0.001);
    let base = v.mat > 3.5;
    let chair = v.mat > 4.5;
    let top = v.normal.y > 0.999 && p.y > mesh::TABLE_TOP - 0.01 && !base;
    var uv = if top { out_dir / (2.0 * R) + float2 { 0.5, 0.5 } }
             else { float2 { 0.3 + (v.uv.y - R) / (2.0 * R), v.uv.x / (2.0 * PI * from_mid) * 3.0 } };
    if base { uv = float2 { 0.2, 0.15 } + v.uv / (2.0 * R); }
    let bw = render3d::base_wood;
    let bl = render3d::base_look;
    if base && !chair && bw.x > 0.5 {
        let up_mm = (p.y - surfaces::FLOOR_Y) / M * 1000.0;
        let out_mm = from_mid / M * 1000.0;
        let column = up_mm > 240.0 || out_mm < 72.5 || (up_mm > 212.0 && out_mm < 83.5);
        let r0 = 0.08 * M;
        let along = if column { p.y - surfaces::FLOOR_Y } else { v.uv.y };
        let angle = atan2(out_dir.y, out_dir.x);
        let across = if column { abs(angle) * r0 + bl.y * (from_mid - r0) + tan(radians(bl.x)) * along }
                     else { v.uv.x + 2.3 * floor(angle / (0.5 * PI)) };
        uv = float2 { bl.z + across / (2.0 * R), 0.15 + along / (2.0 * R * bw.w) };
    }
    return float2 { uv.x, 1.0 - uv.y };
}

// The floor's surface for Blender: ROOM_VERT's outputs, each vertex placed by its uv over
// the rectangle `laid` (its lowest corner and its size), v up the picture.
let SURFACE_VERT = """
    layout(location = 0) in vec3 a_pos;
    layout(location = 1) in vec3 a_normal;
    layout(location = 2) in vec2 a_uv;
    layout(location = 3) in vec2 a_extra;
    layout(location = 4) in vec2 a_corner;
    layout(location = 5) in vec2 a_box;
    layout(location = 0) out vec3 v_world;
    layout(location = 1) out vec3 v_normal;
    layout(location = 2) out vec2 v_uv;
    layout(location = 3) out vec2 v_extra;
    layout(location = 4) out vec3 v_local;
    layout(location = 5) out vec2 v_corner;
    layout(location = 6) flat out vec2 v_box;
    layout(set = 1, binding = 1) uniform Laid { vec4 laid; };
    vec3 turned(vec3 a) {
        vec2 xz = room_axes.xy * a.x + room_axes.zw * a.z;
        return vec3(xz.x, a.y, xz.y);
    }
    void main() {
        v_world = turned(a_pos);
        v_normal = turned(a_normal);
        v_uv = a_uv;
        v_extra = a_extra;
        v_local = a_pos;
        v_corner = a_corner;
        v_box = a_box;
        gl_Position = vec4((a_uv - laid.xy) / laid.zw * 2.0 - 1.0, 0.0, 1.0);
    }
    """;
// The floor as --light physical lays it (PHYSICAL_COAT: --woods ours's stain, joints and finish).
let SURFACE_OUT = "#define SURFACE_OUT 1\n#define PHYSICAL_COAT 1\n";
let SURFACE_NORMAL = "#define SURFACE_OUT 1\n#define SURFACE_NORMAL 1\n#define PHYSICAL_COAT 1\n";
struct Laid { laid: float4 }

// The floor drawn by ROOM_FRAG unlit into a w by h picture over its uv's rectangle `laid`.
fn floor_pass(r3d: render3d::Own&, g: render3d::Gpu&, pipe: gfx::Pipeline, target: gfx::Texture, laid: float4) {
    var f = g.frame;
    f.room_axes = axes;
    var s = render3d::surfaces_block(g);
    s.axes = axes;
    s.shell_ends.w = 0.0;  // no rug: it is its own part
    var pass = gfx::PassDesc { color_value: float4_0 };
    pass.color[0] = target;
    gfx::begin_pass(pass);
    gfx::bind(pipe);
    let t = render3d::room_textures(g, render3d::GROUP_FLOOR, false, false);
    for i in 10 { gfx::bind_texture(gfx::FRAGMENT, i, t.tex[i], t.smp[i]); }
    gfx::uniforms(gfx::VERTEX, 0, f);
    gfx::uniforms(gfx::VERTEX, 1, Laid { laid });
    gfx::uniforms(gfx::FRAGMENT, 0, f);
    gfx::uniforms(gfx::FRAGMENT, 1, s);
    gfx::bind_vertex_buffer(g.room_vb);
    gfx::bind_index_buffer(g.room_ib, 4);
    let first, count = render3d::room_index_range(g, render3d::GROUP_FLOOR);
    gfx::draw_indexed(count, 1, first, 0, 0);
    gfx::end_pass();
}

// The room's surfaces as the tuner draws them (rooms::AUTUMN, no rug): the panelling oak's
// field as baked (BAKE_FRAG's mode 5: sRGB, roughness in alpha; its slopes along u and v in
// r and g); the floor laid out over `laid` (world units), a texel `mm` millimetres, as
// --light physical --woods ours draws it: ROOM_FRAG's herringbone, tones, wear and scratches,
// stained, its joints rounded, the albedo sRGB with the base's roughness in alpha, the normal's
// and the wax film's slopes along u and v; and the glazed case's mahogany atlas (bake_case: sRGB,
// roughness in alpha; the polish's slopes along the field's u and v, the fibres' lean in b).
fn write_room_maps(r3d: render3d::Own&, g: render3d::Gpu&, out_dir: const u8[:], laid: float4, mm: f32) {
    render3d::woods[render3d::WOOD_FLOOR] = room_woods::finish(render3d::WOOD_FLOOR, render3d::WOOD_STAINED,
                                                               room_woods::OUR_RANGES[render3d::WOOD_FLOOR], 0.0);
    render3d::floor_shape = room_woods::PHYSICAL_FLOOR_SHAPE;
    var room = rooms::AUTUMN;
    room.baked = float4 { 0.0, 0.0, room.baked.z, room.baked.w };  // the surfaces only, not the light
    g.room = room;
    g.room_tuned = true;
    g.rug_off = true;
    render3d::show_room(g, true);
    render3d::room_surfaces(r3d, g);
    guard g.room_vb.id != 0 else { abort("the room's mesh was not made"); }
    let texel = mm / 1000.0 * M;
    let w = min(ceil(laid.z / texel) as i64, 16384);
    let h = min(ceil(laid.w / texel) as i64, 16384);
    let vert = embed_shader("vert", shaders::VS_SET, shaders::FRAME, SURFACE_VERT);
    let albedo = gfx::pipeline(vert, embed_shader("frag", SURFACE_OUT, shaders::ROOM_FLOOR, shaders::NO_SSAO, shaders::SHELL_WINDOWS, shaders::FS_SET, shaders::FRAME, shaders::ROOM_HEAD, shaders::WIND_FN, shaders::LIGHT_FN, shaders::TABLE_MAP_FN, shaders::SSAO_FN, shaders::TONE_FN, shaders::ROOM_FRAG),
                               gfx::PipelineDesc {});
    let normal = gfx::pipeline(vert, embed_shader("frag", SURFACE_NORMAL, shaders::ROOM_FLOOR, shaders::NO_SSAO, shaders::SHELL_WINDOWS, shaders::FS_SET, shaders::FRAME, shaders::ROOM_HEAD, shaders::WIND_FN, shaders::LIGHT_FN, shaders::TABLE_MAP_FN, shaders::SSAO_FN, shaders::TONE_FN, shaders::ROOM_FRAG),
                               gfx::PipelineDesc {});
    let a = render3d::baked(r3d, w, h, gfx::RGBA8_SRGB);
    let n = render3d::baked(r3d, w, h, gfx::RGBA8);
    floor_pass(r3d, g, albedo, a, laid);
    floor_pass(r3d, g, normal, n, laid);
    guard gfx::save_png(g.wall_albedo, str(out_dir, "/wall_albedo.png")[..]) &&
          gfx::save_png(g.wall_normal, str(out_dir, "/wall_normal.png")[..]) &&
          gfx::save_png(a, str(out_dir, "/floor_albedo.png")[..]) &&
          gfx::save_png(n, str(out_dir, "/floor_normal.png")[..]) else { abort(str("could not save the room's maps: ", gfx::error())); }
    guard g.case_albedo.id != 0 && gfx::save_png(g.case_albedo, str(out_dir, "/case_albedo.png")[..]) &&
          gfx::save_png(g.case_normal, str(out_dir, "/case_normal.png")[..]) else { abort(str("could not save the case's atlas: ", gfx::error())); }
    print("wrote ", out_dir, "/wall_albedo.png, wall_normal.png, floor_albedo.png and floor_normal.png (", w, " x ", h,
          "), case_albedo.png and case_normal.png");
}

// The table's maps baked as the tuner bakes them (its put_look at autumn, the flame
// mahogany, tables::for_look) and saved as PNG: the albedo sRGB with the polish's roughness
// in alpha, the normal's x and z in r and g (0.5 flat), the wear's patches in b; then the
// room's (write_room_maps).
fn write_maps(out_dir: const u8[:], laid: float4, mm: f32) {
    guard gfx::open("Draughts: the table's maps", 64, 64, 0) else { abort(str("gfx: ", gfx::error())); }
    defer gfx::close();
    var g = default<render3d::Gpu>();
    var r3d = default<render3d::Own>();
    render3d::setup(r3d, g, render3d::SAMPLES, render3d::SHADOW_16);
    render3d::choose(g, -1, looks::MARBLE, looks::SPRING_LOOK);
    g.table = true;
    g.table_spec = tables::get(tables::for_look(looks::AUTUMN));
    let look = looks::of(looks::AUTUMN, looks::MATERIAL_AUTO);
    let shown = looks::shown(look, g.spring);
    let own = looks::wood_for(shown);
    render3d::choose(g, if own >= 0 { own } else { model3d::WOOD_MODEL }, -1);
    g.finish = looks::finish_for(shown, g.wood);
    g.look = -1;
    render3d::apply(r3d, g, look, 8);
    guard gfx::save_png(g.table_albedo, str(out_dir, "/table_albedo.png")[..]) &&
          gfx::save_png(g.table_normal, str(out_dir, "/table_normal.png")[..]) else { abort(str("could not save the maps: ", gfx::error())); }
    print("wrote ", out_dir, "/table_albedo.png and table_normal.png");
    write_room_maps(r3d, g, out_dir, laid, mm);
}

// The hero maple outside the windows as the light tuner's --tree-draw all draws it with the
// shell on (render3d::grow_drawn_maple: the Espoo QSM scan at the tuner's height, yaw and place,
// --maple; with --maple habit or without the scan's file the old maple grown whole at the tuner's
// growth, render3d::tree_growth; its wood's shape render3d::tree_wood): culled
// to what the windows show or cast through, its wood the tubes (trees::wood_mesh) and the
// ribbons of its twigs at their true width, turned to face the house (the GPU turns them to
// the eye), its leaves the flat cards (TREE_LEAF_VERT, no bend) with uv into the leaf atlas,
// written as leaf_atlas.png (sRGB at the leaves' mean tint, the outline in alpha); each leaf's
// own tint as its colour over the mean's, halved, in the vertex colour (sRGB, as the OBJ
// importer decodes it). The room `r` as lit (its key's height and the window's turn). True when
// grown from the QSM scan.
fn add_tree(r: rooms::Room, out_dir: const u8[:]) -> bool {
    let s = room_shell::LIBRARY;
    var v = rooms::shell_tree_view(r, s);
    var w = rooms::whole_tree(r, s);
    w.growth = render3d::tree_growth;
    var sight = rooms::whole_sight(r, s);
    var all = trees::Tree { .. };
    var t = trees::Tree { .. };
    let used_qsm = render3d::grow_drawn_maple(all, t, w, v, sight);
    if used_qsm {
        print("maple: the Espoo QSM scan (", trees::QSM_MAPLE_PATH, "), --maple ", render3d::maple_spec());
    } else if render3d::maple_qsm_on {
        print("WARNING: no ", trees::QSM_MAPLE_PATH, " here or one or two folders up (tools/qsm_maple.py writes it): Cycles ",
              "gets the habit's maple, not the tuner's. Pass --maple habit to mean it.");
    } else {
        print("maple: the habit's (--maple habit)");
    }
    var density: f32[>..] = [];
    let grid = trees::crown_grid(all, density);
    var verts:   trees::WoodVertex[>..] = [];
    var indices: u32[>..]               = [];
    let made = trees::wood_mesh(t, density, grid, trees::toward_sun(v), verts, indices, render3d::tree_wood);
    // The cards after the leaves' shapes, as the tuner keeps them (render3d::tree_geometry).
    var cards: float4[>..] = [];
    trees::leaf_shapes(cards);
    let shapes = cards.len;
    let leaves = trees::leaf_cards(t, density, grid, trees::toward_sun(v), cards, shapes);
    // The tree's frame into the room's (shaders::TREE_FN's tree_world before its turn).
    let o = rooms::tree_origin(r);

    // The wood: the tubes as made, each ribbon's two sides at its radius across the way to
    // the house (the tree's -z).
    let wood = part_of("tree_wood", 30.0);
    var wood_tris: i64 = 0;
    let first = pos.len;
    for &x in verts {
        var at = x.pos;
        var n = x.normal;
        if length(x.normal) < 0.5 {
            var side = cross(x.along, float3 { 0.0, 0.0, -1.0 });
            if length(side) < 1e-3 { side = float3 { 1.0, 0.0, 0.0 }; }
            side = normalize(side);
            at = at + side * (x.uv.x * x.light.z);
            n = normalize(cross(side, x.along));
            if n.z > 0.0 { n = float3_0 - n; }
        }
        pos.push(tree_point(o, at));
        nrm.push(tree_way(n));
        uvs.push(x.uv);
        extra.push(float3 { 1.0, 0.0, 0.0 });
    }
    for k in (made.tube_indices + made.ribbon_indices) / 3 {
        let at = if 3 * k < made.tube_indices { 3 * k } else { made.ribbon_first + 3 * k - made.tube_indices };
        let i0 = first + indices[at];
        var i1 = first + indices[at + 1];
        var i2 = first + indices[at + 2];
        let face = cross(pos[i1] - pos[i0], pos[i2] - pos[i0]);
        if dot(face, nrm[i0] + nrm[i1] + nrm[i2]) < 0.0 {
            let j = i1;
            i1 = i2;
            i2 = j;
        }
        tris.append([i0 as u32, i1 as u32, i2 as u32]);
        part.push(wood);
        wood_tris += 1;
    }

    // The leaves' tints as TREE_LEAF_FRAG takes them (render3d::tree_tint's x added, each
    // leaf's own spread by its seed), and their mean.
    let tint_add = render3d::tree_tint.x;
    let spread = render3d::tree_spread;
    var mean: f64 = 0.0;
    for i in leaves {
        let l = cards[shapes + i * trees::LEAF_VEC4S + 3];
        mean += clamp(l.x + tint_add + (l.w - 0.5) * spread, 0.0, 2.0) as f64;
    }
    let mean_tint = (mean / max(leaves, 1) as f64) as f32;
    let mean_color = leaf_atlas::tint_color(mean_tint);
    let leaf_part = part_of("tree_leaves", 31.0);
    let corners: float2[4] = [float2 { -1.0, 0.0 }, float2 { 1.0, 0.0 }, float2 { 1.0, 1.0 }, float2 { -1.0, 1.0 }];
    for i in leaves {
        let at = shapes + i * trees::LEAF_VEC4S;
        let base = cards[at];
        let along = cards[at + 1];
        let face = cards[at + 2];
        let l = cards[at + 3];
        let kind = ((face.w + 0.5) as i64) & 7;
        let n = float3 { face.x, face.y, face.z };
        let a = float3 { along.x, along.y, along.z };
        let across = cross(n, a);
        let tint = clamp(l.x + tint_add + (l.w - 0.5) * spread, 0.0, 2.0);
        let c = leaf_atlas::tint_color(tint);
        let ratio = float3 { c.x / mean_color.x, c.y / mean_color.y, c.z / mean_color.z } * 0.5;
        let colour = float3 { srgb_of(ratio.x), srgb_of(ratio.y), srgb_of(ratio.z) };
        let cell = float2 { (kind % 4) as f32, (kind / 4) as f32 } * 256.0;
        let v0 = pos.len as u32;
        for k in corners {
            let lx = k.x * leaf_atlas::QUAD.x;
            let ly = leaf_atlas::QUAD.y + (leaf_atlas::QUAD.z - leaf_atlas::QUAD.y) * k.y;
            let p = float3 { base.x, base.y, base.z } + across * (lx * along.w) + a * (ly * base.w);
            pos.push(tree_point(o, p));
            nrm.push(tree_way(n));
            let uv = (cell + float2 { 128.0 + lx * 150.0, 170.0 - ly * 150.0 }) / float2 { 1024.0, 512.0 };
            uvs.push(float2 { uv.x, 1.0 - uv.y });
            extra.push(colour);
        }
        let wound = dot(cross(pos[v0 as i64 + 1] - pos[v0 as i64], pos[v0 as i64 + 2] - pos[v0 as i64]), nrm[v0 as i64]) > 0.0;
        let order: u32[6] = if wound { [0, 1, 2, 0, 2, 3] } else { [0, 2, 1, 0, 3, 2] };
        for e in 6 { tris.push(v0 + order[e]); }
        part.push(leaf_part);
        part.push(leaf_part);
    }

    // The atlas's top level, lit from the front at the mean tint.
    var shape: u8[>..] = [];
    var marks: u8[>..] = [];
    leaf_atlas::make(shape, marks);
    var rgba: u8[>..] = [];
    for i in leaf_atlas::ATLAS_W * leaf_atlas::ATLAS_H {
        let b = i * 4;
        let sv: u8[4] = [shape[b], shape[b + 1], shape[b + 2], shape[b + 3]];
        let mv: u8[4] = [marks[b], marks[b + 1], marks[b + 2], marks[b + 3]];
        let c = leaf_atlas::texel_color(sv, mv, mean_tint, false);
        rgba.append([srgb_byte(c.x), srgb_byte(c.y), srgb_byte(c.z), shape[b + 3]]);
    }
    write_png_rgba(str(out_dir, "/leaf_atlas.png")[..], rgba[..], leaf_atlas::ATLAS_W, leaf_atlas::ATLAS_H);
    print("tree: ", wood_tris, " wood triangles (", made.tube_indices / 3, " tubes, ", made.ribbon_indices / 3, " ribbons), ", leaves,
          " leaves (", 2 * leaves, " triangles), their mean tint ", mean_tint, "; wrote ", out_dir, "/leaf_atlas.png");
    // As the tuner's shot log gives them (render3d::mesh_bounds), to check both grew one tree.
    let b = render3d::mesh_bounds(verts, cards, leaves);
    let mid = tree_point(o, float3 { b.x, b.y, b.z });
    print("tree: bounds ", b.x, ",", b.y, ",", b.z, " radius ", b.w, " (the tree's frame); its middle ", mid.x, ",", mid.y, ",", mid.z,
          " m here, radius ", b.w / M, " m");
    return used_qsm;
}

// A point and a way of the tree's frame (world units) into the export's, `o` the frame's origin
// in the room's (rooms::tree_origin): shaders::TREE_FN's tree_world before its turn.
fn tree_point(o: float3, p: float3) -> float3 { from_room(float3 { p.x - o.x, p.y - o.y, o.z - p.z }) }
fn tree_way(d: float3) -> float3 { normalize(dir_from_room(float3 { d.x, d.y, -d.z })) }

fn srgb_of(x: f32) -> f32 {
    let c = clamp(x, 0.0, 1.0);
    let e: f32 = 1.0 / 2.4;
    return if c <= 0.0031308 { 12.92 * c } else { 1.055 * pow(c, e) - 0.055 };
}
fn srgb_byte(x: f32) -> u8 { (srgb_of(x) * 255.0 + 0.5) as u8 }

// An 8-bit RGBA PNG, rows top down, stored, not compressed (tools/path_trace's write_png).
fn write_png_rgba(path: const u8[:], px: const u8[:], w: i64, h: i64) {
    var raw: u8[>..] = [];
    for y in h {
        raw.push(0);
        raw.append(px[y * w * 4..(y + 1) * w * 4]);
    }
    var z: u8[>..] = [0x78, 0x01];
    var at = 0;
    while true {
        let n = min(raw.len - at, 65535);
        z.push(if at + n == raw.len { 1 } else { 0 });
        binary::write_u16le(z, n as u16);
        binary::write_u16le(z, (0xFFFF - n) as u16);
        z.append(raw[at..at + n]);
        at += n;
        guard at < raw.len else { break; }
    }
    var a: u32 = 1;
    var b: u32 = 0;
    for v in raw {
        a = (a + v) % 65521;
        b = (b + a) % 65521;
    }
    binary::write_u32be(z, (b << 16) | a);
    var o:    u8[>..] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    var head: u8[>..] = [];
    binary::write_u32be(head, w as u32);
    binary::write_u32be(head, h as u32);
    head.append([8, 6, 0, 0, 0]);
    png_chunk(o, "IHDR", head[..]);
    png_chunk(o, "IDAT", z[..]);
    png_chunk(o, "IEND", raw[..0]);
    guard write_file(path, o[..]) else { abort(str("could not write ", path)); }
}
fn png_chunk(o: u8[>..]&, name: const u8[:], data: const u8[:]) {
    binary::write_u32be(o, data.len as u32);
    let from = o.len;
    o.append(name);
    o.append(data);
    var crc: u32 = 0xFFFFFFFF;
    for v in o[from..] {
        crc ^= v;
        for i in 8 { crc = if (crc & 1) != 0 { (crc >> 1) ^ 0xEDB88320 } else { crc >> 1 }; }
    }
    binary::write_u32be(o, crc ^ 0xFFFFFFFF);
}

fn write_obj(path: const u8[:]) {
    var out: u8[>..] = [];
    format(out, "# Draughts' library room (tools/blender_export.goose): metres, z up, the table at the origin\n");
    var local: i64[>..] = [];
    for i in pos.len { local.push(-1); }
    var base: i64 = 0;
    for p, k in parts {
        format(out, "o ", p.name[..], "\nusemtl ", p.name[..], "\n");
        var count: i64      = 0;
        var order: u32[>..] = [];
        for t in part.len {
            guard part[t] == k else { continue; }
            for e in 3 {
                let v = tris[3 * t + e] as i64;
                if local[v] < 0 {
                    local[v] = base + count;
                    count += 1;
                    order.push(v as u32);
                }
            }
        }
        // A vertex's colour: r its occlusion, g its piece's own tone (a leaf's: its colour, add_tree).
        for v in order {
            let q = pos[v as i64];
            let e = extra[v as i64];
            format(out, "v ", q.x, " ", q.y, " ", q.z, " ", e.x, " ", e.y, " ", e.z, "\n");
        }
        for v in order {
            let t = uvs[v as i64];
            format(out, "vt ", t.x, " ", t.y, "\n");
        }
        for v in order {
            let n = nrm[v as i64];
            format(out, "vn ", n.x, " ", n.y, " ", n.z, "\n");
        }
        for t in part.len {
            guard part[t] == k else { continue; }
            format(out, "f");
            for e in 3 {
                let i = local[tris[3 * t + e] as i64] + 1;
                format(out, " ", i, "/", i, "/", i);
            }
            format(out, "\n");
        }
        for v in order { local[v as i64] = -1; }
        base += count;
        print(p.name[..], ": ", count, " vertices");
    }
    guard write_file(path, out[..]) else { abort(str("could not write ", path)); }
}

fn put3(out: u8[>..]&, v: float3) { format(out, "[", v.x, ", ", v.y, ", ", v.z, "]"); }
// The window metal's brass tile (room_shell::brass_tile), its top level as brass_tile.ppm: the
// rank in r, the pits in g (scene.py's antique brass reads them).
fn brass_tile(out_dir: const u8[:]) {
    var px: u8[>..] = [];
    room_shell::brass_tile(px);
    let n = room_shell::BRASS_SIDE;
    var out: u8[>..] = [];
    format(out, "P6\n", n, " ", n, "\n255\n");
    for i in n * n { out.append([px[4 * i], px[4 * i + 1], px[4 * i + 2]]); }
    guard write_file(str(out_dir, "/brass_tile.ppm")[..], out[..]) else { abort("could not write brass_tile.ppm"); }
    print("wrote ", out_dir, "/brass_tile.ppm");
}

// The doors' handle's relief (room_shell::handle_relief_block) over the escutcheon's whole length
// as handle_relief.ppm: the slopes along x and y in r and g, the height in b (brass.py reads it
// by the vertices' uv, as ROOM_FRAG reads the atlas).
fn handle_relief(out_dir: const u8[:]) {
    let w = room_shell::HANDLE_COLS;
    let h = room_shell::HANDLE_EXPORT_ROWS;
    var px: u8[>..] = [];
    px.resize(4 * w * h, 0);
    room_shell::handle_relief_block(px, 0, w, w, h, 0.5 * room_shell::HANDLE_EXPORT_SPAN, room_shell::HANDLE_EXPORT_SPAN);
    var out: u8[>..] = [];
    format(out, "P6\n", w, " ", h, "\n255\n");
    for i in w * h { out.append([px[4 * i], px[4 * i + 1], px[4 * i + 2]]); }
    guard write_file(str(out_dir, "/handle_relief.ppm")[..], out[..]) else { abort("could not write handle_relief.ppm"); }
    print("wrote ", out_dir, "/handle_relief.ppm");
}

// The painted joinery's relief tile (room_shell::relief_tile), its top level as paint_tile.ppm:
// slopes across and along in r and g, broad tone/sheen variation in b.
fn paint_tile(out_dir: const u8[:]) {
    var px: u8[>..] = [];
    room_shell::relief_tile(px);
    let n = room_shell::RELIEF_SIDE;
    var out: u8[>..] = [];
    format(out, "P6\n", n, " ", n, "\n255\n");
    for i in n * n { out.append([px[4 * i], px[4 * i + 1], px[4 * i + 2]]); }
    guard write_file(str(out_dir, "/paint_tile.ppm")[..], out[..]) else { abort("could not write paint_tile.ppm"); }
    print("wrote ", out_dir, "/paint_tile.ppm");
}

fn put4(out: u8[>..]&, v: float4) { format(out, "[", v.x, ", ", v.y, ", ", v.z, ", ", v.w, "]"); }

fn main() {
    var argv = args();
    let at = flag_value(argv, "--out");
    let out_dir: const u8[:] = if at > 0 { argv[at][..] } else { "build/blender" };
    table_at = two(argv, "--table-at", table_at);
    let sun_at = two(argv, "--sun", float2 { 0.0, 15.0 });
    let window_turn = number(argv, "--window-turn", 12.0);
    let table_turn = number(argv, "--table-turn", 25.0);
    let books = switch(argv, "--books", true);
    let chairs = switch(argv, "--chairs", true);
    let rug = switch(argv, "--rug", true);
    let maple_at = flag_value(argv, "--maple");
    if maple_at > 0 && !render3d::set_maple(argv[maple_at]) { abort("--maple qsm[,HEIGHT_M[,YAW_DEG[,DX_M[,DZ_M]]]]|habit"); }
    let tree = switch(argv, "--tree", true);
    let color_at = flag_value(argv, "--sun-color");
    room_scene::sun_by_height = !(color_at > 0 && argv[color_at] == "key");
    room_scene::sun_take = two(argv, "--sun-take", room_scene::sun_take);
    room_shell::box_window_on = switch(argv, "--box-window", true);
    room_shell::window_metal = four(argv, "--window-metal", room_shell::WINDOW_METAL_PHYSICAL);
    room_shell::hang_lace(number(argv, "--lace-hang", room_shell::LACE_HANG));
    room_shell::LIBRARY.table = table_at;
    guard make_dir(out_dir) else { abort(str("could not make ", out_dir)); }
    if room_shell::box_window_on { brass_tile(out_dir); }
    handle_relief(out_dir);
    paint_tile(out_dir);

    // The room as the tuner lights it (room_scene::light_of).
    let r = rooms::AUTUMN;
    let light = room_scene::light_of(sun_at, window_turn);
    axes = light.axes;

    var verts:   mesh::Vertex[>..] = [];
    var indices: u32[>..]          = [];
    var glass:   mesh::Vertex[>..] = [];
    var gi:      u32[>..]          = [];
    room_shell::build(verts, indices, glass, gi, room_shell::LIBRARY, books);
    // The casements' backs, which the room's mesh leaves out (room_scene::casement_backs).
    if switch(argv, "--backs", true) { room_scene::casement_backs(verts, indices); }
    add(verts, indices, true, false);
    add(glass, gi, true, false);
    // The floor's uv's rectangle (world units), which its maps cover.
    var lo = float2 { 1.0e9, 1.0e9 };
    var hi = float2 { -1.0e9, -1.0e9 };
    for v in verts {
        guard floor(v.mat + 0.001) == surfaces::MAT_FLOOR else { continue; }
        lo = float2 { min(lo.x, v.uv.x), min(lo.y, v.uv.y) };
        hi = float2 { max(hi.x, v.uv.x), max(hi.y, v.uv.y) };
    }
    let laid = float4 { lo.x, lo.y, hi.x - lo.x, hi.y - lo.y };
    if switch(argv, "--maps", true) { write_maps(out_dir, laid, number(argv, "--floor-mm", 2.0)); }

    var pv: mesh::Vertex[>..] = [];
    var pi: u32[>..]          = [];
    mesh::table(pv, pi, float4 { 3.0, 0.9, 0.38, 1.4 }, mesh::TABLE_R, surfaces::FLOOR_Y);
    // The maps' uv where TABLE_FRAG reads them, before the turn (it reads the top turned back).
    for &v in pv { v.uv = table_uv(v); }
    let a = radians(table_turn);
    let c = cos(a);
    let s = sin(a);
    for &v in pv {
        let x = v.pos.x;
        let z = v.pos.z - mesh::TABLE_Z;
        v.pos.x = c * x - s * z;
        v.pos.z = s * x + c * z + mesh::TABLE_Z;
        let nx = v.normal.x;
        v.normal.x = c * nx - s * v.normal.z;
        v.normal.z = s * nx + c * v.normal.z;
    }
    // The chairs stand on the rug's top (render3d::CHAIR_RUG_LIFT, ROOM_FRAG's RUG_THICK).
    let rug_thick: f32 = 0.008;
    let table_count = pv.len;
    if chairs {
        mesh::chairs(pv, pi, surfaces::FLOOR_Y + (if rug { rug_thick * M } else { 0.0 }));
        mesh::sitting_group(pv, pi, surfaces::FLOOR_Y, float2 { axes.x, axes.y }, float2 { axes.z, axes.w }, table_at);
    }
    // The chairs' wood reads the table's maps as the base did (TABLE_FRAG); their cloth keeps
    // its uv (world units, the tapestry's tile).
    for i in pv.len - table_count {
        let k = table_count + i;
        if pv[k].mat < 5.5 || (pv[k].mat > 7.5 && pv[k].mat < 8.5) { pv[k].uv = table_uv(pv[k]); }
    }
    add(pv, pi, false, true);
    // The rug (ROOM_FRAG's RUG_HALF, RUG_IN): 3 by 2 m along the window wall, its middle
    // 0.1 m from the table's into the room.
    if rug { add_rug(from_plan(float3 { table_at.x, table_at.y - 0.1, 0.0 }), float2 { 1.5, 1.0 }, rug_thick); }
    // The maple outside, grown for the sun's height and its turn across the wall (the tuner's
    // placement puts them in the room's key and window).
    var maple_used = str("off");
    if tree {
        var lit = r;
        lit.key.x = sun_at.x;
        lit.key.y = sun_at.y;
        lit.window.y = window_turn;
        maple_used = if add_tree(lit, out_dir) { render3d::maple_spec() } else { str("habit") };
    }

    write_obj(str(out_dir, "/room.obj")[..]);

    let sun_light = light.sun;
    let toward_room = room_from_world(light.toward);
    let sky = light.sky;

    var j: u8[>..] = [];
    format(j, "{\n  \"frame\": \"metres, z up, the table's middle on the floor at the origin; x = table x - plan x, y = plan y - table y\",\n");
    format(j, "  \"table_at\": [", table_at.x, ", ", table_at.y, "],\n");
    // The maple outside as grown: --maple's qsm values (render3d::maple_spec), habit, or off.
    format(j, "  \"maple\": \"", maple_used, "\",\n");
    format(j, "  \"sun_toward\": ");
    put3(j, normalize(dir_from_room(toward_room)));
    format(j, ",\n  \"sun_irradiance\": ");
    put3(j, sun_light);
    format(j, ",\n  \"sky_radiance\": ");
    put3(j, sky);
    format(j, ",\n  \"sky_gain\": ", r.baked.x, ",\n  \"bounce_gain\": ", r.baked.y, ",\n");
    // The shell's walls and the windows' outer openings (room_shell::WINDOW_GLASS), for a
    // closed box round the room that lets light in only through the windows.
    let lib = room_shell::LIBRARY;
    let mids = room_light::window_mids();
    let wall = lib.walls[room_shell::WINDOW_WALL];
    format(j, "  \"ceiling\": ", lib.ceiling, ",\n  \"window_wall_outer_y\": ", wall.a.y + wall.thick - table_at.y, ",\n");
    let o = room_shell::window_at(mids.x);
    format(j, "  \"windows\": {\"x\": [", table_at.x - mids.x, ", ", table_at.x - mids.y, ", ", table_at.x - mids.z,
           "], \"width\": ", room_shell::WINDOW_GLASS.w, ", \"sill\": ", o.sill, ", \"top\": ", o.sill + o.height + o.rise, "},\n");
    format(j, "  \"glazing\": ", room_light::GLAZING, ",\n  \"lace_lets\": ", room_light::LACE_LETS, ",\n");
    format(j, "  \"lace_scatter\": ", room_light::LACE_SCATTER, ",\n");
    // The lace's one description (room_light's): the thread's share where the mask is 1 and on
    // the whole, square on; its albedo, linear, and the share of it scattered on through; the
    // mask's tile in the uv's units (shaders::LIGHT_FN's lace_place).
    format(j, "  \"lace\": {\"density\": ", room_light::LACE_DENSITY, ", \"cover\": ", room_light::LACE_COVER, ", \"through\": ",
           room_light::LACE_THROUGH, ", \"albedo\": ");
    put3(j, room_light::lace_albedo());
    format(j, ", \"tile\": ", surfaces::LACE_TILE, "},\n");
    format(j, "  \"albedo\": {\n");
    let albedos: float3[9] = [room_light::FLOOR_ALBEDO, room_light::OAK_ALBEDO, room_light::PAPER_ALBEDO,
                              room_light::STONE_ALBEDO, room_light::PLASTER_ALBEDO,
                              room_light::ceiling_tinted(room_light::PHYSICAL_CEILING_TINT),
                              room_light::PAINT_ALBEDO, room_light::CASE_ALBEDO, room_light::STOVE_ALBEDO];
    let names = ["floor", "oak", "paper", "stone", "plaster", "ceiling", "paint", "books", "stove_tile"];
    for n, i in names {
        format(j, "    \"", n, "\": ");
        put3(j, albedos[i]);
        format(j, ",\n");
    }
    format(j, "    \"table\": ");
    put3(j, room_light::TABLE_ALBEDO);
    format(j, "\n  },\n");
    // The gloss as the shaders take it (ROOM_FRAG, TABLE_FRAG), each a roughness (squared
    // for GGX's alpha) or a colour at normal incidence (sRGB).
    let look = surfaces::LOOK;
    let t = tables::get(tables::for_look(looks::AUTUMN));
    format(j, "  \"gloss\": {\n");
    format(j, "    \"floor_rough\": ", surfaces::FLOOR_OAK.base.w, ",\n    \"floor_wax\": ", r.planar.x,
           ",\n    \"floor_wax_rough\": ", surfaces::FLOOR_OAK.base.w * r.planar.y, ",\n");
    format(j, "    \"oak_rough\": ", surfaces::WALL_OAK.base.w, ",\n    \"paper_rough\": ", look.paper.w,
           ",\n    \"gold_rough\": ", look.gold.w, ",\n");
    format(j, "    \"plaster_rough\": ", 0.5 * (look.plaster_shade.w + look.plaster_light.w), ",\n    \"ceiling_rough\": ",
           0.5 * (look.ceiling_shade.w + look.ceiling_light.w), ",\n");
    format(j, "    \"paint_rough\": ", look.paint_quiet.x, ",\n    \"window_paint_rough\": ", look.paint_quiet.y,
           ",\n    \"paint_relief\": [", room_shell::RELIEF_TILE, ", ", room_shell::RELIEF_SLOPE, ", ", look.paint_quiet.w, "]",
           ",\n    \"stone_rough\": ", look.stone.w, ",\n");
    format(j, "    \"brass\": ");
    put4(j, look.brass);
    format(j, ",\n    \"window_metal\": ");
    put4(j, room_shell::WINDOW_METAL);
    format(j, ",\n    \"window_metal_look\": ");
    put4(j, room_shell::window_metal);
    // The handle's relief: its uv's offset, the picture's half width and span (mm), the slopes'
    // and the height's full scale, how much the height rubs the brass.
    format(j, ",\n    \"handle_relief\": [", room_shell::HANDLE_UV0, ", ", room_shell::HANDLE_HALF_X, ", ",
           room_shell::HANDLE_EXPORT_SPAN, ", ", room_shell::HANDLE_SLOPE, ", ", room_shell::HANDLE_RELIEF_H, ", ",
           room_shell::HANDLE_RUB, "]");
    // The glazed case's French polish (render3d::case_coat): its weight and roughness.
    format(j, ",\n    \"case_coat\": [", render3d::case_coat.x, ", ", render3d::case_coat.y, "]");
    format(j, ",\n    \"table_top_rough\": ", t.wood.w, ",\n    \"table_coat\": ");
    put4(j, t.coat);
    format(j, ",\n    \"table_polish\": ");
    put4(j, t.polish);
    format(j, ",\n    \"base_wood\": ");
    put4(j, render3d::base_wood);
    format(j, ",\n    \"base_look\": ");
    put4(j, render3d::base_look);
    format(j, "\n  },\n");
    // The room's surfaces' maps (--maps on) and how ROOM_FRAG lays them, in world units
    // (a metre is `metre`): the floor's maps over its uv's rectangle `floor_laid` (its lowest
    // corner, its size); the panelling oak's field a tile of `wall_field`, each piece's own
    // tone (the vertex colour's g) `oak_tone` either way, a threshold (own over 0.925) times
    // `threshold` and its roughness times 0.8, grime `oak_grime` where the occlusion (the
    // vertex colour's r) is under 1 and the roughness up 0.15 at none; the wallpaper's mask
    // (design/materials/wallpaper_mask.png) a tile of `paper_tile`, from its ground to the
    // gold print (sRGB, a its roughness).
    format(j, "  \"surfaces\": {\n    \"metre\": ", M, ",\n    \"floor_laid\": ");
    put4(j, laid);
    // The floor's wax under --woods ours (room_woods::WOOD_FINISHES): the coat's weight and roughness.
    let ff = room_woods::WOOD_FINISHES[render3d::WOOD_FLOOR];
    format(j, ",\n    \"floor_finish\": [", ff.z, ", ", ff.w, "]");
    // The glazed case's mahogany atlas as ROOM_FRAG's mahogany reads it at the field's place (the
    // uv, world units): its size (metres, render3d::CASE_TEXELS at CASE_TEXEL), the gutter, the
    // frame's ribbon tile's foot and height, the figured leaves' period (room_shell::LEAF_PERIOD,
    // world units); each piece's tone over its band of the vertex colour's g.
    let ca = float2 { render3d::CASE_TEXELS.x as f32 * render3d::CASE_TEXEL, render3d::CASE_TEXELS.y as f32 * render3d::CASE_TEXEL };
    format(j, ",\n    \"case_atlas\": [", ca.x, ", ", ca.y, "],\n    \"case_gutter\": 0.008,\n    \"case_leaf_top\": 0.40",
           ",\n    \"case_ribbon\": 0.224,\n    \"leaf_period\": ", room_shell::LEAF_PERIOD,
           ",\n    \"case_bands\": [", room_shell::GLAZED_OWN, ", ", room_shell::GLAZED_VENEER, ", ", room_shell::GLAZED_TONE, "]");
    format(j, ",\n    \"wall_field\": ", surfaces::WALL_FIELD, ",\n    \"oak_tone\": 0.16,\n    \"threshold\": [1.45, 1.38, 1.25],\n");
    format(j, "    \"oak_grime\": 0.55,\n    \"paper_tile\": ", surfaces::PAPER_TILE, ",\n    \"paper_ground\": ");
    put4(j, look.paper);
    format(j, ",\n    \"paper_gold\": ");
    put4(j, look.gold);
    // The books' spines as ROOM_FRAG colours them from the atlas (design/materials/books_atlas.png):
    // the covers and labels (books::COVER, LABEL, sRGB), the fade as made (render3d's Surfaces.books:
    // how much shows, a step, the code's steps).
    format(j, ",\n    \"book_cover\": [");
    for c, i in books::COVER {
        put3(j, float3 { c.x, c.y, c.z });
        format(j, if i + 1 < books::COVER.len { ", " } else { "" });
    }
    format(j, "],\n    \"book_label\": [");
    for c, i in books::LABEL {
        put3(j, float3 { c.x, c.y, c.z });
        format(j, if i + 1 < books::LABEL.len { ", " } else { "" });
    }
    format(j, "],\n    \"book_fade\": [1.0, ", books::FADE_MAX / books::FADE_STEPS as f32, ", ", books::CODES, "]");
    format(j, "\n  },\n  \"views\": {\n");
    for v, i in room_scene::VIEWS {
        format(j, "    \"", v.name[..], "\": {\"eye\": ");
        put3(j, from_plan(v.eye));
        format(j, ", \"at\": ");
        put3(j, from_plan(v.at));
        format(j, ", \"fov\": ", v.fov, "}", if i + 1 < room_scene::VIEWS.len { "," } else { "" }, "\n");
    }
    format(j, "  }\n}\n");
    guard write_file(str(out_dir, "/scene.json")[..], j[..]) else { abort("could not write scene.json"); }
    print("sun toward (room) ", toward_room.x, " ", toward_room.y, " ", toward_room.z, "; light ", sun_light.x, " ",
          sun_light.y, " ", sun_light.z, "; sky ", sky.x, " ", sky.y, " ", sky.z);
    print("wrote ", out_dir, "/room.obj and scene.json");
}
