#!/usr/bin/env python3
"""Offline checks of seoul_below_slots and seoul_below.raft_slots (brief 42, s5's raft slots, lobby stairs and service
lifts, answers 100 and 112; the towers' owner cuts each tower's raft from the slots).
The fit on synthetic heads (a gallery along +x, the interiors' rects built from the house's figures):
- stair_fit puts the well a wall in from the cut's drum end, its top flight landing on the cut's arrival line, the
  foot past it, and refuses a cut off square, one a flight too narrow, and one whose top flight misses the line;
- stair_fit's three flights: the well a landing past the arrival line, the lowest strip beyond the spine (the cut's
  inner ring), the lowest flight the risers the two upper ones leave; refused where that strip reaches the gallery;
- three_flight: three flights of whole risers from L1 to the top, the middle one's foot and the lowest one's head on
  the far landing at the arrival line, the top one's head on the arrival line, every landing at least a flight wide;
- lift_fit takes the shaft and landing as given, deepens the lobby until its passage clears a well standing in the
  way, and says why when a well covers the lobby; with the door facing away from the gallery, the passage runs along
  a side of the lobby back past the shaft (beside), clear of it, to the gallery's wall;
- well_crown raises the far end whole and both long sides from the far corner to the arrival line, or the far end
  over a span and the sides given.
raft_slots on the archive's ctx (seoul_plan), with no section table in it:
- the rects of each tower gallery (A, B, C) in key order, each naming its gallery's tower;
- each poly a counter-clockwise rect (four corners, square, positive area), in plan studs;
- z0 the layout's L1 slab underside and z1 the tower interiors' lobby floor top (lobby_heads' floor_top, from
  seoul_towers_lobby_design_plan.design_lobby);
- the same records as the Below table's RaftSlots (seoul_below.layout_table), and the same on a second call;
- each tower's rects holding each of the interiors' three heads (lobby_heads) grown by my wall.
layout(ctx) rebuilds when a section table its inputs read arrives, so the Below section never reads a layout that
raft_slots cached before the Towers table existed: the same layout while the tables stay, a new one per table, the
tower's Korean name in its inputs and its way sign once Towers is there, Stadium's fin radius in the plaza's.
Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_slots_test.py
"""
import math
import os
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below as below  # noqa: E402
import seoul_below_base as base  # noqa: E402
import seoul_below_slots as slots  # noqa: E402
import seoul_plan as sp  # noqa: E402

TOL = 1e-6  # why: a rect's corners square to float rounding
KO_NAME = "시험"        # a tower's Korean name in the synthetic Towers table
FIN_PAST_DISC = 2.0     # how far past the concourse disc the synthetic Stadium table's fins reach
KEYS = ("tower", "poly", "z0", "z1")  # seoul_towers_raft's SLOT_TOWER, SLOT_POLY, SLOT_Z0, SLOT_Z1
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:600]))


def area(poly):
    n = len(poly)
    return sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n)) / 2


def is_rect(poly):
    if len(poly) != 4:
        return False
    for i in range(4):
        a, b, c = poly[i - 1], poly[i], poly[(i + 1) % 4]
        if abs((b[0] - a[0]) * (c[0] - b[0]) + (b[1] - a[1]) * (c[1] - b[1])) > TOL * max(1.0, math.dist(a, b) ** 2):
            return False
    return True


def synthetic():
    """A gallery along local +x from the origin, the cut on its left a passage's room off its wall, the shaft beyond."""
    g = dict(o=(0.0, 0.0), yaw=0.0, width=12.0)
    wt, rwt = 1.0, base.WALL_T
    n = 20
    open_l = base.BOH + (n - slots.N_LOW - 1) * base.STAIR_TREAD
    t_lo, u0 = g["width"] / 2 + wt + 4.0, 100.0
    t_hi = t_lo + 2 * base.BOH + 3 * rwt
    u1 = u0 + rwt + open_l
    cut = [(u0, t_lo), (u1, t_lo), (u1, t_hi), (u0, t_hi)]
    arrival = [(u1, t_hi - rwt - base.BOH), (u1, t_hi - rwt)]
    return g, wt, rwt, n, cut, arrival, (u0, u1, t_lo, t_hi)


def fit_checks():
    g, wt, rwt, n, cut, arrival, (u0, u1, t_lo, t_hi) = synthetic()
    st = slots.stair_fit(g, cut, arrival, rwt, wt, rwt, n * base.STAIR_RISER)
    ok = isinstance(st, dict) and abs(st["s_far"] - (u0 + rwt)) < TOL and abs(st["top_s"] - u1) < TOL and \
        abs(st["s_near"] - (st["s_far"] + 2 * base.BOH + (slots.N_LOW - 1) * base.STAIR_TREAD)) < TOL and \
        st["side"] == 1 and abs(st["t_in"] - (t_lo + rwt)) < TOL
    check("stair_fit: the well a wall in from the cut's drum end, the top flight on its arrival line", ok, st)
    turned = [(x * math.cos(0.1) - y * math.sin(0.1), x * math.sin(0.1) + y * math.cos(0.1)) for x, y in cut]
    check("stair_fit: refuses a cut off square", isinstance(slots.stair_fit(g, turned, arrival, rwt, wt, rwt,
                                                                          n * base.STAIR_RISER), str))
    narrow = [(u0, t_lo), (u1, t_lo), (u1, t_hi - 1), (u0, t_hi - 1)]
    check("stair_fit: refuses a cut a flight too narrow",
          isinstance(slots.stair_fit(g, narrow, arrival, rwt, wt, rwt, n * base.STAIR_RISER), str))
    short = [(u0, t_lo), (u1 - 1, t_lo), (u1 - 1, t_hi), (u0, t_hi)]
    check("stair_fit: refuses a cut whose arrival line the top flight misses",
          isinstance(slots.stair_fit(g, short, arrival, rwt, wt, rwt, n * base.STAIR_RISER), str))
    across, deep = base.SVC_SHAFT
    oa, od = across + 2 * rwt, deep + 2 * rwt
    rot = dict(o=(0.0, 0.0), yaw=90.0, width=g["width"])   # the same gallery along local +v (door along +s)
    gr = [(-p[1], p[0]) for p in cut]
    st = slots.stair_fit(rot, gr, [(-p[1], p[0]) for p in arrival], rwt, wt, rwt, n * base.STAIR_RISER)
    c = (-(t_hi + 12 + oa / 2), u0 + od / 2)   # beyond the cut, its door toward +v: along the gallery, past the well
    shaft = base.rect_poly(c, 0, oa, od)
    landing = base.rect_poly(base.at(c, 90.0, od / 2 + base.LOBBY / 2, 0), 0, oa, base.LOBBY)
    keep = [("well", st["well"]), ("passage", st["passage"])]
    lf = slots.lift_fit(rot, shaft, 1, landing, wt, rwt, keep)
    ok = isinstance(lf, dict) and lf["lobby"]["d"] > base.LOBBY and \
        not base.sat_depth(lf["passage"]["poly"], st["well"]) > 1e-3
    check("lift_fit: the lobby deepens until its passage clears the stair's well", ok, lf)
    over = [("well", base.grow(landing, 1.0))]
    check("lift_fit: says why when a well covers its lobby", isinstance(slots.lift_fit(rot, shaft, 1, landing, wt,
                                                                                       rwt, over), str))
    well = dict(w=40.0, d=18.0)
    cr = slots.well_crown(well, 1, 5.0, rwt, 0.0)
    want = [("u-", -9.0, 9.0), ("v-", -22.0, 5.0), ("v+", -22.0, 5.0)]
    check("well_crown: the far end whole, both long sides from the far corner to the arrival line",
          [(e["side"], e["s0"], e["s1"]) for e in cr] == want, cr)
    cr = slots.well_crown(well, 1, 5.0, rwt, 0.0, sides=("v+",), far_span=(-3.0, 9.0))
    want = [("u-", -3.0, 9.0), ("v+", -22.0, 5.0)]
    check("well_crown: the far end over its span and only the sides given", [(e["side"], e["s0"], e["s1"]) for e in cr]
          == want, cr)


def three_checks():
    g, wt, rwt, n, cut, arrival, (u0, u1, t_lo, t_hi) = synthetic()
    rise = n * base.STAIR_RISER
    check("stair_fit: three flights refused where the lowest strip reaches the gallery's wall",
          isinstance(slots.stair_fit(g, cut, arrival, rwt, wt, rwt, rise, slots.THREE_FLIGHTS), str))
    far = 2 * base.BOH        # why: room for the lowest strip and its wall between the gallery and the cut
    cut = [(u, t + far) for u, t in cut]
    arrival = [(u, t + far) for u, t in arrival]
    st = slots.stair_fit(g, cut, arrival, rwt, wt, rwt, rise, slots.THREE_FLIGHTS)
    ok = isinstance(st, dict) and abs(st["s_near"] - (u1 + base.BOH)) < TOL and \
        abs(st["t_spine"] - (t_lo + far)) < TOL and abs(st["t_low"] - (t_lo + far - base.BOH)) < TOL and \
        st["m1"] == slots.N_LOW - (n - slots.N_LOW)
    check("stair_fit: three flights, the well a landing past the arrival line, the lowest strip beyond the spine", ok,
          st)
    L = types.SimpleNamespace(stairs=[])
    rec, _ = slots.three_flight(L, "Lobby stair T", dict(g, level="L1"), st, -rise, 0.0)
    fl = rec["flights"]
    risers = [f["risers"] for f in fl]
    whole = all(abs((f["z1"] - f["z0"]) / f["risers"] - base.STAIR_RISER) < TOL and
                abs(math.dist(f["a"], f["b"]) - (f["risers"] - 1) * base.STAIR_TREAD) < TOL for f in fl)
    ok = whole and sum(risers) == n and fl[0]["z0"] == -rise and abs(fl[-1]["z1"]) < TOL and \
        abs(fl[1]["a"][0] - u1) < TOL and abs(fl[0]["b"][0] - u1) < TOL and abs(fl[2]["b"][0] - u1) < TOL and \
        all(min(ld["w"], ld["d"]) >= base.BOH - TOL for ld in rec["landings"]) and L.stairs == [rec]
    check("three_flight: whole risers to the top, the far landing on the arrival line, landings a flight wide", ok,
          (risers, [(f["a"], f["b"]) for f in fl]))


def beside_checks():
    g = dict(o=(0.0, 0.0), yaw=0.0, width=12.0)
    wt, rwt = 1.0, base.WALL_T
    across, deep = base.SVC_SHAFT
    oa, od = across + 2 * rwt, deep + 2 * rwt
    c = (100.0, g["width"] / 2 + wt + base.BOH + od / 2)    # its door toward +v: away from the gallery
    shaft = base.rect_poly(c, 0, oa, od)
    landing = base.rect_poly(base.at(c, 90.0, od / 2 + base.LOBBY / 2, 0), 0, oa, base.LOBBY)
    lf = slots.lift_fit(g, shaft, 1, landing, wt, rwt, [])
    pas = lf["passage"] if isinstance(lf, dict) else {}
    wall_g = g["width"] / 2 + wt
    ok = pas.get(slots.PAS_BESIDE) is True and pas["rate"] >= slots.MIN_RATE and \
        not base.sat_depth(pas["poly"], shaft) > 1e-3 and abs(abs(pas["end"][1]) - wall_g) < TOL
    check("lift_fit: a door facing away from the gallery takes the passage along the lobby's side past the shaft", ok,
          lf)


def stale_checks(objs, consts):
    ctx = sp.Ctx(objs, consts)
    bare = below.layout(ctx)
    check("layout: the same object while the tables stay", below.layout(ctx) is bare)
    towers = bare.O["towers"]
    check("layout: no tower's Korean name without a Towers table", not any(tw["ko"] for tw in towers.values()))
    ctx.tables[base.PRODUCTION_KEY] = {}
    check("layout: rebuilt once a Production table arrives", below.layout(ctx) is not bare)
    wider = bare.O["disc_r"] + FIN_PAST_DISC
    before = below.layout(ctx)
    ctx.tables[base.STADIUM_KEY] = {"interfaces": {"finR": wider}}
    after = below.layout(ctx)
    check("layout: rebuilt once a Stadium table arrives", after is not before)
    check("layout: Stadium's fin radius reaches the plaza", after.O["plaza_r"] > before.O["plaza_r"],
          (before.O["plaza_r"], after.O["plaza_r"]))
    ctx.tables[base.TOWERS_KEY] = {"Facade": {"towers": [{"nameEn": tw["name"], "nameKo": KO_NAME}
                                                         for tw in towers.values()]}}
    named = below.layout(ctx)
    check("layout: rebuilt once a Towers table arrives", named is not after)
    check("layout: every tower's Korean name from the Towers table",
          all(tw["ko"] == KO_NAME for tw in named.O["towers"].values()))
    signs = [o["sign"]["ko"] for c in named.corridors for o in c["openings"]
             if any(o["to"] == f"Service lift passage {key}" for key in named.O["towers"])]
    check("layout: each way to a tower's service lift signs the tower", signs and all(s == KO_NAME for s in signs), signs)


def main():
    fit_checks()
    three_checks()
    beside_checks()
    objs, consts, _ = sp.load_archive()
    stale_checks(objs, consts)
    ctx = sp.Ctx(objs, consts)
    recs = below.raft_slots(ctx)
    L = below.layout(ctx)
    towers = L.O["towers"]
    order = []
    for s in recs:
        if s["tower"] not in order:
            order.append(s["tower"])
    check("each tower gallery's rects, in key order", order == [towers[k]["name"] for k in sorted(towers)], order)
    check("each slot has exactly the raft's keys", all(tuple(sorted(s)) == tuple(sorted(KEYS)) for s in recs),
          [sorted(s) for s in recs])
    bad = [s["tower"] for s in recs if not is_rect(s["poly"]) or area(s["poly"]) <= 0]
    check("each slot's poly a counter-clockwise rect", not bad, bad)
    bad = [(s["tower"], s["z0"]) for s in recs if abs(s["z0"] - L.H["L1Slab"]) > TOL]
    check(f"z0 the L1 slab's underside ({L.H['L1Slab']:.3f})", not bad, bad)
    want = {tw["name"]: tw["lobby"]["z"]["floor_top"] for tw in towers.values() if base.HEADS_ERROR not in tw["lobby"]}
    bad = [(s["tower"], s["z1"], want.get(s["tower"])) for s in recs
           if s["tower"] not in want or abs(s["z1"] - want[s["tower"]]) > TOL]
    check("z1 the lobby floor's top (design_plan floor_top)", not bad, bad)
    check("the Below table's RaftSlots are raft_slots(ctx)", below.layout_table(ctx)["RaftSlots"] == recs)
    check("a second call gives the same slots", below.raft_slots(ctx) == recs)
    E = below.Exporter(ctx)
    bad = []
    for tw in towers.values():
        if base.HEADS_ERROR in tw["lobby"]:
            bad.append((tw["name"], tw["lobby"][base.HEADS_ERROR]))
            continue
        rects = [s["poly"] for s in recs if s["tower"] == tw["name"]]
        for k in ("stair", "shaft", "landing"):
            pts = E.poly(base.grow(tw["lobby"][k]["poly"], L.RWT))
            if not any(all(base.inside_convex(q, base.grow(r, 1e-3)) for q in pts) for r in rects):
                bad.append((tw["name"], k))
    check("each tower's rects hold the interiors' three heads grown by my wall", not bad, bad)
    for s in recs:
        xs, ys = [p[0] for p in s["poly"]], [p[1] for p in s["poly"]]
        print(f"  {s['tower']}: x {min(xs):.1f}..{max(xs):.1f}, y {min(ys):.1f}..{max(ys):.1f}, "
              f"z {s['z0']:.2f}..{s['z1']:.2f}")
    failed = results.count(False)
    print("%s: %d checks, %d failed" % ("FAIL" if failed else "PASS", len(results), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
