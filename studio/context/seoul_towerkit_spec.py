#!/usr/bin/env python3
"""The shared tower kit's tower spec (brief 60; docs/detail-notes/60-towers/kit.md "Ownership"): what a tower module
(seoul_tower_gust.py, seoul_tower_needle.py, seoul_tower_skygate.py, each its builder's) declares about its tower, so
the face query (seoul_towerkit_face) reads every tower the same way. Each tower module exposes `spec(ctx) ->
TowerSpec`. Pure Python 3: data only.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

Types
    TowerSpec(key, form, bands, pattern, collar, proud, cuts):
        key: the tower key (seoul_towerkit_values.TOWER_*);
        form: its seoul_towerkit_form.Form (placed: plan coordinates, not local);
        bands: the band heights (each band's bottom z), ascending;
        pattern: its lattice pattern (seoul_towerkit_values.PATTERNS);
        collar: (z0, z1) the collar's heights, or None;
        proud: the solids standing proud of the form, for the face query;
        cuts: the face rectangles the skin leaves as stone surrounds (STUB stand-in shape: Cut below).
    Cut(block, face, s0, s1, z0, z1): on form.faces(block)[face], s along the face from its a0 (s0 < s1), z0 < z1.
    Proud(kind, z0, z1, outlines): a proud solid from z0 to z1 with these plan outlines (each counter-clockwise),
        kind one of seoul_towerkit_values.EDGE_BAND, EDGE_FIN, EDGE_COLLAR. Each outline reaches into the stone (its
        inner side lies inside the form's outline at those heights), so the face query's union sees no shared edge.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402


@dataclass(frozen=True)
class Proud:
    kind: str
    z0: float
    z1: float
    outlines: Tuple[F.Outline, ...]


@dataclass(frozen=True)
class Cut:
    block: int
    face: int
    s0: float
    s1: float
    z0: float
    z1: float


@dataclass(frozen=True)
class TowerSpec:
    key: str
    form: F.Form
    bands: Tuple[float, ...]
    pattern: str
    collar: Optional[Tuple[float, float]]
    proud: Tuple[Proud, ...]
    cuts: Tuple[Cut, ...] = ()
