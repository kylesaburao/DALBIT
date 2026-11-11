#!/usr/bin/env python3
"""NEEDLE's plan geometry (brief 60 item 7): its numbers (seoul_tower_needle_spec) turned into the kit's form, faces,
fin outlines, cuts and show-line nodes at a centre and bearing. Pure Python 3, stdlib plus the kit's form; no rows.
seoul_tower_needle composes the pieces from it.

Units: plan studs, z above the street. Outlines are counter-clockwise.

Types
    WorldCut = (a, b, z0, z1): a rectangle on a main face's plane, a and b plan points on it (either order), holding
        z0 <= z < z1: the form of seoul_stadium_wall_forks.face_cuts and of the kit's coming spec Cut.

API
    shaft(centre, bearing, z) -> Shape: the chamfered square at z, its main faces square to the bearing
    form(centre, bearing) -> Form: one frustum per block between the roof stones (spec.BLOCKS)
    main_face(form, i, normal) -> Face: block i's main face facing `normal`
    fin_segments(k) -> [(i, z0, z1)]: fin k's run split at the blocks
    fin_outline(centre, bearing, k, z) -> Outline: fin k's plan rectangle at z, FIN_THICK across, from the centre out to
        its projection past the shaft face (so it reaches into the stone, as the face query and the roof stone's
        wraps want)
    face_point(centre, bearing, k, z) -> Point2: the middle of fin k's face at z
    door_cut(centre, bearing, w, h) -> WorldCut: the east door, w wide and h tall, beside the east fin and its collar
        wrap on DOOR_TOWARD's side
    fin_cut(centre, bearing, k, z0, z1) -> WorldCut: fin k's footprint on its face, left as stone behind it
    seal_point(centre, bearing) -> Point3: the seal's centre on the drum-side face at SEAL_Z
    seal_cut(centre, bearing) -> WorldCut: the seal's SEAL_SIZE square on the drum-side face, left as stone
    face_cuts(form, i, cuts, z0, z1) -> {face index: [(s0, s1, z0, z1)]}: world cuts as the skin's face cuts on block
        i's main faces between z0 and z1, by the face query's rule: each on the main face whose edge at the cut's
        middle height lies nearest its midpoint, s along that edge from its first point
    chamfer_lines(form, spans) -> [[Node]]: per skin span, a path up the middle of each chamfer face, bottom up
    tier_outline(centre, bearing, w) -> Outline: a crown octagon w across
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402

WorldCut = Tuple[F.Point2, F.Point2, float, float]
FaceCut = Tuple[float, float, float, float]
Node = Tuple[F.Point3, F.Point3]


def _add(p: F.Point2, v: F.Point2, k: float) -> F.Point2:
    return (p[0] + v[0] * k, p[1] + v[1] * k)


def _dot(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _left(n: F.Point2) -> F.Point2:
    """The face's direction for an outward normal n: n turned a quarter anticlockwise (a CCW outline's a -> b)."""
    return (-n[1], n[0])


def _lerp2(a: F.Point2, b: F.Point2, t: float) -> F.Point2:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def shaft(centre: F.Point2, bearing: float, z: float) -> F.Shape:
    w = S.width_at(z)
    return F.chamfered(centre, w, w, S.chamfer_at(z), bearing)


def form(centre: F.Point2, bearing: float) -> F.Form:
    return F.Form(tuple(F.Block(shaft(centre, bearing, z0), shaft(centre, bearing, z1), z0, z1) for z0, z1 in S.BLOCKS))


def main_face(fm: F.Form, i: int, normal: F.Point2) -> F.Face:
    mains = [f for f in fm.faces(i) if f.kind == F.FACE_MAIN]
    return max(mains, key=lambda f: _dot(f.normal, normal))


def fin_segments(k: int) -> list[Tuple[int, float, float]]:
    z0, top = S.fin_start(k), S.FIN_TOPS[k]
    return [(i, max(z0, b0), min(top, b1)) for i, (b0, b1) in enumerate(S.BLOCKS) if b0 < top and b1 > z0]


def face_point(centre: F.Point2, bearing: float, k: int, z: float) -> F.Point2:
    return _add(centre, S.fin_normal(k, bearing), S.width_at(z) / 2)


def fin_outline(centre: F.Point2, bearing: float, k: int, z: float) -> F.Outline:
    n = S.fin_normal(k, bearing)
    t, h = _left(n), S.FIN_THICK / 2
    reach = S.width_at(z) / 2 + S.fin_proj(S.FIN_TOPS[k], z)
    tip = _add(centre, n, reach)
    return (_add(centre, t, -h), _add(tip, t, -h), _add(tip, t, h), _add(centre, t, h))


def door_cut(centre: F.Point2, bearing: float, w: float, h: float) -> WorldCut:
    n = S.fin_normal(S.DOOR_FIN, bearing)
    t = _left(n)
    side = math.copysign(1.0, _dot(t, S.DOOR_TOWARD))
    mid = face_point(centre, bearing, S.DOOR_FIN, S.COLLAR_Z0)
    a = _add(mid, t, side * (S.FIN_THICK / 2 + KV.COLLAR_PROUD))
    return (a, _add(a, t, side * w), S.COLLAR_Z0, S.COLLAR_Z0 + h)


def seal_point(centre: F.Point2, bearing: float) -> F.Point3:
    p = face_point(centre, bearing, S.FIN_DRUM, S.SEAL_Z)
    return (p[0], p[1], S.SEAL_Z)


def fin_cut(centre: F.Point2, bearing: float, k: int, z0: float, z1: float) -> WorldCut:
    """Fin k's footprint on its face from z0 to z1 (the face's middle at z0, FIN_THICK across)."""
    mid = face_point(centre, bearing, k, z0)
    t, h = _left(S.fin_normal(k, bearing)), S.FIN_THICK / 2
    return (_add(mid, t, -h), _add(mid, t, h), z0, z1)


def seal_cut(centre: F.Point2, bearing: float) -> WorldCut:
    half = KV.SEAL_SIZE / 2
    mid = face_point(centre, bearing, S.FIN_DRUM, S.SEAL_Z)
    t = _left(S.fin_normal(S.FIN_DRUM, bearing))
    return (_add(mid, t, -half), _add(mid, t, half), S.SEAL_Z - half, S.SEAL_Z + half)


def _seg_dist(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    t = min(1.0, max(0.0, _dot((p[0] - a[0], p[1] - a[1]), d) / _dot(d, d)))
    return math.dist(p, _lerp2(a, b, t))


def face_cuts(fm: F.Form, i: int, cuts: Tuple[WorldCut, ...], z0: float, z1: float) -> dict[int, list[FaceCut]]:
    """The face query's rule (seoul_towerkit_face, b2): each cut on the main face whose edge at the cut's middle
    height lies nearest its midpoint, s along that edge from its first point."""
    block = fm.blocks[i]
    out: dict[int, list[FaceCut]] = {}
    for a, b, c0, c1 in cuts:
        lo, hi = max(z0, c0), min(z1, c1)
        if lo >= hi:
            continue
        zm, mid = (lo + hi) / 2, _lerp2(a, b, 0.5)
        pts = block.outline_at(zm)
        edges = [(k, pts[k], pts[(k + 1) % len(pts)]) for k, kind in enumerate(block.bottom.kinds)
                 if kind == F.FACE_MAIN]
        k, start, end = min(edges, key=lambda e: _seg_dist(mid, e[1], e[2]))
        d = _left(F.edge_normal(start, end))
        s = sorted(_dot((p[0] - start[0], p[1] - start[1]), d) for p in (a, b))
        out.setdefault(k, []).append((s[0], s[1], lo, hi))
    return out


def _chamfer_node(block: F.Block, edge: int, z: float) -> Node:
    pts = block.outline_at(z)
    a, b = pts[edge], pts[(edge + 1) % len(pts)]
    n = F.edge_normal(a, b)
    m = _lerp2(a, b, 0.5)
    return ((m[0], m[1], z), (n[0], n[1], 0.0))


def chamfer_lines(fm: F.Form, spans: list[Tuple[float, float]]) -> list[list[Node]]:
    out = []
    for i, (z0, z1) in enumerate(spans):
        block = fm.blocks[i]
        lo = max(z0, S.COLLAR_TOP)
        for edge, kind in enumerate(block.bottom.kinds):
            if kind == F.FACE_CHAMFER:
                out.append([_chamfer_node(block, edge, lo), _chamfer_node(block, edge, z1)])
    return out


def tier_outline(centre: F.Point2, bearing: float, w: float) -> F.Outline:
    return F.chamfered(centre, w, w, F.CHAMFER_OCTAGON, bearing).points
