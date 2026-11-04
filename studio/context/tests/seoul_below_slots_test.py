#!/usr/bin/env python3
"""Offline checks of seoul_below.raft_slots (brief 42, s5's raft slots, answer 100; the towers' owner cuts each tower's
raft from them) on the archive's ctx (seoul_plan), with no section table in it:
- one slot per tower gallery (A, B, C), in key order, each naming its gallery's tower;
- each poly a counter-clockwise rect (four corners, square, positive area), in plan studs;
- z0 the layout's L1 slab underside and z1 the tower interiors' lobby floor top (lobby_heads' floor_top, from
  seoul_towers_lobby_design_plan.design_lobby);
- the same records as the Below table's RaftSlots (seoul_below.layout_table), and the same on a second call.
Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_slots_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below as below  # noqa: E402
import seoul_below_base as base  # noqa: E402
import seoul_plan as sp  # noqa: E402

TOL = 1e-6  # why: a rect's corners square to float rounding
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


def main():
    objs, consts, _ = sp.load_archive()
    ctx = sp.Ctx(objs, consts)
    slots = below.raft_slots(ctx)
    L = below.layout(ctx)
    towers = L.O["towers"]
    check("one slot per tower gallery, in key order", [s["tower"] for s in slots] ==
          [towers[k]["name"] for k in sorted(towers)], [s["tower"] for s in slots])
    check("each slot has exactly the raft's keys", all(tuple(sorted(s)) == tuple(sorted(KEYS)) for s in slots),
          [sorted(s) for s in slots])
    bad = [s["tower"] for s in slots if not is_rect(s["poly"]) or area(s["poly"]) <= 0]
    check("each slot's poly a counter-clockwise rect", not bad, bad)
    bad = [(s["tower"], s["z0"]) for s in slots if abs(s["z0"] - L.H["L1Slab"]) > TOL]
    check(f"z0 the L1 slab's underside ({L.H['L1Slab']:.3f})", not bad, bad)
    want = {tw["name"]: tw["lobby"]["z"]["floor_top"] for tw in towers.values() if base.HEADS_ERROR not in tw["lobby"]}
    bad = [(s["tower"], s["z1"], want.get(s["tower"])) for s in slots
           if s["tower"] not in want or abs(s["z1"] - want[s["tower"]]) > TOL]
    check("z1 the lobby floor's top (design_plan floor_top)", not bad, bad)
    check("the Below table's RaftSlots are raft_slots(ctx)", below.layout_table(ctx)["RaftSlots"] == slots)
    check("a second call gives the same slots", below.raft_slots(ctx) == slots)
    for s in slots:
        xs, ys = [p[0] for p in s["poly"]], [p[1] for p in s["poly"]]
        print(f"  {s['tower']}: x {min(xs):.1f}..{max(xs):.1f}, y {min(ys):.1f}..{max(ys):.1f}, "
              f"z {s['z0']:.2f}..{s['z1']:.2f}")
    failed = results.count(False)
    print("%s: %d checks, %d failed" % ("FAIL" if failed else "PASS", len(results), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
