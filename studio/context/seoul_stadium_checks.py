"""Cross-module checks for the Seoul 2100 stadium's section (brief 42, s2): the coplanar-overlap search over a
section's part rows, and the house tolerance it uses, read from Kit's source.

Pure Python 3, stdlib plus seoul_stadium_geom (plane clipping) and studio/gates/kit_source.py (Kit's text). The
corners of a part come from the caller (seoul_rows.corners, the builder's own composition), so the check sees each
part exactly where the Luau builder puts it.

API:
- kit_number(table, name, text=None) -> float: Kit.<table>.<name>, resolved from Kit's source (kit_source.kit_text())
  through its chain of references to plain numbers joined by * and /. An entry is assigned in one of three forms:
  `Kit.<table>.NAME = ...` anywhere; `NAME = ...` inside the `Kit.<table> = {` constructor (to its closing `}` at the
  line start); or `<alias>.NAME = ...` where a `local <alias> = Kit.<table>` is in scope (from its line to the end of
  its block, the first later line indented less than it, or to the end of the text at the top level: a `do ... end`
  block's `local d = Kit.Detail`, the file's `local LH = Kit.LiftHall`). A reference is `Kit.<T>.X`, or `<alias>.X` for
  an alias in scope at the assignment. Each name must be assigned exactly once in its table. Raises ValueError
  otherwise.
- kit_detail(name, text=None) -> float: kit_number(DETAIL, name, text), Kit.Detail.<name>.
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
- PENETRATION_TOL: COPLANAR_TOL, the deepest two solids may overlap and still count as touching.
- solids(parts, corners, tol=PENETRATION_TOL) -> dict: every pair of box or wedge rows whose volumes overlap by more
  than `tol`. Each part is the convex solid of its corners; a pair whose bounding boxes overlap by more than `tol` on
  every plan axis is tested by the separating axis theorem over both parts' face normals and the cross products of
  their edge directions: a pair is fine when some axis separates them or overlaps them by at most `tol`, and otherwise
  its depth is the least overlap over those axes (the distance that would part them). Cylinders and balls are skipped
  and counted, as coplanar skips them, over the same CELL plan hash. Returns {"offenders": [(i, j, depth)] with
  1-based row indices i < j, each pair once, sorted; "checked": parts compared; "skipped": cylinder and ball rows}.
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

KIT = "Kit"
DETAIL = "Detail"         # Kit.Detail, the house's detail sizes
MAX_DEPTH = 8             # references followed per value before it counts as a loop
SHAPE_COLUMN = 0          # a Parts row's first column is its shape (seoul_rows COLUMNS["Parts"])
FACE_SHAPES = ("box", "wedge")  # the shapes whose corners are their own vertices (seoul_rows SHAPE_BOX, SHAPE_WEDGE)
PLANE_EPS = 1e-9          # a corner this close to a candidate face plane (relative to the solid's size) lies on it
CELL = 16.0               # the plan hash's cell, studs: about the drum's bay, so a cell holds a few dozen parts
NORMAL_DOT = 1.0 - 1e-6   # two unit normals with a dot above this face the same way (about 0.08 degrees apart)

_IDENT = r"[A-Za-z_][A-Za-z0-9_]*"
_ALIAS = re.compile(r"^([ \t]*)local\s+(%s)\s*=\s*%s\.(%s)\s*(?:--[^\n]*)?$" % (_IDENT, KIT, _IDENT), re.M)
_RHS = r"\s*=\s*([^,\n]+?)\s*,?\s*(?:--[^\n]*)?$"
_TOKEN = re.compile(r"%s(?:\.%s)+|[0-9.]+|[*/]|\S" % (_IDENT, _IDENT))

Scope = tuple[str, str, int, int]   # (alias, table, start, end): a local alias of Kit.<table> and its span in the text


def _number_token(token: str) -> Optional[float]:
    try:
        return float(token)
    except ValueError:
        return None


def _block_end(text: str, start: int, indent: str) -> int:
    """The offset where a local declared at `start` with this indentation goes out of scope: the first later line
    (not blank) indented less than it, or the end of the text for a top-level local."""
    if indent == "":
        return len(text)
    pos = text.find("\n", start)
    while pos != -1:
        line_end = text.find("\n", pos + 1)
        line = text[pos + 1:] if line_end == -1 else text[pos + 1:line_end]
        if line.strip() != "" and not line.startswith(indent):
            return pos + 1
        pos = line_end
    return len(text)


def _scopes(text: str) -> list[Scope]:
    """Every `local <alias> = Kit.<table>` and the span it is in scope over."""
    return [(m.group(2), m.group(3), m.end(), _block_end(text, m.end(), m.group(1))) for m in _ALIAS.finditer(text)]


def _constructor(table: str, text: str) -> Optional[tuple[int, int]]:
    """The span of `Kit.<table> = {` to its closing `}` at a line start, or None when Kit has no such constructor."""
    m = re.search(r"^%s\.%s\s*=\s*\{" % (KIT, re.escape(table)), text, re.M)
    if m is None:
        return None
    close = re.compile(r"^\}", re.M).search(text, m.end())
    return m.end(), len(text) if close is None else close.start()


def _assignment(table: str, name: str, text: str, scopes: list[Scope]) -> tuple[str, int]:
    """The right-hand side of the one assignment of Kit.<table>.<name> and its offset in the text (module
    docstring's three forms)."""
    key = re.escape(name)
    found = [(m.group(1), m.start()) for m in re.finditer(
        r"^\s*%s\.%s\.%s%s" % (KIT, re.escape(table), key, _RHS), text, re.M)]
    span = _constructor(table, text)
    if span is not None:
        bare = re.compile(r"^\s*%s%s" % (key, _RHS), re.M)
        found += [(m.group(1), m.start()) for m in bare.finditer(text, span[0], span[1])]
    for alias, _, start, end in (sc for sc in scopes if sc[1] == table):
        local = re.compile(r"^\s*%s\.%s%s" % (re.escape(alias), key, _RHS), re.M)
        found += [(m.group(1), m.start()) for m in local.finditer(text, start, end)]
    if len(found) != 1:
        raise ValueError("seoul_stadium_checks: Kit assigns %s.%s %d times, expected once" % (table, name, len(found)))
    return found[0]


def _reference(token: str, aliases: dict[str, str]) -> Optional[tuple[str, str]]:
    """(table, name) for a `Kit.<T>.X` token or an in-scope `<alias>.X` token; None for anything else."""
    pieces = token.split(".")
    if len(pieces) == 3 and pieces[0] == KIT:
        return pieces[1], pieces[2]
    if len(pieces) == 2 and pieces[0] in aliases:
        return aliases[pieces[0]], pieces[1]
    return None


def kit_number(table: str, name: str, text: Optional[str] = None, _depth: int = 0) -> float:
    """Kit.<table>.<name> as a number, its references resolved (module docstring)."""
    label = "%s.%s" % (table, name)
    if _depth > MAX_DEPTH:
        raise ValueError("seoul_stadium_checks: Kit.%s refers round in a loop" % label)
    src = kit_text() if text is None else text
    scopes = _scopes(src)
    rhs, at = _assignment(table, name, src, scopes)
    aliases = {alias: tbl for alias, tbl, start, end in scopes if start <= at < end}
    value: Optional[float] = None
    op = ""
    for token in _TOKEN.findall(rhs):
        if token in ("*", "/"):
            if value is None or op != "":
                raise ValueError("seoul_stadium_checks: Kit.%s has an operator out of place" % label)
            op = token
            continue
        ref = _reference(token, aliases)
        term = _number_token(token) if ref is None else kit_number(ref[0], ref[1], src, _depth + 1)
        if term is None:
            raise ValueError("seoul_stadium_checks: Kit.%s holds %r, not a number, reference, * or /" % (label, token))
        if value is None:
            value = term
        elif op == "*":
            value, op = value * term, ""
        elif op == "/":
            value, op = value / term, ""
        else:
            raise ValueError("seoul_stadium_checks: Kit.%s has two terms with no operator" % label)
    if value is None or op != "":
        raise ValueError("seoul_stadium_checks: Kit.%s is not a complete expression" % label)
    return value


def kit_detail(name: str, text: Optional[str] = None) -> float:
    """Kit.Detail.<name> as a number (kit_number)."""
    return kit_number(DETAIL, name, text)


COPLANAR_TOL = kit_detail("COPLANAR_TOL")
SLIVER_AREA = COPLANAR_TOL * COPLANAR_TOL
PENETRATION_TOL = COPLANAR_TOL
AXIS_EPS = 1e-9           # a cross product of two unit edge directions shorter than this: the edges are parallel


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


Solid = tuple[list[Vec], list[tuple[int, ...]]]  # (plan corners, the faces' corner indices in boundary order)


def _solids(parts: Sequence[Row], corners: CornersFn) -> tuple[dict[int, Solid], int]:
    """The box and wedge rows as {1-based row index: (corners, faces)} (one faces() per shape), and the rows skipped."""
    topology: dict[tuple[str, int], list[tuple[int, ...]]] = {}
    out: dict[int, Solid] = {}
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
        out[index] = (points, topology[key])
    return out, skipped


def _pairs(boxes: dict[int, Box3], pad: float) -> list[tuple[int, int]]:
    """Each pair i < j of boxes that touch within `pad` (overlap by more than -pad when pad is negative), once, through
    the CELL plan hash."""
    grid: dict[tuple[int, int], list[int]] = {}
    for index in sorted(boxes):
        for cell in _cells(boxes[index], max(pad, 0.0)):
            grid.setdefault(cell, []).append(index)
    out: list[tuple[int, int]] = []
    seen: set[tuple[int, int]] = set()
    for members in grid.values():
        for i, j in itertools.combinations(members, 2):
            if (i, j) in seen or not _touch(boxes[i], boxes[j], pad):
                continue
            seen.add((i, j))
            out.append((i, j))
    return out


def coplanar(parts: Sequence[Row], corners: CornersFn, tol: float = COPLANAR_TOL,
             sliver: float = SLIVER_AREA) -> dict[str, Any]:
    """Coplanar overlaps among the rows (module docstring)."""
    solids_, skipped = _solids(parts, corners)
    part_faces = {i: _part_faces(points, topo) for i, (points, topo) in solids_.items()}
    boxes = {i: _box3(points) for i, (points, _) in solids_.items()}
    offenders: list[tuple[int, int, float]] = []
    for i, j in _pairs(boxes, tol):
        area = _pair_overlap(part_faces[i], part_faces[j], tol, sliver)
        if area > sliver:
            offenders.append((i, j, area))
    offenders.sort()
    return {"offenders": offenders, "checked": len(part_faces), "skipped": skipped}


# --- interpenetration ----------------------------------------------------------------------------------------------
Axes = tuple[list[Vec], list[Vec]]  # (unique face normals, unique edge directions), unit vectors up to sign


def _add_axis(out: list[Vec], d: Vec) -> None:
    if all(abs(_dot(d, a)) < NORMAL_DOT for a in out):
        out.append(d)


def _axes(points: list[Vec], topology: list[tuple[int, ...]]) -> Axes:
    normals: list[Vec] = []
    for n, _, _ in _part_faces(points, topology):
        _add_axis(normals, n)
    edges: list[Vec] = []
    for idx in topology:
        for a, b in zip(idx, idx[1:] + idx[:1]):
            _add_axis(edges, _unit(_sub(points[b], points[a])))
    return normals, edges


def _span(points: list[Vec], axis: Vec) -> tuple[float, float]:
    d = [_dot(axis, p) for p in points]
    return min(d), max(d)


def _depth(pa: list[Vec], xa: Axes, pb: list[Vec], xb: Axes, tol: float) -> float:
    """The least overlap of two convex solids over the separating axes, or 0 when some axis overlaps them by at most
    tol (they are apart or only touch)."""
    axes = xa[0] + xb[0]
    for ea in xa[1]:
        for eb in xb[1]:
            c = _cross(ea, eb)
            if math.sqrt(_dot(c, c)) > AXIS_EPS:
                axes.append(_unit(c))
    least = math.inf
    for axis in axes:
        a0, a1 = _span(pa, axis)
        b0, b1 = _span(pb, axis)
        overlap = min(a1, b1) - max(a0, b0)
        if overlap <= tol:
            return 0.0
        least = min(least, overlap)
    return least


def solids(parts: Sequence[Row], corners: CornersFn, tol: float = PENETRATION_TOL) -> dict[str, Any]:
    """Pairs of parts whose volumes overlap by more than tol (module docstring)."""
    found, skipped = _solids(parts, corners)
    axes = {i: _axes(points, topo) for i, (points, topo) in found.items()}
    boxes = {i: _box3(points) for i, (points, _) in found.items()}
    offenders: list[tuple[int, int, float]] = []
    for i, j in _pairs(boxes, -tol):
        depth = _depth(found[i][0], axes[i], found[j][0], axes[j], tol)
        if depth > tol:
            offenders.append((i, j, depth))
    offenders.sort()
    return {"offenders": offenders, "checked": len(found), "skipped": skipped}
