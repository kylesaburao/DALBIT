#!/usr/bin/env python3
"""The shared tower kit's base collar (brief 60 items 12 and 13; docs/detail-notes/60-towers/kit.md "Pieces" 15): a
deep stone ring round each tower's base, COLLAR_PROUD proud, with eave corners, the stadium's X-lattice in oak inside
it, and holes with steel collars where the rig's trusses pass. Writes through a seoul_towerkit_sink.Sink (piece
PIECE_COLLAR), finishes STONE and OAK.

Settled by the director: the collar's top is the drum's top (seoul_stadium_dims.DRUM_TOP via ctx.studs), and the
collar meets the drum (seoul_towerkit_form.place).

Units: plan studs; z is above the street. Outlines are counter-clockwise.

API (body not implemented yet)
    collar(sink, outline, z0, z1, *, holes=()) -> CollarOut: the collar round the shaft `outline` from z0 to z1.
    Hole(at, normal, w, h): a rectangular opening w wide and h tall centred on the collar's outer face point `at`,
        that face's outward normal `normal`.
    CollarOut(parts, outline, eave_line): its Parts indices, its outer outline (the face query's collar edges), and
        its top's eave line (a closed polyline, first point repeated last) for the show.

The suite: python3 studio/context/tests/seoul_towerkit_collar_test.py (with the body)
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402


@dataclass(frozen=True)
class Hole:
    at: F.Point3
    normal: F.Point2
    w: float
    h: float


@dataclass(frozen=True)
class CollarOut:
    parts: list[int]
    outline: F.Outline
    eave_line: list[F.Point3]


def collar(sink: SK.Sink, outline: F.Outline, z0: float, z1: float, *, holes: Tuple[Hole, ...] = ()) -> CollarOut:
    """The collar (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_collar.collar: not implemented yet")
