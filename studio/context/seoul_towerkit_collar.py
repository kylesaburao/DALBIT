#!/usr/bin/env python3
"""The shared tower kit's base collar (brief 60 items 12 and 13 as corrected; docs/detail-notes/60-towers/kit.md
"Pieces" 15): a deep stone ring round a tower's base, COLLAR_PROUD proud of the shaft, from the street to the drum's
top, with an eave of lifted corners on top and the stadium's oak X diagonals behind glass between stone piers. Writes
through a seoul_towerkit_sink.Sink (piece PIECE_COLLAR), finishes STONE, GLASS, OAK and BRONZE.

Settled by the director: the collar's top is the drum's top (seoul_stadium_dims.DRUM_TOP via ctx.studs, passed in as
z1), and the collar meets the drum (seoul_towerkit_form.place).

Units: plan studs; z is above the street. Outlines are counter-clockwise and must be convex (a collar wraps one
block's base; a reflex vertex raises ValueError). Along an edge of the outer outline, s runs from its first vertex and
d inward from the outer face.

What it builds
- Its outer outline: the shaft outline offset COLLAR_PROUD out, mitred (each outer edge parallel to its shaft edge).
- Piers (STONE) the full depth, outer face to shaft face, from z0 to the head (z1 - BAND_H): on each edge a corner pier
  at each end, COLLAR_PROUD * sin(the vertex's turn) wide along the edge (at least the drum's pier width), so the two
  corner piers of a vertex close the corner between them; between those, piers the drum's width
  (seoul_stadium_wall_dims.PIER_W) at the drum's pier rhythm (PIER_PITCH: two of its bays at its glazing line, about
  26 studs), the run split into round((run + PIER_W) / PIER_PITCH) equal bays. An edge too short for one bay is one
  stone block.
- In each bay: glass (GLASS, Kit.Detail.GLASS_T) GLASS_SET behind the outer face, and behind the glass two oak
  diagonals corner to corner, an X (OAK, the stadium forks' branch section seoul_stadium_wall_dims.BRANCH_SECTION);
  the second diagonal sits COPLANAR_SET deeper than the first, so their faces never share a plane.
- The head: a stone deck BAND_H deep from the shaft face to the outer face, its top flat at z1 (per edge a box and a
  right-triangle wedge at each mitred end). Its walkable width is COLLAR_PROUD along every run (the terrace's 25).
- The eave (STONE): seoul_towerkit_eave.eave_ring round the outer outline with the band's preset (BAND_H tall,
  BAND_PROUD out, BAND_LIFT over BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS), its bottom COPLANAR_SET under the head, so its top
  along the runs lies COPLANAR_SET under the deck's; its stone stands BAND_PROUD beyond the outer outline (BAND_PROUD +
  BAND_TIP at the vertices), and near a vertex its lifted lip stands over the deck's outer edge (eave_parts). A bronze
  edge (BRONZE, EDGE_BRONZE_H by EDGE_BRONZE_D) runs along its top outer edge.
- Holes: each a rectangle on the outer face left open through the collar's full depth, with stone jambs PIER_W wide
  each side, a stone lintel and sill, and a bronze surround (FRAME_W wide, EDGE_BRONZE_D proud) on the face round it.
  Piers and glass the hole's span (jambs included) crosses are cut back; a bay it crosses keeps its glass pieces but
  no X. A hole must lie on one edge's outer face clear of the corner piers, with its surround under the head and either
  standing on the street or with room for its sill's surround, and no two holes' jambs may meet; otherwise ValueError
  says which.

API
    collar(sink, outline, z0, z1, *, holes=()) -> CollarOut: the collar round the shaft `outline` from z0 to z1.
    Hole(at, normal, w, h): a rectangular opening w wide and h tall centred on the collar's outer face point `at`
        (its z the hole's centre height), that face's outward normal `normal`.
    CollarOut(parts, outline, eave_line): its Parts indices, its outer outline (the face query's collar edges), and
        its eave line for the show: a seoul_towerkit_show.Node (point, outward normal) at each eave segment's top outer
        point, counter-clockwise, the first repeated last.
    outer_outline(outline) -> Outline: the shaft outline offset COLLAR_PROUD out, mitred.
    eave_parts(sink, piece, segs, finish, meta) -> list[int]: an eave ring's segments as parts: per segment a box
        along its outer face, deep enough to reach its inner line (so it buries into the wall behind), and where its
        top lifts a wedge carrying the slope; where the outer line turns outward at a joint the boxes run on past it to
        close the gap behind. The outer face and the top are true; the error of a segment whose lift and projection
        both change lies inside the wall behind or, above the wall's top, as a sliver on the lip's inner side.
    eave_edge(sink, piece, segs, meta) -> list[int]: the bronze edge along an eave ring's top outer edge.
    PIER_PITCH: the drum's pier rhythm in studs.

The suite: python3 studio/context/tests/seoul_towerkit_collar_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as SD  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

PIECE = V.PIECE_COLLAR
COMPONENT_PIER = "collar_pier"
COMPONENT_GLASS = "collar_glass"
COMPONENT_X = "collar_x"
COMPONENT_DECK = "collar_deck"
COMPONENT_EAVE = "collar_eave"
COMPONENT_EDGE = "collar_edge"
COMPONENT_SURROUND = "collar_surround"
COMPONENTS = (COMPONENT_PIER, COMPONENT_GLASS, COMPONENT_X, COMPONENT_DECK, COMPONENT_EAVE, COMPONENT_EDGE,
              COMPONENT_SURROUND)

PROUD = V.COLLAR_PROUD
HEAD_H = V.BAND_H                         # the head (the deck and the eave) is a band deep
PIER_W = WD.PIER_W                        # the drum's pier width
# the drum's pier rhythm: two of its bays at its glazing line, in studs (seoul_towers_lobby_design_plan's pier_pitch)
PIER_PITCH = SD.GLAZING_R / TV.CP["M_PER_STUD"] * math.radians(WD.PIER_PITCH_DEG)
X_W, X_D = WD.BRANCH_SECTION              # the forks' oak branch: across, deep
GLASS_T = TV.KIT_GLASS_T
SET = TV.SET                              # Kit.Detail.COPLANAR_SET: lapped faces this far apart
X_FRONT = V.GLASS_SET + GLASS_T + SET     # the first diagonal's front face, behind the glass
SURROUND_W = V.FRAME_W
SURROUND_D = V.EDGE_BRONZE_D
TOL = 1e-6                                # studs: float agreement
FACE_TOL = TR.UNIT_EPS                    # studs: a hole's centre this near the outer face lies on it
UP = (0.0, 0.0, 1.0)

Span = Tuple[float, float]


@dataclass(frozen=True)
class Hole:
    at: F.Point3
    normal: F.Point2
    w: float
    h: float


@dataclass(frozen=True)
class CollarOut:
    parts: list[int]
    outline: F.Outline
    eave_line: list[SH.Node]


@dataclass(frozen=True)
class _Edge:
    a: F.Point2           # its first outer vertex
    u: F.Point2           # along it
    n: F.Point2           # outward
    length: float
    corner0: float        # the corner piers' widths at its start and end
    corner1: float
    miter0: float         # the shaft edge's ends, in from the outer edge's ends along s
    miter1: float

    def at(self, s: float, d: float, z: float) -> F.Point3:
        return (self.a[0] + self.u[0] * s - self.n[0] * d, self.a[1] + self.u[1] * s - self.n[1] * d, z)


@dataclass(frozen=True)
class _Cut:
    s0: float             # the hole's span along the edge and its heights
    s1: float
    z0: float
    z1: float

    @property
    def region(self) -> Span:
        return (self.s0 - PIER_W, self.s1 + PIER_W)


class _PieceRows:
    """seoul_towers_rows' writer interface over a Sink, so its right_triangle writes counted parts."""

    def __init__(self, sink: SK.Sink, piece: str) -> None:
        self.sink = sink
        self.piece = piece

    def wedge(self, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float, pitch: float,
              roll: float, *, finish: str, meta: int, flags: str, model: Any) -> int:
        return self.sink.wedge(self.piece, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish=finish, meta=meta,
                               flags=flags)


# ---------------------------------------------------------------------------------------------------- plan
def _unit(v: F.Point2) -> F.Point2:
    n = math.hypot(v[0], v[1])
    if n < TOL:
        raise ValueError("seoul_towerkit_collar: a zero-length direction")
    return (v[0] / n, v[1] / n)


def _turn(u0: F.Point2, u1: F.Point2) -> float:
    """The signed turn from direction u0 to u1 (radians, positive left)."""
    return math.atan2(u0[0] * u1[1] - u0[1] * u1[0], u0[0] * u1[0] + u0[1] * u1[1])


def _turns(outline: F.Outline) -> list[float]:
    """The turn at each vertex; ValueError on a reflex or straight vertex."""
    n = len(outline)
    out = []
    for i in range(n):
        p, q, r = outline[i - 1], outline[i], outline[(i + 1) % n]
        turn = _turn(_unit((q[0] - p[0], q[1] - p[1])), _unit((r[0] - q[0], r[1] - q[1])))
        if turn <= TOL:
            raise ValueError("seoul_towerkit_collar: the outline's vertex %d isn't convex (turn %.6f rad); a collar "
                             "wraps a convex base" % (i, turn))
        out.append(turn)
    return out


def outer_outline(outline: F.Outline) -> F.Outline:
    """The shaft outline offset PROUD out, mitred (module docstring)."""
    n = len(outline)
    normals = [F.edge_normal(outline[i], outline[(i + 1) % n]) for i in range(n)]
    out = []
    for i in range(n):
        a, b = normals[i - 1], normals[i]
        k = PROUD / (1 + a[0] * b[0] + a[1] * b[1])
        out.append((outline[i][0] + (a[0] + b[0]) * k, outline[i][1] + (a[1] + b[1]) * k))
    return tuple(out)


def _edges(outline: F.Outline, outer: F.Outline) -> list[_Edge]:
    turns = _turns(outline)
    n = len(outer)
    corner = [max(PIER_W, PROUD * math.sin(t)) for t in turns]
    miter = [PROUD * math.tan(t / 2) for t in turns]
    out = []
    for i in range(n):
        j = (i + 1) % n
        a, b = outer[i], outer[j]
        out.append(_Edge(a, _unit((b[0] - a[0], b[1] - a[1])), F.edge_normal(a, b), math.dist(a, b), corner[i],
                         corner[j], miter[i], miter[j]))
    return out


def _minus(span: Span, regions: list[Span]) -> list[Span]:
    """span less every region: the spans left, each longer than TOL."""
    left = [span]
    for r0, r1 in regions:
        left = [(p, q) for a, b in left for p, q in ((a, min(b, r0)), (max(a, r1), b)) if q - p > TOL]
    return left


def _layout(e: _Edge) -> Tuple[list[Span], list[Span]]:
    """The edge's pier spans and bay spans along s."""
    run = e.length - e.corner0 - e.corner1
    bays = round((run + PIER_W) / PIER_PITCH)
    if bays < 1:
        return [(0.0, e.length)], []
    bay = (run - (bays - 1) * PIER_W) / bays
    piers = [(0.0, e.corner0)]
    spans = []
    s = e.corner0
    for k in range(bays):
        spans.append((s, s + bay))
        s += bay
        if k < bays - 1:
            piers.append((s, s + PIER_W))
            s += PIER_W
    piers.append((e.length - e.corner1, e.length))
    return piers, spans


def _cut(e: _Edge, h: Hole, z0: float, head: float) -> _Cut:
    """A hole on edge e as its span and heights, checked (module docstring)."""
    s = (h.at[0] - e.a[0]) * e.u[0] + (h.at[1] - e.a[1]) * e.u[1]
    c = _Cut(s - h.w / 2, s + h.w / 2, max(z0, h.at[2] - h.h / 2), h.at[2] + h.h / 2)
    why = None
    if c.region[0] < e.corner0 - TOL or c.region[1] > e.length - e.corner1 + TOL:
        why = "its jambs would cut a corner pier"
    elif h.at[2] - h.h / 2 < z0 - TOL:
        why = "it reaches under the street"
    elif TOL < c.z0 - z0 < SURROUND_W:
        why = "its sill's surround doesn't fit above the street"
    elif c.z1 + SURROUND_W > head + TOL:
        why = "it or its surround reaches the head and eave (from %.3f)" % head
    if why is not None:
        raise ValueError("seoul_towerkit_collar: hole at %r: %s" % (h.at, why))
    return c


def _cuts(edges: list[_Edge], holes: Tuple[Hole, ...], z0: float, head: float) -> dict[int, list[_Cut]]:
    """Each hole's edge and cut (module docstring)."""
    out: dict[int, list[_Cut]] = {}
    for h in holes:
        if h.w <= TOL or h.h <= TOL:
            raise ValueError("seoul_towerkit_collar: hole at %r has no size (%r x %r)" % (h.at, h.w, h.h))
        nu = _unit(h.normal)
        on = [i for i, e in enumerate(edges)
              if abs((h.at[0] - e.a[0]) * e.n[0] + (h.at[1] - e.a[1]) * e.n[1]) <= FACE_TOL
              and nu[0] * e.n[0] + nu[1] * e.n[1] >= 1 - FACE_TOL]
        if len(on) != 1:
            raise ValueError("seoul_towerkit_collar: hole at %r isn't on one edge of the collar's outer face" % (h.at,))
        c = _cut(edges[on[0]], h, z0, head)
        for other in out.get(on[0], []):
            if c.region[0] < other.region[1] and other.region[0] < c.region[1]:
                raise ValueError("seoul_towerkit_collar: holes at s %.3f and %.3f on edge %d share a jamb"
                                 % (c.s0, other.s0, on[0]))
        out.setdefault(on[0], []).append(c)
    return out


# ---------------------------------------------------------------------------------------------------- parts
def _box(sink: SK.Sink, e: _Edge, s: Span, d: Span, z: Span, *, finish: str, meta: int) -> int:
    """A box over s, d and z in the edge's frame."""
    c = e.at((s[0] + s[1]) / 2, (d[0] + d[1]) / 2, (z[0] + z[1]) / 2)
    yaw = math.degrees(math.atan2(e.u[1], e.u[0]))
    return sink.box(PIECE, c[0], c[1], c[2], s[1] - s[0], d[1] - d[0], z[1] - z[0], yaw, finish=finish, meta=meta)


def _bay(sink: SK.Sink, e: _Edge, span: Span, regions: list[Span], z: Span, meta: dict[str, int]) -> list[int]:
    """One bay's glass (cut round any hole) and, when no hole crosses it, its X."""
    pieces = _minus(span, regions)
    out = [_box(sink, e, g, (V.GLASS_SET, V.GLASS_SET + GLASS_T), z, finish=V.GLASS, meta=meta[COMPONENT_GLASS])
           for g in pieces]
    if pieces == [span]:
        up = (e.n[0], e.n[1], 0.0)
        for k, (sa, sb) in enumerate((span, (span[1], span[0]))):
            d = X_FRONT + X_D / 2 + k * SET
            out.append(sink.member(PIECE, e.at(sa, d, z[0]), e.at(sb, d, z[1]), X_W, X_D, finish=V.OAK,
                                   meta=meta[COMPONENT_X], up=up))
    return out


def _hole(sink: SK.Sink, e: _Edge, c: _Cut, z: Span, meta: dict[str, int]) -> list[int]:
    """A hole's stone jambs, lintel and sill and its bronze surround."""
    stone, bronze = meta[COMPONENT_PIER], meta[COMPONENT_SURROUND]
    full, face = (0.0, PROUD), (-SURROUND_D, SET)
    out = [_box(sink, e, (c.s0 - PIER_W, c.s0), full, z, finish=V.STONE, meta=stone),
           _box(sink, e, (c.s1, c.s1 + PIER_W), full, z, finish=V.STONE, meta=stone),
           _box(sink, e, (c.s0, c.s1), full, (c.z1, z[1]), finish=V.STONE, meta=stone),
           _box(sink, e, (c.s0, c.s1), face, (c.z1, c.z1 + SURROUND_W), finish=V.BRONZE, meta=bronze)]
    sill = c.z0 - z[0] > TOL
    if sill:
        out.append(_box(sink, e, (c.s0, c.s1), full, (z[0], c.z0), finish=V.STONE, meta=stone))
        out.append(_box(sink, e, (c.s0, c.s1), face, (c.z0 - SURROUND_W, c.z0), finish=V.BRONZE, meta=bronze))
    jamb_z = (c.z0 - SURROUND_W if sill else z[0], c.z1 + SURROUND_W)
    out.append(_box(sink, e, (c.s0 - SURROUND_W, c.s0), face, jamb_z, finish=V.BRONZE, meta=bronze))
    out.append(_box(sink, e, (c.s1, c.s1 + SURROUND_W), face, jamb_z, finish=V.BRONZE, meta=bronze))
    return out


def _deck(sink: SK.Sink, e: _Edge, head: float, z1: float, meta: int) -> list[int]:
    """The edge's deck: a box between the shaft edge's ends and a right-triangle wedge at each mitred end."""
    out = [_box(sink, e, (e.miter0, e.length - e.miter1), (0.0, PROUD), (head, z1), finish=V.STONE, meta=meta)]
    zm = (head + z1) / 2
    rows = _PieceRows(sink, PIECE)
    for foot, end in ((e.miter0, 0.0), (e.length - e.miter1, e.length)):
        if abs(foot - end) >= TR.MIN_LEG:
            out.append(TR.right_triangle(rows, e.at(foot, 0.0, zm), e.at(end, 0.0, zm), e.at(foot, PROUD, zm),
                                         HEAD_H, finish=V.STONE, meta=meta, model=0))
    return out


def _edge_parts(sink: SK.Sink, e: _Edge, cuts: list[_Cut], z0: float, z1: float, meta: dict[str, int]) -> list[int]:
    """One edge's piers, bays, holes and deck."""
    head = z1 - HEAD_H
    regions = [c.region for c in cuts]
    piers, bays = _layout(e)
    out = [_box(sink, e, s, (0.0, PROUD), (z0, head), finish=V.STONE, meta=meta[COMPONENT_PIER])
           for p in piers for s in _minus(p, regions)]
    for b in bays:
        out += _bay(sink, e, b, regions, (z0, head), meta)
    for c in cuts:
        out += _hole(sink, e, c, (z0, head), meta)
    return out + _deck(sink, e, head, z1, meta[COMPONENT_DECK])


# ---------------------------------------------------------------------------------------------------- eave
def _outer(seg: E.EaveSegment) -> Tuple[F.Point2, F.Point2, F.Point2]:
    """A segment's outer face: its bottom start point, its direction and its outward normal."""
    a, b = seg.bottom
    u = _unit((b[0] - a[0], b[1] - a[1]))
    return (a[0], a[1]), u, (u[1], -u[0])


def _depth(seg: E.EaveSegment) -> float:
    """How far in from a segment's outer face its inner line reaches."""
    a, _, n = _outer(seg)
    return max((a[0] - p[0]) * n[0] + (a[1] - p[1]) * n[1] for p in seg.inner)


def eave_parts(sink: SK.Sink, piece: str, segs: list[E.EaveSegment], finish: str, meta: int) -> list[int]:
    """An eave ring's segments as parts (module docstring)."""
    rows = _PieceRows(sink, piece)
    out = []
    count = len(segs)
    for k, seg in enumerate(segs):
        a, u, n = _outer(seg)
        depth = _depth(seg)
        if depth <= TOL:
            raise ValueError("seoul_towerkit_collar.eave_parts: segment %d's inner line isn't behind its outer face" % k)
        length = math.dist(seg.bottom[0][:2], seg.bottom[1][:2])
        ext0 = depth * math.tan(max(0.0, -_turn(_outer(segs[k - 1])[1], u)))
        ext1 = depth * math.tan(max(0.0, -_turn(u, _outer(segs[(k + 1) % count])[1])))
        zb = seg.bottom[0][2]
        lo, hi = min(seg.top[0][2], seg.top[1][2]), max(seg.top[0][2], seg.top[1][2])
        mid = (length + ext1 - ext0) / 2
        c = (a[0] + u[0] * mid - n[0] * depth / 2, a[1] + u[1] * mid - n[1] * depth / 2, (zb + lo) / 2)
        out.append(sink.box(piece, c[0], c[1], c[2], length + ext0 + ext1, depth, lo - zb,
                            math.degrees(math.atan2(u[1], u[0])), finish=finish, meta=meta))
        if hi - lo >= TR.MIN_LEG:
            high, low = (seg.top[1], seg.top[0]) if seg.top[1][2] > seg.top[0][2] else (seg.top[0], seg.top[1])
            sh = (-n[0] * depth / 2, -n[1] * depth / 2, 0.0)
            corner = TR.add((high[0], high[1], lo), sh)
            out.append(TR.right_triangle(rows, corner, TR.add(high, sh), TR.add((low[0], low[1], lo), sh), depth,
                                         finish=finish, meta=meta, model=0))
    return out


def eave_edge(sink: SK.Sink, piece: str, segs: list[E.EaveSegment], meta: int) -> list[int]:
    """The bronze edge along an eave ring's top outer edge, set COPLANAR_SET into the stone and under its top."""
    out = []
    count = len(segs)
    for k, seg in enumerate(segs):
        _, u, n = _outer(seg)
        a3, b3 = seg.top
        along = TR.unit(TR.sub(b3, a3), "eave_edge")
        perp = TR.unit(TR.sub(UP, TR.scale(along, TR.dot(UP, along))), "eave_edge")
        n3 = (n[0], n[1], 0.0)
        shift = TR.add(TR.scale(n3, V.EDGE_BRONZE_D / 2 - SET), TR.scale(perp, -(V.EDGE_BRONZE_H / 2 + SET)))
        ext0 = V.EDGE_BRONZE_D * math.tan(abs(_turn(_outer(segs[k - 1])[1], u)) / 2)
        ext1 = V.EDGE_BRONZE_D * math.tan(abs(_turn(u, _outer(segs[(k + 1) % count])[1])) / 2)
        p0 = TR.add(TR.add(a3, shift), TR.scale(along, -ext0))
        p1 = TR.add(TR.add(b3, shift), TR.scale(along, ext1))
        out.append(sink.member(piece, p0, p1, V.EDGE_BRONZE_H, V.EDGE_BRONZE_D, finish=V.BRONZE, meta=meta, up=n3))
    return out


def _eave_line(segs: list[E.EaveSegment]) -> list[SH.Node]:
    """The eave's top outer points with their outward normals, the ring closed."""
    nodes: list[SH.Node] = []
    for k, seg in enumerate(segs):
        n0, n1 = _outer(segs[k - 1])[2], _outer(seg)[2]
        m = _unit((n0[0] + n1[0], n0[1] + n1[1]))
        nodes.append((seg.top[0], (m[0], m[1], 0.0)))
    return nodes + nodes[:1]


# ---------------------------------------------------------------------------------------------------- the collar
def collar(sink: SK.Sink, outline: F.Outline, z0: float, z1: float, *, holes: Tuple[Hole, ...] = ()) -> CollarOut:
    """The collar round outline from z0 to z1 (module docstring)."""
    head = z1 - HEAD_H
    if head - z0 <= TOL:
        raise ValueError("seoul_towerkit_collar: z0 %r to z1 %r leaves no room under the %r head" % (z0, z1, HEAD_H))
    outer = outer_outline(outline)
    edges = _edges(outline, outer)
    cuts = _cuts(edges, holes, z0, head)
    meta = {c: sink.meta(PIECE, c) for c in COMPONENTS}
    parts: list[int] = []
    for i, e in enumerate(edges):
        parts += _edge_parts(sink, e, cuts.get(i, []), z0, z1, meta)
    segs = E.eave_ring(outer, head - SET, HEAD_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP, V.EAVE_SEGS)
    parts += eave_parts(sink, PIECE, segs, V.STONE, meta[COMPONENT_EAVE])
    parts += eave_edge(sink, PIECE, segs, meta[COMPONENT_EDGE])
    return CollarOut(parts, outer, _eave_line(segs))
