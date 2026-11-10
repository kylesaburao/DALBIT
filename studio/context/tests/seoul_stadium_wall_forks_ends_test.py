"""Offline test of the stadium wall forks' ends (seoul_stadium_wall_forks_ends.py, brief 56 items 14, 17 and 41).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_ends_test.py

A made-up rolled branch end: its seat's square face on the end's plane covering the end rectangle, its level face on
the plane, the branch touching the seat and reaching into nothing, at a foot and at a shoe. fit() on two made-up
branches: apart at its draw-back and meeting a little short of it. envelope() on made-up underside stretches picks the
lowest. slot() on a made-up piece: round a line row over it with SLOT_REVEAL each side, a skew row clipped to the
piece's length, none for a row past its end, a raise for a row wider than the piece; piece_specs() makes a slotted
piece's two cheeks; seat_spans() cuts a skew top seat under the slot into slices, each wholly outside the slot's
faces (a slice too thin to keep left out), and leaves a seat clear of it whole. Then on the real plan core: every fork's and shoe's rows apart and out of each other's planes, every
top seat inside its shoe's footprint (the shoes' reach along the beam printed), and every shoe against the roof's own
edge rows (seoul_roof_edges.emit): touching the beam, reaching into none of its members, and LINE_REVEAL (within
JOINT_TOL) off the light line, its fills and the uplight housings (item 41: the line runs on through each shoe's slot).
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import collections
import math
import os
import sys
from typing import Any, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_roof as roof  # noqa: E402
import seoul_roof_checks as rc  # noqa: E402
import seoul_roof_dims as rdims  # noqa: E402
import seoul_roof_edges as redges  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_forks_ends as ends  # noqa: E402
import seoul_stadium_wall_forks_geom as geom  # noqa: E402
import seoul_stadium_wall_forks_knuckle as knuckle  # noqa: E402
import seoul_towers_rows as tr  # noqa: E402

TOL = 1e-6
FINISH = rows.FINISH_PALETTE + rdims.BRONZE
FIT_SHORT = 0.05     # studs: two ends drawn back this much less than the fit meet
F_META = rows.FIELDS[rows.KEY_PARTS].index("meta")
META_COMPONENT = rows.FIELDS[rows.KEY_META].index("component")

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def solids_of(specs: Sequence[Any]) -> list[Any]:
    w = rows.RowWriter()
    m = w.model("T")
    out = []
    for spec in specs:
        i = geom.write(w, spec, finish=FINISH, meta=0, flags="", model=m)
        out.append(rc.solid_of(w.part(i), "T", i))
    return out


def test_seat() -> None:
    u = tr.unit((0.5, 0.4, 0.75))
    up = tr.unit(tr.cross(u, tr.unit((0.3, -0.9, 0.2))))      # a rolled depth axis, square to u
    for below in (True, False):
        end = (10.0, 20.0, 80.0)
        plane = end[2] - 6.0 if below else end[2] + 6.0
        body = tr.scale(u, 1.0 if below else -1.0)
        bar = geom.Bar(end, tr.add(end, tr.scale(body, 20.0)), geom.W, geom.H, up)
        parts = ends.seat(end, u, up, plane, below)
        sol = solids_of([bar] + parts)
        deep = max(rc.penetration(sol[0], s) for s in sol[1:])
        touch = min(rc.convex_distance(sol[0], s) for s in sol[1:])
        level = (min if below else max)(p[2] for s in sol[1:] for p in s.points)
        on_face = max(abs(tr.dot(tr.sub(p, end), u)) for s in sol[1:] for p in s.points
                      if abs(tr.dot(tr.sub(p, end), u)) < 1e-3)
        where = "foot" if below else "shoe"
        check(deep <= TOL and touch <= TOL, "seat at a %s: the branch touches it, reaching in %.2e" % (where, deep))
        check(abs(level - plane) < TOL, "seat at a %s: its level face on the plane" % where)
        check(on_face < TOL, "seat at a %s: its square face on the end's plane" % where)


def test_fit() -> None:
    junction = (0.0, 0.0, 0.0)
    dirs = [tr.unit((0.6, 0.3, 0.75)), tr.unit((-0.6, 0.3, 0.75))]
    ups = [tr.unit(tr.cross(tr.cross(d, (0.0, 1.0, 0.0)), d)) for d in dirs]
    plane = knuckle.BASE_T
    t = ends.fit(junction, dirs, ups, 1.0, plane)
    groups = ends._rows(junction, dirs, ups, 1.0, t, plane)[0]
    short = ends._rows(junction, dirs, ups, 1.0, t - FIT_SHORT, plane)[0]
    check(ends.apart(groups) and not ends.apart(short), "fit: two branches apart at t %.3f, meeting %.2f short" % (
        t, FIT_SHORT))


def test_envelope() -> None:
    f = [ends.Feature((0.0, 0.0, 10.0), (10.0, 0.0, 12.0), 0.0, 10.0),
         ends.Feature((8.0, 0.0, 10.0), (20.0, 0.0, 16.0), 8.0, 20.0)]
    env = ends.envelope(f, 0.0, 20.0)
    check([i for i, _, _ in env] == [0, 1] and abs(env[0][2] - 8.0) < TOL,
          "envelope: the lower stretch over an overlap (%s)" % env)


def box(x0: float, x1: float, y0: float, y1: float) -> list[Any]:
    """A made-up line row's corners: the box x0..x1, y0..y1, z 0..1."""
    return [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (0.0, 1.0)]


def test_slot() -> None:
    piece = ends.Piece((0.0, 0.0), (10.0, 0.0), 5.0, 5.0, -3.0, 3.0)
    r = ends.SLOT_REVEAL
    got = ends.slot(piece, [box(-2.0, 12.0, -0.3, 0.3)])
    check(got is not None and abs(got[0] + 0.3 + r) < TOL and abs(got[1] - 0.3 - r) < TOL,
          "slot: a row over the piece, SLOT_REVEAL each side (%s)" % (got,))
    skew = [(x, x / 10.0 + y, z) for x, y, z in box(-10.0, 20.0, -0.3, 0.3)]   # rises across by 0.1 a stud along
    got = ends.slot(piece, [skew])
    want = (-0.3 - r / 10.0 - r, 1.3 + r / 10.0 + r)
    check(got is not None and abs(got[0] - want[0]) < TOL and abs(got[1] - want[1]) < TOL,
          "slot: a skew row clipped SLOT_REVEAL past the piece's ends (%s, want %s)" % (got, want))
    check(ends.slot(piece, [box(10.0 + 2 * r, 20.0, -0.3, 0.3)]) is None, "slot: none for a row past the piece's end")
    try:
        ends.slot(piece, [box(0.0, 10.0, -2.99, 0.3)])
        check(False, "slot: a row as wide as the piece raises")
    except ValueError:
        check(True, "slot: a row as wide as the piece raises")
    whole = ends.piece_specs(piece, 3.0)
    cut = ends.piece_specs(piece._replace(slot=(-0.5, 0.5)), 3.0)
    widths = sorted(round(b.w, 6) for b in cut)
    check(len(whole) == 1 and len(cut) == 2 and widths == [2.5, 2.5],
          "piece_specs: a slotted piece is two cheeks either side of its slot (%s)" % widths)


def test_seat_spans() -> None:
    piece = ends.Piece((0.0, 0.0), (10.0, 0.0), 5.0, 5.0, -3.0, 3.0, (-0.5, 0.5))
    u = tr.unit((1.0, 0.1, 2.0))
    up = geom.level_up(u)
    end = (5.0, 0.0, 0.0)
    spans = ends.seat_spans(end, u, up, piece)
    sides = []
    for a in spans or []:
        ys = [q[1] for q in ends._corners(ends.seat(end, u, up, 2.0, False, a))]
        sides.append(-1 if max(ys) <= -0.5 + TOL else 1 if min(ys) >= 0.5 - TOL else 0)
    check(spans is not None and sorted(sides) == [-1, 1],
          "seat_spans: a skew seat under the slot cut into two slices, one each side of it (%s, %s)" % (spans, sides))
    clear = ends.seat_spans((5.0, 2.9, 0.0), u, up, piece._replace(c1=9.0))
    check(clear is None, "seat_spans: a seat clear of the slot is left whole")


def rows_by(w: Any) -> tuple[list[Any], dict[str, list[int]]]:
    dec = w.decoded()
    parts, metas = dec[rows.KEY_PARTS], dec[rows.KEY_META]
    by: dict[str, list[int]] = collections.defaultdict(list)
    for i, p in enumerate(parts, start=1):
        by[metas[p[F_META] - 1][META_COMPONENT]].append(i)
    return parts, by


def test_real() -> None:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    lay = forks.layout(ctx)
    w = rows.RowWriter()
    forks.emit(lay, w, seoul_plan.CHUNK)
    parts, by = rows_by(w)
    deep = sc.solids(parts, rows.corners)["offenders"]
    flat = sc.coplanar(parts, rows.corners)["offenders"]
    check(not deep and not flat, "real: the forks' rows reach into none of each other (%d) and share no plane (%d)"
          % (len(deep), len(flat)))
    check(all(s.shoe.overhang <= TOL for s in lay.shoes), "real: every top seat inside its shoe's footprint")
    half = wd_half()
    along = [s.shoe.along for s in lay.shoes]
    print("INFO real: the shoes reach %.2f to %.2f along the beam from the landing (wd.SHOE_HALF_ALONG %.2f), the "
          "branch ends drawn back %.2f to %.2f at the shoes" % (
              min(a for a, _ in along), max(b for _, b in along), half,
              min(math.dist(e, lay.branches[s.branches[0]].land) for s in lay.shoes for e in s.shoe.ends),
              max(math.dist(e, lay.branches[s.branches[0]].land) for s in lay.shoes for e in s.shoe.ends)))
    rw = rows.RowWriter()
    redges.emit(rw, roof.shell(ctx), rdims)
    rparts, rby = rows_by(rw)
    beam = [rc.solid_of(rparts[i - 1], "R", i) for c in forks_checks().BEAM_COMPONENTS for i in rby.get(c, [])]
    line = [rc.solid_of(rparts[i - 1], "R", i) for c in forks_checks().LINE_COMPONENTS for i in rby.get(c, [])]
    shoes = [rc.solid_of(parts[i - 1], "S", i) for i in by[forks.FAMILY.TOP_SHOE]]
    into = max(rc.penetration(s, b) for s in shoes for b in forks_checks()._near([s], beam, 0.0))
    check(into <= forks.JOINT_TOL, "real: no shoe reaches into the edge beam past %g (deepest %.4f)" % (
        forks.JOINT_TOL, into))
    sid = forks_checks().META_SOURCE
    metas = w.decoded()[rows.KEY_META]
    per: dict[str, list[Any]] = collections.defaultdict(list)
    for i, s in zip(by[forks.FAMILY.TOP_SHOE], shoes):
        per[metas[parts[i - 1][F_META] - 1][sid]].append(s)
    apart = [k for k, pieces in per.items()
             if forks_checks().least_distance(pieces, forks_checks()._near(pieces, beam, 1.0), 1.0) > forks.JOINT_TOL]
    check(len(per) == len(lay.shoes) and not apart, "real: every one of the %d shoes touches its edge beam (%d apart)"
          % (len(per), len(apart)))
    aims = [max(off_angle(f.foot.housing.y, geom.direction(lay.branches[i])) for i in f.branches) for f in lay.forks]
    print("INFO real: each uplight aims up its fork, %.1f to %.1f degrees off its farther branch" % (min(aims), max(aims)))
    off = forks_checks().least_distance(shoes, line, 1.0)
    check(off >= forks.LINE_REVEAL - forks.JOINT_TOL, "real: every shoe row LINE_REVEAL %g (within %g) off the light "
          "line, its fills and the housings (least %.4f)" % (forks.LINE_REVEAL, forks.JOINT_TOL, off))


def off_angle(u: Any, v: Any) -> float:
    return math.degrees(math.acos(max(-1.0, min(1.0, tr.dot(u, v)))))


def wd_half() -> float:
    import seoul_stadium_wall_dims as wd

    return wd.SHOE_HALF_ALONG


def forks_checks() -> Any:
    import seoul_stadium_wall_forks_checks as fc

    return fc


def main() -> int:
    test_seat()
    test_fit()
    test_envelope()
    test_slot()
    test_seat_spans()
    test_real()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
