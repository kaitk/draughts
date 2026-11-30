"""Decode the oak splat reference's skeleton and splats (layout read from the viewer).

nodes.txt: base64 of N float32 x,y,z (y up), N float32 radius, N int32 parent (-1 root),
N int32 branch order. splats_k.txt: base64 of m uint16 x,y,z quantised over meta's bbox,
m uint16 skeleton node, m*4 int8 quaternion (w,x,y,z), m*3 uint8 log scale over
meta's log_scale_range, m*4 uint8 RGBA, m uint8 t along the bone, m uint8 wood flag.
Pure Python (no numpy on this machine). Run with python -I.
"""
import array, base64, json, math, os, sys

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'source')


def raw(name):
    with open(os.path.join(SRC, name), 'rb') as f:
        return base64.b64decode(f.read().strip())


def meta():
    with open(os.path.join(SRC, 'meta.json')) as f:
        return json.load(f)


def nodes(m=None):
    m = m or meta()
    n = m['n_nodes']
    b = raw('nodes.txt')
    assert len(b) == 24 * n, (len(b), 24 * n)
    pos = array.array('f'); pos.frombytes(b[:12 * n])
    rad = array.array('f'); rad.frombytes(b[12 * n:16 * n])
    par = array.array('i'); par.frombytes(b[16 * n:20 * n])
    ordr = array.array('i'); ordr.frombytes(b[20 * n:24 * n])
    if sys.byteorder != 'little':
        for a in (pos, rad, par, ordr): a.byteswap()
    P = [(pos[3 * i], pos[3 * i + 1], pos[3 * i + 2]) for i in range(n)]
    return P, list(rad), list(par), list(ordr)


def splats(m=None, every=1):
    """Yields (x, y, z, node, r, g, b, a, wood) for every `every`-th splat."""
    m = m or meta()
    lo, hi = m['bbox_min'], m['bbox_max']
    for ch in m['chunks']:
        k = ch['count']
        b = raw(ch['file'])
        assert len(b) == 21 * k, (ch['file'], len(b), 21 * k)
        Q = array.array('H'); Q.frombytes(b[:6 * k])
        QN = array.array('H'); QN.frombytes(b[6 * k:8 * k])
        QC = b[15 * k:19 * k]
        QW = b[20 * k:21 * k]
        for j in range(0, k, every):
            x = lo[0] + (hi[0] - lo[0]) * Q[3 * j] / 65535
            y = lo[1] + (hi[1] - lo[1]) * Q[3 * j + 1] / 65535
            z = lo[2] + (hi[2] - lo[2]) * Q[3 * j + 2] / 65535
            yield x, y, z, QN[j], QC[4 * j], QC[4 * j + 1], QC[4 * j + 2], QC[4 * j + 3], QW[j]


if __name__ == '__main__':
    m = meta()
    P, R, par, o = nodes(m)
    n = len(P)
    roots = [i for i in range(n) if par[i] < 0]
    print('nodes', n, 'roots', roots, 'meta root', m['root'])
    print('root pos', P[roots[0]], 'rad', R[roots[0]], 'order', o[roots[0]])
    for a in range(3):
        print('axis', a, min(p[a] for p in P), max(p[a] for p in P))
    from collections import Counter
    print('orders', sorted(Counter(o).items()))
    # same-order children per node
    kids = [[] for _ in range(n)]
    for i in range(n):
        if par[i] >= 0: kids[par[i]].append(i)
    c = Counter(sum(1 for k in kids[i] if o[k] == o[i]) for i in range(n))
    print('same-order children per node', sorted(c.items()))
    c = Counter(o[k] - o[par[k]] for k in range(n) if par[k] >= 0)
    print('order step child-parent', sorted(c.items()))
    print('branches (order changes)', sum(1 for k in range(n) if par[k] < 0 or o[k] != o[par[k]]))
    s = list(splats(m, every=1000))
    print('splat sample', s[:3], 'wood share', sum(1 for t in s if t[8] > 127) / len(s))
