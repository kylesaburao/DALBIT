"""The stadium roof's clearance boxes (brief 42; b1's section `Roof`): seoul_roof.roof_envelopes' layout, in
seoul_production.rig_envelopes' shape, for b4's terrace check and b3's facade check. Pure Python over a
seoul_roof_geom.Shell and seoul_roof_dims.
The suite: python3 studio/context/tests/seoul_roof_test.py

API
    envelopes(shell, spine_sections) -> [{Id, Role, C, S, Yaw}]: plan studs, z above the street, S in the box's own
        axes (x along Yaw, plan degrees). Each box holds its piece from the underside of the member (or of the ribs, for
        a shell tile) to the skin's top (S + dims.skin_up()):
          ENV_SPINE       each spine (spine_sections[i] its (w, h)) in runs of at most dims.ENVELOPE_SEG
          ENV_MOUTH       each mouth's edge beam and its light line, in runs of at most ENVELOPE_SEG
          ENV_TOWER_EDGE  each tower edge, a box per chain segment run of at most ENVELOPE_SEG
          ENV_SHELL       the shell in polar tiles dims.SHELL_TILE_R deep and SHELL_TILE_DEG wide (a tile with no
                          sample inside the outline is left out), each holding the tile's part inside the outline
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


def _tile(shell: geom.Shell, r0: float, a0: float, n: int) -> list[dict[str, Any]]:
    da = math.radians(dims.SHELL_TILE_DEG)
    pts = []
    for i in range(TILE_SAMPLES + 1):
        for j in range(TILE_SAMPLES + 1):
            r = r0 + dims.SHELL_TILE_R * i / TILE_SAMPLES
            a = a0 + da * j / TILE_SAMPLES
            x, y = shell.root[0] + r * math.cos(a), shell.root[1] + r * math.sin(a)
            if shell.inside(x, y):
                z = shell.height(x, y)
                pts += [(x, y, z - dims.RIB_H), (x, y, z + dims.skin_up())]
    if len(pts) == 0:
        return []
    yaw = math.degrees(a0 + da / 2)
    c, s = geom.box_around(pts, yaw)
    return [_record(ENV_SHELL, n, c, s, yaw)]


def _shell_tiles(shell: geom.Shell) -> list[dict[str, Any]]:
    reach = max(math.dist(shell.root, p) for p in shell.outline(dims.EDGE_SAMPLES))
    out: list[dict[str, Any]] = []
    rings, sectors = math.ceil(reach / dims.SHELL_TILE_R), round(360.0 / dims.SHELL_TILE_DEG)
    for i in range(rings):
        for j in range(sectors):
            out += _tile(shell, i * dims.SHELL_TILE_R, math.radians(j * dims.SHELL_TILE_DEG), len(out) + 1)
    return out


def envelopes(shell: geom.Shell, spine_sections: Sequence[tuple[float, float]]) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for i, (w, h) in enumerate(spine_sections):
        foot = shell.spine_foot(i)
        out += _member_boxes(shell, [foot, shell.root], w, h, ENV_SPINE, 1 + len(out))
    n = len(out)
    for k in range(len(shell.edges)):
        line = [(p[0], p[1]) for p in shell.mouth(k, dims.EDGE_SAMPLES)]
        out += _member_boxes(shell, line, dims.EDGE_W, dims.EDGE_H + dims.EDGE_LIGHT_T, ENV_MOUTH, 1 + len(out) - n)
    n = len(out)
    for i in range(len(shell.edges)):
        out += _member_boxes(shell, shell.tower_edge(i), dims.TOWER_EDGE_W, dims.TOWER_EDGE_H, ENV_TOWER_EDGE,
                             1 + len(out) - n)
    return out + _shell_tiles(shell)
