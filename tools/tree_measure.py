#!/usr/bin/env python3
"""Measure trees::grow_whole skeletons (from tools/tree_dump) with the exact same
per-order metrics as build/notes/tree/oak-splat/src/analyze.py, render height-matched
front/side/top skeleton views beside the oak splat, and write a dark-mode HTML
comparison page.

Examples:
    python tools/tree_measure.py --dump path/to/tree-none-whole.bin
    python tools/tree_measure.py --out build/notes/tree/skeleton-fit \\
        --tree "Our oak (existing rules)=build/notes/tree/skeleton-fit/dump-oak/tree-none-whole.bin" \\
        --tree "Current maple (cand. 5)=build/notes/tree/skeleton-fit/dump-maple/tree-none-whole.bin"
"""

import argparse
import array
import html
import json
import math
import os
import statistics as st
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OAK_DIR = ROOT / "build/notes/tree/oak-splat"
BARE_MAPLE_PHOTO = ROOT / "build/notes/tree/photos/bare-maple/PXL_20261124_070822921.jpg"

BG = (22, 24, 27)
GRID_COL = (40, 44, 52)
GROUND_COL = (72, 76, 86)
LABEL_COL = (128, 132, 142)
ORDER_RGB = [
    (214, 160, 110),  # 0 trunk
    (200, 110, 70),   # 1 limbs
    (220, 180, 70),   # 2 branches
    (130, 190, 90),   # 3 branchlets
    (70, 180, 170),   # 4 twigs
    (90, 130, 220),   # 5
    (190, 120, 220),  # 6
]
ORDER_HEX = ["#%02x%02x%02x" % c for c in ORDER_RGB]


# --- Vector & statistics helpers (matching oak-splat/src/analyze.py) ---

def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])
def norm(a): return math.sqrt(dot(a, a))
def unit(a):
    l = norm(a) or 1e-12
    return (a[0] / l, a[1] / l, a[2] / l)
def ang(a, b): return math.degrees(math.acos(max(-1.0, min(1.0, dot(unit(a), unit(b))))))
def elev(a): return math.degrees(math.asin(max(-1.0, min(1.0, unit(a)[1]))))


def q(xs, p):
    xs = sorted(xs)
    if not xs:
        return None
    k = (len(xs) - 1) * p
    i = int(k)
    return xs[i] if i + 1 >= len(xs) else xs[i] + (xs[i + 1] - xs[i]) * (k - i)


def summary(xs):
    xs = [x for x in xs if x is not None]
    if not xs:
        return None
    return {
        "n": len(xs),
        "mean": st.fmean(xs),
        "p10": q(xs, 0.1),
        "median": q(xs, 0.5),
        "p90": q(xs, 0.9),
    }


def point_at(path, cum, s):
    for i in range(1, len(path)):
        if cum[i] >= s:
            t = (s - cum[i - 1]) / max(cum[i] - cum[i - 1], 1e-12)
            return add(path[i - 1], mul(sub(path[i], path[i - 1]), t))
    return path[-1]


def dir_at(path, cum, s0, s1):
    return unit(sub(point_at(path, cum, s1), point_at(path, cum, s0)))


def pipe_expo(r0, r1, r2):
    if r0 is None or r1 is None or r2 is None:
        return None
    if r0 <= 0 or r1 <= 0 or r2 <= 0 or r1 >= r0 or r2 >= r0:
        return None
    lo, hi = 0.5, 8.0
    for _ in range(60):
        e = (lo + hi) / 2
        if r1 ** e + r2 ** e > r0 ** e:
            lo = e
        else:
            hi = e
    return (lo + hi) / 2


class Fan:
    def __init__(self, ds):
        self.ds = ds
    def __getitem__(self, k):
        return _Many([d[k] for d in self.ds])


class _Many:
    def __init__(self, ls):
        self.ls = ls
    def append(self, x):
        for l in self.ls:
            l.append(x)


# --- Reading tools/tree_dump binary files ---

def read_tree_dump(path):
    """Read tree-*-whole.bin written by tools/tree_dump.goose."""
    raw = Path(path).read_bytes()
    vals = array.array("f")
    vals.frombytes(raw)
    if sys.byteorder != "little":
        vals.byteswap()
    pos = 0
    n_seg = int(vals[pos]); pos += 1
    segs = []
    for _ in range(n_seg):
        ax, ay, az, bx, by, bz, ra, rb, lvl = vals[pos:pos + 9]
        pos += 9
        segs.append(((ax, ay, az), (bx, by, bz), ra, rb, int(lvl)))
    n_limbs = int(vals[pos]); pos += 1
    limbs = []
    for _ in range(n_limbs):
        first, count, lvl, parent = vals[pos:pos + 4]
        pos += 4
        limbs.append((int(first), int(count), int(lvl), int(parent)))
    n_cards = int(vals[pos]); pos += 1
    card_ys = []
    for _ in range(n_cards):
        # foot(3) base(3) along(3) face(3) size width kind tint = 16 floats
        card_ys.append(vals[pos + 4])  # base.y
        pos += 16
    return segs, limbs, card_ys


def read_times(dump_path):
    """Read optional times.txt beside a dump file."""
    tpath = Path(dump_path).parent / "times.txt"
    if not tpath.exists():
        return None
    for line in tpath.read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[0] == "none":
            try:
                return float(parts[1])
            except ValueError:
                return None
    return None


def project_foot_on_branch(foot, p_segs, p_cum):
    """Find where a child's foot attaches along its parent's segment chain.
    Returns (sp, r0, r1) where sp is arc length along parent, r0 is parent radius
    at the fork, and r1 is parent radius at the next node past the fork.
    """
    best_d2 = float("inf")
    best_j = 0
    best_t = 0.0
    for j, (a, b, ra, rb, _) in enumerate(p_segs):
        ab = sub(b, a)
        ab2 = dot(ab, ab)
        if ab2 > 1e-12:
            t = max(0.0, min(1.0, dot(sub(foot, a), ab) / ab2))
        else:
            t = 0.0
        qpt = add(a, mul(ab, t))
        d = sub(foot, qpt)
        d2 = dot(d, d)
        if d2 < best_d2:
            best_d2 = d2
            best_j = j
            best_t = t
    a, b, ra, rb, _ = p_segs[best_j]
    seg_len = norm(sub(b, a))
    sp = p_cum[best_j] + best_t * seg_len
    r0 = ra + best_t * (rb - ra)
    if best_t < 0.999:
        r1 = rb
    elif best_j + 1 < len(p_segs):
        r1 = p_segs[best_j + 1][3]
    else:
        r1 = None
    return sp, r0, r1


# --- Analyzing our dumped skeleton with analyze.py's exact measures ---

def analyze_dump(path):
    segs, limbs, card_ys = read_tree_dump(path)
    if not segs or not limbs:
        raise ValueError(f"Empty tree dump: {path}")

    # Build branch records; exclude broken-leader stubs (same level as parent).
    br = {}
    n_broken_stubs = 0
    n_shed_stubs = 0
    for li, (first, count, lvl, parent) in enumerate(limbs):
        if count <= 0:
            continue
        if parent >= 0 and limbs[parent][2] == lvl:
            n_broken_stubs += 1
            continue
        if count == 1 and lvl >= 2:
            n_shed_stubs += 1
        bsegs = segs[first:first + count]
        pth = [bsegs[0][0]] + [s[1] for s in bsegs]
        rads = [bsegs[0][2]] + [s[3] for s in bsegs]
        cum = [0.0]
        for i in range(1, len(pth)):
            cum.append(cum[-1] + norm(sub(pth[i], pth[i - 1])))
        br[li] = {
            "order": lvl,
            "count": count,
            "segs": bsegs,
            "path": pth,
            "radii": rads,
            "cum": cum,
            "length": cum[-1],
            "parent": parent,
            "children": [],
        }

    for li, b in br.items():
        if b["parent"] in br:
            br[b["parent"]]["children"].append(li)

    root = 0
    trunk = br[root]
    ground = trunk["path"][0][1]
    all_pts = []
    for s in segs:
        all_pts.append(s[0])
        all_pts.append(s[1])
    top = max(p[1] for p in all_pts)
    H = top - ground
    trunk_r0 = trunk["radii"][0]
    # Radius ~1.5 m up (about 0.08 H on an 18-22 m tree, above the basal flare)
    trunk_r_above_flare = trunk["radii"][min(1, len(trunk["radii"]) - 1)]

    by = defaultdict(lambda: defaultdict(list))
    rot_pairs = defaultdict(list)
    forks_by_group = defaultdict(list)
    limb_rows = []

    for li, b in br.items():
        o = b["order"]
        L = b["length"]
        groups = [str(o)]
        # For our trees, a non-stub branch has >= 2 segments (shed stubs have 1 segment).
        if b["count"] >= 2:
            groups.append("r%d" % o)
        if o == 1 and L >= 0.15 * H:
            groups.append("limb")
        d = Fan([by[g] for g in groups])
        d["length"].append(L)
        d["length_H"].append(L / H)
        d["children"].append(len(b["children"]))
        d["children_per_H"].append(len(b["children"]) / (L / H) if L > 0 else None)
        d["nodes"].append(b["count"])
        d["base_radius"].append(b["radii"][0])
        d["base_radius_trunk"].append(b["radii"][0] / trunk_r0)
        d["tip_taper"].append(b["radii"][-1] / max(b["radii"][0], 1e-9))
        if L <= 0:
            continue

        # Exact same start/end window as analyze.py line 133
        f = max(0.2 * L, min(L, 2.5 * L / max(len(b["path"]) - 1, 1)))
        d0 = dir_at(b["path"], b["cum"], 0.0, f)
        d1 = dir_at(b["path"], b["cum"], L - f, L)
        chord_vec = sub(b["path"][-1], b["path"][0])
        chord_len = norm(chord_vec)
        chord = unit(chord_vec)
        d["elev_start"].append(elev(d0))
        d["elev_end"].append(elev(d1))
        d["elev_chord"].append(elev(chord))
        d["turn_total"].append(ang(d0, d1))
        d["droop"].append(elev(d0) - elev(d1))
        poc = L / max(chord_len, 1e-12)
        d["path_over_chord"].append(poc)
        # Our segments are already at smooth spacing (~0.05 H), comparable to oak's every-4th-node.
        # Record path_over_chord_s4 with the same formula for completeness too.
        if len(b["path"]) >= 9:
            pts4 = b["path"][::4] + ([b["path"][-1]] if (len(b["path"]) - 1) % 4 else [])
            l4 = sum(norm(sub(pts4[i], pts4[i - 1])) for i in range(1, len(pts4)))
            d["path_over_chord_s4"].append(l4 / max(chord_len, 1e-12))

        for t in (0.25, 0.5, 0.75, 1.0):
            p = point_at(b["path"], b["cum"], t * L)
            line = add(b["path"][0], mul(d0, t * L))
            d["sag_%g" % t].append((p[1] - line[1]) / L)

        off = 0.0
        for p in b["path"]:
            v = sub(p, b["path"][0])
            off = max(off, norm(sub(v, mul(chord, dot(v, chord)))))
        d["bow"].append(off / L)

        if o == 1 and L >= 0.15 * H:
            limb_rows.append({
                "height_H": (b["path"][0][1] - ground) / H,
                "length_H": L / H,
                "elev_start": elev(d0),
                "elev_chord": elev(chord),
                "elev_end": elev(d1),
                "reach_H": math.hypot(b["path"][-1][0] - b["path"][0][0],
                                      b["path"][-1][2] - b["path"][0][2]) / H,
                "tip_height_H": (b["path"][-1][1] - ground) / H,
                "path_over_chord": poc,
                "children": len(b["children"]),
                "base_radius_trunk": b["radii"][0] / trunk_r0,
            })

        if b["parent"] not in br:
            continue
        pb = br[b["parent"]]
        pL = pb["length"]
        sp, r0, r1 = project_foot_on_branch(b["path"][0], pb["segs"], pb["cum"])
        d["ratio_parent"].append(L / pL if pL > 0 else None)
        d["ratio_parent_rest"].append(L / (pL - sp) if pL - sp > 1e-6 else None)
        d["offset"].append(sp / pL if pL > 0 else None)
        d["fork_height_H"].append((b["path"][0][1] - ground) / H)
        pf = max(0.05 * pL, 1e-6)
        pdir = dir_at(pb["path"], pb["cum"], max(0.0, sp - pf), min(pL, sp + pf))
        d["angle"].append(ang(pdir, d0))
        d["angle_vertical"].append(90.0 - elev(d0))
        ref = (0.0, 1.0, 0.0) if abs(pdir[1]) < 0.9 else (1.0, 0.0, 0.0)
        u = unit(cross(pdir, ref))
        w = cross(pdir, u)
        az = math.degrees(math.atan2(dot(d0, w), dot(d0, u)))
        rot_pairs[b["parent"]].append((sp, az, o))

        r2 = b["radii"][0]
        if r0 and r0 > 1e-9:
            d["share"].append((r2 / r0) ** 2)
            d["radius_ratio"].append(r2 / r0)
            if r1 is not None:
                for g in groups:
                    forks_by_group[g].append((r0, r1, r2))

    for pbid, lst in rot_pairs.items():
        lst.sort()
        for a, b in zip(lst, lst[1:]):
            dphi = abs((b[1] - a[1] + 180.0) % 360.0 - 180.0)
            by[str(a[2])]["rotate"].append(dphi)
            by[str(a[2])]["sibling_gap_parentL"].append((b[0] - a[0]) / br[pbid]["length"])

    for g, lst in forks_by_group.items():
        by[g]["pipe_exponent"] = [pipe_expo(*t) for t in lst]
        by[g]["continuation_ratio"] = [t[1] / t[0] for t in lst]

    res = {
        "H": H,
        "ground": ground,
        "top": top,
        "n_segments": len(segs),
        "n_branches": len(br),
        "n_broken_stubs": n_broken_stubs,
        "n_shed_stubs": n_shed_stubs,
        "n_cards": len(card_ys),
        "whole_ms": read_times(path),
        "trunk_radius": trunk_r0,
        "trunk_radius_above_flare": trunk_r_above_flare,
        "orders": {},
    }
    for g in sorted(by, key=lambda k: (k[0].isalpha(), k)):
        res["orders"][g] = {k: summary(v) for k, v in by[g].items()}
        res["orders"][g]["count"] = len(by[g]["length"])
        res["orders"][g]["total_length"] = sum(by[g]["length"])

    res["segment_length"] = st.fmean(norm(sub(s[1], s[0])) for s in segs)

    limbs_list = sorted(((br[c]["path"][0][1] - ground), br[c]["length"], c) for c in trunk["children"])
    res["first_limb_H"] = limbs_list[0][0] / H if limbs_list else None
    big = [l for l in limbs_list if l[1] >= 0.15 * H]
    long_limbs = [l for l in limbs_list if l[1] >= 0.5 * H]
    res["first_big_limb_H"] = big[0][0] / H if big else None
    res["first_long_limb_H"] = long_limbs[0][0] / H if long_limbs else None
    res["limbs"] = sorted(limb_rows, key=lambda r: r["height_H"])

    # Trunk profile along vertices
    tr = [(p[1] - ground) / H for p in trunk["path"]]
    rr = [r / trunk_r0 for r in trunk["radii"]]
    res["trunk_profile"] = [{"height_H": tr[i], "radius": rr[i]} for i in range(len(tr))]
    tip = trunk["path"][-1]
    res["trunk_tip_height_H"] = (tip[1] - ground) / H
    res["trunk_lean_deg"] = ang(sub(tip, trunk["path"][0]), (0, 1, 0))

    cb = (big[0][0] if big else (limbs_list[0][0] if limbs_list else 0.0)) + ground
    xs = [p[0] for p in all_pts if p[1] >= cb]
    zs = [p[2] for p in all_pts if p[1] >= cb]
    if not xs:
        xs = [p[0] for p in all_pts]
        zs = [p[2] for p in all_pts]
    res["crown_skeleton"] = {
        "width_x_H": (max(xs) - min(xs)) / H,
        "width_z_H": (max(zs) - min(zs)) / H,
        "base_H": (cb - ground) / H,
        "height_H": (top - cb) / H,
    }

    if card_ys:
        hist = [0] * 10
        for y in card_ys:
            k = int((y - ground) / H * 10)
            if 0 <= k < 10:
                hist[k] += 1
        tot = max(1, sum(hist))
        res["foliage_by_height"] = [h / tot for h in hist]
    else:
        res["foliage_by_height"] = None

    return res


# --- Shared H-normalized skeleton renderer (matching height & framing across all trees) ---

class NormCanvas:
    """Renders segments in H-normalized space (y in [0, 1], horizontally centered)
    with a shared pixel scale so every tree has the exact same height and framing.
    """
    def __init__(self, u_half, v_lo, v_hi, width=760, ss=2):
        self.ss = ss
        self.w = width * ss
        span_u = 2.0 * u_half
        span_v = v_hi - v_lo
        self.h = int(round(self.w * span_v / span_u))
        self.s = self.w / span_u
        self.u_lo = -u_half
        self.v_hi = v_hi
        self.img = Image.new("RGB", (self.w, self.h), BG)
        self.draw = ImageDraw.Draw(self.img)

    def at(self, u, v):
        return (u - self.u_lo) * self.s, (self.v_hi - v) * self.s

    def draw_guides(self, is_top=False):
        if is_top:
            for r in (0.25, 0.50):
                x0, y0 = self.at(-r, r)
                x1, y1 = self.at(r, -r)
                self.draw.ellipse([x0, y0, x1, y1], outline=GRID_COL, width=self.ss)
            x0, y0 = self.at(0.0, self.v_hi)
            x1, y1 = self.at(0.0, self.v_hi - self.h / self.s)
            self.draw.line([x0, y0, x1, y1], fill=GRID_COL, width=self.ss)
            u_span = self.w / self.s
            x0, y0 = self.at(-u_span / 2, 0.0)
            x1, y1 = self.at(u_span / 2, 0.0)
            self.draw.line([x0, y0, x1, y1], fill=GRID_COL, width=self.ss)
            return
        for frac in (0.0, 0.25, 0.50, 0.75, 1.0):
            col = GROUND_COL if frac == 0.0 else GRID_COL
            _, y = self.at(0.0, frac)
            self.draw.line([(0, y), (self.w, y)], fill=col, width=self.ss)
            self.draw.text((8 * self.ss, y - 13 * self.ss), f"{frac:.2f}H", fill=LABEL_COL)

    def capsule(self, u0, v0, u1, v1, ra, rb, col):
        x0, y0 = self.at(u0, v0)
        x1, y1 = self.at(u1, v1)
        ra = max(ra * self.s, 0.55 * self.ss)
        rb = max(rb * self.s, 0.55 * self.ss)
        dx, dy = x1 - x0, y1 - y0
        d = math.hypot(dx, dy)
        if d < 1e-4:
            r = max(ra, rb)
            self.draw.ellipse([x0 - r, y0 - r, x0 + r, y0 + r], fill=col)
            return
        nx, ny = -dy / d, dx / d
        poly = [
            (x0 + nx * ra, y0 + ny * ra),
            (x1 + nx * rb, y1 + ny * rb),
            (x1 - nx * rb, y1 - ny * rb),
            (x0 - nx * ra, y0 - ny * ra),
        ]
        self.draw.polygon(poly, fill=col)
        if ra >= 1.2 * self.ss:
            self.draw.ellipse([x0 - ra, y0 - ra, x0 + ra, y0 + ra], fill=col)
        if rb >= 1.2 * self.ss:
            self.draw.ellipse([x1 - rb, y1 - rb, x1 + rb, y1 + rb], fill=col)

    def save(self, path):
        if self.ss > 1:
            out = self.img.resize((self.w // self.ss, self.h // self.ss), Image.Resampling.LANCZOS)
        else:
            out = self.img
        out.save(path, optimize=True)


def render_skeleton_views(segs, root_pos, out_dir, prefix, u_half=0.72):
    """Render front/side/top views for orders 0-2 ('main') and all orders ('all')
    using the exact same H-normalized framing.
    segs: list of (a, b, ra, rb, level).
    """
    pts = [s[0] for s in segs] + [s[1] for s in segs]
    ground = root_pos[1]
    top = max(p[1] for p in pts)
    H = max(top - ground, 1e-6)
    xs = [p[0] for p in pts]
    zs = [p[2] for p in pts]
    cx = 0.5 * (min(xs) + max(xs))
    cz = 0.5 * (min(zs) + max(zs))

    def norm_pt(p):
        return ((p[0] - cx) / H, (p[1] - ground) / H, (p[2] - cz) / H)

    # Draw finer orders first, thicker on top (matching oak-splat/src/render.py line 83)
    ordered = sorted(segs, key=lambda s: (-s[4], max(s[2], s[3])))

    views = {
        "front": (lambda p: (p[0], p[1]), False),
        "side":  (lambda p: (p[2], p[1]), False),
        "top":   (lambda p: (p[0], -p[2]), True),
    }
    paths = {}
    for vname, (proj, is_top) in views.items():
        for max_ord, suffix in ((2, "main"), (6, "all")):
            if is_top:
                c = NormCanvas(u_half, -u_half, u_half, width=640, ss=2)
            else:
                c = NormCanvas(u_half, -0.05, 1.05, width=720, ss=2)
            c.draw_guides(is_top=is_top)
            for a, b, ra, rb, lvl in ordered:
                if lvl > max_ord:
                    continue
                na, nb = norm_pt(a), norm_pt(b)
                u0, v0 = proj(na)
                u1, v1 = proj(nb)
                col = ORDER_RGB[min(lvl, len(ORDER_RGB) - 1)]
                c.capsule(u0, v0, u1, v1, ra / H, rb / H, col)
            fname = f"{prefix}-{vname}-{suffix}.png"
            c.save(Path(out_dir) / fname)
            paths[f"{vname}-{suffix}"] = fname
    return paths


def load_oak_splat_segs():
    """Load the oak splat skeleton segments via its local decode.py (read-only)."""
    src_dir = OAK_DIR / "src"
    if not (OAK_DIR / "source/nodes.txt").exists() or not (src_dir / "decode.py").exists():
        return None, None
    sys.path.insert(0, str(src_dir))
    try:
        import decode  # type: ignore
        m = decode.meta()
        P, R, par, O = decode.nodes(m)
        segs = []
        for i in range(len(P)):
            if par[i] >= 0:
                segs.append((P[par[i]], P[i], R[par[i]], R[i], O[i]))
        return segs, P[m["root"]]
    finally:
        if str(src_dir) in sys.path:
            sys.path.remove(str(src_dir))


# --- Formatting & HTML generation ---

def fmt(x, d=2):
    return "–" if x is None else ("%.*f" % (d, x))


def cell_med(orders, g, k, d=2, rng=True):
    s = orders.get(g, {}).get(k)
    if not s:
        return "–"
    t = fmt(s["median"], d)
    if not rng:
        return t
    return f'{t} <span class="r">({fmt(s["p10"], d)}–{fmt(s["p90"], d)})</span>'


def cell_mean(orders, g, k, d=2):
    s = orders.get(g, {}).get(k)
    return fmt(s["mean"], d) if s else "–"


def sw(o):
    return f'<span class="sw" style="background:{ORDER_HEX[min(int(o), 6)]}"></span>'


def range_class(val, ref_stat):
    """Highlight whether our median sits inside oak's [p10, p90], close, or outside."""
    if val is None or not ref_stat:
        return ""
    lo, med, hi = ref_stat["p10"], ref_stat["median"], ref_stat["p90"]
    span = max(hi - lo, abs(med) * 0.25, 1e-4)
    if lo <= val <= hi:
        return "ok"
    if lo - 0.25 * span <= val <= hi + 0.25 * span:
        return "near"
    return "miss"


def limb_band_elevs(limbs):
    bands = [("low <0.3H", []), ("mid 0.3–0.6H", []), ("high >0.6H", [])]
    for l in limbs:
        h = l["height_H"]
        if h < 0.3:
            bands[0][1].append(l["elev_chord"])
        elif h <= 0.6:
            bands[1][1].append(l["elev_chord"])
        else:
            bands[2][1].append(l["elev_chord"])
    out = []
    for name, xs in bands:
        if xs:
            out.append(f"{name}: {st.median(xs):.0f}° (n={len(xs)})")
        else:
            out.append(f"{name}: –")
    return "; ".join(out)


def trunk_svg(trees_data):
    """Small SVG comparing trunk radius/root_radius vs height/H across all trees."""
    w, h = 560, 220
    pad_l, pad_r, pad_t, pad_b = 44, 16, 16, 32
    pw, ph = w - pad_l - pad_r, h - pad_t - pad_b
    colors = ["#e8c98a", "#c86e46", "#82be5a", "#5a82dc", "#be78dc"]

    def xy(hh, rr):
        return pad_l + hh * pw, pad_t + (1.0 - rr) * ph

    parts = [f'<svg viewBox="0 0 {w} {h}" width="{w}" height="{h}" style="background:#1c1f24;border:1px solid #333;max-width:100%">']
    for frac in (0.0, 0.25, 0.5, 0.75, 1.0):
        x0, y0 = xy(0.0, frac)
        x1, _ = xy(1.0, frac)
        parts.append(f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y0:.1f}" stroke="#2b2f38"/>')
        parts.append(f'<text x="{pad_l - 6}" y="{y0 + 4:.1f}" fill="#8a8880" font-size="11" text-anchor="end">{frac:.2f}</text>')
        gx, gy0 = xy(frac, 0.0)
        _, gy1 = xy(frac, 1.0)
        parts.append(f'<line x1="{gx:.1f}" y1="{gy0:.1f}" x2="{gx:.1f}" y2="{gy1:.1f}" stroke="#2b2f38"/>')
        parts.append(f'<text x="{gx:.1f}" y="{h - 10}" fill="#8a8880" font-size="11" text-anchor="middle">{frac:.2f}H</text>')

    for idx, (name, res) in enumerate(trees_data):
        prof = res.get("trunk_profile") or []
        if not prof:
            continue
        col = colors[idx % len(colors)]
        pts = " ".join(f"{xy(p['height_H'], p['radius'])[0]:.1f},{xy(p['height_H'], p['radius'])[1]:.1f}" for p in prof)
        parts.append(f'<polyline fill="none" stroke="{col}" stroke-width="2.2" points="{pts}"/>')
        lx = pad_l + 10
        ly = pad_t + 14 + idx * 16
        parts.append(f'<line x1="{lx}" y1="{ly - 4}" x2="{lx + 18}" y2="{ly - 4}" stroke="{col}" stroke-width="2.4"/>')
        parts.append(f'<text x="{lx + 24}" y="{ly}" fill="#d8d6d0" font-size="12">{html.escape(name)}</text>')
    parts.append("</svg>")
    return "".join(parts)


def write_comparison_html(out_dir, trees, oak_res, notes_html=""):
    """trees: list of dicts {name, slug, res, imgs, is_oak_ref}."""
    out_dir = Path(out_dir)

    def rel(target):
        return os.path.relpath(target, out_dir).replace("\\", "/")

    # --- Visual comparison rows ---
    def fig_row(title, img_key, extra_figs=None):
        cards = []
        for t in trees:
            src = t["imgs"].get(img_key)
            if src:
                cards.append(f'<figure><img src="{html.escape(src)}"><figcaption>{html.escape(t["name"])}</figcaption></figure>')
        if extra_figs:
            for src, cap in extra_figs:
                cards.append(f'<figure><img src="{html.escape(src)}"><figcaption>{cap}</figcaption></figure>')
        return f'<h3>{title}</h3><div class="row">{"".join(cards)}</div>'

    splat_front = rel(OAK_DIR / "splats-front.png") if (OAK_DIR / "splats-front.png").exists() else None
    maple_photo = rel(BARE_MAPLE_PHOTO) if BARE_MAPLE_PHOTO.exists() else None

    # --- Whole-tree summary table ---
    def whole_val(t, fn):
        return fn(t["res"], t["is_oak_ref"])

    whole_rows_spec = [
        ("Trunk base radius / H", lambda r, _: fmt(r["trunk_radius"] / r["H"], 3)),
        ("Lowest limb / H", lambda r, _: fmt(r.get("first_limb_H"))),
        ("Lowest big limb (≥0.15H) / H", lambda r, _: fmt(r.get("first_big_limb_H"))),
        ("Lowest long limb (≥0.5H) / H", lambda r, oak: fmt(
            r["limbs"][3]["height_H"] if oak and len(r.get("limbs", [])) > 3 else r.get("first_long_limb_H"))),
        ("Trunk tip height / H", lambda r, _: fmt(r.get("trunk_tip_height_H"))),
        ("Trunk lean (°)", lambda r, _: fmt(r.get("trunk_lean_deg"), 0)),
        ("Trunk path / chord", lambda r, oak: fmt(
            r["orders"]["0"]["path_over_chord_s4"]["median"] if oak else r["orders"]["0"]["path_over_chord"]["median"])),
        ("Limbs (all / ≥0.15H)", lambda r, _: f'{r["orders"]["1"]["count"]} / {r["orders"].get("limb", {}).get("count", 0)}'),
        ("Crown width X, Z / H", lambda r, _: f'{fmt(r["crown_skeleton"]["width_x_H"])}, {fmt(r["crown_skeleton"]["width_z_H"])}'),
        ("Crown height / H", lambda r, _: fmt(r["crown_skeleton"]["height_H"])),
        ("Crown aspect (mean W / crown H)", lambda r, _: fmt(
            0.5 * (r["crown_skeleton"]["width_x_H"] + r["crown_skeleton"]["width_z_H"]) / max(r["crown_skeleton"]["height_H"], 1e-6))),
        ("Limb chord elev by height", lambda r, _: limb_band_elevs(r.get("limbs", []))),
        ("Segments / nodes", lambda r, oak: str(r.get("n_nodes") if oak else r.get("n_segments"))),
        ("Branches (shed / broken stubs)", lambda r, oak: str(r["n_branches"]) if oak else f'{r["n_branches"]} ({r.get("n_shed_stubs", 0)} / {r.get("n_broken_stubs", 0)})'),
        ("Growth time (ms)", lambda r, oak: "–" if oak else fmt(r.get("whole_ms"), 1)),
    ]
    whole_head = "<tr><th>Whole-tree measure</th>" + "".join(f"<th>{html.escape(t['name'])}</th>" for t in trees) + "</tr>"
    whole_rows = []
    for label, fn in whole_rows_spec:
        cells = "".join(f"<td>{whole_val(t, fn)}</td>" for t in trees)
        whole_rows.append(f'<tr><td class="l">{label}</td>{cells}</tr>')

    # --- Per-order side-by-side comparison tables ---
    # For path/chord: compare our path_over_chord against oak's path_over_chord_s4 (every 4th node, jitter removed).
    order_measures = [
        ("count", "Count", "count", 0, False),
        ("length_H", "Length / H", "med", 3, True),
        ("ratio_parent", "Length / parent length", "med", 2, True),
        ("ratio_parent_rest", "Length / parent beyond fork", "med", 2, True),
        ("offset", "Fork along parent (0–1)", "med", 2, True),
        ("children", "Children (med, mean)", "medmean", 1, True),
        ("children_per_H", "Children per H of length", "med", 0, True),
        ("angle", "Angle off parent at fork (°)", "med", 0, True),
        ("angle_vertical", "Start angle off vertical (°)", "med", 0, True),
        ("elev_start", "Elevation at start (°, + up)", "med", 0, True),
        ("elev_chord", "Chord elevation (°)", "med", 0, True),
        ("elev_end", "Elevation at end (°)", "med", 0, True),
        ("droop", "Droop: start − end elev (°)", "med", 0, True),
        ("turn_total", "Turn: start to end dir (°)", "med", 0, True),
        ("sag_1", "Tip above start line / L", "med", 2, True),
        ("bow", "Largest offset from chord / L", "med", 2, True),
        ("path_over_chord_cmp", "Path / chord (oak: every 4th node)", "poc", 2, True),
        ("share", "Cross-section share at fork (r²/R²)", "med", 2, True),
        ("radius_ratio", "Radius / parent radius at fork", "med", 2, True),
        ("continuation_ratio", "Parent continuation ratio (r₁/r₀)", "med", 2, True),
        ("pipe_exponent", "Pipe exponent (r₀ⁿ = r₁ⁿ + r₂ⁿ)", "med", 2, False),
        ("tip_taper", "Tip radius / base radius", "med", 2, True),
    ]

    def render_order_table(group_key, title, badge_ord, note=""):
        head = "<tr><th>Measure</th>" + "".join(f"<th>{html.escape(t['name'])}</th>" for t in trees) + "</tr>"
        rows = []
        oak_g = oak_res["orders"].get(group_key, {})
        for key, label, kind, dec, do_color in order_measures:
            cells = []
            for t in trees:
                orders = t["res"]["orders"]
                gd = orders.get(group_key, {})
                cls = ""
                if kind == "count":
                    val_str = str(gd.get("count", 0))
                elif kind == "medmean":
                    val_str = f'{cell_med(orders, group_key, key, 0, False)}, {cell_mean(orders, group_key, key, 1)}'
                    if do_color and not t["is_oak_ref"] and gd.get(key) and oak_g.get(key):
                        cls = range_class(gd[key]["median"], oak_g[key])
                elif kind == "poc":
                    k_use = "path_over_chord_s4" if t["is_oak_ref"] else "path_over_chord"
                    val_str = cell_med(orders, group_key, k_use, dec)
                    if do_color and not t["is_oak_ref"] and gd.get(k_use) and oak_g.get("path_over_chord_s4"):
                        cls = range_class(gd[k_use]["median"], oak_g["path_over_chord_s4"])
                else:
                    val_str = cell_med(orders, group_key, key, dec)
                    if do_color and not t["is_oak_ref"] and gd.get(key) and oak_g.get(key):
                        cls = range_class(gd[key]["median"], oak_g[key])
                cells.append(f'<td class="{cls}">{val_str}</td>')
            rows.append(f'<tr><td class="l">{label}</td>{"".join(cells)}</tr>')
        note_p = f'<p class="r">{note}</p>' if note else ""
        return f'<h3>{sw(badge_ord)}{title}</h3>{note_p}<div class="scroll"><table>{head}{"".join(rows)}</table></div>'

    order_tables = "\n".join([
        render_order_table("limb", "Big limbs (order 1, length ≥ 0.15 H) — primary ground truth", 1,
                           "Oak's 22 long limbs (excluding 43 extraction stubs of 1–3 nodes) vs our order-1 limbs ≥ 0.15 H. Shading compares each tree's median against the oak's p10–p90 band (green = inside, amber = within 25% of band, red = outside; maple is a different species and is expected to differ)."),
        render_order_table("r1", "Order 1 (resolved limbs)", 1,
                           "Oak: ≥ 6 nodes (25 limbs). Our trees: ≥ 2 segments (non-stub)."),
        render_order_table("r2", "Order 2 (resolved branches) — primary ground truth", 2,
                           "Oak: ≥ 6 nodes (156 branches). Our trees: ≥ 2 segments (excluding 1-segment shed stubs)."),
        render_order_table("r3", "Order 3 (branchlets — caution on oak radii & completeness)", 3,
                           "Oak radii at order 3 are 61% clamped to the extraction floor and fine twigs are hidden inside foliage; compare angles, droop, and path/chord rather than count or radius share."),
    ])

    # --- Long limbs per-tree tables ---
    limb_tables = []
    for t in trees:
        lrows = []
        for l in t["res"].get("limbs", []):
            lrows.append(
                f'<tr><td>{fmt(l["height_H"])}</td><td>{fmt(l["length_H"])}</td><td>{fmt(l["reach_H"])}</td>'
                f'<td>{fmt(l["tip_height_H"])}</td><td>{fmt(l["elev_start"], 0)}</td>'
                f'<td>{fmt(l["elev_chord"], 0)}</td><td>{fmt(l["elev_end"], 0)}</td>'
                f'<td>{fmt(l.get("path_over_chord"), 2)}</td><td>{fmt(l.get("children"), 0)}</td></tr>'
            )
        limb_tables.append(
            f'<details {"open" if not t["is_oak_ref"] else ""}><summary>{html.escape(t["name"])} — {len(lrows)} limbs ≥ 0.15 H</summary>'
            f'<div class="scroll"><table><tr><th>Fork H</th><th>Len H</th><th>Reach H</th><th>Tip H</th>'
            f'<th>Elev start°</th><th>Elev chord°</th><th>Elev end°</th><th>Path/chord</th><th>Kids</th></tr>'
            f'{"".join(lrows)}</table></div></details>'
        )

    legend = " ".join(f"{sw(i)}{lbl}" for i, lbl in enumerate(["trunk", "1 limb", "2 branch", "3 branchlet", "4 twig", "5", "6"]))
    ref_row = ""
    if splat_front or maple_photo:
        ref_cards = []
        if splat_front:
            ref_cards.append(f'<figure><img src="{html.escape(splat_front)}"><figcaption>Oak splat crown massing (front, autumn)</figcaption></figure>')
        if maple_photo:
            ref_cards.append(f'<figure><img src="{html.escape(maple_photo)}"><figcaption>Bare Norway maple reference photo (tall clear trunk, 6–10 ascending limbs, open sky gaps)</figcaption></figure>')
        ref_row = f'<h3>Reference massing &amp; bare maple</h3><div class="row">{"".join(ref_cards)}</div>'

    page = f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Task 133: Tree skeleton fit against references</title><style>
body {{ background: #16181b; color: #d8d6d0; font: 15px/1.5 -apple-system, system-ui, sans-serif; margin: 0 auto; max-width: 1600px; padding: 16px; }}
h1 {{ font-size: 22px; margin-bottom: 4px; }}
h2 {{ font-size: 18px; margin-top: 36px; border-top: 1px solid #333; padding-top: 16px; }}
h3 {{ font-size: 15px; margin-top: 22px; color: #e8c98a; }}
code {{ color: #e8c98a; }} a {{ color: #8fb8e8; }}
.row {{ display: flex; flex-wrap: wrap; gap: 12px; align-items: flex-start; }}
figure {{ margin: 0; flex: 1 1 300px; max-width: 520px; }}
img {{ width: 100%; height: auto; display: block; border: 1px solid #333; background: #16181b; }}
figcaption {{ font-size: 13px; color: #a8a6a0; margin-top: 4px; }}
.note {{ background: #22252a; border-left: 3px solid #e8c98a; padding: 10px 14px; margin: 12px 0; }}
.scroll {{ overflow-x: auto; }}
table {{ border-collapse: collapse; font-size: 13px; font-variant-numeric: tabular-nums; margin: 8px 0; }}
th {{ font-weight: 500; color: #a8a6a0; text-align: right; padding: 5px 10px; border-bottom: 1px solid #333; white-space: nowrap; }}
td {{ text-align: right; padding: 5px 10px; border-bottom: 1px solid #262930; white-space: nowrap; }}
td.l, th:first-child {{ text-align: left; }}
td.ok {{ background: rgba(90, 170, 90, 0.14); }}
td.near {{ background: rgba(220, 175, 70, 0.16); }}
td.miss {{ background: rgba(215, 95, 85, 0.18); }}
.r {{ color: #8a8880; font-size: 12px; }}
.sw {{ display: inline-block; width: 10px; height: 10px; border-radius: 2px; margin-right: 6px; vertical-align: middle; }}
details {{ margin: 10px 0; }} summary {{ cursor: pointer; color: #d8d6d0; font-weight: 500; }}
</style></head><body>
<h1>Task 133: Tree skeleton measurements against the scanned oak &amp; bare maple</h1>
<p>Generated by <code>tools/tree_measure.py</code> using the exact per-order formulas of <code>build/notes/tree/oak-splat/src/analyze.py</code>.
All renders share the exact same height-normalized camera framing (vertical <code>-0.05 H .. 1.05 H</code>, horizontal <code>±0.72 H</code>, guide lines every <code>0.25 H</code>) so tree proportions, crown width/height, and limb structure compare 1:1.</p>
<p class="note"><strong>Ground-truth scope:</strong> Treat the scanned oak as ground truth for resolved orders 0–2 (<code>main</code> views) and overall crown massing (<code>splats-front.png</code>). Do <em>not</em> match oak's orders 3–6 (foliage noise / missing fine twigs), raw 1–3 node stubs, clamped radii above order 2, rotate angles, or the 3 ground-touching extraction glitches at 0.07–0.14 H. Order legend: {legend}</p>

<h2>1. Main wood (orders 0–2) — shared height &amp; framing</h2>
{fig_row("Front (along z)", "front-main")}
{fig_row("Side (along x)", "side-main")}
{fig_row("Top (down y)", "top-main")}

<h2>2. Full skeleton (all orders) &amp; visual references</h2>
{fig_row("Front (all orders)", "front-all")}
{fig_row("Side (all orders)", "side-all")}
{fig_row("Top (all orders)", "top-all")}
{ref_row}

<h2>3. Whole-tree numbers &amp; trunk taper</h2>
<div class="scroll"><table>{whole_head}{"".join(whole_rows)}</table></div>
<h3>Trunk radius / root radius vs height (H)</h3>
{trunk_svg([(t["name"], t["res"]) for t in trees])}

<h2>4. Per-order comparison tables</h2>
<p class="r">Medians with 10th–90th percentiles in grey. For Path / chord, our trees' full polyline path/chord (segment spacing ~0.05 H) is compared against the oak's every-4th-node path/chord (spacing ~0.054 H, removing splat-extraction node jitter).</p>
{order_tables}

<h2>5. Long limbs (≥ 0.15 H) detail</h2>
{"".join(limb_tables)}

{notes_html}
</body></html>
'''
    index_path = out_dir / "index.html"
    index_path.write_text(page, encoding="utf-8")
    return index_path


def print_summary(name, res):
    o = res["orders"]
    cs = res["crown_skeleton"]
    print(f"=== {name} ===")
    print(f"  H={res['H']:.2f}, segs={res.get('n_segments')}, branches={res['n_branches']} "
          f"(shed_stubs={res.get('n_shed_stubs', 0)}, broken_stubs={res.get('n_broken_stubs', 0)}), "
          f"cards={res.get('n_cards', 0)}, time={fmt(res.get('whole_ms'), 1)} ms")
    print(f"  trunk r0/H={res['trunk_radius']/res['H']:.3f}, tip={res['trunk_tip_height_H']:.2f}H, "
          f"lean={res['trunk_lean_deg']:.1f}°, first_limb={fmt(res['first_limb_H'])}H, "
          f"first_big={fmt(res['first_big_limb_H'])}H")
    print(f"  crown Wx={cs['width_x_H']:.2f}H, Wz={cs['width_z_H']:.2f}H, base={cs['base_H']:.2f}H, "
          f"crownH={cs['height_H']:.2f}H, aspect={0.5*(cs['width_x_H']+cs['width_z_H'])/max(cs['height_H'],1e-6):.2f}")
    print(f"  limb chord elevs: {limb_band_elevs(res.get('limbs', []))}")
    for g in ("limb", "r1", "r2", "r3"):
        gd = o.get(g)
        if not gd:
            continue
        def m(k, d=2):
            s = gd.get(k)
            return f"{s['median']:.{d}f}({s['p10']:.{d}f}-{s['p90']:.{d}f})" if s else "-"
        print(f"  [{g:4s}] n={gd['count']:4d}  len/H={m('length_H',3)}  len/par={m('ratio_parent')}  "
              f"kids={m('children',0)}  ang={m('angle',0)}°  elev={m('elev_start',0)}->{m('elev_end',0)}° "
              f"droop={m('droop',0)}°  p/c={m('path_over_chord')}  bow={m('bow')}  share={m('share')}  "
              f"cont={m('continuation_ratio')}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dump", help="Measure a single tree-*-whole.bin and print summary to stdout")
    ap.add_argument("--tree", action="append", default=[],
                    help="LABEL=PATH to a tree-*-whole.bin to include in the comparison page")
    ap.add_argument("--out", default=str(ROOT / "build/notes/tree/skeleton-fit"),
                    help="Output directory for renders, results JSON, and index.html")
    ap.add_argument("--oak-json", default=str(OAK_DIR / "results.json"))
    ap.add_argument("--notes-html", default="", help="Optional HTML file to append at the bottom of the page")
    args = ap.parse_args()

    if args.dump:
        res = analyze_dump(args.dump)
        print_summary(args.dump, res)
        return

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    oak_res = json.loads(Path(args.oak_json).read_text(encoding="utf-8"))
    # Re-render oak splat with the exact same H-normalized framing
    oak_segs, oak_root = load_oak_splat_segs()
    if oak_segs is not None:
        oak_imgs = render_skeleton_views(oak_segs, oak_root, out_dir, "oak-splat")
    else:
        oak_imgs = {
            "front-main": os.path.relpath(OAK_DIR / "skeleton-front-main.png", out_dir).replace("\\", "/"),
            "side-main": os.path.relpath(OAK_DIR / "skeleton-side-main.png", out_dir).replace("\\", "/"),
            "front-all": os.path.relpath(OAK_DIR / "skeleton-front.png", out_dir).replace("\\", "/"),
            "side-all": os.path.relpath(OAK_DIR / "skeleton-side.png", out_dir).replace("\\", "/"),
            "top-all": os.path.relpath(OAK_DIR / "skeleton-top.png", out_dir).replace("\\", "/"),
        }

    trees = [{
        "name": "Oak splat (reference)",
        "slug": "oak-splat",
        "res": oak_res,
        "imgs": oak_imgs,
        "is_oak_ref": True,
    }]

    all_results = {"oak-splat": oak_res}
    for idx, spec in enumerate(args.tree):
        if "=" not in spec:
            sys.exit(f"--tree expects LABEL=PATH, got: {spec}")
        label, path = spec.split("=", 1)
        slug = f"tree-{idx + 1}"
        segs, limbs, _ = read_tree_dump(path)
        res = analyze_dump(path)
        print_summary(label, res)
        root_pos = segs[0][0]
        imgs = render_skeleton_views(segs, root_pos, out_dir, slug)
        trees.append({
            "name": label,
            "slug": slug,
            "res": res,
            "imgs": imgs,
            "is_oak_ref": False,
        })
        all_results[label] = res

    (out_dir / "results.json").write_text(json.dumps(all_results, indent=1), encoding="utf-8")
    notes = Path(args.notes_html).read_text(encoding="utf-8") if args.notes_html else ""
    index_path = write_comparison_html(out_dir, trees, oak_res, notes_html=notes)
    print(f"Wrote {index_path}")
    print(f"URL: file:///{str(index_path.resolve()).replace(chr(92), '/')}")


if __name__ == "__main__":
    main()
