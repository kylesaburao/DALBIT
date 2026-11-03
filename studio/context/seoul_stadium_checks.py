"""Cross-module checks for the Seoul 2100 stadium's section (brief 42, s2): the coplanar-overlap search over a
section's part rows, and the house tolerance it uses, read from Kit's source.

Pure Python 3, stdlib plus seoul_stadium_geom (plane clipping) and studio/gates/kit_source.py (Kit's text). The
corners of a part come from the caller (seoul_rows.corners, the builder's own composition), so the check sees each
part exactly where the Luau builder puts it.

API:
- kit_detail(name, text=None) -> float: Kit.Detail.<name>, resolved from Kit's source (kit_source.kit_text()) through
  its chain of `Kit.Detail.X` references to plain numbers joined by * and /; each name must be assigned exactly once.
  Raises ValueError otherwise.
- COPLANAR_TOL: Kit.Detail.COPLANAR_TOL, the house's z-fighting tolerance in studs (two faces facing the same way
  closer than this are one plane). SLIVER_AREA: COPLANAR_TOL squared, the smallest overlap that counts (a square one
  tolerance wide each way, the least overlap the joints gate's both-ways rule counts).
- faces(points) -> list[tuple[int, ...]]: the faces of the convex solid with those corners, as corner-index tuples in
  boundary order (a box's six quads, a wedge's three quads and two triangles).
- coplanar(parts, corners, tol=COPLANAR_TOL, sliver=SLIVER_AREA) -> dict: every pair of box or wedge rows whose
  bounding boxes touch (within tol) and that have two faces with the same outward normal, in one plane within tol,
  overlapping in that plane by more than `sliver` in area. Parts are Parts rows (seoul_rows COLUMNS order); `corners`
  maps a row to its plan-space corner points. Cylinders and balls are skipped (their corners bound them; those boxes'
  faces are not surfaces), as Kit.Joint.coplanar skips them. A spatial hash on the plan (CELL studs) keeps the search
  near linear. Returns {"offenders": [(i, j, area)] with 1-based row indices i < j, each pair once; "checked": parts
  compared; "skipped": cylinder and ball rows left out}.
"""
from __future__ import annotations

import itertools
import math
import os
import re
import sys
from typing import Any, Callable, Optional, Sequence

import seoul_stadium_geom as geom

HERE = os.path.dirname(os.path.abspath(__file__))
GATES = os.path.join(os.path.dirname(HERE), "gates")
if GATES not in sys.path:
    sys.path.append(GATES)
from kit_source import kit_text  # noqa: E402

Vec = tuple[float, float, float]
Row = Sequence[Any]
CornersFn = Callable[[Row], Sequence[Vec]]

KIT_DETAIL_PREFIX = "Kit.Detail."
SHAPE_COLUMN = 0          # a Parts row's first column is its shape (seoul_rows COLUMNS["Parts"])
FACE_SHAPES = ("box", "wedge")  # the shapes whose corners are their own vertices (seoul_rows SHAPE_BOX, SHAPE_WEDGE)
PLANE_EPS = 1e-9          # a corner this close to a candidate face plane (relative to the solid's size) lies on it
CELL = 16.0               # the plan hash's cell, studs: about the drum's bay, so a cell holds a few dozen parts
NORMAL_DOT = 1.0 - 1e-6   # two unit normals with a dot above this face the same way (about 0.08 degrees apart)


def _number_token(token: str) -> Optional[float]:
    try:
        return float(token)
    except ValueError:
        return None


def _assignment(name: str, text: str) -> str:
    """The right-hand side of the one assignment of Kit.Detail.<name> (or of <name> inside Kit.Detail's table)."""
    pattern = re.compile(r"^\s*(?:Kit\.Detail\.)?%s\s*=\s*([^,\n]+?)\s*,?\s*(?:--[^\n]*)?$" % re.escape(name), re.M)
    found = pattern.findall(text)
    if len(found) != 1:
        raise ValueError("seoul_stadium_checks: Kit assigns %s %d times, expected once" % (name, len(found)))
    return found[0]


def kit_detail(name: str, text: Optional[str] = None, _depth: int = 0) -> float:
    """Kit.Detail.<name> as a number, its references resolved (module docstring)."""
    if _depth > 8:
        raise ValueError("seoul_stadium_checks: Kit.Detail.%s refers round in a loop" % name)
    src = kit_text() if text is None else text
    tokens = re.findall(r"Kit\.Detail\.[A-Za-z_][A-Za-z0-9_]*|[0-9.]+|[*/]|\S", _assignment(name, src))
    value: Optional[float] = None
    op = ""
    for token in tokens:
        if token in ("*", "/"):
            if value is None or op != "":
                raise ValueError("seoul_stadium_checks: Kit.Detail.%s has an operator out of place" % name)
            op = token
            continue
        if token.startswith(KIT_DETAIL_PREFIX):
            term: Optional[float] = kit_detail(token[len(KIT_DETAIL_PREFIX):], src, _depth + 1)
        else:
            term = _number_token(token)
        if term is None:
            raise ValueError("seoul_stadium_checks: Kit.Detail.%s holds %r, not a number, reference, * or /"
                             % (name, token))
        if value is None:
            value = term
        elif op == "*":
            value, op = value * term, ""
        elif op == "/":
            value, op = value / term, ""
        else:
            raise ValueError("seoul_stadium_checks: Kit.Detail.%s has two terms with no operator" % name)
    if value is None or op != "":
        raise ValueError("seoul_stadium_checks: Kit.Detail.%s is not a complete expression" % name)
    return value


COPLANAR_TOL = kit_detail("COPLANAR_TOL")
SLIVER_AREA = COPLANAR_TOL * COPLANAR_TOL


# --- vectors -------------------------------------------------------------------------------------------------------
def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a: Vec) -> Vec:
    length = math.sqrt(_dot(a, a))
    return (a[0] / length, a[1] / length, a[2] / length)


def _centroid(points: Sequence[Vec]) -> Vec:
    n = len(points)
    return (sum(p[0] for p in points) / n, sum(p[1] for p in points) / n, sum(p[2] for p in points) / n)


def _basis(n: Vec) -> tuple[Vec, Vec]:
    """Two unit vectors spanning the plane normal to n."""
    helper: Vec = (1.0, 0.0, 0.0) if abs(n[0]) < 0.9 else (0.0, 1.0, 0.0)
    u = _unit(_cross(n, helper))
    return u, _cross(n, u)


# --- faces ---------------------------------------------------------------------------------------------------------
def _ordered(points: Sequence[Vec], idx: Sequence[int], n: Vec) -> tuple[int, ...]:
    """The face's corner indices in boundary order (by angle round its centre in its plane)."""
    c = _centroid([points[i] for i in idx])
    u, v = _basis(n)

    def angle(i: int) -> float:
        d = _sub(points[i], c)
        return math.atan2(_dot(d, v), _dot(d, u))

    return tuple(sorted(idx, key=angle))


def faces(points: Sequence[Vec]) -> list[tuple[int, ...]]:
    """The faces of the convex solid with these corners (module docstring)."""
    size = max(math.dist(a, b) for a, b in itertools.combinations(points, 2))
    eps = PLANE_EPS * size
    seen: set[frozenset[int]] = set()
    out: list[tuple[int, ...]] = []
    for i, j, k in itertools.combinations(range(len(points)), 3):
        raw = _cross(_sub(points[j], points[i]), _sub(points[k], points[i]))
        if math.sqrt(_dot(raw, raw)) <= eps * size:
            continue
        n = _unit(raw)
        dist = [_dot(n, _sub(p, points[i])) for p in points]
        if min(dist) < -eps and max(dist) > eps:
            continue
        on = frozenset(m for m, d in enumerate(dist) if abs(d) <= eps)
        if on not in seen:
            seen.add(on)
            out.append(_ordered(points, sorted(on), n))
    return out


Face = tuple[Vec, float, list[Vec]]  # (outward unit normal, plane offset n . p, corners in boundary order)


def _part_faces(points: Sequence[Vec], topology: list[tuple[int, ...]]) -> list[Face]:
    centre = _centroid(points)
    out: list[Face] = []
    for idx in topology:
        a, b, c = points[idx[0]], points[idx[1]], points[idx[2]]
        n = _unit(_cross(_sub(b, a), _sub(c, a)))
        if _dot(n, _sub(a, centre)) < 0:
            n = (-n[0], -n[1], -n[2])
        out.append((n, _dot(n, a), [points[i] for i in idx]))
    return out


def _overlap(fa: Face, fb: Face, tol: float) -> float:
    """The area two faces share when they face the same way in one plane within tol; 0 otherwise."""
    na, da, pa = fa
    nb, _, pb = fb
    if _dot(na, nb) < NORMAL_DOT:
        return 0.0
    if any(abs(_dot(na, p) - da) > tol for p in pb):
        return 0.0
    u, v = _basis(na)
    sa = [(_dot(p, u), _dot(p, v)) for p in pa]
    sb = [(_dot(p, u), _dot(p, v)) for p in pb]
    shared = geom.clip_convex(sa, sb)
    if len(shared) < geom.MIN_POLYGON_SIDES:
        return 0.0
    return geom.polygon_area(shared)


# --- the search ----------------------------------------------------------------------------------------------------
Box3 = tuple[float, float, float, float, float, float]


def _box3(points: Sequence[Vec]) -> Box3:
    return (min(p[0] for p in points), min(p[1] for p in points), min(p[2] for p in points),
            max(p[0] for p in points), max(p[1] for p in points), max(p[2] for p in points))


def _touch(a: Box3, b: Box3, tol: float) -> bool:
    return all(a[k] <= b[k + 3] + tol and b[k] <= a[k + 3] + tol for k in range(3))


def _cells(box: Box3, tol: float) -> list[tuple[int, int]]:
    x0, x1 = math.floor((box[0] - tol) / CELL), math.floor((box[3] + tol) / CELL)
    y0, y1 = math.floor((box[1] - tol) / CELL), math.floor((box[4] + tol) / CELL)
    return [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]


def _pair_overlap(fa: list[Face], fb: list[Face], tol: float, sliver: float) -> float:
    for f in fa:
        for g in fb:
            area = _overlap(f, g, tol)
            if area > sliver:
                return area
    return 0.0


def coplanar(parts: Sequence[Row], corners: CornersFn, tol: float = COPLANAR_TOL,
             sliver: float = SLIVER_AREA) -> dict[str, Any]:
    """Coplanar overlaps among the rows (module docstring)."""
    topology: dict[tuple[str, int], list[tuple[int, ...]]] = {}
    boxes: dict[int, Box3] = {}
    part_faces: dict[int, list[Face]] = {}
    grid: dict[tuple[int, int], list[int]] = {}
    skipped = 0
    for index, row in enumerate(parts, start=1):
        shape = row[SHAPE_COLUMN]
        if shape not in FACE_SHAPES:
            skipped += 1
            continue
        points = list(corners(row))
        key = (shape, len(points))
        if key not in topology:
            topology[key] = faces(points)
        part_faces[index] = _part_faces(points, topology[key])
        boxes[index] = _box3(points)
        for cell in _cells(boxes[index], tol):
            grid.setdefault(cell, []).append(index)
    offenders: list[tuple[int, int, float]] = []
    seen: set[tuple[int, int]] = set()
    for members in grid.values():
        for i, j in itertools.combinations(members, 2):
            if (i, j) in seen or not _touch(boxes[i], boxes[j], tol):
                continue
            seen.add((i, j))
            area = _pair_overlap(part_faces[i], part_faces[j], tol, sliver)
            if area > sliver:
                offenders.append((i, j, area))
    offenders.sort()
    return {"offenders": offenders, "checked": len(part_faces), "skipped": skipped}
