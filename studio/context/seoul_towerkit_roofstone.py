#!/usr/bin/env python3
"""The shared tower kit's pagoda roof stone (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 13): the
eave law's roof preset (seoul_towerkit_eave.eave_ring with ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_LIFT, ROOF_LIFT_RUN,
ROOF_TIP, EAVE_SEGS), wrapping fins' footprints (ROOF_WRAP_PROJ). Writes through a seoul_towerkit_sink.Sink (piece PIECE_ROOFSTONE):
the stone in BAND (the layered palette's roof stones), structural; its lifted lip in the tower's accent metal
(`accent`, seoul_towerkit_values.accent_metal). The ring's underside is SOFFIT (seoul_towerkit_eave.stone's underside
finish); a wrap's block and a level segment cut round a wrap are BAND throughout. Pure Python 3, stdlib plus the kit
modules.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

What it builds
- The ring: eave_ring(shape, z, ROOF_STONE_T, proj, ROOF_LIFT, run, ROOF_TIP, EAVE_SEGS) on the tower's Shape (the
  eave law: a chamfer face lifted whole, the main faces easing up to it), its inner side on the outline. Its underside
  is at z on the level runs and at the wall line; where the stone lifts, the whole slab lifts: the outer face stays
  ROOF_STONE_T tall from z + the lift, and the soffit rises from the wall line to it (a corner's tip ROOF_STONE_T
  thick, its soffit at z + ROOF_LIFT). Each segment is written by the shared seoul_towerkit_eave.stone: a level
  segment solid boxes, a lifted one a closed skin SKIN thick (Kit.SeoulTowerKit.CAP_T, the kit's stone plate, thinner
  on a segment whose bottom arris is acute). A level segment holding a wrap's span is cut round it here, as boxes from
  z to its top.
- The wraps: for each footprint in `wraps` (a fin's section where it meets the stone, its back edge on the outline),
  the side whose line holds its back edge; the ring there is replaced by one flat block, z to z + ROOF_STONE_T, from
  the outline out to the footprint's front and `wrap_proj` past it, and `wrap_proj` beside the fin on each side: the
  fin stops under the stone and stands again on its top, so the stone runs solid through it, as the massing's wrap
  does (no block face lies in a fin's side planes). The ring's flat boxes stop at the block's ends, so ring and wrap
  meet face to face at shared points. The lift stays at the outline's own corners: the run is the smaller of
  ROOF_LIFT_RUN and the flat side left between each wrap and its side's ends (a NOTE on stderr names a shortened
  run). A wrap that doesn't fit on its side, or whose front doesn't pass the ring's, raises ValueError (leave that fin
  out of `wraps` where it hides inside the ring).
- The lifted lip (item 9): the accent metal, EDGE_BRONZE_H tall, EDGE_BRONZE_D deep, on the stone's top along its
  outer edge over every lifted segment, its outer face flush with the stone's.
- The cool-white eave line is returned, not built (the show builds it, item 14).

Callers pass the shape and the footprints at the stone's top (z + ROOF_STONE_T) on a leaning shaft, so the shaft and
the fins lean into the stone rather than away from it.

API
    roof_stone(sink, shape, z, *, accent, wraps=(), proj=None, wrap_proj=None) -> RoofStoneOut. `accent` is the
        lip's finish (the tower's seoul_towerkit_values.accent_metal). `shape` is a seoul_towerkit_form.Shape (or a
        plain Outline, every edge a main face). proj overrides ROOF_STONE_PROJ (the crown's tiers pass
        CROWN_ROOF_PROJ; an addition to kit.md's signature); wrap_proj overrides ROOF_WRAP_PROJ, the wraps' reach
        past each fin's front and beside it.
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
from typing import Optional, Sequence, Union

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
SKIN = V.CAP_T                       # a lifted segment's skin: the kit's stone plate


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


def lift_run(sides: Sequence[Side], wraps: Sequence[Wrap], wrap_proj: float) -> float:
    """ROOF_LIFT_RUN, shortened to the flat side each wrap leaves before its side's ends."""
    run = V.ROOF_LIFT_RUN
    for w in wraps:
        room = min(w.s0 - wrap_proj, sides[w.side].length - (w.s1 + wrap_proj))
        if room < V.MIN_SIZE:
            raise ValueError("seoul_towerkit_roofstone: a wrap on side %d (%.1f..%.1f, wrap %.1f) leaves %.1f of its "
                             "%.1f side for the corner lift" % (w.side, w.s0, w.s1, wrap_proj, room,
                                                                sides[w.side].length))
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
                    finish=V.BAND, meta=meta, flags=FLAGS)


def _segment(sink: SK.Sink, side: Side, seg: E.EaveSegment, spans: list[tuple[float, float]],
             meta: int) -> list[int]:
    """One ring segment through the shared stone writer, or, level and holding a wrap's span, cut round it."""
    s0, s1 = sorted((side.s(seg.inner[0]), side.s(seg.inner[1])))
    cut = [(a, b) for a, b in spans if a < s1 - TOL and b > s0 + TOL]
    if len(cut) == 0:
        return E.stone(sink, V.PIECE_ROOFSTONE, seg, skin=SKIN, finish=V.BAND, underside=V.SOFFIT, meta=meta,
                       component=COMPONENT_STONE, flags=FLAGS)
    if not seg.level:
        raise ValueError("seoul_towerkit_roofstone: a wrap reaches a lifted segment on side %d" % seg.side)
    z, depth, top = seg.bottom[0][2], seg.proj[0], seg.top[0][2]
    parts, at = [], s0
    for a, b in sorted(cut) + [(s1, s1)]:
        if a - at >= V.MIN_SIZE:
            parts.append(_box(sink, side, (at, a), (0.0, depth), z, top, meta))
        at = max(at, b)
    return parts


def _wrap_parts(sink: SK.Sink, side: Side, w: Wrap, wrap_proj: float, z: float, meta: int) -> list[int]:
    """The flat block through one footprint: from the outline out wrap_proj past its front, wrap_proj beside it."""
    return [_box(sink, side, (w.s0 - wrap_proj, w.s1 + wrap_proj), (0.0, w.depth + wrap_proj), z,
                 z + V.ROOF_STONE_T, meta)]


# ---------------------------------------------------------------------------------------------------- edge and line
def _bronze(sink: SK.Sink, ring: Sequence[E.EaveSegment], accent: str, meta: int) -> list[int]:
    """The lifted lip: the accent metal along every lifted segment's top-outer edge."""
    parts = []
    for seg in ring:
        if seg.level:
            continue
        p0, p1 = seg.top
        x = TR.unit(TR.sub(p1, p0))
        y = TR.unit(TR.sub(UP, TR.scale(x, TR.dot(UP, x))))
        out = F.edge_normal((p0[0], p0[1]), (p1[0], p1[1]))
        shift = TR.sub(TR.scale(y, V.EDGE_BRONZE_H / 2), (out[0] * V.EDGE_BRONZE_D / 2, out[1] * V.EDGE_BRONZE_D / 2,
                                                            0.0))
        parts.append(sink.member(V.PIECE_ROOFSTONE, TR.add(p0, shift), TR.add(p1, shift), V.EDGE_BRONZE_D,
                                 V.EDGE_BRONZE_H, finish=accent, meta=meta, flags=FLAGS, up=UP))
    return parts


def _wrap_points(side: Side, w: Wrap, proj: float, wrap_proj: float, top: float) -> list[F.Point3]:
    """A wrap's top-outer points: out from the ring's front (proj) along one side, across its front, back to the
    ring."""
    a, b, front = w.s0 - wrap_proj, w.s1 + wrap_proj, w.depth + wrap_proj
    return [side.at(a, proj, top), side.at(a, front, top), side.at(b, front, top), side.at(b, proj, top)]


def _outline_points(sides: Sequence[Side], ring: Sequence[E.EaveSegment], wraps: Sequence[Wrap],
                    proj: float, wrap_proj: float) -> list[F.Point3]:
    """The top-outer points round the ring, the wraps' U in its flat segments, counter-clockwise."""
    pts: list[F.Point3] = []
    for seg in ring:
        side = sides[seg.side]
        pts.append(seg.top[0])
        if seg.level:
            s0, s1 = side.s(seg.inner[0]), side.s(seg.inner[1])
            for w in sorted((w for w in wraps if w.side == seg.side and s0 < w.s0 < s1), key=lambda w: w.s0):
                pts += _wrap_points(side, w, proj, wrap_proj, seg.top[0][2])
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
def roof_stone(sink: SK.Sink, shape: Union[F.Shape, F.Outline], z: float, *, accent: str,
               wraps: Sequence[F.Outline] = (), proj: Optional[float] = None,
               wrap_proj: Optional[float] = None) -> RoofStoneOut:
    """The roof stone (module docstring)."""
    p = V.ROOF_STONE_PROJ if proj is None else proj
    wp = V.ROOF_WRAP_PROJ if wrap_proj is None else wrap_proj
    if min(p, wp) < V.MIN_SIZE:
        raise ValueError("seoul_towerkit_roofstone: projection %r or wrap %r under MIN_SIZE" % (p, wp))
    outline = shape.points if isinstance(shape, F.Shape) else tuple(shape)
    if F.signed_area(outline) <= 0:
        raise ValueError("seoul_towerkit_roofstone: the outline isn't counter-clockwise")
    sides = [Side.of(outline, i) for i in range(len(outline))]
    found = [find_wrap(sides, fp) for fp in wraps]
    inside = [w for w in found if w.depth + wp <= p + TOL]
    if len(inside) > 0:
        raise ValueError("seoul_towerkit_roofstone: a wrap's front (fin %.1f out, wrap %.1f) doesn't pass the ring's "
                         "%.1f" % (inside[0].depth, wp, p))
    run = lift_run(sides, found, wp)
    ring = E.eave_ring(shape, z, V.ROOF_STONE_T, p, V.ROOF_LIFT, run, V.ROOF_TIP, V.EAVE_SEGS)
    stone = sink.meta(V.PIECE_ROOFSTONE, COMPONENT_STONE)
    parts: list[int] = []
    for seg in ring:
        spans = [(w.s0 - wp, w.s1 + wp) for w in found if w.side == seg.side]
        parts += _segment(sink, sides[seg.side], seg, spans, stone)
    for w in found:
        parts += _wrap_parts(sink, sides[w.side], w, wp, z, stone)
    parts += _bronze(sink, ring, accent, sink.meta(V.PIECE_ROOFSTONE, COMPONENT_EDGE))
    line = _nodes(_outline_points(sides, ring, found, p, wp))
    return RoofStoneOut(tuple(parts), run, _corners(outline, ring), line)
