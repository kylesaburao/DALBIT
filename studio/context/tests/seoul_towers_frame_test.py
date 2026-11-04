#!/usr/bin/env python3
"""The towers' megaframes (studio/context/seoul_towers_frame.py) on the plan core's real ctx (seoul_plan.py's archive
and Ctx) and seoul_towers' tower records: every module check passes; the pattern counts per tower (NEEDLE's diamonds,
GUST's columns and braces, SKY GATE's columns and X-braces, the girdles, the legs, the point's ridges) follow from the
loft's rings; every member carries two Tower white strips; the show's domains per tower (its lines and two girdle
rings); the module's own checks catch a member pushed inside the facade, a member end off its node, a frame part in
the sky pod and a strip without its ShowLines row; a leg's footprint keeps clear of a lobby opening it is given; and
the rows, domains and names are the same on a second run. The frame's levels and vertices
(seoul_towers_frame_levels.py): with SPEC's levels on the rings and every vertex the levels are the rings and every
vertex node is its ring vertex pushed out by the offset; a level at a ring's z is that ring (envelope agrees, the last
is the top ring); with a step on every tower the levels run evenly from the first ring to the top, every vertex node
lies on the envelope pushed out by the offset within NODE_TOL and the module's checks pass; GUST on every second
vertex (by a stride or a list) with its steps halved writes the same rows as today; a stride that doesn't divide the
sides is refused. Run from the repo root:
    python3 studio/context/tests/seoul_towers_frame_test.py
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
import seoul_towers_loft as TL  # noqa: E402

# The module builds archive towers only (seoul_towers.archive_towers); the suite exercises that build on every
# tower, so it sets the loft's shared SOURCE to the archive's before any record is made.
TL.SOURCE.update(dict.fromkeys(TL.SOURCE, TL.ARCHIVE))

FRAME = runpy.run_path(str(CONTEXT / "seoul_towers_frame.py"), run_name="notmain")
FL = FRAME["FL"]
COLS = SR.COLUMNS[SR.KEY_PARTS]
SLOT_STEP = 4.0      # a post moved this far toward the lintel's centre stands in the sky pod's box
PUSH = 0.2           # a member moved this share of the way to the tower's axis is inside the facade
STRETCH = 1.0        # a member this much longer has ends off its nodes
LEVEL_STEP = 75.0    # a frame level step that puts most levels between the loft's rings (none divides it evenly)
HALF = 2             # GUST on every HALF-th loft vertex, its column, leg and girdle steps divided by HALF
BAD_STRIDE = 3       # a stride that doesn't divide any tower's sides
FOOT_ON_RINGS = 2    # the module's docstring: on the rings the foot level is ring 2
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def build(ctx):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    tables = rows.tables()
    tables.update(FRAME["add"](ctx, rows, towers))
    tables.update(rows.tables())
    return towers, tables


def build_with(ctx, specs):
    rows = ctx.rows()
    towers = ST.tower_records(ctx, rows)
    tables = rows.tables()
    tables.update(FRAME["add"](ctx, rows, towers, specs))
    tables.update(rows.tables())
    return tables


def same_rows(a, b):
    return all(a[k] == b[k] for k in (SR.KEY_PARTS, FRAME["FRAME_KEY"], FRAME["DOMAINS_KEY"], SR.KEY_PART_NAMES))


def frame_of(ctx, t, spec=None):
    """A frame of tower t (by its key) built on its own rows and tower records, without the lobby's openings."""
    rows = ctx.rows()
    record = next(r for r in ST.tower_records(ctx, rows) if r["key"] == t["key"])
    frame = FRAME["Frame"](ctx, rows, FRAME["TR"].HouseIds(), record, spec)
    frame.build([])
    return frame


def vertex_nodes(frame):
    return {k: v for k, v in frame.nodes.items() if isinstance(k[0], int) and isinstance(k[1], int)}


def expected_members(t):
    """The pattern's members from the loft's ring count and sides (the module's docstring; the frame's levels and
    vertices on the rings and every vertex)."""
    last, n = len(t["rings"]) - 1, t["sides"]
    spec = FRAME["SPEC"][t["letter"]]
    foot, span = FOOT_ON_RINGS, FRAME["BRACE_SECTIONS"]
    tiers = (last - foot) // span
    girdles = 2 * n // spec["girdle_step"]
    if t["letter"] == FRAME["NEEDLE"]:
        pattern = tiers * (n // 2) * 4 + n // 2      # 4 half-diagonals a facet pair a tier; the point's ridges
    else:
        cols = n // spec["column_step"]
        per_brace = 2 if t["letter"] == FRAME["GUST"] else 4
        pattern = (last - foot) * cols + tiers * cols * per_brace
    return pattern + girdles


def decoded(tables):
    return SR.reader(tables).decoded()


def counts(tables, key):
    parts, _ = FRAME["_frame_parts"](decoded(tables), key)
    steel = [p for p in parts if p["finish"] == FRAME["STEEL"] and p["component"] in FRAME["MEMBER_KINDS"]]
    legs = sum(1 for p in steel if p["component"] == FRAME["C_LEG"])
    strips = sum(1 for p in parts if p["finish"] == FRAME["WHITE"] and p["component"] in FRAME["MEMBER_KINDS"])
    return parts, len(steel) - legs, legs, strips


def fails(ctx, tables, words):
    return [m for ok, m in FRAME["checks"](ctx, tables) if not ok and words in m]


def tamper(tables, pick, change):
    """A copy of the (encoded) tables with the first Parts row pick(decoded row, decoded meta) selects changed by
    change(row dict): change touches only number columns, which the encoding keeps as they are."""
    out = dict(tables)
    parts = [list(r) for r in tables[SR.KEY_PARTS]]
    dec = decoded(tables)
    for r, plain in zip(parts, dec[SR.KEY_PARTS]):
        d = dict(zip(COLS, plain))
        if pick(d, dec[SR.KEY_META][d["meta"] - 1]):
            enc = dict(zip(COLS, r))
            change(enc)
            r[:] = [enc[c] for c in COLS]
            break
    out[SR.KEY_PARTS] = parts
    return out


def main():
    ctx = make_ctx()
    towers, tables = build(ctx)
    for ok, msg in FRAME["checks"](ctx, tables):
        check(ok, "module check: " + msg)
    frames = {f["key"]: f for f in tables[FRAME["FRAME_KEY"]]}
    for t in towers:
        parts, members, legs, strips = counts(tables, t["key"])
        f = frames[t["key"]]
        want = expected_members(t)
        check(members == want, "%s: %d members besides the legs (pattern %d)" % (t["key"], members, want))
        check(legs + f["legsLeft"] == t["sides"] // FRAME["SPEC"][t["letter"]]["leg_step"],
              "%s: %d legs and %d left out, one per foot node" % (t["key"], legs, f["legsLeft"]))
        check(strips == 2 * (members + legs), "%s: %d Tower white strips, two a member" % (t["key"], strips))
        dec = decoded(tables)
        models = [dec[SR.KEY_MODELS][i - 1] for i in sorted(FRAME["_frame_parts"](dec, t["key"])[1])]
        check(len(models) == f["chunks"] and all(m[1] == t["model"] and m[2] == SR.STREAM_PERSISTENT for m in models),
              "%s: %d frame chunks, Persistent <Key>_Frame_<n> under the tower's model, %d parts in all"
              % (t["key"], len(models), len(parts)))

    def is_member(d, m):
        return m[2] == FRAME["C_MEMBER"] and d["finish"] == FRAME["STEEL"]

    def push_in(d):
        c = towers[0]["centre"]
        d["cx"] += (c[0] - d["cx"]) * PUSH
        d["cy"] += (c[1] - d["cy"]) * PUSH

    check(len(fails(ctx, tamper(tables, is_member, push_in), "clearance")) == 1,
          "a member pushed toward the axis fails the clearance check")

    def stretch(d):
        d["sx"] += STRETCH

    check(len(fails(ctx, tamper(tables, is_member, stretch), "on a node")) == 1,
          "a member longer than its nodes fails the node check")

    def is_post(d, m):
        return m[2] == ST.ROLE_POST

    def into_slot(d):
        c, u, _, _ = FRAME["pod_frame"](ctx)
        toward = -1.0 if (d["cx"] - c[0]) * u[0] + (d["cy"] - c[1]) * u[1] > 0 else 1.0
        d["cx"] += u[0] * toward * SLOT_STEP
        d["cy"] += u[1] * toward * SLOT_STEP

    moved = tamper(tables, is_post, into_slot)
    check(len(fails(ctx, moved, "aperture frame")) == 1 and len(fails(ctx, moved, "slot")) == 1,
          "a post moved into the slot fails the aperture and slot checks")

    pod = FRAME["sky_pod"](ctx, towers[-1]["key"])

    def is_detail(d, m):
        return m[2] == FRAME["C_APERTURE_DETAIL"]

    def into_pod(d):
        d["cx"], d["cy"], d["cz"] = ((pod["x0"] + pod["x1"]) / 2, (pod["y0"] + pod["y1"]) / 2,
                                     (pod["z0"] + pod["z1"]) / 2)

    probe = fails(ctx, tamper(tables, is_detail, into_pod), "slot")
    check(len(probe) == 1 and probe[0].split(": ", 1)[1].startswith("1 frame parts"),
          "an aperture part placed in the sky pod's box fails the slot check (%s)" % (probe[0] if probe else "none"))

    # a lobby opening across every foot: no legs at all
    rows = ctx.rows()
    t0 = ST.tower_records(ctx, rows)[0]
    ring = t0["rings"][0][1]
    span = 2 * max(abs(p[i] - t0["centre"][i]) for p in ring for i in (0, 1))
    c = t0["centre"]
    square = [(c[0] - span, c[1] - span), (c[0] + span, c[1] - span), (c[0] + span, c[1] + span),
              (c[0] - span, c[1] + span)]
    frame = FRAME["Frame"](ctx, rows, FRAME["TR"].HouseIds(), t0)
    frame.build([square])
    check(frame.legs == 0 and frame.legs_left == t0["sides"] // FRAME["SPEC"][t0["letter"]]["leg_step"],
          "%s: an opening over the whole foot leaves every leg out (%d built)" % (t0["key"], frame.legs))

    domains = {}
    for d in tables[FRAME["DOMAINS_KEY"]]:
        domains.setdefault(d["group"], []).append(d)
    for t in towers:
        n, spec = t["sides"], FRAME["SPEC"][t["letter"]]
        if t["letter"] == FRAME["NEEDLE"]:
            lines = n                                   # 8 rising and 8 falling helices
        elif t["letter"] == FRAME["GUST"]:
            lines = 2 * n // spec["column_step"]        # 8 columns, 8 braces
        else:
            # columns, rising and falling helices; the lintel's top and bottom edges; per post its outer face's two
            # edges whole and its slot face's two edges in two runs round the sky pod
            lines = 3 * n + 2 * 2 + 2 * 2 * (1 + 2)
        got = domains.get(t["key"], [])
        rings = sum(1 for d in got if d["topology"] == FRAME["TOPOLOGY_RING"])
        check(len(got) == lines + 2 and rings == 2, "%s: %d show domains (%d lines and 2 girdle rings)"
              % (t["key"], len(got), lines))

    def drop_line(tbl):
        out = dict(tbl)
        out[FRAME["LINES_KEY"]] = tbl[FRAME["LINES_KEY"]][1:]
        return out

    check(len([m for ok, m in FRAME["checks"](ctx, drop_line(tables)) if not ok and "ShowLines rows" in m]) == 1,
          "a strip without its ShowLines row fails the show-line checks")

    _, again = build(ctx)
    check(again[SR.KEY_PARTS] == tables[SR.KEY_PARTS] and again[FRAME["FRAME_KEY"]] == tables[FRAME["FRAME_KEY"]]
          and again[FRAME["DOMAINS_KEY"]] == tables[FRAME["DOMAINS_KEY"]]
          and again[SR.KEY_PART_NAMES] == tables[SR.KEY_PART_NAMES],
          "the same rows, domains and names on a second run")

    levels_checks(ctx, towers, tables)

    failed = results.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


def levels_checks(ctx, towers, tables):
    """The frame's levels and vertices (seoul_towers_frame_levels)."""
    for t in towers:
        f = frame_of(ctx, t)
        rings = f.tower["rings"]
        same = all(f.polys[i] is pts for i, (_, pts) in enumerate(rings))
        check(f.levels == [z for z, _ in rings] and same and f.verts == list(range(t["sides"]))
              and f.foot == FOOT_ON_RINGS,
              "%s on the rings: %d levels, each the ring's own vertices, %d vertices, foot level %d"
              % (t["key"], len(f.levels), len(f.verts), f.foot))
        off_node = 0
        for (i, k), (p, _) in vertex_nodes(f).items():
            q = rings[i][1][k]
            r = FRAME["_radial"](t["centre"], q)
            off_node += p != (q[0] + r[0] * f.off, q[1] + r[1] * f.off, rings[i][0])
        check(off_node == 0, "%s on the rings: every vertex node its ring vertex pushed out by the offset %.3f "
              "(%d off)" % (t["key"], f.off, off_node))
        own = t["rings"]
        check(ST.envelope(t, own[0][0]) == own[0][1] and FL.level_polygon(t, t["top"]) is own[-1][1]
              and all(FL.level_polygon(t, z) is pts for z, pts in own),
              "%s: the envelope at the first ring is that ring (t = 0); a level at a ring's z is the ring, the top "
              "the top ring" % t["key"])

    specs = {k: dict(v, **{FL.LEVELS: LEVEL_STEP}) for k, v in FRAME["SPEC"].items()}
    stepped = build_with(ctx, specs)
    bad = [m for ok, m in FRAME["checks"](ctx, stepped) if not ok]
    check(len(bad) == 0, "levels every %s studs on every tower: the module's checks pass (%d failed %s)"
          % (LEVEL_STEP, len(bad), bad[:2]))
    for t in towers:
        f = frame_of(ctx, t, specs[t["letter"]])
        z0, top = t["rings"][0][0], t["top"]
        steps = [b - a for a, b in zip(f.levels, f.levels[1:])]
        even = max(steps) - min(steps) <= FRAME["NODE_TOL"]
        check(f.levels[0] == z0 and f.levels[-1] == top and len(steps) == math.ceil((top - z0) / LEVEL_STEP)
              and max(steps) <= LEVEL_STEP and even,
              "%s levels every %s: %d sections of %.3f from the first ring to the top"
              % (t["key"], LEVEL_STEP, len(steps), steps[0]))
        worst = 0.0
        for (i, k), (p, _) in vertex_nodes(f).items():
            q = ST.envelope(t, f.levels[i])[f.verts[k]]
            r = FRAME["_radial"](t["centre"], q)
            worst = max(worst, math.dist(p, (q[0] + r[0] * f.off, q[1] + r[1] * f.off, f.levels[i])))
        check(worst <= FRAME["NODE_TOL"], "%s levels every %s: every vertex node on the envelope pushed out by %.3f "
              "(worst %.4f, within %s)" % (t["key"], LEVEL_STEP, f.off, worst, FRAME["NODE_TOL"]))

    gust = FRAME["GUST"]
    spec = FRAME["SPEC"][gust]
    halved = {s: spec[s] // HALF for s in ("column_step", "leg_step", "girdle_step")}
    sides = next(t["sides"] for t in towers if t["letter"] == gust)
    for label, choice in (("a stride", HALF), ("a list", tuple(range(0, sides, HALF)))):
        alt = dict(FRAME["SPEC"])
        alt[gust] = dict(spec, **halved, **{FL.VERTICES: choice})
        check(same_rows(build_with(ctx, alt), tables),
              "GUST on every %d vertices by %s, its steps halved: the same rows, frame table, domains and names"
              % (HALF, label))
    try:
        frame_of(ctx, towers[0], dict(FRAME["SPEC"][towers[0]["letter"]], **{FL.VERTICES: BAD_STRIDE}))
        refused = False
    except ValueError:
        refused = True
    check(refused, "%s: a vertex stride of %d is refused" % (towers[0]["key"], BAD_STRIDE))


if __name__ == "__main__":
    sys.exit(main())
