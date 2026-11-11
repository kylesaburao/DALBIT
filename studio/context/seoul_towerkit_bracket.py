#!/usr/bin/env python3
"""The shared tower kit's bracket sets (brief 60 item 9; docs/detail-notes/60-towers/kit.md "Pieces" 7): an oak and
bronze gongpo cluster under a band, one over each stone pier. Writes through a seoul_towerkit_sink.Sink (piece
PIECE_BRACKET), finishes OAK and BRONZE; BRACKET_TIERS arms, each BRACKET_TIER_H tall and BRACKET_STEP further out than
the one below, the top arm reaching the band's proud face (BAND_PROUD).

Units: plan studs; z is above the street.

API (bodies not implemented yet)
    bracket(sink, at, normal, top_z) -> list[int]: one set on the wall point `at` (its plan point on the face; its z
        is ignored), reaching out along `normal`, its top at top_z (the band's underside).
    brackets(sink, piers, top_z) -> list[int]: one set over each seoul_towerkit_skin.Pier.

The suite: python3 studio/context/tests/seoul_towerkit_bracket_test.py (with the bodies)
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SN  # noqa: E402


def bracket(sink: SK.Sink, at: F.Point3, normal: F.Point2, top_z: float) -> list[int]:
    """One bracket set (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_bracket.bracket: not implemented yet")


def brackets(sink: SK.Sink, piers: list[SN.Pier], top_z: float) -> list[int]:
    """One bracket set over each pier (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_bracket.brackets: not implemented yet")
