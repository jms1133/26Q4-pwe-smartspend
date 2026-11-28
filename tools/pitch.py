"""Fractional pitch search: for pitch p, map every edge position x to the
phase angle 2*pi*x/p and measure the concentration R = |mean(e^{i*theta})|
(weighted by edge count). A real grid gives R near 1 at its pitch; random
edges give R near 0. Also prints the run-length histogram of constant
colour along rows, which shows block widths directly."""
import cmath
import math
from collections import Counter

from pngio import NAMES, original, read_png


def diff(a, b):
    return max(abs(a[i] - b[i]) for i in range(4))


for name in NAMES:
    info, rows = read_png(original(name))
    w, h = info['width'], info['height']
    ex = Counter()
    ey = Counter()
    runs = Counter()
    for y in range(0, h, 4):
        r = rows[y]
        run = 1
        for x in range(w - 1):
            i = x * 4
            if diff(r[i:i + 4], r[i + 4:i + 8]) > 48:
                ex[x + 1] += 1
                if r[i + 3] == 255:
                    runs[run] += 1
                run = 1
            else:
                run += 1
    for x in range(0, w, 4):
        i = x * 4
        for y in range(h - 1):
            if diff(rows[y][i:i + 4], rows[y + 1][i:i + 4]) > 48:
                ey[y + 1] += 1

    def conc(e, p):
        total = sum(e.values())
        z = sum(n * cmath.exp(2j * math.pi * x / p) for x, n in e.items()) / total
        return abs(z), (cmath.phase(z) % (2 * math.pi)) / (2 * math.pi) * p

    best = []
    p = 10.0
    while p <= 64.0:
        rx, ox = conc(ex, p)
        ry, oy = conc(ey, p)
        best.append((rx + ry, p, rx, ry, ox, oy))
        p += 0.05
    best.sort(reverse=True)
    print(name)
    for s, p, rx, ry, ox, oy in best[:5]:
        print(f'  pitch {p:6.2f} -> native {w / p:6.1f} px  Rx={rx:.2f} Ry={ry:.2f} phase x={ox:.1f} y={oy:.1f}')
    print('  run lengths (top):', sorted(runs.most_common(12)))
