#!/usr/bin/env python3
"""The towers' crowns (studio/context/seoul_towers_crown.py and its band, gate and checks files) on the plan core's
real ctx. On the archive records (today's committed plan) add() writes nothing and returns {}. On the design records
(every tower switched to the design source in this test only) it builds the three crowns on its own writer, and every
check of the crowns' passes: the heights (NEEDLE's apex at the archive's top and the mast at NEEDLE_TOP, GUST's step at
the archive's top, SKY GATE's beam at 785 m and top at 800 m), part sizes, the runs' rows, the pod inside the opening,
no face coplanar with the facade's top, the chunk models. Unit checks cover the solids, the runs adapter and the
exports for the sky and lift steps. Run from the repo root:
    python3 studio/context/tests/seoul_towers_crown_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.

Until s4-loft trims the design lofts at the crown's foot (NEEDLE's body at 800 m, GUST's at 97% of its top), `trimmed`
ends a design record's rings there (the loft's envelope at the foot as the last ring), as the trimmed loft will; for a
loft that already ends there it returns the record unchanged.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_crown_band as CB  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

CR = runpy.run_path(str(CONTEXT / "seoul_towers_crown.py"), run_name="notmain")
GATE = runpy.run_path(str(CONTEXT / "seoul_towers_crown_gate.py"), run_name="notmain")
INFO = "INFO"
TOL = 1e-6
UNIT = 10.0              # the unit solid's side (studs) in the geometry checks


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def trimmed(ctx, record):
    foot = CR["crown_foot"](ctx, record)
    if record["top"] <= foot + TOL:
        return record
    last = [(round(p[0], ST.FACADE_DIGITS), round(p[1], ST.FACADE_DIGITS)) for p in ST.envelope(record, foot)]
    rings = [(z, pts) for z, pts in record["rings"] if z < foot - TOL] + [(foot, last)]
    return dict(record, rings=rings, top=foot)


def design_records(ctx, rows=None):
    towers = ST.tower_records(ctx, rows, sources={k: TL.DESIGN for k in TL.SOURCE})
    return [trimmed(ctx, t) for t in towers]


# ---------------------------------------------------------------------------------------------------- the checks
def check_archive(ctx, report):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    before = rows.count()
    got = CR["add"](ctx, rows, towers)
    report(got == {} and rows.count() == before, "archive towers: add() writes no row and returns {} (SeoulPlan as "
                                                 "committed)")
    lines = CR["checks"](ctx, {}, towers)
    report(len(lines) == 1 and lines[0][0] and INFO in lines[0][1], "archive towers: checks give one INFO line")


def check_design(ctx, report):
    rows = ctx.rows()
    towers = design_records(ctx, rows)
    got = CR["add"](ctx, rows, towers)
    tables = rows.tables()
    tables.update(got)
    keys = [c["key"] for c in got.get(CR["CROWNS_KEY"], [])]
    report(keys == [t["key"] for t in towers], f"design towers: a crown each {keys}")
    for passed, msg in CR["checks"](ctx, tables, towers):
        report(passed, f"crown check: {msg}")
    crowns = {c["key"]: c for c in got[CR["CROWNS_KEY"]]}
    needle = crowns["Needle"]
    report(needle["tiers"] == CR["TIERS"] and needle["apex"] - needle["pointBase"] >= CR["MIN_POINT"],
           f"Needle: {needle['tiers']} tiers, the point {needle['apex'] - needle['pointBase']:.1f} tall (at least "
           f"{CR['MIN_POINT']})")
    domains = {d["id"]: d for d in got[CR["DOMAINS_KEY"]]}
    want = {"house.Gust.outline.001": CR["TOPOLOGY_RING"], "house.SkyGate.frame_edge.001": CR["TOPOLOGY_RING"],
            "house.SkyGate.curve_line.001": CR["TOPOLOGY_PATH"], "house.SkyGate.curve_line.002": CR["TOPOLOGY_PATH"]}
    report({k: d["topology"] for k, d in domains.items()} == want, f"runs: the brief's four, {sorted(domains)}")
    return towers


def check_exports(ctx, towers, report):
    by = {t["key"]: t for t in towers}
    room = CR["needle_room"](ctx, by["Needle"])
    report(abs(room["z1"] - room["z0"] - CR["BAND_H"]) <= TOL and room["level"] > room["z0"]
           and all(LY.inside(LY.ccw(room["outline"]), p) for p in room["glass"]),
           f"needle_room: z {room['z0']:.3f} to {room['z1']:.3f} (BAND_H), level {room['level']:.3f}, the glass line "
           f"inside the outline")
    gate = by["SkyGate"]
    pod = CR["sky_gate_pod"](ctx, gate)
    report(pod["x1"] > pod["x0"] and pod["y1"] > pod["y0"] and pod["z1"] - pod["level"] == CR["BAND_H"]
           and len(pod["corners"]) == 4, f"sky_gate_pod: {pod['x1'] - pod['x0']:.1f} by {pod['y1'] - pod['y0']:.1f}, "
                                         f"level {pod['level']:.3f}")
    off = CR["sky_gate_core_offset"](ctx, gate)
    g = GATE["geometry"](ctx, gate)
    away = -(off["x"] * g["across"][0] + off["y"] * g["across"][1])
    report(off["studs"] >= 0 and abs(away - off["studs"]) <= TOL and off["have"] + off["studs"] >= off["need"] - TOL,
           f"sky_gate_core_offset: {off['studs']:.1f} studs away from the axis ({off['x']:.1f}, {off['y']:.1f}) "
           f"gives the hall {off['need']} (has {off['have']:.1f})")


def check_solids(report):
    square = [(0.0, 0.0), (UNIT, 0.0), (UNIT, UNIT), (0.0, UNIT)]
    roof = (TR.unit((1.0, 0.0, 1.0)), UNIT / math.sqrt(2), CB.ROOF)   # x + z <= UNIT
    s = CB.Solid(square, 0.0, UNIT, [roof])
    lo, hi = s.span((UNIT / 2, UNIT / 2))
    report(abs(lo) <= TOL and abs(hi - UNIT / 2) <= TOL, f"Solid.span: under a 45 degree roof at x {UNIT / 2}: "
                                                         f"{lo:.3f} to {hi:.3f}")
    report(len(s.cut_face(0)) == 4, "Solid.cut_face: the roof's face is a quad")
    span = CB.chord_span(square, (UNIT / 2, UNIT / 2), (1.0, 0.0), (0.0, 1.0), 0.0)
    report(span is not None and abs(span[0] + UNIT / 2) <= TOL and abs(span[1] - UNIT / 2) <= TOL,
           f"chord_span: across the square's middle {span}")
    tri = CB.clip3([(0.0, 0.0, 0.0), (UNIT, 0.0, 0.0), (UNIT, UNIT, 0.0), (0.0, UNIT, 0.0)], (1.0, 0.0, 0.0), UNIT / 2)
    report(len(tri) == 4 and max(p[0] for p in tri) <= UNIT / 2 + TOL, "clip3: half the square stays")


def check_adapter(ctx, report):
    rows = ctx.rows()
    tower = dict(key="Probe", model=rows.model("Probe", 0, SR.STREAM_PERSISTENT))
    runs = CR["LocalRuns"](rows)
    run = runs.open(tower, CR["OUTLINE"], CR["TOPOLOGY_RING"])
    pts = [(0.0, 0.0, 0.0), (UNIT, 0.0, 0.0), (UNIT, UNIT, 0.0), (0.0, 0.0, 0.0)]
    runs.path(run, pts, [(0.0, 0.0, 1.0)] * len(pts))
    domains, show = runs.tables()
    dec = rows.decoded()
    attrs = {}
    for part, name, value in dec[SR.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    samples = sorted(a[SR.ATTR_SHOW_SAMPLE] for a in attrs.values())
    report(domains == [dict(id="house.Probe.outline.001", group="Probe", topology=CR["TOPOLOGY_RING"], sampleCount=3,
                            origin=0, direction=1, radius=1)]
           and show[CR["SHOW_RUNS"]] == [{CR["RUN_MODEL_KEY"]: run["model"], CR["RUN_ID_KEY"]: run["id"]}]
           and samples == [1, 2, 3] and all(a[SR.ATTR_SHOW_DOMAIN] == run["id"] for a in attrs.values())
           and dec[SR.KEY_MODELS][run["model"] - 1][1] == tower["model"],
           f"LocalRuns: one ring run, its domain row, its Show.Runs row and three strips with ShowDomain and "
           f"ShowSample {samples}")


def main():
    fails = []

    def report(passed, msg):
        print(("PASS " if passed else "FAIL ") + msg)
        if not passed:
            fails.append(msg)

    ctx = make_ctx()
    check_archive(ctx, report)
    towers = check_design(ctx, report)
    check_exports(ctx, towers, report)
    check_solids(report)
    check_adapter(ctx, report)
    print("ALL PASS" if not fails else f"{len(fails)} FAILED")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
