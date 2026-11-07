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
  faces are not surfaces), as Kit.Joint.coplanar skips them. A negative sliver raises ValueError. A spatial hash on the plan (CELL studs) keeps the search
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
- PairSweep(corners, deep_tol=PENETRATION_TOL, flat_tol=COPLANAR_TOL, sliver=SLIVER_AREA): solids and coplanar over rows
  that change a few at a time. offenders(rows) takes {key: row} and returns (solids' offenders, coplanar's offenders),
  each [(i, j, value)] with keys i < j, sorted: what those two would return for the rows in key order, with keys for row
  positions. Only pairs with a row whose contents differ from the last call's are tested again (PairSweep's docstring).
- intrusions(volumes, parts, corners, tol=PENETRATION_TOL) -> list[(volume, row, depth)]: every box or wedge row whose
  solid overlaps one of the convex volumes (each given by its corner points, a box's eight) by more than `tol`, by the
  same separating axis test as solids: volume a 0-based index into volumes, row 1-based, sorted. Cylinders and balls
  are left out, as solids leaves them out.
- walk_round(head, blockers) -> WalkResult: the walkability round one stair or lift head (WalkHead: its openings and
  its guard outline as convex plan pieces, the walkway minimum, the step-off lane, the floor's top, the flush height
  and the walking height, plan studs). Blockers are every part row standing at walking height (its top more than
  `flush` over the floor, its foot under the walking height), the head's own section's and any other section's alike,
  and every other opening in the floor, less the head's own parts (rows of its own section, OWN_SECTION, with their
  footprints inside its outline and over none of its openings; another section's row is the head's own only when
  the head's peer_inside is set and its footprint lies inside the outline, as s5's lift head on the deck's lift
  footprint). (1) clearance: the least distance from the outline to a blocker's footprint, at least the walkway
  minimum, and no blocker in the step-off lane, the lane clipped to outside the outline (lane_pieces(head): convex
  pieces); (2) ring: samples RING_STEP apart on the closed ring the walkway minimum out from the
  outline, none on a blocker's footprint. ok when both hold. The result names the nearest blocker and those in the
  lane as Blockers (their owner and row).
- blockers(parts, corners, owner=OWN_SECTION) -> list[Blocker]: each row's plan footprint (the hull of its corners)
  and z range, tagged with the section whose rows they index (OWN_SECTION: the head's own); opening(poly) -> Blocker:
  an opening, blocking at every height. hull(points), point_distance(poly, p) and polygon_distance(a, b): the convex
  helpers it uses; ring(pieces, d): the ring's samples.
"""
from __future__ import annotations

import itertools
import math
import os
import re
import struct
import sys
from typing import Any, Callable, Iterable, Iterator, NamedTuple, Optional, Sequence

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
SOLID_MEMO = 100000       # entries each solid memo (faces, _part_faces, _axes) holds before it starts afresh: past the
                          # 73,622 the Seoul plan's largest process holds (the parent's before its fork, plus one job's)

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


def _bits(points: Sequence[Sequence[float]]) -> bytes:
    """The corners' exact bits (signed zeros apart): the key of the solid memos (SOLID_MEMO)."""
    flat = [float(c) for p in points for c in p]
    return struct.pack("%dd" % len(flat), *flat)


def _memo(table: dict[Any, Any], key: Any, build: Callable[[], Any]) -> Any:
    if key not in table:
        if len(table) >= SOLID_MEMO:
            table.clear()
        table[key] = build()
    return table[key]


_FACES: dict[bytes, tuple[tuple[int, ...], ...]] = {}   # faces(): by the corners' bits
_PART_FACES: dict[tuple[bytes, Any], tuple[Any, ...]] = {}   # _part_faces(): by the corners' bits and the topology
_AXES: dict[tuple[bytes, Any], Any] = {}   # _axes(): by the corners' bits and the topology


def faces(points: Sequence[Vec]) -> list[tuple[int, ...]]:
    """The faces of the convex solid with these corners (module docstring), worked out once per corner set."""
    return list(_memo(_FACES, _bits(points), lambda: tuple(_faces(points))))


def _faces(points: Sequence[Vec]) -> list[tuple[int, ...]]:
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
# Two unit normals with a dot of at least NORMAL_DOT lie within sqrt(2 * (1 - NORMAL_DOT)) of each other, and so do their
# projections on any unit axis. A cell twice that wide keeps such a pair's keys (_normal_key) at most one cell apart,
# rounding included. Any unit axis is exact; an oblique one keeps a box's six normals in different cells.
NORMAL_KEY_AXIS = _unit((0.57, 0.69, 0.45))
NORMAL_KEY_CELL = 2.0 * math.sqrt(2.0 * (1.0 - NORMAL_DOT))
NORMAL_KEY_FLOOR = 2      # added to a key so a neighbour's cell (key - 1) is never a negative bit, projection -1 included
NEIGHBOUR_CELLS = 7       # the bits of three cells side by side: a key's own and its two neighbours


def _part_faces(points: Sequence[Vec], topology: list[tuple[int, ...]]) -> list[Face]:
    key = (_bits(points), tuple(topology))
    return [(n, d, list(corners)) for n, d, corners in _memo(_PART_FACES, key, lambda: tuple(
        (n, d, tuple(corners)) for n, d, corners in _build_part_faces(points, topology)))]


def _build_part_faces(points: Sequence[Vec], topology: list[tuple[int, ...]]) -> list[Face]:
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


def _normal_key(n: Vec) -> int:
    return math.floor((_dot(n, NORMAL_KEY_AXIS) + 1.0) / NORMAL_KEY_CELL) + NORMAL_KEY_FLOOR


class FaceIndex(NamedTuple):
    """A part's faces with each normal's key, and its keys as bit masks, so a pair of parts tests them in one AND."""
    faces: list[Face]
    keys: list[int]
    own: int      # a bit per key
    reach: int    # a bit per key and per neighbour of a key


def _face_index(faces_: list[Face]) -> FaceIndex:
    keys = [_normal_key(f[0]) for f in faces_]
    own = reach = 0
    for key in keys:
        own |= 1 << key
        reach |= NEIGHBOUR_CELLS << (key - 1)
    return FaceIndex(faces_, keys, own, reach)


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


def _require_sliver(sliver: float) -> None:
    """_pair_overlap skips faces whose area is 0, which a negative sliver would count as a hit: no such sliver is taken."""
    if sliver < 0.0:
        raise ValueError("seoul_stadium_checks: sliver %r is negative; an overlap area has to exceed at least 0" % sliver)


def _pair_overlap(fa: FaceIndex, fb: FaceIndex, tol: float, sliver: float) -> float:
    """The area of the first faces, in fa's then fb's order, overlapping by more than sliver (never negative,
    _require_sliver); 0 when none do. Faces whose keys are over a cell apart don't face the same way, so _overlap would
    give them 0 and they can't be that first hit."""
    if fa.reach & fb.own == 0:
        return 0.0
    for f, key in zip(fa.faces, fa.keys):
        for g, other in zip(fb.faces, fb.keys):
            if -1 <= key - other <= 1:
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
    the CELL plan hash, each cell swept along x. The sweep's stop is exact: a cell's boxes run by rising x0, so once one
    starts past a's reach (a[3] + pad, the test _touch makes) so do the rest. No box's x is NaN or infinite here, since
    _cells has floored it. Callers sort what they make of the pairs, so the pairs' order is free."""
    grid: dict[tuple[int, int], list[int]] = {}
    for index in boxes:
        for cell in _cells(boxes[index], max(pad, 0.0)):
            grid.setdefault(cell, []).append(index)
    out: list[tuple[int, int]] = []
    seen: set[tuple[int, int]] = set()
    for members in grid.values():
        members.sort(key=lambda m: boxes[m][0])
        count = len(members)
        for at, i in enumerate(members):
            a = boxes[i]
            reach = a[3] + pad
            for later in range(at + 1, count):
                j = members[later]
                b = boxes[j]
                if not b[0] <= reach:
                    break
                # _touch's other five comparisons, in line: this runs for millions of pairs
                if not (a[0] <= b[3] + pad and a[1] <= b[4] + pad and b[1] <= a[4] + pad and a[2] <= b[5] + pad
                        and b[2] <= a[5] + pad):
                    continue
                pair = (i, j) if i < j else (j, i)
                if pair not in seen:
                    seen.add(pair)
                    out.append(pair)
    return out


def coplanar(parts: Sequence[Row], corners: CornersFn, tol: float = COPLANAR_TOL,
             sliver: float = SLIVER_AREA) -> dict[str, Any]:
    """Coplanar overlaps among the rows (module docstring)."""
    _require_sliver(sliver)
    solids_, skipped = _solids(parts, corners)
    boxes = {i: _box3(points) for i, (points, _) in solids_.items()}
    pairs = _pairs(boxes, tol)
    index = {i: _face_index(_part_faces(*solids_[i])) for i in {k for pair in pairs for k in pair}}
    offenders: list[tuple[int, int, float]] = []
    for i, j in pairs:
        area = _pair_overlap(index[i], index[j], tol, sliver)
        if area > sliver:
            offenders.append((i, j, area))
    offenders.sort()
    return {"offenders": offenders, "checked": len(solids_), "skipped": skipped}


# --- interpenetration ----------------------------------------------------------------------------------------------
Span = tuple[float, float]
# (unique face normals, unique edge directions, the solid's own span along each of those normals), unit vectors up to sign
Axes = tuple[list[Vec], list[Vec], list[Span]]


def _add_axis(out: list[Vec], d: Vec) -> None:
    if all(abs(_dot(d, a)) < NORMAL_DOT for a in out):
        out.append(d)


def _axes(points: list[Vec], topology: list[tuple[int, ...]]) -> Axes:
    held = _memo(_AXES, (_bits(points), tuple(topology)), lambda: tuple(tuple(x) for x in _build_axes(points, topology)))
    return list(held[0]), list(held[1]), list(held[2])


def _build_axes(points: list[Vec], topology: list[tuple[int, ...]]) -> Axes:
    normals: list[Vec] = []
    for n, _, _ in _part_faces(points, topology):
        _add_axis(normals, n)
    edges: list[Vec] = []
    for idx in topology:
        for a, b in zip(idx, idx[1:] + idx[:1]):
            _add_axis(edges, _unit(_sub(points[b], points[a])))
    return normals, edges, [_span(points, n) for n in normals]


def _span(points: list[Vec], axis: Vec) -> Span:
    d = [_dot(axis, p) for p in points]
    return min(d), max(d)


def _axis_spans(pa: list[Vec], xa: Axes, pb: list[Vec], xb: Axes) -> Iterator[tuple[float, float, float, float]]:
    """Both solids' spans (a0, a1, b0, b1) along each separating axis in turn: a's face normals, b's, then the cross
    products of their edge directions. Lazy, so the axes after a separating one are never built."""
    for axis, own in zip(xa[0], xa[2]):
        yield (*own, *_span(pb, axis))
    for axis, own in zip(xb[0], xb[2]):
        yield (*_span(pa, axis), *own)
    for ea in xa[1]:
        for eb in xb[1]:
            c = _cross(ea, eb)
            if math.sqrt(_dot(c, c)) > AXIS_EPS:
                axis = _unit(c)
                yield (*_span(pa, axis), *_span(pb, axis))


def _depth(pa: list[Vec], xa: Axes, pb: list[Vec], xb: Axes, tol: float) -> float:
    """The least overlap of two convex solids over the separating axes, or 0 when some axis overlaps them by at most
    tol (they are apart or only touch). One such axis fixes the answer at 0 whatever the others hold, so stopping there
    is exact; the least overlap is only returned once every axis has counted toward it."""
    least = math.inf
    for a0, a1, b0, b1 in _axis_spans(pa, xa, pb, xb):
        overlap = min(a1, b1) - max(a0, b0)
        if overlap <= tol:
            return 0.0
        least = min(least, overlap)
    return least


def solids(parts: Sequence[Row], corners: CornersFn, tol: float = PENETRATION_TOL) -> dict[str, Any]:
    """Pairs of parts whose volumes overlap by more than tol (module docstring)."""
    found, skipped = _solids(parts, corners)
    boxes = {i: _box3(points) for i, (points, _) in found.items()}
    pairs = _pairs(boxes, -tol)
    axes = {i: _axes(*found[i]) for i in {k for pair in pairs for k in pair}}
    offenders: list[tuple[int, int, float]] = []
    for i, j in pairs:
        depth = _depth(found[i][0], axes[i], found[j][0], axes[j], tol)
        if depth > tol:
            offenders.append((i, j, depth))
    offenders.sort()
    return {"offenders": offenders, "checked": len(found), "skipped": skipped}


def _changed_pairs(grid: dict[tuple[int, int], set[int]], boxes: dict[int, Box3], changed: Iterable[int], pad: float
                   ) -> set[tuple[int, int]]:
    """Each pair i < j with a changed member whose boxes touch within pad, through its plan hash."""
    cell_pad = max(pad, 0.0)
    out: set[tuple[int, int]] = set()
    for k in changed:
        for cell in _cells(boxes[k], cell_pad):
            for m in grid[cell]:
                if m != k and (min(k, m), max(k, m)) not in out and _touch(boxes[k], boxes[m], pad):
                    out.add((min(k, m), max(k, m)))
    return out


class PairSweep:
    """The module docstring's API. A pair's result depends on its two rows and on the topology the rows' shapes take from
    their first row in key order (_solids), so while the topologies hold, an unchanged pair's result stands; when one
    differs, every pair is tested again. A row counts as unchanged only when its repr matches the one held: that compares
    contents, so a row edited in place is tested again, and a repr round-trips each float's bits, signed zeros included,
    which == would not tell apart."""

    def __init__(self, corners: CornersFn, deep_tol: float = PENETRATION_TOL, flat_tol: float = COPLANAR_TOL,
                 sliver: float = SLIVER_AREA) -> None:
        _require_sliver(sliver)
        self._corners, self._deep_tol, self._flat_tol, self._sliver = corners, deep_tol, flat_tol, sliver
        self._rows: dict[int, Row] = {}
        self._held: dict[int, str] = {}             # each row's repr at the last call
        self._points: dict[int, list[Vec]] = {}     # the box and wedge rows' corners
        self._boxes: dict[int, Box3] = {}
        self._topology: dict[tuple[str, int], list[tuple[int, ...]]] = {}
        self._deep_grid: dict[tuple[int, int], set[int]] = {}
        self._flat_grid: dict[tuple[int, int], set[int]] = {}
        self._grids = ((self._deep_grid, max(-deep_tol, 0.0)), (self._flat_grid, max(flat_tol, 0.0)))
        self._axes: dict[int, Axes] = {}
        self._index: dict[int, FaceIndex] = {}
        self._deep: dict[tuple[int, int], float] = {}
        self._flat: dict[tuple[int, int], float] = {}

    def _remove(self, k: int) -> None:
        self._rows.pop(k, None)
        self._held.pop(k, None)
        box = self._boxes.pop(k, None)
        if box is None:
            return
        del self._points[k]
        self._axes.pop(k, None)
        self._index.pop(k, None)
        for grid, pad in self._grids:
            for cell in _cells(box, pad):
                grid[cell].discard(k)

    def _add(self, k: int, row: Row) -> None:
        self._rows[k] = row
        self._held[k] = repr(row)
        if row[SHAPE_COLUMN] not in FACE_SHAPES:
            return
        self._points[k] = list(self._corners(row))
        box = self._boxes[k] = _box3(self._points[k])
        for grid, pad in self._grids:
            for cell in _cells(box, pad):
                grid.setdefault(cell, set()).add(k)

    def _shape_key(self, k: int) -> tuple[str, int]:
        return self._rows[k][SHAPE_COLUMN], len(self._points[k])

    def _first_topologies(self, keys: list[int]) -> dict[tuple[str, int], list[tuple[int, ...]]]:
        out: dict[tuple[str, int], list[tuple[int, ...]]] = {}
        for k in keys:
            if k in self._points:
                key = self._shape_key(k)
                if key not in out:
                    out[key] = faces(self._points[k])
        return out

    def _test_deep(self, i: int, j: int) -> None:
        for k in (i, j):
            if k not in self._axes:
                self._axes[k] = _axes(self._points[k], self._topology[self._shape_key(k)])
        depth = _depth(self._points[i], self._axes[i], self._points[j], self._axes[j], self._deep_tol)
        if depth > self._deep_tol:
            self._deep[(i, j)] = depth

    def _test_flat(self, i: int, j: int) -> None:
        for k in (i, j):
            if k not in self._index:
                self._index[k] = _face_index(_part_faces(self._points[k], self._topology[self._shape_key(k)]))
        area = _pair_overlap(self._index[i], self._index[j], self._flat_tol, self._sliver)
        if area > self._sliver:
            self._flat[(i, j)] = area

    def offenders(self, rows: dict[int, Row]) -> tuple[list[tuple[int, int, float]], list[tuple[int, int, float]]]:
        gone = [k for k in self._rows if k not in rows]
        changed = [k for k, row in rows.items() if self._held.get(k) != repr(row)]
        for k in gone + changed:
            self._remove(k)
        for k in changed:
            self._add(k, rows[k])
        topology = self._first_topologies(sorted(rows))
        if topology != self._topology:
            self._topology = topology
            self._axes, self._index, self._deep, self._flat = {}, {}, {}, {}
            changed = list(self._points)
        else:
            touched = set(gone + changed)
            self._deep = {p: v for p, v in self._deep.items() if p[0] not in touched and p[1] not in touched}
            self._flat = {p: v for p, v in self._flat.items() if p[0] not in touched and p[1] not in touched}
            changed = [k for k in changed if k in self._points]
        for i, j in _changed_pairs(self._deep_grid, self._boxes, changed, -self._deep_tol):
            self._test_deep(i, j)
        for i, j in _changed_pairs(self._flat_grid, self._boxes, changed, self._flat_tol):
            self._test_flat(i, j)
        return ([(i, j, v) for (i, j), v in sorted(self._deep.items())],
                [(i, j, v) for (i, j), v in sorted(self._flat.items())])


def intrusions(volumes: Sequence[Sequence[Vec]], parts: Sequence[Row], corners: CornersFn,
               tol: float = PENETRATION_TOL) -> list[tuple[int, int, float]]:
    """The rows whose solids overlap one of the volumes by more than tol (module docstring)."""
    found, _ = _solids(parts, corners)
    boxes = {i: _box3(points) for i, (points, _) in found.items()}
    grid: dict[tuple[int, int], list[int]] = {}
    for index in sorted(boxes):
        for cell in _cells(boxes[index], 0.0):
            grid.setdefault(cell, []).append(index)
    axes: dict[int, Axes] = {}
    out: list[tuple[int, int, float]] = []
    for v, volume in enumerate(volumes):
        points = list(volume)
        box, own = _box3(points), _axes(points, faces(points))
        for i in sorted({i for cell in _cells(box, 0.0) for i in grid.get(cell, [])}):
            if not _touch(box, boxes[i], -tol):
                continue
            if i not in axes:
                axes[i] = _axes(found[i][0], found[i][1])
            depth = _depth(points, own, found[i][0], axes[i], tol)
            if depth > tol:
                out.append((v, i, depth))
    out.sort()
    return out


# --- walkability round the stair and lift heads ----------------------------------------------------------------------
Point = geom.Point
Polygon = list[Point]
RING_STEP = 0.25          # studs between the ring's samples: finer than any standing member's face in the section
OWN_TOL = COPLANAR_TOL    # a footprint this far past a head's guard outline still lies inside it (its own parts)
OWN_SECTION = ""          # a Blocker's owner when its row indexes the head's own section's Parts


class WalkHead(NamedTuple):
    """A stair or lift head the walkability check walks round, in plan studs."""
    name: str
    openings: list[Polygon]      # its openings in the floor (convex pieces): a part over one is not the head's own
    outline: list[Polygon]       # its guard outline: convex pieces whose union it is (its openings grown by the reach)
    walk: float                  # the walkway minimum round it
    lane: Optional[Polygon]      # the strip off its step-off side that stays clear (LANE_W deep), or None
    floor: float                 # the floor's top it stands on
    flush: float                 # a part whose top is at most this over the floor is walked over (inlays, thresholds)
    height: float                # the walking height over the floor (the house's door height)
    peer_inside: bool = False    # another section's row inside the outline is the head's own (a peer's head on it)


class Blocker(NamedTuple):
    """Something walking stops at: a part row's plan footprint and z range, or an opening (row 0, every height)."""
    row: int
    foot: Polygon
    z0: float
    z1: float
    owner: str = OWN_SECTION     # the section whose Parts the row indexes (OWN_SECTION: the head's own)


class WalkResult(NamedTuple):
    clearance: float             # the least distance from the outline to a blocker at walking height (inf: none near)
    nearest: Optional[Blocker]   # that blocker (None when nothing is near)
    lane_hits: list[Blocker]     # the blockers standing in the step-off lane
    samples: int                 # the ring's samples
    ring_hits: int               # the samples standing on a blocker's footprint
    ok: bool


def hull(points: Sequence[Point]) -> Polygon:
    """The convex hull, CCW (a part's plan footprint from its corners)."""
    pts = sorted(set(points))
    if len(pts) < geom.MIN_POLYGON_SIDES:
        return list(pts)

    def half(seq: list[Point]) -> Polygon:
        out: Polygon = []
        for p in seq:
            while len(out) >= 2 and ((out[-1][0] - out[-2][0]) * (p[1] - out[-2][1])
                                     - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0])) <= 0:
                out.pop()
            out.append(p)
        return out

    lower, upper = half(pts), half(pts[::-1])
    return lower[:-1] + upper[:-1]


def blockers(parts: Sequence[Row], corners: CornersFn, owner: str = OWN_SECTION) -> list[Blocker]:
    """Every part row (1-based) as a Blocker of `owner`: the hull of its corners' plan points and their z range."""
    out: list[Blocker] = []
    for index, row in enumerate(parts, start=1):
        points = list(corners(row))
        out.append(Blocker(index, hull([(p[0], p[1]) for p in points]), min(p[2] for p in points),
                           max(p[2] for p in points), owner))
    return out


def opening(poly: Sequence[Point]) -> Blocker:
    """An opening in the floor as a Blocker at every height: nobody walks over a well or a riser."""
    return Blocker(0, list(poly), -math.inf, math.inf)


def _segment_distance(a: Point, b: Point, p: Point) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    length2 = d[0] * d[0] + d[1] * d[1]
    t = 0.0 if length2 == 0.0 else min(1.0, max(0.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / length2))
    return math.dist(p, (a[0] + t * d[0], a[1] + t * d[1]))


def point_distance(poly: Sequence[Point], p: Point) -> float:
    """The distance from a point to a convex polygon (0 inside it)."""
    if len(poly) >= geom.MIN_POLYGON_SIDES and geom.inside_convex(poly, p, 0.0):
        return 0.0
    n = len(poly)
    return min(_segment_distance(poly[i], poly[(i + 1) % n], p) for i in range(n))


def polygon_distance(a: Sequence[Point], b: Sequence[Point]) -> float:
    """The distance between two convex polygons (0 when they overlap or touch)."""
    if len(a) >= geom.MIN_POLYGON_SIDES and len(b) >= geom.MIN_POLYGON_SIDES:
        shared = geom.clip_convex(a, b)
        if len(shared) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(shared) > geom.AREA_EPS:
            return 0.0
    return min(min(point_distance(b, p) for p in a), min(point_distance(a, p) for p in b))


def _union_distance(pieces: Sequence[Polygon], p: Point) -> float:
    return min(point_distance(piece, p) for piece in pieces)


def _own(head: WalkHead, b: Blocker) -> bool:
    """A part of the head itself (its nosing, guard, sign): a row of its own section, its footprint inside the guard
    outline and over none of its openings; or, when head.peer_inside, another section's row inside the outline."""
    if b.row == 0 or any(_union_distance(head.outline, p) > OWN_TOL for p in b.foot):
        return False
    if b.owner != OWN_SECTION:
        return head.peer_inside
    return all(_shared_area(b.foot, o) <= SLIVER_AREA for o in head.openings)


def lane_pieces(head: WalkHead) -> list[Polygon]:
    """The head's step-off lane less its outline, as convex pieces ([] without a lane)."""
    if head.lane is None:
        return []
    return [geom.piece_polygon(piece) for t in geom.strip_fill(head.lane, holes=head.outline)
            for piece in geom.trapezoid_pieces(t)]


def _shared_area(a: Sequence[Point], b: Sequence[Point]) -> float:
    if len(a) < geom.MIN_POLYGON_SIDES or len(b) < geom.MIN_POLYGON_SIDES:
        return 0.0
    shared = geom.clip_convex(a, b)
    return geom.polygon_area(shared) if len(shared) >= geom.MIN_POLYGON_SIDES else 0.0


def _bounds(polys: Sequence[Sequence[Point]]) -> tuple[float, float, float, float]:
    xs = [p[0] for poly in polys for p in poly]
    ys = [p[1] for poly in polys for p in poly]
    return min(xs), min(ys), max(xs), max(ys)


def _near(head: WalkHead, all_blockers: Sequence[Blocker]) -> list[Blocker]:
    """The blockers standing at walking height within reach of the head's outline and lane (a box test), less its
    own parts."""
    reach = [*head.outline] + ([head.lane] if head.lane is not None else [])
    x0, y0, x1, y1 = _bounds(reach)
    pad = head.walk + RING_STEP
    lo, hi = head.floor + head.flush, head.floor + head.height
    out = []
    for b in all_blockers:
        if b.z1 <= lo or b.z0 >= hi or len(b.foot) == 0:
            continue
        bx0, by0, bx1, by1 = _bounds([b.foot])
        if bx1 < x0 - pad or bx0 > x1 + pad or by1 < y0 - pad or by0 > y1 + pad or _own(head, b):
            continue
        out.append(b)
    return out


def _arc(c: Point, r: float, a0: float, a1: float) -> list[Point]:
    """Points on the circle round c from angle a0 CCW to a1 (radians), RING_STEP apart along it."""
    sweep = (a1 - a0) % (2 * math.pi)
    n = max(1, math.ceil(r * sweep / RING_STEP))
    return [(c[0] + r * math.cos(a0 + sweep * k / n), c[1] + r * math.sin(a0 + sweep * k / n)) for k in range(n + 1)]


def ring(pieces: Sequence[Polygon], d: float) -> list[Point]:
    """Samples of the closed ring d out from the union of convex CCW pieces: each piece's offset outline (its edges
    moved out d, arcs round its corners), keeping the points no nearer than d to any piece."""
    out: list[Point] = []
    for poly in pieces:
        n = len(poly)
        for i in range(n):
            a, b, c = poly[i - 1], poly[i], poly[(i + 1) % n]
            n0 = math.atan2(-(b[0] - a[0]), b[1] - a[1])   # the outward normal's angle of the edge into b
            n1 = math.atan2(-(c[0] - b[0]), c[1] - b[1])   # and of the edge out of it
            out += _arc(b, d, n0, n1)
            steps = max(1, math.ceil(math.dist(b, c) / RING_STEP))
            off = (d * math.cos(n1), d * math.sin(n1))
            out += [(b[0] + (c[0] - b[0]) * k / steps + off[0], b[1] + (c[1] - b[1]) * k / steps + off[1])
                    for k in range(1, steps)]
    return [p for p in out if _union_distance(pieces, p) >= d - OWN_TOL]


def walk_round(head: WalkHead, all_blockers: Sequence[Blocker]) -> WalkResult:
    """(1) the least clearance from the head's guard outline to anything blocking at walking height, at least the
    walkway minimum, and nothing in the step-off lane; (2) every sample of the ring the walkway minimum out from the
    outline clear of every blocker's footprint."""
    near = _near(head, all_blockers)
    clearance: float = math.inf
    nearest: Optional[Blocker] = None
    for b in near:
        d = min(polygon_distance(piece, b.foot) for piece in head.outline)
        if d < clearance:
            clearance, nearest = d, b
    lane = lane_pieces(head)
    lane_hits = [b for b in near if sum(_shared_area(piece, b.foot) for piece in lane) > SLIVER_AREA]
    samples = ring(head.outline, head.walk)
    hits = sum(1 for p in samples if any(len(b.foot) >= geom.MIN_POLYGON_SIDES
                                         and geom.inside_convex(b.foot, p, OWN_TOL) for b in near))
    ok = clearance >= head.walk - OWN_TOL and len(lane_hits) == 0 and hits == 0
    return WalkResult(clearance, nearest, lane_hits, len(samples), hits, ok)
