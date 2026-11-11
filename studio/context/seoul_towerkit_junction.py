#!/usr/bin/env python3
"""The shared tower kit's junction shell (brief 60 items 12 and 15; docs/detail-notes/60-towers/kit.md "Pieces" 16):
GUST's double-height MOONLIGHT junction between two blocks, built as a shell: its stone band, glazing, oak X accents,
and floor and ceiling slabs, empty inside, JUNCTION_INSET inside the block below. Writes through a
seoul_towerkit_sink.Sink (piece PIECE_JUNCTION).

Units: plan studs; z is above the street. Outlines are counter-clockwise.

API (body not implemented yet)
    junction(sink, lower, upper, z0, z1) -> list[int]: the shell from z0 to z1 between the top outline of the block
        below (`lower`) and the bottom outline of the block above (`upper`).

The suite: python3 studio/context/tests/seoul_towerkit_junction_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


def junction(sink: SK.Sink, lower: F.Outline, upper: F.Outline, z0: float, z1: float) -> list[int]:
    """The junction shell (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_junction.junction: not implemented yet")
