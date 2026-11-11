#!/usr/bin/env python3
"""The shared tower kit's buttress fin (brief 60 item 7; docs/detail-notes/60-towers/kit.md "Pieces" 12): a stone
buttress on a face's middle, tapering in projection (NEEDLE). Writes through a seoul_towerkit_sink.Sink (piece
PIECE_FIN), finish STONE.

Units: plan studs; z is above the street.

API (body not implemented yet)
    fin(sink, face, z0, z1, thick, proj0, proj1) -> list[int]: a fin `thick` wide centred on `face` (a
        seoul_towerkit_form.Face), standing out along its normal proj0 at z0 and proj1 at z1, linear between.

The suite: python3 studio/context/tests/seoul_towerkit_fin_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


def fin(sink: SK.Sink, face: F.Face, z0: float, z1: float, thick: float, proj0: float, proj1: float) -> list[int]:
    """The fin (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_fin.fin: not implemented yet")
