#!/usr/bin/env python3
"""The facade's side of the terrace door (studio/context/seoul_towers_terrace_face.py and its checks) on the plan
core's real ctx, every tower on its design loft (seoul_towers.tower_records(..., sources)). The doors are a stub until
b4's seoul_towers_terrace_plan lands: per tower the middle of the facade facet (on the glass line at TERRACE_Z) that a
ray from the lift hall's mouth along plan x meets (seoul_towers_lift.lift_layout, as the terrace places it),
CLEAR_PRIMARY wide and DOOR_H tall. Built with seoul_towers_lines (the Towers rows on the facade) and merged as the
section merges them (seoul_towers.merge_module, windows given):
- the tables: ClearBands per design tower the terrace storey (TERRACE_Z to hall_zc()), FacadeWindows per tower the
  door's facet from its z0 to the head's top; without doors, the clear bands alone (and the NOTE when the terrace
  plan gives none); archive records build nothing
- the rows per tower: 2 jambs, a head, a sill, 2 slab edges, a spandrel, 8 pane wedges a section the window spans, and
  the facet's mullions clear of the frame, each role's count as the module's rule gives it
- the window costs the facade rule exactly the floor line at z0 on that facet (a slab edge and a spandrel); glass and
  mullions stay the same count (the window's top adds a cut where its bottom takes a piece)
- every check passes (check_doors: the facet, the window, the frame's fit, the opening clear of the Towers rows and
  the rule's parts, the jambs flush, no coplanar faces but the rule's own joints)
- the checks bite: the Facade row without the window fails the window and the opening (the rule's glass stands in
  it); a door row naming another facet fails the facet line; a door moved to its facet's corner fails the fit
Run from the repo root:
    python3 studio/context/tests/seoul_towers_terrace_face_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import contextlib
import copy
import io
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_terrace_face as TF  # noqa: E402
import seoul_towers_terrace_face_checks as FC  # noqa: E402

LINES = runpy.run_path(str(CONTEXT / "seoul_towers_lines.py"), run_name="notmain")
DESIGN = {key: TL.DESIGN for key in TL.SOURCE}
ARCHIVE = {key: TL.ARCHIVE for key in TL.SOURCE}
PANE_WEDGES = 8           # two panes, two triangles each, two wedges a triangle, per section span
FRAME_PARTS = {TF.JAMB: 2, TF.HEAD: 1, TF.SILL: 1, TF.SLAB: 2, TF.SPANDREL: 1}
WINDOW_COST = {"slabs": -1, "spandrels": -1}   # the facade rule's families the window takes, net
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def stub_door(ctx, tower):
    """The door row the terrace will give (seoul_towers_terrace_face's DOOR_KEYS), from the lift hall's mouth."""
    lay = LF.lift_layout(ctx, tower)
    z0 = TF.TERRACE_Z
    glass = LY.ccw(ST.inset(ST.envelope(tower, z0), TF.D["glassIn"]))
    origin = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    hit = DL.ray_hits(glass, origin, 0.0 if lay["s"] > 0 else 180.0)
    p = (origin[0] + lay["s"] * hit[1], origin[1])
    n = len(glass)
    k = min(range(n), key=lambda i: LY.seg_dist(p, glass[i], glass[(i + 1) % n]))
    a, b = glass[k], glass[(k + 1) % n]
    ln = math.dist(a, b)
    t = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
    return dict(zip(TF.DOOR_KEYS, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, t[0], t[1], t[1], -t[0], LY.CLEAR_PRIMARY,
                                   z0, z0 + LY.DOOR_H, k)))


def build(ctx, sources, doors_for):
    """The lines' and the terrace face's tables on one writer, merged as the section merges them; doors_for(towers)
    gives the doors (None: the module's own source)."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources=sources)
    got, bands, windows = {}, {t["key"]: [] for t in towers}, {t["key"]: [] for t in towers}
    ST.merge_module(got, bands, "seoul_towers_lines", LINES["add"](ctx, rows, towers), windows)
    face = TF.add(ctx, rows, towers, doors_for(towers))
    ST.merge_module(got, bands, "seoul_towers_terrace_face", face, windows)
    tables = rows.tables()
    tables.update(got)
    tables["Facade"] = dict(detail=ST.facade_detail(),
                            towers=[ST.facade_table(t, bands[t["key"]], windows[t["key"]]) for t in towers])
    return towers, face, tables


def check_tables(ctx, towers, face, doors):
    band = TF.clear_band()
    check(band == {TF.B_Z0: TF.TERRACE_Z, TF.B_Z1: TF.hall_zc()} and band[TF.B_Z1] > band[TF.B_Z0],
          f"the clear band is the terrace storey: {band}")
    check(face[ST.CLEAR_BANDS] == {t["key"]: [band] for t in towers}, "ClearBands: every design tower's terrace storey")
    want = {t["key"]: [{TF.W_FACETS: [doors[t["key"]][TF.D_FACET] + 1], TF.W_Z0: TF.TERRACE_Z,
                        TF.W_Z1: doors[t["key"]][TF.D_Z1] + TF.HEAD_H}] for t in towers}
    check(face[ST.FACADE_WINDOWS] == want, f"FacadeWindows: each door's facet from z0 to the head's top: {want}")
    out = io.StringIO()
    rows = ctx.rows()
    own = ST.tower_records(ctx, rows, sources=DESIGN)   # the towers' models on this writer, for the face's models
    with contextlib.redirect_stdout(out):
        bare = TF.add(ctx, rows, own)
    if TF.door_source()[0] is None:
        notes = out.getvalue().count("terrace door not available")
        check(bare == {ST.CLEAR_BANDS: face[ST.CLEAR_BANDS]} and notes == 1,
              "no terrace door: the clear bands alone, and one NOTE")
    else:
        check(set(bare) == {ST.CLEAR_BANDS, ST.FACADE_WINDOWS}, "the terrace's doors: clear bands and windows")
    rows = ctx.rows()
    archive = ST.tower_records(ctx, rows, sources=ARCHIVE)
    check(TF.add(ctx, rows, archive, {}) == {} and rows.count() == 0, "archive records: nothing built, no tables")


def check_rows(towers, tables, doors):
    view = LY.View(tables)
    for t in towers:
        row = next(f for f in tables["Facade"]["towers"] if f["key"] == t["key"])
        mine = FC._mine(view, view.model_named(TF.M_FACE, row["model"]))
        got = {r: len(mine.get(TF.ROLE[r], [])) for r in TF.ROLE}
        fr = TF.frame(t, doors[t["key"]])
        spans = len(TF.levels(t, fr["z0"], fr["top"])) - 1
        want = dict(FRAME_PARTS, **{TF.PANE: PANE_WEDGES * spans})
        check(all(got[r] == n for r, n in want.items()) and got[TF.MULLION] >= 0,
              f"{t['key']}: rows by role {got} (frame and panes {want})")
        bands = row["clearBands"]
        plain, held = ST.facade_count(t, bands)[1], ST.facade_count(t, bands, row["windows"])[1]
        cost = {f: held[f] - plain[f] for f in plain if held[f] != plain[f]}
        check(cost == WINDOW_COST, f"{t['key']}: the window costs the rule {cost} (the floor line at z0 on the facet)")


def fails(lines, word):
    return any(not ok and word in msg for ok, msg in lines)


def check_checks(towers, tables, doors):
    view = LY.View(tables)
    lines = FC.check_doors(tables, view, towers, doors)
    for ok, msg in lines:
        if not ok or msg.startswith(FC.INFO):
            print(("     " if ok else "     FAIL ") + msg)
    check(all(ok for ok, _ in lines), f"check_doors: all {len(lines)} lines pass")
    t = towers[0]
    bare = copy.deepcopy(tables)
    for f in bare["Facade"]["towers"]:
        f.pop("windows", None)
    got = FC.check_doors(bare, view, [t], doors)
    check(fails(got, "windows") and fails(got, "opening"),
          "checks: without the window the window line and the opening fail (the rule's glass stands in it)")
    wrong = dict(doors[t["key"]], **{TF.D_FACET: (doors[t["key"]][TF.D_FACET] + 1) % t["sides"]})
    check(fails(FC.check_door(t, wrong, _row(tables, t), view), "facet"), "checks: a door naming another facet fails")
    corner = _at_corner(t, doors[t["key"]])
    check(fails(FC.check_door(t, corner, _row(tables, t), view), "corners"),
          "checks: a door moved to its facet's corner fails the fit")


def _row(tables, t):
    return next(f for f in tables["Facade"]["towers"] if f["key"] == t["key"])


def _at_corner(t, door):
    glass = ST.inset(ST.envelope(t, door[TF.D_Z0]), TF.D["glassIn"])
    a = glass[door[TF.D_FACET]]
    reach = door[TF.D_WIDTH] / 2
    return dict(door, **{TF.D_X: a[0] + door[TF.D_TX] * reach, TF.D_Y: a[1] + door[TF.D_TY] * reach})


def main():
    ctx = make_ctx()
    probe = ST.tower_records(ctx, sources=DESIGN)
    doors = {t["key"]: stub_door(ctx, t) for t in probe}
    towers, face, tables = build(ctx, DESIGN, lambda ts: doors)
    check_tables(ctx, towers, face, doors)
    check_rows(towers, tables, doors)
    check_checks(towers, tables, doors)
    _, _, again = build(ctx, DESIGN, lambda ts: doors)
    check(again == tables, "a second run gives the same tables")
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
