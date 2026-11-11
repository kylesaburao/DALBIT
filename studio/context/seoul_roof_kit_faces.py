#!/usr/bin/env python3
"""A kit tower as the stadium roof reads it (brief 60 rule 1; docs/detail-notes/60-towers/kit.md "Pieces" 10): its
stone from the kit's face query and the seat line the roof's members bear on. Pure Python 3 over a
seoul_towerkit_spec.TowerSpec.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

The stone at z is seoul_towerkit_face.face_section(spec, z, cuts=False)'s outline (the designed piers' plane, every
proud solid in it: the collar, NEEDLE's fins, the bands; the cuts the roof's own shoes produce ignored, so the
placement never depends on them). Where the section holds several loops (SKY GATE's legs), the one nearest the stage's
centre. The seat line is that stone pushed out by the standoff, each corner mitred: the roof's members end on it
(the spine's end plate, the edges SLOT_W off it), and a shoe SHOE_DEPTH deep behind a member's end stops
COPLANAR_SET short of the stone (rule 2: "Shoes sit COPLANAR_SET off the stone"), so the standoff is the seat's
SHOE_DEPTH plus seoul_towers_values.SET (Kit.Detail.COPLANAR_SET).

API
    standoff(shoe_depth) -> studs: shoe_depth + SET.
    stone_at(spec, root) -> (z -> [Point2]): the stone at z (above), held per height.
    pushed(outline, by) -> [Point2]: outline pushed out by `by`, each corner mitred (ValueError where it doubles back).
    seat_at(stone, by) -> (z -> [Point2]): stone(z) pushed out by `by`, held per height.
    housed(stone, centre, z) -> bool: plan point centre lies inside the stone at z (a rig member the stone houses).
    outside(outline, hole) -> [Point2]: a simple counter-clockwise outline less a convex polygon (any orientation): each
        stretch of the outline inside it replaced by the polygon's boundary between the stretch's two crossings, the way
        that keeps the rest on its left (the drum's joint line cut off NEEDLE's fin: the mouths read the stone outside
        the drum, seoul_roof); the outline itself when it doesn't cross the polygon. ValueError when every vertex is
        inside.
    outside_at(stone, hole) -> (z -> [Point2]): outside(stone(z), hole), held per height.
    bearing_edge(spec, p) -> seoul_towerkit_face.FaceEdge: the edge of the designed section at p's z (cuts=False)
        nearest plan point p (x, y, z): the stone a spring there bears on, its kind telling skin from fin.

The suite: python3 studio/context/tests/seoul_roof_kit_faces_test.py
"""
from __future__ import annotations

import functools
import math
import sys
from pathlib import Path
from typing import Callable, Optional, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_geom as geom  # noqa: E402
import seoul_towerkit_face as KF  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

Point2 = tuple[float, float]
OutlineAt = Callable[[float], list[Point2]]
HELD = 64        # heights an outline source holds: the roof asks each member's few heights in a row
FOLD_EPS = 1e-9  # a corner whose edges' normals cancel to within this doubles back


def standoff(shoe_depth: float) -> float:
    return shoe_depth + TV.SET


def stone_at(spec: SP.TowerSpec, root: Point2) -> OutlineAt:
    @functools.lru_cache(maxsize=HELD)
    def held(z: float) -> tuple[Point2, ...]:
        loops = KF.face_section(spec, z, cuts=False).outlines
        if len(loops) == 0:
            raise ValueError("seoul_roof_kit_faces: %s holds no stone at z %r" % (spec.key, z))
        return tuple(min(loops, key=lambda o: geom.boundary_distance(list(o), root)))

    return lambda z: list(held(z))


def _normal(a: Point2, b: Point2) -> Point2:
    d = math.dist(a, b)
    return ((b[1] - a[1]) / d, -(b[0] - a[0]) / d)


def pushed(outline: Sequence[Point2], by: float) -> list[Point2]:
    n, out = len(outline), []
    for i in range(n):
        p, a, b = outline[i - 1], outline[i], outline[(i + 1) % n]
        n0, n1 = _normal(p, a), _normal(a, b)
        bend = 1.0 + n0[0] * n1[0] + n0[1] * n1[1]
        if bend < FOLD_EPS:
            raise ValueError("seoul_roof_kit_faces: the outline doubles back at %r" % (a,))
        out.append((a[0] + (n0[0] + n1[0]) * by / bend, a[1] + (n0[1] + n1[1]) * by / bend))
    return out


def seat_at(stone: OutlineAt, by: float) -> OutlineAt:
    @functools.lru_cache(maxsize=HELD)
    def held(z: float) -> tuple[Point2, ...]:
        return tuple(pushed(stone(z), by))

    return lambda z: list(held(z))


def housed(stone: OutlineAt, centre: Point2, z: float) -> bool:
    return geom.point_in_polygon(stone(z), centre)


def _segment_distance(p: Point2, a: Point2, b: Point2) -> float:
    ab = (b[0] - a[0], b[1] - a[1])
    t = max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / (ab[0] ** 2 + ab[1] ** 2)))
    return math.dist(p, (a[0] + ab[0] * t, a[1] + ab[1] * t))


def bearing_edge(spec: SP.TowerSpec, p: Sequence[float]) -> KF.FaceEdge:
    edges = KF.face_section(spec, p[2], cuts=False).edges
    return min(edges, key=lambda e: _segment_distance((p[0], p[1]), e.a, e.b))


def _cross(a: Point2, b: Point2, c: Point2, d: Point2) -> Optional[tuple[float, float]]:
    """(t along a -> b, u along c -> d) where the two segments cross, or None (parallel or apart)."""
    r, q = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1])
    den = r[0] * q[1] - r[1] * q[0]
    if abs(den) < FOLD_EPS:
        return None
    w = (c[0] - a[0], c[1] - a[1])
    t, u = (w[0] * q[1] - w[1] * q[0]) / den, (w[0] * r[1] - w[1] * r[0]) / den
    return (t, u) if 0.0 <= t < 1.0 and 0.0 <= u < 1.0 else None


def outside(outline: Sequence[Point2], hole: Sequence[Point2]) -> list[Point2]:
    ring = list(hole) if geom.polygon_area(list(hole)) > 0 else list(reversed(hole))
    pts, m = list(outline), len(hole)
    start = next((i for i, p in enumerate(pts) if not geom.point_in_polygon(ring, p)), None)
    if start is None:
        raise ValueError("seoul_roof_kit_faces.outside: the outline lies wholly inside the polygon")
    pts = pts[start:] + pts[:start]
    out: list[Point2] = []
    entry: Optional[int] = None
    for i, p in enumerate(pts):
        q = pts[(i + 1) % len(pts)]
        if entry is None:
            out.append(p)
        hits = sorted((h[0], k) for k in range(m) if (h := _cross(p, q, ring[k], ring[(k + 1) % m])) is not None)
        for t, k in hits:
            x = (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
            if entry is None:
                out.append(x)
                entry = k
            else:
                j = entry
                while j != k:   # the polygon's boundary clockwise from the entry's edge to the exit's
                    out.append(ring[j])
                    j = (j - 1) % m
                out.append(x)
                entry = None
    return out


def outside_at(stone: OutlineAt, hole: Sequence[Point2]) -> OutlineAt:
    held_hole = tuple(hole)

    @functools.lru_cache(maxsize=HELD)
    def held(z: float) -> tuple[Point2, ...]:
        return tuple(outside(stone(z), held_hole))

    return lambda z: list(held(z))
