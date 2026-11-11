"""The stadium roof's checks' row classing (brief 42 and brief 56; b1's section `Roof`): the seat zones, the
Production rows' classes, the peer sections' rows as classed Solids, the wall's fork family and the Roof rows' classes,
read from ctx and the tables for seoul_roof_checks.checks. seoul_roof_checks re-exports this module's API. Plan studs, z
above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API
    seat_zones(ctx, ins) -> [Box3]; grown_zones(zones, pad) -> [Box3].
    production_tags(prod, dims, exposed=()) -> {archive id: peer class}.
    peer_solids(tables, owner, tag_of, region, pad, zones, family=None, housed=None) -> [Solid].
    fork_family(ctx) -> seoul_roof_fork_rules.Family or None; roof_tags(tables) -> {row: class}.
"""
from __future__ import annotations

import importlib
import math
from typing import Any, Callable, Mapping, Optional, Sequence

import seoul_roof as roof
import seoul_roof_edges as edges   # its house ids' roles: the mouth edge beams' and the tower edges' rows
import seoul_roof_fit as fit
import seoul_roof_fork_rules as fr
import seoul_roof_pieces as roof_pieces
import seoul_roof_tower_rules as tr
import seoul_rows as sr
import seoul_stadium as stadium
from seoul_roof_checks_names import (
    COL, F_CX, F_CY, F_CZ, F_META, F_MODEL, F_SX, F_SY, F_SZ, ID, META_COMPONENT, META_SOURCE, MODEL_NAME, MODEL_PARENT,
    MOUTH_TRIM, PEER_DROPPED, PEER_EXPOSED, PEER_HANGER, PEER_RIG, PEER_RING, PEER_TRUSS, ROOF_ROLES, WALL_FORKS, Box3,
    Range,
)
from seoul_roof_checks_solids import Solid, _touch, housed_pieces, solid_of


def _zone(c: Sequence[float], size: Sequence[float], yaw: float) -> Box3:
    rect = roof_pieces.rect_corners((c[0], c[1]), size[0], size[1], yaw)
    return (min(q[0] for q in rect), min(q[1] for q in rect), c[2] - size[2] / 2,
            max(q[0] for q in rect), max(q[1] for q in rect), c[2] + size[2] / 2)


def seat_zones(ctx: Any, ins: Any) -> list[Box3]:
    """Each seat box (seoul_roof_fit.seat_boxes: every spring's end box and shoe) as its plan-
    aligned bounding box."""
    return [_zone(c, size, yaw) for _, (c, size, yaw), _ in fit.seat_boxes(ctx, ins, roof.springs_of(ins))]


def grown_zones(zones: Sequence[Box3], pad: float) -> list[Box3]:
    """The seat zones grown by pad on every side."""
    return [(z[0] - pad, z[1] - pad, z[2] - pad, z[3] + pad, z[4] + pad, z[5] + pad) for z in zones]


def production_tags(prod: dict[str, Any], dims: Any, exposed: Sequence[str] = ()) -> dict[str, str]:
    """Archive id -> peer class for the Production rows the rules tell apart (any other is PEER_RIG); exposed the ids
    of the rig envelopes carrying s3's Exposed field. s3's rig module is read here, in the checks only."""
    rig = importlib.import_module(roof.RIG_MODULE)
    table = prod.get(rig.RIG, {})
    tags = {i: PEER_EXPOSED for i in exposed}
    tags.update({e[ID]: PEER_RING for e in table.get(rig.RIG_RINGS, [])})
    tags.update({e[ID]: PEER_HANGER for e in table.get(rig.RIG_HANGERS, [])})
    tags.update({e[rig.HANGER_SADDLE][rig.SADDLE_ID]: PEER_HANGER for e in table.get(rig.RIG_HANGERS, [])
                 if rig.HANGER_SADDLE in e})
    for t in table.get(rig.RIG_TRUSSES, []):
        for key in (rig.TRUSS_CHORDS, rig.TRUSS_VERTICALS, rig.TRUSS_DIAGONALS):
            tags.update({e[ID]: PEER_TRUSS for e in t[key]})
    tags.update({i: PEER_DROPPED for i in dims.DROPPED_RIG})
    return tags


def _model_names(models: Sequence[Sequence[Any]], index: int) -> list[str]:
    """A Models row's name and each of its parents' names, nearest first (index 0: none)."""
    out = []
    while index != 0:
        out.append(models[index - 1][MODEL_NAME])
        index = models[index - 1][MODEL_PARENT]
    return out


def peer_solids(tables: dict[str, Any], owner: str, tag_of: Callable[[str, str], str], region: Box3, pad: float,
                zones: Sequence[Box3], family: Optional[fr.Family] = None,
                housed: Optional[Mapping[str, Sequence[Range]]] = None) -> list[Solid]:
    """A section's rows within pad of the region (the box round the Roof rows) as Solids, tag_of(archive id, Meta
    component) their class, but a row in the wall's fork family (when family is passed) classed by seoul_roof_fork_rules.in_family; a
    row is first kept or left by its bounding sphere, before its corners are found. A PEER_RIG row whose archive id is
    in housed (seoul_roof_fit.housed_ranges) is split by housed_pieces."""
    if sr.KEY_PARTS not in tables:
        return []
    decoded = sr.reader(tables).decoded()
    meta = decoded[sr.KEY_META]
    names: dict[int, list[str]] = {}
    out: list[Solid] = []
    for i, row in enumerate(decoded[sr.KEY_PARTS], start=1):
        c = (row[COL[F_CX]], row[COL[F_CY]], row[COL[F_CZ]])
        half = math.sqrt(row[COL[F_SX]] ** 2 + row[COL[F_SY]] ** 2 + row[COL[F_SZ]] ** 2) / 2
        if not _touch((c[0] - half, c[1] - half, c[2] - half, c[0] + half, c[1] + half, c[2] + half), region, pad):
            continue
        m = meta[row[COL[F_META]] - 1] if row[COL[F_META]] != 0 else None
        tag = ""
        if family is not None and m is not None:
            model = row[COL[F_MODEL]]
            if model not in names:
                names[model] = _model_names(decoded[sr.KEY_MODELS], model)
            tag = fr.in_family(family, names[model], m[META_COMPONENT])
        if tag == "":
            tag = tag_of("", "") if m is None else tag_of(m[META_SOURCE], m[META_COMPONENT])
        solid = solid_of(row, owner, i, tag, zones)
        if housed is not None and m is not None and tag == PEER_RIG and m[META_SOURCE] in housed:
            out += housed_pieces(solid, housed[m[META_SOURCE]], zones)
        else:
            out.append(solid)
    return out


def fork_family(ctx: Any) -> Optional[fr.Family]:
    """The wall's fork family and its measured clearances (seoul_roof_fork_rules.family over WALL_FORKS), or None
    while that module is not yet written (every Stadium row then keeps OPEN_BAND_MIN)."""
    forks = stadium.sibling(WALL_FORKS, log=None)
    return None if forks is None else fr.family(forks, ctx)


def roof_tags(tables: dict[str, Any]) -> dict[int, str]:
    """Each Roof row (1-based) of the mouth edge beams, the tower edges and the return's trim -> its class
    (seoul_roof_fork_rules' ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM, ROOF_TOWER_EDGE; seoul_roof_tower_rules'
    ROOF_RETURN_TRIM), by its Meta source id's role (seoul_roof_edges' house ids) and its Meta component."""
    if sr.KEY_PARTS not in tables:
        return {}
    decoded = sr.reader(tables).decoded()
    meta = decoded[sr.KEY_META]
    out = {}
    for i, row in enumerate(decoded[sr.KEY_PARTS], start=1):
        if row[COL[F_META]] == 0:
            continue
        m = meta[row[COL[F_META]] - 1]
        role = tr.role_of(m[META_SOURCE])
        tag = (fr.roof_class(role, m[META_COMPONENT], ROOF_ROLES) or
               tr.roof_class(role, m[META_COMPONENT], edges.H_RETURN, MOUTH_TRIM))
        if tag != "":
            out[i] = tag
    return out
