#!/usr/bin/env python3
"""The shared tower kit's cap (brief 60 items 6 to 8; docs/detail-notes/60-towers/kit.md "Pieces" 6): the horizontal
stone where a block steps in (GUST's turns, SKY GATE's setback), a tier steps (NEEDLE's crown), or an opening shows an
underside or reveal (SKY GATE's lintel and legs). Writes through a seoul_towerkit_sink.Sink (piece PIECE_CAP), finish
STONE.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

API (body not implemented yet)
    cap(sink, outer, inner, z, *, soffit=False) -> list[int]: the stone covering `outer` less `inner` (None: all of
        outer) with its top face at z; with soffit, its bottom face at z instead (an underside seen from below).
        Returns the Parts indices.

The suite: python3 studio/context/tests/seoul_towerkit_cap_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


def cap(sink: SK.Sink, outer: F.Outline, inner: Optional[F.Outline], z: float, *, soffit: bool = False) -> list[int]:
    """The cap stone (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_cap.cap: not implemented yet")
