#!/usr/bin/env python3
"""The shared tower kit's eave law (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 4): the one curve
every band and roof stone follows round an outline. Pure Python 3, stdlib plus seoul_towerkit_form. The band
(seoul_towerkit_band: BAND_H, BAND_PROUD, BAND_LIFT, BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS) and the roof stone
(seoul_towerkit_roofstone: ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP, EAVE_SEGS) are two
presets of it.

Units: plan studs; z is above the street. `outline` is counter-clockwise.

API (owner: the band's implementer; body not implemented yet)
    eave_ring(outline, z, h, proj, lift, run, tip, segs) -> list[EaveSegment]: the band round `outline` from z. Along
        each side the outer face stands `proj` out of the outline with its bottom at z and its top at z + h. Over the
        last `run` before each vertex the top lifts smoothly (a quarter-sine ease) to z + h + lift and the projection
        grows to proj + tip at the vertex, in `segs` straight segments on each side of the corner. A side shorter than
        2 * run (a chamfer's cut edge) shares the lift across it, so the two corners' curves meet in its middle.
        Consecutive segments share their end points exactly (no gaps for the joints gate). The ring's segments run
        counter-clockwise from vertex 0's straight run.
    EaveSegment(side, inner, bottom, top, proj, lift): one straight segment.
        side: the outline edge index it lies along (points[side] -> points[side + 1]);
        inner: (Point2, Point2) its two ends on the outline (where it meets the wall);
        bottom: (Point3, Point3) its outer face's bottom at its two ends (at z);
        top: (Point3, Point3) its outer face's top at its two ends (z + h + the lift there);
        proj: (float, float) and lift: (float, float) the projection and lift at its two ends.
        Segment k's end 1 equals segment k + 1's end 0 in inner, bottom and top.

The suite: python3 studio/context/tests/seoul_towerkit_eave_test.py (with the body)
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402


@dataclass(frozen=True)
class EaveSegment:
    side: int
    inner: Tuple[F.Point2, F.Point2]
    bottom: Tuple[F.Point3, F.Point3]
    top: Tuple[F.Point3, F.Point3]
    proj: Tuple[float, float]
    lift: Tuple[float, float]


def eave_ring(outline: F.Outline, z: float, h: float, proj: float, lift: float, run: float, tip: float,
              segs: int) -> list[EaveSegment]:
    """STUB stand-in (drop on rebase): the band's implementer owns the real body. A reflex vertex gets no lift."""
    n = len(outline)
    normals = [F.edge_normal(outline[i], outline[(i + 1) % n]) for i in range(n)]
    convex = [normals[i - 1][0] * normals[i][1] - normals[i - 1][1] * normals[i][0] > 0 for i in range(n)]

    def weight(d: float) -> float:
        x = max(0.0, 1.0 - d / run)
        return 1.0 - math.cos(math.pi * x / 2)

    corner = []
    for i in range(n):
        a, b = normals[i - 1], normals[i]
        m = (a[0] + b[0], a[1] + b[1])
        ml = math.hypot(m[0], m[1])
        m = (m[0] / ml, m[1] / ml)
        k = (proj + (tip if convex[i] else 0.0)) / (m[0] * b[0] + m[1] * b[1])
        corner.append((outline[i][0] + m[0] * k, outline[i][1] + m[1] * k))

    def point(i: int, s: float, length: float) -> tuple:
        p, q = outline[i], outline[(i + 1) % n]
        j = (i + 1) % n
        if s <= 0:
            return p, corner[i], proj + (tip if convex[i] else 0.0), lift if convex[i] else 0.0
        if s >= length:
            return q, corner[j], proj + (tip if convex[j] else 0.0), lift if convex[j] else 0.0
        w = max(weight(s) if convex[i] else 0.0, weight(length - s) if convex[j] else 0.0)
        t = s / length
        inner = (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
        pr = proj + tip * w
        return inner, (inner[0] + normals[i][0] * pr, inner[1] + normals[i][1] * pr), pr, lift * w

    out: list[EaveSegment] = []
    for i in range(n):
        length = math.dist(outline[i], outline[(i + 1) % n])
        r = min(run, length / 2)
        stops = [0.0, length]
        if convex[i]:
            stops += [r * k / segs for k in range(segs + 1)]
        if convex[(i + 1) % n]:
            stops += [length - r + r * k / segs for k in range(segs + 1)]
        stops = sorted(stops)
        stops = [x for k, x in enumerate(stops) if k == 0 or x - stops[k - 1] > 1e-9]
        for s0, s1 in zip(stops, stops[1:]):
            i0, o0, p0, l0 = point(i, s0, length)
            i1, o1, p1, l1 = point(i, s1, length)
            out.append(EaveSegment(i, (i0, i1), ((o0[0], o0[1], z), (o1[0], o1[1], z)),
                                   ((o0[0], o0[1], z + h + l0), (o1[0], o1[1], z + h + l1)), (p0, p1), (l0, l1)))
    return out
