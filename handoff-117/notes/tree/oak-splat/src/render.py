"""Renders the oak splat reference to PNGs in ..: the skeleton from the front (along z),
the side (along x) and the top, each segment a capsule of its radius (times WIDEN, at
least a pixel), coloured by branch order; and the splats' points from the front and side,
coloured by their base colour, painted far to near. Pure Python. Run with python -I.
"""
import os, struct, sys, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decode

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
BG = (22, 24, 27)
ORDER = [(214, 160, 110), (200, 110, 70), (220, 180, 70), (130, 190, 90), (70, 180, 170), (90, 130, 220), (190, 120, 220)]
WIDEN = 1.0


def png(path, w, h, px):
    raw = b''.join(b'\0' + bytes(px[y * w * 3:(y + 1) * w * 3]) for y in range(h))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


class Canvas:
    def __init__(self, w, h, lo, hi, pad=20):
        self.w, self.h = w, h
        self.s = min((w - 2 * pad) / (hi[0] - lo[0]), (h - 2 * pad) / (hi[1] - lo[1]))
        self.ox = w / 2 - self.s * (lo[0] + hi[0]) / 2
        self.oy = h / 2 + self.s * (lo[1] + hi[1]) / 2
        self.px = bytearray(BG * (w * h))

    def at(self, u, v): return self.ox + self.s * u, self.oy - self.s * v

    def disc(self, x, y, r, c):
        r = max(r, 0.6)
        x0, x1 = int(x - r), int(x + r) + 1
        y0, y1 = int(y - r), int(y + r) + 1
        rr = r * r
        px, w = self.px, self.w
        for j in range(max(0, y0), min(self.h, y1 + 1)):
            dy = j + 0.5 - y
            for i in range(max(0, x0), min(w, x1 + 1)):
                dx = i + 0.5 - x
                if dx * dx + dy * dy <= rr:
                    k = 3 * (j * w + i)
                    px[k:k + 3] = bytes(c)

    def capsule(self, a, b, ra, rb, c):
        (x0, y0), (x1, y1) = self.at(*a), self.at(*b)
        ra, rb = ra * self.s * WIDEN, rb * self.s * WIDEN
        d = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        step = max(0.5, min(ra, rb) * 0.5)
        n = max(1, int(d / step))
        for k in range(n + 1):
            t = k / n
            self.disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, ra + (rb - ra) * t, c)

    def blend(self, u, v, c, a):
        x, y = self.at(u, v)
        i, j = int(x), int(y)
        if 0 <= i < self.w and 0 <= j < self.h:
            k = 3 * (j * self.w + i)
            for m in range(3):
                self.px[k + m] = int(self.px[k + m] + (c[m] - self.px[k + m]) * a)

    def save(self, name): png(os.path.join(OUT, name), self.w, self.h, self.px)


def main():
    m = decode.meta()
    P, R, par, O = decode.nodes(m)
    n = len(P)
    xs, ys, zs = [p[0] for p in P], [p[1] for p in P], [p[2] for p in P]
    lo3 = (min(xs), min(ys), min(zs)); hi3 = (max(xs), max(ys), max(zs))
    side = max(hi3[0] - lo3[0], hi3[2] - lo3[2]) / 2
    cx, cz = (lo3[0] + hi3[0]) / 2, (lo3[2] + hi3[2]) / 2
    views = {
        'front': (lambda p: (p[0], p[1]), lambda p: p[2], (cx - side, lo3[1]), (cx + side, hi3[1])),
        'side': (lambda p: (p[2], p[1]), lambda p: -p[0], (cz - side, lo3[1]), (cz + side, hi3[1])),
        'top': (lambda p: (p[0], -p[2]), lambda p: p[1], (cx - side, -cz - side), (cx + side, -cz + side)),
    }
    # the fine orders first, so the trunk and limbs draw over them
    segs = sorted((i for i in range(n) if par[i] >= 0), key=lambda i: (-O[i], R[i]))
    for name, (proj, depth, lo, hi) in views.items():
        for top_order, suffix in ((6, ''), (2, '-main')):
            if suffix and name == 'top': continue
            w = 900
            h = int(w * (hi[1] - lo[1]) / (hi[0] - lo[0])) + 1 if name != 'top' else w
            c = Canvas(w, h, lo, hi)
            for i in segs:
                if O[i] <= top_order:
                    c.capsule(proj(P[par[i]]), proj(P[i]), R[par[i]], R[i], ORDER[min(O[i], 6)])
            c.save('skeleton-%s%s.png' % (name, suffix))
        print('skeleton', name)
    # splats, from the front and the side, with the same frames, plus the ground
    pts = list(decode.splats(m, every=1))
    lo_y = min(t[1] for t in pts)
    for name in ('front', 'side'):
        proj, depth, lo, hi = views[name]
        lo = (lo[0] - 0.25 * side, lo_y); hi = (hi[0] + 0.25 * side, hi[1] + 0.05)
        w = 900
        h = int(w * (hi[1] - lo[1]) / (hi[0] - lo[0])) + 1
        c = Canvas(w, h, lo, hi)
        for t in sorted(pts, key=lambda t: depth(t)):
            if t[7] < 40: continue
            c.blend(*proj(t), t[4:7], min(1.0, t[7] / 255 * 0.8))
        c.save('splats-%s.png' % name)
        # wood-flagged splats only
        c = Canvas(w, h, lo, hi)
        for t in sorted(pts, key=lambda t: depth(t)):
            if t[8] <= 127: continue
            c.blend(*proj(t), t[4:7], 0.9)
        c.save('splats-wood-%s.png' % name)
        print('splats', name)


if __name__ == '__main__':
    main()
