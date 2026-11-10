"""The stadium drum's base (brief 56 items 36, 49 and 50): the fluted Charcoal concrete wall from the street to the
concourse roof's top in the glazing line, between the outer piers, built by seoul_stadium_drum.emit into the drum's
Record (Drum01..DrumNN) on its Plan. The test: python3 studio/context/tests/seoul_stadium_wall_base_test.py

Per facet k of the dims.RING_FACETS-gon, on Frame(k, R_IN) across the glazing's depth (rho 0 to T_EFF), in three
courses, all Charcoal (the Palette's charcoal concrete, item 49):
- the kick, from dims.SLAB_TOP to the piers' shoes' top (seoul_stadium_drum.pier_shoe_top), the glazing's full depth;
- the fluted panel, from the shoes' top to dims.CONCOURSE_CLEAR (item 50): a back slab FLUTE_D short of the outer face
  and ribs standing on it to the outer face, one centred on each louvre bearing (seoul_stadium_drum.FIN_STEP from
  dims.RING_PHASE, so the ribs carry the louvres' rhythm down), with a groove FLUTE_W wide between each pair, centred
  half a FIN_STEP off the louvre bearings: FLUTES_PER_BAY grooves a bay;
- the lintel, from CONCOURSE_CLEAR to CONCOURSE_ROOF_TOP, the full depth, running over the openings.
The kick and the panel stop at each opening's span; every course stops at the outer piers standing at grade (the kick
at their shoes, the rest at their faces), and on every other bay line at a station, where the concrete stops
seoul_roof_edges.JOINT_REVEAL / 2 either side and a Charcoal core stands in the reveal, recessed from both faces. Under
the arch every course and core stops seoul_stadium_wall_lines.LINE_T under the arch's underside, where the arch's broad
show line hangs over the base's depth. A bay keeps its archive arc's id (seoul_stadium_drum.Plan.bay_id).

Lit grooves (item 50): of each facet's FLUTES_PER_BAY grooves, the LIT_GROOVES hold a BASE_GROOVE show line wherever the
whole groove stands in the panel; seoul_stadium_wall_band writes the strips from lit_grooves().

API
- build(ctx, rec, plan): every course and core of the base on the drum's Record and Plan; facets whose base no opening
  cuts go in rec.full.
- lit_grooves(ctx, plan) -> list[Groove]: every lit groove's strip on Frame(k, R_IN): its facet, its centre bearing,
  its place along the facet (s0, s1), its depth (rho0, rho1: LINE_T proud of the groove's back) and its z (the panel's,
  under the arch's hole), seoul_stadium_wall_lines.LINE_W across.
- FLUTES_PER_BAY, LIT_GROOVES; flute_w(ctx) and flute_d() (metres).

Units: archive metres and degrees, as seoul_stadium_drum's; stud values through ctx.studs.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional

import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_geom as geom
import seoul_stadium_wall_lines as lines

Point = drum.Point
Interval = drum.Interval

CHARCOAL = drum.CHARCOAL       # item 49: the Palette's charcoal concrete
LOCKED = rows.FLAG_STRUCTURAL
FLUTES_PER_BAY = drum.FINS_PER_BAY   # item 50: a groove between each pair of the ribs under the louvre bearings
LIT_GROOVES = (1, 2)           # item 50, "some grooves": the two middle grooves of each bay, so the lit lines pair up
#                                either side of every bay's middle and every pier and station stands between dark ones
FLUTE_DEPTH_SHARE = 0.5        # item 50's deep flutes: the grooves go half the glazing line's depth, the back slab the
#                                other half
KEEP_SPANS, KEEP_SHOES, KEEP_PIERS, KEEP_STATIONS = "glazing_keep", "shoe_keep", "grade_keep", "station_keep"


class Course(NamedTuple):
    """One of the base's courses: its z band, the regions it stops at (drum Plan's names) and whether it is fluted."""
    z0: float
    z1: float
    keeps: tuple[str, ...]
    fluted: bool


class Groove(NamedTuple):
    """A lit groove's strip on Frame(k, R_IN) (metres)."""
    k: int
    bearing: float
    s0: float
    s1: float
    rho0: float
    rho1: float
    z0: float
    z1: float


def flute_w(ctx: Any) -> float:
    """A groove's width (metres): the line's width and half a joint reveal clear of the groove's sides each side."""
    return (lines.LINE_W + redges.JOINT_REVEAL) / ctx.studs(1.0)


def flute_d() -> float:
    """A groove's depth (metres)."""
    return drum.T_EFF * FLUTE_DEPTH_SHARE


def _courses(plan: drum.Plan) -> list[Course]:
    """The kick (to the shoes' top), the fluted panel (to the concourse's clear height) and the lintel over the
    openings."""
    return [Course(dims.SLAB_TOP, plan.shoe_top, (KEEP_SPANS, KEEP_SHOES, KEEP_STATIONS), False),
            Course(plan.shoe_top, dims.CONCOURSE_CLEAR, (KEEP_SPANS, KEEP_PIERS, KEEP_STATIONS), True),
            Course(dims.CONCOURSE_CLEAR, dims.CONCOURSE_ROOF_TOP, (KEEP_PIERS, KEEP_STATIONS), False)]


def _line_t(ctx: Any) -> float:
    """The show lines' depth proud of their faces (metres): a lit groove's line on the groove's back, and the arch's
    line under its underside, so the base stops this far under it."""
    return lines.LINE_T / ctx.studs(1.0)


def _arch_hole(fr: drum.Frame, line: tuple[float, float, float, float], drop: float) -> list[Point]:
    """The arch's region in facet fr's elevation, from `drop` under its underside up past the wall's top, run a chord
    past each end."""
    sa, sb, za, zb = line
    k = (zb - za) / (sb - sa)
    s0, s1 = -fr.length, 2 * fr.length
    z0, z1 = za + k * (s0 - sa) - drop, za + k * (s1 - sa) - drop
    return [(s0, z0), (s1, z1), (s1, z1 + dims.DRUM_TOP), (s0, z0 + dims.DRUM_TOP)]


def _hole_z(line: Optional[tuple[float, float, float, float]], s: float, drop: float) -> float:
    """The hole's underside at place s (math.inf off the arch)."""
    if line is None:
        return math.inf
    sa, sb, za, zb = line
    return za + (zb - za) * (s - sa) / (sb - sa) - drop


def _groove_places(ctx: Any, fr: drum.Frame, k: int) -> list[tuple[float, float]]:
    """Each groove's centre bearing and its place along facet k's outer face."""
    out = []
    for j in range(FLUTES_PER_BAY):
        bearing = drum.theta(k) + (j + 0.5) * drum.FIN_STEP
        out.append((bearing, fr.ray_s(drum.T_EFF, bearing)))
    return out


def _ribs(ctx: Any, fr: drum.Frame, k: int) -> list[Interval]:
    """The ribs' spans along facet k, from its start to its end, between the grooves."""
    half = flute_w(ctx) / 2
    edges = [0.0]
    for _, s in _groove_places(ctx, fr, k):
        edges += [s - half, s + half]
    edges.append(fr.length)
    return [(edges[i], edges[i + 1]) for i in range(0, len(edges), 2)]


def _bay(ctx: Any, rec: drum.Record, plan: drum.Plan, k: int) -> None:
    """Facet k's base: each course between the regions it stops at, less the arch's hole."""
    fr = drum.Frame(k, drum.R_IN)
    if drum.allowed(fr, 0.0, drum.T_EFF, 0.0, fr.length, plan.glazing_keep) == [(0.0, fr.length)]:
        rec.full.add(k)
    line = plan.arch.line(k)
    holes = [] if line is None else [_arch_hole(fr, line, _line_t(ctx))]
    model = rec.model(drum.MODEL_DRUM, drum.theta(k) + drum.FACET_DEG / 2)
    st = rec.style(CHARCOAL, LOCKED, plan.bay_id(k), drum.C_BASE, model)
    back = (0.0, drum.T_EFF - flute_d())
    rib = (back[1], drum.T_EFF)
    for course in _courses(plan):
        regions = [r for name in course.keeps for r in getattr(plan, name)]
        layers = [(back, [(0.0, fr.length)]), (rib, _ribs(ctx, fr, k))] if course.fluted else [
            (drum.FULL_RHO, [(0.0, fr.length)])]
        for rho, spans in layers:
            for lo, hi in spans:
                for s0, s1 in drum.allowed(fr, rho[0], rho[1], lo, hi, regions):
                    drum.layer(ctx, rec, fr, s0, s1, course.z0, course.z1, holes, rho, st)


def _core(ctx: Any, rec: drum.Record, plan: drum.Plan, j: int) -> None:
    """The Charcoal core in station j's reveal, per course where the base stands both sides, under the arch's hole."""
    deg = drum.theta(j)
    k = j % dims.RING_FACETS
    model = rec.model(drum.MODEL_DRUM, deg + drum.FACET_DEG / 2)
    st = rec.style(CHARCOAL, LOCKED, drum.HOUSE_ID % (drum.H_BASE_CORE, k + 1), drum.C_BASE_CORE, model)
    inset = min(plan.core_inset, drum.T_EFF / 2 - drum.MIN_PIECE)
    r0, r1 = drum.R_IN + inset, drum.R_OUT - inset
    foot = geom.rect(*drum.polar((r0 + r1) / 2, deg), r1 - r0, plan.reveal, deg)
    under = [plan.arch.at(p) for p in foot]
    arch_low = min([z for z in under if z is not None], default=math.inf) - _line_t(ctx)
    for course in _courses(plan):
        if KEEP_SPANS in course.keeps and any(drum.overlap(foot, region) > drum.AREA_EPS
                                              for region in plan.glazing_keep):
            continue
        z1 = min(course.z1, arch_low)
        if z1 - course.z0 >= drum.MIN_PIECE:
            drum.radial_box(ctx, rec, deg, r0, r1, plan.reveal, course.z0, z1, st)


def build(ctx: Any, rec: drum.Record, plan: drum.Plan) -> None:
    for k in range(dims.RING_FACETS):
        _bay(ctx, rec, plan, k)
    for j in plan.stations:
        _core(ctx, rec, plan, j)


def lit_grooves(ctx: Any, plan: drum.Plan) -> list[Groove]:
    """The module docstring's lit_grooves, in facet order."""
    panel = next(c for c in _courses(plan) if c.fluted)
    regions = [r for name in panel.keeps for r in getattr(plan, name)]
    half, lw = flute_w(ctx) / 2, lines.LINE_W / ctx.studs(1.0)
    back = drum.T_EFF - flute_d()
    rho = (back, back + _line_t(ctx))
    out = []
    for k in range(dims.RING_FACETS):
        fr = drum.Frame(k, drum.R_IN)
        line = plan.arch.line(k)
        places = _groove_places(ctx, fr, k)
        for j in LIT_GROOVES:
            bearing, s = places[j]
            room = drum.allowed(fr, back, drum.T_EFF, s - half, s + half, regions)
            if room != [(s - half, s + half)]:
                continue
            s0, s1 = s - lw / 2, s + lw / 2
            z1 = min(panel.z1, _hole_z(line, s0, _line_t(ctx)), _hole_z(line, s1, _line_t(ctx)))
            if z1 - panel.z0 >= drum.MIN_PIECE:
                out.append(Groove(k, bearing, s0, s1, rho[0], rho[1], panel.z0, z1))
    return out
