#!/usr/bin/env python3
"""The shared tower kit's eave law (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 4): the one curve
every band and roof stone follows round an outline, and the slab writer that builds its stone. Pure Python 3, stdlib
plus seoul_towers_rows (geometry) and the kit modules. The band (seoul_towerkit_band: BAND_H, BAND_PROUD, BAND_LIFT,
BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS) and the roof stone (seoul_towerkit_roofstone: ROOF_STONE_T, ROOF_STONE_PROJ,
ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP, EAVE_SEGS) are two presets of it.

Units: plan studs; z is above the street. The outline (a plain Outline, or a seoul_towerkit_form.Shape's points) is
counter-clockwise and convex (every vertex turns left).

The law (b2's ruling with b3, 2026-11-10, for a Shape; a plain Outline is a Shape with every edge a main face)
- A corner is a chamfer face (kind FACE_CHAMFER) where the Shape has one, else a vertex between two main faces.
- A chamfer face is one segment, lifted the full lift and standing proj + tip out along its whole length (its ends on
  the mitres with the main faces beside it).
- Along each side the outer face stands `proj` out of the outline, its bottom at z and its top at z + h.
- At distance d from the nearer vertex, under `run`, the top lifts by lift * e(d) and the face stands
  proj + tip * e(d) out, with the quarter-sine ease e(d) = 1 - cos(pi / 2 * (1 - d / run)): level where the lift
  starts (tangent to the straight run) and steepest at the vertex. e is 0 at d = run and 1 at the vertex.
  The distance is measured along a main face from its end vertex (a chamfer's end, or a vertex corner).
- A Shape's main face too short for two runs shares the room: each run is clamped to half the face (the ease runs
  over L / 2, so the lift comes down to 0 at the face's middle).
- A plain Outline's side shorter than 2 * run (an outline whose chamfers are plain edges) follows the same law,
  truncated at its middle: the two corners' curves meet there at the law's value for half the side, so the cut stays
  lifted (lift * e(L / 2)) rather than dropping to the level run.
- Each corner's curve is `segs` straight segments over min(run, L / 2) on each side of the corner; a side longer
  than 2 * run has one level segment between its two curves.
- At a vertex both sides share one outer point on the bisector, proj + tip square out from each side (the mitre),
  lifted to z + h + lift. The top is level across the band's depth: a station's top-inner point is at its top-outer
  point's height.

API
    eave_ring(shape, z, h, proj, lift, run, tip, segs) -> list[EaveSegment]: the band round `shape` (a Shape or a
        plain Outline), its segments counter-clockwise from vertex 0 (the first segment starts at its first point). Consecutive segments share their end
        points exactly (the same tuples), round the closed ring. ValueError for an outline that isn't convex and
        counter-clockwise, or for a size out of range (h, proj, run > 0; lift, tip >= 0; segs >= 1).
    EaveSegment: one straight segment.
        side: the outline edge index it lies along (points[side] -> points[side + 1]);
        inner: (Point2, Point2) its two ends on the outline (where it meets the wall);
        bottom: (Point3, Point3) its outer face's bottom at its two ends (at z);
        top: (Point3, Point3) its outer face's top at its two ends (z + h + the lift there);
        proj: (float, float) and lift: (float, float) the projection and lift at its two ends;
        top_inner, bottom_inner: (Point3, Point3) the inner (wall) edge's top and bottom at its two ends;
        normal: Point2, the outward plan normal of its outer face;
        mitre: (Point2, Point2) at each end, the joint's mitre vector (n_a + n_b) / (1 + n_a . n_b) of the two outer
            faces meeting there: an end's outer point less t * mitre lies t square inside both faces;
        level: True for a side's level run (no lift, projection proj at both ends): a plain box.
        quad(end) -> (bottom-inner, bottom-outer, top-outer, top-inner) at end 0 or 1.
        Segment k's end 1 equals segment k + 1's end 0 in inner, bottom, top, top_inner, bottom_inner and mitre.
    eave_ease(d, run) -> float: e(d) above.
    stone(sink, piece, seg, *, skin, finish, meta, gaps=(), flags="") -> list[int]: the segment as stone. A level
        segment is solid boxes (one per course). Any other is a closed skin `skin` thick, laid inward from its
        surfaces: the outer face in courses (vertical slabs: a box and at most two right-triangle wedges each), the
        underside as one plate under the whole segment (it owns the bottom arris, so the face starts `skin` above it),
        the top as a plate inset by `skin` from the outer face on the joints' mitres (the face owns the top arris).
        At a corner (a joint turning outward) each face slab stops skin * tan(half the turn) short of the joint and a
        right-triangle prism fills it to the mitre, so the two faces' slabs meet on the mitre instead of overlapping;
        the prism is level over the course's narrower extent there, so where the course slopes it falls short of the
        sloping edge by at most its length times the slope. The back, on the outline, is left to the wall.
        `gaps`: ((lo0, lo1), (hi0, hi1)) height bands of the outer face left open (the band's brass line sits in
        one); the courses fill the rest of the face. Visible faces are exact; the skins lap inside the stone at their
        folds. The outline's interior angles must exceed 90 degrees for the skin (a face slab's end at a square corner
        would lie in the next face): ValueError otherwise.
    face_course(sink, piece, outer, lo, hi, normal, thickness, *, finish, meta, flags="") -> list[int]: a vertical
        slab whose outer face is the quad over the plan points outer = (o0, o1) between heights lo = (lo0, lo1) and
        hi = (hi0, hi1), `thickness` inward (against `normal`): a box and at most two right-triangle wedges.
    slab_polygon(sink, piece, points, thickness, inside, *, finish, meta, flags="") -> list[int]: a plane triangle or
        quad (Point3s in ring order; a quad off its plane is split on its shorter diagonal) as a slab `thickness`
        thick on the side of its plane facing `inside`, its other face on the plane: a rectangle is one box, a right
        trapezoid a box and one wedge, a right triangle one wedge, any other triangle two (seoul_towers_rows.triangle,
        which raises ValueError for a degenerate or needle triangle whose half would be thinner than MIN_LEG).

The suite: python3 studio/context/tests/seoul_towerkit_eave_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Optional, Sequence, Tuple, Union

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

Pair = Tuple[float, float]
Slice = Tuple[Pair, Pair]          # ((lo0, lo1), (hi0, hi1)): a height band at a segment's two ends
Quad3 = Tuple[F.Point3, F.Point3, F.Point3, F.Point3]
QUAD = 4
TRI = 3
HALF = 0.5
QUARTER_TURN = math.pi / 2         # the ease's quarter sine
RIGHT_TOL = TR.RIGHT_TOL           # legs' unit dot product at most this: square
MIN_LEG = TR.MIN_LEG               # a wedge side under this is degenerate
SQUARE_MITRE = 2.0                 # |mitre|^2 = 2 / (1 + cos) of the faces' turn: 2 at a square corner
MODULE = "seoul_towerkit_eave"


# ---------------------------------------------------------------------------------------------------- vectors
def _sub2(a: F.Point2, b: F.Point2) -> F.Point2:
    return (a[0] - b[0], a[1] - b[1])


def _add2(a: F.Point2, b: F.Point2, k: float = 1.0) -> F.Point2:
    return (a[0] + b[0] * k, a[1] + b[1] * k)


def _dot2(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _cross2(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[1] - a[1] * b[0]


def _at(p: F.Point2, z: float) -> F.Point3:
    return (p[0], p[1], z)


def _mid2(a: F.Point2, b: F.Point2) -> F.Point2:
    return ((a[0] + b[0]) * HALF, (a[1] + b[1]) * HALF)


def _mitre(na: F.Point2, nb: F.Point2) -> F.Point2:
    k = 1.0 / (1.0 + _dot2(na, nb))
    return ((na[0] + nb[0]) * k, (na[1] + nb[1]) * k)


# ---------------------------------------------------------------------------------------------------- the ring
@dataclass(frozen=True)
class EaveSegment:
    side: int
    inner: Tuple[F.Point2, F.Point2]
    bottom: Tuple[F.Point3, F.Point3]
    top: Tuple[F.Point3, F.Point3]
    proj: Pair
    lift: Pair
    top_inner: Tuple[F.Point3, F.Point3]
    bottom_inner: Tuple[F.Point3, F.Point3]
    normal: F.Point2
    mitre: Tuple[F.Point2, F.Point2]
    level: bool

    def quad(self, end: int) -> Quad3:
        return (self.bottom_inner[end], self.bottom[end], self.top[end], self.top_inner[end])


@dataclass(frozen=True)
class _Station:
    inner: F.Point2
    outer: F.Point2
    proj: float
    lift: float


def eave_ease(d: float, run: float) -> float:
    """The lift's share at distance d from the vertex (module docstring "The law")."""
    if d >= run:
        return 0.0
    if d <= 0:
        return 1.0
    return 1.0 - math.cos(QUARTER_TURN * (1.0 - d / run))


def _check(outline: F.Outline, h: float, proj: float, lift: float, run: float, tip: float, segs: int) -> None:
    if h <= 0 or proj <= 0 or run <= 0 or lift < 0 or tip < 0 or segs < 1:
        raise ValueError("%s.eave_ring: sizes out of range (h %r, proj %r, run %r > 0; lift %r, tip %r >= 0; segs %r "
                         ">= 1)" % (MODULE, h, proj, run, lift, tip, segs))
    n = len(outline)
    if n < F.MIN_POINTS or F.signed_area(outline) <= 0:
        raise ValueError("%s.eave_ring: the outline must be counter-clockwise with at least %d points"
                         % (MODULE, F.MIN_POINTS))
    for i in range(n):
        a, b, c = outline[i - 1], outline[i], outline[(i + 1) % n]
        if _cross2(_sub2(b, a), _sub2(c, b)) <= 0:
            raise ValueError("%s.eave_ring: the outline isn't convex at vertex %d" % (MODULE, i))


def _side_stations(p: F.Point2, q: F.Point2, n: F.Point2, proj: float, lift: float, run: float, tip: float,
                   segs: int, clamp: bool) -> list[_Station]:
    """The stations strictly inside side p -> q, in order (the caller adds the vertices). A side too short for two
    runs truncates the law at its middle, or with clamp eases over half the side instead (a Shape's main face)."""
    length = math.dist(p, q)
    t = ((q[0] - p[0]) / length, (q[1] - p[1]) / length)
    long_side = 2 * run < length
    reach = run if long_side else length / 2
    if clamp:
        run = reach

    def station(s: float, d: float) -> _Station:
        e = eave_ease(d, run)
        inner = _add2(p, t, s)
        return _Station(inner, _add2(inner, n, proj + tip * e), proj + tip * e, lift * e)

    out = [station(reach * j / segs, reach * j / segs) for j in range(1, segs + 1)]
    for j in range(0 if long_side else 1, segs):   # a long side's level run ends at a new station
        d = reach * (segs - j) / segs
        out.append(station(length - d, d))
    return out


def eave_ring(shape: Union[F.Shape, F.Outline], z: float, h: float, proj: float, lift: float, run: float, tip: float,
              segs: int) -> list[EaveSegment]:
    """The eave band's segments round a Shape or a plain outline (module docstring)."""
    is_shape = isinstance(shape, F.Shape)
    outline = shape.points if isinstance(shape, F.Shape) else tuple(shape)
    chamfers = [k == F.FACE_CHAMFER for k in shape.kinds] if isinstance(shape, F.Shape) else [False] * len(outline)
    _check(outline, h, proj, lift, run, tip, segs)
    n = len(outline)
    normals = [F.edge_normal(outline[i], outline[(i + 1) % n]) for i in range(n)]
    corners = [_Station(outline[i], _add2(outline[i], _mitre(normals[i - 1], normals[i]), proj + tip), proj + tip,
                        lift) for i in range(n)]
    spans: list[Tuple[int, _Station, _Station]] = []
    for i in range(n):
        inside = [] if chamfers[i] else _side_stations(outline[i], outline[(i + 1) % n], normals[i], proj, lift, run,
                                                       tip, segs, is_shape)
        line = [corners[i]] + inside + [corners[(i + 1) % n]]
        spans += [(i, line[k], line[k + 1]) for k in range(len(line) - 1)]
    faces = [F.edge_normal(a.outer, b.outer) for _, a, b in spans]
    joints = [_mitre(faces[k - 1], faces[k]) for k in range(len(spans))]   # joints[k]: segment k's start
    points: dict[int, Quad3] = {}

    def at(s: _Station) -> Quad3:
        if id(s) not in points:
            top = z + h + s.lift
            points[id(s)] = (_at(s.inner, z), _at(s.outer, z), _at(s.outer, top), _at(s.inner, top))
        return points[id(s)]

    out = []
    for k, (side, a, b) in enumerate(spans):
        pa, pb = at(a), at(b)
        level = a.lift == 0 and b.lift == 0 and a.proj == proj and b.proj == proj
        out.append(EaveSegment(side, (a.inner, b.inner), (pa[1], pb[1]), (pa[2], pb[2]), (a.proj, b.proj),
                               (a.lift, b.lift), (pa[3], pb[3]), (pa[0], pb[0]), faces[k],
                               (joints[k], joints[(k + 1) % len(spans)]), level))
    return out


# ---------------------------------------------------------------------------------------------------- slabs
class _WedgeWriter:
    """seoul_towers_rows.right_triangle's writer, routed through the Sink so the wedge is chunked and counted."""

    def __init__(self, sink: SK.Sink, piece: str) -> None:
        self.sink = sink
        self.piece = piece

    def wedge(self, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float, pitch: float,
              roll: float, *, finish: str, meta: int, flags: str, model: int) -> int:
        return self.sink.wedge(self.piece, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish=finish, meta=meta,
                               flags=flags)


def _unit_cos(a: F.Point3, b: F.Point3) -> float:
    return TR.dot(a, b) / (TR.length(a) * TR.length(b))


def _square(c: F.Point3, a: F.Point3, b: F.Point3) -> bool:
    """The angle at c between c -> a and c -> b is square."""
    return abs(_unit_cos(TR.sub(a, c), TR.sub(b, c))) <= RIGHT_TOL


def _right_triangle(sink: SK.Sink, piece: str, corner: F.Point3, a: F.Point3, b: F.Point3, thickness: float,
                    inside: F.Point3, finish: str, meta: int, flags: str) -> list[int]:
    return [TR.right_triangle(_WedgeWriter(sink, piece), corner, a, b, thickness, finish=finish, meta=meta,
                              flags=flags, model=0, inside=inside)]


def _triangle(sink: SK.Sink, piece: str, tri: Sequence[F.Point3], thickness: float, inside: F.Point3, finish: str,
              meta: int, flags: str) -> list[int]:
    for i in range(TRI):
        if _square(tri[i], tri[(i + 1) % TRI], tri[(i + 2) % TRI]):
            return _right_triangle(sink, piece, tri[i], tri[(i + 1) % TRI], tri[(i + 2) % TRI], thickness, inside,
                                   finish, meta, flags)
    return sink.triangle(piece, tri[0], tri[1], tri[2], thickness, finish=finish, meta=meta, flags=flags,
                         inside=inside)


def _rect(sink: SK.Sink, piece: str, a: F.Point3, b: F.Point3, d: F.Point3, thickness: float, inside: F.Point3,
          finish: str, meta: int, flags: str) -> int:
    """The rectangle a, b, b + (d - a), d as a box slab on inside's side of its plane."""
    ab, ad = TR.sub(b, a), TR.sub(d, a)
    normal = TR.unit(TR.cross(ab, ad), MODULE)
    side = 1.0 if TR.dot(TR.sub(inside, a), normal) > 0 else -1.0
    shift = TR.add(TR.scale(ad, HALF), TR.scale(normal, side * thickness / 2))
    return sink.member(piece, TR.add(a, shift), TR.add(b, shift), TR.length(ad), thickness, finish=finish,
                       meta=meta, flags=flags, up=TR.scale(normal, side))


def _trapezoid(sink: SK.Sink, piece: str, q: Sequence[F.Point3], thickness: float, inside: F.Point3, finish: str,
               meta: int, flags: str) -> Optional[list[int]]:
    """A plane quad square at both ends of one side, as a box and at most one wedge; None for any other quad."""
    for i in range(QUAD):
        a, b, c, d = q[i], q[(i + 1) % QUAD], q[(i + 2) % QUAD], q[(i + 3) % QUAD]
        if not (_square(a, b, d) and _square(b, a, c)):
            continue
        ad, bc = TR.length(TR.sub(d, a)), TR.length(TR.sub(c, b))
        if TR.length(TR.cross(TR.sub(d, a), TR.sub(c, b))) > RIGHT_TOL * ad * bc:
            continue                                   # the two square sides aren't parallel: off its plane
        low = min(ad, bc)
        top_a = TR.add(a, TR.scale(TR.sub(d, a), low / ad))
        top_b = TR.add(b, TR.scale(TR.sub(c, b), low / bc))
        out = [_rect(sink, piece, a, b, top_a, thickness, inside, finish, meta, flags)]
        if bc - ad >= MIN_LEG:
            out += _right_triangle(sink, piece, top_b, c, top_a, thickness, inside, finish, meta, flags)
        elif ad - bc >= MIN_LEG:
            out += _right_triangle(sink, piece, top_a, d, top_b, thickness, inside, finish, meta, flags)
        return out
    return None


def slab_polygon(sink: SK.Sink, piece: str, points: Sequence[F.Point3], thickness: float, inside: F.Point3, *,
                 finish: str, meta: int, flags: str = "") -> list[int]:
    """A plane triangle or quad as a slab (module docstring)."""
    if len(points) == TRI:
        return _triangle(sink, piece, points, thickness, inside, finish, meta, flags)
    if len(points) != QUAD:
        raise ValueError("%s.slab_polygon: a triangle or a quad, got %d points" % (MODULE, len(points)))
    parts = _trapezoid(sink, piece, points, thickness, inside, finish, meta, flags)
    if parts is not None:
        return parts
    a, b, c, d = points
    if TR.length(TR.sub(c, a)) <= TR.length(TR.sub(d, b)):
        halves = ((a, b, c), (a, c, d))
    else:
        halves = ((a, b, d), (b, c, d))
    return [p for tri in halves for p in _triangle(sink, piece, tri, thickness, inside, finish, meta, flags)]


def face_course(sink: SK.Sink, piece: str, outer: Tuple[F.Point2, F.Point2], lo: Pair, hi: Pair, normal: F.Point2,
                thickness: float, *, finish: str, meta: int, flags: str = "") -> list[int]:
    """A vertical slab over outer between lo and hi (module docstring)."""
    o0, o1 = outer
    bottom, top = max(lo), min(hi)
    if top - bottom < MIN_LEG:
        raise ValueError("%s.face_course: the course %r..%r has no level core" % (MODULE, lo, hi))
    inside = TR.add(_at(_mid2(o0, o1), (bottom + top) * HALF), (-normal[0] * thickness, -normal[1] * thickness, 0.0))
    out = [_rect(sink, piece, _at(o0, bottom), _at(o1, bottom), _at(o0, top), thickness, inside, finish, meta, flags)]
    tris = []
    if lo[1] - lo[0] >= MIN_LEG:
        tris.append((_at(o0, lo[1]), _at(o0, lo[0]), _at(o1, lo[1])))
    elif lo[0] - lo[1] >= MIN_LEG:
        tris.append((_at(o1, lo[0]), _at(o1, lo[1]), _at(o0, lo[0])))
    if hi[0] - hi[1] >= MIN_LEG:
        tris.append((_at(o0, hi[1]), _at(o0, hi[0]), _at(o1, hi[1])))
    elif hi[1] - hi[0] >= MIN_LEG:
        tris.append((_at(o1, hi[0]), _at(o1, hi[1]), _at(o0, hi[0])))
    for corner, a, b in tris:
        out += _right_triangle(sink, piece, corner, a, b, thickness, inside, finish, meta, flags)
    return out


# ---------------------------------------------------------------------------------------------------- stone
def _courses(seg: EaveSegment, gaps: Sequence[Slice], above: float) -> list[Slice]:
    """The outer face's height bands from `above` over its bottom, once the gaps are taken out, bottom up."""
    out = []
    lo = (seg.bottom[0][2] + above, seg.bottom[1][2] + above)
    for g_lo, g_hi in sorted(gaps, key=lambda g: g[0][0]):
        out.append((lo, g_lo))
        lo = g_hi
    out.append((lo, (seg.top[0][2], seg.top[1][2])))
    return out


def _level(sink: SK.Sink, piece: str, seg: EaveSegment, courses: Sequence[Slice], finish: str, meta: int,
           flags: str) -> list[int]:
    """A level segment's courses as solid boxes (its plan a rectangle)."""
    bi, bo = seg.bottom_inner, seg.bottom
    out = []
    for lo, hi in courses:
        z = (lo[0] + hi[0]) * HALF
        p0 = _at(_mid2(bi[0][:2], bo[0][:2]), z)
        p1 = _at(_mid2(bi[1][:2], bo[1][:2]), z)
        out.append(sink.member(piece, p0, p1, seg.proj[0], hi[0] - lo[0], finish=finish, meta=meta, flags=flags))
    return out


def _check_corners(seg: EaveSegment) -> None:
    for m in seg.mitre:
        if _dot2(m, m) >= SQUARE_MITRE - RIGHT_TOL:
            raise ValueError("%s.stone: a corner at %r is square or sharper (the skin needs it wider)"
                             % (MODULE, seg.inner))


def _plates(sink: SK.Sink, piece: str, seg: EaveSegment, skin: float, finish: str, meta: int,
            flags: str) -> list[int]:
    """The underside (the whole bottom: it owns the bottom arris) and the top, inset skin from the outer face on the
    joints' mitres (the face owns the top arris)."""
    inset = [_add2(seg.bottom[e][:2], seg.mitre[e], -skin) for e in (0, 1)]
    under = (seg.bottom_inner[0], seg.bottom[0], seg.bottom[1], seg.bottom_inner[1])
    top = (seg.top_inner[0], _at(inset[0], seg.top[0][2]), _at(inset[1], seg.top[1][2]), seg.top_inner[1])
    out = []
    for quad, up in ((under, skin), (top, -skin)):
        c = TR.scale(TR.add(TR.add(quad[0], quad[1]), TR.add(quad[2], quad[3])), 1 / QUAD)
        out += slab_polygon(sink, piece, quad, skin, TR.add(c, (0.0, 0.0, up)), finish=finish, meta=meta,
                            flags=flags)
    return out


def _cuts(seg: EaveSegment, skin: float, length: float) -> Pair:
    """How far the face slab stops short of each end: skin * tan(half the turn) at a joint that turns outward (a
    corner), where square-ended slabs would overlap; 0 at a joint turning inward or under a part's least side."""
    t = ((seg.bottom[1][0] - seg.bottom[0][0]) / length, (seg.bottom[1][1] - seg.bottom[0][1]) / length)
    cut = (skin * max(0.0, -_dot2(seg.mitre[0], t)), skin * max(0.0, _dot2(seg.mitre[1], t)))
    return (cut[0] if cut[0] >= MIN_LEG else 0.0, cut[1] if cut[1] >= MIN_LEG else 0.0)


def _corner(sink: SK.Sink, piece: str, seg: EaveSegment, end: int, cut: float, skin: float, lo: float, hi: float,
            finish: str, meta: int, flags: str) -> list[int]:
    """The face slab's corner piece between its square end and the joint's mitre: a right-triangle prism standing
    from lo to hi (the course's narrower extent over the piece, so it never stands proud of the course)."""
    o = seg.bottom[end][:2]
    length = math.dist(seg.bottom[0][:2], seg.bottom[1][:2])
    t = ((seg.bottom[1][0] - seg.bottom[0][0]) / length, (seg.bottom[1][1] - seg.bottom[0][1]) / length)
    a = _add2(o, t, -cut if end == 1 else cut)
    zm = (lo + hi) * HALF
    c = _add2(a, seg.normal, -skin)
    return [TR.right_triangle(_WedgeWriter(sink, piece), _at(a, zm), _at(o, zm), _at(c, zm), hi - lo, finish=finish,
                              meta=meta, flags=flags, model=0)]


def stone(sink: SK.Sink, piece: str, seg: EaveSegment, *, skin: float, finish: str, meta: int,
          gaps: Sequence[Slice] = (), flags: str = "") -> list[int]:
    """The segment as stone (module docstring)."""
    if seg.level:
        return _level(sink, piece, seg, _courses(seg, gaps, 0.0), finish, meta, flags)
    _check_corners(seg)
    o0, o1 = seg.bottom[0][:2], seg.bottom[1][:2]
    length = math.dist(o0, o1)
    cut = _cuts(seg, skin, length)
    s0, s1 = cut[0] / length, 1.0 - cut[1] / length
    outer = (_add2(o0, _sub2(o1, o0), s0), _add2(o0, _sub2(o1, o0), s1))
    out = []
    for lo, hi in _courses(seg, gaps, skin):
        at_lo = (lo[0] + (lo[1] - lo[0]) * s0, lo[0] + (lo[1] - lo[0]) * s1)
        at_hi = (hi[0] + (hi[1] - hi[0]) * s0, hi[0] + (hi[1] - hi[0]) * s1)
        out += face_course(sink, piece, outer, at_lo, at_hi, seg.normal, skin, finish=finish, meta=meta, flags=flags)
        for end in (0, 1):
            if cut[end] > 0:
                low, high = max(lo[end], at_lo[end]), min(hi[end], at_hi[end])
                out += _corner(sink, piece, seg, end, cut[end], skin, low, high, finish, meta, flags)
    return out + _plates(sink, piece, seg, skin, finish, meta, flags)
