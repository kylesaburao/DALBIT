"""The stadium roof's clearance boxes (brief 42; b1's section `Roof`): seoul_roof.roof_envelopes' layout, in
seoul_production.rig_envelopes' shape, for b4's terrace check and b3's facade check. Pure Python over a
seoul_roof_geom.Shell and seoul_roof_dims.
The suite: python3 studio/context/tests/seoul_roof_test.py

API
    envelopes(shell, spine_sections, keep_out, gap) -> [{Id, Role, C, S, Yaw}]: plan studs, z above the street, S in
        the box's own axes (x along Yaw, plan degrees). Each box holds its piece from the underside of the member (or
        of the ribs, for a shell tile) to the skin's top (S + dims.skin_up()):
          ENV_SPINE       each spine (spine_sections[i] its (w, h)) from its start (Shell.spine) to the stage's centre,
                          in runs of at most dims.ENVELOPE_SEG
          ENV_MOUTH       each mouth's edge beam and its light line, inside the mouth's edge line (its outer face on
                          it), in runs of at most ENVELOPE_SEG
          ENV_TOWER_EDGE  each tower edge's member, inside the roof's edge line: a box per chain segment (split at
                          ENVELOPE_SEG)
          ENV_SHELL       the shell in square plan tiles of dims.SHELL_TILE (yaw 0) over the outline's bounds, each
                          holding its samples inside the outline (TILE_SAMPLES a side); a tile whose box comes within
                          gap of keep_out (the towers' outlines) splits into quarters down to dims.SHELL_TILE_MIN, so
                          the boxes stay off the towers; a tile with no sample inside is left out
        Ids ENV_ID % (role, n), n from 1 per role.
"""
from __future__ import annotations

import math
from typing import Any, Sequence

import seoul_roof_dims as dims
import seoul_roof_geom as geom

ENV_SPINE, ENV_MOUTH, ENV_TOWER_EDGE, ENV_SHELL = "spine", "mouth_edge", "tower_edge", "shell"
ENV_ID = "house.roof.%s.%03d"
E_ID, E_ROLE, E_C, E_S, E_YAW = "Id", "Role", "C", "S", "Yaw"   # seoul_production.rig_envelopes' fields
TILE_SAMPLES = 6          # samples a side across a shell tile


def _record(role: str, n: int, centre: geom.Point3, size: geom.Point3, yaw: float) -> dict[str, Any]:
    return {E_ID: ENV_ID % (role, n), E_ROLE: role, E_C: centre, E_S: size, E_YAW: yaw}


def _runs(points: Sequence[geom.Point2]) -> list[list[geom.Point2]]:
    """A polyline cut into runs no longer than ENVELOPE_SEG (each run shares its ends with its neighbours)."""
    runs, run, length = [], [points[0]], 0.0
    for a, b in zip(points, points[1:]):
        step = math.dist(a, b)
        if length + step > dims.ENVELOPE_SEG and len(run) > 1:
            runs.append(run)
            run, length = [a], 0.0
        run.append(b)
        length += step
    runs.append(run)
    return runs


def _densify(points: Sequence[geom.Point2]) -> list[geom.Point2]:
    """The polyline with a point at least every half ENVELOPE_SEG, so a run's box follows the surface's height."""
    out = [points[0]]
    for a, b in zip(points, points[1:]):
        n = max(1, math.ceil(math.dist(a, b) / (dims.ENVELOPE_SEG / 2)))
        out += [(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) for j in range(1, n + 1)]
    return out


def _member_boxes(shell: geom.Shell, line: Sequence[geom.Point2], w: float, depth: float, role: str,
                  start: int) -> list[dict[str, Any]]:
    out = []
    for n, run in enumerate(_runs(_densify(line)), start):
        yaw = math.degrees(math.atan2(run[-1][1] - run[0][1], run[-1][0] - run[0][0]))
        pts = []
        for p in run:
            z = shell.height(p[0], p[1])
            pts += [(p[0], p[1], z - depth), (p[0], p[1], z + dims.skin_up())]
        c, s = geom.box_around(pts, yaw, (0.0, w / 2, 0.0))
        out.append(_record(role, n, c, s, yaw))
    return out


def _inset(shell: geom.Shell, pts: Sequence[geom.Point2], d: float) -> list[geom.Point2]:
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


def _too_near(keep_out: Sequence[Sequence[geom.Point2]], gap: float, p: geom.Point2) -> bool:
    return any(geom.polygon_distance(poly, p) < gap for poly in keep_out)


def _tile(shell: geom.Shell, x0: float, y0: float, size: float, keep: tuple[Sequence[Sequence[geom.Point2]], float]
          ) -> list[tuple[list[geom.Point3], float]]:
    """The square tile's samples on the shell (each at the ribs' underside and the skin's top), split into quarters
    while a corner of its samples' box comes within keep's gap of keep's outlines and it is larger than
    SHELL_TILE_MIN."""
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
    if size > dims.SHELL_TILE_MIN and any(_too_near(keep[0], keep[1], c) for c in corners):
        half = size / 2
        return [t for dx in (0.0, half) for dy in (0.0, half) for t in _tile(shell, x0 + dx, y0 + dy, half, keep)]
    if max(xs) - min(xs) < geom.EPS or max(ys) - min(ys) < geom.EPS:
        return []   # a sliver no sample spans: its neighbours' boxes and the members' hold it
    return [(pts, size)]


def _shell_tiles(shell: geom.Shell, keep: tuple[Sequence[Sequence[geom.Point2]], float]) -> list[dict[str, Any]]:
    """The shell in square plan tiles of SHELL_TILE (yaw 0), finer by quarters near the towers."""
    outline = shell.outline(dims.EDGE_SAMPLES)
    x0, y0 = min(p[0] for p in outline), min(p[1] for p in outline)
    nx = math.ceil((max(p[0] for p in outline) - x0) / dims.SHELL_TILE)
    ny = math.ceil((max(p[1] for p in outline) - y0) / dims.SHELL_TILE)
    out: list[dict[str, Any]] = []
    for i in range(nx):
        for j in range(ny):
            for pts, _ in _tile(shell, x0 + i * dims.SHELL_TILE, y0 + j * dims.SHELL_TILE, dims.SHELL_TILE, keep):
                c, size = geom.box_around(pts, 0.0)
                out.append(_record(ENV_SHELL, len(out) + 1, c, size, 0.0))
    return out


def envelopes(shell: geom.Shell, spine_sections: Sequence[tuple[float, float]],
              keep_out: Sequence[Sequence[geom.Point2]], gap: float) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for i, (w, h) in enumerate(spine_sections):
        start = shell.spine(i, 1)[0]
        out += _member_boxes(shell, [(start[0], start[1]), shell.root], w, h, ENV_SPINE, 1 + len(out))
    n = len(out)
    for k in range(len(shell.edges)):
        line = _inset(shell, _densify([(p[0], p[1]) for p in shell.mouth(k, dims.EDGE_SAMPLES)]), dims.EDGE_W / 2)
        out += _member_boxes(shell, line, dims.EDGE_W, dims.EDGE_H + dims.EDGE_LIGHT_T, ENV_MOUTH, 1 + len(out) - n)
    n = len(out)
    for i in range(len(shell.edges)):
        chain = shell.tower_edge(i)
        for a, b in zip(chain, chain[1:]):   # a box per segment: a run round a corner would reach into the tower
            line = _inset(shell, [a, b], dims.TOWER_EDGE_W / 2)
            out += _member_boxes(shell, line, dims.TOWER_EDGE_W, dims.TOWER_EDGE_H, ENV_TOWER_EDGE, 1 + len(out) - n)
    return out + _shell_tiles(shell, (keep_out, gap))
