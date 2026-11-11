#!/usr/bin/env python3
"""The design towers' lit lines (studio/context/seoul_towers_lines.py) on the plan core's real ctx, every tower switched
to its design source in this test only (seoul_towers.tower_records(..., sources)), built with the crowns
(seoul_towers_crown, whose runs go through this module's Runs API) and merged as the section merges them
(seoul_towers.merge_module). A kit tower (brief 60) is skipped here, its show lines its kit module's
(seoul_towerkit_show, on this module's Runs): with every tower on the kit, the module builds nothing and returns no
tables, and a NOTE says the line checks below have no line to check. For design towers off the kit: every module
check passes; 17 runs (NEEDLE's 4 ribbons, GUST's 4 corner and 4 diagonal
lines and its crown's outline, SKY GATE's 2 frame edges and 2 curved lines), each its own Persistent model under its
tower's model, with one ArchDomains row and one Show.Runs row, every part carrying its run's ShowDomain and ShowSample
1..sampleCount, ids unique and in the house form; every part clear of the facade's outer line (sampled densely on the
envelope); NEEDLE's ribbons meet at the foot, cross three times and meet in a V at the sky deck (the crown room's
floor) on the side facing ctx.root, one node plate at each meeting on the rising-counter-clockwise band's run, and
no two ribbon parts overlap; GUST's corner lines start and end on their chamfers' mid lines, its diagonals run from
each face's left end at the foot to its right end at the top (with the twist), no two GUST lines come within
LINE_GAP, and LINE_W fits the narrowest chamfer; archive records build nothing; the checks catch a part pushed into
the facade and a missing sample; a second run gives the same rows. Run from the repo root:
    python3 studio/context/tests/seoul_towers_lines_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import copy
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

L = runpy.run_path(str(CONTEXT / "seoul_towers_lines.py"), run_name="notmain")
CROWN = runpy.run_path(str(CONTEXT / "seoul_towers_crown.py"), run_name="notmain")
FL = L["FL"]
COLS = SR.COLUMNS[SR.KEY_PARTS]
DESIGN = {key: TL.DESIGN for key in TL.SOURCE}
ARCHIVE = {key: TL.ARCHIVE for key in TL.SOURCE}
RUNS = 17                 # 4 ribbons, 4 corner lines, 4 diagonals here; GUST's outline, SKY GATE's 2 frame edges
                          # and 2 curved lines the crowns'
GRID_ALONG, GRID_ACROSS = 33, 5   # the dense clearance grid on each part's inner face
INTERIOR_CROSSINGS = 3    # per ribbon, between the foot and the deck
END_TOL = 0.05            # studs: a line's end against its loft point pushed out by the offset
PUSH = 0.5                # a part moved this share of the way to the tower's axis is inside the facade
FULL_TURN = 360.0
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def build(ctx, sources):
    """The crowns' and the lines' tables on one writer, merged in MODULES order as the section merges them."""
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows, sources=sources)
    got, bands = {}, {t["key"]: [] for t in towers}
    for stem, mod in (("seoul_towers_crown", CROWN), ("seoul_towers_lines", L)):
        ST.merge_module(got, bands, stem, mod["add"](ctx, rows, towers))
    tables = rows.tables()
    tables.update(got)
    return towers, got, tables


def parts_of(dec):
    out = {}
    for i, r in enumerate(dec[SR.KEY_PARTS], start=1):
        p = dict(zip(COLS, r))
        p["index"] = i
        p["component"] = dec[SR.KEY_META][p["meta"] - 1][2]
        out.setdefault(p["model"], []).append(p)
    return out


def ends(p):
    x, _, _ = TR.axes(p["yaw"], p["pitch"], p["roll"])
    c = (p["cx"], p["cy"], p["cz"])
    return TR.sub(c, TR.scale(x, p["sx"] / 2)), TR.add(c, TR.scale(x, p["sx"] / 2))


def frame(p):
    x, y, z = TR.axes(p["yaw"], p["pitch"], p["roll"])
    return (p["cx"], p["cy"], p["cz"]), x, y, z


def face_grid(p, depth_side):
    """A grid on a part's face at depth_side (-1 inner, 1 outer)."""
    c, x, y, z = frame(p)
    out = []
    for i in range(GRID_ALONG):
        for j in range(GRID_ACROSS):
            u, v = p["sx"] * (i / (GRID_ALONG - 1) - 0.5), p["sy"] * (j / (GRID_ACROSS - 1) - 0.5)
            out.append(TR.add(c, TR.add(TR.add(TR.scale(x, u), TR.scale(z, v)), TR.scale(y, depth_side * p["sz"] / 2))))
    return out


def inside_box(q, p):
    c, x, y, z = frame(p)
    d = TR.sub(q, c)
    return abs(TR.dot(d, x)) < p["sx"] / 2 and abs(TR.dot(d, z)) < p["sy"] / 2 and abs(TR.dot(d, y)) < p["sz"] / 2


def seg_seg(a0, a1, b0, b1):
    """The least distance between two 3D segments."""
    best = math.inf
    steps = GRID_ALONG
    for i in range(steps):
        p = TR.add(a0, TR.scale(TR.sub(a1, a0), i / (steps - 1)))
        d = TR.sub(b1, b0)
        t = max(0.0, min(1.0, TR.dot(TR.sub(p, b0), d) / TR.dot(d, d)))
        best = min(best, TR.length(TR.sub(p, TR.add(b0, TR.scale(d, t)))))
    return best


def bearing(c, p):
    return math.degrees(math.atan2(p[1] - c[1], p[0] - c[0]))


def angle_gap(a, b):
    d = (a - b) % FULL_TURN
    return min(d, FULL_TURN - d)


# ---------------------------------------------------------------------------------------------------- the runs
def check_runs(ctx, got, tables, dec, parts):
    for ok, msg in L["checks"](ctx, tables):
        check(ok, "module: " + msg)
    runs = got[L["SHOW_KEY"]][L["SHOW_RUNS"]]
    domains = {d["id"]: d for d in got[L["DOMAINS_KEY"]]}
    ids = [r[L["RUN_ID"]] for r in runs]
    check(len(runs) == RUNS == len(domains) and sorted(ids) == sorted(domains),
          "%d runs, %d domains, one for one (expected %d)" % (len(runs), len(domains), RUNS))
    towers = {t["model"]: t for t in ST.tower_records(ctx, ctx.rows(), sources=DESIGN)}
    bad = []
    for r in runs:
        rid, model = r[L["RUN_ID"]], dec[SR.KEY_MODELS][r[L["RUN_MODEL"]] - 1]
        key = rid.split(".")[1]
        tower = towers.get(model[1])
        attrs = {}
        for part, name, value in dec[SR.KEY_PART_ATTRS]:
            attrs.setdefault(part, {})[name] = value
        mine = parts.get(r[L["RUN_MODEL"]], [])
        samples = sorted(attrs[p["index"]][SR.ATTR_SHOW_SAMPLE] for p in mine)
        d = domains[rid]
        ok = (tower is not None and tower["key"] == key == d["group"] and model[0] == rid
              and model[2] == SR.STREAM_PERSISTENT and samples == list(range(1, d["sampleCount"] + 1))
              and all(attrs[p["index"]][SR.ATTR_SHOW_DOMAIN] == rid for p in mine)
              and any(L["run_form"](rid, key, role) for role in L["EXPECTED"][tower["letter"]]))
        if not ok:
            bad.append(rid)
        print("INFO %s: %s, %d samples, %d parts" % (rid, d["topology"], d["sampleCount"], len(mine)))
    check(not bad, "every run: a Persistent model under its tower named by its id, samples 1..sampleCount on its "
          "parts, its id house.<key>.<role>.NNN (%s)" % bad[:3])


def check_clear(towers, parts, model_tower):
    """Each tower's line parts against its own envelope, on a grid denser than the module's check."""
    for t in towers:
        worst = min(L["clearance"](t, face_grid(p, -1)) for model, ps in parts.items() for p in ps
                    if model_tower.get(model) == t["key"])
        check(worst >= L["LINE_CLEAR"] - END_TOL, "%s: densely sampled, every line part stands %.2f past the facade's "
              "outer line (at least %s)" % (t["key"], worst, L["LINE_CLEAR"]))


# ---------------------------------------------------------------------------------------------------- NEEDLE
def check_needle(ctx, record, got, parts):
    bands, per, last = L["ribbon_bands"](ctx, record)
    deck = L["deck_z"](ctx, record)
    tops = [b[2][-1][0] for b in bands]
    check(all(abs(p[2] - deck) < END_TOL for p in tops), "NEEDLE: every ribbon ends at the sky deck z %.1f" % deck)
    root = bearing(record["centre"], (ctx.root.x, ctx.root.y))
    facet = FULL_TURN / record["sides"] / 2
    v_points = {(round(p[0], 3), round(p[1], 3)) for p in tops}
    near = min(angle_gap(bearing(record["centre"], p), root) for p in v_points)
    check(len(v_points) == 2 and near <= facet, "NEEDLE: the bands meet in 2 V points at the deck, one %.2f degrees "
          "off the root's bearing (within half a facet, %.1f)" % (near, facet))
    runs = [r for r in got[L["SHOW_KEY"]][L["SHOW_RUNS"]] if r[L["RUN_ID"]].startswith("house.%s." % record["key"])]
    plates_per = []
    for r in runs:
        ps = parts[r[L["RUN_MODEL"]]]
        plates = sorted(p["cz"] for p in ps if p["component"] == L["PLATE"])
        quarter = (deck - ST.LOBBY_TOP) / L["QUARTERS"]
        interior = [z for z in plates if ST.LOBBY_TOP + quarter / 2 < z < deck - quarter / 2]
        plates_per.append((len(plates), len(interior)))
    want = sorted([(INTERIOR_CROSSINGS + 2, INTERIOR_CROSSINGS)] * 2 + [(0, 0)] * 2)
    check(sorted(plates_per) == want, "NEEDLE: the rising-CCW runs carry the plates (foot, %d crossings, deck V) and "
          "the others none: %s" % (INTERIOR_CROSSINGS, sorted(plates_per)))
    # every meeting node under its plate
    lifted, _, plates = L["meetings"](bands, L["offset"](got[L["LINES_KEY"]][0], L["RIBBON"]), per, last)
    covered = all(abs(TR.dot(TR.sub(lifted[a][i][0], pl["centre"]), pl["x"])) <= pl["size"][0] / 2
                  for a, ps in enumerate(plates) for i, pl in ps.items())
    check(covered and sum(len(ps) for ps in plates) == 2 * (INTERIOR_CROSSINGS + 2),
          "NEEDLE: %d node plates, each over its meeting" % sum(len(ps) for ps in plates))
    overlap = 0
    flat = [(r[L["RUN_ID"]], p) for r in runs for p in parts[r[L["RUN_MODEL"]]] if p["component"] == L["RIBBON"]]
    for i, (ra, pa) in enumerate(flat):
        for rb, pb in flat[i + 1:]:
            if ra != rb and TR.length(TR.sub((pa["cx"], pa["cy"], pa["cz"]), (pb["cx"], pb["cy"], pb["cz"]))) < \
                    pa["sx"] + pb["sx"] and any(inside_box(q, pb) for q in face_grid(pa, 1) + face_grid(pa, -1)):
                overlap += 1
    check(overlap == 0, "NEEDLE: no two ribbons' bands overlap (%d pairs do)" % overlap)


# ---------------------------------------------------------------------------------------------------- GUST
def check_gust(record, got, parts):
    period, face, chamfer = L["gust_layout"](record)
    entry = next(e for e in got[L["LINES_KEY"]] if e["key"] == record["key"])
    runs = [r for r in got[L["SHOW_KEY"]][L["SHOW_RUNS"]]
            if any(L["run_form"](r[L["RUN_ID"]], record["key"], role) for role in (L["CORNER"], L["DIAGONAL"]))]
    lines = {}
    for r in runs:
        segs = sorted(parts[r[L["RUN_MODEL"]]], key=lambda p: p["cz"])
        lines[r[L["RUN_ID"]]] = [ends(p) for p in segs]
    zs = L["gust_levels"](record)
    bad = []
    for s in range(record["sides"] // period):
        corner = lines["house.%s.%s.%03d" % (record["key"], L["CORNER"], s + 1)]
        diagonal = lines["house.%s.%s.%03d" % (record["key"], L["DIAGONAL"], s + 1)]
        for z, end, which in ((zs[0], corner[0][0], 0), (zs[-1], corner[-1][1], -1)):
            poly = FL.level_polygon(record, z)
            a, b = poly[s * period + face], poly[(s * period + face + chamfer) % len(poly)]
            mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            along = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
            off = TR.sub(end, (mid[0], mid[1], z))
            if abs(TR.dot(off, along)) > END_TOL or abs(TR.length(off) - L["offset"](entry, L["CORNER"])) > END_TOL:
                bad.append("corner %d end %d" % (s + 1, which))
        for z, end, k in ((zs[0], diagonal[0][0], s * period), (zs[-1], diagonal[-1][1], s * period + face)):
            poly = FL.level_polygon(record, z)
            nearest = min(range(s * period, s * period + face + 1),
                          key=lambda j: math.hypot(poly[j % len(poly)][0] - end[0], poly[j % len(poly)][1] - end[1]))
            if nearest != k:
                bad.append("diagonal %d end at vertex %d, not %d" % (s + 1, nearest, k))
        turn = (bearing(record["centre"], diagonal[-1][1]) - bearing(record["centre"], diagonal[0][0])) % FULL_TURN
        if turn <= TL.DESIGN_SPECS[record["key"]]["twist"]:
            bad.append("diagonal %d turns %.1f, not past the twist" % (s + 1, turn))
    check(not bad, "GUST: corner lines on the chamfers' mid lines at both ends, diagonals from each face's left end at "
          "the foot to its right end at the top, rising with the twist (%s)" % bad[:3])
    gap = math.inf
    ids = sorted(lines)
    for i, a in enumerate(ids):
        for b in ids[i + 1:]:
            for a0, a1 in lines[a]:
                for b0, b1 in lines[b]:
                    if abs((a0[2] + a1[2]) - (b0[2] + b1[2])) < 2 * (a1[2] - a0[2] + b1[2] - b0[2]):
                        gap = min(gap, seg_seg(a0, a1, b0, b1) - L["LINE_W"])
    check(gap >= L["LINE_GAP"], "GUST: no two lines cross; the least gap between two lines' edges %.2f (at least %s)"
          % (gap, L["LINE_GAP"]))
    top = FL.level_polygon(record, record["top"])
    narrowest = min(math.hypot(top[(s * period + face + chamfer) % len(top)][0] - top[s * period + face][0],
                               top[(s * period + face + chamfer) % len(top)][1] - top[s * period + face][1])
                    for s in range(record["sides"] // period))
    check(L["LINE_W"] < narrowest, "GUST: LINE_W %s fits the narrowest chamfer %.1f at the top" % (L["LINE_W"],
                                                                                                    narrowest))


# ---------------------------------------------------------------------------------------------------- tampering
def tamper_fails(ctx, tables, change, words):
    t = copy.deepcopy(tables)
    change(t)
    return any(not ok and words in m for ok, m in L["checks"](ctx, t))


def push_in(tables, record):
    """Moves the first part of NEEDLE's first run PUSH of the way to the tower's axis."""
    model = next(r[L["RUN_MODEL"]] for r in tables[L["SHOW_KEY"]][L["SHOW_RUNS"]]
                 if r[L["RUN_ID"]].startswith("house.%s." % record["key"]))
    cx, cy, mi = COLS.index("cx"), COLS.index("cy"), COLS.index("model")
    row = next(r for r in tables[SR.KEY_PARTS] if r[mi] == model)
    row[cx] += (record["centre"][0] - row[cx]) * PUSH
    row[cy] += (record["centre"][1] - row[cy]) * PUSH


def drop_sample(tables):
    rows = tables[SR.KEY_PART_ATTRS]
    del rows[-1]


def check_break():
    """A plumb segment through a keep-out box is cut back to its two clear ends, each clear of the box; a segment the
    box covers whole is left out."""
    width, top, lo, hi = L["LINE_W"], 100.0, 45.0, 55.0
    box = L["RSC"].corners_of({L["RS"].ENV_C: (0.0, 0.0, (lo + hi) / 2), L["RS"].ENV_S: (4 * width, 4 * width, hi - lo),
                                L["RS"].ENV_YAW: 0.0})
    runs = L["Runs"](SR.RowWriter(), TR.HouseIds(), {"key": "T"}, [box])
    a, b = ((0.0, 0.0, 0.0), (1.0, 0.0, 0.0)), ((0.0, 0.0, top), (1.0, 0.0, 0.0))
    pieces = runs._clear_ends(a, b, width, (0.0, 0.0))
    spans = []
    for build in pieces:
        zs = [c[2] for c in runs._probe.corners(build(runs._probe, runs._probe_model))]
        spans.append((min(zs), max(zs)))
    check(len(pieces) == 2 and all(runs._clear(p) for p in pieces) and spans[0][0] <= 0.0 and spans[1][1] >= top
          and lo - L["BREAK_TOL"] - width <= spans[0][1] <= lo and hi <= spans[1][0] <= hi + L["BREAK_TOL"] + width,
          "the roof break: a segment through a keep-out keeps its two clear ends (%s)" % spans)
    inside = ((0.0, 0.0, lo + 1.0), (1.0, 0.0, 0.0)), ((0.0, 0.0, hi - 1.0), (1.0, 0.0, 0.0))
    check(runs._clear_ends(*inside, width, (0.0, 0.0)) == [], "the roof break: a segment inside a keep-out is left out")


def check_design(ctx, towers, got, tables):
    """The design towers' lines (the module docstring's runs, ribbons and GUST lines), their clearance and the checks'
    tamper cases."""
    dec = SR.reader(tables).decoded()
    parts = parts_of(dec)
    model_tower = {r[L["RUN_MODEL"]]: r[L["RUN_ID"]].split(".")[1] for r in got[L["SHOW_KEY"]][L["SHOW_RUNS"]]}
    check_runs(ctx, got, tables, dec, parts)
    check_clear(towers, parts, model_tower)
    by_letter = {t["letter"]: t for t in towers}
    check_needle(ctx, by_letter[L["NEEDLE"]], got, parts)
    check_gust(by_letter[L["GUST"]], got, parts)
    for e in got[L["LINES_KEY"]]:
        print("INFO %s: %d runs, %d parts, offsets %s" % (e["key"], e["runs"], e["parts"], e["offsets"]))
    check(tamper_fails(ctx, tables, lambda t: push_in(t, by_letter[L["NEEDLE"]]), "least clearance"),
          "checks: a part pushed into the facade fails the clearance")
    check(tamper_fails(ctx, tables, drop_sample, "samples"), "checks: a missing sample fails")


def main():
    check_break()
    ctx = make_ctx()
    towers, got, tables = build(ctx, DESIGN)
    if ST.design_towers(towers):
        check_design(ctx, towers, got, tables)
    else:
        kits = [t["key"] for t in towers if ST.is_kit(t)]
        check(got == {}, "kit towers %s: the module builds nothing and returns no tables (their show lines are their "
                         "kit modules', seoul_towerkit_show)" % kits)
        print("NOTE no design tower is off the kit: the runs, ribbon, GUST line, clearance and tamper checks have no "
              "line to check")
    _, archive, _ = build(ctx, ARCHIVE)
    check(archive == {}, "archive records: the module builds nothing and returns no tables")
    _, _, again = build(ctx, DESIGN)
    check(again == tables, "a second run gives the same tables")
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
