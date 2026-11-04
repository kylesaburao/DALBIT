#!/usr/bin/env python3
"""Offline test for district_cull (district_plan's numpy culling): the lower bounds never pass the true distance,
`least` keeps the first least shape a full scan picks, `under` keeps every shape within a limit, and overlap_any and
inside agree with the pure-Python overlaps and contains, on seeded random rects, circles and segments.

Run from the repo root: python3 studio/context/tests/district_cull_test.py
"""
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import district_cull as C  # noqa: E402

SEED = 5
TRIALS = 300
SPREAD = 60.0      # shapes and segments fall in a square this wide
SIZE = 12.0        # the largest rect side and circle radius
LIMIT = 8.0        # the threshold `under` is tried at
EPS = 1e-6


def seg_point(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = dx * dx + dy * dy
    t = 0.0 if n == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / n))
    return math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def crosses(a, b, c, d):
    def side(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    s = (side(a, b, c), side(a, b, d), side(c, d, a), side(c, d, b))
    return s[0] * s[1] <= 0 and s[2] * s[3] <= 0


def contains(r, x, y, eps=EPS):
    return r[0] - eps <= x <= r[2] + eps and r[1] - eps <= y <= r[3] + eps


def overlaps(a, b, eps=EPS):
    return min(a[2], b[2]) - max(a[0], b[0]) > eps and min(a[3], b[3]) - max(a[1], b[1]) > eps


def seg_shape(a, b, s):
    """The reference distance from segment a-b to a rect (0 where they meet) or a circle (signed)."""
    if len(s) == 3:
        return seg_point(s[:2], a, b) - s[2]
    if contains(s, *a) or contains(s, *b):
        return 0.0
    cs = [(s[0], s[1]), (s[2], s[1]), (s[2], s[3]), (s[0], s[3])]
    if any(crosses(a, b, c, e) for c, e in zip(cs, cs[1:] + cs[:1])):
        return 0.0
    return min(min(seg_point(c, a, b) for c in cs),
               min(math.hypot(max(s[0] - p[0], 0, p[0] - s[2]), max(s[1] - p[1], 0, p[1] - s[3])) for p in (a, b)))


def shape(rng):
    x, y = rng.uniform(0, SPREAD), rng.uniform(0, SPREAD)
    if rng.random() < 0.3:
        return (x, y, rng.uniform(0.5, SIZE / 2))
    return (x, y, x + rng.uniform(0.5, SIZE), y + rng.uniform(0.5, SIZE))


def point(rng):
    return (rng.uniform(0, SPREAD), rng.uniform(0, SPREAD))


def main():
    rng = random.Random(SEED)
    fails = []
    for k in range(TRIALS):
        shapes = [shape(rng) for _ in range(rng.randint(1, 30))]
        a = point(rng)
        b = a if rng.random() < 0.2 else point(rng)
        if rng.random() < 0.4:
            b = (b[0], a[1])                       # axis-aligned, as most walkers' legs are
        sh = C.Shapes(shapes)
        lb = sh.lower_seg(a, b)
        true = [seg_shape(a, b, s) for s in shapes]
        if any(lb[i] > true[i] + C.SLACK for i in range(len(shapes))):
            fails.append(f"trial {k}: a lower bound passes the true distance")
        full = min(range(len(shapes)), key=lambda i: true[i])
        got = C.least(lb, lambda i: true[i])
        pick = None
        for i, d in got:
            if pick is None or d < true[pick]:
                pick = i
        if pick != full or [i for i, _ in got] != sorted(i for i, _ in got):
            fails.append(f"trial {k}: least picks {pick}, a full scan {full}")
        if [i for i in C.under(lb, LIMIT) if true[i] <= LIMIT] != [i for i in range(len(shapes)) if true[i] <= LIMIT]:
            fails.append(f"trial {k}: under loses a shape within {LIMIT}")
        rects = [s for s in shapes if len(s) == 4]
        q = shape(rng)
        q = q if len(q) == 4 else (q[0] - q[2], q[1] - q[2], q[0] + q[2], q[1] + q[2])
        if C.overlap_any(C.rect_table(rects), q) != any(overlaps(q, r) for r in rects):
            fails.append(f"trial {k}: overlap_any disagrees with overlaps")
        pts = [point(rng) for _ in range(8)] + [(r[0] - EPS, r[3]) for r in rects[:2]]
        mask = C.inside([p[0] for p in pts], [p[1] for p in pts], C.rect_table(rects))
        if mask.tolist() != [[contains(r, *p) for r in rects] for p in pts]:
            fails.append(f"trial {k}: inside disagrees with contains")
    for f in fails[:10]:
        print("  FAIL ", f)
    print(f"district_cull: {TRIALS} trials, {len(fails)} failures")
    print("PASS" if not fails else "FAIL")
    return not fails


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
