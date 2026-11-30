#!/usr/bin/env python3
"""Image metrics for A/B tests of VR captures.

usage: imgmetric.py A [B] [--raw WxH] [--crop-bottom FRACTION] [--size WxH]

  A, B           images (any format ffmpeg reads) or, with --raw, RGBA8 dumps of WxH pixels
  --crop-bottom  ignore this fraction of the image height at the bottom (a HUD bar, subtitles)
  --size         rescale images to WxH first (only for screenshots of different sizes; scaling blurs)

Prints for A: mean luminance, mean gradient (overall sharpness), Laplacian variance, top-1% gradient (how crisp the
crispest edges are); with B also the mean absolute difference A-B. Read them as relative numbers between captures of
the same view: a skipped bloom chain changes luminance, a skipped blur raises the gradient, motion blur only changes
captures taken while the camera turns.
"""
import argparse
import subprocess

import numpy as np


def load(path, raw, size):
    if raw:
        w, h = raw
        a = np.fromfile(path, np.uint8).reshape(h, w, 4).astype(np.float32)
        return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]
    vf = ['-vf', 'scale=%d:%d' % size] if size else []
    probe = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height',
                            '-of', 'csv=p=0', path], capture_output=True, text=True, check=True).stdout.strip()
    w, h = size if size else map(int, probe.split(','))
    out = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, *vf, '-f', 'rawvideo', '-pix_fmt', 'gray', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(out, np.uint8).reshape(h, w).astype(np.float32)


def wxh(s):
    w, h = s.lower().split('x')
    return int(w), int(h)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('a')
    ap.add_argument('b', nargs='?')
    ap.add_argument('--raw', type=wxh)
    ap.add_argument('--size', type=wxh)
    ap.add_argument('--crop-bottom', type=float, default=0.0)
    o = ap.parse_args()
    a = load(o.a, o.raw, o.size)
    keep = int(a.shape[0] * (1 - o.crop_bottom))
    a = a[:keep]
    gx, gy = np.abs(np.diff(a, axis=1)), np.abs(np.diff(a, axis=0))
    lap = a[1:-1, 1:-1] * 4 - a[:-2, 1:-1] - a[2:, 1:-1] - a[1:-1, :-2] - a[1:-1, 2:]
    top = np.sort(gx.ravel())[-max(1, gx.size // 100):].mean()
    line = 'lum %.1f grad %.3f lapvar %.1f top1%% %.1f' % (a.mean(), (gx.mean() + gy.mean()) / 2, lap.var(), top)
    if o.b:
        b = load(o.b, o.raw, o.size)[:keep]
        if b.shape != a.shape:
            raise SystemExit('A and B differ in size: use --size')
        line += ' diff %.2f' % np.abs(a - b).mean()
    print(line)


if __name__ == '__main__':
    main()
