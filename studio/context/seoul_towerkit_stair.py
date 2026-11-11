#!/usr/bin/env python3
"""The shared tower kit's open stair (brief 42 answer 97, kept by brief 60's later answers; the director's answer (a)):
two equal flights side by side about a stone spine, a mid landing between them, from a foot on one floor to a top on
another. Writes through a seoul_towerkit_sink.Sink (piece PIECE_STAIR). Pure Python 3, stdlib plus the kit's modules
and the house's plan values. A tower module, a lobby or the terrace places it by its foot and, when it wants, its
landing; nothing else about where it stands is decided here.

Units: plan studs; z is above the street. heading_deg: plan degrees, counter-clockwise from plan +x.

The house stair's values, read from their owners: the riser and tread (Plan STAIR_RISER and STAIR_TREAD through
context_plan's P: README section 2's changes of level), the guard's height (Plan BALUSTRADE_H) and the Sky Garden's
guard members (skygarden_plan GUARD, GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H), the same guard as the terrace's rail.
The flights: RISERS = ceil(rise / (2 STAIR_RISER)) risers each, every riser rise / (2 RISERS) tall (no taller than the
house's), each flight's treads STAIR_TREAD deep; 67 studs of rise make two flights of 34.

What it builds (frame: a along the heading from the foot, c across, + to the left)
- flight 1: from the foot's first riser (a = 0) up RISERS - 1 treads to the landing, the walk `width` wide centred on
  c = 0; open treads TREAD_T thick (STONE);
- the landing (STONE): LANDING_D (the walk's width) deep past flight 1's last tread, across both flights and the spine
  to the stringers' outer faces, its top at the foot's z + RISERS risers;
- flight 2: from the landing back toward a = 0 on the landing's side, its walk `width` wide, past the spine; its last
  riser reaches top_z at a = 0, where the top landing (the floor the stair arrives on) starts;
- the spine (STONE): SPINE_W wide between the walks, from the foot's z to GUARD_H over the landing's step, and a
  right-triangle wedge on it rising to top_z + GUARD_H at a = 0, so it guards both flights;
- a stringer (BRONZE) under each flight's outer edge, STRINGER_W wide and STRINGER_D deep, its top on the nosing line;
- the guard on each flight's outer stringer and round the landing's three open edges: glass (GLASS_FINISH) to the
  rail's foot and a brass rail (BAND_LINE) on it, the rail's top GUARD_H plumb over the nosing line or the landing.
  Its runs build through Kit.Joint.plan's port (seoul_towers_terrace_joint), so they meet flush (BUILDER.md "Joints"):
  a flight's guard is cut plumb at both ends, flight 1's meeting the landing's at its last riser line (a = end) and
  flight 2's running on a tread onto the landing to where its nosing line meets the landing's top (the house's
  leaving joint, seoul_below_stair's), top to top and bottom to bottom; the landing's guard is one level run round
  its three edges between them, its corners butted.

API
    stair(sink, foot, heading_deg, top_z, *, width, landing=None) -> StairOut: foot (x, y, z) the first riser's middle;
        landing the mid landing's centre (x, y, z) when the caller places it (it must stand where flight 1 ends, off
        flight 1's line to the side flight 2 takes), else derived: a switchback to the left of the heading.
        ValueError for a rise that isn't positive, a width under MIN_SIZE, or a landing off flight 1's end.
    StairOut(top_landing, landing, parts, footprint, treads, risers, riser):
        top_landing  the arrival's middle (x, y, top_z): flight 2's last riser, where the upper floor starts
        landing      the mid landing's centre (x, y, z of its top)
        parts        the Parts indices written
        footprint    the stair's plan outline (CCW): flights, spine, stringers and landing with its guards
        treads       [(plan quad CCW, z of its top)] flight 1's then flight 2's, then the landing
        risers       risers per flight; riser: each riser's height
    layout(foot, heading_deg, top_z, *, width, landing=None) -> StairPlan: the same stair's plan without writing a
        part, for a caller's cuts and checks: frame, risers, riser, foot_z, land_z, top_z, width, end (flight 1's far
        edge along the heading: the landing starts there), land_far (the landing's far edge with its guard's strip),
        lane1, spine, lane2, outer (across ranges; + toward flight 2), flight1 and flight2 [(quad, top)], landing,
        top_landing, footprint; quad(a0, a1, c0, c1) and point(a, c, z) in the stair's frame
    risers_for(rise) -> int: the risers per flight
    plan_size(rise, width) -> (length along the heading, width across): the footprint's, for a caller's search
    ROLE_TREAD, ROLE_LANDING, ROLE_SPINE, ROLE_STRINGER, ROLE_GUARD: the Meta roles and components.

The suite: python3 studio/context/tests/seoul_towerkit_stair_test.py
"""
from __future__ import annotations

import math
import runpy
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_terrace_joint as J  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

_P = TV.CP["P"]
_SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the Sky Garden's guard members

STAIR_RISER = _P["STAIR_RISER"]          # the house's riser: the tallest a riser may be
STAIR_TREAD = _P["STAIR_TREAD"]          # the house's tread
GUARD_H = _P["BALUSTRADE_H"]             # the guard's top over the nosing line or the landing
GUARD_W = _SG["GUARD"]                   # the Sky Garden's shoe width: the spine's and the stringers'
GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H = _SG["GUARD_GLASS"], _SG["GUARD_RAIL"], _SG["GUARD_RAIL_H"]
TREAD_T = STAIR_RISER / 2                # an open stair: each tread half a riser thick, open between
SPINE_W = GUARD_W                        # the spine between the flights: a shoe wide
STRINGER_W = GUARD_W                     # a stringer: a shoe wide
STRINGER_D = STAIR_RISER + TREAD_T       # and a riser deeper than a tread, its top on the nosing line
FLIGHTS = 2                              # two equal flights about the mid landing
GLASS_FINISH = SR.FINISH_PALETTE + "Glass"   # the guard's clear glass (the Sky Garden's)
ROLE_TREAD, ROLE_LANDING, ROLE_SPINE = "stair_tread", "stair_landing", "stair_spine"
ROLE_STRINGER, ROLE_GUARD = "stair_stringer", "stair_guard"
SOLID = SR.FLAG_STRUCTURAL
ON_END = 1e-6                            # studs: a caller's landing stands this close to flight 1's end
PLUMB = {J.ABUT: 0.0, J.ALONG: J.UP}     # a sloped guard's end: cut plumb through its end point


@dataclass(frozen=True)
class StairOut:
    top_landing: F.Point3
    landing: F.Point3
    parts: list[int]
    footprint: F.Outline
    treads: list[tuple[F.Outline, float]]
    risers: int
    riser: float


def risers_for(rise: float) -> int:
    """Risers per flight: the fewest that keep each riser no taller than the house's."""
    return math.ceil(rise / (FLIGHTS * STAIR_RISER) - ON_END)


def plan_size(rise: float, width: float) -> tuple[float, float]:
    """The footprint's length along the heading and width across (module docstring)."""
    n = risers_for(rise)
    return (n - 1) * STAIR_TREAD + width + GUARD_W, 2 * width + SPINE_W + 2 * STRINGER_W


class _Frame:
    """The stair's frame: a along the heading from the foot, c across (+ left), z up."""

    def __init__(self, foot: F.Point3, heading_deg: float, side: int) -> None:
        r = math.radians(heading_deg)
        self.o, self.d, self.n, self.side = foot, (math.cos(r), math.sin(r)), (-math.sin(r), math.cos(r)), side

    def p(self, a: float, c: float, z: float) -> F.Point3:
        c *= self.side
        return (self.o[0] + self.d[0] * a + self.n[0] * c, self.o[1] + self.d[1] * a + self.n[1] * c, z)

    def quad(self, a0: float, a1: float, c0: float, c1: float) -> F.Outline:
        pts = [self.p(a, c, 0.0)[:2] for a, c in ((a0, c0), (a1, c0), (a1, c1), (a0, c1))]
        area = sum(pts[k][0] * pts[(k + 1) % 4][1] - pts[(k + 1) % 4][0] * pts[k][1] for k in range(4))
        return tuple(pts if area > 0 else list(reversed(pts)))

    def heading(self) -> float:
        return math.degrees(math.atan2(self.d[1], self.d[0]))


def _side(foot: F.Point3, heading_deg: float, landing: Optional[F.Point3], end: float, width: float) -> int:
    """The side flight 2 takes: the caller's landing's side of flight 1's line, else the left."""
    if landing is None:
        return 1
    r = math.radians(heading_deg)
    dx, dy = landing[0] - foot[0], landing[1] - foot[1]
    along = dx * math.cos(r) + dy * math.sin(r)
    across = -dx * math.sin(r) + dy * math.cos(r)
    want = end + width / 2
    if abs(along - want) > ON_END or abs(abs(across) - (width + SPINE_W) / 2) > ON_END:
        raise ValueError("seoul_towerkit_stair: the landing at %r stands off flight 1's end (%.3f along, %.3f "
                         "across; wants %.3f and %.3f)" % (landing, along, across, want, (width + SPINE_W) / 2))
    return 1 if across > 0 else -1


def _slab(sink: SK.Sink, fr: _Frame, a0: float, a1: float, c0: float, c1: float, z0: float, z1: float,
          finish: str, meta: int) -> int:
    a, c = (a0 + a1) / 2, (c0 + c1) / 2
    p = fr.p(a, c, (z0 + z1) / 2)
    return sink.box(V.PIECE_STAIR, p[0], p[1], p[2], abs(a1 - a0), abs(c1 - c0), z1 - z0, fr.heading(),
                    finish=finish, meta=meta, flags=SOLID)


class _StairRows:
    """seoul_towers_terrace_joint.emit's writer: its boxes and wedges written through the sink as PIECE_STAIR parts."""

    def __init__(self, sink: SK.Sink) -> None:
        self.sink = sink

    def box(self, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float, pitch: float,
            roll: float, **kw: Any) -> int:
        return self.sink.box(V.PIECE_STAIR, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, **kw)

    def wedge(self, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, yaw: float, pitch: float,
              roll: float, **kw: Any) -> int:
        return self.sink.wedge(V.PIECE_STAIR, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, **kw)


def _layers(metas: Any) -> list[tuple[float, float, float, str, int]]:
    """The guard's layers over its walking line: (bottom, top, thickness, finish, meta), glass then rail."""
    glass_h = GUARD_H - GUARD_RAIL_H
    return [(0.0, glass_h, GUARD_GLASS, GLASS_FINISH, metas[0]), (glass_h, GUARD_H, GUARD_RAIL, V.BAND_LINE, metas[1])]


def _flight_guard(sink: SK.Sink, fr: _Frame, a0: float, z0: float, a1: float, z1: float, c: float,
                  metas: Any) -> list:
    """A flight's guard at c over the nosing line from (a0, z0) to (a1, z1): glass to the rail's foot and the rail on
    it, each plumb-tall as the house's guard and cut plumb at both ends."""
    cos = abs(a1 - a0) / math.hypot(a1 - a0, z1 - z0)
    normal = (fr.n[0], fr.n[1], 0.0)
    out = []
    for lo, hi, w, finish, meta in _layers(metas):
        mid = (lo + hi) / 2
        pieces = J.plan([fr.p(a0, c, z0 + mid), fr.p(a1, c, z1 + mid)],
                        {J.ACROSS: (hi - lo) * cos, J.DEPTH: w, J.NORMAL: normal}, start=PLUMB, finish=PLUMB)
        out += J.emit(_StairRows(sink), pieces, finish=finish, meta=meta, flags=SOLID)
    return out


def _landing_guard(sink: SK.Sink, fr: _Frame, points: list[tuple[float, float]], z: float, metas: Any) -> list:
    """The landing's guard: one level run through the (a, c) points at the landing's top z, its corners butted."""
    plan = [fr.p(a, c, z)[:2] for a, c in points]
    out = []
    for lo, hi, w, finish, meta in _layers(metas):
        pieces = J.plan(plan, {J.ACROSS: w, J.Z0: z + lo, J.Z1: z + hi}, corner=J.BUTT)
        out += J.emit(_StairRows(sink), pieces, finish=finish, meta=meta, flags=SOLID)
    return out


def _flight_treads(fr: _Frame, n: int, z0: float, r: float, c0: float, c1: float, back: bool,
                   end: float) -> list[tuple[F.Outline, float, float, float]]:
    """(quad, a0, a1, top) per tread of a flight: flight 1 from a = 0 out, flight 2 (back) from `end` back to 0."""
    out = []
    for i in range(1, n):
        a0, a1 = ((end - i * STAIR_TREAD, end - (i - 1) * STAIR_TREAD) if back
                  else ((i - 1) * STAIR_TREAD, i * STAIR_TREAD))
        out.append((fr.quad(a0, a1, c0, c1), a0, a1, z0 + i * r))
    return out


@dataclass(frozen=True)
class StairPlan:
    """The stair's plan before it is written (layout's): its frame, its flights' and landing's places across and
    along, their treads, and the points the callers place round."""
    frame: _Frame
    risers: int
    riser: float
    foot_z: float
    land_z: float
    top_z: float
    width: float
    end: float                                   # flight 1's far edge along the heading: the landing starts here
    land_far: float                              # the landing's far edge, its guard's strip included
    lane1: tuple[float, float]                   # flight 1's walk, across
    spine: tuple[float, float]
    lane2: tuple[float, float]                   # flight 2's walk, across
    outer: tuple[float, float]                   # the stringers' outer faces, across
    flight1: list[tuple[F.Outline, float]]       # (quad, top) per tread
    flight2: list[tuple[F.Outline, float]]
    landing: F.Point3                            # the mid landing's centre at its top
    top_landing: F.Point3                        # the arrival's middle at the top
    footprint: F.Outline

    def quad(self, a0: float, a1: float, c0: float, c1: float) -> F.Outline:
        """A plan quad a0..a1 along the heading and c0..c1 across (+ toward flight 2), CCW."""
        return self.frame.quad(a0, a1, c0, c1)

    def point(self, a: float, c: float, z: float) -> F.Point3:
        return self.frame.p(a, c, z)


def layout(foot: F.Point3, heading_deg: float, top_z: float, *, width: float,
           landing: Optional[F.Point3] = None) -> StairPlan:
    """The stair's plan (stair's, without writing a part)."""
    rise = top_z - foot[2]
    if rise <= 0 or width < V.MIN_SIZE:
        raise ValueError("seoul_towerkit_stair: rise %r and width %r (a rise over 0, a width of MIN_SIZE or more)"
                         % (rise, width))
    n = risers_for(rise)
    r = rise / (FLIGHTS * n)
    end = (n - 1) * STAIR_TREAD
    fr = _Frame(foot, heading_deg, _side(foot, heading_deg, landing, end, width))
    w2 = width / 2
    lane1, spine = (-w2, w2), (w2, w2 + SPINE_W)
    lane2 = (spine[1], spine[1] + width)
    outer = (lane1[0] - STRINGER_W, lane2[1] + STRINGER_W)
    land_far = end + width + GUARD_W
    z_land = foot[2] + n * r
    f1 = [(q, top) for q, _, _, top in _flight_treads(fr, n, foot[2], r, *lane1, False, end)]
    f2 = [(q, top) for q, _, _, top in _flight_treads(fr, n, z_land, r, *lane2, True, end)]
    return StairPlan(fr, n, r, foot[2], z_land, top_z, width, end, land_far, lane1, spine, lane2, outer, f1, f2,
                     fr.p(end + width / 2, (outer[0] + outer[1]) / 2, z_land),
                     fr.p(0.0, (lane2[0] + lane2[1]) / 2, top_z), fr.quad(0.0, land_far, *outer))


def stair(sink: SK.Sink, foot: F.Point3, heading_deg: float, top_z: float, *, width: float,
          landing: Optional[F.Point3] = None) -> StairOut:
    """The open stair (module docstring)."""
    sp = layout(foot, heading_deg, top_z, width=width, landing=landing)
    fr, n, r, end, land_far = sp.frame, sp.risers, sp.riser, sp.end, sp.land_far
    z0, z_land = sp.foot_z, sp.land_z
    m_tread, m_land, m_spine = (sink.meta(x, x) for x in (ROLE_TREAD, ROLE_LANDING, ROLE_SPINE))
    m_str, m_glass, m_rail = (sink.meta(x, x) for x in (ROLE_STRINGER, ROLE_GUARD, ROLE_GUARD))
    parts: list[int] = []
    for flight, lane in ((sp.flight1, sp.lane1), (sp.flight2, sp.lane2)):
        for quad, top in flight:
            along = [_along(fr, q) for q in quad]
            parts.append(_slab(sink, fr, min(along), max(along), *lane, top - TREAD_T, top, V.STONE, m_tread))
    parts.append(_slab(sink, fr, end, land_far, *sp.outer, z_land - TREAD_T, z_land, V.STONE, m_land))
    # the spine: a wall to a guard's height over the landing's step, and a wedge rising to the top's guard height
    box_top = z_land + r + GUARD_H
    parts.append(_slab(sink, fr, 0.0, end, *sp.spine, z0, box_top, V.STONE, m_spine))
    c_sp = sum(sp.spine) / 2
    parts.append(sink.right_triangle(V.PIECE_STAIR, fr.p(0.0, c_sp, box_top), fr.p(end, c_sp, box_top),
                                     fr.p(0.0, c_sp, top_z + GUARD_H), SPINE_W, finish=V.STONE, meta=m_spine,
                                     flags=SOLID))
    # the stringers, their tops on each flight's nosing line
    drop = STRINGER_D / 2 / math.cos(math.atan2(r, STAIR_TREAD))
    g1, g2 = sp.outer[0] + STRINGER_W / 2, sp.outer[1] - STRINGER_W / 2
    for c, za, zb in ((g1, z0 + r, z_land), (g2, top_z, z_land + r)):
        parts.append(sink.member(V.PIECE_STAIR, fr.p(0.0, c, za - drop), fr.p(end, c, zb - drop), STRINGER_W,
                                 STRINGER_D, finish=V.BRONZE, meta=m_str, flags=SOLID))
    # the guards: flight 1's to its last riser line; flight 2's on a tread onto the landing, where its nosing line
    # meets the landing's top; the landing's round its three open edges between them
    metas = (m_glass, m_rail)
    far = land_far - GUARD_W / 2
    leave = end + STAIR_TREAD
    parts += _flight_guard(sink, fr, 0.0, z0 + r, end, z_land, g1, metas)
    parts += _flight_guard(sink, fr, 0.0, top_z, leave, z_land, g2, metas)
    parts += _landing_guard(sink, fr, [(end, g1), (far, g1), (far, g2), (leave, g2)], z_land, metas)
    treads = sp.flight1 + sp.flight2 + [(fr.quad(end, land_far, *sp.outer), z_land)]
    return StairOut(sp.top_landing, sp.landing, parts, sp.footprint, treads, n, r)


def _along(fr: _Frame, q: F.Point2) -> float:
    return (q[0] - fr.o[0]) * fr.d[0] + (q[1] - fr.o[1]) * fr.d[1]
