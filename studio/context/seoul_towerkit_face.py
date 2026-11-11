#!/usr/bin/env python3
"""The shared tower kit's face query (brief 60; docs/detail-notes/60-towers/kit.md "Pieces" 10): the one way other
sections (the roof's seats and tower edges, the forks' and tie's shoes, the collars' meeting with the drum) read a
tower's face. The skin places its piers through the same rule (seoul_towerkit_rhythm), so the query and the build
can't disagree.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

API (bodies not implemented yet)
    face_section(spec, z) -> FaceSection: pure, from a seoul_towerkit_spec.TowerSpec: the outermost built stone at z
        (the collar where it is, else the form's piers, bands and fins), not necessarily convex, valid from 0 to the
        form's top.
    face_at(ctx, tower_key, z) -> FaceSection: face_section of the tower's spec, resolved by loading
        seoul_tower_<key>.py's spec(ctx) (TOWER_MODULES); a missing module raises a clear error.
    solid_distance(ctx, tower_key, p) -> float: the signed distance from the plan point p (x, y, z) to the built stone
        (negative inside).
    FaceEdge(a, b, normal, kind, depth): an edge a -> b of the section, its outward unit normal, its kind (EDGE_STONE,
        EDGE_BAND, EDGE_FIN, EDGE_COLLAR, EDGE_RECESS) and depth: 0 for stone, how far the glass lies behind for a
        recess, negative (how far proud) for a proud trim.
    FaceSection(outlines, edges): the section's closed outlines and their edges.
    TOWER_MODULES: {tower key: the tower module's file name}.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

EDGE_STONE, EDGE_BAND, EDGE_FIN, EDGE_COLLAR, EDGE_RECESS = (
    V.EDGE_STONE, V.EDGE_BAND, V.EDGE_FIN, V.EDGE_COLLAR, V.EDGE_RECESS)
TOWER_MODULES = {
    V.TOWER_NEEDLE: "seoul_tower_needle.py",
    V.TOWER_GUST: "seoul_tower_gust.py",
    V.TOWER_SKYGATE: "seoul_tower_skygate.py",
}


@dataclass(frozen=True)
class FaceEdge:
    a: F.Point2
    b: F.Point2
    normal: F.Point2
    kind: str
    depth: float


@dataclass(frozen=True)
class FaceSection:
    outlines: Tuple[F.Outline, ...]
    edges: Tuple[FaceEdge, ...]


def face_section(spec: SP.TowerSpec, z: float) -> FaceSection:
    """The section of spec's tower at z (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_face.face_section: not implemented yet")


def face_at(ctx: Any, tower_key: str, z: float) -> FaceSection:
    """The section of the tower tower_key at z (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_face.face_at: not implemented yet")


def solid_distance(ctx: Any, tower_key: str, p: F.Point3) -> float:
    """The signed distance from p to the tower's built stone (module docstring). Not implemented yet."""
    raise NotImplementedError("seoul_towerkit_face.solid_distance: not implemented yet")
