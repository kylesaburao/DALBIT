"""Offline test of the stadium wall forks' ends (seoul_stadium_wall_forks_ends.py, brief 56 items 14, 17 and 41).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_ends_test.py

envelope() on made-up underside stretches picks the lowest. slot() on a made-up piece: round a line row over it with
SLOT_REVEAL each side, a skew row clipped to the piece's length, none for a row past its end, a raise for a row wider
than the piece; piece_specs() makes a slotted piece's two cheeks. caps() on made-up pieces: four, axis down, under the
bottom, two at each end on the outermost piece CAP_ROOM long (one too short passed over), one diameter in from its
outer end and sides, clear of the slot; no piece long enough raises. Then on the real plan core: every fork's and
top's rows apart and out of each other's planes (the shoes' reach and the top sockets' draw-back printed), and every
top against the roof's own edge rows (seoul_roof_edges.emit): each shoe touching the beam, reaching into none of its
members and inside the plan of the beam rows it touches (item 68), the top knuckles, sockets and caps more than
JOINT_TOL off the beam, and every top row LINE_REVEAL (less FIT_TOL) off the light line, its fills and the uplight
housings (item 41: the line runs on through each shoe's slot).
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import collections
import math
import os
import sys
from typing import Any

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
import seoul_towers_rows as tr  # noqa: E402

TOL = 1e-6
F_META = rows.FIELDS[rows.KEY_PARTS].index("meta")
META_COMPONENT = rows.FIELDS[rows.KEY_META].index("component")

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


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


def test_caps() -> None:
    d = ends.SHOE_BOLT_D
    short = ends.Piece((0.0, 0.0), (d, 0.0), 5.0, 5.0, -2.0, 2.0)
    first = ends.Piece((d, 0.0), (6.0, 0.0), 5.0, 5.0, -2.0, 2.0, (-0.4, 0.4))
    last = ends.Piece((6.0, 0.0), (12.0, 0.0), 5.0, 5.0, -2.0, 2.0)
    got = ends.caps([short, first, last], 3.0)
    want = sorted([(d + d, -2.0 + d), (d + d, 2.0 - d), (12.0 - d, -2.0 + d), (12.0 - d, 2.0 - d)])
    at = sorted((round(c.c[0], 6), round(c.c[1], 6)) for c in got)
    down = all(abs(c.axis[2] + 1.0) < TOL and abs(c.c[2] + c.h / 2 - 3.0) < TOL for c in got)
    check(at == [(round(x, 6), round(y, 6)) for x, y in want] and down,
          "caps: four under the bottom, axis down, two at each end on the outermost piece CAP_ROOM long, one diameter "
          "in (%s)" % at)
    try:
        ends.caps([short], 3.0)
        check(False, "caps: no piece long enough raises")
    except ValueError:
        check(True, "caps: no piece long enough raises")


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
    along = [s.shoe.along for s in lay.shoes]
    back = [math.dist(e, lay.branches[i].land) for s in lay.shoes for i, e in zip(s.branches, s.knuckle.ends)]
    print("INFO real: the shoes reach %.2f to %.2f along the beam from the landing (wd.SHOE_HALF_ALONG %.2f), the "
          "top sockets' branch ends drawn back %.2f to %.2f; the top knuckles %s thick" % (
              min(a for a, _ in along), max(b for _, b in along), wd_half(), min(back), max(back),
              sorted(collections.Counter(round(s.knuckle.t, 2) for s in lay.shoes).items())))
    rw = rows.RowWriter()
    redges.emit(rw, roof.shell(ctx), rdims)
    rparts, rby = rows_by(rw)
    fc = forks_checks()
    beam = [rc.solid_of(rparts[i - 1], "R", i) for c in fc.BEAM_COMPONENTS for i in rby.get(c, [])]
    line = [rc.solid_of(rparts[i - 1], "R", i) for c in fc.LINE_COMPONENTS for i in rby.get(c, [])]
    sid = fc.META_SOURCE
    metas = w.decoded()[rows.KEY_META]
    tops = [i for i in range(1, len(parts) + 1) if metas[parts[i - 1][F_META] - 1][sid].startswith(fc.SHOE_STEM)]
    shoe_rows = set(by[forks.FAMILY.TOP_SHOE])
    per: dict[str, list[Any]] = collections.defaultdict(list)
    for i in by[forks.FAMILY.TOP_SHOE]:
        per[metas[parts[i - 1][F_META] - 1][sid]].append(rc.solid_of(parts[i - 1], "S", i))
    into, over, apart = 0.0, 0.0, []
    for k, pieces in per.items():
        near = fc._near(pieces, beam, forks.JOINT_TOL)
        into = max([into] + [rc.penetration(s, b) for s in pieces for b in near])
        over = max(over, fc.overhang([q for s in pieces for q in s.points], [fc.plan_hull(b.points) for b in near]))
        if fc.least_distance(pieces, near, 1.0) > forks.JOINT_TOL:
            apart.append(k)
    check(into <= forks.JOINT_TOL, "real: no shoe reaches into the edge beam past %g (deepest %.4f)" % (
        forks.JOINT_TOL, into))
    check(len(per) == len(lay.shoes) and not apart, "real: every one of the %d shoes touches its edge beam (%d apart)"
          % (len(per), len(apart)))
    check(over <= redges.FIT_TOL, "real: every shoe row inside the plan of the beam rows it touches (largest "
          "overhang %.4f)" % over)
    hung = [rc.solid_of(parts[i - 1], "S", i) for i in tops if i not in shoe_rows]
    gap = fc.least_distance(hung, beam, 1.0)
    check(gap > forks.JOINT_TOL, "real: every top knuckle, socket and cap more than JOINT_TOL off the beam (least "
          "%.4f)" % gap)
    aims = [max(off_angle(f.foot.housing.y, geom.direction(lay.branches[i])) for i in f.branches) for f in lay.forks]
    print("INFO real: each uplight aims up its fork, %.1f to %.1f degrees off its farther branch" % (min(aims), max(aims)))
    off = fc.least_distance([rc.solid_of(parts[i - 1], "S", i) for i in tops], line, 1.0)
    check(off >= forks.LINE_REVEAL - redges.FIT_TOL, "real: every top row LINE_REVEAL %g (less %g) off the light "
          "line, its fills and the housings (least %.4f)" % (forks.LINE_REVEAL, redges.FIT_TOL, off))


def off_angle(u: Any, v: Any) -> float:
    return math.degrees(math.acos(max(-1.0, min(1.0, tr.dot(u, v)))))


def wd_half() -> float:
    import seoul_stadium_wall_dims as wd

    return wd.SHOE_HALF_ALONG


def forks_checks() -> Any:
    import seoul_stadium_wall_forks_checks as fc

    return fc


def main() -> int:
    test_envelope()
    test_slot()
    test_caps()
    test_real()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
