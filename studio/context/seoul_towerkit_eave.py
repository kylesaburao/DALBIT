#!/usr/bin/env python3
"""The shared tower kit's eave law (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 4): the one curve
every band and roof stone follows round an outline, and the one writer that turns its segments into parts (stone:
the band's, the collar's and the roof stone's). Pure Python 3, stdlib plus seoul_towers_rows (geometry) and the kit
modules. The band (seoul_towerkit_band.band_eave: BAND_H, BAND_PROUD, BAND_LIFT, BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS,
shared by the band, the collar's eave and the face query) and the roof stone (seoul_towerkit_roofstone:
ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP, EAVE_SEGS) are two presets of it.

Units: plan studs; z is above the street. The outline (a plain Outline, or a seoul_towerkit_form.Shape's points) is
counter-clockwise; it may be non-convex (a collar wrapping fins): a vertex turning left is convex, one turning right
is reflex, and no vertex is straight.

The law (b2's ruling with b3, 2026-11-10, for a Shape; a plain Outline is a Shape with every edge a main face)
- A corner is a chamfer face (kind FACE_CHAMFER) where the Shape has one, else a convex vertex between two main
  faces. A reflex vertex is no corner: it stands level (lift 0) and proj out on its plain mitre (no tip). A chamfer
  face's ends must be convex.
- A chamfer face is one segment, lifted the full lift and standing proj + tip out along its whole length (its ends on
  the mitres with the main faces beside it).
- Along each side the outer face stands `proj` out of the outline, its bottom at z and its top at z + h where it
  doesn't lift.
- At distance d from the nearer vertex, under `run`, the stone lifts by L = lift * e(d) and the face stands
  proj + tip * e(d) out, with the quarter-sine ease e(d) = 1 - cos(pi / 2 * (1 - d / run)): level where the lift
  starts (tangent to the straight run) and steepest at the vertex. e is 0 at d = run and 1 at the vertex.
  The distance is measured along a main face from its end vertex (a chamfer's end, or a vertex corner).
- The lift raises the whole slab, not its top alone: the outer face keeps the height h, from z + L to z + h + L (a
  parallelogram band along each segment), so a corner's tip is h thick with its soffit at z + lift. The underside
  (the soffit) rises with it from the wall line, where it stays at z so the stone meets the wall with no gap behind
  it, to the outer face's bottom at z + L: on each segment two plane triangles (soffit below).
- A Shape's main face too short for two runs shares the room: each run is clamped to half the face (the ease runs
  over L / 2, so the lift comes down to 0 at the face's middle).
- A plain Outline's side shorter than 2 * run (an outline whose chamfers are plain edges) follows the same law,
  truncated at its middle: the two corners' curves meet there at the law's value for half the side, so the cut stays
  lifted (lift * e(L / 2)) rather than dropping to the level run.
- A side with one corner end (its other end reflex) eases over min(run, L) from the corner, so it comes down to
  the plain projection at the reflex end; a side between two reflex vertices is one level segment.
- Each corner's curve is `segs` straight segments over min(run, L / 2) on each side of the corner (min(run, L) on a
  side with one corner); a side longer than 2 * run (than run, with one corner) has one level segment beside its
  curves.
- At a convex vertex both sides share one outer point on the bisector, proj + tip square out from each side (the
  mitre), lifted to z + h + lift; at a reflex vertex the shared point is proj square out from each side, at z + h.
  The top is level across the band's depth: a station's top-inner point is at its top-outer point's height, so the
  stone is h + L tall at the wall line.

API
    eave_ring(shape, z, h, proj, lift, run, tip, segs) -> list[EaveSegment]: the band round `shape` (a Shape or a
        plain Outline), its segments counter-clockwise from vertex 0 (the first segment starts at its first point).
        Consecutive segments share their end points exactly (the same tuples), round the closed ring. ValueError for
        an outline that isn't counter-clockwise or has a straight vertex or a convex corner sharper than square (a
        square corner builds: its two sides' segments meet on its mitre), a chamfer face with a reflex end, or a size
        out of range (h, proj, run > 0; lift, tip >= 0; segs >= 1).
    EaveSegment: one straight segment.
        side: the outline edge index it lies along (points[side] -> points[side + 1]);
        inner: (Point2, Point2) its two ends on the outline (where it meets the wall);
        bottom: (Point3, Point3) its outer face's bottom at its two ends (at z + the lift there: the soffit's outer
            edge);
        top: (Point3, Point3) its outer face's top at its two ends (z + h + the lift there);
        proj: (float, float) and lift: (float, float) the projection and lift at its two ends;
        top_inner, bottom_inner: (Point3, Point3) the inner (wall) edge's top and bottom at its two ends (the bottom
            at z: the soffit's inner edge);
        normal: Point2, the outward plan normal of its outer face;
        mitre: (Point2, Point2) at each end, the joint's mitre vector (n_a + n_b) / (1 + n_a . n_b) of the two outer
            faces meeting there: an end's outer point less t * mitre lies t square inside both faces;
        level: True for a level run (no lift, projection proj at both ends): a solid prism in stone().
        quad(end) -> (bottom-inner, bottom-outer, top-outer, top-inner) at end 0 or 1: the station's section, its
            bottom sloping with the soffit.
        Segment k's end 1 equals segment k + 1's end 0 in inner, bottom, top, top_inner, bottom_inner and mitre.
    eave_ease(d, run) -> float: e(d) above.
    soffit(seg) -> list[(Point3, Point3, Point3)]: the segment's underside as plane triangles (a level segment's, or a
        flat one's, the same split of its plane quad): the quad (bottom_inner[0], bottom[0], bottom[1],
        bottom_inner[1]) cut on a diagonal: the outer edge's triangle takes the inner point that leans its plane's
        upward normal furthest in from the face (so the plate's edge, square to it, never leans out past the face,
        and the triangle never lies in the face's bottom plane, level across the face's depth).
    split(seg, t) -> (EaveSegment, EaveSegment): seg cut at the share t (0 < t < 1) of its length, every field
        interpolated along its straight lines; the halves share the cut exactly, and its mitre there is straight (the
        segment's own normal). For a break in a ring at a point inside a segment.
    stone(sink, piece, seg, *, skin, finish, underside, meta, component, gaps=(), flags="", breaks=()) -> list[int]:
        the shared segment-to-parts writer: every eave ring's segments (the band's, the collar's, the roof stone's)
        become parts here. `meta` is the caller's Meta index for `component` (its Meta component), which stone names
        in its refusals; `underside` is the underside's finish (the soffit), `finish` the rest.
        A level segment is solid: an underside plate skin thick, then each course a prism over the segment's plan quad
        (its ends on the joints: a rectangle one box, a reflex vertex's mitred end a box and a wedge).
        Any other is a closed skin `skin` thick, laid inward from its surfaces: the outer face in courses (vertical
        slabs: a box and at most two right-triangle wedges each), the underside as a plate under the whole segment
        (soffit(seg): one slab where its quad is plane, else one per triangle), the top as a plate inset by `skin`
        from the outer face on the ends' mitres (the face owns the top arris). Where the soffit is flat (no lift at
        either end) the plate owns the bottom arris and the face starts `skin` above it; where it slopes up to the
        lifted face the face owns the bottom arris (its courses start on it) and the plate's edge lies inside it,
        except a corner prism at an end with no lift, which stands on the plate there. Where the soffit's outer
        triangle leans out past the face (an acute bottom arris, on steep, skewed segments by a short run) the
        segment's skin is thinned (to MIN_LEG times its plane's slope over the lean, at least ACUTE_MIN_SKIN), so
        neither the plate nor the face stands proud of the other's surface by more than about MIN_LEG.
        Each end is built on a mitre: the joint's (seg.mitre) where the joint turns outward, the end's station line
        (its outer point to its inner one) where it turns inward or at a break, so a level neighbour's prism and this
        skin meet on one line. At an end whose mitre's point skin in lies inside the segment (a corner) the face slab
        stops skin * tan(half the turn) short and a right-triangle prism fills it to the mitre; where that point lies
        past the end (a joint turning inward, a reflex vertex) the face slab ends square at the outer point and a
        right-triangle prism fills its half of the corner between the two slabs out to the mitre. Each prism is level
        over the course's narrower extent there, so where the course slopes it falls short of the sloping edge by at
        most its length times the slope. The back, on the outline, is the wall's up to the level top (z + h, the
        wall's top, top_inner less the lift); over it, where the stone lifts, a back plate skin thick, its face
        COPLANAR_SET out from the wall line, closes the stone from the level top to the top plate's underside there
        (a triangle from where that underside crosses the level top, near an end with little lift), so the lifted
        stone stays solid from its outer face back to the wall line, its top rising with the lift, with no opening
        behind it at a step.
        `gaps`: ((lo0, lo1), (hi0, hi1)) height bands of the outer face left open (the band's brass line sits in
        one); the courses fill the rest of the face. `breaks`: the ends (0, 1) where the ring breaks (no neighbour is
        built): each is closed by an end plate, the end's quad (seg.quad) as a slab skin thick standing out of it, with
        a triangle beside it over the sloping soffit plate's end where that leans behind the wall line.
        Visible faces are exact; the skins lap inside the stone at their folds. ValueError for a segment too short
        for its corners' skin (the two face cuts would meet) or a break end other than 0 or 1.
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
import seoul_towers_values as TV  # noqa: E402

Pair = Tuple[float, float]
Slice = Tuple[Pair, Pair]          # ((lo0, lo1), (hi0, hi1)): a height band at a segment's two ends
Quad3 = Tuple[F.Point3, F.Point3, F.Point3, F.Point3]
QUAD = 4
TRI = 3
HALF = 0.5
TOL = 1e-9                         # studs: float agreement (a quad this close to its plane is plane)
QUARTER_TURN = math.pi / 2         # the ease's quarter sine
RIGHT_TOL = TR.RIGHT_TOL           # legs' unit dot product at most this: square
MIN_LEG = TR.MIN_LEG               # a wedge side under this is degenerate
ACUTE_MIN_SKIN = 2 * MIN_LEG       # the thinnest skin an acute arris's segment takes
SQUARE_MITRE = 2.0                 # |mitre|^2 = 2 / (1 + cos) of the faces' turn: 2 at a square corner
STRAIGHT_TOL = TR.RIGHT_TOL        # a vertex whose unit turn (sine) is at most this is straight
SET = TV.SET                       # Kit.Detail.COPLANAR_SET: the back plate's face off the wall line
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


def _check(outline: F.Outline, h: float, proj: float, lift: float, run: float, tip: float,
           segs: int) -> list[bool]:
    """Refuses sizes out of range, a clockwise outline or a straight vertex; returns which vertices are convex."""
    if h <= 0 or proj <= 0 or run <= 0 or lift < 0 or tip < 0 or segs < 1:
        raise ValueError("%s.eave_ring: sizes out of range (h %r, proj %r, run %r > 0; lift %r, tip %r >= 0; segs %r "
                         ">= 1)" % (MODULE, h, proj, run, lift, tip, segs))
    n = len(outline)
    if n < F.MIN_POINTS or F.signed_area(outline) <= 0:
        raise ValueError("%s.eave_ring: the outline must be counter-clockwise with at least %d points"
                         % (MODULE, F.MIN_POINTS))
    convex = []
    for i in range(n):
        a, b, c = outline[i - 1], outline[i], outline[(i + 1) % n]
        turn = _cross2(_sub2(b, a), _sub2(c, b)) / (math.dist(a, b) * math.dist(b, c))
        if abs(turn) <= STRAIGHT_TOL:
            raise ValueError("%s.eave_ring: the outline doesn't turn at vertex %d" % (MODULE, i))
        if turn > 0 and _dot2(_sub2(b, a), _sub2(c, b)) < -STRAIGHT_TOL * math.dist(a, b) * math.dist(b, c):
            raise ValueError("%s.eave_ring: the outline's corner at vertex %d is sharper than square" % (MODULE, i))
        convex.append(turn > 0)
    return convex


def _side_stations(p: F.Point2, q: F.Point2, n: F.Point2, proj: float, lift: float, run: float, tip: float,
                   segs: int, clamp: bool, ends: Tuple[bool, bool]) -> list[_Station]:
    """The stations strictly inside side p -> q, in order (the caller adds the vertices). ends: whether each end is
    a corner. A side with two corners too short for two runs truncates the law at its middle, or with clamp eases over
    half the side instead (a Shape's main face); a side with one corner eases over min(run, its length), so it comes
    down to the plain projection at its other end."""
    length = math.dist(p, q)
    t = ((q[0] - p[0]) / length, (q[1] - p[1]) / length)

    def station(s: float, d: float, ease_run: float) -> _Station:
        e = eave_ease(d, ease_run)
        inner = _add2(p, t, s)
        return _Station(inner, _add2(inner, n, proj + tip * e), proj + tip * e, lift * e)

    if ends[0] != ends[1]:
        reach = min(run, length)
        ds = [reach * j / segs for j in range(1, segs + 1 if run < length else segs)]
        out = [station(d if ends[0] else length - d, d, reach) for d in ds]
        return out if ends[0] else out[::-1]
    if not ends[0]:
        return []
    long_side = 2 * run < length
    reach = run if long_side else length / 2
    ease_run = reach if clamp else run
    out = [station(reach * j / segs, reach * j / segs, ease_run) for j in range(1, segs + 1)]
    for j in range(0 if long_side else 1, segs):   # a long side's level run ends at a new station
        d = reach * (segs - j) / segs
        out.append(station(length - d, d, ease_run))
    return out


def _corners(outline: F.Outline, normals: Sequence[F.Point2], convex: Sequence[bool], proj: float, lift: float,
             tip: float) -> list[_Station]:
    """Each vertex's station: a convex vertex lifted and proj + tip out on the mitre, a reflex one level and proj out
    on its plain mitre."""
    out = []
    for i, p in enumerate(outline):
        m = _mitre(normals[i - 1], normals[i])
        out.append(_Station(p, _add2(p, m, proj + tip), proj + tip, lift) if convex[i]
                   else _Station(p, _add2(p, m, proj), proj, 0.0))
    return out


def eave_ring(shape: Union[F.Shape, F.Outline], z: float, h: float, proj: float, lift: float, run: float, tip: float,
              segs: int) -> list[EaveSegment]:
    """The eave band's segments round a Shape or a plain outline (module docstring)."""
    is_shape = isinstance(shape, F.Shape)
    outline = shape.points if isinstance(shape, F.Shape) else tuple(shape)
    chamfers = [k == F.FACE_CHAMFER for k in shape.kinds] if isinstance(shape, F.Shape) else [False] * len(outline)
    convex = _check(outline, h, proj, lift, run, tip, segs)
    n = len(outline)
    for i in range(n):
        if chamfers[i] and not (convex[i] and convex[(i + 1) % n]):
            raise ValueError("%s.eave_ring: chamfer face %d has a reflex end" % (MODULE, i))
    normals = [F.edge_normal(outline[i], outline[(i + 1) % n]) for i in range(n)]
    corners = _corners(outline, normals, convex, proj, lift, tip)
    spans: list[Tuple[int, _Station, _Station]] = []
    for i in range(n):
        ends = (convex[i], convex[(i + 1) % n])
        inside = [] if chamfers[i] else _side_stations(outline[i], outline[(i + 1) % n], normals[i], proj, lift, run,
                                                       tip, segs, is_shape, ends)
        line = [corners[i]] + inside + [corners[(i + 1) % n]]
        spans += [(i, line[k], line[k + 1]) for k in range(len(line) - 1)]
    faces = [F.edge_normal(a.outer, b.outer) for _, a, b in spans]
    joints = [_mitre(faces[k - 1], faces[k]) for k in range(len(spans))]   # joints[k]: segment k's start
    points: dict[int, Quad3] = {}

    def at(s: _Station) -> Quad3:
        if id(s) not in points:
            top = z + h + s.lift
            points[id(s)] = (_at(s.inner, z), _at(s.outer, z + s.lift), _at(s.outer, top), _at(s.inner, top))
        return points[id(s)]

    out = []
    for k, (side, a, b) in enumerate(spans):
        pa, pb = at(a), at(b)
        level = a.lift == 0 and b.lift == 0 and a.proj == proj and b.proj == proj
        out.append(EaveSegment(side, (a.inner, b.inner), (pa[1], pb[1]), (pa[2], pb[2]), (a.proj, b.proj),
                               (a.lift, b.lift), (pa[3], pb[3]), (pa[0], pb[0]), faces[k],
                               (joints[k], joints[(k + 1) % len(spans)]), level))
    return out


def _lerp3(a: F.Point3, b: F.Point3, t: float) -> F.Point3:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def split(seg: EaveSegment, t: float) -> Tuple[EaveSegment, EaveSegment]:
    """seg cut at the share t of its length (module docstring)."""
    if not 0.0 < t < 1.0:
        raise ValueError("%s.split: the share %r isn't inside the segment" % (MODULE, t))

    def cut(pair: Tuple[F.Point3, F.Point3]) -> F.Point3:
        return _lerp3(pair[0], pair[1], t)

    inner = (seg.inner[0][0] + (seg.inner[1][0] - seg.inner[0][0]) * t,
             seg.inner[0][1] + (seg.inner[1][1] - seg.inner[0][1]) * t)
    proj = seg.proj[0] + (seg.proj[1] - seg.proj[0]) * t
    lift = seg.lift[0] + (seg.lift[1] - seg.lift[0]) * t
    b, tp, ti, bi = cut(seg.bottom), cut(seg.top), cut(seg.top_inner), cut(seg.bottom_inner)
    straight = _mitre(seg.normal, seg.normal)
    first = EaveSegment(seg.side, (seg.inner[0], inner), (seg.bottom[0], b), (seg.top[0], tp), (seg.proj[0], proj),
                        (seg.lift[0], lift), (seg.top_inner[0], ti), (seg.bottom_inner[0], bi), seg.normal,
                        (seg.mitre[0], straight), seg.level)
    second = EaveSegment(seg.side, (inner, seg.inner[1]), (b, seg.bottom[1]), (tp, seg.top[1]), (proj, seg.proj[1]),
                         (lift, seg.lift[1]), (ti, seg.top_inner[1]), (bi, seg.bottom_inner[1]), seg.normal,
                         (straight, seg.mitre[1]), seg.level)
    return first, second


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
    return [p for tri in _halves(points) for p in _triangle(sink, piece, tri, thickness, inside, finish, meta, flags)]


def _halves(q: Sequence[F.Point3]) -> Tuple[Tuple[F.Point3, F.Point3, F.Point3], Tuple[F.Point3, F.Point3, F.Point3]]:
    """A quad's two triangles, cut on its shorter diagonal (slab_polygon's split of a quad off its plane)."""
    a, b, c, d = q
    if TR.length(TR.sub(c, a)) <= TR.length(TR.sub(d, b)):
        return (a, b, c), (a, c, d)
    return (a, b, d), (b, c, d)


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


def _lean(a: F.Point3, b: F.Point3, c: F.Point3, normal: F.Point2) -> float:
    """How far the upward unit normal of the plane a, b, c leans out along the plan normal (negative: in)."""
    n = TR.unit(TR.cross(TR.sub(b, a), TR.sub(c, a)), MODULE)
    sign = 1.0 if n[2] > 0 else -1.0
    return sign * (n[0] * normal[0] + n[1] * normal[1])


def soffit(seg: EaveSegment) -> list[Tuple[F.Point3, F.Point3, F.Point3]]:
    """The underside as plane triangles (module docstring): the outer edge's triangle takes the inner point that leans
    its plane furthest in."""
    i0, o0, o1, i1 = seg.bottom_inner[0], seg.bottom[0], seg.bottom[1], seg.bottom_inner[1]
    if _lean(o0, o1, i1, seg.normal) <= _lean(o0, o1, i0, seg.normal):
        return [(o0, o1, i1), (i0, o0, i1)]
    return [(i0, o0, o1), (i0, o1, i1)]


def _acute_skin(seg: EaveSegment, skin: float) -> float:
    """The skin a lifted segment is built with: `skin`, or where its soffit's outer triangle leans out past the face
    (an acute bottom arris: steep, skewed segments by a short run), thin enough that neither the plate (square to the
    soffit) nor the face course (level across its depth) stands proud of the other's surface by more than MIN_LEG."""
    tri = next(t for t in soffit(seg) if seg.bottom[0] in t and seg.bottom[1] in t)
    lean = _lean(tri[0], tri[1], tri[2], seg.normal)
    if lean <= 0:
        return skin
    n = TR.unit(TR.cross(TR.sub(tri[1], tri[0]), TR.sub(tri[2], tri[0])), MODULE)
    return min(skin, max(ACUTE_MIN_SKIN, MIN_LEG * abs(n[2]) / lean))


def _plane_quad(q: Sequence[F.Point3]) -> bool:
    """Whether a quad's fourth point lies in its first three's plane."""
    n = TR.unit(TR.cross(TR.sub(q[1], q[0]), TR.sub(q[2], q[0])), MODULE)
    return abs(TR.dot(TR.sub(q[3], q[0]), n)) <= TOL


def _quad_at(seg: EaveSegment, z: float) -> list[F.Point3]:
    """The segment's plan quad (inner start, outer start, outer end, inner end) at height z."""
    return [_at(seg.bottom_inner[0][:2], z), _at(seg.bottom[0][:2], z), _at(seg.bottom[1][:2], z),
            _at(seg.bottom_inner[1][:2], z)]


def _prism(sink: SK.Sink, piece: str, seg: EaveSegment, lo: float, hi: float, finish: str, meta: int,
           flags: str) -> list[int]:
    """The segment's plan quad standing from lo to hi (seoul_towerkit_eave.slab_polygon, its ends on the joints)."""
    quad = _quad_at(seg, lo)
    c = TR.scale(TR.add(TR.add(quad[0], quad[1]), TR.add(quad[2], quad[3])), 1 / QUAD)
    return slab_polygon(sink, piece, quad, hi - lo, TR.add(c, (0.0, 0.0, hi - lo)), finish=finish, meta=meta,
                        flags=flags)


def _level(sink: SK.Sink, piece: str, seg: EaveSegment, skin: float, gaps: Sequence[Slice], finish: str,
           underside: str, meta: int, flags: str) -> list[int]:
    """A level segment: the underside plate, then each course a prism over the plan quad."""
    z = seg.bottom[0][2]
    out = _prism(sink, piece, seg, z, z + skin, underside, meta, flags)
    for lo, hi in _courses(seg, gaps, skin):
        out += _prism(sink, piece, seg, lo[0], hi[0], finish, meta, flags)
    return out


def _station_mitre(seg: EaveSegment, end: int) -> F.Point2:
    """The mitre vector along the end's station line (its outer point to its inner one): m . normal = 1."""
    u = _sub2(seg.bottom_inner[end][:2], seg.bottom[end][:2])
    k = 1.0 / _dot2(u, seg.normal)
    return (u[0] * k, u[1] * k)


def _beyond(m: F.Point2, t: F.Point2, end: int) -> float:
    """How far past the end (along the segment, outward from it) the mitre m's point skin in lies, per unit skin:
    negative at a corner turning outward (the face slab stops short), positive at one turning inward."""
    return _dot2(m, t) if end == 0 else -_dot2(m, t)


def _end_mitres(seg: EaveSegment, t: F.Point2, skin: float, breaks: Sequence[int]) -> Tuple[F.Point2, F.Point2]:
    """The mitre each end is built on: the station line at a break or a joint turning inward (where a level
    neighbour ends on it), else the joint's mitre."""
    out = []
    for e in (0, 1):
        inward = skin * _beyond(seg.mitre[e], t, e) >= MIN_LEG
        out.append(_station_mitre(seg, e) if e in breaks or inward else seg.mitre[e])
    return out[0], out[1]


def _top_quad(seg: EaveSegment, skin: float, mitres: Tuple[F.Point2, F.Point2]) -> Quad3:
    """The top plate's quad: the wall line's top edge and the top outer edge inset skin on the ends' mitres."""
    inset = [_add2(seg.bottom[e][:2], mitres[e], -skin) for e in (0, 1)]
    return (seg.top_inner[0], _at(inset[0], seg.top[0][2]), _at(inset[1], seg.top[1][2]), seg.top_inner[1])


def _plates(sink: SK.Sink, piece: str, seg: EaveSegment, skin: float, mitres: Tuple[F.Point2, F.Point2],
            finish: str, underside: str, meta: int, flags: str) -> list[int]:
    """The underside (the whole bottom, in `underside`: it owns the bottom arris) and the top, inset skin from the
    outer face on the ends' mitres (the face owns the top arris)."""
    under = (seg.bottom_inner[0], seg.bottom[0], seg.bottom[1], seg.bottom_inner[1])
    top = _top_quad(seg, skin, mitres)
    pieces: list[Tuple[Sequence[F.Point3], float, str]] = [(top, -skin, finish)]
    if _plane_quad(under):
        pieces.append((under, skin, underside))
    else:
        pieces += [(tri, skin, underside) for tri in soffit(seg)]
    out = []
    for poly, up, fin in pieces:
        c = TR.scale(tuple(map(sum, zip(*poly))), 1 / len(poly))
        out += slab_polygon(sink, piece, poly, skin, TR.add(c, (0.0, 0.0, up)), finish=fin, meta=meta, flags=flags)
    return out


def _back(sink: SK.Sink, piece: str, seg: EaveSegment, skin: float, mitres: Tuple[F.Point2, F.Point2], finish: str,
          meta: int, flags: str) -> list[int]:
    """The lifted stone's back over the wall's top (module docstring): a plate skin thick, its face SET out from the
    wall line (off the plane of the top plate's inner edge, which laps past the segment's ends where it slopes), from
    the level top up to the top plate's underside there (skin under the top along the normal of the plate's triangle
    on the inner edge); a triangle from where that underside crosses the level top where it dips under it."""
    top = _top_quad(seg, skin, mitres)
    tri = next(t for t in _halves(top) if top[0] in t and top[3] in t)
    normal = TR.unit(TR.cross(TR.sub(tri[1], tri[0]), TR.sub(tri[2], tri[0])), MODULE)
    drop = skin / max(abs(normal[2]), TR.UNIT_EPS)
    level = seg.top_inner[0][2] - seg.lift[0]
    hs = [seg.top_inner[e][2] - drop for e in (0, 1)]
    if max(hs) - level < MIN_LEG:
        return []
    wall = F.edge_normal(seg.inner[0], seg.inner[1])
    i0, i1 = _add2(seg.inner[0], wall, SET), _add2(seg.inner[1], wall, SET)
    pts: list[F.Point3]
    if min(hs) - level >= MIN_LEG:
        pts = [_at(i0, level), _at(i1, level), _at(i1, hs[1]), _at(i0, hs[0])]
    else:
        lo, hi = (0, 1) if hs[0] < hs[1] else (1, 0)
        ends = (i0, i1)
        x = _add2(ends[lo], _sub2(ends[hi], ends[lo]), (level - hs[lo]) / (hs[hi] - hs[lo]))
        if math.dist(x, ends[hi]) < MIN_LEG:
            return []
        pts = [_at(x, level), _at(ends[hi], level), _at(ends[hi], hs[hi])]
    c = TR.scale(tuple(map(sum, zip(*pts))), 1 / len(pts))
    inside = TR.add(c, (wall[0] * skin, wall[1] * skin, 0.0))
    return slab_polygon(sink, piece, pts, skin, inside, finish=finish, meta=meta, flags=flags)


def _corner(sink: SK.Sink, piece: str, seg: EaveSegment, end: int, m: F.Point2, t: F.Point2, skin: float,
            lo: float, hi: float, finish: str, meta: int, flags: str) -> list[int]:
    """The right-triangle prism, lo to hi (level over the course's narrower extent there, so it never stands proud),
    closing the face slab's end on the end's mitre m. At an end turning outward it lies inside the segment, from the
    slab's square end (stopped skin * |m . t| short) to the mitre; at one turning inward it lies past the end, from
    the slab's square end at the outer point to the mitre (its half of the corner between the two slabs)."""
    o = seg.bottom[end][:2]
    sign = 1.0 if end == 0 else -1.0
    zm = (lo + hi) * HALF
    c = _add2(o, m, -skin)
    if _beyond(m, t, end) < 0:
        a = _add2(o, t, sign * skin * -_beyond(m, t, end))
        right = _add2(a, seg.normal, -skin)
        return [TR.right_triangle(_WedgeWriter(sink, piece), _at(a, zm), _at(o, zm), _at(right, zm), hi - lo,
                                  finish=finish, meta=meta, flags=flags, model=0)]
    right = _add2(o, seg.normal, -skin)
    return [TR.right_triangle(_WedgeWriter(sink, piece), _at(right, zm), _at(o, zm), _at(c, zm), hi - lo,
                              finish=finish, meta=meta, flags=flags, model=0)]


def _end_plate(sink: SK.Sink, piece: str, seg: EaveSegment, end: int, t: F.Point2, skin: float, finish: str,
               meta: int, flags: str) -> list[int]:
    """A break's end plate: the end's quad (on its station line) as a slab skin thick standing out of the end, and
    where the sloping soffit plate leans behind the wall line there, a triangle on the same plane over the plate's
    end behind it (so the plate's end is never left bare beside a face in the break's plane)."""
    quad = seg.quad(end)
    away = -skin if end == 0 else skin
    polys: list[Sequence[F.Point3]] = [quad]
    behind = _behind_wall(seg, end, skin)
    if behind is not None:
        polys.append(behind)
    out = []
    for poly in polys:
        c = TR.scale(tuple(map(sum, zip(*poly))), 1 / len(poly))
        out += slab_polygon(sink, piece, poly, skin, TR.add(c, (t[0] * away, t[1] * away, 0.0)), finish=finish,
                            meta=meta, flags=flags)
    return out


def _behind_wall(seg: EaveSegment, end: int, skin: float) -> Optional[Tuple[F.Point3, F.Point3, F.Point3]]:
    """The end face of the soffit plate behind the wall line at an end, in the end's station plane: the triangle from
    the inner bottom point to the plate's top corner (skin along its normal) and up the wall line to the plate's top;
    None where the plate doesn't lean MIN_LEG behind the wall."""
    i, o = seg.bottom_inner[end], seg.bottom[end]
    tri = next(t for t in soffit(seg) if i in t and o in t)
    n = TR.unit(TR.cross(TR.sub(tri[1], tri[0]), TR.sub(tri[2], tri[0])), MODULE)
    n = n if n[2] > 0 else TR.scale(n, -1.0)
    if -skin * (n[0] * seg.normal[0] + n[1] * seg.normal[1]) < MIN_LEG:
        return None
    u = TR.unit((o[0] - i[0], o[1] - i[1], 0.0), MODULE)
    across = (-u[1], u[0], 0.0)                          # the station plane's plan normal
    lean = TR.scale(n, skin)
    lean = TR.sub(lean, TR.scale(across, TR.dot(lean, across)))
    return (i, TR.add(i, lean), (i[0], i[1], i[2] + skin / n[2]))


def stone(sink: SK.Sink, piece: str, seg: EaveSegment, *, skin: float, finish: str, underside: str, meta: int,
          component: str, gaps: Sequence[Slice] = (), flags: str = "", breaks: Sequence[int] = ()) -> list[int]:
    """The segment as stone (module docstring)."""
    for e in breaks:
        if e not in (0, 1):
            raise ValueError("%s.stone (%s %s): break end %r isn't 0 or 1" % (MODULE, piece, component, e))
    if seg.level:
        return _level(sink, piece, seg, skin, gaps, finish, underside, meta, flags)
    skin = _acute_skin(seg, skin)
    o0, o1 = seg.bottom[0][:2], seg.bottom[1][:2]
    length = math.dist(o0, o1)
    t = ((o1[0] - o0[0]) / length, (o1[1] - o0[1]) / length)
    mitres = _end_mitres(seg, t, skin, breaks)
    cut = [skin * max(0.0, -_beyond(mitres[e], t, e)) for e in (0, 1)]
    cut = [c if c >= MIN_LEG else 0.0 for c in cut]
    if cut[0] + cut[1] >= length - MIN_LEG:
        raise ValueError("%s.stone (%s %s): side %d's segment at %r is too short for its corners' skin"
                         % (MODULE, piece, component, seg.side, seg.inner))
    s0, s1 = cut[0] / length, 1.0 - cut[1] / length
    outer = (_add2(o0, _sub2(o1, o0), s0), _add2(o0, _sub2(o1, o0), s1))
    fill = [skin * abs(_beyond(mitres[e], t, e)) >= MIN_LEG for e in (0, 1)]
    out = []
    courses = _courses(seg, gaps, 0.0 if max(seg.lift) > 0 else skin)
    for c, (lo, hi) in enumerate(courses):
        at_lo = (lo[0] + (lo[1] - lo[0]) * s0, lo[0] + (lo[1] - lo[0]) * s1)
        at_hi = (hi[0] + (hi[1] - hi[0]) * s0, hi[0] + (hi[1] - hi[0]) * s1)
        out += face_course(sink, piece, outer, at_lo, at_hi, seg.normal, skin, finish=finish, meta=meta, flags=flags)
        for e in (0, 1):
            if fill[e]:
                # on a flat soffit's end (no lift there) the plate owns the bottom skin: the prism stands on it
                lap = skin if c == 0 and seg.lift[e] == 0 and max(seg.lift) > 0 else 0.0
                low, high = max(lo[e], at_lo[e]) + lap, min(hi[e], at_hi[e])
                out += _corner(sink, piece, seg, e, mitres[e], t, skin, low, high, finish, meta, flags)
    out += _plates(sink, piece, seg, skin, mitres, finish, underside, meta, flags)
    out += _back(sink, piece, seg, skin, mitres, finish, meta, flags)
    for e in breaks:
        out += _end_plate(sink, piece, seg, e, t, skin, finish, meta, flags)
    return out
