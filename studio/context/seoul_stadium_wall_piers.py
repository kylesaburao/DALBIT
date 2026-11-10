"""The outer wall's piers (brief 56 items 4, 13, 19c, 34, 37, 43 and 44), built by seoul_stadium_wall.emit into its
Record: one per built bearing of seoul_stadium_wall_grid's table.

A pier, on its bearing's frame (t across, r out), PIER_W across and PIER_D deep:
- its bronze shoe: PIER_SHOE_MARGIN past every face (an arrival pier's only past its inner and outer faces, so it stays
  out of the arrival's clear width), seoul_stadium_drum.pier_shoe_top high, with NODE_BOLTS brass
  bolt caps (seoul_roof_dims.BOLT_CAP_D by BOLT_CAP_H) in the margin, half on its outer side and half on its inner;
  at grade on the street and the foot band (the drum stops the plinth and its strips round it), on the joint beam
  over a joint, and on the arch beam on the arch, where a bronze saddle fills between the sloping beam's top and the
  shoe's level underside;
- its shaft, from the shoe to the ring beam's underside (its part inside the glazing line stopping under the concourse
  roof and standing again on it, so the roof runs through): two halves either side of a core one
  seoul_roof_edges.JOINT_REVEAL wide and CORE_INSET inside the outer and inner faces, so the core shows as a reveal,
  a flute, down both (item 54):
  - below the concourse roof's top, part of the base: Charcoal concrete halves and core in one lift;
  - above it: oak halves round a bronze core, the oak in lifts of the grade pier's lift height (PIER_LIFTS at grade),
    a bronze band in each reveal between lifts, CORE_INSET inside the faces;
- its head: the halves and the core run on, inside and outside the ring beam (clear of its faces), to its top;
- the arrival's two piers (KIND_ARRIVAL) stand at the archive jambs' radius, outside the drum: the shaft rises to the
  ring beam's top, and an oak tie (halves round a core) spans from the ring beam's outer face to the pier's inner
  face over the ring beam's height.

A fork saddle (brief 56 item 67): where a fork stands over a bearing whose pier is not built (KIND_NONE) and the arch
beam's top stays under the ring beam's underside there (seoul_stadium_wall_beams.fork_saddles), a bronze saddle fills
from the beam's sloping top to the ring beam's underside over the ring beam's depth, the fork's bearing plate's length
(seoul_stadium_wall_dims.BASE_HALF_ALONG either side of the bearing) along it, so the plate bears on the arch beam.
Its Meta id is H_FORK_SADDLE with its pier's number, its component C_FORK_SADDLE.

API
- build(ctx, rec, plan): every pier's rows and every fork saddle's; rec.piers maps each built bearing to its kind and
  rec.saddles each fork saddle's bearing to its parts.

Units: archive metres and degrees (seoul_stadium_wall.Plan).
"""
from __future__ import annotations

import math
from typing import Any, Optional

import seoul_roof_dims as rdims
import seoul_rows as rows
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_geom as geom
import seoul_stadium_wall as wall
import seoul_stadium_wall_beams as beams
import seoul_stadium_wall_dims as wdims
import seoul_stadium_wall_grid as grid

Span = tuple[float, float]
SIN_H, COS_H = math.sin(drum.HALF_FACET), math.cos(drum.HALF_FACET)
CAP_SIDES = (-1.0, 1.0)   # the bolt caps' places across a shoe's margin, as quarters of the pier's width
CAP_QUARTER = 4.0


def _halves(plan: wall.Plan) -> tuple[Span, Span]:
    g = plan.reveal
    return (-plan.w / 2, -g / 2), (g / 2, plan.w / 2)


def _clad(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, r: Span, z: Span, sid: str, model: int,
          core_r: Span) -> None:
    """Oak halves over r and the bronze core between them over core_r, z0..z1."""
    oak = rec.style(wall.OAK, wall.LOCKED, sid, wall.C_PIER, model)
    for t in _halves(plan):
        wall.ray_box(ctx, rec, deg, t, r, z, oak, wall.C_PIER)
    core = rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_PIER_CORE, model)
    wall.ray_box(ctx, rec, deg, (-plan.reveal / 2, plan.reveal / 2), core_r, z, core, wall.C_PIER_CORE)


def _box(ctx: Any, rec: wall.Record, deg: float, t: Span, r: Span, z: Span, st: Any, component: str) -> None:
    """A shaft box, its part inside the glazing's inner face (drum.R_IN) left out over the concourse roof's depth
    (dims.CONCOURSE_CLEAR to CONCOURSE_ROOF_TOP), so the roof runs through the pier and the pier stands round it."""
    lo, hi = dims.CONCOURSE_CLEAR, dims.CONCOURSE_ROOF_TOP
    if r[0] >= drum.R_IN or z[1] <= lo or z[0] >= hi:
        wall.ray_box(ctx, rec, deg, t, r, z, st, component)
        return
    for zz in ((z[0], min(z[1], lo)), (max(z[0], hi), z[1])):
        if zz[1] - zz[0] > wall.EPS:
            wall.ray_box(ctx, rec, deg, t, r, zz, st, component)
    if r[1] > drum.R_IN:
        wall.ray_box(ctx, rec, deg, t, (drum.R_IN, r[1]), (max(z[0], lo), min(z[1], hi)), st, component)


def _base_shaft(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, r: Span, z: Span, sid: str,
                model: int) -> None:
    """The shaft's Charcoal part over z (item 54): its halves and its core in one lift."""
    c = plan.inset
    st = rec.style(wall.CHARCOAL, wall.LOCKED, sid, wall.C_PIER_BASE, model)
    for t in _halves(plan):
        _box(ctx, rec, deg, t, r, z, st, wall.C_PIER_BASE)
    core = rec.style(wall.CHARCOAL, wall.LOCKED, sid, wall.C_PIER_BASE_CORE, model)
    _box(ctx, rec, deg, (-plan.reveal / 2, plan.reveal / 2), (r[0] + c, r[1] - c), z, core, wall.C_PIER_BASE_CORE)


def _shaft(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, r: Span, z: Span, sid: str, model: int) -> None:
    """The shaft over z: Charcoal below the concourse roof's top, oak above it in lifts, a bronze band in each reveal
    between them, the bronze core the oak's full height."""
    split = dims.CONCOURSE_ROOF_TOP
    if z[0] < split:
        _base_shaft(ctx, rec, plan, deg, r, (z[0], min(z[1], split)), sid, model)
        z = (split, z[1])
    if z[1] - z[0] < drum.MIN_PIECE:
        return
    g, c = plan.reveal, plan.inset
    lifts = max(1, round((z[1] - z[0]) / plan.lift_h))
    lift = (z[1] - z[0] - (lifts - 1) * g) / lifts
    oak = rec.style(wall.OAK, wall.LOCKED, sid, wall.C_PIER, model)
    band = rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_PIER_BAND, model)
    halves = _halves(plan)
    for i in range(lifts):
        za = z[0] + i * (lift + g)
        for t in halves:
            _box(ctx, rec, deg, t, r, (za, za + lift), oak, wall.C_PIER)
        if i < lifts - 1:
            for t0, t1 in halves:
                t = (t0 + c, t1) if t0 < 0 else (t0, t1 - c)
                _box(ctx, rec, deg, t, (r[0] + c, r[1] - c), (za + lift, za + lift + g), band, wall.C_PIER_BAND)
    core = rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_PIER_CORE, model)
    _box(ctx, rec, deg, (-g / 2, g / 2), (r[0] + c, r[1] - c), z, core, wall.C_PIER_CORE)


def beam_faces(plan: wall.Plan) -> Span:
    """The ring beam's inner and outer faces' reach on a pier's frame (radii along its bearing): within PIER_W / 2 of
    the bearing, both facets' faces stay outside the first and inside the second."""
    a0, a1 = plan.ring_a
    half = plan.w / 2
    return (a0 - half * SIN_H) / COS_H, (a1 + half * SIN_H) / COS_H


def _head(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, sid: str, model: int) -> None:
    """The pier's head either side of the ring beam, to its top."""
    r0, r1 = plan.pier_r
    inner, outer = beam_faces(plan)
    c = plan.inset
    _clad(ctx, rec, plan, deg, (r0, inner), plan.ring_z, sid, model, (r0 + c, inner))
    _clad(ctx, rec, plan, deg, (outer, r1), plan.ring_z, sid, model, (outer, r1 - c))


def _tie(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, sid: str, model: int) -> None:
    """The arrival pier's tie from the ring beam's outer face to the pier's inner face."""
    outer = beam_faces(plan)[1]
    r = (outer, plan.arrival_r[0])
    oak = rec.style(wall.OAK, wall.LOCKED, sid, wall.C_TIE, model)
    for t in _halves(plan):
        wall.ray_box(ctx, rec, deg, t, r, plan.ring_z, oak, wall.C_TIE)
    core = rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_PIER_CORE, model)
    c = plan.inset
    wall.ray_box(ctx, rec, deg, (-plan.reveal / 2, plan.reveal / 2), r, (plan.ring_z[0] + c, plan.ring_z[1] - c),
                 core, wall.C_PIER_CORE)


def _shoe(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, r: Span, z0: float, across: float, sid: str,
          model: int) -> None:
    """The shoe: the margin past the pier's inner and outer faces, `across` past its sides."""
    m = plan.margin
    half = plan.w / 2 + across
    st = rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_SHOE, model)
    wall.ray_box(ctx, rec, deg, (-half, half), (r[0] - m, r[1] + m), (z0, z0 + plan.shoe_h), st, wall.C_SHOE)
    brass = rec.style(wall.BRASS, wall.TRIM, sid, wall.C_BOLT, model)
    top = ctx.z(z0 + plan.shoe_h)
    for rc in (r[0] - m / 2, r[1] + m / 2):
        for side in CAP_SIDES:
            x, y = ctx.xy(*wall.at(deg, side * plan.w / CAP_QUARTER, rc))
            i = rec.w.member(x, y, top, x, y, top + rdims.BOLT_CAP_H, rdims.BOLT_CAP_D, rdims.BOLT_CAP_D,
                             shape=rows.SHAPE_CYL, finish=brass.finish, meta=brass.meta, flags=brass.flags,
                             model=model)
            rec.add(model, [i])
            rec.kinds[i] = wall.C_BOLT


def _arch_tops(plan: wall.Plan, k: int, s: Span) -> Optional[list[float]]:
    """The arch beam's top at facet k's places s (metres), or None off the arch."""
    line = plan.arch.line(k)
    if line is None:
        return None
    sa, sb, za, zb = line
    return [min(za + (zb - za) * (x - sa) / (sb - sa) + plan.arch_h, plan.ring_z[0]) for x in s]


def _saddle_spans(plan: wall.Plan, deg: float, half: float) -> list[tuple[int, Span]]:
    """Each facet's stretch (Frame(k, R_IN) places) under a saddle `half` either side of bearing deg: from the bay
    line to the saddle's side, its farthest over the beam's depth."""
    out = []
    for n, (k, pts) in enumerate(beams.saddle_corners(plan, deg, half)):
        fr = drum.Frame(k % dims.RING_FACETS, drum.R_IN)
        places = [(p[0] - fr.o[0]) * fr.t[0] + (p[1] - fr.o[1]) * fr.t[1] for p in pts]
        out.append((k, (min(places), fr.length) if n == 0 else (0.0, max(places))))
    return out


def _saddle(ctx: Any, rec: wall.Record, plan: wall.Plan, deg: float, half: float, ceiling: Optional[float],
            st: drum.Style) -> float:
    """A bronze saddle `half` either side of bearing deg over the ring beam's depth, between the sloping arch beam's
    top and a level top: `ceiling`, or the beam's highest top under it when None. Returns that top."""
    sides = [(k, s, _arch_tops(plan, k, s)) for k, s in _saddle_spans(plan, deg, half)]
    zb = max(z for _, _, tops in sides if tops is not None for z in tops) if ceiling is None else ceiling
    base = drum.R_IN * COS_H
    component = wall.C_SADDLE if ceiling is None else wall.C_FORK_SADDLE
    for k, s, tops in sides:
        if tops is None or zb - min(tops) < drum.MIN_PIECE:
            continue
        poly = [(s[0], tops[0]), (s[1], tops[1]), (s[1], zb), (s[0], zb)]
        poly = [p for i, p in enumerate(poly) if math.dist(p, poly[i - 1]) > wall.EPS]
        before = len(rec.parts)
        pieces = [p for t in geom.strip_fill(poly) for p in geom.trapezoid_pieces(t)]
        drum.plane_pieces(ctx, rec, drum.Frame(k % dims.RING_FACETS, drum.R_IN), pieces, plan.ring_a[0] - base,
                          plan.ring_a[1] - base, st)
        wall.note(rec, before, component)
    return zb


def _fork_saddle(ctx: Any, rec: wall.Record, plan: wall.Plan, p: grid.Pier, number: int) -> None:
    """The bronze fork saddle under a fork's bearing plate where no pier stands (beams.fork_saddles): between the arch
    beam's top and the ring beam's underside, the plate's length (BASE_HALF_ALONG either side) along the bearing."""
    model = rec.model(p.bearing)
    st = rec.style(wall.BRONZE, wall.LOCKED, wall.HOUSE_ID % (wall.H_FORK_SADDLE, number), wall.C_FORK_SADDLE, model)
    before = len(rec.parts)
    _saddle(ctx, rec, plan, p.bearing, plan.m(wdims.BASE_HALF_ALONG), plan.ring_z[0], st)
    rec.saddles[p.bearing] = rec.parts[before:]


def _pier(ctx: Any, rec: wall.Record, plan: wall.Plan, p: grid.Pier, number: int) -> None:
    deg = p.bearing
    sid = wall.HOUSE_ID % (wall.H_PIER, number)
    model = rec.model(deg)
    arrival = p.kind == grid.KIND_ARRIVAL
    r = plan.arrival_r if arrival else plan.pier_r
    foot = plan.m(p.foot)
    if p.kind == grid.KIND_ARCH:
        foot = _saddle(ctx, rec, plan, deg, plan.w / 2 + plan.margin, None,
                       rec.style(wall.BRONZE, wall.LOCKED, sid, wall.C_SADDLE, model))
    _shoe(ctx, rec, plan, deg, r, foot, 0.0 if arrival else plan.margin, sid, model)
    top = plan.ring_z[1] if arrival else plan.ring_z[0]
    _shaft(ctx, rec, plan, deg, r, (foot + plan.shoe_h, top), sid, model)
    if arrival:
        _tie(ctx, rec, plan, deg, sid, model)
    else:
        _head(ctx, rec, plan, deg, sid, model)
    rec.piers[deg] = p.kind


def build(ctx: Any, rec: wall.Record, plan: wall.Plan) -> None:
    saddles = beams.fork_saddles(ctx, plan)
    for n, p in enumerate(plan.table, start=1):
        if p.kind in grid.BUILT_KINDS:
            _pier(ctx, rec, plan, p, n)
        elif any(abs(wall.stadium.wrap(p.bearing - b)) < grid.ANGLE_EPS for b in saddles):
            _fork_saddle(ctx, rec, plan, p, n)
