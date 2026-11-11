#!/usr/bin/env python3
"""The shared tower kit's pagoda roof stone (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 13): the
eave law's roof preset (seoul_towerkit_eave.eave_ring with ROOF_STONE_T, ROOF_STONE_PROJ, ROOF_LIFT, ROOF_LIFT_RUN,
ROOF_TIP, EAVE_SEGS), wrapping fins' footprints. Writes through a seoul_towerkit_sink.Sink (piece PIECE_ROOFSTONE),
finish STONE.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

API (body not implemented yet)
    roof_stone(sink, outline, z, *, wraps=()) -> list[int]: the roof stone round `outline` with its underside at z;
        `wraps` are outlines (fins' footprints at z) it runs round as well.

The suite: python3 studio/context/tests/seoul_towerkit_roofstone_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


def roof_stone(sink: SK.Sink, outline: F.Outline, z: float, *, wraps: Tuple[F.Outline, ...] = ()) -> list[int]:
    """The roof stone (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_roofstone.roof_stone: not implemented yet")
