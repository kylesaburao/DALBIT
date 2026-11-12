#!/usr/bin/env python3
"""The shared tower kit's show lines (brief 60 item 14; docs/detail-notes/60-towers/kit.md "Pieces" 17): the thin
cool-white lines on the eave corners and the tower chamfers, as show runs on seoul_towers_lines' Runs API (one run
per line: its own model, ArchDomains row and ShowDomain/ShowSample attributes). Every part is finish ACCENT, LIT
(decor, no shadow), ACCENT_LINE_W across the surface and ACCENT_LINE_T deep along the node normal, its back face on
the surface and its front ACCENT_LINE_T proud. The warm lines, the screens and the seals stay steady and are not show
runs.

Units: plan studs; z is above the street.

API
    Node = (point, normal): a plan point (x, y, z) ON the surface (the stone face, or the band's lifted top edge) and
        the unit outward normal of the surface there. Callers never pre-offset a node: show_line lifts each node
        ACCENT_LINE_T / 2 along its normal, where the strip's centre lies.
    ShowRuns(rows, ids, tower, keepouts=()): a seoul_towers_lines.Runs whose bands are the show line's (ACCENT,
        ACCENT_LINE_T deep) instead of Tower white BAND_D. A tower's show lines go through one ShowRuns; its
        .domains and .show join the tower's other runs' in the section's ArchDomains and Show.Runs, as Runs' do.
        ring(role, nodes, width, gaps=None, trims=None): Runs.ring with path's trims.
    corner_trim(prev, node, next) -> studs: how far the two segments meeting at node stop short of it: the bend in
        the surface (about the node's normal) by ACCENT_LINE_W / 2 times tan(half the bend), plus the fold over the
        line's breadth (about its width axis) by ACCENT_LINE_T / 2 times tan(half the fold). 0 on a straight line.
    show_line(sink, runs, role, polyline, topology=None) -> str | None: one run of `role` (None for a role Kit switches off) along polyline (nodes bottom up or counter-
        clockwise, as Runs' sample order wants), through `runs` (a ShowRuns for the tower); a polyline whose last
        point is within CLOSE_TOL of its first is a ring (the repeated node dropped), else a path, unless topology
        (the role's run topology, seoul_towers_kit.KIT_TOPOLOGY) is a ring: an open polyline is then a ring whose
        closing span, last node to first, is a gap (no strip there: the same strips as the path, as a ring's domain,
        as the collar's eave broken over an opening). Returns the run id,
        house.<TowerKey>.<role>.NNN. Where the line turns at a node, both segments stop short of it (corner_trim) so
        they touch without overlapping: no two of its parts share a face plane over any area. A chamfer line
        (SHOW_CHAMFER) is drawn through chamfer_nodes, so it has the samples its length gives. Raises ValueError on
        a role outside seoul_towerkit_values.SHOW_ROLES, a plain Runs (it would draw Tower white), a sink writing to
        another RowWriter than runs, or a polyline too short for its topology (a path under 2 nodes, a ring under 3).
    CHAMFER_SAMPLE: a chamfer line's longest strip in studs, the band eave's curve segment (BAND_LIFT_RUN /
        EAVE_SEGS): an eave line has one sample a segment, so a chamfer line takes one sample a strip at that length.
    chamfer_nodes(polyline) -> list[Node]: polyline with each span cut into ceil(length / CHAMFER_SAMPLE) equal
        strips (at least one): its nodes and, between them, nodes evenly along the span, each with the span's normal
        (its two ends' normals blended where they differ).
    show(sink, runs, lines, outline, topologies=None) -> list[str]: every polyline of each role in lines ({role:
        [polyline]}) through show_line with its role's topology in topologies ({role: topology}, or None), roles
        in SHOW_ROLES order, each role's polylines in a stable geometric order so run numbering NNN is deterministic:
        closed polylines first, by their lowest z bottom up (ties by their centroid's angle, below); then open ones,
        by their first node's angle counter-clockwise about outline's centroid from outline's vertex 0 (ANGLE_PLACES
        places of a degree, in [0, 360)), ties bottom up by that node's z. outline is the tower's foot outline (CCW). Returns
        the run ids in the order drawn.

The sink's PIECE_SHOW count: Runs writes each run's parts into the run's own model, so show_line counts them through
Sink.tally (one strip a segment).

The suite: python3 studio/context/tests/seoul_towerkit_show_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Optional, Any, Callable, Mapping, Sequence, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_lines as LN  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

Node = Tuple[F.Point3, F.Point3]
Builder = Callable[..., int]

CLOSE_TOL = TR.MIN_LEG     # studs: a polyline whose ends are this close is closed (a degenerate wedge side's length)
ANGLE_PLACES = 6           # show's angles in degrees are compared to this many places, so float noise can't reorder
FULL_TURN = 360.0
HALF = 0.5
PATH_MIN, RING_MIN = 2, 3  # the fewest distinct nodes a path and a ring take
CHAMFER_SAMPLE = V.BAND_LIFT_RUN / V.EAVE_SEGS   # studs: a chamfer line's longest strip, the band eave's curve segment
SAMPLE_EPS = 1e-9          # a span's length in CHAMFER_SAMPLEs is rounded up past this float noise only


class ShowRuns(LN.Runs):
    """seoul_towers_lines.Runs drawing the show line's band (module docstring)."""

    @staticmethod
    def _span(pa: F.Point3, pb: F.Point3, width: float, up: F.Point3) -> Builder:
        return lambda rows, model, meta=0: TR.member(rows, pa, pb, width, V.ACCENT_LINE_T, finish=V.ACCENT,
                                                     meta=meta, flags=LN.LIT, model=model, up=up)

    def ring(self, role: str, nodes: list[Node], width: float, gaps: Any = None, trims: Any = None) -> str:
        return self._write(role, nodes, width, LN.TOPOLOGY_RING, trims, None, gaps)


def _turn(d0: F.Point3, d1: F.Point3, axis: F.Point3) -> float:
    """The angle between d0 and d1 seen along axis (both projected square to it); 0 when either projects to nothing."""
    a = TR.sub(d0, TR.scale(axis, TR.dot(d0, axis)))
    b = TR.sub(d1, TR.scale(axis, TR.dot(d1, axis)))
    if TR.length(a) < TR.UNIT_EPS or TR.length(b) < TR.UNIT_EPS:
        return 0.0
    return math.acos(max(-1.0, min(1.0, TR.dot(TR.unit(a), TR.unit(b)))))


def corner_trim(prev: Node, node: Node, nxt: Node) -> float:
    """How far the segments meeting at node stop short of it (module docstring)."""
    (p, n) = node
    d0, d1 = TR.unit(TR.sub(p, prev[0]), "show_line"), TR.unit(TR.sub(nxt[0], p), "show_line")
    across = TR.cross(n, TR.add(d0, d1))
    if TR.length(across) < TR.UNIT_EPS:
        raise ValueError("seoul_towerkit_show: the line turns back on itself at %r" % (p,))
    bend, fold = _turn(d0, d1, n), _turn(d0, d1, TR.unit(across))
    return V.ACCENT_LINE_W * HALF * math.tan(bend * HALF) + V.ACCENT_LINE_T * HALF * math.tan(fold * HALF)


def _trims(nodes: list[Node], ring: bool) -> dict[int, float]:
    """corner_trim at every node where the line turns (a path's ends don't)."""
    last = len(nodes) - 1
    inner = range(len(nodes)) if ring else range(1, last)
    out = {}
    for i in inner:
        trim = corner_trim(nodes[i - 1], nodes[i], nodes[(i + 1) % len(nodes)])
        if trim > 0:
            out[i] = trim
    return out


def chamfer_nodes(polyline: Sequence[Node]) -> list[Node]:
    """polyline with each span cut into equal strips no longer than CHAMFER_SAMPLE (module docstring)."""
    out = list(polyline[:1])
    for (pa, na), (pb, nb) in zip(polyline, polyline[1:]):
        n = max(1, math.ceil(math.dist(pa, pb) / CHAMFER_SAMPLE - SAMPLE_EPS))
        for k in range(1, n):
            t = k / n
            normal = na if na == nb else TR.unit(TR.add(TR.scale(na, 1 - t), TR.scale(nb, t)), "chamfer_nodes")
            out.append((TR.add(pa, TR.scale(TR.sub(pb, pa), t)), normal))
        out.append((pb, nb))
    return out


def _closed(polyline: Sequence[Node]) -> bool:
    return len(polyline) > 1 and math.dist(polyline[0][0], polyline[-1][0]) <= CLOSE_TOL


def show_line(sink: SK.Sink, runs: Any, role: str, polyline: list[Node],
              topology: Optional[str] = None) -> Optional[str]:
    """One show run along polyline (module docstring); None, drawing nothing, for a role Kit switches off
    (values.SHOW_ROLES_ON)."""
    if role not in V.SHOW_ROLES:
        raise ValueError("seoul_towerkit_show: unknown role %r (seoul_towerkit_values.SHOW_ROLES)" % (role,))
    if role not in V.SHOW_ROLES_ON:
        return None
    if not isinstance(runs, ShowRuns):
        raise ValueError("seoul_towerkit_show: runs must be a ShowRuns (a plain Runs draws Tower white)")
    if sink.rows is not runs.rows:
        raise ValueError("seoul_towerkit_show: the sink and the runs write to different RowWriters")
    if role == V.SHOW_CHAMFER:
        polyline = chamfer_nodes(polyline)
    ring = _closed(polyline)
    nodes = LN.lift(polyline[:-1] if ring else polyline, V.ACCENT_LINE_T * HALF)
    least = RING_MIN if ring else PATH_MIN
    if len(nodes) < least:
        raise ValueError("seoul_towerkit_show: a %s of %d nodes for %s (at least %d)"
                         % (LN.TOPOLOGY_RING if ring else LN.TOPOLOGY_PATH, len(nodes), role, least))
    trims = _trims(nodes, ring)
    sink.tally(V.PIECE_SHOW, len(nodes) if ring else len(nodes) - 1)   # one strip a segment
    if ring:
        return runs.ring(role, nodes, V.ACCENT_LINE_W, trims=trims)
    if topology == LN.TOPOLOGY_RING:   # an open line of a ring role: the closing span is the gap
        return runs.ring(role, nodes, V.ACCENT_LINE_W, gaps={len(nodes) - 1}, trims=trims)
    return runs.path(role, nodes, V.ACCENT_LINE_W, trims=trims)


def _centroid(outline: F.Outline) -> F.Point2:
    """The outline's area centroid."""
    a = cx = cy = 0.0
    for k in range(len(outline)):
        (x0, y0), (x1, y1) = outline[k], outline[(k + 1) % len(outline)]
        c = x0 * y1 - x1 * y0
        a, cx, cy = a + c, cx + (x0 + x1) * c, cy + (y0 + y1) * c
    if abs(a) <= CLOSE_TOL:
        raise ValueError("seoul_towerkit_show: the foot outline has no area")
    return cx / (3 * a), cy / (3 * a)


def _angle(p: Sequence[float], centre: F.Point2, start: float) -> float:
    """p's bearing about centre, degrees counter-clockwise from the bearing `start`, in [0, 360)."""
    d = math.degrees(math.atan2(p[1] - centre[1], p[0] - centre[0])) - start
    return round(d % FULL_TURN, ANGLE_PLACES) % FULL_TURN


def show(sink: SK.Sink, runs: Any, lines: Mapping[str, list[list[Node]]], outline: F.Outline,
         topologies: Optional[Mapping[str, str]] = None) -> list[str]:
    """Every show line of the tower in a stable order (module docstring)."""
    unknown = sorted(set(lines) - set(V.SHOW_ROLES))
    if len(unknown) > 0:
        raise ValueError("seoul_towerkit_show: unknown roles %r (seoul_towerkit_values.SHOW_ROLES)" % (unknown,))
    centre = _centroid(outline)
    v0 = outline[0]
    start = math.degrees(math.atan2(v0[1] - centre[1], v0[0] - centre[0]))

    def ring_key(line: list[Node]) -> tuple[float, float]:
        pts = [p for p, _ in line[:-1]]
        mid = (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
        return min(p[2] for p in pts), _angle(mid, centre, start)

    def path_key(line: list[Node]) -> tuple[float, float]:
        p = line[0][0]
        return _angle(p, centre, start), p[2]

    out = []
    for role in V.SHOW_ROLES:
        polylines = lines.get(role, [])
        rings = sorted((pl for pl in polylines if _closed(pl)), key=ring_key)
        paths = sorted((pl for pl in polylines if not _closed(pl)), key=path_key)
        topology = None if topologies is None else topologies.get(role)
        out += [show_line(sink, runs, role, pl, topology) for pl in rings + paths]
    return out
