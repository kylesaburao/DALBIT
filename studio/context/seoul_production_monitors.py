#!/usr/bin/env python3
"""The perimeter monitors' placement (brief 42, s3): a house adjustment for the stadium's stair wells.

The archive puts 24 perimeter monitors (experience.perimeter_monitor.NNN) on short floor masts round a ring about the
stadium's centre. A few of those points fall in s5's stair wells, which are open down to the technical level, or in
the walkway round a well's head. Each such monitor moves along its own ring (same radius, same height) to the nearest
angle where its mast's clear square is at least KEEP clear of every well: the well head's reach (its nosing and guard,
seoul_stadium_floor.head_reach) plus one walking lane (seoul_stadium_floor.LANE_W, the house's primary route). The
nearer direction wins; a tie goes counter-clockwise (TIE_TURN). Every other monitor stays exactly at its archive point.
A moved monitor keeps its archive Id; its row records the archive point and that it moved.

Pure part (plan studs, no ctx):
    gap(a, b) -> float: the distance between two convex plan polygons, 0 when they touch or overlap.
    footprint(point, side) -> polygon: the mast's clear square, side studs, axis-aligned (as Floor.Exclusions).
    blocked(point, side, wells, keep) -> bool: the square at point lies within keep of a well.
    clear_angle(centre, point, side, wells, keep, resolution) -> plan degrees: the nearest angle about centre, on
        point's ring, where the square is not blocked; raises ValueError when no angle within a half turn either way
        is clear. resolution (studs of arc) bounds how far past the nearest clear angle the result may lie.
    place(points, centre, side, wells, keep, precision) -> rows: {Id, Position, Archive, Moved} per {Id, Position}
        row, in the given order; Position and Archive (x, y, z) plan studs rounded to precision decimals, Moved a bool.
        A moved Position clears keep after rounding.
Glue (s1's ctx; the wells are s2's):
    wells(ctx) -> polygons: the concourse wells and the arrival well, from seoul_stadium.peer_openings (its
        OPEN_WELLS and OPEN_ARRIVAL keys). While s5's stadium heads are not on this branch those are s2's PROVISIONAL
        rectangles, and one line says so.
    keep(ctx) -> studs: seoul_stadium_floor.head_reach(ctx) plus one LANE_W lane.
    rows(ctx, points, centre, side, precision) -> rows: place() over wells(ctx) and keep(ctx).

The suite: python3 studio/context/tests/seoul_production_monitors_test.py
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, Optional, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_stadium as stadium  # noqa: E402  (s2's facade: the peers' openings)
import seoul_stadium_floor as floor  # noqa: E402  (s2's well heads: their reach and walking lanes)
import seoul_stadium_geom as geom  # noqa: E402

Point = tuple[float, float]
Polygon = list[Point]

MODULE = "seoul_production_monitors"
FULL_TURN, HALF_TURN = 360.0, 180.0
LEVEL = 0.0                # the mast's clear square is axis-aligned, as seoul_production's Floor.Exclusions
CCW, CW = 1, -1            # directions along the ring: archive and plan angles both rise counter-clockwise
TIE_TURN = CCW             # a well centred on a monitor's axis: a fixed way round, so the plan regenerates the same
STEP_SHARE = 0.5           # the search steps along the ring by half the square's side: a clear stretch narrower than
                           # that, between two wells, is passed over
ROW_KEYS = ("Id", "Position", "Archive", "Moved")


# --- pure geometry ------------------------------------------------------------------------------------------------
def _segment_distance(p: Point, a: Point, b: Point) -> float:
    dx, dy = b[0] - a[0], b[1] - a[1]
    length2 = dx * dx + dy * dy
    t = 0.0 if length2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / length2))
    return math.hypot(p[0] - (a[0] + t * dx), p[1] - (a[1] + t * dy))


def _vertex_gap(a: Sequence[Point], b: Sequence[Point]) -> float:
    """The least distance from a vertex of a to an edge of b."""
    return min(_segment_distance(p, b[i], b[(i + 1) % len(b)]) for p in a for i in range(len(b)))


def gap(a: Sequence[Point], b: Sequence[Point]) -> float:
    if geom.polygon_area(geom.clip_convex(a, b)) > geom.AREA_EPS:
        return 0.0
    return min(_vertex_gap(a, b), _vertex_gap(b, a))


def footprint(point: Sequence[float], side: float) -> Polygon:
    return geom.rect(point[0], point[1], side, side, LEVEL)


def blocked(point: Sequence[float], side: float, wells: Sequence[Sequence[Point]], keep: float) -> bool:
    square = footprint(point, side)
    return any(gap(square, w) < keep for w in wells)


def _on_ring(centre: Point, r: float, angle: float) -> Point:
    a = math.radians(angle)
    return (centre[0] + r * math.cos(a), centre[1] + r * math.sin(a))


def _first_clear(centre: Point, r: float, a0: float, turn: int, side: float, wells: Sequence[Sequence[Point]],
                 keep: float, resolution: float) -> Optional[float]:
    """The nearest clear angle from a0 going `turn` way round, within a half turn, or None."""
    step = math.degrees(side * STEP_SHARE / r)
    fine = math.degrees(resolution / r)
    for n in range(1, math.ceil(HALF_TURN / step) + 1):
        hi = a0 + turn * n * step
        if blocked(_on_ring(centre, r, hi), side, wells, keep):
            continue
        lo = hi - turn * step  # blocked: the archive angle, or the last sample
        while abs(hi - lo) > fine:
            mid = (lo + hi) / 2
            if blocked(_on_ring(centre, r, mid), side, wells, keep):
                lo = mid
            else:
                hi = mid
        return hi
    return None


def clear_angle(centre: Point, point: Sequence[float], side: float, wells: Sequence[Sequence[Point]], keep: float,
                resolution: float) -> float:
    r = math.hypot(point[0] - centre[0], point[1] - centre[1])
    a0 = math.degrees(math.atan2(point[1] - centre[1], point[0] - centre[0]))
    if not blocked(point, side, wells, keep):
        return a0 % FULL_TURN
    found = {t: _first_clear(centre, r, a0, t, side, wells, keep, resolution) for t in (CCW, CW)}
    options = [(abs(a - a0), 0 if t == TIE_TURN else 1, a) for t, a in found.items() if a is not None]
    if len(options) == 0:
        raise ValueError("%s: no angle within a half turn of %.3f deg on the r %.3f ring clears the wells by %.3f"
                         % (MODULE, a0 % FULL_TURN, r, keep))
    near = min(d for d, _, _ in options)
    tied = [o for o in options if o[0] - near <= math.degrees(resolution / r)]
    return min(tied, key=lambda o: o[1])[2] % FULL_TURN


def place(points: Sequence[dict[str, Any]], centre: Point, side: float, wells: Sequence[Sequence[Point]],
          keep: float, precision: int) -> list[dict[str, Any]]:
    resolution = 10.0 ** -precision
    out = []
    for p in points:
        x, y, z = p["Position"]
        archive = (round(x, precision), round(y, precision), round(z, precision))
        moved = blocked((x, y), side, wells, keep)
        position = archive
        if moved:
            r = math.hypot(x - centre[0], y - centre[1])
            # the search clears keep by one resolution more, so the rounded point still clears keep
            nx, ny = _on_ring(centre, r, clear_angle(centre, (x, y), side, wells, keep + resolution, resolution))
            position = (round(nx, precision), round(ny, precision), archive[2])
        out.append(dict(Id=p["Id"], Position=position, Archive=archive, Moved=moved))
    return out


# --- glue ---------------------------------------------------------------------------------------------------------
def wells(ctx: Any) -> list[Polygon]:
    notes: list[str] = []
    openings = stadium.peer_openings(ctx, log=notes.append)
    if len(notes) > 0:
        print("%s: the stair wells come from seoul_stadium.peer_openings, which printed %d %s lines; the moved "
              "monitors follow its wells" % (MODULE, len(notes), stadium.PROVISIONAL))
    return [list(p) for key in (stadium.OPEN_WELLS, stadium.OPEN_ARRIVAL) for p in openings[key]]


def keep(ctx: Any) -> float:
    return floor.head_reach(ctx) + ctx.studs(floor.LANE_W)


def rows(ctx: Any, points: Sequence[dict[str, Any]], centre: Point, side: float,
         precision: int) -> list[dict[str, Any]]:
    return place(points, centre, side, wells(ctx), keep(ctx), precision)
