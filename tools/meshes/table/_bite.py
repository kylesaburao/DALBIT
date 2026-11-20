"""A bite out of held food, in plan space (numpy only): the jaw's toothed arc and the share of an outline it takes.

The convention (the meshes builder's ruling, as table/_meat.py): with k of n bites left, (n - k) / n of the item is
gone, taken from one end in a toothed arc; at none left the item vanishes. The plan is any 2D frame the caller builds
its sheet in; the bite comes in from +x (the caller turns its plan so the bitten end is +x).

    jaw(cx, cy, radius, seed, reach)              the bitten-away region: a disc round (cx, cy) with tooth notches
                                                  (reach: its -x arc and everything ahead of it, the end taken)
    solve(outline, share, seed, across, radius, end)  the jaw whose disc takes `share` of the outline's area from +x
                                                  (end=-1: from -x)
    gone_share(outline, polygon)                  the share of the outline's area inside a polygon
    inside(points, polygon)                       even-odd point in polygon, (n, 2) points
    left_of(k, n)                                 the share gone with k of n bites left
"""
import math

import numpy as np

JAW_OF_WIDTH = 0.75  # the jaw arc's radius as a share of the outline's width across the bite
TOOTH_SPACING = 0.024  # studs between tooth notches along the arc (about an incisor at the house scale)
TOOTH_DEPTH = 0.0045  # studs a tooth notch reaches past the arc into the food
TEETH_MIN = 6
POINTS_PER_TOOTH = 6
GRID = 0.0025  # studs, the area sampling grid
SOLVE_STEPS = 32


def left_of(k, n):
    return (n - k) / float(n)


def inside(points, poly):
    pts = np.asarray(points, dtype=np.float64)
    p = np.asarray(poly, dtype=np.float64)
    x, y = pts[:, 0:1], pts[:, 1:2]
    x0, y0 = p[:, 0][None, :], p[:, 1][None, :]
    x1, y1 = np.roll(p[:, 0], -1)[None, :], np.roll(p[:, 1], -1)[None, :]
    cond = (y0 > y) != (y1 > y)
    with np.errstate(divide="ignore", invalid="ignore"):
        xc = x0 + (y - y0) * (x1 - x0) / (y1 - y0)
    return (np.sum(cond & (x < xc), axis=1) % 2) == 1


def jaw(cx, cy, radius, seed, reach=None):
    """The bitten-away region round (cx, cy): its edge bulges into the food at each tooth, so the bite's rim shows a
    row of scallops. With reach, the region is the jaw's arc facing -x (into the food) and everything ahead of it
    within the jaw's width out to cx + reach: the mouth takes the whole end, however long the piece. Counter-clockwise.
    """
    rnd = np.random.default_rng(seed)
    n_teeth = max(int(2 * math.pi * radius / TOOTH_SPACING), TEETH_MIN)
    steps = n_teeth * POINTS_PER_TOOTH
    jitter = rnd.uniform(0.7, 1.3, n_teeth)
    phase = rnd.uniform(0, 2 * math.pi)
    t0, t1 = (math.pi / 2, 3 * math.pi / 2) if reach is not None else (0.0, 2 * math.pi)
    n = steps // 2 + 1 if reach is not None else steps
    pts = []
    for i in range(n):
        t = t0 + (t1 - t0) * i / (n - 1 if reach is not None else n)
        k = int(i // POINTS_PER_TOOTH) % n_teeth
        tooth = max(math.cos(n_teeth * t + phase), 0.0) ** 0.6
        r = radius + TOOTH_DEPTH * tooth * jitter[k]
        pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    if reach is not None:
        pts += [(cx + reach, cy - radius), (cx + reach, cy + radius)]
    return np.array(pts)


def _grid(outline):
    a = np.asarray(outline)
    lo, hi = a.min(axis=0), a.max(axis=0)
    xs, ys = np.meshgrid(np.arange(lo[0], hi[0], GRID), np.arange(lo[1], hi[1], GRID))
    pts = np.stack([xs.ravel(), ys.ravel()], axis=1)
    return pts[inside(pts, outline)], lo, hi


def gone_share(outline, polygon):
    pts, _, _ = _grid(outline)
    return float(np.mean(inside(pts, polygon))) if len(pts) else 0.0


def solve(outline, share, seed, across=0.0, radius=None, end=1):
    """The jaw polygon that takes `share` of the outline's area from its +x end (end=-1: its -x end): its centre slides
    along x until it does. across: the jaw centre's offset across (y) as a share of the outline's width; radius
    defaults to JAW_OF_WIDTH of the width."""
    if end < 0:
        flip = np.array([-1.0, 1.0])
        return solve(np.asarray(outline) * flip, share, seed, across, radius)[::-1] * flip
    pts, lo, hi = _grid(outline)
    width = hi[1] - lo[1]
    r = radius if radius is not None else JAW_OF_WIDTH * width
    cy = (lo[1] + hi[1]) / 2 + across * width
    a, b = lo[0] - r, hi[0] + r
    ahead = np.abs(pts[:, 1] - cy) <= r
    for _ in range(SOLVE_STEPS):
        cx = (a + b) / 2
        gone = np.mean((np.hypot(pts[:, 0] - cx, pts[:, 1] - cy) < r) | (ahead & (pts[:, 0] > cx)))
        if gone > share:
            a = cx
        else:
            b = cx
    return jaw((a + b) / 2, cy, r, seed, reach=hi[0] - lo[0] + 2 * r)
