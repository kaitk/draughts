"""Measures the oak splat skeleton per branch order for our tree generator.

Writes ../results.json. Units: splat units, and shares of the tree's height (H, the
skeleton's top over the root node). Run with python -I.
"""
import json, math, os, statistics as st, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from collections import defaultdict
import decode

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a): return math.sqrt(dot(a, a))
def unit(a):
    l = norm(a) or 1e-12
    return (a[0] / l, a[1] / l, a[2] / l)
def ang(a, b): return math.degrees(math.acos(max(-1.0, min(1.0, dot(unit(a), unit(b))))))
def elev(a): return math.degrees(math.asin(max(-1.0, min(1.0, unit(a)[1]))))  # + up


def q(xs, p):
    xs = sorted(xs)
    if not xs: return None
    k = (len(xs) - 1) * p
    i = int(k)
    return xs[i] if i + 1 >= len(xs) else xs[i] + (xs[i + 1] - xs[i]) * (k - i)


def summary(xs):
    xs = [x for x in xs if x is not None]
    if not xs: return None
    return {'n': len(xs), 'mean': st.fmean(xs), 'p10': q(xs, 0.1), 'median': q(xs, 0.5), 'p90': q(xs, 0.9)}


def point_at(path, cum, s):
    """The point at arc length s along a polyline with cumulative lengths cum."""
    for i in range(1, len(path)):
        if cum[i] >= s:
            t = (s - cum[i - 1]) / max(cum[i] - cum[i - 1], 1e-12)
            return add(path[i - 1], mul(sub(path[i], path[i - 1]), t))
    return path[-1]


# A branch counts as resolved with at least this many nodes (about 0.07 H, a metre on a
# 15 m oak); shorter ones sit at the extraction's floor of two or three nodes.
RESOLVED = 6


class Fan:
    """Appends to the same key of several dicts of lists."""
    def __init__(self, ds): self.ds = ds
    def __getitem__(self, k): return _Many([d[k] for d in self.ds])


class _Many:
    def __init__(self, ls): self.ls = ls
    def append(self, x):
        for l in self.ls: l.append(x)


def skeleton():
    """The decoded skeleton with its branches: chains of one order, each path starting at
    the fork node on its parent."""
    m = decode.meta()
    P, R, par, O = decode.nodes(m)
    n = len(P)
    root = m['root']
    kids = [[] for _ in range(n)]
    for i in range(n):
        if par[i] >= 0: kids[par[i]].append(i)
    starts = [i for i in range(n) if par[i] < 0 or O[i] != O[par[i]]]
    bid = [-1] * n
    br = {}
    for s in starts:
        chain = [s]
        while True:
            nxt = [k for k in kids[chain[-1]] if O[k] == O[s]]
            if not nxt: break
            chain.append(nxt[0])
        for c in chain: bid[c] = s
        fork = par[s]
        path_nodes = ([fork] if fork >= 0 else []) + chain
        path = [P[i] for i in path_nodes]
        cum = [0.0]
        for i in range(1, len(path)): cum.append(cum[-1] + norm(sub(path[i], path[i - 1])))
        br[s] = {'order': O[s], 'chain': chain, 'nodes': path_nodes, 'path': path, 'cum': cum,
                 'length': cum[-1], 'fork': fork}
    for s, b in br.items():
        b['parent'] = bid[b['fork']] if b['fork'] >= 0 else -1
        b['children'] = []
    for s, b in br.items():
        if b['parent'] >= 0: br[b['parent']]['children'].append(s)
    return m, P, R, par, O, kids, root, br, bid


def main():
    m, P, R, par, O, kids, root, br, bid = skeleton()
    n = len(P)
    ground = P[root][1]
    top = max(p[1] for p in P)
    H = top - ground

    def dir_at(b, s0, s1):
        return unit(sub(point_at(b['path'], b['cum'], s1), point_at(b['path'], b['cum'], s0)))

    by = defaultdict(lambda: defaultdict(list))
    rot_pairs = defaultdict(list)
    forks = defaultdict(list)
    limb_rows = []
    for s, b in br.items():
        o = b['order']
        L = b['length']
        groups = [str(o)]
        if len(b['chain']) >= RESOLVED: groups.append('r%d' % o)
        if o == 1 and L >= 0.15 * H: groups.append('limb')
        d = Fan([by[g] for g in groups])
        d['length'].append(L)
        d['length_H'].append(L / H)
        d['children'].append(len(b['children']))
        d['children_per_H'].append(len(b['children']) / (L / H) if L > 0 else None)
        d['nodes'].append(len(b['chain']))
        d['base_radius'].append(R[b['chain'][0]])
        d['base_radius_trunk'].append(R[b['chain'][0]] / R[root])
        d['tip_taper'].append(R[b['chain'][-1]] / max(R[b['chain'][0]], 1e-9))
        if L <= 0: continue
        # start and end directions over the first and last fifth (at least 2.5 node gaps)
        f = max(0.2 * L, min(L, 2.5 * L / max(len(b['path']) - 1, 1)))
        d0 = dir_at(b, 0.0, f)
        d1 = dir_at(b, L - f, L)
        chord = unit(sub(b['path'][-1], b['path'][0]))
        d['elev_start'].append(elev(d0))
        d['elev_end'].append(elev(d1))
        d['elev_chord'].append(elev(chord))
        d['turn_total'].append(ang(d0, d1))
        d['droop'].append(elev(d0) - elev(d1))
        # the same over every fourth node, to see how much is the extraction's jitter
        pts = b['path'][::4] + ([b['path'][-1]] if (len(b['path']) - 1) % 4 else [])
        if len(b['path']) >= 9:
            d['path_over_chord_s4'].append(sum(norm(sub(pts[i], pts[i - 1])) for i in range(1, len(pts))) / max(norm(sub(b['path'][-1], b['path'][0])), 1e-12))
        if o == 1 and L >= 0.15 * H:
            limb_rows.append({'height_H': (b['path'][0][1] - ground) / H, 'length_H': L / H, 'elev_start': elev(d0),
                              'elev_chord': elev(chord), 'elev_end': elev(d1), 'reach_H': math.hypot(b['path'][-1][0] - b['path'][0][0], b['path'][-1][2] - b['path'][0][2]) / H,
                              'tip_height_H': (b['path'][-1][1] - ground) / H})
        d['path_over_chord'].append(L / max(norm(sub(b['path'][-1], b['path'][0])), 1e-12))
        # sag: height off the start direction's line, per length, at 1/4..1
        for t in (0.25, 0.5, 0.75, 1.0):
            p = point_at(b['path'], b['cum'], t * L)
            line = add(b['path'][0], mul(d0, t * L))
            d['sag_%g' % t].append((p[1] - line[1]) / L)
        # largest offset from the chord, per length
        off = 0.0
        for p in b['path']:
            v = sub(p, b['path'][0])
            off = max(off, norm(sub(v, mul(chord, dot(v, chord)))))
        d['bow'].append(off / L)
        if b['parent'] < 0:
            continue
        pb = br[b['parent']]
        pL = pb['length']
        fi = pb['nodes'].index(b['fork'])
        sp = pb['cum'][fi]
        d['ratio_parent'].append(L / pL if pL > 0 else None)
        # Weber-Penn's lengthN is against the parent's length less where the child sits
        d['ratio_parent_rest'].append(L / (pL - sp) if pL - sp > 1e-6 else None)
        d['offset'].append(sp / pL if pL > 0 else None)
        d['fork_height_H'].append((P[b['fork']][1] - ground) / H)
        pf = max(0.05 * pL, 1e-6)
        pdir = dir_at(pb, max(0.0, sp - pf), min(pL, sp + pf))
        d['angle'].append(ang(pdir, d0))
        d['angle_vertical'].append(90.0 - elev(d0))
        ref = (0.0, 1.0, 0.0) if abs(pdir[1]) < 0.9 else (1.0, 0.0, 0.0)
        u = unit(cross(pdir, ref)); w = cross(pdir, u)
        az = math.degrees(math.atan2(dot(d0, w), dot(d0, u)))
        rot_pairs[b['parent']].append((sp, az, o))
        # radii at the fork: the parent at the fork node, its continuation, this child
        fk = b['fork']
        cont = [k for k in kids[fk] if O[k] == O[fk]]
        if cont:
            r0, r1, r2 = R[fk], R[cont[0]], R[b['chain'][0]]
            forks[o].append((r0, r1, r2))
            d['share'].append((r2 / r0) ** 2)
            d['radius_ratio'].append(r2 / r0)
    for pbid, lst in rot_pairs.items():
        lst.sort()
        for a, b in zip(lst, lst[1:]):
            dphi = abs((b[1] - a[1] + 180.0) % 360.0 - 180.0)
            by[str(a[2])]['rotate'].append(dphi)
            by[str(a[2])]['sibling_gap_parentL'].append((b[0] - a[0]) / br[pbid]['length'])

    def expo(r0, r1, r2):
        if r1 >= r0 or r2 >= r0: return None
        lo, hi = 0.5, 8.0
        for _ in range(60):
            e = (lo + hi) / 2
            if r1 ** e + r2 ** e > r0 ** e: lo = e
            else: hi = e
        return (lo + hi) / 2
    for o, lst in forks.items():
        o = str(o)
        by[o]['pipe_exponent'] = [expo(*t) for t in lst]
        by[o]['continuation_ratio'] = [t[1] / t[0] for t in lst]

    res = {'H': H, 'ground': ground, 'top': top, 'n_nodes': n, 'n_branches': len(br),
           'min_radius': min(R), 'trunk_radius': R[root], 'orders': {}}
    for o in sorted(by, key=lambda g: (g[0].isalpha(), g)):
        res['orders'][o] = {k: summary(v) for k, v in by[o].items()}
        res['orders'][o]['count'] = len(by[o]['length'])
        res['orders'][o]['total_length'] = sum(by[o]['length'])
    fl = min(R) * 1.02
    res['radius_at_floor'] = {o: sum(1 for i in range(n) if O[i] == o and R[i] <= fl) / max(1, sum(1 for i in range(n) if O[i] == o)) for o in range(7)}
    res['segment_length'] = st.fmean(norm(sub(P[i], P[par[i]])) for i in range(n) if par[i] >= 0)

    trunk = br[root]
    limbs = sorted((P[br[c]['fork']][1] - ground, br[c]['length'], c) for c in trunk['children'])
    res['first_limb_H'] = limbs[0][0] / H
    big = [l for l in limbs if l[1] >= 0.15 * H]
    res['first_big_limb_H'] = big[0][0] / H if big else None
    res['big_limbs'] = [{'height_H': l[0] / H, 'length_H': l[1] / H, 'base_radius_trunk': R[l[2]] / R[root]} for l in big]
    res['limbs'] = sorted(limb_rows, key=lambda r: r['height_H'])
    res['limb_heights_H'] = [l[0] / H for l in limbs]
    tr = [(P[i][1] - ground) / H for i in trunk['chain']]
    rr = [R[i] / R[root] for i in trunk['chain']]
    res['trunk_profile'] = [{'height_H': tr[i], 'radius': rr[i]} for i in range(0, len(tr), max(1, len(tr) // 14))]
    tip = P[trunk['chain'][-1]]
    res['trunk_tip_height_H'] = (tip[1] - ground) / H
    res['trunk_lean_deg'] = ang(sub(tip, P[root]), (0, 1, 0))
    cb = (big[0][0] if big else limbs[0][0]) + ground
    xs = [p[0] for p in P if p[1] >= cb]; zs = [p[2] for p in P if p[1] >= cb]
    res['crown_skeleton'] = {'width_x_H': (max(xs) - min(xs)) / H, 'width_z_H': (max(zs) - min(zs)) / H,
                             'base_H': (cb - ground) / H, 'height_H': (top - cb) / H}
    sx, sy, sz, wood = [], [], [], 0
    for t in decode.splats(m, every=7):
        if t[8] > 127: wood += 1; continue
        if t[7] < 64 or t[1] < ground + 0.08 * H: continue
        sx.append(t[0]); sy.append(t[1]); sz.append(t[2])
    res['crown_splats'] = {
        'width_x_H': (q(sx, 0.99) - q(sx, 0.01)) / H, 'width_z_H': (q(sz, 0.99) - q(sz, 0.01)) / H,
        'top_H': (q(sy, 0.995) - ground) / H, 'low_H': (q(sy, 0.02) - ground) / H, 'p05_H': (q(sy, 0.05) - ground) / H,
        'note': 'splats with opacity >= 0.25 above 0.08 H, not wood', 'n_sampled': len(sx), 'wood_share': wood / (wood + len(sx)),
    }
    hist = [0] * 10
    for y in sy:
        k = int((y - ground) / H * 10)
        if 0 <= k < 10: hist[k] += 1
    res['foliage_by_height'] = [h / len(sy) for h in hist]
    with open(os.path.join(OUT, 'results.json'), 'w') as f:
        json.dump(res, f, indent=1)
    return res


KEYS = ['children_per_H', 'length_H', 'ratio_parent', 'ratio_parent_rest', 'offset', 'fork_height_H', 'children', 'angle',
        'angle_vertical', 'rotate', 'sibling_gap_parentL', 'elev_start', 'elev_end', 'turn_total', 'droop',
        'sag_0.5', 'sag_1', 'bow', 'path_over_chord', 'path_over_chord_s4', 'base_radius_trunk', 'share', 'radius_ratio',
        'pipe_exponent', 'continuation_ratio', 'tip_taper', 'nodes']

if __name__ == '__main__':
    r = main()
    print('H', r['H'], 'first limb', r['first_limb_H'], 'first big', r['first_big_limb_H'], 'seg', r['segment_length'])
    print('big limbs', r['big_limbs'])
    print('crown skel', r['crown_skeleton']); print('crown splats', r['crown_splats'])
    print('foliage', [round(x, 3) for x in r['foliage_by_height']])
    print('trunk tip', r['trunk_tip_height_H'], 'lean', r['trunk_lean_deg'], 'floor', r['min_radius'], r['radius_at_floor'])
    print('trunk profile', [(round(p['height_H'], 2), round(p['radius'], 2)) for p in r['trunk_profile']])
    for o, d in r['orders'].items():
        print('--- order', o, 'count', d['count'], 'total', round(d['total_length'], 3))
        for k in KEYS:
            s = d.get(k)
            if s: print('  %-20s n=%4d mean=%8.3f p10=%8.3f med=%8.3f p90=%8.3f' % (k, s['n'], s['mean'], s['p10'], s['median'], s['p90']))
