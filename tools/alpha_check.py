import sys
from collections import Counter

from pngio import NAMES, original, read_png

for name in NAMES:
    info, rows = read_png(original(name))
    w, h = info['width'], info['height']
    alpha = Counter()
    for r in rows:
        alpha.update(r[3::4])
    transparent = alpha[0]
    opaque = alpha[255]
    partial = w * h - transparent - opaque
    corners = [tuple(rows[y][x * 4:x * 4 + 4]) for y, x in [(0, 0), (0, w - 1), (h - 1, 0), (h - 1, w - 1), (20, 20)]]
    # Checkerboard heuristic: opaque border pixels with two alternating greys.
    border = Counter()
    for x in range(0, w, 4):
        for y in (0, 8, h - 1):
            px = tuple(rows[y][x * 4:x * 4 + 4])
            if px[3] == 255:
                border[px[:3]] += 1
    print(f'{name}: {w}x{h} color_type={info["color"]} chunks={info["chunks"][:4]}...')
    print(f'  alpha: transparent={transparent / (w * h):.1%} opaque={opaque / (w * h):.1%} partial={partial / (w * h):.2%}')
    print(f'  corners: {corners}')
    print(f'  opaque border colours (top): {border.most_common(4)}')
    sys.stdout.flush()
