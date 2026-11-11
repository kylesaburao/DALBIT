#!/usr/bin/env python3
"""The shared tower kit's lattice patterns (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 8): one
classic pattern per tower in one family, one frame, one bar section (LATTICE_BAR), one glow. Pure Python 3: no writer.

Units: plan studs in the screen's own plane: x across the slot (0..w), y up (0..h). The repeat is LATTICE_CELL.

API (body not implemented yet)
    bars(pattern, w, h) -> list[Segment2]: the bar centre lines of `pattern` (seoul_towerkit_values.PATTERN_BITSAL,
        the diagonal bitsal for GUST; PATTERN_AJASAL, the 亞-shaped ajasal for NEEDLE; PATTERN_TTEULSAL, the open
        square tteulsal for SKY GATE) clipped to the w by h screen inside its frame. ValueError on another pattern.

The suite: python3 studio/context/tests/seoul_towerkit_lattice_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402


def bars(pattern: str, w: float, h: float) -> list[F.Segment2]:
    """The pattern's bars in a w by h screen (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_lattice.bars: not implemented yet")
