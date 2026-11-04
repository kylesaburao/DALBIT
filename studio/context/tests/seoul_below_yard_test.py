#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_yard.py (brief 42 answer 134, the yard service stair) on a synthetic
dock (a hall and its truck ramp in a turned frame, no archive): plan() takes the strip beside the ramp only when it holds
the BOH passage and its door's casing; yard_stair() lays a straight stair of whole risers from the street to the apron
a full BOH wide on the ramp's yard side, the ramp's wall its `beside`, two flights in line with a landing, its head
(walls_in, YARD_STAIR's name, its door toward the ramp's head, its span across the stair on that edge) over the treads
short of DOOR_H under the plate, the passage room from the well's foot wall to the portal (a door in the hall's portal
wall, joins declared both ends); and a narrow strip leaves it out with a note and a FAIL check. Prints PASS or FAIL per
check, exits nonzero on a failure.
Run from the repo root:
    python3 studio/context/tests/seoul_below_yard_test.py
"""
import math
import os
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_base as base  # noqa: E402
import seoul_below_yard as yard  # noqa: E402

TOL = 1e-6
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:400]))


APRON, STREET, RAMP_W = -24.0, 0.0, 24.0
LENGTH = (STREET - APRON) / base.RAMP_SLOPE
YAW = 0.0     # the ramp runs +u in the local frame from the hall's portal to its head


def make(strip):
    """A stub Layout: a hall whose clear end lies `strip` past the ramp's side on the yard's side, the ramp from its
    portal (foot) at the origin to its head LENGTH out."""
    foot, head = (0.0, 0.0), (LENGTH, 0.0)
    reach = RAMP_W / 2 + strip                     # the hall's clear half-length across the ramp's axis (symmetric)
    hall = dict(name="Dock hall", kind="dock", level="L1", c=(-44.0 - base.WALL_T, 0.0), yaw=270.0, w=2 * reach,
                d=88.0, doors=[], omit=["v-", "v+"], floor=APRON)
    ramp = dict(a=head, b=foot, width=RAMP_W, z_top=STREET, z_bottom=APRON)
    ctx = types.SimpleNamespace(yaw=lambda a: a)   # the plan's yaw is the local one (no turn)
    L = types.SimpleNamespace(ctx=ctx, RWT=base.WALL_T, dock=dict(hall=hall, ramp=ramp), stairs=[], rooms=[],
                              heads=[], patches=[], solids=[], notes=[], walk_skip=set())
    return L


def tread_z(f, k):
    return f["z0"] + k * (f["z1"] - f["z0"]) / f["risers"]


# ---------------------------------------------------------------- a strip wide enough (the two-bay hall's 11)
L = make(11.0)
yard.yard_stair(L)
st = next((s for s in L.stairs if s["name"] == base.YARD_STAIR), None)
check("placed: a stair named YARD_STAIR", st is not None, L.notes)
flights = st["flights"]
n = sum(f["risers"] for f in flights)
check("whole risers from the street to the apron, none over STAIR_RISER",
      abs(flights[0]["z0"] - APRON) < TOL and abs(flights[-1]["z1"] - STREET) < TOL
      and all((f["z1"] - f["z0"]) / f["risers"] <= base.STAIR_RISER + TOL for f in flights), [(f["z0"], f["z1"]) for f in flights])
check("each flight's run is its treads", all(abs(math.dist(f["a"], f["b"]) - (f["risers"] - 1) * base.STAIR_TREAD) < TOL
                                             for f in flights))
check("a full BOH wide", abs(st["width"] - base.BOH) < TOL and all(abs(f["width"] - base.BOH) < TOL for f in flights))
# the yard's side is the ramp's right seen from its head: local -v of the head-to-foot frame is +v here
side = [math.copysign(1.0, f["a"][1]) for f in flights]
check("on the ramp's yard side, its clear face on the ramp's outer face",
      all(abs(abs(f["a"][1]) - (RAMP_W / 2 + base.BOH / 2)) < TOL for f in flights) and len(set(side)) == 1, side)
check("the flights rise toward the ramp's head (the yard)", all(f["b"][0] > f["a"][0] for f in flights))
check("two flights in line with a landing between them", len(flights) == 2 and len(st["landings"]) == 1
      and abs(st["landings"][0]["z"] - flights[0]["z1"]) < TOL)
well = st["well"]
check("the ramp's wall is the well's side (beside) up to the street", len(well["beside"]) == 1
      and abs(well["beside"][0]["z1"] - STREET) < TOL, well.get("beside"))
check("the well opens at its foot to the passage", well["openings"] and well["openings"][0]["height"] >= base.DOOR_H)
head = next(h for h in L.heads if h["name"] == base.YARD_STAIR)
xs, ys = [q[0] for q in head["poly"]], [q[1] for q in head["poly"]]
check("its head is s1's, walls in, on the ramp's head line", head["owner"] == "s1" and head["walls_in"]
      and abs(max(xs) - LENGTH) < TOL, (head["owner"], max(xs)))
low = [f["a"][0] + k * base.STAIR_TREAD for f in flights for k in range(f["risers"])
       if base.PLATE_UNDER - tread_z(f, k + 1) < base.DOOR_H]
check("its head covers every tread short of DOOR_H under the plate, a guard past the lowest",
      abs(min(xs) - (min(low) - base.GUARD_T)) < TOL, (min(xs), min(low)))
check("its head's door faces the ramp's head (E here)", head[yard.HEAD_DOOR] == "E", head[yard.HEAD_DOOR])
line = head[yard.HEAD_DOOR_LINE]
check("its door span on the head's ramp-head edge, across the stair's width",
      all(abs(q[0] - max(xs)) < TOL and min(ys) - TOL <= q[1] <= max(ys) + TOL for q in line)
      and abs(math.dist(*line) - st["width"]) < TOL, line)
p = L.dock[base.DOCK_PASSAGE]
check("the passage room at the apron's level, the ramp's wall and both ends omitted",
      p["floor"] == APRON and len(p["omit"]) == 3 and p["w"] >= base.BOH, p)
check("the passage reaches the portal's outer face", abs((p["c"][0] - p["w"] / 2) - 0.0) < TOL, p["c"])
hall_doors = [d for d in L.dock["hall"]["doors"] if d["to"] == yard.PASSAGE]
check("a door in the hall's portal wall into the passage", len(hall_doors) == 1 and hall_doors[0]["side"] == "v+",
      L.dock["hall"]["doors"])
joined = {frozenset((a, b)) for _, _, a, b, _ in L.patches}
check("joins declared: hall and passage, passage and stair",
      frozenset(("Dock hall", yard.PASSAGE)) in joined and frozenset((yard.PASSAGE, base.YARD_STAIR)) in joined, joined)
reach = {frozenset((a, b)): base.sat_depth(poly, base.rpoly(L.dock["hall"])) for poly, _, a, b, _ in L.patches}
check("the passage's floor patch reaches into the hall through the portal wall",
      reach[frozenset(("Dock hall", yard.PASSAGE))] > TOL, reach)
check("yard_checks passes", all(ok for ok, _ in yard.yard_checks(L)), yard.yard_checks(L))

# ---------------------------------------------------------------- the one-bay-era strip (7.3): left out
N = make(7.3)
yard.yard_stair(N)
check("a strip under BOH and the casing: no stair, a note", not N.stairs and any(base.YARD_STAIR in n for n in N.notes),
      N.notes)
check("yard_checks fails it", not any(ok for ok, _ in yard.yard_checks(N)))

print("%d checks, %d failed" % (len(results), results.count(False)))
sys.exit(0 if all(results) else 1)
