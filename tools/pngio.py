"""Minimal PNG reader/writer (stdlib only: zlib, struct).

Supports 8-bit RGBA / RGB, non-interlaced, which is what the hamster
originals are. Returns rows as bytearrays of RGBA.
"""
import os
import struct
import zlib

SIG = b'\x89PNG\r\n\x1a\n'

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ORIG_DIR = os.path.join(REPO_ROOT, '..', 'hamster_originals')
ASSET_DIR = os.path.join(REPO_ROOT, 'flutter_application', 'assets', 'hamster')
NAMES = ['hamster_m2', 'hamster_m1', 'hamster_0', 'hamster_p1', 'hamster_p2']


def original(name):
    return os.path.join(ORIG_DIR, name + '.png')


def read_png(path):
    data = open(path, 'rb').read()
    assert data[:8] == SIG, 'not a PNG'
    pos = 8
    idat = []
    info = {}
    chunks = []
    while pos < len(data):
        (length,) = struct.unpack('>I', data[pos:pos + 4])
        ctype = data[pos + 4:pos + 8].decode('ascii')
        body = data[pos + 8:pos + 8 + length]
        chunks.append(ctype)
        if ctype == 'IHDR':
            w, h, depth, color, comp, filt, inter = struct.unpack('>IIBBBBB', body)
            info = dict(width=w, height=h, depth=depth, color=color, interlace=inter)
        elif ctype == 'IDAT':
            idat.append(body)
        elif ctype == 'IEND':
            break
        pos += 12 + length
    info['chunks'] = chunks
    assert info['depth'] == 8 and info['interlace'] == 0, info
    bpp = {6: 4, 2: 3}[info['color']]
    w, h = info['width'], info['height']
    raw = zlib.decompress(b''.join(idat))
    stride = w * bpp
    rows = []
    prev = bytearray(stride)
    p = 0
    for _ in range(h):
        f = raw[p]
        line = bytearray(raw[p + 1:p + 1 + stride])
        p += 1 + stride
        if f == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 255
        elif f == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 255
        elif f == 3:
            for i in range(stride):
                left = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 255
        elif f == 4:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                pa = abs(b - c)
                pb = abs(a - c)
                pc = abs(a + b - 2 * c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 255
        rows.append(line)
        prev = line
    if bpp == 3:
        rows = [bytearray(b''.join(bytes(r[i:i + 3]) + b'\xff' for i in range(0, stride, 3))) for r in rows]
    return info, rows


def write_png(path, rows, width, height):
    raw = b''.join(b'\x00' + bytes(r) for r in rows)

    def chunk(t, body):
        c = t.encode('ascii') + body
        return struct.pack('>I', len(body)) + c + struct.pack('>I', zlib.crc32(c) & 0xffffffff)

    ihdr = struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0)
    with open(path, 'wb') as fh:
        fh.write(SIG + chunk('IHDR', ihdr) + chunk('IDAT', zlib.compress(raw, 9)) + chunk('IEND', b''))
