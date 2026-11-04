#!/usr/bin/env python3
"""The design lobby floor's single source (seoul_towers_lobby_design_plan.design_plan(ctx, tower)["z"]["floor_top"]),
which b2's Below landings and stair tops and b1's stadium concourse slab cut read: for every design tower
(seoul_towers_loft.SOURCE's keys, each built with source DESIGN) floor_top is s2's slab top ctx.z(SLAB_TOP) and
floor_bottom its bottom ctx.z(SLAB_BOTTOM) (seoul_stadium_dims), every tower's floor_top is the same, and the plan's
lobby (the hall plus the neck) is one CCW polygon of at least three points; the built lobby's floor parts
(seoul_towers_lobby's add on the design records, role floor) have their tops at floor_top and their bottoms at
floor_bottom within SET (Kit.Detail.COPLANAR_SET, the tolerance seoul_towers_lobby_design_checks' check_seam uses);
design_lobby(ctx, name) gives design_plan's lobby and z for each tower's English name and raises on an unknown one.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_lobby_floor_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import numbers
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_lobby_design_plan as DPL  # noqa: E402

L = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
LY = runpy.run_path(str(CONTEXT / "seoul_towers_layout.py"), run_name="notmain")
DESIGN = ST.TL.DESIGN
SOURCES = dict.fromkeys(ST.TL.SOURCE, DESIGN)   # every tower built from its design loft
TOWERS_KEY = "Towers"   # seoul_plan.SECTIONS' key of this section: the design lobby needs the ones before it
META_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")   # a meta row's role (seoul_rows' schema field)
POINT_LEN = 2           # a plan point: (x, y)
MIN_POINTS = 3          # a polygon's fewest points
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def site_ctx():
    """The plan core's ctx with the sections before Towers run (the design lobby reads Production's and Stadium's
    rows)."""
    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    order = [k for k, _ in PLAN["SECTIONS"]]
    for key, stem in PLAN["SECTIONS"][:order.index(TOWERS_KEY)]:
        ctx.tables[key] = PLAN["load_section"](stem, lambda _: None)["section"](ctx)
    return ctx


def design_build(ctx):
    """The design towers' records and tables: foundations and lobbies, as section() builds them with SOURCE design."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources=SOURCES)
    for record, row in zip(towers, ST.TOWERS):
        ST.add_foundation(ctx, rows, record, row[5])
    extra = L["add"](ctx, rows, towers)
    tables = rows.tables()
    tables.update(extra)
    return towers, tables


def is_point(p):
    return len(p) == POINT_LEN and all(isinstance(v, numbers.Real) for v in p)


def plan_cases(ctx, towers, plans):
    """(a) the slab's z, (b) one floor_top for every tower, (c) the lobby one CCW polygon."""
    check(sorted(t["key"] for t in towers) == sorted(ST.TL.SOURCE) and all(t["source"] == DESIGN for t in towers),
          f"design towers: {[t['key'] for t in towers]}, every one of seoul_towers_loft.SOURCE's, source {DESIGN}")
    top, bottom = ctx.z(dims.SLAB_TOP), ctx.z(dims.SLAB_BOTTOM)
    for tower, plan in zip(towers, plans):
        z = plan["z"]
        check(z["floor_top"] == top and z["floor_bottom"] == bottom,
              f"{tower['key']}: floor_top {z['floor_top']:.6f} and floor_bottom {z['floor_bottom']:.6f} are s2's slab "
              f"(ctx.z(SLAB_TOP) {top:.6f}, ctx.z(SLAB_BOTTOM) {bottom:.6f})")
        lobby = plan["lobby"]
        check(len(lobby) >= MIN_POINTS and all(is_point(p) for p in lobby) and LY["area"](lobby) > 0,
              f"{tower['key']}: the lobby is one polygon of {len(lobby)} plan points, CCW (signed area "
              f"{LY['area'](lobby):.0f} square studs)")
    tops = {plan["z"]["floor_top"] for plan in plans}
    check(len(tops) == 1, f"one floor_top for all {len(plans)} design towers: {sorted(tops)}")


def floor_cases(towers, plans, tables):
    """(d) the built floor's parts: tops at floor_top, bottoms at floor_bottom, within SET."""
    view = LY["View"](tables)
    tol = LY["SET"]
    for tower, plan in zip(towers, plans):
        z = plan["z"]
        lobby = view.model_named(LY["M_LOBBY"], view.model_named(tower["key"], 0))
        floor = [i for i in view.under(lobby) if view.col(i, "meta") != 0
                 and view.metas[view.col(i, "meta") - 1][META_COMPONENT] == LY["ROLE"]["floor"]]
        off_top = max((abs(view.aabb(i)[5] - z["floor_top"]) for i in floor), default=0.0)
        off_bottom = max((abs(view.aabb(i)[2] - z["floor_bottom"]) for i in floor), default=0.0)
        check(len(floor) > 0 and off_top <= tol and off_bottom <= tol,
              f"{tower['key']}: {len(floor)} built floor parts, tops at floor_top within SET {tol} (off by at most "
              f"{off_top:.6f}), bottoms at floor_bottom (off by at most {off_bottom:.6f})")


def design_lobby_cases(ctx, towers, plans):
    """design_lobby(ctx, name) is design_plan's lobby and z by the tower's English name; an unknown name raises."""
    for tower, plan in zip(towers, plans):
        got = DPL.design_lobby(ctx, tower["nameEn"])
        check(got == dict(lobby=plan["lobby"], z=plan["z"]),
              f"design_lobby(ctx, {tower['nameEn']!r}): design_plan's lobby ({len(got['lobby'])} points) and z")
    unknown = "".join(t["nameEn"] for t in towers)   # every name run together: none of them
    try:
        DPL.design_lobby(ctx, unknown)
        raised = ""
    except ValueError as e:
        raised = str(e)
    check(raised != "", f"design_lobby(ctx, {unknown!r}) raises: {raised}")


def main():
    ctx = site_ctx()
    towers, tables = design_build(ctx)
    plans = [DPL.design_plan(ctx, tower) for tower in towers]
    plan_cases(ctx, towers, plans)
    floor_cases(towers, plans, tables)
    design_lobby_cases(ctx, towers, plans)
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
