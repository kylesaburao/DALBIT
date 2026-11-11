#!/usr/bin/env python3
"""The towers' crowns (studio/context/seoul_towers_crown.py and its band, gate and checks files) on the plan core's
real ctx. On the archive records (every tower switched to the archive source in this test only) and on the kit
records (the committed source: every tower built by its kit tower module, which owns its crown) add() writes nothing
and returns {}. On the design records off the kit (every tower switched to the design source with no kit tower module,
in this test only: the towers the crowns build for) it builds the three crowns on its own writer, and every
check of the crowns' passes: the heights (NEEDLE's apex at the archive's top and the mast at NEEDLE_TOP, GUST's step at
the archive's top, SKY GATE's beam at 785 m and top at 800 m), each loft ending at its crown's foot, part sizes, the
runs' rows (five: GUST's outline, SKY GATE's two frame edges and two curved lines, through seoul_towers_lines' Runs API),
the pod inside the opening, no face coplanar with the facade's top, the chunk models. Unit checks cover the solids, the
Runs API's gaps (GUST's outline) and the exports for the sky and lift steps: SKY GATE's core offset (the one
seoul_towers_lift.DESIGN_CORE_OFFSET derives, so lift_layout's core moves by it with no recursion) and the far face's
door (CLEAR_PRIMARY wide, DOOR_H tall, its two jambs and head, no part in its clear way, on the line out of the hall's
mouth). Run from the repo root:
    python3 studio/context/tests/seoul_towers_crown_test.py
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
import seoul_towers as ST  # noqa: E402
import seoul_towers_crown_band as CB  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_lines as LN  # noqa: E402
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


def no_kit_spec(ctx, key):
    """seoul_towers_kit.spec with no kit tower module: the tower is off the kit."""
    return None


def design_records(ctx, rows=None):
    """Every tower on the design source off the kit (seoul_towers_kit.spec None while the records are made)."""
    spec = KT.spec
    KT.spec = no_kit_spec
    try:
        return ST.tower_records(ctx, rows, sources={k: TL.DESIGN for k in TL.SOURCE})
    finally:
        KT.spec = spec


# ---------------------------------------------------------------------------------------------------- the checks
def check_archive(ctx, report):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources={k: TL.ARCHIVE for k in TL.SOURCE})
    before = rows.count()
    got = CR["add"](ctx, rows, towers)
    report(got == {} and rows.count() == before, "archive towers: add() writes no row and returns {}")
    lines = CR["checks"](ctx, {}, towers)
    report(len(lines) == 1 and lines[0][0] and INFO in lines[0][1], "archive towers: checks give one INFO line")


def check_kit(ctx, report):
    """The committed records: every tower on the kit, so its crown is its kit tower module's and none is built here."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    before = rows.count()
    got = CR["add"](ctx, rows, towers)
    report(all(ST.is_kit(t) for t in towers) and got == {} and rows.count() == before,
           "kit towers: add() writes no row and returns {}")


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
    tiers, apex, base = (CR["figure"](crowns["Needle"], n) for n in ("tiers", "apex", "pointBase"))
    report(tiers == CR["TIERS"] and apex - base >= CR["MIN_POINT"],
           f"Needle: {tiers} tiers, the point {apex - base:.1f} tall (at least {CR['MIN_POINT']})")
    shapes = {tuple(sorted(c)) for c in got[CR["CROWNS_KEY"]]}
    report(len(shapes) == 1, f"Crowns: one entry shape for every tower {sorted(shapes)}")
    domains = {d["id"]: d for d in got[CR["DOMAINS_KEY"]]}
    want = {"house.Gust.outline.001": CR["TOPOLOGY_RING"], "house.SkyGate.frame_edge.001": CR["TOPOLOGY_RING"],
            "house.SkyGate.frame_edge.002": CR["TOPOLOGY_RING"], "house.SkyGate.curve_line.001": CR["TOPOLOGY_PATH"],
            "house.SkyGate.curve_line.002": CR["TOPOLOGY_PATH"]}
    report({k: d["topology"] for k, d in domains.items()} == want, f"runs: the brief's five, {sorted(domains)}")
    for rid, d in sorted(domains.items()):
        print(f"{INFO} {rid}: {d['topology']}, {d['sampleCount']} samples")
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


def check_door(ctx, report):
    """SKY GATE's core offset as the lift layout takes it, and the far face's door on the crowns' own writer."""
    rows = ctx.rows()
    towers = design_records(ctx, rows)
    gate = next(t for t in towers if t["key"] == "SkyGate")
    off = CR["sky_gate_core_offset"](ctx, gate)
    lay = LF.lift_layout(ctx, gate)
    want = (gate["centre"][0] + off["x"], gate["centre"][1] + off["y"])
    report(callable(LF.DESIGN_CORE_OFFSET["SkyGate"]) and abs(lay["cx"] - want[0]) <= TOL
           and abs(lay["cy"] - want[1]) <= TOL,
           f"SkyGate's core at the derived offset: ({lay['cx']:.2f}, {lay['cy']:.2f}), {off['studs']:.1f} studs")
    d = CR["sky_gate_door"](ctx, gate)
    mouth = lay["x"](lay["um"] + GATE["CLEAR_PRIMARY"] / 2)
    report(d["width"] == GATE["CLEAR_PRIMARY"] and abs(d["head"] - d["sill"] - LY.DOOR_H) <= TOL
           and abs(d["centre"][0] - mouth) <= TOL,
           f"the far face's door: {d['width']} wide, {d['head'] - d['sill']:.1f} tall, at x {d['centre'][0]:.2f} "
           f"(the line out of the hall's mouth {mouth:.2f})")
    CR["add"](ctx, rows, towers)
    view = LY.View(rows.tables())
    roles = [view.metas[view.col(i, "meta") - 1][0].split(".")[2] for i in range(1, len(view.parts) + 1)
             if view.col(i, "meta") != 0]
    report(roles.count(GATE["C_DOOR"]) == 3, f"the door's frame: {roles.count(GATE['C_DOOR'])} members (two jambs and "
                                             f"a head)")
    a = [GATE["plan"](GATE["geometry"](ctx, gate), s, d["t"] + e) for s in (d["sFloor"], d["sPod"])
         for e in (-d["width"] / 2, d["width"] / 2)]
    box = (min(p[0] for p in a), min(p[1] for p in a), d["sill"] + LY.STAND_Z, max(p[0] for p in a),
           max(p[1] for p in a), d["head"] - ST.SET)
    hit = [i for i in range(1, len(view.parts) + 1) if LY.hits(view, i, box)]
    report(len(hit) == 0, f"the door's clear way from the lobby's floor edge to the pod: {len(hit)} parts in it")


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


def check_gaps(ctx, report):
    """seoul_towers_lines' Runs.ring with gaps, as GUST's outline uses it: a gap builds no segment and takes no sample."""
    rows = ctx.rows()
    tower = dict(key="Probe", sourceId="Probe", model=rows.model("Probe", 0, SR.STREAM_PERSISTENT))
    runs = LN.Runs(rows, TR.HouseIds(), tower)
    up = (0.0, 0.0, 1.0)
    square = [((0.0, 0.0, 0.0), up), ((UNIT, 0.0, 0.0), up), ((UNIT, UNIT, 0.0), up), ((0.0, UNIT, 0.0), up)]
    rid = runs.ring(CR["OUTLINE"], square, CR["LINE_W"], gaps={1, 3})
    dec = rows.decoded()
    attrs = {}
    for part, name, value in dec[SR.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    samples = sorted(a[SR.ATTR_SHOW_SAMPLE] for a in attrs.values())
    model = runs.show[0][CR["RUN_MODEL_KEY"]]
    report(rid == "house.Probe.outline.001" and runs.domains[0]["sampleCount"] == 2 and samples == [1, 2]
           and runs.parts == 2 and all(a[SR.ATTR_SHOW_DOMAIN] == rid for a in attrs.values())
           and dec[SR.KEY_MODELS][model - 1][1] == tower["model"],
           f"Runs.ring with gaps 1 and 3: the square's two other sides, samples {samples}, in its run model")


def main():
    fails = []

    def report(passed, msg):
        print(("PASS " if passed else "FAIL ") + msg)
        if not passed:
            fails.append(msg)

    ctx = make_ctx()
    check_archive(ctx, report)
    check_kit(ctx, report)
    towers = check_design(ctx, report)
    check_exports(ctx, towers, report)
    check_door(ctx, report)
    check_solids(report)
    check_gaps(ctx, report)
    print("ALL PASS" if not fails else f"{len(fails)} FAILED")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
