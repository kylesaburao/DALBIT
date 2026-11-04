"""Offline test of the stadium's heads check (seoul_stadium_heads.py): each opening against s5's Heads points, and
Below's treads clear of the stadium's parts, on hand-made heads, footprints, rows and a fake stair (no ctx, no plan).

Run from the repo root: python3 studio/context/tests/seoul_stadium_heads_test.py

It checks head_openings() on a fake stadium_heads record (the facade's order, each floor, the spiral by its pieces);
match() on a rectangular head with slab footprints round it exactly (passes), one pushed JOINT_TOL-and-more into the
opening, one pulled back as far, an island in the opening (each fails), a head beside another opening (the samples out
across the shared edge stand in it, passes) and an L-shaped head of two pieces (its reflex corner, passes); material()
keeping only the box and wedge rows across a height; tread_volumes() on a fake stair (a tread per riser but the last,
none for a flight of one riser); and seoul_stadium_checks.intrusions() with a slab over a tread at the full headroom
(touching, passes) and lowered into it (fails, naming the tread). Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import os
import sys
from typing import Any

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_heads as sh  # noqa: E402

TOL = sh.JOINT_TOL
FINISH = rows.FINISH_PALETTE + "Concrete"
DOOR_H = 10.0    # a test headroom (studs), the fake stair's own
RISER = 1.0      # the fake stair's riser (studs)
TREAD = 3.0      # the fake stair's tread (studs)
results: list[tuple[bool, str]] = []


def check(ok: bool, msg: str) -> None:
    results.append((ok, msg))


def rect(x0: float, y0: float, x1: float, y1: float) -> list[tuple[float, float]]:
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def ring(x0: float, y0: float, x1: float, y1: float, w: float = 5.0) -> list[list[tuple[float, float]]]:
    """Four slab footprints closing exactly round the rectangle."""
    return [rect(x0 - w, y0 - w, x0, y1 + w), rect(x1, y0 - w, x1 + w, y1 + w), rect(x0, y0 - w, x1, y0),
            rect(x0, y1, x1, y1 + w)]


def head(name: str, *pieces: list[tuple[float, float]], outline: Any = None) -> sh.HeadOpening:
    return sh.HeadOpening(name, sh.FLOOR_SLAB, list(outline if outline is not None else pieces[0]), list(pieces))


def test_head_openings() -> None:
    def rec(name: str, x: float) -> dict[str, Any]:
        return {facade.HEAD_NAME: name, facade.HEAD_POLY: rect(x, 0, x + 4, 2)}

    spiral = rec("DeckSpiral", 20)
    spiral[facade.HEAD_PIECES] = [rect(20, 0, 22, 2), rect(22, 0, 24, 2)]
    heads = {facade.HEADS_CONCOURSE: [rec("Concourse300", 0), rec("Concourse060", 5)],
             facade.HEADS_ARRIVAL: rec("Arrival270", 10), facade.HEADS_DECK_LIFT: rec("DeckLift", 15),
             facade.HEADS_DECK_SPIRAL: spiral}
    got = sh.head_openings(heads)
    check([h.name for h in got] == ["Concourse060", "Concourse300", "Arrival270", "DeckLift", "DeckSpiral"],
          "head_openings: the concourse wells by name, the arrival, the deck's lift, its spiral")
    check([h.floor for h in got] == [sh.FLOOR_SLAB] * 3 + [sh.FLOOR_DECK] * 2, "head_openings: each head's floor")
    check(len(got[-1].pieces) == 2 and got[-1].outline == rect(20, 0, 24, 2),
          "head_openings: the spiral cut by its pieces, its outline its poly")


def test_match() -> None:
    h = head("Well", rect(0, 0, 10, 4))
    exact = sh.match(h, ring(0, 0, 10, 4), [], TOL)
    check(exact.ok and exact.samples > 0, "match: slab closing exactly round the opening passes (%d samples)"
          % exact.samples)
    pushed = ring(0, 0, 10, 4)
    pushed[1] = rect(10 - 2 * TOL, -5, 15, 9)
    m = sh.match(h, pushed, [], TOL)
    check(not m.ok and len(m.material_in) > 0, "match: slab %.3f into the opening fails (%d samples on material)"
          % (2 * TOL, len(m.material_in)))
    pulled = ring(0, 0, 10, 4)
    pulled[2] = rect(0, -5, 10, -2 * TOL)
    m = sh.match(h, pulled, [], TOL)
    check(not m.ok and len(m.uncovered) > 0, "match: slab %.3f back from the opening fails (%d samples uncovered)"
          % (2 * TOL, len(m.uncovered)))
    m = sh.match(h, ring(0, 0, 10, 4) + [rect(4, 1, 6, 3)], [], TOL)
    check(not m.ok and len(m.material_in) == 0 and m.island > m.island_limit,
          "match: an island in the opening fails on its area (%.3f over %.3f sq studs)" % (m.island, m.island_limit))
    beside = rect(10, 0, 14, 4)
    slab = [rect(-5, -5, 0, 9), rect(14, -5, 19, 9), rect(0, -5, 14, 0), rect(0, 4, 14, 9)]
    m = sh.match(h, slab, [beside], TOL)
    check(m.ok, "match: the samples out across an edge shared with another opening stand in it, passes")
    m = sh.match(h, slab, [], TOL)
    check(not m.ok, "match: the same edge with the other opening left out fails (%d uncovered)" % len(m.uncovered))
    outline = [(0.0, 0.0), (10.0, 0.0), (10.0, 4.0), (4.0, 4.0), (4.0, 8.0), (0.0, 8.0)]
    ell = head("Ell", rect(0, 0, 10, 4), rect(0, 4, 4, 8), outline=outline)
    slab = [rect(-5, -5, 0, 13), rect(10, -5, 15, 13), rect(0, -5, 10, 0), rect(4, 4, 10, 13), rect(0, 8, 4, 13)]
    m = sh.match(ell, slab, [], TOL)
    check(m.ok, "match: an L-shaped opening of two pieces with slab round it, its reflex corner included, passes "
          "(%d in, %d uncovered)" % (len(m.material_in), len(m.uncovered)))


def test_material() -> None:
    w = rows.RowWriter()
    model = w.model("Floor")
    w.box(0, 0, -0.5, 4, 4, 1, finish=FINISH, model=model)
    w.box(10, 0, 3, 4, 4, 1, finish=FINISH, model=model)
    w.cyl(20, 0, -0.5, 4, 4, 1, finish=FINISH, model=model)
    got = sh.material(w.decoded()[rows.KEY_PARTS], rows.corners, -0.5)
    check(len(got) == 1 and sorted(got[0]) == sorted(rect(-2, -2, 2, 2)),
          "material: the box across the height only (not the box above it, not the cylinder)")


def fake_stair() -> dict[str, Any]:
    flight = {sh.FLIGHT_A: [0.0, 0.0], sh.FLIGHT_B: [3 * TREAD, 0.0], sh.FLIGHT_Z0: -4 * RISER, sh.FLIGHT_Z1: 0.0,
              sh.FLIGHT_RISERS: 4, sh.FLIGHT_WIDTH: 2.0}
    step = {sh.FLIGHT_A: [3 * TREAD, 0.0], sh.FLIGHT_B: [3 * TREAD, 0.0], sh.FLIGHT_Z0: 0.0, sh.FLIGHT_Z1: RISER,
            sh.FLIGHT_RISERS: 1, sh.FLIGHT_WIDTH: 2.0}
    return {sh.STAIR_NAME: "Test stair", sh.FLIGHTS: [flight, step]}


def test_treads() -> None:
    treads = sh.tread_volumes(fake_stair(), DOOR_H)
    check([(t.flight, t.tread) for t in treads] == [(1, 1), (1, 2), (1, 3)],
          "tread_volumes: a tread per riser but the last, none for a flight of one riser")
    first = treads[0].corners
    check(min(p[0] for p in first) == 0 and max(p[0] for p in first) == TREAD
          and min(p[2] for p in first) == -4 * RISER and max(p[2] for p in first) == -3 * RISER + DOOR_H
          and min(p[1] for p in first) == -1.0 and max(p[1] for p in first) == 1.0,
          "tread_volumes: tread 1 from the first riser one tread along, a riser deep, DOOR_H over its top")
    w = rows.RowWriter()
    model = w.model("Slab")
    under = -3 * RISER + DOOR_H        # the slab's underside at tread 1's full headroom
    w.box(TREAD / 2, 0, under + 0.5, TREAD, 4, 1, finish=FINISH, model=model)
    hits = sc.intrusions([t.corners for t in treads], w.decoded()[rows.KEY_PARTS], rows.corners)
    check(len(hits) == 0, "intrusions: a slab over tread 1 at its full headroom only touches it")
    w.box(TREAD / 2, 0, under, TREAD, 4, 1, finish=FINISH, model=model)
    hits = sc.intrusions([t.corners for t in treads], w.decoded()[rows.KEY_PARTS], rows.corners)
    check([(v, i) for v, i, _ in hits] == [(0, 2)] and abs(hits[0][2] - 0.5) < 1e-9,
          "intrusions: the slab lowered half a stud into tread 1's headroom is found, 0.5 deep (%s)" % hits)


def main() -> int:
    test_head_openings()
    test_match()
    test_material()
    test_treads()
    failed = [m for ok, m in results if not ok]
    for ok, m in results:
        print(("PASS " if ok else "FAIL ") + m)
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS (%d checks)" % len(results))
    return 0


if __name__ == "__main__":
    sys.exit(main())
