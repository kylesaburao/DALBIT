"""The stadium roof's plan pieces and boxes (brief 42; brief 59 item 4), split from seoul_roof_geom: convex pieces of a
star-shaped outline, a turned box around points and a plan rectangle's corners. Pure Python, stdlib only: no ctx, no
repo modules but seoul_roof_geom's point types and plane helpers.
The suite: python3 studio/context/tests/seoul_roof_geom_test.py (test_pieces_and_boxes)

Frame: seoul_roof_geom's (plan studs, x east, y north, z above the street; yaw in degrees counter-clockwise from +x).

API
    convex_ccw(poly) -> bool: every corner of the plan polygon turns left (or runs straight)
    convex_pieces(root, outline) -> [[(x, y), ...]]: a star-shaped outline (CCW about root) as convex CCW pieces
    box_around(points, yaw_deg, pad) -> (centre, size): the box turned yaw_deg in plan holding every point
    rect_corners(c, sx, sy, yaw_deg) -> the plan rectangle's four corners, CCW
"""
from __future__ import annotations

import math
from typing import Sequence

import seoul_roof_geom as geom

Point2 = geom.Point2
Point3 = geom.Point3


def convex_ccw(poly: Sequence[Point2]) -> bool:
    n = len(poly)
    return all(geom._cross(geom._sub(poly[(k + 1) % n], poly[k]), geom._sub(poly[(k + 2) % n], poly[(k + 1) % n]))
               > -geom.EPS for k in range(n))


def convex_pieces(root: Point2, outline: Sequence[Point2]) -> list[list[Point2]]:
    """A star-shaped outline (CCW about root) cut into convex CCW pieces, each a fan from the root over consecutive
    outline points grown while it stays convex."""
    n = len(outline)
    out, k = [], 0
    while k < n:
        piece = [root, outline[k], outline[(k + 1) % n]]
        m = k + 1
        while m < n and convex_ccw(piece + [outline[(m + 1) % n]]):
            piece.append(outline[(m + 1) % n])
            m += 1
        out.append(piece)
        k = m
    return out


def box_around(points: Sequence[Point3], yaw_deg: float, pad: Sequence[float] = (0.0, 0.0, 0.0)
               ) -> tuple[Point3, Point3]:
    """(centre, size): the box turned yaw_deg in plan that holds every point, grown by pad each side (x along yaw)."""
    t = math.radians(yaw_deg)
    c, s = math.cos(t), math.sin(t)
    us = [p[0] * c + p[1] * s for p in points]
    vs = [-p[0] * s + p[1] * c for p in points]
    zs = [p[2] for p in points]
    u0, u1, v0, v1 = min(us) - pad[0], max(us) + pad[0], min(vs) - pad[1], max(vs) + pad[1]
    z0, z1 = min(zs) - pad[2], max(zs) + pad[2]
    um, vm = (u0 + u1) / 2, (v0 + v1) / 2
    return (um * c - vm * s, um * s + vm * c, (z0 + z1) / 2), (u1 - u0, v1 - v0, z1 - z0)


def rect_corners(c: Point2, sx: float, sy: float, yaw_deg: float) -> list[Point2]:
    """A plan rectangle's corners, CCW: sx along yaw_deg, sy across, centred on c."""
    t = math.radians(yaw_deg)
    u, v = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
    return [(c[0] + i * sx / 2 * u[0] + j * sy / 2 * v[0], c[1] + i * sx / 2 * u[1] + j * sy / 2 * v[1])
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
