"""The stadium roof's clearance boxes (brief 42; b1's section `Roof`): seoul_roof.roof_envelopes' layout, in
seoul_production.rig_envelopes' shape, for b4's terrace check and b3's facade check. Pure Python over a
seoul_roof_geom.Shell and seoul_roof_dims.
The suite: python3 studio/context/tests/seoul_roof_test.py

API
    envelopes(shell, spines, keep, seats) -> [{Id, Role, C, S, Yaw}]: plan studs, z above the street, S in the box's
        own axes (x along Yaw, plan degrees). Each box holds its piece from the underside of the member (or of the
        ribs, for a shell tile) to the skin's top (S + dims.skin_up()), and none reaches into a seat box (seats: the
        towers' shoes, Box records) by more than JOINT_TOL (Kit.Detail): a member's run that would splits in halves
        down to dims.SHELL_TILE_MIN long and its pieces still in a shoe are left out, so the member's boxes stop at
        the shoe, which holds it there.
          ENV_SPINE       each spine along its centre line (spines[i] a SpineLine: from its spring, on the tower's face
                          or SKY GATE's beam, to the stage's centre), from the centre less h / 2 to the centre plus
                          h / 2 or the skin's top over S, whichever is higher; within SPRING_ZONE of the spring a run
                          rises at most dims.RUN_RISE along its centre, so the boxes follow the spine's curve off the
                          tower; beyond it, runs of at most dims.ENVELOPE_SEG
          ENV_MOUTH       each mouth's edge beam and its light line, inside the mouth's edge line (its outer face on
                          it), in runs of at most ENVELOPE_SEG; then each return's (Shell.return_edge: the arrival
                          mouth's level return, in the mouth edge's section) the same way from the beam's underside,
                          and its light line as its own band, dims.EDGE_LIGHT_W wide on the beam's axis and
                          dims.EDGE_LIGHT_T under it (SKY GATE's bearers under the return clear the band)
          ENV_TOWER_EDGE  each tower edge's member, inside the roof's edge line: a box per chain segment (split at
                          ENVELOPE_SEG)
          ENV_SHELL       the shell in square plan tiles of dims.SHELL_TILE (yaw 0) over the outline's bounds, each
                          holding its samples inside the outline (TILE_SAMPLES a side); a tile whose box comes within
                          keep.gap of keep.outlines (the towers' outlines) or meets a seat box splits into quarters
                          down to dims.SHELL_TILE_MIN, so the boxes stay off the towers and the shoes; a tile with no
                          sample inside, or still in a seat box at the least size, is left out
        Ids ENV_ID % (role, n), n from 1 per role.
    SpineLine(points, w, h): a spine's centre line [(x, y, z), ...] from its spring, and its section.
    Box(c, s, yaw): an upright box: centre, size (along yaw, across, up), plan degrees.
    Keep(outlines, gap): the plan outlines the shell's tiles split near, and how near.
    meets(a, b, tol) -> bool: two upright Boxes overlap by more than tol on every axis (touching is not meeting).
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Sequence

import seoul_roof_dims as dims
import seoul_roof_geom as geom
import seoul_roof_pieces as roof_pieces
import seoul_stadium_checks as house

ENV_SPINE, ENV_MOUTH, ENV_TOWER_EDGE, ENV_SHELL = "spine", "mouth_edge", "tower_edge", "shell"
ENV_ID = "house.roof.%s.%03d"
E_ID, E_ROLE, E_C, E_S, E_YAW = "Id", "Role", "C", "S", "Yaw"   # seoul_production.rig_envelopes' fields
TILE_SAMPLES = 6          # samples a side across a shell tile
JOINT_TOL = house.kit_detail("JOINT_TOL")   # a box may lie on a shoe's face within this (Kit.Detail)
SPRING_ZONE = dims.ENVELOPE_SEG   # the plan length from a spine's spring over which its runs follow its rise

Station = tuple[float, float, float, float]   # (x, y, underside z, top z) along a member's line


class SpineLine(NamedTuple):
    points: Sequence[Sequence[float]]
    w: float
    h: float


class Box(NamedTuple):
    c: Sequence[float]
    s: Sequence[float]
    yaw: float


class Keep(NamedTuple):
    outlines: Sequence[Sequence[geom.Point2]]
    gap: float


def _record(role: str, n: int, centre: Sequence[float], size: Sequence[float], yaw: float) -> dict[str, Any]:
    return {E_ID: ENV_ID % (role, n), E_ROLE: role, E_C: tuple(centre), E_S: tuple(size), E_YAW: yaw}


# --------------------------------------------------------------------------------------------- boxes
def _rect(b: Box) -> list[geom.Point2]:
    return roof_pieces.rect_corners((b.c[0], b.c[1]), b.s[0], b.s[1], b.yaw)


def _plan_overlap(a: Sequence[geom.Point2], b: Sequence[geom.Point2]) -> float:
    """The least overlap of two convex plan polygons over their edges' normals (<= 0: apart or touching)."""
    least = math.inf
    for poly in (a, b):
        n = len(poly)
        for k in range(n):
            e = (poly[(k + 1) % n][0] - poly[k][0], poly[(k + 1) % n][1] - poly[k][1])
            ln = math.hypot(e[0], e[1])
            if ln < geom.EPS:
                continue
            axis = (-e[1] / ln, e[0] / ln)
            pa = [axis[0] * p[0] + axis[1] * p[1] for p in a]
            pb = [axis[0] * p[0] + axis[1] * p[1] for p in b]
            least = min(least, min(max(pa), max(pb)) - max(min(pa), min(pb)))
    return least


def meets(a: Box, b: Box, tol: float) -> bool:
    dz = min(a.c[2] + a.s[2] / 2, b.c[2] + b.s[2] / 2) - max(a.c[2] - a.s[2] / 2, b.c[2] - b.s[2] / 2)
    return dz > tol and _plan_overlap(_rect(a), _rect(b)) > tol


def _in_seat(box: Box, seats: Sequence[Box]) -> bool:
    return any(meets(box, s, JOINT_TOL) for s in seats)


# --------------------------------------------------------------------------------------------- members
def _densify(points: Sequence[Sequence[float]], step: float) -> list[tuple[float, ...]]:
    """The polyline (2D or 3D points) with a point at least every step of plan length."""
    out = [tuple(points[0])]
    for a, b in zip(points, points[1:]):
        n = max(1, math.ceil(math.dist(a[:2], b[:2]) / step))
        out += [tuple(a[i] + (b[i] - a[i]) * j / n for i in range(len(a))) for j in range(1, n + 1)]
    return out


def _runs(stations: Sequence[Station], near: float) -> list[list[Station]]:
    """The stations cut into runs no longer than ENVELOPE_SEG (each run shares its ends with its neighbours); a run
    starting within near (plan) of the first station also closes before its centre rises more than dims.RUN_RISE."""
    o = stations[0]
    runs, run, length = [], [o], 0.0
    for a, b in zip(stations, stations[1:]):
        step = math.dist(a[:2], b[:2])
        mid = [(s[2] + s[3]) / 2 for s in run + [b]]
        steep = math.dist(run[0][:2], o[:2]) < near and max(mid) - min(mid) > dims.RUN_RISE
        if (length + step > dims.ENVELOPE_SEG or steep) and len(run) > 1:
            runs.append(run)
            run, length = [a], 0.0
        run.append(b)
        length += step
    runs.append(run)
    return runs


def _run_box(run: Sequence[Station], w: float) -> Box:
    yaw = math.degrees(math.atan2(run[-1][1] - run[0][1], run[-1][0] - run[0][0]))
    pts = [(s[0], s[1], z) for s in run for z in (s[2], s[3])]
    c, size = roof_pieces.box_around(pts, yaw, (0.0, w / 2, 0.0))
    return Box(c, size, yaw)


def _halves(run: list[Station]) -> tuple[list[Station], list[Station]]:
    if len(run) == 2:
        a, b = run
        mid = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2
        run = [a, mid, b]
    k = len(run) // 2
    return run[:k + 1], run[k:]


def _clear_boxes(run: list[Station], w: float, seats: Sequence[Box]) -> list[Box]:
    """The run's box, or while it meets a seat box its halves' (down to SHELL_TILE_MIN long, then left out)."""
    box = _run_box(run, w)
    if not _in_seat(box, seats):
        return [box]
    if math.dist(run[0][:2], run[-1][:2]) <= dims.SHELL_TILE_MIN:
        return []
    a, b = _halves(run)
    return _clear_boxes(a, w, seats) + _clear_boxes(b, w, seats)


def _member_boxes(stations: Sequence[Station], w: float, role: str, start: int, near: float,
                  seats: Sequence[Box]) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for run in _runs(stations, near):
        for box in _clear_boxes(run, w, seats):
            out.append(_record(role, start + len(out), box.c, box.s, box.yaw))
    return out


def _on_shell(shell: geom.Shell, line: Sequence[geom.Point2], depth: float) -> list[Station]:
    """Each plan point from S less depth to the skin's top."""
    out = []
    for p in line:
        z = shell.height(p[0], p[1])
        out.append((p[0], p[1], z - depth, z + dims.skin_up()))
    return out


def _spine_stations(shell: geom.Shell, sp: SpineLine) -> list[Station]:
    """The spine's centre line, sampled every dims.RUN_STEP inside SPRING_ZONE and every half ENVELOPE_SEG beyond, each
    point from its underside to its top or the skin's top over S (inside the outline), whichever is higher."""
    o = sp.points[0]
    near = [o] + [p for p in sp.points[1:] if math.dist(p[:2], o[:2]) <= SPRING_ZONE]
    far = [p for p in sp.points[1:] if math.dist(p[:2], o[:2]) > SPRING_ZONE]
    pts = _densify(near, dims.RUN_STEP)
    if len(far) > 0:
        pts += _densify([pts[-1]] + far, dims.ENVELOPE_SEG / 2)[1:]
    out = []
    for x, y, z in pts:
        top = z + sp.h / 2
        if shell.inside(x, y):
            top = max(top, shell.height(x, y) + dims.skin_up())
        out.append((x, y, z - sp.h / 2, top))
    return out


def _inset(shell: geom.Shell, pts: Sequence[Sequence[float]], d: float) -> list[geom.Point2]:
    """The polyline moved d toward the root, square to it at each point: an edge member lies inside the roof's edge
    line, its outer face on it."""
    out = []
    for k, p in enumerate(pts):
        a, b = pts[max(0, k - 1)], pts[min(len(pts) - 1, k + 1)]
        t = geom.unit2((b[0] - a[0], b[1] - a[1]))
        n = (-t[1], t[0])
        if n[0] * (shell.root[0] - p[0]) + n[1] * (shell.root[1] - p[1]) < 0:
            n = (-n[0], -n[1])
        out.append((p[0] + d * n[0], p[1] + d * n[1]))
    return out


# --------------------------------------------------------------------------------------------- the shell
def _too_near(keep: Keep, p: geom.Point2) -> bool:
    return any(geom.polygon_distance(poly, p) < keep.gap for poly in keep.outlines)


def _tile(shell: geom.Shell, x0: float, y0: float, size: float, keep: Keep, seats: Sequence[Box]
          ) -> list[list[geom.Point3]]:
    """The square tile's samples on the shell (each at the ribs' underside and the skin's top), split into quarters
    while a corner of its samples' box comes within keep's gap of keep's outlines, or the box meets a seat box, and
    it is larger than SHELL_TILE_MIN; at that size a tile still in a seat box is left out."""
    pts = []
    for i in range(TILE_SAMPLES + 1):
        for j in range(TILE_SAMPLES + 1):
            x, y = x0 + size * i / TILE_SAMPLES, y0 + size * j / TILE_SAMPLES
            if shell.inside(x, y):
                z = shell.height(x, y)
                pts += [(x, y, z - dims.RIB_H), (x, y, z + dims.skin_up())]
    if len(pts) == 0:
        return []
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    corners = [(a, b) for a in (min(xs), max(xs)) for b in (min(ys), max(ys))]
    c, s = roof_pieces.box_around(pts, 0.0)
    seated = _in_seat(Box(c, s, 0.0), seats)
    if size > dims.SHELL_TILE_MIN and (seated or any(_too_near(keep, q) for q in corners)):
        half = size / 2
        return [t for dx in (0.0, half) for dy in (0.0, half)
                for t in _tile(shell, x0 + dx, y0 + dy, half, keep, seats)]
    if seated or max(xs) - min(xs) < geom.EPS or max(ys) - min(ys) < geom.EPS:
        return []   # in a shoe, which holds it, or a sliver no sample spans: its neighbours' boxes and the members'
    return [pts]


def _shell_tiles(shell: geom.Shell, keep: Keep, seats: Sequence[Box]) -> list[dict[str, Any]]:
    """The shell in square plan tiles of SHELL_TILE (yaw 0), finer by quarters near the towers and the shoes."""
    outline = shell.outline(dims.EDGE_SAMPLES)
    x0, y0 = min(p[0] for p in outline), min(p[1] for p in outline)
    nx = math.ceil((max(p[0] for p in outline) - x0) / dims.SHELL_TILE)
    ny = math.ceil((max(p[1] for p in outline) - y0) / dims.SHELL_TILE)
    out: list[dict[str, Any]] = []
    for i in range(nx):
        for j in range(ny):
            for pts in _tile(shell, x0 + i * dims.SHELL_TILE, y0 + j * dims.SHELL_TILE, dims.SHELL_TILE, keep, seats):
                c, size = roof_pieces.box_around(pts, 0.0)
                out.append(_record(ENV_SHELL, len(out) + 1, c, size, 0.0))
    return out


def envelopes(shell: geom.Shell, spines: Sequence[SpineLine], keep: Keep,
              seats: Sequence[Box]) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for sp in spines:
        out += _member_boxes(_spine_stations(shell, sp), sp.w, ENV_SPINE, 1 + len(out), SPRING_ZONE, seats)
    n = len(out)
    depth = dims.EDGE_H + dims.EDGE_LIGHT_T
    for k in range(len(shell.edges)):
        mouth = _densify([(p[0], p[1]) for p in shell.mouth(k, dims.EDGE_SAMPLES)], dims.ENVELOPE_SEG / 2)
        line = _inset(shell, mouth, dims.EDGE_W / 2)
        out += _member_boxes(_on_shell(shell, line, depth), dims.EDGE_W, ENV_MOUTH, 1 + len(out) - n, 0.0, seats)
    for k in range(len(shell.edges)):
        ends = shell.return_edge(k)
        if ends is not None:
            beam = _on_shell(shell, _inset(shell, _densify(list(ends), dims.ENVELOPE_SEG / 2), dims.EDGE_W / 2),
                             dims.EDGE_H)
            band = [(x, y, under - dims.EDGE_LIGHT_T, under) for x, y, under, _ in beam]
            out += _member_boxes(beam, dims.EDGE_W, ENV_MOUTH, 1 + len(out) - n, 0.0, seats)
            out += _member_boxes(band, dims.EDGE_LIGHT_W, ENV_MOUTH, 1 + len(out) - n, 0.0, seats)
    n = len(out)
    for i in range(len(shell.edges)):
        chain = shell.tower_edge(i)
        for a, b in zip(chain, chain[1:]):   # a box per segment: a run round a corner would reach into the tower
            line = _densify(_inset(shell, [a, b], dims.TOWER_EDGE_W / 2), dims.ENVELOPE_SEG / 2)
            out += _member_boxes(_on_shell(shell, line, dims.TOWER_EDGE_H), dims.TOWER_EDGE_W, ENV_TOWER_EDGE,
                                 1 + len(out) - n, 0.0, seats)
    return out + _shell_tiles(shell, keep, seats)
