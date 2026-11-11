"""Pure plane geometry for the Seoul 2100 stadium's generator: regular polygons and rectangles, an exact strip fill
of an annulus with convex holes into trapezoids, each trapezoid's decomposition into one axis-aligned box and right
triangles (a builder maps them to parts and wedges), n-gon ring segments in their own frames, and chord rings for
runs of thin vertical members.

Units are whatever the caller passes (the stadium uses studs); angles are degrees, CCW from +x. Every function is
pure: stdlib only, no I/O, no imports of other repo modules. Polygons are vertex lists of (x, y); any orientation is
accepted and every polygon this module returns is CCW.

API:
- regular_polygon(cx, cy, r, n, phase_deg) -> list[Point]: the n vertices of the regular n-gon inscribed in radius
  r, CCW, the first at phase_deg.
- rect(cx, cy, w, h, yaw_deg) -> list[Point]: a w by h rectangle centred on (cx, cy), its w side turned yaw_deg
  CCW from +x, CCW.
- strip_fill(outer, inner=None, holes=()) -> list[Trapezoid]: the region inside the convex polygon `outer`, outside
  the optional convex polygon `inner` (inside `outer`) and outside every convex polygon in `holes`, cut into
  horizontal strips at every vertex y of every polygon and every y where a hole's edge crosses another polygon's
  edge. Holes may cross the outer or inner boundary, lie partly or wholly outside the region and overlap each
  other: each strip's spans are the outer span less the union of the inner and hole spans. In a strip no two
  boundaries cross and each is one straight edge, so each span is a trapezoid (y0, y1, xl0, xr0, xl1, xr1): the
  span is xl0..xr0 at y0 and xl1..xr1 at y1, either side possibly slanted. Strips under LENGTH_EPS high are dropped
  (a gap that thin, nothing more), as are spans under LENGTH_EPS wide at both ends. Raises ValueError when a
  polygon is not convex or the inner polygon leaves the outer one.
- strip_fill_parts(outer, inner=None, holes=(), min_height=LENGTH_EPS) -> StripFill(kept, dropped): strip_fill's
  trapezoids, those of strips lower than min_height in `dropped` instead of `kept` (a caller whose parts would be
  thinner than its tolerance leaves that strip open and accounts for its area). strip_fill is its `kept` with
  min_height LENGTH_EPS (nothing dropped).
- trapezoid_polygon(trap) -> list[Point]: a trapezoid's four corners, CCW.
- convex_ccw(points, name) -> list[Point]: the polygon counter-clockwise; ValueError naming it when it is degenerate
  or not convex.
- bbox(points) -> Box: (x0, y0, x1, y1). bbox_meet(a, b) -> bool: the two boxes overlap or touch.
- trapezoid_pieces(trap) -> list[Piece]: right triangles and boxes that tile the trapezoid exactly. With a common
  span (max(xl0, xl1) <= min(xr0, xr1) within LENGTH_EPS): one box over it (omitted when it has no width) plus a
  right triangle with legs along x and y on each slanted side (a side within LENGTH_EPS of vertical gives none).
  Without one (both sides lean the same way past the narrow width, as at a hole edge crossing a ring edge): the
  trapezoid split along its shorter diagonal, each triangle cut at the altitude onto its longest side into two
  oblique right triangles (2 to 4 in all).
  A box is {"kind": KIND_BOX, "x0", "y0", "x1", "y1"}; a triangle is {"kind": KIND_TRI, "points": (corner, end_a,
  end_b)}: the right-angle corner and the far ends of its two legs. Legs along x and y give end_a on the
  horizontal leg and end_b on the vertical one.
- piece_polygon(piece) -> list[Point]: a piece's corners, CCW. pieces_area(pieces) -> float: their total area.
- ring_trapezoids(cx, cy, r_in, r_out, n, phase_deg, a0_deg=None, a1_deg=None) -> list[RingSegment]: the band
  between the n-gons regular_polygon(cx, cy, r_in, n, phase_deg) and regular_polygon(cx, cy, r_out, n, phase_deg),
  one segment per n-gon side, CCW from the side starting at phase_deg. With a0_deg and a1_deg, only the segments
  whose mid-angle lies in the CCW sweep from a0_deg to a1_deg. Each segment is {"mid" (degrees), "centre" (on the
  mid-angle, at the radius halfway between the two chords), "yaw" (degrees in [0, 360): the local +x axis is
  (cos yaw, sin yaw) and local +y is (-sin yaw, cos yaw), radially outward, so yaw is the mid-angle less a quarter
  turn), "trap" (the local trapezoid: the inner chord at y0, the outer chord at y1, symmetric about local x 0),
  "inner_start", "outer_start", "outer_end", "inner_end" (world corners, taken from the n-gon vertices so adjacent
  segments share their radial edges exactly)}. A world point is centre + x * (cos yaw, sin yaw) + y * (-sin yaw,
  cos yaw).
- chord_ring(cx, cy, r_in, r_out, a0_deg, a1_deg, n) -> list[Segment]: the arc band a0..a1 between r_in and r_out
  in n equal angular segments, each {"a0", "a1", "mid" (degrees), "inner_start", "outer_start", "outer_end",
  "inner_end" (points), "inner_chord", "outer_chord" (lengths)}.
- chord_segment_box(seg) -> SegmentBox: {"centre" (the mid chord's midpoint: on the mid-angle at radius
  r_mid * cos(half the segment angle), r_mid the mean of r_in and r_out), "length" (the mid chord), "depth"
  (r_out - r_in), "yaw" (the box's length axis, in ring_trapezoids' convention: the mid-angle less a quarter turn,
  in [0, 360))}.
- polygon_area(points) -> float: the absolute area.
- clip_convex(subject, clip) -> list[Point]: the intersection of two convex polygons (fewer than 3 points when they
  only touch or are apart).
- inside_convex(poly, point, margin) -> bool: point is at least margin inside every edge of the convex polygon (a
  negative margin allows that far outside).
- triangulate(points) -> list[list[Point]]: a simple polygon (convex or not, any orientation) cut into triangles that
  tile it exactly (ear clipping), each CCW; vertices on a straight run (within LENGTH_EPS of the line through their
  neighbours) are dropped first. Raises ValueError when the polygon is degenerate or no ear is left (not simple).
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

Point = tuple[float, float]
Trapezoid = tuple[float, float, float, float, float, float]
Piece = dict[str, Any]
Segment = dict[str, Any]
SegmentBox = dict[str, Any]
RingSegment = dict[str, Any]
Bound = tuple[Point, Point]  # a span side within a strip: one polygon edge (p, q), never horizontal
Box = tuple[float, float, float, float]  # (x0, y0, x1, y1)

LENGTH_EPS = 1e-7  # lengths closer than this are equal: far below a part's precision, far above float rounding
AREA_EPS = 1e-6  # overlap areas below this are rounding along a shared edge or point, not an overlap
ANGLE_EPS_DEG = 1e-9  # a mid-angle this close to a sweep's end is inside it
MIN_POLYGON_SIDES = 3  # the fewest vertices a polygon has
FULL_TURN_DEG = 360.0  # degrees in a full turn
QUARTER_TURN_DEG = 90.0  # a segment's local +x is a quarter turn clockwise of its mid-angle

KIND_BOX = "box"
KIND_TRI = "tri"


# --- shapes ---

def _polar(cx: float, cy: float, r: float, angle_deg: float) -> Point:
    a = math.radians(angle_deg)
    return (cx + r * math.cos(a), cy + r * math.sin(a))


def regular_polygon(cx: float, cy: float, r: float, n: int, phase_deg: float) -> list[Point]:
    if n < MIN_POLYGON_SIDES:
        raise ValueError("seoul_stadium_geom: a polygon needs at least %d vertices, got %d" % (MIN_POLYGON_SIDES, n))
    step = FULL_TURN_DEG / n
    return [_polar(cx, cy, r, phase_deg + i * step) for i in range(n)]


def _to_world(origin: Point, yaw_deg: float, x: float, y: float) -> Point:
    a = math.radians(yaw_deg)
    c, s = math.cos(a), math.sin(a)
    return (origin[0] + x * c - y * s, origin[1] + x * s + y * c)


def rect(cx: float, cy: float, w: float, h: float, yaw_deg: float) -> list[Point]:
    hw, hh = w / 2, h / 2
    return [_to_world((cx, cy), yaw_deg, x, y) for x, y in ((-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh))]


# --- areas and convex polygons ---

def _signed_area(points: Sequence[Point]) -> float:
    total = 0.0
    for i, p in enumerate(points):
        q = points[(i + 1) % len(points)]
        total += p[0] * q[1] - q[0] * p[1]
    return total / 2


def polygon_area(points: Sequence[Point]) -> float:
    return abs(_signed_area(points))


def _cross(o: Point, a: Point, b: Point) -> float:
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def _ccw(points: Sequence[Point]) -> list[Point]:
    pts = [(float(p[0]), float(p[1])) for p in points]
    return pts if _signed_area(pts) >= 0 else pts[::-1]


def convex_ccw(points: Sequence[Point], name: str) -> list[Point]:
    pts = _ccw(points)
    if len(pts) < MIN_POLYGON_SIDES or polygon_area(pts) < AREA_EPS:
        raise ValueError("seoul_stadium_geom: the %s polygon is degenerate" % name)
    for i in range(len(pts)):
        if _cross(pts[i], pts[(i + 1) % len(pts)], pts[(i + 2) % len(pts)]) < -AREA_EPS:
            raise ValueError("seoul_stadium_geom: the %s polygon is not convex" % name)
    return pts


def _edge_distance(p: Point, q: Point, point: Point) -> float:
    """Signed distance of point from the line p->q, positive on the left (inside a CCW polygon)."""
    return _cross(p, q, point) / math.hypot(q[0] - p[0], q[1] - p[1])


def inside_convex(poly: Sequence[Point], point: Point, margin: float) -> bool:
    pts = _ccw(poly)
    for i, p in enumerate(pts):
        if _edge_distance(p, pts[(i + 1) % len(pts)], point) < margin:
            return False
    return True


def _clip_half_plane(subject: list[Point], p: Point, q: Point) -> list[Point]:
    out: list[Point] = []
    for i, a in enumerate(subject):
        b = subject[(i + 1) % len(subject)]
        da, db = _cross(p, q, a), _cross(p, q, b)
        if da >= 0:
            out.append(a)
        if (da >= 0) != (db >= 0):
            t = da / (da - db)
            out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
    return out


def clip_convex(subject: Sequence[Point], clip: Sequence[Point]) -> list[Point]:
    result = _ccw(subject)
    c = _ccw(clip)
    for i, p in enumerate(c):
        if len(result) == 0:
            break
        result = _clip_half_plane(result, p, c[(i + 1) % len(c)])
    return result


def _straightened(points: list[Point]) -> list[Point]:
    """The polygon without its repeated vertices and those on a straight run between their neighbours."""
    pts = list(points)
    changed = True
    while changed and len(pts) >= MIN_POLYGON_SIDES:
        changed = False
        for i in range(len(pts)):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % len(pts)]
            base = math.dist(a, c)
            if base <= LENGTH_EPS or abs(_cross(a, b, c)) <= LENGTH_EPS * base:
                del pts[i]
                changed = True
                break
    return pts


def _in_triangle(t: Sequence[Point], q: Point) -> bool:
    """q inside the CCW triangle t or on its boundary."""
    return all(_cross(t[i], t[(i + 1) % 3], q) >= 0 for i in range(3))


def triangulate(points: Sequence[Point]) -> list[list[Point]]:
    pts = _straightened(_ccw(points))
    if len(pts) < MIN_POLYGON_SIDES or polygon_area(pts) < AREA_EPS:
        raise ValueError("seoul_stadium_geom: the polygon to triangulate is degenerate")
    out: list[list[Point]] = []
    while len(pts) > MIN_POLYGON_SIDES:
        for i in range(len(pts)):
            ear = [pts[i - 1], pts[i], pts[(i + 1) % len(pts)]]
            if _cross(*ear) <= 0 or any(_in_triangle(ear, q) for q in pts if q not in ear):
                continue
            out.append(ear)
            del pts[i]
            pts = _straightened(pts)
            break
        else:
            raise ValueError("seoul_stadium_geom: no ear left to clip; the polygon is not simple")
    if len(pts) == MIN_POLYGON_SIDES:
        out.append(pts)
    return out


# --- validation ---

def _check_inside_outer(outer: list[Point], poly: list[Point], name: str) -> None:
    for v in poly:
        if not inside_convex(outer, v, -LENGTH_EPS):
            raise ValueError("seoul_stadium_geom: the %s polygon leaves the outer polygon at %r" % (name, v))


# --- strip fill ---

def _edges(poly: list[Point]) -> list[Bound]:
    return [(p, poly[(i + 1) % len(poly)]) for i, p in enumerate(poly)]


def _crossing_y(e: Bound, f: Bound) -> Optional[float]:
    """The y where segments e and f cross, or None when they are parallel or apart."""
    (p, q), (r, t) = e, f
    d = (q[0] - p[0]) * (t[1] - r[1]) - (q[1] - p[1]) * (t[0] - r[0])
    if d == 0:
        return None
    s = ((r[0] - p[0]) * (t[1] - r[1]) - (r[1] - p[1]) * (t[0] - r[0])) / d
    u = ((r[0] - p[0]) * (q[1] - p[1]) - (r[1] - p[1]) * (q[0] - p[0])) / d
    if 0 <= s <= 1 and 0 <= u <= 1:
        return p[1] + s * (q[1] - p[1])
    return None


def _boxes_apart(e: Bound, f: Bound) -> bool:
    return (max(e[0][0], e[1][0]) < min(f[0][0], f[1][0]) or max(f[0][0], f[1][0]) < min(e[0][0], e[1][0])
            or max(e[0][1], e[1][1]) < min(f[0][1], f[1][1]) or max(f[0][1], f[1][1]) < min(e[0][1], e[1][1]))


def _crossing_ys(others: list[list[Point]], holes: list[list[Point]]) -> list[float]:
    """Every y where a hole's edge crosses an edge of another polygon (the outer, the inner or another hole)."""
    ys: list[float] = []
    for i, h in enumerate(holes):
        for poly in others + holes[i + 1:]:
            for e in _edges(h):
                for f in _edges(poly):
                    y = None if _boxes_apart(e, f) else _crossing_y(e, f)
                    if y is not None:
                        ys.append(y)
    return ys


def _x_at(bound: Bound, y: float) -> float:
    p, q = bound
    return p[0] + (y - p[1]) * (q[0] - p[0]) / (q[1] - p[1])


def _side_edges(poly: list[Point], y: float) -> Optional[tuple[Bound, Bound]]:
    """The polygon's left and right edges crossing the horizontal line y (half-open, so a vertex counts once), or
    None when the line misses it."""
    crossings: list[tuple[float, Bound]] = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        if (p[1] <= y) != (q[1] <= y):
            edge = (p, q)
            crossings.append((_x_at(edge, y), edge))
    if len(crossings) < 2:
        return None
    crossings.sort(key=lambda c: c[0])
    return crossings[0][1], crossings[-1][1]


def _cut_union(cutters: list[list[Point]], ym: float) -> list[tuple[Bound, Bound]]:
    """The union of the cutters' spans at ym, as disjoint spans left to right."""
    cuts = [s for s in (_side_edges(c, ym) for c in cutters) if s is not None]
    cuts.sort(key=lambda s: _x_at(s[0], ym))
    merged: list[tuple[Bound, Bound]] = []
    for left, right in cuts:
        if len(merged) > 0 and _x_at(left, ym) <= _x_at(merged[-1][1], ym):
            if _x_at(right, ym) > _x_at(merged[-1][1], ym):
                merged[-1] = (merged[-1][0], right)
        else:
            merged.append((left, right))
    return merged


def _strip_spans(outer: list[Point], cutters: list[list[Point]], ym: float) -> list[tuple[Bound, Bound]]:
    """The spans at ym: the outer polygon's span less the union of the cutters' (the inner polygon and the holes),
    left to right."""
    sides = _side_edges(outer, ym)
    if sides is None:
        return []
    spans: list[tuple[Bound, Bound]] = []
    left, end = sides
    for cut_left, cut_right in _cut_union(cutters, ym):
        if _x_at(cut_right, ym) <= _x_at(left, ym):
            continue
        if _x_at(cut_left, ym) >= _x_at(end, ym):
            break
        if _x_at(cut_left, ym) > _x_at(left, ym):
            spans.append((left, cut_left))
        left = cut_right
    if _x_at(left, ym) < _x_at(end, ym):
        spans.append((left, end))
    return spans


def _span_trapezoid(ya: float, yb: float, left: Bound, right: Bound) -> list[Trapezoid]:
    """The span between two strip boundaries as a trapezoid, or none when it has no width."""
    xl0, xr0, xl1, xr1 = _x_at(left, ya), _x_at(right, ya), _x_at(left, yb), _x_at(right, yb)
    if xr0 - xl0 < -LENGTH_EPS or xr1 - xl1 < -LENGTH_EPS:
        raise ValueError("seoul_stadium_geom: boundaries cross in the strip y %r..%r" % (ya, yb))
    if xr0 - xl0 < LENGTH_EPS and xr1 - xl1 < LENGTH_EPS:
        return []
    return [(ya, yb, xl0, xr0, xl1, xr1)]


class StripFill(NamedTuple):
    kept: list[Trapezoid]       # the strips at least min_height high
    dropped: list[Trapezoid]    # the lower ones' spans, left open


def strip_fill_parts(outer: Sequence[Point], inner: Optional[Sequence[Point]] = None,
                     holes: Sequence[Sequence[Point]] = (), min_height: float = LENGTH_EPS) -> StripFill:
    out_poly = convex_ccw(outer, "outer")
    in_poly = convex_ccw(inner, "inner") if inner is not None else None
    if in_poly is not None:
        _check_inside_outer(out_poly, in_poly, "inner")
    hole_polys = [convex_ccw(h, "hole %d" % i) for i, h in enumerate(holes)]
    rings = [out_poly] + ([in_poly] if in_poly is not None else [])
    cutters = rings[1:] + hole_polys
    values = [p[1] for poly in rings + hole_polys for p in poly] + _crossing_ys(rings, hole_polys)
    low, high = min(p[1] for p in out_poly), max(p[1] for p in out_poly)
    ys = sorted({y for y in values if low <= y <= high})
    kept: list[Trapezoid] = []
    dropped: list[Trapezoid] = []
    for ya, yb in zip(ys, ys[1:]):
        if yb - ya < LENGTH_EPS:
            continue
        spans = [t for left, right in _strip_spans(out_poly, cutters, (ya + yb) / 2)
                 for t in _span_trapezoid(ya, yb, left, right)]
        (kept if yb - ya >= min_height else dropped).extend(spans)
    return StripFill(kept, dropped)


def strip_fill(outer: Sequence[Point], inner: Optional[Sequence[Point]] = None,
               holes: Sequence[Sequence[Point]] = ()) -> list[Trapezoid]:
    return strip_fill_parts(outer, inner, holes).kept


def trapezoid_polygon(trap: Trapezoid) -> list[Point]:
    y0, y1, xl0, xr0, xl1, xr1 = trap
    return [(xl0, y0), (xr0, y0), (xr1, y1), (xl1, y1)]


def bbox(points: Sequence[Point]) -> Box:
    return (min(p[0] for p in points), min(p[1] for p in points), max(p[0] for p in points), max(p[1] for p in points))


def bbox_meet(a: Box, b: Box) -> bool:
    return a[0] <= b[2] and b[0] <= a[2] and a[1] <= b[3] and b[1] <= a[3]


# --- pieces ---

def _box(x0: float, y0: float, x1: float, y1: float) -> Piece:
    return {"kind": KIND_BOX, "x0": x0, "y0": y0, "x1": x1, "y1": y1}


def _tri(corner: Point, horizontal_end: Point, vertical_end: Point) -> Piece:
    return {"kind": KIND_TRI, "points": (corner, horizontal_end, vertical_end)}


def _side_triangle(y0: float, y1: float, x0: float, x1: float, edge_x: float) -> Optional[Piece]:
    """The right triangle between a slanted side (x0 at y0 to x1 at y1) and the vertical line edge_x (the common
    span's end on that side, x0 or x1), or None when the side is vertical."""
    if abs(x1 - x0) < LENGTH_EPS:
        return None
    if edge_x == x1:
        return _tri((x1, y0), (x0, y0), (x1, y1))
    return _tri((x0, y1), (x1, y1), (x0, y0))


def _right_split(a: Point, b: Point, c: Point) -> list[Piece]:
    """A triangle as right triangles: itself when it has a right angle, else the two halves either side of the
    altitude onto its longest side (whose foot lies inside that side)."""
    sides = sorted(((math.dist(p, q), p, q, r) for p, q, r in ((a, b, c), (b, c, a), (c, a, b))),
                   key=lambda t: t[0])
    _, p, q, r = sides[-1]
    t = ((r[0] - p[0]) * (q[0] - p[0]) + (r[1] - p[1]) * (q[1] - p[1])) / (sides[-1][0] ** 2)
    foot = (p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1]))
    if math.dist(foot, r) < LENGTH_EPS:
        return [_tri(r, p, q)]
    out: list[Piece] = []
    for end in (p, q):
        if math.dist(foot, end) >= LENGTH_EPS:
            out.append(_tri(foot, end, r))
    return out


def _oblique_pieces(trap: Trapezoid) -> list[Piece]:
    """A trapezoid with no common span as oblique right triangles: split along its shorter diagonal (a side of no
    width gives one triangle), each triangle split by _right_split."""
    y0, y1, xl0, xr0, xl1, xr1 = trap
    bl, br, tr, tl = (xl0, y0), (xr0, y0), (xr1, y1), (xl1, y1)
    if math.dist(bl, tr) <= math.dist(br, tl):
        halves = ((bl, br, tr), (bl, tr, tl))
    else:
        halves = ((bl, br, tl), (br, tr, tl))
    pieces: list[Piece] = []
    for tri in halves:
        if polygon_area(tri) >= AREA_EPS:
            pieces.extend(_right_split(*tri))
    return pieces


def trapezoid_pieces(trap: Trapezoid) -> list[Piece]:
    y0, y1, xl0, xr0, xl1, xr1 = trap
    a, b = max(xl0, xl1), min(xr0, xr1)
    if b < a - LENGTH_EPS:
        return _oblique_pieces(trap)
    pieces: list[Piece] = []
    if b - a >= LENGTH_EPS:
        pieces.append(_box(a, y0, b, y1))
    for side in (_side_triangle(y0, y1, xl0, xl1, a), _side_triangle(y0, y1, xr0, xr1, b)):
        if side is not None:
            pieces.append(side)
    return pieces


def piece_polygon(piece: Piece) -> list[Point]:
    if piece["kind"] == KIND_BOX:
        x0, y0, x1, y1 = piece["x0"], piece["y0"], piece["x1"], piece["y1"]
        return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    return _ccw(piece["points"])


def pieces_area(pieces: Sequence[Piece]) -> float:
    return sum(polygon_area(piece_polygon(p)) for p in pieces)


# --- rings ---

def _in_sweep(angle_deg: float, a0_deg: float, a1_deg: float) -> bool:
    sweep = a1_deg - a0_deg
    if sweep >= FULL_TURN_DEG:
        return True
    return (angle_deg - a0_deg) % FULL_TURN_DEG <= sweep % FULL_TURN_DEG + ANGLE_EPS_DEG


def _ring_segment(inner: list[Point], outer: list[Point], i: int, mid: float, half_rad: float, r_in: float,
                  r_out: float, cx: float, cy: float) -> RingSegment:
    j = (i + 1) % len(inner)
    y_in, y_out = r_in * math.cos(half_rad), r_out * math.cos(half_rad)
    centre_r = (y_in + y_out) / 2
    hw_in, hw_out = r_in * math.sin(half_rad), r_out * math.sin(half_rad)
    return {
        "mid": mid,
        "centre": _polar(cx, cy, centre_r, mid),
        "yaw": (mid - QUARTER_TURN_DEG) % FULL_TURN_DEG,
        "trap": (y_in - centre_r, y_out - centre_r, -hw_in, hw_in, -hw_out, hw_out),
        "inner_start": inner[i], "outer_start": outer[i], "outer_end": outer[j], "inner_end": inner[j],
    }


def ring_trapezoids(cx: float, cy: float, r_in: float, r_out: float, n: int, phase_deg: float,
                    a0_deg: Optional[float] = None, a1_deg: Optional[float] = None) -> list[RingSegment]:
    if (a0_deg is None) != (a1_deg is None):
        raise ValueError("seoul_stadium_geom: ring_trapezoids takes both a0_deg and a1_deg or neither")
    if not 0 < r_in < r_out:
        raise ValueError("seoul_stadium_geom: a ring needs 0 < r_in < r_out, got %r and %r" % (r_in, r_out))
    inner, outer = regular_polygon(cx, cy, r_in, n, phase_deg), regular_polygon(cx, cy, r_out, n, phase_deg)
    step = FULL_TURN_DEG / n
    half_rad = math.radians(step) / 2
    segments: list[RingSegment] = []
    for i in range(n):
        mid = phase_deg + (2 * i + 1) * step / 2
        if a0_deg is not None and a1_deg is not None and not _in_sweep(mid, a0_deg, a1_deg):
            continue
        segments.append(_ring_segment(inner, outer, i, mid, half_rad, r_in, r_out, cx, cy))
    return segments


def chord_ring(cx: float, cy: float, r_in: float, r_out: float, a0_deg: float, a1_deg: float,
               n: int) -> list[Segment]:
    if n < 1:
        raise ValueError("seoul_stadium_geom: a chord ring needs at least 1 segment, got %d" % n)
    step = (a1_deg - a0_deg) / n
    half_sin = abs(math.sin(math.radians(step) / 2))
    segments: list[Segment] = []
    for i in range(n):
        s, e = a0_deg + i * step, a0_deg + (i + 1) * step
        segments.append({
            "a0": s, "a1": e, "mid": (s + e) / 2,
            "inner_start": _polar(cx, cy, r_in, s), "outer_start": _polar(cx, cy, r_out, s),
            "outer_end": _polar(cx, cy, r_out, e), "inner_end": _polar(cx, cy, r_in, e),
            "inner_chord": 2 * r_in * half_sin, "outer_chord": 2 * r_out * half_sin,
        })
    return segments


def _midpoint(a: Point, b: Point) -> Point:
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)


def chord_segment_box(seg: Segment) -> SegmentBox:
    mid_start = _midpoint(seg["inner_start"], seg["outer_start"])
    mid_end = _midpoint(seg["inner_end"], seg["outer_end"])
    inner_start, outer_start = seg["inner_start"], seg["outer_start"]
    return {
        "centre": _midpoint(mid_start, mid_end),
        "length": (seg["inner_chord"] + seg["outer_chord"]) / 2,
        "depth": math.hypot(outer_start[0] - inner_start[0], outer_start[1] - inner_start[1]),
        "yaw": (seg["mid"] - QUARTER_TURN_DEG) % FULL_TURN_DEG,
    }
