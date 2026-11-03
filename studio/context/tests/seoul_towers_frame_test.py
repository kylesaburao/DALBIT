#!/usr/bin/env python3
"""The towers' megaframes (studio/context/seoul_towers_frame.py) on the plan core's real ctx (seoul_plan.py's archive
and Ctx) and seoul_towers' tower records: every module check passes; the pattern counts per tower (NEEDLE's diamonds,
GUST's columns and braces, SKY GATE's columns and X-braces, the girdles, the legs, the point's ridges) follow from the
loft's rings; every member carries two Tower white strips; the show's domains per tower (its lines and two girdle
rings); the module's own checks catch a member pushed inside the facade, a member end off its node, a frame part in
the sky pod and a strip without its ShowLines row; a leg's footprint keeps clear of a lobby opening it is given; and
the rows, domains and names are the same on a second run. Run from the repo root:
    python3 studio/context/tests/seoul_towers_frame_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402

FRAME = runpy.run_path(str(CONTEXT / "seoul_towers_frame.py"), run_name="notmain")
COLS = SR.COLUMNS[SR.KEY_PARTS]
SLOT_STEP = 4.0      # a post moved this far toward the lintel's centre stands in the sky pod's box
PUSH = 0.2           # a member moved this share of the way to the tower's axis is inside the facade
STRETCH = 1.0        # a member this much longer has ends off its nodes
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


def expected_members(t):
    """The pattern's members from the loft's ring count and sides (the module's docstring)."""
    last, n = len(t["rings"]) - 1, t["sides"]
    spec = FRAME["SPEC"][t["letter"]]
    foot, span = FRAME["FOOT_RING"], FRAME["BRACE_SECTIONS"]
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

    failed = results.count(False)
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
