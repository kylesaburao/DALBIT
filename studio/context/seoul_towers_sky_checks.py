#!/usr/bin/env python3
"""The sky floors' checks (brief 42, s4): seoul_towers_sky.checks(ctx, tables) runs `checks(ctx, tables, sky)` here
with its own namespace as `sky`, so the build module stays within the house's file size. Pure Python; it reads the
section's tables back through seoul_rows.reader (the lobby's View).

Per tower the sky module builds (sky_towers: the archive towers, and the design towers whose kind is in DESIGN_BUILT):
- the level: the floor line nearest LEVEL_M (an archive tower's) or DESIGN_LEVEL_M (a design tower's), STOREYS
  storeys tall; an envelope floor inside the loft with its ClearBands row; SKY GATE's archive pod over its shaft's top
  with none; NEEDLE's design floor in its crown's room (needle_room: its finished floor, the room's top under the
  crown's roof) with none (the crown's glass is clear); SKY GATE's design pod at the crown pod's level, to its roof,
  with none;
- the floor fits: every SkyFloor part inside the facade glass's inner face at its height (the envelope floors), or
  inside the pod's box (the pod; a design pod's: the box, the landing or the lobby inside the body's glass), between
  the floor slab's bottom and the room's top;
- the pod (SKY GATE): its parts inside pod_box (the frame's POD_HALF along plan x, the slab's bottom to the room's
  top, the fascia's coplanar set past each), between the posts' inner faces, no part
  of it in a post;
- the design pod (SKY GATE's): the landing's top and every floor slab's at the floor (one level from the lobby through
  the door to the pod), the door's clear way free of every part of the section, the clear width there measured off
  the parts beside it (at least CLEAR_PRIMARY), and a guard rail per run (the pod's open across the door, the lobby's
  across the landing);
- the lift: the LiftLobby and its Lifts row (path, z, storey) on the ground landing's lift wall (WALL_FIELDS: the
  built Lobby row's, else the one lifts_row gives at the street for the same layout), the lobby's own checks of its
  doors, its shaft voids and the clear floor before the doors, its bare wall;
- routes on a ROUTE_CELL grid over the floor (every section part standing between STAND_Z and AVATAR_H; a design
  pod's over its lobby, landing and pod): a CLEAR_PRIMARY-wide route out of the hall's mouth (a design pod's on, through
  the door, to CLEAR_PRIMARY / 2 inside the pod); an aisle (CLEAR_AISLE) round the core to all four faces; every
  seat and every telescope's viewer spot reachable by one avatar (Kit.House.AgentRadius, as the lobby's seats); the
  widest agent that goes round (INFO);
- seating off the glass and the walls: each lounge group and bench CLEAR_AISLE off the core, FLOAT_GAP inside the
  guards; telescopes SCOPE_GAP apart;
- the bar: one CounterTop, its stool Seats (an archive floor's MIN_STOOLS to BAR_STOOLS, a design floor's
  DESIGN_STOOLS) at BAR_SEAT_Z, its BarAnchors order point on the CounterTop's top, and a NOTE when the face has no
  room for the staff lane;
- the seats: every Seat-flagged part one sitter's (its longer plan side under two SEAT_PITCH), as many as the bar's,
  the lounge's and the benches' sitters, and every one a Seat (flag S); a design floor's lounge SOFA_GROUPS sofa groups;
- the plates name every tower in view, Korean then English, no middle dot; no part takes a CITY name;
- parts per floor within SKY_BUDGET, and per model within the chunk cap.

The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import math
import re

import seoul_rows as SR
import seoul_towers as ST

HANGUL = "[가-힣]"          # a Korean row has Hangul in it
WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")   # a Lifts row's lift wall


def _info(sky, ctx, tables):
    floors = {f["key"]: f for f in tables.get(sky["KEY_FLOORS"], [])}
    lifts = tables.get(sky["KEY_LIFTS"], {})
    bands = tables.get(sky["KEY_CLEAR"])
    return floors, lifts, bands


def check_level(sky, ctx, fl, tower, bands):
    key = tower["key"]
    m = sky["DESIGN_LEVEL_M" if fl.design else "LEVEL_M"][key]
    near = abs(fl.z - ctx.z(m)) <= sky["FLOOR"] / 2 and fl.j >= 0
    if fl.gate:
        pod = sky["crown"]().sky_gate_pod(ctx, tower)
        ok = (near and abs(fl.z - pod["level"]) < sky["TOL"] and abs(fl.top - pod["z1"]) < sky["TOL"]
              and (bands is None or bands.get(key) == []))
        what = "the crown's pod (its floor %g, its roof's top %g), no clear band" % (pod["level"], pod["z1"])
    elif fl.kind == sky["KIND_ROOM"]:
        room = sky["crown"]().needle_room(ctx, tower)
        ok = (near and abs(fl.z - room["level"]) < sky["TOL"] and abs(fl.top - sky["SLAB_T"] - room["z1"]) < sky["TOL"]
              and (bands is None or bands.get(key) == []))
        what = "the crown's room (its floor %g, its roof's underside %g), no clear band" % (room["level"], room["z1"])
    elif fl.kind == sky["KIND_ENVELOPE"]:
        want = [dict(z0=fl.z, z1=fl.top)]
        ok = near and fl.top <= tower["top"] and (bands is None or bands.get(key) == want)
        what = "clear band %s to %s inside the loft (top %s)" % (fl.z, fl.top, tower["top"])
    else:
        ok = near and fl.z > tower["top"] and (bands is None or bands.get(key) == [])
        what = "a pod over the shaft's top %s, no clear band" % tower["top"]
    return [(ok, "%s sky floor: %g m -> z %g (ctx.z %.1f; floor line %d), %d storeys to %g; %s"
             % (key, m, fl.z, ctx.z(m), fl.j, sky["STOREYS"], fl.top, what))]


def check_fits(sky, view, mine, fl, tower):
    """Every part between the slab's bottom and the room's top, inside the glass (or the pod's box)."""
    tol = sky["TOL"]
    bad = 0
    for i in mine:
        for x, y, z in view.corners(i):
            if not fl.z - sky["SLAB_T"] - sky["SET"] - tol <= z <= fl.top + sky["SET"] + tol:
                bad += 1
                break
            if fl.gate:
                if not fl.contains((x, y, z), tol):
                    bad += 1
                    break
            elif fl.kind == sky["KIND_POD"]:
                b, fd = fl.pod, sky["MULLION_D"] / 2 + tol
                if not (b["x0"] - fd <= x <= b["x1"] + fd and b["y0"] - fd <= y <= b["y1"] + fd):
                    bad += 1
                    break
            else:
                zz = min(max(z, tower["rings"][0][0]), tower["top"])
                glass = sky["ccw"](sky["inset"](sky["ccw"](ST.envelope(tower, zz)), sky["GLASS_IN"] + sky["GLASS_T"]))
                if not sky["inside"](sky["ccw"](sky["inset"](glass, -tol)), (x, y)):
                    bad += 1
                    break
    where = ("the pod's box, its landing and its lobby" if fl.gate else "the pod's box" if fl.kind == sky["KIND_POD"]
             else "the facade glass's inner face")
    return [(bad == 0 and len(mine) > 0, "%s: %d SkyFloor parts, %d outside %s or the room's height"
             % (tower["key"], len(mine), bad, where))]


def check_pod(sky, ctx, view, mine, fl):
    frame = sky["FRAME"]
    c, _, _, _ = frame["pod_frame"](ctx)
    b, sl = fl.pod, fl.pod["slot"]
    zs = [p[2] for i in mine for p in view.corners(i)]
    lo, hi = b["z0"] - sky["SET"] - sky["TOL"], b["z1"] + sky["SET"] + sky["TOL"]   # the fascia's set past each
    box_ok = (b["x0"] >= c[0] - frame["POD_HALF"] and b["x1"] <= c[0] + frame["POD_HALF"]
              and min(zs) >= lo and max(zs) <= hi)
    slot_ok = abs(b["y0"] - sl["y0"] - sky["SET"]) < sky["TOL"] and abs(sl["y1"] - b["y1"] - sky["SET"]) < sky["TOL"]
    hits = 0
    for _, _, pc, ps, yaw in [x for x in frame["aperture_boxes"](ctx) if x[1] == ST.ROLE_POST]:
        corners = SR.corners([SR.SHAPE_BOX, pc[0], pc[1], pc[2], ps[0], ps[1], ps[2], yaw, 0.0, 0.0, "", 0, "", 0])
        box = (min(p[0] for p in corners), min(p[1] for p in corners), min(p[2] for p in corners),
               max(p[0] for p in corners), max(p[1] for p in corners), max(p[2] for p in corners))
        hits += sum(1 for i in mine if sky["LY"].hits(view, i, box, sky["SET"] / 2))
    return [(box_ok and slot_ok and hits == 0,
             "SkyGate pod: x %.2f to %.2f (the frame's %.2f +/- %g), y %.2f to %.2f (the posts' inner faces %.2f, %.2f "
             "less the set), z %.2f to %.2f (pod_box's %g to %g); %d parts in a post"
             % (b["x0"], b["x1"], c[0], frame["POD_HALF"], b["y0"], b["y1"], sl["y0"], sl["y1"], min(zs), max(zs),
                b["z0"], b["z1"], hits))]


def check_gate(sky, view, mine, fl, tower):
    """A design pod: the landing flush, the door's clear way and width, a rail per guard run (module docstring)."""
    key, tol, N = tower["key"], sky["TOL"], sky["N"]
    slabs = [i for i in mine if view.names.get(i) in (N["floor"], N["landing"])]
    landing = [i for i in slabs if view.names.get(i) == N["landing"]]
    flush = [i for i in slabs if abs(view.aabb(i)[5] - fl.z) < tol]
    level = len(landing) > 0 and len(flush) == len(slabs) and abs(fl.door["sill"] - fl.z) < tol
    box = fl.passage()
    inside = [i for i in range(1, len(view.parts) + 1) if SR.FLAG_DECOR not in view.col(i, "flags")
              and sky["LY"].hits(view, i, box, sky["SET"] / 2)]
    width = door_width(sky, view, fl)
    rails = sum(1 for i in mine if view.names.get(i) == N["rail"])
    runs = len(fl.guard_runs()) + len(fl.lobby_runs())
    return [(level, "%s pod: %d floor slabs and %d landing parts, every top at the floor %g (the door's sill %g)"
             % (key, len(slabs) - len(landing), len(landing), fl.z, fl.door["sill"])),
            (len(inside) == 0 and width >= sky["CLEAR_PRIMARY"] - tol,
             "%s pod: the door's clear way (%.2f to %.2f, %.2f to %.2f) holds %d parts; the walk through it is %.2f "
             "wide (CLEAR_PRIMARY %g)" % (key, box[0], box[3], box[1], box[4], len(inside), width,
                                          sky["CLEAR_PRIMARY"])),
            (rails == runs, "%s pod: %d guard rails on %d runs (the pod's open across the door, the lobby's across "
             "the landing)" % (key, rails, runs))]


def door_width(sky, view, fl):
    """The clear width through a design pod's door: the free span along the axis round the door's middle, between the
    standing parts (STAND_Z to the door's head) reaching across the door's way from the lobby's floor edge to the
    pod's deck."""
    d = fl.door
    box = fl.passage()
    s_lo, s_hi = sorted(_s(d, q) for q in ((box[0], box[1]), (box[3], box[4])))
    lo, hi = -math.inf, math.inf
    for i in range(1, len(view.parts) + 1):
        if SR.FLAG_DECOR in view.col(i, "flags"):
            continue
        a = view.aabb(i)
        if a[5] <= box[2] or a[2] >= fl.z + d["head"] - d["sill"]:
            continue
        pts = [(p[0], p[1]) for p in view.corners(i)]
        ss, ts = [_s(d, q) for q in pts], [_t(d, q) - d["t"] for q in pts]
        if max(ss) <= s_lo or min(ss) >= s_hi:
            continue
        if min(ts) >= 0:
            hi = min(hi, min(ts))
        elif max(ts) <= 0:
            lo = max(lo, max(ts))
        else:
            return 0.0
    return hi - lo


def _s(d, p):
    return (p[0] - d["origin"][0]) * d["across"][0] + (p[1] - d["origin"][1]) * d["across"][1]


def _t(d, p):
    return (p[0] - d["origin"][0]) * d["along"][0] + (p[1] - d["origin"][1]) * d["along"][1]


def check_lift(sky, view, sky_model, fl, tower, lifts):
    key, LY, LF = tower["key"], sky["LY"], sky["LF"]
    lift = view.model_named(LY.M_LIFT, sky_model)
    row = lifts.get(key, {}).get(sky["M_SKY"])
    ground = lifts.get(key, {}).get(LY.FLOOR_LOBBY)
    path = LY.PATH_SEP.join([LY.PATH_ROOT, key, sky["M_SKY"], LY.M_LIFT])
    ok = lift != 0 and row is not None and row["path"] == path and abs(row["z"] - fl.z) < sky["TOL"]
    out = [(ok, "%s: %s and its Lifts row at z %g" % (key, path, fl.z))]
    if not ok:
        return out
    built = ground is not None
    if not built:
        ground = LF.lifts_row(fl.lay, tower, 0.0, "")
    same = all(abs(row[f] - ground[f]) < sky["TOL"] for f in WALL_FIELDS) and row["storey"] == LF.storey(fl.z)
    out.append((same, "%s: the sky landing (storey %d) on the %s ground landing's lift wall (faceX %.3f, inward %d, "
                "door1Y %.3f, pitch %g, depth %g, panelD %g, bayWidth %g)"
                % (key, row["storey"], "built" if built else "computed", row["faceX"], row["inward"], row["door1Y"],
                   row["pitch"], row["depth"], row["panelD"], row["bayWidth"])))
    out += LF.check_doors(view, lift, fl.lay, fl.z, key + " sky")
    out += LF.check_clear(view, fl.lay, fl.z, key + " sky")
    out += LF.check_wall(view, lift, fl.lay, fl.z, key + " sky")
    return out


def _faces_reached(sky, fl, cells, x0, y0):
    cell = sky["LY"].ROUTE_CELL
    got = set()
    for name, (n, c, t, h) in fl.core_faces().items():
        depth = fl.core_depth(name)
        for i, j in cells:
            p = (x0 + i * cell, y0 + j * cell)
            d = (p[0] - c[0], p[1] - c[1])
            if abs(d[0] * t[0] + d[1] * t[1]) <= h and 0 < d[0] * n[0] + d[1] * n[1] <= depth:
                got.add(name)
                break
    return got


def check_routes(sky, view, mine, fl, tower, scopes):
    key, LY = tower["key"], sky["LY"]
    cell = LY.ROUTE_CELL
    half = sky["CLEAR_PRIMARY"] / 2
    grid, x0, y0 = _grid(sky, view, fl, half + cell)
    L = fl.lay
    start = fl.p(L["um"] + half, (L["v0"] + L["v1"]) / 2)
    si, sj = LY.cell(x0, y0, start)
    wide = 0 <= sj < len(grid) and 0 <= si < len(grid[0]) and grid[sj][si] >= half - cell / 2
    aisle = (sky["CLEAR_AISLE"] - cell) / 2     # an aisle's half, less half a cell: a passage exactly CLEAR_AISLE
    walk = LY.reach(grid, x0, y0, start, aisle)   # wide may have no cell centre on its middle line
    faces = _faces_reached(sky, fl, walk, x0, y0)
    lo, hi = aisle, half
    for _ in range(8):                      # the widest agent round the core
        mid = (lo + hi) / 2
        if len(_faces_reached(sky, fl, LY.reach(grid, x0, y0, start, mid), x0, y0)) == 4:
            lo = mid
        else:
            hi = mid
    step = LY.reach(grid, x0, y0, start, LY.AGENT_R)   # one avatar steps off the aisle to a seat
    lost_seats, seats = _lost(sky, view, [i for i in mine if SR.FLAG_SEAT in view.col(i, "flags")], step, x0, y0,
                              LY.AGENT_R)
    spots = [dict(c=(s["at"][0] + s["inward"][0] * sky["SCOPE_SPOT"], s["at"][1] + s["inward"][1] * sky["SCOPE_SPOT"]))
             for s in scopes]
    lost_spots = sum(1 for s in spots if not _near(step, x0, y0, s["c"], LY.AGENT_R + 2 * cell, cell))
    out = []
    if fl.gate:                             # on through the door: CLEAR_PRIMARY wide (its middle less half a cell)
        through = LY.reach(grid, x0, y0, start, half - cell / 2)
        out.append((_near(through, x0, y0, fl.arrival(), cell, cell),
                    "%s sky: the %g-wide route goes on from the hall's mouth through the pod's door to %.2f, %.2f "
                    "inside it" % (key, sky["CLEAR_PRIMARY"], *fl.arrival())))
    return out + [(wide, "%s sky: a %g-wide route out of the lift hall's mouth" % (key, sky["CLEAR_PRIMARY"])),
            (len(faces) == 4, "%s sky: a %g aisle round the core reaches its faces %s"
             % (key, sky["CLEAR_AISLE"], sorted(faces))),
            (True, "INFO %s sky: the widest agent round the core is %.1f studs" % (key, 2 * lo)),
            (seats > 0 and lost_seats == 0, "%s sky: %d of %d seats reachable (Kit.House.AgentRadius)"
             % (key, seats - lost_seats, seats)),
            (len(spots) > 0 and lost_spots == 0, "%s sky: %d of %d telescopes' viewer spots reachable (AgentRadius)"
             % (key, len(spots) - lost_spots, len(spots)))]


def _grid(sky, view, fl, radius_max):
    """LY.free_grid over the floor: the glass line's, or a design pod's over the hull of its regions with every cell
    outside them closed."""
    LY = sky["LY"]
    if not fl.gate:
        return LY.free_grid(view, fl.glass, fl.z, radius_max)
    regions = fl.regions()
    env = sky["ccw"](sky["hull"]([p for r in regions for p in r]))
    grid, x0, y0 = LY.free_grid(view, env, fl.z, radius_max)
    cell = LY.ROUTE_CELL
    for j, row in enumerate(grid):
        for i in range(len(row)):
            p = (x0 + i * cell, y0 + j * cell)
            if row[i] >= 0 and not any(sky["inside"](r, p) for r in regions):
                row[i] = -1.0
    return grid, x0, y0


def _near(cells, x0, y0, p, reach, cell):
    ci, cj = int(round((p[0] - x0) / cell)), int(round((p[1] - y0) / cell))
    span = int(reach / cell) + 1
    return any((a, b) in cells and math.hypot(a - ci, b - cj) * cell <= reach
               for a in range(ci - span, ci + span + 1) for b in range(cj - span, cj + span + 1))


def _lost(sky, view, seats, walk, x0, y0, aisle):
    cell = sky["LY"].ROUTE_CELL
    lost = 0
    for i in seats:
        a = view.aabb(i)
        reach = max(a[3] - a[0], a[4] - a[1]) / 2 + aisle + 2 * cell
        if not _near(walk, x0, y0, ((a[0] + a[3]) / 2, (a[1] + a[4]) / 2), reach, cell):
            lost += 1
    return lost, len(seats)


def _groups(sky, view, mine, roles):
    """sourceId -> plan corner points of the parts of each house object of the roles."""
    out = {}
    for i in mine:
        m = view.col(i, "meta")
        if m == 0:
            continue
        sid = view.metas[m - 1][0]
        if any(sid.split(".")[2] == r for r in roles):
            out.setdefault(sid, []).extend((p[0], p[1]) for p in view.corners(i))
    return out


def check_floating(sky, view, mine, fl, tower, scopes):
    R = sky["ROLE"]
    groups = _groups(sky, view, mine, (R["lounge"], R["bench"]))
    core = sky["ccw"](sky["_rect_poly"](fl.core_rect()))
    worst_core, worst_glass = math.inf, math.inf
    for pts in groups.values():
        foot = sky["ccw"](sky["hull"](pts))
        worst_core = min(worst_core, sky["_poly_gap"](foot, core))
        worst_glass = min(worst_glass, min(-_signed(fl.deck, p) for p in foot))
    gaps = [math.hypot(a["at"][0] - b["at"][0], a["at"][1] - b["at"][1]) for k, a in enumerate(scopes)
            for b in scopes[k + 1:]]
    tol = sky["TOL"]
    return [(len(groups) >= 1 and worst_core >= sky["CLEAR_AISLE"] - tol and worst_glass >= sky["FLOAT_GAP"] - tol,
             "%s sky: %d lounge and bench groups floating, at least %.2f off the core (CLEAR_AISLE %g) and %.2f inside "
             "the guards (FLOAT_GAP %g)" % (tower["key"], len(groups), worst_core, sky["CLEAR_AISLE"], worst_glass,
                                            sky["FLOAT_GAP"])),
            (min(gaps, default=math.inf) >= sky["SCOPE_GAP"] - tol,
             "%s sky: %d telescopes at least %.2f apart (SCOPE_GAP %.2f)"
             % (tower["key"], len(scopes), min(gaps, default=0.0), sky["SCOPE_GAP"]))]


def _signed(poly, p):
    """Negative inside a convex CCW polygon: minus the distance to its boundary."""
    d = min(_seg_dist(p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly)))
    inside = all((poly[(k + 1) % len(poly)][0] - poly[k][0]) * (p[1] - poly[k][1])
                 - (poly[(k + 1) % len(poly)][1] - poly[k][1]) * (p[0] - poly[k][0]) >= 0 for k in range(len(poly)))
    return -d if inside else d


def _seg_dist(p, a, b):
    ab = (b[0] - a[0], b[1] - a[1])
    den = max(ab[0] * ab[0] + ab[1] * ab[1], 1e-12)
    t = max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / den))
    return math.hypot(p[0] - a[0] - ab[0] * t, p[1] - a[1] - ab[1] * t)


def check_bar(sky, view, mine, fl, tower, info, anchors):
    key = tower["key"]
    tops = [i for i in mine if view.names.get(i) == sky["N_COUNTER_TOP"]]
    stools = [i for i in mine if SR.FLAG_SEAT in view.col(i, "flags") and abs(view.aabb(i)[5] - (fl.z +
              sky["BAR_SEAT_Z"])) < sky["TOL"]]
    a = anchors.get(key)
    on_top = False
    if len(tops) == 1 and a is not None:
        box = view.aabb(tops[0])
        o = a["orderPoint"]
        on_top = box[0] <= o["x"] <= box[3] and box[1] <= o["y"] <= box[4] and abs(o["z"] - box[5]) < sky["TOL"]
    n = info.get("stools", sky["BAR_STOOLS"])
    lo, hi = sky["DESIGN_STOOLS"] if fl.design else (sky["MIN_STOOLS"], sky["BAR_STOOLS"])
    seats_ok = a is not None and len(a["seats"]) == n and len(a["lounge"]["seats"]) > 0
    out = [(len(tops) == 1 and len(stools) == n and lo <= n <= hi and on_top and seats_ok,
            "%s sky bar on its %s face: one %s, %d stool Seats at BAR_SEAT_Z %g, the order point on its top, "
            "%s's anchors" % (key, info.get("barFace"), sky["N_COUNTER_TOP"], len(stools), sky["BAR_SEAT_Z"],
                              a["key"] if a is not None else "no"))]
    if not info.get("staffLane", True):
        out.append((True, "NOTE %s sky bar: the %s face is %.2f deep, short of the staff lane's %.2f: the counter "
                    "stands "
                    "at the back bar (a wall bar)" % (key, info.get("barFace"), fl.depth(info.get("barFace")),
                                                       sky["bar_need"](True) + sky["CLEAR_AISLE"])))
    return out


def check_seats(sky, view, mine, fl, tower, info, anchors):
    """Every Seat one sitter's; as many as the bar's, the lounge's and the benches' sitters; a design lounge's groups."""
    key, R = tower["key"], sky["ROLE"]
    seats = [i for i in mine if SR.FLAG_SEAT in view.col(i, "flags")]
    wide = sum(1 for i in seats if max(view.col(i, "sx"), view.col(i, "sy")) >= 2 * sky["SEAT_PITCH"])
    bench_seats = sum(1 for i in mine if SR.FLAG_SEAT in view.col(i, "flags") and _role(view, i) == R["bench"])
    a = anchors.get(key)
    want = (len(a["seats"]) + len(a["lounge"]["seats"]) if a is not None else 0) + bench_seats
    named = [i for i in mine if view.names.get(i) == sky["N"]["seat"]]
    out = [(len(seats) > 0 and wide == 0 and len(seats) == want and sorted(named) == sorted(seats),
            "%s sky: %d Seats (flag %s), one sitter each (%d too wide): %d bar, %d lounge, %d bench"
            % (key, len(seats), SR.FLAG_SEAT, wide, len(a["seats"]) if a is not None else 0,
               len(a["lounge"]["seats"]) if a is not None else 0, bench_seats))]
    if fl.design:
        groups = len(_groups(sky, view, mine, (R["lounge"],)))
        lo, hi = sky["SOFA_GROUPS"]
        out.append((lo <= groups <= hi, "%s sky: %d lounge sofa groups (%d to %d)" % (key, groups, lo, hi)))
    return out


def _role(view, i):
    m = view.col(i, "meta")
    return "" if m == 0 else view.metas[m - 1][0].split(".")[2]


def check_names(sky, ctx, view, mine, fl, tower, towers):
    reserved = set(ST.CITY["features"]) | {ST.CITY["panel"], ST.CITY["person"]}
    bad = sorted({view.names[i] for i in mine if view.names.get(i) in reserved})
    signs = [s for s in view.signs if s[0] in mine]
    dot = any(SR.MIDDLE_DOT in s[2] for s in signs)
    hangul = [bool(re.search(HANGUL, s[2])) for s in signs]
    paired = len(signs) % 2 == 0 and all(hangul[k] and not hangul[k + 1] for k in range(0, len(signs), 2))
    named = {n for s in signs for n in s[2].split(sky["NAME_JOIN"])}
    view = sky["towers_in_view"](ctx, fl, towers)
    want = {x[2] for x in view} | {x[1] for x in view}
    missing = sorted(want - named)
    return [(not bad, "%s sky: no part takes a CITY name%s" % (tower["key"], " (%s)" % bad if bad else "")),
            (len(signs) > 0 and not dot and paired and not missing,
             "%s sky: %d plate rows, Korean then English, no middle dot, every tower in view named%s"
             % (tower["key"], len(signs), " (missing %s)" % missing if missing else ""))]


def check_counts(sky, view, mine, tower):
    per = {}
    for i in mine:
        per[view.col(i, "model")] = per.get(view.col(i, "model"), 0) + 1
    MCOL = sky["LY"].MCOL
    detail = ", ".join("%s %d" % (view.models[m - 1][MCOL["name"]], n) for m, n in sorted(per.items()))
    ok = len(mine) <= sky["SKY_BUDGET"] and all(n <= ST.CHUNK_CAP for n in per.values())
    return [(ok, "%s sky: %d parts (about %d): %s" % (tower["key"], len(mine), sky["SKY_BUDGET"], detail))]


def checks(ctx, tables, sky):
    view = sky["LY"].View(tables)
    floors, lifts, bands = _info(sky, ctx, tables)
    anchors = tables.get(sky["KEY_ANCHORS"], {})
    towers = ST.tower_records(ctx)
    out = []
    for tower in sky["sky_towers"](towers):   # every tower stays in view (towers_in_view's towers)
        key = tower["key"]
        fl = sky["Floor"](ctx, tower)
        sky_model = view.model_named(sky["M_SKY"], view.model_named(key, 0))
        if sky_model == 0:
            out.append((False, "%s: no %s model" % (key, sky["M_SKY"])))
            continue
        mine = set(view.under(sky_model))
        scopes = sky["scope_spots"](fl, sky["towers_in_view"](ctx, fl, towers))
        out += check_level(sky, ctx, fl, tower, bands)
        out += check_fits(sky, view, mine, fl, tower)
        if fl.gate:
            out += check_gate(sky, view, mine, fl, tower)
        elif fl.kind == sky["KIND_POD"]:
            out += check_pod(sky, ctx, view, mine, fl)
        out += check_lift(sky, view, sky_model, fl, tower, lifts)
        out += check_routes(sky, view, mine, fl, tower, scopes)
        out += check_floating(sky, view, mine, fl, tower, scopes)
        out += check_bar(sky, view, mine, fl, tower, floors.get(key, {}), anchors)
        out += check_seats(sky, view, mine, fl, tower, floors.get(key, {}), anchors)
        out += check_names(sky, ctx, view, mine, fl, tower, towers)
        out += check_counts(sky, view, mine, tower)
    return out
