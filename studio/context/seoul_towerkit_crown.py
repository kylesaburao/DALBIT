#!/usr/bin/env python3
"""The shared tower kit's crown pieces (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 14): NEEDLE's
pagoda top. Writes through a seoul_towerkit_sink.Sink (piece PIECE_CROWN; a tier's roof stone through
seoul_towerkit_roofstone, piece PIECE_ROOFSTONE). Pure Python 3, stdlib plus the kit modules.

Units: plan studs; z is above the street.

An octagon prism here is seoul_towerkit_form.chamfered(centre, w, w, CHAMFER_OCTAGON, turn_deg) (w across its flats,
turned turn_deg counter-clockwise, main edges square to the turned axes) from z0 to z1, as three boxes (the middle
band across, the two end bands) and a wedge at each chamfer (Sink.right_triangle, its right angle at the bands'
corner, centred on the octagon's mid-height): 7 parts, faces meeting face to face. No face lies on a
plane through the centre, so concentric octagons overlapping in height (the finial through its ring) share no face
plane.

API
    tier(sink, centre, w, z0, z1, *, accent, turn_deg=0.0) -> TierOut: a regular stone octagon (STONE, structural)
        w across its flats from z0, carrying its roof stone (seoul_towerkit_roofstone.roof_stone on the octagon's
        Shape, main and chamfer faces alternating, proj CROWN_ROOF_PROJ, lifted corners, its lip in `accent`, the
        tower's accent metal) within the tier's own height, its underside at z1 - ROOF_STONE_T and its flat top at z1
        (at the octagon and on the level runs; its lifted corners rise ROOF_LIFT above, still ROOF_STONE_T thick),
        flush with the octagon's flat top, so the tier keeps its given heights and the next tier or the finial stands
        on z1 at its full height. turn_deg (an addition to kit.md) turns the octagon with its shaft. ValueError when
        the tier is no taller than its roof stone.
    TierOut(parts, top, corners, eave_line): parts, the tier's and its roof stone's Parts indices; top, z1 (where the
        next piece stands); corners and eave_line, the roof stone's (seoul_towerkit_roofstone.RoofStoneOut).
    finial(sink, centre, d, z0, z1, ring_d, *, accent, turn_deg=0.0) -> list[int]: a BRONZE octagon d across from z0
        to z1, and an octagon ring in `accent` (the tower's accent metal) ring_d across, FINIAL_RING_H tall, centred
        on its mid-height (ring_d > d).
    octagon(sink, piece, centre, w, z0, z1, turn_deg, *, finish, meta) -> list[int]: the octagon prism.

The suite: python3 studio/context/tests/seoul_towerkit_crown_test.py
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_roofstone as RS  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

COMPONENT_TIER = "crown_tier"        # the tiers' Meta component
COMPONENT_FINIAL = "crown_finial"    # the finial's and its ring's
FLAGS = SR.FLAG_STRUCTURAL           # stone and bronze are structure, locked


@dataclass(frozen=True)
class TierOut:
    parts: tuple[int, ...]
    top: float
    corners: tuple[F.Point3, ...]
    eave_line: list[SH.Node]


def _turned(centre: F.Point2, turn_deg: float, x: float, y: float, z: float) -> F.Point3:
    c, s = math.cos(math.radians(turn_deg)), math.sin(math.radians(turn_deg))
    return (centre[0] + x * c - y * s, centre[1] + x * s + y * c, z)


def octagon(sink: SK.Sink, piece: str, centre: F.Point2, w: float, z0: float, z1: float, turn_deg: float, *,
            finish: str, meta: int) -> list[int]:
    """The octagon prism (module docstring)."""
    if w < V.MIN_SIZE or z1 - z0 < V.MIN_SIZE:
        raise ValueError("seoul_towerkit_crown: an octagon %r across from %r to %r" % (w, z0, z1))
    a = w / 2
    leg = F.CHAMFER_OCTAGON * w
    inner = a - leg
    h, zc = z1 - z0, (z0 + z1) / 2
    parts = []
    for y, depth in ((0.0, 2 * inner), (a - leg / 2, leg), (-(a - leg / 2), leg)):
        span = w if y == 0.0 else 2 * inner
        c = _turned(centre, turn_deg, 0.0, y, zc)
        parts.append(sink.box(piece, c[0], c[1], c[2], span, depth, h, turn_deg, finish=finish, meta=meta,
                              flags=FLAGS))
    for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        right = _turned(centre, turn_deg, sx * inner, sy * inner, zc)
        across = _turned(centre, turn_deg, sx * a, sy * inner, zc)
        out = _turned(centre, turn_deg, sx * inner, sy * a, zc)
        parts.append(sink.right_triangle(piece, right, across, out, h, finish=finish, meta=meta, flags=FLAGS))
    return parts


def tier(sink: SK.Sink, centre: F.Point2, w: float, z0: float, z1: float, *, accent: str,
         turn_deg: float = 0.0) -> TierOut:
    """One crown tier (module docstring)."""
    if not z0 + V.ROOF_STONE_T < z1:
        raise ValueError("seoul_towerkit_crown.tier: %r..%r is no taller than its roof stone (%r)"
                         % (z0, z1, V.ROOF_STONE_T))
    meta = sink.meta(V.PIECE_CROWN, COMPONENT_TIER)
    parts = octagon(sink, V.PIECE_CROWN, centre, w, z0, z1, turn_deg, finish=V.STONE, meta=meta)
    shape = F.chamfered(centre, w, w, F.CHAMFER_OCTAGON, turn_deg)
    roof = RS.roof_stone(sink, shape, z1 - V.ROOF_STONE_T, accent=accent, proj=V.CROWN_ROOF_PROJ)
    return TierOut(tuple(parts) + roof.parts, z1, roof.corners, roof.eave_line)


def finial(sink: SK.Sink, centre: F.Point2, d: float, z0: float, z1: float, ring_d: float, *, accent: str,
           turn_deg: float = 0.0) -> list[int]:
    """The bronze finial (module docstring)."""
    if ring_d <= d:
        raise ValueError("seoul_towerkit_crown.finial: the ring %r isn't wider than the finial %r" % (ring_d, d))
    if z1 - z0 <= V.FINIAL_RING_H:
        raise ValueError("seoul_towerkit_crown.finial: %r..%r is no taller than its ring" % (z0, z1))
    meta = sink.meta(V.PIECE_CROWN, COMPONENT_FINIAL)
    mid = (z0 + z1) / 2
    return (octagon(sink, V.PIECE_CROWN, centre, d, z0, z1, turn_deg, finish=V.BRONZE, meta=meta)
            + octagon(sink, V.PIECE_CROWN, centre, ring_d, mid - V.FINIAL_RING_H / 2, mid + V.FINIAL_RING_H / 2,
                      turn_deg, finish=accent, meta=meta))
