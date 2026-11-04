#!/usr/bin/env python3
"""The towers against the venue (brief 42, s4): the show runs' venue checks and the rig's clearance boxes, run from
seoul_towers.checks after every towers module's own. Pure Python 3, stdlib and the towers' modules only; placement
only through ctx and the tower records.

The checks (each a (passed, message) line in seoul_towers.checks' PASS/FAIL style; NOTE and INFO lines pass):
- Runs: s3's seoul_show_runs.venue_checks(ctx) (answer 63), its lines as they come.
- (a) Rows clear of the rig: no Towers Parts row reaches more than SET into a rig envelope (s3's
  seoul_production.rig_envelopes, answer 90), one line per envelope naming the rows' source ids. RAFT_HOSTS is the one
  exemption, by design: a tower's raft (every raft piece, by its Meta component FOUNDATION_COMPONENT, the archive's
  first piece and the RAFT_PIECE pieces its slots cut) hosts the portal footings and the
  foot of each column standing in it, so a raft row is tested against a FOOTING envelope not at all and against a
  COLUMN envelope only above the raft's top (seoul_towers.foundation_top).
- (b) The columns and the tower (answers 90, 117, 118). Each COLUMN, COLUMN_FOOT and collecting BEAM envelope belongs
  to the tower whose base ring is nearest its plan centre (tower_of), and is checked above the lobby band only (z from
  LOBBY_TOP up: below it the lobby's seoul_towers_lobby_design_checks.check_rig keeps its rows off the columns, so an
  envelope wholly below gets an INFO line). At the heights of heights() (the band's ends, the loft's rings between
  and every house storey):
  - RIG_INSIDE towers (GUST, answer 90): the envelope's plan corners inside the tower's outline inset by the glass's
    inner face, GLASS_IN + KIT_GLASS_T (THE FACADE RULE: the glass GLASS_IN inside the outline, KIT_GLASS_T thick
    inward);
  - RIG_FRONT towers (NEEDLE answer 118, SKY GATE answer 117): the steel stands in front of the glass, so the envelope
    clears every Towers row and the glass itself. The facade's glass is built by SeoulTowers.luau from the Facade
    table, not as Parts rows, so it is tested geometrically: the envelope's plan polygon overlaps the outline inset by
    GLASS_IN (the glass's outer face; stepped in behind the exposed members by seoul_towers_facade_recess, answers 117,
    118 and 137, so tested on the stepped outline's triangles) by no more than SET. While a tower's glass recess is
    pending
    (NEEDLE_GLASS_RECESS_PENDING for NEEDLE's columns, SKY_GATE_GLASS_RECESS_PENDING for SKY GATE's columns and
    beam), that glass line is a NOTE giving how far the envelope reaches inside the glass's outer face, how far it
    stands outside it and over which heights.
- (c) The radial trusses (Role TRUSS; answers 123 and 127: roof spines ending at bronze shoes on the facade): no truss
  reaches into its tower, its envelope's plan polygon overlapping the tower's outline by no more than SET at the
  heights of its band, with its centre line's crossings of the outline (crossings) named. While RIG_TRUSSES_PENDING
  is set, a truss that still reaches in is a NOTE, in (c) and in (a) alike.
Envelopes of DROPPED_BEAMS (answer 137: beams s3 removes) are left out of (a) and (b), with one NOTE naming those
still present.
A pending line (pending()) is the check's own line as a NOTE when it fails, so its measurements stay in the output;
it passes as itself once the geometry is right.

API
    checks(ctx, tables, towers) -> [(passed, message)]: every check above, in that order; tables the Towers section's
        (encoded), towers seoul_towers.tower_records(ctx)
    venue_lines(ctx) -> [(passed, message)]: the runs' venue checks
    rig_lines(ctx, tables, towers, envelopes) -> [(passed, message)]: (a), (b) and (c) on given envelopes
        (rig_envelopes' shape)
    pending(line, is_pending, flag, why) -> (passed, message): a failing line as a NOTE naming its flag while pending
    built_recess(ctx, tables, towers, envelopes) -> {towerKey: plan}: the recesses the section built (their windows in
        the Facade table), on the roof's spring bands (seoul_towers_facade_recess.plans), whose stepped glass (b) tests
    tower_of(centre, towers) -> record: the tower whose base ring is nearest a plan point (0 inside it)
    heights(z0, z1, ring_zs, step) -> [z]: z0, z1, every ring z between and z0 + k * step below z1, sorted
    signed_depth(poly, p) -> float: how far a plan point lies inside a simple CCW polygon (its least distance to an
        edge; negative outside)
    depth_into(poly, p) -> float: how far a plan point lies inside a convex CCW polygon (its least distance to an edge
        line; negative outside)
    reach_into(points, poly) -> float: the most any of points lies inside poly (depth_into's largest)
    crossings(a, b, poly) -> [(x, y)]: where the segment a-b crosses a convex CCW polygon's boundary (a vertex once)

The suite: python3 studio/context/tests/seoul_towers_venue_checks_test.py
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_production_rig as PR  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
from seoul_towers_lobby_design_checks import hits_poly  # noqa: E402
from seoul_towers_lobby_design_plan import ENV_C, ENV_ID, ENV_ROLE, ENV_S, ENV_YAW, envelope_block  # noqa: E402

SHOW_RUNS = HERE / "seoul_show_runs.py"          # s3's run contract: venue_checks(ctx)
PRODUCTION = HERE / "seoul_production.py"        # s3's section: rig_envelopes(ctx)
VENUE_FN, RIG_FN = "venue_checks", "rig_envelopes"
NOT_MAIN = "notmain"                             # runpy's run_name, as seoul_plan loads a section

NEEDLE, GUST, SKY_GATE = "Needle", "Gust", "SkyGate"   # seoul_towers.TOWERS' keys (rig_lines checks they are)
# Answers 90, 117 and 118: GUST's columns stand inside its tower; NEEDLE's and SKY GATE's stand in front of the glass.
RIG_INSIDE = (GUST,)
RIG_FRONT = (NEEDLE, SKY_GATE)
# Answer 118: NEEDLE's glass steps in behind each column from about the lobby's top up (seoul_towers_facade_recess).
NEEDLE_GLASS_RECESS_PENDING = False
# Answer 137: NEEDLE's and GUST's collecting beams are dropped from the rig, removed by s3. Until rig_envelopes stops
# returning them they are skipped here, with one NOTE; delete this set once it no longer returns them.
DROPPED_BEAMS = frozenset(("rigging.portal_collecting_beam.001", "rigging.portal_collecting_beam.003"))
# Answers 117 and 118: SKY GATE's glass steps in behind its columns and beam the same way (seoul_towers_facade_recess).
SKY_GATE_GLASS_RECESS_PENDING = False
# Answers 123 and 127: the radial trusses become roof spines ending at bronze shoes on the facade, so none enters a
# tower. Until s3's spines end at the shoes (seoul-roof), a truss reaching into its tower is a NOTE. Cleared then.
RIG_TRUSSES_PENDING = True
# The raft hosts the portal footings and the columns' feet (module docstring): the envelope roles a raft row may meet.
RAFT_HOSTS = (PR.ENVELOPE_FOOTING, PR.ENVELOPE_COLUMN)
TOWER_ROLES = (PR.ENVELOPE_COLUMN, PR.ENVELOPE_COLUMN_FOOT, PR.ENVELOPE_BEAM)   # (b)'s envelopes
GLASS_IN = ST.TIER["glass_in"]                   # the glass's outer face inside the outline (THE FACADE RULE)
GLASS_INNER = GLASS_IN + ST.KIT_GLASS_T          # the glass's inner face inside the outline
LIST_MAX = 8                                     # source ids a line names at most
NO_META = "(no meta)"                            # a row without a Meta row, as a line names it
NOTE = "NOTE"                                    # a pending line's word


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


def _band(env):
    """The envelope's (plan polygon, z0, z1, lo): lo the bottom of its part above the lobby band (lo >= z1: none)."""
    poly, z0, z1 = envelope_block(env)
    lo = max(z0, ST.LOBBY_TOP)
    return poly, z0, z1, lo


def _name(env, tower):
    return f"{env[ENV_ID]} ({env[ENV_ROLE]}, {tower['key']})"


def pending(line, is_pending, flag, why):
    passed, message = line
    if passed or not is_pending:
        return line
    return (True, f"{NOTE} {message} [pending {flag}: {why}]")


def _front_pending(key):
    """(is a RIG_FRONT tower's glass line pending, its flag's name, why) for pending()."""
    if key == NEEDLE:
        return NEEDLE_GLASS_RECESS_PENDING, "NEEDLE_GLASS_RECESS_PENDING", "answer 118, the glass recess"
    if key == SKY_GATE:
        return SKY_GATE_GLASS_RECESS_PENDING, "SKY_GATE_GLASS_RECESS_PENDING", "answers 117 and 118, the glass recess"
    return False, "", ""


def _trusses_pending(line):
    return pending(line, RIG_TRUSSES_PENDING, "RIG_TRUSSES_PENDING", "answers 123 and 127, the spines end at the shoes")


def _ids(view, parts):
    found = sorted({view.metas[view.col(i, "meta") - 1][0] if view.col(i, "meta") != 0 else NO_META for i in parts})
    return found[:LIST_MAX] + (["..."] if len(found) > LIST_MAX else [])


# ---------------------------------------------------------------------------------------------------- (a) rows
def _raft_rows(view):
    """Parts indices of the towers' rafts: every piece, by its Meta component (seoul_towers.FOUNDATION_COMPONENT)."""
    comp = SR.FIELDS[SR.KEY_META].index("component")
    return {i for i in range(1, len(view.parts) + 1)
            if view.col(i, "meta") != 0 and view.metas[view.col(i, "meta") - 1][comp] == ST.FOUNDATION_COMPONENT}


def row_hits(view, env, rafts, raft_top, candidates=None, z_from=None):
    """Parts indices (of candidates, else every row) reaching more than SET into the envelope (above z_from when
    given), RAFT_HOSTS applied."""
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
        out.append(i)
    return out


def check_rows(view, envelopes, towers, rafts, raft_top):
    """(a)'s lines, and each envelope's rows that reach in (in envelopes' order)."""
    out = []
    hits = []
    for env in envelopes:
        found = row_hits(view, env, rafts, raft_top)
        hits.append(found)
        tower = tower_of(env[ENV_C][:2], towers)
        line = (len(found) == 0, f"(a) rig envelope {_name(env, tower)} clear of the Towers rows (by SET {ST.SET}; "
                                 f"RAFT_HOSTS: the raft holds the footings and the columns' feet): {len(found)} rows "
                                 f"reach in {_ids(view, found)}")
        out.append(_trusses_pending(line) if env[ENV_ROLE] == PR.ENVELOPE_TRUSS else line)
    return out, hits


# ---------------------------------------------------------------------------------------------------- (b) columns
def check_inside(env, tower):
    """A RIG_INSIDE tower's envelope inside its outline inset GLASS_INNER at every height above the lobby band."""
    poly, _, z1, lo = _band(env)
    zs = heights(lo, z1, [z for z, _ in tower["rings"]], ST.FLOOR)
    least = min(depth_into(LY.inset(outline(tower, z), GLASS_INNER), p) for z in zs for p in poly)
    return (least >= -LY.EPS, f"(b) {_name(env, tower)} inside the tower's glass (outline inset GLASS_IN + "
                              f"KIT_GLASS_T {GLASS_INNER}) at {len(zs)} heights z {lo:.1f} to {z1:.1f}: least margin "
                              f"{least:.3f}")


def signed_depth(poly, p):
    """How far plan point p lies inside a simple CCW polygon (its distance from the nearest edge; negative outside)."""
    d = min(LY.seg_dist(p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly)))
    return d if G.inside(p, poly) else -d


def _glass_reach(env, tower, recess):
    """(heights the envelope meets the glass at, the most it reaches inside the glass's outer face, the most it stands
    outside it, heights tested). The glass is the tower's outline inset GLASS_IN, stepped in where the facade
    recesses (recess: the tower's seoul_towers_facade_recess.plan or None), so a concave polygon: tested triangle by
    triangle (its ears)."""
    poly, _, z1, lo = _band(env)
    zs = heights(lo, z1, [z for z, _ in tower["rings"]], ST.FLOOR)
    met, most, proud = [], -math.inf, -math.inf
    for z in zs:
        glass = ST.inset(RC.stepped(tower, recess, z)[0], GLASS_IN)
        most = max(most, max(signed_depth(glass, p) for p in poly))
        proud = max(proud, -min(signed_depth(glass, p) for p in poly))
        if any(LY.overlap(poly, list(tri), ST.SET) for tri in G.ears(glass)):
            met.append(z)
    return met, most, proud, zs


def check_front(view, env, tower, rows_above, recess=None):
    """A RIG_FRONT tower's envelope clear of every Towers row and of the (stepped) glass above the lobby band."""
    _, _, z1, lo = _band(env)
    met, most, proud, zs = _glass_reach(env, tower, recess)
    span = f"z {met[0]:.1f} to {met[-1]:.1f}" if met else "none"
    glass = f"reaches {most:.3f} inside the glass's outer face (GLASS_IN {GLASS_IN} in) and stands {proud:.3f} " \
            f"outside it at most, meeting the glass at {len(met)} of {len(zs)} heights z {lo:.1f} to {z1:.1f} ({span})"
    out = [(len(rows_above) == 0, f"(b) {_name(env, tower)} clear of every Towers row above the lobby band (z from "
                                  f"{ST.LOBBY_TOP}): {len(rows_above)} reach in {_ids(view, rows_above)}")]
    line = (len(met) == 0, f"(b) {_name(env, tower)} in front of the (stepped) glass (answers 117, 118): {glass}")
    out.append(pending(line, *_front_pending(tower["key"])))
    return out


def built_recess(ctx, tables, towers, envelopes):
    """{towerKey: seoul_towers_facade_recess.plan} of the towers whose recess the section built (its window in the
    Facade table), each on the roof's spring band as the section builds it (seoul_towers_facade_recess.plans); the rest
    keep the loft's own glass line."""
    windows = {f["key"]: f.get("windows", []) for f in tables.get("Facade", {}).get("towers", [])}
    built = [t for t in towers if windows.get(t["key"])]
    plans = RC.plans(ctx, built, envelopes) if built else {}
    return {key: p for key, p in plans.items() if p["window"] in windows[key]}


def check_columns(view, envelopes, towers, rafts, raft_top, hits, recess=None):
    out = []
    recess = {} if recess is None else recess
    for env, found in zip(envelopes, hits):
        if env[ENV_ROLE] not in TOWER_ROLES:
            continue
        tower = tower_of(env[ENV_C][:2], towers)
        _, _, z1, lo = _band(env)
        if lo >= z1:
            out.append((True, f"INFO (b) {_name(env, tower)} wholly below the lobby band (z to {z1:.1f}): the "
                              f"lobby's (seoul_towers_lobby_design_checks.check_rig)"))
        elif tower["key"] in RIG_INSIDE:
            out.append(check_inside(env, tower))
        else:
            above = row_hits(view, env, rafts, raft_top, found, ST.LOBBY_TOP)
            out += check_front(view, env, tower, above, recess.get(tower["key"]))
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
        line = (len(met) == 0, f"(c) {_name(env, tower)} ends outside its tower (answers 123, 127: a roof spine ending "
                               f"at its shoe): reaches {reach:.3f} into the outline at {len(met)} of {len(zs)} heights "
                               f"z {z0:.1f} to {z1:.1f}; its centre line crosses the outline {len(points)} times at z "
                               f"{zc:.2f} [{where}]")
        out.append(_trusses_pending(line))
    return out


# ---------------------------------------------------------------------------------------------------- the glue
def rig_lines(ctx, tables, towers, envelopes):
    for key in RIG_INSIDE + RIG_FRONT:
        if key not in {tkey for tkey, *_ in ST.TOWERS}:
            raise ValueError(f"seoul_towers_venue_checks: {key} is no tower key of seoul_towers.TOWERS")
    dropped = sorted(e[ENV_ID] for e in envelopes if e[ENV_ID] in DROPPED_BEAMS)
    envelopes = [e for e in envelopes if e[ENV_ID] not in DROPPED_BEAMS]
    view = LY.View(tables)
    rafts, raft_top = _raft_rows(view), ST.foundation_top(ctx)
    out, hits = check_rows(view, envelopes, towers, rafts, raft_top)
    if dropped:
        out.insert(0, (True, f"{NOTE} answer 137: rig_envelopes still returns the dropped beams {dropped}; skipped "
                             f"(DROPPED_BEAMS)"))
    out += check_columns(view, envelopes, towers, rafts, raft_top, hits, built_recess(ctx, tables, towers, envelopes))
    return out + check_trusses(envelopes, towers)


def venue_lines(ctx):
    return list(runpy.run_path(str(SHOW_RUNS), run_name=NOT_MAIN)[VENUE_FN](ctx))


def checks(ctx, tables, towers):
    envelopes = runpy.run_path(str(PRODUCTION), run_name=NOT_MAIN)[RIG_FN](ctx)
    return venue_lines(ctx) + rig_lines(ctx, tables, towers, envelopes)
