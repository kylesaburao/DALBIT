#!/usr/bin/env python3
"""A design tower's ground lobby, its checks (brief 42, s4): seoul_towers_lobby_checks.checks runs checks() here for
every tower whose record's source is DESIGN, over the Towers section's tables (decoded through seoul_rows.reader) and
the Stadium and Production sections' through ctx.section (the site, seoul_towers_lobby_design_plan.site_obstacles,
reads no section). Per tower:
- the LiftLobby's path and Lifts row, b3's doors, voids, clear floor and bare lift wall (seoul_towers_lift), and the
  row's wall values the same as every other landing of the tower would get (b3: one wall for the whole bank);
- the floor flush with s2's seam: its top at s2's SLAB_TOP, its edge on the seam over the opening within SET;
- every one of s3's rig envelopes (seoul_production.rig_envelopes) that meets the lobby's plan, named: no lobby part
  in a footing, collecting beam or radial truss, and every lobby part reaching a megacolumn's shaft or foot zone's
  height at least COLUMN_GAP (less SET) clear of it in plan, with the least clearance listed; and every part clear of
  the archive's portal jambs;
- no lobby part overlapping the Stadium's rows outside the opening's span, and an INFO line listing those reaching
  into it (the drum's parts that s2's joint opening replaces or stops at its edge); none overlapping the Production
  rows;
- no two of the lobby's own non-decor parts overlapping, but the intended contacts, named (ALLOW_CORNER: glazing or
  cove pieces meeting at their run's corner; ALLOW_ASSEMBLY: one planter's, the desk's or the lift lobby's pieces);
- CLEAR_PRIMARY routes from the street door to the lift hall, the joint's opening, each exit beside the tower, the
  below-street stair's arrival, the service lift's landing and the open stair's foot (ROUTE_STAIR), round the
  columns, the jambs, the stair's cut and the shaft; every seat reachable (Kit.House.AgentRadius);
- the seating groups floating: CLEAR_AISLE from every other standing part, column, jamb and the arrival zone;
- s5's arrival zone: inside the base, clear of the core, the columns, the jambs and the axis, nothing but the heads'
  own parts standing in it, the floor whole over it outside the heads;
- the below-street heads (check_heads): the BelowHeads row the same as below_heads(ctx, tower) and every record
  flush with the floor; for the stair's cut and the shaft, no floor inside, the floor round them, nothing but the
  guard in the cut and nothing at all inside the shaft's walls; the floor reaching the opening's line along the
  arrival (no wall there); the guard on every edge of the cut but the arrival, BALUSTRADE_H high, the arrival open;
  the shaft's walls and its landing door (Kit.Lifts.Service.DoorName leaves) on its door side; the landing floored
  and clear;
- the foot band END_GAP short of each end run's parts at both ends (b3, b1's measure);
- the ring's roof flat at TERRACE_Z with nothing of the lobby's on it, and the Terraces row;
- the ring's frame (brief 56 item 8, check_ring): its piers and the louvres between them as planned, the beam's
  cap at the terrace's floor, every Ring and RingFrame model within CHUNK_CAP and the frame's part count;
- the chunk caps, the names and signs, the street door facing away from the drum and its approach under the
  canopy;
- a kit tower (brief 60) has no foot ring: its collar stands there, with no street door through it yet, so the foot
  band's ends, the ring's roof, the ring's frame, the street door and its approach are not checked (an INFO line,
  KIT_RING_NOTE, says so); the Terraces row is the terrace's checks';
- the terrace, its hall and the open stair (seoul_towers_terrace_checks), and the terrace clear of the Stadium's rows
  outside the opening's span and of the Production rows.

API
    checks(ctx, view, tables, tower, site, sections, names_signs) -> [(passed, message)]; site:
        seoul_towers_lobby_design_plan.site_obstacles; sections: {SECTION_STADIUM, SECTION_PRODUCTION: section_parts},
        a section left out when it has not run (its overlap check skipped)
    section_checks(ctx, tables, towers, names_signs) -> checks() for every design tower, the site and sections read once
    section_parts(ctx, section) -> (parts [(aabb, corners, sourceId, component)], spatial hash) of an earlier section
    hits_poly(view, i, poly, z0, z1, tol=SET) -> part i reaches into the prism (convex CCW poly, z0 to z1)
    check_heads(view, plan, heads, row, mine) -> [(passed, message)]: the below-street heads (above)
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_production_rig as PR  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_ring as TRING  # noqa: E402
import seoul_towers_ring_plan as RGP  # noqa: E402
import seoul_towers_terrace_names as T  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AGENT_R, AVATAR_H, CHAIR_DEPTH, CLEAR_AISLE, CLEAR_PRIMARY, EPS, FIN2_D, FLOOR_LOBBY, GLASS_T, KEY_ARRIVALS,
    KEY_LIFTS, KEY_OPENINGS, KEY_TERRACES, KIND_ENTRANCE, LOBBY_H, CANOPY_T, MCOL, M_LIFT, M_LOBBY, M_RING,
    PATH_ROOT, PATH_SEP, PCOL, ROLE, RP, SET, STAND_Z, View, ccw, cell, clip, contains, hull, inside, overlap, reach,
    region_free_grid, vdot, vlen, vsub, vunit)
from seoul_towers_lift import (  # noqa: E402
    check_clear, check_doors, check_wall, lift_layout, lifts_row)

WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")   # b3: the same on every row
SKY_PROBE_Z = ST.FLOOR         # any landing's height: the wall values mustn't depend on it
RING_PIER_OAK = TRING.NAMES[RGP.KIND_OAK]   # a pier's oak halves' name: two halves outside the glass, two inside
RING_OAK_PER_PIER = 4
HASH_CELL = 32.0               # studs: the Stadium and Production rows' spatial hash for the overlap checks
SELF_CELL = 16.0               # studs: the lobby's own parts' spatial hash for the self-overlap sweep
JOINT_R = FIN2_D + GLASS_T     # a corner joint's reach from its run's corner: a mullion's depth and the glass
# The self-overlap sweep's intended contacts, by name: two pieces of the glazing runs (or of the cove) meeting where
# their runs turn a corner, the middle of the region they share within JOINT_R of that corner, over the larger of the
# sine and cosine of the angle between the two pieces (the reach of two members' inner faces meeting at an angle);
# and one assembly's own pieces (a planted tree's pot, trunk, limbs and crown; the desk's brass band set in its body;
# b3's lift lobby's shaft walls on its pit slab), the same sourceId of one of those roles.
ALLOW_CORNER, ALLOW_ASSEMBLY = "corner joints", "assembly pieces"
CORNER_FAMILIES = ((ROLE["glazing"], ROLE["neck_glass"]), (ROLE["cove"],))
ASSEMBLY_ROLES = (ROLE["planter"], ROLE["desk"], ROLE["lift"])
ZONE_SAMPLES = 8               # the floor's cover over the zone, the seam and the heads, samples a side
BALUSTRADE_H = RP["BALUSTRADE_H"]   # the house guard's least height over the floor
HEAD_GUARD, HEAD_SHAFT, HEAD_DOOR = (DP.HEAD_ROLES[k] for k in ("guard", "shaft", "shaft_door"))
HEAD_PARTS = (HEAD_GUARD, HEAD_SHAFT, HEAD_DOOR)   # the heads' own roles: what may stand in the arrival zone
STADIUM_LIST = 12              # source ids listed in the INFO line, at most
GAP_TOL = 1e-3                 # studs: a measured gap against its named value (the tables' places)
ROUTE_STAIR = "stair"           # check_routes' point at the open stair's foot (seoul_towers_terrace_hall.StairSpot)
COLUMN_ROLES = (PR.ENVELOPE_COLUMN, PR.ENVELOPE_COLUMN_FOOT)   # s3's envelopes a lobby part keeps COLUMN_GAP from
NO_PART = "none"              # check_rig's nearest part when none reaches a column's height
KIT_RING_NOTE = ("INFO %s: a kit tower: its collar stands where the foot ring was, so no foot band, ring roof, ring "
                 "frame or street door to check (brief 60)")


def hits_poly(view, i, poly, z0, z1, tol=SET):
    a = view.aabb(i)
    if a[5] <= z0 + tol or a[2] >= z1 - tol:
        return False
    if a[3] < min(p[0] for p in poly) + tol or a[0] > max(p[0] for p in poly) - tol:
        return False
    if a[4] < min(p[1] for p in poly) + tol or a[1] > max(p[1] for p in poly) - tol:
        return False
    foot = hull([(p[0], p[1]) for p in view.corners(i)])
    return len(foot) >= 3 and overlap(ccw(foot), poly, tol)


def _role(view, i):
    m = view.col(i, "meta")
    return view.metas[m - 1][2] if m != 0 else ""


def _source(view, i):
    m = view.col(i, "meta")
    return view.metas[m - 1][0] if m != 0 else ""


def _foot(view, i):
    return ccw(hull([(p[0], p[1]) for p in view.corners(i)]))


def _covered(view, parts, points):
    """How many of the points lie in some part's plan footprint."""
    feet = [(_foot(view, i), view.aabb(i)) for i in parts]
    n = 0
    for p in points:
        if any(a[0] <= p[0] <= a[3] and a[1] <= p[1] <= a[4] and len(f) >= 3 and inside(f, p) for f, a in feet):
            n += 1
    return n


# ---------------------------------------------------------------------------------------------------- lifts, seam
def check_lifts(ctx, view, tables, tower, lobby):
    key = tower["key"]
    lift = view.model_named(M_LIFT, lobby)
    row = tables.get(KEY_LIFTS, {}).get(key, {}).get(FLOOR_LOBBY)
    path = PATH_SEP.join([PATH_ROOT, key, M_LOBBY, M_LIFT])
    ok = lift != 0 and row is not None and row["path"] == path
    out = [(ok, f"{key}: {path} and its Lifts row")]
    if not ok:
        return out
    lay = lift_layout(ctx, tower)
    out += check_doors(view, lift, lay, row["z"], key) + check_clear(view, lay, row["z"], key)
    out += check_wall(view, lift, lay, row["z"], key)
    other = lifts_row(lay, tower, SKY_PROBE_Z, path)
    same = [f for f in WALL_FIELDS if row[f] != other[f]]
    out.append((len(same) == 0, f"{key}: the Lobby row's {', '.join(WALL_FIELDS)} as every other landing's "
                                f"(differing: {same})"))
    return out


def check_seam(view, plan, mine):
    """The floor's top at s2's slab top; its edge on the seam over the opening within SET."""
    key, z = plan["key"], plan["z"]
    floor = [i for i in mine if _role(view, i) == ROLE["floor"]]
    tops = {round(view.aabb(i)[5] - z["floor_top"], 6) for i in floor}
    seam = plan["seam_line"]
    deep = [i for i in floor if any(DL.inside(seam, p[:2]) and _depth(seam, p) > SET for p in view.corners(i))]
    root = plan["root"]
    samples = []
    for a, b in zip(plan["seam"], plan["seam"][1:]):
        for q in range(ZONE_SAMPLES):
            p = (a[0] + (b[0] - a[0]) * (q + 0.5) / ZONE_SAMPLES, a[1] + (b[1] - a[1]) * (q + 0.5) / ZONE_SAMPLES)
            d = vunit(vsub(p, root))
            samples.append((p[0] + d[0] * 2 * SET, p[1] + d[1] * 2 * SET))
    got = _covered(view, floor, samples)
    return [(len(floor) > 0 and all(abs(t) <= SET for t in tops),
             f"{key}: {len(floor)} floor parts, their tops at s2's slab top z {z['floor_top']:.3f}"),
            (len(deep) == 0 and got == len(samples),
             f"{key}: the floor's edge on s2's seam over the opening: {got} of {len(samples)} points just off the seam "
             f"covered, {len(deep)} parts reaching past it by more than SET {SET}")]


def _depth(poly, p):
    """How far p lies inside a convex polygon (its least distance to an edge line)."""
    n = len(poly)
    best = math.inf
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        e = vsub(b, a)
        best = min(best, ((p[0] - a[0]) * e[1] - (p[1] - a[1]) * e[0]) / -vlen(e))
    return best


# ---------------------------------------------------------------------------------------------------- the site
def _aabb_gap(a, poly):
    """The plan distance between a part's box and a polygon's bounding box (0 where they overlap)."""
    dx = max(min(p[0] for p in poly) - a[3], a[0] - max(p[0] for p in poly), 0.0)
    dy = max(min(p[1] for p in poly) - a[4], a[1] - max(p[1] for p in poly), 0.0)
    return math.hypot(dx, dy)


def check_rig(view, plan, mine, site):
    """Every rig envelope meeting the lobby's plan, named: a column's shaft or foot zone COLUMN_GAP clear (less SET) of
    every lobby part reaching its height, any other envelope with no lobby part in it."""
    key = plan["key"]
    met = [e for e in site[DP.RIG] if DP.meets(plan, ccw(DL.offset(e["poly"], DP.COLUMN_GAP)))]
    out = [(len(site[DP.RIG]) > 0, f"{key}: s3's {len(site[DP.RIG])} rig envelopes read "
                                   f"(seoul_production.rig_envelopes), {len(met)} meeting the lobby's plan")]
    for e in met:
        if e["role"] not in COLUMN_ROLES:
            hit = [i for i in mine if hits_poly(view, i, e["poly"], e["z0"], e["z1"])]
            out.append((len(hit) == 0, f"{key}: {e['id']} ({e['role']}) clear: {len(hit)} lobby parts in it"))
            continue
        least, worst = math.inf, ""
        for i in mine:
            a = view.aabb(i)
            if min(a[5], e["z1"]) - max(a[2], e["z0"]) <= SET or _aabb_gap(a, e["poly"]) > least:
                continue
            d = DL.clearance(e["poly"], _foot(view, i))
            if d < least:
                least, worst = d, _role(view, i)
        nearest = worst if worst != "" else NO_PART
        out.append((least >= DP.COLUMN_GAP - SET, f"{key}: {e['id']} ({e['role']}) clear: the nearest lobby part "
                                                  f"({nearest}) {least:.3f} from it, COLUMN_GAP {DP.COLUMN_GAP}"))
    return out


def check_site(view, plan, mine, site):
    key = plan["key"]
    out = []
    for j in site[DP.JAMBS]:
        hit = [i for i in mine if hits_poly(view, i, j["poly"], j["z0"], j["z1"])]
        out.append((len(hit) == 0, f"{key}: {j['id']} clear ({len(hit)} lobby parts in it)"))
    return out


def section_parts(ctx, section):
    """(parts [(aabb, corners, sourceId, component)], spatial hash) over an earlier section's rows."""
    tables = ctx.section(section)
    reader = SR.reader(tables)
    decoded = reader.decoded()
    grid = {}
    out = []
    for k, row in enumerate(decoded[SR.KEY_PARTS], start=1):
        cs = reader.corners(k)
        a = (min(p[0] for p in cs), min(p[1] for p in cs), min(p[2] for p in cs), max(p[0] for p in cs),
             max(p[1] for p in cs), max(p[2] for p in cs))
        meta = decoded[SR.KEY_META][row[PCOL["meta"]] - 1]
        out.append((a, cs, meta[0], meta[2]))
        for gx in range(int(a[0] // HASH_CELL), int(a[3] // HASH_CELL) + 1):
            for gy in range(int(a[1] // HASH_CELL), int(a[4] // HASH_CELL) + 1):
                grid.setdefault((gx, gy), []).append(len(out) - 1)
    return out, grid


def _boxes_meet(a, b):
    """Two (x0, y0, z0, x1, y1, z1) boxes overlap by more than SET on every axis."""
    return (a[0] < b[3] - SET and a[3] > b[0] + SET and a[1] < b[4] - SET and a[4] > b[1] + SET
            and a[2] < b[5] - SET and a[5] > b[2] + SET)


def _section_hits(view, mine, section):
    """[(lobby part, the section's part)] overlapping by more than SET: their z ranges and plan footprints."""
    parts, grid = section
    out = []
    for i in mine:
        a = view.aabb(i)
        near = set()
        for gx in range(int(a[0] // HASH_CELL), int(a[3] // HASH_CELL) + 1):
            for gy in range(int(a[1] // HASH_CELL), int(a[4] // HASH_CELL) + 1):
                near.update(grid.get((gx, gy), ()))
        foot = None
        for s in sorted(near):
            b, cs, _, _ = parts[s]
            if not _boxes_meet(a, b):
                continue
            foot = _foot(view, i) if foot is None else foot
            other = ccw(hull([(p[0], p[1]) for p in cs]))
            if len(foot) >= 3 and len(other) >= 3 and overlap(foot, other, SET):
                out.append((i, s))
    return out


def check_stadium(ctx, view, plan, mine, stadium, what="lobby"):
    """No `what` part (the lobby's, the terrace's) overlaps a Stadium row outside the opening's span; those inside it
    are listed (INFO)."""
    parts = stadium[0]
    key = plan["key"]
    inside_span, outside_span = {}, {}
    for i, s in _section_hits(view, mine, stadium):
        _, cs, sid, comp = parts[s]
        span = any(abs(DL.wrap(DL.angle_of(ctx, p) - plan["bearing"])) < plan["half"] for p in cs)
        (inside_span if span else outside_span).setdefault(sid + " " + comp, set()).add(i)
    listed = sorted(inside_span)
    return [(len(outside_span) == 0, f"{key}: no {what} part overlaps the Stadium's rows outside the opening's span "
                                     f"({len(outside_span)} drum parts do: {sorted(outside_span)[:STADIUM_LIST]})"),
            (True, f"INFO {key}: {len(listed)} Stadium parts inside the opening's span overlap the {what} (the drum's "
                   f"parts across the joint, s2's to open): {listed[:STADIUM_LIST]}"
                   + (" ..." if len(listed) > STADIUM_LIST else ""))]


def check_production(view, plan, mine, production, what="lobby"):
    """No `what` part overlaps a Production row (s3's rig, compounds and the rest)."""
    parts = production[0]
    hit = sorted({parts[s][2] + " " + parts[s][3] for _, s in _section_hits(view, mine, production)})
    return [(len(parts) > 0 and len(hit) == 0,
             f"{plan['key']}: no {what} part overlaps the Production rows ({len(parts)} rows; {len(hit)} do: "
             f"{hit[:STADIUM_LIST]})")]


# ---------------------------------------------------------------------------------------------------- self-overlap
def _run_corners(plan):
    """The corners where the glazing runs and the cove turn: the ring glass's, the end runs', the hall's drum side and
    the neck walls' ends."""
    out = list(plan["glass"].poly) + list(plan["clerestory"])
    for run in plan["end_glass"]:
        out += run
    for a, b in plan["neck_walls"]:
        out += [a, b]
    return out


def _shared(fa, fb):
    """The plan region two convex CCW footprints share."""
    out = fa
    n = len(fb)
    for k in range(n):
        a, b = fb[k], fb[(k + 1) % n]
        e = vsub(b, a)
        if vlen(e) < EPS:
            continue
        nrm = (-e[1], e[0])
        out = clip(out, nrm, vdot(nrm, a))
        if len(out) == 0:
            return []
    return out


def _allowed(view, i, j, corners):
    """The intended contact two overlapping lobby parts make (ALLOW_CORNER, ALLOW_ASSEMBLY), or None."""
    ri, rj = _role(view, i), _role(view, j)
    if ri == rj and ri in ASSEMBLY_ROLES and _source(view, i) == _source(view, j):
        return ALLOW_ASSEMBLY
    if not any(ri in fam and rj in fam for fam in CORNER_FAMILIES):
        return None
    region = _shared(_foot(view, i), _foot(view, j))
    if len(region) == 0:
        return None
    mid = (sum(p[0] for p in region) / len(region), sum(p[1] for p in region) / len(region))
    turn = math.radians(abs((view.col(i, "yaw") - view.col(j, "yaw")) % 180.0 - 90.0))   # 90 less their angle
    reach = JOINT_R / max(math.sin(turn), math.cos(turn))
    return ALLOW_CORNER if min(vlen(vsub(q, mid)) for q in corners) <= reach else None


def _self_pairs(view, parts):
    """Every pair of the parts overlapping by more than SET (z ranges and plan footprints), each once."""
    grid = {}
    for i in parts:
        a = view.aabb(i)
        for gx in range(int(a[0] // SELF_CELL), int(a[3] // SELF_CELL) + 1):
            for gy in range(int(a[1] // SELF_CELL), int(a[4] // SELF_CELL) + 1):
                grid.setdefault((gx, gy), []).append(i)
    seen = set()
    out = []
    for items in grid.values():
        for x, i in enumerate(items):
            for j in items[x + 1:]:
                pair = (min(i, j), max(i, j))
                if pair in seen:
                    continue
                seen.add(pair)
                if not _boxes_meet(view.aabb(i), view.aabb(j)):
                    continue
                fi, fj = _foot(view, i), _foot(view, j)
                if len(fi) >= 3 and len(fj) >= 3 and overlap(fi, fj, SET):
                    out.append(pair)
    return sorted(out)


def check_self(view, plan, mine):
    """No two of the lobby's non-decor parts overlap, but for the intended contacts (ALLOW_CORNER, ALLOW_ASSEMBLY)."""
    solid = [i for i in mine if SR.FLAG_DECOR not in view.col(i, "flags")]
    corners = _run_corners(plan)
    allowed = {ALLOW_CORNER: 0, ALLOW_ASSEMBLY: 0}
    bad = {}
    for i, j in _self_pairs(view, solid):
        kind = _allowed(view, i, j, corners)
        if kind is None:
            what = " / ".join(sorted((_role(view, i) + " " + view.names.get(i, ""),
                                      _role(view, j) + " " + view.names.get(j, ""))))
            bad[what] = bad.get(what, 0) + 1
        else:
            allowed[kind] += 1
    return [(len(solid) > 0 and len(bad) == 0,
             f"{plan['key']}: no two of the lobby's {len(solid)} non-decor parts overlap, but {allowed[ALLOW_CORNER]} "
             f"{ALLOW_CORNER} of the glazing and cove runs and {allowed[ALLOW_ASSEMBLY]} {ALLOW_ASSEMBLY} of a "
             f"planter, the desk or the lift lobby ({sum(bad.values())} others: {sorted(bad.items())[:STADIUM_LIST]})")]


# ---------------------------------------------------------------------------------------------------- routes, aisles
def _zone_poly(zone):
    return [(zone["x0"], zone["y0"]), (zone["x1"], zone["y0"]), (zone["x1"], zone["y1"]), (zone["x0"], zone["y1"])]


def check_routes(ctx, view, plan, lay, site, heads, mine, stair_foot):
    key, z = plan["key"], plan["z"]
    half = CLEAR_PRIMARY / 2
    step = DP.DESIGN_ROUTE_CELL
    extra = DP.blocks(site) + [(heads[h]["poly"], z["floor_bottom"], z["floor_top"] + AVATAR_H)
                               for h in (DP.HEAD_STAIR, DP.HEAD_SHAFT)]
    grid, x0, y0 = region_free_grid(view, [plan["lobby"]], z["floor_top"], half + step, step, extra)
    points = dict(DP.route_points(plan, lay), **DP.head_route_points(plan, heads), **{ROUTE_STAIR: stair_foot})
    wide = reach(grid, x0, y0, points[DP.ROUTE_STREET], half, step)
    out = [(cell(x0, y0, p, step) in wide, f"{key}: a {CLEAR_PRIMARY}-wide route from the street door to {name} "
                                           f"({step} grid)")
           for name, p in points.items() if name != DP.ROUTE_STREET]
    walk = reach(grid, x0, y0, points[DP.ROUTE_STREET], AGENT_R, step)
    seats = [i for i in mine if SR.FLAG_SEAT in view.col(i, "flags")]
    near = CHAIR_DEPTH / 2 + AGENT_R + 2 * step
    span = int(near / step) + 1
    lost = 0
    for i in seats:
        c = view.aabb(i)
        ci, cj = cell(x0, y0, ((c[0] + c[3]) / 2, (c[1] + c[4]) / 2), step)
        if not any((a, b) in walk and math.hypot(a - ci, b - cj) * step <= near
                   for a in range(ci - span, ci + span + 1) for b in range(cj - span, cj + span + 1)):
            lost += 1
    out.append((len(seats) > 0 and lost == 0, f"{key}: {len(seats) - lost} of {len(seats)} seats reachable"))
    return out


def _pieces(view, parts):
    """{sourceId: [part]} over the parts."""
    out = {}
    for i in parts:
        m = view.col(i, "meta")
        if m != 0:
            out.setdefault(view.metas[m - 1][0], []).append(i)
    return out


def check_aisles(view, plan, site, zone, mine):
    key = plan["key"]
    pieces = _pieces(view, mine)
    groups = {s: ps for s, ps in pieces.items() if ROLE["seating"] in s}
    standing = [i for i in mine if SR.FLAG_DECOR not in view.col(i, "flags") and view.aabb(i)[5] > STAND_Z
                and view.aabb(i)[2] < AVATAR_H and _role(view, i) != ROLE["floor"]]
    blocks = [poly for poly, _, _ in DP.blocks(site)] + [_zone_poly(zone)]
    worst = math.inf
    for s, ps in groups.items():
        g = ccw(hull([(p[0], p[1]) for i in ps for p in view.corners(i)]))
        own = set(ps)
        gx0, gy0 = min(p[0] for p in g), min(p[1] for p in g)
        gx1, gy1 = max(p[0] for p in g), max(p[1] for p in g)
        for i in standing:
            if i in own:
                continue
            a = view.aabb(i)
            if a[0] > gx1 + CLEAR_AISLE or a[3] < gx0 - CLEAR_AISLE or a[1] > gy1 + CLEAR_AISLE or \
                    a[4] < gy0 - CLEAR_AISLE:
                continue
            worst = min(worst, DL.clearance(g, _foot(view, i)))
        for b in blocks:
            worst = min(worst, DL.clearance(g, b))
    return [(len(groups) >= 2 and worst >= CLEAR_AISLE - SET,
             f"{key}: {len(groups)} seating groups floating, at least {worst:.2f} from every other standing part, "
             f"column, jamb and s5's zone (CLEAR_AISLE {CLEAR_AISLE})")]


def check_zone(ctx, view, plan, lay, site, zone, heads, mine):
    key = plan["key"]
    poly = _zone_poly(zone)
    holes = [heads[h]["poly"] for h in (DP.HEAD_STAIR, DP.HEAD_SHAFT)]
    room = ccw(DL.offset(plan["base"], -CLEAR_AISLE))
    keep = [DP.core_poly(lay)] + [b for b, _, _ in DP.blocks(site)]
    least = min(DL.clearance(poly, b) for b in keep)
    f = plan["frame"]
    axis = min(abs(f.uv(p)[1]) for p in poly)
    crosses = min(f.uv(p)[1] for p in poly) < 0 < max(f.uv(p)[1] for p in poly)
    in_it = [i for i in mine if _role(view, i) not in (ROLE["floor"],) + HEAD_PARTS
             and hits_poly(view, i, poly, plan["z"]["floor_top"], plan["z"]["floor_top"] + AVATAR_H)]
    floor = [i for i in mine if _role(view, i) == ROLE["floor"]]
    pts = [(zone["x0"] + (zone["x1"] - zone["x0"]) * (a + 0.5) / ZONE_SAMPLES,
            zone["y0"] + (zone["y1"] - zone["y0"]) * (b + 0.5) / ZONE_SAMPLES)
           for a in range(ZONE_SAMPLES) for b in range(ZONE_SAMPLES)]
    pts = [p for p in pts if not any(DL.inside(ccw(DL.offset(h, SET)), p) for h in holes)]
    got = _covered(view, floor, pts)
    along = [f.uv(p)[0] for p in poly]
    return [(all(inside(room, p) for p in poly) and least >= CLEAR_PRIMARY - SET and not crosses
             and axis >= CLEAR_PRIMARY - SET and max(along) <= 0.0,
             f"{key}: s5's arrival zone x {zone['x0']:.1f} to {zone['x1']:.1f}, y {zone['y0']:.1f} to "
             f"{zone['y1']:.1f}: in the base, {least:.2f} off the core, columns and jambs, {axis:.2f} off the axis, "
             f"along {min(along):.1f} to {max(along):.1f} (the drum side)"),
            (len(in_it) == 0 and got == len(pts),
             f"{key}: s5's arrival zone open: {len(in_it)} parts but the heads' standing in it, the floor whole over "
             f"it outside the heads ({got} of {len(pts)} points)")]


# ---------------------------------------------------------------------------------------------------- the heads
def _quad_samples(poly, n=ZONE_SAMPLES):
    """n by n points over a convex quad, its edges included (bilinear in its corners)."""
    a, b, c, d = poly
    out = []
    for i in range(n):
        for j in range(n):
            s, t = i / (n - 1), j / (n - 1)
            out.append(tuple((1 - s) * (1 - t) * a[k] + s * (1 - t) * b[k] + s * t * c[k] + (1 - s) * t * d[k]
                             for k in (0, 1)))
    return out


def _edge_samples(p, q, n=ZONE_SAMPLES):
    """n points along p..q, at the middles of its n equal stretches."""
    return [(p[0] + (q[0] - p[0]) * (k + 0.5) / n, p[1] + (q[1] - p[1]) * (k + 0.5) / n) for k in range(n)]


def _covering(view, parts, p):
    """The parts whose plan footprint holds p."""
    out = []
    for i in parts:
        a = view.aabb(i)
        if a[0] <= p[0] <= a[3] and a[1] <= p[1] <= a[4] and inside(_foot(view, i), p):
            out.append(i)
    return out


def _hole(view, plan, poly, other, floor, mine, allowed, what):
    """One of the floor's holes: no floor SET inside it, the floor SET outside it (where the lobby has floor and no
    other hole is), nothing but the allowed roles in its prism from the floor's bottom to AVATAR_H over its top."""
    z = plan["z"]
    inner = _quad_samples(ccw(DL.offset(poly, -SET)))
    holes = [ccw(DL.offset(h, SET)) for h in other]
    ring = ccw(DL.offset(poly, SET))
    outer = [p for k in range(len(ring)) for p in _edge_samples(ring[k], ring[(k + 1) % len(ring)])
             if contains([plan["lobby"]], p) and not any(DL.inside(h, p) for h in holes)]
    in_floor = _covered(view, floor, inner)
    round_it = _covered(view, floor, outer)
    others = [i for i in mine if _role(view, i) not in allowed
              and hits_poly(view, i, ccw(poly), z["floor_bottom"], z["floor_top"] + AVATAR_H)]
    return [(in_floor == 0 and round_it == len(outer) and len(others) == 0,
             f"{plan['key']}: {what}: no floor inside ({in_floor} of {len(inner)} points covered), the floor round it "
             f"({round_it} of {len(outer)}), {len(others)} other parts in it")]


def _guard_runs(stair):
    """The guard's centre lines (the stair's guard), edge by edge: (guarded, p, q) in the stair's frame: the axis side
    to the arrival end's line, the outer side to the opening's line, the drum end, the arrival end to the top flight,
    and the arrival, open."""
    u1 = stair["rect"][1]
    ua, ub, va, vb = stair["guard"]
    v_in, v_out = (va, vb) if stair["side"] > 0 else (vb, va)
    arrival_v, out_v = stair["arrivalV"]
    return [(True, (ua, v_in), (ub, v_in)), (True, (ua, v_out), (u1, v_out)), (True, (ua, va), (ua, vb)),
            (True, (ub, v_in), (ub, arrival_v)), (False, (ub, arrival_v), (ub, out_v))]


def _arrival_floor(view, plan, stair, floor):
    """The floor reaching the opening's line along the arrival: points SET past it covered, so no gap over SET is
    left behind the top flight's last nosing."""
    f = plan["frame"]
    u1 = stair["rect"][1]
    arrival_v, out_v = stair["arrivalV"]
    pts = [f.plan(*uv) for uv in _edge_samples((u1 + SET, arrival_v), (u1 + SET, out_v))]
    got = _covered(view, floor, pts)
    return [(got == len(pts), f"{plan['key']}: the floor reaches the stair's arrival edge (the opening's line, no wall "
                              f"there): {got} of {len(pts)} points SET {SET} past it covered")]


def _guard_check(view, plan, stair, mine):
    """A guard part BALUSTRADE_H high over every sample of the wall's centre line but the arrival; nothing standing
    over the arrival's."""
    f, z = plan["frame"], stair["z"]
    guard = [i for i in mine if _role(view, i) == HEAD_GUARD and view.aabb(i)[5] >= z + BALUSTRADE_H - SET]
    standing = [i for i in mine if view.aabb(i)[5] > z + STAND_Z and view.aabb(i)[2] < z + AVATAR_H]
    lost, open_hit, n_g, n_o = 0, 0, 0, 0
    for guarded, p, q in _guard_runs(stair):
        for uv in _edge_samples(p, q):
            pt = f.plan(*uv)
            if guarded:
                n_g += 1
                lost += len(_covering(view, guard, pt)) == 0
            else:
                n_o += 1
                open_hit += len(_covering(view, standing, pt)) > 0
    return [(lost == 0 and open_hit == 0 and n_g > 0 and n_o > 0,
             f"{plan['key']}: the stair's guard over {n_g - lost} of {n_g} points of its wall but the arrival, at "
             f"least BALUSTRADE_H {BALUSTRADE_H} high; the arrival open ({open_hit} of {n_o} points under a part)")]


def _shaft_check(view, plan, shaft, mine):
    """The shaft's walls round its centre line to the hall's ceiling, the door's two leaves on its door side (the
    house's service lift door), nothing at all inside its walls."""
    z, top = shaft["z"], plan["z"]["ceiling"]
    walls = [i for i in mine if _role(view, i) == HEAD_SHAFT and view.aabb(i)[5] >= top - SET]
    leaves = [i for i in mine if _role(view, i) == HEAD_DOOR and view.names.get(i) == DP.SERVICE_DOOR_NAME]
    mid = ccw(DL.offset(shaft["poly"], -shaft["wallT"] / 2))
    door = shaft["door"]
    pts = [p for k in range(len(mid)) for p in _edge_samples(mid[k], mid[(k + 1) % len(mid)])]
    lost = sum(1 for p in pts if len(_covering(view, walls, p)) == 0)
    x_face = shaft["face"][0][0]
    on_side = all(abs((view.aabb(i)[0] + view.aabb(i)[3]) / 2 - (x_face - shaft["doorX"] * shaft["wallT"] / 2))
                  <= shaft["wallT"] / 2 for i in leaves)
    span = (max(view.aabb(i)[4] for i in leaves) - min(view.aabb(i)[1] for i in leaves)) if leaves else 0.0
    high = {round(view.aabb(i)[5] - view.aabb(i)[2], 3) for i in leaves}
    clear = ccw(DL.offset(shaft["poly"], -shaft["wallT"]))
    inside_it = [i for i in mine if hits_poly(view, i, clear, z - SET, top)]
    ok = lost == 0 and len(leaves) == 2 and on_side and abs(span - vlen(vsub(door[1], door[0]))) <= SET \
        and high == {DP.SERVICE_DOOR_H} and len(inside_it) == 0
    return [(ok, f"{plan['key']}: the service lift's walls round {len(pts) - lost} of {len(pts)} points of its centre "
                 f"line to the ceiling; {len(leaves)} {DP.SERVICE_DOOR_NAME} leaves on its door side (plan x "
                 f"{shaft['doorX']:+d}), "
                 f"{span:.2f} wide, {sorted(high)} high (SERVICE_DOOR_W {DP.SERVICE_DOOR_W}, SERVICE_DOOR_H "
                 f"{DP.SERVICE_DOOR_H}); {len(inside_it)} parts inside its walls")]


def check_heads(view, plan, heads, row, mine):
    z = plan["z"]
    st, sh, la = heads[DP.HEAD_STAIR], heads[DP.HEAD_SHAFT], heads[DP.HEAD_LANDING]
    flush = [abs(r["z"] - z["floor_top"]) <= EPS for r in (heads, st, sh, la)]
    out = [(row == DP.heads_row(heads) and all(flush),
            f"{plan['key']}: the BelowHeads row is below_heads(ctx, tower)'s, every record flush with the floor's "
            f"top z {z['floor_top']:.3f} ({flush})")]
    floor = [i for i in mine if _role(view, i) == ROLE["floor"]]
    out += _hole(view, plan, st["poly"], [sh["poly"]], floor, mine, (HEAD_GUARD,), "the stair's cut")
    out += _hole(view, plan, sh["poly"], [st["poly"]], floor, mine, (HEAD_SHAFT, HEAD_DOOR), "the shaft")
    out += _arrival_floor(view, plan, st, floor)
    out += _guard_check(view, plan, st, mine) + _shaft_check(view, plan, sh, mine)
    inner = _quad_samples(ccw(DL.offset(la["poly"], -SET)))
    got = _covered(view, floor, inner)
    standing = [i for i in mine if hits_poly(view, i, la["poly"], z["floor_top"], z["floor_top"] + AVATAR_H)]
    out.append((got == len(inner) and len(standing) == 0,
                f"{plan['key']}: the service lift's landing floored ({got} of {len(inner)} points) and clear "
                f"({len(standing)} parts in it)"))
    return out


# ---------------------------------------------------------------------------------------------------- the ends
def check_band_ends(view, plan, mine):
    """b3 (b1's measure): at each end the foot band stops END_GAP short of the end run, within GAP_TOL: the least plan
    clearance from a foot band part to that end's panes, transoms and mullions standing in its z range (the built
    neck_glass parts on end_run_parts' polygons) is END_GAP where the run stands beside the band; where the run starts
    at the ring's glass and runs away from it (the band never reaches it), the band stops END_GAP short of the end
    line instead and the run is farther."""
    key = plan["key"]
    foot = [i for i in mine if _role(view, i) == ROLE["foot"]]
    glass = [i for i in mine if _role(view, i) == ROLE["neck_glass"]]
    line = ccw(plan["end_line"])
    out = []
    for n, parts in enumerate(DP.end_run_parts(plan), start=1):
        run = sorted({i for i in glass for _, poly, z0, z1 in parts if hits_poly(view, i, poly, z0, z1)})
        least = math.inf
        for f in foot:
            fa = view.aabb(f)
            for r in run:
                ra = view.aabb(r)
                if fa[2] < ra[5] - SET and ra[2] < fa[5] - SET:
                    least = min(least, DL.clearance(_foot(view, f), _foot(view, r)))
        ends = [i for i in foot if any(DL.clearance(_foot(view, i), _foot(view, r)) < DP.end_glazing() + DP.END_GAP
                                       for r in run)]
        to_line = min((DL.clearance(_foot(view, i), line) for i in ends), default=math.inf)
        exact = abs(least - DP.END_GAP) <= GAP_TOL or abs(to_line - DP.END_GAP) <= GAP_TOL
        out.append((len(run) > 0 and least >= DP.END_GAP - GAP_TOL and exact,
                    f"{key}: end {n}: the foot band {least:.4f} short of the end run's {len(run)} parts, its end "
                    f"{to_line:.4f} past the end line (END_GAP {DP.END_GAP} to one of them, within {GAP_TOL})"))
    return out


# ---------------------------------------------------------------------------------------------------- the rest
def check_terrace(view, plan, mine, tables):
    key = plan["key"]
    z = plan["z"]["terrace"]
    roof = [i for i in mine if _role(view, i) == ROLE["roof"]]
    flat = all(abs(view.aabb(i)[5] - z) <= SET for i in roof)
    above = [i for i in mine if view.aabb(i)[5] > z + SET and any(contains([plan["band"]], p[:2])
                                                                   for p in view.corners(i))]
    row = tables.get(KEY_TERRACES, {}).get(key)
    ok_row = row is not None and row["z"] == z and len(row["outline"]) >= 3 and len(row["ends"]) == 2
    return [(len(roof) > 0 and flat and len(above) == 0 and ok_row,
             f"{key}: the ring's roof flat at TERRACE_Z {z} ({len(roof)} parts), nothing on it ({len(above)}), its "
             f"Terraces row")]


def check_counts(view, lobby, key):
    parts = view.under(lobby)
    per_model = {}
    for i in parts:
        per_model[view.col(i, "model")] = per_model.get(view.col(i, "model"), 0) + 1
    detail = ", ".join("%s %d" % (view.models[m - 1][MCOL["name"]], n) for m, n in sorted(per_model.items()))
    return [(all(n <= ST.CHUNK_CAP for n in per_model.values()),
             f"{key}: {len(parts)} parts in the lobby, every model within {ST.CHUNK_CAP}: {detail}")]


def check_ring(view, plan, lobby, mine):
    """Brief 56 item 8: the ring's frame as seoul_towers_ring_plan plans it: the piers and the louvres between them
    (each built louvre on a planned spot, none on a pier), the beam's cap at the terrace's floor with its oak under
    it, the Ring model and each RingFrame chunk within CHUNK_CAP, and the frame's part count."""
    key = plan["key"]
    piers = RGP.pier_spots(plan)
    spots = RGP.louvre_spots(plan, piers)
    names = {}
    for i in mine:
        names.setdefault(view.names.get(i, ""), []).append(i)
    louvres = names.get(TRING.NAMES[TRING.LOUVRE], [])
    built = [((view.aabb(i)[0] + view.aabb(i)[3]) / 2, (view.aabb(i)[1] + view.aabb(i)[4]) / 2) for i in louvres]
    placed = all(min(vlen(vsub(c, p)) for p, _, _ in spots) <= SET for c in built) if len(spots) > 0 else False
    on_pier = [c for c in built for p in piers if 0.0 <= vdot(vsub(p.at, c), p.n) <= RGP.PIER_D
               and abs(vdot(vsub(c, p.at), p.t)) < RGP.PIER_W / 2]
    _, oak_top, top = RGP.beam_z(plan)
    caps = names.get(TRING.NAMES["beam_cap"], [])
    oak = names.get(TRING.NAMES[TRING.BEAM], [])
    capped = len(caps) > 0 and all(abs(view.aabb(i)[5] - top) <= SET for i in caps)
    under = all(view.aabb(i)[5] <= oak_top + SET for i in oak)
    per_model = {}
    for i in mine:
        name = view.models[view.col(i, "model") - 1][MCOL["name"]]
        if name == M_RING or name.startswith(TRING.M_FRAME):
            per_model[name] = per_model.get(name, 0) + 1
    frame = sum(n for name, n in per_model.items() if name != M_RING)
    piers_built = len(names.get(RING_PIER_OAK, [])) // RING_OAK_PER_PIER
    detail = ", ".join("%s %d" % kv for kv in sorted(per_model.items()))
    return [(piers_built == len(piers) and len(louvres) == len(spots) and placed and len(on_pier) == 0,
             f"{key}: the ring's {piers_built} piers ({len(piers)} planned) and {len(louvres)} louvres between them "
             f"({len(spots)} planned, {len(on_pier)} on a pier)"),
            (capped and under, f"{key}: the ring beam's {len(caps)} cap pieces topped at the terrace's floor "
                               f"{top}, its {len(oak)} oak lengths under them"),
            (all(n <= ST.CHUNK_CAP for n in per_model.values()),
             f"{key}: the ring's frame {frame} parts, every Ring model within {ST.CHUNK_CAP}: {detail}")]


def check_entrance(plan):
    """The street door on the tower's far side from the drum: its outward normal pointing away from the drum's centre,
    its middle farther from it than the tower's centre."""
    at, nrm, root = plan["entrance_at"], plan["entrance_normal"], plan["root"]
    away = vdot(nrm, vunit(vsub(at, root)))
    farther = vlen(vsub(at, root)) - vlen(vsub(plan["centre"], root))
    return [(away > 0 and farther > 0, f"{plan['key']}: the street door faces away from the drum (its normal "
                                       f"{away:.2f} along the way out from the drum's centre, {farther:.1f} farther "
                                       f"out than the tower's centre)")]


def check_approach(view, plan, lobby, tables):
    """Nothing of the section's but the lobby's own stands under the street door's canopy."""
    ops = tables.get(KEY_OPENINGS, {}).get(plan["key"], [])
    polys = [ccw([(p["x"], p["y"]) for p in o["poly"]]) for o in ops if o["kind"] == KIND_ENTRANCE]
    mine = set(view.under(lobby))
    hit = [i for i in range(1, len(view.parts) + 1) if i not in mine and polys
           and hits_poly(view, i, polys[0], STAND_Z, LOBBY_H + CANOPY_T)]
    return [(len(polys) == 1 and len(hit) == 0, f"{plan['key']}: the street door's approach under the canopy clear "
                                                f"of other parts ({len(hit)} there)")]


def checks(ctx, view, tables, tower, site, sections, names_signs):
    key = tower["key"]
    model = view.model_named(key, 0)
    lobby = view.model_named(M_LOBBY, model)
    zone = tables.get(KEY_ARRIVALS, {}).get(key)
    row = tables.get(DP.KEY_BELOW_HEADS, {}).get(key)
    if lobby == 0 or zone is None or row is None:
        return [(False, f"{key}: no design lobby model, Arrivals row or BelowHeads row")]
    plan = DP.design_plan(ctx, tower)
    lay = lift_layout(ctx, tower)
    mine_site = DP.near(site, plan)
    mine = view.under(lobby)
    heads = DP.below_heads(ctx, tower, site)
    out = check_lifts(ctx, view, tables, tower, lobby)
    out += check_seam(view, plan, mine)
    out += check_rig(view, plan, mine, site)
    out += check_site(view, plan, mine, mine_site)
    if DP.SECTION_STADIUM in sections:
        out += check_stadium(ctx, view, plan, mine, sections[DP.SECTION_STADIUM])
    if DP.SECTION_PRODUCTION in sections:
        out += check_production(view, plan, mine, sections[DP.SECTION_PRODUCTION])
    out += check_self(view, plan, mine)
    import seoul_towers_terrace as TB             # lazily: it loads seoul_towers_lobby, which imports this module
    import seoul_towers_terrace_checks as TC
    spots = DP.fitout_spots(plan, lay, DP.arrival_zone(heads), mine_site)
    st = TB.stair_plan(ctx, tower, plan, lay, DP.arrival_zone(heads), mine_site, spots)
    out += check_routes(ctx, view, plan, lay, mine_site, heads, mine, st.foot_at)
    out += check_aisles(view, plan, mine_site, zone, mine)
    out += check_zone(ctx, view, plan, lay, mine_site, zone, heads, mine)
    out += check_heads(view, plan, heads, row, mine)
    if plan["kit"]:   # a kit tower's collar stands where the foot ring was: no band, ring roof, ring or street door
        out.append((True, KIT_RING_NOTE % key))
    else:
        out += check_band_ends(view, plan, mine)
        out += check_terrace(view, plan, mine, tables)
        out += check_ring(view, plan, lobby, mine)
        out += check_entrance(plan)
        out += check_approach(view, plan, lobby, tables)
    out += check_counts(view, lobby, key)
    out += names_signs(view, lobby, key)
    out += TC.checks(ctx, view, tables, tower, plan, lay, mine_site, st)
    terrace = TC.terrace_parts(view, tower)
    if DP.SECTION_STADIUM in sections:
        out += check_stadium(ctx, view, plan, terrace, sections[DP.SECTION_STADIUM], what=T.M_TERRACE)
    if DP.SECTION_PRODUCTION in sections:
        out += check_production(view, plan, terrace, sections[DP.SECTION_PRODUCTION], what=T.M_TERRACE)
    return out


def section_checks(ctx, tables, towers, names_signs):
    """checks() for every design tower among towers; the Stadium's and Production's rows and the site read once. A
    section that has not run (a Towers-only run, such as seoul_towers_test's) is skipped with a NOTE line: that run
    can't check the lobby against its rows (check_stadium, check_production); the rig and the jambs it still checks
    (site_obstacles reads no section)."""
    design = [t for t in towers if t["source"] == TL.DESIGN]
    if len(design) == 0:
        return []
    view = View(tables)
    site = DP.site_obstacles(ctx)
    keys = (DP.SECTION_STADIUM, DP.SECTION_PRODUCTION)
    sections = {key: section_parts(ctx, key) for key in keys if key in ctx.tables}
    out = [(True, f"NOTE the design lobbies: section {key} has not run, so its rows' overlap check is skipped")
           for key in keys if key not in sections]
    for tower in design:
        out += checks(ctx, view, tables, tower, site, sections, names_signs)
    return out
