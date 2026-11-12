#!/usr/bin/env python3
"""The towers against the stadium (brief 60, "NEEDLE through the stadium roof": no tower part enters the stadium's
roof, bowl or rig volume): the blocking check towers.clear-stadium-envelope, run from seoul_towers.checks. Pure
Python 3 on the Towers rows, a seoul_towers_stadium.Stadium and the rig's rings, envelopes and fixtures, but for
lines(ctx, tables, towers), which reads them from their owners.

The check, one line per part (CHECK_NAME heads each; a FAIL blocks):
- volume: no Towers row reaches more than SET (Kit.Detail.COPLANAR_SET) into the stadium's volume
  (seoul_towers_stadium.depth_in: the drum from the street to the roof's top skin, the roof from its underside to its
  top skin), measured at the row's corners, at seoul_roof_dims.TOWER_SAMPLES points along each edge and at each face's
  centre (samples);
- rings: every Towers row at least seoul_roof_dims.RING_CLEAR from every ring of the rig (Production's Rig.Rings, each
  facet of its polygon a prism: ring_solids), by the exact convex distance (seoul_roof_checks_solids.convex_distance);
- rig: every Towers row at least the rig's clearance from every rig envelope (seoul_production.rig_envelopes) standing
  in the stadium (its plan centre inside the drum's outer line or the roof's plan, as the roof measures its rig; its
  part from the street up) that the roof keeps clear of (seoul_roof_fit.rig_need: FIXTURE_CLEAR, BEAM_GAP for an
  exposed member), but the radial trusses (the roof's spines replace them) and seoul_roof_dims.DROPPED_RIG, and at
  least FIXTURE_CLEAR from every show fixture
  (Production's Fixtures, each its bounding sphere, as seoul_roof_fit measures it). Two exemptions, the Towers
  section's own (seoul_towers_venue_checks): a tower's raft rows meet the footings and columns it hosts (RAFT_HOSTS),
  and a housed member (its HOUSED ranges) is measured against its own tower's rows only outside those ranges; a beam
  framing into a housed column (framed_columns) is measured against that column's housing (its tower's rows within the
  clearance of the column) not at all.
The drum passage (DRUM_PASSAGE_ROLES: the lobby's joint roof and glazing, seoul_towers_layout.ROLE's neck and
neck_glass, by their house id's role) is the passage that joins a tower to the drum and stays on the drum side (brief 64
item 21: the landing pieces, "the passage and joint block", stay on the drum side): it is left out of the volume line
only, while its row stands wholly under the drum's top (Stadium.drum_top), and measured in the rings and rig lines as
any row.
Exempt everywhere, by name: the roof seat's classes (ROOF_SEAT_CLASSES): the bearer (seoul_towers_roof_brace's
BEARER_ROLE and BEARER_BEAM_ROLE), the shoes (seoul_towers_roof_seat.SHOE_ROLE) and the collar's eaves and edges
(seoul_towerkit_collar's COMPONENT_EAVE and COMPONENT_EDGE), each only while its row stands wholly in the roof seat's
band (seat_band: from the street up to the roof's highest seat deck line, seoul_roof_geom.Seat.deck_z), so an exempt
class above it is measured as any row.
The lines pass through roof_accepted (tests/roof_accepted.py, SUITE_TOWERS) where they report: a FAIL whose whole
message equals one of its entries (the user's "Ship now, all warn", brief 60) passes as "ACCEPTED <msg>"; a line with
any other figure stays a FAIL.

API
    CHECK_NAME; ROOF_SEAT_ROLES, ROOF_SEAT_COMPONENTS (ROOF_SEAT_CLASSES' two halves): a row is of a roof seat class
        when its house id's role (its second-last part) is in the first or its Meta component in the second.
    Rig(rings, envelopes, fixtures): the rig as the check reads it: rings ([Solid], one per facet), envelopes
        ([(Solid, need, exempt)]: exempt(i) -> bool for a Parts index whose row is left out against it) and fixtures
        ([(centre, reach)]).
    DRUM_PASSAGE_ROLES: the drum passage's house roles; drum_passage(source) -> bool: a row of the drum passage.
    seat_class(source, component) -> bool; samples(points) -> [point]; ring_solids(ring, phase) -> [Solid];
    in_stadium(st, p) -> bool: plan point p inside the drum's outer line or the roof's plan (a rig envelope measured).
    check(view, st, rig, band, tol) -> [(passed, message)]: the three lines on a seoul_towers_layout.View of the
        Towers rows; band the seat band's top; tol SET.
    judged(results) -> [(passed, message)]: results with roof_accepted's SUITE_TOWERS entries applied (verdict).
    lines(ctx, tables, towers) -> [(passed, message)]: check on the owners' values, judged.

The suite: python3 studio/context/tests/seoul_towers_stadium_checks_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, Callable, NamedTuple, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
TESTS_DIR = "tests"   # roof_accepted's folder, appended so no module here is shadowed
sys.path.append(str(HERE / TESTS_DIR))
import seoul_roof_checks_solids as SOL  # noqa: E402
import seoul_roof_dims as RD  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_collar as KCO  # noqa: E402
import seoul_towers_roof_brace as BRACE  # noqa: E402
import seoul_towers_roof_seat as SEAT  # noqa: E402
import seoul_towers_stadium as STAD  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

CHECK_NAME = "towers.clear-stadium-envelope"
ROOF_SEAT_ROLES = (BRACE.BEARER_ROLE, SEAT.SHOE_ROLE)
ROOF_SEAT_COMPONENTS = (BRACE.BEARER_ROLE, BRACE.BEARER_BEAM_ROLE, SEAT.SHOE_ROLE, KCO.COMPONENT_EAVE,
                        KCO.COMPONENT_EDGE)
ROOF_SEAT_CLASSES = (ROOF_SEAT_ROLES, ROOF_SEAT_COMPONENTS)
# the lobby's joint roof and glazing: the drum passage, which stays on the drum side (brief 64 item 21)
DRUM_PASSAGE_ROLES = (LY.ROLE["neck"], LY.ROLE["neck_glass"])
ID_SEP = "."             # a house id's separator: house.skyscrapers.<role>.<nnn>
LIST_MAX = 8             # offenders a line names at most
NO_META = "(no meta)"    # a row without a Meta row, as a line names it
OWNER = "Towers"         # the rows' owner, as seoul_roof_checks_solids names a Solid's
RIG_OWNER = "Production"


class Rig(NamedTuple):
    rings: list[SOL.Solid]
    envelopes: list[tuple[SOL.Solid, float, Callable[[int], bool]]]
    fixtures: list[tuple[tuple[float, float, float], float]]


def seat_class(source: str, component: str) -> bool:
    parts = source.split(ID_SEP)
    return (len(parts) > 1 and parts[-2] in ROOF_SEAT_ROLES) or component in ROOF_SEAT_COMPONENTS


def drum_passage(source: str) -> bool:
    parts = source.split(ID_SEP)
    return len(parts) > 1 and parts[-2] in DRUM_PASSAGE_ROLES


def _faces(points: Sequence[Sequence[float]]) -> list[list[Sequence[float]]]:
    return [[points[i] for i in idx] for idx in SOL.sc.faces(points)]


def samples(points: Sequence[Sequence[float]]) -> list[tuple[float, float, float]]:
    """A convex solid's corners, TOWER_SAMPLES points along each edge (its ends among them) and each face's centre."""
    out = [tuple(p) for p in points]
    n = RD.TOWER_SAMPLES
    for face in _faces(points):
        k = len(face)
        out.append(tuple(sum(p[j] for p in face) / k for j in range(3)))
        for a, b in zip(face, face[1:] + face[:1]):
            out += [tuple(a[j] + (b[j] - a[j]) * t / (n - 1) for j in range(3)) for t in range(1, n - 1)]
    return out


def ring_solids(ring: dict[str, Any], phase: float) -> list[SOL.Solid]:
    """A rig ring's facets: its polygon of Segments sides (a corner at phase degrees about its centre), each facet the
    prism between its inner and outer lines (InnerR and OuterR as the facet's middle radii) from ZMin to ZMax."""
    (cx, cy), n = ring["Centre"], ring["Segments"]
    seg = 2 * math.pi / n
    out = []
    for k in range(n):
        pts = []
        for r in (ring["InnerR"], ring["OuterR"]):
            vertex = r / math.cos(seg / 2)
            for a in (math.radians(phase) + k * seg, math.radians(phase) + (k + 1) * seg):
                for z in (ring["ZMin"], ring["ZMax"]):
                    pts.append((cx + vertex * math.cos(a), cy + vertex * math.sin(a), z))
        out.append(SOL.Solid(SR.SHAPE_BOX, RIG_OWNER, k, tuple(pts), SOL._box3(pts)))
    return out


def _source(view: Any, i: int) -> tuple[str, str]:
    m = view.col(i, "meta")
    if m == 0:
        return NO_META, ""
    meta = view.metas[m - 1]
    comp = SR.FIELDS[SR.KEY_META].index("component")
    return meta[0], meta[comp]


def _ids(view: Any, found: Sequence[tuple[int, float]]) -> list[str]:
    worst = sorted(found, key=lambda f: f[1])
    return ["%s %.3f" % (_source(view, i)[0], v) for i, v in worst[:LIST_MAX]]


def _sphere_gap(s: SOL.Solid, centre: Sequence[float], reach: float, tol: float) -> float:
    """The least distance from a convex solid to a sphere (0 when they meet): a tol cube at the centre stands in for
    the point."""
    h = tol / 2
    pts = tuple((centre[0] + a * h, centre[1] + b * h, centre[2] + c * h) for a in (-1, 1) for b in (-1, 1)
                for c in (-1, 1))
    return max(0.0, SOL.convex_distance(s, SOL.Solid(SR.SHAPE_BOX, RIG_OWNER, 0, pts, SOL._box3(pts))) - h - reach)


def check(view: Any, st: STAD.Stadium, rig: Rig, band: float, tol: float) -> list[tuple[bool, str]]:
    """The module docstring's three lines."""
    x0, y0, x1, y1 = st.box
    pad = max([RD.RING_CLEAR, RD.FIXTURE_CLEAR] + [need for _, need, _ in rig.envelopes])
    inside: list[tuple[int, float]] = []
    rings: list[tuple[int, float]] = []
    near: list[tuple[int, float]] = []
    exempt = passage = 0
    for i in range(1, len(view.parts) + 1):
        lo = view.aabb(i)
        if lo[3] < x0 - pad or lo[0] > x1 + pad or lo[4] < y0 - pad or lo[1] > y1 + pad or lo[2] > st.ztop + pad:
            continue
        if lo[5] <= band and seat_class(*_source(view, i)):
            exempt += 1
            continue
        s = SOL.solid_of(view.parts[i - 1], OWNER, i)
        if lo[5] <= st.drum_top and drum_passage(_source(view, i)[0]):
            passage += 1   # stays on the drum side (brief 64 item 21): the volume line leaves it out
        else:
            depth = max(STAD.depth_in(st, p) for p in samples(s.points))
            if depth > tol:
                inside.append((i, -depth))
        gaps = [SOL.convex_distance(s, r) for r in rig.rings if SOL.box_gap(s.box, r.box) < RD.RING_CLEAR]
        if gaps and min(gaps) < RD.RING_CLEAR:
            rings.append((i, min(gaps)))
        short = [SOL.convex_distance(s, e) - need for e, need, skip in rig.envelopes
                 if SOL.box_gap(s.box, e.box) < need and not skip(i)]
        short += [_sphere_gap(s, c, r, tol) - RD.FIXTURE_CLEAR for c, r in rig.fixtures
                  if SOL.box_gap(s.box, (c[0] - r, c[1] - r, c[2] - r, c[0] + r, c[1] + r, c[2] + r))
                  < RD.FIXTURE_CLEAR]
        if short and min(short) < 0.0:
            near.append((i, min(short)))
    head = "%s: " % CHECK_NAME
    return [(len(inside) == 0, head + "no Towers row more than SET %g into the stadium (the drum to the roof's "
                                      "top skin, the roof's slab); %d reach in %s; %d roof seat rows exempt (in "
                                      "its band to z %.3f); %d drum passage rows left out (under the drum's top z "
                                      "%.3f: brief 64 item 21)" % (tol, len(inside), _ids(view, inside), exempt, band,
                                                                    passage, st.drum_top)),
            (len(rings) == 0, head + "every Towers row at least RING_CLEAR %g from the rig's %d ring facets; %d nearer "
                                     "%s" % (RD.RING_CLEAR, len(rig.rings), len(rings), _ids(view, rings))),
            (len(near) == 0, head + "every Towers row clear of the rig's %d envelopes (FIXTURE_CLEAR %g, BEAM_GAP %g "
                                    "for an exposed member; raft hosts and housed members' own tower apart) and %d "
                                    "fixtures (FIXTURE_CLEAR); %d short, by %s" % (
                                        len(rig.envelopes), RD.FIXTURE_CLEAR, RD.BEAM_GAP, len(rig.fixtures),
                                        len(near), _ids(view, near)))]


# ------------------------------------------------------------------------------------------------ the owners
def _box_solid(poly: Sequence[Sequence[float]], z0: float, z1: float) -> SOL.Solid:
    pts = tuple((p[0], p[1], z) for z in (z0, z1) for p in poly)
    return SOL.Solid(SR.SHAPE_BOX, RIG_OWNER, 0, pts, SOL._box3(pts))


def in_stadium(st: STAD.Stadium, p: Sequence[float]) -> bool:
    return STAD.plan_depth(st.drum, (p[0], p[1])) > 0 or st.roof_inside(p[0], p[1])


def _envelopes(ctx: Any, st: STAD.Stadium, towers: Sequence[dict[str, Any]], view: Any
               ) -> list[tuple[SOL.Solid, float, Callable[[int], bool]]]:
    """The rig envelopes the check measures (module docstring), each split at its HOUSED ranges: outside them every
    row counts, inside them only another tower's."""
    import seoul_production as SPD   # lazily: the rig reads the roof
    import seoul_production_rig as PR
    import seoul_roof_fit as FIT
    import seoul_towers as ST
    import seoul_towers_venue_checks as VC   # lazily: it imports seoul_towers at its top level

    comp = SR.FIELDS[SR.KEY_META].index("component")
    rafts = {i for i in range(1, len(view.parts) + 1)
             if view.col(i, "meta") != 0 and view.metas[view.col(i, "meta") - 1][comp] == ST.FOUNDATION_COMPONENT}
    raft_top = ST.foundation_top(ctx)
    envelopes = SPD.rig_envelopes(ctx)
    out = []
    for e in envelopes:
        poly, z0, z1 = VC.envelope_block(e)
        z0 = max(z0, st.street)
        if (e[VC.ENV_ROLE] == PR.ENVELOPE_TRUSS or e[VC.ENV_ID] in RD.DROPPED_RIG or z0 >= z1
                or not in_stadium(st, e[VC.ENV_C])):
            continue
        tower = VC.tower_of(e[VC.ENV_C][:2], towers)
        ranges = []
        if e[VC.ENV_ROLE] in VC.TOWER_ROLES and tower["key"] in VC.RIG_RULES:
            ranges = [(a, b) for rule, a, b in VC.rules_for(e, tower["key"]) if rule.mode == VC.HOUSED]
        housing = [_box_solid(*VC.envelope_block(c)) for c in VC.framed_columns(e, envelopes, towers)]
        need = FIT.rig_need(e)

        def own(i: int, key: str = tower["key"]) -> bool:
            a = view.aabb(i)
            return VC.tower_of(((a[0] + a[3]) / 2, (a[1] + a[4]) / 2), towers)["key"] == key

        def skip(i: int, role: str = e[VC.ENV_ROLE], own: Callable[[int], bool] = own,
                 housing: list[SOL.Solid] = housing, need: float = need) -> bool:
            if i in rafts and role in VC.RAFT_HOSTS:   # the raft holds the footings and the columns' feet
                return role == PR.ENVELOPE_FOOTING or view.aabb(i)[5] <= raft_top
            if not housing or not own(i):
                return False
            s = SOL.solid_of(view.parts[i - 1], OWNER, i)   # a framed column's housing
            return any(SOL.convex_distance(s, c) <= need for c in housing)

        for a, b in VC.uncovered(z0, z1, ranges):
            out.append((_box_solid(poly, a, b), need, skip))
        for a, b in ranges:
            out.append((_box_solid(poly, a, b), need, lambda i, own=own, skip=skip: own(i) or skip(i)))
    return out


def _rig(ctx: Any, st: STAD.Stadium, towers: Sequence[dict[str, Any]], view: Any) -> Rig:
    import seoul_production_rig as PR   # lazily, as _envelopes
    import seoul_roof_fit as FIT

    prod = ctx.tables.get(FIT.PRODUCTION, {})
    rings = [s for r in prod.get(FIT.RIG, {}).get(FIT.RINGS, []) for s in ring_solids(r, PR.RING_PHASE)]
    fixtures = []
    for f in prod.get(FIT.FIXTURES, []):
        p, size = f[FIT.FX_POS], f[FIT.FX_SIZE]
        fixtures.append(((p[FIT.X], p[FIT.Y], p[FIT.Z]),
                         math.sqrt(size[FIT.X] ** 2 + size[FIT.Y] ** 2 + size[FIT.Z] ** 2) / 2))
    return Rig(rings, _envelopes(ctx, st, towers, view), fixtures)


def judged(results: Sequence[tuple[bool, str]]) -> list[tuple[bool, str]]:
    import roof_accepted as RA   # lazily: it reads CHECK_NAME from here

    return [RA.verdict(RA.SUITE_TOWERS, ok, msg) for ok, msg in results]


def lines(ctx: Any, tables: dict[str, Any], towers: Sequence[dict[str, Any]]) -> list[tuple[bool, str]]:
    import seoul_roof as roof   # lazily: the roof reads the towers' specs

    view = LY.View(tables)
    band = max(s.deck_z for s in roof.inputs(ctx).shell.seats)
    st = STAD.of(ctx)
    return judged(check(view, st, _rig(ctx, st, towers, view), band, TV.SET))
