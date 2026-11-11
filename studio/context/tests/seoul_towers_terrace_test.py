#!/usr/bin/env python3
"""The terrace on the collar's top and its hall (studio/context/seoul_towers_terrace.py with its ledge
seoul_towers_terrace_ledge.py, its plan seoul_towers_terrace_plan.py, its hall seoul_towers_terrace_hall.py, its
checks seoul_towers_terrace_checks.py and Kit.Joint.plan's port seoul_towers_terrace_joint.py). The joint port: a
closed square, a closed octagon and an open run in an upright plane with a pitched turn and a plumb end each tile their
band exactly (the pieces' volumes add to the band's, no two solids overlap: seoul_stadium_checks.solids), and a run's
outer faces meet at the offset polygon's corners. The terrace, with SOURCE design switched on as the lobby test does
(the Site, Stadium and Production sections run first): every terrace check passes for each design tower; the Terrace
Lifts row is one LiftTowerRows reads (its fields' types, inward +1 or -1, the call panel on the wall's face, Kit's
storey) on the Lobby row's wall; the Terraces row carries the ledge's ends and the doors the plan gives, and the rig
columns' holes; the open stair (the kit's) climbs from the lobby's floor to the hall, its checks among the
terrace's, its footprint CLEAR_PRIMARY or more off each terrace door's approach in the hall; answer 105's bands make the ledge's width (the collar's proud); a synthetic rig envelope across the ledge
breaks the guard and keeps every feature RIG_GAP off it (answer 117); reach_span ends a walk a half CLEAR_PRIMARY
and a route cell short of a wall each way, and runs to the chain's ends without one; the checks catch a part past an end's ray, a
block on the walk and a part in a rig envelope; the rows are the same on a second run. Then the whole section
(seoul_towers.section) on the same ctx: every tower's bank has the stops Lobby at the design lobby's floor, Terrace at
its joint's terrace z (a kit tower's: its collar's top) with Kit's storey (Kit.Lifts.TowerFloors.Terrace) and SkyFloor
at its SkyFloors row's z, all on one lift wall at one x, y, none LiftTowerRows would refuse
(seoul_towers_lift.bank_problems).
The ledge's z and the collar's edge come through seoul_towers_joint (the joint's terrace z: the collar's top once the
core reads the kit). seoul_towers_terrace_ledge_test.py checks the ledge on a contract fixture.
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
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_terrace as T  # noqa: E402
import seoul_towers_terrace_checks as TC  # noqa: E402
import seoul_towers_terrace_hall as TH  # noqa: E402
import seoul_towers_terrace_joint as J  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
import seoul_towers_sky_values as SV  # noqa: E402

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
    led = TP.ledge_of(ctx, tower, plan)
    spots = [TP.door_spot(led, d) for d in TP.site_of(ctx, tower, led, lay).doors]
    heads = DP.below_heads(ctx, tower, site)
    zone = DP.arrival_zone(heads)                 # the heads' rect, as the lobby places them
    st = T.stair_plan(ctx, tower, plan, lay, zone, mine, DP.fitout_spots(plan, lay, zone, mine))
    return plan, lay, mine, led, spots, st


def bank_case(ctx):
    """The whole section on ctx (seoul_towers.section, the export's run): every tower has its bank with the stops Lobby
    at the design lobby's floor, Terrace at its joint's terrace z (a kit tower's: its collar's top) with Kit's storey,
    and SkyFloor at its SkyFloors row's z, every stop on one lift wall at one x, y, none LiftTowerRows would refuse."""
    tables = ST.section(ctx)
    lifts, sky = tables[LY.KEY_LIFTS], {f["key"]: f for f in tables[SV.KEY_FLOORS]}
    for tower in ST.tower_records(ctx, ctx.rows()):
        key = tower["key"]
        rows = lifts.get(key, {})
        want = {LY.FLOOR_LOBBY: DP.design_plan(ctx, tower)["z"]["floor_top"],
                T.FLOOR_TERRACE: TJ.joint(ctx, tower["nameEn"])[TJ.J_TERRACE][TJ.T_Z],
                LY.FLOOR_SKY: sky[key]["z"] if key in sky else None}
        collar = tower[ST.KIT].collar[1] if ST.is_kit(tower) else want[T.FLOOR_TERRACE]
        got = {f: rows[f]["z"] if f in rows else None for f in want}
        walls = {(r["faceX"], r["door1Y"], r["inward"]) for r in rows.values()}
        problems = LF.bank_problems({key: rows})
        check(set(rows) == set(want) and got == want and None not in got.values()
              and want[T.FLOOR_TERRACE] == collar and rows[T.FLOOR_TERRACE]["storey"] == LF.TERRACE_STOREY
              and len(walls) == 1 and not problems,
              f"{key}{' (kit)' if ST.is_kit(tower) else ''}: its bank's stops {list(rows)} at z {got} (want {want}, "
              f"the terrace at the collar's top {collar}, storey {rows.get(T.FLOOR_TERRACE, {}).get('storey')} of "
              f"Kit's {LF.TERRACE_STOREY}), on one wall (faceX, door1Y, inward) {sorted(walls)}; {problems}")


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
            row["storey"] == int(row["storey"]) == LF.TERRACE_STOREY and \
            all(row[f] == lobby[f] == srow[f] for f in WALL) and \
            row["path"] == LY.PATH_SEP.join([LY.PATH_ROOT, key, T.M_TERRACE, LY.M_LIFT])
        check(ok, f"{key}: the Terrace row reads as LiftTowerRows' (fields, inward, call panel on the wall, storey "
                  f"{row and row['storey']}), on the Lobby's and the sky landing's wall, path {row and row['path']}")
        _, _, mine, led, spots, st = _context(ctx, tower, site)
        gaps = [DL.clearance(list(st.lobby_well), TH.door_approach(s)) for s in spots]
        check(len(gaps) > 0 and min(gaps) >= LY.CLEAR_PRIMARY,
              f"{key}: the open stair's footprint stands CLEAR_PRIMARY {LY.CLEAR_PRIMARY} or more off each terrace "
              f"door's approach in the hall ({', '.join('%.2f' % g for g in gaps)})")
        trow = extra[LY.KEY_TERRACES][key]
        want_doors = [TP.door_row(s) for s in spots]
        check(trow.get("doors") == want_doors and trow.get("door") == want_doors[0]
              and all(set(d) == set(TC.DOOR_KEYS) for d in want_doors),
              f"{key}: the Terraces row's {len(trow.get('doors', []))} door(s), the plan's, each with the skin's cut")
        ends = [(e[TJ.E_INNER], e[TJ.E_OUTER]) for e in trow.get("ends", [])]
        want_ends = [(DP.xy_row(e.inner), DP.xy_row(e.outer)) for e in led.ends]
        check(ends == want_ends, f"{key}: the Terraces row's ends are the ledge's (the roof's headroom ends)")
        want = DP.column_holes(list(led.polygon()), mine, DP.ENV)
        holes = trow.get("holes")
        check(holes is not None and len(holes) == len(want),
              f"{key}: the Terraces row's {len(holes or [])} holes, one per rig column through the ledge "
              f"({len(want)})")


def rig_case(ctx, tower, site):
    """A synthetic envelope across the ledge's walk and edge: the guard breaks round it, every feature keeps clear."""
    _, _, mine, led, spots, _ = _context(ctx, tower, site)
    o0, o1 = TP.bands()[TP.BAND_GUARD]
    chain = LY.Chain(TP.terrace_chain(led, (o0 + o1) / 2))
    p, _, t = chain.point(chain.length / 3)
    n = (t[1], -t[0])
    c = (p[0] - n[0] * TP.WALK_W / 2, p[1] - n[1] * TP.WALK_W / 2)
    side = TP.WALK_W
    env = TP._rect(c, t, n, -side / 2, side / 2, -side / 2, side / 2)
    fake = dict(mine, **{DP.RIG: [dict(id="test.column", role="column", poly=env, z0=0.0, z1=TP.terrace_top(led))]})
    keep = TP.keep_outs(led, fake)
    runs = TP.rail_runs(led, keep)
    fe = TP.features(led, spots, keep)
    feet = [poly for _, poly in TP.footprints(fe)] + fe[TP.BEDS]
    clear = all(DL.clearance(LY.ccw(f), LY.ccw(env)) >= TP.RIG_GAP - LY.SET for f in feet)
    run_clear = all(min(DL.clearance(LY.ccw(env), [q, q, q]) for q in run) >= TP.RIG_GAP - LY.SET for run in runs)
    check(len(runs) == 2 and clear and run_clear,
          f"{tower['key']}: a rig envelope across the edge (answer 117): the guard in {len(runs)} runs RIG_GAP "
          f"{TP.RIG_GAP} off it, every bed, tree, bench and bollard clear of it")


def negatives(ctx, towers, rows, extra, site):
    tower = towers[0]
    plan, lay, mine, led, spots, st = _context(ctx, tower, site)
    view = LY.View(_tables(rows, extra))
    model = view.model_named(T.M_GUARD, view.model_named(T.M_TERRACE, view.model_named(tower["key"], 0)))
    meta = rows.meta("test.slot", LY.GROUP, T.ROLE["guard"], tower["key"])
    e = led.ends[0]
    nrm, _ = led.cut(0, 0.0)
    q = ((e.inner[0] + e.outer[0]) / 2 - nrm[0], (e.inner[1] + e.outer[1]) / 2 - nrm[1])   # past end 0's ray
    rows.box(q[0], q[1], led.z + 1, 1.0, 1.0, 1.0, finish=FINISH, meta=meta, model=model)
    start, ends = TC._walk_points(led, spots[0], TP.fins(ctx, tower, led))
    w0, w1 = TP.bands()[TP.BAND_WALK]
    chain = LY.Chain(TP.terrace_chain(led, (w0 + w1) / 2))
    # the block stands on the reachable walk: from door 1's start toward the end with the longer reach (a fin may
    # end the walk short on the other side), a tree step or half that reach, whichever is less
    s0 = chain.nearest(start)
    far = max((chain.nearest(p) for p in ends), key=lambda x: abs(x - s0))
    s = s0 + math.copysign(min(TP.TREE_STEP, abs(far - s0) / 2), far - s0)
    p, _, t = chain.point(s)
    rows.box(p[0], p[1], led.z + 1, 2.0, TP.WALK_W, 2.0, math.degrees(math.atan2(t[1], t[0])),
             finish=FINISH, meta=meta, model=model)
    column = mine[DP.RIG][0]
    cx = sum(x for x, _ in column["poly"]) / len(column["poly"])
    cy = sum(y for _, y in column["poly"]) / len(column["poly"])
    rows.box(cx, cy, (column["z0"] + column["z1"]) / 2, 1.0, 1.0, 1.0, finish=FINISH, meta=meta, model=model)
    got = TC.checks(ctx, LY.View(_tables(rows, extra)), _tables(rows, extra), tower, plan, lay, mine, st)
    key = tower["key"]
    caught = [any(not ok and key in msg and what in msg for ok, msg in got)
              for what in ("past the ends' rays", "walk from door 1 to terrace end", "rig envelopes")]
    check(all(caught), f"{key}: the checks catch a part past an end's ray, a block on the walk and a part in a rig "
                       f"envelope ({caught})")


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
        plan, lay, mine, led, spots, st = _context(ctx, tower, site)
        for passed, msg in TC.checks(ctx, view, tables, tower, plan, lay, mine, st):
            check(passed, "terrace check: " + msg)
        parts = TC.terrace_parts(view, tower)
        fe = TP.features(led, spots, TP.keep_outs(led, mine), TP.fins(ctx, tower, led))
        check(True, f"INFO {tower['key']}: {len(parts)} terrace parts; {len(fe[TP.TREES])} trees, "
                    f"{len(fe[TP.BENCHES])} benches, {len(fe[TP.BOLLARDS])} bollards, {len(fe[TP.BEDS])} beds; ends "
                    f"{', '.join('%.3f' % DL.wrap(e.deg - led.bearing) for e in led.ends)} degrees off the bearing; the "
                    f"stair's {st.layout.risers} risers a flight, its foot at {st.foot_at}")
    row_cases(ctx, towers, extra, site)
    rig_case(ctx, towers[0], site)
    _, rows2, extra2, _ = design_build(site_ctx())
    check(rows2.tables()[SR.KEY_PARTS] == rows.tables()[SR.KEY_PARTS] and extra2 == extra,
          f"terrace stable: {rows.count()} rows and the same tables on both runs")
    negatives(ctx, towers, rows, extra, site)
    bank_case(ctx)


def span_case():
    """reach_span on a straight chain: a wall across it on each side of the door ends the span a half CLEAR_PRIMARY and
    a route cell (one sample) short of it; with no wall the span runs to the chain's ends."""
    length, door, wall_at = 400.0, 200.0, (100.0, 300.0)
    chain = LY.Chain([(0.0, 0.0), (length, 0.0)])
    side = TP.WALK_W
    walls = [[(x - side / 2, -side), (x + side / 2, -side), (x + side / 2, side), (x - side / 2, side)]
             for x in wall_at]
    clear = LY.CLEAR_PRIMARY / 2 + DP.DESIGN_ROUTE_CELL
    s0, s1 = TP.reach_span(chain, (door, 0.0), walls)
    want0, want1 = wall_at[0] + side / 2 + clear, wall_at[1] - side / 2 - clear
    step = DP.DESIGN_ROUTE_CELL
    free = TP.reach_span(chain, (door, 0.0), [])
    check(want0 < s0 <= want0 + step and want1 - step <= s1 < want1 and free == (0.0, length),
          f"reach_span: walls at {wall_at} end the span at {s0:.2f}, {s1:.2f} (want within a route cell inside "
          f"{want0:.2f}, {want1:.2f}); with none {free}")


def main():
    b = TP.bands()
    check(b[TP.BAND_GUARD][1] == TP.LEDGE_W == KV.COLLAR_PROUD
          and b[TP.BAND_WALK][1] - b[TP.BAND_WALK][0] >= LY.CLEAR_PRIMARY,
          f"answer 105's bands {b} make the ledge's width (the collar's proud {KV.COLLAR_PROUD}) with a primary walk")
    joint_cases()
    span_case()
    design_cases()
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
