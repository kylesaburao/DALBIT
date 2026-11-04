#!/usr/bin/env python3
"""The overlap check every s5 test uses (brief 42): pairs of solid rows that intersect, by the writer's own corners()
and the separating-axis test. seoul_below_kit re-exports overlaps and OVERLAP_TOL. Python 3, stdlib only.

API
    overlaps(rows, tol=OVERLAP_TOL) -> [(i, j, depth)]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seoul_rows import FLAG_DECOR, KEY_PARTS, reader  # noqa: E402
from seoul_rows import corners as _corners  # noqa: E402 (the writer's own composition)


def _rows_of(rows):
    """Decoded Parts rows from a writer or reader (its decoded rows), an encoded table set (seoul_rows.reader) or a
    list of decoded rows."""
    if hasattr(rows, "decoded"):
        return rows.decoded()[KEY_PARTS]
    if isinstance(rows, dict):
        return reader(rows).decoded()[KEY_PARTS]
    return list(rows)


def _axes(row, pts):
    """A part's face normals and edge directions in plan space, from its corners (box: 0-4, 0-2, 0-1 edges; a wedge
    adds its slope)."""
    shape = row[0]
    if shape == "wedge":
        # corners: (x-, y-, z+), (x-, y+, z+), (x+, y-, z+), (x+, y+, z+), (x-, y-, z-), (x+, y-, z-)
        ex = _sub(pts[2], pts[0])
        ey = _sub(pts[1], pts[0])
        ez = _sub(pts[4], pts[0])
        slope = _sub(pts[4], pts[1])
        edges = [ex, ey, ez, slope]
        normals = [_cross(ey, ez), _cross(ex, ez), _cross(ex, ey), _cross(ex, slope)]
    else:
        ex, ey, ez = _sub(pts[4], pts[0]), _sub(pts[2], pts[0]), _sub(pts[1], pts[0])
        edges = [ex, ey, ez]
        normals = [_cross(ey, ez), _cross(ex, ez), _cross(ex, ey)]
    return normals, edges


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(v):
    n = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return None if n < 1e-9 else (v[0] / n, v[1] / n, v[2] / n)


def _depth(pa, axa, pb, axb):
    """The least penetration of two convex point sets over the separating axes; <= 0 when apart or touching."""
    na, ea = axa
    nb, eb = axb
    axes = na + nb + [_cross(x, y) for x in ea for y in eb]
    best = math.inf
    for ax in axes:
        u = _unit(ax)
        if u is None:
            continue
        a = [p[0] * u[0] + p[1] * u[1] + p[2] * u[2] for p in pa]
        b = [p[0] * u[0] + p[1] * u[1] + p[2] * u[2] for p in pb]
        d = min(max(a), max(b)) - max(min(a), min(b))
        if d < best:
            best = d
            if best <= 0:
                return best
    return best


OVERLAP_TOL = 1e-3  # why: rows round to 3 decimals in SeoulPlan (seoul_plan.DIGITS); touching faces aren't overlaps


def overlaps(rows, tol=OVERLAP_TOL):
    """Pairs (i, j, depth) of solid parts (no "d" flag) that intersect deeper than tol, 1-based Parts indices, by the
    writer's corners() and the separating-axis test (a cyl or ball by its bounding box). rows: a writer or a reader, an
    encoded table set, or a list of decoded Parts rows."""
    parts = _rows_of(rows)
    solid = []
    for i, row in enumerate(parts):
        if FLAG_DECOR in row[12]:
            continue
        pts = _corners(row)
        lo = tuple(min(p[k] for p in pts) for k in range(3))
        hi = tuple(max(p[k] for p in pts) for k in range(3))
        solid.append((lo[0], i + 1, row, pts, lo, hi))
    solid.sort(key=lambda s: s[0])
    out = []
    for n, (x0, i, ra, pa, lo, hi) in enumerate(solid):
        axa = None
        for _, j, rb, pb, lo2, hi2 in solid[n + 1:]:
            if lo2[0] >= hi[0] - tol:
                break
            if lo2[1] >= hi[1] - tol or hi2[1] <= lo[1] + tol or lo2[2] >= hi[2] - tol or hi2[2] <= lo[2] + tol:
                continue
            axa = axa or _axes(ra, pa)
            d = _depth(pa, axa, pb, _axes(rb, pb))
            if d > tol:
                out.append((min(i, j), max(i, j), d))
    return out

