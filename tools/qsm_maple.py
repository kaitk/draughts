#!/usr/bin/env python3
"""Import the Espoo Norway maple QSM (BayesForest / Potapov et al. 2017) into a
normalized skeleton for the renderer, plus debug previews and provenance report.

Reads build/notes/tree/espoo-maple/source/morpho-clones/EspooData.mat (pure-Python
MAT v5 reader, falling back to EspooSegData.txt) and writes:
  - build/notes/tree/espoo-maple/provenance.txt
  - build/notes/tree/espoo-maple/preview.png             (raw scan, by order)
  - build/notes/tree/espoo-maple/preview-neutral.png     (raw scan, neutral)
  - build/notes/tree/espoo-maple/preview-aged.png        (aged mature maple, by order)
  - build/notes/tree/espoo-maple/preview-aged-neutral.png
  - build/notes/tree/espoo-maple/maple-raw.txt           (unmodified scan skeleton)
  - build/notes/tree/espoo-maple/maple.txt               (aged mature maple for renderer)

Format of maple.txt (generic QSM skeleton, Y-up, foot at origin, height normalized to 1.0):
  qsm 1
  height_m <height_in_metres>
  nodes <N>
  x y z radius parent order branch_id
  ...

Pure Python + numpy + PIL. Run with:
  python3 tools/qsm_maple.py [--raw] [--height 20.0] [--bole 2.0] [--spread 1.18] [--trunk-d 0.80]
"""
import argparse
import hashlib
import math
import os
import struct
import sys
import zlib
from collections import Counter

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "build", "notes", "tree", "espoo-maple")
SRC_DIR = os.path.join(OUT_DIR, "source", "morpho-clones")
ZIP_PATH = os.path.join(OUT_DIR, "source", "morpho-clones.zip")
MAT_PATH = os.path.join(SRC_DIR, "EspooData.mat")
SEG_TXT = os.path.join(SRC_DIR, "EspooSegData.txt")
BRA_TXT = os.path.join(SRC_DIR, "EspooBraData.txt")

SOURCE_URL = "https://webpages.tuni.fi/inverse/app/bayesforest/v1/morpho-clones.zip"
DOI_URL = "https://doi.org/10.5524/100337"
PAPER_URL = "https://doi.org/10.1093/gigascience/gix079"

# Drop degenerate zero-length cylinders (< 0.5 mm) while re-parenting their children.
MIN_SEG_LEN_M = 5e-4


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(1 << 20)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def read_mat5(path):
    """Minimal pure-Python MATLAB v5 MAT-file reader for numeric & cell arrays."""
    with open(path, "rb") as f:
        hdr = f.read(128)
        data = f.read()
    if hdr[126:128] != b"IM":
        raise ValueError(f"Unsupported MAT endianness: {hdr[124:128]!r}")

    mi_types = {
        1: "i1", 2: "u1", 3: "i2", 4: "u2", 5: "i4", 6: "u4",
        7: "f4", 9: "f8", 12: "i8", 13: "u8",
    }

    def read_elem(buf, off):
        t0, t1 = struct.unpack_from("<II", buf, off)
        if (t0 >> 16) != 0:
            dtype = t0 & 0xFFFF
            nbytes = t0 >> 16
            return dtype, buf[off + 4:off + 4 + nbytes], off + 8
        dtype, nbytes = t0, t1
        nxt = off + 8 + ((nbytes + 7) & ~7)
        return dtype, buf[off + 8:off + 8 + nbytes], nxt

    def parse_matrix(buf):
        off = 0
        _, flags_raw, off = read_elem(buf, off)
        mx_class = struct.unpack("<II", flags_raw)[0] & 0xFF
        _, dims_raw, off = read_elem(buf, off)
        dims = struct.unpack("<" + "i" * (len(dims_raw) // 4), dims_raw)
        _, name_raw, off = read_elem(buf, off)
        name = name_raw.decode("ascii", errors="replace")
        if mx_class == 1:  # cell array
            ncells = 1
            for d in dims:
                ncells *= d
            cells = []
            for _ in range(ncells):
                dt, cr, off = read_elem(buf, off)
                if dt != 14:
                    raise ValueError(f"Expected miMATRIX inside cell, got {dt}")
                _, val = parse_matrix(cr)
                cells.append(val)
            return name, (dims, cells)
        if mx_class in (6, 7, 8, 9, 10, 11, 12, 13, 14, 15):  # numeric
            dt, pr, off = read_elem(buf, off)
            arr = np.frombuffer(pr, dtype="<" + mi_types[dt]).reshape(dims, order="F")
            return name, arr.astype(np.float64, copy=True)
        return name, None

    out = {}
    pos = 0
    while pos < len(data):
        dt, raw, pos = read_elem(data, pos)
        if dt == 15:  # miCOMPRESSED
            raw = zlib.decompress(raw)
            dt, raw, _ = read_elem(raw, 0)
        if dt == 14:  # miMATRIX
            name, val = parse_matrix(raw)
            out[name] = val
    return out


def load_espoo_qsm():
    if os.path.exists(MAT_PATH):
        mat = read_mat5(MAT_PATH)
        dims, cells = mat["EspooData"]
        # MATLAB column-major: (1,1) = cells[0] (segments), (1,2) = cells[dims[0]] (branches)
        seg = cells[0]
        bra = cells[dims[0]]
        src_used = MAT_PATH
    elif os.path.exists(SEG_TXT):
        seg = np.loadtxt(SEG_TXT, dtype=np.float64)
        bra = np.loadtxt(BRA_TXT, dtype=np.float64) if os.path.exists(BRA_TXT) else None
        src_used = SEG_TXT
    else:
        raise FileNotFoundError(f"Neither {MAT_PATH} nor {SEG_TXT} found")
    return seg, bra, src_used


def qsm_to_yup(pts, origin):
    """Right-handed orthonormal transform from QSM Z-up to engine Y-up, recentered at origin.
    (x_q, y_q, z_q) -> (x_q - x0, z_q - z0, -(y_q - y0))  (det = +1).
    """
    d = pts - origin
    return np.column_stack([d[:, 0], d[:, 2], -d[:, 1]])


def axis_to_yup(ax):
    return np.column_stack([ax[:, 0], ax[:, 2], -ax[:, 1]])


def render_preview(starts, ends, radii, orders, out_path, neutral=False):
    """Render 2x2 contact sheet: Front (+Z), Side (+X), Oblique (35 deg), Top (+Y)."""
    W, H = 720, 720
    canvas = Image.new("RGB", (W * 2, H * 2), (245, 245, 242))

    # Order palette (distinct colors for orders 0..8)
    palette = [
        (55, 38, 28),    # 0 trunk
        (175, 55, 40),   # 1 primary limbs
        (210, 125, 30),  # 2 secondary
        (45, 135, 75),   # 3 tertiary
        (40, 110, 175),  # 4 order 4
        (125, 70, 165),  # 5 order 5
        (185, 75, 145),  # 6 order 6
        (110, 110, 110), # 7+
    ]

    all_pts = np.vstack([starts, ends])
    y_min, y_max = all_pts[:, 1].min(), all_pts[:, 1].max()
    x_ext = max(abs(all_pts[:, 0].min()), abs(all_pts[:, 0].max()))
    z_ext = max(abs(all_pts[:, 2].min()), abs(all_pts[:, 2].max()))
    span = max(y_max - y_min, 2.0 * max(x_ext, z_ext)) * 1.12
    yc = 0.5 * (y_min + y_max)

    views = [
        ("Front (XY)", lambda p: (p[:, 0], p[:, 1], p[:, 2])),
        ("Side (ZY)", lambda p: (p[:, 2], p[:, 1], -p[:, 0])),
        ("Oblique 35°", lambda p: (
            p[:, 0] * math.cos(math.radians(35)) - p[:, 2] * math.sin(math.radians(35)),
            p[:, 1],
            p[:, 0] * math.sin(math.radians(35)) + p[:, 2] * math.cos(math.radians(35)),
        )),
        ("Top (XZ)", lambda p: (p[:, 0], -p[:, 2], p[:, 1])),
    ]

    for idx, (label, proj) in enumerate(views):
        panel = Image.new("RGB", (W, H), (248, 247, 244))
        draw = ImageDraw.Draw(panel)

        u0, v0, d0 = proj(starts)
        u1, v1, d1 = proj(ends)
        depth = 0.5 * (d0 + d1)
        order_idx = np.argsort(depth)  # painter's back-to-front

        scale = (W - 60) / span
        if label.startswith("Top"):
            v_mid = 0.0
        else:
            v_mid = yc
            # Ground line
            gy = int(H * 0.5 - (0.0 - v_mid) * scale)
            draw.line([(20, gy), (W - 20, gy)], fill=(205, 200, 190), width=1)

        # Draw 1 m grid lines faintly
        for m in range(-10, 15):
            px = int(W * 0.5 + m * scale)
            if 20 <= px <= W - 20:
                draw.line([(px, 20), (px, H - 20)], fill=(236, 234, 228), width=1)
            py = int(H * 0.5 - (m - v_mid) * scale)
            if 20 <= py <= H - 20:
                draw.line([(20, py), (W - 20, py)], fill=(236, 234, 228), width=1)

        for i in order_idx:
            x0 = W * 0.5 + u0[i] * scale
            y0 = H * 0.5 - (v0[i] - v_mid) * scale
            x1 = W * 0.5 + u1[i] * scale
            y1 = H * 0.5 - (v1[i] - v_mid) * scale
            w_px = max(1, int(round(radii[i] * 2.0 * scale)))
            if neutral:
                shade = int(max(30, min(115, 55 + orders[i] * 9)))
                col = (shade, int(shade * 0.92), int(shade * 0.84))
            else:
                col = palette[min(int(orders[i]), len(palette) - 1)]
            draw.line([(x0, y0), (x1, y1)], fill=col, width=w_px)

        draw.text((16, 12), label, fill=(30, 30, 30))
        if idx == 0 and not neutral:
            for oi in range(min(7, len(palette))):
                draw.rectangle([(16, 36 + oi * 16), (28, 48 + oi * 16)], fill=palette[oi])
                draw.text((34, 35 + oi * 16), f"order {oi}", fill=(40, 40, 40))

        gx = (idx % 2) * W
        gy = (idx // 2) * H
        canvas.paste(panel, (gx, gy))

    canvas.save(out_path)


def build_continuous_skeleton(st_y, en_y, radii, lengths, par0, bid, orders, height_m):
    """Convert QSM cylinders into a continuous node tree (one root node at trunk foot,
    plus one node per valid cylinder at its endpoint).

    Zero-length cylinders (< MIN_SEG_LEN_M) are collapsed into their parent so every
    emitted segment has positive length and finite tangent.
    """
    n = len(radii)
    # Build collapse map for degenerate tiny cylinders
    keep = np.ones(n, dtype=bool)
    keep[lengths < MIN_SEG_LEN_M] = False
    keep[0] = True  # always keep root cylinder

    # Resolve effective parent cylinder (0-based, -1 for root)
    eff_par = np.full(n, -1, dtype=np.int32)
    for i in range(n):
        p = int(par0[i])
        while p >= 0 and not keep[p]:
            p = int(par0[p])
        eff_par[i] = p

    # Node 0 = synthetic base at st_y[0] (origin 0,0,0), radius = radii[0], parent = -1, order = 0, bid = 1
    nodes = [(st_y[0] / height_m, float(radii[0] / height_m), -1, 0, int(bid[0]))]
    cyl_to_node = np.full(n, -1, dtype=np.int32)

    # Emit nodes in topological (BFS) order so parent < child
    kids = [[] for _ in range(n)]
    for i in range(n):
        if not keep[i]:
            continue
        p = int(eff_par[i])
        if p >= 0:
            kids[p].append(i)

    queue = [0]
    qi = 0
    while qi < len(queue):
        ci = queue[qi]
        qi += 1
        p_cyl = int(eff_par[ci])
        p_node = 0 if p_cyl < 0 else int(cyl_to_node[p_cyl])
        node_idx = len(nodes)
        cyl_to_node[ci] = node_idx
        nodes.append((
            en_y[ci] / height_m,
            float(radii[ci] / height_m),
            p_node,
            int(orders[ci]),
            int(bid[ci]),
        ))
        # Visit same-branch continuation first so branch chains stay contiguous
        same = [c for c in kids[ci] if bid[c] == bid[ci]]
        other = [c for c in kids[ci] if bid[c] != bid[ci]]
        queue.extend(same)
        queue.extend(other)

    dropped = int((~keep).sum())
    return nodes, dropped


def write_qsm_txt(path, nodes, height_m):
    with open(path, "w") as f:
        f.write("qsm 1\n")
        f.write(f"height_m {height_m:.6f}\n")
        f.write(f"nodes {len(nodes)}\n")
        for p, r, par, o, b in nodes:
            f.write(f"{p[0]:.6f} {p[1]:.6f} {p[2]:.6f} {r:.6f} {par} {o} {b}\n")


def prune_curling_twigs(P, R, par, ord_, bid):
    """Remove QSM cylinder-fit curling/U-turn twig artifacts on order >= 2 branches while
    preserving the trunk, primary scaffold limbs, and healthy branching structure.
    Returns compacted (P, R, par, ord_, bid, removed_count).
    """
    n = len(P)
    kids = [[] for _ in range(n)]
    for i in range(1, n):
        kids[int(par[i])].append(i)

    # Bottom-up tip count so we never prune a major scaffold subtree.
    bfs = [0]
    qi = 0
    while qi < len(bfs):
        u = bfs[qi]
        qi += 1
        bfs.extend(kids[u])
    tips = np.zeros(n, dtype=np.int32)
    for u in reversed(bfs):
        tips[u] = 1 if not kids[u] else sum(tips[c] for c in kids[u])

    # Collect contiguous branch chains by branch_id in BFS order.
    chains = {}
    for u in bfs[1:]:
        b = int(bid[u])
        chains.setdefault(b, []).append(u)

    drop = np.zeros(n, dtype=bool)

    def mark_subtree(root_idx):
        stack = [root_idx]
        while stack:
            cur = stack.pop()
            if drop[cur]:
                continue
            drop[cur] = True
            stack.extend(kids[cur])

    for b, idxs in chains.items():
        o = int(ord_[idxs[0]])
        if o < 1 or len(idxs) < 2 or drop[idxs[0]]:
            continue
        pts = [P[int(par[idxs[0]])]] + [P[i] for i in idxs]
        vecs = [pts[k + 1] - pts[k] for k in range(len(pts) - 1)]
        lens = [float(np.linalg.norm(v)) for v in vecs]
        dirs = [v / max(l, 1e-9) for v, l in zip(vecs, lens)]

        # 1. Prune short whole branches (order >= 2) that double back into a tight loop.
        arc = sum(lens)
        chord = float(np.linalg.norm(pts[-1] - pts[0]))
        if o >= 2 and len(idxs) >= 3 and arc / max(chord, 1e-6) > 1.75 and tips[idxs[0]] <= 12:
            mark_subtree(idxs[0])
            continue

        # 2. Truncate a branch at the point where its distal portion curls/reverses sharply
        #    back on itself (QSM region-growing jumping onto a parallel/crossing twig).
        avg = dirs[0].copy()
        max_sub_tips = 8 if o == 1 else (14 if o == 2 else 30)
        for k in range(1, len(dirs)):
            if drop[idxs[k]]:
                break
            prev_dot = float(np.dot(dirs[k - 1], dirs[k]))
            avg_u = avg / max(float(np.linalg.norm(avg)), 1e-9)
            avg_dot = float(np.dot(avg_u, dirs[k]))
            # Also check 2-step reversal (e.g. two 80-deg kinks forming a square hook).
            two_dot = float(np.dot(dirs[k - 2], dirs[k])) if k >= 2 else 1.0
            if (prev_dot < -0.25 or avg_dot < -0.35 or two_dot < -0.55) and tips[idxs[k]] <= max_sub_tips:
                mark_subtree(idxs[k])
                break
            avg = 0.82 * avg_u + 0.18 * dirs[k]

    keep_idx = np.where(~drop)[0]
    remap = np.full(n, -1, dtype=np.int32)
    remap[keep_idx] = np.arange(len(keep_idx), dtype=np.int32)

    P2 = P[keep_idx]
    R2 = R[keep_idx]
    par2 = np.array([-1 if par[i] < 0 else int(remap[par[i]]) for i in keep_idx], dtype=np.int32)
    ord2 = ord_[keep_idx]
    bid2 = bid[keep_idx]
    return P2, R2, par2, ord2, bid2, int(drop.sum())


def age_skeleton(raw_nodes, raw_height_m, target_h=20.0, bole_m=2.0, spread=1.18,
                 trunk_d=0.80, sag_m=0.45, smooth_passes=2):
    """Grow the young 11.25 m Espoo maple skeleton into a mature open-grown park maple:
    1. Prune QSM curling/U-turn twig artifacts on order >= 2 branches.
    2. Rigidly straighten the sapling's basal lean so the lower trunk stands upright.
    3. Lightly smooth QSM cylinder-fit jitter along interior branch chains (forks/tips pinned).
    4. Scale vertically to (target_h - bole_m) and widen horizontally by `spread`.
    5. Raise onto a clear mature lower bole of height `bole_m` (6 smooth segments).
    6. Apply gentle gravity settle on wide outer limbs.
    7. Recompute allometric secondary-thickening radii via the pipe model (trunk_d at base,
       tapering cleanly to 2.5 mm fine twigs).
    Returns (aged_nodes_normalized, final_height_m, starts_m, ends_m, radii_m, orders).
    """
    P = np.array([nd[0] for nd in raw_nodes], dtype=np.float64) * raw_height_m
    R = np.array([nd[1] for nd in raw_nodes], dtype=np.float64) * raw_height_m
    par = np.array([nd[2] for nd in raw_nodes], dtype=np.int32)
    ord_ = np.array([nd[3] for nd in raw_nodes], dtype=np.int32)
    bid = np.array([nd[4] for nd in raw_nodes], dtype=np.int32)

    P, R, par, ord_, bid, pruned = prune_curling_twigs(P, R, par, ord_, bid)
    if pruned > 0:
        print(f"Pruned {pruned} curling/U-turn twig nodes ({100.0 * pruned / len(raw_nodes):.1f}%)")
    n = len(P)

    kids = [[] for _ in range(n)]
    for i in range(1, n):
        kids[int(par[i])].append(i)

    # 1. Rigidly balance the crown over the foot: align the vector from root to the crown's
    # center of mass (nodes above 25% height) with +Y so the tree stands upright in all views.
    crown_pts = P[P[:, 1] > 0.25 * raw_height_m]
    if len(crown_pts) > 0:
        v = np.mean(crown_pts, axis=0) - P[0]
        v /= np.linalg.norm(v)
        up = np.array([0.0, 1.0, 0.0])
        axis = np.cross(v, up)
        sin_a = np.linalg.norm(axis)
        cos_a = float(np.dot(v, up))
        if sin_a > 1e-6:
            axis /= sin_a
            ang = math.atan2(sin_a, cos_a) * 0.90
            K = np.array([
                [0.0, -axis[2], axis[1]],
                [axis[2], 0.0, -axis[0]],
                [-axis[1], axis[0], 0.0],
            ])
            Rot = np.eye(3) + math.sin(ang) * K + (1.0 - math.cos(ang)) * (K @ K)
            P = (P - P[0]) @ Rot.T

    # 2. Smooth interior chain nodes (keep root, forks, and tips pinned).
    for _ in range(smooth_passes):
        P_new = P.copy()
        for i in range(1, n):
            p = int(par[i])
            if bid[p] != bid[i]:
                continue
            same_kids = [c for c in kids[i] if bid[c] == bid[i]]
            if len(same_kids) != 1 or len(kids[i]) != 1:
                continue
            P_new[i] = 0.5 * P[i] + 0.25 * (P[p] + P[same_kids[0]])
        P = P_new

    # Shift lowest point to y=0 before scaling
    P[:, 1] -= P[0, 1]
    cur_h = float(P[:, 1].max())

    # 3. Mature height & open-grown horizontal spread
    sv = (target_h - bole_m) / max(cur_h, 1.0)
    sh = sv * spread
    P[:, 0] *= sh
    P[:, 2] *= sh
    P[:, 1] *= sv

    # 4. Gentle gravity settle on wide outer boughs (0 at trunk & top leader, max on lower-mid outer reach)
    r_xz = np.hypot(P[:, 0], P[:, 2])
    max_r = max(float(r_xz.max()), 1.0)
    h_frac = np.clip(P[:, 1] / max(target_h - bole_m, 1.0), 0.0, 1.0)
    # Strongest settle on lower/middle spreading limbs, easing out toward the upper crown
    h_weight = np.clip(1.0 - 0.85 * (h_frac ** 1.5), 0.0, 1.0) * np.clip(h_frac / 0.12, 0.0, 1.0)
    P[:, 1] -= sag_m * ((r_xz / max_r) ** 1.7) * h_weight

    # Lift crown onto mature lower bole
    P[:, 1] += bole_m

    # Prepend mature lower bole (6 segments from ground y=0 up to P[0])
    bole_segs = 6
    trunk_bid = int(bid[0])
    bole_P = []
    for k in range(bole_segs):
        t = k / bole_segs
        bole_P.append(np.array([P[0, 0] * t, bole_m * t, P[0, 2] * t], dtype=np.float64))

    total_n = n + bole_segs
    P_all = np.vstack([np.array(bole_P), P])
    par_all = np.full(total_n, -1, dtype=np.int32)
    ord_all = np.zeros(total_n, dtype=np.int32)
    bid_all = np.full(total_n, trunk_bid, dtype=np.int32)
    for k in range(1, bole_segs):
        par_all[k] = k - 1
    par_all[bole_segs] = bole_segs - 1
    for i in range(1, n):
        par_all[bole_segs + i] = bole_segs + int(par[i])
        ord_all[bole_segs + i] = ord_[i]
        bid_all[bole_segs + i] = bid[i]

    # 5. Count tips bottom-up for allometric pipe-model girth (secondary thickening)
    kids_all = [[] for _ in range(total_n)]
    for i in range(1, total_n):
        kids_all[int(par_all[i])].append(i)

    # Topological order (BFS from root 0)
    bfs = [0]
    qi = 0
    while qi < len(bfs):
        u = bfs[qi]
        qi += 1
        bfs.extend(kids_all[u])

    tips = np.zeros(total_n, dtype=np.float64)
    for u in reversed(bfs):
        if not kids_all[u]:
            tips[u] = 1.0
        else:
            tips[u] = sum(tips[c] for c in kids_all[u])

    # Pipe model anchored to mature trunk diameter at base, with smooth fine-twig taper down to 2.5 mm
    pipe_exp = 2.15
    r_base = trunk_d * 0.5
    r_pipe = r_base * ((tips / max(tips[0], 1.0)) ** (1.0 / pipe_exp))
    # Taper fine distal twigs (<= 8 tips) down toward natural 2.5 mm Norway maple shoot radius
    twig_t = np.clip((tips - 1.0) / 7.0, 0.0, 1.0)
    r_all = 0.0025 + (r_pipe - 0.0025) * (0.25 + 0.75 * (twig_t ** 0.65))
    # Ensure monotonic non-increasing along same branch
    for u in bfs:
        p = int(par_all[u])
        if p >= 0 and r_all[u] > r_all[p]:
            r_all[u] = r_all[p]

    final_h = float(P_all[:, 1].max() - P_all[:, 1].min())
    aged_nodes = [
        (P_all[i] / final_h, float(r_all[i] / final_h), int(par_all[i]), int(ord_all[i]), int(bid_all[i]))
        for i in range(total_n)
    ]

    # Segment arrays for preview rendering
    starts = P_all[par_all[1:]]
    ends = P_all[1:]
    seg_r = r_all[1:]
    seg_o = ord_all[1:]
    return aged_nodes, final_h, starts, ends, seg_r, seg_o


def main():
    ap = argparse.ArgumentParser(description="Import and optionally age the Espoo Norway maple QSM.")
    ap.add_argument("--raw", action="store_true", help="Write unmodified scan to maple.txt instead of aged mature maple")
    ap.add_argument("--height", type=float, default=20.0, help="Target mature height in metres (default 20.0)")
    ap.add_argument("--bole", type=float, default=2.0, help="Clear lower trunk bole height in metres (default 2.0)")
    ap.add_argument("--spread", type=float, default=1.18, help="Horizontal crown spread factor (default 1.18)")
    ap.add_argument("--trunk-d", type=float, default=0.80, help="Mature basal trunk diameter in metres (default 0.80)")
    ap.add_argument("--sag", type=float, default=0.45, help="Outer bough gravity sag in metres (default 0.45)")
    ap.add_argument("--smooth", type=int, default=2, help="Interior branch smoothing passes (default 2)")
    args = ap.parse_args()

    os.makedirs(OUT_DIR, exist_ok=True)
    seg, bra, src_used = load_espoo_qsm()
    n = len(seg)

    radii = seg[:, 0]
    lengths = seg[:, 1]
    st_q = seg[:, 2:5]
    ax_q = seg[:, 5:8]
    par0 = seg[:, 8].astype(np.int32) - 1  # 0-based, -1 = root
    ext0 = seg[:, 9].astype(np.int32) - 1
    bid = seg[:, 10].astype(np.int32)
    orders = seg[:, 11].astype(np.int32)
    pos_b = seg[:, 12].astype(np.int32)
    added = seg[:, 13].astype(np.int32)

    # Normalize axis just in case, compute endpoints in QSM space
    ax_norm = np.linalg.norm(ax_q, axis=1)
    ax_u = ax_q / np.maximum(ax_norm[:, None], 1e-12)
    en_q = st_q + ax_u * lengths[:, None]

    # Validation
    assert np.all(np.isfinite(seg)), "Non-finite values in QSM segment table"
    roots = np.where(par0 < 0)[0]
    assert len(roots) == 1 and roots[0] == 0, f"Unexpected roots: {roots}"
    assert np.all((par0[1:] >= 0) & (par0[1:] < n)), "Out-of-range parent indices"

    # Reachability & cycle check
    kids = [[] for _ in range(n)]
    for i in range(1, n):
        kids[int(par0[i])].append(i)
    vis = np.zeros(n, dtype=bool)
    stack = [0]
    cycles = 0
    while stack:
        u = stack.pop()
        if vis[u]:
            cycles += 1
            continue
        vis[u] = True
        stack.extend(kids[u])
    assert cycles == 0 and vis.all(), f"Graph anomaly: cycles={cycles}, reachable={vis.sum()}/{n}"

    # Transform to engine Y-up, recentered at trunk base st_q[0]
    origin = st_q[0].copy()
    st_y = qsm_to_yup(st_q, origin)
    en_y = qsm_to_yup(en_q, origin)

    all_y = np.vstack([st_y, en_y])
    lo = all_y.min(axis=0)
    hi = all_y.max(axis=0)
    height_m = float(hi[1] - lo[1])
    width_x = float(hi[0] - lo[0])
    width_z = float(hi[2] - lo[2])

    # Crown width by azimuth (every 30 deg)
    az_widths = []
    for deg in range(0, 180, 30):
        rad = math.radians(deg)
        proj = all_y[:, 0] * math.cos(rad) + all_y[:, 2] * math.sin(rad)
        az_widths.append((deg, float(proj.max() - proj.min())))

    # Stage 1 faithful debug previews (using exact raw cylinder endpoints)
    prev_ord = os.path.join(OUT_DIR, "preview.png")
    prev_neu = os.path.join(OUT_DIR, "preview-neutral.png")
    render_preview(st_y, en_y, radii, orders, prev_ord, neutral=False)
    render_preview(st_y, en_y, radii, orders, prev_neu, neutral=True)

    # Build continuous raw node tree (always preserved as maple-raw.txt)
    raw_nodes, dropped = build_continuous_skeleton(st_y, en_y, radii, lengths, par0, bid, orders, height_m)
    raw_txt = os.path.join(OUT_DIR, "maple-raw.txt")
    write_qsm_txt(raw_txt, raw_nodes, height_m)

    out_txt = os.path.join(OUT_DIR, "maple.txt")
    if args.raw:
        write_qsm_txt(out_txt, raw_nodes, height_m)
        aged_summary = "Mode: raw unmodified scan"
    else:
        aged_nodes, aged_h, a_st, a_en, a_r, a_o = age_skeleton(
            raw_nodes, height_m,
            target_h=args.height, bole_m=args.bole, spread=args.spread,
            trunk_d=args.trunk_d, sag_m=args.sag, smooth_passes=args.smooth,
        )
        write_qsm_txt(out_txt, aged_nodes, aged_h)
        render_preview(a_st, a_en, a_r, a_o, os.path.join(OUT_DIR, "preview-aged.png"), neutral=False)
        render_preview(a_st, a_en, a_r, a_o, os.path.join(OUT_DIR, "preview-aged-neutral.png"), neutral=True)
        a_pts = np.vstack([a_st, a_en])
        aw_x = float(a_pts[:, 0].max() - a_pts[:, 0].min())
        aw_z = float(a_pts[:, 2].max() - a_pts[:, 2].min())
        aged_summary = (
            f"Aged mature maple: height={aged_h:.2f}m, width={aw_x:.2f}x{aw_z:.2f}m, "
            f"bole={args.bole:.2f}m, trunk_d={args.trunk_d:.2f}m, spread={args.spread:.2f}, "
            f"sag={args.sag:.2f}m, smooth={args.smooth}, nodes={len(aged_nodes)}"
        )
        print(aged_summary)
        for o in sorted(np.unique(a_o)):
            m = a_o == o
            print(f"  aged order {o}: {m.sum():5d} segs, r=[{a_r[m].min()*100:.2f}, med {np.median(a_r[m])*100:.2f}, max {a_r[m].max()*100:.2f}] cm")

    # Provenance & measurement report
    zip_sha = sha256_file(ZIP_PATH) if os.path.exists(ZIP_PATH) else "n/a"
    mat_sha = sha256_file(MAT_PATH) if os.path.exists(MAT_PATH) else "n/a"
    order_seg = Counter(int(o) for o in orders)
    order_bra = {o: len(set(bid[orders == o])) for o in sorted(order_seg)}

    lines = [
        "Espoo Norway maple (Acer platanoides) — QSM Provenance & Geometry Report",
        "========================================================================",
        f"Archive URL:   {SOURCE_URL}",
        f"Archive DOI:   {DOI_URL}",
        f"Paper:         Potapov, Jarvenpaa, Akerblom, Raumonen & Kaasalainen (2017), GigaScience 6(10), {PAPER_URL}",
        f"Software lic:  MIT (BayesForest); raw scan data terms per GigaDB dataset 100337 (kept local in build/)",
        f"Source used:   {os.path.relpath(src_used, ROOT)}",
        f"Model index:   1 (MATLAB EspooData{{1,1}} segments, EspooData{{1,2}} branches)",
        f"ZIP SHA256:    {zip_sha}",
        f"MAT SHA256:    {mat_sha}",
        "",
        "Parsed schema (EspooData{1,1}, 19000 x 14, metres, Z-up):",
        "  col 0: radius (m)          col 1: length (m)",
        "  col 2-4: start (x,y,z)     col 5-7: unit axis (dx,dy,dz)",
        "  col 8: parent (1-based, 0 root)  col 9: extension (1-based, 0 none)",
        "  col 10: branch_id (1-based)      col 11: branch_order (0 trunk)",
        "  col 12: position in branch       col 13: added flag (0 measured, 1 added)",
        "",
        "Transform to engine frame (Y-up, right-handed, foot at origin):",
        f"  origin_qsm = ({origin[0]:.5f}, {origin[1]:.5f}, {origin[2]:.5f}) m",
        "  (x, y, z)_engine = (x_q - x0, z_q - z0, -(y_q - y0))",
        "",
        "Measured dimensions (metres):",
        f"  Height:        {height_m:.4f} m  (Y: {lo[1]:.4f} .. {hi[1]:.4f})",
        f"  Width X:       {width_x:.4f} m  (X: {lo[0]:.4f} .. {hi[0]:.4f})",
        f"  Width Z:       {width_z:.4f} m  (Z: {lo[2]:.4f} .. {hi[2]:.4f})",
        f"  Basal radius:  {radii[0]:.5f} m  (diameter {radii[0]*2:.5f} m)",
        "  Crown width by azimuth: " + ", ".join(f"{d}deg={w:.2f}m" for d, w in az_widths),
        "",
        "Topology & anomalies:",
        f"  Source cylinders: {n}  (branches: {len(np.unique(bid))}, added: {int(added.sum())})",
        f"  Reachable:        {int(vis.sum())}/{n}, cycles: {cycles}",
        f"  Axis norm range:  [{ax_norm.min():.6f}, {ax_norm.max():.6f}]",
        f"  Tiny (<0.5mm):    {dropped} collapsed into parent",
        f"  Emitted raw nodes: {len(raw_nodes)} (root + {len(raw_nodes)-1} segments)",
        f"  {aged_summary}",
        "",
        "Per-order breakdown:",
    ]
    for o in sorted(order_seg):
        m = orders == o
        lines.append(
            f"  order {o}: {order_bra[o]:4d} branches, {order_seg[o]:5d} segs, "
            f"r=[{radii[m].min()*100:.2f}, med {np.median(radii[m])*100:.2f}, max {radii[m].max()*100:.2f}] cm"
        )

    prov_path = os.path.join(OUT_DIR, "provenance.txt")
    with open(prov_path, "w") as f:
        f.write("\n".join(lines) + "\n")

    print("\n".join(lines))
    print(f"\nWrote {out_txt}")
    print(f"Wrote {prev_ord}")
    print(f"Wrote {prev_neu}")


if __name__ == "__main__":
    main()
