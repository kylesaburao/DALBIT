#!/usr/bin/env python3
"""A kit tower's ground hall's plan (studio/context/seoul_towers_lobby_hall.py, through
seoul_towers_lobby_design_plan.design_plan): far_chain and near_chain on a made-up square split by two rays (every
vertex once between them, each from the lo ray's crossing to the hi ray's, the crossings on the rays); then on the plan
core's real ctx, for every kit tower: the lobby one simple CCW polygon holding the hall, the neck and the collar's
opening (its four corners on the lobby's edge or inside it), the hall's walls the shaft's face (the collar's inner
face), the neck's glass end walls from the seam's edges to the collar's corners along the end rays, the street door
the tower module's (its middle on the hall's walls, the normal facing out of the shaft), the canopy starting SET off
the collar's face; and a kit module without a street door gives a plan with none (street_door False, no entrance
opening) whose stand-in entrance lies on the hall's walls on the axis.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_lobby_hall_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path
from types import SimpleNamespace

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_lobby_hall as H  # noqa: E402
from seoul_towers_layout import EPS, SET, area, contains, seg_dist, vdot, vsub  # noqa: E402

SQUARE = [(10.0, -5.0), (20.0, -5.0), (20.0, 5.0), (10.0, 5.0)]   # a made-up shaft east of the origin, CCW
RAYS = (-10.0, 10.0)   # degrees: both cross its west edge
TOL = 1e-6             # studs: a point on a line, float error only
results = []


def check(ok, what):
    results.append(bool(ok))
    print(("PASS " if ok else "FAIL ") + what)


def on_ray(p, deg):
    a = math.radians(deg)
    return abs(p[0] * math.sin(a) - p[1] * math.cos(a)) <= TOL and vdot(p, (math.cos(a), math.sin(a))) > 0


def chains_case():
    far = H.far_chain(SQUARE, (0.0, 0.0), *RAYS)
    near = H.near_chain(SQUARE, (0.0, 0.0), *RAYS)
    check(far[1:-1] == SQUARE and on_ray(far[0], RAYS[0]) and on_ray(far[-1], RAYS[1]),
          f"far_chain: from the lo ray's crossing round every vertex to the hi ray's ({far})")
    check(len(near) == 2 and near[0] == far[0] and near[-1] == far[-1],
          f"near_chain: the lo crossing to the hi crossing, no vertex between ({near})")
    tilted = SQUARE[1:] + SQUARE[:1]
    check(H.far_chain(tilted, (0.0, 0.0), *RAYS)[0] == far[0] and len(H.far_chain(tilted, (0.0, 0.0), *RAYS)) == 6,
          "far_chain: the same chain whichever vertex the polygon starts at")


def simple(poly):
    n = len(poly)
    for i in range(n):
        for j in range(i + 2, n):
            if i == 0 and j == n - 1:
                continue
            a, b, c, d = poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n]
            d1 = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            d2 = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0])
            d3 = (d[0] - c[0]) * (a[1] - c[1]) - (d[1] - c[1]) * (a[0] - c[0])
            d4 = (d[0] - c[0]) * (b[1] - c[1]) - (d[1] - c[1]) * (b[0] - c[0])
            if d1 * d2 < -EPS and d3 * d4 < -EPS:
                return False
    return True


def on_or_in(poly, p):
    n = len(poly)
    return contains([poly], p) or min(seg_dist(p, poly[k], poly[(k + 1) % n]) for k in range(n)) <= TOL


def tower_case(ctx, tower):
    key = tower["key"]
    plan = DP.design_plan(ctx, tower)
    lobby, hall, base, q = plan["lobby"], plan["hall"], plan["base"], plan["quad"]
    check(area(lobby) > 0 and simple(lobby) and all(on_or_in(lobby, p) for p in hall),
          f"{key}: the lobby one simple CCW polygon ({len(lobby)} points) holding the hall")
    check(all(on_or_in(lobby, p) for p in plan["neck"] + [q.face_a, q.face_b, q.shaft_a, q.shaft_b]),
          f"{key}: the neck and the collar's opening on or inside the lobby")
    check(hall == base and plan["room"] == base, f"{key}: the hall's walls the shaft's face")
    rays_ok = all(abs(DL.wrap(DL.angle_of(ctx, e) - DL.angle_of(ctx, face))) <= TOL for e, face in plan["neck_walls"])
    check(rays_ok and plan["neck_walls"][0][1] == q.face_a and plan["neck_walls"][1][1] == q.face_b,
          f"{key}: the neck's end walls from the seam's edges to the collar's corners along the end rays")
    door = H.door_cut(ctx, tower)
    if door is None:
        check(not plan["street_door"], f"{key}: its module gives no street door yet, and its plan has none")
        return
    mid = ((door.a[0] + door.b[0]) / 2, (door.a[1] + door.b[1]) / 2)
    at, nrm = plan["entrance_at"], plan["entrance_normal"]
    check(plan["street_door"] and math.hypot(*vsub(mid, at)) <= TOL and vdot(nrm, vsub(at, plan["centre"])) > 0,
          f"{key}: the street door the module's, its middle on the hall's walls, facing out of the shaft")
    check(abs(plan["canopy"][0] - (KV.COLLAR_PROUD + SET)) <= TOL,
          f"{key}: the canopy starts SET off the collar's face ({plan['canopy']})")


def no_door_case(ctx, tower):
    real, real_cut = KT.module, H.door_cut
    KT.module = lambda key: SimpleNamespace()
    try:
        door = H.door_cut(ctx, tower)
    finally:
        KT.module = real
    H.door_cut = lambda ctx, tower: None   # the plan as built for that module (TJ.joint still reads the real one)
    try:
        plan = DP.design_plan(ctx, tower)
    finally:
        H.door_cut = real_cut
    at, f = plan["entrance_at"], plan["frame"]
    hall = plan["hall"]
    on_wall = min(seg_dist(at, hall[k], hall[(k + 1) % len(hall)]) for k in range(len(hall))) <= TOL
    kinds = [kind for kind, _, _, _ in DP.openings(plan)]
    check(door is None and not plan["street_door"] and on_wall and abs(f.uv(at)[1]) <= TOL and kinds == [DP.KIND_JOINT],
          f"{tower['key']}: a kit module without {H.DOOR_FN}(ctx) gives no street door (openings {kinds}), the "
          f"stand-in entrance on the hall's walls on the axis")


def main():
    chains_case()
    objects, constants, _ = PLAN["load_archive"]()
    ctx = PLAN["Ctx"](objects, constants)
    towers = [t for t in ST.tower_records(ctx, sources=dict.fromkeys(ST.TL.SOURCE, ST.TL.DESIGN)) if ST.is_kit(t)]
    check(len(towers) > 0, f"kit towers: {[t['key'] for t in towers]}")
    for tower in towers:
        tower_case(ctx, tower)
    if len(towers) > 0:
        no_door_case(ctx, towers[0])
    failed = results.count(False)
    print("ALL PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
