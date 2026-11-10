#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_edge_breaks.py (the mouth edge beams' breaks at the wall's top shoes, brief
56 item 41) on made-up beams: positions along a bent axis, the radials' crossings (one missing the beam), merged
breaks, a strip cut (untouched, split, an end lost, a short remnant dropped), a housing slid clear (left where it is,
to the nearer side, onto the next stretch, nowhere), a whole line broken (its station fills kept only where both
strips' ends stay) and housings placed (kept, shifted, moved to another stretch, clear of the one before).
Run from the repo root: python3 studio/context/tests/seoul_roof_edge_breaks_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_roof_edge_breaks as breaks  # noqa: E402

TOL = 1e-9
ROOT = (0.0, 0.0)
AXIS = [(10.0, -5.0, 0.0), (10.0, 5.0, 0.0), (5.0, 10.0, 0.0)]   # a bent beam east then north-east of the root
LINE = ((0.0, 0.0, 0.0), (10.0, 0.0, 0.0))                        # a strip 10 long, its ends at positions 0 and 10

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def test_marks_and_crossings():
    at = breaks.marks(AXIS)
    check(abs(at[1] - 10.0) < TOL and abs(at[2] - 10.0 - math.hypot(5.0, 5.0)) < TOL, "marks: %s" % at)
    check(abs(breaks.along(AXIS, at, 0, (12.0, 1.0, 3.0)) - 6.0) < TOL, "along reads square to its segment")
    got = breaks.crossings(ROOT, AXIS, at, (0.0, 90.0, 45.0, 180.0))
    want = [5.0, 10.0 + math.hypot(5.0, 5.0) / 2]
    check(len(got) == 2 and all(abs(g - w) < TOL for g, w in zip(got, want)),
          "the radials at 0 and 45 degrees cross the beam, 90 and 180 miss it: %s" % got)


def test_breaks():
    check(breaks.breaks([10.0, 2.0], 1.0) == [(1.0, 3.0), (9.0, 11.0)], "two breaks apart, in order")
    check(breaks.breaks([2.0, 3.0], 1.0) == [(1.0, 4.0)], "overlapping breaks merge")
    check(breaks.breaks([], 1.0) == [], "no shoe, no break")


def test_cut():
    c = breaks.cut(LINE, (0.0, 10.0), [], 0.5)
    check(c.pieces == [LINE] and c.keeps_start and c.keeps_end, "no gap: the strip itself, both ends kept")
    c = breaks.cut(LINE, (0.0, 10.0), [(4.0, 6.0)], 0.5)
    check(c.spans == [(0.0, 4.0), (6.0, 10.0)] and c.keeps_start and c.keeps_end
          and c.pieces[0][1] == (4.0, 0.0, 0.0) and c.pieces[1][0] == (6.0, 0.0, 0.0), "a gap inside splits it")
    c = breaks.cut(LINE, (0.0, 10.0), [(8.0, 12.0)], 0.5)
    check(c.spans == [(0.0, 8.0)] and c.keeps_start and not c.keeps_end, "a gap over its end loses the end")
    c = breaks.cut(LINE, (0.0, 10.0), [(-1.0, 9.8)], 0.5)
    check(c.pieces == [] and not c.keeps_start and not c.keeps_end, "a remnant under the least length is dropped")
    c = breaks.cut(LINE, (100.0, 105.0), [(102.0, 103.0)], 0.5)
    check(c.pieces == [((0.0, 0.0, 0.0), (4.0, 0.0, 0.0)), ((6.0, 0.0, 0.0), (10.0, 0.0, 0.0))],
          "positions along the beam map onto the strip's own length")


def test_slide():
    check(breaks.slide(5.0, 0.5, [(0.0, 10.0)], [(20.0, 22.0)]) == 5.0, "a housing clear of every shoe stays")
    check(breaks.slide(5.0, 0.5, [(0.0, 10.0)], [(4.0, 7.0)]) == 3.5, "it slides to the nearer side, touching")
    check(breaks.slide(6.0, 0.5, [(0.0, 10.0)], [(4.0, 7.0)]) == 7.5, "or to the other side when that is nearer")
    check(breaks.slide(5.0, 0.5, [(0.0, 10.0), (11.0, 20.0)], [(0.0, 10.0)]) == 11.5, "onto the next stretch")
    check(breaks.slide(5.0, 0.5, [(0.0, 10.0)], [(-1.0, 11.0)]) is None, "no room anywhere: None")
    check(breaks.slide(5.0, 0.5, [(0.0, 0.8)], []) is None, "a stretch shorter than the housing holds none")


def test_broken_line():
    axis = [(0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (11.0, 0.0, 0.0), (21.0, 0.0, 0.0), (22.0, 0.0, 0.0)]
    beam = (axis, breaks.marks(axis))
    strips = [((1.0, -1.0, 0.0), (11.0, -1.0, 0.0)), ((11.0, -1.0, 0.0), (21.0, -1.0, 0.0))]
    fills = {1: ["fill"]}
    whole = breaks.broken_line(beam, strips, fills, [6.0, 16.0], [], 0.5)
    check(whole == (strips, ["fill"], [6.0, 16.0]), "no gap: the line as it was")
    got = breaks.broken_line(beam, strips, fills, [6.0, 16.0], [(5.0, 7.0)], 0.5)
    check(got[0] == [((1.0, -1.0, 0.0), (5.0, -1.0, 0.0)), ((7.0, -1.0, 0.0), (11.0, -1.0, 0.0)), strips[1]]
          and got[1] == ["fill"] and got[2] == [3.0, 9.0, 16.0], "a gap inside a strip keeps the station's fill")
    got = breaks.broken_line(beam, strips, fills, [6.0, 16.0], [(10.8, 13.0)], 0.5)
    check(got[1] == [] and len(got[0]) == 2, "a gap over the station drops its fill (%s)" % (got,))
    got = breaks.broken_line(beam, strips, fills, [6.0, 16.0], [(11.3, 13.0)], 0.5)
    check(got[1] == [] and len(got[0]) == 2, "so does a gap leaving a remnant shorter than the least (%s)" % (got,))


def test_place():
    spans = {1: (0.0, 10.0), 2: (11.0, 20.0)}
    check(breaks.place([1, 2], spans, [], 0.5, 0.1) == [(1, 0.0), (2, 0.0)], "clear: each at its middle")
    check(breaks.place([1], spans, [(4.0, 7.0)], 0.5, 0.1) == [(1, -1.5)], "shifted clear of a shoe")
    check(breaks.place([1], spans, [(0.0, 10.0)], 0.5, 0.1) == [(2, -4.0)], "onto the next stretch")
    got = breaks.place([1, 2], {1: (0.0, 10.0), 2: (0.0, 10.0)}, [], 0.5, 0.1)
    check(got[0] == (1, 0.0) and got[1] is not None and abs(got[1][1]) >= 1.1 - TOL,
          "a second housing keeps clear of the first by the reveal: %s" % (got,))
    check(breaks.place([1], {1: (0.0, 1.0)}, [], 0.5, 0.1) == [(1, 0.0)], "a stretch just long enough holds one")
    check(breaks.place([1], {1: (0.0, 1.0)}, [(0.0, 1.0)], 0.5, 0.1) == [None], "no room: None")


def main():
    test_marks_and_crossings()
    test_breaks()
    test_cut()
    test_slide()
    test_broken_line()
    test_place()
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
