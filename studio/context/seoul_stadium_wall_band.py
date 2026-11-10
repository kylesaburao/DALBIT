"""The outer wall's band and lit grooves (brief 56 items 50 and 51) as white show strips (seoul_stadium_wall_strips),
built by seoul_stadium_wall.emit after its piers, beams and louvres.

- BAND (item 51): over seoul_stadium_wall_strips.band_z (seoul_stadium_wall_lines.BAND_H under the concourse roof's
  top, where the base meets the louvred screen), LINE_T proud of the base's outer face (the glazing line's,
  seoul_stadium_drum.R_OUT):
  - one strip per facet piece, inside the bay lines' rays, running on unbroken past the openings (on the base's
    lintel); a piece shorter than LINE_T (a sliver between a joint and the arch) is left out, with a NOTE;
  - round every outer pier standing at grade (seoul_stadium_wall_grid.GRADE_KINDS): a strip LINE_T proud of each side
    face, from the band's outer face to the pier's outer face, and one LINE_T proud of the outer face covering the side
    strips' ends; the facet strips stop at the side strips' outer faces;
  - stopping at the towers' joints (their outside regions, seoul_stadium_joints.outside_region: each tower's ring
    carries its own band on from there) and, by the arrival, flush against the arch beam where it crosses the band's
    height (seoul_stadium_wall_beams.arch_beam_span): from the beam's spring to where the arch's show line under the
    underside comes down to the band's top (w1's ruling: the arch's own line carries the light across).
- BASE_GROOVE (item 50): one strip in each of the base's lit grooves (seoul_stadium_wall_base.lit_grooves).

API
- build(ctx, rec, plan): every BAND and BASE_GROOVE strip into rec.strips.
- arch_gap(plan, fr, k, top) -> (s0, s1) or None: the stretch of facet k (Frame(k, R_IN) places) where the arch beam or
  its line reaches below `top` (metres).

Units: archive metres and degrees (seoul_stadium_wall.Plan).
"""
from __future__ import annotations

import math
from typing import Any, Optional

import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_wall as wall
import seoul_stadium_wall_base as base
import seoul_stadium_wall_beams as beams
import seoul_stadium_wall_grid as grid
import seoul_stadium_wall_lines as lines

Interval = drum.Interval
SIN_H, COS_H = math.sin(drum.HALF_FACET), math.cos(drum.HALF_FACET)
LEVEL = (1.0, 0.0)               # a level strip's direction in a facet's elevation
SIDE_CCW, FRONT, SIDE_CW = 0, 1, 2   # a pier's band strips in clockwise order at its bearing


def _bearing(x: float, y: float) -> float:
    return math.degrees(math.atan2(y, x)) % wall.FULL_TURN


def arch_gap(plan: wall.Plan, fr: drum.Frame, k: int, top: float) -> Optional[Interval]:
    """The module docstring's arch_gap."""
    span = beams.arch_beam_span(plan, fr, k)
    line = plan.arch.line(k)
    if span is None or line is None:
        return None
    sa, sb, za, zb = line
    lo, hi = span
    under = [za + (zb - za) * (s - sa) / (sb - sa) - plan.line_t - top for s in (lo, hi)]
    if under[0] >= 0 and under[1] >= 0:
        return None
    # past a bay line the beam runs on into the next facet, so the gap runs open there
    ends = (lo if k == plan.arch.k0 else -math.inf, hi if k == plan.arch.k1 else math.inf)
    if (under[0] < 0) == (under[1] < 0):
        return ends
    cross = lo + (hi - lo) * under[0] / (under[0] - under[1])
    return (ends[0], cross) if under[0] < 0 else (cross, ends[1])


def _less(pieces: list[Interval], gap: Optional[Interval]) -> list[Interval]:
    if gap is None:
        return pieces
    out = []
    for a, b in pieces:
        out += [(a, min(b, gap[0])), (max(a, gap[1]), b)]
    return [(a, b) for a, b in out if b - a >= drum.MIN_PIECE]


def _facet(ctx: Any, rec: wall.Record, plan: wall.Plan, k: int, regions: list[drum.Region]) -> None:
    """Facet k's band strips."""
    fr = drum.Frame(k, drum.R_IN)
    rho = (drum.T_EFF, drum.T_EFF + plan.line_t)
    lo = max(fr.ray_s(r, drum.theta(k)) for r in rho)
    hi = min(fr.ray_s(r, drum.theta(k + 1)) for r in rho)
    z0, z1 = plan.band_z
    pieces = _less(drum.allowed(fr, rho[0], rho[1], lo, hi, regions), arch_gap(plan, fr, k, z1))
    for s0, s1 in [(a, b) for a, b in pieces if b - a < plan.line_t]:
        print("NOTE seoul_stadium_wall_band: facet %d's band piece %.4f to %.4f is shorter than a strip's depth, so it "
              "is not built" % (k, s0, s1))
    for s0, s1 in [(a, b) for a, b in pieces if b - a >= plan.line_t]:
        c = ((s0 + s1) / 2, (z0 + z1) / 2)
        rec.strips.add(lines.BAND, _bearing(*fr.at(c[0], rho[1])), c[1],
                       drum.plane_box(ctx, fr, c, LEVEL, s1 - s0, z1 - z0, rho[0], rho[1]))


def _wrap(ctx: Any, rec: wall.Record, plan: wall.Plan, p: grid.Pier) -> None:
    """The band's strips round a grade pier: its two sides and its front."""
    deg, half, lt = p.bearing, plan.w / 2, plan.line_t
    z = plan.band_z
    zc = (z[0] + z[1]) / 2
    r1 = plan.pier_r[1]
    face = drum.R_OUT * COS_H + lt               # the facet strips' outer face, an apothem
    r0 = (face - half * SIN_H) / COS_H           # where a side strip meets it, on its nearer face
    rec.strips.add(lines.BAND, deg, zc, wall.ray_args(ctx, deg, (half, half + lt), (r0, r1), z), SIDE_CCW)
    rec.strips.add(lines.BAND, deg, zc, wall.ray_args(ctx, deg, (-half - lt, half + lt), (r1, r1 + lt), z), FRONT)
    rec.strips.add(lines.BAND, deg, zc, wall.ray_args(ctx, deg, (-half - lt, -half), (r0, r1), z), SIDE_CW)


def build(ctx: Any, rec: wall.Record, plan: wall.Plan) -> None:
    grade = [p for p in plan.piers if p.kind in grid.GRADE_KINDS]
    regions = [drum.strip(p.bearing, plan.w / 2 + plan.line_t) for p in grade]
    regions += [drum.outside_region(s) for s in plan.spans if s[drum.SPAN_KIND] == drum.KIND_JOINT]
    for k in range(dims.RING_FACETS):
        _facet(ctx, rec, plan, k, regions)
    for p in grade:
        _wrap(ctx, rec, plan, p)
    for g in base.lit_grooves(ctx, plan.drum):
        fr = drum.Frame(g.k, drum.R_IN)
        c = ((g.s0 + g.s1) / 2, (g.z0 + g.z1) / 2)
        rec.strips.add(lines.BASE_GROOVE, g.bearing, c[1],
                       drum.plane_box(ctx, fr, c, LEVEL, g.s1 - g.s0, g.z1 - g.z0, g.rho0, g.rho1))
