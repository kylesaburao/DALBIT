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
  the optional convex polygon `inner` and outside each convex polygon in `holes`, cut into horizontal strips at
  every vertex y of every polygon (ys within LENGTH_EPS merged). In a strip each polygon side is one straight edge,
  so each span between consecutive boundaries is a trapezoid (y0, y1, xl0, xr0, xl1, xr1): the span is xl0..xr0 at
  y0 and xl1..xr1 at y1, either side possibly slanted. Strips under LENGTH_EPS high and spans under LENGTH_EPS wide
  at both ends are dropped. A span whose sides lean the same way by more than its narrow width is cut into the
  fewest equal-height bands that each have a common span, so every returned trapezoid satisfies
  max(xl0, xl1) <= min(xr0, xr1) within LENGTH_EPS. Raises ValueError when a polygon is not convex, the inner
  polygon leaves the outer one, a hole leaves the outer polygon or overlaps the inner one, two holes overlap
  (touching is allowed), or a leaning span narrows to a point (no box and right-triangle tiling exists).
- trapezoid_pieces(trap) -> list[Piece]: one box over the common span max(xl0, xl1)..min(xr0, xr1) (omitted when
  it has no width) plus a right triangle on each slanted side; a side within LENGTH_EPS of vertical gives none.
  The pieces tile the trapezoid exactly. Raises ValueError on a trapezoid with no common span.
  A box is {"kind": KIND_BOX, "x0", "y0", "x1", "y1"}; a triangle is {"kind": KIND_TRI, "points": (corner,
  horizontal_end, vertical_end)}: the right-angle corner, the far end of its horizontal leg (along x), the far end
  of its vertical leg (along y).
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
"""
from __future__ import annotations

import math
from typing import Any, Optional, Sequence

Point = tuple[float, float]
Trapezoid = tuple[float, float, float, float, float, float]
Piece = dict[str, Any]
Segment = dict[str, Any]
SegmentBox = dict[str, Any]
RingSegment = dict[str, Any]
Bound = tuple[Point, Point]  # a span side within a strip: one polygon edge (p, q), never horizontal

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


def _convex_ccw(points: Sequence[Point], name: str) -> list[Point]:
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


def _overlap_area(a: Sequence[Point], b: Sequence[Point]) -> float:
    common = clip_convex(a, b)
    return polygon_area(common) if len(common) >= MIN_POLYGON_SIDES else 0.0


# --- validation ---

def _check_inside_outer(outer: list[Point], poly: list[Point], name: str) -> None:
    for v in poly:
        if not inside_convex(outer, v, -LENGTH_EPS):
            raise ValueError("seoul_stadium_geom: the %s polygon leaves the outer polygon at %r" % (name, v))


def _check_holes(outer: list[Point], inner: Optional[list[Point]], holes: list[list[Point]]) -> None:
    for i, h in enumerate(holes):
        _check_inside_outer(outer, h, "hole %d" % i)
        if inner is not None and _overlap_area(h, inner) > AREA_EPS:
            raise ValueError("seoul_stadium_geom: hole %d overlaps the inner polygon" % i)
        for j in range(i + 1, len(holes)):
            if _overlap_area(h, holes[j]) > AREA_EPS:
                raise ValueError("seoul_stadium_geom: holes %d and %d overlap" % (i, j))


# --- strip fill ---

def _merged_ys(values: list[float]) -> list[float]:
    ys: list[float] = []
    for y in sorted(values):
        if len(ys) == 0 or y - ys[-1] > LENGTH_EPS:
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


def _strip_spans(outer: list[Point], cutters: list[list[Point]], ym: float) -> list[tuple[Bound, Bound]]:
    """The spans at ym: the outer polygon's span less each cutter's (the inner polygon and the holes), left to
    right."""
    sides = _side_edges(outer, ym)
    if sides is None:
        return []
    cuts = [s for s in (_side_edges(c, ym) for c in cutters) if s is not None]
    cuts.sort(key=lambda s: _x_at(s[0], ym))
    spans: list[tuple[Bound, Bound]] = []
    left = sides[0]
    for cut_left, cut_right in cuts:
        spans.append((left, cut_left))
        left = cut_right
    spans.append((left, sides[1]))
    return spans


def _bands(ya: float, yb: float, left: Bound, right: Bound) -> list[Trapezoid]:
    """The span as trapezoids: one, or the fewest equal-height bands that each have a common span."""
    xl0, xl1, xr0, xr1 = _x_at(left, ya), _x_at(left, yb), _x_at(right, ya), _x_at(right, yb)
    if xr0 - xl0 < -LENGTH_EPS or xr1 - xl1 < -LENGTH_EPS:
        raise ValueError("seoul_stadium_geom: boundaries cross in the strip y %r..%r" % (ya, yb))
    if xr0 - xl0 < LENGTH_EPS and xr1 - xl1 < LENGTH_EPS:
        return []
    if max(xl0, xl1) <= min(xr0, xr1) + LENGTH_EPS:
        return [(ya, yb, xl0, xr0, xl1, xr1)]
    narrow = min(xr0 - xl0, xr1 - xl1)
    if narrow < LENGTH_EPS:
        raise ValueError("seoul_stadium_geom: a leaning span in the strip y %r..%r narrows to a point; it has no box"
                         " and right-triangle tiling" % (ya, yb))
    count = math.ceil(max(abs(xl1 - xl0), abs(xr1 - xr0)) / narrow)
    out: list[Trapezoid] = []
    for i in range(count):
        y0, y1 = ya + (yb - ya) * i / count, ya + (yb - ya) * (i + 1) / count
        out.append((y0, y1, _x_at(left, y0), _x_at(right, y0), _x_at(left, y1), _x_at(right, y1)))
    return out


def strip_fill(outer: Sequence[Point], inner: Optional[Sequence[Point]] = None,
               holes: Sequence[Sequence[Point]] = ()) -> list[Trapezoid]:
    out_poly = _convex_ccw(outer, "outer")
    in_poly = _convex_ccw(inner, "inner") if inner is not None else None
    if in_poly is not None:
        _check_inside_outer(out_poly, in_poly, "inner")
    hole_polys = [_convex_ccw(h, "hole %d" % i) for i, h in enumerate(holes)]
    _check_holes(out_poly, in_poly, hole_polys)
    cutters = ([in_poly] if in_poly is not None else []) + hole_polys
    ys = _merged_ys([p[1] for poly in [out_poly] + cutters for p in poly])
    traps: list[Trapezoid] = []
    for ya, yb in zip(ys, ys[1:]):
        for left, right in _strip_spans(out_poly, cutters, (ya + yb) / 2):
            traps.extend(_bands(ya, yb, left, right))
    return traps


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


def trapezoid_pieces(trap: Trapezoid) -> list[Piece]:
    y0, y1, xl0, xr0, xl1, xr1 = trap
    a, b = max(xl0, xl1), min(xr0, xr1)
    if b < a - LENGTH_EPS:
        raise ValueError("seoul_stadium_geom: trapezoid %r has no common span (strip_fill cuts such spans into"
                         " bands)" % (trap,))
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
