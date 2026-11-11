#!/usr/bin/env python3
"""The shared tower kit's pagoda roof stone (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 13): the
eave law's roof preset (seoul_towerkit_eave.eave_ring with ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_LIFT, ROOF_LIFT_RUN,
ROOF_TIP, EAVE_SEGS), wrapping fins' footprints. Writes through a seoul_towerkit_sink.Sink (piece PIECE_ROOFSTONE):
the stone in STONE, structural; the bronze edge in BRONZE. Pure Python 3, stdlib plus the kit modules.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

What it builds
- The ring: eave_ring(outline, z, ROOF_STONE_T, proj, ROOF_LIFT, run, ROOF_TIP, EAVE_SEGS), its underside flat at z,
  its inner side on the outline, its top following the segments' top line (z + ROOF_STONE_T on the flat, lifting at
  every vertex of the outline). Each segment is a solid from z up to its top line:
  - a flat, rectangular segment: one box (cut round the wraps' spans);
  - a lifted segment: its plan quad as two horizontal triangles up to its lower end's top (the body), and over that
    a cap up to its top line. When both its end edges stand square to the side: a wedge over the part as deep as its
    shallower end, and a triangle in the top line's plane over the rest (the tip's growth) as a slab reaching down to
    the body's top, which passes into the body or the next, higher segment, never into the air (ValueError if a
    segment rises more than the stone is thick at its lower end). The segment ending at a vertex's miter: its top as
    two triangles and its outer face above the body as a vertical triangle, each CAP_SKIN thick (a slab there would
    lean out past the tip), closing the stone against the shaft.
- The wraps: for each footprint in `wraps` (a fin's FinOut.footprint), the side whose line holds its back edge; the
  ring there is replaced by a flat U round it at the same projection: two legs proj wide beside the fin from the
  outline to its front, and a front proj deep across the fin and the legs, all z to z + ROOF_STONE_T (no wrap face
  lies in a fin's side planes, so a fin leaning into the front doesn't z-fight). The ring's flat boxes stop
  at the U's ends, so ring and wrap meet face to face at shared points. The lift stays at the outline's own corners:
  the run is the smaller of ROOF_LIFT_RUN and the flat side left between each wrap and its side's ends (a NOTE on
  stderr names a shortened run); a wrap that doesn't fit on its side raises ValueError (leave that fin out of
  `wraps` where it hides inside the ring).
- The bronze edge on the lifted top (item 9): EDGE_BRONZE_H tall, EDGE_BRONZE_D deep, on the stone's top along its
  outer edge over every lifted segment, its outer face flush with the stone's.
- The cool-white eave line is returned, not built (the show builds it, item 14).

Callers pass the outline and the footprints at the stone's top (z + ROOF_STONE_T) on a leaning shaft, so the shaft and
the fins lean into the stone rather than away from it.

API
    roof_stone(sink, outline, z, *, wraps=(), proj=None) -> RoofStoneOut. proj overrides ROOF_STONE_PROJ (the crown's
        tiers pass CROWN_ROOF_PROJ; an addition to kit.md's signature).
    RoofStoneOut(parts, run, corners, eave_line):
        parts: the Parts indices written;
        run: the lift run the ring used;
        corners: the lifted top-outer point at each outline vertex, in outline order;
        eave_line: the closed polyline of the stone's top-outer points round the ring and its wraps, as show Nodes
            (point, outward plan normal), counter-clockwise, its first node repeated last.

The suite: python3 studio/context/tests/seoul_towerkit_roofstone_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Optional, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

COMPONENT_STONE = "roof_stone"       # the stone's Meta component
COMPONENT_EDGE = "roof_stone_edge"   # the bronze edge's
FLAGS = SR.FLAG_STRUCTURAL           # stone and its trim are structure, locked
UP = (0.0, 0.0, 1.0)
NOTE = "NOTE seoul_towerkit_roofstone: %s"
TOL = SC.COPLANAR_TOL                # studs: two points this close are one (Kit.Detail.COPLANAR_TOL)
CAP_SKIN = V.MIN_SIZE                # a miter cap's plates and fascia: the thinnest part, so none leans out


@dataclass(frozen=True)
class RoofStoneOut:
    parts: tuple[int, ...]
    run: float
    corners: tuple[F.Point3, ...]
    eave_line: list[SH.Node]


@dataclass(frozen=True)
class Side:
    """An outline edge's frame: s along it from its start, n out of it (plan)."""
    a: F.Point2
    u: F.Point2
    n: F.Point2
    length: float

    @staticmethod
    def of(outline: F.Outline, i: int) -> "Side":
        a, b = outline[i], outline[(i + 1) % len(outline)]
        length = math.dist(a, b)
        return Side(a, ((b[0] - a[0]) / length, (b[1] - a[1]) / length), F.edge_normal(a, b), length)

    def s(self, p: Sequence[float]) -> float:
        return (p[0] - self.a[0]) * self.u[0] + (p[1] - self.a[1]) * self.u[1]

    def d(self, p: Sequence[float]) -> float:
        return (p[0] - self.a[0]) * self.n[0] + (p[1] - self.a[1]) * self.n[1]

    def at(self, s: float, d: float, z: float) -> F.Point3:
        return (self.a[0] + self.u[0] * s + self.n[0] * d, self.a[1] + self.u[1] * s + self.n[1] * d, z)

    @property
    def yaw(self) -> float:
        return math.degrees(math.atan2(self.u[1], self.u[0]))


@dataclass(frozen=True)
class Wrap:
    """A footprint on side `side`: its back from s0 to s1 along the side, its front `depth` out."""
    side: int
    s0: float
    s1: float
    depth: float


# ---------------------------------------------------------------------------------------------------- wraps and run
def find_wrap(sides: Sequence[Side], footprint: F.Outline) -> Wrap:
    """The side whose line holds the footprint's back edge, and the footprint in that side's frame."""
    for j, side in enumerate(sides):
        on = [p for p in footprint if abs(side.d(p)) <= TOL]
        if len(on) >= 2 and all(side.d(p) >= -TOL for p in footprint):
            s = [side.s(p) for p in on]
            if min(s) >= -TOL and max(s) <= side.length + TOL:
                return Wrap(j, min(s), max(s), max(side.d(p) for p in footprint))
    raise ValueError("seoul_towerkit_roofstone: footprint %r has no back edge on the outline" % (footprint,))


def lift_run(sides: Sequence[Side], wraps: Sequence[Wrap], proj: float) -> float:
    """ROOF_LIFT_RUN, shortened to the flat side each wrap leaves before its side's ends."""
    run = V.ROOF_LIFT_RUN
    for w in wraps:
        room = min(w.s0 - proj, sides[w.side].length - (w.s1 + proj))
        if room < V.MIN_SIZE:
            raise ValueError("seoul_towerkit_roofstone: a wrap on side %d (%.1f..%.1f, proj %.1f) leaves %.1f of its "
                             "%.1f side for the corner lift" % (w.side, w.s0, w.s1, proj, room, sides[w.side].length))
        run = min(run, room)
    if run < V.ROOF_LIFT_RUN:
        print(NOTE % ("the wraps shorten the corner lift's run from %.1f to %.1f" % (V.ROOF_LIFT_RUN, run)),
              file=sys.stderr)
    return run


# ---------------------------------------------------------------------------------------------------- solids
def _box(sink: SK.Sink, side: Side, s: tuple[float, float], d: tuple[float, float], z0: float, z1: float,
         meta: int) -> int:
    c = side.at((s[0] + s[1]) / 2, (d[0] + d[1]) / 2, (z0 + z1) / 2)
    return sink.box(V.PIECE_ROOFSTONE, c[0], c[1], c[2], s[1] - s[0], d[1] - d[0], z1 - z0, side.yaw,
                    finish=V.STONE, meta=meta, flags=FLAGS)


def _rise_wedge(sink: SK.Sink, side: Side, s_lo: float, s_hi: float, depth: float, z0: float, rise: float,
                meta: int) -> int:
    """A wedge over s_lo..s_hi by 0..depth rising from z0 at s_lo to z0 + rise at s_hi (its full face at s_hi)."""
    sign = 1.0 if s_hi > s_lo else -1.0
    along = (side.u[0] * sign, side.u[1] * sign, 0.0)
    yaw, pitch, roll = TR.angles(TR.cross(UP, along), UP)
    c = side.at((s_lo + s_hi) / 2, depth / 2, z0 + rise / 2)
    return sink.wedge(V.PIECE_ROOFSTONE, c[0], c[1], c[2], depth, abs(s_hi - s_lo), rise, yaw, pitch, roll,
                      finish=V.STONE, meta=meta, flags=FLAGS)


def _flat(sink: SK.Sink, a: F.Point3, b: F.Point3, c: F.Point3, z: float, top: float, meta: int) -> list[int]:
    """A horizontal triangle at z extruded up to top."""
    inside = ((a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3, top)
    return sink.triangle(V.PIECE_ROOFSTONE, (a[0], a[1], z), (b[0], b[1], z), (c[0], c[1], z), top - z,
                         finish=V.STONE, meta=meta, flags=FLAGS, inside=inside)


def _slab(sink: SK.Sink, a: F.Point3, b: F.Point3, c: F.Point3, meta: int,
          thick: Optional[float] = None) -> list[int]:
    """A triangle in a sloping top as a slab below it: `thick` thick, or by default as far under the triangle's
    highest corner as that corner rises over its lowest (so it reaches the body's top everywhere)."""
    rise = max(a[2], b[2], c[2]) - min(a[2], b[2], c[2])
    normal = TR.unit(TR.cross(TR.sub(b, a), TR.sub(c, a)))
    t = rise * abs(normal[2]) if thick is None else thick
    if t < V.MIN_SIZE:
        return []
    below = ((a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3, min(a[2], b[2], c[2]) - rise - t)
    return sink.triangle(V.PIECE_ROOFSTONE, a, b, c, t, finish=V.STONE, meta=meta, flags=FLAGS, inside=below)


def _miter_cap(sink: SK.Sink, side: Side, i_lo: F.Point2, i_hi: F.Point2, o_lo: F.Point3, o_hi: F.Point3,
               meta: int) -> list[int]:
    """The cap of a segment ending at a vertex's miter: its top as two CAP_SKIN plates and its outer face above the
    body as a vertical CAP_SKIN fascia, so nothing leans out past the tip."""
    top_lo, top_hi = (*i_lo, o_lo[2]), (*i_hi, o_hi[2])
    foot = (o_hi[0], o_hi[1], o_lo[2])
    inward = ((o_lo[0] + o_hi[0]) / 2 - side.n[0], (o_lo[1] + o_hi[1]) / 2 - side.n[1], o_lo[2])
    return (_slab(sink, top_lo, top_hi, o_hi, meta, CAP_SKIN) + _slab(sink, top_lo, o_hi, o_lo, meta, CAP_SKIN)
            + sink.triangle(V.PIECE_ROOFSTONE, o_lo, foot, o_hi, CAP_SKIN, finish=V.STONE, meta=meta, flags=FLAGS,
                            inside=inward))


def _square(side: Side, inner: F.Point2, outer: Sequence[float]) -> bool:
    """Whether an end edge stands square to its side."""
    return abs(side.s(outer) - side.s(inner)) <= TOL


def _lifted(sink: SK.Sink, side: Side, seg: E.EaveSegment, z: float, meta: int) -> list[int]:
    """A lifted segment's body and cap (module docstring)."""
    lo, hi = (0, 1) if seg.top[0][2] <= seg.top[1][2] else (1, 0)
    t_lo, t_hi = seg.top[lo][2], seg.top[hi][2]
    if t_hi - t_lo >= t_lo - z:
        raise ValueError("seoul_towerkit_roofstone: a segment rises %.2f over %.2f of stone; more EAVE_SEGS"
                         % (t_hi - t_lo, t_lo - z))
    i_lo, i_hi = seg.inner[lo], seg.inner[hi]
    o_lo, o_hi = seg.top[lo], seg.top[hi]
    parts = _flat(sink, (*i_lo, z), (*i_hi, z), o_hi, z, t_lo, meta) + _flat(sink, (*i_lo, z), o_hi, o_lo, z, t_lo,
                                                                            meta)
    if t_hi - t_lo < V.MIN_SIZE:
        return parts
    if not (_square(side, i_lo, o_lo) and _square(side, i_hi, o_hi)):
        return parts + _miter_cap(sink, side, i_lo, i_hi, o_lo, o_hi, meta)
    d_lo, d_hi = side.d(o_lo), side.d(o_hi)
    s_lo, s_hi = side.s(i_lo), side.s(i_hi)
    shallow = min(d_lo, d_hi)
    parts.append(_rise_wedge(sink, side, s_lo, s_hi, shallow, t_lo, t_hi - t_lo, meta))
    if abs(d_hi - d_lo) >= V.MIN_SIZE:
        s_deep, t_deep = (s_hi, t_hi) if d_hi > d_lo else (s_lo, t_lo)
        parts += _slab(sink, o_lo, o_hi, side.at(s_deep, shallow, t_deep), meta)
    return parts


def _is_flat(side: Side, seg: E.EaveSegment, z: float) -> bool:
    level = abs(seg.top[0][2] - seg.top[1][2]) <= TOL
    return level and all(_square(side, seg.inner[e], seg.bottom[e]) for e in (0, 1)) \
        and abs(side.d(seg.bottom[0]) - side.d(seg.bottom[1])) <= TOL


def _segment(sink: SK.Sink, side: Side, seg: E.EaveSegment, z: float, spans: list[tuple[float, float]],
             meta: int) -> list[int]:
    """One ring segment's solid (module docstring), cut round the wraps' spans on its side."""
    s0, s1 = sorted((side.s(seg.inner[0]), side.s(seg.inner[1])))
    cut = [(a, b) for a, b in spans if a < s1 - TOL and b > s0 + TOL]
    if not _is_flat(side, seg, z):
        if len(cut) > 0:
            raise ValueError("seoul_towerkit_roofstone: a wrap reaches a lifted segment on side %d" % seg.side)
        return _lifted(sink, side, seg, z, meta)
    depth, top = side.d(seg.bottom[0]), seg.top[0][2]
    parts, at = [], s0
    for a, b in sorted(cut) + [(s1, s1)]:
        if a - at >= V.MIN_SIZE:
            parts.append(_box(sink, side, (at, a), (0.0, depth), z, top, meta))
        at = max(at, b)
    return parts


def _wrap_parts(sink: SK.Sink, side: Side, w: Wrap, proj: float, z: float, meta: int) -> list[int]:
    """The flat U round one footprint: two legs beside it out to its front, and a front across it and the legs."""
    top, a, b = z + V.ROOF_STONE_T, w.s0 - proj, w.s1 + proj
    parts = [_box(sink, side, (a, b), (w.depth, w.depth + proj), z, top, meta)]
    if w.depth >= V.MIN_SIZE:
        parts += [_box(sink, side, (a, w.s0), (0.0, w.depth), z, top, meta),
                  _box(sink, side, (w.s1, b), (0.0, w.depth), z, top, meta)]
    return parts


# ---------------------------------------------------------------------------------------------------- edge and line
def _bronze(sink: SK.Sink, sides: Sequence[Side], ring: Sequence[E.EaveSegment], z: float, meta: int) -> list[int]:
    """The bronze edge along every lifted segment's top-outer edge."""
    parts = []
    for seg in ring:
        if _is_flat(sides[seg.side], seg, z):
            continue
        p0, p1 = seg.top
        x = TR.unit(TR.sub(p1, p0))
        y = TR.unit(TR.sub(UP, TR.scale(x, TR.dot(UP, x))))
        out = F.edge_normal((p0[0], p0[1]), (p1[0], p1[1]))
        shift = TR.sub(TR.scale(y, V.EDGE_BRONZE_H / 2), (out[0] * V.EDGE_BRONZE_D / 2, out[1] * V.EDGE_BRONZE_D / 2,
                                                            0.0))
        parts.append(sink.member(V.PIECE_ROOFSTONE, TR.add(p0, shift), TR.add(p1, shift), V.EDGE_BRONZE_D,
                                 V.EDGE_BRONZE_H, finish=V.BRONZE, meta=meta, flags=FLAGS, up=UP))
    return parts


def _wrap_points(side: Side, w: Wrap, proj: float, top: float) -> list[F.Point3]:
    front = w.depth + proj
    return [side.at(w.s0 - proj, proj, top), side.at(w.s0 - proj, front, top), side.at(w.s1 + proj, front, top),
            side.at(w.s1 + proj, proj, top)]


def _outline_points(sides: Sequence[Side], ring: Sequence[E.EaveSegment], wraps: Sequence[Wrap], proj: float,
                    z: float) -> list[F.Point3]:
    """The top-outer points round the ring, the wraps' U in its flat segments, counter-clockwise."""
    pts: list[F.Point3] = []
    for seg in ring:
        side = sides[seg.side]
        pts.append(seg.top[0])
        if _is_flat(side, seg, z):
            s0, s1 = side.s(seg.inner[0]), side.s(seg.inner[1])
            for w in sorted((w for w in wraps if w.side == seg.side and s0 < w.s0 < s1), key=lambda w: w.s0):
                pts += _wrap_points(side, w, proj, seg.top[0][2])
    return [p for k, p in enumerate(pts) if math.dist(p, pts[k - 1]) > TOL]


def _nodes(pts: Sequence[F.Point3]) -> list[SH.Node]:
    """A closed polyline's nodes: each point with the mean of its two edges' outward plan normals."""
    n = len(pts)
    nodes = []
    for k in range(n):
        prev, here, nxt = pts[k - 1], pts[k], pts[(k + 1) % n]
        a = F.edge_normal((prev[0], prev[1]), (here[0], here[1]))
        b = F.edge_normal((here[0], here[1]), (nxt[0], nxt[1]))
        m = TR.unit((a[0] + b[0], a[1] + b[1], 0.0))
        nodes.append((here, m))
    return nodes + nodes[:1]


def _corners(outline: F.Outline, ring: Sequence[E.EaveSegment]) -> tuple[F.Point3, ...]:
    """The top-outer point where each vertex's segments meet."""
    found: dict[int, F.Point3] = {}
    for seg in ring:
        k = (seg.side + 1) % len(outline)
        if math.dist(seg.inner[1], outline[k]) <= TOL:
            found[k] = seg.top[1]
    return tuple(found[k] for k in range(len(outline)))


# ---------------------------------------------------------------------------------------------------- the piece
def roof_stone(sink: SK.Sink, outline: F.Outline, z: float, *, wraps: Sequence[F.Outline] = (),
               proj: Optional[float] = None) -> RoofStoneOut:
    """The roof stone (module docstring)."""
    p = V.ROOF_STONE_PROJ if proj is None else proj
    if p < V.MIN_SIZE:
        raise ValueError("seoul_towerkit_roofstone: projection %r under MIN_SIZE" % (p,))
    if F.signed_area(outline) <= 0:
        raise ValueError("seoul_towerkit_roofstone: the outline isn't counter-clockwise")
    sides = [Side.of(outline, i) for i in range(len(outline))]
    found = [find_wrap(sides, fp) for fp in wraps]
    run = lift_run(sides, found, p)
    ring = E.eave_ring(outline, z, V.ROOF_STONE_T, p, V.ROOF_LIFT, run, V.ROOF_TIP, V.EAVE_SEGS)
    stone = sink.meta(V.PIECE_ROOFSTONE, COMPONENT_STONE)
    parts: list[int] = []
    for seg in ring:
        spans = [(w.s0 - p, w.s1 + p) for w in found if w.side == seg.side]
        parts += _segment(sink, sides[seg.side], seg, z, spans, stone)
    for w in found:
        parts += _wrap_parts(sink, sides[w.side], w, p, z, stone)
    parts += _bronze(sink, sides, ring, z, sink.meta(V.PIECE_ROOFSTONE, COMPONENT_EDGE))
    line = _nodes(_outline_points(sides, ring, found, p, z))
    return RoofStoneOut(tuple(parts), run, _corners(outline, ring), line)
