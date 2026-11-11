#!/usr/bin/env python3
"""The towers against the venue (brief 42, s4; brief 60's rig rules): the show runs' venue checks and the rig's
clearance boxes, run from seoul_towers.checks after every towers module's own. Pure Python 3, stdlib, the towers'
modules and the tower kit's face query only; placement only through ctx, the tower records and the tower specs.

The checks (each a (passed, message) line in seoul_towers.checks' PASS/FAIL style; NOTE and INFO lines pass):
- Runs: s3's seoul_show_runs.venue_checks(ctx, towers) (answer 63), its lines as they come; towers the towers' run
  table, seoul_towers_kit.tower_runs(TOWER_RUNS) (a kit tower's runs its kit roles, brief 60).
- (a) Rows clear of the rig: no Towers Parts row reaches more than SET into a rig envelope (s3's
  seoul_production.rig_envelopes, answer 90), one line per envelope naming the rows' source ids. Two exemptions, by
  design:
  - RAFT_HOSTS: a tower's raft (every raft piece, by its Meta component FOUNDATION_COMPONENT, the archive's first piece
    and the RAFT_PIECE pieces its slots cut) hosts the portal footings and the foot of each column standing in it, so a
    raft row is tested against a FOOTING envelope not at all and against a COLUMN envelope only above the raft's top
    (seoul_towers.foundation_top).
  - Housed members: an envelope a HOUSED rule covers (rules_for) stands in its tower's stone, the stone (b) proves, so
    a row of that tower (tower_of its plan centre) counts against it only where it reaches in outside the HOUSED
    ranges; another tower's rows count everywhere. A beam's end may sit in the stone housing of a column it frames into
    (framed_columns: a housed column of its tower the beam's envelope reaches into): a row of that tower reaching into
    the column within the column's HOUSED ranges (its housing) counts against the beam only outside those ranges. The
    beam's span stays checked against every other row, and (b) reads (a)'s rows.
- (b) The columns and the tower (answers 90, 117, 118; brief 60). Each COLUMN, COLUMN_FOOT and collecting BEAM
  envelope belongs to the tower whose base ring is nearest its plan centre (tower_of) and is checked by its tower's
  rules (RIG_RULES): per tower a list of RigRule(mode, ids, z0, z1), each covering the envelopes whose Id is in ids
  (None: every one of the tower's) over z0 to z1 (None: the envelope's own bottom or top), clipped to the envelope.
  An envelope no rule covers is a FAIL line. The modes:
  - HOUSED (stone round the steel): at every corner of the envelope's plan polygon, at the heights of heights() (the
    range's ends, the tower spec's block, band and proud-solid heights between, and every house storey), the kit's
    face query puts the corner at least SET inside the built stone: seoul_towerkit_face.section_distance <= -SET.
    The tower's spec is resolved once per tower (seoul_towerkit_face.tower_spec, or the `specs` given) and its
    section taken once per height.
  - EXPOSED (steel in the open): the envelope clears every Towers row by more than SET, above the lobby band only (z
    from LOBBY_TOP up: below it the lobby's seoul_towers_lobby_design_checks.check_rig keeps its rows off the
    columns, so an exposed range wholly below gets an INFO line).
  The entries: NEEDLE's megacolumns 001 and 002 are HOUSED from the street to their top (brief 60: in the collar to
  the drum's top, in the drum-side fin's stub above, which stands under the roof and outside the drum's outer line:
  the columns stop under the roof's underside, and the stone houses them only outside the stadium's envelope,
  seoul_towers_stadium). GUST's megacolumns 005 and 006 are HOUSED from the street to their top
  (the director's call: in the collar to its top, in a stone pilaster on block 1's drum-side face above). SKY GATE's housed columns (seoul_tower_skygate.HOUSED_IDS,
  each in a stone pilaster) are HOUSED from the street to their top; its other exposed members
  (seoul_production_rigtable.EXPOSED's SKY GATE ids less those) are EXPOSED over their full height.
- (c) The radial trusses (Role TRUSS; answers 123 and 127: roof spines ending at bronze shoes on the facade): no truss
  reaches into its tower, its envelope's plan polygon overlapping the tower's outline by no more than SET at the
  heights of its band, with its centre line's crossings of the outline (crossings) named.

API
    checks(ctx, tables, towers) -> [(passed, message)]: every check above, in that order; tables the Towers section's
        (encoded), towers seoul_towers.tower_records(ctx)
    venue_lines(ctx) -> [(passed, message)]: the runs' venue checks
    rig_lines(ctx, tables, towers, envelopes, specs=None) -> [(passed, message)]: (a), (b) and (c) on given envelopes
        (rig_envelopes' shape); specs(ctx, tower_key) -> TowerSpec resolves a HOUSED rule's tower
        (seoul_towerkit_face.tower_spec when None)
    RigRule(mode, ids, z0, z1), RIG_RULES {tower key: (RigRule, ...)}: (b)'s rules
    rules_for(env, key) -> [(rule, z0, z1)]: the rules covering an envelope, each clipped to it
    uncovered(z0, z1, ranges) -> [(z0, z1)]: the stretches of z0..z1 no range covers, in order
    framed_columns(env, envelopes, towers) -> [envelope]: a beam's housed columns, the ones it frames into
    tower_of(centre, towers) -> record: the tower whose base ring is nearest a plan point (0 inside it)
    heights(z0, z1, ring_zs, step) -> [z]: z0, z1, every ring z between and z0 + k * step below z1, sorted
    depth_into(poly, p) -> float: how far a plan point lies inside a convex CCW polygon (its least distance to an edge
        line; negative outside)
    reach_into(points, poly) -> float: the most any of points lies inside poly (depth_into's largest)
    crossings(a, b, poly) -> [(x, y)]: where the segment a-b crosses a convex CCW polygon's boundary (a vertex once)

The suite: python3 studio/context/tests/seoul_towers_venue_checks_test.py
"""
import math
import runpy
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_production_rig as PR  # noqa: E402
import seoul_production_rigtable as RT  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_tower_skygate as SG  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
from seoul_towers_lobby_design_checks import hits_poly, overlap  # noqa: E402
from seoul_towers_lobby_design_plan import ENV_C, ENV_ID, ENV_ROLE, ENV_S, ENV_YAW, envelope_block  # noqa: E402

SHOW_RUNS = HERE / "seoul_show_runs.py"          # s3's run contract: venue_checks(ctx)
PRODUCTION = HERE / "seoul_production.py"        # s3's section: rig_envelopes(ctx)
VENUE_FN, RIG_FN = "venue_checks", "rig_envelopes"
TOWER_RUNS = "TOWER_RUNS"                        # s3's towers' iteration 2 run table
NOT_MAIN = "notmain"                             # runpy's run_name, as seoul_plan loads a section

NEEDLE, GUST, SKY_GATE = "Needle", "Gust", "SkyGate"   # seoul_towers.TOWERS' keys (rig_lines checks they are)
HOUSED, EXPOSED = "housed", "exposed"                 # (b)'s modes
STREET_Z = 0.0                                        # the street: plan z is above it


@dataclass(frozen=True)
class RigRule:
    mode: str
    ids: Optional[Tuple[str, ...]]   # the envelopes' Ids it covers; None: every one of its tower's
    z0: Optional[float]              # None: from the envelope's bottom
    z1: Optional[float]              # None: to the envelope's top


def _megacolumn(n):
    return RT.RIG_ID % (RT.Role.MEGACOLUMN, n)


RIG_RULES = {
    # brief 60: NEEDLE's portal columns stand in its collar to the drum's top and in its drum-side fin's stub above
    NEEDLE: (RigRule(HOUSED, (_megacolumn(1), _megacolumn(2)), STREET_Z, None),),
    # the director's call: GUST's portal columns stand in its collar, then in a stone pilaster on block 1's drum side
    GUST: (RigRule(HOUSED, (_megacolumn(5), _megacolumn(6)), STREET_Z, None),),
    # brief 60's later answers: SKY GATE's pilaster columns housed, its other members standing exposed
    SKY_GATE: (RigRule(HOUSED, SG.HOUSED_IDS, STREET_Z, None),
               RigRule(EXPOSED, tuple(i for i, key in RT.EXPOSED.items()
                                      if key == RT.TOWER_SKY_GATE and i not in SG.HOUSED_IDS), None, None)),
}
# The raft hosts the portal footings and the columns' feet (module docstring): the envelope roles a raft row may meet.
RAFT_HOSTS = (PR.ENVELOPE_FOOTING, PR.ENVELOPE_COLUMN)
TOWER_ROLES = (PR.ENVELOPE_COLUMN, PR.ENVELOPE_COLUMN_FOOT, PR.ENVELOPE_BEAM)   # (b)'s envelopes
LIST_MAX = 8                                     # source ids a line names at most
NO_META = "(no meta)"                            # a row without a Meta row, as a line names it


# ---------------------------------------------------------------------------------------------------- geometry
def depth_into(poly, p):
    best = math.inf
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        e = LY.vsub(b, a)
        best = min(best, ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) / LY.vlen(e))
    return best


def reach_into(points, poly):
    return max(depth_into(poly, p) for p in points)


def crossings(a, b, poly):
    """Where segment a-b crosses a convex CCW polygon's boundary: the segment clipped to the polygon (Cyrus-Beck), its
    entry and exit strictly between a and b, so a crossing through a vertex counts once."""
    ex, ey = b[0] - a[0], b[1] - a[1]
    t0, t1 = 0.0, 1.0
    n = len(poly)
    for k in range(n):
        c, d = poly[k], poly[(k + 1) % n]
        nx, ny = d[1] - c[1], c[0] - d[0]   # the edge's outward normal (CCW)
        num = nx * (a[0] - c[0]) + ny * (a[1] - c[1])
        den = nx * ex + ny * ey
        if abs(den) <= LY.EPS:
            if num > 0:
                return []
            continue
        t = -num / den
        if den < 0:
            t0 = max(t0, t)
        else:
            t1 = min(t1, t)
    if t0 >= t1:
        return []
    return [(a[0] + t * ex, a[1] + t * ey) for t in (t0, t1) if LY.EPS < t < 1 - LY.EPS]


def heights(z0, z1, ring_zs, step):
    zs = {z0, z1} | {z for z in ring_zs if z0 < z < z1}
    k = 1
    while z0 + k * step < z1:
        zs.add(z0 + k * step)
        k += 1
    return sorted(zs)


def tower_of(centre, towers):
    def gap(t):
        return LY.poly_dist(LY.ccw(t["rings"][0][1]), centre)
    return min(towers, key=gap)


def outline(tower, z):
    return LY.ccw(ST.envelope(tower, z))


def _name(env, tower):
    return f"{env[ENV_ID]} ({env[ENV_ROLE]}, {tower['key']})"


def _ids(view, parts):
    found = sorted({view.metas[view.col(i, "meta") - 1][0] if view.col(i, "meta") != 0 else NO_META for i in parts})
    return found[:LIST_MAX] + (["..."] if len(found) > LIST_MAX else [])


# ---------------------------------------------------------------------------------------------------- (a) rows
def _raft_rows(view):
    """Parts indices of the towers' rafts: every piece, by its Meta component (seoul_towers.FOUNDATION_COMPONENT)."""
    comp = SR.FIELDS[SR.KEY_META].index("component")
    return {i for i in range(1, len(view.parts) + 1)
            if view.col(i, "meta") != 0 and view.metas[view.col(i, "meta") - 1][comp] == ST.FOUNDATION_COMPONENT}


def uncovered(z0, z1, ranges):
    """The stretches of z0..z1 no (a, b) of ranges covers, in order."""
    out, z = [], z0
    for a, b in sorted(ranges):
        if a > z:
            out.append((z, min(a, z1)))
        z = max(z, b)
        if z >= z1:
            return [r for r in out if r[0] < r[1]]
    return [r for r in out + [(z, z1)] if r[0] < r[1]]


def row_hits(view, env, rafts, raft_top, candidates=None, z_from=None, housed=()):
    """Parts indices (of candidates, else every row) reaching more than SET into the envelope (above z_from when
    given), RAFT_HOSTS applied; housed [(own(i), [(z0, z1)])]: a row an own(i) holds counts only where it reaches in
    outside that pair's ranges."""
    poly, z0, z1 = envelope_block(env)
    z0 = z0 if z_from is None else max(z0, z_from)
    if z0 >= z1:
        return []
    out = []
    for i in range(1, len(view.parts) + 1) if candidates is None else candidates:
        if i in rafts and env[ENV_ROLE] in RAFT_HOSTS:
            if env[ENV_ROLE] == PR.ENVELOPE_FOOTING or not hits_poly(view, i, poly, max(z0, raft_top), z1):
                continue
        elif not hits_poly(view, i, poly, z0, z1):
            continue
        if any(own(i) and not any(hits_poly(view, i, poly, a, b) for a, b in uncovered(z0, z1, ranges))
               for own, ranges in housed):
            continue
        out.append(i)
    return out


def _housed_ranges(env, tower):
    """An envelope's HOUSED ranges under its tower's rules ([] for none, or for an envelope (b) doesn't check)."""
    if env[ENV_ROLE] not in TOWER_ROLES or tower["key"] not in RIG_RULES:
        return []
    return [(z0, z1) for rule, z0, z1 in rules_for(env, tower["key"]) if rule.mode == HOUSED]


def framed_columns(env, envelopes, towers):
    """A BEAM envelope's housed columns: its tower's COLUMN envelopes with HOUSED ranges that it reaches more than SET
    into, in plan and in z (the columns it frames into)."""
    if env[ENV_ROLE] != PR.ENVELOPE_BEAM:
        return []
    tower = tower_of(env[ENV_C][:2], towers)
    poly, z0, z1 = envelope_block(env)
    out = []
    for c in envelopes:
        if c[ENV_ROLE] != PR.ENVELOPE_COLUMN or tower_of(c[ENV_C][:2], towers)["key"] != tower["key"]:
            continue
        cpoly, cz0, cz1 = envelope_block(c)
        if _housed_ranges(c, tower) and min(z1, cz1) - max(z0, cz0) > ST.SET and overlap(poly, cpoly, ST.SET):
            out.append(c)
    return out


def _housed(view, env, tower, towers, envelopes):
    """row_hits' housed for an envelope: (a row of its tower, its HOUSED ranges) when it has any, and per column it
    frames into (framed_columns) (a row of its tower reaching into that column within its HOUSED ranges, those
    ranges)."""
    def own(i):
        a = view.aabb(i)
        return tower_of(((a[0] + a[3]) / 2, (a[1] + a[4]) / 2), towers)["key"] == tower["key"]

    def housing(column, ranges):
        cpoly = envelope_block(column)[0]
        return lambda i: own(i) and any(hits_poly(view, i, cpoly, a, b) for a, b in ranges)
    ranges = _housed_ranges(env, tower)
    out = [(own, ranges)] if ranges else []
    for c in framed_columns(env, envelopes, towers):
        held = _housed_ranges(c, tower)
        out.append((housing(c, held), held))
    return out


def check_rows(view, envelopes, towers, rafts, raft_top):
    """(a)'s lines, and each envelope's rows that reach in (in envelopes' order)."""
    out = []
    hits = []
    for env in envelopes:
        tower = tower_of(env[ENV_C][:2], towers)
        found = row_hits(view, env, rafts, raft_top, housed=_housed(view, env, tower, towers, envelopes))
        hits.append(found)
        out.append((len(found) == 0, f"(a) rig envelope {_name(env, tower)} clear of the Towers rows (by SET "
                                     f"{ST.SET}; "
                                     f"RAFT_HOSTS: the raft holds the footings and the columns' feet; a housed "
                                     f"member's own tower's rows, and a beam's housed column's housing, count only outside the HOUSED "
                                     f"ranges): "
                                     f"{len(found)} rows reach in {_ids(view, found)}"))
    return out, hits


# ---------------------------------------------------------------------------------------------------- (b) columns
def rules_for(env, key):
    """The rules of tower `key` covering env, each with its range clipped to the envelope's: [(rule, z0, z1)]."""
    _, ez0, ez1 = envelope_block(env)
    out = []
    for rule in RIG_RULES[key]:
        if rule.ids is not None and env[ENV_ID] not in rule.ids:
            continue
        z0 = ez0 if rule.z0 is None else max(ez0, rule.z0)
        z1 = ez1 if rule.z1 is None else min(ez1, rule.z1)
        if z0 < z1:
            out.append((rule, z0, z1))
    return out


def _spec_heights(spec):
    """The heights where the spec's stone changes: its blocks', bands' and proud solids' ends."""
    zs = [z for b in spec.form.blocks for z in (b.z0, b.z1)] + list(spec.bands)
    return zs + [z for p in spec.proud for z in (p.z0, p.z1)]


def check_housed(env, tower, spec, z0, z1):
    """A HOUSED range: every corner of the envelope at least SET inside the built stone at every height."""
    poly, _, _ = envelope_block(env)
    zs = heights(z0, z1, _spec_heights(spec), ST.FLOOR)
    worst = max(FQ.section_distance(FQ.face_section(spec, z), p) for z in zs for p in poly)
    return (worst <= -ST.SET, f"(b) {_name(env, tower)} housed in the tower's stone (the kit's face query, at least "
                              f"SET {ST.SET} in) at {len(zs)} heights z {z0:.1f} to {z1:.1f}: the corner least inside "
                              f"stands {-worst:.3f} in")


def check_exposed(view, env, tower, z0, z1, rafts, raft_top, found):
    """An EXPOSED range: the envelope clear of every Towers row above the lobby band."""
    lo = max(z0, ST.LOBBY_TOP)
    if lo >= z1:
        return (True, f"INFO (b) {_name(env, tower)} wholly below the lobby band (z to {z1:.1f}): the lobby's "
                      f"(seoul_towers_lobby_design_checks.check_rig)")
    above = [i for i in row_hits(view, env, rafts, raft_top, found, lo) if hits_poly(view, i, envelope_block(env)[0],
                                                                                         lo, z1)]
    return (len(above) == 0, f"(b) {_name(env, tower)} exposed, clear of every Towers row (by SET {ST.SET}) from z "
                             f"{lo:.1f} to {z1:.1f}: {len(above)} reach in {_ids(view, above)}")


def check_columns(ctx, view, envelopes, towers, rafts, raft_top, hits, specs):
    out = []
    resolved = {}
    for env, found in zip(envelopes, hits):
        if env[ENV_ROLE] not in TOWER_ROLES:
            continue
        tower = tower_of(env[ENV_C][:2], towers)
        ranges = rules_for(env, tower["key"])
        if not ranges:
            out.append((False, f"(b) {_name(env, tower)} has no rule in RIG_RULES[{tower['key']}]"))
        for rule, z0, z1 in ranges:
            if rule.mode == HOUSED:
                if tower["key"] not in resolved:
                    resolved[tower["key"]] = specs(ctx, tower["key"])
                out.append(check_housed(env, tower, resolved[tower["key"]], z0, z1))
            else:
                out.append(check_exposed(view, env, tower, z0, z1, rafts, raft_top, found))
    return out


# ---------------------------------------------------------------------------------------------------- (c) trusses
def truss_line(env):
    """A truss envelope's centre line in plan (its ends along Yaw) and its z."""
    c, length, yaw = env[ENV_C], env[ENV_S][0], math.radians(env[ENV_YAW])
    ux, uy = math.cos(yaw) * length / 2, math.sin(yaw) * length / 2
    return (c[0] - ux, c[1] - uy), (c[0] + ux, c[1] + uy), c[2]


def check_trusses(envelopes, towers):
    """(c): each truss clear of its tower's outline at the heights of its band, its centre line's crossings named."""
    out = []
    for env in envelopes:
        if env[ENV_ROLE] != PR.ENVELOPE_TRUSS:
            continue
        tower = tower_of(env[ENV_C][:2], towers)
        poly, z0, z1 = envelope_block(env)
        zs = heights(z0, z1, [z for z, _ in tower["rings"]], ST.FLOOR)
        met = [z for z in zs if LY.overlap(poly, outline(tower, z), ST.SET)]
        reach = max(reach_into(poly, outline(tower, z)) for z in zs)
        a, b, zc = truss_line(env)
        points = crossings(a, b, outline(tower, zc))
        where = ", ".join(f"({x:.2f}, {y:.2f})" for x, y in points)
        out.append((len(met) == 0, f"(c) {_name(env, tower)} ends outside its tower (answers 123, 127: a roof spine ending "
                               f"at its shoe): reaches {reach:.3f} into the outline at {len(met)} of {len(zs)} "
                                   f"heights z {z0:.1f} to {z1:.1f}; its centre line crosses the outline {len(points)} "
                                   f"times at z {zc:.2f} [{where}]"))
    return out


# ---------------------------------------------------------------------------------------------------- the glue
def rig_lines(ctx, tables, towers, envelopes, specs=None):
    for key, rules in RIG_RULES.items():
        if key not in {tkey for tkey, *_ in ST.TOWERS}:
            raise ValueError(f"seoul_towers_venue_checks: {key} is no tower key of seoul_towers.TOWERS")
        if any(rule.mode not in (HOUSED, EXPOSED) for rule in rules):
            raise ValueError(f"seoul_towers_venue_checks: {key}'s RIG_RULES hold a mode not in {(HOUSED, EXPOSED)}")
    view = LY.View(tables)
    rafts, raft_top = _raft_rows(view), ST.foundation_top(ctx)
    out, hits = check_rows(view, envelopes, towers, rafts, raft_top)
    out += check_columns(ctx, view, envelopes, towers, rafts, raft_top, hits, FQ.tower_spec if specs is None else specs)
    return out + check_trusses(envelopes, towers)


def venue_lines(ctx):
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import seoul_towers
    runs = runpy.run_path(str(SHOW_RUNS), run_name=NOT_MAIN)
    return list(runs[VENUE_FN](ctx, KT.tower_runs(runs[TOWER_RUNS])))


def checks(ctx, tables, towers):
    envelopes = runpy.run_path(str(PRODUCTION), run_name=NOT_MAIN)[RIG_FN](ctx)
    return venue_lines(ctx) + rig_lines(ctx, tables, towers, envelopes)
