#!/usr/bin/env python3
"""The shared tower kit's tower spec (brief 60; docs/detail-notes/60-towers/kit.md "Ownership"): what a tower module
(seoul_tower_gust.py, seoul_tower_needle.py, seoul_tower_skygate.py, each its builder's) declares about its tower, so
the face query (seoul_towerkit_face) reads every tower the same way. Pure Python 3: data only, frozen and checked on
construction (ValueError).

The tower module contract: each tower module exposes `spec(ctx) -> TowerSpec` (SPEC_FN), its whole spec, and may expose
`base_spec(ctx) -> TowerSpec` (BASE_SPEC_FN), the same spec without the cuts other sections export (the forks' and the
roof's shoes), which must not call those exporters. The face query reads base_spec when it ignores cuts (cuts=False,
placement), so an exporter that reads the face never calls spec() again; without base_spec it reads spec.

Units: plan studs; z is above the street. Outlines are counter-clockwise.

Types
    TowerSpec(key, form, bands, pattern, collar, proud, cuts=(), zones=()):
        key: the tower key (seoul_towerkit_values.TOWER_KEYS);
        form: its seoul_towerkit_form.Form, placed (plan coordinates, not local);
        bands: each band's top z, ascending: a band spans top - BAND_H to top, BAND_PROUD proud of the form all round
            (more at its lifted eave corners, which rise BAND_LIFT above its top: seoul_towerkit_face reads them); its
            bottom and top split each block's faces into the spans the rhythm's frustum rule reads
            (seoul_towerkit_face.span_at);
        pattern: its lattice pattern (seoul_towerkit_values.PATTERNS);
        collar: (z0, z1) the collar's heights, or None;
        proud: the other solids standing proud of the form, for the face query (the collar, the fins; the bands come
            from `bands`); a collar's (kind EDGE_COLLAR) outlines are its outer outline below its eave, and the face
            query adds its eave from its z1;
        cuts: the face rectangles the skin cuts: a CUT_STONE cut is a stone surround (collar, junction, truss holes,
            shoes), every slot it overlaps reading as stone; a CUT_OPEN cut is an opening (a door, a passage);
        zones: the height ranges whose slot rhythm keeps only every keep_every-th pier (seoul_towerkit_face "Zones"),
            ascending and not overlapping.
    Zone(z0, z1, keep_every): holding z0 <= z < z1; keep_every an int >= 1 (1 keeps every pier).
    Proud(kind, z0, z1, outlines): a proud solid holding z0 <= z < z1, kind one of PROUD_KINDS (EDGE_BAND, EDGE_FIN,
        EDGE_COLLAR); outlines(z) -> list[Outline] its plan outlines at z (each counter-clockwise; a list, so a
        tapering collar or two fins are one solid). Each outline reaches into the stone (its inner side lies inside
        the form's outline at that height), so the face query's union meets no shared edge.
    Cut(a, b, z0, z1, kind=CUT_STONE): a world rectangle on a main face's plane: plan points a and b on the face
        (either order), holding z0 <= z < z1; kind one of seoul_towerkit_values.CUT_KINDS (seoul_towerkit_skin says
        what each builds).
    Proud, Cut and Zone answer holds(z).
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

SPEC_FN = "spec"             # the function each tower module exposes: spec(ctx) -> TowerSpec
BASE_SPEC_FN = "base_spec"   # optional: base_spec(ctx) -> TowerSpec, the spec without exported cuts
PROUD_KINDS = (V.EDGE_BAND, V.EDGE_FIN, V.EDGE_COLLAR)


def _check_range(label: str, z0: float, z1: float) -> None:
    if not z0 < z1:
        raise ValueError("seoul_towerkit_spec.%s: z0 %r isn't below z1 %r" % (label, z0, z1))


@dataclass(frozen=True)
class Proud:
    kind: str
    z0: float
    z1: float
    outlines: Callable[[float], list[F.Outline]]

    def __post_init__(self) -> None:
        if self.kind not in PROUD_KINDS:
            raise ValueError("seoul_towerkit_spec.Proud: kind %r isn't one of %r" % (self.kind, PROUD_KINDS))
        _check_range("Proud", self.z0, self.z1)

    def holds(self, z: float) -> bool:
        return self.z0 <= z < self.z1


@dataclass(frozen=True)
class Cut:
    a: F.Point2
    b: F.Point2
    z0: float
    z1: float
    kind: str = V.CUT_STONE

    def __post_init__(self) -> None:
        _check_range("Cut", self.z0, self.z1)
        if self.kind not in V.CUT_KINDS:
            raise ValueError("seoul_towerkit_spec.Cut: kind %r isn't one of %r" % (self.kind, V.CUT_KINDS))
        if self.a == self.b:
            raise ValueError("seoul_towerkit_spec.Cut: a and b are the same point %r" % (self.a,))

    def holds(self, z: float) -> bool:
        return self.z0 <= z < self.z1


@dataclass(frozen=True)
class Zone:
    z0: float
    z1: float
    keep_every: int

    def __post_init__(self) -> None:
        _check_range("Zone", self.z0, self.z1)
        if isinstance(self.keep_every, bool) or not isinstance(self.keep_every, int) or self.keep_every < 1:
            raise ValueError("seoul_towerkit_spec.Zone: keep_every %r isn't an int >= 1" % (self.keep_every,))

    def holds(self, z: float) -> bool:
        return self.z0 <= z < self.z1


@dataclass(frozen=True)
class TowerSpec:
    key: str
    form: F.Form
    bands: Tuple[float, ...]
    pattern: str
    collar: Optional[Tuple[float, float]]
    proud: Tuple[Proud, ...]
    cuts: Tuple[Cut, ...] = ()
    zones: Tuple[Zone, ...] = ()

    def __post_init__(self) -> None:
        if self.key not in V.TOWER_KEYS:
            raise ValueError("seoul_towerkit_spec.TowerSpec: key %r isn't one of %r" % (self.key, V.TOWER_KEYS))
        if self.pattern not in V.PATTERNS:
            raise ValueError("seoul_towerkit_spec.TowerSpec: pattern %r isn't one of %r" % (self.pattern, V.PATTERNS))
        if list(self.bands) != sorted(self.bands):
            raise ValueError("seoul_towerkit_spec.TowerSpec: bands %r aren't ascending" % (self.bands,))
        if self.collar is not None:
            _check_range("TowerSpec collar", self.collar[0], self.collar[1])
        for lower, upper in zip(self.zones, self.zones[1:]):
            if upper.z0 < lower.z1:
                raise ValueError("seoul_towerkit_spec.TowerSpec: zones %r and %r aren't ascending and apart"
                                 % (lower, upper))
