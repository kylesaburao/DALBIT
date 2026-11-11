#!/usr/bin/env python3
"""The sky floors' checks (brief 42, s4): seoul_towers_sky.checks(ctx, tables) runs `checks(ctx, tables, sky)` here
with its own namespace as `sky`, so the build module stays within the house's file size. Pure Python; it reads the
section's tables back through seoul_rows.reader (the lobby's View).

Per tower the sky module builds (sky_towers: the archive towers, and the design towers whose kind is in DESIGN_BUILT):
- the level: the floor line nearest LEVEL_M (an archive tower's) or DESIGN_LEVEL_M (a design tower's), or a kit
  tower module's own sky z (seoul_towers_sky_floor.kit_sky_z: SKY GATE's in its lintel) where it gives one, STOREYS
  storeys tall; an envelope floor inside the loft with its ClearBands row; SKY GATE's archive pod over its shaft's top
  with none; NEEDLE's design floor in its crown's room (needle_room: its finished floor, the room's top under the
  crown's roof) with none (the crown's glass is clear); SKY GATE's design pod at the crown pod's level, to its roof,
  with none;
- the floor fits: every SkyFloor part inside the glass's inner face at its height (the envelope floors: the facade's,
  a kit tower's skin's, seoul_towers_sky_floor.glass_in), or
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
  the door, to CLEAR_PRIMARY / 2 inside the pod); an aisle (CLEAR_AISLE) round the core to all four faces; the
  widest agent that goes round (INFO);
- the empty shell (brief 60's later answers): no Seat, and no model under SkyFloor but its shell's (SHELL_MODELS) and
  the lift's LiftLobby;
- no part takes a CITY name;
- parts per floor within SKY_BUDGET, and per model within the chunk cap.

The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import math

import seoul_rows as SR
import seoul_towers as ST
import seoul_towers_sky_floor as SF

WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")   # a Lifts row's lift wall


def _info(sky, ctx, tables):
    floors = {f["key"]: f for f in tables.get(sky["KEY_FLOORS"], [])}
    lifts = tables.get(sky["KEY_LIFTS"], {})
    bands = tables.get(sky["KEY_CLEAR"])
    return floors, lifts, bands


def check_level(sky, ctx, fl, tower, bands):
    key = tower["key"]
    m = sky["DESIGN_LEVEL_M" if fl.design else "LEVEL_M"][key]
    own = SF.kit_sky_z(ctx, tower)
    if own is None:
        near = abs(fl.z - ctx.z(m)) <= sky["FLOOR"] / 2 and fl.j >= 0
        source = "%g m -> z %g (ctx.z %.1f; floor line %d)" % (m, fl.z, ctx.z(m), fl.j)
    else:
        near = abs(fl.z - own) < sky["TOL"] and fl.j >= 0
        source = "its module's z %g -> z %g (floor line %d)" % (own, fl.z, fl.j)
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
    return [(ok, "%s sky floor: %s, %d storeys to %g; %s" % (key, source, sky["STOREYS"], fl.top, what))]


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
                glass = sky["ccw"](sky["inset"](sky["ccw"](sky["outline"](tower, zz)), sky["glass_in"](tower)))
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


def check_routes(sky, view, mine, fl, tower):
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
    out = []
    if fl.gate:                             # on through the door: CLEAR_PRIMARY wide (its middle less half a cell)
        through = LY.reach(grid, x0, y0, start, half - cell / 2)
        out.append((_near(through, x0, y0, fl.arrival(), cell, cell),
                    "%s sky: the %g-wide route goes on from the hall's mouth through the pod's door to %.2f, %.2f "
                    "inside it" % (key, sky["CLEAR_PRIMARY"], *fl.arrival())))
    return out + [(wide, "%s sky: a %g-wide route out of the lift hall's mouth" % (key, sky["CLEAR_PRIMARY"])),
            (len(faces) == 4, "%s sky: a %g aisle round the core reaches its faces %s"
             % (key, sky["CLEAR_AISLE"], sorted(faces))),
            (True, "INFO %s sky: the widest agent round the core is %.1f studs" % (key, 2 * lo))]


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


def check_empty(sky, view, mine, sky_model, tower):
    """The empty shell: no Seat, and no model under SkyFloor but its shell's and the lift's."""
    seats = [i for i in mine if SR.FLAG_SEAT in view.col(i, "flags")]
    MCOL = sky["LY"].MCOL
    allowed = set(sky["SHELL_MODELS"]) | {sky["LY"].M_LIFT}
    names = sorted({view.models[m - 1][MCOL["name"]] for m in range(1, len(view.models) + 1)
                    if view.models[m - 1][MCOL["parent"]] == sky_model} - allowed)
    return [(len(seats) == 0 and len(names) == 0,
             "%s sky: an empty shell, %d Seats and no other models (%s)" % (tower["key"], len(seats), names))]


def check_names(sky, view, mine, tower):
    reserved = set(ST.CITY["features"]) | {ST.CITY["panel"], ST.CITY["person"]}
    bad = sorted({view.names[i] for i in mine if view.names.get(i) in reserved})
    return [(not bad, "%s sky: no part takes a CITY name%s" % (tower["key"], " (%s)" % bad if bad else ""))]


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
    _, lifts, bands = _info(sky, ctx, tables)
    towers = ST.tower_records(ctx)
    out = []
    for tower in sky["sky_towers"](towers):
        key = tower["key"]
        fl = sky["Floor"](ctx, tower)
        sky_model = view.model_named(sky["M_SKY"], view.model_named(key, 0))
        if sky_model == 0:
            out.append((False, "%s: no %s model" % (key, sky["M_SKY"])))
            continue
        mine = set(view.under(sky_model))
        out += check_level(sky, ctx, fl, tower, bands)
        out += check_fits(sky, view, mine, fl, tower)
        if fl.gate:
            out += check_gate(sky, view, mine, fl, tower)
        elif fl.kind == sky["KIND_POD"]:
            out += check_pod(sky, ctx, view, mine, fl)
        out += check_lift(sky, view, sky_model, fl, tower, lifts)
        out += check_routes(sky, view, mine, fl, tower)
        out += check_empty(sky, view, mine, sky_model, tower)
        out += check_names(sky, view, mine, tower)
        out += check_counts(sky, view, mine, tower)
    return out
