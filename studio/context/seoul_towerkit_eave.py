#!/usr/bin/env python3
"""The shared tower kit's eave law (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 4): the one curve
every band and roof stone follows round an outline. Pure Python 3, stdlib plus seoul_towerkit_form. The band
(seoul_towerkit_band: BAND_H, BAND_PROUD, BAND_LIFT, BAND_LIFT_RUN, BAND_TIP, EAVE_SEGS) and the roof stone
(seoul_towerkit_roofstone: ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_LIFT, ROOF_LIFT_RUN, ROOF_TIP, EAVE_SEGS) are two
presets of it.

Units: plan studs; z is above the street. `outline` is counter-clockwise.

API (owner: the band's implementer; body not implemented yet)
    eave_ring(outline, z, h, proj, lift, run, tip, segs) -> list[EaveSegment]: the band round `outline` from z. Along
        each side the outer face stands `proj` out of the outline with its bottom at z and its top at z + h. Over the
        last `run` before each vertex the top lifts smoothly (a quarter-sine ease) to z + h + lift and the projection
        grows to proj + tip at the vertex, in `segs` straight segments on each side of the corner. A side shorter than
        2 * run (a chamfer's cut edge) shares the lift across it, so the two corners' curves meet in its middle.
        Consecutive segments share their end points exactly (no gaps for the joints gate). The ring's segments run
        counter-clockwise from vertex 0's straight run.
    EaveSegment(side, inner, bottom, top, proj, lift): one straight segment.
        side: the outline edge index it lies along (points[side] -> points[side + 1]);
        inner: (Point2, Point2) its two ends on the outline (where it meets the wall);
        bottom: (Point3, Point3) its outer face's bottom at its two ends (at z);
        top: (Point3, Point3) its outer face's top at its two ends (z + h + the lift there);
        proj: (float, float) and lift: (float, float) the projection and lift at its two ends.
        Segment k's end 1 equals segment k + 1's end 0 in inner, bottom and top.

The suite: python3 studio/context/tests/seoul_towerkit_eave_test.py (with the body)
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402


@dataclass(frozen=True)
class EaveSegment:
    side: int
    inner: Tuple[F.Point2, F.Point2]
    bottom: Tuple[F.Point3, F.Point3]
    top: Tuple[F.Point3, F.Point3]
    proj: Tuple[float, float]
    lift: Tuple[float, float]


def eave_ring(outline: F.Outline, z: float, h: float, proj: float, lift: float, run: float, tip: float,
              segs: int) -> list[EaveSegment]:
    """The eave band's segments round outline (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_eave.eave_ring: not implemented yet (the band's implementer)")
