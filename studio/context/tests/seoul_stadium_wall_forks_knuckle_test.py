"""Offline test of the stadium wall forks' knuckles (seoul_stadium_wall_forks_knuckle.py, brief 56 items 41 and 68).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_knuckle_test.py

On made-up forks (two branches leaning out and apart, one twisted, one branch alone) standing on a made-up plate's
bounds: the knuckle plane holds every branch axis; each socket's base lies on its branch's axis and the branch end
bears on it, the cheeks round the branch touching it and reaching into nothing; the knuckle's foot lies inside the
plate's top; the plate's caps stand square to it on its top, inside it; every part of the foot, the branches' oak
and their sockets reach into none of each other and share no plane; a plate too small for the knuckle raises.
At a made-up top (two cheeks under a level landing, the space under a line light between them kept LINE_REVEAL
clear; the same forks arriving, one skew to the cheek's run): each socket's base on its branch's axis; the knuckle's
top on the shoe's bottom, wholly under the cheek on the branches' side (its foot slid along the cheek's run under the
arms); the shoe, knuckle, sockets and branches reach into none of each other; every top part clear of the kept space;
a cheek too narrow for any knuckle raises.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import os
import sys
from typing import Any, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_roof_dims as rdims  # noqa: E402
import seoul_roof_edges as redges  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_wall_forks_geom as geom  # noqa: E402
import seoul_stadium_wall_forks_knuckle as kn  # noqa: E402
import seoul_towers_rows as tr  # noqa: E402

TOL = 1e-6
FINISH = rows.FINISH_PALETTE + rdims.BRONZE
JUNCTION = (100.0, 50.0, 67.0)
RADIAL = (0.0, -1.0)            # the made-up fork's radial: outward along -y
PLATE = kn.Plate(-1.95, 1.95, 1.98)
GROUND = kn.Ground(-2.3, 2.0, -7.0, 2.0)
BRANCH_LONG = 30.0              # how far each made-up branch runs past its socket
SMALL = 0.4                     # a plate this many times as big is too small for any knuckle
LANDING = (100.0, 50.0, 101.2)  # the made-up top's landing, on the shoe's top
SHOE_T = 1.2                    # its shoe's depth: the bottom this far under the landing
SHOE_HALF = 9.0                 # its reach along x each way
CHEEK = (0.3, 1.98)             # its cheek on the branches' side (+y): across from the landing; the other mirrors it
LIGHT_HALF = 0.1                # the made-up line light's half width across, centred on the landing
LIGHT_DEPTH = 20.0              # the space under it kept clear, straight down
NARROW = 0.5                    # a cheek this wide holds no knuckle

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def fork(lean_out: float, spread: Sequence[float], rise: float) -> tuple[list[Any], list[Any]]:
    """Branch directions leaning out (-y) and along x by spread, with a crossing pair's depth axis each (the normal
    of the branch and a mirror-image neighbour, turned out)."""
    dirs, ups = [], []
    for s in spread:
        u = tr.unit((s, -lean_out, rise))
        mate = tr.unit((-s, -lean_out, rise))
        n = tr.unit(tr.cross(u, mate))
        if n[1] > 0:
            n = tr.scale(n, -1.0)
        dirs.append(u)
        ups.append(n)
    return dirs, ups


def parts_of(specs: Sequence[Any]) -> list[Any]:
    w = rows.RowWriter()
    m = w.model("T")
    for spec in specs:
        geom.write(w, spec, finish=FINISH, meta=0, flags="", model=m)
    return w.decoded()[rows.KEY_PARTS]


def axis_of(part: Any) -> tuple[Any, Any]:
    """A member row's centre line: its centre and its local X (along its length)."""
    c = rows.corners(part)
    centre = tuple(sum(p[k] for p in c) / len(c) for k in range(3))
    return centre, tr.unit(tr.sub(c[4], c[0]))


def off_line(p: Any, centre: Any, d: Any) -> float:
    q = tr.sub(p, centre)
    return tr.length(tr.sub(q, tr.scale(d, tr.dot(q, d))))


def test_fork(name: str, dirs: list[Any], ups: list[Any]) -> None:
    f = kn.foot(JUNCTION, RADIAL, dirs, ups, PLATE, GROUND)
    n, _, _ = f.plane
    check(all(abs(tr.dot(u, n)) < TOL for u in dirs), "%s: every branch axis in the knuckle plane" % name)
    worst = 0.0
    oak = []
    for u, up, sock, end in zip(dirs, ups, f.sockets, f.ends):
        centre, d = axis_of(parts_of([sock[0]])[0])
        worst = max(worst, off_line(JUNCTION, centre, d), 1.0 - abs(tr.dot(d, u)))
        oak.append(geom.Bar(end, tr.add(end, tr.scale(u, BRANCH_LONG)), geom.W, geom.H, up))
    check(worst < 1e-3, "%s: each socket's base on its branch's axis (furthest off %.2e)" % (name, worst))
    specs = [f.base] + f.knuckle + [s for sock in f.sockets for s in sock] + [f.housing] + oak
    found = parts_of(specs)
    deep = sc.solids(found, rows.corners)["offenders"]
    flat = sc.coplanar(found, rows.corners)["offenders"]
    check(not deep and not flat, "%s: the foot, sockets and branches reach into none of each other (%d) and share no "
          "plane (%d)" % (name, len(deep), len(flat)))
    touch = sc.solids(found, rows.corners, tol=-TOL)["offenders"]
    seated = {(i, j) for i, j, _ in touch}
    base_rows = [1 + len(f.knuckle) + 1 + k * len(f.sockets[0]) for k in range(len(f.sockets))]
    oak_rows = [len(found) - len(oak) + 1 + k for k in range(len(oak))]
    check(all((b, o) in seated for b, o in zip(base_rows, oak_rows)), "%s: each branch end bears on its socket's base"
          % name)
    top = JUNCTION[2] + kn.BASE_T
    lowest = min(q[2] for q in kn.footprint(f.knuckle))
    bottom = [q for q in kn.footprint(f.knuckle) if abs(q[2] - top) <= tr.MIN_LEG]
    check(abs(lowest - top) < TOL and len(bottom) > 0 and kn.inside(bottom, JUNCTION, RADIAL, PLATE) <= TOL,
          "%s: the knuckle's foot on the plate's top, inside it" % name)
    caps_ok = all(abs(tr.dot(c.axis, kn.UP)) > 1.0 - TOL and abs(c.c[2] - c.h / 2 - top) < TOL
                  and kn.inside([c.c], JUNCTION, RADIAL, PLATE._replace(dr0=PLATE.dr0 + c.d / 2,
                                                                        dr1=PLATE.dr1 - c.d / 2,
                                                                        half=PLATE.half - c.d / 2)) <= TOL
                  for c in f.caps)
    check(len(f.caps) == 4 and caps_ok, "%s: four caps square to the plate, on its top, inside it" % name)


def test_small() -> None:
    dirs, ups = fork(0.6, (-0.5, 0.5), 0.75)
    small = kn.Plate(PLATE.dr0 * SMALL, PLATE.dr1 * SMALL, PLATE.half * SMALL)
    try:
        kn.foot(JUNCTION, RADIAL, dirs, ups, small, GROUND)
        check(False, "a plate too small for the knuckle raises")
    except ValueError:
        check(True, "a plate too small for the knuckle raises")


def shoe_box(y0: float, y1: float) -> Any:
    bottom = LANDING[2] - SHOE_T
    return geom.Box((LANDING[0], LANDING[1] + (y0 + y1) / 2, bottom + SHOE_T / 2), (1.0, 0.0, 0.0), kn.UP,
                    2 * SHOE_HALF, y1 - y0, SHOE_T)


def cheek_past(cheek: tuple[float, float]) -> Any:
    def past(points: Sequence[Any]) -> float:
        return max([0.0] + [max(abs(q[0] - LANDING[0]) - SHOE_HALF, cheek[0] - (q[1] - LANDING[1]),
                                (q[1] - LANDING[1]) - cheek[1]) for q in points])
    return past


def top_of(dirs: list[Any], ups: list[Any], cheek: tuple[float, float]) -> tuple[Any, list[Any], Any]:
    fixed = [shoe_box(*cheek), shoe_box(-cheek[1], -cheek[0])]
    light = geom.Box((LANDING[0], LANDING[1], LANDING[2] - LIGHT_DEPTH / 2), (1.0, 0.0, 0.0), kn.UP,
                     2 * SHOE_HALF, 2 * LIGHT_HALF, LIGHT_DEPTH)
    keep = [(x, redges.LINE_REVEAL) for x in kn.solids([light])]
    anchor = (LANDING[0], LANDING[1] + (cheek[0] + cheek[1]) / 2, LANDING[2] - SHOE_T)
    k = kn.top(LANDING, dirs, ups, anchor, (1.0, 0.0), fixed, keep, cheek_past(cheek))
    return k, fixed, keep


def test_top(name: str, dirs: list[Any], ups: list[Any]) -> None:
    k, fixed, keep = top_of(dirs, ups, CHEEK)
    worst = 0.0
    oak = []
    for u, up, sock, end in zip(dirs, ups, k.sockets, k.ends):
        centre, d = axis_of(parts_of([sock[0]])[0])
        worst = max(worst, off_line(LANDING, centre, d), 1.0 - abs(tr.dot(d, u)))
        oak.append(geom.Bar(end, tr.sub(end, tr.scale(u, BRANCH_LONG)), geom.W, geom.H, up))
    check(worst < 1e-3, "top, %s: each socket's base on its branch's axis (furthest off %.2e)" % (name, worst))
    bottom = LANDING[2] - SHOE_T
    corners = kn.footprint(k.knuckle)
    face = [q for q in corners if abs(q[2] - bottom) <= tr.MIN_LEG]
    highest = max(q[2] for q in corners)
    check(abs(highest - bottom) < TOL and len(face) > 0 and cheek_past(CHEEK)(face) <= TOL,
          "top, %s: the knuckle's top on the shoe's bottom, under the cheek (%.2f thick)" % (name, k.t))
    specs = fixed + k.knuckle + [x for sock in k.sockets for x in sock] + oak
    found = parts_of(specs)
    deep = sc.solids(found, rows.corners)["offenders"]
    check(not deep, "top, %s: the shoe, knuckle, sockets and branches reach into none of each other (%d)"
          % (name, len(deep)))
    check(kn.clear_of(k.knuckle + [x for sock in k.sockets for x in sock], keep),
          "top, %s: every top part LINE_REVEAL clear of the space under the line light" % name)


def test_narrow() -> None:
    dirs, ups = fork(0.45, (-0.47, 0.47), 0.77)
    try:
        top_of(dirs, ups, (CHEEK[1] - NARROW, CHEEK[1]))
        check(False, "top: a cheek too narrow for any knuckle raises")
    except ValueError:
        check(True, "top: a cheek too narrow for any knuckle raises")


def main() -> int:
    dirs, ups = fork(0.45, (-0.47, 0.47), 0.77)
    test_fork("even fork", dirs, ups)
    dirs, ups = fork(0.55, (-0.6, 0.4), 0.7)
    test_fork("twisted fork", dirs, ups)
    dirs, ups = fork(0.5, (0.5,), 0.7)
    test_fork("one branch", dirs, ups)
    test_small()
    for name, args in (("even fork", (0.45, (-0.47, 0.47), 0.77)), ("twisted fork", (0.55, (-0.6, 0.4), 0.7)),
                       ("one skew branch", (0.5, (0.5,), 0.7))):
        dirs, ups = fork(*args)
        test_top(name, dirs, ups)
    test_narrow()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
