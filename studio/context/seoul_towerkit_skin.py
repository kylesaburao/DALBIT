#!/usr/bin/env python3
"""The shared tower kit's skin (brief 60 items 9 and 11; docs/detail-notes/60-towers/kit.md "Pieces" 9): stone piers
and deep lit slots on one block face between two heights. Writes through a seoul_towerkit_sink.Sink (pieces
PIECE_SLOT and PIECE_LATTICE). The pier and slot spans come from seoul_towerkit_rhythm.slots, the same rule the face
query reads.

Units: plan studs; z is above the street; s runs along the face from its start (Face.a0 -> b0).

What it builds (body not implemented yet)
- A main face: stone piers (STONE) between slots SLOT_W wide (seoul_towerkit_rhythm); in each slot the glass (GLASS)
  GLASS_SET behind the pier face, the bronze screen frame (BRONZE, FRAME_W) SCREEN_SET behind the glass, and the
  lattice of the tower's pattern (seoul_towerkit_lattice.bars, LATTICE_BAR section) on the lit screen.
- A chamfer face: solid stone; the cool-white chamfer line is the show's (seoul_towerkit_show).
- cuts: face rectangles (s0, s1, z0, z1) left as stone surrounds (collar, junction, truss holes, shoes): no slot
  opens inside one.
- The night rule: each lit screen's glow (GLOW) is split into panels every NIGHT_PANEL_H up the slot, each named
  seoul_towerkit_values.PANEL, so CityLights switches them with the city's floor lines. NIGHT_DARK_SHARE of the slots,
  picked by a random generator seeded from the tower key (the sink's prefix), are built with DARK_SCREEN and no glow.

API
    skin(sink, face, z0, z1, *, pattern, cuts=()) -> SkinOut; pattern one of seoul_towerkit_values.PATTERNS.
    Pier(centre, width, normal): a pier's outer-face centre line at the skin's top (centre's z = z1), its width along
        the face, the face's outward normal; brackets hang one over each pier.
    Slot(a, b, z0, z1, normal, lit): a slot's opening on the face line (a -> b along the face), its height, the
        face's outward normal, and whether its screen glows.
    SkinOut(piers, slots).

The suite: python3 studio/context/tests/seoul_towerkit_skin_test.py (with the body)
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

Cut = Tuple[float, float, float, float]   # (s0, s1, z0, z1) on a face


@dataclass(frozen=True)
class Pier:
    centre: F.Point3
    width: float
    normal: F.Point2


@dataclass(frozen=True)
class Slot:
    a: F.Point2
    b: F.Point2
    z0: float
    z1: float
    normal: F.Point2
    lit: bool


@dataclass(frozen=True)
class SkinOut:
    piers: list[Pier]
    slots: list[Slot]


def skin(sink: SK.Sink, face: F.Face, z0: float, z1: float, *, pattern: str, cuts: Tuple[Cut, ...] = ()) -> SkinOut:
    """The skin of one face between z0 and z1 (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_skin.skin: not implemented yet")
