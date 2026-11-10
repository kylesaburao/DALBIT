"""The stadium roof lattice's diamond-angle pieces (brief 50 items 9 and 30, the user: "Continue the diamonds"; b1's
section `Roof`): pure layout for seoul_roof_ribs_layout.Builder, values passed in, no rows and no ctx. seoul_roof_ribs'
docstring is the lattice's design.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

Where a lobe's two pencils run nearly side by side (the band along the line between their foci) the second family's
ribs are cut away where they come close to the first's (Builder.hole), so a rib can run far with no crossing. Along
every such stretch (longer than UNCROSSED_PITCHES rib pitches between two crossings, or a crossing and the rib's end:
a first family rib's whole built extent, or one run of a second family rib, whose run ends are its crossings) short oak
cross pieces stand every dims.RIB_PITCH, wider where the bearing is shallow so neighbouring pieces stand
CROSS_CLEAR_WIDTHS rib widths apart square to it. Their bearing is the other family's at the stretch's crossing (the
one before it, else the one after) when that crosses at a diamond's angle (sine at least CROSS_CLEAR_WIDTHS rib
widths over a pitch), else the nearest such crossing's in the lobe, else the lobe's steepest. Each piece runs from its
rib toward the neighbouring rib of its family (the next in the fan, the previous for the fan's last rib) and ends at
the first rib of either family it meets within CROSS_REACH_PITCHES pitches: a run of family CROSS, seated exactly as a
second family run is (Builder.hole, rib_face, run, end_at), wedge fills and all. A piece meeting none is not built and
is counted (N_CROSS_LEFT). No node plates stand at these pieces: they are the band's bracing, not the lattice's
crossings (a node is a plate, its bolt caps and two tenon ends, more than the band's budget holds).

API
    crossings(rib, ends, reach) -> [(s, bearing)]: along the rib line `rib` (a RibLine), the plan parameters where a
        piece end lies within `reach` of its centre line (ends: (plan point, plan unit direction of that piece)),
        sorted, each with that piece's direction.
    uncrossed(extent, points, limit, along, least) -> [(a, b, bearing)]: the stretches of a rib's extent (a0, a1)
        longer than limit between consecutive crossings (points from crossings), each with the bearing of the nearest
        crossing before it, else after, that crosses the rib's direction `along` with a sine at least `least` (None
        when none does).
    runs(rib, pieces, reach) -> [(s0, s1)]: a rib's built runs along its line, its pieces' spans joined at stations.
    lobe(b, k, families) -> None: builds lobe k's cross pieces through Builder b (families: the lobe's first and second
        family RibLines), after both families' runs.
"""
from __future__ import annotations

import math
from typing import Any, Optional, Sequence

import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_ribs_layout as layout   # its records and Builder (it imports this module back for its lobes)

Point2 = tuple[float, float]
Bearing = Optional[Point2]

UNCROSSED_PITCHES = 5      # a construction parameter, where the diamond pieces start (the user's "Continue the
                           # diamonds"): a stretch with no crossing for this many rib pitches is uncrossed, since the
                           # lattice's diamonds cross a first family rib at most four pitches apart outside the band
CROSS_REACH_PITCHES = 12   # a cross piece reaches its neighbouring rib within this many pitches along its bearing
CROSS_CLEAR_WIDTHS = 2     # a construction parameter, the diamond angle's least sine: cross pieces a pitch apart
                           # along their rib stand at least this many rib widths apart square to their bearing (a width
                           # of oak, one of clear), so neighbouring pieces never touch


def _cross2(a: Point2, b: Point2) -> float:
    return a[0] * b[1] - a[1] * b[0]


def crossings(first: Any, ends: Sequence[tuple[Point2, Point2]], reach: float) -> list[tuple[float, Point2]]:
    out = []
    for p, d in ends:
        rel = (p[0] - first.line.a[0], p[1] - first.line.a[1])
        if abs(_cross2(first.d, rel)) <= reach:
            out.append((rel[0] * first.d[0] + rel[1] * first.d[1], d))
    return sorted(out)


def uncrossed(extent: tuple[float, float], points: Sequence[tuple[float, Point2]], limit: float, along: Point2,
              least: float) -> list[tuple[float, float, Bearing]]:
    inside = [(s, d) for s, d in points if extent[0] < s < extent[1]]
    marks = [extent[0]] + [s for s, _ in inside] + [extent[1]]
    out = []
    for m, (a, b) in enumerate(zip(marks, marks[1:])):
        if b - a > limit:
            before = [d for _, d in reversed(inside[:m]) if abs(_cross2(along, d)) >= least]
            after = [d for _, d in inside[m:] if abs(_cross2(along, d)) >= least]
            out.append((a, b, before[0] if len(before) > 0 else (after[0] if len(after) > 0 else None)))
    return out


def runs(rib: Any, pieces: Sequence[Any], reach: float) -> list[tuple[float, float]]:
    """A rib's built runs as plan parameter ranges along its line: its pieces' (Parts with c, ex, sx) spans, those
    within reach of each other (a station) joined."""
    spans = []
    for p in pieces:
        c = (p.c[0] - rib.line.a[0]) * rib.d[0] + (p.c[1] - rib.line.a[1]) * rib.d[1]
        half = abs(p.ex[0] * rib.d[0] + p.ex[1] * rib.d[1]) * p.sx / 2
        spans.append((c - half, c + half))
    out: list[tuple[float, float]] = []
    for a, z in sorted(spans):
        if len(out) > 0 and a - out[-1][1] <= reach:
            out[-1] = (out[-1][0], max(out[-1][1], z))
        else:
            out.append((a, z))
    return out


def _ends(b: Any, k: int, families: Sequence[int]) -> list[tuple[Point2, Point2]]:
    """Every built rib piece end of lobe k's given families (plan point, the piece's plan direction)."""
    out = []
    for p in b.parts:
        if p.component != layout.C_RIB or p.owner[1] != k or p.owner[2] // layout.FAMILY_STRIDE not in families:
            continue
        d = geom.unit2((p.ex[0], p.ex[1]))
        for sign in (-1.0, 1.0):
            out.append(((p.c[0] + sign * p.ex[0] * p.sx / 2, p.c[1] + sign * p.ex[1] * p.sx / 2), d))
    return out


def lobe(b: Any, k: int, families: Sequence[Sequence[Any]]) -> None:
    """Lobe k's cross pieces, along each built rib of either family (families: [the first's RibLines, the
    second's])."""
    pitch = b.dims.RIB_PITCH
    least = CROSS_CLEAR_WIDTHS * b.sz.w / pitch
    through = [r for fam in families for r in fam if layout.rib_key(r) in b.rib_extent]
    for fam, ribs in zip((layout.FIRST, layout.SECOND), families):
        built = [r for r in ribs if layout.rib_key(r) in b.rib_extent]
        others = tuple(f for f in (layout.FIRST, layout.SECOND, layout.CROSS) if f != fam)
        for n, rib in enumerate(built):
            neighbour = built[n + 1] if n + 1 < len(built) else (built[n - 1] if n > 0 else None)
            if neighbour is not None:
                own = [p for p in b.parts if p.component == layout.C_RIB and p.owner[1] == k
                       and p.owner[2] == layout.rib_key(rib)[1]]
                _along(b, k, rib, neighbour, through, _ends(b, k, others), runs(rib, own, b.sz.w), pitch, least)


def _along(b: Any, k: int, rib: Any, neighbour: Any, through: Sequence[Any], ends: Sequence[tuple[Point2, Point2]],
           own: Sequence[tuple[float, float]], pitch: float, least: float) -> None:
    """The cross pieces along one rib's uncrossed stretches (module docstring): a first family rib's whole built
    extent, crossed where the other pieces end on it; each of a second family rib's runs, crossed where they end (it
    stops at every first family rib it meets) and where the other pieces end on it."""
    found = crossings(rib, ends, b.sz.w + b.sz.h)
    extents = [b.rib_extent[layout.rib_key(rib)]] if rib.family == layout.FIRST else list(own)
    for extent in extents:
        for a, z, bearing in uncrossed(extent, found, UNCROSSED_PITCHES * pitch, rib.d, least):
            bearing = bearing if bearing is not None else _nearest(ends, layout._xy(rib, a), rib.d, least)
            if bearing is None:
                print("%s seoul_roof_ribs_cross: lobe %d holds no crossing at a diamond's angle to take a bearing "
                      "from" % (layout.WARN, k))
                b.counts[layout.N_CROSS_LEFT] += 1
                continue
            step = max(pitch, CROSS_CLEAR_WIDTHS * b.sz.w / abs(_cross2(rib.d, bearing)))
            s = a + step
            while s <= z - step:
                _piece(b, k, rib, neighbour, through, layout._xy(rib, s), bearing)
                s += step


def _nearest(ends: Sequence[tuple[Point2, Point2]], x: Point2, along: Point2, least: float) -> Bearing:
    """The direction of the piece end nearest x whose bearing crosses `along` at a diamond's angle (sine at least
    `least`): a rib whose own crossings are all shallow takes the nearest proper diamond's; failing any, the steepest
    crossing's in the lobe. None when the lobe holds no other piece."""
    best: Bearing = None
    near = math.inf
    for p, d in ends:
        if abs(_cross2(along, d)) >= least and math.dist(p, x) < near:
            best, near = d, math.dist(p, x)
    if best is None and len(ends) > 0:
        best = max(ends, key=lambda e: abs(_cross2(along, e[1])))[1]
    return best


def _crosses(hole: tuple[float, float, Any, Any]) -> bool:
    """Whether a hole is a crossing of a built rib (its two faces on either side of it, so the piece lands on its
    side), not a rib the piece only comes close to, nor one of a second's gaps between runs (no solids there)."""
    m0, m1 = hole[2].near.m, hole[3].near.m
    return m0[0] * m1[0] + m0[1] * m1[1] < 0


def _piece(b: Any, k: int, rib: Any, neighbour: Any, through: Sequence[Any], x: Point2, bearing: Point2) -> None:
    """One cross piece from `rib` at plan point x toward `neighbour`'s side along the bearing, ending at the first rib
    of either family it meets (module docstring)."""
    ref = layout._xy(neighbour, max(0.0, min(neighbour.length, (x[0] - neighbour.line.a[0]) * neighbour.d[0]
                                             + (x[1] - neighbour.line.a[1]) * neighbour.d[1])))
    side = _cross2(rib.d, (ref[0] - x[0], ref[1] - x[1]))
    d = bearing if _cross2(rib.d, bearing) * side > 0 else (-bearing[0], -bearing[1])
    length = CROSS_REACH_PITCHES * b.dims.RIB_PITCH
    index = b.cross_index.get(k, 0) + 1
    if index >= layout.FAMILY_STRIDE:
        raise ValueError("seoul_roof_ribs_cross: lobe %d holds more cross pieces than FAMILY_STRIDE" % k)
    b.cross_index[k] = index
    a = (x[0] - d[0] * length, x[1] - d[1] * length)
    line = lattice.Line(k, rib.line.tower, index, a, (x[0] + d[0] * length, x[1] + d[1] * length),
                     (layout.KIND_RIB, rib.index), (layout.KIND_RIB, neighbour.index))
    r = layout.RibLine(k, layout.CROSS, index, line, d, 2 * length, rib.start, rib.end)
    holes = []
    for other in through:
        hole = b.hole(r, other, b.rib_extent[layout.rib_key(other)], 0)
        if hole is not None and len(hole[2].solids) > 0 and _crosses(hole):   # built there, and crossed
            holes.append((hole, other))
    own = [h for h, o in holes if o is rib and h[0] <= length <= h[1]]
    after = sorted((h for h, o in holes if len(own) > 0 and h[0] > own[0][1]), key=lambda h: h[0])
    if len(own) == 0 or len(after) == 0:
        b.counts[layout.N_CROSS_LEFT] += 1
        return
    start, end = own[0], after[0]
    if end[0] - start[1] < layout.COPLANAR_SET:   # the two ribs' sections meet along its line: no diamond to fill
        return
    first_face, last_face = start[3], end[2]
    for h, _ in holes:   # ribs crossing where the two it runs between do: their faces are its ends' too
        if h is not start and h[0] < start[1] and h[1] > start[0]:
            first_face = layout._merge(first_face, h[3])
        if h is not end and h[0] < end[1] and h[1] > end[0]:
            last_face = layout._merge(last_face, h[2])
    b.run(r, layout.Run(start[1], end[0], layout.End(first_face), layout.End(last_face), []))
    b.counts[layout.N_CROSS] += 1
