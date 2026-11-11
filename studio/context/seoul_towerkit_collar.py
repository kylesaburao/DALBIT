#!/usr/bin/env python3
"""The shared tower kit's base collar (brief 60 items 12 and 13 as corrected; docs/detail-notes/60-towers/kit.md
"Pieces" 15): a deep stone ring round a tower's base, COLLAR_PROUD proud of the shaft, from the street to the drum's
top, with an eave of lifted corners on top and the stadium's oak X diagonals behind glass between stone piers. Writes
through a seoul_towerkit_sink.Sink (piece PIECE_COLLAR), finishes STONE, GLASS, OAK and BRONZE.

Settled by the director: the collar's top is the drum's top (seoul_stadium_dims.DRUM_TOP via ctx.studs, passed in as
z1), and the collar meets the drum (seoul_towerkit_form.place).

Units: plan studs; z is above the street. Outlines are counter-clockwise; the shaft outline and each wrap must be
convex (ValueError otherwise). Along an edge of the outer outline, s runs from its first vertex and d inward from the
outer face.

What it builds
- Its outer outline: the union of the shaft outline and each wrap (a fin's footprint at the collar's height, which
  the collar runs round), each offset COLLAR_PROUD out, mitred, so each outer edge lies COLLAR_PROUD from the shaft or
  a wrap. It may be non-convex (reflex vertices where a wrap meets the shaft); a wrap whose offset doesn't meet the
  shaft's raises ValueError.
- Piers (STONE) the full depth, outer face to the stone behind (the shaft's or a wrap's face), from z0 to the head
  (z1 - BAND_H): on each edge a corner pier at each end, at a convex vertex COLLAR_PROUD * sin(the vertex's turn) wide
  along the edge (at least the drum's pier width), so the two corner piers of a vertex close the corner between them;
  at a reflex vertex the drum's pier width, with a stone column (two right-triangle wedges, z0 to z1) filling the
  inside corner behind the two; between the corner piers, piers the drum's width
  (seoul_stadium_wall_dims.PIER_W) at the drum's pier rhythm (PIER_PITCH: two of its bays at its glazing line, about
  26 studs), the run split into round((run + PIER_W) / PIER_PITCH) equal bays. An edge too short for one bay is one
  stone block.
- In each bay: glass (GLASS, Kit.Detail.GLASS_T) GLASS_SET behind the outer face, and behind the glass two oak
  diagonals corner to corner, an X (OAK, the stadium forks' branch section seoul_stadium_wall_dims.BRANCH_SECTION);
  the second diagonal sits COPLANAR_SET deeper than the first, so their faces never share a plane.
- The head: a stone deck BAND_H deep from the shaft face to the outer face, its top flat at z1 (per edge a box and a
  right-triangle wedge at each mitred end). Its walkable width is COLLAR_PROUD (the terrace's 25) wherever the eave
  doesn't lift; where it lifts, its lip stands in over the deck's outer edge (eave_parts).
- The eave (STONE): seoul_towerkit_eave.eave_ring round the outer outline with the band's preset (BAND_H tall,
  BAND_PROUD out, BAND_LIFT over BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS), its bottom COPLANAR_SET under the head, so its top
  along the runs lies COPLANAR_SET under the deck's; its stone stands BAND_PROUD beyond the outer outline (BAND_PROUD +
  BAND_TIP at the vertices), and near a vertex its lifted lip stands over the deck's outer edge (eave_parts). A bronze
  edge (BRONZE, EDGE_BRONZE_H by EDGE_BRONZE_D) runs along its top outer edge.
- Holes and openings: each a rectangle on the outer face left open through the collar's full depth, with stone
  jambs PIER_W wide each side and a stone lintel and sill. A hole (where a member passes: the roof spines' shoes) also
  has a bronze surround (FRAME_W wide, EDGE_BRONZE_D proud) on the face round it; an opening (a door, the drum-side
  joint) is a plain gap. A world rectangle becomes a span along its edge by seoul_towerkit_form.edge_span. Piers and
  glass the span (jambs included) crosses are cut back; a bay it crosses keeps its glass pieces but no X. Each must lie
  on one edge's outer face clear of the corner piers, under the head (a hole's surround too), standing on the street
  or (a hole) with room for its sill's surround, and no two may share a jamb; otherwise ValueError says which.

API
    collar(sink, outline, z0, z1, *, holes=(), openings=(), wraps=()) -> CollarOut: the collar round the shaft
        `outline` and the wraps (Outlines) from z0 to z1.
    Hole(at, normal, w, h): a rectangular opening w wide and h tall centred on the collar's outer face point `at`
        (its z the hole's centre height), that face's outward normal `normal`; with a bronze surround.
    Opening = (a, b, z0, z1): a world rectangle on the outer face, plan points a and b on it (either order); plain.
    CollarOut(parts, outline, eave_line): its Parts indices, its outer outline (the face query's collar edges), and
        its eave line for the show: a seoul_towerkit_show.Node (point, outward normal) at each eave segment's top outer
        point, counter-clockwise, the first repeated last.
    outer_outline(outline, wraps=()) -> Outline: the union of the shaft outline and the wraps, each offset
        COLLAR_PROUD out (mitred).
    eave_parts(sink, piece, segs, finish, meta) -> list[int]: an eave ring's segments as parts: per segment a box
        along its outer face, deep enough to reach its inner line (so it buries into the wall behind), and where its
        top lifts a wedge carrying the slope; where the outer line turns outward at a joint the boxes run on past it
        (depth * sin(turn)) to close the gap behind; every other segment is set COPLANAR_SET down (_drop), so two that
        lap never share a top or bottom plane. The outer face and the top are true; the error of a segment whose
        lift and projection both change lies inside the wall behind or, above the wall's top, as a sliver on the lip's
        inner side.
    eave_edge(sink, piece, segs, meta) -> list[int]: the bronze edge along an eave ring's top outer edge.
    PIER_PITCH: the drum's pier rhythm in studs.

The suite: python3 studio/context/tests/seoul_towerkit_collar_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Tuple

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
CHAIN_TOL = 1e-4                          # studs: the union's pieces meet end to start this near
FACE_TOL = TR.UNIT_EPS                    # studs: a hole's centre this near the outer face lies on it
UP = (0.0, 0.0, 1.0)

Span = Tuple[float, float]
Opening = Tuple[F.Point2, F.Point2, float, float]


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
    s0: float             # the span along the edge and the heights left open
    s1: float
    z0: float
    z1: float
    surround: bool        # a hole's bronze surround (an opening has none)

    @property
    def region(self) -> Span:
        return (self.s0 - PIER_W, self.s1 + PIER_W)


# ---------------------------------------------------------------------------------------------------- plan
def _unit(v: F.Point2) -> F.Point2:
    n = math.hypot(v[0], v[1])
    if n < TOL:
        raise ValueError("seoul_towerkit_collar: a zero-length direction")
    return (v[0] / n, v[1] / n)


def _turn(u0: F.Point2, u1: F.Point2) -> float:
    """The signed turn from direction u0 to u1 (radians, positive left)."""
    return math.atan2(u0[0] * u1[1] - u0[1] * u1[0], u0[0] * u1[0] + u0[1] * u1[1])


def _turns(outline: F.Outline, *, convex: bool) -> list[float]:
    """The turn at each vertex; ValueError on a straight vertex, or a reflex one when convex."""
    n = len(outline)
    out = []
    for i in range(n):
        p, q, r = outline[i - 1], outline[i], outline[(i + 1) % n]
        turn = _turn(_unit((q[0] - p[0], q[1] - p[1])), _unit((r[0] - q[0], r[1] - q[1])))
        if abs(turn) <= TOL or (convex and turn < 0):
            raise ValueError("seoul_towerkit_collar: vertex %d at %r turns %.6f rad; the shaft outline and each wrap "
                             "must be convex" % (i, q, turn))
        out.append(turn)
    return out


def _offset(outline: F.Outline) -> F.Outline:
    """A convex outline offset PROUD out, mitred."""
    _turns(outline, convex=True)
    n = len(outline)
    normals = [F.edge_normal(outline[i], outline[(i + 1) % n]) for i in range(n)]
    out = []
    for i in range(n):
        a, b = normals[i - 1], normals[i]
        k = PROUD / (1 + a[0] * b[0] + a[1] * b[1])
        out.append((outline[i][0] + (a[0] + b[0]) * k, outline[i][1] + (a[1] + b[1]) * k))
    return tuple(out)


def _side(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    """p's signed distance left of the line a -> b."""
    u = _unit((b[0] - a[0], b[1] - a[1]))
    return u[0] * (p[1] - a[1]) - u[1] * (p[0] - a[0])


def _cuts_at(a: F.Point2, b: F.Point2, poly: F.Outline) -> list[float]:
    """Where poly's edges cross or touch the segment a -> b, as its parameters in (0, 1)."""
    out = []
    d = (b[0] - a[0], b[1] - a[1])
    for i in range(len(poly)):
        c, e = poly[i], poly[(i + 1) % len(poly)]
        f = (e[0] - c[0], e[1] - c[1])
        den = d[0] * f[1] - d[1] * f[0]
        if abs(den) > TOL:
            t = ((c[0] - a[0]) * f[1] - (c[1] - a[1]) * f[0]) / den
            v = ((c[0] - a[0]) * d[1] - (c[1] - a[1]) * d[0]) / den
            hits = [t] if -TOL <= v <= 1 + TOL else []
        else:   # parallel: the other edge's ends, where they lie on this line
            hits = [((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] ** 2 + d[1] ** 2)
                    for p in (c, e) if abs(_side(p, a, b)) <= TOL]
        out += [t for t in hits if TOL < t < 1 - TOL]
    return out


def _kept(mid: F.Point2, u: F.Point2, k: int, polys: list[F.Outline]) -> bool:
    """Whether a boundary piece of polys[k] at mid, running along u, is on the union's boundary: inside no other
    polygon, and where it runs along another's boundary only once (the first polygon's) and only the same way."""
    for j, poly in enumerate(polys):
        if j == k:
            continue
        sides = [_side(mid, poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly))]
        if min(sides) > TOL:
            return False
        on = [i for i, s in enumerate(sides) if abs(s) <= TOL]
        if min(sides) >= -TOL and on:
            p, q = poly[on[0]], poly[(on[0] + 1) % len(poly)]
            if (q[0] - p[0]) * u[0] + (q[1] - p[1]) * u[1] < 0 or j < k:
                return False
    return True


def _union(polys: list[F.Outline]) -> F.Outline:
    """The union of convex counter-clockwise outlines as one outline (ValueError when it isn't one ring)."""
    pieces: list[Tuple[F.Point2, F.Point2]] = []
    for k, poly in enumerate(polys):
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]
            ts = sorted([0.0, 1.0] + [t for j, o in enumerate(polys) if j != k for t in _cuts_at(a, b, o)])
            u = _unit((b[0] - a[0], b[1] - a[1]))
            for t0, t1 in zip(ts, ts[1:]):
                p = (a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0)
                q = (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)
                if math.dist(p, q) > TOL and _kept(((p[0] + q[0]) / 2, (p[1] + q[1]) / 2), u, k, polys):
                    pieces.append((p, q))
    ring = [pieces.pop(0)]
    while pieces:
        nxt = [i for i, (p, _) in enumerate(pieces) if math.dist(p, ring[-1][1]) <= CHAIN_TOL]
        if len(nxt) != 1:
            break
        ring.append(pieces.pop(nxt[0]))
    if pieces or math.dist(ring[-1][1], ring[0][0]) > CHAIN_TOL:
        raise ValueError("seoul_towerkit_collar: the shaft's and the wraps' offsets don't make one ring (a wrap must "
                         "meet the shaft)")
    pts = [p for p, _ in ring]
    n = len(pts)
    return tuple(pts[i] for i in range(n) if abs(_side(pts[i], pts[i - 1], pts[(i + 1) % n])) > TOL)


def outer_outline(outline: F.Outline, wraps: Tuple[F.Outline, ...] = ()) -> F.Outline:
    """The union of outline and the wraps, each offset PROUD out (module docstring)."""
    if len(wraps) == 0:
        return _offset(outline)
    return _union([_offset(outline)] + [_offset(w) for w in wraps])


def _edges(outer: F.Outline) -> list[_Edge]:
    turns = _turns(outer, convex=False)
    n = len(outer)
    corner = [max(PIER_W, PROUD * math.sin(t)) if t > 0 else PIER_W for t in turns]
    miter = [PROUD * math.tan(t / 2) if t > 0 else 0.0 for t in turns]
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


def _on_edge(edges: list[_Edge], pts: list[F.Point2], what: str) -> int:
    """The one edge whose outer face holds every point (ValueError otherwise)."""
    on = [i for i, e in enumerate(edges)
          if all(abs((p[0] - e.a[0]) * e.n[0] + (p[1] - e.a[1]) * e.n[1]) <= FACE_TOL
                 and -FACE_TOL <= (p[0] - e.a[0]) * e.u[0] + (p[1] - e.a[1]) * e.u[1] <= e.length + FACE_TOL
                 for p in pts)]
    if len(on) != 1:
        raise ValueError("seoul_towerkit_collar: %s isn't on one edge of the collar's outer face" % what)
    return on[0]


def _checked(e: _Edge, c: _Cut, z0: float, head: float, what: str) -> _Cut:
    """c, refused with its reason when it doesn't fit (module docstring)."""
    frame = SURROUND_W if c.surround else 0.0
    why = None
    if c.s1 - c.s0 <= TOL or c.z1 - c.z0 <= TOL:
        why = "it has no size"
    elif c.region[0] < e.corner0 - TOL or c.region[1] > e.length - e.corner1 + TOL:
        why = "its jambs would cut a corner pier"
    elif c.z0 < z0 - TOL:
        why = "it reaches under the street"
    elif TOL < c.z0 - z0 < frame:
        why = "its sill's surround doesn't fit above the street"
    elif c.z1 + frame > head + TOL:
        why = "it reaches the head and eave (from %.3f)" % head
    if why is not None:
        raise ValueError("seoul_towerkit_collar: %s: %s" % (what, why))
    return _Cut(c.s0, c.s1, max(z0, c.z0), c.z1, c.surround)


def _cuts(edges: list[_Edge], holes: Tuple[Hole, ...], openings: Tuple[Opening, ...], z0: float,
          head: float) -> dict[int, list[_Cut]]:
    """Each hole's and opening's edge and span (module docstring)."""
    found: list[Tuple[int, _Cut, str]] = []
    for h in holes:
        what = "hole at %r" % (h.at,)
        i = _on_edge(edges, [(h.at[0], h.at[1])], what)
        e = edges[i]
        nu = _unit(h.normal)
        if nu[0] * e.n[0] + nu[1] * e.n[1] < 1 - FACE_TOL:
            raise ValueError("seoul_towerkit_collar: %s: its normal isn't its face's" % what)
        s = F.edge_span(e.a, e.at(e.length, 0.0, 0.0)[:2], h.at[:2], h.at[:2])[0]
        c = _Cut(s - h.w / 2, s + h.w / 2, h.at[2] - h.h / 2, h.at[2] + h.h / 2, True)
        found.append((i, _checked(e, c, z0, head, what), what))
    for a, b, oz0, oz1 in openings:
        what = "opening %r to %r" % (a, b)
        i = _on_edge(edges, [a, b], what)
        e = edges[i]
        s0, s1 = F.edge_span(e.a, e.at(e.length, 0.0, 0.0)[:2], a, b)
        found.append((i, _checked(e, _Cut(s0, s1, oz0, oz1, False), z0, head, what), what))
    out: dict[int, list[_Cut]] = {}
    for k, (i, c, what) in enumerate(found):
        for j, other, label in found[:k]:
            if j == i and c.region[0] < other.region[1] and other.region[0] < c.region[1]:
                raise ValueError("seoul_towerkit_collar: %s and %s share a jamb" % (what, label))
        out.setdefault(i, []).append(c)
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
        trim = -X_W / 2 * (span[1] - span[0]) / (z[1] - z[0])   # each end drawn back so its corner meets z0 or the head
        for k, (sa, sb) in enumerate((span, (span[1], span[0]))):
            d = X_FRONT + X_D / 2 + k * SET
            out.append(sink.member(PIECE, e.at(sa, d, z[0]), e.at(sb, d, z[1]), X_W, X_D, finish=V.OAK,
                                   meta=meta[COMPONENT_X], up=up, extend=trim))
    return out


def _hole(sink: SK.Sink, e: _Edge, c: _Cut, z: Span, meta: dict[str, int]) -> list[int]:
    """A hole's or opening's stone jambs, lintel and sill, and a hole's bronze surround."""
    stone, full = meta[COMPONENT_PIER], (0.0, PROUD)
    out = [_box(sink, e, (c.s0 - PIER_W, c.s0), full, z, finish=V.STONE, meta=stone),
           _box(sink, e, (c.s1, c.s1 + PIER_W), full, z, finish=V.STONE, meta=stone)]
    sill = c.z0 - z[0] > TOL
    for lo, hi in ((c.z1, z[1]), (z[0], c.z0)):
        if hi - lo > TOL:
            out.append(_box(sink, e, (c.s0, c.s1), full, (lo, hi), finish=V.STONE, meta=stone))
    if not c.surround:
        return out
    bronze, face = meta[COMPONENT_SURROUND], (-SURROUND_D, SET)
    out.append(_box(sink, e, (c.s0, c.s1), face, (c.z1, c.z1 + SURROUND_W), finish=V.BRONZE, meta=bronze))
    if sill:
        out.append(_box(sink, e, (c.s0, c.s1), face, (c.z0 - SURROUND_W, c.z0), finish=V.BRONZE, meta=bronze))
    jamb_z = (c.z0 - SURROUND_W if sill else z[0], c.z1 + SURROUND_W)
    out.append(_box(sink, e, (c.s0 - SURROUND_W, c.s0), face, jamb_z, finish=V.BRONZE, meta=bronze))
    out.append(_box(sink, e, (c.s1, c.s1 + SURROUND_W), face, jamb_z, finish=V.BRONZE, meta=bronze))
    return out


def _inside_corner(sink: SK.Sink, prev: _Edge, nxt: _Edge, z0: float, z1: float, meta: int) -> list[int]:
    """The stone column filling a reflex vertex's inside corner, behind its two corner piers: two right-triangle
    wedges from the vertex's feet on each face line to the inner corner, z0 to z1."""
    o = nxt.a
    n0, n1 = prev.n, nxt.n
    k = PROUD / (1 + n0[0] * n1[0] + n0[1] * n1[1])
    zm = (z0 + z1) / 2
    inner = (o[0] - (n0[0] + n1[0]) * k, o[1] - (n0[1] + n1[1]) * k, zm)
    return [sink.right_triangle(PIECE, (o[0] - n[0] * PROUD, o[1] - n[1] * PROUD, zm), (o[0], o[1], zm), inner,
                                z1 - z0, finish=V.STONE, meta=meta) for n in (n0, n1)]


def _deck(sink: SK.Sink, e: _Edge, head: float, z1: float, meta: int) -> list[int]:
    """The edge's deck: a box between the shaft edge's ends and a right-triangle wedge at each mitred end."""
    out = [_box(sink, e, (e.miter0, e.length - e.miter1), (0.0, PROUD), (head, z1), finish=V.STONE, meta=meta)]
    zm = (head + z1) / 2
    for foot, end in ((e.miter0, 0.0), (e.length - e.miter1, e.length)):
        if abs(foot - end) >= TR.MIN_LEG:
            out.append(sink.right_triangle(PIECE, e.at(foot, 0.0, zm), e.at(end, 0.0, zm), e.at(foot, PROUD, zm),
                                           HEAD_H, finish=V.STONE, meta=meta))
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


def _drop(k: int, count: int) -> float:
    """How far segment k of a ring is set down, so two neighbours that lap never share a top or bottom plane:
    COPLANAR_SET on every other segment, twice that on the last of an odd ring (which meets the first)."""
    if count % 2 == 1 and k == count - 1:
        return 2 * SET
    return (k % 2) * SET


def eave_parts(sink: SK.Sink, piece: str, segs: list[E.EaveSegment], finish: str, meta: int) -> list[int]:
    """An eave ring's segments as parts (module docstring)."""
    out = []
    count = len(segs)
    for k, seg in enumerate(segs):
        a, u, n = _outer(seg)
        depth = _depth(seg)
        if depth <= TOL:
            raise ValueError("seoul_towerkit_collar.eave_parts: segment %d's inner line isn't behind its outer face"
                             % k)
        length = math.dist(seg.bottom[0][:2], seg.bottom[1][:2])
        ext0 = depth * math.sin(max(0.0, -_turn(_outer(segs[k - 1])[1], u)))
        ext1 = depth * math.sin(max(0.0, -_turn(u, _outer(segs[(k + 1) % count])[1])))
        drop = _drop(k, count)
        zb = seg.bottom[0][2] - drop
        lo, hi = min(seg.top[0][2], seg.top[1][2]) - drop, max(seg.top[0][2], seg.top[1][2]) - drop
        mid = (length + ext1 - ext0) / 2
        c = (a[0] + u[0] * mid - n[0] * depth / 2, a[1] + u[1] * mid - n[1] * depth / 2, (zb + lo) / 2)
        out.append(sink.box(piece, c[0], c[1], c[2], length + ext0 + ext1, depth, lo - zb,
                            math.degrees(math.atan2(u[1], u[0])), finish=finish, meta=meta))
        if hi - lo >= TR.MIN_LEG:
            high, low = (seg.top[1], seg.top[0]) if seg.top[1][2] > seg.top[0][2] else (seg.top[0], seg.top[1])
            sh = (-n[0] * depth / 2, -n[1] * depth / 2, 0.0)
            foot = TR.add((high[0], high[1], lo), sh)
            out.append(sink.right_triangle(piece, foot, TR.add((high[0], high[1], hi), sh),
                                           TR.add((low[0], low[1], lo), sh), depth, finish=finish, meta=meta))
    return out


def eave_edge(sink: SK.Sink, piece: str, segs: list[E.EaveSegment], meta: int) -> list[int]:
    """The bronze edge along an eave ring's top outer edge (each segment's as eave_parts sets it down), set
    COPLANAR_SET into the stone and under its top."""
    out = []
    count = len(segs)
    for k, seg in enumerate(segs):
        _, u, n = _outer(seg)
        down = (0.0, 0.0, -_drop(k, count))
        a3, b3 = TR.add(seg.top[0], down), TR.add(seg.top[1], down)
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
def collar(sink: SK.Sink, outline: F.Outline, z0: float, z1: float, *, holes: Tuple[Hole, ...] = (),
           openings: Tuple[Opening, ...] = (), wraps: Tuple[F.Outline, ...] = ()) -> CollarOut:
    """The collar round outline and the wraps from z0 to z1 (module docstring)."""
    head = z1 - HEAD_H
    if head - z0 <= TOL:
        raise ValueError("seoul_towerkit_collar: z0 %r to z1 %r leaves no room under the %r head" % (z0, z1, HEAD_H))
    outer = outer_outline(outline, wraps)
    edges = _edges(outer)
    cuts = _cuts(edges, holes, openings, z0, head)
    meta = {c: sink.meta(PIECE, c) for c in COMPONENTS}
    parts: list[int] = []
    for i, e in enumerate(edges):
        parts += _edge_parts(sink, e, cuts.get(i, []), z0, z1, meta)
        if _turn(edges[i - 1].u, e.u) < 0:
            parts += _inside_corner(sink, edges[i - 1], e, z0, z1, meta[COMPONENT_PIER])
    segs = E.eave_ring(outer, head - SET, HEAD_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP, V.EAVE_SEGS)
    parts += eave_parts(sink, PIECE, segs, V.STONE, meta[COMPONENT_EAVE])
    parts += eave_edge(sink, PIECE, segs, meta[COMPONENT_EDGE])
    return CollarOut(parts, outer, _eave_line(segs))
