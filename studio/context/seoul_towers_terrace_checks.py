#!/usr/bin/env python3
"""The foot ring's terrace, its hall and the lobby's open stair, their checks (brief 42, s4; answers 96 to 98, 104 to
107 and 117): seoul_towers_lobby_design_checks.checks runs checks() here for every design tower, over the Towers
section's tables (decoded through seoul_towers_layout.View). Per tower:
- the Terrace Lifts row: its path Towers.<Key>.Terrace.LiftLobby, storey 3 (answer 104), the Lobby row's wall values
  (b3: one wall for the bank), b3's doors, voids, clear floor and bare lift wall at TERRACE_Z;
- the guard continuous along the terrace's outer edge from end to end (but where it breaks round a rig envelope), its
  rail's top GUARD_H over the terrace;
- nothing of the terrace in s2's end screen's slot (TRIM from the end line at each end);
- a CLEAR_PRIMARY walk from the door's lane to both ends, and every seat reachable (Kit.House.AgentRadius); the door's
  lane clear; a CLEAR_PRIMARY route in the hall from the lift hall's mouth and the stair's head to the door;
- answer 107: trees TREE_MIN to TREE_MAX apart along the bays, BENCHES_MIN to BENCHES_MAX benches with their Seats, each
  floating (CLEAR_AISLE and more off the glass behind it), bollards lit;
- answer 117: no terrace or stair part in s3's rig envelopes;
- no two solids of the terrace, the stair and the lobby overlapping (seoul_stadium_checks.solids, exact), but one
  assembly's own pieces (the same sourceId: a tree, a bench, a lift landing);
- the stair: two flights of the Sky Garden's risers to TERRACE_Z, headroom AVATAR_H over every tread and the landing,
  its foot reached by a CLEAR_PRIMARY route from the street door (seoul_towers_lobby_design_checks.check_routes);
- the chunk caps, the Terraces row's door.

API
    checks(ctx, view, tables, tower, plan, lay, site, st) -> [(passed, message)]: st the stair's plan
    terrace_parts(view, tower) -> (terrace parts, stair parts)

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
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_terrace as T  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AGENT_R, AVATAR_H, CHAIR_DEPTH, CLEAR_AISLE, CLEAR_PRIMARY, FLOOR_LOBBY, GLASS_IN, KEY_LIFTS, KEY_TERRACES, M_LIFT,
    M_LOBBY, MCOL, PATH_ROOT, PATH_SEP, SET, STAND_Z, Chain, ccw, cell, hull, inside, reach, region_free_grid)
from seoul_towers_lift import check_clear, check_doors, check_wall, lift_layout, storey  # noqa: E402

WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")   # b3: the same on every row
TERRACE_STOREY = 3             # answer 104: 3층 테라스 TERRACE
COVER_STEP = 1.0               # studs: the guard's continuity samples along its line
LIST = 8                       # offenders listed in a message, at most
DOOR_KEYS = ("x", "y", "tx", "ty", "nx", "ny", "width", "z0", "z1", "facet")   # the Terraces row's door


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
    stair = view.model_named(T.M_STAIR, view.model_named(M_LOBBY, model))
    return (view.under(terrace) if terrace != 0 else []), (view.under(stair) if stair != 0 else [])


# ---------------------------------------------------------------------------------------------------- lifts
def check_lifts(ctx, view, tables, tower):
    key = tower["key"]
    rows = tables.get(KEY_LIFTS, {}).get(key, {})
    row, lobby = rows.get(T.FLOOR_TERRACE), rows.get(FLOOR_LOBBY)
    path = PATH_SEP.join([PATH_ROOT, key, T.M_TERRACE, M_LIFT])
    lift = view.model_named(M_LIFT, view.model_named(T.M_TERRACE, view.model_named(key, 0)))
    ok = row is not None and lobby is not None and lift != 0 and row["path"] == path
    out = [(ok and row["storey"] == TERRACE_STOREY == storey(TP.TERRACE_Z) and row["z"] == TP.TERRACE_Z,
            f"{key}: {path} and its Lifts row, storey {row['storey'] if row else None} (answer 104: "
            f"{TERRACE_STOREY}) at z {TP.TERRACE_Z}")]
    if not ok:
        return out
    lay = lift_layout(ctx, tower)
    out += check_doors(view, lift, lay, row["z"], key) + check_clear(view, lay, row["z"], key)
    out += check_wall(view, lift, lay, row["z"], key)
    differ = [f for f in WALL_FIELDS if row[f] != lobby[f]]
    out.append((len(differ) == 0, f"{key}: the Terrace row's {', '.join(WALL_FIELDS)} as the Lobby row's "
                                  f"(differing: {differ})"))
    return out


# ---------------------------------------------------------------------------------------------------- the edge
def check_guard(view, plan, parts, keep):
    key = plan["key"]
    guard = [i for i in parts if _role(view, i) == T.ROLE["guard"]]
    o0, o1 = TP.bands()[TP.BAND_GUARD]
    runs = TP.chain_runs(plan, (o0 + o1) / 2, keep, TP.GUARD_W / 2)
    z = TP.TERRACE_Z + TP.SHOE_H / 2
    feet = [(i, _foot(view, i), view.aabb(i)) for i in guard if view.aabb(i)[2] < z < view.aabb(i)[5]]
    samples = missed = 0
    for run in runs:
        chain = Chain(run)
        n = max(2, int(chain.length / COVER_STEP) + 1)
        for k in range(n):
            p = chain.point(chain.length * k / (n - 1))[0]
            samples += 1
            if not any(a[0] - SET <= p[0] <= a[3] + SET and a[1] - SET <= p[1] <= a[4] + SET and inside(f, p)
                       for _, f, a in feet):
                missed += 1
    top = max((view.aabb(i)[5] for i in guard), default=0.0)
    return [(len(runs) > 0 and missed == 0 and abs(top - (TP.TERRACE_Z + TP.GUARD_H)) <= SET,
             f"{key}: the guard continuous along the outer edge in {len(runs)} run(s) ({missed} of {samples} points "
             f"uncovered), its rail's top {top:.2f} (TERRACE_Z + GUARD_H {TP.TERRACE_Z + TP.GUARD_H})")]


def check_ends(view, plan, parts):
    """Nothing of the terrace's edge, planting or seating in s2's screen slot: every corner TRIM or more from the end
    line at its nearer end."""
    key = plan["key"]
    cuts = TP.end_cuts(plan)
    ends = plan["joint"][DP.TJ.J_TERRACE][DP.TJ.T_ENDS]
    mids = [((e[DP.TJ.E_INNER][0] + e[DP.TJ.E_OUTER][0]) / 2, (e[DP.TJ.E_INNER][1] + e[DP.TJ.E_OUTER][1]) / 2)
            for e in ends]
    edge_roles = {T.ROLE[r] for r in ("guard", "planter", "bed", "tree", "bench", "bollard")}
    bad = []
    for i in parts:
        if _role(view, i) not in edge_roles:
            continue
        for p in view.corners(i):
            k = min(range(len(mids)), key=lambda m: math.dist(mids[m], p[:2]))
            nrm, c = cuts[k]
            if nrm[0] * p[0] + nrm[1] * p[1] < c - SET:
                bad.append(i)
                break
    return [(len(bad) == 0, f"{key}: s2's end screen slots ({TP.SCREEN_SLOT:.2f} from the end line) clear: {len(bad)} "
                            f"terrace parts reach in")]


# ---------------------------------------------------------------------------------------------------- routes
def _walk_points(plan, door):
    """The door's lane on the walk, and the walk's middle at both trimmed ends."""
    w0, w1 = TP.bands()[TP.BAND_WALK]
    chain = TP._terrace_chain(plan, (w0 + w1) / 2)
    at, n = door["at"], door["n"]
    reach_out = GLASS_IN + (w0 + w1) / 2
    start = (at[0] + n[0] * reach_out, at[1] + n[1] * reach_out)
    c = Chain(chain)
    return start, [c.point(CLEAR_PRIMARY / 2)[0], c.point(c.length - CLEAR_PRIMARY / 2)[0]]


def check_walk(view, plan, parts, door):
    key = plan["key"]
    step = DP.DESIGN_ROUTE_CELL
    half = CLEAR_PRIMARY / 2
    grid, x0, y0 = region_free_grid(view, [plan["band"]], TP.TERRACE_Z, half + step, step)
    start, ends = _walk_points(plan, door)
    wide = reach(grid, x0, y0, start, half, step)
    out = [(cell(x0, y0, p, step) in wide, f"{key}: a {CLEAR_PRIMARY}-wide walk from the door to terrace end {n}")
           for n, p in enumerate(ends, start=1)]
    walk = reach(grid, x0, y0, start, AGENT_R, step)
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
    out.append((len(seats) > 0 and lost == 0, f"{key}: {len(seats) - lost} of {len(seats)} terrace seats reachable"))
    lane = [i for i in parts if SR.FLAG_DECOR not in view.col(i, "flags") and _role(view, i) != T.ROLE["door"]
            and view.aabb(i)[5] > TP.TERRACE_Z + STAND_Z and view.aabb(i)[2] < TP.TERRACE_Z + AVATAR_H
            and DL.clearance(_foot(view, i), door["lane"]) == 0.0]
    out.append((len(lane) == 0, f"{key}: the door's {CLEAR_PRIMARY}-wide lane across the bays clear ({len(lane)} "
                                f"parts in it)"))
    return out


def check_hall(view, plan, lay, site, tower, st, door):
    key = plan["key"]
    step = DP.DESIGN_ROUTE_CELL
    half = CLEAR_PRIMARY / 2
    rings = TP.hall_rings(tower, plan, lay, site, st["well"])
    grid, x0, y0 = region_free_grid(view, rings, TP.TERRACE_Z, half + step, step)
    inward = TP.FLOOR_IN + half + step
    at, n = door["at"], door["n"]
    start = (at[0] - n[0] * (inward - GLASS_IN), at[1] - n[1] * (inward - GLASS_IN))
    wide = reach(grid, x0, y0, start, half, step)
    mouth = (lay["x"](lay["um"] + half + step), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    return [(cell(x0, y0, p, step) in wide, f"{key}: a {CLEAR_PRIMARY}-wide route in the hall from the door to {what}")
            for what, p in (("the lift hall", mouth), ("the stair's head", st["head"]))]


# ---------------------------------------------------------------------------------------------------- answer 107
def check_features(view, tables, plan, parts, door, keep, tower):
    key = plan["key"]
    fe = TP.features(plan, door, keep)
    b0, b1 = TP.bands()[TP.BAND_BAYS]
    mid = Chain(TP._terrace_chain(plan, (b0 + b1) / 2))
    s = sorted(mid.nearest(p) for p, _ in fe[TP.TREES])
    gaps = [b - a for a, b in zip(s, s[1:])]
    glass = TP.glass_line(tower)
    behind = min(DL.clearance(foot, glass) for kind, foot in TP.footprints(fe) if kind == TP.BENCHES)
    seats = [i for i in parts if SR.FLAG_SEAT in view.col(i, "flags")]
    per = int(TP.BENCH["len"] // T.SKY.SEAT_PITCH)
    lit = {i for i in parts if _role(view, i) == T.ROLE["bollard"] and view.names.get(i) == T.N_BOLLARD[1]}
    lights = {row[0] for row in SR.reader(tables).decoded().get(SR.KEY_LIGHTS, [])
              if row[0] in lit and row[1] == T.LIGHT_BOLLARD}
    return [(len(gaps) > 0 and all(TP.TREE_MIN - SET <= g <= TP.TREE_MAX + SET for g in gaps),
             f"{key}: {len(fe[TP.TREES])} trees, {min(gaps):.1f} to {max(gaps):.1f} apart along the bays (answer 107: "
             f"{TP.TREE_MIN} to {TP.TREE_MAX})"),
            (TP.BENCHES_MIN <= len(fe[TP.BENCHES]) <= TP.BENCHES_MAX and len(seats) == per * len(fe[TP.BENCHES])
             and behind >= CLEAR_AISLE,
             f"{key}: {len(fe[TP.BENCHES])} benches ({len(seats)} Seats), each {behind:.2f} or more off the glass "
             f"behind it (CLEAR_AISLE {CLEAR_AISLE})"),
            (len(fe[TP.BOLLARDS]) > 0 and len(lights) == len(lit) == len(fe[TP.BOLLARDS]),
             f"{key}: {len(fe[TP.BOLLARDS])} bollards, {len(lights)} lit; {len(fe[TP.BEDS])} shrub beds")]


# ---------------------------------------------------------------------------------------------------- solids, rig
def check_rig(view, plan, site, mine):
    key = plan["key"]
    hit = sorted({e["id"] for e in site[DP.RIG] for i in mine
                  if _hits(view, i, e["poly"], e["z0"], e["z1"])})
    return [(len(hit) == 0, f"{key}: no terrace or stair part in s3's {len(site[DP.RIG])} rig envelopes (answer 117): "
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


def check_solids(view, plan, mine, lobby):
    """No two solids overlap where one is the terrace's or the stair's, but one assembly's own pieces."""
    key = plan["key"]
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
    return [(len(bad) == 0, f"{key}: no solid of the terrace or the stair overlaps another ({got['checked']} checked, "
                            f"{sum(bad.values())} pairs: {sorted(bad.items())[:LIST]})")]


# ---------------------------------------------------------------------------------------------------- the stair
def check_stair(view, plan, st, lobby_parts, stair):
    key = plan["key"]
    tops = [z1 for _, _, z1 in st["treads"]] + [st["landing"][2]]
    rises = sorted(round(b - a, 6) for a, b in zip(sorted(tops), sorted(tops)[1:]))
    ok_rise = (len(st["treads"]) == 2 * (st["per"] - 1) and max(tops) + TP.RISER == TP.TERRACE_Z
               and min(tops) - TP.RISER == st["z0"] and set(rises) == {TP.RISER})
    own = set(stair)
    low = []
    for poly, _, z1 in st["treads"] + [st["landing"]]:
        for i in lobby_parts:
            if i in own or SR.FLAG_DECOR in view.col(i, "flags"):
                continue
            if _hits(view, i, poly, z1 + STAND_Z, z1 + AVATAR_H):
                low.append(i)
    return [(ok_rise, f"{key}: the stair's {len(st['treads'])} treads and landing rise by RISER {TP.RISER} from z "
                      f"{st['z0']} to TERRACE_Z {TP.TERRACE_Z}, two flights of {st['per']} risers"),
            (len(low) == 0, f"{key}: AVATAR_H {AVATAR_H} clear over every tread and the landing ({len(low)} parts in "
                            f"it: {sorted({_role(view, i) for i in low})[:LIST]})")]


# ---------------------------------------------------------------------------------------------------- the rest
def check_counts(view, tower, parts, stair):
    key = tower["key"]
    per_model = {}
    for i in parts + stair:
        per_model[view.col(i, "model")] = per_model.get(view.col(i, "model"), 0) + 1
    detail = ", ".join("%s %d" % (view.models[m - 1][MCOL["name"]], n) for m, n in sorted(per_model.items()))
    return [(all(n <= ST.CHUNK_CAP for n in per_model.values()),
             f"{key}: {len(parts)} parts in the terrace and {len(stair)} in the stair, every model within "
             f"{ST.CHUNK_CAP}: {detail}")]


def check_row(tables, tower):
    key = tower["key"]
    row = tables.get(KEY_TERRACES, {}).get(key, {})
    door = row.get("door")
    return [(door is not None and set(door) == set(DOOR_KEYS) and door["z0"] == TP.TERRACE_Z,
             f"{key}: the Terraces row's door for the facade's cut: {door}")]


def checks(ctx, view, tables, tower, plan, lay, site, st):
    parts, stair = terrace_parts(view, tower)
    if len(parts) == 0 or len(stair) == 0:
        return [(False, f"{tower['key']}: no Terrace model or Lobby.Stair")]
    keep = TP.keep_outs(plan, site)
    door = TP.door(ctx, tower, plan, lay)
    lobby = view.under(view.model_named(M_LOBBY, view.model_named(tower["key"], 0)))
    out = check_lifts(ctx, view, tables, tower)
    out += check_guard(view, plan, parts, keep)
    out += check_ends(view, plan, parts)
    out += check_walk(view, plan, parts, door)
    out += check_hall(view, plan, lay, site, tower, st, door)
    out += check_features(view, tables, plan, parts, door, keep, tower)
    out += check_rig(view, plan, site, parts + stair)
    out += check_solids(view, plan, parts + stair, lobby)
    out += check_stair(view, plan, st, lobby + parts, stair)
    out += check_counts(view, tower, parts, stair)
    out += check_row(tables, tower)
    return out
