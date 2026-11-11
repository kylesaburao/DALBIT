#!/usr/bin/env python3
"""STUB (drop on merge with origin/b2-60-terrace, whose seoul_towers_terrace_ledge is the real module): the terrace
ledge's site types and default door only, so a tower module's terrace_site(ctx) builds on a base without the terrace.
The definitions are the real module's, unchanged.

Types
    TerraceDoor(at, width): a glass door in the shaft's face onto the ledge: at its middle on the face's line, width
        its clear width.
    TerraceSite(doors, lift_side): one tower's terrace inputs: its doors and lift_side, +1 or -1 along plan x.

API
    default_site(face, lift_centre, lift_side, width) -> TerraceSite: one door, width wide, where the line along plan x
        from the lift hall's mouth (lift_centre, toward lift_side) meets the face.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers_drum_line as DL  # noqa: E402

Point2 = tuple[float, float]


@dataclass(frozen=True)
class TerraceDoor:
    at: Point2
    width: float


@dataclass(frozen=True)
class TerraceSite:
    doors: tuple[TerraceDoor, ...]
    lift_side: int


def default_site(face: Sequence[Point2], lift_centre: Point2, lift_side: int, width: float) -> TerraceSite:
    hits = DL.ray_hits(list(face), lift_centre, 0.0 if lift_side > 0 else 180.0)
    if hits is None:
        raise ValueError("seoul_towers_terrace_ledge: the lift hall's line along plan x misses the face")
    return TerraceSite((TerraceDoor((lift_centre[0] + lift_side * hits[1], lift_centre[1]), width),), lift_side)
