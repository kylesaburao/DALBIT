#!/usr/bin/env python3
"""Seoul production fixtures' frame and vector maths: plan vectors, part frames (rows.md "The exact transform"), a
box from its corners, the fascia's facet normals and even spreads. Pure Python 3, stdlib only, and a leaf: it imports
nothing of the section's, so seoul_production_fixtures.py and its heads and lasers siblings import it when they load.

API
    box_of(corners) -> a part's (centre, [(unit axis, half extent)] x 3) from seoul_rows.corners
    _Frame(origin, yaw, pitch=0, roll=0): point(a, b, c) -> plan (x, y, z); angles() -> (yaw, pitch, roll)
    _to_part(plan_vec, yaw, pitch, roll), _dir(yaw, elevation), _sub, _dot, _along, _unit, _cross,
    _facet_normal(surface, p), _spread(lo, hi, n): the module-private helpers the fixtures modules share

Its checks run through seoul_production_fixtures.py's test from the repo root:
    python3 studio/context/tests/seoul_production_fixtures_test.py
"""
import math


# ---------------------------------------------------------------- frames (rows.md "The exact transform")
def _rot_x(v, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0], v[1] * c - v[2] * s, v[1] * s + v[2] * c)


def _rot_y(v, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0] * c + v[2] * s, v[1], -v[0] * s + v[2] * c)


def _rot_z(v, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c, v[2])


def _to_part(plan_vec, yaw, pitch, roll):
    """A plan vector into part space (X along sx, Y up, Z along sy) of a part turned yaw, pitch, roll."""
    w = (plan_vec[0], plan_vec[2], -plan_vec[1])
    return _rot_x(_rot_z(_rot_y(w, -yaw), -pitch), -roll)


class _Frame:
    """A local frame at a plan origin turned yaw, pitch, roll as a part row is: point(a, b, c) takes a along the
    frame's x, b along its plan-local y (forward for a head: local -Z) and c up, and returns plan (x, y, z)."""

    def __init__(self, origin, yaw, pitch=0.0, roll=0.0):
        self.origin, self.yaw, self.pitch, self.roll = origin, yaw, pitch, roll

    def point(self, a, b, c):
        w = _rot_y(_rot_z(_rot_x((a, c, -b), self.roll), self.pitch), self.yaw)
        return (self.origin[0] + w[0], self.origin[1] - w[2], self.origin[2] + w[1])

    def angles(self):
        return (self.yaw, self.pitch, self.roll)


def _dir(yaw, elevation):
    """A plan unit vector at plan yaw and elevation (degrees)."""
    ce = math.cos(math.radians(elevation))
    return (ce * math.cos(math.radians(yaw)), ce * math.sin(math.radians(yaw)), math.sin(math.radians(elevation)))


def _sub(p, q):
    return (p[0] - q[0], p[1] - q[1], p[2] - q[2])


def _dot(p, q):
    return p[0] * q[0] + p[1] * q[1] + p[2] * q[2]


def _along(p, d, k):
    return (p[0] + k * d[0], p[1] + k * d[1], p[2] + k * d[2])


def _unit(v):
    n = math.sqrt(_dot(v, v))
    return (v[0] / n, v[1] / n, v[2] / n)


def _cross(p, q):
    return (p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0])


# seoul_rows.corners lists a box's corners with local X in the slowest place, local Z (plan-local y) in the fastest:
# these corner pairs span its three edges.
EDGE_X, EDGE_UP, EDGE_Y = (0, 4), (0, 2), (0, 1)
BOX_CORNERS = 8


def box_of(corners):
    """A part's (centre, [(unit axis, half extent)] for local x, up and plan-local y) from its seoul_rows.corners."""
    n = len(corners)
    if n != BOX_CORNERS:
        raise ValueError("seoul_production_fixgeom: box_of takes a box's %d corners, got %d" % (BOX_CORNERS, n))
    centre = tuple(sum(p[i] for p in corners) / n for i in range(3))
    axes = []
    for a, b in (EDGE_X, EDGE_UP, EDGE_Y):
        edge = _sub(corners[b], corners[a])
        axes.append((_unit(edge), math.sqrt(_dot(edge, edge)) / 2))
    return centre, axes


def _facet_normal(surface, p):
    """The outward plan normal of the fascia facet that point p faces: the mid-angle of its Facet-degree step."""
    cx, cy = surface["Centre"]
    step = surface["Facet"]
    a = math.degrees(math.atan2(p[1] - cy, p[0] - cx))
    mid = math.radians((math.floor(a / step) + 0.5) * step)
    return (math.cos(mid), math.sin(mid))


def _spread(lo, hi, n):
    """n centres evenly across [lo, hi], inset by half a step (Props.spread)."""
    step = (hi - lo) / n
    return [lo + step * (i + 0.5) for i in range(n)]


