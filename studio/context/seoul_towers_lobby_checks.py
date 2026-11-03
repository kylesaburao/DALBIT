#!/usr/bin/env python3
"""The ground lobbies' checks (brief 42, s4): seoul_towers_lobby.checks(ctx, tables) runs checks() here over the
section's tables (decoded through seoul_rows.reader): per tower, the LiftLobby's path and Lifts row, b3's doors,
voids, clear floor and bare lift wall (seoul_towers_lift), the primary routes from the street entrance to the lift
hall and the gallery, every seat reachable, the seating groups' aisles, the part counts, the names and signs, and the
entrance's approach under the canopy; check_kit() (the lobby suite's) that Kit has the lift door finish's alias.
Those are an archive tower's (its record's source ARCHIVE); checks(ctx, tables, towers=None) hands each design tower
to seoul_towers_lobby_design_checks.
"""
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_lobby_design_checks as DC  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    AGENT_R, CANOPY_T, CHAIR_DEPTH, CLEAR_AISLE, CLEAR_PRIMARY, CP, FIN_SIGN_PLATE, FLOOR_LOBBY, KEY_LIFTS, LOBBY_H,
    MCOL, M_LIFT, M_LOBBY, PATH_ROOT, PATH_SEP, ROLE, ROUTE_CELL, SET, STAND_Z, View, _KIT, canopy_box, ccw, cell,
    free_grid, hull, inset, inside, lobby_plan, overlap, reach, rect_gap)
from seoul_towers_lift import (  # noqa: E402
    check_clear, check_doors, check_wall, lift_layout)

LOBBY_BUDGET = 1000            # the brief's parts per lobby, about



def check_routes(ctx, view, tower, lobby):
    """Primary routes (CLEAR_PRIMARY wide) from the street entrance to the lift hall's mouth and to the gallery
    junction; every seat reachable (Kit.House.AgentRadius) from the entrance; the seating groups CLEAR_AISLE apart
    and CLEAR_AISLE off the core, the glass and every other piece."""
    key = tower["key"]
    plan = lobby_plan(ctx, tower)
    lay = lift_layout(ctx, tower)
    z = plan["g"]["floor"]
    half = CLEAR_PRIMARY / 2
    grid, x0, y0 = free_grid(view, plan["env"], z, half + ROUTE_CELL)
    start = plan["far"]
    hall = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    gallery = plan["near"]
    wide = reach(grid, x0, y0, start, half)
    out = [(cell(x0, y0, hall) in wide, f"{key}: a {CLEAR_PRIMARY}-wide route from the street entrance to the lift "
                                         f"hall ({ROUTE_CELL} grid)"),
           (cell(x0, y0, gallery) in wide, f"{key}: a {CLEAR_PRIMARY}-wide route from the street entrance to the "
                                            f"gallery")]
    walk = reach(grid, x0, y0, start, AGENT_R)
    seats = [i for i in view.under(lobby) if SR.FLAG_SEAT in view.col(i, "flags")]
    near = CHAIR_DEPTH / 2 + AGENT_R + 2 * ROUTE_CELL
    lost = 0
    for i in seats:
        c = view.aabb(i)
        cx, cy = (c[0] + c[3]) / 2, (c[1] + c[4]) / 2
        ci, cj = cell(x0, y0, (cx, cy))
        span = int(near / ROUTE_CELL) + 1
        if not any((a, b) in walk and math.hypot(a - ci, b - cj) * ROUTE_CELL <= near
                   for a in range(ci - span, ci + span + 1) for b in range(cj - span, cj + span + 1)):
            lost += 1
    out.append((len(seats) > 0 and lost == 0, f"{key}: {len(seats) - lost} of {len(seats)} seats reachable"))
    return out


def check_aisles(ctx, view, tower, lobby):
    key = tower["key"]
    plan = lobby_plan(ctx, tower)
    pieces = {}
    for i in view.under(lobby):
        m = view.col(i, "meta")
        if m == 0:
            continue
        sid = view.metas[m - 1][0]
        a = view.aabb(i)
        r = pieces.get(sid)
        pieces[sid] = (a[0], a[1], a[3], a[4]) if r is None else (min(r[0], a[0]), min(r[1], a[1]), max(r[2], a[3]),
                                                                   max(r[3], a[4]))
    fit = [ROLE[r] for r in ("seating", "desk", "planter")]
    core_roles = (ROLE["core"], ROLE["lift"], ROLE["door"])
    groups = {s: r for s, r in pieces.items() if ROLE["seating"] in s}
    others = {s: r for s, r in pieces.items() if any(f in s for f in fit) or any(c in s for c in core_roles)}
    worst = math.inf
    for s, r in groups.items():
        for o, q in others.items():
            if o != s:
                worst = min(worst, rect_gap(r, q))
    room = ccw(inset(plan["glass"].poly, CLEAR_AISLE))
    off_glass = all(inside(room, p) for r in groups.values()
                    for p in ((r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])))
    return [(len(groups) >= 2 and worst >= CLEAR_AISLE and off_glass,
             f"{key}: {len(groups)} seating groups floating, at least {worst:.2f} from each other, the desk, the "
             f"planters and the core (CLEAR_AISLE {CLEAR_AISLE}), all {CLEAR_AISLE} off the glass")]


def check_counts(view, lobby, key):
    parts = view.under(lobby)
    per_model = {}
    for i in parts:
        per_model[view.col(i, "model")] = per_model.get(view.col(i, "model"), 0) + 1
    ok = len(parts) <= LOBBY_BUDGET and all(n <= ST.CHUNK_CAP for n in per_model.values())
    detail = ", ".join("%s %d" % (view.models[m - 1][MCOL["name"]], n) for m, n in sorted(per_model.items()))
    return [(ok, f"{key}: {len(parts)} parts in the lobby (about {LOBBY_BUDGET}): {detail}")]


def check_names_signs(view, lobby, key):
    reserved = set(CP["CITY"]["features"]) | {CP["CITY"]["panel"], CP["CITY"]["person"]}
    mine = set(view.under(lobby))
    bad = sorted({view.names[i] for i in mine if view.names.get(i) in reserved})
    signs = [s for s in view.signs if s[0] in mine]
    dot = any(SR.MIDDLE_DOT in s[2] for s in signs)
    hangul = [bool(re.search("[가-힣]", s[2])) for s in signs]
    paired = len(signs) % 2 == 0 and all(hangul[k] and not hangul[k + 1] for k in range(0, len(signs), 2))
    plates = all(view.col(s[0], "finish") == FIN_SIGN_PLATE for s in signs)
    named = f"{key}: no lobby part takes a CITY feature name {sorted(reserved)}" + (f" ({bad})" if bad else "")
    return [(not bad, named),
            (len(signs) > 0 and not dot and paired and plates,
             f"{key}: {len(signs)} sign rows, Korean then English on brass plates, no middle dot")]


def check_approach(ctx, view, tower, lobby):
    """Nothing of the section's but the lobby's own stands in the street entrance's approach under the canopy (the
    megaframe's legs and shoes keep off it)."""
    plan = lobby_plan(ctx, tower)
    frame = plan["frame"]
    u0, u1, half = canopy_box(plan)
    poly = [frame.plan(u0, -half), frame.plan(u1, -half), frame.plan(u1, half), frame.plan(u0, half)]
    mine = set(view.under(lobby))
    hit = []
    for i in range(1, len(view.parts) + 1):
        if i in mine:
            continue
        a = view.aabb(i)
        if a[2] >= LOBBY_H + CANOPY_T or a[5] <= STAND_Z:
            continue
        foot = hull([(p[0], p[1]) for p in view.corners(i)])
        if len(foot) >= 3 and overlap(ccw(foot), ccw(poly), SET):
            hit.append(i)
    return [(len(hit) == 0, f"{tower['key']}: the street entrance's approach under the canopy clear of other "
                            f"sections' parts ({len(hit)} there)")]


def check_kit():
    """The lift door leaves' finish alias is in Kit (the lobby's suite runs it; the section's checks don't, so the
    towers' suites stay green while the kit implementer adds it)."""
    m = re.search(r"^Kit\.SeoulTowers = \{.*?^\}", _KIT, re.M | re.S)
    has = m is not None and re.search(r"\bLiftDoor = ", m.group(0)) is not None
    return [(has, "Kit.SeoulTowers.Finish.LiftDoor (Kit.Finish.LiftDoorDark, the lift door leaves' finish) is in Kit")]


def checks(ctx, tables, towers=None):
    """Every tower's lobby checks: towers (default seoul_towers.tower_records(ctx), SOURCE's) say each one's source;
    a design tower's are seoul_towers_lobby_design_checks'."""
    towers = ST.tower_records(ctx) if towers is None else towers
    view = View(tables)
    out = []
    lifts = tables.get(KEY_LIFTS, {})
    for tower in towers:
        if tower["source"] == TL.DESIGN:
            continue
        key = tower["key"]
        model = view.model_named(key, 0)
        lobby = view.model_named(M_LOBBY, model)
        lift = view.model_named(M_LIFT, lobby)
        row = lifts.get(key, {}).get(FLOOR_LOBBY)
        path = PATH_SEP.join([PATH_ROOT, key, M_LOBBY, M_LIFT])
        ok = lobby != 0 and lift != 0 and row is not None and row["path"] == path
        out.append((ok, f"{key}: {path} and its Lifts row"))
        if not ok:
            continue
        lay = lift_layout(ctx, tower)
        z = row["z"]
        out += check_doors(view, lift, lay, z, key)
        out += check_clear(view, lay, z, key)
        out += check_wall(view, lift, lay, z, key)
        out += check_routes(ctx, view, tower, lobby)
        out += check_aisles(ctx, view, tower, lobby)
        out += check_counts(view, lobby, key)
        out += check_names_signs(view, lobby, key)
        out += check_approach(ctx, view, tower, lobby)
    return out + DC.section_checks(ctx, tables, towers, check_names_signs)
