"""Nearest-neighbour downscale of the five originals to the native grid.

Each output pixel (i, j) takes exactly one source pixel, the block centre
((i + 0.5) * pitch, (j + 0.5) * pitch). No averaging, no smoothing, so
the palette of the output is a subset of the source palette.

Quality check per block: 9 probe pixels at +-q of the centre (q = pitch/4)
must match the centre within a small tolerance; mismatches are counted and
reported, not corrected.
"""
import os
import sys
from collections import Counter

from pngio import ASSET_DIR, NAMES, original, read_png, write_png

OUT = sys.argv[1] if len(sys.argv) > 1 else ASSET_DIR
NATIVE = 100


def px(rows, x, y):
    i = x * 4
    return tuple(rows[y][i:i + 4])


def close(a, b, tol=40):
    if a[3] == 0 and b[3] == 0:
        return True
    return max(abs(a[k] - b[k]) for k in range(4)) <= tol


for name in NAMES:
    info, rows = read_png(original(name))
    w, h = info['width'], info['height']
    pitch_x, pitch_y = w / NATIVE, h / NATIVE
    out = []
    mismatched = 0
    partial_alpha = 0
    palette = Counter()
    for j in range(NATIVE):
        line = bytearray()
        cy = int((j + 0.5) * pitch_y)
        for i in range(NATIVE):
            cx = int((i + 0.5) * pitch_x)
            c = px(rows, cx, cy)
            q = int(pitch_x / 4)
            probes = [px(rows, cx + dx, cy + dy) for dx in (-q, 0, q) for dy in (-q, 0, q)]
            if not all(close(c, p) for p in probes):
                mismatched += 1
            if 0 < c[3] < 255:
                partial_alpha += 1
            palette[c if c[3] else (0, 0, 0, 0)] += 1
            line += bytes(c)
        out.append(line)
    write_png(os.path.join(OUT, name + '.png'), out, NATIVE, NATIVE)
    opaque = sum(n for c, n in palette.items() if c[3] == 255)
    print(f'{name}: {w}x{h} -> {NATIVE}x{NATIVE}, pitch {pitch_x:.2f}; '
          f'non-uniform blocks {mismatched}/{NATIVE * NATIVE}; '
          f'partial-alpha pixels {partial_alpha}; opaque {opaque}; colours {len(palette)}')
    sys.stdout.flush()
