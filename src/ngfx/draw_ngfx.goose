// Recording the board's draws (draw.goose) through goose-ngfx, beside gfx's
// src/gfx/draw_gpu.goose in the build that holds both (draughts_ngfx.goose): its shaders, written from that file's GLSL
// (scripts/ngfx_2d_shaders.py) and built ahead, and the pieces copied into each frame's
// memory, which their draw pulls them from.
namespace draw_ngfx;
import std;
import vec;
import ngfx;

import board from "../board";
import badges from "../badges";

// The board's and the pieces' roots, as their shaders' headers lay them out.
struct BoardRoot { photo: u32, sharp: u32, smp: u32, unused: u32, theme: theme::Theme, u: draw::BoardUniforms }
struct PieceRoot { pieces: u64, icons: u32, smp: u32, view: draw::View, theme: theme::Theme, time: float4, hole: float4 }

struct Gpu {
    board_pipeline: nx::Pipeline,
    piece_pipeline: nx::Pipeline,
    pieces:         u64,             // this frame's pieces, and those over the UI, in its memory
    overlay:        u64,
    icons:          nx::Texture,     // the pieces' icons (badges::piece_icons)
    sampler:        nx::Sampler,
}

fn init(g: Gpu&) {
    g = Gpu { board_pipeline: nx::pipeline(embed_file("../../build/ngfx/blobs/board.blob")),
                 piece_pipeline: nx::pipeline(embed_file("../../build/ngfx/blobs/pieces.blob"),
                                                ngfx::PipelineDesc { blend: ngfx::BLEND_PREMULTIPLIED }),
                 pieces: 0, overlay: 0,
                 icons: nx::texture2d(badges::ICON_CELL, badges::PIECE_ICONS * badges::ICON_CELL, ngfx::R8, ngfx::SAMPLED),
                 sampler: nx::sampler(ngfx::LINEAR, ngfx::CLAMP) };
    let px = badges::piece_icons();
    nx::update_texture(g.icons, px[..]);
}

// Nothing: the pieces go into each frame's memory.
fn buffers(g: Gpu&, all: const board::Piece[:], ui_pieces: const board::Piece[:]) {}

// The first n of `all` into this frame's memory, the board's or those over the UI.
fn upload(g: Gpu&, all: const board::Piece[:], n: i64) {
    if n > 0 { g.pieces = ngfx::frame_data(bytes_of(all[..n])); }
}
fn upload_over(g: Gpu&, all: const board::Piece[:], n: i64) { g.overlay = ngfx::frame_data(bytes_of(all[..n])); }

fn board(g: Gpu&, sc: scene::Scene&, t: theme::Theme, u: draw::BoardUniforms) {
    nx::bind(g.board_pipeline);
    ngfx::draw(ngfx::root(BoardRoot { photo: nx::index(sc.photo), sharp: nx::index(sc.sharp),
                                      smp: nx::index(sc.sampler), unused: 0, theme: t, u: u }), 3);
}

fn men(g: Gpu&, over_ui: bool, t: theme::Theme, view: draw::View, time: float4, hole: float4, n: i64) {
    guard n > 0 else { return; }
    nx::bind(g.piece_pipeline);
    ngfx::draw_instanced(ngfx::root(PieceRoot { pieces: if over_ui { g.overlay } else { g.pieces }, icons: nx::index(g.icons),
                                                smp: nx::index(g.sampler),
                                                view: view, theme: t, time: time, hole: hole }), 6, n);
}
