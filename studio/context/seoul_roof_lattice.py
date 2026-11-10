"""The stadium roof's lattice (brief 42, answer 121; brief 59 item 4), split from seoul_roof_geom: the lobes' boundaries,
the towers' foci, the two rib families' pencils, their nodes and the shingle courses. Pure Python, stdlib only: no ctx,
no repo modules but seoul_roof_geom, whose Shell it reads.
The suite: python3 studio/context/tests/seoul_roof_geom_test.py (test_lattice)

Frame: seoul_roof_geom's (plan studs, angles in radians counter-clockwise from plan +x about the shell's root).

The lattice: between two neighbouring spines lies a lobe (the root, a spine, a tower edge, a mouth, its return where it
    has one, the next tower edge, the next spine). Each tower has a focus on its spine's line, focus_back behind its spine
    spring; the lobe's two rib families are the pencils of straight plan lines from its two towers' foci, rib k of a
    family at k d_alpha off the spine's line toward the lobe, kept while the line enters the lobe through its own
    tower's edge (or, past it, the lobe's return or mouth).
    Each line is clipped to the lobe and lifted onto S, so the ribs fan out from each tower and cross the other
    family's in a diamond lattice. A node is a crossing of the two families inside the lobe. Shingle courses are the
    same pencils at d_alpha / div, so the seams follow the ribs; a cell (i, j) between courses is a raised tile when
    (i a + j b) % m is 0.

API
    Line(lobe, tower, index, a, b, start, end): a rib or course line; Node(lobe, first, second, xy): a crossing.
    lobe_bounds(shell, k, per_mouth) -> lobe k's boundary chords, CCW, each with its kind (seoul_roof_geom's
      SPINE_KIND, TOWER_KIND, MOUTH_KIND, RETURN_KIND) and key; focus(shell, i) -> tower i's focus.
    pencil(shell, lobe, tower, d_alpha, bounds) -> [Line]; pencils(shell, d_alpha, per_mouth) -> per lobe [its first
      tower's family, its next tower's]; rib_step(params); ribs(shell, per_mouth) and courses(shell, div, per_mouth);
      crossings(lobe, first, second) -> [Node]; raised(i, j, a, b, m).
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional, Sequence

from seoul_roof_geom import (EPS, MOUTH_KIND, RETURN_KIND, SPINE, SPINE_KIND, TOWER_KIND, Params, Point2, Shell,
                             ccw_from, point_in_polygon, ray_hit, segments_cross, unit2)


class Line(NamedTuple):
    """A rib or course line: its lobe, the tower its pencil fans from, its index (1 next to the spine), its plan ends
    and the boundary kinds and keys it enters and leaves the lobe by."""
    lobe: int
    tower: int
    index: int
    a: Point2
    b: Point2
    start: tuple[str, int]
    end: tuple[str, int]


class Node(NamedTuple):
    lobe: int
    first: int    # index into the lines of the lobe's first tower's family
    second: int   # and of the next tower's
    xy: Point2


# --------------------------------------------------------------------------------------------- the lattice
class _Bound(NamedTuple):
    a: Point2
    b: Point2
    kind: str
    key: int


def lobe_bounds(shell: Shell, k: int, per_mouth: int) -> list[_Bound]:
    """Lobe k's boundary, CCW: the root out along spine k, tower k's edge to its left end, mouth k (and its return,
    E to J), the next tower's edge from its right end to its spine, back to the root."""
    n = len(shell.edges)
    j = (k + 1) % n
    fk, fj = shell.spine_foot(k), shell.spine_foot(j)
    out = [_Bound(shell.root, fk, SPINE_KIND, k)]
    left = [fk] + [p for p in shell.edges[k].chain if ccw_from(shell.seats[k].spine_angle, shell.bearing(p)) < math.pi]
    right = [p for p in shell.edges[j].chain if ccw_from(shell.bearing(p), shell.seats[j].spine_angle) < math.pi] + [fj]
    out += [_Bound(a, b, TOWER_KIND, k) for a, b in zip(left, left[1:]) if math.dist(a, b) > EPS]
    m = [(p[0], p[1]) for p in shell.mouth(k, per_mouth)]
    out += [_Bound(a, b, MOUTH_KIND, k) for a, b in zip(m, m[1:])]
    if shell.return_edge(k) is not None:
        out.append(_Bound(m[-1], shell.edges[j].chain[0], RETURN_KIND, k))
    out += [_Bound(a, b, TOWER_KIND, j) for a, b in zip(right, right[1:]) if math.dist(a, b) > EPS]
    out.append(_Bound(fj, shell.root, SPINE_KIND, j))
    return out


def focus(shell: Shell, i: int) -> Point2:
    sp = shell.spring_points(i)[SPINE]
    d = unit2((sp[0] - shell.root[0], sp[1] - shell.root[1]))
    return (sp[0] + shell.params.focus_back * d[0], sp[1] + shell.params.focus_back * d[1])


def _clip(bounds: Sequence[_Bound], o: Point2, d: Point2) -> Optional[tuple[Point2, Point2, _Bound, _Bound]]:
    """The ray's first stretch inside the lobe: its entry and exit points and boundaries."""
    hits = sorted((h[0], b) for b in bounds for h in [ray_hit(o, d, b.a, b.b)] if h is not None and h[0] > EPS)
    poly = [b.a for b in bounds]
    for (t0, b0), (t1, b1) in zip(hits, hits[1:]):
        mid = (o[0] + d[0] * (t0 + t1) / 2, o[1] + d[1] * (t0 + t1) / 2)
        if t1 - t0 > EPS and point_in_polygon(poly, mid):
            return (o[0] + d[0] * t0, o[1] + d[1] * t0), (o[0] + d[0] * t1, o[1] + d[1] * t1), b0, b1
    return None


def pencil(shell: Shell, lobe: int, tower: int, d_alpha: float, bounds: Sequence[_Bound]) -> list[Line]:
    """The family of lobe `lobe` fanning from tower `tower` (the lobe's first or next tower), d_alpha apart: every ray
    from the focus whose first stretch inside the lobe enters by the tower's own edge or, past it, by the lobe's return
    or mouth (so the family reaches the mouth's crown, answer 121); the fan ends at the first ray entering otherwise."""
    o = focus(shell, tower)
    inward = shell.seats[tower].spine_angle + math.pi
    sign = -1.0 if tower == lobe else 1.0   # the lobe lies counter-clockwise of its first spine, clockwise of the next
    out = []
    for k in range(1, shell.params.fan_max + 1):
        a = inward + sign * k * d_alpha
        got = _clip(bounds, o, (math.cos(a), math.sin(a)))
        entries = ((TOWER_KIND, tower), (MOUTH_KIND, lobe), (RETURN_KIND, lobe))
        if got is None or (got[2].kind, got[2].key) not in entries:
            break
        p, q, b0, b1 = got
        out.append(Line(lobe, tower, k, p, q, (b0.kind, b0.key), (b1.kind, b1.key)))
    return out


def pencils(shell: Shell, d_alpha: float, per_mouth: int) -> list[list[Line]]:
    """Per lobe, [its first tower's family, its next tower's family]."""
    n = len(shell.edges)
    out = []
    for k in range(n):
        bounds = lobe_bounds(shell, k, per_mouth)
        out.append([pencil(shell, k, k, d_alpha, bounds), pencil(shell, k, (k + 1) % n, d_alpha, bounds)])
    return out


def rib_step(params: Params) -> float:
    """The angle between neighbouring ribs of one family."""
    return params.rib_pitch / params.fan_ref


def ribs(shell: Shell, per_mouth: int) -> list[list[Line]]:
    return pencils(shell, rib_step(shell.params), per_mouth)


def courses(shell: Shell, div: int, per_mouth: int) -> list[list[Line]]:
    """The shingle courses: the ribs' pencils div times as dense (every div-th course lies on a rib)."""
    return pencils(shell, rib_step(shell.params) / div, per_mouth)


def crossings(lobe: int, first: Sequence[Line], second: Sequence[Line]) -> list[Node]:
    out = []
    for ia, la in enumerate(first):
        for ib, lb in enumerate(second):
            p = segments_cross(la.a, la.b, lb.a, lb.b)
            if p is not None:
                out.append(Node(lobe, ia, ib, p))
    return out


def raised(i: int, j: int, a: int, b: int, m: int) -> bool:
    """Whether shingle cell (i, j) is a raised tile: the even scatter (seoul_roof_dims TILE_*)."""
    return (i * a + j * b) % m == 0
