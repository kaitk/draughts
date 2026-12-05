#!/usr/bin/env python3
"""Makes the library stove's ornament atlas, the relief of its egg bands, frieze and waist,
and its crest.

    python3 -I tools/materials/stove_ornament.py OUT_DIR [--preview [--ref LIBRARY_STOVE_03]]

Each band's cell is one repeat, drawn as heights in metres on its own grid: stems as
rounded tubes along curves, petals and eggs as domes, acanthus leaves as broad blades along
a bent midrib, their edges cut into fleshy lobes with rolled ends, rosettes as two offset
rings of cupped petals round a beaded boss. Parts combine by a soft maximum so overlaps
read, the heights are softened by a texel, and the slopes and the cavity are taken from
them. The crest is drawn the same way, a half from the middle out (crest()).

After library-stove-03's frieze, cornice and crest (local, design/manor/pieces/, not in
git) and the round-2 design (build/notes/stove-2/): the bands read for what each is made
of and its rhythm, not traced; the crest's parts placed from -03's pixels.

Writes stove_ornament.png, 1024 x 1280 RGBA8, the cells at fixed places (room_shell's
CELL_s, ROOM_FRAG's): R and G the height's slopes along the band and up it (metres a
metre, SLOPE full scale, 128 flat; the crest's cells its whole normal instead, its parts
along and up), B the height (DEPTH at 255; the crest's CREST_DEPTH), A the cavity, where
the glaze pools (1 deepest). Rows 512 to 1023 of the first 256 columns
stay empty: the doors' handle's relief goes there at startup (door_handle.goose). And
stove_crest.bin, the crest's two layers on its meshes' grid (crest_bytes()).
--preview also writes stove_ornament_lit.png, the atlas lit from the upper left, and
stove_crest_lit.png, the crest lit, over -03's when --ref names it.
"""

import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

SIDE = 1024
ROWS = 1280
SLOPE = 2.5        # the slopes' full scale, metres a metre
DEPTH = 0.02       # the height at 255, metres

# A cell: name -> (x, y, w, h) in atlas texels, its top row first; and its size in metres
# (along the band, up it). The ovolos' heights are their profiles' arc lengths
# (stove.goose's cornice_profile).
CELLS = {
    'frieze': (0, 0, 1024, 448),
    'spray': (256, 448, 512, 448),
    'egg_large': (768, 448, 256, 256),
    'egg_small': (768, 704, 128, 128),
    'eggs': (896, 704, 128, 128),
    'leaf': (256, 896, 512, 128),
    'crest': (0, 1024, 512, 256),
    'lip': (512, 1024, 512, 256),
}


def swell_arc(d0, h0, d1, h1, bulge, steps):
    """The arc length of stove.goose's swell from (d0, h0) to (d1, h1)."""
    pts = [(d0, h0)]
    for i in range(1, steps + 1):
        a = math.pi * (i / steps - 0.5)
        f = 0.5 + 0.5 * math.sin(a)
        pts.append((d0 + (d1 - d0) * f + bulge * math.cos(a), h0 + (h1 - h0) * f))
    return sum(math.dist(pts[k - 1], pts[k]) for k in range(1, len(pts)))


METRES = {
    'frieze': (0.32, 0.14),
    'spray': (0.24, 0.14),
    'egg_large': (0.04, swell_arc(0.042, 3.222, 0.060, 3.272, 0.016, 10)),
    'egg_small': (0.025, swell_arc(0.096, 3.330, 0.108, 3.362, 0.010, 10)),
    'eggs': (0.02, swell_arc(0.014, 3.020, 0.016, 3.050, 0.008, 8)),
    'leaf': (0.14, 0.058),
}


class Cell:
    """A cell's grid in metres, x along from its left edge, y up from its foot, and its
    heights so far."""

    def __init__(self, name):
        _, _, w, h = CELLS[name]
        self.W, self.H = METRES[name]
        self.dx, self.dy = self.W / w, self.H / h
        xs = (np.arange(w) + 0.5) * self.dx
        ys = self.H - (np.arange(h) + 0.5) * self.dy
        self.X, self.Y = np.meshgrid(xs, ys)
        self.h = np.zeros((h, w))

    def add(self, part, k=0.0015):
        """Combines a part's heights by a soft maximum k metres wide."""
        a, b = self.h, part
        s = np.clip(1.0 - np.abs(a - b) / k, 0.0, None) * (np.minimum(a, b) > 0.0005)
        self.h = np.maximum(a, b) + 0.25 * k * s * s


def wrapped(cell, fn, *args, **kw):
    """A part drawn at its place and a cell either side, so the band repeats."""
    out = fn(cell.X, cell.Y, *args, **kw)
    for s in (-cell.W, cell.W):
        out = np.maximum(out, fn(cell.X - s, cell.Y, *args, **kw))
    return out


def dome(X, Y, c, a, b, depth, angle=0.0, power=0.5):
    """An elliptic dome at c, semi-axes a (along angle) and b, depth high."""
    ca, sa = math.cos(angle), math.sin(angle)
    u = (X - c[0]) * ca + (Y - c[1]) * sa
    v = -(X - c[0]) * sa + (Y - c[1]) * ca
    r2 = (u / a) ** 2 + (v / b) ** 2
    return depth * np.clip(1.0 - r2, 0.0, None) ** power


def windowed(margin):
    """Runs a part over only the texels within margin metres of its points' box."""
    def wrap(fn):
        def run(X, Y, pts, *args, **kw):
            pts = np.asarray(pts)
            xs, ys = X[0], Y[:, 0]
            cols = np.nonzero((xs > pts[:, 0].min() - margin) & (xs < pts[:, 0].max() + margin))[0]
            rows = np.nonzero((ys > pts[:, 1].min() - margin) & (ys < pts[:, 1].max() + margin))[0]
            out = np.zeros(X.shape)
            if len(cols) and len(rows):
                win = (slice(rows[0], rows[-1] + 1), slice(cols[0], cols[-1] + 1))
                out[win] = fn(X[win], Y[win], pts, *args, **kw)
            return out
        return run
    return wrap


def nearest(X, Y, pts):
    """Each texel's distance to the polyline pts and where along it (0 to 1)."""
    best = np.full(X.shape, np.inf)
    t_best = np.zeros(X.shape)
    seg = np.diff(pts, axis=0)
    lens = np.hypot(seg[:, 0], seg[:, 1])
    total = lens.sum()
    acc = 0.0
    for (ax, ay), (sx, sy), ln in zip(pts[:-1], seg, lens):
        t = np.clip(((X - ax) * sx + (Y - ay) * sy) / max(ln * ln, 1e-12), 0.0, 1.0)
        d = np.hypot(X - ax - t * sx, Y - ay - t * sy)
        closer = d < best
        best = np.where(closer, d, best)
        t_best = np.where(closer, (acc + t * ln) / total, t_best)
        acc += ln
    return best, t_best


@windowed(0.008)
def tube(X, Y, pts, w0, w1, depth):
    """A rounded stem along pts, w0 wide at its start tapering to w1 (half widths)."""
    d, t = nearest(X, Y, pts)
    w = w0 + (w1 - w0) * t
    return depth * np.sqrt(np.clip(1.0 - (d / w) ** 2, 0.0, None))


def bezier(p0, p1, p2, p3, n=48):
    t = np.linspace(0.0, 1.0, n)[:, None]
    return ((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3


def spiral(c, r0, r1, a0, turns, n=64):
    """A spiral round c from radius r0 at angle a0 in to r1, turns round (positive
    counter-clockwise)."""
    t = np.linspace(0.0, 1.0, n)
    a = a0 + 2 * math.pi * turns * t
    r = r0 + (r1 - r0) * t
    return np.stack([c[0] + r * np.cos(a), c[1] + r * np.sin(a)], axis=1)


@windowed(0.03)
def leaf(X, Y, pts, width, depth, lobes=4, curl=0.6, round_=False, roll=0.0):
    """A blade along the midrib pts: its half width swelling from the base to its tip, its
    edge lobed `lobes` times, a channel down its rib, its tip lifted by curl. Round, it is
    fleshy as -03's acanthus: widest past its middle, a blunt rounded end, and that end
    rolled over by `roll`, a swelling across it just short of the tip."""
    d, t = nearest(X, Y, pts)
    tc = np.clip(t, 0.0, 1.0)
    if round_:
        shape = np.sin(np.pi * (0.1 + 0.8 * tc ** 1.6)) ** 0.5
    else:
        shape = np.sin(np.pi * tc ** 0.75) ** 0.9
    lobe = 0.72 + 0.28 * np.abs(np.cos(np.pi * lobes * t)) ** 0.6 if lobes else 1.0
    w = width * shape * lobe + 1e-6
    q = d / w
    body = np.sqrt(np.clip(1.0 - q * q, 0.0, None))
    if round_:
        body = body ** 0.7 * (1.0 + roll * np.exp(-((tc - 0.84) / 0.13) ** 2))
    rib = np.exp(-(q / 0.18) ** 2)
    tip = 1.0 + curl * np.clip((t - 0.65) / 0.35, 0.0, 1.0) ** 2
    return depth * body * (0.6 + 0.4 * t) * tip * (1.0 - 0.25 * rib) * (q < 1.0)


def acanthus(X, Y, pts, width, depth, lobes=3, curl=0.6):
    """An acanthus leaf as -03 has it, after Meyer's figures: one broad blade along the
    midrib pts, its edge cut into `lobes` fleshy rounded lobes a side that lean toward the
    tip, each lobe's end rolled up, a pipe from the rib to each notch between them, and the
    blunt tip curled over by curl."""
    pts = np.asarray(pts)
    d, t = nearest(X, Y, pts)
    tc = np.clip(t, 0.0, 1.0)
    env = np.sin(np.pi * (0.06 + 0.88 * tc ** 0.85)) ** 0.55
    q0 = d / (width * env + 1e-6)
    # Each lobe's phase, leaning forward toward the edge, and its rounded bulge.
    ph = np.mod(tc ** 0.8 * lobes - 0.3 * np.clip(q0, 0.0, 1.3) + 0.15, 1.0)
    bulge = np.sin(np.pi * ph) ** 0.35
    w = width * env * (0.5 + 0.5 * bulge) + 1e-6
    q = d / w
    inside = q < 1.0
    body = np.sqrt(np.clip(1.0 - q * q, 0.0, None)) ** 0.6
    roll = 0.3 * np.sin(np.pi * ph) ** 2 * np.exp(-((q - 0.72) / 0.22) ** 2)
    pipe = 0.28 * np.exp(-((np.minimum(ph, 1.0 - ph)) / 0.07) ** 2) * np.clip((q - 0.2) / 0.2, 0.0, 1.0)
    rib = np.exp(-(q / 0.14) ** 2) * (tc < 0.9)
    tip = 1.0 + curl * np.exp(-((tc - 0.84) / 0.12) ** 2)
    return depth * (body + roll) * (0.65 + 0.35 * tc) * tip * (1.0 - pipe) * (1.0 - 0.22 * rib) * inside


@windowed(0.05)
def wave(X, Y, pts, widths, heights, lobes=(), leaf=False):
    """The scrollwork's body: a broad swelling band along pts (half widths and heights spread
    evenly along it) as a carved C- or S-scroll's: a thick rounded rim along its left edge,
    a broad hollow falling from it, a groove, and a smaller bead along its right edge; the
    rim the same edge all along, so through an S it runs round the outside of one curl and
    the inside of the next. Lobes as ribbon's, cutting an edge into leaves; a leaf's body
    swells between rim and bead where a wave's is hollow."""
    d, t = nearest_signed(X, Y, pts)
    tk = np.linspace(0, 1, len(widths))
    w0 = np.interp(t, tk, widths)
    hh = np.interp(t, tk, heights)
    w = w0.copy()
    roll = np.zeros_like(d)
    for t0, t1, n, amp, side in lobes:
        on = np.clip((t - t0) / (t1 - t0), 0, 1)
        win = np.sin(np.pi * on) ** 0.4
        q = np.clip(d * side / w0, 0, 1.6)
        ph = np.mod(on * n - 0.35 * q, 1.0)
        mine = (d * side) > 0
        w = np.where(mine, w * (1.0 + amp * win * (np.sin(np.pi * ph) ** 0.35 - 0.4)), w)
        roll += np.where(mine, win * np.sin(np.pi * ph) ** 2 * np.exp(-((q - 0.85) / 0.25) ** 2), 0)
    u = d / w
    inside = np.abs(u) < 1
    rim = np.sqrt(np.clip(1 - ((u - 0.66) / 0.34) ** 2, 0, None))
    hollow = np.minimum(0.3 + 0.42 * ((u + 0.15) / 0.66) ** 2, 0.78)
    if leaf:
        hollow = 0.9 * np.clip(1 - u * u, 0, None) ** 0.6 * (1 - 0.15 * np.exp(-(u / 0.1) ** 2))
    groove = 1 - 0.18 * np.exp(-((u + 0.55) / 0.06) ** 2)
    bead = 0.66 * np.sqrt(np.clip(1 - ((u + 0.82) / 0.18) ** 2, 0, None))
    section = np.maximum(np.maximum(rim, hollow * groove), bead)
    edge = np.sqrt(np.clip(1 - u * u, 0, None)) ** 0.25
    return hh * (section * edge + 0.2 * roll) * inside


def flower(X, Y, c, r, depth, petals=5, angle=0.3):
    """A small flower: petals domed round a boss."""
    out = dome(X, Y, c, 0.32 * r, 0.32 * r, depth * 1.1)
    for k in range(petals):
        a = angle + 2 * math.pi * k / petals
        pc = (c[0] + 0.55 * r * math.cos(a), c[1] + 0.55 * r * math.sin(a))
        out = np.maximum(out, dome(X, Y, pc, 0.5 * r, 0.3 * r, depth * 0.8, a))
    return out


def rosette(X, Y, c, r, depth, petals=8):
    """-03's rosette: a ring of broad convex petals with rounded tips and a crease down each,
    a lower ring showing between them, and a boss in a ring of beads."""
    out = np.zeros(X.shape)
    for rr, ln, wd, dp, off in [(0.7, 0.3, 0.22, 0.5, 0.5), (0.6, 0.38, 0.36, 0.85, 0.0)]:
        for k in range(petals):
            a = 2 * math.pi * (k + off) / petals + 0.2
            pc = (c[0] + rr * r * math.cos(a), c[1] + rr * r * math.sin(a))
            p = dome(X, Y, pc, ln * r, wd * r, dp * depth, a, 0.45)
            ca, sa = math.cos(a), math.sin(a)
            across = -(X - pc[0]) * sa + (Y - pc[1]) * ca
            along = (X - pc[0]) * ca + (Y - pc[1]) * sa
            # Cupped: the rim a little up, a crease down the middle, the tip turned up.
            p *= (1.0 + 0.18 * (across / (wd * r)) ** 2 - 0.12 * np.exp(-(across / (0.05 * r)) ** 2)
                  + 0.15 * np.clip(along / (ln * r), 0.0, 1.0))
            out = np.maximum(out, p)
    boss = dome(X, Y, c, 0.2 * r, 0.2 * r, 1.05 * depth, power=0.6)
    for k in range(10):
        a = 2 * math.pi * k / 10
        boss = np.maximum(boss, dome(X, Y, (c[0] + 0.28 * r * math.cos(a), c[1] + 0.28 * r * math.sin(a)),
                                     0.07 * r, 0.07 * r, 0.9 * depth, power=0.6))
    return np.maximum(out, boss)


def bud(X, Y, c, r, depth, angle):
    """A closed bud pointing along `angle`: a rounded body cupped by two small leaves."""
    out = dome(X, Y, c, 0.75 * r, 0.55 * r, depth, angle, 0.55)
    ca, sa = math.cos(angle), math.sin(angle)
    for s in (1, -1):
        base = np.array([c[0] - 0.7 * r * ca, c[1] - 0.7 * r * sa])
        side = np.array([-sa, ca]) * s
        tip = base + np.array([ca, sa]) * 1.1 * r + side * 0.55 * r
        pts = bezier(base, base + side * 0.7 * r, tip - np.array([ca, sa]) * 0.3 * r, tip, 12)
        out = np.maximum(out, leaf(X, Y, pts, 0.32 * r, 0.8 * depth, 0, 0.4, True))
    return out


def mirror(pts, L):
    pts = np.array(pts, float)
    pts[:, 0] = L - pts[:, 0]
    return pts


def frieze():
    """One 0.32 m repeat of the frieze, after -03: a single wave stem, a band as the crest's
    wave with its rim along the top, swelling over its crests and thinning in its troughs,
    sheathed in acanthus at its nodes, a large rosette in its trough; below the stem either
    side a curl, a smaller wave rolling into a bud, from the same node an acanthus leaf
    rising beside the rosette; over the crest at the repeat's edge a leaf either way."""
    c = Cell('frieze')
    L = c.W
    x = np.linspace(-0.02, L + 0.02, 200)
    stem = np.stack([x, 0.068 + 0.048 * np.cos(2 * np.pi * x / L)], axis=1)
    swell = np.cos(2 * np.pi * np.linspace(-0.02, L + 0.02, 37) / L)
    c.add(wrapped(c, wave, stem, 0.0064 + 0.0024 * swell, 0.0095 + 0.0015 * swell))
    c.add(rosette(c.X, c.Y, (L / 2, 0.072), 0.056, 0.018))
    # The left half's parts; the right half's are their mirror.
    sp = spiral((0.043, 0.044), 0.03, 0.012, 0.0, -0.78)
    branch = bezier(np.array([0.086, 0.064]), np.array([0.083, 0.055]), np.array([0.076, 0.046]), sp[0], 16)
    curl = np.vstack([branch, sp])
    end = sp[-1]
    back = sp[-1] - sp[-4]
    rise = bezier(np.array([0.094, 0.05]), np.array([0.082, 0.078]), np.array([0.08, 0.108]), np.array([0.1, 0.128]))
    sheath = bezier(np.array([0.06, 0.088]), np.array([0.07, 0.078]), np.array([0.08, 0.068]), np.array([0.093, 0.056]))
    crest = bezier(np.array([0.0, 0.116]), np.array([0.012, 0.127]), np.array([0.028, 0.129]), np.array([0.046, 0.121]))
    fill = bezier(np.array([0.025, 0.05]), np.array([0.019, 0.07]), np.array([0.026, 0.096]), np.array([0.044, 0.1]))
    low = bezier(np.array([0.072, 0.03]), np.array([0.064, 0.02]), np.array([0.052, 0.012]), np.array([0.036, 0.01]))
    a_left = math.atan2(back[1], back[0])
    for m, a in ((lambda q: np.asarray(q, float), a_left), (lambda q: mirror(q, L), math.pi - a_left)):
        c.add(wrapped(c, wave, m(curl), np.linspace(0.0058, 0.0036, 8), np.linspace(0.0085, 0.0072, 8)))
        c.add(wrapped(c, bud, tuple(m([end])[0]), 0.011, 0.013, a))
        c.add(wrapped(c, acanthus, m(rise), 0.016, 0.014, 3, 0.8))
        c.add(wrapped(c, acanthus, m(sheath), 0.0095, 0.011, 2, 0.5))
        c.add(wrapped(c, acanthus, m(crest), 0.009, 0.011, 2, 0.6))
        c.add(wrapped(c, acanthus, m(low), 0.008, 0.009, 2, 0.6))
        c.add(wrapped(c, acanthus, m(fill), 0.008, 0.009, 2, 0.6))
    return c


def spray():
    """The sides' frieze: an upright acanthus spray, as -03's narrow faces: a middle leaf,
    one arching out either side, a small pair at its foot, a flower on top."""
    c = Cell('spray')
    m = c.W / 2
    c.add(acanthus(c.X, c.Y, bezier(np.array([m, 0.014]), np.array([m - 0.004, 0.05]),
                                    np.array([m + 0.004, 0.09]), np.array([m, 0.118])), 0.022, 0.015, 3, 0.7))
    for side in (1, -1):
        c.add(acanthus(c.X, c.Y, bezier(np.array([m, 0.022]), np.array([m + side * 0.03, 0.05]),
                                        np.array([m + side * 0.065, 0.08]), np.array([m + side * 0.1, 0.09])),
                       0.019, 0.014, 3, 0.9))
        c.add(acanthus(c.X, c.Y, bezier(np.array([m, 0.012]), np.array([m + side * 0.03, 0.012]),
                                        np.array([m + side * 0.06, 0.018]), np.array([m + side * 0.085, 0.034])),
                       0.012, 0.011, 2, 0.6))
    c.add(dome(c.X, c.Y, (m, 0.013), 0.011, 0.008, 0.009))
    c.add(flower(c.X, c.Y, (m, 0.128), 0.01, 0.008))
    return c


def eggs(name, egg_w, egg_h, depth, dart):
    """An egg in its U-shaped shell, the egg's fullest high on the ovolo; a dart between
    the shells, its head pointing down, when `dart`; a bead joining the shells' tops."""
    c = Cell(name)
    P, H = c.W, c.H
    cx, cy = P / 2, 0.47 * H
    a, b = egg_w * P, egg_h * H
    u = (c.X - cx) / a
    v = (c.Y - cy) / b
    # Narrower toward its foot, as an egg.
    u = u * (1.0 - 0.1 * v)
    r = np.sqrt(u * u + v * v)
    c.add(depth * np.clip(1.0 - r * r, 0.0, None) ** 0.75)
    # The shell: a rounded rim round the egg below its top, a channel between.
    shell_r = r - 1.0
    rim = np.exp(-((shell_r - 0.32) / 0.11) ** 2) * np.clip((cy + 1.05 * b - c.Y) / (0.25 * b), 0.0, 1.0)
    c.add(0.55 * depth * rim)
    # The bead along the top where the shells meet.
    c.add(0.4 * depth * np.clip(1.0 - ((c.Y - 0.93 * H) / (0.05 * H)) ** 2, 0.0, None))
    if dart:
        for s in (0.0, P):
            stem = np.clip(1.0 - ((c.X - s) / (0.06 * P)) ** 2, 0.0, None) * np.clip((c.Y - 0.3 * H) / (0.05 * H), 0.0, 1.0)
            head = np.clip(1.0 - (np.abs(c.X - s) / (0.16 * P) + np.abs(c.Y - 0.3 * H) / (0.2 * H)), 0.0, None)
            c.add(0.65 * depth * np.maximum(0.7 * stem, np.sqrt(head)))
    return c


def leaf_band():
    """The waist's running acanthus as a running wave scroll, two waves to a cell: each
    springs from under the last one's volute, swells as it rises the band's way, breaks
    over and rolls down into its own volute; its rim along its top as the crest's waves,
    its underside cut into broad rolled acanthus lobes, the leaves growing from the wave,
    and a broad rolled leaf along under it."""
    c = Cell('leaf')
    L, H = c.W, c.H
    for k in range(2):
        # Placed so the tiles' joints cross each wave low on its rise, clear of the volutes.
        x0 = k * L / 2 - 0.02
        spine = smooth_path(np.array([(x0 - 0.012, 0.012), (x0 + 0.008, 0.013), (x0 + 0.028, 0.021),
                                      (x0 + 0.045, 0.036), (x0 + 0.06, 0.045), (x0 + 0.073, 0.043),
                                      (x0 + 0.079, 0.033), (x0 + 0.074, 0.024), (x0 + 0.065, 0.024),
                                      (x0 + 0.063, 0.031), (x0 + 0.068, 0.033)]), 10)
        widths = [0.004, 0.0065, 0.0085, 0.0095, 0.0085, 0.007, 0.0055, 0.0045, 0.0035]
        heights = [0.008, 0.01, 0.0115, 0.012, 0.0115, 0.011, 0.0105, 0.01, 0.0095]
        c.add(wrapped(c, wave, spine, widths, heights, [(0.08, 0.55, 3, 0.6, -1)]))
        # A broad rolled leaf from under the last volute, along the wave's underside, its
        # tip curling up into the wave.
        blade = bezier(np.array([x0 - 0.006, 0.006]), np.array([x0 + 0.012, 0.005]),
                       np.array([x0 + 0.03, 0.009]), np.array([x0 + 0.044, 0.02]))
        c.add(wrapped(c, acanthus, blade, 0.008, 0.0095, 3, 0.9))
    return c


# The crest over the ledge (task 107, stage 3): -03's measured and redrawn, a half from the
# middle out, mirrored by the program. Its two layers' fronts (metres off the crest's back)
# and outlines are drawn at CREST_RES, then put out twice: on a CREST_STEP grid for the
# program's meshes (stove_crest.bin), their shape, and as the atlas's crest cells, the
# drawing's whole normal, its shading.
CREST_W = 0.44        # the half's width from the middle
CREST_H = 0.17        # its height over the bar
CREST_RES = 0.0005
CREST_STEP = 0.005    # the meshes' grid
CREST_DEPTH = 0.05    # a front's byte 255
CREST_SDF = 0.0127    # the outline's distance at a byte's 1 or 255
CREST_PLATE = 0.012   # the plate under the relief
CREST_LIP_T = 0.005   # the lip's thickness
CREST_GAP = 0.006     # the gap behind the lip, at its widest
RES = CREST_RES
PX = 0.00104          # -03's pixel, metres (its bar 0.86 m)
MID, FOOT = 769, 262  # -03's crest: its middle and the bar's top, pixels


def P(px, py):
    return ((MID - px) * PX, (FOOT - py) * PX)


def pts(*ps):
    return np.array([P(*p) for p in ps])


def smooth_path(ctrl, n=12):
    """A Catmull-Rom curve through the points ctrl (metres)."""
    c = np.vstack([ctrl[0], ctrl, ctrl[-1]])
    out = []
    for i in range(1, len(c) - 2):
        p0, p1, p2, p3 = c[i - 1], c[i], c[i + 1], c[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(c[-2])
    return np.array(out)


class CrestField:
    def __init__(self):
        w, h = round(CREST_W / RES), round(CREST_H / RES)
        xs = (np.arange(w) + 0.5) * RES
        ys = CREST_H - (np.arange(h) + 0.5) * RES
        self.X, self.Y = np.meshgrid(xs, ys)
        self.h = np.zeros((h, w))

    def add(self, part, k=0.002):
        a, b = self.h, part
        s = np.clip(1.0 - np.abs(a - b) / k, 0.0, None) * (np.minimum(a, b) > 0.0005)
        self.h = np.maximum(a, b) + 0.25 * k * s * s


def nearest_signed(X, Y, pts):
    """Distance to the polyline, signed (positive on its left), and where along it (0 to 1)."""
    best = np.full(X.shape, np.inf)
    side = np.ones(X.shape)
    t_best = np.zeros(X.shape)
    seg = np.diff(pts, axis=0)
    lens = np.hypot(seg[:, 0], seg[:, 1])
    total = lens.sum()
    acc = 0.0
    for (ax, ay), (sx, sy), ln in zip(pts[:-1], seg, lens):
        t = np.clip(((X - ax) * sx + (Y - ay) * sy) / max(ln * ln, 1e-12), 0.0, 1.0)
        d = np.hypot(X - ax - t * sx, Y - ay - t * sy)
        closer = d < best
        best = np.where(closer, d, best)
        side = np.where(closer, np.sign(sx * (Y - ay) - sy * (X - ax) + 1e-12), side)
        t_best = np.where(closer, (acc + t * ln) / total, t_best)
        acc += ln
    return best * side, t_best


@windowed(0.05)
def ribbon(X, Y, pts, widths, heights, flutes=3, lobes=(), twist=0.0):
    """A leaf ribbon along pts: widths and heights (half width and relief, metres) spread evenly
    along it; its section nested ridges with rounded channels between and a thick rounded
    edge, the ridges leaning across it by twist through its length; each of lobes (t0, t1,
    count, depth, side) cuts that side (+1 its left) from t0 to t1 into rounded acanthus
    lobes leaning toward its end, their ends rolled up, a pipe into each notch."""
    d, t = nearest_signed(X, Y, pts)
    tk = np.linspace(0, 1, len(widths))
    w0 = np.interp(t, tk, widths)
    hh = np.interp(t, tk, heights)
    w = w0.copy()
    roll = np.zeros_like(d)
    pipe = np.zeros_like(d)
    for t0, t1, n, amp, side in lobes:
        on = np.clip((t - t0) / (t1 - t0), 0, 1)
        win = np.sin(np.pi * on) ** 0.4
        q = np.clip(d * side / w0, 0, 1.6)
        ph = np.mod(on * n - 0.35 * q, 1.0)
        bulge = np.sin(np.pi * ph) ** 0.35
        mine = (d * side) > 0
        w = np.where(mine, w * (1.0 + amp * win * (bulge - 0.4)), w)
        roll += np.where(mine, win * np.sin(np.pi * ph) ** 2 * np.exp(-((q - 0.85) / 0.25) ** 2), 0)
        pipe += np.where(mine, win * np.exp(-(np.minimum(ph, 1 - ph) / 0.06) ** 2) * np.clip((q - 0.35) / 0.3, 0, 1), 0)
    s = d / w
    inside = np.abs(s) < 1
    body = np.sqrt(np.clip(1 - s * s, 0, None)) ** 0.6
    ch = np.zeros_like(s)
    lean = twist * np.sin(np.pi * t)
    for k in range(1, flutes):
        c = -1 + 2 * k / flutes + lean
        ch += np.exp(-((s - c) / (0.5 / flutes)) ** 2)
    return hh * (body + 0.25 * roll) * (1 - 0.2 * ch) * (1 - 0.3 * np.clip(pipe, 0, 1)) * inside


@windowed(0.03)
def spoon(X, Y, pts, width, depth):
    """A palmette leaf along pts: narrow at its root, broad and round at its tip, its edge a
    raised rim round a shallow hollow (Meyer's inner outline)."""
    d, t = nearest_signed(X, Y, pts)
    d = np.abs(d)
    tc = np.clip(t, 0, 1)
    shape = 0.3 + 0.7 * np.sin(0.5 * np.pi * np.clip(tc / 0.82, 0, 1)) ** 1.5
    w = width * np.maximum(shape, 0.25) + 1e-6
    q = d / w
    inside = q < 1
    rim = np.exp(-((q - 0.78) / 0.16) ** 2)
    body = np.sqrt(np.clip(1 - q * q, 0, None)) ** 0.5
    return depth * (0.55 + 0.45 * tc) * (0.7 * body + 0.4 * rim) * inside


def soft(m, sigma):
    """A Gaussian blur sigma metres wide, mirrored at the middle and the edges."""
    px = sigma / RES
    r = max(1, int(3 * px))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / px) ** 2)
    k /= k.sum()
    a = np.pad(m.astype(float), r, mode='reflect')
    a = sum(w * a[:, i:i + m.shape[1]] for i, w in enumerate(k))
    a = sum(w * a[i:i + m.shape[0], :] for i, w in enumerate(k))
    return a


def outside(parts):
    """The texels outside the parts that reach the field's top or outer edge."""
    free = ~parts
    out = np.zeros_like(parts)
    out[0, :] = free[0, :]
    out[:, -1] |= free[:, -1]
    while True:
        grown = out.copy()
        grown[1:, :] |= out[:-1, :]
        grown[:-1, :] |= out[1:, :]
        grown[:, 1:] |= out[:, :-1]
        grown[:, :-1] |= out[:, 1:]
        grown &= free
        if (grown == out).all():
            return out
        out = grown


# The crest's waves, traced on -03 in its pixels after the user's drawing of its parts
# (build/notes/stove-8/), each listed as it runs; every curl rolls the same way as it runs,
# as -03's do: the inner wave out of its spiral round the rosette, clockwise on the left
# half, and the rest into theirs, clockwise too, but the outer wave's hook flicking down.
# The inner wave: from its eye by the rosette's right out round under it, up its far side,
# over the top and down beside the palmette to the bar.
CREST_INNER = [(689, 207), (690, 219), (684, 236), (671, 250), (650, 256), (630, 253), (613, 241), (604, 222),
               (604, 202), (611, 186), (624, 174), (643, 166), (665, 163), (686, 167), (701, 177), (710, 196),
               (714, 218), (712, 240), (706, 258)]
# Its back: off the top's far side, out along the crest's back to the small curl two-thirds
# out, rolling up into it over the top toward the middle.
CREST_BACK = [(626, 172), (607, 179), (586, 188), (566, 197), (546, 205), (530, 208), (518, 205), (512, 197),
              (514, 189), (521, 186), (528, 189), (529, 195)]
# Its S-hook: off its far side, down and out along the bar and up into a curl as the small one.
CREST_HOOK = [(602, 210), (594, 224), (580, 237), (563, 246), (541, 249), (522, 246), (515, 234), (516, 224),
              (527, 222), (531, 228), (529, 232)]
# The outer wave: from the small curl's foot, low and long out to the end volute and into it.
CREST_OUTER = [(518, 212), (497, 218), (477, 229), (459, 238), (441, 248), (419, 252), (396, 253), (373, 248),
               (367, 230), (376, 219), (390, 215), (400, 222), (398, 234), (390, 240), (384, 236), (385, 229),
               (390, 227)]
# Its hook flicking down off it near its start.
CREST_FLICK = [(489, 226), (484, 237), (486, 247), (494, 251), (500, 247), (498, 241)]


def crest():
    """The crest's half, from the middle out, waves first as -03 has it: two waves. The inner
    rolls out of a spiral round the rosette, up its far side, over the top and down beside
    the palmette to the bar; off it run its back, out along the crest to the small curl two-
    thirds out, and an S-hook below. The outer starts at the small curl's foot and runs low
    and long out to the end volute. Leaves follow the waves. Then the palmette and the plate
    behind all, filling the outline. Returns the base layer's front (metres off its back)
    and outline, and the lip layer's: the inner wave's rim rolled over its top, standing
    off the base with a gap behind it."""
    f = CrestField()
    X, Y = f.X, f.Y
    plate = CREST_PLATE
    # Each band's rim (its left edge as it runs) is outside the inner wave's spiral and along
    # the back's and the outer wave's tops.
    upper = smooth_path(pts(*CREST_INNER), 10)
    uw = [0.005, 0.006, 0.007, 0.008, 0.009, 0.0095, 0.01, 0.01, 0.0105, 0.011, 0.012, 0.013, 0.014, 0.015, 0.016,
          0.017, 0.018, 0.017, 0.016]
    uh = [0.022, 0.024, 0.025, 0.026, 0.027, 0.028, 0.029, 0.03, 0.031, 0.032, 0.033, 0.034, 0.035, 0.035, 0.035,
          0.035, 0.034, 0.032, 0.03]
    useg = np.hypot(*np.diff(upper, axis=0).T)
    uat = np.concatenate([[0], np.cumsum(useg)]) / useg.sum()
    u_of = lambda p: uat[np.argmin(np.hypot(*(upper - np.array(P(*p))).T))]
    f.add(wave(X, Y, upper, uw, uh))
    f.add(wave(X, Y, smooth_path(pts(*CREST_BACK), 10),
               [0.012, 0.011, 0.0105, 0.01, 0.0095, 0.009, 0.008, 0.007, 0.006, 0.005, 0.0045, 0.004],
               [0.032, 0.03, 0.029, 0.028, 0.027, 0.026, 0.025, 0.025, 0.024, 0.023, 0.022, 0.021],
               [(0.1, 0.7, 4, 0.45, -1)]))
    f.add(wave(X, Y, smooth_path(pts(*CREST_HOOK), 10),
               [0.009, 0.0095, 0.0095, 0.009, 0.0085, 0.008, 0.007, 0.006, 0.005, 0.0045, 0.004],
               [0.026, 0.026, 0.025, 0.025, 0.024, 0.024, 0.023, 0.022, 0.021, 0.02, 0.02]))
    f.add(wave(X, Y, smooth_path(pts(*CREST_OUTER), 10),
               [0.006, 0.009, 0.0095, 0.0095, 0.009, 0.0088, 0.0085, 0.008, 0.008, 0.0078, 0.0075, 0.0072, 0.007,
                0.0065, 0.006, 0.0055, 0.005],
               [0.018, 0.023, 0.024, 0.024, 0.023, 0.023, 0.022, 0.022, 0.022, 0.022, 0.022, 0.022, 0.021, 0.021,
                0.02, 0.02, 0.019]))
    f.add(wave(X, Y, smooth_path(pts(*CREST_FLICK), 8), [0.005, 0.006, 0.0055, 0.0045, 0.0038, 0.003],
               [0.02, 0.021, 0.021, 0.02, 0.019, 0.018], leaf=True))
    # The rosette at the spiral's heart; over it a leaf breaking down inside the top.
    f.add(rosette(X, Y, np.array(P(660, 217)), 0.024, 0.021))
    f.add(acanthus(X, Y, smooth_path(pts((694, 180), (680, 181), (670, 187), (665, 196), (668, 202)), 8),
                   0.009, 0.026, 3, 0.9))
    # Leaves following the waves: one down the spiral's far side inside it, one out under
    # the back, its tip rolling up over toward the middle as the small curl does.
    f.add(acanthus(X, Y, smooth_path(pts((634, 176), (622, 189), (616, 205), (617, 222), (624, 236)), 8),
                   0.011, 0.027, 3, 0.8))
    f.add(acanthus(X, Y, smooth_path(pts((618, 238), (630, 246), (646, 249), (661, 246), (668, 240)), 8),
                   0.008, 0.025, 3, 0.8))
    f.add(acanthus(X, Y, smooth_path(pts((600, 209), (584, 212), (566, 217), (551, 221), (543, 218), (542, 211),
                                         (548, 208)), 8), 0.008, 0.024, 3, 0.9))
    # A rolled leaf under the end volute, as the carved crests end.
    f.add(acanthus(X, Y, bezier(np.array([0.37, 0.006]), np.array([0.39, 0.004]), np.array([0.41, 0.004]),
                                np.array([0.428, 0.012])), 0.006, 0.016, 2, 0.8))
    # The palmette: nine spoons fanned over 150 degrees from a bud (this half: the middle
    # one's half and four), their outer tips turned in; under it a calyx of two down-turned
    # leaves with a volute either side, and pendant leaves to the bar. Smaller than -03's
    # measured spoons by a tenth, as the whole is.
    root = np.array(P(769, 199))
    for k, (ang, ln) in enumerate([(0, 0.084), (19, 0.078), (38, 0.069), (57, 0.058), (76, 0.047)]):
        a = math.radians(ang)
        dirn = np.array([math.sin(a), math.cos(a)])
        start = root + dirn * 0.008
        tip = root + dirn * ln
        bend = np.array([-math.cos(a), math.sin(a)]) * 0.012 * (k / 4) ** 1.5
        f.add(spoon(X, Y, bezier(start, start + dirn * 0.03, tip - dirn * 0.02 + bend, tip + bend, 24),
                    0.0124 - 0.0009 * k, 0.022))
    f.add(dome(X, Y, root, 0.012, 0.011, 0.027, 0.0, 0.6))
    f.add(acanthus(X, Y, bezier(root + np.array([0.004, -0.006]), root + np.array([0.022, -0.004]),
                                root + np.array([0.036, -0.012]), root + np.array([0.042, -0.028])), 0.012, 0.023, 2, 0.8))
    vol = smooth_path(pts((752, 228), (740, 236), (728, 232), (724, 221), (730, 212), (740, 212), (744, 219),
                          (739, 225), (734, 220)))
    f.add(ribbon(X, Y, vol, [0.0055, 0.005, 0.0045, 0.004, 0.0035], [0.021, 0.022, 0.021, 0.02, 0.019], 2))
    f.add(acanthus(X, Y, bezier(root + np.array([0.0, -0.012]), root + np.array([0.0, -0.025]),
                                root + np.array([0.0, -0.04]), root + np.array([0.0, -0.06])), 0.011, 0.021, 2, 0.5))
    f.add(acanthus(X, Y, bezier(root + np.array([0.006, -0.02]), root + np.array([0.012, -0.03]),
                                root + np.array([0.02, -0.044]), root + np.array([0.03, -0.058])), 0.008, 0.018, 2, 0.6))
    # The plate behind it all, filling the outline: every hole the parts close round, and
    # what lies between them and the bar, and between the palmette's foot and the wave,
    # so nothing behind shows through.
    parts = f.h > 0.0008
    mask = ~outside(parts | ((X < 0.07) & (Y < 0.05)))
    base = np.where(mask, plate + f.h, 0.0)
    # The lip: over the inner wave's top its rim, a band from 0.5 to 1.12 of the body's half
    # width out on its rim side, narrowing to 0.75 at its ends, rolled up and standing off the base, the gap widest
    # midway and closing at its ends where it grows from the body; the base hollowed under it.
    # Where along it is taken smoothed, as the nearest point's stays put off each corner of
    # the spine on its outer side and would stripe the lip.
    d, t = nearest_signed(X, Y, upper)
    t = soft(t, 0.0015)
    w0 = np.interp(t, np.linspace(0, 1, len(uw)), uw)
    hh = np.interp(t, np.linspace(0, 1, len(uh)), uh)
    t0, t1 = u_of((624, 171)), u_of((701, 175))
    along = (t - t0) / (t1 - t0)
    reach = 0.75 + 0.37 * np.sin(np.pi * np.clip(along, 0, 1)) ** 0.5
    e = (d / w0 - 0.5) / (reach - 0.5)
    span = (t1 - t0) * useg.sum()
    lip_sdf = np.minimum(np.minimum(e, 1 - e) * (reach - 0.5) * w0, np.minimum(along, 1 - along) * span)
    gap = CREST_GAP * np.sin(np.pi * np.clip(along, 0, 1)) ** 0.6
    roll = np.sin(np.pi * np.clip(e, 0, 1))
    lip = np.where(lip_sdf > 0, plate + hh * (0.8 + 0.2 * roll) + 0.6 * gap, 0.0)
    under = lip_sdf > -0.001
    base = np.where(under & mask, np.minimum(base, np.maximum(lip - CREST_LIP_T - gap, plate)), base)
    return base, mask, lip, lip_sdf > 0


def crest_grid(front, inside):
    """A layer on the meshes' grid, from the middle out and up from the bar: its front
    (metres) and its outline's signed distance (metres, inside positive). A point outside
    takes the front of the nearest texel inside, so the mesh can cut its edge between."""
    cols = round(CREST_W / CREST_STEP) + 1
    rows = round(CREST_H / CREST_STEP) + 1
    hs = soft(front, 0.0015) / np.maximum(soft(inside, 0.0015), 1e-6)
    H, W = front.shape
    reach = int(CREST_SDF / RES) + 2
    fr = np.zeros((rows, cols))
    sd = np.zeros((rows, cols))
    for j in range(rows):
        for i in range(cols):
            cx = i * CREST_STEP / RES - 0.5
            cy = (CREST_H - j * CREST_STEP) / RES - 0.5
            c0, c1 = max(int(cx) - reach, 0), min(int(cx) + reach + 2, W)
            r0, r1 = max(int(cy) - reach, 0), min(int(cy) + reach + 2, H)
            win = inside[r0:r1, c0:c1]
            yy, xx = np.mgrid[r0:r1, c0:c1]
            dist = np.hypot(xx - cx, yy - cy) * RES
            ix, iy = min(max(int(round(cx)), 0), W - 1), min(max(int(round(cy)), 0), H - 1)
            if inside[iy, ix]:
                far = dist[~win]
                sd[j, i] = (far.min() if len(far) else CREST_SDF) - 0.5 * RES
                x0, y0 = min(max(cx, 0), W - 1.001), min(max(cy, 0), H - 1.001)
                a, b = int(x0), int(y0)
                fx, fy = x0 - a, y0 - b
                fr[j, i] = ((1 - fx) * (1 - fy) * hs[b, a] + fx * (1 - fy) * hs[b, a + 1]
                            + (1 - fx) * fy * hs[b + 1, a] + fx * fy * hs[b + 1, a + 1])
            else:
                near = dist[win]
                sd[j, i] = -((near.min() if len(near) else CREST_SDF) - 0.5 * RES)
                if len(near):
                    k = np.argmin(np.where(win, dist, np.inf))
                    fr[j, i] = hs[r0 + k // win.shape[1], c0 + k % win.shape[1]]
    return fr, sd


def crest_cell(front, inside, under=None):
    """A crest cell of the atlas (CELLS' crest or lip): R and G the drawing's whole normal,
    its parts along and up (128 flat, 1 at 255), as the mesh's fronts carry only the
    crest's plane; B the front over CREST_DEPTH; A the cavity, and under the lip (`under`,
    the lip's outline on the base) the glaze pooled in its shadow."""
    H, W = front.shape
    # Taken with the other half mirrored on, so the slope across the middle is level, and
    # softened within the outline only, so its edge doesn't lean off into the void: the
    # walls are the mesh's.
    fs = soft(front, 0.0004) / np.maximum(soft(inside.astype(float), 0.0004), 1e-6)
    up, along = np.gradient(np.hstack([fs[:, ::-1], fs]), RES, RES)
    up, along = -up[:, W:], along[:, W:]
    norm = 1.0 / np.sqrt(1.0 + along * along + up * up)
    nx = np.where(inside, -along * norm, 0.0)
    ny = np.where(inside, -up * norm, 0.0)
    cav = np.clip((soft(front, 0.003) - front) / 0.004, 0.0, 1.0) * inside
    if under is not None:
        cav = np.maximum(cav, 0.6 * soft(under.astype(float), 0.0015) * inside)
    _, _, w, h = CELLS['crest']
    out = np.empty((h, w, 4), np.uint8)
    # To the cell's texels by area: each a block of the drawing's.
    def shrink(a):
        ys = ((np.arange(h) + 0.5) * H / h).astype(int)
        xs = ((np.arange(w) + 0.5) * W / w).astype(int)
        a = soft(a, 0.5 * CREST_W / w)
        return a[ys][:, xs]
    out[..., 0] = np.clip(np.round(128 + 127 * shrink(nx)), 0, 255)
    out[..., 1] = np.clip(np.round(128 + 127 * shrink(ny)), 0, 255)
    out[..., 2] = np.clip(255 * shrink(front) / CREST_DEPTH, 0, 255)
    out[..., 3] = np.clip(255 * shrink(cav), 0, 255)
    return out


def crest_bytes(base_grid, lip_grid):
    """stove_crest.bin: the grid's points row by row from the bar up, each from the middle
    out, four bytes: the base's front, its outline's distance, the lip's, the lip's outline's
    (fronts over CREST_DEPTH, distances 128 on the outline, CREST_SDF at 1 or 255)."""
    (bf, bs), (lf, ls) = base_grid, lip_grid
    q = lambda f: np.clip(np.round(255 * f / CREST_DEPTH), 0, 255)
    d = lambda s: np.clip(np.round(128 + 127 * s / CREST_SDF), 1, 255)
    return np.stack([q(bf), d(bs), q(lf), d(ls)], axis=-1).astype(np.uint8).tobytes()




def blur(a, px):
    """A Gaussian blur px texels wide, wrapping across the cell."""
    r = max(1, int(3 * px))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / px) ** 2)
    k /= k.sum()
    out = sum(w * np.roll(a, i - r, axis=1) for i, w in enumerate(k))
    pad = np.pad(out, ((r, r), (0, 0)), mode='edge')
    return sum(w * pad[i:i + a.shape[0]] for i, w in enumerate(k))


def encode(c):
    h = blur(c.h, 0.8)
    up, along = np.gradient(h, c.dy, c.dx)
    up = -up   # rows run down
    cav = np.clip((blur(h, 6.0) - h) / 0.004, 0.0, 1.0)
    out = np.empty(h.shape + (4,), np.uint8)
    out[..., 0] = np.clip(128 + 127 * along / SLOPE, 0, 255)
    out[..., 1] = np.clip(128 + 127 * up / SLOPE, 0, 255)
    out[..., 2] = np.clip(255 * h / DEPTH, 0, 255)
    out[..., 3] = np.clip(255 * cav, 0, 255)
    return out


def lit(h, light=(-0.5, 0.6, 0.62)):
    gy, gx = np.gradient(h, RES, RES)
    n = np.dstack([-gx, gy, np.ones(h.shape)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return np.clip(n @ (np.array(light) / np.linalg.norm(light)), 0, 1)


def crest_preview(out_dir, base, mask, lip, lip_in):
    """stove_crest_lit.png: the whole crest lit from the upper left, -03's pixel to a pixel,
    over -03's crest with our outline on it in red when -03 is at hand (local, not in git)."""
    front = np.where(lip_in, lip, base)
    full = np.hstack([front[:, ::-1], front])
    m = np.hstack([(mask | lip_in)[:, ::-1], mask | lip_in])
    img = np.where(m, 0.25 + 0.75 * lit(full), 0.55)
    im = Image.fromarray((255 * img).astype(np.uint8), 'L').convert('RGB')
    im = im.resize((round(im.width * RES / PX), round(im.height * RES / PX)), Image.LANCZOS)
    ref_path = os.path.join(os.path.dirname(__file__), '../../design/manor/pieces/library-stove-03.png')
    if '--ref' in sys.argv:
        ref_path = sys.argv[sys.argv.index('--ref') + 1]
    if not os.path.exists(ref_path):
        im.save(os.path.join(out_dir, 'stove_crest_lit.png'))
        return
    ref = Image.open(ref_path).convert('RGB')
    left = MID - im.width // 2
    refc = ref.crop((left, FOOT - im.height, left + im.width, FOOT))
    over = refc.copy()
    draw = ImageDraw.Draw(over)
    mm = np.array(Image.fromarray(m.astype(np.uint8) * 255).resize(im.size, Image.BILINEAR)) > 127
    prev = None
    for x in range(im.width):
        col = np.nonzero(mm[:, x])[0]
        if len(col):
            if prev:
                draw.line([prev, (x, col[0])], fill=(255, 0, 0))
            prev = (x, col[0])
    out = Image.new('RGB', (im.width, im.height * 3 + 8), (30, 30, 30))
    out.paste(refc, (0, 0))
    out.paste(im, (0, im.height + 4))
    out.paste(over, (0, 2 * im.height + 8))
    out.resize((out.width * 2, out.height * 2), Image.LANCZOS).save(os.path.join(out_dir, 'stove_crest_lit.png'))
    top = []
    for k in range(11):
        col = np.nonzero(mask[:, min(int(k / 10 * 0.43 / RES), mask.shape[1] - 1)])[0]
        top.append((CREST_H - col[0] * RES) / 0.16 if len(col) else 0)
    print('  crest top at tenths out, of 0.16 m:', ' '.join(f'{v:.2f}' for v in top))


# The glaze's crazing (ROOM_FRAG's stove): a cell of the atlas's free corner, a periodic
# CRAZE_CORE texels at CRAZE_TEXEL metres each (192 x 141 mm), wrapped CRAZE_PAD texels
# round it so a tap near its edge reads on round, and mipped with the rest. Its channels:
# R the distance to the net's cracks, G to a finer net's (128 on a crack, signed by its
# side, 1 or 255 at CRAZE_FAR or past), B the piece's own (0 to 255), A the crack's
# strength.
CRAZE_AT = (768, 832)
CRAZE_CORE = (240, 176)
CRAZE_PAD = 8
CRAZE_TEXEL = 0.0008
CRAZE_FAR = 0.002


def craze_distance(px, py, n, rng, warp):
    """The distance (metres) to the borders of a periodic Voronoi net of n random pieces
    over the core's px by py texel grid, their borders bent by `warp` texels of a periodic
    wave, and each texel's nearest piece and the two nearest pieces' pair."""
    W, H = CRAZE_CORE
    seeds = rng.random((n, 2)) * (W, H)
    xs, ys = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    ph = rng.random(4) * 2 * np.pi
    wx = xs + warp * (np.sin(2 * np.pi * 3 * ys / H + ph[0]) + 0.6 * np.sin(2 * np.pi * (5 * xs / W + 2 * ys / H) + ph[1]))
    wy = ys + warp * (np.sin(2 * np.pi * 4 * xs / W + ph[2]) + 0.6 * np.sin(2 * np.pi * (3 * ys / H - 2 * xs / W) + ph[3]))
    pts, ids = [], []
    for ox in (-W, 0, W):
        for oy in (-H, 0, H):
            pts.append(seeds + (ox, oy))
            ids.append(np.arange(n))
    pts, ids = np.vstack(pts), np.concatenate(ids)
    d2 = (wx[..., None] - pts[:, 0]) ** 2 + (wy[..., None] - pts[:, 1]) ** 2
    # The border's distance: to the nearest bisector between the nearest piece and the next
    # five, which is the Voronoi border's where it is near.
    order = np.argsort(d2, axis=2)[..., :6]
    i1 = order[..., 0]
    d1 = np.take_along_axis(d2, i1[..., None], 2)[..., 0]
    dist = np.full(d1.shape, 1e9)
    i2 = order[..., 1]
    for k in range(1, 6):
        ik = order[..., k]
        dk = np.take_along_axis(d2, ik[..., None], 2)[..., 0]
        gap = np.linalg.norm(pts[ik] - pts[i1], axis=-1)
        b = (dk - d1) / (2 * np.maximum(gap, 1e-6))
        i2 = np.where(b < dist, ik, i2)
        dist = np.minimum(dist, b)
    return dist * CRAZE_TEXEL, ids[i1], ids[i2]


def crazing_cell():
    """The crazing's cell, CRAZE_CORE plus CRAZE_PAD round it, as RGBA bytes."""
    W, H = CRAZE_CORE
    rng = np.random.default_rng(11)
    area = W * H * CRAZE_TEXEL ** 2
    main_d, a, b = craze_distance(W, H, int(area / 0.02 ** 2), rng, 4.0)
    fine_d, fa, fb = craze_distance(W, H, int(area / 0.009 ** 2), rng, 2.0)
    pair = (np.minimum(a, b) * 7919 + np.maximum(a, b) * 104729) % 9973 / 9973.0
    piece = (a * 2654435761 % 4294967296) / 4294967296.0
    # Signed by which side of the crack, the lower piece's or the higher's, so a tap between
    # two texels across it crosses zero there and the line stays fine.
    signed = lambda d, i, j: 128 + 127 * np.clip(np.where(i < j, d, -d) / CRAZE_FAR, -1, 1)
    core = np.dstack([signed(main_d, a, b), signed(fine_d, fa, fb), piece * 255, pair * 255])
    core = np.clip(np.round(core), 0, 255).astype(np.uint8)
    P = CRAZE_PAD
    return np.pad(core, ((P, P), (P, P), (0, 0)), mode='wrap')


def main():
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    atlas = np.zeros((ROWS, SIDE, 4), np.uint8)
    atlas[..., 0:2] = 128
    made = {
        'frieze': frieze(),
        'spray': spray(),
        'egg_large': eggs('egg_large', 0.36, 0.34, 0.011, True),
        'egg_small': eggs('egg_small', 0.34, 0.33, 0.007, True),
        'eggs': eggs('eggs', 0.38, 0.36, 0.006, False),
        'leaf': leaf_band(),
    }
    for name, c in made.items():
        x, y, w, h = CELLS[name]
        atlas[y:y + h, x:x + w] = encode(c)
    base, mask, lip, lip_in = crest()
    base_grid = crest_grid(base, mask)
    lip_grid = crest_grid(lip, lip_in)
    for name, front, inside, under in (('crest', base, mask, lip_in), ('lip', lip, lip_in, None)):
        x, y, w, h = CELLS[name]
        atlas[y:y + h, x:x + w] = crest_cell(front, inside, under)
    x, y = CRAZE_AT
    cell = crazing_cell()
    atlas[y:y + cell.shape[0], x:x + cell.shape[1]] = cell
    with open(os.path.join(out_dir, 'stove_crest.bin'), 'wb') as f:
        f.write(crest_bytes(base_grid, lip_grid))
    Image.fromarray(atlas, 'RGBA').save(os.path.join(out_dir, 'stove_ornament.png'), optimize=True)
    print('wrote', os.path.join(out_dir, 'stove_ornament.png'), 'and stove_crest.bin',
          f'({base_grid[0].shape[1]} x {base_grid[0].shape[0]} points)')
    for name in METRES:
        print(f'  {name}: {METRES[name][0]:.4f} x {METRES[name][1]:.4f} m')
    if '--preview' in sys.argv:
        s = (atlas[..., 0:2].astype(float) - 128) / 127 * SLOPE
        n = np.dstack([-s[..., 0], -s[..., 1], np.ones(s.shape[:2])])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        light = np.array([-0.5, 0.6, 0.62])
        light /= np.linalg.norm(light)
        lit = np.clip(n @ light, 0, 1) * (1 - 0.4 * atlas[..., 3] / 255)
        Image.fromarray((255 * lit).astype(np.uint8), 'L').save(os.path.join(out_dir, 'stove_ornament_lit.png'))
        crest_preview(out_dir, base, mask, lip, lip_in)


if __name__ == '__main__':
    main()
