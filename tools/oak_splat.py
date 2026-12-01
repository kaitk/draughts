#!/usr/bin/env python3
"""Turn the local oak splat (task 113's reference) into the tuner's splat oak (task 134).

Reads build/notes/tree/oak-splat/source/ through its decode.py and writes
build/notes/tree/oak-splat/oak.txt, which src/model3d/tree_splat.goose reads at setup:

  nodes N
  x y z radius parent order          (N lines; the foot at 0, y up, a unit the height H)
  rosettes M
  x y z node r g b weight            (M lines; a leaf cluster's middle, the skeleton node it
                                      hangs from, its colour 0..1 sRGB, its leaf mass 0..1)

The skeleton's radii above order 1 are unreliable (task 113), so the radii come from the
pipe model over the tips each node carries, fitted to the measured trunk. A rosette is one
cell of a grid over the crown's leaf splats (opacity 0.25 or more, above 0.08 H, not wood):
the cluster of leaves at a short shoot's tip, which the tuner fills with separate leaves.

The splat has no license, so this file and its output stay local (build/ is not in git).
Pure Python, as on the Mac. Run with `python -I tools/oak_splat.py [CELL_H]`.
"""
import os
import sys
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OAK_DIR = os.path.join(ROOT, "build", "notes", "tree", "oak-splat")
PIPE = 2.0           # the pipe model's exponent: area kept at a fork (Leonardo's rule)
BASE_H = 0.10        # below this share of H the skeleton jogs sideways along the root flare
SMOOTH = 3           # passes of smoothing along the chains
TIP_TAPER = 0.35     # a chain's last node's radius against the pipe model's
LEAF_ABOVE = 0.08    # leaf splats below this share of H are the lawn's
FLARE = 0.6          # the trunk's widening at the ground, against its girth
FLARE_H = 0.06       # the share of H the flare rises


def main():
    cell_h = float(sys.argv[1]) if len(sys.argv) > 1 else 0.0065
    sys.path.insert(0, os.path.join(OAK_DIR, "src"))
    import decode  # the local decoder, read-only

    m = decode.meta()
    P, R, par, O = decode.nodes(m)
    n = len(P)
    root = m["root"]
    # The ground: the lowest node's height, as analyze.py's.
    ground = min(p[1] for p in P)
    top = max(p[1] for p in P)
    H = top - ground

    P = [list(p) for p in P]
    par = list(par)
    kids = [[] for _ in range(n)]
    for i in range(n):
        if par[i] >= 0:
            kids[par[i]].append(i)
    # The trunk's foot: the skeleton follows a root flare sideways below BASE_H, so the
    # trunk stands straight down from its first node above it.
    k = root
    while P[k][1] - ground < BASE_H * H:
        on = [c for c in kids[k] if O[c] == 0]
        if not on:
            break
        k = on[0]
    j = root
    while j != k:
        P[j][0], P[j][2] = P[k][0], P[k][2]
        j = [c for c in kids[j] if O[c] == 0][0]
    foot = (P[k][0], ground, P[k][2])
    P[root][1] = ground
    # Smoothing along each chain (the node spacing's jitter): a node with one child of its
    # own order moves toward its neighbours' middle; forks and ends stay.
    for _ in range(SMOOTH):
        moved = [p[:] for p in P]
        for i in range(n):
            if par[i] < 0 or O[par[i]] != O[i]:
                continue
            on = [c for c in kids[i] if O[c] == O[i]]
            if len(on) != 1:
                continue
            a, b = P[par[i]], P[on[0]]
            for x in range(3):
                moved[i][x] = 0.5 * P[i][x] + 0.25 * (a[x] + b[x])
        P = moved
    # Tips under each node, children before parents (a node's index isn't ordered, so walk).
    order = []
    stack = [root]
    while stack:
        i = stack.pop()
        order.append(i)
        stack.extend(kids[i])
    tips = [0] * n
    for i in reversed(order):
        tips[i] = 1 if not kids[i] else sum(tips[k] for k in kids[i])
    r_trunk = R[root] / H
    r_tip = r_trunk / (tips[root] ** (1.0 / PIPE))
    radius = [r_tip * (tips[i] ** (1.0 / PIPE)) for i in range(n)]
    # The trunk keeps its measured girth where it is larger (its flare); a chain's end
    # tapers, as the skeleton's tips stand for the fine twigs past them.
    for i in range(n):
        if O[i] == 0:
            radius[i] = max(radius[i], R[i] / H)
        if not [c for c in kids[i] if O[c] == O[i]]:
            radius[i] *= TIP_TAPER
    # The root flare: the trunk widens into the ground, straight as the skeleton isn't.
    for i in range(n):
        y = (P[i][1] - ground) / H
        if O[i] == 0 and y < FLARE_H:
            radius[i] *= 1.0 + FLARE * (1.0 - y / FLARE_H) ** 2

    # The leaf splats on a grid of cell_h H: each cell a rosette.
    cells = {}
    for x, y, z, node, r, g, b, a, wood in decode.splats(m):
        if wood > 127 or a < 64:
            continue
        yh = (y - ground) / H
        if yh < LEAF_ABOVE:
            continue
        xh = (x - foot[0]) / H
        zh = (z - foot[2]) / H
        key = (int(xh // cell_h), int(yh // cell_h), int(zh // cell_h))
        w = a / 255.0
        c = cells.get(key)
        if c is None:
            cells[key] = [xh * w, yh * w, zh * w, r * w, g * w, b * w, w, Counter({node: 1})]
        else:
            c[0] += xh * w; c[1] += yh * w; c[2] += zh * w
            c[3] += r * w; c[4] += g * w; c[5] += b * w
            c[6] += w
            c[7][node] += 1
    most = max(c[6] for c in cells.values())
    rosettes = []
    for c in cells.values():
        w = c[6]
        node = c[7].most_common(1)[0][0]
        rosettes.append((c[0] / w, c[1] / w, c[2] / w, node, c[3] / w / 255.0, c[4] / w / 255.0, c[5] / w / 255.0, min(w / (0.25 * most), 1.0)))

    out = os.path.join(OAK_DIR, "oak.txt")
    with open(out, "w", newline="\n") as f:
        f.write(f"nodes {n}\n")
        for i in range(n):
            p = P[i]
            f.write(f"{(p[0] - foot[0]) / H:.5f} {(p[1] - ground) / H:.5f} {(p[2] - foot[2]) / H:.5f} {radius[i]:.6f} {par[i]} {O[i]}\n")
        f.write(f"rosettes {len(rosettes)}\n")
        for x, y, z, node, r, g, b, w in rosettes:
            f.write(f"{x:.5f} {y:.5f} {z:.5f} {node} {r:.3f} {g:.3f} {b:.3f} {w:.3f}\n")
    print(f"wrote {out}: {n} nodes ({tips[root]} tips, trunk radius {r_trunk:.4f} H, tip {r_tip:.5f} H), "
          f"{len(rosettes)} rosettes in {cell_h} H cells, root {root}, orders {sorted(Counter(O).items())}")


if __name__ == "__main__":
    main()
