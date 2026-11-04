#!/usr/bin/env python3
"""The design lobbies' below-street heads (answer 100; seoul_towers_lobby_design_plan.below_heads, its "The heads"):
for every design tower (seoul_towers_loft.SOURCE's keys, each with source DESIGN) on a bare ctx (no section run, so the
heads read no section's rows) the records' shape: three CCW plan polygons, the stair's cut STAIR_CUT_L by STAIR_CUT_W
along the tower's axis round its STAIR_OPEN_L by STAIR_OPEN_W opening, the arrival a top flight wide on the cut's
street edge, the shaft SHAFT_X by SHAFT_Y plan-aligned with its door SERVICE_DOOR_W wide on its door face (plan +x or
-x), every z design_plan's floor_top; each inside the arrival zone (arrival_zone, the rect round them), the lobby and
the room (the base CLEAR_AISLE in); CLEAR_PRIMARY or more from the core, every column's foot zone and envelope and
every portal jamb (the Stadium section's rows and the archive's boxes), off the axis, and the cut from the shaft and
the landing; the same records with the sections before Towers run, by name (below_heads_named), and an unknown name
raising; heads_row as the records. Then the design lobby built (seoul_towers_lobby.add with SOURCE design): its
BelowHeads rows are heads_row's, the heads' checks (check_heads, the zone, the routes to the stair's arrival and the
service lift's landing) pass, and they catch a part in the stair's cut and a part on the landing.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_lobby_heads_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import json
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_lobby_design_plan as DPL  # noqa: E402

L = runpy.run_path(str(CONTEXT / "seoul_towers_lobby.py"), run_name="notmain")
LY = runpy.run_path(str(CONTEXT / "seoul_towers_layout.py"), run_name="notmain")
LC = runpy.run_path(str(CONTEXT / "seoul_towers_lobby_checks.py"), run_name="notmain")
DESIGN = ST.TL.DESIGN
SOURCES = dict.fromkeys(ST.TL.SOURCE, DESIGN)   # every tower built from its design loft
TOWERS_KEY = "Towers"   # seoul_plan.SECTIONS' key of this section: the design lobby needs the ones before it
EPS, SET, CP, AISLE = LY["EPS"], LY["SET"], LY["CLEAR_PRIMARY"], LY["CLEAR_AISLE"]
QUAD = 4                # a head's polygon: a rectangle
HEAD_LINES = ("stair's cut", "the shaft", "stair's guard", "service lift's walls", "landing floored", "BelowHeads row",
              "arrival zone", DPL.ROUTE_STAIR, DPL.ROUTE_LIFT)   # the check lines of the heads, by what they name
PROBE = 1.0             # a probe part's side (studs), standing on the floor
FINISH = LY["FIN_STONE"]
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def bare_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def site_ctx():
    """The plan core's ctx with the sections before Towers run (the design lobby reads Production's and Stadium's
    rows)."""
    ctx = bare_ctx()
    order = [k for k, _ in PLAN["SECTIONS"]]
    for key, stem in PLAN["SECTIONS"][:order.index(TOWERS_KEY)]:
        ctx.tables[key] = PLAN["load_section"](stem, lambda _: None)["section"](ctx)
    return ctx


def sides(poly):
    return [LY["vlen"](LY["vsub"](poly[(k + 1) % len(poly)], poly[k])) for k in range(len(poly))]


def on_edge(p, poly):
    return min(LY["seg_dist"](p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly))) <= EPS


def shape_cases(tower, plan, heads):
    key = tower["key"]
    st, sh, la = heads[DPL.HEAD_STAIR], heads[DPL.HEAD_SHAFT], heads[DPL.HEAD_LANDING]
    polys = [st["poly"], st["open"], sh["poly"], la["poly"]]
    check(all(len(p) == QUAD and LY["area"](p) > 0 for p in polys),
          f"{key}: the cut, the opening, the shaft and the landing are CCW quads (areas "
          f"{[round(LY['area'](p), 1) for p in polys]})")
    cut, opening = sorted(sides(st["poly"])[:2]), sorted(sides(st["open"])[:2])
    check(abs(cut[0] - DPL.STAIR_CUT_W) <= EPS and abs(cut[1] - DPL.STAIR_CUT_L) <= EPS
          and abs(opening[0] - DPL.STAIR_OPEN_W) <= EPS and abs(opening[1] - DPL.STAIR_OPEN_L) <= EPS
          and abs(DL.wrap(st["yaw"] - plan["bearing"])) <= EPS and all(DL.inside(st["poly"], p) for p in st["open"]),
          f"{key}: the stair's cut {cut[1]:g} by {cut[0]:g} round its opening {opening[1]:g} by {opening[0]:g} "
          f"(BELOW_FLIGHT_W {DPL.BELOW_FLIGHT_W:g}, BELOW_TOP_RISERS {DPL.BELOW_TOP_RISERS}, BELOW_WALL_T "
          f"{DPL.BELOW_WALL_T:g}), along the axis (yaw {st['yaw']:.3f}, bearing {plan['bearing']:.3f})")
    a, b = st["arrival"]
    along = plan["frame"].uv(a)[0]
    far = max(plan["frame"].uv(p)[0] for p in st["poly"])
    check(on_edge(a, st["poly"]) and on_edge(b, st["poly"]) and abs(along - far) <= EPS
          and abs(LY["vlen"](LY["vsub"](b, a)) - DPL.BELOW_FLIGHT_W) <= EPS,
          f"{key}: the arrival a top flight ({DPL.BELOW_FLIGHT_W:g}) wide on the cut's street edge")
    p, q = sh["door"]
    xs = {round(x, 6) for x, _ in sh["poly"]}
    face_x = sh["face"][0][0]
    plan_aligned = len(xs) == 2 and max(xs) - min(xs) == DPL.SHAFT_X and abs(face_x - (min(xs) if sh["doorX"] < 0
                                                                                        else max(xs))) <= EPS
    dims = sorted(sides(sh["poly"])[:2])
    check(sh["doorX"] in (1, -1) and plan_aligned and dims == sorted((DPL.SHAFT_X, DPL.SHAFT_Y))
          and abs(p[0] - face_x) <= EPS and abs(q[0] - face_x) <= EPS
          and abs(LY["vlen"](LY["vsub"](q, p)) - DPL.SERVICE_DOOR_W) <= EPS,
          f"{key}: the shaft {DPL.SHAFT_X:g} along plan x by {DPL.SHAFT_Y:g}, its door {DPL.SERVICE_DOOR_W:g} wide on "
          f"its face, facing plan x {sh['doorX']:+d}")
    z = plan["z"]["floor_top"]
    check(all(abs(r["z"] - z) <= EPS for r in (heads, st, sh, la)), f"{key}: every record at floor_top z {z:.3f}")


def place_cases(ctx, tower, plan, heads, site):
    key = tower["key"]
    st, sh, la = heads[DPL.HEAD_STAIR], heads[DPL.HEAD_SHAFT], heads[DPL.HEAD_LANDING]
    x0, y0, x1, y1 = DPL.arrival_zone(heads)
    room = LY["ccw"](DL.offset(plan["base"], -AISLE))
    pts = [p for poly in (st["poly"], sh["poly"], la["poly"]) for p in poly]
    check(all(x0 - EPS <= p[0] <= x1 + EPS and y0 - EPS <= p[1] <= y1 + EPS for p in pts)
          and all(LY["contains"]([plan["lobby"]], p) and LY["inside"](room, p) for p in pts),
          f"{key}: the heads inside the arrival zone, the lobby and the room (the base CLEAR_AISLE in)")
    lay = DPL.lift_layout(ctx, tower)
    mine = DPL.near(site, plan)
    keep = [("core", DPL.core_poly(lay))] + [(j["id"], j["poly"]) for j in mine[DPL.JAMBS]]
    keep += [(c["id"] + " foot", c["foot"]) for c in mine[DPL.COLUMNS]]
    keep += [(c["id"] + " shaft", c["env"]) for c in mine[DPL.COLUMNS]]
    for name, poly in (("cut", st["poly"]), ("shaft", sh["poly"]), ("landing", la["poly"])):
        least = min((DL.clearance(poly, q), n) for n, q in keep)
        check(least[0] >= CP - EPS and len(mine[DPL.JAMBS]) > 0,
              f"{key}: the {name} {least[0]:.2f} from the nearest of the core, columns and jambs ({least[1]}; "
              f"CLEAR_PRIMARY {CP:g})")
    gaps = [DL.clearance(st["poly"], q) for q in (sh["poly"], la["poly"])]
    axis = min(st["side"] * plan["frame"].uv(p)[1] for p in pts)
    check(min(gaps) >= CP - EPS and axis >= CP - EPS,
          f"{key}: the cut {gaps[0]:.2f} from the shaft and {gaps[1]:.2f} from its landing, the heads {axis:.2f} off "
          f"the axis (CLEAR_PRIMARY {CP:g})")


def record_cases(bare, ctx, towers, site):
    out = {}
    for tower in towers:
        plan = DPL.design_plan(bare, tower)
        heads = DPL.below_heads(bare, tower)
        out[tower["key"]] = heads
        shape_cases(tower, plan, heads)
        place_cases(ctx, tower, plan, heads, site)
        again = DPL.below_heads(ctx, tower)
        named = DPL.below_heads_named(bare, tower["nameEn"])
        row = DPL.heads_row(heads)
        check(again == heads and named == heads and json.loads(json.dumps(row)) == row
              and row[DPL.HEAD_STAIR]["poly"] == [DPL.xy_row(p) for p in heads[DPL.HEAD_STAIR]["poly"]],
              f"{tower['key']}: the same heads with the sections before Towers run and by name "
              f"({tower['nameEn']!r}); heads_row plain data, its points the records'")
    unknown = "".join(t["nameEn"] for t in towers)   # every name run together: none of them
    try:
        DPL.below_heads_named(bare, unknown)
        raised = ""
    except ValueError as e:
        raised = str(e)
    check(raised != "", f"below_heads_named(ctx, {unknown!r}) raises: {raised}")
    return out


def design_build(ctx):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources=SOURCES)
    for record, row in zip(towers, ST.TOWERS):
        ST.add_foundation(ctx, rows, record, row[5])
    extra = L["add"](ctx, rows, towers)
    return towers, rows, extra


def head_lines(ctx, rows, extra, towers):
    tables = rows.tables()
    tables.update(extra)
    return [(ok, msg) for ok, msg in LC["checks"](ctx, tables, towers) if any(w in msg for w in HEAD_LINES)]


def build_cases(ctx, heads):
    towers, rows, extra = design_build(ctx)
    got = extra.get(DPL.KEY_BELOW_HEADS, {})
    check(got == {key: DPL.heads_row(h) for key, h in heads.items()},
          f"the {DPL.KEY_BELOW_HEADS} table: heads_row(below_heads) for {sorted(got)}")
    lines = head_lines(ctx, rows, extra, towers)
    for ok, msg in lines:
        check(ok, "heads check: " + msg)
    check(len(lines) > 0, f"{len(lines)} heads check lines")
    tower = towers[0]
    view = LY["View"](rows.tables())
    model = view.model_named(LY["M_LOBBY"], tower["model"])
    h = heads[tower["key"]]
    z = h["z"]
    for poly in (h[DPL.HEAD_STAIR]["open"], h[DPL.HEAD_LANDING]["poly"]):
        c = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
        rows.box(c[0], c[1], z + PROBE / 2, PROBE, PROBE, PROBE, finish=FINISH, model=model)
    bad = [msg for ok, msg in head_lines(ctx, rows, extra, towers) if not ok and tower["key"] in msg]
    caught = [any(what in msg for msg in bad) for what in ("stair's cut", "landing floored")]
    check(all(caught), f"{tower['key']}: the checks catch a part in the stair's cut and a part on the landing "
                       f"({caught})")


def main():
    bare = bare_ctx()
    towers = ST.tower_records(bare, sources=SOURCES)
    check(len(bare.tables) == 0 and sorted(t["key"] for t in towers) == sorted(ST.TL.SOURCE),
          f"design towers {[t['key'] for t in towers]} on a ctx with no section run")
    ctx = site_ctx()
    heads = record_cases(bare, ctx, towers, DPL.site_obstacles(ctx))
    built = {j["id"]: j for j in DPL.site_obstacles(ctx)[DPL.JAMBS]}
    archive = DPL.archive_site(bare)[DPL.JAMBS]
    off = max(abs(a - b) for j in archive
              for a, b in zip(DPL.bounds([j["poly"]]), DPL.bounds([built[j["id"]]["poly"]])))
    check(len(bare.tables) == 0 and sorted(j["id"] for j in archive) == sorted(built) and off <= SET,
          f"below_heads read no section's rows; archive_site's {len(archive)} jambs are the Stadium's built ones "
          f"(their rects off by at most {off:.4f}, SET {SET})")
    build_cases(ctx, heads)
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
