#!/usr/bin/env python3
"""STUB (drop on merge with origin/b3-60-collar, whose seoul_stadium_joint_block is the real module): the collar's
opening over the drum span only (Joint, Quad, opening and the helpers it reads), so a tower module builds its collar's
drum-side opening on a base without b3's joint block. The definitions are the real module's (5c81f8f1), except that
oriented() turns each outline counter-clockwise without the real module's convexity check (seoul_stadium_geom's
convex_ccw isn't on this base).

The opening: the end rays from the drum's centre at the joint's bearing plus and minus seoul_stadium_dims
.JOINT_HALF_DEG; where each first crosses the collar's outline coming from the drum (both on one edge) and the
shaft's; from the street to DRUM_TOP.

API (plan studs; z above the street; polygons counter-clockwise)
    Joint(collar, shaft, centre, bearing): a tower at its joint; bearing the joint's axis in plan degrees about
        ctx.root (its gallery's), not the tower's slid placement bearing.
    Quad(face_a, face_b, shaft_a, shaft_b, z0, z1): the opening, a on the lo end ray and b on the hi.
    oriented(joint) -> Joint; collar_hit(collar, origin, deg) -> (distance, edge); end_rays(joint) -> (lo, hi);
    joint_head(ctx); block_z(ctx) -> (z0, z1); opening(ctx, joint) -> Quad (ValueError when the two end rays cross
        the collar's face on different edges); quad_poly(quad) -> its plan polygon.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, NamedTuple, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as dims  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
from seoul_towers_layout import ccw  # noqa: E402

Point = tuple[float, float]

HALF_DEG = dims.JOINT_HALF_DEG            # the end rays' half-angle about the joint's bearing
STREET = 0.0                              # the street: the collar's foot and the passage's floor
PARALLEL = 1e-12                          # a ray and an edge whose cross product is under this are parallel


class Joint(NamedTuple):
    collar: Sequence[Point]
    shaft: Sequence[Point]
    centre: Point
    bearing: float


class Quad(NamedTuple):
    face_a: Point
    face_b: Point
    shaft_a: Point
    shaft_b: Point
    z0: float
    z1: float


def _root(ctx: Any) -> Point:
    return (ctx.root.x, ctx.root.y)


def _at(root: Point, deg: float, r: float) -> Point:
    a = math.radians(deg)
    return (root[0] + r * math.cos(a), root[1] + r * math.sin(a))


def _hit(poly: Sequence[Point], root: Point, deg: float, side: int, what: str) -> float:
    """The distance along the ray from root at deg to where it enters (side 0) or leaves (side 1) a convex polygon."""
    hits = DL.ray_hits(list(poly), root, deg)
    if hits is None:
        raise ValueError("seoul_stadium_joint_block: the ray at %.4f degrees misses the %s" % (deg, what))
    return hits[side]


def oriented(joint: Joint) -> Joint:
    return joint._replace(collar=ccw(list(joint.collar)), shaft=ccw(list(joint.shaft)))


def collar_hit(collar: Sequence[Point], origin: Point, deg: float) -> tuple[float, int]:
    """Where the ray from origin at plan deg first crosses the polygon's boundary, and that edge's index."""
    a = math.radians(deg)
    d = (math.cos(a), math.sin(a))
    best: tuple[float, int] | None = None
    n = len(collar)
    for k in range(n):
        p, q = collar[k], collar[(k + 1) % n]
        e = (q[0] - p[0], q[1] - p[1])
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < PARALLEL:
            continue
        w = (p[0] - origin[0], p[1] - origin[1])
        t = (w[0] * e[1] - w[1] * e[0]) / den
        u = (w[0] * d[1] - w[1] * d[0]) / den
        if t >= 0.0 and 0.0 <= u <= 1.0 and (best is None or t < best[0]):
            best = (t, k)
    if best is None:
        raise ValueError("seoul_stadium_joint_block: the ray at %.4f degrees misses the collar" % deg)
    return best


def end_rays(joint: Joint) -> tuple[float, float]:
    return joint.bearing - HALF_DEG, joint.bearing + HALF_DEG


def joint_head(ctx: Any) -> float:
    return ctx.z(dims.JOINT_HEAD)


def block_z(ctx: Any) -> tuple[float, float]:
    return joint_head(ctx) + ctx.studs(dims.OPENING_FRAME), ctx.z(dims.DRUM_TOP)


def opening(ctx: Any, joint: Joint) -> Quad:
    joint = oriented(joint)
    root = _root(ctx)
    hits = [(a, collar_hit(joint.collar, root, a)) for a in end_rays(joint)]
    edges = {k for _, (_, k) in hits}
    if len(edges) != 1:
        raise ValueError("seoul_stadium_joint_block: the end rays cross the collar's face on edges %s, not one edge"
                         % sorted(edges))
    (lo, (t_lo, _)), (hi, (t_hi, _)) = hits
    return Quad(_at(root, lo, t_lo), _at(root, hi, t_hi), _at(root, lo, _hit(joint.shaft, root, lo, 0, "shaft")),
                _at(root, hi, _hit(joint.shaft, root, hi, 0, "shaft")), STREET, block_z(ctx)[1])


def quad_poly(quad: Quad) -> list[Point]:
    """The opening's plan quad, counter-clockwise."""
    return ccw([quad.face_a, quad.face_b, quad.shaft_b, quad.shaft_a])
