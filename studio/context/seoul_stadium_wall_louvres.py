"""The outer wall's dark bronze louvres (brief 56 items 5, 15, 35, 39, 43 and 52), built by seoul_stadium_wall.emit
into its Record.

A louvre stands on every seoul_stadium_drum.FIN_STEP bearing from dims.RING_PHASE but a built pier's, a deep dark
bronze blade (the Palette's Fin, the house's facade fins) seoul_stadium_wall_dims.LOUVRE_T thick across it on
seoul_stadium_wall_dims.louvre_r(ctx) (the fins' band set back by LOUVRE_SETBACK), from the concourse roof's top (a
joint beam's top where any of the blade stands over that beam's span) to the ring beam's underside, and:
- under the arch beam it stops seoul_stadium_wall_lines.LINE_T under the beam's underside (the arch's show line hangs
  there) and stands again on its top (the arch's lowest underside and highest top over the blade's footprint);
- over a terrace's end screen's bays (item 39: the screens stay, in the glazing line the band crosses) it stops at
  the screen's floor;
- a piece shorter than seoul_stadium_wall_dims.PIER_MIN_RISE is not built: as for the piers (item 43), the arch reads
  as merged into the ring beam there.
Each piece carries a LOUVRE_EDGE show line on its inner edge face (item 52): seoul_stadium_wall_strips.edge_w across,
LINE_T proud, the piece's full height.

API
- build(ctx, rec, plan): the louvres' rows; rec.louvres lists their parts.
- spans(plan, deg) -> list[(z0, z1)]: a louvre's pieces on bearing deg (metres), before PIER_MIN_RISE.

Units: archive metres and degrees (seoul_stadium_wall.Plan).
"""
from __future__ import annotations

import math
from typing import Any

import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_wall as wall
import seoul_stadium_wall_beams as beams
import seoul_stadium_wall_dims as wdims
import seoul_stadium_wall_lines as lines
import seoul_stadium_wall_strips as strips

Span = tuple[float, float]


def _in_sweep(deg: float, lo: float, hi: float) -> bool:
    return (deg - lo) % wall.FULL_TURN <= (hi - lo) % wall.FULL_TURN


def spans(plan: wall.Plan, deg: float) -> list[Span]:
    half = plan.m(wdims.LOUVRE_T) / 2
    foot = [wall.at(deg, t, r) for t in (-half, half) for r in plan.louvre_r]
    reach = math.degrees(math.asin(half / plan.louvre_r[0]))   # the blade's half-width as a bearing, at its inner face
    z0 = dims.CONCOURSE_ROOF_TOP
    for j in plan.joints:
        if any(_in_sweep(d, j.deg0, j.deg1) for d in (deg - reach, deg + reach)):
            z0 = max(z0, j.z1)
    out: list[Span] = [(z0, plan.ring_z[0])]
    unders = [z for z in (plan.arch.at(q) for q in foot) if z is not None]
    if len(unders) > 0:
        top = max(z for z in (plan.arch_top(q) for q in foot) if z is not None)
        out = [(z0, min(plan.ring_z[0], min(unders) - plan.line_t)), (max(z0, top), plan.ring_z[0])]
    for sc in plan.screens:
        if _in_sweep(deg, drum.theta(sc.k0), drum.theta(sc.k1 + 1)):
            out = [(a, min(b, sc.z0)) for a, b in out]
    return [(a, b) for a, b in out if b > a]


def build(ctx: Any, rec: wall.Record, plan: wall.Plan) -> None:
    half = plan.m(wdims.LOUVRE_T) / 2
    edge = (-strips.edge_w(plan.ctx) / 2, strips.edge_w(plan.ctx) / 2)
    inner = (plan.louvre_r[0] - plan.line_t, plan.louvre_r[0])
    least = plan.m(wdims.PIER_MIN_RISE)
    for i in range(dims.RING_FACETS * drum.FINS_PER_BAY):
        deg = dims.RING_PHASE + i * drum.FIN_STEP
        if beams.is_pier_line(deg) and plan.pier_at(deg) is not None:
            continue
        model = rec.model(deg)
        st = rec.style(wall.BRONZE, wall.LOCKED, wall.HOUSE_ID % (wall.H_LOUVRE, i + 1), wall.C_LOUVRE, model)
        for z in spans(plan, deg):
            if z[1] - z[0] < least:
                continue
            part = wall.ray_box(ctx, rec, deg, (-half, half), plan.louvre_r, z, st, wall.C_LOUVRE)
            if part is not None:
                rec.louvres.append(part)
                rec.strips.add(lines.LOUVRE_EDGE, deg, (z[0] + z[1]) / 2, wall.ray_args(ctx, deg, edge, inner, z))
