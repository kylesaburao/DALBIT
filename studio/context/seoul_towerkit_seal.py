#!/usr/bin/env python3
"""The shared tower kit's seal (brief 60 item 10; docs/detail-notes/60-towers/kit.md "Pieces" 11): the lit red dojang
on each tower, high and facing the arrival. Writes through a seoul_towerkit_sink.Sink (piece PIECE_SEAL).

Units: plan studs; z is above the street.

What it builds (body not implemented yet): the SEAL_SIZE square block (SEAL), SEAL_DEPTH proud of the stone, and the
name's strokes (seoul_towerkit_glyphs.strokes, SEAL_STROKE wide) as white bars (ACCENT) inset in it, steady (not a
show run), inside the display margin (docs/ops/rules.md "Screen UI" spacing from Kit.Display).

API
    seal(sink, centre, normal, name_key) -> list[int]: the seal centred on the stone face point `centre`, facing out
        along `normal`, for name_key (seoul_towerkit_glyphs.NAME_*). Returns the Parts indices.

The suite: python3 studio/context/tests/seoul_towerkit_seal_test.py (with the body)
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


def seal(sink: SK.Sink, centre: F.Point3, normal: F.Point2, name_key: str) -> list[int]:
    """The seal block and its strokes (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_seal.seal: not implemented yet")
