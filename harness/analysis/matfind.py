#!/usr/bin/env python3
"""Find camera data in buffer dumps: view matrices, projections, and what changes between camera poses.

usage: matfind.py DUMP [DUMP ...]

Each DUMP is a text file of whitespace-separated floats: one buffer per file, or several buffers separated by lines
starting with '#' (the rest of the line is the buffer's label, for example "# vs 1a2b3c4d slot 0 size 352"). Buffers
with the same label in different files are compared, so dump the same buffers at two or more camera poses.

For every buffer it reports
  - rigid:      float offsets where 3 rows (strides 4 and 3) form an orthonormal 3x3 rotation (a view or world matrix)
  - projection: offsets of 4x4 blocks shaped like a perspective projection (OpenGL or D3D style, either layout),
                with the vertical FOV they imply
  - changed:    float offsets whose value differs between dumps (with two poses: the camera-dependent fields)
"""
import collections
import math
import sys


def read(path):
    bufs, label, cur = {}, '(whole file)', []
    for line in open(path, errors='replace'):
        if line.startswith('#'):
            if cur:
                bufs[label] = cur
            label, cur = line[1:].strip() or '(unnamed)', []
            continue
        for tok in line.replace(',', ' ').split():
            try:
                cur.append(float(tok))
            except ValueError:
                pass
    if cur:
        bufs[label] = cur
    return bufs


def rigid(v, i, stride):
    rows = [v[i + stride * k:i + stride * k + 3] for k in range(3)]
    if any(len(r) < 3 for r in rows):
        return False
    norms = [sum(x * x for x in r) for r in rows]
    dots = [sum(a * b for a, b in zip(rows[p], rows[q])) for p, q in ((0, 1), (0, 2), (1, 2))]
    return all(abs(n - 1) < 2e-3 for n in norms) and all(abs(d) < 2e-3 for d in dots)


def projection(v, i):
    """A 4x4 block at i shaped like a perspective projection; returns the vertical FOV in degrees or None."""
    m = v[i:i + 16]
    if len(m) < 16:
        return None
    sx, sy = m[0], m[5]
    if not (0.2 < abs(sx) < 10 and 0.2 < abs(sy) < 10) or abs(m[15]) > 1e-4:
        return None
    # zero in every layout; m[2]/m[6] or m[8]/m[9] may hold off-centre (jitter, asymmetric FOV) terms
    if any(abs(m[k]) > 1e-3 for k in (1, 3, 4, 7, 12, 13)):
        return None
    # w = -z or +z: in the last row (column vectors, m[14]) or the last column (row vectors, m[11])
    if not (abs(abs(m[14]) - 1) < 1e-4 or abs(abs(m[11]) - 1) < 1e-4):
        return None
    return math.degrees(2 * math.atan(1 / abs(sy)))


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    dumps = [read(p) for p in sys.argv[1:]]
    labels = collections.OrderedDict((k, None) for d in dumps for k in d)
    for label in labels:
        seen = [d[label] for d in dumps if label in d]
        v = seen[0]
        rig = [f'{i}/s{s}' for s in (4, 3) for i in range(len(v)) if rigid(v, i, s)]
        proj = [f'{i} (fov {f:.1f})' for i in range(len(v) - 15) if (f := projection(v, i))]
        n = min(len(x) for x in seen)
        changed = [i for i in range(n) if len({round(x[i], 5) for x in seen}) > 1] if len(seen) > 1 else []
        print(f'[{label}] {len(v)} floats, {len(seen)} dump(s)')
        print('  rigid:     ', ', '.join(rig[:16]) or '-')
        print('  projection:', ', '.join(proj[:8]) or '-')
        if len(seen) > 1:
            print('  changed:   ', ', '.join(map(str, changed[:48])) + (' ...' if len(changed) > 48 else '') or '-')


if __name__ == '__main__':
    main()
