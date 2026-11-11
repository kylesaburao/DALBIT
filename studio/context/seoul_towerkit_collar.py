#!/usr/bin/env python3
"""The shared tower kit's base collar (brief 60 items 12 and 13 as corrected; docs/detail-notes/60-towers/kit.md
"Pieces" 15): a deep stone ring round a tower's base, COLLAR_PROUD proud of the shaft, from the street to the drum's
top, with an eave of lifted corners on top and the stadium's X diagonals, in bronze, behind glass between stone
piers. Writes through a seoul_towerkit_sink.Sink (piece PIECE_COLLAR); its stone, glass and deck are
seoul_towerkit_prism solids, cut by the openings and deck holes. Finishes by role (seoul_towerkit_values): PLINTH for
its stone (piers, jambs, the eave), STONE for its deck, SOFFIT for the eave's underside, the tower's accent metal for the
eave's lip, GLASS, and BRONZE for the X, a hole's surround and a deck hole's ring (the towers carry no wood).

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
- Piers the full depth, outer face to the stone behind (the shaft's or a wrap's face), from z0 to the head
  (z1 - BAND_H): on each edge a corner pier at each end, at a convex vertex COLLAR_PROUD * sin(the vertex's turn) wide
  along the edge (at least the drum's pier width and the mitre's reach), mitred: a rectangle from where the shaft
  edge ends and a right triangle out to the vertex, so the two corner piers of a vertex meet on its mitre; at a reflex
  vertex the drum's pier width, with a stone column (two right triangles, z0 to z1) filling the inside corner behind
  the two; between the corner piers, piers the drum's width (seoul_stadium_wall_dims.PIER_W) at the drum's pier rhythm
  (PIER_PITCH: two of its bays at its glazing line, about 26 studs), the run split into
  round((run + PIER_W) / PIER_PITCH) equal bays. An edge too short for one bay is one stone block.
- In each bay: glass (Kit.Detail.GLASS_T) GLASS_SET behind the outer face, and behind the glass two bronze diagonals
  corner to corner, an X (the stadium forks' branch section seoul_stadium_wall_dims.BRANCH_SECTION); the second
  diagonal sits COPLANAR_SET deeper than the first, so their faces never share a plane.
- The head: a deck BAND_H deep from the shaft face to the outer face, its top flat at z1 (per edge a rectangle and a
  right triangle at each mitred end), walkable COLLAR_PROUD wide: the eave stands wholly outside the outer outline.
- The eave: seoul_towerkit_eave.eave_ring round the outer outline with the band's preset (BAND_H tall, BAND_PROUD out,
  BAND_LIFT over BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS), from the head to z1 on its level runs, lifting at the convex
  vertices and level at the reflex ones; each segment through seoul_towerkit_eave.stone (the band's skin,
  seoul_towerkit_band.SKIN), and where its lifted lip rises above the deck a back plate SKIN thick on its inner face,
  from z1 up to the top plate. Its lip carries the band's edge (seoul_towerkit_band.edge) in `accent`.
- Holes: each a rectangle on the outer face left open through the collar's full depth, with stone jambs PIER_W wide
  each side, a stone lintel and sill, and a bronze surround (FRAME_W wide, EDGE_BRONZE_D proud) on the face round it
  (where a member passes: the roof spines' shoes). Piers and glass the hole's span (jambs included) crosses are cut
  back; a bay it crosses keeps its glass pieces but no X. A hole must lie on one edge's outer face clear of the
  corner piers, under the head with its surround, standing on the street or with room for its sill's surround, and no
  two holes or openings may share a jamb; otherwise ValueError says which.
- Openings: each a plan quad, face_a and face_b on one edge's outer face and shaft_a and shaft_b on the collar's inner
  face (the shaft's or a wrap's), its sides the rays face_a -> shaft_a and face_b -> shaft_b (not necessarily square
  to the face), from z0 to z1. A spec.Cut or a plain rectangle (a, b, z0, z1) is the quad squared through the
  collar's depth. Inside the quad the collar has no stone, glass or X: every solid it reaches is cut along its sides.
  An opening that reaches the collar's top (z1, the drum-side joint) clears the quad from its z0 to z1, deck
  included, and breaks the eave at face_a and face_b (a segment split there, eave_ring.split); the stone beyond its
  sides is its jamb, and it adds only a sill when it stands above the street (b3's joint block fills the rest). Any
  other opening is a door: it clears the quad widened by PIER_W along the face each side from z0 to the head, and
  adds jambs (PIER_W beyond each side, cut along it), a lintel to the head and a sill when raised; it must lie clear
  of the corner piers and under the head. A bay an opening's region reaches keeps no X.
- Deck holes: plan outlines (convex, counter-clockwise) where a column rises through the deck: the deck is cut round
  each, and a bronze ring (FRAME_W wide, EDGE_BRONZE_D tall) sits on the deck round the hole, its inner face on the
  hole's edges (each bar run on to the mitre less COPLANAR_SET, every other bar COPLANAR_SET lower, so their laps
  share no plane). The ring must lie inside the outer outline and off the shaft and the wraps (ValueError).

API
    collar(sink, outline, z0, z1, *, accent, holes=(), openings=(), wraps=(), deck_holes=()) -> CollarOut: the collar
        round the shaft `outline` and the wraps (Outlines) from z0 to z1; accent, the tower's accent metal
        (seoul_towerkit_values.accent_metal).
    Hole(at, normal, w, h): a rectangular hole w wide and h tall centred on the collar's outer face point `at` (its z
        the hole's centre height), that face's outward normal `normal`; with a bronze surround.
    Opening: a Protocol, any value with face_a, face_b, shaft_a, shaft_b (plan points) and z0, z1 (b3's
        seoul_stadium_joint_block.Quad); OpeningQuad, a NamedTuple of those fields. `openings` also takes a
        seoul_towerkit_spec.Cut or a plain (a, b, z0, z1).
    CollarOut(parts, outline, eave_lines): its Parts indices, its outer outline (the face query's collar edges), and
        its eave line for the show as seoul_towerkit_show polylines of Nodes (point, outward normal) at each eave
        segment's top outer point, counter-clockwise: one closed ring (its first node repeated last) when no opening
        breaks the eave, else one open path per run between breaks.
    outer_outline(outline, wraps=()) -> Outline: the union of the shaft outline and the wraps, each offset
        COLLAR_PROUD out (mitred).
    PIER_PITCH: the drum's pier rhythm in studs.

The suite: python3 studio/context/tests/seoul_towerkit_collar_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import NamedTuple, Optional, Protocol, Sequence, Tuple, Union

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as SD  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towerkit_band as B  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_prism as PR  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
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
COMPONENT_RING = "collar_ring"
COMPONENTS = (COMPONENT_PIER, COMPONENT_GLASS, COMPONENT_X, COMPONENT_DECK, COMPONENT_EAVE, COMPONENT_EDGE,
              COMPONENT_SURROUND, COMPONENT_RING)

PROUD = V.COLLAR_PROUD
HEAD_H = V.BAND_H                         # the head (the deck and the eave) is a band deep
PIER_W = WD.PIER_W                        # the drum's pier width
# the drum's pier rhythm: two of its bays at its glazing line, in studs (seoul_towers_lobby_design_plan's pier_pitch)
PIER_PITCH = SD.GLAZING_R / TV.CP["M_PER_STUD"] * math.radians(WD.PIER_PITCH_DEG)
X_W, X_D = WD.BRANCH_SECTION              # the forks' branch section: across, deep
GLASS_T = TV.KIT_GLASS_T
SET = TV.SET                              # Kit.Detail.COPLANAR_SET: lapped faces this far apart
X_FRONT = V.GLASS_SET + GLASS_T + SET     # the first diagonal's front face, behind the glass
SURROUND_W = V.FRAME_W
SURROUND_D = V.EDGE_BRONZE_D
TOL = 1e-6                                # studs: float agreement
CHAIN_TOL = 1e-4                          # studs: the union's pieces meet end to start this near
FACE_TOL = TR.UNIT_EPS                    # studs: a hole's centre this near the outer face lies on it
RING_W, RING_D = V.FRAME_W, V.EDGE_BRONZE_D   # a deck hole's bronze ring: across, tall
UP = (0.0, 0.0, 1.0)
SKIN = B.SKIN                             # the eave's stone skin: the band's

Span = Tuple[float, float]
Rect = Tuple[F.Point2, F.Point2, float, float]   # a plain opening: plan points a and b on the face, z0, z1


@dataclass(frozen=True)
class Hole:
    at: F.Point3
    normal: F.Point2
    w: float
    h: float


class Opening(Protocol):
    """An opening's plan quad (seoul_stadium_joint_block.Quad passes by its fields)."""

    @property
    def face_a(self) -> F.Point2: ...

    @property
    def face_b(self) -> F.Point2: ...

    @property
    def shaft_a(self) -> F.Point2: ...

    @property
    def shaft_b(self) -> F.Point2: ...

    @property
    def z0(self) -> float: ...

    @property
    def z1(self) -> float: ...


class OpeningQuad(NamedTuple):
    """An Opening as a value."""
    face_a: F.Point2
    face_b: F.Point2
    shaft_a: F.Point2
    shaft_b: F.Point2
    z0: float
    z1: float


AnyOpening = Union[Opening, SP.Cut, Rect]


@dataclass(frozen=True)
class CollarOut:
    parts: list[int]
    outline: F.Outline
    eave_lines: list[list[SH.Node]]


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

    def s(self, p: Sequence[float]) -> float:
        return (p[0] - self.a[0]) * self.u[0] + (p[1] - self.a[1]) * self.u[1]

    def d(self, p: Sequence[float]) -> float:
        """How far p lies inward of the outer face."""
        return -((p[0] - self.a[0]) * self.n[0] + (p[1] - self.a[1]) * self.n[1])


@dataclass(frozen=True)
class _Cut:
    s0: float             # a hole's span along the edge and the heights left open
    s1: float
    z0: float
    z1: float
    surround: bool        # a hole's bronze surround

    @property
    def region(self) -> Span:
        return (self.s0 - PIER_W, self.s1 + PIER_W)


@dataclass(frozen=True)
class _Open:
    """An opening on edge `edge`: its plan quad, its heights, its span along the outer face, whether it reaches the
    collar's top, and the region cleared for it (a door's widened by its jambs)."""
    edge: int
    quad: F.Outline
    z0: float
    z1: float
    span: Span
    through: bool
    region: PR.Region
    jambs: Tuple[F.Outline, ...]    # a door's two jambs' plans (none for one reaching the top)
    what: str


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
    miter = [PROUD * math.tan(t / 2) if t > 0 else 0.0 for t in turns]
    corner = [max(PIER_W, PROUD * math.sin(t), m) if t > 0 else PIER_W for t, m in zip(turns, miter)]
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
    """A hole, refused with its reason when it doesn't fit (module docstring)."""
    why = None
    if c.s1 - c.s0 <= TOL or c.z1 - c.z0 <= TOL:
        why = "it has no size"
    elif c.region[0] < e.corner0 - TOL or c.region[1] > e.length - e.corner1 + TOL:
        why = "its jambs would cut a corner pier"
    elif c.z0 < z0 - TOL:
        why = "it reaches under the street"
    elif TOL < c.z0 - z0 < SURROUND_W:
        why = "its sill's surround doesn't fit above the street"
    elif c.z1 + SURROUND_W > head + TOL:
        why = "it reaches the head and eave (from %.3f)" % head
    if why is not None:
        raise ValueError("seoul_towerkit_collar: %s: %s" % (what, why))
    return _Cut(c.s0, c.s1, max(z0, c.z0), c.z1, c.surround)


def _holes(edges: list[_Edge], holes: Tuple[Hole, ...], z0: float, head: float) -> list[Tuple[int, _Cut, str]]:
    """Each hole's edge and span (module docstring)."""
    found: list[Tuple[int, _Cut, str]] = []
    for h in holes:
        what = "hole at %r" % (h.at,)
        i = _on_edge(edges, [(h.at[0], h.at[1])], what)
        e = edges[i]
        nu = _unit(h.normal)
        if nu[0] * e.n[0] + nu[1] * e.n[1] < 1 - FACE_TOL:
            raise ValueError("seoul_towerkit_collar: %s: its normal isn't its face's" % what)
        s = e.s(h.at)
        c = _Cut(s - h.w / 2, s + h.w / 2, h.at[2] - h.h / 2, h.at[2] + h.h / 2, True)
        found.append((i, _checked(e, c, z0, head, what), what))
    return found


def _as_quad(edges: list[_Edge], o: AnyOpening) -> Tuple[int, F.Point2, F.Point2, F.Point2, F.Point2, float, float]:
    """An opening of any accepted kind as (edge, face_lo, face_hi, shaft_lo, shaft_hi, z0, z1), lo the end with the
    smaller s along the edge; a Cut or a plain rectangle squared through the collar's depth."""
    if isinstance(o, SP.Cut):
        rect: Optional[Rect] = (o.a, o.b, o.z0, o.z1)
    elif isinstance(o, tuple) and not hasattr(o, "face_a"):
        rect = (o[0], o[1], o[2], o[3])
    else:
        rect = None
    if rect is not None:
        a, b, oz0, oz1 = rect
        what = "opening %r to %r" % (a, b)
        i = _on_edge(edges, [a, b], what)
        e = edges[i]
        lo, hi = (a, b) if e.s(a) <= e.s(b) else (b, a)
        inward = (-e.n[0] * PROUD, -e.n[1] * PROUD)
        return (i, lo, hi, (lo[0] + inward[0], lo[1] + inward[1]), (hi[0] + inward[0], hi[1] + inward[1]), oz0, oz1)
    q: Opening = o   # type: ignore[assignment]
    what = "opening %r to %r" % (q.face_a, q.face_b)
    i = _on_edge(edges, [q.face_a, q.face_b], what)
    e = edges[i]
    for p in (q.shaft_a, q.shaft_b):
        if abs(e.d(p) - PROUD) > FACE_TOL:
            raise ValueError("seoul_towerkit_collar: %s: shaft point %r isn't on the collar's inner face" % (what, p))
    if e.s(q.face_a) <= e.s(q.face_b):
        return (i, q.face_a, q.face_b, q.shaft_a, q.shaft_b, q.z0, q.z1)
    return (i, q.face_b, q.face_a, q.shaft_b, q.shaft_a, q.z0, q.z1)


def _openings(edges: list[_Edge], openings: Tuple[AnyOpening, ...], z0: float, z1: float) -> list[_Open]:
    """Each opening's quad, span and cleared region, refused with its reason when it doesn't fit (module
    docstring)."""
    head = z1 - HEAD_H
    out = []
    for o in openings:
        i, fa, fb, sa, sb, oz0, oz1 = _as_quad(edges, o)
        e = edges[i]
        what = "opening %r to %r" % (fa, fb)
        through = oz1 >= z1 - TOL
        why = None
        if e.s(fb) - e.s(fa) <= TOL or oz1 - oz0 <= TOL:
            why = "it has no size"
        elif oz0 < z0 - TOL:
            why = "it reaches under the street"
        elif oz1 > z1 + TOL:
            why = "it reaches over the collar's top"
        elif not through and oz1 > head + TOL:
            why = "it reaches the head and eave (from %.3f) but not the collar's top" % head
        elif e.s(sb) - e.s(sa) <= TOL:
            why = "its sides cross inside the collar"
        quad = PR.ccw((fa, fb, sb, sa))
        jambs: Tuple[F.Outline, ...] = ()
        if not through:
            u = (e.u[0] * PIER_W, e.u[1] * PIER_W)
            fa_, sa_ = (fa[0] - u[0], fa[1] - u[1]), (sa[0] - u[0], sa[1] - u[1])
            fb_, sb_ = (fb[0] + u[0], fb[1] + u[1]), (sb[0] + u[0], sb[1] + u[1])
            jambs = (PR.ccw((fa_, fa, sa, sa_)), PR.ccw((fb, fb_, sb_, sb)))
            ends = [e.s(p) for p in (fa_, sa_, fb_, sb_)]
            if why is None and (min(ends) < e.corner0 - TOL or max(ends) > e.length - e.corner1 + TOL):
                why = "its jambs would cut a corner pier"
            region = PR.Region(PR.ccw((fa_, fb_, sb_, sa_)), z0, head)
        else:
            region = PR.Region(quad, max(z0, oz0), z1)
        if why is not None:
            raise ValueError("seoul_towerkit_collar: %s: %s" % (what, why))
        out.append(_Open(i, quad, max(z0, oz0), min(z1, oz1), (e.s(fa), e.s(fb)), through, region, jambs, what))
    return out


def _no_shared_jambs(edges: list[_Edge], holes: list[Tuple[int, _Cut, str]], opens: list[_Open]) -> None:
    """Refuses two holes or openings whose cleared regions (jambs included) overlap."""
    regions = [(_rect(edges[i], c.region, (0.0, PROUD)), what) for i, c, what in holes]
    regions += [(o.region.poly, o.what) for o in opens]
    for k, (poly, what) in enumerate(regions):
        for other, label in regions[:k]:
            if PR.overlaps(poly, other):
                raise ValueError("seoul_towerkit_collar: %s and %s share a jamb" % (what, label))


def _rect(e: _Edge, s: Span, d: Span) -> F.Outline:
    """The plan rectangle over s along the edge and d inward of its outer face."""
    return PR.ccw([e.at(s[0], d[0], 0.0)[:2], e.at(s[1], d[0], 0.0)[:2], e.at(s[1], d[1], 0.0)[:2],
                   e.at(s[0], d[1], 0.0)[:2]])


# ---------------------------------------------------------------------------------------------------- the body
def _box(sink: SK.Sink, e: _Edge, s: Span, d: Span, z: Span, *, finish: str, meta: int) -> int:
    """A box over s, d and z in the edge's frame."""
    c = e.at((s[0] + s[1]) / 2, (d[0] + d[1]) / 2, (z[0] + z[1]) / 2)
    yaw = math.degrees(math.atan2(e.u[1], e.u[0]))
    return sink.box(PIECE, c[0], c[1], c[2], s[1] - s[0], d[1] - d[0], z[1] - z[0], yaw, finish=finish, meta=meta)


def _bay(sink: SK.Sink, e: _Edge, span: Span, regions: list[Span], z: Span, clear: bool,
         meta: dict[str, int]) -> Tuple[list[PR.Solid], list[int]]:
    """One bay's glass (cut round any hole) and, when nothing crosses it (clear), its X."""
    pieces = _minus(span, regions)
    glass = [PR.Solid(_rect(e, g, (V.GLASS_SET, V.GLASS_SET + GLASS_T)), z[0], z[1], V.GLASS, meta[COMPONENT_GLASS])
             for g in pieces]
    out = []
    if pieces == [span] and clear:
        up = (e.n[0], e.n[1], 0.0)
        trim = -X_W / 2 * (span[1] - span[0]) / (z[1] - z[0])   # each end drawn back so its corner meets z0 or the head
        for k, (sa, sb) in enumerate((span, (span[1], span[0]))):
            d = X_FRONT + X_D / 2 + k * SET
            out.append(sink.member(PIECE, e.at(sa, d, z[0]), e.at(sb, d, z[1]), X_W, X_D, finish=V.BRONZE,
                                   meta=meta[COMPONENT_X], up=up, extend=trim))
    return glass, out


def _hole(sink: SK.Sink, e: _Edge, c: _Cut, z: Span, meta: dict[str, int]) -> Tuple[list[PR.Solid], list[int]]:
    """A hole's stone jambs, lintel and sill, and its bronze surround."""
    stone, full = meta[COMPONENT_PIER], (0.0, PROUD)
    solids = [PR.Solid(_rect(e, (c.s0 - PIER_W, c.s0), full), z[0], z[1], V.PLINTH, stone),
              PR.Solid(_rect(e, (c.s1, c.s1 + PIER_W), full), z[0], z[1], V.PLINTH, stone)]
    sill = c.z0 - z[0] > TOL
    for lo, hi in ((c.z1, z[1]), (z[0], c.z0)):
        if hi - lo > TOL:
            solids.append(PR.Solid(_rect(e, (c.s0, c.s1), full), lo, hi, V.PLINTH, stone))
    bronze, face = meta[COMPONENT_SURROUND], (-SURROUND_D, SET)
    out = [_box(sink, e, (c.s0, c.s1), face, (c.z1, c.z1 + SURROUND_W), finish=V.BRONZE, meta=bronze)]
    if sill:
        out.append(_box(sink, e, (c.s0, c.s1), face, (c.z0 - SURROUND_W, c.z0), finish=V.BRONZE, meta=bronze))
    jamb_z = (c.z0 - SURROUND_W if sill else z[0], c.z1 + SURROUND_W)
    out.append(_box(sink, e, (c.s0 - SURROUND_W, c.s0), face, jamb_z, finish=V.BRONZE, meta=bronze))
    out.append(_box(sink, e, (c.s1, c.s1 + SURROUND_W), face, jamb_z, finish=V.BRONZE, meta=bronze))
    return solids, out


def _door(o: _Open, z0: float, head: float, meta: int) -> list[PR.Solid]:
    """An opening's own stone: a door's jambs (PIER_W along the face beyond each side, cut along its sides), lintel
    and sill; an opening reaching the top has only its sill (when it stands above the street)."""
    out = []
    if o.z0 - z0 > TOL:
        out.append(PR.Solid(o.quad, z0, o.z0, V.PLINTH, meta))
    out += [PR.Solid(j, z0, head, V.PLINTH, meta) for j in o.jambs]
    if not o.through and head - o.z1 > TOL:
        out.append(PR.Solid(o.quad, o.z1, head, V.PLINTH, meta))
    return out


def _pier(e: _Edge, span: Span, z0: float, head: float, meta: int) -> list[PR.Solid]:
    """A pier over span; a corner pier at a convex vertex mitred: a rectangle from the mitre's foot (where the shaft
    edge ends) and a right triangle out to the vertex, so the two corner piers of a vertex meet on its mitre."""
    full = (0.0, PROUD)
    out = []
    for end, foot, at in ((0.0, e.miter0, span[0]), (e.length, e.length - e.miter1, span[1])):
        if abs(at - end) <= TOL and abs(foot - end) >= TR.MIN_LEG:
            out.append(PR.Solid(PR.ccw([e.at(foot, 0.0, 0.0)[:2], e.at(end, 0.0, 0.0)[:2], e.at(foot, PROUD, 0.0)[:2]]),
                              z0, head, V.PLINTH, meta))
            span = (foot, span[1]) if end == 0.0 else (span[0], foot)
    if span[1] - span[0] > TOL:
        out.append(PR.Solid(_rect(e, span, full), z0, head, V.PLINTH, meta))
    return out


def _inside_corner(prev: _Edge, nxt: _Edge, z0: float, z1: float, meta: int) -> list[PR.Solid]:
    """The stone column filling a reflex vertex's inside corner, behind its two corner piers: two right triangles
    from the vertex's feet on each face line to the inner corner, z0 to z1."""
    o = nxt.a
    n0, n1 = prev.n, nxt.n
    k = PROUD / (1 + n0[0] * n1[0] + n0[1] * n1[1])
    inner = (o[0] - (n0[0] + n1[0]) * k, o[1] - (n0[1] + n1[1]) * k)
    return [PR.Solid(PR.ccw([(o[0] - n[0] * PROUD, o[1] - n[1] * PROUD), o, inner]), z0, z1, V.PLINTH, meta)
            for n in (n0, n1)]


def _deck(e: _Edge, head: float, z1: float, meta: int) -> list[PR.Solid]:
    """The edge's deck: a rectangle between the shaft edge's ends and a right triangle at each mitred end."""
    out = [PR.Solid(_rect(e, (e.miter0, e.length - e.miter1), (0.0, PROUD)), head, z1, V.STONE, meta)]
    for foot, end in ((e.miter0, 0.0), (e.length - e.miter1, e.length)):
        if abs(foot - end) >= TR.MIN_LEG:
            out.append(PR.Solid(PR.ccw([e.at(foot, 0.0, 0.0)[:2], e.at(end, 0.0, 0.0)[:2], e.at(foot, PROUD, 0.0)[:2]]),
                              head, z1, V.STONE, meta))
    return out


def _touches(e: _Edge, span: Span, z: Span, opens: list[_Open]) -> bool:
    """Whether an opening's cleared region reaches the bay over span (plan and height)."""
    bay = _rect(e, span, (0.0, PROUD))
    return any(o.region.z0 < z[1] - TOL and o.region.z1 > z[0] + TOL and PR.overlaps(bay, o.region.poly) for o in opens)


def _edge_body(sink: SK.Sink, e: _Edge, cuts: list[_Cut], opens: list[_Open], z0: float, z1: float,
               meta: dict[str, int]) -> Tuple[list[PR.Solid], list[int]]:
    """One edge's piers, bays, holes and deck: the solids, and the parts written directly (X, surrounds)."""
    head = z1 - HEAD_H
    regions = [c.region for c in cuts]
    piers, bays = _layout(e)
    solids = [sd for p in piers for sp in _minus(p, regions) for sd in _pier(e, sp, z0, head, meta[COMPONENT_PIER])]
    parts: list[int] = []
    for b in bays:
        glass, xs = _bay(sink, e, b, regions, (z0, head), not _touches(e, b, (z0, head), opens), meta)
        solids += glass
        parts += xs
    for c in cuts:
        more, bronze = _hole(sink, e, c, (z0, head), meta)
        solids += more
        parts += bronze
    return solids + _deck(e, head, z1, meta[COMPONENT_DECK]), parts


# ---------------------------------------------------------------------------------------------------- deck holes
def _inside_poly(p: F.Point2, poly: F.Outline) -> bool:
    """Whether p lies inside the simple polygon poly (on its boundary counts as outside)."""
    hit = False
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if abs(_side(p, a, b)) <= TOL and min(a[0], b[0]) - TOL <= p[0] <= max(a[0], b[0]) + TOL \
                and min(a[1], b[1]) - TOL <= p[1] <= max(a[1], b[1]) + TOL:
            return False
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            hit = not hit
    return hit


def _ring_points(hole: F.Outline) -> list[F.Point2]:
    """The deck hole's ring's outer corners: the hole offset RING_W out, mitred."""
    n = len(hole)
    normals = [F.edge_normal(hole[i], hole[(i + 1) % n]) for i in range(n)]
    out = []
    for i in range(n):
        a, b = normals[i - 1], normals[i]
        k = RING_W / (1 + a[0] * b[0] + a[1] * b[1])
        out.append((hole[i][0] + (a[0] + b[0]) * k, hole[i][1] + (a[1] + b[1]) * k))
    return out


def _check_deck_hole(hole: F.Outline, outer: F.Outline, solid: Sequence[F.Outline]) -> None:
    """Refuses a deck hole whose ring doesn't lie on the deck: inside the outer outline, clear of the shaft and the
    wraps."""
    ring = _ring_points(hole)
    if not all(_inside_poly(p, outer) for p in ring) or any(_inside_poly(p, s) for p in ring for s in solid):
        raise ValueError("seoul_towerkit_collar: deck hole %r and its ring don't lie on the collar's deck" % (hole,))


def _deck_ring(sink: SK.Sink, hole: F.Outline, z1: float, meta: int) -> list[int]:
    """The bronze ring round a deck hole: per hole edge a member RING_W wide and RING_D tall on the deck, its inner face
    on the hole's edge; each end runs on to the mitre less COPLANAR_SET (so no end face lies in its neighbour's outer
    face), and every other member is COPLANAR_SET lower (twice that on the last of an odd ring), so the tops lapping
    at the corners never share a plane."""
    n = len(hole)
    out = []
    for i in range(n):
        a, b = hole[i], hole[(i + 1) % n]
        nrm = F.edge_normal(a, b)
        u = _unit((b[0] - a[0], b[1] - a[1]))
        prev = _unit((a[0] - hole[i - 1][0], a[1] - hole[i - 1][1]))
        nxt = _unit((hole[(i + 2) % n][0] - b[0], hole[(i + 2) % n][1] - b[1]))
        ext0 = RING_W * math.tan(abs(_turn(prev, u)) / 2) - SET
        ext1 = RING_W * math.tan(abs(_turn(u, nxt)) / 2) - SET
        tall = RING_D - SET * ((i % 2) + (1 if n % 2 == 1 and i == n - 1 else 0))
        zc = z1 + tall / 2
        off = (nrm[0] * RING_W / 2, nrm[1] * RING_W / 2)
        p0 = (a[0] + off[0] - u[0] * ext0, a[1] + off[1] - u[1] * ext0, zc)
        p1 = (b[0] + off[0] + u[0] * ext1, b[1] + off[1] + u[1] * ext1, zc)
        out.append(sink.member(PIECE, p0, p1, RING_W, tall, finish=V.BRONZE, meta=meta, up=UP))
    return out


# ---------------------------------------------------------------------------------------------------- eave
def _breaks(ring: list[E.EaveSegment], edges: list[_Edge], opens: list[_Open]) -> list[Tuple[E.EaveSegment, bool]]:
    """The ring's segments in order, each kept or not: segments over an opening that reaches the top are dropped
    (split where the opening's span ends inside one)."""
    spans = [(o.edge, o.span) for o in opens if o.through]
    out: list[Tuple[E.EaveSegment, bool]] = []
    for seg in ring:
        pieces = [seg]
        for side, (sa, sb) in spans:
            if side != seg.side:
                continue
            nxt = []
            for p in pieces:
                e = edges[side]
                s0, s1 = e.s(p.inner[0]), e.s(p.inner[1])
                for cut in (sa, sb):
                    if s0 + TOL < cut < s1 - TOL:
                        first, second = E.split(p, (cut - s0) / (s1 - s0))
                        nxt += [first]
                        p, s0 = second, cut
                nxt.append(p)
            pieces = nxt
        for p in pieces:
            e = edges[p.side]
            mid = (e.s(p.inner[0]) + e.s(p.inner[1])) / 2
            out.append((p, not any(side == p.side and sa - TOL <= mid <= sb + TOL for side, (sa, sb) in spans)))
    return out


def _runs(marked: list[Tuple[E.EaveSegment, bool]]) -> Tuple[list[list[E.EaveSegment]], bool]:
    """The kept segments as runs between breaks, and whether the ring is whole (one closed run)."""
    if all(keep for _, keep in marked):
        return [[seg for seg, _ in marked]], True
    start = next(k for k, (_, keep) in enumerate(marked) if not keep)
    order = marked[start:] + marked[:start]
    runs: list[list[E.EaveSegment]] = []
    for seg, keep in order:
        if not keep:
            if len(runs) == 0 or len(runs[-1]) > 0:
                runs.append([])
            continue
        runs[-1].append(seg)
    return [r for r in runs if len(r) > 0], False


def _back(sink: SK.Sink, seg: E.EaveSegment, z1: float, meta: int) -> list[int]:
    """The lifted lip's back above the deck (z1): a plate SKIN thick on the eave's inner face, from z1 up to the top
    plate's underside there (SKIN under the top along the normal of the plate's triangle on the inner edge)."""
    if seg.level:
        return []
    inset = (seg.top[0][0] - seg.mitre[0][0] * SKIN, seg.top[0][1] - seg.mitre[0][1] * SKIN, seg.top[0][2])
    normal = TR.unit(TR.cross(TR.sub(inset, seg.top_inner[0]), TR.sub(seg.top_inner[1], seg.top_inner[0])), "collar")
    drop = SKIN / max(abs(normal[2]), TR.UNIT_EPS)
    hs = [seg.top_inner[e][2] - drop for e in (0, 1)]
    if max(hs) - z1 < TR.MIN_LEG:
        return []
    i0, i1 = seg.inner
    pts: list[F.Point3]
    if min(hs) - z1 >= TR.MIN_LEG:
        pts = [(i0[0], i0[1], z1), (i1[0], i1[1], z1), (i1[0], i1[1], hs[1]), (i0[0], i0[1], hs[0])]
    else:
        lo, hi = (0, 1) if hs[0] < hs[1] else (1, 0)
        t = (z1 - hs[lo]) / (hs[hi] - hs[lo])
        x = (seg.inner[lo][0] + (seg.inner[hi][0] - seg.inner[lo][0]) * t,
             seg.inner[lo][1] + (seg.inner[hi][1] - seg.inner[lo][1]) * t)
        if math.dist(x, seg.inner[hi]) < TR.MIN_LEG:
            return []
        pts = [(x[0], x[1], z1), (seg.inner[hi][0], seg.inner[hi][1], z1),
               (seg.inner[hi][0], seg.inner[hi][1], hs[hi])]
    c = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts), sum(p[2] for p in pts) / len(pts))
    inside = (c[0] + seg.normal[0] * SKIN, c[1] + seg.normal[1] * SKIN, c[2])
    return E.slab_polygon(sink, PIECE, pts, SKIN, inside, finish=V.PLINTH, meta=meta)


def _eave_line(run: list[E.EaveSegment], closed: bool) -> list[SH.Node]:
    """A run's top outer points with their outward normals (the mean of the two faces at a joint); a ring closed."""
    nodes: list[SH.Node] = []
    for k, seg in enumerate(run):
        if k == 0 and not closed:
            m = seg.normal
        else:
            prev = run[k - 1].normal
            m = _unit((prev[0] + seg.normal[0], prev[1] + seg.normal[1]))
        nodes.append((seg.top[0], (m[0], m[1], 0.0)))
    if closed:
        return nodes + nodes[:1]
    last = run[-1]
    return nodes + [(last.top[1], (last.normal[0], last.normal[1], 0.0))]


def _eave(sink: SK.Sink, outer: F.Outline, edges: list[_Edge], opens: list[_Open], z1: float, accent: str,
          meta: dict[str, int]) -> Tuple[list[int], list[list[SH.Node]]]:
    """The eave round the outer outline, broken over the openings that reach the top (module docstring)."""
    ring = E.eave_ring(outer, z1 - HEAD_H, HEAD_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP,
                       V.EAVE_SEGS)
    runs, closed = _runs(_breaks(ring, edges, opens))
    parts: list[int] = []
    lines = []
    for run in runs:
        for k, seg in enumerate(run):
            ends = () if closed else tuple(e for e, last in ((0, k == 0), (1, k == len(run) - 1)) if last)
            parts += E.stone(sink, PIECE, seg, skin=SKIN, finish=V.PLINTH, underside=V.SOFFIT,
                             meta=meta[COMPONENT_EAVE], component=COMPONENT_EAVE, breaks=ends)
            parts += _back(sink, seg, z1, meta[COMPONENT_EAVE])
        parts += B.edge(sink, PIECE, run, finish=accent, meta=meta[COMPONENT_EDGE], closed=closed)
        lines.append(_eave_line(run, closed))
    return parts, lines


# ---------------------------------------------------------------------------------------------------- the collar
def collar(sink: SK.Sink, outline: F.Outline, z0: float, z1: float, *, accent: str, holes: Tuple[Hole, ...] = (),
           openings: Tuple[AnyOpening, ...] = (), wraps: Tuple[F.Outline, ...] = (),
           deck_holes: Tuple[F.Outline, ...] = ()) -> CollarOut:
    """The collar round outline and the wraps from z0 to z1 (module docstring)."""
    head = z1 - HEAD_H
    if head - z0 <= TOL:
        raise ValueError("seoul_towerkit_collar: z0 %r to z1 %r leaves no room under the %r head" % (z0, z1, HEAD_H))
    outer = outer_outline(outline, wraps)
    edges = _edges(outer)
    found = _holes(edges, holes, z0, head)
    opens = _openings(edges, openings, z0, z1)
    _no_shared_jambs(edges, found, opens)
    for h in deck_holes:
        _check_deck_hole(h, outer, (outline,) + tuple(wraps))
    meta = {c: sink.meta(PIECE, c) for c in COMPONENTS}
    solids: list[PR.Solid] = []
    parts: list[int] = []
    for i, e in enumerate(edges):
        body, direct = _edge_body(sink, e, [c for j, c, _ in found if j == i], opens, z0, z1, meta)
        solids += body
        parts += direct
        if _turn(edges[i - 1].u, e.u) < 0:
            solids += _inside_corner(edges[i - 1], e, z0, z1, meta[COMPONENT_PIER])
    solids = PR.clip(solids, [o.region for o in opens])
    solids = PR.clip(solids, [PR.Region(PR.ccw(h), head, z1) for h in deck_holes], only=meta[COMPONENT_DECK])
    for o in opens:
        solids += _door(o, z0, head, meta[COMPONENT_PIER])
    for sd in solids:
        parts += PR.write(sink, PIECE, sd)
    for h in deck_holes:
        parts += _deck_ring(sink, PR.ccw(h), z1, meta[COMPONENT_RING])
    eave, lines = _eave(sink, outer, edges, opens, z1, accent, meta)
    return CollarOut(parts + eave, outer, lines)
