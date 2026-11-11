"""The stadium roof's checks' solids (brief 42; b1's section `Roof`): a part as a convex solid, the exact distance
between two, the 3-D hash over the Roof rows and the plan footprint helpers the other parts share, pure (rows and values
passed in, no ctx). seoul_roof_checks re-exports this module's API. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API
    Solid: a part as a convex solid (its shape, owner, row, corners, box, class and the seats it meets).
    solid_of(row, owner, index, tag="", zones=()) -> Solid: a decoded Parts row as a Solid.
    box_gap(a, b) -> float; seats_met(box, zones) -> frozenset; penetration(a, b) -> float.
    housed_pieces(s, ranges, zones=()) -> [Solid]: a housed column's row split at its housed z ranges.
    segment_distance(p1, q1, p2, q2) -> float; convex_distance(a, b) -> float: the exact least distance.
    grid(solids) -> {cell: [index]}; near(cells, box, pad) -> {index}: the hash over the Roof rows.
    The helpers the other parts read: _box3, _touch, _sub, _dot, _cross, _plan_hull, _plan_box_apart.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Sequence

import seoul_roof_geom as geom
import seoul_rows as sr
import seoul_stadium_checks as sc
from seoul_roof_checks_names import CELL, COL, EPS, F_SHAPE, HOUSED_TOL, JOINT_TOL, PEER_HOUSED, Box3, Range, Vec


# --------------------------------------------------------------------------------------------- solids
class Solid(NamedTuple):
    """A part as a convex solid: its shape first (seoul_stadium_checks reads a row's shape at [0]; a cyl or ball is
    the box bounding it), its owner (a section key or a roof module), its 1-based row there, its corners, their box,
    its class (a peer's PEER_* or seoul_roof_fork_rules' PEER_FORK*; a Roof row's ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM or
    ROOF_TOWER_EDGE when the wall's forks are checked, else "") and the seats it meets (indices into the seat zones)."""
    shape: str
    owner: str
    index: int
    points: tuple[Vec, ...]
    box: Box3
    tag: str = ""
    seats: frozenset = frozenset()


def _box3(points: Sequence[Vec]) -> Box3:
    return (min(p[0] for p in points), min(p[1] for p in points), min(p[2] for p in points),
            max(p[0] for p in points), max(p[1] for p in points), max(p[2] for p in points))


def _touch(a: Box3, b: Box3, pad: float) -> bool:
    return all(a[k] <= b[k + 3] + pad and b[k] <= a[k + 3] + pad for k in range(3))


def box_gap(a: Box3, b: Box3) -> float:
    """The distance between two boxes (0 when they touch or overlap): a lower bound of their parts' distance."""
    d = [max(0.0, a[k] - b[k + 3], b[k] - a[k + 3]) for k in range(3)]
    return math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2])


def seats_met(box: Box3, zones: Sequence[Box3]) -> frozenset:
    return frozenset(k for k, z in enumerate(zones) if _touch(box, z, JOINT_TOL))


def solid_of(row: Sequence[Any], owner: str, index: int, tag: str = "", zones: Sequence[Box3] = ()) -> Solid:
    """A decoded Parts row as a Solid (its corners by seoul_rows.corners, the builder's own transform)."""
    points = tuple(sr.corners(row))
    shape = sr.SHAPE_WEDGE if row[COL[F_SHAPE]] == sr.SHAPE_WEDGE else sr.SHAPE_BOX
    box = _box3(points)
    return Solid(shape, owner, index, points, box, tag, seats_met(box, zones))


def _slab(s: Solid, z0: float, z1: float, tag: str, zones: Sequence[Box3]) -> Solid:
    """A plumb box's piece from z0 to z1 (its bottom corners to z0, its top corners to z1)."""
    mid = (s.box[2] + s.box[5]) / 2
    points = tuple((p[0], p[1], z0 if p[2] < mid else z1) for p in s.points)
    box = _box3(points)
    return Solid(s.shape, s.owner, s.index, points, box, tag, seats_met(box, zones))


def housed_pieces(s: Solid, ranges: Sequence[Range], zones: Sequence[Box3] = ()) -> list[Solid]:
    """A housed column's row split at its housed z ranges (seoul_roof_fit.housed_ranges, merged): its part in a range
    tagged PEER_HOUSED, the rest keeping s's tag. A row in a range (within HOUSED_TOL) is one PEER_HOUSED piece; a
    plumb box (its corners at its bottom and top only) crossing a range's end is cut there, a piece no thicker than
    HOUSED_TOL dropped; any other row crossing one stays whole with its tag."""
    lo, hi = s.box[2], s.box[5]
    if any(z0 - HOUSED_TOL <= lo and hi <= z1 + HOUSED_TOL for z0, z1 in ranges):
        return [s._replace(tag=PEER_HOUSED)]
    cuts = sorted({lo, hi} | {z for r in ranges for z in r if lo < z < hi})
    plumb = s.shape == sr.SHAPE_BOX and all(min(abs(p[2] - lo), abs(p[2] - hi)) <= HOUSED_TOL for p in s.points)
    if not plumb or len(cuts) == 2:
        return [s]
    out = []
    for z0, z1 in zip(cuts, cuts[1:]):
        if z1 - z0 <= HOUSED_TOL:
            continue
        mid = (z0 + z1) / 2
        inside = any(a <= mid <= b for a, b in ranges)
        out.append(_slab(s, z0, z1, PEER_HOUSED if inside else s.tag, zones))
    return out


def _corners_of(s: Solid) -> Sequence[Vec]:
    return s.points


def penetration(a: Solid, b: Solid) -> float:
    """How deep two solids overlap (seoul_stadium_checks.solids' least overlap over the separating axes), 0 when they
    are apart or only touch."""
    found = sc.solids([a, b], _corners_of, tol=0.0)["offenders"]
    return found[0][2] if len(found) > 0 else 0.0


def _plan_hull(s: Solid) -> list[geom.Point2]:
    return sc.hull([(p[0], p[1]) for p in s.points])


def _plan_box_apart(b: Box3, x0: float, y0: float, x1: float, y1: float) -> bool:
    return b[3] < x0 or b[0] > x1 or b[4] < y0 or b[1] > y1


# --------------------------------------------------------------------------------------------- exact distance
def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _point_segment(p: Vec, a: Vec, b: Vec) -> float:
    d = _sub(b, a)
    ll = _dot(d, d)
    t = 0.0 if ll < EPS else max(0.0, min(1.0, _dot(_sub(p, a), d) / ll))
    return math.dist(p, (a[0] + t * d[0], a[1] + t * d[1], a[2] + t * d[2]))


def segment_distance(p1: Vec, q1: Vec, p2: Vec, q2: Vec) -> float:
    """The least distance between two 3-D segments (their clamped closest points)."""
    d1, d2, r = _sub(q1, p1), _sub(q2, p2), _sub(p1, p2)
    a, e, f = _dot(d1, d1), _dot(d2, d2), _dot(d2, r)
    if a < EPS or e < EPS:
        return min(_point_segment(p1, p2, q2), _point_segment(q1, p2, q2), _point_segment(p2, p1, q1))
    c, b = _dot(d1, r), _dot(d1, d2)
    denom = a * e - b * b
    s = max(0.0, min(1.0, (b * f - c * e) / denom)) if denom > EPS else 0.0
    t = (b * s + f) / e
    if t < 0.0:
        t, s = 0.0, max(0.0, min(1.0, -c / a))
    elif t > 1.0:
        t, s = 1.0, max(0.0, min(1.0, (b - c) / a))
    c1 = (p1[0] + d1[0] * s, p1[1] + d1[1] * s, p1[2] + d1[2] * s)
    c2 = (p2[0] + d2[0] * t, p2[1] + d2[1] * t, p2[2] + d2[2] * t)
    return math.dist(c1, c2)


Face = tuple[Vec, list[Vec]]   # (unit normal, corners in boundary order)


def _topology(points: Sequence[Vec]) -> tuple[list[Face], list[tuple[Vec, Vec]]]:
    """A convex solid's faces (seoul_stadium_checks.faces) with their normals, and its edges once each."""
    faces, edges = [], set()
    for idx in sc.faces(points):
        pts = [points[i] for i in idx]
        n = _cross(_sub(pts[1], pts[0]), _sub(pts[2], pts[0]))
        length = math.sqrt(_dot(n, n))
        faces.append(((n[0] / length, n[1] / length, n[2] / length), pts))
        for a, b in zip(idx, idx[1:] + idx[:1]):
            edges.add((min(a, b), max(a, b)))
    return faces, [(points[a], points[b]) for a, b in sorted(edges)]


def _point_face(p: Vec, face: Face) -> float:
    n, pts = face
    d = _dot(n, _sub(p, pts[0]))
    q = (p[0] - d * n[0], p[1] - d * n[1], p[2] - d * n[2])
    sides = [_dot(_cross(_sub(b, a), _sub(q, a)), n) for a, b in zip(pts, pts[1:] + pts[:1])]
    if all(s >= -EPS for s in sides) or all(s <= EPS for s in sides):
        return abs(d)
    return min(_point_segment(p, a, b) for a, b in zip(pts, pts[1:] + pts[:1]))


def convex_distance(a: Solid, b: Solid) -> float:
    """The exact least distance between two convex solids, 0 when they touch or overlap: the closest features of two
    apart convex solids are a corner and a face, or two edges."""
    if penetration(a, b) > 0.0:
        return 0.0
    fa, ea = _topology(a.points)
    fb, eb = _topology(b.points)
    best = min(min(_point_face(p, f) for f in fb) for p in a.points)
    best = min(best, min(min(_point_face(p, f) for f in fa) for p in b.points))
    for p1, q1 in ea:
        for p2, q2 in eb:
            best = min(best, segment_distance(p1, q1, p2, q2))
    return best


# --------------------------------------------------------------------------------------------- the hash
Cell = tuple[int, int, int]


def _cells(box: Box3, pad: float) -> list[Cell]:
    lo = [math.floor((box[k] - pad) / CELL) for k in range(3)]
    hi = [math.floor((box[k + 3] + pad) / CELL) for k in range(3)]
    return [(x, y, z) for x in range(lo[0], hi[0] + 1) for y in range(lo[1], hi[1] + 1)
            for z in range(lo[2], hi[2] + 1)]


def grid(solids: Sequence[Solid]) -> dict[Cell, list[int]]:
    out: dict[Cell, list[int]] = {}
    for i, s in enumerate(solids):
        for c in _cells(s.box, 0.0):
            out.setdefault(c, []).append(i)
    return out


def near(cells: dict[Cell, list[int]], box: Box3, pad: float) -> set[int]:
    out: set[int] = set()
    for c in _cells(box, pad):
        out.update(cells.get(c, ()))
    return out
