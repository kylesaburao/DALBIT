#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_edge_slides.py (the mouth edge beams' uplight housings slid clear of the
wall's top shoes, brief 56 item 41) on made-up beams: positions along a bent axis, the radials' crossings (one missing
the beam), the shoes' stretches (the end shoes' longer reach, overlaps merged), a housing slid clear (left where it is,
to the nearer side, onto the next stretch, nowhere) and housings placed (kept, shifted, moved to another stretch, clear
of the one before).
Run from the repo root: python3 studio/context/tests/seoul_roof_edge_slides_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_roof_edge_slides as slides  # noqa: E402

TOL = 1e-9
ROOT = (0.0, 0.0)
AXIS = [(10.0, -5.0, 0.0), (10.0, 5.0, 0.0), (5.0, 10.0, 0.0)]   # a bent beam east then north-east of the root

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def test_marks_and_crossings():
    at = slides.marks(AXIS)
    check(abs(at[1] - 10.0) < TOL and abs(at[2] - 10.0 - math.hypot(5.0, 5.0)) < TOL, "marks: %s" % at)
    check(abs(slides.along(AXIS, at, 0, (12.0, 1.0, 3.0)) - 6.0) < TOL, "along reads square to its segment")
    got = slides.crossings(ROOT, AXIS, at, (0.0, 90.0, 45.0, 180.0))
    want = [5.0, 10.0 + math.hypot(5.0, 5.0) / 2]
    check(len(got) == 2 and all(abs(g - w) < TOL for g, w in zip(got, want)),
          "the radials at 0 and 45 degrees cross the beam, 90 and 180 miss it: %s" % got)


def test_shoe_spans():
    shoes = slides.Shoes((), 1.0, 2.0)
    got = slides.shoe_spans([30.0, 10.0, 20.0], shoes, 0.5)
    check(got == [(7.5, 12.5), (18.5, 21.5), (27.5, 32.5)],
          "each shoe its reach plus the reveal, the first and last their end reach, in order: %s" % got)
    check(slides.shoe_spans([10.0, 12.0, 20.0], shoes, 0.5) == [(7.5, 13.5), (17.5, 22.5)], "overlapping stretches merge")
    check(slides.shoe_spans([10.0], shoes, 0.5) == [(7.5, 12.5)], "a lone shoe is an end shoe")
    check(slides.shoe_spans([], shoes, 0.5) == [], "no shoe, nothing blocked")


def test_slide():
    check(slides.slide(5.0, 0.5, [(0.0, 10.0)], [(20.0, 22.0)]) == 5.0, "a housing clear of every shoe stays")
    check(slides.slide(5.0, 0.5, [(0.0, 10.0)], [(4.0, 7.0)]) == 3.5, "it slides to the nearer side, touching")
    check(slides.slide(6.0, 0.5, [(0.0, 10.0)], [(4.0, 7.0)]) == 7.5, "or to the other side when that is nearer")
    check(slides.slide(5.0, 0.5, [(0.0, 10.0), (11.0, 20.0)], [(0.0, 10.0)]) == 11.5, "onto the next stretch")
    check(slides.slide(5.0, 0.5, [(0.0, 10.0)], [(-1.0, 11.0)]) is None, "no room anywhere: None")
    check(slides.slide(5.0, 0.5, [(0.0, 0.8)], []) is None, "a stretch shorter than the housing holds none")


def test_place():
    spans = {1: (0.0, 10.0), 2: (11.0, 20.0)}
    check(slides.place([1, 2], spans, [], 0.5, 0.1) == [(1, 0.0), (2, 0.0)], "clear: each at its middle")
    check(slides.place([1], spans, [(4.0, 7.0)], 0.5, 0.1) == [(1, -1.5)], "shifted clear of a shoe")
    check(slides.place([1], spans, [(0.0, 10.0)], 0.5, 0.1) == [(2, -4.0)], "onto the next stretch")
    got = slides.place([1, 2], {1: (0.0, 10.0), 2: (0.0, 10.0)}, [], 0.5, 0.1)
    check(got[0] == (1, 0.0) and got[1] is not None and abs(got[1][1]) >= 1.1 - TOL,
          "a second housing keeps clear of the first by the reveal: %s" % (got,))
    check(slides.place([1], {1: (0.0, 1.0)}, [], 0.5, 0.1) == [(1, 0.0)], "a stretch just long enough holds one")
    check(slides.place([1], {1: (0.0, 1.0)}, [(0.0, 1.0)], 0.5, 0.1) == [None], "no room: None")


def test_windows_centred():
    gaps = [(-2.0, 3.0), (9.0, 12.0), (30.0, 40.0)]
    check(slides.windows(0.0, 35.0, gaps) == [(3.0, 9.0), (12.0, 30.0)],
          "the windows lie between the gaps, inside lo..hi")
    check(slides.windows(0.0, 10.0, []) == [(0.0, 10.0)], "no gaps: one window")
    spans = {1: (0.0, 7.5), 2: (8.0, 20.0), 3: (20.5, 35.0)}
    got = slides.centred(slides.windows(0.0, 35.0, gaps), spans, gaps, 0.5)
    check(got == [(1, 2.25), (3, -6.75)], "one housing per window, centred: %s" % got)
    got = slides.centred([(3.0, 12.0)], spans, [], 0.5)
    check(got == [(1, 3.25)], "a middle on a station slides to the nearest place on a length: %s" % got)
    check(slides.centred([(7.6, 7.9)], spans, [], 0.5) == [None], "a window that holds none: None")


def main():
    test_marks_and_crossings()
    test_shoe_spans()
    test_windows_centred()
    test_slide()
    test_place()
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
