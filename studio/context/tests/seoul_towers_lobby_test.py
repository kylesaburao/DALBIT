#!/usr/bin/env python3
"""The towers' ground lobbies (studio/context/seoul_towers_lobby.py, with its shared layout seoul_towers_layout.py, its
lift lobby seoul_towers_lift.py and its checks seoul_towers_lobby_checks.py) on the plan core's real ctx
(seoul_plan.py's archive and Ctx) inside the Towers section (seoul_towers.section): every lobby check passes; the lift
door finish's Kit alias is there; a flat wedge's corners and a plate's pieces cover exactly what they are given (by the
writer's own transform, seoul_rows.corners); the Lifts rows carry b3's fields; lift_lobby built again at a sky floor's
height stacks on the lobby's (the same face, inward and door 1); the openings the megaframe reads are two quads a tower;
the checks catch a part in a shaft void, a part in front of the doors and a block across the lift hall's mouth; and the
section's rows are the same on a second run. Then the design towers (answers 87 to 91, 96 to 100): on a ctx with the
Site, Stadium and Production sections run, add() given tower_records(ctx, rows, sources={key: "design"}) builds each
design lobby (seoul_towers_lobby_design) and every lobby check passes on it (the drum's parts across each joint listed
as INFO); its Lifts rows carry b3's fields and stack at a sky floor; openings() gives the canopy and the joint; the
Arrivals, Terraces and BelowHeads rows are there for every design tower and absent with none; site_obstacles' portal
jambs (from the archive, no section read) match the Stadium section's jamb rows; the checks catch a part in a
megacolumn's envelope, a block across the joint's opening, a part in s5's arrival zone and a part through the ring's
glass in the middle of a bay (the self-overlap sweep); and the design rows are the same on a second run.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_lobby_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import random
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402

# The module builds archive towers only (seoul_towers.archive_towers); the suite exercises that build on every
# tower, so it sets the loft's shared SOURCE to the archive's before any record is made.
TL.SOURCE.update(dict.fromkeys(TL.SOURCE, TL.ARCHIVE))
# Below lays its raft slots under the design towers (answer 100), where they miss the archive rafts, so section() here
# builds every raft whole, as seoul_towers_raft.load_slots gives when no slots are available.
ST.RF.load_slots = lambda ctx, note=print: None

L = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
LY = runpy.run_path(str(CONTEXT / "seoul_towers_layout.py"), run_name="notmain")
LF = runpy.run_path(str(CONTEXT / "seoul_towers_lift.py"), run_name="notmain")
LC = runpy.run_path(str(CONTEXT / "seoul_towers_lobby_checks.py"), run_name="notmain")
import seoul_towers_lobby_design_plan as DPL  # noqa: E402
DESIGN = ST.TL.DESIGN
TOWERS_KEY = "Towers"   # seoul_plan.SECTIONS' key of this section: the design lobby needs the ones before it
WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "depth", "panelD", "bayWidth")   # b3: one wall for the bank
CORNER_TOL = 1e-5       # studs: a wedge's corners against the triangle's (float error only)
JAMB_TOL = 1e-3         # studs: a jamb's plan corners and z against s2's rows (the rows' rounding to DIGITS only)
AREA_TOL = 1e-3         # a plate's area error, a share: levels and pieces closer than the helpers' smallest side
                        # (seoul_towers_rows.MIN_LEG) merge, so a sliver that thin is left out
CASES = 40              # random convex polygons for the plate
SEED = 7                # the test's own random cases, fixed
SKY_Z = 2500            # a sky floor's height for the stacking case (any z above the lobby)
FIELDS = {"z", "storey", "path", "faceX", "inward", "door1Y", "pitch", "doors", "depth", "framed", "bayWidth", "panelD",
          "callPanel", "directory", "teleport"}
# answer 67's storey figures at the sky floors' finished floors (z: storey), and the street lobby's
STOREYS = {2660: 200, 2840: 213, 2500: 188, 0: 1}
FINISH = SR.FINISH_PALETTE + "Stone"
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def near(p, q):
    return all(abs(a - b) <= CORNER_TOL for a, b in zip(p, q))


def wedge_case():
    rows = SR.RowWriter()
    m = rows.model("T")
    p, e1, e2 = (1.0, 2.0), (0.6, 0.8), (0.8, -0.6)
    i = LY["flat_wedge"](rows, p, e1, 3.0, e2, 2.0, 0.5, 1.5, finish=FINISH, model=m)
    got = rows.corners(i)
    want = [(x, y, z) for x, y in (p, (p[0] + 1.8, p[1] + 2.4), (p[0] + 1.6, p[1] - 1.2)) for z in (0.5, 1.5)]
    check(len(got) == 6 and all(any(near(g, w) for g in got) for w in want),
          "flat_wedge: its six corners are the triangle's, top and bottom")


def footprint_area(row):
    shape, sx, sy, sz = row[LY["PCOL"]["shape"]], row[LY["PCOL"]["sx"]], row[LY["PCOL"]["sy"]], row[LY["PCOL"]["sz"]]
    if shape == SR.SHAPE_WEDGE:
        return sy * sz / 2
    return sx * sy


def plate_cases():
    rng = random.Random(SEED)
    worst_area, worst_out = 0.0, 0.0
    for _ in range(CASES):
        n = rng.randint(3, 12)
        r = rng.uniform(5, 80)
        angles = sorted(rng.uniform(0, 2 * math.pi) for _ in range(n))
        poly = LY["ccw"](LY["hull"]([(r * math.cos(a) * rng.uniform(0.6, 1.4), r * math.sin(a)) for a in angles]))
        if len(poly) < 3:
            continue
        rows = SR.RowWriter()
        m = rows.model("T")
        yaw = rng.choice([0.0, 22.5, 90.0, rng.uniform(-180, 180)])
        idx = LY["plate"](rows, poly, -1.0, 0.0, yaw, finish=FINISH, model=m)
        total = sum(footprint_area(rows.part(i)) for i in idx)
        worst_area = max(worst_area, abs(total - LY["area"](poly)) / LY["area"](poly))
        for i in idx:
            for c in rows.corners(i):
                worst_out = max(worst_out, LY["poly_dist"](poly, (c[0], c[1])))
    check(worst_area < AREA_TOL and worst_out <= ST.TR.MIN_LEG,
          f"plate: {CASES} convex polygons covered exactly (area error {worst_area:.2e}, a corner at most "
          f"{worst_out:.2e} outside)")


def lifts_cases(ctx, tables):
    lifts = tables[LY["KEY_LIFTS"]]
    for tower in ST.tower_records(ctx):
        row = lifts[tower["key"]][LY["FLOOR_LOBBY"]]
        void = LF["shaft_voids"](LF["lift_layout"](ctx, tower), row["z"])[0]["rect"]
        check(set(row) == FIELDS and row["inward"] in (-1, 1) and row["doors"] == LF["LIFTS"]
              and row["storey"] == STOREYS[0] and abs(row["depth"] - (void[2] - void[0])) <= LF["TOL"]
              and row["framed"] is False and row["bayWidth"] > 0 and row["panelD"] > 0,
              f"{tower['key']} Lifts.Lobby: {sorted(row)}; z {row['z']}, storey {row['storey']}, depth "
              f"{row['depth']}, framed {row['framed']}, bayWidth {row['bayWidth']:.3f}, panelD {row['panelD']}, "
              f"faceX {row['faceX']:.3f}, inward "
              f"{row['inward']}, door1Y {row['door1Y']:.3f}, pitch {row['pitch']}, call panel "
              f"{tuple(round(v, 3) for v in row['callPanel'].values())}, directory "
              f"{tuple(round(v, 3) for v in row['directory'].values())}, teleport "
              f"{tuple(round(v, 3) for v in row['teleport'].values())}")
        rows = ctx.rows()
        towers = ST.tower_records(ctx, rows)
        sky = towers[[t["key"] for t in towers].index(tower["key"])]
        model, srow = LF["lift_lobby"](rows, sky, SKY_Z, sky["model"], ctx=ctx, ids=ST.TR.HouseIds(),
                                      floor_key=LY["FLOOR_SKY"])
        view = LY["View"](rows.tables())
        lay = LF["lift_layout"](ctx, sky)
        doors = LF["check_doors"](view, model, lay, SKY_Z, tower["key"])
        check(srow["faceX"] == row["faceX"] and srow["door1Y"] == row["door1Y"] and srow["inward"] == row["inward"]
              and srow["z"] == SKY_Z and all(ok for ok, _ in doors) and set(srow) == FIELDS,
              f"{tower['key']}: lift_lobby at z {SKY_Z} stacks on the lobby's landing, its doors as b3's")
        ops = L["openings"](ctx, tower)
        check(len(ops) == 2 and all(len(p) == 4 and abs(LY["area"](p)) > 1 for p in ops),
              f"{tower['key']}: openings() gives the entrance with its canopy and the gallery junction")


def negative_cases(ctx):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    extra = L["add"](ctx, rows, towers)
    tower = towers[0]
    lay = LF["lift_layout"](ctx, tower)
    void = LF["shaft_voids"](lay, 0.0)[0]
    x0, y0, x1, y1 = void["rect"]
    rows.box((x0 + x1) / 2, (y0 + y1) / 2, 1.0, 1.0, 1.0, 1.0, finish=FINISH, model=tower["model"])
    fc = LF["front_clear"](lay, 0.0)["rect"]
    rows.box((fc[0] + fc[2]) / 2, (fc[1] + fc[3]) / 2, 1.0, 1.0, 1.0, 1.0, finish=FINISH, model=tower["model"])
    mouth_x = lay["x"](lay["um"] + LY["CLEAR_PRIMARY"] / 2)
    rows.box(mouth_x, lay["cy"], 2.0, 2 * LY["CLEAR_PRIMARY"], 4 * LY["CLEAR_PRIMARY"], 4.0, finish=FINISH,
             model=tower["model"])
    tables = rows.tables()
    tables.update(extra)
    view = LY["View"](tables)
    clear = LF["check_clear"](view, lay, 0.0, tower["key"])
    model = view.model_named(tower["key"], 0)
    lobby = view.model_named(LY["M_LOBBY"], model)
    routes = LC["check_routes"](ctx, view, tower, lobby)
    check(not clear[0][0] and not clear[-1][0] and not routes[0][0],
          f"{tower['key']}: the checks catch a part in shaft 1, a part in front of the doors and a block across the "
          f"lift hall's mouth")


def site_ctx():
    """A ctx with the sections before Towers run (the design lobby reads Production's and Stadium's rows)."""
    ctx = make_ctx()
    order = [k for k, _ in PLAN["SECTIONS"]]
    for key, stem in PLAN["SECTIONS"][:order.index(TOWERS_KEY)]:
        ctx.tables[key] = PLAN["load_section"](stem, lambda _: None)["section"](ctx)
    return ctx


def design_build(ctx):
    """The design towers' records, rows and tables: foundations and lobbies, as section() would with SOURCE design."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources={key: DESIGN for key in ST.TL.SOURCE})
    for record, row in zip(towers, ST.TOWERS):
        ST.add_foundation(ctx, rows, record, row[5])
    extra = L["add"](ctx, rows, towers)
    return towers, rows, extra


def design_tables(rows, extra):
    tables = rows.tables()
    tables.update(extra)
    return tables


def jamb_parity(ctx):
    """site_obstacles' jambs (the archive's boxes as s2 builds them) against the Stadium section's rows of each."""
    reader = SR.reader(ctx.section(DPL.SECTION_STADIUM))
    decoded = reader.decoded()
    built = {}
    for k, row in enumerate(decoded[SR.KEY_PARTS], start=1):
        sid = decoded[SR.KEY_META][row[LY["PCOL"]["meta"]] - 1][0]
        built.setdefault(sid, []).append(reader.corners(k))
    jambs = DPL.site_obstacles(ctx)[DPL.JAMBS]
    worst = 0.0
    for j in jambs:
        cs = [p for part in built.get(j["id"], []) for p in part]
        if len(cs) == 0:
            worst = math.inf
            continue
        gaps = []   # per edge of the pure box: (how far the rows reach past it, how far the nearest stops short)
        n = len(j["poly"])
        for k in range(n):
            e0, e1 = j["poly"][k], j["poly"][(k + 1) % n]
            ln = math.dist(e0, e1)
            out = [((p[0] - e0[0]) * (e1[1] - e0[1]) - (p[1] - e0[1]) * (e1[0] - e0[0])) / ln for p in cs]
            gaps += [max(out), -max(out)]
        worst = max([worst, abs(min(p[2] for p in cs) - j["z0"]), abs(max(p[2] for p in cs) - j["z1"])] + gaps)
    check(len(jambs) > 0 and worst <= JAMB_TOL,
          f"site_obstacles' {len(jambs)} portal jambs from the archive are the boxes round the Stadium's jamb rows "
          f"(every row inside, every side reached, z the same) within {worst:.5f} (JAMB_TOL {JAMB_TOL})")


def design_negatives(ctx, towers, rows, extra):
    """A part in a megacolumn's envelope, a block across the joint's opening, a part in s5's zone, a part through the
    ring's glass mid-bay (a kit tower's: through the cove mid-wall): each caught, on a tower off the kit when there is
    one."""
    tower = next((t for t in towers if not ST.is_kit(t)), towers[0])
    plan = DPL.design_plan(ctx, tower)
    site = DPL.near(DPL.site_obstacles(ctx), plan)
    column = site[DPL.COLUMNS][0]
    model = LY["View"](design_tables(rows, extra)).model_named(LY["M_LOBBY"], tower["model"])
    cx = sum(p[0] for p in column["env"]) / len(column["env"])
    cy = sum(p[1] for p in column["env"]) / len(column["env"])
    rows.box(cx, cy, column["z1"] / 2, 1.0, 1.0, 1.0, finish=FINISH, model=model)
    ox, oy = plan["opening"]
    rows.box(ox, oy, 2.0, 4 * LY["CLEAR_PRIMARY"], 4 * LY["CLEAR_PRIMARY"], 4.0, finish=FINISH, model=model)
    zone = extra[LY["KEY_ARRIVALS"]][tower["key"]]
    rows.box((zone["x0"] + zone["x1"]) / 2, (zone["y0"] + zone["y1"]) / 2, 1.0, 1.0, 1.0, 1.0, finish=FINISH,
             model=model)
    glass, (e0, e1) = (plan["wall"], plan["entrance"]) if plan["kit"] else (plan["glass"], plan["entrance"])
    bays = [k for k in range(glass.n) if glass.cum[k + 1] < e0 or glass.cum[k] > e1]   # facets clear of the door
    a, b, _ = glass.edge(max(bays, key=lambda k: glass.cum[k + 1] - glass.cum[k]))
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    z_mid = LY["ZC"] - ST.COVE_DROP + ST.COVE_T / 2 if plan["kit"] else 1.0   # the cove's ledge, or the glass's foot
    rows.box(mid[0], mid[1], z_mid, 1.0, 1.0, 1.0, finish=FINISH, model=model)
    got = LC["checks"](ctx, design_tables(rows, extra), towers)
    key = tower["key"]
    caught = [any(not ok and key in msg and what in msg for ok, msg in got)
              for what in (column["id"], "route from the street door to " + DPL.ROUTE_OPENING, "arrival zone open",
                           "non-decor parts overlap")]
    check(all(caught), f"{key}: the checks catch a part in {column['id']}'s envelope, a block across the joint's "
                       f"opening, a part in s5's arrival zone and a part through the ring's glass mid-bay ({caught})")


def design_cases():
    ctx = site_ctx()
    towers, rows, extra = design_build(ctx)
    tables = design_tables(rows, extra)
    for passed, msg in LC["checks"](ctx, tables, towers):
        check(passed, "design check: " + msg)
    for tower in towers:
        key = tower["key"]
        row = extra[LY["KEY_LIFTS"]][key][LY["FLOOR_LOBBY"]]
        sky_rows = ctx.rows()
        sky = ST.tower_records(ctx, sky_rows, sources={key: DESIGN})[[t["key"] for t in towers].index(key)]
        _, srow = LF["lift_lobby"](sky_rows, sky, SKY_Z, sky["model"], ctx=ctx, ids=ST.TR.HouseIds(),
                                   floor_key=LY["FLOOR_SKY"])
        check(set(row) == FIELDS and row["storey"] == STOREYS[0] and all(srow[f] == row[f] for f in WALL_FIELDS),
              f"{key} (design) Lifts.Lobby: b3's fields, storey {row['storey']}, faceX {row['faceX']:.3f}, door1Y "
              f"{row['door1Y']:.3f}, inward {row['inward']}; a landing at z {SKY_Z} on the same wall")
        ops = L["openings"](ctx, tower)
        plan = DPL.design_plan(ctx, tower)
        zone, terrace = extra[LY["KEY_ARRIVALS"]].get(key), extra[LY["KEY_TERRACES"]].get(key)
        n_ops = 2 if plan["street_door"] else 1   # the canopy (with a street door) and the joint
        check(len(ops) == n_ops and all(len(p) >= 3 and abs(LY["area"](p)) > 1 for p in ops) and zone is not None
              and terrace is not None and terrace["z"] == plan["z"]["terrace"]
              and key in extra[DPL.KEY_BELOW_HEADS],
              f"{key} (design): openings() gives the canopy ({plan['street_door']}) and the joint; Arrivals x {zone['x0']:.1f} to "
              f"{zone['x1']:.1f}, y {zone['y0']:.1f} to {zone['y1']:.1f}; Terraces at z {terrace['z']}, "
              f"{len(terrace['outline'])} outline points")
        ring_roof = "" if plan["kit"] else f", the ring's roof {LY['area'](plan['band']):.0f}"
        check(True, f"INFO {key} (design): lobby floor {LY['area'](plan['lobby']):.0f} square studs (the hall "
                    f"{LY['area'](plan['hall']):.0f}, the neck {LY['area'](plan['neck']):.0f}){ring_roof}")
    jamb_parity(ctx)
    _, rows2, extra2 = design_build(site_ctx())
    check(rows2.tables()[SR.KEY_PARTS] == rows.tables()[SR.KEY_PARTS] and extra2 == extra,
          f"design stable: {rows.count()} rows and the same tables on both runs")
    design_negatives(ctx, towers, rows, extra)


def main():
    ctx = make_ctx()
    tables = ST.section(ctx)
    for passed, msg in L["checks"](ctx, tables):
        check(passed, "check: " + msg)
    for passed, msg in LC["check_kit"]():
        check(passed, msg)
    wedge_case()
    plate_cases()
    lifts_cases(ctx, tables)
    negative_cases(ctx)
    got = {z: LF["storey"](z) for z in STOREYS}
    check(got == STOREYS, f"storey (answer 67): {got}")
    again = ST.section(make_ctx())
    check(again[SR.KEY_PARTS] == tables[SR.KEY_PARTS] and again[LY["KEY_LIFTS"]] == tables[LY["KEY_LIFTS"]],
          f"stable: {len(tables[SR.KEY_PARTS])} section rows and the same Lifts on both runs")
    check(set(tables) & {LY["KEY_ARRIVALS"], LY["KEY_TERRACES"], DPL.KEY_BELOW_HEADS} == set(),
          "archive towers only: no Arrivals, Terraces or BelowHeads table (SeoulPlan unchanged)")
    design_cases()
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
