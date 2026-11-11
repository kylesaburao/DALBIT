#!/usr/bin/env python3
"""The terrace's ledge on the collar's top (brief 60's later answers: "Rebuild on the collar top", answers 96 to 107
kept): a COLLAR_PROUD-wide walkable ledge at the collar's top (the drum's top) round each tower, between the shaft's
face and the collar's outer edge, stopping short of the joint on the drum side where the roof comes down. Pure Python
on plan points and a roof-underside callable; the terrace's plan (seoul_towers_terrace_plan) builds its bands on it.

Plan studs, z above the street; outlines are convex and counter-clockwise seen from above.

The ends (the director's rule, through b2): each end is the first bearing out from the joint, on each side of the
tower's bearing, where the roof's underside over the ledge stands TERRACE_HEADROOM (seoul_roof_dims) or more over the
ledge's floor. The search starts on the joint's own end rays (the bearing plus and minus the joint opening's half
angle), steps END_STEP outward until every sample of the ledge's cross-section on the ray (its inner point on the
shaft, its outer point on the collar and RAY_SAMPLE apart between) has the headroom (a point the roof doesn't cover
has it), then bisects back to END_TOL. Each end's cross-section on that ray: inner, the ray's near crossing of the
shaft's face; outer, its near crossing of the collar's edge. The ledge runs from end 0 to end 1 the far way round the
tower, away from the drum.

Types
    Point2 = tuple[float, float]; Outline = tuple[Point2, ...]
    TerraceDoor(at, width): a glass door in the shaft's face onto the ledge: at its middle on the face's line, width
        its clear width. Supplied per tower.
    TerraceSite(doors, lift_side): one tower's terrace inputs, supplied by the tower's module: its doors (one or more)
        and lift_side, +1 or -1 along plan x, the way the lift hall opens (seoul_towers_lift.lift_layout's s).
    LedgeEnd(deg, inner, outer): an end's ray (plan degrees about the root) and its cross-section's points.
    Ledge(key, z, root, bearing, centre, face, collar, ends): one tower's ledge; ends in CCW order about the root.
        cut(k, depth) -> (nrm, c): end k's half-plane nrm . q >= c that keeps what stands depth or more into the ledge
            from its ray (nrm square to the ray, away from the bearing)
        near(k, p) -> bool: p lies in end k's zone, on its side of the bearing and along its ray short of the middle
            of the ray's chord through the face (an end's cut reaches no farther: past it the ledge is the far side's)
        kept(p, depth) -> bool: p stands depth or more into the ledge from the ray of every end whose zone it lies in
        nearer(p) -> 0 or 1: the end whose cross-section's middle is nearer p
        across(k, depth, o) -> Point2: where end k's cut line (cut(k, depth)) crosses the face moved o out
        dropped(p) -> bool: p lies on the drum side between the two ends' rays, nearer the root than the shaft's face
            (the stretch of the collar's ring the ledge leaves out)
        chain(o) -> [Point2]: the shaft's face moved o out (mitred), from end 0's ray to end 1's ray the far way round
        rail(half) -> [Point2]: the rail's centre line, half (the guard's half width) in from the collar's edge and
            from each end's ray: from the shaft's face along end 0's ray, round the collar's edge, back along end 1's
            ray to the face
        polygon() -> Outline: the ledge's walkable outline (the collar's chain and the face's chain between the ends)
    collar_outline(face) -> Outline: the kit's collar edge: the face moved COLLAR_PROUD out, mitred (the rule of
        seoul_towerkit_form.meeting_outlines for MEETS_COLLAR)
    end_deg(root, start_deg, sign, face, collar, z, underside, headroom=TERRACE_HEADROOM) -> float: one end's bearing
        (sign +1 counter-clockwise from start_deg, -1 clockwise); ValueError when the ray leaves the tower first
    ledge(key, z, root, bearing, half_deg, centre, face, collar, underside) -> Ledge
    least_headroom(end, z, underside) -> float: the roof's least underside over z along an end's cross-section (inf
        where the roof covers none of it)
    nearest_edge(outline, p) -> (k, s): the outline's edge nearest p and p's distance along it from its start
    widths(led) -> [float]: the collar's edge out from the face, square to each face edge (the ledge's width)
    default_site(face, lift_centre, lift_side, width) -> TerraceSite: one door, width wide, where the line along plan x
        from the lift hall's mouth (lift_centre, toward lift_side) meets the face; NEEDLE's and SKY GATE's until their
        modules supply their own

underside(p) -> float or None: the roof's underside z over plan point p, None where the roof doesn't cover it.

The suite: python3 studio/context/tests/seoul_towers_terrace_ledge_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Optional, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_dims as RD  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402

Point2 = tuple[float, float]
Outline = tuple[Point2, ...]
Underside = Callable[[Point2], Optional[float]]

TERRACE_HEADROOM = RD.TERRACE_HEADROOM   # the roof's underside over the ledge's floor, at least (the roof's fit)
END_STEP = 0.05          # degrees: the end search's step outward from the joint's ray
END_TOL = 1e-4           # degrees: the bisection stops this close
END_SWEEP = 90.0         # degrees: the search gives up past this (the ray has left any tower long before)
RAY_SAMPLE = 1.0         # studs: the cross-section's headroom samples, at most this far apart
ROUND_TOL = 1e-9         # a point within this of a chain's crossing counts as on it


@dataclass(frozen=True)
class TerraceDoor:
    at: Point2
    width: float


@dataclass(frozen=True)
class TerraceSite:
    doors: tuple[TerraceDoor, ...]
    lift_side: int


@dataclass(frozen=True)
class LedgeEnd:
    deg: float
    inner: Point2
    outer: Point2


def _at(root: Point2, deg: float, dist: float) -> Point2:
    r = math.radians(deg)
    return (root[0] + dist * math.cos(r), root[1] + dist * math.sin(r))


def _angle(root: Point2, p: Point2) -> float:
    return math.degrees(math.atan2(p[1] - root[1], p[0] - root[0]))


def _near(poly: Sequence[Point2], root: Point2, deg: float) -> Optional[Point2]:
    hits = DL.ray_hits(list(poly), root, deg)
    return None if hits is None else _at(root, deg, hits[0])


def nearest_edge(outline: Sequence[Point2], p: Point2) -> tuple[int, float]:
    """The outline's edge nearest p and p's projection's distance along it from the edge's start (clamped)."""
    best = (math.inf, 0, 0.0)
    n = len(outline)
    for k in range(n):
        a, b = outline[k], outline[(k + 1) % n]
        ex, ey = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(ex, ey)
        s = min(ln, max(0.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ey) / ln))
        d = math.hypot(a[0] + ex * s / ln - p[0], a[1] + ey * s / ln - p[1])
        if d < best[0]:
            best = (d, k, s)
    return best[1], best[2]


def _arc(outline: Sequence[Point2], p: Point2, q: Point2, avoid: Point2) -> list[Point2]:
    """The closed outline's boundary from p to q (both on it) the way round that doesn't pass avoid (on it too)."""
    n = len(outline)

    def where(x: Point2) -> float:
        k, s = nearest_edge(outline, x)
        ln = math.dist(outline[k], outline[(k + 1) % n])
        return k + (s / ln if ln > 0 else 0.0)

    wp, wq, wa = where(p), where(q), where(avoid)
    forward = (wa - wp) % n > (wq - wp) % n          # avoid lies off the counter-clockwise run from p to q
    start, stop = (wp, wq) if forward else (wq, wp)
    stop = start + (stop - start) % n
    mids = [outline[j % n] for j in range(math.floor(start) + 1, math.ceil(stop))
            if abs(j - start) > ROUND_TOL and abs(stop - j) > ROUND_TOL]
    run = [p if forward else q] + mids + [q if forward else p]
    return run if forward else list(reversed(run))


def collar_outline(face: Sequence[Point2]) -> Outline:
    return tuple(DL.offset(list(face), KV.COLLAR_PROUD))


def _section(root: Point2, deg: float, face: Sequence[Point2], collar: Sequence[Point2]) -> Optional[LedgeEnd]:
    inner, outer = _near(face, root, deg), _near(collar, root, deg)
    if inner is None or outer is None:
        return None
    return LedgeEnd(deg, inner, outer)


def least_headroom(end: LedgeEnd, z: float, underside: Underside) -> float:
    """The roof's least underside over a floor at z along the end's cross-section (inf where the roof covers none of
    it), sampled RAY_SAMPLE apart or closer from inner to outer."""
    n = max(1, math.ceil(math.dist(end.inner, end.outer) / RAY_SAMPLE))
    least = math.inf
    for i in range(n + 1):
        f = i / n
        p = (end.inner[0] + (end.outer[0] - end.inner[0]) * f, end.inner[1] + (end.outer[1] - end.inner[1]) * f)
        under = underside(p)
        if under is not None:
            least = min(least, under - z)
    return least


def _clear(end: LedgeEnd, z: float, underside: Underside, headroom: float) -> bool:
    return least_headroom(end, z, underside) >= headroom


def end_deg(root: Point2, start_deg: float, sign: int, face: Sequence[Point2], collar: Sequence[Point2], z: float,
            underside: Underside, headroom: float = TERRACE_HEADROOM) -> float:
    """One end's bearing (module docstring)."""

    def ok(a: float) -> bool:
        sec = _section(root, start_deg + sign * a, face, collar)
        if sec is None:
            raise ValueError("seoul_towers_terrace_ledge: the ray at %.3f degrees leaves the tower before the roof "
                             "clears %g over the ledge" % (start_deg + sign * a, headroom))
        return _clear(sec, z, underside, headroom)

    if ok(0.0):
        return start_deg
    lo, a = 0.0, END_STEP
    while not ok(a):
        lo, a = a, a + END_STEP
        if a > END_SWEEP:
            raise ValueError("seoul_towers_terrace_ledge: no bearing within %g degrees of %.3f clears the roof"
                             % (END_SWEEP, start_deg))
    hi = a
    while hi - lo > END_TOL:
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if ok(mid) else (mid, hi)
    return start_deg + sign * hi


@dataclass(frozen=True)
class Ledge:
    key: str
    z: float
    root: Point2
    bearing: float
    centre: Point2
    face: Outline
    collar: Outline
    ends: tuple[LedgeEnd, LedgeEnd]

    def _avoid(self, poly: Sequence[Point2]) -> Point2:
        p = _near(poly, self.root, self.bearing)
        if p is None:
            raise ValueError("seoul_towers_terrace_ledge: %s's bearing misses its outline" % self.key)
        return p

    def cut(self, k: int, depth: float) -> tuple[Point2, float]:
        end = self.ends[k]
        r = math.radians(end.deg)
        nrm = (-math.sin(r), math.cos(r))
        b = math.radians(self.bearing)
        if nrm[0] * math.cos(b) + nrm[1] * math.sin(b) > 0:
            nrm = (-nrm[0], -nrm[1])
        return nrm, nrm[0] * end.inner[0] + nrm[1] * end.inner[1] + depth

    def near(self, k: int, p: Point2) -> bool:
        """p lies in end k's zone: on end k's side of the bearing, along its ray short of the middle of the ray's chord
        through the face (past it the ray has crossed the tower and the ledge beyond is the far side's, which no end
        cut reaches)."""
        e = self.ends[k]
        if (DL.wrap(_angle(self.root, p) - self.bearing) < 0) != (DL.wrap(e.deg - self.bearing) < 0):
            return False
        hits = DL.ray_hits(list(self.face), self.root, e.deg)
        if hits is None:
            raise ValueError("seoul_towers_terrace_ledge: %s's end ray at %.3f misses the face" % (self.key, e.deg))
        r = math.radians(e.deg)
        along = (p[0] - self.root[0]) * math.cos(r) + (p[1] - self.root[1]) * math.sin(r)
        return along < (hits[0] + hits[1]) / 2

    def kept(self, p: Point2, depth: float) -> bool:
        """p stands depth or more into the ledge from every end's ray whose zone it lies in (near)."""
        for k in range(len(self.ends)):
            nrm, c = self.cut(k, depth)
            if self.near(k, p) and nrm[0] * p[0] + nrm[1] * p[1] < c:
                return False
        return True

    def nearer(self, p: Point2) -> int:
        mids = [((e.inner[0] + e.outer[0]) / 2, (e.inner[1] + e.outer[1]) / 2) for e in self.ends]
        return min((0, 1), key=lambda k: math.dist(mids[k], p))

    def dropped(self, p: Point2) -> bool:
        lo = self.ends[0].deg
        span = DL.wrap(self.ends[1].deg - lo) % 360.0
        a = DL.wrap(_angle(self.root, p) - lo) % 360.0
        if not 0.0 < a < span:
            return False
        hits = DL.ray_hits(list(self.face), self.root, _angle(self.root, p))
        return hits is None or math.dist(self.root, p) < hits[0]

    def chain(self, o: float) -> list[Point2]:
        line = DL.offset(list(self.face), o)
        ends = [_near(line, self.root, e.deg) for e in self.ends]
        if ends[0] is None or ends[1] is None:
            raise ValueError("seoul_towers_terrace_ledge: %s's end rays miss the face moved %g out" % (self.key, o))
        return _arc(line, ends[0], ends[1], self._avoid(line))

    def across(self, k: int, depth: float, o: float) -> Point2:
        """Where end k's cut line depth into the ledge crosses the face moved o out (the crossing nearer the end)."""
        nrm, c = self.cut(k, depth)
        e = self.ends[k]
        return _on_line(DL.offset(list(self.face), o), nrm, c, e.inner, (e.outer[0] - e.inner[0],
                                                                         e.outer[1] - e.inner[1]))

    def rail(self, half: float) -> list[Point2]:
        """The rail's centre line, half (the guard's half width) in from the collar's edge and from each end's ray."""
        line = DL.offset(list(self.face), KV.COLLAR_PROUD - half)
        pts = []
        for k in (0, 1):
            nrm, c = self.cut(k, half)
            e = self.ends[k]
            t = (e.outer[0] - e.inner[0], e.outer[1] - e.inner[1])
            pts.append((_on_line(self.face, nrm, c, e.inner, t), _on_line(line, nrm, c, e.inner, t)))
        mid = _arc(line, pts[0][1], pts[1][1], self._avoid(line))
        return [pts[0][0]] + mid + [pts[1][0]]

    def polygon(self) -> Outline:
        outer = _arc(self.collar, self.ends[0].outer, self.ends[1].outer, self._avoid(self.collar))
        inner = _arc(self.face, self.ends[0].inner, self.ends[1].inner, self._avoid(self.face))
        poly = outer + list(reversed(inner))
        area = sum(poly[k][0] * poly[(k + 1) % len(poly)][1] - poly[(k + 1) % len(poly)][0] * poly[k][1]
                   for k in range(len(poly)))
        return tuple(poly if area > 0 else list(reversed(poly)))


def _on_line(poly: Sequence[Point2], nrm: Point2, c: float, p0: Point2, t: Point2) -> Point2:
    """Where the line nrm . q = c (parallel to t through the cut) crosses the outline nearest p0."""
    best: Optional[tuple[float, Point2]] = None
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        da, db = nrm[0] * a[0] + nrm[1] * a[1] - c, nrm[0] * b[0] + nrm[1] * b[1] - c
        if (da < 0) == (db < 0) or da == db:
            continue
        f = da / (da - db)
        q = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
        if best is None or math.dist(q, p0) < best[0]:
            best = (math.dist(q, p0), q)
    if best is None:
        raise ValueError("seoul_towers_terrace_ledge: an end's cut line misses the outline (along %r)" % (t,))
    return best[1]


def ledge(key: str, z: float, root: Point2, bearing: float, half_deg: float, centre: Point2, face: Sequence[Point2],
          collar: Sequence[Point2], underside: Underside) -> Ledge:
    """One tower's ledge: its ends found from the joint's rays (bearing -+ half_deg) outward (module docstring)."""
    a0 = end_deg(root, bearing - half_deg, -1, face, collar, z, underside)
    a1 = end_deg(root, bearing + half_deg, 1, face, collar, z, underside)
    ends = []
    for a in (a0, a1):
        sec = _section(root, a, face, collar)
        if sec is None:
            raise ValueError("seoul_towers_terrace_ledge: %s's end ray at %.3f misses the tower" % (key, a))
        ends.append(sec)
    return Ledge(key, z, root, bearing, centre, tuple(face), tuple(collar), (ends[0], ends[1]))


def widths(led: Ledge) -> list[float]:
    """The collar's edge out from the face, square to each face edge: each collar edge's middle to its face edge's
    line (the collar is the face's mitred offset, edge for edge)."""
    out = []
    n = len(led.face)
    for k in range(n):
        a, b = led.face[k], led.face[(k + 1) % n]
        p, q = led.collar[k], led.collar[(k + 1) % n]
        m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        ln = math.dist(a, b)
        out.append(abs((b[0] - a[0]) * (m[1] - a[1]) - (b[1] - a[1]) * (m[0] - a[0])) / ln)
    return out


def default_site(face: Sequence[Point2], lift_centre: Point2, lift_side: int, width: float) -> TerraceSite:
    hits = DL.ray_hits(list(face), lift_centre, 0.0 if lift_side > 0 else 180.0)
    if hits is None:
        raise ValueError("seoul_towers_terrace_ledge: the lift hall's line along plan x misses the face")
    return TerraceSite((TerraceDoor((lift_centre[0] + lift_side * hits[1], lift_centre[1]), width),), lift_side)
