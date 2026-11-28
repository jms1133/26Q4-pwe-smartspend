"""Detects the pixel-art block size per original.

For every pair of horizontally (and vertically) adjacent pixels whose RGBA
differs clearly, the position of that edge is counted. On a true grid of
block size s with offset o, edges only fall on x with (x - o) % s == 0.
For each candidate s the best offset is chosen and the share of edge mass
on grid lines is reported.
"""
from collections import Counter

from pngio import NAMES, original, read_png


def diff(a, b):
    return max(abs(a[i] - b[i]) for i in range(4))


def edges(rows, w, h):
    ex = [0] * w
    ey = [0] * h
    for y in range(0, h, 2):
        r = rows[y]
        for x in range(w - 1):
            i = x * 4
            if diff(r[i:i + 4], r[i + 4:i + 8]) > 48:
                ex[x + 1] += 1
    for x in range(0, w, 2):
        i = x * 4
        for y in range(h - 1):
            if diff(rows[y][i:i + 4], rows[y + 1][i:i + 4]) > 48:
                ey[y + 1] += 1
    return ex, ey


def best(e, sizes):
    total = sum(e)
    out = []
    for s in sizes:
        scores = []
        for o in range(s):
            # tolerance of +-1 px for anti-aliased / jittered edges
            on = sum(e[x] for x in range(len(e)) if min((x - o) % s, s - (x - o) % s) <= 1)
            scores.append((on / total, o))
        share, off = max(scores)
        # Expected share for random edges with +-1 tolerance is 3/s.
        out.append((s, off, round(share, 3), round(share / (3 / s), 2)))
    return out


for name in NAMES:
    info, rows = read_png(original(name))
    w, h = info['width'], info['height']
    ex, ey = edges(rows, w, h)
    sizes = [8, 12, 14, 16, 18, 20, 24, 28, 30, 32, 34, 36, 40, 48, 64]
    bx, by = best(ex, sizes), best(ey, sizes)
    colours = Counter()
    for r in rows[::8]:
        for i in range(0, len(r), 32):
            if r[i + 3] == 255:
                colours[tuple(r[i:i + 3])] += 1
    print(name)
    print('  x (s, offset, share, lift):', bx)
    print('  y (s, offset, share, lift):', by)
    print('  top colours:', ['#%02x%02x%02x %d' % (*c, n) for c, n in colours.most_common(8)])
