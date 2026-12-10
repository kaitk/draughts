// Recording the UI's quads (widgets.goose) through gfx; on goose-ngfx, widgets_ngfx.
namespace widgets_gpu;
import std;
import vec;
import gfx;

import gui from "../gui";

// The kept layer (prepare()) laid over the screen texel for texel: premultiplied, as the
// quads drew it.
let COMPOSE_FRAG = """
    layout(location = 0) out vec4 result;
    layout(set = 2, binding = 0) uniform sampler2D layer;
    void main() { result = texelFetch(layer, ivec2(gl_FragCoord.xy), 0); }
    """;

let VERT = """
    layout(std430, set = 0, binding = 0) readonly buffer Quads { vec4 q[]; };
    layout(set = 1, binding = 0) uniform View { vec4 screen; vec4 hole; vec4 clip; vec4 page_clip; };
    layout(set = 1, binding = 1) uniform Run { vec4 run; };   // x: the run's first quad
    layout(location = 0) out vec2 v_px;
    layout(location = 1) flat out vec4 v_rect;
    layout(location = 2) flat out vec4 v_color;
    layout(location = 3) flat out vec4 v_look;
    layout(location = 4) flat out vec4 v_extra;
    void main() {
        int i = (int(run.x) + gl_InstanceIndex) * 4;
        vec4 rect = q[i];
        vec4 look = q[i + 2];
        vec4 extra = q[i + 3];
        // Room round the rect for each kind's shadow or glow, and a pixel more for the
        // edge's antialiasing.
        int kind = int(look.x);
        float u = extra.x;
        // left, top, right, bottom; a glyph is drawn exactly over its rect, a texel to a pixel.
        vec4 m = kind == 0 ? vec4(18.0, 6.0, 18.0, 30.0) * u + 1.0
               : kind == 1 ? vec4(6.0, 0.0, 6.0, 12.0) * u + 1.0
               : vec4(kind == 8 ? 28.0 : kind == 9 ? 12.0 : kind == 4 ? 0.0 : 1.0) * u;
        vec2 px = mix(rect.xy - m.xy, rect.xy + rect.zw + m.zw, CORNERS[gl_VertexIndex]);
        gl_Position = vec4(px.x / screen.x * 2.0 - 1.0, 1.0 - px.y / screen.y * 2.0, 0.0, 1.0);
        v_px = px;
        v_rect = rect;
        v_color = q[i + 1];
        v_look = look;
        v_extra = extra;
    }
    """;

// FRAG is built three times, each kind in one of them, so no pixel pays for another's
// registers. draw_quads() draws the quads in runs of one pipeline, in their order:
// gui::ICON's in the second, gui::FACE's in the third, the rest in the first.
let BASE = "#define UI_BASE\n";
let ICONS = "#define UI_ICONS\n";
let FACES = "#define UI_FACES\n";
let FRAG = """
    layout(location = 0) in vec2 v_px;
    layout(location = 1) flat in vec4 v_rect;
    layout(location = 2) flat in vec4 v_color;
    layout(location = 3) flat in vec4 v_look;
    layout(location = 4) flat in vec4 v_extra;
    layout(location = 0) out vec4 result;
    layout(set = 2, binding = 0) uniform sampler2D glass_copy;
    layout(set = 2, binding = 1) uniform sampler2D atlas;
    layout(set = 2, binding = 2) uniform sampler2D thumbs;   // the seasons and the board pictures, stacked (scene::thumbs)
    layout(set = 2, binding = 3) uniform sampler2D badges;   // the animals' distances, stacked
    layout(set = 3, binding = 1) uniform View { vec4 screen; vec4 hole; vec4 clip; vec4 page_clip; };
    float cover(float d) { return clamp(0.5 - d, 0.0, 1.0); }
    // A CSS box-shadow under a rounded rect: offset y, blur, spread, all in pixels.
    float shadow(vec2 p, vec2 c, vec2 h, float r, float y, float blur, float spread) {
        float d = box(p, c + vec2(0.0, y), h + spread, max(r + spread, 0.0));
        return 1.0 - smoothstep(-blur, blur, d);
    }
    // A CSS `inset 0 2px 0 -1px` highlight: a band along the top edge, thinning down the
    // sides.
    float top_line(vec2 p, vec2 c, vec2 h, float r, float u) {
        return cover(box(p, c, h, r)) * (1.0 - cover(box(p, c + vec2(0.0, 2.0 * u), h - u, max(r - u, 0.0))));
    }
    // Distances to an icon's strokes, on Lucide's 24-unit grid.
    float seg(vec2 p, vec2 a, vec2 b) {
        vec2 pa = p - a, ba = b - a;
        return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
    }
    // An arc of radius r round c from angle a0 through `sweep` radians, angles as atan
    // gives them with y down.
    float arc(vec2 p, vec2 c, float r, float a0, float sweep) {
        vec2 d = p - c;
        float t = mod(atan(d.y, d.x) - a0, 6.2831853);
        if (t <= sweep) return abs(length(d) - r);
        vec2 e0 = c + r * vec2(cos(a0), sin(a0));
        vec2 e1 = c + r * vec2(cos(a0 + sweep), sin(a0 + sweep));
        return min(length(p - e0), length(p - e1));
    }
    // A draughts piece's 12 by 5 ellipse round the origin, signed (Quilez's estimate), and
    // a whole flat disc, its top round c and 3 high, for New game's icon.
    float ellipse(vec2 q) {
        vec2 r = vec2(6.0, 2.5);
        float k0 = length(q / r);
        return k0 * (k0 - 1.0) / max(length(q / (r * r)), 1e-4);
    }
    float disc(vec2 p, vec2 c) {
        vec2 q = p - c;
        float side = max(abs(q.x) - 6.0, abs(q.y - 1.5) - 1.5);
        return min(min(ellipse(q), ellipse(q - vec2(0.0, 3.0))), side);
    }
    // Eight rays from radius a to b round the origin: the four axes and the diagonals.
    float rays(vec2 q, float a, float b) {
        vec2 s = abs(q);
        float d = seg(vec2(max(s.x, s.y), min(s.x, s.y)), vec2(a, 0.0), vec2(b, 0.0));
        vec2 r = vec2(s.x + s.y, abs(s.x - s.y)) * 0.70710678;
        return min(d, seg(r, vec2(a, 0.0), vec2(b, 0.0)));
    }
    // The signed distance to Lucide's five-pointed star, negative inside.
    float star(vec2 p) {
        const vec2 v[10] = vec2[](vec2(12.0, 2.0), vec2(15.1, 8.3), vec2(22.0, 9.3), vec2(17.0, 14.1),
                                  vec2(18.2, 21.0), vec2(12.0, 17.8), vec2(5.8, 21.0), vec2(7.0, 14.1),
                                  vec2(2.0, 9.3), vec2(8.9, 8.3));
        float d = 1e9;
        float s = 1.0;
        for (int i = 0, j = 9; i < 10; j = i, i++) {
            vec2 e = v[j] - v[i];
            vec2 w = p - v[i];
            vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
            d = min(d, dot(b, b));
            bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
            if (all(c) || all(not(c))) s = -s;
        }
        return s * sqrt(d);
    }
    float icon(int k, vec2 p) {
        if (k == 1) {           // undo
            float d = min(seg(p, vec2(9.0, 14.0), vec2(4.0, 9.0)), seg(p, vec2(4.0, 9.0), vec2(9.0, 4.0)));
            d = min(d, seg(p, vec2(4.0, 9.0), vec2(14.5, 9.0)));
            d = min(d, arc(p, vec2(14.5, 14.5), 5.5, -1.5707963, 3.1415927));
            return min(d, seg(p, vec2(14.5, 20.0), vec2(11.0, 20.0)));
        }
        if (k == 2) {           // hint: a bulb
            float d = arc(p, vec2(12.0, 9.0), 7.0, 2.1816616, 5.0614548);
            d = min(d, min(seg(p, vec2(8.0, 14.7), vec2(9.0, 17.0)), seg(p, vec2(16.0, 14.7), vec2(15.0, 17.0))));
            d = min(d, seg(p, vec2(9.0, 17.0), vec2(15.0, 17.0)));
            d = min(d, seg(p, vec2(9.0, 18.0), vec2(15.0, 18.0)));
            return min(d, seg(p, vec2(10.0, 22.0), vec2(14.0, 22.0)));
        }
        if (k == 3) {           // restart
            float d = arc(p, vec2(12.0, 12.0), 9.0, 3.9828, 5.4420);
            d = min(d, seg(p, vec2(6.0, 5.3), vec2(3.0, 8.0)));
            return min(d, min(seg(p, vec2(3.0, 3.0), vec2(3.0, 8.0)), seg(p, vec2(3.0, 8.0), vec2(8.0, 8.0))));
        }
        if (k == 4) {           // back
            float d = seg(p, vec2(19.0, 12.0), vec2(5.0, 12.0));
            return min(d, min(seg(p, vec2(11.0, 18.0), vec2(5.0, 12.0)), seg(p, vec2(5.0, 12.0), vec2(11.0, 6.0))));
        }
        // Filled shapes give their signed distance plus half a stroke.
        if (k == 5) {           // move hints: four solid dots of radius 2.2
            vec2 q = vec2(p.x < 12.0 ? 7.0 : 17.0, p.y < 12.0 ? 7.0 : 17.0);
            return length(p - q) - 1.0;
        }
        if (k == 6) {           // next: an arrow right
            float d = seg(p, vec2(5.0, 12.0), vec2(19.0, 12.0));
            return min(d, min(seg(p, vec2(13.0, 6.0), vec2(19.0, 12.0)), seg(p, vec2(19.0, 12.0), vec2(13.0, 18.0))));
        }
        if (k == 7) {           // a friend: two figures, the second behind the first
            float s = length(p - vec2(8.5, 7.5)) - 3.6;
            s = min(s, max(length(p - vec2(8.5, 20.5)) - 7.0, p.y - 20.5));
            s = min(s, length(p - vec2(16.5, 8.3)) - 3.1);
            float back = max(length(p - vec2(16.22, 19.97)) - 6.3, 8.6 - length(p - vec2(8.75, 18.9)));
            return min(s, max(back, p.y - 20.5)) + 1.2;
        }
        if (k == 8) {           // the computer: a robot head
            float d = abs(box(p, vec2(12.0, 11.0), vec2(8.0, 5.0), 3.5));
            d = min(d, seg(p, vec2(12.0, 6.0), vec2(12.0, 3.5)));
            float s = length(p - vec2(12.0, 2.6)) - 1.3;
            s = min(s, min(length(p - vec2(9.0, 11.0)), length(p - vec2(15.0, 11.0))) - 1.4);
            return min(d, s + 1.2);
        }
        if (k == 9) {           // puzzles: a jigsaw piece
            float s = box(p, vec2(11.0, 14.0), vec2(7.0, 7.0), 0.0);
            s = min(s, min(length(p - vec2(11.0, 7.0)), length(p - vec2(18.0, 14.0))) - 2.8);
            s = max(s, 2.6 - length(p - vec2(4.0, 13.9)));
            return s + 1.2;
        }
        if (k == 10) {          // settings: a gear of two rings and eight spokes
            vec2 q = p - 12.0;
            return min(min(abs(length(q) - 3.2), abs(length(q) - 6.5)), rays(q, 6.5, 9.5));
        }
        if (k == 11) {          // the background: a sun
            vec2 q = p - 12.0;
            return min(abs(length(q) - 4.0), rays(q, 7.5, 10.0));
        }
        if (k == 12) {          // move hints: a target
            vec2 q = p - 12.0;
            float d = min(abs(length(q) - 7.0), length(q) - 0.8);
            vec2 a = abs(q);
            return min(d, seg(vec2(max(a.x, a.y), min(a.x, a.y)), vec2(6.0, 0.0), vec2(10.0, 0.0)));
        }
        if (k == 13) {          // the language: a globe
            vec2 q = p - 12.0;
            float d = min(abs(length(q) - 9.0), seg(p, vec2(3.0, 12.0), vec2(21.0, 12.0)));
            return min(d, abs(length(q / vec2(3.8, 9.0)) - 1.0) * 3.8);
        }
        if (k == 14) {          // home: a house with a door
            float d = min(seg(p, vec2(3.5, 10.5), vec2(12.0, 3.5)), seg(p, vec2(12.0, 3.5), vec2(20.5, 10.5)));
            d = min(d, min(seg(p, vec2(5.5, 9.0), vec2(5.5, 20.5)), seg(p, vec2(18.5, 9.0), vec2(18.5, 20.5))));
            d = min(d, seg(p, vec2(5.5, 20.5), vec2(18.5, 20.5)));
            d = min(d, min(seg(p, vec2(10.0, 20.5), vec2(10.0, 14.5)), seg(p, vec2(14.0, 20.5), vec2(14.0, 14.5))));
            return min(d, seg(p, vec2(10.0, 14.5), vec2(14.0, 14.5)));
        }
        if (k == 15) {          // no clock: a stopwatch
            float d = abs(length(p - vec2(12.0, 13.0)) - 8.0);
            d = min(d, min(seg(p, vec2(12.0, 9.0), vec2(12.0, 13.0)), seg(p, vec2(12.0, 13.0), vec2(14.5, 15.5))));
            return min(d, seg(p, vec2(9.5, 2.5), vec2(14.5, 2.5)));
        }
        if (k == 16 || k == 17) {   // a star, filled (won) or outlined (still at stake)
            float s = star(p);
            return k == 16 ? s + 1.2 : abs(s);
        }
        if (k == 18) {          // a shut theme: a padlock
            float d = abs(box(p, vec2(12.0, 16.0), vec2(7.0, 5.0), 2.0));
            d = min(d, min(seg(p, vec2(8.0, 11.0), vec2(8.0, 7.0)), seg(p, vec2(16.0, 7.0), vec2(16.0, 11.0))));
            return min(d, arc(p, vec2(12.0, 7.0), 4.0, 3.1415927, 3.1415927));
        }
        if (k == 19) {          // become a king: a crown on a line
            const vec2 c[7] = vec2[](vec2(3.0, 17.0), vec2(2.0, 7.0), vec2(7.0, 11.0), vec2(12.0, 4.0),
                                     vec2(17.0, 11.0), vec2(22.0, 7.0), vec2(21.0, 17.0));
            float d = seg(p, c[6], c[0]);
            for (int i = 0; i < 6; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return min(d, seg(p, vec2(3.0, 20.5), vec2(21.0, 20.5)));
        }
        if (k == 20) {          // the only safe move: a shield, its curves as three segments each
            const vec2 c[11] = vec2[](vec2(12.0, 2.5), vec2(4.0, 5.5), vec2(4.0, 11.5), vec2(5.05, 16.0),
                                      vec2(7.88, 19.4), vec2(12.0, 21.5), vec2(16.12, 19.4), vec2(18.95, 16.0),
                                      vec2(20.0, 11.5), vec2(20.0, 5.5), vec2(12.0, 2.5));
            float d = 1e9;
            for (int i = 0; i < 10; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return d;
        }
        if (k == 21) {          // home's way out: an X
            return min(seg(p, vec2(6.0, 6.0), vec2(18.0, 18.0)), seg(p, vec2(18.0, 6.0), vec2(6.0, 18.0)));
        }
        if (k == 22) {          // a new player: +
            return min(seg(p, vec2(12.0, 5.0), vec2(12.0, 19.0)), seg(p, vec2(5.0, 12.0), vec2(19.0, 12.0)));
        }
        if (k == 23) {          // editing: a pencil
            float d = min(seg(p, vec2(4.0, 20.0), vec2(5.0, 15.5)), seg(p, vec2(5.0, 15.5), vec2(15.5, 5.0)));
            d = min(d, arc(p, vec2(17.0, 6.5), 2.12, -2.3561945, 3.1415927));
            d = min(d, min(seg(p, vec2(18.5, 8.0), vec2(8.0, 18.5)), seg(p, vec2(8.0, 18.5), vec2(4.0, 20.0))));
            return min(d, seg(p, vec2(13.5, 7.0), vec2(16.5, 10.0)));
        }
        if (k == 24) {          // done: a check
            return min(seg(p, vec2(4.5, 12.5), vec2(9.5, 17.5)), seg(p, vec2(9.5, 17.5), vec2(19.5, 6.5)));
        }
        if (k == 25) {          // removing: a bin
            float d = seg(p, vec2(4.0, 7.0), vec2(20.0, 7.0));
            d = min(d, min(seg(p, vec2(9.5, 7.0), vec2(9.5, 4.5)), seg(p, vec2(9.5, 4.5), vec2(14.5, 4.5))));
            d = min(d, seg(p, vec2(14.5, 4.5), vec2(14.5, 7.0)));
            d = min(d, min(seg(p, vec2(6.0, 7.0), vec2(7.0, 20.0)), seg(p, vec2(7.0, 20.0), vec2(17.0, 20.0))));
            return min(d, seg(p, vec2(17.0, 20.0), vec2(18.0, 7.0)));
        }
        if (k == 26) {          // Learn: an open book, its pages' curves as two segments each
            const vec2 c[11] = vec2[](vec2(12.0, 6.5), vec2(7.5, 4.5), vec2(3.0, 4.8), vec2(3.0, 18.2),
                                      vec2(7.5, 18.2), vec2(12.0, 19.8), vec2(16.5, 18.2), vec2(21.0, 18.2),
                                      vec2(21.0, 4.8), vec2(16.5, 4.5), vec2(12.0, 6.5));
            float d = seg(p, vec2(12.0, 6.5), vec2(12.0, 19.8));
            for (int i = 0; i < 10; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return d;
        }
        if (k == 27) {          // captures: two men, a double jump over them, and its arrowhead
            const vec2 c[9] = vec2[](vec2(2.5, 15.5), vec2(4.0, 11.0), vec2(7.2, 9.4), vec2(10.5, 11.0),
                                     vec2(12.0, 14.5), vec2(13.5, 11.0), vec2(16.8, 9.4), vec2(20.0, 11.0),
                                     vec2(21.5, 15.5));
            float d = min(abs(length(p - vec2(7.5, 18.0)) - 2.8), abs(length(p - vec2(16.5, 18.0)) - 2.8));
            for (int i = 0; i < 8; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return min(d, min(seg(p, vec2(19.0, 14.2), vec2(21.5, 15.8)), seg(p, vec2(21.5, 15.8), vec2(22.8, 13.1))));
        }
        if (k == 28) {          // king shots: a crown in a ring
            const vec2 c[7] = vec2[](vec2(7.0, 16.2), vec2(6.3, 9.6), vec2(9.4, 12.1), vec2(12.0, 8.0),
                                     vec2(14.6, 12.1), vec2(17.7, 9.6), vec2(17.0, 16.2));
            float d = min(abs(length(p - 12.0) - 9.5), seg(p, c[6], c[0]));
            for (int i = 0; i < 6; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return d;
        }
        if (k >= 29 && k <= 31) {   // a level: three rising bars, the first k - 28 filled
            float d = 1e9;
            for (int i = 0; i < 3; i++) {
                float top = 14.0 - 5.0 * float(i);
                float b = box(p, vec2(5.3 + 6.7 * float(i), 0.5 * (top + 21.0)), vec2(2.3, 0.5 * (21.0 - top)), 1.0);
                d = min(d, i < k - 28 ? b + 1.2 : abs(b));
            }
            return d;
        }
        if (k == 32) {          // the top view: a board from above, quartered
            float d = abs(box(p, vec2(12.0), vec2(8.0), 2.5));
            return min(d, min(seg(p, vec2(12.0, 4.0), vec2(12.0, 20.0)), seg(p, vec2(4.0, 12.0), vec2(20.0, 12.0))));
        }
        if (k == 33) {          // the rest angle: a board in perspective, quartered
            const vec2 c[5] = vec2[](vec2(7.5, 5.0), vec2(16.5, 5.0), vec2(21.0, 19.0), vec2(3.0, 19.0), vec2(7.5, 5.0));
            float d = min(seg(p, vec2(12.0, 5.0), vec2(12.0, 19.0)), seg(p, vec2(5.25, 12.0), vec2(18.75, 12.0)));
            for (int i = 0; i < 4; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return d;
        }
        if (k == 34 || k == 35) {   // the zoom: a magnifier with + (in) or - (out)
            float d = min(abs(length(p - vec2(10.5)) - 6.5), seg(p, vec2(15.5), vec2(20.5)));
            d = min(d, seg(p, vec2(7.5, 10.5), vec2(13.5, 10.5)));
            return k == 34 ? min(d, seg(p, vec2(10.5, 7.5), vec2(10.5, 13.5))) : d;
        }
        if (k == 36) {          // the showcase: a board in perspective on an orbit, its arrowheads
            const vec2 c[5] = vec2[](vec2(8.5, 6.5), vec2(15.5, 6.5), vec2(17.5, 11.5), vec2(6.5, 11.5), vec2(8.5, 6.5));
            float d = 1e9;
            for (int i = 0; i < 4; i++) d = min(d, seg(p, c[i], c[i + 1]));
            // The orbit: the lower half of an ellipse 17 by 10 round (12, 14.5).
            vec2 q = p - vec2(12.0, 14.5);
            float e = q.y >= 0.0 ? abs(length(q / vec2(8.5, 5.0)) - 1.0) * 5.0
                                 : min(length(p - vec2(3.5, 14.5)), length(p - vec2(20.5, 14.5)));
            d = min(d, e);
            d = min(d, min(seg(p, vec2(20.7, 18.2), vec2(20.5, 14.5)), seg(p, vec2(20.5, 14.5), vec2(16.9, 15.3))));
            return min(d, min(seg(p, vec2(3.3, 18.2), vec2(3.5, 14.5)), seg(p, vec2(3.5, 14.5), vec2(7.1, 15.3))));
        }
        if (k == 43 || k == 44) {   // the moves' chevrons up and down: a chevron right turned
            vec2 q = k == 43 ? vec2(24.0 - p.y, p.x) : vec2(p.y, p.x);
            return min(seg(q, vec2(9.0, 6.0), vec2(15.0, 12.0)), seg(q, vec2(15.0, 12.0), vec2(9.0, 18.0)));
        }
        if (k == 37 || k == 38) {   // the lookout: Lucide's eye, its lids two arcs, its pupil; off, struck through
            float d = min(arc(p, vec2(12.0, 15.64), 10.64, -2.7925, 2.4435), arc(p, vec2(12.0, 8.36), 10.64, 0.3491, 2.4435));
            d = min(d, abs(length(p - 12.0) - 3.0));
            return k == 38 ? min(d, seg(p, vec2(3.5, 3.5), vec2(20.5, 20.5))) : d;
        }
        if (k >= 39 && k <= 42) {   // a replay's steps: Lucide's chevrons, first and last at a bar
            float s = k == 39 || k == 40 ? 1.0 : -1.0;
            float x = k == 39 ? 2.0 : k == 42 ? -2.0 : 0.0;
            vec2 a = vec2(12.0 + 3.0 * s + x, 6.0);
            vec2 b = vec2(12.0 - 3.0 * s + x, 12.0);
            float d = min(seg(p, a, b), seg(p, b, vec2(a.x, 18.0)));
            return k == 39 || k == 42 ? min(d, seg(p, vec2(12.0 - 5.0 * s, 6.0), vec2(12.0 - 5.0 * s, 18.0))) : d;
        }
        if (k == 45) {          // a new game: a light piece mid-jump over a dark one
            // Flat discs seen from above at an angle: tops ellipses 12 by 5, 3 high. The dark
            // one solid round (10.5, 15), cut 2.6 clear of the light one, outlined round
            // (15, 9), and an arc rising into it from behind.
            float st = disc(p, vec2(10.5, 15.0));
            float wt = disc(p, vec2(15.0, 9.0));
            st = max(st, 2.6 - wt);
            float d = abs(ellipse(p - vec2(15.0, 9.0)));
            d = min(d, min(seg(p, vec2(9.0, 9.0), vec2(9.0, 12.0)), seg(p, vec2(21.0, 9.0), vec2(21.0, 12.0))));
            vec2 q = p - vec2(15.0, 12.0);
            d = min(d, q.y >= 0.0 ? abs(ellipse(q)) : min(length(p - vec2(9.0, 12.0)), length(p - vec2(21.0, 12.0))));
            const vec2 c[5] = vec2[](vec2(1.5, 12.0), vec2(2.24, 11.28), vec2(3.32, 10.39), vec2(4.82, 9.62), vec2(6.8, 9.3));
            for (int i = 0; i < 4; i++) d = min(d, seg(p, c[i], c[i + 1]));
            return min(d, st + 1.2);
        }
        if (k == 46) {          // the board turns: two arcs chasing round, each with its arrowhead
            float d = min(arc(p, vec2(12.0), 8.0, 0.0, 2.3561945), arc(p, vec2(12.0), 8.0, 3.1415927, 2.3561945));
            d = min(d, min(seg(p, vec2(18.0, 2.5), vec2(18.0, 6.7)), seg(p, vec2(18.0, 6.7), vec2(13.8, 6.7))));
            return min(d, min(seg(p, vec2(6.0, 21.5), vec2(6.0, 17.3)), seg(p, vec2(6.0, 17.3), vec2(10.2, 17.3))));
        }
        if (k == 47) {          // the board stays: a board with an arrow up it
            float d = min(abs(box(p, vec2(12.0), vec2(8.0), 2.5)), seg(p, vec2(12.0, 16.5), vec2(12.0, 7.5)));
            return min(d, min(seg(p, vec2(8.5, 11.0), vec2(12.0, 7.5)), seg(p, vec2(12.0, 7.5), vec2(15.5, 11.0))));
        }
        if (k == 48) {          // how to play: a finger tapping, a ring over its tip
            float d = min(seg(p, vec2(10.0, 13.0), vec2(10.0, 6.5)), arc(p, vec2(11.6, 6.5), 1.6, 3.1415927, 3.1415927));
            d = min(d, seg(p, vec2(13.2, 6.5), vec2(13.2, 12.0)));
            d = min(d, min(arc(p, vec2(14.8, 11.5), 1.6, 3.1415927, 3.1415927), seg(p, vec2(16.4, 11.5), vec2(16.4, 12.5))));
            d = min(d, min(arc(p, vec2(17.95, 12.75), 1.57, 3.3, 3.1415927), seg(p, vec2(19.5, 13.0), vec2(19.5, 15.5))));
            d = min(d, min(arc(p, vec2(13.5, 15.5), 6.0, 0.0, 1.5707963), seg(p, vec2(13.5, 21.5), vec2(12.5, 21.5))));
            d = min(d, min(arc(p, vec2(12.5, 16.0), 5.5, 1.5707963, 0.927), seg(p, vec2(8.1, 19.3), vec2(5.4, 15.7))));
            d = min(d, min(arc(p, vec2(6.55, 14.75), 1.49, 2.45, 3.1415927), seg(p, vec2(7.7, 13.8), vec2(10.0, 15.5))));
            return min(d, arc(p, vec2(11.6, 6.5), 4.4, 3.1415927, 3.1415927));
        }
        if (k == 49) {          // the daily puzzles: a calendar, its rings, and today's dot
            float d = abs(box(p, vec2(12.0, 12.75), vec2(8.5, 7.75), 3.0));
            d = min(d, seg(p, vec2(3.5, 10.0), vec2(20.5, 10.0)));
            d = min(d, min(seg(p, vec2(8.0, 3.0), vec2(8.0, 7.0)), seg(p, vec2(16.0, 3.0), vec2(16.0, 7.0))));
            return min(d, length(p - vec2(12.0, 15.0)) - 1.0);
        }
        if (k == 50) {          // all of today's solved: a crescent moon, a disc less one beside it
            return abs(max(length(p - vec2(11.82, 12.18)) - 8.5, 7.42 - length(p - vec2(14.75, 9.25))));
        }
        if (k >= 51 && k <= 54) {   // the sound: a speaker, struck through when off (51), else 1 to 3 arcs
            const vec2 c[7] = vec2[](vec2(3.5, 9.5), vec2(7.0, 9.5), vec2(11.5, 5.5), vec2(11.5, 18.5), vec2(7.0, 14.5),
                                     vec2(3.5, 14.5), vec2(3.5, 9.5));
            float d = 1e9;
            for (int i = 0; i < 6; i++) d = min(d, seg(p, c[i], c[i + 1]));
            if (k == 51) return min(d, min(seg(p, vec2(16.0, 9.5), vec2(21.0, 14.5)), seg(p, vec2(21.0, 9.5), vec2(16.0, 14.5))));
            d = min(d, arc(p, vec2(12.9, 12.0), 2.9, -0.75, 1.5));
            if (k >= 53) d = min(d, arc(p, vec2(12.9, 12.0), 6.2, -0.75, 1.5));
            if (k >= 54) d = min(d, arc(p, vec2(12.9, 12.0), 9.6, -0.75, 1.5));
            return d;
        }
        if (k == 55) {          // a game's replay: Lucide's history, restart's arrow round a clock's hands
            float d = arc(p, vec2(12.0, 12.0), 9.0, 3.9828, 5.4420);
            d = min(d, seg(p, vec2(6.0, 5.3), vec2(3.0, 8.0)));
            d = min(d, min(seg(p, vec2(3.0, 3.0), vec2(3.0, 8.0)), seg(p, vec2(3.0, 8.0), vec2(8.0, 8.0))));
            return min(d, min(seg(p, vec2(12.0, 7.0), vec2(12.0, 12.0)), seg(p, vec2(12.0, 12.0), vec2(16.0, 14.0))));
        }
        if (k == 56 || k == 57) {   // a draw: Lucide's handshake; refused, crossed out and cut clear round the slash
            float d = min(seg(p, vec2(11.0, 17.0), vec2(13.0, 19.0)), arc(p, vec2(14.5, 17.5), 2.121, -0.7854, 3.1416));
            d = min(d, min(seg(p, vec2(14.0, 14.0), vec2(16.5, 16.5)), arc(p, vec2(18.0, 15.0), 2.121, -0.7854, 3.1416)));
            d = min(d, min(seg(p, vec2(19.5, 13.5), vec2(15.62, 9.62)), arc(p, vec2(13.5, 11.743), 3.0, -2.3556, 1.5696)));
            d = min(d, min(seg(p, vec2(11.38, 9.62), vec2(10.5, 10.5)), arc(p, vec2(9.0, 9.0), 2.121, 0.7854, 3.1416)));
            d = min(d, min(seg(p, vec2(7.5, 7.5), vec2(10.31, 4.69)), arc(p, vec2(14.399, 8.79), 5.79, -2.3549, 1.323)));
            d = min(d, min(seg(p, vec2(17.37, 3.82), vec2(17.84, 4.1)), arc(p, vec2(18.873, 2.388), 2.0, 1.3763, 0.7375)));
            d = min(d, min(seg(p, vec2(19.26, 4.35), vec2(21.0, 4.0)), seg(p, vec2(21.0, 3.0), vec2(22.0, 14.0))));
            d = min(d, min(seg(p, vec2(22.0, 14.0), vec2(20.0, 14.0)), seg(p, vec2(3.0, 3.0), vec2(2.0, 14.0))));
            d = min(d, min(seg(p, vec2(2.0, 14.0), vec2(8.47, 20.47)), arc(p, vec2(9.97, 18.97), 2.121, -0.7854, 3.1416)));
            d = min(d, seg(p, vec2(3.0, 4.0), vec2(11.0, 4.0)));
            if (k == 56) return d;
            float slash = seg(p, vec2(2.5, 21.5), vec2(21.5, 2.5));
            return min(max(d, 3.0 - slash), slash);
        }
        if (k == 58) {          // giving up: a flag, its cloth filled, on a pole
            const vec2 v[5] = vec2[](vec2(5.0, 3.5), vec2(18.0, 3.5), vec2(15.2, 8.0), vec2(18.0, 12.5), vec2(5.0, 12.5));
            float d = 1e9;
            float s = 1.0;
            for (int i = 0, j = 4; i < 5; j = i, i++) {
                vec2 e = v[j] - v[i];
                vec2 w = p - v[i];
                vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
                d = min(d, dot(b, b));
                bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
                if (all(c) || all(not(c))) s = -s;
            }
            return min(seg(p, vec2(5.0, 22.0), vec2(5.0, 3.0)), s * sqrt(d) + 1.2);
        }
        if (k == 59) {          // the mini-games: a row of four men over a ring
            float s = 1e9;
            for (int i = 0; i < 4; i++) s = min(s, length(p - vec2(3.6 + 5.6 * float(i), 6.0)) - 2.1);
            return min(s + 1.2, abs(length(p - vec2(12.0, 17.5)) - 3.6));
        }
        if (k == 60) {          // Race to king: a crown, filled, over a light and a dark man, a dotted way up from each
            const vec2 v[7] = vec2[](vec2(7.6, 9.4), vec2(6.8, 3.4), vec2(9.9, 5.6), vec2(12.0, 2.2), vec2(14.1, 5.6),
                                     vec2(17.2, 3.4), vec2(16.4, 9.4));
            float d = 1e9;
            float s = 1.0;
            for (int i = 0, j = 6; i < 7; j = i, i++) {
                vec2 e = v[j] - v[i];
                vec2 w = p - v[i];
                vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
                d = min(d, dot(b, b));
                bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
                if (all(c) || all(not(c))) s = -s;
            }
            float f = min(s * sqrt(d), length(p - vec2(19.0, 19.0)) - 3.4);
            float dots = 1e9;
            for (int i = 0; i < 3; i++) {
                float t = float(i) * 0.5;
                dots = min(dots, length(p - mix(vec2(7.6, 15.2), vec2(10.0, 12.2), t)));
                dots = min(dots, length(p - mix(vec2(16.4, 15.2), vec2(14.0, 12.2), t)));
            }
            return min(min(f + 1.2, abs(length(p - vec2(5.0, 19.0)) - 3.4)), dots + 0.5);
        }
        if (k == 61) {          // Fewer men: two dark men over a dotted line, two light ones under it
            float f = min(length(p - vec2(7.5, 5.5)), length(p - vec2(16.5, 5.5))) - 3.2;
            float d = min(abs(length(p - vec2(7.5, 18.5)) - 3.2), abs(length(p - vec2(16.5, 18.5)) - 3.2));
            float dots = 1e9;
            for (int i = 0; i < 5; i++) dots = min(dots, length(p - vec2(3.0 + 3.7 * float(i), 12.0)));
            return min(min(f + 1.2, d), dots - 0.3);
        }
        if (k == 62) {          // Give-away: a light man, a dark one, and an arrow flung from it
            float d = abs(length(p - vec2(5.0, 19.0)) - 3.2);
            float f = length(p - vec2(12.8, 13.2)) - 3.4;
            vec2 a = vec2(4.6, 14.2);
            for (int i = 1; i <= 10; i++) {
                float t = float(i) / 10.0;
                float r = 1.0 - t;
                vec2 b = r * r * r * vec2(4.6, 14.2) + 3.0 * r * r * t * vec2(4.8, 7.6) + 3.0 * r * t * t * vec2(10.0, 4.2)
                         + t * t * t * vec2(19.0, 5.0);
                d = min(d, seg(p, a, b));
                a = b;
            }
            d = min(d, min(seg(p, vec2(16.0, 2.4), vec2(19.2, 5.0)), seg(p, vec2(19.2, 5.0), vec2(16.6, 8.1))));
            return min(d, f + 1.2);
        }
        if (k == 63) {          // Walk: a light man, a dotted way up from it, and a star, filled
            const vec2 v[10] = vec2[](vec2(18.0, 2.6), vec2(19.5, 5.65), vec2(22.86, 6.14), vec2(20.43, 8.51),
                                      vec2(21.0, 11.86), vec2(18.0, 10.28), vec2(15.0, 11.86), vec2(15.57, 8.51),
                                      vec2(13.14, 6.14), vec2(16.5, 5.65));
            float d = 1e9;
            float s = 1.0;
            for (int i = 0, j = 9; i < 10; j = i, i++) {
                vec2 e = v[j] - v[i];
                vec2 w = p - v[i];
                vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
                d = min(d, dot(b, b));
                bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
                if (all(c) || all(not(c))) s = -s;
            }
            float dots = 1e9;
            for (int i = 0; i < 3; i++) dots = min(dots, length(p - mix(vec2(9.4, 14.6), vec2(14.4, 9.6), float(i) * 0.42)));
            return min(min(s * sqrt(d) + 1.2, abs(length(p - vec2(5.6, 18.4)) - 3.6)), dots + 0.5);
        }
        if (k == 64) {          // Mini draughts: a small board, its dark squares filled
            vec2 q = abs(p - 12.0) - 8.4;
            float d = abs(length(max(q, 0.0)) + min(max(q.x, q.y), 0.0));
            float f = 1e9;
            for (int i = 0; i < 4; i++) {
                vec2 c = vec2(i == 1 ? 6.4 : (i == 2 ? 17.6 : 12.0), i == 0 ? 6.4 : (i == 3 ? 17.6 : 12.0));
                vec2 b = abs(p - c) - 2.8;
                f = min(f, length(max(b, 0.0)) + min(max(b.x, b.y), 0.0));
            }
            return min(d, f + 1.2);
        }
        if (k == 65) {          // Catch the king: a crown in a ring, and a dark man
            const vec2 v[7] = vec2[](vec2(5.6, 10.1), vec2(5.2, 6.7), vec2(6.8, 7.9), vec2(8.0, 5.6), vec2(9.2, 7.9),
                                     vec2(10.8, 6.7), vec2(10.4, 10.1));
            float d = 1e9;
            float s = 1.0;
            for (int i = 0, j = 6; i < 7; j = i, i++) {
                vec2 e = v[j] - v[i];
                vec2 w = p - v[i];
                vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
                d = min(d, dot(b, b));
                bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
                if (all(c) || all(not(c))) s = -s;
            }
            float f = min(s * sqrt(d), length(p - vec2(17.0, 17.0)) - 4.6);
            return min(f + 1.2, abs(length(p - vec2(8.0, 8.0)) - 5.6));
        }
        if (k == 66) {          // Two ahead: a plus, and two dark men
            float d = min(seg(p, vec2(2.4, 12.0), vec2(9.6, 12.0)), seg(p, vec2(6.0, 8.4), vec2(6.0, 15.6)));
            float f = min(length(p - vec2(13.6, 12.0)), length(p - vec2(20.4, 12.0))) - 2.9;
            return min(d, f + 1.2);
        }
        return 1e9;
    }
    // A player's badge's animal (badges/badges.goose): its signed distance at f, in a
    // piece's radii, negative inside, 1 outside its cell. The cell (badges::CELL texels a
    // side, badges::SPREAD texels of distance either side of the edge, badges::COUNT
    // cells stacked) spans 2 BADGE_HALF radii, the crown's room on home's king.
    const float BADGE_CELL = 96.0;
    const float BADGE_SPREAD = 12.0;
    const float BADGE_COUNT = 16.0;     // badges::COUNT
    const float BADGE_HALF = 0.56;
    float animal(int k, vec2 f) {
        vec2 t = f / (2.0 * BADGE_HALF) + 0.5;
        if (t.x < 0.0 || t.y < 0.0 || t.x > 1.0 || t.y > 1.0) return 1.0;
        t.y = clamp(t.y, 0.5 / BADGE_CELL, 1.0 - 0.5 / BADGE_CELL);
        float v = textureLod(badges, vec2(t.x, (float(k) + t.y) / BADGE_COUNT), 0.0).r;
        return (v * 255.0 - 128.0) / 127.0 * BADGE_SPREAD * 2.0 * BADGE_HALF / BADGE_CELL;
    }
    // A player's badge: a light man's top (draw's man_top) with the animal in the crown's
    // place and colour, a faint shadow inside its upper edge as if set a hair into the
    // top. f in the piece's radii, w a pixel in them.
    vec3 badge(int k, vec2 f, float w) {
        float r = length(f);
        vec3 col = man_top(w_face.rgb, f, r, f / max(r, 0.001), false);
        float a = animal(k, f);
        if (a > 0.5) return col;
        float up = animal(k, f - vec2(0.0, 0.035));
        float lip = clamp(up / 0.035 + 1.0, 0.0, 1.0);
        vec3 mark = mix(crown_w.rgb, crown_w.rgb * crown_w.rgb * 0.85, 0.3 * lip);
        return mix(col, mark, clamp(0.5 - a / w, 0.0, 1.0));
    }
    // How far along a rounded rect's outline the point nearest q is, clockwise from its
    // top's middle (y down), the rect's inner half size a (its half size less r) and its
    // corners' radius r.
    float along(vec2 q, vec2 a, float r) {
        float qa = 1.5707963 * r;
        float total = 4.0 * (a.x + a.y + qa);
        vec2 d = q - clamp(q, -a, a);
        if (d.x == 0.0 && d.y == 0.0) {
            vec2 m = a - abs(q);
            if (m.y < m.x) d.y = q.y < 0.0 ? -1.0 : 1.0;
            else d.x = q.x < 0.0 ? -1.0 : 1.0;
        }
        if (d.x == 0.0 && d.y < 0.0) return q.x >= 0.0 ? q.x : total + q.x;
        if (d.x > 0.0 && d.y < 0.0) return a.x + r * atan(d.x, -d.y);
        if (d.x > 0.0 && d.y == 0.0) return a.x + qa + q.y + a.y;
        if (d.x > 0.0) return a.x + qa + 2.0 * a.y + r * atan(d.y, d.x);
        if (d.x == 0.0) return 2.0 * a.x + 2.0 * qa + 2.0 * a.y - q.x;
        if (d.y > 0.0) return 3.0 * a.x + 2.0 * qa + 2.0 * a.y + r * atan(-d.x, d.y);
        if (d.y == 0.0) return 3.0 * a.x + 3.0 * qa + 3.0 * a.y - q.y;
        return 3.0 * a.x + 3.0 * qa + 4.0 * a.y + r * atan(-d.y, -d.x);
    }
    void shade() {
        int kind = int(v_look.x);
        float u = v_extra.x;                    // one dp in pixels
        vec2 p = v_px;
        vec2 h = 0.5 * v_rect.zw;
        vec2 c = v_rect.xy + h;
        float r = v_look.y;
        int style = int(v_extra.y);
    #ifdef UI_BASE
        if (kind == 0) {
            // Glass: the scene's glass copy at this place on screen, or the plain fade
            // there (screen.z 2), dimmed and saturated, under the theme's tint, with a
            // light border and top highlight, and a soft shadow outside it.
            float d = box(p, c, h, r);
            // Bare (extra.y 1): only the tint, under a tile standing alone, which brings
            // its own border, highlight, and shadow, so it looks as it does on a panel.
            bool bare = v_extra.y > 0.5;
            if (bare && d >= 0.5) {
                result = vec4(0.0);
                return;
            }
            // Outside it only the shadow, under nothing (its cover 0); more than 3 dp
            // inside it no highlight (2 dp down, 1 dp in), border, or shadow: each the
            // same as below, without the parts that are 0 there.
            if (d >= 0.5) {
                result = vec4(0.0, 0.0, 0.0, 0.55 * shadow(p, c, h, r, 12.0 * u, 32.0 * u, -14.0 * u));
                return;
            }
            bool inner = d < -3.0 * u - 0.5;
            float side = max(screen.x, screen.y);
            vec3 g = screen.z > 1.5 ? theme_fade(p, screen.xy)
                   : screen.z > 0.5 ? texture(glass_copy, (p - 0.5 * (screen.xy - side)) / side).rgb
                   : page.rgb;
            float l = dot(g, vec3(0.2126, 0.7152, 0.0722));
            g = max(mix(vec3(l), g, 1.3), 0.0) * text.w;
            g = mix(g, glass.rgb, glass.a);
            if (inner) {
                result = vec4(g, 1.0);
                return;
            }
            if (bare) {
                float b = cover(d);
                result = vec4(g * b, b);
                return;
            }
            g = mix(g, vec3(1.0), 0.12 * top_line(p, c, h, r, u));
            g = mix(g, vec3(1.0), 0.14 * (1.0 - cover(d + u)));
            float a = cover(d);
            float s = 0.55 * shadow(p, c, h, r, 12.0 * u, 32.0 * u, -14.0 * u) * (1.0 - a);
            result = vec4(g * a, a + s);
            return;
        }
        // style: plain, primary, toggle on, toggle off, quiet, row, primary row, choice on
        // and off, clock running, waiting, low, and warning, and the outlined row
        if (kind == 1) {
            // A glass tile: a fill (white, the glow color, gold, or red by style), more
            // opaque and scaled down when pressed (look.w); a border and a top highlight;
            // a small shadow unless a row, choice, or clock (style 5 on). color.a dims it.
            float pr = v_look.w;
            bool flat = style >= 5;
            if (!flat) h *= 1.0 - 0.04 * pr;
            float d = box(p, c, h, r);
            // Outside it only the shadow (the tile's cover 0); more than 3 dp inside it
            // no shadow, edge (at most 2 dp), or highlight (3 dp): as below without them.
            if (d >= 0.5) {
                result = flat ? vec4(0.0) : vec4(0.0, 0.0, 0.0, 0.5 * shadow(p, c, h, r, 6.0 * u, 14.0 * u, -8.0 * u));
                return;
            }
            bool inner = d < -3.0 * u - 0.5;
            if (!flat && !inner) over(vec3(0.0), 0.5 * shadow(p, c, h, r, 6.0 * u, 14.0 * u, -8.0 * u) * (1.0 - cover(d)));
            float a = cover(d) * (v_color.a > 0.0 ? v_color.a : 1.0);
            vec3 red = vec3(1.0, 0.353, 0.29);
            vec3 gold = vec3(1.0, 0.843, 0.353);
            bool lit = style == 1 || style == 2 || style == 6 || style == 7 || style == 9;
            vec3 fc = style == 11 ? red : style == 12 ? gold : lit ? glow.rgb : vec3(1.0);
            bool bare = v_look.z > 0.5;         // a bare icon's press: white at 10%, a faint ring
            float fa = bare ? 0.10 * pr : ((style == 1 ? 0.22 : style == 2 ? 0.26 : style == 3 || style == 4 ? 0.08
                        : style == 5 ? 0.0 : style == 6 ? 0.24 : style == 7 ? 0.22 : style == 9 ? 0.18
                        : style == 10 ? 0.06 : style == 11 || style == 12 ? 0.16 : style == 13 ? 0.0 : 0.10) + 0.14 * pr);
            // The mouse over it, extra.z's fraction 0..1 (ON_BOARD and CLIP add whole
            // numbers): a lit tile's own glow a little brighter; any other a faint glow
            // over its fill and a 1 dp glow border below.
            float hv = mod(v_extra.z, 2.0);
            if (lit) fa += 0.06 * hv;
            vec4 tile = vec4(fc * fa, fa);
            float ht = lit ? 0.0 : 0.08 * hv;
            tile = vec4(glow.rgb * ht, ht) + tile * (1.0 - ht);
            if (inner) {
                result = tile * a;
                return;
            }
            bool wide = style == 7 || style == 9 || style == 11 || style == 12;
            float ea = style == 5 || style == 6 ? 0.0 : style == 2 || wide ? 1.0 : style == 8 || style == 10 ? 0.12
                       : style == 13 ? 0.25 : style >= 3 ? 0.18 : 0.2;
            if (bare) ea = 0.22 * pr;
            float edge = ea * (1.0 - cover(d + (wide ? 2.0 : 1.0) * u));
            vec3 ec = style == 11 ? red : style == 12 ? gold : style == 2 || style == 7 || style == 9 ? glow.rgb : vec3(1.0);
            tile = vec4(ec * edge, edge) + tile * (1.0 - edge);
            float he = lit ? 0.0 : 0.4 * hv * (1.0 - cover(d + u));
            tile = vec4(glow.rgb * he, he) + tile * (1.0 - he);
            float hl = style >= 2 ? 0.0 : 0.18 * top_line(p, c, h, r, u);
            tile = vec4(vec3(hl), hl) + tile * (1.0 - hl);
            acc = tile * a + acc * (1.0 - tile.a * a);
            result = acc;
            return;
        }
    #endif
    #ifdef UI_ICONS
        if (kind == 2) {
            // A line icon: strokes 2.4 units of its 24-unit grid wide (look.y sets another),
            // round caps, in the text color.
            vec2 q = (p - v_rect.xy) / v_rect.zw * 24.0;
            float px = 24.0 / v_rect.z;         // one pixel in grid units
            // Hare and hounds' (gui::HARE, 67): the hare badge's animal (badges::NAMES' 1),
            // filled, its cell over the grid, as on the hare's piece.
            int ik = int(v_look.z);
            float d = ik == 67 ? animal(1, (q - 12.0) * (BADGE_HALF / 12.0)) * (12.0 / BADGE_HALF)
                               : icon(ik, q) - (r > 0.0 ? 0.5 * r : 1.2);     // look.y: the stroke, if set
            float a = clamp(0.5 - d / px, 0.0, 1.0) * (style == 3 ? 0.45 : 1.0) * v_color.a;
            // CLOCK_LOW: the forced-capture red toward the text color (removing a player).
            vec3 ic = style == 2 ? glow.rgb : style == 11 ? mix(vec3(1.0, 0.353, 0.29), text.rgb, 0.45) : text.rgb;
            result = vec4(ic * a, a);
            return;
        }
    #endif
    #ifdef UI_BASE
        if (kind == 5) {
            // A picture: a thumbnail, cover-cropped, a season's photograph (its theme,
            // 0 to 3) or its plain fade (4 to 7), a board picture (8 on, sixteen a theme:
            // its own raised board whole, then its wood's, stone's, and carved board's
            // corner; then the pieces Matching, Classic, and the board on its table, each in
            // the four materials), the theme shown's photograph (-2) or fade (-3) or board
            // picture (-16 - j for its j); for -1 a faint glow tint, and for -8 white at 6%
            // (the flat board's). The slots are 8 across (scene::THUMB_COLS), 9 down.
            float a = cover(box(p, c, h, r)) * v_color.a;
            int k = int(v_look.z);
            if (k == -2) k = theme_index();
            if (k == -3) k = theme_index() + 4;
            if (k <= -16 && k >= -31) k = 8 + 16 * theme_index() + (-16 - k);
            vec2 t = (p - v_rect.xy) / v_rect.zw;
            if (k == -1) a *= 0.23;
            if (k == -8) a *= 0.06;
            vec2 cell = vec2(float(k % 8) + t.x, float(k / 8) + t.y) / vec2(8.0, 9.0);
            vec3 pc = k >= 0 ? texture(thumbs, cell).rgb
                             : k == -1 ? mix(vec3(1.0), glow.rgb, 0.78) : vec3(1.0);
            result = vec4(pc * a, a);
            return;
        }
        if (kind == 4) {
            // A glyph: the atlas's coverage (R8) over the quad, in the text color, its own
            // (extra.z's 1), or the glow color (its 0.5, gui::GLOW_TEXT).
            vec2 t = (p - v_rect.xy) / v_rect.zw;
            float a = texture(atlas, mix(v_look.yz, vec2(v_look.w, v_extra.y), t)).r * v_color.a;
            float tint = mod(v_extra.z, 2.0);
            result = vec4((tint > 0.75 ? v_color.rgb : tint > 0.25 ? glow.rgb : text.rgb) * a, a);
            return;
        }
        if (kind == 7) {
            // A hold's ring: a 4 dp outline (look.w dp, the keys' focus ring) just inside
            // the rect, filled clockwise from its top's middle as far as look.z, in the glow
            // color or the forced-capture red.
            float w = (v_look.w > 0.0 ? v_look.w : 4.0) * u;
            vec2 hh = h - 0.5 * w;
            float rr = max(r - 0.5 * w, 0.0);
            vec2 a = max(hh - rr, 0.0);
            float total = 4.0 * (a.x + a.y) + 6.2831853 * rr;
            float on = clamp((v_look.z * total - along(p - c, a, rr)) / u + 0.5, 0.0, 1.0);
            float al = cover(abs(box(p, c, hh, rr)) - 0.5 * w) * on;
            vec3 rc = v_extra.y > 0.5 ? vec3(1.0, 0.353, 0.29) : glow.rgb;
            result = vec4(rc * al, al);
            return;
        }
    #endif
    #ifdef UI_FACES
        if (kind == 8) {
            // A player's face: the badge (badge()), a man as on the board with its side
            // and short shadow, its top and side filling the disc. Lit, a 4 dp glow ring
            // and a 22 dp glow at 50% round the disc. The face for + is a faint disc with a
            // 2 dp border. color.a dims it (a picture another player has).
            float rad = 0.5 * min(v_rect.z, v_rect.w);
            float d = length(p - c) - rad;
            float fa = v_color.a;
            int k = int(v_look.z);
            if (v_look.w > 0.5) {
                over(glow.rgb, 0.5 * shadow(p, c, vec2(rad), rad, 0.0, 22.0 * u, 0.0) * fa);
                over(glow.rgb, cover(d - 4.0 * u) * fa);
            }
            if (k < 0) {
                over(vec3(1.0), 0.08 * cover(d) * fa);
                over(vec3(1.0), 0.35 * (cover(d) - cover(d + 2.0 * u)) * fa);
                result = acc;
                return;
            }
            // The man's side 0.12 of its radius deep, about a board piece's; its top
            // and side together the disc's height.
            float side = 0.12;
            float pr = rad / (1.0 + 0.5 * side);
            vec2 f = (p - c + vec2(0.0, 0.5 * side * pr)) / pr;
            float w = 1.0 / pr;
            float d0 = length(f - vec2(0.04, 0.25)) - 1.0;
            over(vec3(0.0), 0.4 * (1.0 - smoothstep(-0.32, 0.32, d0)) * fa);
            float d1 = length(f - vec2(0.0, 0.06 + side)) - 1.0;
            over(vec3(0.0), 0.3 * (1.0 - smoothstep(-0.08, 0.06, d1)) * fa);
            vec3 face = w_face.rgb;
            float sy = f.y - clamp(f.y, 0.0, side);
            float rim = sqrt(max(1.0 - f.x * f.x, 0.0));
            float foot = clamp((f.y - rim) / side, 0.0, 1.0);
            vec3 sc = face * face * 0.92 * (0.8 + 0.25 * rim) * (1.0 - 0.25 * foot);
            over(sc, clamp(0.5 - (length(vec2(f.x, sy)) - 1.0) / w, 0.0, 1.0) * fa);
            over(badge(k, f, w), clamp(0.5 - (length(f) - 1.0) / w, 0.0, 1.0) * fa);
            result = acc;
            return;
        }
    #endif
    #ifdef UI_BASE
        if (kind == 9) {
            // A floating button (the 3D board's camera): a dark disc with a white hairline
            // and a soft shadow, darker pressed, glowing lit; a dot of the glow color on its
            // rim at the upper right with look.z from 2.
            float rad = h.x;
            float d = length(p - c) - rad;
            float pr = v_look.w;
            int flags = int(v_look.z + 0.5);
            float sd = length(p - c - vec2(0.0, 2.0 * u)) - (rad - 3.0 * u);
            over(vec3(0.0), 0.5 * (1.0 - smoothstep(-8.0 * u, 8.0 * u, sd)) * (1.0 - cover(d)));
            float a = cover(d);
            over(vec3(0.0), (0.3 + 0.12 * pr) * a);
            // The mouse over it (extra.z, as a glass tile's): lit, its glow a little
            // brighter; else the glow at 8% and a 1 dp glow border at 40%.
            float hv = v_extra.z;
            bool on = flags % 2 == 1;
            over(glow.rgb, ((on ? 0.3 : 0.0) + (on ? 0.06 : 0.08) * hv) * a);
            over(vec3(1.0), 0.22 * (a - cover(d + 1.0)));
            if (!on) over(glow.rgb, 0.4 * hv * (a - cover(d + u)));
            if (flags >= 2) {
                float dd = length(p - c - vec2(0.7071, -0.7071) * (rad - 2.0 * u)) - 4.0 * u;
                over(vec3(0.0), 0.35 * cover(dd - u));
                over(glow.rgb, cover(dd));
            }
            result = acc;
            return;
        }
        if (kind == 6) {
            // A small board at the start: the theme's squares, rounded corners, and
            // men on the first rows of each side, discs 76% of a square.
            float a = cover(box(p, c, h, r)) * v_color.a;
            float n = v_look.z;
            vec2 q = (p - v_rect.xy) / v_rect.zw * n;
            vec2 cell = floor(q);
            float row = n - 1.0 - cell.y;
            bool dk = mod(cell.x + row, 2.0) < 0.5;
            vec3 s = dk ? dark.rgb : light.rgb;
            if (dk && (row < v_look.w || row >= n - v_look.w)) {
                float d = (length(fract(q) - 0.5) - 0.38) * v_rect.z / n;
                s = mix(s, row < v_look.w ? w_face.rgb : b_face.rgb, cover(d));
            }
            result = vec4(s * a, a);
            return;
        }
        // A plain rounded rect, in its color or (look.z 1) the glow color.
        float a = cover(box(p, c, h, r)) * v_color.a;
        result = vec4((v_look.z > 0.5 ? glow.rgb : v_color.rgb) * a, a);
    #else
        result = vec4(0.0);
    #endif
    }
    // Each quad as its kind draws it, faded with its layer (a screen in a transition), and
    // in a transition hidden where the board passes, unless it lies on the board (a win's
    // card, extra.z from 2).
    void main() {
        shade();
        result *= 1.0 - v_extra.w;
        if (mod(v_extra.z, 8.0) > 3.5) {
            vec2 ch = 0.5 * clip.zw;
            result *= cover(box(v_px, clip.xy + ch, ch, 0.0));
        }
        if (v_extra.z > 7.5) {
            vec2 ph = 0.5 * page_clip.zw;
            result *= cover(box(v_px, page_clip.xy + ph, ph, 0.0));
        }
        if (hole.z > 0.0 && mod(v_extra.z, 4.0) < 1.5) {
            vec2 h = 0.5 * vec2(hole.z, screen.w > 0.0 ? screen.w : hole.z);
            result *= 1.0 - cover(box(v_px, hole.xy + h, h, hole.w));
        }
    }
    """;

struct Gpu {
    pipelines: gfx::Pipeline[3],  // the base kinds, the icons, the faces (FRAG)
    quads:     gfx::Buffer,
    compose:   gfx::Pipeline,
}

fn init(g: Gpu&) {
    let vert = embed_shader("vert", draw_gpu::SHARED_BLOCK, VERT);
    let desc = gfx::PipelineDesc { blend: gfx::BLEND_PREMULTIPLIED };
    g = Gpu {
        pipelines: [gfx::pipeline(vert, embed_shader("frag", BASE, shaders::FADE_FN, draw_gpu::THEME_BLOCK, draw_gpu::SHARED_BLOCK,
                                                     draw_gpu::MAN_BLOCK, FRAG), desc),
                    gfx::pipeline(vert, embed_shader("frag", ICONS, shaders::FADE_FN, draw_gpu::THEME_BLOCK, draw_gpu::SHARED_BLOCK,
                                                     draw_gpu::MAN_BLOCK, FRAG), desc),
                    gfx::pipeline(vert, embed_shader("frag", FACES, shaders::FADE_FN, draw_gpu::THEME_BLOCK, draw_gpu::SHARED_BLOCK,
                                                     draw_gpu::MAN_BLOCK, FRAG), desc)],
        quads:   gfx::Buffer { 0 },
        compose: gfx::pipeline(gpu::full_vert(), embed_shader("frag", COMPOSE_FRAG), desc),
    };
}

// The quads' buffer, as large as the widgets' array.
fn buffers(g: Gpu&, all: const gui::Quad[:]) { g.quads = gfx::buffer(gfx::BUFFER_STORAGE, bytes_of(all)); }

// The first n of `all` into the buffer when they `changed`; it keeps them otherwise.
fn upload(g: Gpu&, all: const gui::Quad[:], n: i64, changed: bool) {
    if changed { gfx::update_buffer(g.quads, bytes_of(all[..n])); }
}

// A pass into the kept layer, cleared to nothing, and its end.
fn begin_layer(g: Gpu&, layer: gpu::Texture) { gfx::begin_pass(layer, gfx::Texture { 0 }, float4 { 0.0, 0.0, 0.0, 0.0 }); }
fn end_layer(g: Gpu&) { gfx::end_pass(); }

// The kept layer laid over the open pass.
fn compose_layer(g: Gpu&, layer: gpu::Texture, sampler: gpu::Sampler) {
    gfx::bind(g.compose);
    gfx::bind_texture(gfx::FRAGMENT, 0, layer, sampler);
    gfx::draw(3);
}

// The vertex shader's Run block: the run's first quad, added to gl_InstanceIndex. Each run
// draws from instance 0, since Direct3D 12's SV_InstanceID leaves out a draw's first
// instance where Vulkan's gl_InstanceIndex counts from it.
struct QuadRun { first: f32, pad 12 }

// `count` quads from `first`, all drawn by pipeline p, in the open pass.
fn run(g: Gpu&, p: i64, first: i64, count: i64, s: scene::Scene&, t: theme::Theme, view: widgets::View,
       atlas: gpu::Texture, thumbs: gpu::Texture, badges: gpu::Texture) {
    gfx::bind(g.pipelines[p]);
    gfx::bind_storage_buffer(gfx::VERTEX, 0, g.quads);
    gfx::uniforms(gfx::VERTEX, 0, view);
    gfx::uniforms(gfx::VERTEX, 1, QuadRun { first: first });
    gfx::uniforms(gfx::FRAGMENT, 0, t);
    gfx::uniforms(gfx::FRAGMENT, 1, view);
    gfx::bind_texture(gfx::FRAGMENT, 0, s.glass, s.sampler);
    gfx::bind_texture(gfx::FRAGMENT, 1, atlas, s.sampler);
    gfx::bind_texture(gfx::FRAGMENT, 2, thumbs, s.sampler);
    gfx::bind_texture(gfx::FRAGMENT, 3, badges, s.sampler);
    gfx::draw_instanced(6, count);
}
