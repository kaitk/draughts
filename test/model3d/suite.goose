// The sitting group's boxes (mesh::suite_boxes, task 148): the numbers ROOM_FRAG's
// reflections repeat from them (suite_between's SUITE_* and SETTEE_* constants, read from the
// shader's source) against the model's, so the two can't drift apart, and the bounds round
// them holding every box.
import std;
import vec;
import math;
import os;
import model3d from "../../src/model3d";

// The shader's source from the checkout's root (a run through TinyCC) or from
// build/test/model3d/suite under it (a built run).
let SHADER = "src/render3d/shaders/room.goose";
let SHADER_BUILT = "../../../../src/render3d/shaders/room.goose";

// The numbers of `const vec4 NAME = vec4(...)` (or vec3) in the shader's text, up to `want`.
fn shader_numbers(text: const u8[:], name: const u8[:], want: i64) -> f32[4], bool {
    var out: f32[4]  = [0.0; 4];
    var key: u8[>..] = [];
    format(key, " ", name, " = ");
    var at = -1;
    for i in text.len - key.len {
        if text[i..i + key.len] == key[..] {
            at = i;
            break;
        }
    }
    guard at >= 0 else { return out, false; }
    var i = at;
    while i < text.len && text[i] != '(' { i++; }
    var j = i;
    while j < text.len && text[j] != ')' { j++; }
    var n = 0;
    for part in split(text[i + 1..j], ",") {
        guard n < want else { break; }
        let v, ok = parse_flt(trim(part));
        guard ok else { return out, false; }
        out[n] = v as f32;
        n++;
    }
    return out, n == want;
}

fn check(text: const u8[:], name: const u8[:], want: float4, count: i64) {
    let got, ok = shader_numbers(text, name, count);
    let w: f32[4] = [want.x, want.y, want.z, want.w];
    var same = ok;
    for c in count { if abs(got[c] - w[c]) > 0.0005 { same = false; } }
    if same { print("  ", name, " matches the model") }
    else { print("  ", name, " WRONG: the shader's ", got[0], ", ", got[1], ", ", got[2], ", ", got[3], ", the model's ", w[0], ", ", w[1],
                 ", ", w[2], ", ", w[3]) }
}

fn main() {
    var text: u8[>..] = [];
    let read = read_file(SHADER, text) || read_file(SHADER_BUILT, text);
    print("the shader read: ", read);
    let b = mesh::suite_boxes();
    for x, i in b {
        print("box ", i, ": at ", x.at.x, ", ", x.at.y, ", facing ", floor(x.fwd.x * 1000.0 + 0.5) / 1000.0, ", ",
              floor(x.fwd.y * 1000.0 + 0.5) / 1000.0, ", solid ", x.solid);
    }
    // The settee's (boxes 4 and 5) face the window wall, so their plan boxes are their own
    // moved to where it stands.
    let st = b[4].at;
    check(text[..], "SETTEE_SEAT", float4 { st.x + b[4].lo.x, st.y + b[4].lo.y, st.x + b[4].hi.x, st.y + b[4].hi.y }, 4);
    check(text[..], "SETTEE_BACK", float4 { st.x + b[5].lo.x, st.y + b[5].lo.y, st.x + b[5].hi.x, st.y + b[5].hi.y }, 4);
    check(text[..], "SETTEE_UP", float4 { b[4].lo.z, b[4].hi.z, b[5].lo.z, b[5].hi.z }, 4);
    check(text[..], "SUITE_ARMS", float4 { b[0].at.x, b[0].at.y, b[2].at.x, b[2].at.y }, 4);
    check(text[..], "SUITE_TURNS", float4 { b[0].fwd.x, b[0].fwd.y, b[2].fwd.x, b[2].fwd.y }, 4);
    check(text[..], "SUITE_SEAT", float4 { b[0].lo.x, b[0].lo.y, b[0].hi.x, b[0].hi.y }, 4);
    check(text[..], "SUITE_BACK", float4 { b[1].lo.x, b[1].lo.y, b[1].hi.x, b[1].hi.y }, 4);
    check(text[..], "SUITE_UP", float4 { b[0].lo.z, b[0].hi.z, b[1].lo.z, b[1].hi.z }, 4);
    // The bounds hold every armchair's and the settee's box, a centimetre spare at most.
    var lo = float3 { 1e9, 1e9, 1e9 };
    var hi = float3 { -1e9, -1e9, -1e9 };
    for k in 6 {
        let x = b[k];
        let right = float2 { x.fwd.y, -x.fwd.x };
        for c in 4 {
            let u = if c % 2 == 0 { x.lo.x } else { x.hi.x };
            let v = if c / 2 == 0 { x.lo.y } else { x.hi.y };
            let q = x.at + right * u + x.fwd * v;
            lo = float3 { min(lo.x, q.x), min(lo.y, q.y), min(lo.z, x.lo.z) };
            hi = float3 { max(hi.x, q.x), max(hi.y, q.y), max(hi.z, x.hi.z) };
        }
    }
    let got_lo, ok_lo = shader_numbers(text[..], "SUITE_LO", 3);
    let got_hi, ok_hi = shader_numbers(text[..], "SUITE_HI", 3);
    let holds = ok_lo && ok_hi && got_lo[0] <= lo.x && got_lo[1] <= lo.y && got_lo[2] <= lo.z && got_hi[0] >= hi.x && got_hi[1] >= hi.y
                && got_hi[2] >= hi.z;
    let snug = got_lo[0] > lo.x - 0.03 && got_lo[1] > lo.y - 0.03 && got_hi[0] < hi.x + 0.03 && got_hi[1] < hi.y + 0.03;
    print("  SUITE_LO and SUITE_HI", if holds && snug { " hold the boxes" } else { " WRONG" });
}
