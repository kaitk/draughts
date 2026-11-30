# The light tuner's camera on a Cycles render: the picture `--light physical` would make of
# Cycles' light, for side-by-side comparisons where only the light differs (task 122).
#
#   python3 tools/blender/app_camera.py LIGHT --log TUNER_LOG --out OUT.png
#       [--ev EV | --exposure K] [--units U] [--grade autumn|none] [--white R,G,B]
#       [--look SLOPE,OFFSET,POWER] [--saturation S] [--adapt none|blur|edge|fusion] [--adapt-knee K]
#       [--adapt-share S] [--glow] [--compare TUNER.png]
#
# LIGHT is Cycles' combined light: scene.py's OUT-combined.npy, an .npz with `comb`, or the
# EXR itself (read through Blender's own Python, which has OpenImageIO; $BLENDER_PYTHON or
# the first under /Applications/Blender.app). Or the tuner's own linear light from
# `--tone-probe K` shots, `--probe K:PNG,K:PNG,...` in place of LIGHT: each pixel from the
# largest K under white, so the darks keep their levels (64, 4 and 0.0625 cover the room).
#
# The camera: the tuner's log line "the camera's meter M, its exposure K over Frame's F: EV E"
# (--log) gives the exposure. The tuner's linear light (the HDR target) is the light times
# F (Frame's exposure and the room's), so a probe is exposed by K, and Cycles' light by
# U × 2^E. U, Cycles' radiance in the light's units, is 1 (--units): the export gives Cycles
# the sun's irradiance as the shaders' sun.light, and on the sunlit door (matt paint) the
# tuner's sun alone (--baked 0,0,0,0) is 1.060 of Cycles' direct light in the reference view
# and 1.053 in a second, its colour equal (R/G 2.02, B/G 0.22 against 0.23): task 122's
# 0.95, the panes' Fresnel at the slant that only Cycles has (2026-11-27). Coated surfaces
# differ by their coats, not the units (the floor 1.13 to 1.25, the stove 1.20 to 1.24).
# The season's grade (render3d::GRADES, copied below: change both together) or the flags.
#
# Then HDR_TONE_FRAG's camera_curve and agx (src/render3d/shaders/passes.goose), in its
# order: light × exposure; the local adaptation's gain (--adapt edge, as the tuner's --light
# physical); × the white's gains; Rec.709 into AgX's inset; log2 over 0.18's -10 to +6.5
# stops; the degree-8 polynomial; (v × slope + offset) ^ power; the saturation round the
# luminance; ^2.4; AgX's outset into Rec.709; sRGB; 8 bits. The glow only roughly (--glow;
# strength 0.006 over AgX's white, at most 3 levels in the reference view, the sun's in its
# view; --glow 0,16,8,0.65 turns it off in the tuner). Not ported: the eye's veil (off as
# made), the dither (half a level) and SMAA, which runs on the 8-bit picture (shoot the tuner
# with --aa msaa to compare like for like at the edges).
#
# --compare prints the levels against the tuner's own shot. The port's check: the tuner's
# probes (64, 4, 0.0625; --aa msaa, glow off) through this give its shot within 0.30 levels
# on average, 4 at most, in the reference and close views (build/notes/app-camera/).
import argparse
import glob
import os
import re
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

# render3d::GRADES by season: the white's gains, slope, offset, power, saturation (its ev is in
# the tuner's exposure already).
GRADES = {"autumn": ((1.0, 1.0, 1.0), (1.0, 0.0, 0.78), 1.0), "none": ((1.0, 1.0, 1.0), (1.0, 0.0, 1.0), 1.0)}
UNITS = 1.0

# HDR_TONE_FRAG's agx, its numbers as the shader writes them. PRE and POST as rows (the shader
# sums columns).
PRE = np.array([[0.5448147, 0.3737874, 0.0813979], [0.1404170, 0.7541376, 0.1054455], [0.0888104, 0.1788717, 0.7323179]])
POST = np.array([[1.9648874, -0.8559884, -0.1088990], [-0.2993134, 1.3263980, -0.0270846], [-0.1643526, -0.2381840, 1.4025366]])
POLY = [-0.008484016, 0.8965809, -15.11457, 131.6423, -557.5602, 1276.883, -1578.567, 990.8947, -248.0705]
LUMA = np.array([0.2126, 0.7152, 0.0722])


def agx(c, white, look, saturation):
    c = (c * np.asarray(white, np.float64)) @ PRE.T
    t = np.clip((np.log2(np.maximum(c, 1e-10)) + 12.47393) * (1.0 / 16.5), 0.0, 1.0)
    v = np.zeros_like(t)
    for p in reversed(POLY):
        v = v * t + p
    slope, offset, power = look
    v = np.maximum(v * slope + offset, 0.0) ** power
    lum = (v @ LUMA)[..., None]
    v = np.maximum(lum + saturation * (v - lum), 0.0) ** 2.4
    return v @ POST.T


# Local adaptation (--adapt, render3d::LocalAdapt; shaders::ADAPT_FRAG and HDR_TONE_FRAG's
# adapt_gain, kept the same): the camera eases its exposure where a region is far over the room,
# as an eye adapts to where it looks. The base is the picture's log2 luminance over grey, capped
# at ADAPT_CAP stops (the sun's disc doesn't drive it): a quarter of the picture first (each
# 4 x 4 block the mean of its four 2 x 2 blocks' stops), then halved three times with a 1 3 3 1
# tent, to a 32nd. "edge" reads its 3 x 3 texels round the pixel weighted by a tent and by how
# near each is to the pixel's own stops (a joint bilateral upsample: a window's sky takes the
# sky's texels, its bars the room's), the bilinear base as a floor; "blur" reads it bilinear.
# Over the knee (stops over grey) the base is taken down by the share: a region 4 stops over
# the knee at share 0.75 shows 1 over. The glow's pick takes the light before it (--adapt-glow
# raw, the tuner's since 2026-11-29) or the bilinear base's gain (adapted). "fusion"
# is Mertens' exposure fusion of the room's exposure and others, blended by how well each
# exposes a pixel over Laplacian pyramids (build/notes/view-out/'s option A3, not in the app).
ADAPT_CAP = 9.0


def down2(a):
    h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
    a = a[:h, :w]
    return 0.25 * (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2])


def blur121(a):
    p = np.pad(a, [(1, 1), (1, 1)] + [(0, 0)] * (a.ndim - 2), mode="edge")
    a = 0.25 * p[:-2] + 0.5 * p[1:-1] + 0.25 * p[2:]
    return 0.25 * a[:, :-2] + 0.5 * a[:, 1:-1] + 0.25 * a[:, 2:]


def down_tent(a):
    # Halved with a 1 3 3 1 tent (ADAPT_FRAG's four bilinear taps 0.75 of a texel out).
    def axis(x):
        n = x.shape[0] // 2
        p = np.concatenate([x[:1], x, x[-1:]])
        return (p[0:2 * n:2] + 3 * p[1:2 * n + 1:2] + 3 * p[2:2 * n + 2:2] + p[3:2 * n + 3:2]) / 8.0
    return axis(axis(a).T).T


def adapt_base(c, mode, sigma=1.0):
    y = c @ LUMA
    stops = lambda v: np.clip(np.log2(np.maximum(v / 0.18, 1e-12)), -12.0, ADAPT_CAP)
    q = down2(stops(down2(y)))
    for _ in range(3):
        q = down_tent(q)
    H, W = y.shape
    h, w = q.shape
    u = (np.arange(W) + 0.5) * w / W - 0.5
    v = (np.arange(H) + 0.5) * h / H - 0.5
    plain = upsample(q, (H, W))
    if mode == "blur":
        return plain
    l = stops(y)
    ic, jc = np.floor(u + 0.5).astype(int), np.floor(v + 0.5).astype(int)
    num = np.zeros_like(l)
    den = np.zeros_like(l)
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            i, j = np.clip(ic + di, 0, w - 1), np.clip(jc + dj, 0, h - 1)
            b = q[j][:, i]
            ws = (np.maximum(1.5 - np.abs(ic + di - u), 0.0)[None, :] * np.maximum(1.5 - np.abs(jc + dj - v), 0.0)[:, None])
            wr = np.exp(-0.5 * ((l - b) / sigma) ** 2)
            num += ws * wr * b
            den += ws * wr
    return (num + 1e-3 * plain) / (den + 1e-3)


def gain_of(b, knee, share):
    x = b - knee
    over = np.where(x > 1.0, x, np.where(x > -1.0, (x + 1.0) ** 2 / 4.0, 0.0))
    return 2.0 ** (-share * over)


def adapt_gain(c, mode, knee, share, sigma=1.0):
    b = adapt_base(c, mode, sigma)
    return gain_of(b, knee, share), b


def laplacian(a, n):
    g = [a]
    for _ in range(n):
        g.append(blur121(down2(g[-1])))
    out = []
    for k in range(n):
        up = upsample(g[k + 1], g[k].shape)
        out.append(g[k] - up)
    out.append(g[n])
    return out, g


def upsample(a, shape):
    H, W = shape[:2]
    h, w = a.shape[:2]
    u = np.clip((np.arange(W) + 0.5) * w / W - 0.5, 0, w - 1)
    v = np.clip((np.arange(H) + 0.5) * h / H - 0.5, 0, h - 1)
    i0, j0 = np.floor(u).astype(int), np.floor(v).astype(int)
    i1, j1 = np.minimum(i0 + 1, w - 1), np.minimum(j0 + 1, h - 1)
    fu, fv = (u - i0)[None, :], (v - j0)[:, None]
    if a.ndim == 3:
        fu, fv = fu[..., None], fv[..., None]
    return (a[j0][:, i0] * (1 - fu) * (1 - fv) + a[j0][:, i1] * fu * (1 - fv)
            + a[j1][:, i0] * (1 - fu) * fv + a[j1][:, i1] * fu * fv)


def fusion(c, stops, tone, levels=7):
    pics = [tone(c * 2.0 ** -s) for s in stops]                   # display-referred, 0..1
    ws = [np.exp(-0.5 * (((encode(p) @ LUMA) - 0.5) / 0.2) ** 2) + 1e-6 for p in pics]
    total = sum(ws)
    out = None
    for p, w in zip(pics, ws):
        lp, _ = laplacian(encode(p), levels)
        _, gw = laplacian(w / total, levels)
        part = [a * b[..., None] for a, b in zip(lp, gw)]
        out = part if out is None else [o + x for o, x in zip(out, part)]
    r = out[-1]
    for k in range(levels - 1, -1, -1):
        r = upsample(r, out[k].shape) + out[k]
    return decode(np.clip(r, 0.0, 1.0))


# HDR_TONE_FRAG's glow, roughly (render3d::glow_pass): the light over the threshold picked into
# a quarter of the picture, halved down GLOW_LEVELS levels, each widened back over the one
# above by the reach. For the sun's view; the glow moves the room's views 3 levels at most.
def glow(c, strength=0.006, threshold=16.0, knee=8.0, reach=0.65, levels=6, cap=60000.0, gain=None):
    t = np.minimum(c * (1.0 if gain is None else gain[..., None]), cap)
    bright = t.max(axis=2, keepdims=True)
    soft = np.clip(bright - threshold + knee, 0.0, 2.0 * knee) ** 2 / (4.0 * knee)
    pick = t * (np.maximum(soft, bright - threshold) / np.maximum(bright, 1e-4))
    g = [blur121(down2(down2(pick)))]
    for _ in range(levels - 1):
        g.append(blur121(down2(g[-1])))
    r = g[-1]
    for k in range(levels - 2, -1, -1):
        r = (1 - reach) * g[k] + reach * upsample(r, g[k].shape)
    return strength * upsample(r, c.shape)


def encode(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c < 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def decode(s):
    return np.where(s <= 0.04045, s / 12.92, ((s + 0.055) / 1.055) ** 2.4)


def blender_python():
    if os.environ.get("BLENDER_PYTHON"):
        return os.environ["BLENDER_PYTHON"]
    found = sorted(glob.glob("/Applications/Blender.app/Contents/Resources/*/python/bin/python3*"))
    if not found:
        sys.exit("app_camera: no Blender Python for the EXR; set BLENDER_PYTHON or pass scene.py's -combined.npy")
    return found[-1]


# The EXR's combined layer (a multilayer EXR is multipart: a pass a part), as scene.py reads it.
READ_EXR = """
import sys, numpy as np, OpenImageIO as oiio
inp = oiio.ImageInput.open(sys.argv[1]); part = 0
while inp.seek_subimage(part, 0):
    s = inp.spec(); names = list(s.channelnames)
    if 'Combined.R' in [n.split('.', 1)[-1] for n in names] or any(n.endswith('Combined.R') for n in names):
        k = [i for i, n in enumerate(names) if n.endswith('Combined.R')][0]
        px = np.asarray(inp.read_image(oiio.FLOAT)).reshape(s.height, s.width, s.nchannels)
        np.save(sys.argv[2], px[:, :, k:k + 3].astype(np.float32)); sys.exit(0)
    part += 1
sys.exit('no Combined layer')
"""


def cycles_light(path):
    if path.endswith(".npy"):
        return np.load(path).astype(np.float64)
    if path.endswith(".npz"):
        return np.load(path)["comb"].astype(np.float64)
    with tempfile.TemporaryDirectory() as d:
        out = os.path.join(d, "combined.npy")
        subprocess.run([blender_python(), "-c", READ_EXR, path, out], check=True)
        return np.load(out).astype(np.float64)


def merge_probes(spec):
    # Each pixel from the largest K whose reading is under white (250 of 255).
    pairs = sorted(((float(a), b) for a, b in (s.split(":", 1) for s in spec.split(","))), reverse=True)
    light, done = None, None
    for k, path in pairs:
        s = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0
        lin = decode(s) / k
        if light is None:
            light, done = lin, s.max(axis=2) < 250 / 255.0
        else:
            light = np.where(done[..., None], light, lin)
            done = done | (s.max(axis=2) < 250 / 255.0)
    return light


def tuner_camera(log):
    m = re.search(r"its exposure ([-0-9.e]+) over Frame's ([-0-9.e]+): EV ([-0-9.e]+)", open(log).read())
    if not m:
        sys.exit(f"app_camera: no camera line in {log} (the tuner prints it under --light physical)")
    return float(m.group(1)), float(m.group(3))


def floats(s, n):
    v = [float(x) for x in s.split(",")]
    assert len(v) == n, s
    return v


def main():
    a = argparse.ArgumentParser(description="The light tuner's camera on a Cycles render (see the header).")
    a.add_argument("light", nargs="?", help="Cycles' combined light: -combined.npy, .npz or .exr")
    a.add_argument("--probe", help="K:PNG,... the tuner's --tone-probe shots in place of LIGHT")
    a.add_argument("--log", help="the tuner's log, for its exposure")
    a.add_argument("--ev", type=float, help="the camera's EV (the log's 'EV'), for Cycles' light")
    a.add_argument("--exposure", type=float, help="the tone pass's exposure (the log's 'its exposure'), for probes")
    a.add_argument("--units", type=float, default=UNITS, help="Cycles' radiance in the tuner's light's units (1)")
    a.add_argument("--grade", default="autumn", choices=sorted(GRADES))
    a.add_argument("--white", help="R,G,B the white balance's gains (the grade's)")
    a.add_argument("--look", help="SLOPE,OFFSET,POWER on AgX's curve (the grade's; --grade-ev's picks change POWER)")
    a.add_argument("--saturation", type=float)
    a.add_argument("--adapt", default="none", choices=["none", "blur", "edge", "fusion"],
                   help="local adaptation (see ADAPT_CAP's comment)")
    a.add_argument("--adapt-knee", type=float, default=4.0, help="stops over grey where it starts (4)")
    a.add_argument("--adapt-share", type=float, default=0.75, help="the share of the stops over the knee taken off (0.75)")
    a.add_argument("--adapt-stops", default="0,2.5,5", help="fusion's exposures, stops under the room's")
    a.add_argument("--glow", action="store_true", help="add the glow, roughly (render3d::glow_pass)")
    a.add_argument("--adapt-glow", default="raw", choices=["raw", "adapted"],
                   help="the glow picked from the light before the adaptation (raw, the tuner's) or after")
    a.add_argument("--out", required=True)
    a.add_argument("--compare", help="the tuner's shot: print the levels against it")
    f = a.parse_args()
    if (f.light is None) == (f.probe is None):
        sys.exit("app_camera: give Cycles' LIGHT or --probe")
    k, ev = tuner_camera(f.log) if f.log else (None, None)
    k = f.exposure if f.exposure is not None else k
    ev = f.ev if f.ev is not None else ev
    if f.probe:
        if k is None:
            sys.exit("app_camera: --probe needs --log or --exposure")
        c = merge_probes(f.probe) * k
    else:
        if ev is None:
            sys.exit("app_camera: Cycles' light needs --log or --ev")
        c = np.maximum(cycles_light(f.light), 0.0) * f.units * 2.0 ** ev
    white, look, saturation = GRADES[f.grade]
    white = floats(f.white, 3) if f.white else white
    look = floats(f.look, 3) if f.look else look
    saturation = f.saturation if f.saturation is not None else saturation
    seen = c
    if f.adapt in ("blur", "edge"):
        seen = c * adapt_gain(c, f.adapt, f.adapt_knee, f.adapt_share)[0][..., None]
    if f.glow:
        g = gain_of(adapt_base(c, "blur"), f.adapt_knee, f.adapt_share) if f.adapt in ("blur", "edge") and f.adapt_glow == "adapted" else None
        seen = seen + glow(c, gain=g)
    c = seen
    if f.adapt == "fusion":
        shown = fusion(c, [float(s) for s in f.adapt_stops.split(",")], lambda x: agx(x, white, look, saturation))
    else:
        shown = agx(c, white, look, saturation)
    pic = np.rint(encode(shown) * 255.0).astype(np.uint8)
    Image.fromarray(pic).save(f.out)
    print(f"{f.out}: exposure {'%.4f' % k if f.probe else '2^%.4f × %.3f' % (ev, f.units)}, white {tuple(white)}, "
          f"look {tuple(look)}, saturation {saturation}")
    if f.compare:
        ref = np.asarray(Image.open(f.compare).convert("RGB")).astype(np.int32)
        d = np.abs(pic.astype(np.int32) - ref)
        print(f"against {f.compare}: mean {d.mean():.3f} levels, p99 {np.percentile(d, 99):.0f}, "
              f"p99.9 {np.percentile(d, 99.9):.0f}, max {d.max()}, within 2: {100 * (d.max(axis=2) <= 2).mean():.2f}%")


if __name__ == "__main__":
    main()
