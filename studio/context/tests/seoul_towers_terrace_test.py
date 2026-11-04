#!/usr/bin/env python3
"""The foot ring's terrace, its hall and the lobby's open stair (studio/context/seoul_towers_terrace.py with its plan
seoul_towers_terrace_plan.py, its checks seoul_towers_terrace_checks.py and Kit.Joint.plan's port
seoul_towers_terrace_joint.py). The joint port: a closed square, a closed octagon and an open run in an upright plane
with a pitched turn and a plumb end each tile their band exactly (the pieces' volumes add to the band's, no two solids
overlap: seoul_stadium_checks.solids), and a run's outer faces meet at the offset polygon's corners. The terrace, with
SOURCE design switched on as the lobby test does (the Site, Stadium and Production sections run first): every terrace
check passes for each design tower; the Terrace Lifts row is one LiftTowerRows reads (its fields' types, inward +1 or
-1, the call panel on the wall's face, a whole storey 3) on the Lobby row's wall; the Terraces row carries the door,
the one seoul_towers_terrace_plan.door(ctx, tower) gives, which meets b3's facade cut (facet in the envelope's order,
on its glass line, its width, the jambs SET clear of its frame, the hall floor's edge at FLOOR_IN), and the rig
columns' holes;
answer 105's bands make TERRACE_OUT; a synthetic rig envelope across the terrace breaks the guard and keeps every
feature RIG_GAP off it (answer 117); the checks catch a part in an end screen's slot, a block on the walk and a part
in a rig envelope; the rows are the same on a second run.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_terrace_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_terrace as T  # noqa: E402
import seoul_towers_terrace_checks as TC  # noqa: E402
import seoul_towers_terrace_joint as J  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
import seoul_towers_terrace_stair as TS  # noqa: E402

L = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
DESIGN = ST.TL.DESIGN
TOWERS_KEY = "Towers"   # seoul_plan.SECTIONS' key of this section: the design lobby needs the ones before it
FINISH = SR.FINISH_PALETTE + "Stone"
VOLUME_TOL = 1e-6       # a share: the pieces' volume against the band's (float error only)
CORNER_TOL = 1e-6       # studs: an outer face's corner against the offset polygon's
SKY_Z = 2500            # a sky landing's height for the one-wall case (any z above the terrace)
# LiftTowerRows' required fields and their types (studio/lifts/LiftTowerRows.luau ROW_FIELDS, at b3's 39644be5)
ROW_TYPES = dict(z=(int, float), path=str, faceX=(int, float), inward=(int, float), door1Y=(int, float),
                 pitch=(int, float), doors=(int, float), callPanel=dict, directory=dict, teleport=dict)
WALL = ("faceX", "inward", "door1Y", "pitch", "doors", "depth", "panelD", "bayWidth")
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


# ---------------------------------------------------------------------------------------------------- the joint port
def _volume(row):
    return row[SR.FIELDS[SR.KEY_PARTS].index("sx")] * row[SR.FIELDS[SR.KEY_PARTS].index("sy")] * \
        row[SR.FIELDS[SR.KEY_PARTS].index("sz")] * (0.5 if row[0] == SR.SHAPE_WEDGE else 1.0)


def _tile_case(name, points, section, closed, start, finish, band_volume):
    rows = SR.RowWriter()
    model = rows.model("Joint")
    J.emit(rows, J.plan(points, section, closed=closed, start=start, finish=finish), finish=FINISH, model=model)
    parts = rows.decoded()[SR.KEY_PARTS]
    vol = sum(_volume(r) for r in parts)
    got = SC.solids(parts, SR.corners)
    check(abs(vol - band_volume) <= VOLUME_TOL * band_volume and len(got["offenders"]) == 0,
          f"joint {name}: {len(parts)} pieces, volume {vol:.6f} of the band's {band_volume:.6f}, "
          f"{len(got['offenders'])} overlapping pairs")
    return parts


def joint_cases():
    w, z0, z1, r = 0.4, 0.0, 3.0, 10.0
    square = [(-r, -r), (r, -r), (r, r), (-r, r)]
    parts = _tile_case("square", square, {J.ACROSS: w, J.Z0: z0, J.Z1: z1}, True, None, None,
                       ((2 * r + w) ** 2 - (2 * r - w) ** 2) * (z1 - z0))
    corners = [c for row in parts for c in SR.corners(row)]
    outer = [(-r - w / 2, -r - w / 2), (r + w / 2, -r - w / 2), (r + w / 2, r + w / 2), (-r - w / 2, r + w / 2)]
    check(all(min(math.dist(c[:2], q) for c in corners) <= CORNER_TOL for q in outer),
          "joint square: the outer faces meet at the offset square's corners (butt corners)")
    octagon = [(r * math.cos(math.radians(45 * k)), r * math.sin(math.radians(45 * k))) for k in range(8)]
    a_out = 2 * math.sqrt(2) * (r * math.cos(math.radians(22.5)) + w / 2) ** 2 * (2 * math.tan(math.radians(22.5)))
    a_in = 2 * math.sqrt(2) * (r * math.cos(math.radians(22.5)) - w / 2) ** 2 * (2 * math.tan(math.radians(22.5)))
    k = 8 * math.tan(math.radians(22.5))   # an octagon's area per apothem squared
    a_out, a_in = k * (r * math.cos(math.radians(22.5)) + w / 2) ** 2, k * (r * math.cos(math.radians(22.5)) - w / 2) ** 2
    _tile_case("octagon", octagon, {J.ACROSS: w, J.Z0: z0, J.Z1: z1}, True, None, None, (a_out - a_in) * (z1 - z0))
    # an upright run: up a slope (rise 1 in 3) and level, the start cut plumb, the finish square
    t, h, d = 3.0, 1.0, 0.4
    pts = [(0.0, 0.0, 0.0), (6 * t, 0.0, 6 * h), (6 * t + 2 * t, 0.0, 6 * h)]
    across = 2.0
    slope = math.hypot(6 * t, 6 * h)
    # the band's area in its plane: the plumb start adds the triangle between the square end and the plumb line
    pitch = math.atan2(h, t)
    area = (slope + 2 * t) * across + 0.0
    area += across * (across / 2) * math.tan(pitch) / 2 * 2 - (across / 2) ** 2 * math.tan(pitch)
    rows = SR.RowWriter()
    model = rows.model("Upright")
    J.emit(rows, J.plan(pts, {J.ACROSS: across, J.DEPTH: d, J.NORMAL: (0.0, 1.0, 0.0)},
                        start={J.ABUT: 0.0, J.ALONG: J.UP}), finish=FINISH, model=model)
    parts = rows.decoded()[SR.KEY_PARTS]
    got = SC.solids(parts, SR.corners)
    lows = [c for row in parts for c in SR.corners(row) if c[0] < t / 2]
    plumb = max(c[0] for c in lows) - min(c[0] for c in lows) if lows else math.inf
    check(len(got["offenders"]) == 0 and min(c[0] for c in lows) >= -CORNER_TOL - across / 2 * math.sin(pitch)
          and abs(min(c[0] for c in lows)) <= CORNER_TOL,
          f"joint upright: {len(parts)} pieces, no two overlap, the start's end plumb at x 0 "
          f"(its corners from x {min(c[0] for c in lows):.6f}, spread {plumb:.3f} near it)")


# ---------------------------------------------------------------------------------------------------- the design build
def site_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    order = [k for k, _ in PLAN["SECTIONS"]]
    for key, stem in PLAN["SECTIONS"][:order.index(TOWERS_KEY)]:
        ctx.tables[key] = PLAN["load_section"](stem, lambda _: None)["section"](ctx)
    return ctx


def design_build(ctx):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources={key: DESIGN for key in ST.TL.SOURCE})
    for record, row in zip(towers, ST.TOWERS):
        ST.add_foundation(ctx, rows, record, row[5])
    extra = L["add"](ctx, rows, towers)
    tables = rows.tables()
    tables.update(extra)
    return towers, rows, extra, tables


def _context(ctx, tower, site):
    plan = DP.design_plan(ctx, tower)
    lay = LF.lift_layout(ctx, tower)
    mine = DP.near(site, plan)
    zone = DP.arrival_zone(DP.below_heads(ctx, tower, site))   # the heads' rect, as the lobby places them
    st = T.stair_plan(plan, lay, zone, mine, DP.fitout_spots(plan, lay, zone, mine), tower)
    return plan, lay, mine, st


def row_cases(ctx, towers, extra, site):
    for tower in towers:
        key = tower["key"]
        rows = extra[LY.KEY_LIFTS][key]
        row, lobby = rows.get(T.FLOOR_TERRACE), rows[LY.FLOOR_LOBBY]
        sky_rows = ctx.rows()
        sky = ST.tower_records(ctx, sky_rows, sources={key: DESIGN})[[t["key"] for t in towers].index(key)]
        _, srow = LF.lift_lobby(sky_rows, sky, SKY_Z, sky["model"], ctx=ctx, ids=ST.TR.HouseIds(),
                                floor_key=LY.FLOOR_SKY)
        typed = row is not None and all(isinstance(row.get(f), kind) for f, kind in ROW_TYPES.items())
        ok = typed and row["inward"] in (1, -1) and row["callPanel"]["x"] == row["faceX"] and \
            row["storey"] == int(row["storey"]) == TC.TERRACE_STOREY and \
            all(row[f] == lobby[f] == srow[f] for f in WALL) and \
            row["path"] == LY.PATH_SEP.join([LY.PATH_ROOT, key, T.M_TERRACE, LY.M_LIFT])
        check(ok, f"{key}: the Terrace row reads as LiftTowerRows' (fields, inward, call panel on the wall, storey "
                  f"{row and row['storey']}), on the Lobby's and the sky landing's wall, path {row and row['path']}")
        door = extra[LY.KEY_TERRACES][key].get("door")
        check(door is not None and set(door) == set(TC.DOOR_KEYS), f"{key}: the Terraces row's door {door}")
        check(door == TP.door(ctx, tower), f"{key}: seoul_towers_terrace_plan.door(ctx, tower) is the Terraces row's "
                                           f"door (the facade's cut reads it from ctx and the record alone)")
        door_contract(tower, door)
        holes = extra[LY.KEY_TERRACES][key].get("holes")
        want = DP.column_holes(DP.design_plan(ctx, tower)["band"], DP.near(site, DP.design_plan(ctx, tower)), DP.ENV)
        check(holes is not None and len(holes) == len(want),
              f"{key}: the Terraces row's {len(holes or [])} holes, one per rig column through the ring's roof "
              f"({len(want)})")


def door_contract(tower, door):
    """b3's facade cut (seoul_towers_terrace_face) reads the door: facet in seoul_towers.envelope's order, the point on
    the facade's glass line, the row's width ENTRANCE_W, the inner jambs SET clear of its frame (which stops SET short
    of the glass's inner face, D glassT from the glass line), the hall's floor edge at its sill's FLOOR_IN."""
    key = tower["key"]
    det = ST.facade_detail()
    env = ST.envelope(tower, door["z0"])
    line = ST.inset(env, det["glassIn"])
    n = len(line)
    k = door["facet"]
    p = (door["x"], door["y"])
    on = LY.seg_dist(p, line[k], line[(k + 1) % n])
    nearest = min(range(n), key=lambda i: LY.seg_dist(p, line[i], line[(i + 1) % n]))
    a, b = env[k], env[(k + 1) % n]
    t = ((b[0] - a[0]) / math.dist(a, b), (b[1] - a[1]) / math.dist(a, b))
    f = ((p[0] - a[0]) * t[0] + (p[1] - a[1]) * t[1]) / math.dist(a, b)
    frame_in = det["glassT"] - det["set"]          # b3's frame's inner end, in from the glass line
    jamb_gap = LY.GLASS_T - frame_in                # the terrace's jambs start on the glass's inner face
    hall = TS.hall_poly(tower)
    floor_in = min(LY.seg_dist(q, a, b) for q in hall)
    check(on <= det["glassT"] / 2 and nearest == k and 0.0 < f < 1.0 and door["width"] == LY.ENTRANCE_W
          and jamb_gap >= det["set"] - LY.EPS and abs(floor_in - T.SKY.FLOOR_IN) <= LY.SET,
          f"{key}: the door meets the facade cut: facet {k} of the envelope's order holds it (at {f:.3f} of its "
          f"length, the nearest {nearest}), {on:.4f} off the facade's glass line, width {door['width']}, the jambs "
          f"{jamb_gap:.3f} clear of the frame, the hall floor's edge {floor_in:.3f} in (FLOOR_IN {T.SKY.FLOOR_IN})")


def rig_case(ctx, tower, site):
    """A synthetic envelope across the terrace's walk and edge: the guard breaks round it, every feature keeps clear."""
    plan, lay, mine, _ = _context(ctx, tower, site)
    o0, o1 = TP.bands()[TP.BAND_GUARD]
    chain = LY.Chain(TP._terrace_chain(plan, (o0 + o1) / 2))
    p, _, t = chain.point(chain.length / 3)
    n = (t[1], -t[0])
    c = (p[0] - n[0] * TP.WALK_W / 2, p[1] - n[1] * TP.WALK_W / 2)
    side = TP.WALK_W
    env = TP._rect(c, t, n, -side / 2, side / 2, -side / 2, side / 2)
    fake = dict(mine, **{DP.RIG: [dict(id="test.column", role="column", poly=env, z0=0.0, z1=TP.TERRACE_TOP)]})
    keep = TP.keep_outs(plan, fake)
    runs = TP.chain_runs(plan, (o0 + o1) / 2, keep, TP.GUARD_W / 2)
    door = TP.door_spot(tower, plan, lay)
    fe = TP.features(plan, door, keep, TP.glass_line(tower))
    feet = [poly for _, poly in TP.footprints(fe)] + fe[TP.BEDS]
    clear = all(DL.clearance(LY.ccw(f), LY.ccw(env)) >= TP.RIG_GAP - LY.SET for f in feet)
    run_clear = all(min(DL.clearance(LY.ccw(env), [q, q, q]) for q in run) >= TP.RIG_GAP - LY.SET for run in runs)
    check(len(runs) == 2 and clear and run_clear,
          f"{tower['key']}: a rig envelope across the edge (answer 117): the guard in {len(runs)} runs RIG_GAP "
          f"{TP.RIG_GAP} off it, every bed, tree, bench and bollard clear of it")


def negatives(ctx, towers, rows, extra, site):
    tower = towers[0]
    plan, lay, mine, st = _context(ctx, tower, site)
    view = LY.View(_tables(rows, extra))
    model = view.model_named(T.M_GUARD, view.model_named(T.M_TERRACE, view.model_named(tower["key"], 0)))
    meta = rows.meta("test.slot", LY.GROUP, T.ROLE["guard"], tower["key"])
    ends = plan["joint"][DP.TJ.J_TERRACE][DP.TJ.T_ENDS]
    e = ends[0]
    q = ((e[DP.TJ.E_INNER][0] + e[DP.TJ.E_OUTER][0]) / 2, (e[DP.TJ.E_INNER][1] + e[DP.TJ.E_OUTER][1]) / 2)
    rows.box(q[0], q[1], TP.TERRACE_Z + 1, 1.0, 1.0, 1.0, finish=FINISH, meta=meta, model=model)
    door = TP.door_spot(tower, plan, lay)
    start, _ = TC._walk_points(plan, door)
    w0, w1 = TP.bands()[TP.BAND_WALK]
    chain = LY.Chain(TP._terrace_chain(plan, (w0 + w1) / 2))
    s = chain.nearest(start) + TP.TREE_STEP
    p, _, t = chain.point(s)
    rows.box(p[0], p[1], TP.TERRACE_Z + 1, 2.0, TP.WALK_W, 2.0, math.degrees(math.atan2(t[1], t[0])),
             finish=FINISH, meta=meta, model=model)
    column = mine[DP.RIG][0]
    cx = sum(x for x, _ in column["poly"]) / len(column["poly"])
    cy = sum(y for _, y in column["poly"]) / len(column["poly"])
    rows.box(cx, cy, (column["z0"] + column["z1"]) / 2, 1.0, 1.0, 1.0, finish=FINISH, meta=meta, model=model)
    got = TC.checks(ctx, LY.View(_tables(rows, extra)), _tables(rows, extra), tower, plan, lay, mine, st)
    key = tower["key"]
    caught = [any(not ok and key in msg and what in msg for ok, msg in got)
              for what in ("end screen slots", "walk from the door to terrace end", "rig envelopes")]
    check(all(caught), f"{key}: the checks catch a part in an end screen's slot, a block on the walk and a part in "
                       f"a rig envelope ({caught})")


def _tables(rows, extra):
    tables = rows.tables()
    tables.update(extra)
    return tables


def design_cases():
    ctx = site_ctx()
    towers, rows, extra, tables = design_build(ctx)
    site = DP.site_obstacles(ctx)
    view = LY.View(tables)
    for tower in towers:
        plan, lay, mine, st = _context(ctx, tower, site)
        for passed, msg in TC.checks(ctx, view, tables, tower, plan, lay, mine, st):
            check(passed, "terrace check: " + msg)
        parts, stair = TC.terrace_parts(view, tower)
        fe = TP.features(plan, TP.door_spot(tower, plan, lay), TP.keep_outs(plan, mine),
                         TP.glass_line(tower))
        check(True, f"INFO {tower['key']}: {len(parts)} terrace parts, {len(stair)} stair parts; "
                    f"{len(fe[TP.TREES])} trees, {len(fe[TP.BENCHES])} benches, {len(fe[TP.BOLLARDS])} bollards, "
                    f"{len(fe[TP.BEDS])} beds; the stair's foot at u {st['u_f']:.0f}, |v| {st['v_in']:.0f} on side "
                    f"{st['side']}")
    row_cases(ctx, towers, extra, site)
    rig_case(ctx, towers[0], site)
    _, rows2, extra2, _ = design_build(site_ctx())
    check(rows2.tables()[SR.KEY_PARTS] == rows.tables()[SR.KEY_PARTS] and extra2 == extra,
          f"terrace stable: {rows.count()} rows and the same tables on both runs")
    negatives(ctx, towers, rows, extra, site)


def main():
    b = TP.bands()
    check(b[TP.BAND_GUARD][1] == ST.TJ.TERRACE_OUT and b[TP.BAND_WALK][1] - b[TP.BAND_WALK][0] >= LY.CLEAR_PRIMARY,
          f"answer 105's bands {b} make TERRACE_OUT {ST.TJ.TERRACE_OUT} with a primary walk")
    joint_cases()
    design_cases()
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
