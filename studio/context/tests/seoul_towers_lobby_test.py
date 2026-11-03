#!/usr/bin/env python3
"""The towers' ground lobbies (studio/context/seoul_towers_lobby.py, with its shared layout seoul_towers_layout.py, its
lift lobby seoul_towers_lift.py and its checks seoul_towers_lobby_checks.py) on the plan core's real ctx
(seoul_plan.py's archive and Ctx) inside the Towers section (seoul_towers.section): every lobby check passes; the lift
door finish's Kit alias is there; a flat wedge's corners and a plate's pieces cover exactly what they are given (by the
writer's own transform, seoul_rows.corners); the Lifts rows carry b3's fields; lift_lobby built again at a sky floor's
height stacks on the lobby's (the same face, inward and door 1); the openings the megaframe reads are two quads a tower;
the checks catch a part in a shaft void, a part in front of the doors and a block across the lift hall's mouth; and the
section's rows are the same on a second run. Run from the repo root:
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

L = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
LY = runpy.run_path(str(CONTEXT / "seoul_towers_layout.py"), run_name="notmain")
LF = runpy.run_path(str(CONTEXT / "seoul_towers_lift.py"), run_name="notmain")
LC = runpy.run_path(str(CONTEXT / "seoul_towers_lobby_checks.py"), run_name="notmain")
CORNER_TOL = 1e-5       # studs: a wedge's corners against the triangle's (float error only)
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
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
