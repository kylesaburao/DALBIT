#!/usr/bin/env python3
"""NEEDLE's plan geometry (brief 60 item 7): its numbers (seoul_tower_needle_spec) turned into the kit's form, faces,
fin outlines, world cuts, proud solids and show-line nodes at a centre and bearing. Pure Python 3, stdlib plus the
kit's form and spec types; no rows. seoul_tower_needle composes the pieces and the TowerSpec from it.

Units: plan studs, z above the street. Outlines are counter-clockwise. Cuts are the kit's world rectangles
(seoul_towerkit_spec.Cut: plan points a and b on a main face, z0 <= z < z1).

API
    shaft(centre, bearing, z) -> Shape: the chamfered square at z, its main faces square to the bearing
    form(centre, bearing) -> Form: one frustum per block between the roof stones (spec.BLOCKS)
    main_face(form, i, normal) -> Face: block i's main face facing `normal`
    fin_segments(k) -> [(i, z0, z1)]: fin k's run split at the blocks
    fin_outline(centre, bearing, k, z, grow=0) -> Outline: fin k's plan rectangle at z, FIN_THICK across, from the
        centre out to its projection past the shaft face (so it reaches into the stone, as the face query and the
        wraps want), grown by `grow` on its three outer sides
    face_point(centre, bearing, k, z) -> Point2: the middle of fin k's face at z
    door_cut(centre, bearing, w, h) -> Cut: the east door, w wide and h tall, beside the east fin and its collar wrap
        on DOOR_TOWARD's side
    fin_cut(centre, bearing, k, z0, z1) -> Cut: fin k's footprint on its face, left as stone behind it
    seal_point(centre, bearing) -> Point3, seal_cut(centre, bearing) -> Cut: the seal's centre on the drum-side face
        at SEAL_Z, and its SEAL_SIZE square left as stone
    face_cuts(form, i, cuts, z0, z1) -> {face index: [Cut]}: the cuts holding part of z0..z1, each on block i's main
        face whose edge at the cut's middle height lies nearest its midpoint (the face query's rule), its heights
        clipped to z0..z1; the skin converts each to a span along its face
    proud(centre, bearing) -> [Proud]: the solids standing proud of the form for the face query: the collar (round
        the shaft and the three outer fins, COLLAR_PROUD), each fin, and each roof stone (ROOF_STONE_PROJ round the
        shaft and the fins standing there, ROOF_STONE_T tall; the eave's lifted corners aren't read)
    chamfer_lines(form, spans) -> [[Node]]: per skin span, a path up the middle of each chamfer face, bottom up
    tier_outline(centre, bearing, w) -> Outline: a crown octagon w across
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402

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


def fin_outline(centre: F.Point2, bearing: float, k: int, z: float, grow: float = 0.0) -> F.Outline:
    n = S.fin_normal(k, bearing)
    t, h = _left(n), S.FIN_THICK / 2 + grow
    tip = _add(centre, n, S.width_at(z) / 2 + S.fin_proj(S.FIN_TOPS[k], z) + grow)
    return (_add(centre, t, -h), _add(tip, t, -h), _add(tip, t, h), _add(centre, t, h))


def door_cut(centre: F.Point2, bearing: float, w: float, h: float) -> SP.Cut:
    n = S.fin_normal(S.DOOR_FIN, bearing)
    t = _left(n)
    side = math.copysign(1.0, _dot(t, S.DOOR_TOWARD))
    mid = face_point(centre, bearing, S.DOOR_FIN, S.COLLAR_Z0)
    a = _add(mid, t, side * (S.FIN_THICK / 2 + KV.COLLAR_PROUD))
    return SP.Cut(a, _add(a, t, side * w), S.COLLAR_Z0, S.COLLAR_Z0 + h)


def fin_cut(centre: F.Point2, bearing: float, k: int, z0: float, z1: float) -> SP.Cut:
    mid = face_point(centre, bearing, k, z0)
    t, h = _left(S.fin_normal(k, bearing)), S.FIN_THICK / 2
    return SP.Cut(_add(mid, t, -h), _add(mid, t, h), z0, z1)


def seal_point(centre: F.Point2, bearing: float) -> F.Point3:
    p = face_point(centre, bearing, S.FIN_DRUM, S.SEAL_Z)
    return (p[0], p[1], S.SEAL_Z)


def seal_cut(centre: F.Point2, bearing: float) -> SP.Cut:
    half = KV.SEAL_SIZE / 2
    mid = face_point(centre, bearing, S.FIN_DRUM, S.SEAL_Z)
    t = _left(S.fin_normal(S.FIN_DRUM, bearing))
    return SP.Cut(_add(mid, t, -half), _add(mid, t, half), S.SEAL_Z - half, S.SEAL_Z + half)


def _seg_dist(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    t = min(1.0, max(0.0, _dot((p[0] - a[0], p[1] - a[1]), d) / _dot(d, d)))
    return math.dist(p, _lerp2(a, b, t))


def face_cuts(fm: F.Form, i: int, cuts: Tuple[SP.Cut, ...], z0: float, z1: float) -> dict[int, list[SP.Cut]]:
    mains = [f for f in fm.faces(i) if f.kind == F.FACE_MAIN]
    out: dict[int, list[SP.Cut]] = {}
    for c in cuts:
        lo, hi = max(z0, c.z0), min(z1, c.z1)
        if lo >= hi:
            continue
        zm, mid = (lo + hi) / 2, _lerp2(c.a, c.b, 0.5)
        face = min(mains, key=lambda f: _seg_dist(mid, *f.edge_at(zm)))
        out.setdefault(face.index, []).append(SP.Cut(c.a, c.b, lo, hi))
    return out


def _collar_outlines(centre: F.Point2, bearing: float) -> Callable[[float], list[F.Outline]]:
    def at(z: float) -> list[F.Outline]:
        ring = tuple(DL.offset(shaft(centre, bearing, S.COLLAR_Z0).points, KV.COLLAR_PROUD))   # a prism
        fins = [fin_outline(centre, bearing, k, S.COLLAR_Z0, KV.COLLAR_PROUD)
                for k in range(len(S.FIN_TOPS)) if k != S.FIN_DRUM]
        return [ring] + fins
    return at


def _fin_outlines(centre: F.Point2, bearing: float, k: int) -> Callable[[float], list[F.Outline]]:
    return lambda z: [fin_outline(centre, bearing, k, z)]


def _roof_outlines(centre: F.Point2, bearing: float, z0: float) -> Callable[[float], list[F.Outline]]:
    def at(z: float) -> list[F.Outline]:
        ring = tuple(DL.offset(shaft(centre, bearing, z0).points, KV.ROOF_STONE_PROJ))
        return [ring] + [fin_outline(centre, bearing, k, z0, KV.ROOF_STONE_PROJ) for k in S.fins_at(z0)]
    return at


def proud(centre: F.Point2, bearing: float) -> list[SP.Proud]:
    out = [SP.Proud(KV.EDGE_COLLAR, S.COLLAR_Z0, S.COLLAR_TOP, _collar_outlines(centre, bearing))]
    out += [SP.Proud(KV.EDGE_FIN, S.fin_start(k), top, _fin_outlines(centre, bearing, k))
            for k, top in enumerate(S.FIN_TOPS)]
    out += [SP.Proud(KV.EDGE_BAND, z, z + KV.ROOF_STONE_T, _roof_outlines(centre, bearing, z)) for z in S.ROOF_STONE_Z]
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
