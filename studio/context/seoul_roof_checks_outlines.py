"""The stadium roof's checks against the towers' outlines and the kit towers' fins (brief 42; b1's section `Roof`;
the towers and fins lines of seoul_roof_checks' header), pure (Solids and values passed in, no ctx) but for
_held_outlines, which reads seoul_roof.band_outlines. seoul_roof_checks re-exports this module's API. Plan studs, z
above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API
    TowerBand, FinBand: a tower's stepped outlines and its fins' stone, as the lines read them.
    plan_gap(hull, outline) -> float: how far a convex footprint stays outside an outline.
    tower_lines(roof_solids, bands, slot, tol) -> [Check]; fin_lines(roof_solids, bands, owners, tol) -> [Check].
    _held_outlines(tower) -> BandOutlines: seoul_roof.band_outlines for the tower, each z range's worked out once.
"""
from __future__ import annotations

import math
from typing import Any, Callable, NamedTuple, Optional, Sequence

import seoul_roof as roof
import seoul_roof_geom as geom
from seoul_roof_checks_names import INFO, MAX_LISTED, Check
from seoul_roof_checks_solids import Solid, _plan_box_apart, _plan_hull


# --------------------------------------------------------------------------------------------- the towers' outlines
GAP_SLACK = 1e-6          # studs over a gap's lower bound before it rules an outline out: far above their rounding
OutlineAt = Callable[[float], list[geom.Point2]]
BandOutlines = Callable[[float, float], list[list[geom.Point2]]]
BandStone = Callable[[float], list[list[geom.Point2]]]


class TowerBand(NamedTuple):
    key: str
    outline_at: OutlineAt
    samples: int                 # heights sampled through a row's z range (dims.TOWER_SAMPLES)
    outlines: Optional[BandOutlines] = None   # the outlines from z0 to z1 (seoul_roof.band_outlines: the samples and
                                              # either side of each recess step), else the samples alone


def _held_outlines(tower: Any) -> BandOutlines:
    """seoul_roof.band_outlines for the tower, each z range's worked out once (by its heights' values and signs); the
    checks only read the outlines."""
    held: dict[tuple[float, float, float, float], list[list[geom.Point2]]] = {}

    def outlines(z0: float, z1: float) -> list[list[geom.Point2]]:
        key = (z0, z1, math.copysign(1.0, z0), math.copysign(1.0, z1))
        if key not in held:
            held[key] = roof.band_outlines(tower, z0, z1)
        return held[key]

    return outlines


def _outlines(band: TowerBand, z0: float, z1: float) -> list[list[geom.Point2]]:
    """The tower's stepped outlines a row's z range meets: band.outlines when given, else band.samples heights."""
    if band.outlines is not None:
        return band.outlines(z0, z1)
    return [band.outline_at(z0 + (z1 - z0) * j / (band.samples - 1)) for j in range(band.samples)]


def plan_gap(hull: Sequence[geom.Point2], outline: Sequence[geom.Point2]) -> float:
    """How far a convex footprint stays outside an outline (any simple polygon): negative when it reaches into it,
    -inf when it passes through (their edges cross with no corner of either inside the other)."""
    gap = min(geom.polygon_distance(outline, p) for p in hull)
    gap = min(gap, min(geom.polygon_distance(hull, q) for q in outline))
    if gap <= 0.0:
        return gap
    n, m = len(hull), len(outline)
    for k in range(n):
        for j in range(m):
            if geom.segments_cross(hull[k], hull[(k + 1) % n], outline[j], outline[(j + 1) % m]) is not None:
                return -math.inf
    return gap


def _sure_further(centre: geom.Point2, reach: float, outline: Sequence[geom.Point2], past: float) -> bool:
    """Whether a footprint within `reach` of `centre` is sure to stay outside the outline by more than `past`, at least
    0. Its centre lies outside and that far plus the reach from the boundary, so no point of the footprint gets nearer
    than the difference, nothing crosses, and plan_gap can only be above `past` (GAP_SLACK covers the rounding)."""
    return (geom.boundary_distance(outline, centre) - reach > max(past, 0.0) + GAP_SLACK
            and not geom.point_in_polygon(outline, centre))


def _row_gap(s: Solid, band: TowerBand, beyond: float = math.inf) -> float:
    """The least plan_gap over the tower's outlines at the row's heights, or inf when each is sure to be further than
    `beyond`. An outline sure to be further than both beyond and the row's least so far (_sure_further) can't be the
    least or tie it, so skipping it changes no result."""
    outlines = _outlines(band, s.box[2], s.box[5])
    if len(outlines) == 0:
        raise ValueError("seoul_roof_checks: %s has no outline at %s row %d's heights" % (band.key, s.owner, s.index))
    centre = ((s.box[0] + s.box[3]) / 2, (s.box[1] + s.box[4]) / 2)
    reach = math.hypot((s.box[3] - s.box[0]) / 2, (s.box[4] - s.box[1]) / 2)
    hull: Optional[list[geom.Point2]] = None
    least = math.inf
    for outline in outlines:
        past = min(beyond, least)
        if past < math.inf and _sure_further(centre, reach, outline, past):
            continue
        hull = _plan_hull(s) if hull is None else hull
        gap = plan_gap(hull, outline)
        if gap < least:
            least = gap
    return least


def _band_box(band: TowerBand, z0: float, z1: float, pad: float) -> tuple[float, float, float, float]:
    pts = [p for outline in _outlines(band, z0, z1) for p in outline]
    return (min(p[0] for p in pts) - pad, min(p[1] for p in pts) - pad, max(p[0] for p in pts) + pad,
            max(p[1] for p in pts) + pad)


def tower_lines(roof_solids: Sequence[Solid], bands: Sequence[TowerBand], slot: float, tol: float) -> list[Check]:
    """No Roof row inside a tower's outline; those off the seats at least the slot outside it."""
    if len(roof_solids) == 0:
        return [(INFO, "roof outside the towers: 0 Roof rows measured")]
    out: list[Check] = []
    z0, z1 = min(s.box[2] for s in roof_solids), max(s.box[5] for s in roof_solids)
    for band in bands:
        x0, y0, x1, y1 = _band_box(band, z0, z1, slot)
        inside, free = (math.inf, ""), (math.inf, "")
        for s in roof_solids:
            if _plan_box_apart(s.box, x0, y0, x1, y1):
                continue
            # the bests this row could lower: a seated row counts toward the least alone, inside[0] <= free[0] holds
            beyond = inside[0] if len(s.seats) > 0 else free[0]
            here = (_row_gap(s, band, beyond), "%s row %d" % (s.owner, s.index))
            inside = min(inside, here)
            free = min(free, here) if len(s.seats) == 0 else free
        if inside[1] == "":
            out.append((INFO, "roof outside %s: no Roof row within the slot of its outline" % band.key))
            continue
        ok = inside[0] >= -tol and (free[1] == "" or free[0] >= slot - tol)
        off = "none" if free[1] == "" else "%.3f studs (%s)" % free
        out.append((ok, "roof outside %s: least %.3f studs outside its outline (%s; at most %g in), off the seats "
                    "least %s (the slot %g)" % (band.key, inside[0], inside[1], tol, off, slot)))
    return out


class FinBand(NamedTuple):
    key: str
    stone: BandStone             # z -> the tower's fins' stone outlines there (seoul_roof_fin_holes.KitFins.stone)
    samples: int                 # heights sampled through a row's z range (dims.TOWER_SAMPLES)


def _fin_gap(s: Solid, band: FinBand) -> float:
    """The least plan_gap from the row's footprint to the tower's fins at its heights (inf where none holds)."""
    hull: Optional[list[geom.Point2]] = None
    least = math.inf
    for k in range(band.samples):
        z = s.box[2] + (s.box[5] - s.box[2]) * k / (band.samples - 1)
        for outline in band.stone(z):
            hull = _plan_hull(s) if hull is None else hull
            least = min(least, plan_gap(hull, outline))
    return least


def fin_lines(roof_solids: Sequence[Solid], bands: Sequence[FinBand], owners: Sequence[str], tol: float
              ) -> list[Check]:
    """No row of the owners inside a kit tower's fin by more than tol (module docstring)."""
    out: list[Check] = []
    mine = [s for s in roof_solids if s.owner in owners]
    for band in bands:
        if len(mine) == 0:
            out.append((INFO, "roof out of %s's fins: no %s rows measured" % (band.key, ", ".join(owners))))
            continue
        pts = [p for s in mine for z in (s.box[2], s.box[5]) for o in band.stone(z) for p in o]
        if len(pts) == 0:
            out.append((INFO, "roof out of %s's fins: none at the rows' heights" % band.key))
            continue
        x0, y0 = min(p[0] for p in pts) - tol, min(p[1] for p in pts) - tol
        x1, y1 = max(p[0] for p in pts) + tol, max(p[1] for p in pts) + tol
        gaps = sorted((_fin_gap(s, band), s.owner, s.index) for s in mine if not _plan_box_apart(s.box, x0, y0, x1, y1))
        inside = [g for g in gaps if g[0] < -tol]
        least = "none near" if len(gaps) == 0 else "least %.3f studs outside (%s row %d)" % gaps[0]
        out.append((len(inside) == 0, "roof out of %s's fins: %d %s rows inside past %g (%s); %s"
                    % (band.key, len(inside), "/".join(owners), tol, inside[:MAX_LISTED], least)))
    return out
