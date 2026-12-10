// Recording the 3D board's renderer (render3d.goose) through goose-ngfx, beside gfx's
// recorder (src/render3d/render3d_gpu.goose) in the build that holds both
// (src/main/draughts_ngfx.goose): one forward pass, into 4× multisampled transient
// targets resolved into the picture as gfx's is, or at the size antialiasing wants and
// then SMAA or the 2 × 2 supersampled pass shrunk. The shaders are gfx's GLSL in
// src/render3d/shaders/, written into Slang by scripts/ngfx_3d_shaders.py, each module with one
// root (Root) and its blob built ahead. The handles render3d.goose holds are gfx's types (nx).
namespace render3d_ngfx;
import std;
import vec;
import math;
import gfx;
import ngfx;
import badges from "../badges";

type Texture = render3d::Texture;
type Buffer = render3d::Buffer;
type Sampler = render3d::Sampler;
type Pipeline = render3d::Pipeline;
type Mat = render3d::Mat;
type Gpu = render3d::Gpu;

// What only ngfx's renderer holds beside Gpu, the first parameter of each of its calls,
// which render3d.goose makes on it as on gfx's render3d::Own: the nearest sampler SMAA reads
// with, the mips' and the supersampled pass's shrinking pipelines, and a 4 × 4 depth warm()
// makes the kept depth's pipelines on.
struct Own {
    point:     nx::Sampler,
    mip:       nx::Pipeline,
    down:      nx::Pipeline,
    warm_kept: nx::Texture,
}

// Theme `kind`'s photograph through goose-ngfx's C (photo_ngfx.c), or 0 when it isn't built in.
extern fn draughts_photo_ngfx_id(kind: i64, decoded: i64) -> u32;
fn photo(own: Own&, kind: i64, decoded: i64) -> Texture { Texture { draughts_photo_ngfx_id(kind, decoded) } }

fn gpu_flush(own: Own&) { ngfx::flush(); }
fn gpu_release(own: Own&, t: Texture) { nx::release(t); }
fn gpu_target(own: Own&, w: i64, h: i64) -> Texture { nx::render_target(w, h, ngfx::RGBA8) }
fn gpu_clear(own: Own&, t: Texture, color: float4) {
    nx::begin_pass(t, nx::Texture { 0 }, color);
    ngfx::end_pass();
}
// Waits for the GPU, then releases two textures it was reading.
fn gpu_release_waited(own: Own&, a: Texture, b: Texture) {
    ngfx::flush();
    nx::release(a);
    nx::release(b);
}
fn gpu_update(own: Own&, b: Buffer, bytes: const u8[:]) { nx::update_buffer(b, bytes); }
fn gpu_mesh(own: Own&, verts: const u8[:], indices: const u8[:]) -> Buffer, Buffer {
    return nx::buffer(verts), nx::buffer(indices);
}
fn gpu_storage(own: Own&, bytes: const u8[:]) -> Buffer { nx::buffer(bytes) }
fn gpu_release_storage(own: Own&, b: Buffer) {
    ngfx::flush();
    nx::release(b);
}
fn gpu_release_mesh(own: Own&, vb: Buffer, ib: Buffer) {
    ngfx::flush();
    nx::release(vb);
    nx::release(ib);
}
fn gpu_mipped(own: Own&, w: i64, h: i64, format: i32, mips: i64) -> Texture {
    return nx::texture(ngfx::TextureDesc { format: format, usage: ngfx::COLOR_TARGET | ngfx::SAMPLED,
                                             width: w as i32, height: h as i32, mips: mips as i32 });
}
// A texture only sampled, of `format` with `mips` levels, filled by gpu_upload.
fn gpu_sampled(own: Own&, w: i64, h: i64, mips: i64, format: i32) -> Texture {
    return nx::texture(ngfx::TextureDesc { format: format, usage: ngfx::SAMPLED, width: w as i32, height: h as i32,
                                             mips: mips as i32 });
}
fn gpu_upload(own: Own&, t: Texture, mip: i64, bytes: const u8[:]) { nx::update_texture(t, ngfx::Region { mip: mip as i32 }, bytes); }

// The photograph's pipelines made ahead for its target (theme_step).
fn photo_pipelines(own: Own&, g: Gpu&) {
    nx::prepare(g.shrink, g.small, nx::Texture { 0 });
    nx::prepare(g.blur, g.small, nx::Texture { 0 });
}

fn shadow_pass(own: Own&, g: Gpu&) {
    nx::begin_pass(nx::PassDesc { depth: g.shadow_map });
    nx::bind(g.shadow);
    draw_meshes(own, g, frame_addr(own, g), 1.0);
    ngfx::end_pass();
    barrier_between_passes();
}

// The games table + chairs (top half) and the sitting group (bottom half) into the 2-tile
// 2048 × 2048 atlas (render3d::table_map), seen along the key in one depth pass.
fn table_map_pass(own: Own&, g: Gpu&, place: Mat, suite: Mat, has_suite: bool) {
    if g.table_map.id == 0 {
        g.table_map = nx::texture2d(render3d::TABLE_MAP_W, render3d::TABLE_MAP_H, ngfx::DEPTH16,
                                    ngfx::DEPTH_TARGET | ngfx::SAMPLED);
    }
    let kept = g.frame.light_view_proj;
    g.frame.light_view_proj = place;
    let f_table = frame_addr(own, g);
    var f_suite: u64 = 0;
    if has_suite {
        g.frame.light_view_proj = suite;
        f_suite = frame_addr(own, g);
    }
    g.frame.light_view_proj = kept;
    nx::begin_pass(nx::PassDesc { depth: g.table_map });
    nx::bind(g.shadow);
    let tw = render3d::TABLE_MAP_W;
    let th = render3d::TABLE_MAP_TILE_H;
    let table_n = if has_suite { g.suite_idx_start } else { g.table_count };
    var r = lit_root(own, g, f_table, g.table_vb);
    r.u = blocks([float4 { 0.0, 1.0, 1.0, 0.0 }]);
    ngfx::viewport(0.0, 0.0, tw, th);
    ngfx::scissor(0, 0, tw, th);
    nx::draw_indexed(ngfx::root(r), g.table_ib, 4, table_n);
    if has_suite && g.table_count > g.suite_idx_start {
        var rs = lit_root(own, g, f_suite, g.table_vb);
        rs.u = r.u;
        ngfx::viewport(0.0, th, tw, th);
        ngfx::scissor(0, th, tw, th);
        nx::draw_indexed(ngfx::root(rs), g.table_ib, 4, g.table_count - g.suite_idx_start, g.suite_idx_start);
    }
    ngfx::end_pass();
    barrier_between_passes();
}

// The static interior shadow casters (doors, architraves, wainscot, handles, bookcases,
// tiled stove) into the 4096 × 4096 DEPTH16 map (render3d::shell_map), redrawn only on sun
// or shell change.
fn shell_map_pass(own: Own&, g: Gpu&, place: Mat) {
    if g.shell_shadow.id == 0 {
        g.shell_shadow = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_depth_room.blob"),
                                      ngfx::PipelineDesc { depth_test: true, depth_write: true, depth_bias: 1.0,
                                                           depth_bias_slope: 1.5 });
    }
    if g.shell_map.id == 0 {
        g.shell_map = nx::texture2d(render3d::SHELL_MAP_SIZE, render3d::SHELL_MAP_SIZE, ngfx::DEPTH16,
                                    ngfx::DEPTH_TARGET | ngfx::SAMPLED);
    }
    let kept = g.frame.view_proj;
    g.frame.view_proj = place;
    let f_shell = frame_addr(own, g);
    g.frame.view_proj = kept;
    nx::begin_pass(nx::PassDesc { depth: g.shell_map });
    nx::bind(g.shell_shadow);
    var r = no_root();
    r.frame = f_shell;
    r.verts = nx::address(g.room_vb);
    let s = render3d::SHELL_MAP_SIZE;
    ngfx::viewport(0.0, 0.0, s, s);
    ngfx::scissor(0, 0, s, s);
    nx::draw_indexed(ngfx::root(r), g.room_ib, 4, g.shell_shadow_count, g.shell_shadow_first);
    ngfx::end_pass();
    barrier_between_passes();
}

// The props' pipeline for a run's kind (render3d::PROPS_FULL..), the full one where the kind's
// isn't made.
fn props_pipeline(h: render3d::HdrPipelines&, kind: i64) -> nx::Pipeline {
    let p = if kind == render3d::PROPS_ON_SEAT { h.table_seat } else { h.table };
    return if p.id != 0 { p } else { h.table };
}

// draw()'s one pass, at the scale antialiasing draws it at, then antialiased into
// `target` of `size`.
fn board_pass(own: Own&, g: Gpu&, target: Texture, size: int2, backdrop: bool, outside: bool, table_covers: bool) {
    // The pass at the scale it is drawn at: its block's screen is the target's.
    let k = scale(own, g);
    g.frame.screen = float4 { size.x * k, size.y * k, g.frame.screen.z, 0.0 };
    let f = frame_addr(own, g);
    let sun_vis = g.hdr && g.hdr_pipes.sun_vis;
    if sun_vis { sun_vis_pass(own, g, f, table_covers); }
    let clear = if backdrop { float4 { 0.11, 0.078, 0.063, 1.0 } } else { float4_0 };
    var pass = nx::PassDesc { depth: g.depth, color_value: clear };
    // With HDR and SMAA the pass draws into the HDR image, and SMAA runs after the
    // tonemap (tone_pass).
    let smaa_later = g.hdr && g.aa == AA_SMAA;
    pass.color[0] = if g.aa != AA_OFF && !smaa_later { g.color } else { target };
    if g.aa == AA_MSAA { pass.resolve[0] = target; }
    nx::begin_pass(pass);
    // The opaque tabletop covers the backdrop at every sample in this view; the view out of
    // the room's windows runs after the opaque room groups for early-Z.
    if !table_covers && !outside && backdrop {
        draw_backdrop(own, g, f, 1.0);
    }

    let h .= g.hdr_pipes;
    let in_shell = g.hdr || render3d::board_in_shell(g);
    nx::bind(if g.hdr { h.lit } else if in_shell { g.lit_shell } else { g.lit });
    draw_meshes(own, g, f, 0.0, in_shell);
    // The fading pieces, each alone at its opacity, over what stands behind them.
    if g.solid < g.instance_count {
        nx::bind(if g.hdr { h.fading } else if in_shell { g.fading_shell } else { g.fading });
        for i in g.solid..g.instance_count {
            var r = lit_root(own, g, f, g.piece_vb);
            r.u = lit_block(g, float4 { 1.0, 0.0, g.alphas[i - g.solid], i }, in_shell);
            if in_shell { lit_shell_slots(r, g); }
            nx::draw_indexed(ngfx::root(r), g.piece_ib, 4, g.piece_count);
        }
    }

    // The table under the board, after it, so what the board covers fails the depth test.
    if render3d::table_shown(g) {
        nx::bind(if g.hdr { h.table } else if render3d::table_in_room(g) { g.table_room } else { g.table_lit });
        var t = table_root(g, f);
        if sun_vis { slot(t, 13, g.sun_vis, g.linear); }
        if g.hdr && render3d::props_cut(g) {
            // The top, then the props in their runs (render3d::props_seat_runs): the tapestry
            // without the wood's code.
            nx::draw_indexed(ngfx::root(t), g.table_ib, 4, g.table_top_count);
            var at = g.table_top_count;
            for k in g.sun.props_cut_n + 1 {
                let end = if k < g.sun.props_cut_n { g.sun.props_cuts[k] } else { g.table_count };
                if end > at {
                    nx::bind(props_pipeline(h, g.sun.props_kinds[k]));
                    nx::draw_indexed(ngfx::root(t), g.table_ib, 4, end - at, at);
                }
                at = end;
            }
        } else {
            nx::draw_indexed(ngfx::root(t), g.table_ib, 4, g.table_count);
        }
    }

    // The room round the table, behind what stands in it: each material group with its own
    // pipeline, the floor's seeing the mirror where it is drawn.
    if render3d::room_shown(g) && !table_covers {
        let planar = render3d::planar_seen_on_floor(g);
        let ssao = g.room_ssao;
        let rb: render3d::SurfacesBlock[1] = [render3d::surfaces_block(g)];
        let u = ngfx::frame_data(bytes_of(rb));
        let floor_vis = render3d::floor_in_frustum(g.frame.view_proj, g.room_frame);
        let outside_vis = outside && render3d::outside_visible(g);
        if g.hdr {
            if floor_vis {
                if render3d::floor_pieces_on(g) { draw_floor_pieces(g, f, u, h, ssao, planar); }
                else { draw_room_group(g, f, u, if planar { h.planar } else { h.floor }, render3d::GROUP_FLOOR, ssao, planar); }
            }
            draw_room_group(g, f, u, h.walls, render3d::GROUP_WALLS, ssao, false);
            draw_room_group(g, f, u, h.walls, render3d::GROUP_OAK, ssao, false);
            draw_room_group(g, f, u, h.sill, render3d::GROUP_SILL, ssao, false);
            draw_room_group(g, f, u, if h.coat { h.paint_physical } else { h.paint }, render3d::GROUP_PAINT, ssao, false);
            draw_room_group(g, f, u, h.metals, render3d::GROUP_METALS, ssao, false);
            draw_room_group(g, f, u, h.metals, render3d::GROUP_BOOKS, ssao, false);
            draw_room_group(g, f, u, h.stove, render3d::GROUP_STOVE, ssao, false);
            if outside_vis && !table_covers {
                draw_outside(own, g, f);
                if render3d::tree_card_in_view(g) { draw_tree_card(own, g, f); }
            }
            if outside_vis && render3d::tree_drawn(g) { draw_tree(own, g, f); }
            draw_room_group(g, f, u, h.case_glass, render3d::GROUP_CASE_GLASS, ssao, false);
            draw_room_group(g, f, u, h.glass, render3d::GROUP_GLASS, ssao, false);
            draw_room_group(g, f, u, h.lace, render3d::GROUP_LACE, ssao, false);
        } else {
            if floor_vis {
                draw_room_group(g, f, u, if planar { g.room_planar } else { g.room_floor }, render3d::GROUP_FLOOR, ssao, planar);
            }
            draw_room_group(g, f, u, g.room_walls, render3d::GROUP_WALLS, ssao, false);
            draw_room_group(g, f, u, g.room_walls, render3d::GROUP_OAK, ssao, false);
            draw_room_group(g, f, u, g.room_sill, render3d::GROUP_SILL, ssao, false);
            draw_room_group(g, f, u, g.room_paint, render3d::GROUP_PAINT, ssao, false);
            draw_room_group(g, f, u, g.room_metals, render3d::GROUP_METALS, ssao, false);
            draw_room_group(g, f, u, g.room_metals, render3d::GROUP_BOOKS, ssao, false);
            draw_room_group(g, f, u, g.room_stove, render3d::GROUP_STOVE, ssao, false);
            if outside_vis && !table_covers {
                draw_outside(own, g, f);
                if render3d::tree_card_in_view(g) { draw_tree_card(own, g, f); }
            }
            if outside_vis && render3d::tree_drawn(g) { draw_tree(own, g, f); }
            // The shell's glass and lace over what stands behind them.
            draw_room_group(g, f, u, g.room_case_glass, render3d::GROUP_CASE_GLASS, ssao, false);
            draw_room_group(g, f, u, g.room_glass, render3d::GROUP_GLASS, ssao, false);
            draw_room_group(g, f, u, g.room_lace, render3d::GROUP_LACE, ssao, false);
        }
    }

    // The board's soft shadow round it, after the board so the depth test leaves out
    // what the board covers; the table casts its own.
    if !render3d::table_shown(g) {
        nx::bind(g.catcher);
        var c = no_root();
        c.frame = f;
        c.u = blocks([float4_0]);
        ngfx::draw(ngfx::root(c), 6);
    }

    // The field's marks and the selected piece's ring, added where nothing stands over;
    // none, nothing drawn.
    if g.marked {
        nx::bind(g.glow);
        var m = no_root();
        m.frame = f;
        m.u = blocks([float4 { 2.0, g.n, 0.0, 0.0 }]);
        m.buf0 = nx::address(g.marks);
        m.buf1 = nx::address(g.glows);
        ngfx::draw(ngfx::root(m), 6);
    }
    if render3d::motes_shown(g) { draw_motes(own, g, f); }
    ngfx::end_pass();
    barrier_between_passes();
    g.frame.screen = float4 { size.x, size.y, g.frame.screen.z, 0.0 };
    if !smaa_later { antialias(own, g, target, size); }
}

// The table's root, as its pipelines in the board's pass read it; the sun's visibility's pass
// draws it with it too.
fn table_root(g: Gpu&, f: u64) -> Root {
    let h .= g.hdr_pipes;
    var t = no_root();
    t.frame = f;
    let room_table = g.hdr || render3d::table_in_room(g);
    // The props' light (shaders::PROPS_LIGHT): their bake a vertex, the room's probes.
    let props = (g.hdr && h.props_light) || (!g.hdr && render3d::table_in_room(g) && g.room_props);
    t.u = table_u(g, render3d::table_block(g), room_table, props);
    t.verts = nx::address(g.table_vb);
    let ta, tn = render3d::wood_maps(g, render3d::WOOD_TABLE, g.table_albedo, g.table_normal);
    slot(t, 0, ta, g.aniso);
    slot(t, 1, tn, g.aniso);
    slot(t, 2, g.frame_albedo, g.aniso);
    slot(t, 3, g.table_wear, g.aniso);
    slot(t, 4, g.table_wear_n, g.aniso);
    slot(t, 5, render3d::tree_or_stand_in(g), g.linear);
    slot(t, 6, g.shadow_map, g.compare);
    slot(t, 7, render3d::table_map_or_stand_in(g), g.compare);
    if room_table {
        slot(t, 8, render3d::tapestry_or_stand_in(g), g.aniso);
        slot(t, 9, render3d::carving_or_stand_in(g), g.aniso);
    }
    if room_table && (g.hdr || g.room_ssao) { slot(t, 10, render3d::ssao_or_stand_in(g), g.linear); }
    if room_table { slot(t, if g.hdr || g.room_ssao { 11 } else { 10 }, render3d::lace_or_stand_in(g), g.linear); }
    if props {
        t.buf0 = nx::address(g.props_open);
        slot(t, 12, render3d::props_probes_or_stand_in(g), g.linear);
    }
    return t;
}

// The sun's visibility (render3d::sun_vis_on), as gfx's sun_vis_pass: before the main pass and
// over its depth, the table and the room's opaque groups drawn with shaders that only trace the
// sun, open times kept into g.sun_vis, which the main pass's variants for those read.
fn sun_vis_pass(own: Own&, g: Gpu&, f: u64, table_covers: bool) {
    let h .= g.hdr_pipes;
    var pass = nx::PassDesc { depth: g.depth, color_value: float4_0 };
    pass.color[0] = g.sun_vis;
    nx::begin_pass(pass);
    if render3d::table_shown(g) {
        nx::bind(h.sun_vis_base);
        nx::draw_indexed(ngfx::root(table_root(g, f)), g.table_ib, 4, g.table_count);
    }
    if render3d::room_shown(g) && !table_covers {
        let rb: render3d::SurfacesBlock[1] = [render3d::surfaces_block(g)];
        var r = no_root();
        r.frame = f;
        r.u = ngfx::frame_data(bytes_of(rb));
        let t = render3d::room_textures(g, render3d::GROUP_SILL, true, false);
        for i in t.count { slot(r, i, t.tex[i], t.smp[i]); }
        // The floor first, in its pieces where the main pass draws them so, each kind as its
        // shader there has the sun; then the other groups.
        if render3d::floor_pieces_on(g) {
            r.verts = nx::address(g.sun.pieces_vb);
            for kind in render3d::FLOOR_KINDS {
                let count = g.sun.count[kind];
                guard count > 0 else { continue; }
                nx::bind(if kind == render3d::FLOOR_TABLE { h.sun_vis_room } else { h.sun_vis_kinds[kind] });
                nx::draw_indexed(ngfx::root(r), g.sun.pieces_ib, 4, count, g.sun.first[kind]);
            }
        }
        nx::bind(h.sun_vis_room);
        r.verts = nx::address(g.room_vb);
        let root = ngfx::root(r);
        for group in [render3d::GROUP_FLOOR, render3d::GROUP_WALLS, render3d::GROUP_OAK, render3d::GROUP_SILL, render3d::GROUP_PAINT,
                      render3d::GROUP_METALS, render3d::GROUP_BOOKS, render3d::GROUP_STOVE] {
            guard group != render3d::GROUP_FLOOR || !render3d::floor_pieces_on(g) else { continue; }
            let first, count = render3d::room_index_range(g, group);
            if count > 0 { nx::draw_indexed(root, g.room_ib, 4, count, first); }
        }
    }
    ngfx::end_pass();
    barrier_between_passes();
}

// The window's light map (render3d::window_map): not baked here, so the room's shaders trace
// the shell's windows a pixel (shell_open) and the lace keeps its slot.
fn window_map_pass(own: Own&, g: Gpu&) {}
fn box_map_pass(own: Own&, g: Gpu&) {}
// The room's reflection (render3d::refl_map): not yet on ngfx (task 131's step 5).
fn refl_pass(own: Own&, g: Gpu&) {}
// The niches' maps (render3d::niche_map_on), read only with the room's reflection: none here.
fn niche_map_pass(own: Own&, g: Gpu&) {}
fn pano_pass(own: Own&, g: Gpu&) {}
fn case_maple_pass(own: Own&, g: Gpu&, f: render3d::Frame, b: render3d::TreeBlock) {}

// The dust's pipeline and seeds (render3d::Dust), made the first time they are wanted,
// before any pass.
fn make_motes(own: Own&, g: Gpu&) {
    guard g.motes.id == 0 else { return; }
    let seeds = render3d::mote_seeds();
    g.mote_seeds = nx::buffer(bytes_of(seeds));
    g.motes = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_dust.blob"),
                           ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_ADD });
}

// Draw a material group from the room or window mesh with pipeline p. The screen's maps
// (ssao) and the floor's mirror (planar) determine its texture bindings
// (render3d::room_textures), as in the gfx renderer.
fn draw_room_group(g: Gpu&, f: u64, u: u64, p: nx::Pipeline, group: i64, ssao: bool, planar: bool, eye: float4 = float4_0,
                   mirror: bool = false) {
    let window = render3d::window_group(group);
    let first, count = render3d::room_index_range(g, group);
    guard count > 0 else { return; }
    if !mirror && group == render3d::GROUP_GLASS {
        guard render3d::room_box_in_frustum(g, g.glass_lo, g.glass_hi, true) else { return; }
    }
    if !mirror && group == render3d::GROUP_LACE {
        guard render3d::room_box_in_frustum(g, g.lace_lo, g.lace_hi, true) else { return; }
    }
    if group == render3d::GROUP_CASE_GLASS {
        guard render3d::room_box_in_frustum(g, g.case_lo, g.case_hi, true) else { return; }
    }
    var zone_vis: bool[render3d::ROOM_ZONES] = [false; render3d::ROOM_ZONES];
    let zoned = !mirror && group < render3d::ROOM_GROUPS;
    if zoned {
        var any_zone = false;
        let base = group * render3d::ROOM_ZONES;
        for z in render3d::ROOM_ZONES {
            let slot = base + z;
            guard g.room_zone_count[slot] > 0 else { continue; }
            if render3d::room_box_in_frustum(g, g.room_zone_lo[slot], g.room_zone_hi[slot], true) {
                zone_vis[z] = true;
                any_zone = true;
            }
        }
        guard any_zone else { return; }
    }
    nx::bind(p);
    var r = no_root();
    r.frame = f;
    r.u = u;
    r.verts = nx::address(if window { g.window_vb } else { g.room_vb });
    let t = render3d::room_textures(g, group, ssao, planar);
    for i in t.count { slot(r, i, t.tex[i], t.smp[i]); }
    if g.hdr && g.hdr_pipes.sun_vis && !planar && !mirror && group < render3d::ROOM_GROUPS { slot(r, t.shell_slot, g.sun_vis, g.linear); }
    if zoned {
        let base = group * render3d::ROOM_ZONES;
        let root = ngfx::root(r);
        for z in render3d::ROOM_ZONES {
            guard zone_vis[z] else { continue; }
            let slot = base + z;
            nx::draw_indexed(root, g.room_ib, 4, g.room_zone_count[slot], g.room_zone_first[slot]);
        }
        return;
    }
    guard group == render3d::GROUP_LACE else {
        nx::draw_indexed(ngfx::root(r), if window { g.window_ib } else { g.room_ib }, 4, count, first);
        return;
    }
    let e = if eye.w == 0.0 { g.frame.eye } else { eye };  // the mirror's, or the view's
    let lr = render3d::lace_ranges(g, float3 { e.x, e.y, e.z });
    for k in lr.n { nx::draw_indexed(ngfx::root(r), g.window_ib, 4, lr.count[k], lr.first[k]); }
}

// The floor in its pieces (render3d::SunDerived), each kind with its own pipeline: without
// the sun, without the table's map, then the full one.
fn draw_floor_pieces(g: Gpu&, f: u64, u: u64, h: render3d::HdrPipelines&, ssao: bool, planar: bool) {
    var r = no_root();
    r.frame = f;
    r.u = u;
    r.verts = nx::address(g.sun.pieces_vb);
    let t = render3d::room_textures(g, render3d::GROUP_FLOOR, ssao, planar);
    for i in t.count { slot(r, i, t.tex[i], t.smp[i]); }
    let reads = g.hdr_pipes.sun_vis && !planar;
    for kind in render3d::FLOOR_KINDS {
        let count = g.sun.count[kind];
        guard count > 0 else { continue; }
        let full = if planar { h.planar } else { h.floor };
        nx::bind(if kind == render3d::FLOOR_TABLE { full } else if planar { h.planar_kinds[kind] } else { h.floor_kinds[kind] });
        // The kinds that read the sun's visibility in the shell map's slot (sun_vis_pass).
        if reads && kind != render3d::FLOOR_SHADE { slot(r, t.shell_slot, g.sun_vis, g.linear); }
        nx::draw_indexed(ngfx::root(r), g.sun.pieces_ib, 4, count, g.sun.first[kind]);
    }
}

// The room's pipelines for the tier (render3d::ssao_allowed), as gfx's make_room_tier: its
// groups', its glass's and the table's in it, with the screen's maps and then the floor's
// mirror's too, or a phone's without either; made again if the tier changes.
fn make_room_tier(own: Own&, g: Gpu&) {
    let ssao = render3d::ssao_allowed;
    let props = render3d::props_light && ssao;
    guard g.room_walls.id == 0 || g.room_ssao != ssao || g.room_props != props else { return; }
    if g.room_walls.id != 0 {
        for p in [g.room_floor, g.room_walls, g.room_paint, g.room_sill, g.room_metals, g.room_stove, g.room_glass, g.room_case_glass, g.room_lace, g.table_room] { nx::release(p); }
        if g.room_planar.id != 0 {
            for p in [g.room_planar, g.planar_walls, g.planar_paint, g.planar_sill, g.planar_metals, g.planar_stove, g.planar_glass, g.planar_lace, g.planar_table] {
                nx::release(p);
            }
            g.room_planar = nx::Pipeline { 0 };
            g.planar_walls = nx::Pipeline { 0 };
            g.planar_paint = nx::Pipeline { 0 };
            g.planar_sill = nx::Pipeline { 0 };
            g.planar_metals = nx::Pipeline { 0 };
            g.planar_stove = nx::Pipeline { 0 };
            g.planar_glass = nx::Pipeline { 0 };
            g.planar_lace = nx::Pipeline { 0 };
            g.planar_table = nx::Pipeline { 0 };
        }
    }
    g.room_ssao = ssao;
    g.room_props = props;
    let opaque = ngfx::PipelineDesc { depth_test: true, depth_write: true };
    let blended = ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED };
    let table_desc = ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true, blend: ngfx::BLEND_PREMULTIPLIED };
    if ssao {
        g.room_floor = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_floor.blob"), opaque);
        g.room_walls = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_walls.blob"), opaque);
        g.room_paint = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_paint.blob"), opaque);
        g.room_sill = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_sill.blob"), opaque);
        g.room_metals = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_metals.blob"), opaque);
        g.room_stove = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_stove.blob"), opaque);
        g.room_glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_glass.blob"), blended);
        g.room_case_glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_case_glass.blob"), blended);
        g.room_lace = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_lace.blob"), blended);
        g.table_room = if props { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_table_room_props.blob"), table_desc) }
                       else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_table_room.blob"), table_desc) };
    } else {
        g.room_floor = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_floor_phone.blob"), opaque);
        g.room_walls = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_walls_phone.blob"), opaque);
        g.room_paint = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_paint_phone.blob"), opaque);
        g.room_sill = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_sill_phone.blob"), opaque);
        g.room_metals = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_metals_phone.blob"), opaque);
        g.room_stove = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_stove_phone.blob"), opaque);
        g.room_glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_glass_phone.blob"), blended);
        g.room_case_glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_case_glass_phone.blob"), blended);
        g.room_lace = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_lace_phone.blob"), blended);
        g.table_room = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_table_room_phone.blob"), table_desc);
        return;
    }
    g.room_planar = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_room_planar.blob"), opaque);
    g.planar_walls = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_walls.blob"), opaque);
    g.planar_paint = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_paint.blob"), opaque);
    g.planar_sill = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_sill.blob"), opaque);
    g.planar_metals = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_metals.blob"), opaque);
    g.planar_stove = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_stove.blob"), opaque);
    // The glass and lace write depth here, so the reflection resolves at the window.
    g.planar_glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_glass.blob"),
                                  ngfx::PipelineDesc { depth_test: true, depth_write: true, blend: ngfx::BLEND_PREMULTIPLIED });
    g.planar_lace = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_mirror_lace.blob"),
                                  ngfx::PipelineDesc { depth_test: true, depth_write: true, blend: ngfx::BLEND_PREMULTIPLIED });
    let mirror_desc = ngfx::PipelineDesc { cull: ngfx::CULL_BACK, clockwise: true, depth_test: true, depth_write: true,
                                           blend: ngfx::BLEND_PREMULTIPLIED };
    g.planar_table = if props { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_table_mirror_props.blob"), mirror_desc) }
                     else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_table_mirror.blob"), mirror_desc) };
}

// The room's pipelines (make_room_tier) and its bake's, its view out's, glow's, occlusion's
// and mirror's (render3d::room_surfaces), made the first time they are wanted, before any
// pass.
fn make_room(own: Own&, g: Gpu&) {
    make_room_tier(own, g);
    guard g.bake_room.id == 0 else { return; }
    g.bake_room = module(embed_file("../../build/ngfx/blobs/r3d_bake_room.blob"));
    g.outside = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_outside.blob"),
                             ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
    g.bloom_pick = module(embed_file("../../build/ngfx/blobs/r3d_glow_pick.blob"));
    g.bloom_blur = module(embed_file("../../build/ngfx/blobs/r3d_glow_blur.blob"));
    g.bloom_add = module(embed_file("../../build/ngfx/blobs/r3d_glow_add.blob"));
    let solid = ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true };
    g.pre_room = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_pre_room.blob"),
                              ngfx::PipelineDesc { depth_test: true, depth_write: true });
    g.pre_table = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_pre_table.blob"), solid);
    g.pre_lit = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_pre_lit.blob"), solid);
    g.ssao = module(embed_file("../../build/ngfx/blobs/r3d_ssao.blob"));
    g.ssao_blur = module(embed_file("../../build/ngfx/blobs/r3d_ssao_blur.blob"));
    g.gtao = module(embed_file("../../build/ngfx/blobs/r3d_gtao.blob"));
    g.planar_resolve = module(embed_file("../../build/ngfx/blobs/r3d_planar_resolve.blob"));
    g.planar_show = module(embed_file("../../build/ngfx/blobs/r3d_planar_show.blob"));
    g.planar_mip = module(embed_file("../../build/ngfx/blobs/r3d_planar_mip.blob"));
    g.planar_sampler = nx::sampler(ngfx::SamplerDesc { wrap_u: ngfx::CLAMP, wrap_v: ngfx::CLAMP, wrap_w: ngfx::CLAMP,
                                                       max_anisotropy: 16.0 });
}

// The floor's mirror (render3d::planar_shown), before the board's pass, as gfx's
// (render3d_gpu.goose's planar_pass): the view out with plain's frame, the table and the
// room with clip's mirrored under the floor into g.planar_color, made the room's light again
// with each texel's distance into g.planar_map, and its mips; r3d_planar_resolve's header:
// its block, the picture, the depth.
fn planar_pass(own: Own&, g: Gpu&, size: int2, clip: render3d::Frame, plain: render3d::Frame,
               resolve: render3d::PlanarResolve) {
    let q = render3d::planar_size_of(size);
    if g.planar_map.id == 0 || g.planar_size.x != q.x || g.planar_size.y != q.y {
        if g.planar_map.id != 0 {
            for t in [g.planar_color, g.planar_depth, g.planar_map] { nx::release(t); }
            ngfx::flush();
        }
        g.planar_color = nx::render_target(q.x, q.y, ngfx::RGBA16F);
        g.planar_depth = nx::texture2d(q.x, q.y, ngfx::DEPTH16, ngfx::DEPTH_TARGET | ngfx::SAMPLED);
        g.planar_map = nx::texture(ngfx::TextureDesc { format: ngfx::RGBA16F, usage: ngfx::COLOR_TARGET | ngfx::SAMPLED,
                                                       width: q.x as i32, height: q.y as i32,
                                                       mips: render3d::PLANAR_MIPS as i32 });
        g.planar_size = q;
    }
    let one: render3d::Frame[1] = [clip];
    let f = ngfx::frame_data(bytes_of(one));
    var pass = nx::PassDesc { depth: g.planar_depth, color_value: float4 { 0.0, 0.0, 0.0, 1.0 } };
    pass.color[0] = g.planar_color;
    nx::begin_pass(pass);
    if render3d::table_shown(g) && render3d::table_in_room(g) {
        nx::bind(g.planar_table);
        var t = no_root();
        t.frame = f;
        t.u = table_u(g, render3d::mirror_table_block(g), true, g.room_props);
        t.verts = nx::address(g.table_vb);
        let ta, tn = render3d::wood_maps(g, render3d::WOOD_TABLE, g.table_albedo, g.table_normal);
        slot(t, 0, ta, g.aniso);
        slot(t, 1, tn, g.aniso);
        slot(t, 2, g.frame_albedo, g.aniso);
        slot(t, 3, g.table_wear, g.aniso);
        slot(t, 4, g.table_wear_n, g.aniso);
        slot(t, 5, render3d::tree_or_stand_in(g), g.linear);
        slot(t, 6, g.shadow_map, g.compare);
        slot(t, 7, render3d::table_map_or_stand_in(g), g.compare);
        slot(t, 8, render3d::tapestry_or_stand_in(g), g.aniso);
        slot(t, 9, render3d::carving_or_stand_in(g), g.aniso);
        slot(t, 10, render3d::lace_or_stand_in(g), g.linear);
        if g.room_props {
            t.buf0 = nx::address(g.props_open);
            slot(t, 11, render3d::props_probes_or_stand_in(g), g.linear);
        }
        nx::draw_indexed(ngfx::root(t), g.table_ib, 4, g.table_count);
    }
    // The room less its floor, which lies under the clip plane.
    let rb: render3d::SurfacesBlock[1] = [render3d::mirror_surfaces_block(g)];
    let u = ngfx::frame_data(bytes_of(rb));
    draw_room_group(g, f, u, g.planar_walls, render3d::GROUP_WALLS, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_walls, render3d::GROUP_OAK, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_sill, render3d::GROUP_SILL, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_paint, render3d::GROUP_PAINT, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_metals, render3d::GROUP_METALS, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_metals, render3d::GROUP_BOOKS, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_stove, render3d::GROUP_STOVE, false, false, float4_0, true);
    if render3d::outside_shown(g) {
        let two: render3d::Frame[1] = [plain];
        let fp = ngfx::frame_data(bytes_of(two));
        draw_outside(own, g, fp, true);
        if render3d::tree_card_in_mirror(g) { draw_tree_card(own, g, fp, true); }
    }
    draw_room_group(g, f, u, g.planar_glass, render3d::GROUP_GLASS, false, false, float4_0, true);
    draw_room_group(g, f, u, g.planar_lace, render3d::GROUP_LACE, false, false, clip.eye, true);
    ngfx::end_pass();
    barrier_between_passes();
    var into = nx::PassDesc { clear_color: false };
    into.color[0] = g.planar_map;
    nx::begin_pass(into);
    nx::bind(g.planar_resolve);
    var a = no_root();
    let rs: render3d::PlanarResolve[1] = [resolve];
    a.u = ngfx::frame_data(bytes_of(rs));
    slot(a, 0, g.planar_color, g.linear);
    slot(a, 1, g.planar_depth, g.linear);
    ngfx::draw(ngfx::root(a), 3);
    ngfx::end_pass();
    barrier_between_passes();
    // Its mips, each a tent over the level above (shaders::PLANAR_MIP_FRAG); r3d_planar_mip's
    // header: its block, the map.
    for level in 1..render3d::PLANAR_MIPS {
        var down = nx::PassDesc { mip: level as i32, clear_color: false };
        down.color[0] = g.planar_map;
        nx::begin_pass(down);
        nx::bind(g.planar_mip);
        var m = no_root();
        let b: float4[1] = [float4 { (level - 1) as f32, 0.0, 0.0, 0.0 }];
        m.u = ngfx::frame_data(bytes_of(b));
        slot(m, 0, g.planar_map, g.planar_sampler);
        ngfx::draw(ngfx::root(m), 3);
        ngfx::end_pass();
        barrier_between_passes();
    }
}

// The tuner's view of the floor's mirror over all of `target`; r3d_planar_show's header: its
// block, the map.
fn planar_show_pass(own: Own&, g: Gpu&, target: Texture, show: render3d::PlanarShow) {
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = target;
    nx::begin_pass(pass);
    nx::bind(g.planar_show);
    var a = no_root();
    let b: render3d::PlanarShow[1] = [show];
    a.u = ngfx::frame_data(bytes_of(b));
    slot(a, 0, g.planar_map, g.linear);
    ngfx::draw(ngfx::root(a), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The room's ambient occlusion (render3d::ssao_shown), before the board's pass: the room,
// the table and the board at half size into where each pixel is and which way it faces,
// then its occlusion, then that blurred into g.ssao_map, which the room and the table read;
// the modules' headers: the prepass's the frame and the vertices (the board's lit_root's),
// r3d_ssao's the two targets and its block, r3d_ssao_blur's the occlusion.
// The floor's view out into its map (render3d::floor_view_shown): ngfx has no room's reflection
// yet (task 131's step 5), so its floor never reads it.
fn floor_view_pass(own: Own&, g: Gpu&, size: int2) {}

fn ssao_pass(own: Own&, g: Gpu&, size: int2) {
    let q = render3d::ssao_size_of(size);
    if g.ssao_map.id == 0 || g.ssao_size.x != q.x || g.ssao_size.y != q.y {
        if g.ssao_map.id != 0 {
            for t in [g.pre_place, g.pre_facing, g.pre_depth, g.ssao_raw, g.ssao_map] { nx::release(t); }
            ngfx::flush();
        }
        g.pre_place = nx::render_target(q.x, q.y, ngfx::RGBA16F);
        g.pre_facing = nx::render_target(q.x, q.y, ngfx::RGBA8);
        g.pre_depth = nx::texture(ngfx::TextureDesc { format: ngfx::DEPTH16, usage: ngfx::DEPTH_TARGET,
                                                      width: q.x as i32, height: q.y as i32 });
        g.ssao_raw = nx::render_target(q.x, q.y, ngfx::RG16F);
        g.ssao_map = nx::render_target(q.x, q.y, ngfx::RG16F);
        g.ssao_size = q;
    }
    let f = frame_addr(own, g);
    var pass = nx::PassDesc { depth: g.pre_depth, color_value: float4_0 };
    pass.color[0] = g.pre_place;
    pass.color[1] = g.pre_facing;
    nx::begin_pass(pass);
    nx::bind(g.pre_lit);
    draw_meshes(own, g, f, 0.0);
    if render3d::table_shown(g) {
        nx::bind(g.pre_table);
        var t = no_root();
        t.frame = f;
        t.verts = nx::address(g.table_vb);
        nx::draw_indexed(ngfx::root(t), g.table_ib, 4, g.table_count);
    }
    nx::bind(g.pre_room);
    var r = no_root();
    r.frame = f;
    r.verts = nx::address(g.room_vb);
    nx::draw_indexed(ngfx::root(r), g.room_ib, 4, g.room_count);
    if g.window_count > 0 {
        r.verts = nx::address(g.window_vb);
        nx::draw_indexed(ngfx::root(r), g.window_ib, 4, g.window_count);
    }
    ngfx::end_pass();
    barrier_between_passes();
    nx::begin_pass(g.ssao_raw, nx::Texture { 0 }, float4_0);
    nx::bind(if render3d::ssao_gtao { g.gtao } else { g.ssao });
    var a = no_root();
    slot(a, 0, g.pre_place, g.linear);
    slot(a, 1, g.pre_facing, g.linear);
    let look: render3d::SsaoBlock[1] = [render3d::ssao_pass_of(g, q)];
    a.u = ngfx::frame_data(bytes_of(look));
    ngfx::draw(ngfx::root(a), 3);
    ngfx::end_pass();
    barrier_between_passes();
    nx::begin_pass(g.ssao_map, nx::Texture { 0 }, float4_0);
    nx::bind(g.ssao_blur);
    var b = no_root();
    slot(b, 0, g.ssao_raw, g.linear);
    ngfx::draw(ngfx::root(b), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The window's glow (render3d::bloom_shown): what is bright in `image` picked into a quarter
// of its size, blurred across and down, and added back over it into `target`; the modules'
// headers: the source (and the glow), their one block.
fn bloom_pass(own: Own&, g: Gpu&, image: Texture, target: Texture, size: int2) {
    let q = render3d::bloom_size_of(size);
    if g.bloom_a.id == 0 || g.bloom_size.x != q.x || g.bloom_size.y != q.y {
        if g.bloom_a.id != 0 { gpu_release_waited(own, g.bloom_a, g.bloom_b); }
        g.bloom_a = nx::render_target(q.x, q.y, ngfx::RGBA16F);
        g.bloom_b = nx::render_target(q.x, q.y, ngfx::RGBA16F);
        g.bloom_size = q;
    }
    nx::begin_pass(g.bloom_a, nx::Texture { 0 }, float4_0);
    nx::bind(g.bloom_pick);
    var r = no_root();
    slot(r, 0, image, g.linear);
    let pick: render3d::GlowPick[1] = [render3d::bloom_pick_of(g, size)];
    r.u = ngfx::frame_data(bytes_of(pick));
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
    for k in 2 {
        let from = if k == 0 { g.bloom_a } else { g.bloom_b };
        let to = if k == 0 { g.bloom_b } else { g.bloom_a };
        nx::begin_pass(to, nx::Texture { 0 }, float4_0);
        nx::bind(g.bloom_blur);
        var b = no_root();
        slot(b, 0, from, g.linear);
        let blur: render3d::GlowBlur[1] = [render3d::bloom_blur_of(g, q, k == 0)];
        b.u = ngfx::frame_data(bytes_of(blur));
        ngfx::draw(ngfx::root(b), 3);
        ngfx::end_pass();
        barrier_between_passes();
    }
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = target;
    nx::begin_pass(pass);
    nx::bind(g.bloom_add);
    var a = no_root();
    slot(a, 0, image, g.linear);
    slot(a, 1, g.bloom_a, g.linear);
    let add: render3d::GlowAdd[1] = [render3d::bloom_add_of(g, size)];
    a.u = ngfx::frame_data(bytes_of(add));
    ngfx::draw(ngfx::root(a), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The scene's target under the screen's size (render3d::scene_size_of), and its
// pipelines up to the screen, made the first time; r3d_upscale's header: its block, the scene.
fn scene_target(own: Own&, g: Gpu&, size: int2) -> Texture {
    if g.upscale.id == 0 {
        g.upscale = module(embed_file("../../build/ngfx/blobs/r3d_upscale.blob"));
        g.upscale_cubic = module(embed_file("../../build/ngfx/blobs/r3d_upscale_cubic.blob"));
    }
    return nx::render_target(size.x, size.y, ngfx::RGBA8);
}

// The scene scaled up over all of `target`, as gfx's upscale_pass.
fn upscale_pass(own: Own&, g: Gpu&, target: Texture, u: render3d::Upscale) {
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = target;
    nx::begin_pass(pass);
    nx::bind(if render3d::scene_cubic { g.upscale_cubic } else { g.upscale });
    var a = no_root();
    let b: render3d::Upscale[1] = [u];
    a.u = ngfx::frame_data(bytes_of(b));
    slot(a, 0, g.scene_image, g.linear);
    ngfx::draw(ngfx::root(a), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The scenic views' HDR targets' format, as gfx's (render3d_gpu.goose's hdr_format).
fn hdr_format(own: Own&) -> i32 {
    if ngfx::format_supported(ngfx::RG11B10F, ngfx::COLOR_TARGET | ngfx::SAMPLED) { ngfx::RG11B10F } else { ngfx::RGBA16F }
}

// The board's module into the HDR target for the pieces' material, as gfx's lit_hdr_frag;
// lit from the room's probes as the table is with `probes` (render3d::board_probes).
fn lit_hdr_blob(pieces: i32, probes: bool) -> const u8[:] {
    if probes {
        if pieces == render3d::PIECES_WOOD { return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_props_wood.blob"); }
        if pieces == render3d::PIECES_WINTER { return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_props_winter.blob"); }
        if pieces == render3d::PIECES_MINERAL { return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_props_mineral.blob"); }
        return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_props.blob");
    }
    if pieces == render3d::PIECES_WOOD { return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_wood.blob"); }
    if pieces == render3d::PIECES_WINTER { return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_winter.blob"); }
    if pieces == render3d::PIECES_MINERAL { return embed_file("../../build/ngfx/blobs/r3d_hdr_lit_mineral.blob"); }
    return embed_file("../../build/ngfx/blobs/r3d_hdr_lit.blob");
}

// The board's module in the room's shell (8-bit), as gfx's lit_shell_frag.
fn lit_shell_blob(pieces: i32) -> const u8[:] {
    if pieces == render3d::PIECES_WOOD { return embed_file("../../build/ngfx/blobs/r3d_lit_shell_wood.blob"); }
    if pieces == render3d::PIECES_WINTER { return embed_file("../../build/ngfx/blobs/r3d_lit_shell_winter.blob"); }
    if pieces == render3d::PIECES_MINERAL { return embed_file("../../build/ngfx/blobs/r3d_lit_shell_mineral.blob"); }
    return embed_file("../../build/ngfx/blobs/r3d_lit_shell.blob");
}

// The lit pass's pipelines in the shell, as gfx's make_lit_shell.
fn make_lit_shell(own: Own&, g: Gpu&) {
    guard g.lit_shell.id == 0 || g.shell_pieces != g.pieces else { return; }
    if g.lit_shell.id != 0 {
        ngfx::flush();
        nx::release(g.lit_shell);
        nx::release(g.fading_shell);
    }
    g.shell_pieces = g.pieces;
    let lit = lit_shell_blob(g.pieces);
    g.lit_shell = nx::pipeline(lit, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true });
    g.fading_shell = nx::pipeline(lit, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, blend: ngfx::BLEND_ALPHA });
}

// The HDR target's pipelines (render3d::HdrPipelines), as gfx's make_hdr, before any pass;
// the light tuner's other switches are gfx's alone.
fn make_hdr(own: Own&, g: Gpu&) {
    let h .= g.hdr_pipes;
    let props = render3d::props_light;
    let volumes = room_light::volumes_on;
    let coat = render3d::physical_coat;
    let board_probes = render3d::board_probes && props;
    // The sun's visibility (sun_vis_pass): its pass's pipelines, and the reading variants in place of
    // the physical light's for the opaque room and the table.
    let sun_vis = render3d::sun_vis_wanted(g);
    guard h.tone.id == 0 || h.pieces != g.pieces || h.props_light != props || h.volumes != volumes || h.coat != coat
          || h.board_probes != board_probes || h.sun_vis != sun_vis
    else { return; }
    if h.tone.id != 0 { release_hdr(own, g); }
    h.pieces = g.pieces;
    h.props_light = props;
    h.volumes = volumes;
    h.coat = coat;
    h.board_probes = board_probes;
    h.sun_vis = sun_vis;
    let lit = lit_hdr_blob(g.pieces, board_probes);
    h.lit = nx::pipeline(lit, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true });
    h.fading = nx::pipeline(lit, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, blend: ngfx::BLEND_ALPHA });
    let table_desc = ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true, blend: ngfx::BLEND_PREMULTIPLIED };
    h.table = if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_table_props_sunvis.blob"), table_desc) } else if props { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_table_props.blob"), table_desc) }
              else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_table.blob"), table_desc) };
    if props && render3d::props_seat {
        h.table_seat = if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_table_seat_sunvis.blob"), table_desc) }
                       else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_table_seat.blob"), table_desc) };
    }
    let opaque = ngfx::PipelineDesc { depth_test: true, depth_write: true };
    h.floor = (if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_coat_sunvis.blob"), opaque) } else if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor.blob"), opaque) });
    h.planar = (if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_planar_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_planar.blob"), opaque) });
    h.floor_kinds = [(if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_shade_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_shade.blob"), opaque) }),
                     (if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_no_table_coat_sunvis.blob"), opaque) } else if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_no_table_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_floor_no_table.blob"), opaque) })];
    h.planar_kinds = [(if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_planar_shade_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_planar_shade.blob"), opaque) }),
                      (if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_planar_no_table_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_planar_no_table.blob"), opaque) })];
    h.walls = (if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_walls_coat_sunvis.blob"), opaque) } else if coat { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_walls_coat.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_walls.blob"), opaque) });
    h.paint = if volumes { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_paint_volumes.blob"), opaque) }
              else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_paint.blob"), opaque) };
    if coat {
        h.paint_physical = if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_paint_physical_volumes_sunvis.blob"), opaque) } else if volumes { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_paint_physical_volumes.blob"), opaque) }
                           else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_paint_physical.blob"), opaque) };
    }
    h.sill = if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_sill_volumes_sunvis.blob"), opaque) } else if volumes { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_sill_volumes.blob"), opaque) }
             else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_sill.blob"), opaque) };
    h.metals = if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_metals_volumes_sunvis.blob"), opaque) } else if volumes { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_metals_volumes.blob"), opaque) }
               else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_metals.blob"), opaque) };
    h.stove = if sun_vis { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_stove_sunvis.blob"), opaque) } else { nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_stove.blob"), opaque) };
    // The sun's visibility's pass (sun_vis_pass), as gfx's.
    if sun_vis {
        h.sun_vis_room = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_sunvis_room.blob"), opaque);
        h.sun_vis_kinds = [nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_sunvis_floor_shade.blob"), opaque), nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_sunvis_floor_lit.blob"), opaque)];
        h.sun_vis_base = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_sunvis_table.blob"), ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true });
    }
    h.glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_glass.blob"),
                           ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
    h.case_glass = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_case_glass.blob"),
                                ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
    h.lace = nx::pipeline(if room_light::lace_described { embed_file("../../build/ngfx/blobs/r3d_hdr_lace_described.blob") }
                          else { embed_file("../../build/ngfx/blobs/r3d_hdr_lace.blob") },
                          ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
    h.outside = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_outside.blob"),
                             ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
    h.motes = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_dust.blob"),
                           ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_ADD });
    h.tone = module(embed_file("../../build/ngfx/blobs/r3d_hdr_tone.blob"));
    h.glow_first = module(embed_file("../../build/ngfx/blobs/r3d_glow_first.blob"));
    h.glow_down = module(embed_file("../../build/ngfx/blobs/r3d_glow_down.blob"));
    h.glow_up = module(embed_file("../../build/ngfx/blobs/r3d_glow_up.blob"), ngfx::PipelineDesc { blend: ngfx::BLEND_ALPHA });
    h.adapt_first = module(embed_file("../../build/ngfx/blobs/r3d_adapt_first.blob"));
    h.adapt_down = module(embed_file("../../build/ngfx/blobs/r3d_adapt_down.blob"));
    h.haze_cross = module(embed_file("../../build/ngfx/blobs/r3d_haze_cross.blob"));
    h.haze = module(embed_file("../../build/ngfx/blobs/r3d_haze.blob"));
    h.haze_full = module(embed_file("../../build/ngfx/blobs/r3d_haze.blob"), ngfx::PipelineDesc { blend: ngfx::BLEND_ADD });
    h.haze_add = module(embed_file("../../build/ngfx/blobs/r3d_haze_add.blob"), ngfx::PipelineDesc { blend: ngfx::BLEND_ADD });
}

// The HDR target's pipelines given back (make_hdr, release).
fn release_hdr(own: Own&, g: Gpu&) {
    let h = g.hdr_pipes;
    for p in [h.lit, h.fading, h.table, h.table_seat, h.floor, h.planar, h.walls, h.paint, h.paint_physical, h.sill, h.metals, h.stove, h.glass, h.case_glass, h.lace, h.outside, h.motes, h.tone,
              h.glow_first, h.glow_down, h.glow_up, h.adapt_first, h.adapt_down, h.haze_cross, h.haze, h.haze_full, h.haze_add,
              h.floor_kinds[0], h.floor_kinds[1], h.planar_kinds[0], h.planar_kinds[1], h.sun_vis_room, h.sun_vis_kinds[0], h.sun_vis_kinds[1],
              h.sun_vis_base] {
        if p.id != 0 { nx::release(p); }
    }
    g.hdr_pipes = default<render3d::HdrPipelines>();
}

// The HDR target tonemapped over all of `target`, as gfx's tone_pass; r3d_hdr_tone's header:
// the picture, the glow, its smallest level, the local adaptation's base, HdrTone.
// With SMAA into its input (g.color), then antialiased into `target`.
fn tone_pass(own: Own&, g: Gpu&, target: Texture) {
    let smaa = g.aa == AA_SMAA;
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = if smaa { g.color } else { target };
    nx::begin_pass(pass);
    nx::bind(g.hdr_pipes.tone);
    var r = no_root();
    slot(r, 0, g.hdr_image, g.linear);
    let glow = render3d::glow_shown(g);
    slot(r, 1, if glow { g.glow_levels[0] } else { g.hdr_image }, g.linear);
    slot(r, 2, if glow { g.glow_levels[render3d::glow_smallest()] } else { g.hdr_image }, g.linear);
    slot(r, 3, if render3d::adapt_shown(g) { g.adapt_levels[render3d::ADAPT_LEVELS - 1] } else { g.hdr_image }, g.linear);
    let b: render3d::HdrTone[1] = [render3d::hdr_tone_of(g)];
    r.u = ngfx::frame_data(bytes_of(b));
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
    if smaa { antialias(own, g, target, g.size); }
}

// The camera's local adaptation's base, as gfx's adapt_pass; the modules' headers: the source,
// AdaptStep.
fn adapt_pass(own: Own&, g: Gpu&, size: int2) {
    if g.adapt_size.x != size.x || g.adapt_size.y != size.y {
        ngfx::flush();
        for k in render3d::ADAPT_LEVELS {
            if g.adapt_levels[k].id != 0 { nx::release(g.adapt_levels[k]); }
            let q = render3d::glow_level_size(size, k);
            g.adapt_levels[k] = nx::render_target(q.x, q.y, ngfx::R16F);
        }
        g.adapt_size = size;
    }
    let h .= g.hdr_pipes;
    for k in render3d::ADAPT_LEVELS {
        nx::begin_pass(g.adapt_levels[k], nx::Texture { 0 }, float4_0);
        nx::bind(if k == 0 { h.adapt_first } else { h.adapt_down });
        var r = no_root();
        slot(r, 0, if k == 0 { g.hdr_image } else { g.adapt_levels[k - 1] }, g.linear);
        let from = if k == 0 { size } else { render3d::glow_level_size(size, k - 1) };
        let b: render3d::AdaptStep[1] = [render3d::adapt_step_of(g, from, render3d::glow_level_size(size, k))];
        r.u = ngfx::frame_data(bytes_of(b));
        ngfx::draw(ngfx::root(r), 3);
        ngfx::end_pass();
        barrier_between_passes();
    }
}

// The scenic views' glow, as gfx's glow_pass; the modules' headers: the source (the first's
// also the local adaptation's base), GlowStep.
fn glow_pass(own: Own&, g: Gpu&, size: int2) {
    if g.glow_size.x != size.x || g.glow_size.y != size.y {
        ngfx::flush();
        for k in render3d::GLOW_LEVELS {
            if g.glow_levels[k].id != 0 { nx::release(g.glow_levels[k]); }
            let q = render3d::glow_level_size(size, k);
            g.glow_levels[k] = nx::render_target(q.x, q.y, ngfx::RGBA16F);
        }
        g.glow_size = size;
    }
    let h .= g.hdr_pipes;
    let n = clamp(render3d::hdr_glow.levels, 1, render3d::GLOW_LEVELS);
    for k in n {
        nx::begin_pass(g.glow_levels[k], nx::Texture { 0 }, float4_0);
        nx::bind(if k == 0 { h.glow_first } else { h.glow_down });
        var r = no_root();
        slot(r, 0, if k == 0 { g.hdr_image } else { g.glow_levels[k - 1] }, g.linear);
        if k == 0 { slot(r, 1, if render3d::adapt_shown(g) { g.adapt_levels[render3d::ADAPT_LEVELS - 1] } else { g.hdr_image }, g.linear); }
        let from = if k == 0 { size } else { render3d::glow_level_size(size, k - 1) };
        let b: render3d::GlowStep[1] = [render3d::glow_step_of(from, render3d::glow_level_size(size, k), k == 0)];
        r.u = ngfx::frame_data(bytes_of(b));
        ngfx::draw(ngfx::root(r), 3);
        ngfx::end_pass();
        barrier_between_passes();
    }
    for i in n - 1 {
        let k = n - 2 - i;
        var pass = nx::PassDesc { clear_color: false };
        pass.color[0] = g.glow_levels[k];
        nx::begin_pass(pass);
        nx::bind(h.glow_up);
        var r = no_root();
        slot(r, 0, g.glow_levels[k + 1], g.linear);
        let b: render3d::GlowStep[1] = [render3d::glow_step_of(render3d::glow_level_size(size, k + 1), render3d::glow_level_size(size, k), false)];
        r.u = ngfx::frame_data(bytes_of(b));
        ngfx::draw(ngfx::root(r), 3);
        ngfx::end_pass();
        barrier_between_passes();
    }
}

// The haze in the sunbeam, as gfx's haze_pass; r3d_haze_cross's header: Haze, the tree's map,
// the lace's, the panes; r3d_haze's: Haze, the cross-section, pre_place; r3d_haze_add's: its
// light, HazeAdd.
fn haze_pass(own: Own&, g: Gpu&, size: int2) {
    let q = render3d::ssao_size_of(size);
    let half = render3d::haze.half;
    let b: render3d::HazeBlock[1] = [render3d::haze_block(g, if half { q } else { size })];
    if g.haze_panes.id == 0 {
        g.haze_panes = nx::buffer(bytes_of(render3d::haze_panes));
        render3d::haze_sent = render3d::haze_panes;
    } else if render3d::haze_changed() {
        nx::update_buffer(g.haze_panes, bytes_of(render3d::haze_panes));
    }
    if half && (g.haze_image.id == 0 || g.haze_size.x != q.x || g.haze_size.y != q.y) {
        if g.haze_image.id != 0 {
            ngfx::flush();
            nx::release(g.haze_image);
        }
        g.haze_image = nx::render_target(q.x, q.y, ngfx::RGBA16F);
        g.haze_size = q;
    }
    if g.haze_cross.id == 0 { g.haze_cross = nx::render_target(render3d::HAZE_CROSS_SIZE.x, render3d::HAZE_CROSS_SIZE.y, ngfx::RGBA16F); }
    let h .= g.hdr_pipes;
    var cross = nx::PassDesc { clear_color: false };
    cross.color[0] = g.haze_cross;
    nx::begin_pass(cross);
    nx::bind(h.haze_cross);
    var c = no_root();
    c.frame = frame_addr(own, g);
    c.u = ngfx::frame_data(bytes_of(b));
    c.buf0 = nx::address(g.haze_panes);
    slot(c, 0, render3d::tree_or_stand_in(g), g.linear);
    slot(c, 1, render3d::lace_or_stand_in(g), g.linear);
    ngfx::draw(ngfx::root(c), 3);
    ngfx::end_pass();
    barrier_between_passes();
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = if half { g.haze_image } else { g.hdr_image };
    nx::begin_pass(pass);
    nx::bind(if half { h.haze } else { h.haze_full });
    var r = no_root();
    r.frame = frame_addr(own, g);
    r.u = ngfx::frame_data(bytes_of(b));
    slot(r, 0, g.haze_cross, g.linear);
    slot(r, 1, g.pre_place, g.linear);
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
    guard half else { return; }
    var add = nx::PassDesc { clear_color: false };
    add.color[0] = g.hdr_image;
    nx::begin_pass(add);
    nx::bind(h.haze_add);
    var a = no_root();
    slot(a, 0, g.haze_image, g.linear);
    let ab: render3d::HazeAdd[1] = [render3d::HazeAdd { float4 { 1.0 / size.x, 1.0 / size.y, 0.0, 0.0 } }];
    a.u = ngfx::frame_data(bytes_of(ab));
    ngfx::draw(ngfx::root(a), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The depth of field's depth, as gfx's depth_pass; the modules' headers: r3d_depth_lace's
// LaceDepth and the lace's mask.
fn depth_pass(own: Own&, g: Gpu&) {
    if g.depth_room.id == 0 {
        let solid = ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true };
        let both = ngfx::PipelineDesc { depth_test: true, depth_write: true };
        g.depth_room = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_depth_room.blob"), both);
        g.depth_table = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_depth_table.blob"), solid);
        g.depth_lace = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_depth_lace.blob"), both);
        g.depth_show = module(embed_file("../../build/ngfx/blobs/r3d_depth_show.blob"));
    }
    if g.scene_depth.id == 0 { g.scene_depth = nx::texture2d(g.size.x, g.size.y, ngfx::DEPTH32F, ngfx::DEPTH_TARGET | ngfx::SAMPLED); }
    let f = frame_addr(own, g);
    nx::begin_pass(nx::PassDesc { depth: g.scene_depth });
    nx::bind(g.depth_only);
    draw_meshes(own, g, f, 0.0);
    if render3d::table_shown(g) {
        nx::bind(g.depth_table);
        var t = no_root();
        t.frame = f;
        t.verts = nx::address(g.table_vb);
        nx::draw_indexed(ngfx::root(t), g.table_ib, 4, g.table_count);
    }
    nx::bind(g.depth_room);
    var r = no_root();
    r.frame = f;
    r.verts = nx::address(g.room_vb);
    nx::draw_indexed(ngfx::root(r), g.room_ib, 4, g.room_count);
    if g.window_count > 0 {
        nx::bind(g.depth_lace);
        var l = no_root();
        l.frame = f;
        l.u = blocks([render3d::surfaces_block(g).tile]);
        l.verts = nx::address(g.window_vb);
        slot(l, 0, render3d::lace_or_stand_in(g), g.linear);
        nx::draw_indexed(ngfx::root(l), g.window_ib, 4, g.window_count);
    }
    ngfx::end_pass();
    barrier_between_passes();
}

// The light tuner's view of the depth over all of `target`, as gfx's; r3d_depth_show's
// header: DepthShow, the depth.
fn depth_show_pass(own: Own&, g: Gpu&, target: Texture, show: render3d::DepthShow) {
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = target;
    nx::begin_pass(pass);
    nx::bind(g.depth_show);
    var r = no_root();
    let b: render3d::DepthShow[1] = [show];
    r.u = ngfx::frame_data(bytes_of(b));
    slot(r, 0, g.scene_depth, g.linear);
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The view out of the shell's windows (model3d::view_out), first in the pass in place of
// the photograph: one draw, the sky, then the band, then the oak, each over the last;
// r3d_outside.slang's header: Outside, the band, the oak, the tree's map.
fn draw_outside(own: Own&, g: Gpu&, f: u64, in_mirror: bool = false) {
    nx::bind(if g.hdr && !in_mirror { g.hdr_pipes.outside } else { g.outside });
    var t = no_root();
    t.frame = f;
    let b: render3d::OutsideBlock[1] = [render3d::outside_block(g, in_mirror)];
    t.u = ngfx::frame_data(bytes_of(b));
    t.verts = nx::address(g.outside_vb);
    slot(t, 0, g.outside_band, g.linear);
    slot(t, 1, g.outside_oak, g.linear);
    slot(t, 2, render3d::tree_or_stand_in(g), g.linear);
    nx::draw_indexed(ngfx::root(t), g.outside_ib, 4, render3d::outside_drawn(g, in_mirror));
}

// The tree's pipelines (render3d::TreeGpu), as gfx's make_tree: its tubes' and ribbons',
// 8-bit and HDR, made before any pass the first time the tree is grown, and again when the
// wind on it comes or goes (render3d::tree_wind; the _wind modules).
fn make_tree(own: Own&, g: Gpu&) {
    let t .= g.tree;
    guard t.tube.id == 0 || t.wind_made != render3d::tree_wind else { return; }
    if t.tube.id != 0 {
        ngfx::flush();
        for p in [t.tube, t.ribbon, t.hdr_tube, t.hdr_ribbon, t.leaf, t.hdr_leaf] { nx::release(p); }
    }
    t.wind_made = render3d::tree_wind;
    let solid = ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true };
    let flat = ngfx::PipelineDesc { cull: ngfx::CULL_NONE, depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED };
    let card = ngfx::PipelineDesc { cull: ngfx::CULL_NONE, depth_test: true, depth_write: true };
    if render3d::tree_wind {
        t.tube = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_tube_wind.blob"), solid);
        t.ribbon = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_ribbon_wind.blob"), flat);
        t.hdr_tube = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_tube_wind.blob"), solid);
        t.hdr_ribbon = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_ribbon_wind.blob"), flat);
        t.leaf = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_leaf_wind.blob"), card);
        t.hdr_leaf = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_leaf_wind.blob"), card);
    } else {
        t.tube = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_tube.blob"), solid);
        t.ribbon = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_ribbon.blob"), flat);
        t.hdr_tube = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_tube.blob"), solid);
        t.hdr_ribbon = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_ribbon.blob"), flat);
        t.leaf = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_leaf.blob"), card);
        t.hdr_leaf = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_leaf.blob"), card);
    }
}

// The tree outside in the board's pass, after the room's opaque groups, as gfx's draw_tree:
// its tubes, its leaves, then its ribbons. r3d_tree_tube.slang's header: Frame, Tree, the wood's
// vertices, the bark.
fn draw_tree(own: Own&, g: Gpu&, f: u64) {
    let t = g.tree;
    let b: render3d::TreeBlock[1] = [render3d::tree_block(g, if g.aa == AA_MSAA { SAMPLES } else { 1 })];
    var r = no_root();
    r.frame = f;
    r.u = ngfx::frame_data(bytes_of(b));
    r.verts = nx::address(t.wood_vb);
    slot(r, 0, t.bark_height, g.aniso);
    slot(r, 1, t.bark_cavity, g.aniso);
    slot(r, 2, t.bark_detail, g.aniso);
    nx::bind(if g.hdr { t.hdr_tube } else { t.tube });
    nx::draw_indexed(ngfx::root(r), t.wood_ib, 4, t.tube_count);
    if t.leaf_count > 0 {
        var leaf_vis: bool[render3d::TREE_SECTORS] = [false; render3d::TREE_SECTORS];
        var any_tree_leaf = false;
        for s in render3d::TREE_SECTORS {
            if render3d::tree_sector_visible(g, s) {
                leaf_vis[s] = true;
                any_tree_leaf = true;
            }
        }
        if any_tree_leaf {
            var lr = no_root();
            lr.frame = f;
            lr.u = r.u;
            slot(lr, 0, t.leaf_shape, g.aniso);
            slot(lr, 1, t.leaf_marks, g.aniso);
            nx::bind(if g.hdr { t.hdr_leaf } else { t.leaf });
            for s in render3d::TREE_SECTORS {
                guard leaf_vis[s] else { continue; }
                lr.buf0 = nx::address(t.leaf_sector[s]);
                ngfx::draw_instanced(ngfx::root(lr), 6, t.leaf_sector_count[s]);
            }
        }
    }
    nx::bind(if g.hdr { t.hdr_ribbon } else { t.ribbon });
    nx::draw_indexed(ngfx::root(r), t.wood_ib, 4, t.ribbon_count, t.ribbon_first);
}

// The tree's card (render3d::tree_card), as gfx's tree_card_pass: the pipelines the first
// time, then the geometry, still, into 4× multisampled transient targets resolved into the
fn make_grove(own: Own&, g: Gpu&) {}
fn make_park_sun(own: Own&, g: Gpu&) {}

// card, and its mips (mip_chain). r3d_tree_card_tube.slang's header: Frame, Tree, the wood's
// vertices, the bark.
fn tree_card_pass(own: Own&, g: Gpu&, f: render3d::Frame, b: render3d::TreeBlock) {
    let t .= g.tree;
    if t.card_tube.id == 0 {
        t.card_tube = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_card_tube.blob"),
                                   ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true });
        t.card_ribbon = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_card_ribbon.blob"),
                                     ngfx::PipelineDesc { cull: ngfx::CULL_NONE, depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
        t.card_leaf = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_card_leaf.blob"),
                                   ngfx::PipelineDesc { cull: ngfx::CULL_NONE, depth_test: true, depth_write: true });
        let over = ngfx::PipelineDesc { cull: ngfx::CULL_NONE, depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED };
        t.card_draw = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_tree_card_draw.blob"), over);
        t.hdr_card_draw = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_hdr_tree_card_draw.blob"), over);
    }
    let w = render3d::TREE_CARD_W;
    let h = render3d::TREE_CARD_H;
    if t.card.id == 0 {
        t.card = nx::texture(ngfx::TextureDesc { format: ngfx::RGBA16F, usage: ngfx::COLOR_TARGET | ngfx::SAMPLED, width: w as i32,
                                                 height: h as i32, mips: trees::mips_of(w, h) as i32 });
    }
    let color = nx::texture(ngfx::TextureDesc { format: ngfx::RGBA16F, usage: ngfx::COLOR_TARGET | ngfx::TRANSIENT, width: w as i32,
                                                height: h as i32, samples: SAMPLES });
    let depth = nx::texture(ngfx::TextureDesc { format: ngfx::DEPTH16, usage: ngfx::DEPTH_TARGET | ngfx::TRANSIENT, width: w as i32,
                                                height: h as i32, samples: SAMPLES });
    let one: render3d::Frame[1]     = [f];
    let bb:  render3d::TreeBlock[1] = [b];
    var r = no_root();
    r.frame = ngfx::frame_data(bytes_of(one));
    r.u = ngfx::frame_data(bytes_of(bb));
    r.verts = nx::address(t.wood_vb);
    slot(r, 0, t.bark_height, g.aniso);
    slot(r, 1, t.bark_cavity, g.aniso);
    slot(r, 2, t.bark_detail, g.aniso);
    var pass = nx::PassDesc { depth: depth, color_value: float4_0 };
    pass.color[0] = color;
    pass.resolve[0] = t.card;
    nx::begin_pass(pass);
    nx::bind(t.card_tube);
    nx::draw_indexed(ngfx::root(r), t.wood_ib, 4, t.tube_count);
    if t.leaf_count > 0 {
        var lr = no_root();
        lr.frame = r.frame;
        lr.u = r.u;
        lr.buf0 = nx::address(t.leaves);
        slot(lr, 0, t.leaf_shape, g.aniso);
        slot(lr, 1, t.leaf_marks, g.aniso);
        nx::bind(t.card_leaf);
        ngfx::draw_instanced(ngfx::root(lr), 6, t.leaf_count);
    }
    nx::bind(t.card_ribbon);
    nx::draw_indexed(ngfx::root(r), t.wood_ib, 4, t.ribbon_count, t.ribbon_first);
    ngfx::end_pass();
    barrier_between_passes();
    mip_chain(own, g, t.card);
    ngfx::flush();
    nx::release(color);
    nx::release(depth);
}

// The card's block and the view out's, one after the other (r3d_tree_card_draw's u).
struct TreeCardOutside { card: render3d::TreeCardBlock, outside: render3d::OutsideBlock }

// The tree's card in the view out's place, as gfx's draw_tree_card; r3d_tree_card_draw.slang's
// header: TreeCard, Outside, the card.
fn draw_tree_card(own: Own&, g: Gpu&, f: u64, in_mirror: bool = false) {
    nx::bind(if g.hdr && !in_mirror { g.tree.hdr_card_draw } else { g.tree.card_draw });
    var r = no_root();
    r.frame = f;
    let b: TreeCardOutside[1] = [TreeCardOutside { render3d::tree_card_block(g), render3d::outside_block(g, in_mirror) }];
    r.u = ngfx::frame_data(bytes_of(b));
    slot(r, 0, g.tree.card, g.linear);
    ngfx::draw(ngfx::root(r), 6);
}

// The dust in the sunbeam over the open pass's target, added, hidden by what stands
// in front of it; r3d_dust.slang's header: Dust, the seeds, the tree's map, the lace's.
fn draw_motes(own: Own&, g: Gpu&, f: u64) {
    nx::bind(if g.hdr { g.hdr_pipes.motes } else { g.motes });
    var r = no_root();
    r.frame = f;
    let b: render3d::DustBlock[1] = [render3d::dust_block(g)];
    r.u = ngfx::frame_data(bytes_of(b));
    r.buf0 = nx::address(g.mote_seeds);
    slot(r, 0, render3d::tree_or_stand_in(g), g.linear);
    slot(r, 1, render3d::lace_or_stand_in(g), g.linear);
    ngfx::draw_instanced(ngfx::root(r), 6, render3d::motes_drawn());
}

// The occlusion map's texels x0..x1, y0..y1 drawn again from the field's squares.
fn occ_pass(own: Own&, g: Gpu&, x0: i64, y0: i64, x1: i64, y1: i64) {
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = g.occ_map;
    nx::begin_pass(pass);
    ngfx::scissor(x0, y0, x1 - x0, y1 - y0);
    nx::bind(g.occ);
    var r = no_root();
    r.frame = frame_addr(own, g);
    r.buf0 = nx::address(g.squares);
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// The backdrop at full opacity into the kept one.
fn kept_pass(own: Own&, g: Gpu&) {
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = g.kept_backdrop;
    nx::begin_pass(pass);
    draw_backdrop(own, g, frame_addr(own, g), 1.0);
    ngfx::end_pass();
    barrier_between_passes();
}

let mat_identity = Mat { c0: float4 { 1.0, 0.0, 0.0, 0.0 }, c1: float4 { 0.0, 1.0, 0.0, 0.0 },
                         c2: float4 { 0.0, 0.0, 1.0, 0.0 }, c3: float4 { 0.0, 0.0, 0.0, 1.0 } };

fn mul(m: Mat, v: float4) -> float4 { m.c0 * v.x + m.c1 * v.y + m.c2 * v.z + m.c3 * v.w }

// Every module's root (src/ngfx/shaders/r3d.slang): the frame's block and the uniform
// blocks' float4s in this frame's memory, the storage buffers, the vertices, and the
// textures with their samplers in the slots each module's header lists.
struct Root { frame: u64, u: u64, buf0: u64, buf1: u64, buf2: u64, verts: u64, tex: u32[16], smp: u32[16] }

fn no_root() -> Root { Root { frame: 0, u: 0, buf0: 0, buf1: 0, buf2: 0, verts: 0, tex: [0; 16], smp: [0; 16] } }

// How the 3D pass is antialiased: not at all; SMAA 1x over the pass drawn at 1x; the
// pass drawn at twice the size and shrunk (2 x 2 supersampling); or 4× multisampled into
// transient targets, resolved as the pass ends.
let AA_OFF = 0;

let AA_SMAA = 2;

let AA_SSAA = 3;

let AA_MSAA = 4;

// The default, as gfx's: its targets memoryless, cheaper than SMAA in time and memory.
let AA = AA_MSAA;

let SAMPLES = 4;

// The pass's ways by the names --aa takes and the log prints (-1 for none), and the next
// the A key switches to: MSAA, SMAA, none, and 2 × 2 supersampling in turn.
fn aa_named(own: Own&, name: const u8[:]) -> i32 {
    if name == "off" { return AA_OFF; }
    if name == "msaa" { return AA_MSAA; }
    if name == "smaa" { return AA_SMAA; }
    if name == "ssaa" { return AA_SSAA; }
    return -1;
}

fn aa_name(own: Own&, aa: i32) -> const u8[:] {
    if aa == AA_MSAA { "msaa" } else if aa == AA_SMAA { "smaa" } else if aa == AA_SSAA { "ssaa" } else { "off" }
}

fn aa_next(own: Own&, aa: i32) -> i32 {
    if aa == AA_MSAA { AA_SMAA } else if aa == AA_SMAA { AA_OFF } else if aa == AA_OFF { AA_SSAA } else { AA_MSAA }
}

// A target of the pass: 4× and transient (cleared, never stored, and on Metal kept in
// tile memory alone) with AA_MSAA, else one sample, `usage` alone.
fn pass_target(own: Own&, g: Gpu&, w: i64, h: i64, format: i32, usage: i32) -> nx::Texture {
    let msaa = g.aa == AA_MSAA;
    return nx::texture(ngfx::TextureDesc { format: format, usage: if msaa { usage | ngfx::TRANSIENT } else { usage },
                                             width: w as i32, height: h as i32, samples: if msaa { SAMPLES } else { 1 } });
}

// What a pass wrote, before what comes after reads or writes it again: between passes,
// as ngfx wants, where SDL_GPU orders passes itself.
fn barrier_between_passes() {
    ngfx::barrier(ngfx::TARGET_WRITE | ngfx::FRAGMENT_READ, ngfx::TARGET_WRITE | ngfx::FRAGMENT_READ);
}

// The frame's block as it is now, in this frame's memory, for a root.
fn frame_addr(own: Own&, g: Gpu&) -> u64 {
    let one: render3d::Frame[1] = [g.frame];
    return ngfx::frame_data(bytes_of(one));
}

// The lit module with its shadow filtered as `look` says (render3d::SHADOW_9..): in 4
// taps (r3d_lit_few, shaders::SHADOW_FEW), 16 (r3d_lit_many, shaders::SHADOW_MANY), or 9;
// and the pieces in one material (render3d::PIECES_..: _wood, _winter, _mineral).
fn lit_blob(look: i32, pieces: i32) -> const u8[:] {
    if look == render3d::SHADOW_4 {
        if pieces == render3d::PIECES_WOOD { return embed_file("../../build/ngfx/blobs/r3d_lit_few_wood.blob"); }
        if pieces == render3d::PIECES_WINTER { return embed_file("../../build/ngfx/blobs/r3d_lit_few_winter.blob"); }
        if pieces == render3d::PIECES_MINERAL { return embed_file("../../build/ngfx/blobs/r3d_lit_few_mineral.blob"); }
        return embed_file("../../build/ngfx/blobs/r3d_lit_few.blob");
    }
    if look == render3d::SHADOW_16 {
        if pieces == render3d::PIECES_WOOD { return embed_file("../../build/ngfx/blobs/r3d_lit_many_wood.blob"); }
        if pieces == render3d::PIECES_WINTER { return embed_file("../../build/ngfx/blobs/r3d_lit_many_winter.blob"); }
        if pieces == render3d::PIECES_MINERAL { return embed_file("../../build/ngfx/blobs/r3d_lit_many_mineral.blob"); }
        return embed_file("../../build/ngfx/blobs/r3d_lit_many.blob");
    }
    if pieces == render3d::PIECES_WOOD { return embed_file("../../build/ngfx/blobs/r3d_lit_wood.blob"); }
    if pieces == render3d::PIECES_WINTER { return embed_file("../../build/ngfx/blobs/r3d_lit_winter.blob"); }
    if pieces == render3d::PIECES_MINERAL { return embed_file("../../build/ngfx/blobs/r3d_lit_mineral.blob"); }
    return embed_file("../../build/ngfx/blobs/r3d_lit.blob");
}

// The table's module with its shadow filtered as `look` says, as the lit one's (lit_blob).
fn table_blob(look: i32) -> const u8[:] {
    if look == render3d::SHADOW_4 { return embed_file("../../build/ngfx/blobs/r3d_table_few.blob"); }
    if look == render3d::SHADOW_16 { return embed_file("../../build/ngfx/blobs/r3d_table_many.blob"); }
    return embed_file("../../build/ngfx/blobs/r3d_table.blob");
}

// The table's pipeline, its shadow filtered as `look` says (table_blob).
fn table_pipeline(own: Own&, g: Gpu&, look: i32) {
    g.table_lit = nx::pipeline(table_blob(look), ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true,
                                                                       blend: ngfx::BLEND_PREMULTIPLIED });
}

// The lit pass's pipelines, the board's and a fading piece's (lit_blob).
fn lit_pipelines(own: Own&, g: Gpu&, look: i32) {
    let lit = lit_blob(look, g.pieces);
    g.lit = nx::pipeline(lit, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true });
    g.fading = nx::pipeline(lit, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, blend: ngfx::BLEND_ALPHA });
    g.shadow_look = look;
}

// The shadow filtered as `look` says from the next draw on: the lit and table pipelines
// made again if it changes (render3d_gpu.goose's set_shadow).
fn set_shadow(own: Own&, g: Gpu&, look: i32) {
    guard g.lit.id != 0 && look != g.shadow_look else { return; }
    ngfx::flush();
    nx::release(g.lit);
    nx::release(g.fading);
    nx::release(g.table_lit);
    lit_pipelines(own, g, look);
    table_pipeline(own, g, look);
}

// The pieces' material from the next draw on (render3d_gpu.goose's set_pieces).
fn set_pieces(own: Own&, g: Gpu&, pieces: i32) {
    guard pieces != g.pieces else { return; }
    g.pieces = pieces;
    guard g.lit.id != 0 else { return; }
    ngfx::flush();
    nx::release(g.lit);
    nx::release(g.fading);
    lit_pipelines(own, g, g.shadow_look);
    g.pieces_unwarmed = true;
}

// The bake's pipeline for a surface (render3d::bake_kind), made the first time it is wanted.
fn bake_pipeline(g: Gpu&, mode: f32) -> Pipeline {
    let kind = render3d::bake_kind(g, mode);
    if kind == render3d::BAKE_ROOM { return g.bake_room; }
    if kind == render3d::BAKE_CASE {
        if g.bake_case.id == 0 { g.bake_case = module(embed_file("../../build/ngfx/blobs/r3d_bake_case.blob")); }
        return g.bake_case;
    }
    if kind == render3d::BAKE_TABLE {
        if g.bake_table.id == 0 { g.bake_table = module(embed_file("../../build/ngfx/blobs/r3d_bake_table.blob")); }
        return g.bake_table;
    }
    if kind == render3d::BAKE_SLAB {
        if g.bake_slab.id == 0 { g.bake_slab = module(embed_file("../../build/ngfx/blobs/r3d_bake_slab.blob")); }
        return g.bake_slab;
    }
    return g.bake;
}

// float4s in this frame's memory: a root's uniform blocks.
fn blocks(u: const float4[:]) -> u64 { return ngfx::frame_data(bytes_of(u)); }

// Texture slot i of a root: the texture and its sampler.
fn slot(r: Root&, i: i64, t: nx::Texture, s: nx::Sampler) {
    r.tex[i] = nx::index(t);
    r.smp[i] = nx::index(s);
}

// A full-screen module's pipeline, its blob built ahead (scripts/ngfx.py).
fn module(blob: const u8[:], desc: ngfx::PipelineDesc = ngfx::PipelineDesc {}) -> nx::Pipeline {
    return nx::pipeline(blob, desc);
}

// Part k of photograph(), each short enough for a frame (theme_step): 0 the photograph
// decoded or uploaded and shrunk, 1 blurred across, 2 blurred down, read back, and its
// harmonics taken into sh.
fn photo_part(own: Own&, g: Gpu&, kind: i64, grey: f32, sh: float4[9]&, k: i64) {
    g.photo_gen++;
    let s: f32 = 1.0 / render3d::PHOTO_SIZE;
    if k == 0 && g.plain {
        // The plain background: nothing to decode or blur, the ambient from the fade.
        g.no_photo = true;
        sh = model3d::fade_harmonics(g.fade, grey);
        return;
    }
    if k == 0 {
        let sharp = photo(own, kind, 2048);
        g.no_photo = sharp.id == 0;
        if g.no_photo {
            // No photograph built in: the page under the scene, and a dim ambient.
            nx::begin_pass(g.photo, nx::Texture { 0 }, float4 { 0.11, 0.078, 0.063, 1.0 });
            ngfx::end_pass();
            barrier_between_passes();
            for i in 9 { sh[i] = float4_0; }
            sh[0] = model3d::no_photo_ambient();
            return;
        }
        nx::begin_pass(g.small, nx::Texture { 0 }, float4_0);
        nx::bind(g.shrink);
        var r = no_root();
        slot(r, 0, sharp, g.linear);
        r.u = blocks([float4 { 0.0, 0.0, 1.0, 1.0 }, float4 { 0.0, 0.0, render3d::PHOTO_SIZE, render3d::PHOTO_SIZE }]);
        ngfx::draw(ngfx::root(r), 3);
        ngfx::end_pass();
        barrier_between_passes();
        // Given back once the GPU is done with it.
        ngfx::flush();
        nx::release(sharp);
        return;
    }
    guard !g.no_photo else { return; }
    if k == 1 {
        blur(own, g, g.small, g.across, float4 { s, 0.0, 5.6, s });
        return;
    }
    blur(own, g, g.across, g.photo, float4 { 0.0, s, 5.6, s });
    let px = nx::read_pixels(g.photo);
    sh = model3d::harmonics(px, render3d::PHOTO_SIZE, grey);
}

fn blur(own: Own&, g: Gpu&, from: nx::Texture, to: nx::Texture, dir: float4) {
    nx::begin_pass(to, nx::Texture { 0 }, float4_0);
    nx::bind(g.blur);
    var r = no_root();
    slot(r, 0, from, g.linear);
    r.u = blocks([dir]);
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
}

// Bakes one surface of the theme into its albedo-and-roughness and normal targets, and
// their mips. Bake.mode: x the surface (0 the plan, 1 the frame map), y the wood's model,
// z the squares per side, w the marble (a stone frame's only).
fn bake(own: Own&, g: Gpu&, albedo: nx::Texture, normal: nx::Texture, w: i64, h: i64, mode: f32,
        extent: float2, t: looks::Theme&, y0: i64 = 0, y1: i64 = -1, mips: bool = true, fine: i64 = 0) {
    // Not cleared: the bake writes every texel. Only rows y0 to y1 when given
    // (theme_step's bands), the mips after the last.
    let pipeline = bake_pipeline(g, mode);   // made before the pass: never inside one
    var pass = nx::PassDesc { clear_color: false };
    pass.color[0] = albedo;
    pass.color[1] = normal;
    nx::begin_pass(pass);
    if y1 >= 0 { ngfx::scissor(0, y0, w, y1 - y0); }
    nx::bind(pipeline);
    let fi = g.finish;
    // Samples a side a texel: a phone's half-size surface sampled as the full one, averaged.
    let fine = if fine > 0 { fine } else { model3d::BAKE_SIDE / w };
    let m = render3d::stone_of(g);
    let u: render3d::Bake[1] = [render3d::Bake { float4 { mode, g.wood, g.n, render3d::marble_of(g) },
                                           float4 { w * fine, h * fine, extent.x, extent.y },
                                           t.light_sq, t.light_fig, t.dark_sq, t.dark_fig,
                                           t.inlay, t.inlay_fig, t.frame, t.frame_fig,
                                           t.surface, t.frame_surface, t.stone,
                                           t.light_ring, t.dark_ring, t.frame_ring,
                                           float4 { fi.varnish, fi.sanding, fi.grain, fi.rings },
                                           float4 { fi.warmth, fi.pickle, fi.caulk, fine },
                                           float4 { m.veins, m.wave, m.polish, m.tint },
                                           m.base, m.vein, m.form, t.seam,
                                           float4 { g.carving.depth, g.carving.scale, g.carving.moss, t.build.w },
                                           looks::MOSS,
                                           float4 { g.carving.motif, g.carving.amber, g.carving.lichen, g.carving.pattern },
                                           t.fill, looks::LICHEN }];
    var r = no_root();
    r.u = ngfx::frame_data(bytes_of(u));
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
    guard mips else { return; }
    mip_chain(own, g, albedo);
    mip_chain(own, g, normal);
}

// The texture's mips from its first level, a pass a level (shaders/mip.slang): an sRGB
// one averaged in linear light, which ngfx's generate_mips can't write.
fn mip_chain(own: Own&, g: Gpu&, t: nx::Texture) {
    let levels = nx::texture_info(t).mips as i64;
    for level in 1..levels {
        var pass = nx::PassDesc { mip: level as i32, clear_color: false };
        pass.color[0] = t;
        nx::begin_pass(pass);
        nx::bind(own.mip);
        ngfx::draw(ngfx::root(MipRoot { src: nx::index(t), level: (level - 1) as u32, pad0: 0, pad1: 0 }), 3);
        ngfx::end_pass();
        barrier_between_passes();
    }
}

struct MipRoot { src: u32, level: u32, pad0: u32, pad1: u32 }

// The pass's target (at twice the size for AA_SSAA, 4× for AA_MSAA) and its depth, and
// SMAA's, at g.size, made for a draw after release_targets() gave them back.
fn pass_targets(own: Own&, g: Gpu&) {
    // The sun's visibility's (sun_vis_pass), also where its pipelines come after the rest.
    if g.hdr && g.hdr_pipes.sun_vis && g.sun_vis.id == 0 { g.sun_vis = nx::render_target(g.size.x, g.size.y, ngfx::R16F); }
    guard g.depth.id == 0 else { return; }
    let size = g.size;
    let k = scale(own, g);
    if g.aa == AA_MSAA {
        g.color = pass_target(own, g, size.x, size.y, if g.hdr { hdr_format(own) } else { ngfx::RGBA8 }, ngfx::COLOR_TARGET);
        if g.hdr { g.hdr_image = nx::render_target(size.x, size.y, hdr_format(own)); }
    } else if g.aa != AA_OFF {
        g.color = nx::render_target(size.x * k, size.y * k, ngfx::RGBA8);
    }
    if g.aa == AA_SMAA {
        if g.hdr { g.hdr_image = nx::render_target(size.x, size.y, hdr_format(own)); }
        g.edges = nx::render_target(size.x, size.y, ngfx::RG8);
        g.weights = nx::render_target(size.x, size.y, ngfx::RGBA8);
    }
    // 16-bit depth is plenty between NEAR 2 and FAR 40 for a scene 10 to 20 away (a step
    // about 0.003 at 20, under the marks' 0.004 lift).
    g.depth = pass_target(own, g, size.x * k, size.y * k, ngfx::DEPTH16, ngfx::DEPTH_TARGET);
}

// The pass antialiased by `aa` (AA_OFF..) from the next draw on: its targets given back
// (made again for the new way by the next draw), the way's pipelines and tables made the
// first time it is chosen. The app's A key. It draws SAMPLES whatever `samples`
// says: fewer are asked for only on Android, which the ngfx build isn't built for.
fn set_aa(own: Own&, g: Gpu&, aa: i32, samples: i32 = SAMPLES) {
    render3d::give_back(own, g);
    g.aa = aa;
    aa_resources(own, g, aa);
}

// What antialiasing by `aa` draws with, made once.
fn aa_resources(own: Own&, g: Gpu&, aa: i32) {
    if aa == AA_SMAA && g.smaa_edges.id == 0 {
        let smaa = embed_file("../../build/ngfx/blobs/smaa.blob");
        // The edges pass marks the pixels it finds an edge on with depth 0 (its triangle's
        // z; where it finds none it discards, leaving the cleared 1), and the weights pass,
        // drawn at the same z, tests it equal: the early depth test skips the pixels with
        // no edge, whose weights are 0, as the cleared target holds them. SMAA's reference
        // does it with a stencil, which ngfx has none of; the pass's own depth is free by
        // then and holds no stencil.
        g.smaa_edges = nx::pipeline(smaa, "edges_vertex", "edges_fragment",
                                      ngfx::PipelineDesc { depth_test: true, depth_write: true,
                                                           depth_compare: ngfx::COMPARE_ALWAYS });
        g.smaa_weights = nx::pipeline(smaa, "weights_vertex", "weights_fragment",
                                        ngfx::PipelineDesc { depth_test: true, depth_compare: ngfx::COMPARE_EQUAL });
        g.smaa_blend = nx::pipeline(smaa, "blend_vertex", "blend_fragment", ngfx::PipelineDesc {});
        g.area = nx::texture2d(160, 560, ngfx::RG8, ngfx::SAMPLED);
        nx::update_texture(g.area, embed_file("../../third_party/smaa/area.bin"));
        g.search = nx::texture2d(64, 16, ngfx::R8, ngfx::SAMPLED);
        nx::update_texture(g.search, embed_file("../../third_party/smaa/search.bin"));
    }
}

// How many times the size the pass is drawn at: 2 for AA_SSAA.
fn scale(own: Own&, g: Gpu&) -> i64 { return if g.aa == AA_SSAA { 2 } else { 1 }; }

// The kept depth: 1x, 16-bit as the pass's, sampled by the pulsing marks.
fn depth_target(size: int2) -> nx::Texture {
    return nx::texture2d(size.x, size.y, ngfx::DEPTH16, ngfx::DEPTH_TARGET | ngfx::SAMPLED);
}

// Makes everything the renderer draws with: the meshes, the buffers, the pipelines, the
// baked surfaces' and the photograph's targets. Then apply() puts a theme on it.
// Antialiased as AA says (set_aa changes it), whatever `samples` says, as set_aa; `look`
// how the shadow is filtered (render3d::SHADOW_9..; set_shadow).
fn setup(own: Own&, g: Gpu&, samples: i32 = SAMPLES, look: i32 = render3d::SHADOW_9) {
    let aa: i32 = AA;
    g.aa = aa;
    g.wood = model3d::WOOD_MODEL;
    g.finish = looks::finish(model3d::WOOD_MODEL);
    g.marble = looks::MARBLE;
    g.stone = looks::marble(looks::MARBLE);
    g.spring = looks::SPRING_LOOK;
    g.carving = looks::ELVEN;
    g.carved = -1;
    g.n = 8;
    g.look = -1;
    g.photo_kind = -1;
    var verts:   mesh::Vertex[>..] = [];
    var indices: u32[>..]          = [];
    mesh::board(verts, indices);
    // The shaders pull a vertex as ten floats (r3d_lit.slang).
    assert(bytes_of(verts).len == verts.len * 40);
    g.board_vb = nx::buffer(bytes_of(verts));
    g.board_ib = nx::buffer(bytes_of(indices));
    g.board_count = indices.len;
    verts.resize(0);
    indices.resize(0);
    mesh::piece(verts, indices);
    g.piece_vb = nx::buffer(bytes_of(verts));
    g.piece_ib = nx::buffer(bytes_of(indices));
    g.piece_count = indices.len;
    g.table_spec = tables::get(tables::BOARD_WOOD);
    g.table_vb = nx::Buffer { 0 };

    var empty:      float4[render3d::SQUARES]        = [float4_0; render3d::SQUARES];
    var none:       float4[render3d::SQUARES]        = [float4 { 0.0, 0.0, 0.0, -1.0 }; render3d::SQUARES];
    var no_squares: float4[render3d::SQUARE_ENTRIES] = [float4_0; render3d::SQUARE_ENTRIES];
    g.instances = nx::buffer(render3d::MAX_INSTANCES * 32, bytes_of(empty[..2]));
    g.instance_count = 0;
    g.squares = nx::buffer(bytes_of(no_squares));
    g.marks = nx::buffer(bytes_of(none));
    g.glows = nx::buffer(bytes_of(empty));

    let blend = ngfx::PipelineDesc { blend: ngfx::BLEND_ALPHA };
    g.bake = module(embed_file("../../build/ngfx/blobs/r3d_bake.blob"));
    g.shrink = module(embed_file("../../build/ngfx/blobs/r3d_shrink.blob"));
    g.blur = module(embed_file("../../build/ngfx/blobs/r3d_blur.blob"));
    g.copy = module(embed_file("../../build/ngfx/blobs/r3d_copy.blob"));
    own.mip = module(embed_file("../../build/ngfx/blobs/mip.blob"));
    own.down = module(embed_file("../../build/ngfx/blobs/down.blob"));
    aa_resources(own, g, aa);
    g.show = module(embed_file("../../build/ngfx/blobs/r3d_show.blob"), ngfx::PipelineDesc { blend: ngfx::BLEND_PREMULTIPLIED });
    g.side = 0;         // the plan and the frame map made by apply(), at its side and as the look's frame wants
    g.frame_rows = 0;
    g.photo = nx::render_target(render3d::PHOTO_SIZE, render3d::PHOTO_SIZE, ngfx::RGBA8);
    g.small = nx::render_target(render3d::PHOTO_SIZE, render3d::PHOTO_SIZE, ngfx::RGBA8);
    g.across = nx::render_target(render3d::PHOTO_SIZE, render3d::PHOTO_SIZE, ngfx::RGBA8);

    g.shadow_map = nx::texture2d(render3d::SHADOW_SIZE, render3d::SHADOW_SIZE, ngfx::DEPTH16, ngfx::DEPTH_TARGET | ngfx::SAMPLED);
    g.occ_map = nx::render_target(render3d::OCC_SIZE, render3d::OCC_SIZE, ngfx::R8);
    g.occ_n = 0;
    g.occ = module(embed_file("../../build/ngfx/blobs/r3d_occ.blob"));
    g.kept = module(embed_file("../../build/ngfx/blobs/r3d_kept.blob"), blend);
    g.linear = nx::sampler(ngfx::LINEAR, ngfx::CLAMP);
    own.point = nx::sampler(ngfx::NEAREST, ngfx::CLAMP);
    g.aniso = nx::sampler(ngfx::SamplerDesc { max_anisotropy: 8.0 });
    g.compare = nx::shadow_sampler();

    let depth = embed_file("../../build/ngfx/blobs/r3d_depth.blob");
    let marks = embed_file("../../build/ngfx/blobs/r3d_marks.blob");
    lit_pipelines(own, g, look);
    table_pipeline(own, g, look);
    g.shadow = nx::pipeline(depth, ngfx::PipelineDesc { depth_test: true, depth_write: true, depth_bias: 1.0,
                                                          depth_bias_slope: 1.5 });
    g.backdrop = module(embed_file("../../build/ngfx/blobs/r3d_backdrop.blob"), blend);
    g.catcher = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_catcher.blob"),
                               ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_ALPHA });
    g.glow = nx::pipeline(marks, ngfx::PipelineDesc { depth_test: true, blend: ngfx::BLEND_PREMULTIPLIED });
    g.pulse = nx::pipeline(embed_file("../../build/ngfx/blobs/r3d_pulse.blob"), ngfx::PipelineDesc { blend: ngfx::BLEND_ADD });
    g.depth_only = nx::pipeline(depth, ngfx::PipelineDesc { cull: ngfx::CULL_BACK, depth_test: true, depth_write: true });
    // The crown's and the icons' distances, once: a small pipeline made, drawn, and given back.
    g.crown_map = nx::render_target(render3d::CROWN_SIZE, render3d::CROWN_SIZE, ngfx::RGBA16F);
    let crown = module(embed_file("../../build/ngfx/blobs/r3d_crown.blob"));
    let icons = nx::texture2d(badges::ICON_CELL, badges::PIECE_ICONS * badges::ICON_CELL, ngfx::R8, ngfx::SAMPLED);
    let px = badges::piece_icons();
    nx::update_texture(icons, px[..]);
    var r = no_root();
    slot(r, 0, icons, g.linear);
    nx::begin_pass(g.crown_map, nx::Texture { 0 }, float4_0);
    nx::bind(crown);
    ngfx::draw(ngfx::root(r), 3);
    ngfx::end_pass();
    barrier_between_passes();
    ngfx::flush();
    nx::release(crown);
    nx::release(icons);
    g.wood_noise = nx::texture(ngfx::TextureDesc { kind: ngfx::TEXTURE_3D, format: ngfx::R8, usage: ngfx::SAMPLED,
                                                   width: render3d::WOOD_NOISE_W, height: render3d::WOOD_NOISE_H,
                                                   depth: render3d::WOOD_NOISE_D });
    let noise = render3d::wood_noise();
    nx::update_texture(g.wood_noise, noise[..]);
    g.frame = default<render3d::Frame>();
    g.frame.view_proj = mat_identity;
    g.frame.params.w = 8.0;
}

struct DownRoot { src: u32, pad0: u32, pad1: u32, pad2: u32 }

struct SmaaRoot { color: u32, edges: u32, weights: u32, area: u32, search: u32, linear: u32, point: u32, pad0: u32,
                  metrics: float4 }

// The pass in g.color antialiased into `target` as g.aa says: shrunk (AA_SSAA) or
// SMAA's three (shaders/smaa.slang); with AA_OFF the pass drew into it, and with AA_MSAA
// resolved into it.
fn antialias(own: Own&, g: Gpu&, target: nx::Texture, size: int2) {
    guard g.aa != AA_OFF && g.aa != AA_MSAA else { return; }
    let metrics = float4 { 1.0 / size.x, 1.0 / size.y, size.x, size.y };
    if g.aa == AA_SSAA {
        nx::begin_pass(target, nx::Texture { 0 }, float4_0);
        nx::bind(own.down);
        ngfx::draw(ngfx::root(DownRoot { src: nx::index(g.color), pad0: 0, pad1: 0, pad2: 0 }), 3);
        ngfx::end_pass();
    } else {
        let r = SmaaRoot { color: nx::index(g.color), edges: nx::index(g.edges), weights: nx::index(g.weights),
                           area: nx::index(g.area), search: nx::index(g.search), linear: nx::index(g.linear),
                           point: nx::index(own.point), pad0: 0, metrics: metrics };
        let steps = [g.smaa_edges, g.smaa_weights, g.smaa_blend];
        let into = [g.edges, g.weights, target];
        for p, i in steps {
            // The edges and the weights with the pass's depth (above), the edges clearing it.
            var pass = nx::PassDesc { color_value: float4_0, clear_depth: i == 0 };
            pass.color[0] = into[i];
            if i < 2 { pass.depth = g.depth; }
            nx::begin_pass(pass);
            nx::bind(p);
            ngfx::draw(ngfx::root(r), 3);
            ngfx::end_pass();
            if i < 2 { barrier_between_passes(); }
        }
    }
    barrier_between_passes();
}

// The lit modules' u: the draw's float4, then in the shell its windows (LIT_SHELL's Shell),
// and lit from the room's probes (lit_probes) their grid and the room's box (LIT_PROPS's
// PropsLight).
struct LitPropsBlock { draw: float4, shell: render3d::ShellBlock, props: render3d::PropsLightBlock }
fn lit_block(g: Gpu&, draw: float4, in_shell: bool) -> u64 {
    guard in_shell else { return blocks([draw]); }
    if lit_probes(g) {
        let b: LitPropsBlock[1] = [LitPropsBlock { draw, render3d::shell_block(g), render3d::props_light_block(g) }];
        return ngfx::frame_data(bytes_of(b));
    }
    let b = render3d::shell_block(g);
    return blocks([draw, b.axes, b.tile, b.shell, b.shell_mids, b.shell_niche, b.shell_glass, b.shell_sun, b.window_view, b.shell_case]);
}
// Whether the board's pass draws with r3d_hdr_lit_props (make_hdr), and the shell's and the
// probes' textures for it.
fn lit_probes(g: Gpu&) -> bool { g.hdr && g.hdr_pipes.board_probes }
fn lit_shell_slots(r: Root&, g: Gpu&) {
    slot(r, 8, render3d::lace_or_stand_in(g), g.linear);
    if lit_probes(g) {
        slot(r, 9, render3d::props_probes_or_stand_in(g), g.linear);
        slot(r, 10, g.wood_noise, g.aniso);
    } else {
        slot(r, 9, g.wood_noise, g.aniso);
    }
}

// The table's u: its block, then in the room its shell's windows (TABLE_SHELL's Shell), and
// with the props' light the probes' grid (TABLE_SHELL's PropsLight).
struct TableShellBlock { table: render3d::TableBlock, shell: render3d::ShellBlock }
struct TablePropsBlock { table: render3d::TableBlock, shell: render3d::ShellBlock, props: render3d::PropsLightBlock }
fn table_u(g: Gpu&, table: render3d::TableBlock, in_room: bool, props: bool) -> u64 {
    if in_room && props {
        let tb: TablePropsBlock[1] = [TablePropsBlock { table, render3d::shell_block(g), render3d::props_light_block(g) }];
        return ngfx::frame_data(bytes_of(tb));
    }
    if in_room {
        let tb: TableShellBlock[1] = [TableShellBlock { table, render3d::shell_block(g) }];
        return ngfx::frame_data(bytes_of(tb));
    }
    let tb: render3d::TableBlock[1] = [table];
    return ngfx::frame_data(bytes_of(tb));
}

// The lit module's root (r3d_lit.slang's header): the frame, the instances, the vertices,
// and its eight textures, nine with the wood's noise.
fn lit_root(own: Own&, g: Gpu&, f: u64, vb: nx::Buffer) -> Root {
    var r = no_root();
    r.frame = f;
    r.buf0 = nx::address(g.instances);
    r.verts = nx::address(vb);
    slot(r, 0, g.plan_albedo, g.aniso);
    slot(r, 1, g.plan_normal, g.aniso);
    slot(r, 2, g.frame_albedo, g.aniso);
    slot(r, 3, g.frame_normal, g.aniso);
    slot(r, 4, g.shadow_map, g.compare);
    slot(r, 5, g.occ_map, g.linear);
    slot(r, 6, g.crown_map, g.linear);
    slot(r, 7, render3d::tree_or_stand_in(g), g.linear);
    // The wood's noise comes after the textures each module declares before LIT_FRAG's:
    // LIT_HEAD's here, LIT_SHELL's and LIT_PROPS's in lit_shell_slots.
    slot(r, 8, g.wood_noise, g.aniso);
    return r;
}

// The board and the opaque pieces' depth at 1x into g.kept_depth, as the pass above drew
// them (the fading pieces write none there either): only the vertices and a 16-bit
// target, no shading.
fn draw_depth(own: Own&, g: Gpu&) {
    if g.kept_depth.id == 0 { g.kept_depth = depth_target(g.size); }
    nx::begin_pass(nx::PassDesc { depth: g.kept_depth });
    nx::bind(g.depth_only);
    draw_meshes(own, g, frame_addr(own, g), 0.0);
    ngfx::end_pass();
    barrier_between_passes();
}

// The pulsing marks (shaders::MARKS_FRAG with PULSE) over the open pass's target of
// `size`, where show() laid the kept image: drawn with it (draw() with keep_depth) into
// its rect `to` (as show()'s, the whole image), as opaque as `alpha`. `pulse` their
// phases (view3d::Scene.pulse), `next` how lit a capture's next stops are (Scene.next),
// `cursor` the keys' cursor's square in the world's grid, or -1 (Scene.cursor).
// The field's marks are the ones place() gave the image.
fn marks_over(own: Own&, g: Gpu&, pulse: float4, next: f32, cursor: f32, to: float4, alpha: f32, size: int2) {
    guard g.kept_depth.id != 0 && to.z > 0.0 else { return; }
    // The image's clip space moved and scaled into `to`, depth left as it was.
    let k = to.z / g.size.x;
    let sx = 2.0 * to.x / size.x + k * g.size.x / size.x - 1.0;
    let sy = 1.0 - 2.0 * to.y / size.y - k * g.size.y / size.y;
    let kx = k * g.size.x / size.x;
    let ky = k * g.size.y / size.y;
    let place = Mat { c0: float4 { kx, 0.0, 0.0, 0.0 }, c1: float4 { 0.0, ky, 0.0, 0.0 },
                      c2: float4 { 0.0, 0.0, 1.0, 0.0 }, c3: float4 { sx, sy, 0.0, 1.0 } };
    let keep = g.frame.view_proj;
    g.frame.view_proj = render3d::mul(place, keep);
    let f = frame_addr(own, g);
    g.frame.view_proj = keep;
    nx::bind(g.pulse);
    var r = no_root();
    r.frame = f;
    // r3d_pulse.slang's header: Draw, then Pulse.
    r.u = blocks([float4 { 2.0, g.n, 0.0, 0.0 }, pulse, float4 { to.x, to.y, 1.0 / k, alpha },
                 float4 { next, cursor, 0.0, 0.0 }]);
    r.buf0 = nx::address(g.marks);
    r.buf1 = nx::address(g.glows);
    slot(r, 0, g.kept_depth, g.linear);
    ngfx::draw(ngfx::root(r), 6);
}

// The opaque pieces as instances, then the board, front to back: the field under the
// pieces fails the depth test before it is shaded. From the light when `light` is 1.
fn draw_meshes(own: Own&, g: Gpu&, f: u64, light: f32, in_shell: bool = false) {
    if g.solid > 0 {
        var r = lit_root(own, g, f, g.piece_vb);
        r.u = lit_block(g, float4 { 1.0, light, 1.0, 0.0 }, in_shell);
        if in_shell { lit_shell_slots(r, g); }
        nx::draw_indexed_instanced(ngfx::root(r), g.piece_ib, 4, g.piece_count, g.solid);
    }
    var r = lit_root(own, g, f, g.board_vb);
    r.u = lit_block(g, float4 { 0.0, light, 1.0, 0.0 }, in_shell);
    if in_shell { lit_shell_slots(r, g); }
    nx::draw_indexed(ngfx::root(r), g.board_ib, 4, g.board_count);
}

// The blurred photograph, graded, or the plain fade dimmed as the flat game dims what is
// behind it (draw::frame's 0.8), at opacity `alpha` over the open pass's target; `f` the
// frame's block, its screen the target's size.
fn draw_backdrop(own: Own&, g: Gpu&, f: u64, alpha: f32) {
    nx::bind(g.backdrop);
    var r = no_root();
    r.frame = f;
    let dim: f32 = if g.plain { render3d::PLAIN_DIM } else { 0.0 };
    r.u = blocks([float4 { alpha, dim, 0.0, 0.0 }, g.fade[0], g.fade[1], g.fade[2]]);
    slot(r, 0, g.photo, g.linear);
    ngfx::draw(ngfx::root(r), 3);
}

// The backdrop draw() leaves out without one, over the open pass's target of `size`
// (gfx's screen) at opacity `alpha`: under show()'s image, or fading in over the app's
// own photograph in a transition.
fn backdrop(own: Own&, g: Gpu&, alpha: f32, size: int2) {
    g.frame.screen = float4 { size.x, size.y, g.frame.screen.z, 0.0 };
    guard render3d::kept_current(g, size) else {
        draw_backdrop(own, g, frame_addr(own, g), alpha);
        return;
    }
    nx::bind(g.kept);
    var r = no_root();
    r.u = blocks([float4 { alpha, 0.0, 0.0, 0.0 }]);
    slot(r, 0, g.kept_backdrop, g.linear);
    ngfx::draw(ngfx::root(r), 3);
}

// Draws the kept image (draw() into g.image with its backdrop) over the open pass's
// target as it is: the prototype, under its tuning panel.
fn copy(own: Own&, g: Gpu&) {
    nx::bind(g.copy);
    var r = no_root();
    slot(r, 0, g.image, g.linear);
    ngfx::draw(ngfx::root(r), 3);
}

// Draws the kept image (draw() into g.image without the backdrop) over the open pass's
// target of `size`: its rect `from` into the rect `to`, both x, y, width, height in
// pixels, at opacity `alpha`, `grey` of the way to grey and dimmer (shaders::SHOW_FRAG).
// The same rect is the image as drawn, texel for texel.
fn show(own: Own&, g: Gpu&, from: float4, to: float4, alpha: f32, size: int2, grey: f32 = 0.0) {
    nx::bind(g.show);
    var r = no_root();
    r.u = blocks([from, to, float4 { size.x, size.y, alpha, grey }]);
    slot(r, 0, g.image, g.linear);
    ngfx::draw(ngfx::root(r), 6);
}

fn warm(own: Own&, g: Gpu&, k: i64) {
    if k == 0 {
        // The pass's pipelines for its targets (4× with AA_MSAA), the depth-only ones for
        // a kept depth's 1x.
        g.warm_color = pass_target(own, g, 4, 4, ngfx::RGBA8, ngfx::COLOR_TARGET);
        g.warm_depth = pass_target(own, g, 4, 4, ngfx::DEPTH16, ngfx::DEPTH_TARGET);
        own.warm_kept = depth_target(int2 { 4, 4 });
    }
    var pass = nx::PassDesc {};
    if k < 4 || k == render3d::WARM_STEPS - 1 {
        pass.color[0] = g.warm_color;
        pass.depth = g.warm_depth;
        // The backdrop is drawn in the pass too, and at 1x into the screen (below).
        if k == 0 && g.aa == AA_MSAA { nx::prepare(g.backdrop, pass); }
    } else if k == 4 || k == 5 {
        pass.depth = own.warm_kept;
    } else if k == 9 {
        pass.color[0] = g.occ_map;
    } else {
        pass.color[0] = nx::screen();
    }
    let p = [g.lit, g.fading, g.catcher, g.glow, g.shadow, g.depth_only, g.backdrop, g.show, g.pulse, g.occ,
             g.kept, g.table_lit][k];
    // The table's only with a table: turning one on warms them again (draw3d).
    if k != render3d::WARM_STEPS - 1 || g.table { nx::prepare(p, pass); }
    if k == render3d::WARM_STEPS - 1 && g.aa != AA_MSAA {
        // The antialiasing's pipelines, for the RGBA8 targets they draw into, and SMAA's
        // edges for RG8 (none after a multisampled pass, and the warm targets are 4× then).
        var into = nx::PassDesc {};
        into.color[0] = g.warm_color;
        let post = [own.down, g.smaa_blend];
        for q in post { if q.id != 0 { nx::prepare(q, into); } }
        // SMAA's weights test the depth its edges wrote (antialias).
        into.depth = g.warm_depth;
        if g.smaa_weights.id != 0 { nx::prepare(g.smaa_weights, into); }
        if g.smaa_edges.id != 0 {
            let rg = nx::render_target(4, 4, ngfx::RG8);
            into.color[0] = rg;
            nx::prepare(g.smaa_edges, into);
            nx::release(rg);
        }
    }
    if k == render3d::WARM_STEPS - 1 {
        nx::release(g.warm_color);
        nx::release(g.warm_depth);
        nx::release(own.warm_kept);
        g.warm_color = nx::Texture { 0 };
        g.warm_depth = nx::Texture { 0 };
        own.warm_kept = nx::Texture { 0 };
    }
}

// Everything setup() and the frames made given back (the app's board back to flat): the
// targets, surfaces, buffers, samplers, and pipelines. g is set up again from scratch.
fn release(own: Own&, g: Gpu&) {
    ngfx::flush();
    let textures = [g.plan_albedo, g.plan_normal, g.frame_albedo, g.frame_normal, g.table_albedo, g.table_normal, g.table_wear, g.table_wear_n, g.photo, g.shadow_map, g.occ_map,
                    g.crown_map, g.wood_noise, g.tree_map, g.color, g.depth, g.image, g.kept_backdrop, g.kept_depth, g.small, g.across,
                    g.warm_color, g.warm_depth, own.warm_kept, g.edges, g.weights, g.area, g.search, g.floor_albedo,
                    g.floor_normal, g.floor_noise, g.scratch_tile, g.wall_albedo, g.wall_normal, g.case_albedo, g.case_normal, g.paper_mask, g.plaster_tone, g.lace_mask,
                    g.outside_band, g.outside_oak, g.light_volume, g.props_probes, g.outside_map, g.bloom_a, g.bloom_b, g.book_atlas, g.rug_map, g.tapestry_map, g.carving_map, g.stove_relief, g.corner_map, g.table_map, g.shell_map,
                    g.pre_place, g.pre_facing, g.pre_depth, g.ssao_raw, g.ssao_map, g.planar_color, g.planar_depth,
                    g.planar_map, g.scene_image, g.sun_vis];
    for t in textures { if t.id != 0 { nx::release(t); } }
    let buffers = [g.board_vb, g.board_ib, g.piece_vb, g.piece_ib, g.table_vb, g.table_ib, g.instances, g.squares, g.marks,
                   g.glows, g.mote_seeds, g.room_vb, g.room_ib, g.window_vb, g.window_ib, g.outside_vb, g.outside_ib, g.haze_panes, g.props_open];
    for b in buffers { if b.id != 0 { nx::release(b); } }
    let samplers = [g.linear, own.point, g.aniso, g.compare, g.planar_sampler];
    for s in samplers { if s.id != 0 { nx::release(s); } }
    let pipelines = [g.lit, g.fading, g.shadow, g.backdrop, g.catcher, g.glow, g.pulse, g.depth_only, g.copy, g.show,
                     g.occ, g.kept, g.bake, g.bake_slab, g.bake_table, g.bake_case, g.shrink, g.blur, own.mip, own.down, g.smaa_edges, g.smaa_weights,
                     g.smaa_blend, g.table_lit, g.table_room, g.motes, g.room_floor, g.room_walls, g.room_metals, g.room_stove, g.bake_room, g.room_glass, g.room_case_glass, g.room_lace, g.outside, g.bloom_pick,
                     g.bloom_blur, g.bloom_add, g.pre_room, g.pre_table, g.pre_lit, g.ssao, g.ssao_blur, g.gtao, g.room_planar, g.planar_walls,
                     g.planar_metals, g.planar_stove, g.planar_glass, g.planar_lace, g.planar_table, g.planar_resolve, g.planar_show, g.planar_mip,
                     g.upscale, g.upscale_cubic];
    for p in pipelines { if p.id != 0 { nx::release(p); } }
    release_hdr(own, g);
    for p in [g.depth_room, g.depth_table, g.depth_lace, g.depth_show, g.lit_shell, g.fading_shell, g.shell_shadow] { if p.id != 0 { nx::release(p); } }
    for t in [g.hdr_image, g.scene_depth, g.tree.bark_height, g.tree.bark_cavity, g.tree.bark_detail, g.tree.leaf_shape, g.tree.leaf_marks, g.tree.oak_leaf_shape, g.tree.oak_leaf_marks, g.tree.card] { if t.id != 0 { nx::release(t); } }
    for t in g.glow_levels { if t.id != 0 { nx::release(t); } }
    for t in g.adapt_levels { if t.id != 0 { nx::release(t); } }
    for b in [g.tree.wood_vb, g.tree.wood_ib, g.tree.leaves, g.oak.wood_vb, g.oak.wood_ib, g.oak.leaves] { if b.id != 0 { nx::release(b); } }
    for b in g.tree.leaf_sector { if b.id != 0 { nx::release(b); } }
    for b in g.near_ground.grass_buf { if b.id != 0 { nx::release(b); } }
    for b in g.near_ground.leaf_buf { if b.id != 0 { nx::release(b); } }
    for p in [g.tree.tube, g.tree.ribbon, g.tree.hdr_tube, g.tree.hdr_ribbon, g.tree.leaf, g.tree.hdr_leaf, g.tree.card_tube,
              g.tree.card_ribbon, g.tree.card_leaf, g.tree.card_draw, g.tree.hdr_card_draw] {
        if p.id != 0 { nx::release(p); }
    }
    own = default<Own>();
    g = default<Gpu>();
}
