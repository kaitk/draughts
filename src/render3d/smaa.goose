// SMAA 1x over the 3D board's pass drawn at 1x (--aa smaa): edges from luma, blending
// weights from SMAA's area and search tables, then the neighbourhood blend, each a
// full-screen triangle. The shader is SMAA's own (smaa.glsl, from tools/smaa_glsl.py).
// Gamma-space colors blend as they are, as the MSAA resolve of the same target does.
//
// One linear sampler for every texture: SMAA's point samples fall on texel centres,
// where linear reads the same.
namespace smaa;

// SMAA_RT_METRICS: 1 / width, 1 / height, width, height; a uniform of each stage. Each
// stage takes only its own half of SMAA's functions.
let VS_METRICS = """
    #define SMAA_INCLUDE_PS 0
    layout(set = 1, binding = 0) uniform Metrics { vec4 metrics; };
    """;
// Mali's driver crashes compiling a sampler passed as a function's argument, so the
// textures are globals under the names SMAA's bodies use, declared before smaa.glsl, and
// smaa.glsl's sampler parameters are unused ints (tools/smaa_glsl.py).
// Each stage compiles all of SMAA's pixel functions, so the names a pass doesn't bind
// stand for one it does: only functions the pass never calls read them.
let EDGES_TEX = """
    layout(set = 2, binding = 0) uniform sampler2D colorTex;
    #define edgesTex colorTex
    #define areaTex colorTex
    #define searchTex colorTex
    #define blendTex colorTex
    """;
let WEIGHTS_TEX = """
    layout(set = 2, binding = 0) uniform sampler2D edgesTex;
    layout(set = 2, binding = 1) uniform sampler2D areaTex;
    layout(set = 2, binding = 2) uniform sampler2D searchTex;
    #define colorTex edgesTex
    #define blendTex edgesTex
    """;
let BLEND_TEX = """
    layout(set = 2, binding = 0) uniform sampler2D colorTex;
    layout(set = 2, binding = 1) uniform sampler2D blendTex;
    #define edgesTex colorTex
    #define areaTex colorTex
    #define searchTex colorTex
    """;
// Predication, depth edges, and the temporal resolve, which the board doesn't use; after
// each pass's own part.
let UNUSED_TEX = """
    #define predicationTex colorTex
    #define depthTex colorTex
    #define currentColorTex colorTex
    #define previousColorTex colorTex
    """;
let FS_METRICS = """
    #define SMAA_INCLUDE_VS 0
    layout(set = 3, binding = 0) uniform Metrics { vec4 metrics; };
    """;

let DEFS = """
    #define SMAA_CUSTOM_SL 1
    #define SMAA_PRESET_HIGH 1
    #define SMAA_RT_METRICS metrics
    #define SMAATexture2D(tex) sampler2D tex
    #define SMAATexturePass2D(tex) 0
    #define SMAASampleLevelZero(tex, coord) textureLod(tex, coord, 0.0)
    #define SMAASampleLevelZeroPoint(tex, coord) textureLod(tex, coord, 0.0)
    #define SMAASampleLevelZeroOffset(tex, coord, offset) textureLod(tex, coord + vec2(offset) * SMAA_RT_METRICS.xy, 0.0)
    #define SMAASample(tex, coord) texture(tex, coord)
    #define SMAASamplePoint(tex, coord) texture(tex, coord)
    #define SMAASampleOffset(tex, coord, offset) texture(tex, coord + vec2(offset) * SMAA_RT_METRICS.xy)
    #define SMAA_FLATTEN
    #define SMAA_BRANCH
    #define lerp(a, b, t) mix(a, b, t)
    #define saturate(a) clamp(a, 0.0, 1.0)
    #define mad(a, b, c) (a * b + c)
    #define float2 vec2
    #define float3 vec3
    #define float4 vec4
    #define int2 ivec2
    #define int3 ivec3
    #define int4 ivec4
    #define bool2 bvec2
    #define bool3 bvec3
    #define bool4 bvec4
    #include "smaa.glsl"
    """;

// A full-screen triangle; uv 0..2 from the top left, down and right, as SMAA's offsets
// and tables take texture coordinates. (shaders::FULL_VERT's uv runs up from the bottom,
// which its copies and blurs don't see.)
let CORNER = """
    vec2 corner() {
        vec2 p = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
        gl_Position = vec4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0);
        return p;
    }
    """;

let EDGES_VERT = """
    layout(location = 0) out vec2 v_uv;
    layout(location = 1) out vec4 v_o0;
    layout(location = 2) out vec4 v_o1;
    layout(location = 3) out vec4 v_o2;
    void main() {
        v_uv = corner();
        vec4 offset[3];
        SMAAEdgeDetectionVS(v_uv, offset);
        v_o0 = offset[0];
        v_o1 = offset[1];
        v_o2 = offset[2];
    }
    """;
let EDGES_FRAG = """
    layout(location = 0) in vec2 v_uv;
    layout(location = 1) in vec4 v_o0;
    layout(location = 2) in vec4 v_o1;
    layout(location = 3) in vec4 v_o2;
    layout(location = 0) out vec4 result;
    void main() {
        // Color edge detection with a dark-end adaptive threshold so dark-on-dark geometric
        // silhouettes (e.g. shadow under the window sill bullnose against dark oak wainscot)
        // are smoothed without lowering the midtone/bright threshold on interior textures.
        vec3 c = SMAASamplePoint(colorTex, v_uv).rgb;
        vec3 c_left = SMAASamplePoint(colorTex, v_o0.xy).rgb;
        vec3 c_top = SMAASamplePoint(colorTex, v_o0.zw).rgb;
        vec3 lw = vec3(0.2126, 0.7152, 0.0722);
        float lc = dot(c, lw);
        vec2 thr = mix(vec2(0.042), vec2(SMAA_THRESHOLD),
                       smoothstep(vec2(0.04), vec2(0.22), vec2(max(lc, dot(c_left, lw)), max(lc, dot(c_top, lw)))));
        vec3 t = abs(c - c_left);
        vec4 delta;
        delta.x = max(max(t.r, t.g), t.b);
        t = abs(c - c_top);
        delta.y = max(max(t.r, t.g), t.b);
        vec2 edges = step(thr, delta.xy);
        if (dot(edges, vec2(1.0, 1.0)) == 0.0) discard;
        t = abs(c - SMAASamplePoint(colorTex, v_o1.xy).rgb);
        delta.z = max(max(t.r, t.g), t.b);
        t = abs(c - SMAASamplePoint(colorTex, v_o1.zw).rgb);
        delta.w = max(max(t.r, t.g), t.b);
        vec2 max_delta = max(delta.xy, delta.zw);
        t = abs(c - SMAASamplePoint(colorTex, v_o2.xy).rgb);
        delta.z = max(max(t.r, t.g), t.b);
        t = abs(c - SMAASamplePoint(colorTex, v_o2.zw).rgb);
        delta.w = max(max(t.r, t.g), t.b);
        max_delta = max(max_delta, delta.zw);
        float final_delta = max(max_delta.x, max_delta.y);
        edges *= step(final_delta, SMAA_LOCAL_CONTRAST_ADAPTATION_FACTOR * delta.xy);
        result = vec4(edges, 0.0, 0.0);
    }
    """;

let WEIGHTS_VERT = """
    layout(location = 0) out vec2 v_uv;
    layout(location = 1) out vec2 v_pix;
    layout(location = 2) out vec4 v_o0;
    layout(location = 3) out vec4 v_o1;
    layout(location = 4) out vec4 v_o2;
    void main() {
        v_uv = corner();
        vec4 offset[3];
        vec2 pix;
        SMAABlendingWeightCalculationVS(v_uv, pix, offset);
        v_pix = pix;
        v_o0 = offset[0];
        v_o1 = offset[1];
        v_o2 = offset[2];
    }
    """;
let WEIGHTS_FRAG = """
    layout(location = 0) in vec2 v_uv;
    layout(location = 1) in vec2 v_pix;
    layout(location = 2) in vec4 v_o0;
    layout(location = 3) in vec4 v_o1;
    layout(location = 4) in vec4 v_o2;
    layout(location = 0) out vec4 result;
    void main() {
        vec4 offset[3] = vec4[3](v_o0, v_o1, v_o2);
        result = SMAABlendingWeightCalculationPS(v_uv, v_pix, offset, 0, 0, 0, vec4(0.0));
    }
    """;

let BLEND_VERT = """
    layout(location = 0) out vec2 v_uv;
    layout(location = 1) out vec4 v_offset;
    void main() {
        v_uv = corner();
        vec4 offset;
        SMAANeighborhoodBlendingVS(v_uv, offset);
        v_offset = offset;
    }
    """;
let BLEND_FRAG = """
    layout(location = 0) in vec2 v_uv;
    layout(location = 1) in vec4 v_offset;
    layout(location = 0) out vec4 result;
    void main() {
        result = SMAANeighborhoodBlendingPS(v_uv, v_offset, 0, 0);
    }
    """;
