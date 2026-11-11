#!/usr/bin/env python3
"""The shared tower kit's crown pieces (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 14): NEEDLE's
pagoda top. Writes through a seoul_towerkit_sink.Sink (piece PIECE_CROWN).

Units: plan studs; z is above the street.

API (bodies not implemented yet)
    tier(sink, centre, w, z0, z1) -> list[int]: a regular octagon block w across (seoul_towerkit_form.chamfered with
        CHAMFER_OCTAGON) from z0 to z1, finish STONE, carrying a roof stone that projects CROWN_ROOF_PROJ with lifted
        corners (the eave law).
    finial(sink, centre, d, z0, z1, ring_d) -> list[int]: the bronze finial (BRONZE), an octagon d across from z0 to
        z1, with a ring ring_d across.

The suite: python3 studio/context/tests/seoul_towerkit_crown_test.py (with the bodies)
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


def tier(sink: SK.Sink, centre: F.Point2, w: float, z0: float, z1: float) -> list[int]:
    """One crown tier (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_crown.tier: not implemented yet")


def finial(sink: SK.Sink, centre: F.Point2, d: float, z0: float, z1: float, ring_d: float) -> list[int]:
    """The bronze finial (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_crown.finial: not implemented yet")
