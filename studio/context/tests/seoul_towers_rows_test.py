#!/usr/bin/env python3
"""The towers' geometry helpers (studio/context/seoul_towers_rows.py) checked against the shared writer's own transform
(seoul_rows.corners): a member's ends and depth side, a triangle's corners, axes/angles round trips, house ids.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_rows_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import random
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
SR = runpy.run_path(str(CONTEXT / "seoul_rows.py"), run_name="notmain")
TR = runpy.run_path(str(CONTEXT / "seoul_towers_rows.py"), run_name="notmain")

TOL = 1e-6              # studs: float agreement between the helpers and the writer's transform
CASES = 200             # random members and triangles
SEED = 42               # the test's own random cases, fixed
SPAN = 300              # studs: random points within this cube
FINISH = SR["FINISH_PALETTE"] + "Fin"


def close(p, q):
    return all(abs(a - b) <= TOL for a, b in zip(p, q))


def rand_point(rng):
    return tuple(rng.uniform(-SPAN, SPAN) for _ in range(3))


def check_axes(rng):
    for _ in range(CASES):
        yaw, pitch, roll = rng.uniform(-180, 180), rng.uniform(-89, 89), rng.uniform(-180, 180)
        x, y, _ = TR["axes"](yaw, pitch, roll)
        back = TR["axes"](*TR["angles"](x, y))
        if not all(close(a, b) for a, b in zip(TR["axes"](yaw, pitch, roll), back)):
            return False, f"axes/angles round trip failed at {yaw, pitch, roll}"
        rows = SR["RowWriter"]()
        m = rows.model("T")
        i = rows.box(0, 0, 0, 2, 2, 2, yaw, pitch, roll, finish=FINISH, model=m)
        corner = rows.corners(i)[-1]          # local (+1, +1, +1): X + Y(sz) + Z(sy)
        want = tuple(a + b + c for a, b, c in zip(*TR["axes"](yaw, pitch, roll)))
        if not close(corner, want):
            return False, f"axes disagree with seoul_rows.corners at {yaw, pitch, roll}"
    return True, f"axes and angles agree with seoul_rows' transform ({CASES} cases)"


def check_members(rng):
    for _ in range(CASES):
        p0, p1 = rand_point(rng), rand_point(rng)
        centre = (rng.uniform(-SPAN, SPAN), rng.uniform(-SPAN, SPAN))
        rows = SR["RowWriter"]()
        m = rows.model("T")
        i = TR["member"](rows, p0, p1, 1.0, 3.0, finish=FINISH, model=m, centre=centre)
        row = rows.part(i)
        x, y, _ = TR["axes"](row[7], row[8], row[9])
        mid = tuple((a + b) / 2 for a, b in zip(p0, p1))
        half = TR["length"](TR["sub"](p1, p0)) / 2
        ends = (TR["add"](mid, TR["scale"](x, -half)), TR["add"](mid, TR["scale"](x, half)))
        if not (close(ends[0], p0) and close(ends[1], p1)):
            return False, f"member ends miss {p0} {p1}"
        out = (mid[0] - centre[0], mid[1] - centre[1], 0)
        if TR["dot"](y, out) < -TOL:
            return False, "member depth faces the centre"
    return True, f"members span their points with depth facing out ({CASES} cases)"


def check_triangles(rng):
    done = 0
    for _ in range(CASES):
        a, b, c = rand_point(rng), rand_point(rng), rand_point(rng)
        rows = SR["RowWriter"]()
        m = rows.model("T")
        try:
            w = TR["triangle"](rows, a, b, c, 0.4, finish=FINISH, model=m)
        except ValueError:
            continue
        pts = [p for i in w for p in rows.corners(i)]
        # every triangle vertex lies midway between two wedge corners (the slab is centred on the plane)
        for v in (a, b, c):
            pairs = [(p, q) for p in pts for q in pts if close(tuple((s + t) / 2 for s, t in zip(p, q)), v)]
            if len(pairs) == 0:
                return False, f"triangle vertex {v} not on the wedges' mid-plane"
        inside = TR["add"](a, (0, 0, 0))
        n = TR["unit"](TR["cross"](TR["sub"](b, a), TR["sub"](c, a)))
        probe = TR["add"](a, TR["scale"](n, 5))
        rows2 = SR["RowWriter"]()
        m2 = rows2.model("T")
        w2 = TR["triangle"](rows2, a, b, c, 0.4, finish=FINISH, model=m2, inside=probe)
        for i in w2:
            for p in rows2.corners(i):
                if TR["dot"](TR["sub"](p, inside), n) < -TOL:
                    return False, "an inside-offset triangle crosses its plane"
        done += 1
    return done > CASES // 2, f"triangles land on their corners, offset to the inside side ({done} cases)"


def check_right_triangles(rng):
    for _ in range(CASES):
        corner = rand_point(rng)
        y = TR["unit"](rand_point(rng))
        z = TR["unit"](TR["cross"](y, rand_point(rng)))
        a = TR["add"](corner, TR["scale"](y, rng.uniform(1, SPAN)))
        b = TR["sub"](corner, TR["scale"](z, rng.uniform(1, SPAN)))
        n = TR["cross"](y, z)
        rows = SR["RowWriter"]()
        m = rows.model("T")
        probe = TR["add"](corner, n)
        i = TR["right_triangle"](rows, corner, a, b, 0.4, finish=FINISH, model=m, inside=probe)
        pts = rows.corners(i)
        for v in (corner, a, b):
            if not any(close(p, v) for p in pts):
                return False, f"right triangle vertex {v} isn't a wedge corner on its plane"
        if any(TR["dot"](TR["sub"](p, corner), n) < -TOL for p in pts):
            return False, "an inside-offset right triangle crosses its plane"
    return True, f"right triangles land on their corners, on the inside side ({CASES} cases)"


def check_house_ids():
    ids = TR["HouseIds"]()
    got = [ids.next("lobby_floor"), ids.next("lobby_floor"), ids.next("cove")]
    want = ["house.skyscrapers.lobby_floor.001", "house.skyscrapers.lobby_floor.002", "house.skyscrapers.cove.001"]
    return got == want, f"house ids {got}"


def main():
    rng = random.Random(SEED)
    results = [check_axes(rng), check_members(rng), check_triangles(rng), check_right_triangles(rng),
               check_house_ids()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
