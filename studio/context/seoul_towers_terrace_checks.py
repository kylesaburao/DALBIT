#!/usr/bin/env python3
"""The terrace on the collar's top and its hall, their checks (brief 60's later answers; answers 96 to 98, 105 to 107
and 117 kept): seoul_towers_lobby_design_checks.checks runs checks() here for every design tower, over the Towers
section's tables (decoded through seoul_towers_layout.View). Per tower:
- the Terrace Lifts row: its path Towers.<Key>.Terrace.LiftLobby, Kit's storey (5층 테라스 TERRACE) and answer 67's
  storey at its z the same, the Lobby row's wall values (b3: one wall for the bank), b3's doors, voids, clear floor and
  bare lift wall at the ledge's z;
- the ledge: at the collar's top (the drum's top, seoul_stadium_dims.DRUM_TOP), its outer edge LEDGE_W out from the
  face all round;
- the ends: the roof's underside TERRACE_HEADROOM or more over the ledge along each end's cross-section;
- the guard continuous from the face along end 0's ray, round the collar's edge and back along end 1's ray to the face
  (but where it breaks round a rig envelope), its rail's top GUARD_H over the ledge;
- nothing of the terrace past an end's ray;
- a CLEAR_PRIMARY walk from each door's lane to both ends, or to a kit tower's fin or pilaster where one stands across
  the walk that way (seoul_towers_terrace_plan.fins, reach_span), and every seat reachable (Kit.House.AgentRadius);
  each door's lane clear; a CLEAR_PRIMARY route in the hall from each door and from the stair's head to the lift
  hall's mouth;
- the open stair (answer 97, the director's answer (a)): its parts under Terrace.Stair, two equal flights of the kit's
  risers from the lobby's floor to the ledge's z, and AVATAR_H clear over every tread and the landing of every part
  but the stair's own (the wells through the lobby's ceiling and the hall's floor);
- answer 107: trees TREE_MIN to TREE_MAX apart along the bays, BENCHES_MIN to BENCHES_MAX benches with their Seats, each
  set back (CLEAR_AISLE and more off the skin's glass behind it, FLOAT_GAP off the face), bollards lit;
- answer 117: no terrace part in s3's rig envelopes;
- no two solids of the terrace and the lobby overlapping (seoul_stadium_checks.solids, exact), but one assembly's own
  pieces (the same sourceId: a tree, a bench, a lift landing);
- the chunk caps, the Terraces row's doors.

API
    checks(ctx, view, tables, tower, plan, lay, site, st) -> [(passed, message)]: st the stair's spot
        (seoul_towers_terrace.stair_plan)
    terrace_parts(view, tower) -> the Terrace model's parts

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_stadium_dims as SDIMS  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towerkit_stair as KS  # noqa: E402
import seoul_towers_terrace as T  # noqa: E402
import seoul_towers_terrace_hall as TH  # noqa: E402
import seoul_towers_terrace_ledge as LG  # noqa: E402
import seoul_towers_terrace_names as TN  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AGENT_R, AVATAR_H, CHAIR_DEPTH, CLEAR_AISLE, CLEAR_PRIMARY, FLOOR_LOBBY, KEY_LIFTS, KEY_TERRACES, M_LIFT, M_LOBBY,
    MCOL, PATH_ROOT, PATH_SEP, SET, STAND_Z, Chain, ccw, cell, hull, inside, reach, region_free_grid)
from seoul_towers_lift import TERRACE_STOREY, check_clear, check_doors, check_wall, lift_layout, storey  # noqa: E402

WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")   # b3: the same on every row
COVER_STEP = 1.0               # studs: the guard's continuity samples along its line
LIST = 8                       # offenders listed in a message, at most
DOOR_KEYS = ("x", "y", "tx", "ty", "nx", "ny", "width", "z0", "z1", "facet", "cut")   # a Terraces row's door
EDGE_ROLES = ("guard", "planter", "bed", "tree", "bench", "bollard")   # the ledge's own pieces


def _role(view, i):
    m = view.col(i, "meta")
    return view.metas[m - 1][2] if m != 0 else ""


def _source(view, i):
    m = view.col(i, "meta")
    return view.metas[m - 1][0] if m != 0 else ""


def _foot(view, i):
    return ccw(hull([(p[0], p[1]) for p in view.corners(i)]))


def terrace_parts(view, tower):
    model = view.model_named(tower["key"], 0)
    terrace = view.model_named(T.M_TERRACE, model)
    return view.under(terrace) if terrace != 0 else []


# ---------------------------------------------------------------------------------------------------- lifts
def check_lifts(ctx, view, tables, tower, led):
    key = tower["key"]
    rows = tables.get(KEY_LIFTS, {}).get(key, {})
    row, lobby = rows.get(T.FLOOR_TERRACE), rows.get(FLOOR_LOBBY)
    path = PATH_SEP.join([PATH_ROOT, key, T.M_TERRACE, M_LIFT])
    lift = view.model_named(M_LIFT, view.model_named(T.M_TERRACE, view.model_named(key, 0)))
    ok = row is not None and lobby is not None and lift != 0 and row["path"] == path
    out = [(ok and row["storey"] == TERRACE_STOREY == storey(led.z) and row["z"] == led.z,
            f"{key}: {path} and its Lifts row, storey {row['storey'] if row else None} (Kit's {TERRACE_STOREY}, "
            f"answer 67's {storey(led.z)} at z {led.z})")]
    if not ok:
        return out
    lay = lift_layout(ctx, tower)
    out += check_doors(view, lift, lay, row["z"], key) + check_clear(view, lay, row["z"], key)
    out += check_wall(view, lift, lay, row["z"], key)
    differ = [f for f in WALL_FIELDS if row[f] != lobby[f]]
    out.append((len(differ) == 0, f"{key}: the Terrace row's {', '.join(WALL_FIELDS)} as the Lobby row's "
                                  f"(differing: {differ})"))
    return out


# ---------------------------------------------------------------------------------------------------- the ledge
def check_ledge(ctx, led, underside):
    key = led.key
    top = ctx.z(SDIMS.DRUM_TOP)
    widths = LG.widths(led)
    heads = [LG.least_headroom(e, led.z, underside) for e in led.ends]
    return [(abs(led.z - top) <= SET, f"{key}: the ledge at z {led.z:.2f}, the collar's top (the drum's top, "
                                      f"{top:.2f})"),
            (all(abs(w - TP.LEDGE_W) <= SET for w in widths),
             f"{key}: the ledge {min(widths):.3f} to {max(widths):.3f} wide square to the face's {len(widths)} edges "
             f"(LEDGE_W {TP.LEDGE_W})"),
            (all(h >= LG.TERRACE_HEADROOM for h in heads),
             f"{key}: the roof's underside over the ends {', '.join('%.2f' % h for h in heads)} over the ledge "
             f"(at ends {', '.join('%.3f' % e.deg for e in led.ends)} degrees; at least {LG.TERRACE_HEADROOM})")]


def check_guard(view, led, parts, keep):
    key = led.key
    guard = [i for i in parts if _role(view, i) == T.ROLE["guard"]]
    runs = TP.rail_runs(led, keep)
    z = led.z + TP.SHOE_H / 2
    feet = [(_foot(view, i), view.aabb(i)) for i in guard if view.aabb(i)[2] < z < view.aabb(i)[5]]
    samples = missed = 0
    for run in runs:
        chain = Chain(run)
        n = max(2, int(chain.length / COVER_STEP) + 1)
        for k in range(n):
            p = chain.point(chain.length * k / (n - 1))[0]
            samples += 1
            if not any(a[0] - SET <= p[0] <= a[3] + SET and a[1] - SET <= p[1] <= a[4] + SET and inside(f, p)
                       for f, a in feet):
                missed += 1
    top = max((view.aabb(i)[5] for i in guard), default=0.0)
    return [(len(runs) > 0 and missed == 0 and abs(top - (led.z + TP.GUARD_H)) <= SET,
             f"{key}: the guard continuous face to face round the collar's edge in {len(runs)} run(s) ({len(keep)} "
             f"rig keep-outs; {missed} of {samples} points uncovered), its rail's top {top:.2f} (z + GUARD_H "
             f"{led.z + TP.GUARD_H})")]


def check_ends(view, led, parts):
    """Nothing of the terrace's edge, planting or seating past an end's ray: every corner on the ledge's side of its
    nearer end's ray."""
    roles = {T.ROLE[r] for r in EDGE_ROLES}
    bad = []
    for i in parts:
        if _role(view, i) not in roles:
            continue
        if not all(led.kept(p[:2], -SET) for p in view.corners(i)):
            bad.append(i)
    return [(len(bad) == 0, f"{led.key}: nothing past the ends' rays: {len(bad)} terrace parts reach past")]


# ---------------------------------------------------------------------------------------------------- routes
def _walk_points(led, door, walls):
    """On the walk's clear middle (walk_mid): the point the door's lane meets it, and both ends: where the walk's middle
    stands half a CLEAR_PRIMARY and a route cell clear of each end planter's cut, measured square to the cut, or of the
    first wall that way (TP.reach_span)."""
    c = Chain(TP.terrace_chain(led, TP.walk_mid()))
    start = c.point(c.nearest(door["at"]))[0]
    ends = TP.terrace_chain(led, TP.walk_mid(), TP.TRIM + CLEAR_PRIMARY / 2 + DP.DESIGN_ROUTE_CELL)
    s0, s1 = TP.reach_span(c, door["at"], walls)
    return start, [ends[0] if s0 <= 0.0 else c.point(s0)[0], ends[-1] if s1 >= c.length else c.point(s1)[0]]


def _seats_lost(view, parts, walk, x0, y0, step):
    seats = [i for i in parts if SR.FLAG_SEAT in view.col(i, "flags")]
    near = CHAIR_DEPTH / 2 + TP.BENCH["d"] + AGENT_R + 2 * step
    span = int(near / step) + 1
    lost = 0
    for i in seats:
        a = view.aabb(i)
        ci, cj = cell(x0, y0, ((a[0] + a[3]) / 2, (a[1] + a[4]) / 2), step)
        if not any((p, q) in walk and math.hypot(p - ci, q - cj) * step <= near
                   for p in range(ci - span, ci + span + 1) for q in range(cj - span, cj + span + 1)):
            lost += 1
    return seats, lost


def check_walk(view, led, parts, spots, walls):
    key = led.key
    step = DP.DESIGN_ROUTE_CELL
    half = CLEAR_PRIMARY / 2
    grid, x0, y0 = region_free_grid(view, [list(led.polygon())], led.z, half + step, step)
    out = []
    walk = set()
    for d, door in enumerate(spots, start=1):
        start, ends = _walk_points(led, door, walls)
        wide = reach(grid, x0, y0, start, half, step)
        out += [(cell(x0, y0, p, step) in wide, f"{key}: a {CLEAR_PRIMARY}-wide walk from door {d} to terrace end {n} "
                                               f"(or its first fin, {len(walls)} on the ledge)")
                for n, p in enumerate(ends, start=1)]
        walk |= reach(grid, x0, y0, start, AGENT_R, step)
        lane = [i for i in parts if SR.FLAG_DECOR not in view.col(i, "flags") and _role(view, i) != T.ROLE["door"]
                and view.aabb(i)[5] > led.z + STAND_Z and view.aabb(i)[2] < led.z + AVATAR_H
                and DL.clearance(_foot(view, i), door["lane"]) == 0.0]
        out.append((len(lane) == 0, f"{key}: door {d}'s {CLEAR_PRIMARY}-wide lane across the bays clear ({len(lane)} "
                                    f"parts in it)"))
    seats, lost = _seats_lost(view, parts, walk, x0, y0, step)
    out.append((len(seats) > 0 and lost == 0, f"{key}: {len(seats) - lost} of {len(seats)} terrace seats reachable"))
    return out


def check_hall(view, led, lay, site, spots, st):
    key = led.key
    step = DP.DESIGN_ROUTE_CELL
    half = CLEAR_PRIMARY / 2
    grid, x0, y0 = region_free_grid(view, TH.hall_rings(led, lay, site, st.hall_well), led.z, half + step, step)
    mouth = (lay["x"](lay["um"] + half + step), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    wide = reach(grid, x0, y0, mouth, half, step)
    out = []
    for d, door in enumerate(spots, start=1):
        out.append((cell(x0, y0, TH.door_start(door), step) in wide,
                    f"{key}: a {CLEAR_PRIMARY}-wide route in the hall from door {d} to the lift hall"))
    out.append((cell(x0, y0, st.head, step) in wide,
                f"{key}: a {CLEAR_PRIMARY}-wide route in the hall from the stair's head to the lift hall"))
    return out


def check_stair(view, led, st, parts, lobby):
    """The open stair's parts, its flights and the headroom over its treads and landing."""
    key = led.key
    sp = st.layout
    model = view.model_named(TN.M_STAIR, view.model_named(T.M_TERRACE, view.model_named(key, 0)))
    own = set(view.under(model)) if model != 0 else set()
    rise = led.z - sp.foot_z
    n = KS.risers_for(rise)
    ok = (len(own) > 0 and sp.risers == n and abs(2 * n * sp.riser - rise) <= SET and sp.riser <= KS.STAIR_RISER
          and abs(sp.top_landing[2] - led.z) <= SET)
    out = [(ok, f"{key}: the open stair's {len(own)} parts, two flights of {sp.risers} risers of {sp.riser:.3f} from z "
                f"{sp.foot_z} to the ledge's {led.z}")]
    low = set()
    treads = sp.flight1 + sp.flight2 + [(sp.quad(sp.end, sp.land_far, *sp.outer), sp.land_z)]
    for poly, top in treads:
        for i in parts + lobby:
            if i in own or SR.FLAG_DECOR in view.col(i, "flags"):
                continue
            if _hits(view, i, poly, top + STAND_Z, top + AVATAR_H):
                low.add(i)
    out.append((len(low) == 0, f"{key}: AVATAR_H {AVATAR_H} clear over every tread and the landing ({len(low)} parts "
                               f"in it: {sorted({_role(view, i) for i in low})[:LIST]})"))
    return out


# ---------------------------------------------------------------------------------------------------- answer 107
def check_features(view, tables, led, parts, spots, keep, walls):
    key = led.key
    fe = TP.features(led, spots, keep, walls)
    b0, b1 = TP.bands()[TP.BAND_BAYS]
    mid = Chain(TP.terrace_chain(led, (b0 + b1) / 2))
    s = sorted(mid.nearest(p) for p, _ in fe[TP.TREES])
    gaps = [b - a for a, b in zip(s, s[1:])]
    face, glass = ccw(list(led.face)), TP.glass_line(led)
    feet = [foot for kind, foot in TP.footprints(fe) if kind == TP.BENCHES]
    behind = min(DL.clearance(foot, glass) for foot in feet)
    off_face = min(DL.clearance(foot, face) for foot in feet)
    seats = [i for i in parts if SR.FLAG_SEAT in view.col(i, "flags")]
    per = int(TP.BENCH["len"] // T.SKY.SEAT_PITCH)
    lit = {i for i in parts if _role(view, i) == T.ROLE["bollard"] and view.names.get(i) == T.N_BOLLARD[1]}
    lights = {row[0] for row in SR.reader(tables).decoded().get(SR.KEY_LIGHTS, [])
              if row[0] in lit and row[1] == T.LIGHT_BOLLARD}
    return [(len(gaps) > 0 and all(TP.TREE_MIN - SET <= g <= TP.TREE_MAX + SET for g in gaps),
             f"{key}: {len(fe[TP.TREES])} trees, {min(gaps, default=0):.1f} to {max(gaps, default=0):.1f} apart along "
             f"the bays (answer 107: {TP.TREE_MIN} to {TP.TREE_MAX})"),
            (TP.BENCHES_MIN <= len(fe[TP.BENCHES]) <= TP.BENCHES_MAX and len(seats) == per * len(fe[TP.BENCHES])
             and behind >= CLEAR_AISLE and off_face >= TP.FLOAT_GAP,
             f"{key}: {len(fe[TP.BENCHES])} benches ({len(seats)} Seats), each {behind:.2f} or more off the glass "
             f"behind it (CLEAR_AISLE {CLEAR_AISLE}) and {off_face:.2f} off the face (FLOAT_GAP {TP.FLOAT_GAP})"),
            (len(fe[TP.BOLLARDS]) > 0 and len(lights) == len(lit) == len(fe[TP.BOLLARDS]),
             f"{key}: {len(fe[TP.BOLLARDS])} bollards, {len(lights)} lit; {len(fe[TP.BEDS])} shrub beds")]


# ---------------------------------------------------------------------------------------------------- solids, rig
def check_rig(view, key, site, mine):
    hit = sorted({e["id"] for e in site[DP.RIG] for i in mine
                  if _hits(view, i, e["poly"], e["z0"], e["z1"])})
    return [(len(hit) == 0, f"{key}: no terrace part in s3's {len(site[DP.RIG])} rig envelopes (answer 117): "
                            f"{len(hit)} reached {hit[:LIST]}")]


def _hits(view, i, poly, z0, z1):
    a = view.aabb(i)
    if a[5] <= z0 + SET or a[2] >= z1 - SET:
        return False
    return DL.clearance(_foot(view, i), ccw(poly)) == 0.0 and _overlap_depth(_foot(view, i), ccw(poly)) > SET


def _overlap_depth(a, b):
    """The least separating-axis overlap of two convex polygons (0 when apart)."""
    best = math.inf
    for poly in (a, b):
        for k in range(len(poly)):
            p, q = poly[k], poly[(k + 1) % len(poly)]
            e = (q[0] - p[0], q[1] - p[1])
            ln = math.hypot(*e)
            if ln < SET * SET:
                continue
            ax = (-e[1] / ln, e[0] / ln)
            pa = [ax[0] * x + ax[1] * y for x, y in a]
            pb = [ax[0] * x + ax[1] * y for x, y in b]
            best = min(best, min(max(pa), max(pb)) - max(min(pa), min(pb)))
    return max(0.0, best)


def check_solids(view, key, mine, lobby):
    """No two solids overlap where one is the terrace's, but one assembly's own pieces."""
    own = set(mine)
    sel = [i for i in sorted(own | set(lobby)) if SR.FLAG_DECOR not in view.col(i, "flags")]
    rows = [view.parts[i - 1] for i in sel]
    got = SC.solids(rows, SR.corners)
    bad = {}
    for a, b, _ in got["offenders"]:
        i, j = sel[a - 1], sel[b - 1]
        if (i in own or j in own) and _source(view, i) != _source(view, j):
            what = " / ".join(sorted((_role(view, i) + " " + view.names.get(i, ""),
                                      _role(view, j) + " " + view.names.get(j, ""))))
            bad[what] = bad.get(what, 0) + 1
    return [(len(bad) == 0, f"{key}: no solid of the terrace overlaps another ({got['checked']} checked, "
                            f"{sum(bad.values())} pairs: {sorted(bad.items())[:LIST]})")]


# ---------------------------------------------------------------------------------------------------- the rest
def check_counts(view, key, parts):
    per_model = {}
    for i in parts:
        per_model[view.col(i, "model")] = per_model.get(view.col(i, "model"), 0) + 1
    detail = ", ".join("%s %d" % (view.models[m - 1][MCOL["name"]], n) for m, n in sorted(per_model.items()))
    return [(all(n <= ST.CHUNK_CAP for n in per_model.values()),
             f"{key}: {len(parts)} parts in the terrace, every model within {ST.CHUNK_CAP}: {detail}")]


def check_row(tables, led, spots):
    row = tables.get(KEY_TERRACES, {}).get(led.key, {})
    doors = row.get("doors", [])
    ok = (len(doors) == len(spots) > 0 and row.get("door") == doors[0]
          and all(set(d) == set(DOOR_KEYS) and d["z0"] == led.z for d in doors) and row.get("z") == led.z
          and len(row.get("ends", [])) == len(led.ends))
    return [(ok, f"{led.key}: the Terraces row at z {row.get('z')}, its {len(doors)} door(s) for the skin's cut "
                 f"({len(spots)} planned)")]


def checks(ctx, view, tables, tower, plan, lay, site, st):
    parts = terrace_parts(view, tower)
    if len(parts) == 0:
        return [(False, f"{tower['key']}: no Terrace model")]
    underside = TP.roof_underside(ctx)
    led = TP.ledge_of(ctx, tower, plan)
    keep = TP.keep_outs(led, site)
    walls = TP.fins(ctx, tower, led)
    spots = [TP.door_spot(led, d) for d in TP.site_of(ctx, tower, led, lay).doors]
    lobby = view.under(view.model_named(M_LOBBY, view.model_named(tower["key"], 0)))
    out = check_lifts(ctx, view, tables, tower, led)
    out += check_ledge(ctx, led, underside)
    out += check_guard(view, led, parts, keep)
    out += check_ends(view, led, parts)
    out += check_walk(view, led, parts, spots, walls)
    out += check_hall(view, led, lay, site, spots, st)
    out += check_stair(view, led, st, parts, lobby)
    out += check_features(view, tables, led, parts, spots, keep, walls)
    out += check_rig(view, led.key, site, parts)
    out += check_solids(view, led.key, parts, lobby)
    out += check_counts(view, led.key, parts)
    out += check_row(tables, led, spots)
    return out
