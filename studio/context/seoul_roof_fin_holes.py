#!/usr/bin/env python3
"""The stadium roof's holes round a kit tower's fins (brief 60, the director's call: "the roof's skin is cut round its
faces"): NEEDLE's drum-side fin rises through the roof, so no deck, skin or lattice part enters it. Pure Python 3 over
a seoul_towerkit_spec.TowerSpec and plan geometry; the roof's layouts call it as they finish their parts.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

A fin at z is a proud solid of kind EDGE_FIN holding z, as seoul_towerkit_face.face_section(spec, z, cuts=False)
unions it into the stone: its footprint is its outline there pushed out by seoul_towers_values.SET
(Kit.Detail.COPLANAR_SET, seoul_roof_kit_faces.pushed), so a part kept outside stands that far off the fin's faces;
its faces are the footprint's edges along the section's EDGE_FIN edges (the fin's stone outside the shaft and
collar).
A part enters a fin when its plan hull overlaps the fin's footprint at any of seoul_roof_dims.TOWER_SAMPLES heights
through the part's z range (the fin may taper with z).

API
    KitFins(spec): a kit tower's fins as the roof reads them. A fin's place is the same at every height: the fins are
        numbered in spec.proud's order, each EDGE_FIN Proud taking as many places as it has outlines at its own z0, so a
        fin keeps its place where fins before it have topped out:
        .places(z) -> [int]: each fin holding z, its place, in spec.proud's order (the lists below follow it);
        .footprint(fin, z) -> [Point2] or None: the fin at that place, its footprint at z (None when it doesn't hold z);
        .stone(z) -> [[Point2]]: each fin holding z, its stone's outline (CCW), in spec.proud's order;
        .footprints(z) -> [[Point2]]: each fin holding z, its outline pushed SET out (CCW), in spec.proud's order;
        .exposed(z) -> [[int]]: each fin's exposed faces as its footprint's edge numbers (edge k from corner k): the
            fin's edges that hold one of face_section's EDGE_FIN edges (its stone outside the shaft and collar), in
            order; fins in the same order.
        .faces(z) -> [[(a, b)]]: those footprint edges, so two faces meeting at a corner share it.
        .shadows(heights) -> [[Point2]]: each fin's footprint over the heights as one convex outline (CCW): the hull
            of its footprints at those of the heights it holds (a fin tapering with z).
    Dropped(key, fin, hull, z0, z1, extent): a part a fin's hole left out: its tower's key, the fin's place among the
        tower's fins where it entered, its plan hull, z range and plan extent (the largest distance between two of
        its plan corners).
    Holes(seats, samples): the fins of every seat that has them (seoul_roof_geom.Seat.fins, a KitFins);
        .entered(corners, z0, z1) -> (tower key, fin place (KitFins.places)) of the fin the plan hull enters at one of `samples`
        heights from z0 to z1, or None; .blocked(corners, z0, z1) -> bool: whether it enters any;
        .trim(poly, z0, z1) -> [[Point2]]: a convex plan polygon (CCW) standing z0..z1 that blocked() holds, less every
            fin's shadows over those heights, as convex pieces (CCW), so a member stops on the fin's faces
            COPLANAR_SET off its stone; [] when it lies wholly inside, [poly] when it enters none;
        .trim_segment(seg, z0, z1) -> [(Point2, Point2)]: a plan segment less the same shadows, its pieces in order.
    of(shell, samples) -> Holes: the shell's seats' fins.
    cut(holes, parts, corners_of) -> (kept, [Dropped]): the parts in order less those entering a fin; corners_of(part)
        gives a part's corners (x, y, z).
    extent(hull) -> float: the largest distance between two plan points.
    warn_line(module, dropped) -> the line a layout prints for the parts it left out (None when none).
    left_open(dropped, p, tol) -> bool: plan point p lies within tol of a part a hole left out (a coverage check's
        sample the hole opens, the curb's to cover).

The suite: python3 studio/context/tests/seoul_roof_fin_holes_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable, NamedTuple, Optional, Sequence, TypeVar

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_kit_faces as kit_faces  # noqa: E402
import seoul_towerkit_face as KF  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

Point2 = tuple[float, float]
Face = tuple[Point2, Point2]
P = TypeVar("P")
ON_FIN = 1e-6    # studs: a section edge whose middle lies this close to a fin's outline is that fin's face


class Dropped(NamedTuple):
    key: str
    fin: int
    hull: list[Point2]
    z0: float
    z1: float
    extent: float


def _exposed(outline: Sequence[Point2], edges: Sequence[KF.FaceEdge]) -> list[int]:
    """The outline's edges (k: from its corner k) that hold one of the section's EDGE_FIN edges, in order."""
    n = len(outline)
    mids = [((e.a[0] + e.b[0]) / 2, (e.a[1] + e.b[1]) / 2) for e in edges if e.kind == KF.EDGE_FIN]
    return [k for k in range(n)
            if any(geom._point_segment(m, outline[k], outline[(k + 1) % n]) <= ON_FIN for m in mids)]


class KitFins:
    """A kit tower's fins as the roof reads them (module docstring)."""

    def __init__(self, spec: SP.TowerSpec):
        self.spec = spec
        self._fins = [p for p in spec.proud if p.kind == KF.EDGE_FIN]
        self._first: list[int] = []   # each fin Proud's first place
        for p in self._fins:
            self._first.append(sum(len(q.outlines(q.z0)) for q in self._fins[:len(self._first)]))

    def _held(self, z: float) -> list[tuple[int, tuple[Point2, ...]]]:
        return [(first + j, tuple(o)) for p, first in zip(self._fins, self._first) if p.holds(z)
                for j, o in enumerate(p.outlines(z))]

    def _outlines(self, z: float) -> list[tuple[Point2, ...]]:
        return [o for _, o in self._held(z)]

    def places(self, z: float) -> list[int]:
        return [k for k, _ in self._held(z)]

    def footprint(self, fin: int, z: float) -> Optional[list[Point2]]:
        return next((kit_faces.pushed(o, TV.SET) for k, o in self._held(z) if k == fin), None)

    def stone(self, z: float) -> list[list[Point2]]:
        return [list(o) for o in self._outlines(z)]

    def footprints(self, z: float) -> list[list[Point2]]:
        return [kit_faces.pushed(o, TV.SET) for o in self._outlines(z)]

    def exposed(self, z: float) -> list[list[int]]:
        outlines = self._outlines(z)
        if len(outlines) == 0:
            return []
        edges = KF.face_section(self.spec, z, cuts=False).edges
        return [_exposed(o, edges) for o in outlines]

    def faces(self, z: float) -> list[list[Face]]:
        return [[(foot[k], foot[(k + 1) % len(foot)]) for k in ks] for foot, ks in zip(self.footprints(z),
                                                                                      self.exposed(z))]

    def shadows(self, heights: Sequence[float]) -> list[list[Point2]]:
        held: dict[tuple[int, int], list[Point2]] = {}
        for z in heights:
            for i, p in enumerate(self.spec.proud):
                if p.kind == KF.EDGE_FIN and p.holds(z):
                    for j, o in enumerate(p.outlines(z)):
                        held.setdefault((i, j), []).extend(kit_faces.pushed(tuple(o), TV.SET))
        return [_hull(pts) for pts in held.values()]


def extent(hull: Sequence[Point2]) -> float:
    return max((math.dist(a, b) for a in hull for b in hull), default=0.0)


def _hull(points: Sequence[Point2]) -> list[Point2]:
    """The convex hull of plan points, counter-clockwise (monotone chain)."""
    pts = sorted(set(points))
    if len(pts) < 3:
        return list(pts)

    def half(seq: Sequence[Point2]) -> list[Point2]:
        out: list[Point2] = []
        for p in seq:
            while len(out) >= 2 and geom._cross(geom._sub(out[-1], out[-2]), geom._sub(p, out[-2])) <= 0.0:
                out.pop()
            out.append(p)
        return out[:-1]

    return half(pts) + half(pts[::-1])


def _side(p: Point2, a: Point2, b: Point2) -> float:
    """Positive on the left of a -> b (inside a counter-clockwise outline's edge), negative on its right."""
    return geom._cross(geom._sub(b, a), geom._sub(p, a))


def _keep(poly: Sequence[Point2], a: Point2, b: Point2, sign: float) -> list[Point2]:
    """The convex polygon's part on the side of the line a -> b where sign * _side >= 0 (Sutherland-Hodgman)."""
    out: list[Point2] = []
    for p, q in zip(poly, list(poly[1:]) + [poly[0]]):
        sp, sq = sign * _side(p, a, b), sign * _side(q, a, b)
        if sp >= 0.0:
            out.append(p)
        if (sp >= 0.0) != (sq >= 0.0):
            t = sp / (sp - sq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def _less(poly: Sequence[Point2], hole: Sequence[Point2]) -> list[list[Point2]]:
    """A convex polygon less a convex hole (both CCW), as convex pieces: per hole edge, the part outside it and
    inside the edges before it. Pieces of no area are left out."""
    if not geom._convex_overlap(list(poly), list(hole)):
        return [list(poly)]
    out: list[list[Point2]] = []
    rest = list(poly)
    for k in range(len(hole)):
        a, b = hole[k], hole[(k + 1) % len(hole)]
        piece = _keep(rest, a, b, -1.0)
        if len(piece) >= 3 and abs(geom.polygon_area(piece)) > 0.0:
            out.append(piece)
        rest = _keep(rest, a, b, 1.0)
        if len(rest) < 3:
            break
    return out


def _segment_less(seg: tuple[Point2, Point2], hole: Sequence[Point2]) -> list[tuple[Point2, Point2]]:
    """A segment less a convex hole (CCW): the parts before and after its stretch inside (Cyrus-Beck)."""
    p, q = seg
    d = geom._sub(q, p)
    t0, t1 = 0.0, 1.0
    for k in range(len(hole)):
        a, b = hole[k], hole[(k + 1) % len(hole)]
        f0, df = _side(p, a, b), geom._cross(geom._sub(b, a), d)
        if df == 0.0:
            if f0 < 0.0:
                return [seg]
        elif df > 0.0:
            t0 = max(t0, -f0 / df)
        else:
            t1 = min(t1, -f0 / df)
    if t0 >= t1:
        return [seg]
    at = [(p[0] + d[0] * t, p[1] + d[1] * t) for t in (t0, t1)]
    return [s for s in ((p, at[0]), (at[1], q)) if math.dist(s[0], s[1]) > 0.0]


class Holes:
    """The fins of the shell's kit towers (module docstring)."""

    def __init__(self, seats: Sequence[geom.Seat], samples: int):
        self.fins: list[tuple[str, KitFins]] = [(s.key, s.fins) for s in seats if s.fins is not None]
        self.samples = samples

    def _heights(self, z0: float, z1: float) -> list[float]:
        return [z0 + (z1 - z0) * k / (self.samples - 1) for k in range(self.samples)]

    def entered(self, corners: Sequence[Point2], z0: float, z1: float) -> Optional[tuple[str, int]]:
        hull = _hull(corners)
        for key, fins in self.fins:
            for z in self._heights(z0, z1):
                for i, f in zip(fins.places(z), fins.footprints(z)):
                    if geom._convex_overlap(hull, f):
                        return key, i
        return None

    def blocked(self, corners: Sequence[Point2], z0: float, z1: float) -> bool:
        return self.entered(corners, z0, z1) is not None

    def _shadows(self, z0: float, z1: float) -> list[list[Point2]]:
        return [s for _, fins in self.fins for s in fins.shadows(self._heights(z0, z1))]

    def trim(self, poly: Sequence[Point2], z0: float, z1: float) -> list[list[Point2]]:
        if not self.blocked(poly, z0, z1):
            return [list(poly)]
        pieces = [list(poly)]
        for shadow in self._shadows(z0, z1):
            pieces = [q for p in pieces for q in _less(p, shadow)]
        return pieces

    def trim_segment(self, seg: tuple[Point2, Point2], z0: float, z1: float) -> list[tuple[Point2, Point2]]:
        parts = [seg]
        for shadow in self._shadows(z0, z1):
            parts = [q for p in parts for q in _segment_less(p, shadow)]
        return parts


def of(shell: geom.Shell, samples: int) -> Holes:
    return Holes(shell.seats, samples)


def cut(holes: Holes, parts: Sequence[P], corners_of: Callable[[P], Sequence[Sequence[float]]]
        ) -> tuple[list[P], list[Dropped]]:
    kept: list[P] = []
    dropped: list[Dropped] = []
    for p in parts:
        if len(holes.fins) == 0:
            kept.append(p)
            continue
        corners = corners_of(p)
        plan = [(c[0], c[1]) for c in corners]
        z0, z1 = min(c[2] for c in corners), max(c[2] for c in corners)
        fin = holes.entered(plan, z0, z1)
        if fin is None:
            kept.append(p)
        else:
            hull = _hull(plan)
            dropped.append(Dropped(fin[0], fin[1], hull, z0, z1, extent(hull)))
    return kept, dropped


def warn_line(module: str, dropped: Sequence[Dropped]) -> Optional[str]:
    """The line a layout prints for the parts its fins' holes left out (None when none)."""
    if len(dropped) == 0:
        return None
    keys = sorted({d.key for d in dropped})
    return "%s: %d parts left out round %s's fins (the roof's hole; seoul_roof_fin_holes)" % (
        module, len(dropped), ", ".join(keys))


def left_open(dropped: Sequence[Dropped], p: Point2, tol: float) -> bool:
    return any(geom.polygon_distance(d.hull, p) <= tol for d in dropped)
