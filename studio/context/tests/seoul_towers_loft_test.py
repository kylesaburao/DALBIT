#!/usr/bin/env python3
"""The towers' lofts (studio/context/seoul_towers_loft.py) and seoul_towers' footprints on the plan core's real ctx:
the archive source gives today's rings and rafts exactly; every design spec, switched on in this test only, passes
check_lofts and the lobby's inset; GUST's top turns its spec's twist against its base; footprints gives each tower's
two CCW plan polygons without section(), ctx.section() or ctx.district(). Run from the repo root:
    python3 studio/context/tests/seoul_towers_loft_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402

TURN_TOL = 0.5          # degrees: GUST's top against its base after FACADE_DIGITS rounding
FOOTPRINT_PARTS = (ST.FOOTPRINT_TOWER, ST.FOOTPRINT_GALLERY)
INFO = "INFO"
GUST = "Gust"


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def oracle_records(ctx):
    """The archive's rings and centres exactly as tower_records built them before the loft module (the oracle)."""
    out = {}
    for key, _, _, _, mass, _, _, _ in ST.TOWERS:
        rings = []
        for ring in ctx.objects[mass]["geometry"]["rings_m"]:
            z = round(ctx.z(ring[0][2]), ST.FACADE_DIGITS)
            pts = []
            for x, y, _ in ring:
                px, py = ctx.xy(x, y)
                pts.append((round(px, ST.FACADE_DIGITS), round(py, ST.FACADE_DIGITS)))
            rings.append((z, pts))
        base = rings[0][1]
        centre = (round(sum(p[0] for p in base) / len(base), ST.FACADE_DIGITS),
                  round(sum(p[1] for p in base) / len(base), ST.FACADE_DIGITS))
        out[key] = (rings, centre)
    return out


def oracle_raft(ctx, fid):
    g = ctx.objects[fid]["geometry"]
    x, y = ctx.xy(g["center"][0], g["center"][1])
    return (x, y), tuple(ctx.studs(s) for s in g["size"]), ctx.yaw(g["rotation_z_deg"])


def check_archive(ctx, report):
    oracle = oracle_records(ctx)
    for t, row in zip(ST.tower_records(ctx), ST.TOWERS):
        rings, centre = oracle[t["key"]]
        report(repr(t["rings"]) == repr(rings) and repr(TL.archive_rings(ctx, row[4])) == repr(rings),
               f"{t['key']}: archive rings equal the oracle's byte for byte ({len(rings)} rings)")
        report(t["centre"] == centre and t["source"] == TL.ARCHIVE, f"{t['key']}: centre {t['centre']}, archive")
        got = TL.foundation_box(ctx, t["key"], t["rings"], t["source"])
        report(repr(got) == repr(oracle_raft(ctx, row[5])), f"{t['key']}: the archive raft unchanged {got}")


def check_design(ctx, report):
    towers = ST.tower_records(ctx, sources={k: TL.DESIGN for k in TL.SOURCE})
    for passed, msg in ST.check_lofts(ctx, towers):
        if INFO not in msg:
            report(passed, f"design {msg}")
    for t in towers:
        insets = [TLY.inset(TLY.ccw(pts), TLY.GLASS_IN) for _, pts in t["rings"]]
        report(all(TL.convex_ccw(p) for p in insets), f"{t['key']} design: every ring's glass line (the lobby's "
                                                       f"inset) stays strictly convex")
        report(t["sides"] == TL.DESIGN_SPECS[t["key"]]["sides"], f"{t['key']} design: {t['sides']} sides")
    gust = next(t for t in towers if t["key"] == GUST)
    (_, base), (_, top) = gust["rings"][0], gust["rings"][-1]
    cb, ct = TL.vertex_mean(base), TL.vertex_mean(top)
    turn = math.degrees(math.atan2(top[0][1] - ct[1], top[0][0] - ct[0])
                        - math.atan2(base[0][1] - cb[1], base[0][0] - cb[0]))
    turn = (turn + 180) % 360 - 180
    want = TL.DESIGN_SPECS[GUST]["twist"]
    report(abs(turn - want) <= TURN_TOL, f"Gust design: the top ring turns {turn:.2f} degrees against the base "
                                         f"(spec {want})")


def check_profiles(report):
    hollow = TL.DESIGN_SPECS["SkyGate"]["faces"][TL.PU]
    lo, hi = min(v for _, v in hollow), max(v for _, v in hollow)
    samples = [TL.monotone(hollow, i / 100) for i in range(101)]
    report(all(lo <= v <= hi for v in samples), f"monotone: SKY GATE's hollow face stays within {lo} to {hi}")
    sides = 12
    regular = [(math.cos(2 * math.pi * k / sides), math.sin(2 * math.pi * k / sides)) for k in range(sides)]
    report(TL.principal_yaw(regular) is None, "principal_yaw: a regular polygon has no long axis")


def check_footprints(report):
    ctx = make_ctx()

    def refuse(*_):
        raise RuntimeError("footprints called a section-time ctx method")

    ctx.section = ctx.district = ctx.plate_openings = refuse
    got = ST.footprints(ctx)
    names = [t[3] for t in ST.TOWERS]
    report(len(got) == len(names) * len(FOOTPRINT_PARTS)
           and sorted((f["name"], f["part"]) for f in got) == sorted((n, p) for n in names for p in FOOTPRINT_PARTS),
           f"footprints: {len(got)} polygons, a tower and a gallery per tower, without section()")
    report(all(TL.area(f["points"]) > 0 for f in got), "footprints: every polygon CCW")
    for t in ST.tower_records(ctx):
        poly = next(f["points"] for f in got if f["name"] == t["nameEn"] and f["part"] == ST.FOOTPRINT_TOWER)
        report(all(TLY.inside(poly, p) for p in t["rings"][0][1]), f"{t['nameEn']}: the tower polygon holds the base")
    reach = ST.reach(ctx)
    report(sorted(reach) == sorted(names) and all(v > 0 for v in reach.values()), f"reach: {reach}")


def main():
    fails = []

    def report(passed, msg):
        print(("PASS " if passed else "FAIL ") + msg)
        if not passed:
            fails.append(msg)

    ctx = make_ctx()
    check_archive(ctx, report)
    check_design(ctx, report)
    check_profiles(report)
    check_footprints(report)
    print("ALL PASS" if not fails else f"{len(fails)} FAILED")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
