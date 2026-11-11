#!/usr/bin/env python3
"""The shared tower kit's seal glyphs (brief 60 item 10; docs/detail-notes/60-towers/kit.md "Pieces" 11): each
tower's name in square seal-script Hangul, as stroke rectangles in a unit square. Pure Python 3: no writer.

Units: the unit square, x right and y up, 0..1 each way; the seal (seoul_towerkit_seal) scales it inside its margin.

API
    NAME_GUST, NAME_NEEDLE, NAME_SKYGATE: the name keys (the towers' keys, seoul_towerkit_values.TOWER_*).
    HANGUL: {name key: the name in Hangul} (바람, 바늘, 하늘문, from seoul_towers_values.TOWERS).
    GLYPHS: {name key: tuple of Rect2 strokes}; empty until the seal's owner draws them.
    strokes(name_key) -> list[Rect2]: that name's strokes; ValueError on an unknown key; NotImplementedError while its
        glyph is still empty.

The suite: python3 studio/context/tests/seoul_towerkit_glyphs_test.py (with the glyphs)
"""
from __future__ import annotations

import sys
from pathlib import Path
from types import MappingProxyType
from typing import Mapping, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

NAME_GUST = V.TOWER_GUST
NAME_NEEDLE = V.TOWER_NEEDLE
NAME_SKYGATE = V.TOWER_SKYGATE
HANGUL: Mapping[str, str] = MappingProxyType({k: V.HANGUL[k] for k in (NAME_GUST, NAME_NEEDLE, NAME_SKYGATE)})
GLYPHS: Mapping[str, Tuple[F.Rect2, ...]] = MappingProxyType({NAME_GUST: (), NAME_NEEDLE: (), NAME_SKYGATE: ()})


def strokes(name_key: str) -> list[F.Rect2]:
    """The name's strokes in the unit square (module docstring)."""
    if name_key not in GLYPHS:
        raise ValueError("seoul_towerkit_glyphs: unknown name key %r" % (name_key,))
    if len(GLYPHS[name_key]) == 0:
        raise NotImplementedError("seoul_towerkit_glyphs: %s's glyph is not drawn yet" % (HANGUL[name_key],))
    return list(GLYPHS[name_key])
