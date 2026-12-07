// The woods' finishes under --light physical (render3d::Wood), shared by the light tuner's
// --woods and tools/blender_export.goose, which bakes the floor's maps with them.
namespace room_woods;
import std;
import vec;
import math;

// The docx's finishes (manor_wood_materials_cycles.docx; tools/blender/woods/ours.json), by wood:
// the stain's three colours (sRGB), the base's roughness from x to y over its map's, the coat's
// weight z and roughness w. The panelling stained oak under a satin varnish, the floor waxed oak,
// the table and chairs French-polished mahogany. The floor's stain three quarters of the docx's in
// linear light (task 122: the sun patches nearer the autumn reference's orange) and its wax matt,
// half a coat at 0.5, as the concepts' floor (2026-11-27, task 130; a full coat at 0.08 before).
let WOOD_STAINS: float3[9] = [float3 { 0x43, 0x27, 0x19 }, float3 { 0x69, 0x43, 0x2B }, float3 { 0x90, 0x60, 0x3D },
                              float3 { 0x45, 0x2D, 0x1A }, float3 { 0x6A, 0x47, 0x2D }, float3 { 0x90, 0x65, 0x3C },
                              float3 { 0x35, 0x1C, 0x13 }, float3 { 0x58, 0x30, 0x20 }, float3 { 0x87, 0x50, 0x34 }];
let WOOD_FINISHES: float4[3] = [float4 { 0.4, 0.52, 0.35, 0.33 }, float4 { 0.36, 0.48, 0.5, 0.5 }, float4 { 0.28, 0.4, 0.78, 0.2 }];
// Our maps' luminance at their 5th and 95th percentiles (linear), as scene.py's map_percentiles
// read blender_export's wall_albedo.png, floor_albedo.png (the floor as laid, unstained: the
// export before 2026-12-07) and table_albedo.png.
var OUR_RANGES: float2[3] = [float2 { 0.01811, 0.07711 }, float2 { 0.02882, 0.07343 }, float2 { 0.01716, 0.12983 }];

// Our floor's joints (--floor-joint): x the planks' edges rounded over this many millimetres,
// y the rounding's slope at the joint, z how dark the joint is (1 as before). 2 mm at 0.19, no dark
// line: the user's, tuned in the tuner (2026-11-27, task 130); 0, 0, 1 the joints as before.
var FLOOR_JOINT = float4 { 2.0, 0.19, 0.0, 0.0 };
// The grain's share in our floor's wax film, the normal its reflection is seen along
// (--floor-film-grain): none (the user, 2026-11-27, task 130; 0.25 before, and still without the
// wood's finish).
var FLOOR_FILM_GRAIN: f32 = 0.0;
// The planks' cup and tilt under --light physical (render3d::floor_shape): no cup and a tilt of
// 0.02 (the user, 2026-11-27, task 130; 0.03 and 0.03 before).
let PHYSICAL_FLOOR_SHAPE = float2 { 0.0, 0.02 };

fn linear_of(c: f32) -> f32 {
    let v = c / 255.0;
    return if v <= 0.04045 { v / 12.92 } else { pow((v + 0.055) / 1.055, 2.4 as f32) };
}

// Wood k's finish (render3d's WOOD_OAK, WOOD_FLOOR, WOOD_TABLE) the way `way` says, its picture's
// luminance `range` and side `tile` where it is read (way 2).
fn finish(k: i64, way: i64, range: float2, tile: f32) -> render3d::Wood {
    guard way > 0 else { return default<render3d::Wood>(); }
    let a = WOOD_STAINS[3 * k];
    let b = WOOD_STAINS[3 * k + 1];
    let c = WOOD_STAINS[3 * k + 2];
    return render3d::Wood { float4 { linear_of(a.x), linear_of(a.y), linear_of(a.z), range.x },
                            float4 { linear_of(b.x), linear_of(b.y), linear_of(b.z), range.y },
                            float4 { linear_of(c.x), linear_of(c.y), linear_of(c.z), way as f32 }, WOOD_FINISHES[k],
                            if k == render3d::WOOD_FLOOR && way == render3d::WOOD_STAINED {
                                float4 { FLOOR_FILM_GRAIN, FLOOR_JOINT.x * surfaces::METRE / 1000.0, FLOOR_JOINT.y, FLOOR_JOINT.z }
                            } else { float4 { tile, 0.0, 0.0, 0.0 } } };
}
